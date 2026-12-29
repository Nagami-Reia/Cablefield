#include "diag.hpp"
#include "faults.hpp"
#include <catch.hpp>
#include <sstream>
TEST_CASE("clock: stable ties, pause and resume, constant-step caller") {
  Net n(config(), 1);
  std::string order;
  n.after(50, [&] {
    order += "a";
    n.paused = true;
  });
  n.after(50, [&] { order += "b"; });
  n.run(100);
  REQUIRE(n.now == 50);
  REQUIRE(order == "a");
  n.paused = false;
  n.run(100);
  REQUIRE(order == "ab");
  REQUIRE_THROWS(n.run(0));
}
TEST_CASE("A I: packet lifecycle and independent streams") {
  Net a(config(), 1), b(config(), 1);
  std::ostringstream x, y;
  a.trace(&x);
  b.trace(&y);
  b.traffic();
  b.fault();
  for (Net *n : {&a, &b}) {
    n->send(100, 1, 1000, "UDP");
    n->run(20000);
    REQUIRE(n->received == 1);
    REQUIRE(n->bytes == 1000);
    REQUIRE_THROWS(n->send(1, 100, 0, "UDP"));
  }
  REQUIRE(x.str() == y.str());
  REQUIRE(x.str().find("PacketQueued") != std::string::npos);
  REQUIRE(a.report() == b.report());
}
TEST_CASE("B: 20 simultaneous uploads serialize on the shared bottleneck") {
  J c = config();
  c["up_mbps"] = 1;
  c["up_queue"] = 5;
  Net n(c, 42);
  for (int i = 0; i < 20; ++i)
    n.send(100 + i, 1, 1000, "UDP");
  n.run(40000);
  REQUIRE(n.received <= 5);
  REQUIRE(n.drops > 0);
  n.run(500000);
  REQUIRE(n.received + n.drops == 20);
}
TEST_CASE(
    "C: download raises another client's latency, traffic relief lowers it") {
  auto c = config();
  c["down_mbps"] = 10;
  c["interference"] = 0;
  Net n(c, 42);
  double idle = ping(n)["rtt_ms"];
  for (int i = 0; i < 1100; ++i)
    n.after(i * 900, [&] { n.send(1, 101, 1400, "file"); });
  double loaded = ping(n)["rtt_ms"];
  double restored = ping(n)["rtt_ms"];
  REQUIRE(loaded > idle + 10);
  REQUIRE(restored < loaded / 2);
}
TEST_CASE("D: radio retries consume airtime and lower throughput") {
  auto c = config();
  c["interference"] = 0;
  Net a(c, 2);
  c["interference"] = 0.65;
  Net b(c, 2);
  for (auto n : {&a, &b}) {
    for (int i = 0; i < 2000; ++i)
      n->after(i * 110, [n] { n->send(100, 1, 900, "UDP"); });
    n->run(300000);
  }
  REQUIRE(b.retries > a.retries);
  REQUIRE(b.bytes < a.bytes);
}
TEST_CASE("E H: overlapping AP outages, dedup and association limits") {
  auto c = config();
  c["max_clients"] = 1;
  Net n(c, 2);
  REQUIRE_FALSE(n.up(102));
  n.outage(10, 1000, "x");
  n.outage(10, 999999, "x");
  n.outage(10, 20000, "y");
  REQUIRE_FALSE(n.up(100));
  REQUIRE(n.up(101));
  n.run(110000);
  REQUIRE_FALSE(n.up(100));
  n.run(121000);
  REQUIRE(n.up(100));
  REQUIRE(n.report()["faults"].size() == 6);
}
TEST_CASE("G: ISP isolation, LAN and switch routing") {
  Net n(config(), 2);
  n.outage(2, 50000, "isp");
  n.send(100, 1, 64, "UDP");
  n.send(100, 9, 64, "UDP");
  n.run(30000);
  REQUIRE(n.received == 1);
  REQUIRE(n.drops == 1);
  auto c = config();
  c["links"].push_back({9, 1});
  Net alternate(c, 2);
  alternate.outage(2, 50000, "isp");
  alternate.send(100, 1, 64, "UDP");
  alternate.run(30000);
  REQUIRE(alternate.received == 1);
}
TEST_CASE("FIFO and nonpreemptive QoS") {
  for (bool priority : {true, false}) {
    auto c = config();
    c["links"][0] = J::array({1, 2, J{{"mbps", 1}, {"priority", priority}}});
    Net n(c, 4);
    std::string order;
    for (int i : {1, 2, 3})
      n.send(1, 2, 1000, "test", [&, i] { order += std::to_string(i); }, i);
    n.run(50000);
    REQUIRE(order == (priority ? "132" : "123"));
  }
}
TEST_CASE("fault draw reproducibility") {
  auto c = config();
  c["faults"][0]["probability"] = 1.;
  Net a(c, 9), b(c, 9);
  a.wifi();
  auto plan = schedule_faults(a, 2700000000ULL);
  REQUIRE(!plan.empty());
  REQUIRE(plan == schedule_faults(b, 2700000000ULL));
}
