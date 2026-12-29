#include "apps.hpp"
#include "diag.hpp"
#include "faults.hpp"
#include <fstream>
#include <iostream>

int main(int argc, char **argv) try {
  std::string cmd = argc > 1 ? argv[1] : "help";
  if (cmd == "help" || cmd == "--help") {
    std::cout << "cablefield-net "
                 "topology|clients|status|ping|trace|speedtest|faults|simulate|"
                 "exercise|monitor|report|replay FILE [--seed N] [--clients N] "
                 "[--fault NODE START_US LENGTH_US] [--log FILE]\n";
    return 0;
  }
  J original, plan = {{"command", cmd},
                      {"config", config()},
                      {"apps", profiles()},
                      {"manual", J::array()}};
  int i = 2;
  auto arg = [&]() {
    if (i >= argc)
      throw std::invalid_argument("missing argument");
    return std::string(argv[i++]);
  };
  if (cmd == "replay") {
    std::ifstream f(arg());
    original = J::parse(f);
    plan = original.at("plan");
    cmd = plan.at("command");
  }
  J &c = plan.at("config");
  std::ofstream log;
  while (i < argc) {
    auto k = arg();
    if (k == "--seed")
      c["seed"] = std::stoul(arg());
    else if (k == "--clients")
      c["clients"] = std::stoi(arg());
    else if (k == "--fault") {
      int id = std::stoi(arg());
      T start = std::stoull(arg());
      T len = std::stoull(arg());
      plan["manual"].push_back({id, start, len});
    } else if (k == "--log") {
      log.open(arg());
      if (!log)
        throw std::runtime_error("cannot open trace");
    } else
      throw std::invalid_argument(k);
  }
  Net n(c, c.at("seed"));
  Apps apps(n, plan.at("apps"));
  J out;
  if (log.is_open())
    n.trace(&log);
  for (auto &e : plan.at("manual"))
    n.after(e.at(1), [&n, e] { n.outage(e.at(0), e.at(2), "manual"); });
  n.run(0);
  if (cmd == "ping")
    out = ping(n);
  else if (cmd == "speedtest")
    out = speedtest(n);
  else if (cmd == "trace")
    out = traceroute(n);
  else if (cmd == "topology" || cmd == "status" || cmd == "clients") {
    out = n.report();
    if (cmd == "clients") {
      J list = J::array();
      for (auto &v : out["nodes"])
        if (v["type"] == "Client")
          list.push_back(v);
      out = list;
    }
  } else if (cmd == "exercise" || cmd == "simulate" || cmd == "report" ||
             cmd == "faults" || cmd == "monitor") {
    T end = c.at("duration_us");
    out["scheduled"] = schedule_faults(n, end);
    if (cmd != "faults")
      apps.lesson(end);
    if (cmd == "exercise") {
      auto e = c.at("exercise");
      n.after(e.at("start_us"), [&n, e] {
        n.outage(e.at("node"), e.at("duration_us"), "exercise");
      });
      n.run(e.at("speedtest_us"));
      out["speedtest"] = speedtest(n);
    }
    if (cmd == "monitor") {
      T last = 0, rx = 0, tx = 0;
      while (n.now + 2000000 < end) {
        auto measurement = ping(n);
        auto snapshot = n.report();
        T r = 0, t = 0;
        for (auto &v : snapshot["nodes"])
          if (v["type"] == "Client") {
            r += v["rx"].get<T>();
            t += v["tx"].get<T>();
          }
        out["samples"].push_back({{"us", n.now},
                                  {"rx_mbps", 8. * (r - rx) / (n.now - last)},
                                  {"tx_mbps", 8. * (t - tx) / (n.now - last)},
                                  {"ping", measurement},
                                  {"faults", snapshot["faults"]}});
        rx = r;
        tx = t;
        last = n.now;
        n.run(std::min<T>(end, n.now + 9000000));
      }
    }
    n.run(end);
    out["network"] = n.report();
    out["applications"] = apps.report();
  } else
    throw std::invalid_argument("unknown command");
  J result = {{"plan", plan}, {"result", out}};
  if (!original.is_null() && original != result)
    throw std::runtime_error("replay mismatch");
  std::cout << result.dump(2) << '\n';
} catch (const std::exception &e) {
  std::cerr << e.what() << '\n';
  return 1;
}
