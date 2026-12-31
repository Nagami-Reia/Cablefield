#include "../Simulation/runtime.hpp"
#include <fstream>
#include <iostream>

#ifdef _WIN32
#define NOMINMAX
#include <windows.h>

#include <psapi.h>
#else
#include <sys/resource.h>
#endif
static double peakKiB(){
#ifdef _WIN32
  PROCESS_MEMORY_COUNTERS p{};
  GetProcessMemoryInfo(GetCurrentProcess(),&p,sizeof p);
  return p.PeakWorkingSetSize/1024.;
#else
  rusage p{};getrusage(RUSAGE_SELF,&p);
#ifdef __APPLE__
  return p.ru_maxrss/1024.;
#else
  return p.ru_maxrss;
#endif
#endif
}
int main() {
  std::unique_ptr<Runtime> sim;
  for(std::string line;std::getline(std::cin,line);){
    try {
      auto input=J::parse(line);
      if(!sim){
        auto scene=input.contains("scene")?input.at("scene"):J::parse(std::ifstream(ROOM));
        auto cfg=config();
        cfg["clients"]=std::max(cfg.at("clients").get<int>(),int(scene.at("devices").size()));
        // Optional portable APs never enter the campus auto-association pool.
        for (const auto& mobile : input.value("mobile", J::array())) {
          int ap=mobile.at("ap");
          auto id=std::to_string(ap);
          if (ap<=0 || ap>=cfg.at("first_client").get<int>() || cfg["nodes"].contains(id)
              || !scene.at("devices").contains(mobile.at("device_id").get<Str>()))
            throw std::invalid_argument("mobile_id");
          cfg["nodes"][id]="AP";
          cfg["mobile"][id]=mobile.at("device_id");
          cfg["radios"][id]["channel"]=mobile.at("channel");
          cfg["links"].push_back({ap,cfg.at("server"),mobile.at("link")});
        }
        sim=std::make_unique<Runtime>(scene,input.value("seed",42u),cfg);
      }
      if(input.value("report",false)){
        auto report=sim->debug();report["cpp_peak_KiB"]=peakKiB();
        std::cout<<report.dump()<<std::endl;
        continue;
      }
      for(auto& command:input.at("commands")){
        auto r=sim->submit(command);
        if(!r.accepted) throw std::invalid_argument(r.reason_code);
      }
      sim->advance_to(tick(input.at("until")));
      std::cout<<sim->drain_events().dump()<<std::endl;
    } catch(const std::exception& e) {
      std::cout<<J{{"error",e.what()}}.dump()<<std::endl;
      return 1;
    }
  }
}
