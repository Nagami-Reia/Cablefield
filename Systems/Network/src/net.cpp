#include "net.hpp"
#include <cmath>
#include <deque>
#include <set>
#include <unordered_map>
struct Event {
  T time, id;
  Fn cb;
  bool operator<(const Event &b) const {
    return std::tie(time, id) > std::tie(b.time, b.id);
  }
};
struct Frame {
  Packet h;
  Fn done;
  std::function<void(int)> expired;
  int tries = 0;
  T entered = 0;
  bool collision = false;
  T sourceEpoch = 0, targetEpoch = 0;
};
using F = std::shared_ptr<Frame>;
struct Node {
  std::string type;
  std::vector<int> edges;
  std::set<std::string> faults;
  T ready = 0, epoch = 0, in = 0, out = 0, process = 0;
  int cap = 0;
  bool associated = true;
};
struct Link {
  int a, b, cap, channel = -1;
  double mbps, loss = 0, rssi = 0, quality = 1;
  T prop, air = 0, peak = 0, delay = 0, total = 0, lost = 0;
  bool busy = false, priority = false;
  std::deque<F> q;
};
struct Channel {
  T until = 0, start = 0, air = 0;
  std::weak_ptr<Frame> owner;
};
struct Net::Impl {
  Net &n;
  std::priority_queue<Event> heap;
  T serial = 0, index = 0;
  std::ostream *stream = nullptr;
  std::map<int, Node> nodes;
  std::map<std::pair<int, int>, Link> links;
  std::map<int, Channel> channels;
  std::unordered_map<int, std::unordered_map<int, int>> routes;
  J history = J::array();
  int window, limit;
  T slot, overhead;
  std::function<void(int, int, J, int)> addRadio;
  Impl(Net &sim) : n(sim) {
    auto &c = n.cfg;
    window = c.at("window");
    slot = c.at("slot_us");
    limit = c.at("retry_limit");
    overhead = c.at("frame_us");
    if (window < 1 || !slot || limit < 0 || limit > 12 || c.at("clients") < 1 ||
        c.at("aps").empty())
      throw std::invalid_argument("invalid network limits");
    auto node = [&](int id, std::string type) {
      auto &v = nodes[id];
      v.type = type;
      v.process = c.value("process_us", 3);
      v.cap = c.at("queue");
      if (c.contains("processing"))
        v.process = c["processing"].value(std::to_string(id), v.process);
      if (!v.process || v.cap < 1)
        throw std::invalid_argument("processing");
    };
    for (auto &[id, t] : c.at("nodes").items())
      node(std::stoi(id), t);
    auto edge = [this, &c](int a, int b, J opt, int client = -1) {
      if (!nodes.count(a) || !nodes.count(b))
        throw std::invalid_argument("invalid edge");
      auto &l = links[{a, b}];
      l.a = a;
      l.b = b;
      int remote = c.at("wan")[0], gateway = c.at("wan")[1];
      bool wan = (a == remote && b == gateway) || (a == gateway && b == remote);
      l.cap = opt.value(
          "queue",
          c.at(wan ? (a == remote ? "down_queue" : "up_queue") : "queue")
              .get<int>());
      l.mbps =
          opt.value("mbps", c.at(wan ? (a == remote ? "down_mbps" : "up_mbps")
                                     : "lan_mbps")
                                .get<double>());
      l.prop =
          opt.value("prop_us", c.at(wan ? "delay_us" : "prop_us").get<T>());
      l.priority = opt.value("priority", !wan);
      l.loss = opt.value("loss", 0.);
      if (opt.contains("half_channel"))
        l.channel = opt.at("half_channel");
      if (client >= 0) {
        auto r = c.at("radio");
        int ap = a == client ? b : a;
        for (int id : {ap, client})
          if (c.contains("radios") && c["radios"].contains(std::to_string(id)))
            r.update(c["radios"][std::to_string(id)]);
        l.channel = r.at("channel").get<int>() +
                    1000 * int(10 * r.at("band").get<double>());
        if (r.contains("shared_channel"))
          l.channel = r["shared_channel"];
        l.rssi = r.at("power").get<double>() - 32.44 -
                 20 * log10(r.at("band").get<double>() *
                            std::max(1., r.at("distance").get<double>())) -
                 r.at("wall_db").get<double>();
        l.quality = std::clamp((l.rssi + 92) / 37., 0.02, 1.);
        l.mbps = std::min({c.at("wifi_mbps").get<double>(),
                           r.at("nic").get<double>(),
                           c.at("standards")
                               .at(r.at("standard").get<std::string>())
                               .get<double>()}) *
                 l.quality;
        l.loss = std::clamp(
            c.at("interference").get<double>() + (1 - l.quality) * .8, 0., 1.);
      }
      if (!(l.mbps > 0) || l.cap < 1 || l.loss < 0 || l.loss > 1)
        throw std::invalid_argument("invalid link");
      nodes[a].edges.push_back(b);
    };
    for (auto &e : c.at("links")) {
      J opt = e.size() > 2 ? e[2] : J::object();
      edge(e[0], e[1], opt);
      edge(e[1], e[0], opt);
      if (opt.contains("reverse_mbps")) links.at({e[1],e[0]}).mbps=opt.at("reverse_mbps");
    }
    addRadio = edge;
    auto &aps = c.at("aps");
    for (int i = 0; i < c.at("clients").get<int>(); ++i) {
      int id = c.at("first_client").get<int>() + i, ap = aps[i % aps.size()];
      node(id, "Client");
      nodes[id].associated =
          i / int(aps.size()) < c.at("max_clients").get<int>();
      edge(id, ap, J::object(), id);
      edge(ap, id, J::object(), id);
    }
  }
  int next(int a, int dst) {
    if (!routes.count(dst)) {
      auto &r = routes[dst];
      std::queue<int> q;
      q.push(dst);
      r[dst] = dst;
      while (!q.empty()) {
        int x = q.front();
        q.pop();
        for (int y : nodes.at(x).edges)
          if (n.up(y) && !r.count(y)) {
            r[y] = x;
            q.push(y);
          }
      }
    }
    auto &r = routes[dst];
    return r.count(a) ? r.at(a) : -1;
  }
  void drop(F f, int a, std::string reason) {
    ++n.drops;
    n.log("PacketDropped", a, f->h.dst, f->h.id, "dropped", reason);
  }
  bool stale(const F& f) const {
    return n.transferred && (nodes.at(f->h.src).epoch != f->sourceEpoch ||
                             nodes.at(f->h.dst).epoch != f->targetEpoch);
  }
  void visit(int a, F f) {
    auto &h = f->h;
    if (stale(f) || !n.up(a) || !n.up(h.dst))
      return drop(f, a, "unreachable");
    auto &v = nodes.at(a);
    if (v.ready > n.now + v.process * v.cap)
      return drop(f, a, "cpu_overflow");
    v.ready = std::max(n.now, v.ready) + v.process;
    n.after(v.ready - n.now, [this, a, f, epoch = v.epoch] {
      auto &h = f->h;
      if (stale(f) || !n.up(a) || nodes[a].epoch != epoch)
        return drop(f, a, "node_down");
      if (a == h.dst) {
        ++n.received;
        n.bytes += h.bytes;
        nodes[a].in += h.bytes;
        nodes[h.src].out += h.bytes;
        n.log("PacketReceived", h.src, a, h.id, "delivered");
        if (f->done)
          f->done();
        return;
      }
      if (h.ttl-- <= 0) {
        drop(f, a, "ttl");
        if (f->expired)
          f->expired(a);
        return;
      }
      int b = next(a, h.dst);
      if (b < 0)
        return drop(f, a, "no_route");
      auto &l = links.at({a, b});
      if (l.q.size() >= size_t(l.cap)) {
        ++l.lost;
        return drop(f, a, "overflow");
      }
      f->entered = n.now;
      f->tries = 0;
      auto it = l.q.end();
      if (l.priority)
        while (it != l.q.begin() && (*(it - 1))->h.priority < h.priority)
          --it;
      l.q.insert(it, f);
      l.peak = std::max<T>(l.peak, l.q.size());
      n.log("PacketQueued", a, b, h.id, "queued");
      pump(l);
    });
  }
  void pump(Link &l) {
    if (l.busy || l.q.empty())
      return;
    auto f = l.q.front();
    l.q.pop_front();
    l.busy = true;
    contend(l, f);
  }
  void contend(Link &l, F f) {
    if (l.rssi == 0)
      return transmit(l, f);
    T wait = slot * (1 + n.wifi() % (T(window) << f->tries));
    if (stream)
      n.log("Backoff", l.a, l.b, f->h.id, std::to_string(wait));
    n.after(wait, [this, &l, f] {
      auto &c = channels[l.channel];
      if (c.until > n.now && c.start != n.now) {
        n.after(c.until - n.now, [this, &l, f] { contend(l, f); });
        return;
      }
      transmit(l, f);
    });
  }
  void transmit(Link &l, F f) {
    T dur = T(ceil(8. * f->h.bytes / l.mbps)) + (l.rssi != 0 ? overhead : 0);
    f->collision = false;
    if (l.channel >= 0) {
      auto &c = channels[l.channel];
      if (c.until > n.now) {
        if (l.rssi == 0) {
          n.after(c.until - n.now, [this, &l, f] { transmit(l, f); });
          return;
        }
        f->collision = true;
        if (auto peer = c.owner.lock())
          peer->collision = true;
      }
      c.start = n.now;
      c.owner = f;
      c.air += std::max(c.until, n.now + dur) - std::max(c.until, n.now);
      c.until = std::max(c.until, n.now + dur);
    }
    l.air += dur;
    l.delay += n.now - f->entered;
    n.log("TransmissionStarted", l.a, l.b, f->h.id, "sending");
    n.after(dur, [this, &l, f, x = nodes[l.a].epoch, y = nodes[l.b].epoch] {
      n.log("TransmissionCompleted", l.a, l.b, f->h.id, "serialized");
      if (stale(f) || !n.up(l.a) || !n.up(l.b) || nodes[l.a].epoch != x ||
          nodes[l.b].epoch != y)
        drop(f, l.a, "outage");
      else if (f->collision ||
               (l.loss > 0 && n.wifi() / 4294967296. < l.loss)) {
        if (l.rssi != 0 && f->tries++ < limit) {
          ++n.retries;
          n.log("Retransmission", l.a, l.b, f->h.id, "retry",
                f->collision ? "collision" : "interference");
          f->entered = n.now;
          contend(l, f);
          return;
        }
        ++l.lost;
        drop(f, l.a, "link_error");
      } else {
        l.total += f->h.bytes;
        if (n.transferred) n.transferred(l.a,l.b,f->h);
        n.after(l.prop, [this, f, &l, y] {
          if (nodes[l.b].epoch != y)
            drop(f, l.b, "outage");
          else
            visit(l.b, f);
        });
      }
      l.busy = false;
      pump(l);
    });
  }
};
Net::Net(J c, unsigned seed)
    : cfg(std::move(c)), fault(seed ^ 123), wifi(seed ^ 456),
      traffic(seed ^ 789), p(std::make_unique<Impl>(*this)) {}
Net::~Net() = default;
size_t Net::pending() const { return p->heap.size(); }
void Net::roam(int id, int ap) {
  auto &client = p->nodes.at(id);
  auto &target = p->nodes.at(ap);
  if (client.type != "Client" || target.type != "AP" || !client.associated)
    throw std::invalid_argument("association");
  int old = client.edges.front();
  if (old == ap)
    return;
  auto count =
      std::count_if(target.edges.begin(), target.edges.end(), [&](int i) {
        return p->nodes.at(i).type == "Client" && p->nodes.at(i).associated;
      });
  if (count >= cfg.at("max_clients").get<int>())
    throw std::invalid_argument("capacity");
  std::erase(p->nodes.at(old).edges, id);
  client.edges.clear();
  for (auto [a, b] : {std::pair{id, ap}, std::pair{ap, id}}) {
    if (p->links.contains({a, b}))
      p->nodes.at(a).edges.push_back(b);
    else
      p->addRadio(a, b, J::object(), id);
  }
  ++client.epoch;
  p->routes.clear();
}
void Net::cancelClient(int client) { ++generation[client]; }
void Net::clientTask(int client, Fn fn) {
  struct Restore {
    int &scope;
    int previous;
    ~Restore() { scope = previous; }
  } restore{activeClient, activeClient};
  activeClient = client;
  fn();
}
Fn Net::guarded(Fn fn) {
  if (activeClient < 0 || !fn)
    return fn;
  return [this, id = activeClient, g = generation[activeClient],
          fn = std::move(fn)] {
    if (generation.at(id) == g)
      clientTask(id, fn);
  };
}
void Net::after(T d, Fn f) {
  if (d > UINT64_MAX - now)
    throw std::overflow_error("clock");
  p->heap.push({now + d, ++p->serial, guarded(std::move(f))});
}
void Net::run(T t) {
  if (t < now)
    throw std::invalid_argument("time reversal");
  while (!paused && !p->heap.empty() && p->heap.top().time <= t) {
    auto e = p->heap.top();
    p->heap.pop();
    now = e.time;
    ++events;
    e.cb();
  }
  if (!paused)
    now = t;
}
void Net::trace(std::ostream *out) { p->stream = out; }
void Net::log(std::string type, int a, int b, T id, std::string change,
              std::string reason) {
  ++p->index;
  if (p->stream)
    *p->stream << J{{"id", p->index},     {"us", now},       {"type", type},
                    {"src", a},           {"dst", b},        {"packet", id},
                    {"mutation", change}, {"reason", reason}}
                      .dump()
               << '\n';
}
bool Net::up(int id) const {
  auto it = p->nodes.find(id);
  if (it == p->nodes.end())
    return false;
  auto &v = it->second;
  return v.associated && v.faults.empty() &&
         (v.type != "Client" || p->nodes.at(v.edges.front()).faults.empty());
}
void Net::send(int a, int b, int size, std::string proto, Fn done, int priority,
               int ttl, T conn, T seq, std::function<void(int)> expired) {
  if (size <= 0)
    throw std::invalid_argument("size");
  Packet h{++sent, conn, now, seq, a, b, size, priority, ttl, proto};
  if (p->stream)
    log("PacketCreated", a, b, sent,
        J{{"protocol", proto},
          {"bytes", size},
          {"connection", conn},
          {"sequence", seq},
          {"priority", priority},
          {"ttl", ttl}}
            .dump());
  else
    ++p->index;
  // Invalidate application continuations only. Shared link pumps must keep
  // running.
  done = guarded(std::move(done));
  clientTask(-1, [&] {
    auto frame = std::make_shared<Frame>(Frame{h, done, expired});
    if (transferred && p->nodes.contains(a) && p->nodes.contains(b)) {
      frame->sourceEpoch = p->nodes.at(a).epoch;
      frame->targetEpoch = p->nodes.at(b).epoch;
    }
    p->visit(a, frame);
  });
}
void Net::outage(int id, T duration, std::string cause) {
  auto &v = p->nodes.at(id);
  if (!v.faults.insert(cause).second)
    return;
  ++v.epoch;
  p->routes.clear();
  auto record = [this, id, cause](std::string state) {
    p->history.push_back(
        {{"us", now}, {"node", id}, {"cause", cause}, {"state", state}});
    log("Fault", id, id, 0, state, cause);
  };
  record("OUTAGE");
  after(duration, [this, id, cause, record] {
    record("RECONNECTING");
    after(cfg.at("reconnect_us"), [this, id, cause, record] {
      auto &v = p->nodes.at(id);
      v.faults.erase(cause);
      p->routes.clear();
      record(v.faults.empty() ? "NORMAL" : "OUTAGE");
    });
  });
}
J Net::report() const {
  J r = {{"us", now},          {"events", events},
         {"sent", sent},       {"received", received},
         {"drops", drops},     {"bytes", bytes},
         {"retries", retries}, {"faults", p->history}};
  for (auto &[id, v] : p->nodes)
    r["nodes"].push_back(
        {{"id", id},
         {"type", v.type},
         {"role",
          cfg.value("roles", J::object())
              .value(std::to_string(id),
                     v.type == "Client" ? "student" : "infrastructure")},
         {"up", up(id)},
         {"rx", v.in},
         {"tx", v.out},
         {"faults", v.faults}});
  for (auto &[k, l] : p->links)
    r["links"].push_back({{"src", l.a},
                          {"dst", l.b},
                          {"mbps", l.mbps},
                          {"bytes", l.total},
                          {"queue", l.q.size()},
                          {"peak_queue", l.peak},
                          {"queue_us", l.delay},
                          {"lost", l.lost},
                          {"utilization", double(l.air) / std::max<T>(1, now)},
                          {"rssi", l.rssi},
                          {"quality", l.quality},
                          {"error", l.loss},
                          {"channel", l.channel}});
  for (auto &[id, c] : p->channels)
    r["channels"].push_back(
        {{"id", id},
         {"air_us", c.air},
         {"utilization", double(c.air) / std::max<T>(1, now)}});
  return r;
}
