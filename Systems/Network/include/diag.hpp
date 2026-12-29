#pragma once
#include "net.hpp"

// Synchronous experiments. They advance the same clock as every other
// application.
J ping(Net &);
J traceroute(Net &);
J speedtest(Net &);
