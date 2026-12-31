#include "mock.hpp"
#include "runtime.hpp"
#include <fstream>
#include <iostream>
#define VERIFY(x)                                                              \
  do {                                                                         \
    if (!(x))                                                                  \
      throw std::runtime_error(std::to_string(__LINE__) + " " #x);             \
  } while (false)
J room() { return J::parse(std::ifstream(ROOM)); }
J cmd(Str id, T t, Str type, J p) {
  return {{"command_id", id},
          {"actor_id", "test"},
          {"at_us", t},
          {"type", type},
          {"payload", p}};
}
bool has(const J &events, Str name, Str cause = "") {
  for (auto &e : events)
    if (e.at("type") == name && (cause.empty() || e.at("cause_id") == cause))
      return true;
  return false;
}
struct Test : Runtime {
  Test(J s = room()) : Runtime(s, 42) { drain_events(); }
  J run(Str id, T t, Str type, J payload, bool ok = true) {
    VERIFY(submit(cmd(id, t, type, payload)).accepted);
    advance_to(t);
    auto es = drain_events();
    for (auto &e : es)
      if (e["type"] == "CommandFinished" && e["cause_id"] == id) {
        VERIFY(e["payload"]["accepted"] == ok);
        return es;
      }
    throw std::runtime_error("missing result");
  }
};
J unplug = {{"cable_id", "c0"}, {"end", 0}};
J plug = {{"cable_id", "c0"}, {"end", 0}, {"port_id", "wall1"}};
J traffic = {{"device_id", "d1"}, {"profile", "online_game"}};
J replay() {
  Test r;
  r.run("q", 0, "RequestTraffic", traffic);
  r.submit(cmd("walk", 100, "ActorTraversedZone", {{"zone_id", "aisle"}}));
  r.submit(cmd("off", 100, "DisconnectPort", unplug));
  r.advance_to(500000);
  return J::array({r.drain_events(), r.snapshot()});
}
int main(int argc, char **argv) try {
  Test r;
  if (argc > 1 && Str(argv[1]) == "routes") {
    auto cables = r.snapshot()["cables"];
    for (auto &[id, c] : cables.items()) {
      std::cout << id << " " << c.at("status") << " " << c.at("nodes") << " "
                << c.at("used_m") << "m risk=" << c.at("risk")
                << " entangled=" << c.at("entangled") << "\n";
    }
    return 0;
  }
  if (argc > 1) {
    std::cout << r.debug().dump(2);
    return 0;
  }
  auto p = r.snapshot()["power"];
  VERIFY(p["load"]["grid"] == 150 && p["load"]["a"] == 110 &&
         p["load"]["b"] == 40);
  for (auto &d : p["devices"])
    VERIFY(d["available"] == true && d["demand_w"] == d["delivered_w"]);
  std::cout << "A01 supply\n";
  auto es = r.run("pull", 1, "DisconnectPort", unplug);
  VERIFY(es.front()["type"] == "CableDisconnected" &&
         has(es, "SupplyChanged", "pull"));
  p = r.snapshot()["power"];
  VERIFY(p["load"]["grid"] == 40 && p["devices"]["d3"]["available"] == true);
  r.run("back", 2, "ConnectPort", plug);
  std::cout << "A02 branch isolation\n";
  r.run("load", 3, "SetPowerDemand", {{"device_id", "d3"}, {"watts", 120}});
  r.advance_to(200002);
  VERIFY(r.snapshot()["power"]["overload_us"]["grid"] == 199999);
  VERIFY(r.snapshot()["power"]["tripped"].empty());
  r.advance_to(200003);
  VERIFY(has(r.drain_events(), "CircuitTripped", "load"));
  J reset = {{"circuit_id", "grid"}};
  r.run("early", 200004, "ResetCircuit", reset, false);
  r.run("less", 300000, "SetPowerDemand", {{"device_id", "d3"}, {"watts", 40}});
  VERIFY(has(r.run("reset", 500003, "ResetCircuit", reset), "CircuitRestored"));
  VERIFY(r.snapshot()["power"]["load"]["grid"] == 150);
  std::cout << "A03 dwell and cooldown\n";
  Test lifecycle;
  J place = {{"cable_id", "new"},
             {"owner_id", "room"},
             {"type", "power"},
             {"length_m", 5}};
  lifecycle.run("new", 0, "PlaceCable", place);
  lifecycle.run(
      "route", 0, "RouteCable",
      {{"cable_id", "new"}, {"path_points", J::array({J{1, 1}, J{4, 1}})}});
  VERIFY(lifecycle.snapshot()["cables"]["new"]["risk"] == 1);
  lifecycle.run("remove", 0, "RemoveCable", {{"cable_id", "new"}});
  lifecycle.run("reuse", 0, "PlaceCable", place, false);
  lifecycle.run("negative", 0, "SetPowerDemand",
                {{"device_id", "d1"}, {"watts", -5}}, false);
  Test a;
  a.run("pull", 0, "DisconnectPort", unplug);
  auto before = a.snapshot();
  for (Str port : {"wall2", "a1", "p1", "missing"}) {
    auto q = plug;
    q["port_id"] = port;
    a.run(port, 0, "ConnectPort", q, false);
    VERIFY(a.snapshot() == before);
  }
  a.run("cycle", 0, "ConnectPort",
        {{"cable_id", "c0"}, {"end", 0}, {"port_id", "b2"}});
  a.run("free", 0, "DisconnectPort", {{"cable_id", "c1"}, {"end", 0}});
  a.run("freeA", 0, "DisconnectPort", {{"cable_id", "c2"}, {"end", 0}});
  before = a.snapshot();
  a.run("loop", 0, "ConnectPort",
        {{"cable_id", "c1"}, {"end", 0}, {"port_id", "a1"}}, false);
  for (int x : {8, 100})
    a.run(std::to_string(x), 0, "RouteCable",
          {{"cable_id", "c3"}, {"path_points", J::array({J{x, 1}})}}, false);
  VERIFY(before == a.snapshot());
  std::cout << "A04 atomic invalid routes\n";
  auto scene = room();
  scene["entangle"] = false;
  Test b(scene);
  auto c = b.snapshot()["cables"]["c2"];
  VERIFY(c["crossing"] == true && c["entangled"] == false && c["risk"] == 1);
  VERIFY(r.snapshot()["cables"]["c2"]["entangled"] == true);
  VERIFY(has(b.run("walk", 0, "ActorTraversedZone", {{"zone_id", "aisle"}}),
             "AbstractTripIncident"));
  std::cout << "A05 crossing, entanglement and risk\n";
  auto latency = [](int count, int nic) {
    auto cfg = config();
    cfg["interference"] = 0;
    cfg["radios"]["100"]["nic"] = nic;
    Net n(cfg, 12);
    T time = 0;
    for (int i = 0; i < count; ++i)
      n.send(100, 9, 1200, "load", [&] { time = n.now; });
    n.run(1000000);
    VERIFY(time > 0);
    T busy = time;
    n.send(100, 9, 1200, "probe", [&] { time = n.now; });
    n.run(2000000);
    VERIFY(time > 1000000);
    if (count > 1)
      VERIFY(time - 1000000 < busy);
    return busy;
  };
  VERIFY(latency(25, 433) > latency(1, 433));
  VERIFY(latency(1, 1) > latency(1, 433));
  std::cout << "A06 contention, recovery and NIC\n";
  Test n;
  n.run("ap", 0, "Fault", {{"node", 10}, {"duration_us", 100}});
  auto links = n.snapshot()["network"];
  VERIFY(links["d1"]["connected"] == false && links["d2"]["connected"] == true);
  n.advance_to(100100);
  VERIFY(n.snapshot()["network"]["d1"]["connected"] == true);
  n.run("move", 100100, "Roam", {{"device_id", "d1"}, {"ap", 11}});
  VERIFY(n.snapshot()["network"]["d1"]["connected"] == false);
  n.run("handover", 100101, "RequestTraffic", traffic, false);
  n.advance_to(200100);
  VERIFY(n.snapshot()["network"]["d1"]["connected"] == true);
  for (int node : {2, 7, 8}) {
    Net net(config(), 42);
    Apps apps(net, profiles());
    net.outage(node, 1000000, "fault");
    bool lan = false, wan = false, dns = false, lease = false;
    net.send(100, 9, 90, "lan", [&] { lan = true; });
    net.send(100, 1, 90, "wan", [&] { wan = true; });
    apps.lease(100, [&](bool ok) { lease = ok; });
    apps.resolve(101, [&](bool ok) { dns = ok; });
    net.run(800000);
    VERIFY(lan && wan == (node != 2) && lease == (node != 8) &&
           dns == (node != 7));
    net.run(1100000);
    VERIFY(net.up(node));
  }
  std::cout << "A07 isolated faults and roaming\n";
  n.run("download", 200101, "RequestTraffic",
        {{"device_id", "d1"}, {"profile", "download"}});
  es = n.run("disable", 240101, "SetClientEnabled",
             {{"device_id", "d1"}, {"enabled", false}});
  VERIFY(has(es, "RequestFinished", "download"));
  auto sent = n.debug()["net"]["sent"];
  n.advance_to(40000000);
  VERIFY(sent == n.debug()["net"]["sent"] &&
         !has(n.drain_events(), "RequestFinished"));
  n.run("offline", 40000000, "RequestTraffic", traffic, false);
  n.run("on", 40000000, "SetClientEnabled",
        {{"device_id", "d1"}, {"enabled", true}});
  n.advance_to(40100000);
  VERIFY(n.snapshot()["network"]["d1"]["connected"] == true);
  std::cout << "A08 cancellation\n";
  Test clock;
  clock.pause(true);
  clock.advance_to(50000);
  VERIFY(clock.snapshot()["sim_time_us"] == 0);
  clock.pause(false);
  clock.advance_wall(25000, 2000);
  VERIFY(clock.snapshot()["sim_time_us"] == 50000);
  bool rejected = false;
  try {
    clock.advance_to(1);
  } catch (const std::invalid_argument &) {
    rejected = true;
  }
  VERIFY(rejected);
  auto request = cmd("x", 50000, "DisconnectPort", unplug);
  VERIFY(clock.submit(request).accepted && !clock.submit(request).accepted);
  VERIFY(clock.submit(cmd("y", 50000, "ConnectPort", plug)).accepted);
  clock.advance_to(50000);
  VERIFY(clock.snapshot()["power"]["load"]["grid"] == 150);
  std::cout << "A09 time and FIFO\n";
  VERIFY(replay() == replay());
  std::cout << "A10 replay\n";
  Test outage;
  outage.run("isp", 0, "Fault", {{"node", 2}, {"duration_us", 1000000}});
  outage.run("ping", 1, "RequestTraffic", traffic);
  outage.advance_to(2);
  VERIFY(outage.snapshot()["sim_time_us"] == 2);
  outage.advance_to(900000);
  auto missing = outage.snapshot()["network"]["d1"];
  VERIFY(missing["rtt_us"].is_null() && missing["loss"] == 1);
  outage.advance_to(6000000);
  VERIFY(outage.snapshot()["network"]["d1"]["loss"].is_null());
  Test m;
  MockDevice d{"d1"};
  auto route = [&](J batch, T t) {
    bool found = false;
    for (auto &e : batch) {
      auto q = d.react(e);
      if (!q.is_null()) {
        VERIFY(m.submit(q).accepted);
        found = true;
      }
    }
    VERIFY(found);
    m.advance_to(t);
  };
  VERIFY(m.submit(d.demand(0, 55)).accepted);
  m.advance_to(0);
  route(m.drain_events(), 0);
  VERIFY(m.snapshot()["network"]["d1"]["rtt_us"].is_null());
  m.run("req", 1, "RequestTraffic", traffic);
  m.advance_to(500000);
  VERIFY(has(m.drain_events(), "NetworkSample", "req") &&
         m.snapshot()["network"]["d1"]["rtt_us"] > 0);
  route(m.run("pull", 500000, "DisconnectPort", unplug), 500000);
  VERIFY(m.snapshot()["network"]["d1"]["connected"] == false);
  route(m.run("plug", 500001, "ConnectPort", plug), 500001);
  m.advance_to(600001);
  VERIFY(m.snapshot()["network"]["d1"]["connected"] == true);
  std::cout << "A11 mock device\n";
  m.run("switch", 600001, "SetStripEnabled",
        {{"strip_id", "a"}, {"enabled", false}});
  VERIFY(m.snapshot()["power"]["devices"]["d1"]["reason"] == "strip_off");
  std::cout << "A12 prototype switch; run network suite separately\n";
}

catch (const std::exception &e) {
  std::cerr << e.what();
  return 1;
}
