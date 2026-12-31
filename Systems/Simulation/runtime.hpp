#pragma once
#include "grid.hpp"
#include <apps.hpp>
#include <deque>
#include <diag.hpp>
#include <faults.hpp>
using Tick = T;
template <class Tag> struct EntityId {
  Str value;
  auto operator<=>(const EntityId &) const = default;
};
using DeviceId = EntityId<struct DeviceTag>;
using PortId = EntityId<struct PortTag>;
using CableId = EntityId<struct CableTag>;
using StripId = EntityId<struct StripTag>;
using CircuitId = EntityId<struct CircuitTag>;
using ClientId = EntityId<struct ClientTag>;
struct Result {
  bool accepted;
  Str reason_code;
};
class Runtime {
  Grid grid;
  Net net;
  J profile = profiles();
  Apps apps;
  std::mt19937 risk;
  T fraction = 0, seq = 0, window;
  J events = J::array(), power;
  std::map<Str, Str> overloadCause;
  std::set<Str> seen, retired, tripped;
  std::map<Str, T> deadline, resetAt;
  struct Sample {
    T time, elapsed;
    int bytes;
    bool ok, probe;
  };
  struct Client {
    int node, ap;
    bool enabled = true, ready = true, connected = false;
    T generation = 0;
    std::set<Str> pending;
    std::deque<Sample> samples;
  };
  std::map<Str, Client> clients;
  std::map<Str,int> campus;
  std::map<int,Str> mobile;
  void emit(Str type, Str id, Str cause, J data = J::object()) {
    ++seq;
    events.push_back({{"event_id", seq},
                      {"sequence", seq},
                      {"at_us", net.now},
                      {"type", type},
                      {"entity_id", id},
                      {"cause_id", cause},
                      {"payload", data},
                      {"schema_version", 1}});
  }
  void supply(Str cause) {
    auto next = grid.power(tripped);
    for (auto &[id, v] : next["devices"].items())
      if (power["devices"][id] != v)
        emit("SupplyChanged", id, cause, v);
    for (auto &[id, v] : next["load"].items())
      if (power["load"][id] != v)
        emit("LoadChanged", id, cause, {{"watts", v}});
    power = next;
    for (auto &[id, c] : grid.scene["circuits"].items()) {
      if (power["load"][id] <= c["limit"]) {
        deadline.erase(id);
        continue;
      }
      if (deadline.contains(id))
        continue;
      T wait = tick(c["dwell"]), end = net.now + wait;
      deadline[id] = end;
      overloadCause[id] = cause;
      net.after(wait, [this, id, end, cause] {
        if (!deadline.contains(id) || deadline.at(id) != end ||
            overloadCause.at(id) != cause)
          return;
        tripped.insert(id);
        resetAt[id] = net.now + tick(grid.scene["circuits"][id]["cooldown"]);
        emit("CircuitTripped", id, cause);
        supply(cause);
      });
    }
  }
  void links(Str cause) {
    for (auto &[id, c] : clients) {
      bool up = c.enabled && c.ready && net.up(c.node);
      if (c.connected != up) {
        c.connected = up;
        emit("ConnectionChanged", id, cause, {{"connected", up}, {"ap", c.ap}});
      }
    }
  }
  J sample(const Client &c) const {
    T completed = 0;
    T sum = 0, ok = 0, total = 0, bytes = 0;
    for (auto &s : c.samples)
      if (net.now - s.time < window) {
        if (!s.probe) {
          ++completed;
          if (s.ok)
            bytes += s.bytes;
          continue;
        }
        ++total;
        if (s.ok) {
          ++ok;
          sum += s.elapsed;
        }
      }
    return {{"client_id", c.node},
            {"ap", c.ap},
            {"connected", c.connected},
            {"enabled", c.enabled},
            {"window_us", window},
            {"rtt_us", ok ? J(double(sum) / ok) : J(nullptr)},
            {"loss", total ? J(1. - double(ok) / total) : J(nullptr)},
            {"bps", completed ? J(bytes * 8e6 / window) : J(nullptr)},
            {"samples", total},
            {"pending", c.pending.size()}};
  }
  void fault(int node, T duration, Str cause) {
    net.outage(node, duration, cause);
    links(cause);
    // Net schedules recovery from its own end-of-outage callback.
    net.after(duration, [this, cause] {
      net.after(net.cfg.at("reconnect_us"), [this, cause] { links(cause); });
    });
  }
  void network(Str type, const J &p, Str cause) {
    if (type == "Fault") {
      auto node = tick(p.at("node")), duration = tick(p.at("duration_us"));
      check(node <= INT_MAX && duration <= 1000000000000ULL, "range");
      fault(int(node), duration, cause);
      return;
    }
    auto id = key(p.at("device_id"));
    auto &c = clients.at(id);
    if (type == "SelectNetworkPath") {
      int ap = p.at("ap").get<int>();
      if (!ap) ap = campus.at(id);
      else check(mobile.contains(ap) && c.enabled, "mobile");
      if (ap == c.ap) return;
      net.roam(c.node,ap);
      net.cancelClient(c.node);
      apps.release(c.node);
      for (auto &task : c.pending)
        emit("RequestFinished",id,task,{{"ok",false},{"reason","cancelled"}});
      c.pending.clear();
      c.samples.clear();
      c.ap=ap;
      emit("NetworkPathChanged",id,cause,{{"ap",ap}});
      fault(c.node,0,cause);
      return;
    }
    if (type == "Roam") {
      auto ap = tick(p.at("ap"));
      check(ap <= INT_MAX && c.enabled, "ap");
      check(!mobile.contains(int(ap)) && !mobile.contains(c.ap), "mobile");
      if (int(ap) == c.ap)
        return;
      net.roam(c.node, int(ap));
      campus[id]=int(ap);
      c.ap = int(ap);
      fault(c.node, 0, cause);
      return;
    }
    if (type == "SetClientEnabled") {
      bool on = p.at("enabled").get<bool>();
      if (on == c.enabled)
        return;
      c.enabled = on;
      c.ready = false;
      ++c.generation;
      if (!on) {
        net.cancelClient(c.node);
        apps.release(c.node);
        for (auto &task : c.pending)
          emit("RequestFinished", id, task,
               {{"ok", false}, {"reason", "cancelled"}});
        c.pending.clear();
        links(cause);
      } else
        net.after(net.cfg.at("reconnect_us"),
                  [this, id, g = c.generation, cause] {
                    auto &cl = clients.at(id);
                    if (g == cl.generation) {
                      cl.ready = true;
                      links(cause);
                    }
                  });
      return;
    }
    check(c.connected, "offline");
    auto name = key(p.at("profile"));
    auto &app = profile.at("applications").at(name);
    check(app.at("protocol") != "offline", "no_traffic");
    int bytes = app.at("download").get<int>();
    c.pending.insert(cause);
    net.clientTask(c.node, [&] {
      probeAsync(net, c.node, [this, id, cause, start = net.now](bool ok) {
        auto &cl = clients.at(id);
        auto &q = cl.samples;
        while (!q.empty() && net.now - q.front().time >= window)
          q.pop_front();
        q.push_back({net.now, net.now - start, 0, ok, true});
        emit("NetworkSample", id, cause, sample(cl));
      });
      apps.request(
          c.node, name, [this, id, cause, start = net.now, bytes](bool ok) {
            auto &cl = clients.at(id);
            cl.pending.erase(cause);
            auto &q = cl.samples;
            while (!q.empty() && net.now - q.front().time >= window)
              q.pop_front();
            q.push_back({net.now, net.now - start, bytes, ok, false});
            emit("NetworkSample", id, cause, sample(cl));
            emit("RequestFinished", id, cause,
                 {{"ok", ok}, {"reason", ok ? "completed" : "failed"}});
          });
    });
  }
  void cable(Str type, const J &p, Str cause) {
    auto id = key(p.at("cable_id"));
    Grid candidate = grid;
    auto &all = candidate.scene["cables"];
    Str event = "CableRouteChanged";
    if (type == "PlaceCable") {
      check(!all.contains(id) && !retired.contains(id), "duplicate_cable");
      all[id] = {{"owner_id", key(p.at("owner_id"))},
                 {"length_m", number(p.at("length_m"))},
                 {"type", key(p.at("type"))},
                 {"endpoints", J::array({nullptr, nullptr})},
                 {"path_points", J::array()}};
    } else {
      auto &c = all.at(id);
      if (type == "RemoveCable") {
        all.erase(id);
        event = "CableRemoved";
      } else if (type == "RouteCable")
        c["path_points"] = p.at("path_points");
      else {
        auto end = tick(p.at("end"));
        check(end < 2, "end");
        auto &slot = c["endpoints"].at(end);
        if (type == "ConnectPort") {
          check(slot.is_null(), "occupied");
          slot = key(p.at("port_id"));
          event = "CableConnected";
        } else {
          check(!slot.is_null(), "open");
          slot = nullptr;
          event = "CableDisconnected";
        }
      }
    }
    candidate.rebuild();
    auto old = grid.scene["cables"];
    grid = std::move(candidate);
    auto &current = grid.scene["cables"];
    if (type == "RemoveCable") {
      retired.insert(id);
      if (old.at(id)["status"] == "connected")
        emit("CableDisconnected", id, cause);
    }
    emit(event, id, cause, current.contains(id) ? current.at(id) : J::object());
    for (auto &[k, c] : current.items()) {
      if (old[k]["risk"] != c["risk"])
        emit("TripRiskChanged", k, cause, {{"risk", c["risk"]}});
      if ((old[k]["entangled"] == true) != c["entangled"])
        emit(c["entangled"] == true ? "CableEntangled" : "CableUntangled", k,
             cause);
    }
    supply(cause);
  }
  void execute(Str type, const J &p, Str cause) {
    auto &s = grid.scene;
    if (type == "SetPowerDemand") {
      auto id = key(p.at("device_id"));
      s["devices"].at(id) = number(p.at("watts"));
    } else if (type == "SetStripEnabled") {
      auto id = key(p.at("strip_id"));
      s["strips"].at(id)["enabled"] = p.at("enabled").get<bool>();
      emit("StripChanged", id, cause, p);
    } else if (type == "ResetCircuit") {
      auto id = key(p.at("circuit_id"));
      check(tripped.contains(id), "not_tripped");
      check(net.now >= resetAt.at(id), "cooldown");
      tripped.erase(id);
      resetAt.erase(id);
      emit("CircuitRestored", id, cause);
    } else if (type == "ActorTraversedZone") {
      auto zone = key(p.at("zone_id"));
      check(s.at("zones").contains(zone), "zone");
      for (auto &[id, c] : s["cables"].items())
        for (auto &z : c["visible_zones"])
          if (z == zone && risk() / 4294967296. < number(c["risk"]))
            emit("AbstractTripIncident", id, cause, p);
      return;
    } else if (type == "SelectNetworkPath" || type == "Roam" || type == "SetClientEnabled" ||
               type == "RequestTraffic" || type == "Fault")
      return network(type, p, cause);
    else
      return cable(type, p, cause);
    supply(cause);
  }

public:
  Runtime(J scene, unsigned seed, J cfg = config())
      : grid(std::move(scene)), net(cfg, seed), apps(net, profile),
        risk(seed ^ 0x43abe), window(tick(grid.scene["window_us"])) {
    int i = 0;
    for (auto &[id, v] : grid.scene["devices"].items()) {
      check(i < cfg.at("clients").get<int>(), "pool");
      clients.emplace(
          id, Client{cfg.at("first_client").get<int>() + i,
                     cfg.at("aps").at(i % cfg.at("aps").size()).get<int>()});
      ++i;
    }
    for (auto &[id,c] : clients) campus[id]=c.ap;
    if (cfg.contains("mobile")) {
      for (auto &[ap,id] : cfg.at("mobile").items()) mobile.emplace(std::stoi(ap),id.get<Str>());
      net.transferred=[this,server=cfg.at("server").get<int>()](int a,int b,const Packet &h){
        bool tx=b==server;
        int ap=tx?a:b;
        if ((!tx && a!=server) || !mobile.contains(ap)) return;
        auto phone=mobile.at(ap);
        auto endpoint=tx?h.src:h.dst;
        auto transfer=std::to_string(h.id)+"/"+std::to_string(ap);
        emit("CellularTransfer",phone,transfer,{{"transfer_id",transfer},
             {"bytes",h.bytes},{"direction",tx?"tx":"rx"},
             {"shared",endpoint!=clients.at(phone).node},{"client_node",endpoint}});
      };
    }
    supply("init");
    links("init");
    for (auto &[id, c] : grid.scene["cables"].items()) {
      if (c["entangled"] == true)
        emit("CableEntangled", id, "init");
      if (c["risk"] > 0)
        emit("TripRiskChanged", id, "init", {{"risk", c["risk"]}});
    }
  }
  Result submit(J cmd) {
    try {
      auto id = key(cmd.at("command_id")), type = key(cmd.at("type")),
           actor = key(cmd.at("actor_id"));
      auto t = tick(cmd.at("at_us"));
      static const std::set<Str> types = {"SetPowerDemand",
                                          "SetStripEnabled",
                                          "ResetCircuit",
                                          "PlaceCable",
                                          "RouteCable",
                                          "ConnectPort",
                                          "DisconnectPort",
                                          "RemoveCable",
                                          "ActorTraversedZone",
                                          "SetClientEnabled",
                                          "RequestTraffic",
                                          "Fault",
                                          "SelectNetworkPath", "Roam"};
      check(types.contains(type), "type");
      check(t >= net.now && t <= UINT64_MAX / 2, "time");
      check(cmd.at("payload").is_object(), "payload");
      check(seen.insert(id).second, "duplicate");
      net.after(t - net.now, [this, id, type, actor, p = cmd.at("payload")] {
        Str reason = "OK";
        try {
          execute(type, p, id);
        } catch (const std::invalid_argument &e) {
          reason = e.what();
        } catch (const std::out_of_range &) {
          reason = "id";
        } catch (const J::exception &) {
          reason = "payload_or_id";
        }
        emit("CommandFinished", actor, id,
             {{"accepted", reason == "OK"}, {"reason_code", reason}});
      });
      return {true, "queued"};
    } catch (const std::exception &e) {
      return {false, e.what()};
    }
  }
  void advance_wall(T elapsed, unsigned permille = 1000) {
    check(permille > 0 && permille <= 10000 && elapsed <= UINT64_MAX / 20000,
          "speed");
    if (net.paused)
      return;
    T scaled = elapsed * permille + fraction;
    advance_to(net.now + scaled / 1000);
    fraction = scaled % 1000;
  }
  void pause(bool value) { net.paused = value; }
  void advance_to(T t) {
    check(t <= UINT64_MAX / 2, "time");
    net.run(t);
  }
  J drain_events() {
    J result = J::array();
    result.swap(events);
    return result;
  }
  J snapshot() const {
    J network = J::object();
    for (auto &[id, c] : clients)
      network[id] = sample(c);
    auto state = power;
    for (auto &[id, c] : grid.scene.at("circuits").items()) {
      T dwell = tick(c.at("dwell"));
      state["overload_us"][id] =
          deadline.contains(id) ? dwell - (deadline.at(id) - net.now) : 0;
    }
    state["trip_at_us"] = deadline;
    state["reset_after_us"] = resetAt;
    return {{"schema_version", 1},
            {"sim_time_us", net.now},
            {"power", state},
            {"cables", grid.scene.at("cables")},
            {"network", network},
            {"pending_event_summary", {{"count", net.pending()}}}};
  }
  J debug() const {
    return {
        {"net", net.report()}, {"apps", apps.report()}, {"state", snapshot()}};
  }
};
