#pragma once
#include "net.hpp"

// Synchronous experiments. They advance the same clock as every other
// application.
J ping(Net &);
J traceroute(Net &);
J speedtest(Net &);
// One simulated round trip. The caller retains control of Net::run.
inline void probeAsync(Net &n, int client, std::function<void(bool)> done) {
  int server = n.cfg.at("server");
  T timeout =
      n.cfg.value("diagnostics", J::object()).value("timeout_us", T(250000));
  auto finish = [once = std::make_shared<bool>(false), done](bool ok) {
    if (!*once) {
      *once = true;
      done(ok);
    }
  };
  n.after(timeout, [finish] { finish(false); });
  n.send(client, server, 64, "ECHO", [&n, server, client, finish] {
    n.send(server, client, 64, "REPLY", [finish] { finish(true); });
  });
}
