#pragma once
#include <net.hpp>
struct MockDevice {
  std::string id;
  J demand(T t, int w) const {
    return {{"command_id", id + "-load-" + std::to_string(t)},
            {"at_us", t},
            {"actor_id", id},
            {"type", "SetPowerDemand"},
            {"payload", {{"device_id", id}, {"watts", w}}}};
  }
  J react(const J &e) const {
    if (e.at("type") != "SupplyChanged" || e.at("entity_id") != id)
      return nullptr;
    return {
        {"command_id", "mock-" + e.at("event_id").dump()},
        {"at_us", e.at("at_us")},
        {"actor_id", id},
        {"type", "SetClientEnabled"},
        {"payload",
         {{"device_id", id}, {"enabled", e.at("payload").at("available")}}}};
  }
};
