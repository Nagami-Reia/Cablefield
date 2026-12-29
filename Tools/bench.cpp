#include <algorithm>
#include <chrono>
#include <faults.hpp>
#include <iostream>
#include <net.hpp>
#include <numeric>
#include <vector>
#if defined(__APPLE__) || defined(__linux__)
#include <sys/resource.h>
#endif
J config();

namespace {
using Clock = std::chrono::steady_clock;
constexpr T second = 1'000'000;
constexpr T lesson = 45 * 60 * second;
double elapsed(Clock::time_point start) {
  return std::chrono::duration<double>(Clock::now() - start).count();
}
double peak_mib() {
#if defined(__APPLE__) || defined(__linux__)
  rusage usage{};
  if (getrusage(RUSAGE_SELF, &usage))
    return -1;
#ifdef __APPLE__
  return usage.ru_maxrss / 1048576.;
#else
  return usage.ru_maxrss / 1024.;
#endif
#else
  return -1;
#endif
}

J settings(int clients) {
  J c = config();
  c["clients"] = clients;
  return c;
}

// Measure end-to-end acknowledgement after the scheduled outage window.
// Keep recovery probes outside workload throughput/loss counters.
void recovery(Net &net, J &event) {
  int client = event.at("node") == 11 ? 101 : 100;
  T end = event.at("start_us").get<T>() + event.at("duration_us").get<T>();
  event["recovered_us"] = nullptr;
  for (T t = end; t < std::min(lesson, end + 10 * second); t += second) {
    net.after(t, [&, client, end] {
      if (!event.at("recovered_us").is_null())
        return;
      net.send(client, 1, 64, "UDP", [&, client, end] {
        net.send(1, client, 64, "UDP", [&, end] {
          if (event.at("recovered_us").is_null())
            event["recovered_us"] = net.now - end;
        });
      });
    });
  }
}

J course(unsigned index) {
  const unsigned seed = 10000 + index;
  int count = index % 2 ? 50 : 20;
  bool burst = index % 4 >= 2;
  Net net(settings(count), seed);
  J faults = schedule_faults(net, lesson);
  for (auto &f : faults)
    recovery(net, f);
  std::vector<T> delays;
  T offered = 0;
  int payload = burst ? 1400 : 96;
  for (T minute = 0; minute < 45; ++minute) {
    net.after((60 * minute + 30) * second, [&, minute] {
      for (int i = 0; i < (burst ? 12 : 2); ++i) {
        ++offered;
        int client = 100 + (minute * 2 + i) % count;
        net.send(client, 1, payload, "UDP",
                 [&, start = net.now] { delays.push_back(net.now - start); });
      }
    });
  }
  net.run(lesson);
  return {{"seed", seed},
          {"clients", count},
          {"profile", burst ? "burst" : "probe"},
          {"faults", faults},
          {"offered", offered},
          {"delays_us", delays},
          {"bps", delays.size() * 8.0 * payload / 2700.},
          {"loss", 1. - double(delays.size()) / offered}};
}

J benchmark(int count) {
  constexpr int rounds = 50;
  constexpr T interval = 10'000;
  const int packets = count * rounds;
  auto cfg = settings(count);
  double timer_ns;
  {
    Net timer(cfg, 42);
    auto t = Clock::now();
    for (int i = 0; i < packets; ++i)
      timer.after((i * 7919ULL) % second, [] {});
    timer.run(second);
    timer_ns = elapsed(t) * 1e9 / packets;
  }
  Net net(cfg, 42);
  T delivered = 0;
  const auto start = Clock::now();
  for (int i = 0; i < rounds; ++i) {
    net.after(interval * i, [&] {
      for (int j = 0; j < count; ++j)
        net.send(100 + j, 1, 1000, "UDP", [&] { ++delivered; });
    });
  }
  net.run(second);
  double seconds = elapsed(start);
  double rss = peak_mib();
  auto report = net.report();
  int peak = 0;
  for (auto &link : report.at("links"))
    peak = std::max(peak, link.at("peak_queue").get<int>());
  return {{"nodes", report.at("nodes").size()},
          {"links", report.at("links").size()},
          {"peak_queue", peak},
          {"clients", count},
          {"packets", packets},
          {"received", delivered},
          {"events", net.events},
          {"events_s", net.events / seconds},
          {"wall_s", seconds},
          {"sim_wall", 1. / seconds},
          {"peak_mib", rss},
          {"timer_ns", timer_ns},
          {"packet_us", seconds * 1e6 / packets},
          {"mbps", delivered * 8000. / second},
          {"retries", net.retries},
          {"drops", net.drops}};
}
} // namespace

int main(int argc, char **argv) try {
  if (argc == 2 && std::string(argv[1]) == "courses") {
    for (unsigned i = 0; i < 1000; ++i)
      std::cout << course(i).dump() << '\n';
  } else if (argc == 2 && std::stoi(argv[1]) >= 2 &&
             std::stoi(argv[1]) <= 500) {
    std::cout << benchmark(std::stoi(argv[1])).dump() << '\n';
  } else {
    std::cerr << "Usage: netbench courses|20|50|100|500\n";
    return 2;
  }
} catch (const std::exception &e) {
  std::cerr << e.what() << '\n';
  return 1;
}
