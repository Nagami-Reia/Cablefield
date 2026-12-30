#include "diag.hpp"
#include <algorithm>
#include <cmath>
#include <stdexcept>

namespace {
struct Options {
  int client, server, count, hops, frame, header, down_window, up_window;
  T interval, timeout, warmup;

  explicit Options(Net &n) {
    if (n.paused)
      throw std::logic_error("resume simulation before diagnostics");
    auto d = n.cfg.value("diagnostics", J::object());
    client = d.value("client", n.cfg.at("first_client").get<int>());
    server = d.value("server", n.cfg.at("server").get<int>());
    count = d.value("probes", 10);
    hops = d.value("max_hops", 32);
    frame = d.value("frame_bytes", 1500);
    header = d.value("header_bytes", 60);
    down_window = d.value("download_window", 150);
    up_window = d.value("upload_window", 264);
    interval = d.value("interval_us", 80000);
    timeout = d.value("timeout_us", 250000);
    warmup = d.value("warmup_us", 150000);
    if (count < 1 || count > 10000 || hops < 1 || hops > 255 ||
        frame <= header || header < 0 || down_window <= 0 || up_window <= 0 ||
        down_window > 10000 || up_window > 10000 || interval == 0 ||
        timeout == 0 || std::max({warmup, interval, timeout}) > 60000000)
      throw std::invalid_argument("invalid diagnostics parameters");
  }
};

struct Echo {
  int responder = -1;
  T sent = 0, elapsed = 0;
};

void probe(Net &n, const Options &o, std::shared_ptr<Echo> sample,
           int ttl = 64) {
  sample->sent = n.now;
  auto reply = [&n, o, sample](int node) {
    auto type = node == o.server ? "ICMP_ECHO_REPLY" : "ICMP_TIME_EXCEEDED";
    n.send(node, o.client, 64, type, [&n, node, o, sample] {
      if (n.now - sample->sent <= o.timeout) {
        sample->responder = node;
        sample->elapsed = n.now - sample->sent;
      }
    });
  };
  n.send(
      o.client, o.server, 64, "ICMP_ECHO_REQUEST",
      [reply, o] { reply(o.server); }, 1, ttl, 0, 0, reply);
  n.after(o.timeout, [&n, o, sample] {
    if (sample->responder < 0)
      n.log("Timeout", o.client, o.server, 0, "echo expired",
            "no ICMP response");
  });
}

// One outstanding frame per slot. An ACK or a timeout frees exactly one slot.
// Shared state survives late packets without referencing stack-local counters.
struct Transfer : std::enable_shared_from_this<Transfer> {
  Net &n;
  Options o;
  int src, dst;
  T start, end, tx = 0, rx = 0, payload = 0, sequence = 0;
  Transfer(Net &net, Options options, bool download)
      : n(net), o(options), src(download ? o.server : o.client),
        dst(download ? o.client : o.server), start(n.now + o.warmup),
        end(start + o.interval * o.count) {}

  void next() {
    if (n.now >= end)
      return;
    auto self = shared_from_this();
    auto pending = std::make_shared<bool>(true);
    auto release = [self, pending] {
      if (*pending) {
        *pending = false;
        self->next();
      }
    };
    ++tx;
    T seq = ++sequence;
    n.send(
        src, dst, o.frame, "SPEED_DATA",
        [self, release, seq] {
          auto &s = *self;
          if (s.n.now >= s.start && s.n.now < s.end)
            s.payload += s.o.frame - s.o.header;
          ++s.rx;
          s.n.send(s.dst, s.src, 48, "SPEED_ACK", release, 1, 64, s.start, seq);
        },
        1, 64, start, seq);
    n.after(o.timeout, release);
  }
};

J measure(Net &n, const Options &o, std::shared_ptr<Transfer> stream = {}) {
  T start = n.now;
  if (stream) {
    start = stream->start;
    int window = stream->src == o.server ? o.down_window : o.up_window;
    // Pace the initial flight so an instantaneous burst cannot swamp the first
    // queue.
    for (int i = 0; i < window; ++i)
      n.after(i * o.warmup / window, [stream] { stream->next(); });
  }
  std::vector<std::shared_ptr<Echo>> samples;
  for (int i = 0; i < o.count; ++i) {
    auto e = std::make_shared<Echo>();
    samples.push_back(e);
    n.after(start - n.now + i * o.interval, [&n, e, o] { probe(n, o, e); });
  }
  n.run(start + o.interval * o.count + o.timeout);
  int ok = 0;
  double total = 0, variation = 0, last = 0;
  J raw = J::array();
  for (auto &sample : samples) {
    if (sample->responder != o.server) {
      raw.push_back(nullptr);
      continue;
    }
    double ms = sample->elapsed / 1000.0;
    raw.push_back(ms);
    total += ms;
    if (ok++)
      variation += std::abs(ms - last);
    last = ms;
  }
  J result = {{"samples_ms", raw},
              {"loss", 1.0 - double(ok) / o.count},
              {"rtt_ms", nullptr},
              {"jitter_ms", nullptr},
              {"received", ok}};
  if (ok)
    result["rtt_ms"] = total / ok;
  if (ok > 1)
    result["jitter_ms"] = variation / (ok - 1);
  if (stream) {
    result["mbps"] = 8.0 * stream->payload / (stream->end - stream->start);
    result["payload_bytes"] = stream->payload;
    result["window_us"] = stream->end - stream->start;
    result["data_sent"] = stream->tx;
    result["data_received"] = stream->rx;
    result["data_loss"] = 1.0 - double(stream->rx) / stream->tx;
  }
  return result;
}
} // namespace

J ping(Net &n) { return measure(n, Options(n)); }

J traceroute(Net &n) {
  Options o(n);
  J hops = J::array();
  bool reached = false;
  for (int ttl = 1; ttl <= o.hops && !reached; ++ttl) {
    auto e = std::make_shared<Echo>();
    probe(n, o, e, ttl);
    n.run(n.now + o.timeout);
    J hop = {{"ttl", ttl}, {"node", nullptr}, {"rtt_ms", nullptr}};
    if (e->responder >= 0) {
      hop["node"] = e->responder;
      hop["rtt_ms"] = e->elapsed / 1000.0;
      reached = e->responder == o.server;
    }
    hops.push_back(hop);
  }
  return {{"hops", hops}, {"reached", reached}};
}

J speedtest(Net &n) {
  Options o(n);
  J result;
  result["idle"] = measure(n, o);
  result["download"] = measure(n, o, std::make_shared<Transfer>(n, o, true));
  result["upload"] = measure(n, o, std::make_shared<Transfer>(n, o, false));
  return result;
}
