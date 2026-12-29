#include "apps.hpp"
#include <algorithm>
#include <set>
#include <stdexcept>

namespace {
std::string address(unsigned n) {
  return std::to_string(n >> 24) + "." + std::to_string(n >> 16 & 255) + "." +
         std::to_string(n >> 8 & 255) + "." + std::to_string(n & 255);
}
struct Lease {
  unsigned ip;
  T end, renew;
};
struct Port {
  int number;
  T end;
};
struct Flow {
  int client, server, priority;
  T id, next = 0, acked = 0, total = 0, limit, segment, deadline;
  std::string name;
  double window, threshold;
  std::map<T, int> outstanding;
  bool finished = false;
  Apps::Done done;
};
} // namespace
struct Apps::State {
  Net &n;
  J cfg, tcp;
  std::map<int, Lease> leases;
  std::map<int, T> cache, buffer;
  using Key = std::pair<int, std::string>;
  std::map<Key, Port> ports;
  std::map<Key, T> keepalive;
  std::map<std::string, T> counts;
  T serial = 0, end = 0;
  int dns, dhcp, server;
  State(Net &net, J c)
      : n(net), cfg(std::move(c)), tcp(cfg.at("tcp")), dns(n.cfg.at("dns")),
        dhcp(n.cfg.at("dhcp")), server(n.cfg.at("server")) {
    if (tcp.at("segment").get<int>() <= 0 ||
        tcp.at("receiver_window").get<int>() <= 0 ||
        tcp.at("initial_window").get<int>() <= 0 || cfg.at("rotation").empty())
      throw std::invalid_argument("invalid traffic profile");
  }

  // A reply racing its timeout may complete a request only once.
  void rpc(int a, int b, std::string proto, int up, int down, T timeout,
           int priority, Done done, T id = 0) {
    auto completion = std::make_shared<Done>(std::move(done));
    auto complete = [completion](bool ok) {
      if (*completion) {
        auto f = std::exchange(*completion, Done{});
        f(ok);
      }
    };
    n.after(timeout, [complete] { complete(false); });
    n.send(
        a, b, up, proto,
        [=, this] {
          if (*completion)
            n.send(
                b, a, down, proto + "_REPLY", [complete] { complete(true); },
                priority, 64, id);
        },
        priority, 64, id);
  }
  void release(int c) {
    leases.erase(c);
    cache.erase(c);
    std::erase_if(ports, [c](auto &e) { return e.first.first == c; });
    std::erase_if(keepalive, [c](auto &e) { return e.first.first == c; });
    n.log("LeaseReleased", c, dhcp, 0, "address returned");
  }
  void lease(int c, Done done) {
    if (leases.contains(c) && leases.at(c).renew > n.now) {
      done(true);
      return;
    }
    bool renewal = leases.contains(c) && leases.at(c).end > n.now;
    rpc(c, dhcp, renewal ? "DHCP_RENEW" : "DHCP_REQUEST", 300, 320,
        cfg.at("service_timeout_us"), 2, [=, this](bool ok) {
          if (!ok) {
            counts["dhcp_timeout"]++;
            done(leases.contains(c) && leases.at(c).end > n.now);
            return;
          }
          const J &ip = cfg.at("ipv4");
          unsigned base = ip.at("network"),
                   start = base + ip.at("pool_first").get<unsigned>();
          unsigned limit = start + ip.at("pool_size").get<unsigned>();
          std::set<unsigned> busy;
          for (auto &[k, v] : leases)
            if (k != c && v.end > n.now)
              busy.insert(v.ip);
          unsigned addr = (leases.contains(c) && leases.at(c).end > n.now)
                              ? leases.at(c).ip
                              : start;
          while (addr < limit && busy.contains(addr))
            ++addr;
          if (addr >= limit) {
            counts["dhcp_exhausted"]++;
            done(false);
            return;
          }
          leases[c] = {addr, n.now + cfg.at("lease_us").get<T>(),
                       n.now + cfg.at("renew_us").get<T>()};
          counts[renewal ? "renewals" : "leases"]++;
          n.log("LeaseGranted", dhcp, c, 0, address(addr));
          done(true);
        });
  }
  void resolve(int c, Done done) {
    if (cache[c] > n.now) {
      counts["cache_hit"]++;
      done(true);
      return;
    }
    counts["queries"]++;
    rpc(c, dns, "DNS", 72, 124, cfg.at("service_timeout_us"), 2,
        [=, this](bool ok) {
          if (ok)
            cache[c] = n.now + cfg.at("dns_ttl_us").get<T>();
          else
            counts["dns_timeout"]++;
          done(ok);
        });
  }
  bool map_port(Key key) {
    if (!leases.contains(key.first) || leases.at(key.first).end <= n.now)
      return false;
    if (!ports.contains(key) || ports.at(key).end <= n.now) {
      std::erase_if(ports, [this](auto &e) { return e.second.end <= n.now; });
      std::set<int> used;
      for (auto &[_, v] : ports)
        used.insert(v.number);
      int port = cfg.at("port_first");
      while (used.contains(port))
        ++port;
      if (port >=
          cfg.at("port_first").get<int>() + cfg.at("ports").get<int>()) {
        counts["nat_failed"]++;
        return false;
      }
      ports[key] = {port, 0};
      keepalive.erase(key);
      n.log("Mapping", key.first, server, 0, std::to_string(port));
    }
    ports[key].end = n.now + cfg.at("mapping_us").get<T>();
    return true;
  }

  using F = std::shared_ptr<Flow>;
  void finish(F f, bool ok) {
    if (f->finished)
      return;
    f->finished = true;
    Key key{f->client, f->name};
    if (ok) {
      counts["tcp_bytes"] += f->total;
      T idle = tcp.at("keepalive_us");
      keepalive[key] = n.now + idle;
      n.after(idle, [this, key, id = f->id] {
        if (keepalive.contains(key) && keepalive.at(key) == n.now) {
          keepalive.erase(key);
          n.send(key.first, server, 40, "FIN", {}, 1, 64, id);
        }
      });
    } else
      keepalive.erase(key);
    f->done(ok);
  }
  void transmit(F f, T seq) {
    if (!map_port({f->client, f->name})) {
      finish(f, false);
      return;
    }
    int attempt = ++f->outstanding[seq];
    int len = int(std::min(f->total - seq, f->segment));
    n.send(
        server, f->client, len, "TCP_DATA",
        [=, this] {
          if (f->finished)
            return;
          n.send(
              f->client, server, 40, "ACK",
              [=, this] {
                if (f->finished || !f->outstanding.erase(seq))
                  return;
                f->acked += len;
                f->window = std::min(double(f->limit),
                                     f->window + (f->window < f->threshold
                                                      ? 1.
                                                      : 1. / f->window));
                if (f->acked == f->total)
                  finish(f, true);
                else
                  pump(f);
              },
              f->priority, 64, f->id, seq);
        },
        f->priority, 64, f->id, seq);
    T backoff = T(1) << std::min(attempt - 1, 6);
    n.after(std::min(f->deadline - n.now, tcp.at("rto_us").get<T>() * backoff),
            [=, this] {
              if (f->finished || !f->outstanding.contains(seq) ||
                  f->outstanding.at(seq) != attempt)
                return;
              counts["tcp_timeout"]++;
              if (attempt > tcp.at("max_retries").get<int>()) {
                finish(f, false);
                return;
              }
              f->threshold = std::max(2., f->window / 2);
              f->window = 1;
              counts["tcp_retransmit"]++;
              transmit(f, seq);
            });
  }
  void pump(F f) {
    while (!f->finished && f->next < f->total &&
           f->outstanding.size() < T(f->window)) {
      T seq = f->next;
      f->next += f->segment;
      transmit(f, seq);
    }
    counts["peak_inflight"] =
        std::max(counts["peak_inflight"], T(f->outstanding.size()));
  }
  void http(int c, std::string name, Done done) {
    const auto &app = cfg.at("applications").at(name);
    auto f = std::make_shared<Flow>();
    f->client = c;
    f->server = server;
    f->id = ++serial;
    f->name = name;
    f->done = done;
    f->priority = app.at("priority");
    f->total = app.at("download");
    f->segment = tcp.at("segment");
    f->limit = tcp.at("receiver_window");
    f->threshold = f->limit;
    f->window =
        std::min(double(f->limit), tcp.at("initial_window").get<double>());
    f->deadline = n.now + app.at("timeout_us").get<T>();
    n.after(app.at("timeout_us"), [this, f] { finish(f, false); });
    auto send_request = [this, f, size = app.at("upload").get<int>(),
                         proto =
                             app.at("protocol").get<std::string>()](bool ok) {
      if (f->finished)
        return;
      if (!ok) {
        finish(f, false);
        return;
      }
      n.send(
          f->client, server, size, proto + "_REQUEST", [this, f] { pump(f); },
          f->priority, 64, f->id);
    };
    Key key{c, name};
    if (keepalive[key] > n.now) {
      counts["reuse"]++;
      keepalive.erase(key);
      send_request(true);
    } else
      rpc(c, server, "SYN", 48, 48, tcp.at("rto_us"), f->priority, send_request,
          f->id);
  }
  void request(int c, std::string name, Done done, int attempt = 0) {
    auto &app = cfg.at("applications").at(name);
    if (app.at("protocol") == "offline") {
      if (done)
        done(true);
      return;
    }
    Done result = [=, this](bool ok) {
      auto &a = cfg.at("applications").at(name);
      if (!ok && attempt < a.at("retry").get<int>()) {
        counts["application_retry"]++;
        n.after(tcp.at("rto_us"),
                [=, this] { request(c, name, done, attempt + 1); });
        return;
      }
      counts[name + (ok ? "_success" : "_failure")]++;
      if (ok && a.contains("segment_us"))
        buffer[c] = std::max(n.now, buffer[c]) + a.at("segment_us").get<T>();
      if (done)
        done(ok);
    };
    lease(c, [=, this](bool leased) {
      if (!leased) {
        result(false);
        return;
      }
      auto &a = cfg.at("applications").at(name);
      if (a.at("protocol") == "UDP") {
        if (!map_port({c, name})) {
          result(false);
          return;
        }
        rpc(c, server, "UDP", a.at("upload"), a.at("download"),
            a.at("timeout_us"), a.at("priority"), result, ++serial);
      } else
        resolve(c, [=, this](bool found) {
          if (!found || !map_port({c, name})) {
            result(false);
            return;
          }
          http(c, name, result);
        });
    });
  }
  void repeat(int c, std::string name, T wait) {
    if (n.now + wait >= end)
      return;
    n.after(wait, [=, this] {
      request(c, name, {});
      T interval = cfg.at("applications").at(name).at("interval_us");
      if (interval)
        repeat(c, name, interval);
    });
  }
};
Apps::Apps(Net &n, J p) : state(std::make_unique<State>(n, std::move(p))) {}
Apps::~Apps() = default;
void Apps::request(int c, std::string a, Done d) { state->request(c, a, d); }
void Apps::resolve(int c, Done d) {
  state->resolve(c, d ? d : [](bool) {});
}
void Apps::lease(int c, Done d) {
  state->lease(c, d ? d : [](bool) {});
}
void Apps::release(int c) { state->release(c); }
void Apps::lesson(T duration) {
  auto &s = *state;
  s.end = s.n.now + duration;
  int first = s.n.cfg.at("first_client"), count = s.n.cfg.at("clients");
  auto &rotation = s.cfg.at("rotation");
  for (int i = 0; i < count; i++) {
    std::string name = rotation.at(i % rotation.size());
    T interval = s.cfg.at("applications").at(name).at("interval_us");
    if (interval)
      s.repeat(first + i, name, s.n.traffic() % interval);
  }
  if (count > 1)
    s.repeat(first + 1, "download", s.cfg.at("download_start_us"));
}
J Apps::report() const {
  auto &s = *state;
  J clients = J::object();
  for (auto &[c, l] : s.leases) {
    clients[std::to_string(c)] = {
        {"address", address(l.ip)},
        {"lease_until", l.end},
        {"dns_until", s.cache[c]},
        {"buffer_us", std::max(s.n.now, s.buffer[c]) - s.n.now}};
  }
  J mappings = J::array();
  for (auto &[key, v] : s.ports)
    if (v.end > s.n.now)
      mappings.push_back({{"client", key.first},
                          {"application", key.second},
                          {"port", v.number},
                          {"end", v.end}});
  return {{"counts", s.counts},
          {"clients", clients},
          {"mappings", mappings},
          {"subnet", s.cfg.at("ipv4")}};
}
