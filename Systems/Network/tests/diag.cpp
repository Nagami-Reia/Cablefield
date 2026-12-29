#include "diag.hpp"
#include <catch.hpp>
J config();

TEST_CASE("ICMP round trip, outage and recovery share the simulation clock") {
  auto cfg = config();
  cfg["interference"] = 0.0;
  Net n(cfg, 42);
  auto idle = ping(n);
  REQUIRE(idle["received"].get<int>() > 0);
  REQUIRE(idle["rtt_ms"].get<double>() >=
          2.0 * cfg["delay_us"].get<double>() / 1000);
  n.outage(10, 1500000, "AP unavailable");
  auto lost = ping(n);
  REQUIRE(lost["loss"] == 1.0);
  REQUIRE(lost["rtt_ms"].is_null());
  n.run(n.now + 1000000);
  REQUIRE(ping(n)["received"].get<int>() > 0);
}

TEST_CASE("traceroute receives actual intermediate ICMP replies") {
  auto cfg = config();
  cfg["interference"] = 0.0;
  Net n(cfg, 33);
  auto trace = traceroute(n);
  REQUIRE(trace["reached"].get<bool>());
  REQUIRE(trace["hops"].size() >= 3);
  REQUIRE(trace["hops"].front()["node"] == 10);
  REQUIRE(trace["hops"].back()["node"] == 1);
}

TEST_CASE(
    "J speedtest measures delivered bytes and responds to competing traffic") {
  auto cfg = config();
  cfg["interference"] = 0.0;
  cfg["diagnostics"]["probes"] = 5;
  Net free(cfg, 9), busy(cfg, 9);
  auto a = speedtest(free);
  for (T t = 0; t < 3000000; t += 320)
    busy.after(t, [&busy] { busy.send(1, 101, 1500, "download"); });
  auto b = speedtest(busy);
  REQUIRE(a["download"]["mbps"].get<double>() > 0);
  REQUIRE(a["upload"]["mbps"].get<double>() > 0);
  REQUIRE(a["download"]["mbps"].get<double>() >
          b["download"]["mbps"].get<double>());
  REQUIRE(a["download"]["rtt_ms"].get<double>() >
          a["idle"]["rtt_ms"].get<double>());
  REQUIRE(a["download"]["mbps"].get<double>() ==
          Approx(8.0 * a["download"]["payload_bytes"].get<T>() /
                 a["download"]["window_us"].get<T>()));
}
