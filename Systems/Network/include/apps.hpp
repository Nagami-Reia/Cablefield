#pragma once
#include "net.hpp"

// Keep this object alive until the last call to Net::run().
class Apps {
  struct State;
  std::unique_ptr<State> state;

public:
  using Done = std::function<void(bool)>;
  Apps(Net &, J profiles);
  ~Apps();
  void lesson(T duration);
  void request(int client, std::string profile, Done done = {});
  void lease(int client, Done done = {});
  void release(int client);
  void resolve(int client, Done done = {});
  J report() const;
};
