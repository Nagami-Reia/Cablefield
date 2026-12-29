#include "../Simulation/runtime.hpp"
#include <fstream>
#include <iostream>

// One long-lived Phase 1 world per session. JSON lines over local pipes.
int main() {
  Runtime sim(J::parse(std::ifstream(ROOM)),42);
  for(std::string line;std::getline(std::cin,line);){
    try {
      auto input=J::parse(line);
      for(auto& command:input.at("commands")){
        auto r=sim.submit(command);
        if(!r.accepted) throw std::invalid_argument(r.reason_code);
      }
      sim.advance_to(tick(input.at("until")));
      std::cout<<sim.drain_events().dump()<<std::endl;
    } catch(const std::exception& e) {
      std::cout<<J{{"error",e.what()}}.dump()<<std::endl;
      return 1;
    }
  }
}
