#pragma once
#include <functional>
#include <map>
#include <memory>
#include <nlohmann/json.hpp>
#include <queue>
#include <random>
#include <string>
using J = nlohmann::json;
using T = uint64_t; // microseconds
using Fn = std::function<void()>;
struct Packet {
  T id, connection, created, seq;
  int src, dst, bytes, priority, ttl;
  std::string protocol;
};
struct Net {
  J cfg;
  T now = 0, events = 0, sent = 0, received = 0, drops = 0, retries = 0,
    bytes = 0;
  std::mt19937 fault, wifi, traffic;
  bool paused = false;
  struct Impl;
  std::unique_ptr<Impl> p;
  Net(J config, unsigned seed);
  ~Net();
  size_t pending() const;
  void clientTask(int client, Fn fn);
  std::function<void(int,int,const Packet&)> transferred;
  void roam(int client, int ap);
  void cancelClient(int client);

private:
  std::map<int, T> generation;
  int activeClient = -1;
  Fn guarded(Fn fn);

public:
  void after(T delay, Fn f);
  void run(T until);
  void log(std::string type, int src, int dst, T packet, std::string mutation,
           std::string reason = "");
  void send(int src, int dst, int size, std::string protocol, Fn success = {},
            int priority = 1, int ttl = 64, T conn = 0, T seq = 0,
            std::function<void(int)> expired = {});
  void outage(int node, T duration, std::string cause);
  bool up(int node) const;
  J report() const;
  void trace(std::ostream *out);
};
