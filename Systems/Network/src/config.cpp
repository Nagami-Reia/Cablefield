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
    if (draw >= f.at("probability").get<double>())
      continue;
    T len = (f["min_s"].get<int>() +
             n.fault() % (1 + f["max_s"].get<int>() - f["min_s"].get<int>())) *
            1000000ULL;
    T start = n.fault() % (duration > len ? duration - len : 1);
    std::string cause = f.at("cause");
    list.push_back({{"node", node},
                    {"cause", cause},
                    {"start_us", start},
                    {"duration_us", len}});
    n.after(start, [&n, node, len, cause] { n.outage(node, len, cause); });
  }
  return list;
}
