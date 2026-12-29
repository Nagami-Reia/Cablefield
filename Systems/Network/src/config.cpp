#include "faults.hpp"
#include <cstdlib>
#include <fstream>
static J read(std::string name) {
  auto dir = std::getenv("CF_NET_DATA");
  std::ifstream f(std::string(dir ? dir : DATA_DIR) + "/" + name + ".json");
  return J::parse(f);
}
J config() { return read("school_wifi"); }
J profiles() { return read("apps"); }
J schedule_faults(Net &n, T duration) {
  J list = J::array();
  for (auto &f : n.cfg.at("faults")) {
    double draw = n.fault() / 4294967296.;
    int node = f.at("node");
    n.log("FaultDraw", node, node, 0, std::to_string(draw));
    if (f.at("probability") < 0 || f.at("probability") > 1)
      throw std::invalid_argument("probability");
    if (draw >= f.at("probability").get<double>())
      continue;
    auto lo = f.at("min_s").get<int64_t>(), hi = f.at("max_s").get<int64_t>();
    if (lo < 0 || hi < lo || hi > INT32_MAX || duration > UINT64_MAX / 2)
      throw std::invalid_argument("fault interval");
    T len = std::uniform_int_distribution<T>(lo, hi)(n.fault) * 1000000ULL;
    T start = std::uniform_int_distribution<T>(
        0, duration > len ? duration - len : 0)(n.fault);
    std::string cause = f.at("cause");
    list.push_back({{"node", node},
                    {"cause", cause},
                    {"start_us", start},
                    {"duration_us", len}});
    n.after(start, [&n, node, len, cause] { n.outage(node, len, cause); });
  }
  return list;
}
