#include <apps.hpp>
#include <chrono>
#include <faults.hpp>
#include <iostream>
#ifdef _WIN32
#define NOMINMAX
#include <windows.h>

#include <psapi.h>
#else
#include <sys/resource.h>
#endif
double peak() {
#ifdef _WIN32
  PROCESS_MEMORY_COUNTERS m{};
  GetProcessMemoryInfo(GetCurrentProcess(), &m, sizeof m);
  return m.PeakWorkingSetSize / 1048576.;
#else
  rusage r{};
  getrusage(RUSAGE_SELF, &r);
#ifdef __APPLE__
  return r.ru_maxrss / 1048576.;
#else
  return r.ru_maxrss / 1024.;
#endif
#endif
}
int main(int argc, char **argv) {
  using Clock = std::chrono::steady_clock;
  bool failed = false;
  for (int count : {20, 50, 100, 500})
    for (int seed = 1; seed <= (count == 500 ? 1 : 10); ++seed) {
      if (argc > 1 && std::stoi(argv[1]) != count)
        continue;
      auto start = Clock::now();
      auto cfg = config();
      cfg["clients"] = count;
      Net n(cfg, seed);
      Apps a(n, profiles());
      std::vector<T> delays;
      int seconds = count == 500 ? 1 : 2700, bad = 0;
      for (int s = 0; s < seconds; s++) {
        T t = T(s) * 1000000;
        for (int i = 0; i < count; i++) {
          a.request(100 + i, "online_game", [&, t](bool ok) {
            if (ok)
              delays.push_back(n.now - t);
            else
              ++bad;
          });
        }
        for (int step = 1; step <= 20; step++)
          n.run(t + step * 50000);
      }
      std::sort(delays.begin(), delays.end());
      bool pass = !delays.empty() && n.now == T(seconds) * 1000000 &&
                  n.sent > 0 && delays.size() + bad == size_t(count * seconds);
      failed |= !pass;
      J row = {{"clients", count},
               {"seed", seed},
               {"seconds", seconds},
               {"events", n.events},
               {"sent", n.sent},
               {"drops", n.drops},
               {"loss", double(n.drops) / std::max<T>(1, n.sent)},
               {"failed_requests", bad},
               {"pending", count * seconds - bad - delays.size()},
               {"wall_s",
                std::chrono::duration<double>(Clock::now() - start).count()},
               {"peak_process_MiB", peak()},
               {"pass", pass}};
      for (int q : {50, 95, 99})
        if (!delays.empty())
          row["p" + std::to_string(q) + "_us"] =
              delays[(delays.size() - 1) * q / 100];
      std::cout << row.dump() << std::endl;
    }
  return failed;
}
