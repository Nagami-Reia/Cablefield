#include "apps.hpp"
#include <catch.hpp>
J config();
J profiles();

TEST_CASE("F: DNS outage does not take down DHCP or numeric IP routes") {
  Net n(config(), 42);
  Apps a(n, profiles());
  n.outage(7, 500000, "DNS failure");
  bool assigned = false, resolved = true, direct = false;
  a.lease(100, [&](bool ok) { assigned = ok; });
  a.resolve(100, [&](bool ok) { resolved = ok; });
  n.send(100, 1, 100, "UDP", [&] { direct = true; });
  n.run(400000);
  CHECK(assigned);
  CHECK_FALSE(resolved);
  CHECK(direct);
  n.run(800000);
  a.resolve(100, [&](bool ok) { resolved = ok; });
  n.run(1200000);
  REQUIRE(resolved);
  auto packets = n.sent;
  a.resolve(100);
  CHECK(n.sent == packets);
}

TEST_CASE("DHCP outage, pool exhaustion, release and renewal") {
  auto cfg = profiles();
  cfg["ipv4"]["pool_size"] = 1;
  cfg["renew_us"] = 50000;
  Net n(config(), 33);
  Apps a(n, cfg);
  n.outage(8, 400000, "DHCP failure");
  bool leased = true;
  a.lease(100, [&](bool ok) { leased = ok; });
  n.run(350000);
  CHECK_FALSE(leased);
  n.run(800000);
  auto test = [&](int id) {
    bool result = false;
    a.lease(id, [&](bool ok) { result = ok; });
    n.run(n.now + 350000);
    return result;
  };
  CHECK(test(100));
  CHECK(test(100));
  CHECK(a.report()["counts"]["renewals"] == 1);
  CHECK_FALSE(test(101));
  a.release(100);
  CHECK(test(101));
}

TEST_CASE(
    "Offline application is silent and UDP times out without retransmission") {
  Net n(config(), 42);
  Apps a(n, profiles());
  a.request(100, "offline");
  CHECK(n.sent == 0);
  n.outage(1, 1000000, "external");
  a.request(100, "online_game");
  n.run(500000);
  CHECK(a.report()["counts"]["online_game_failure"] == 1);
  CHECK_FALSE(a.report()["counts"].contains("application_retry"));
}

TEST_CASE("NAT port limit and mapping expiry") {
  auto cfg = profiles();
  cfg["ports"] = 1;
  cfg["mapping_us"] = 500000;
  Net n(config(), 42);
  Apps a(n, cfg);
  a.request(100, "online_game");
  n.run(180000);
  a.request(101, "online_game");
  n.run(360000);
  CHECK(a.report()["counts"]["nat_failed"] == 1);
  n.run(650000);
  a.request(101, "online_game");
  n.run(900000);
  CHECK(a.report()["counts"]["online_game_success"] == 2);
}

TEST_CASE(
    "TCP window, loss and retransmission change download completion time") {
  auto transfer = [](bool fail) {
    auto cfg = profiles();
    cfg["applications"]["download"]["download"] = 1500000;
    Net n(config(), 42);
    Apps a(n, cfg);
    T finished = 0;
    a.request(100, "download", [&](bool ok) {
      if (ok)
        finished = n.now;
    });
    if (fail)
      n.after(100000, [&] { n.outage(1, 40000, "test loss"); });
    n.run(6000000);
    auto stats = a.report()["counts"];
    CHECK(stats["tcp_bytes"] == 1500000);
    CHECK(stats["peak_inflight"].get<int>() <= 96);
    if (fail)
      CHECK(stats.value("tcp_retransmit", 0) > 0);
    CHECK(finished > 0);
    return finished;
  };
  auto normal = transfer(false);
  CHECK(transfer(true) > normal);
}
