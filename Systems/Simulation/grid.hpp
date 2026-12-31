#pragma once
#include <cmath>
#include <net.hpp>
#include <set>
using Str = std::string;
inline void check(bool ok, Str reason) {
  if (!ok)
    throw std::invalid_argument(reason);
}
inline double number(const J &v) {
  double d = v.get<double>();
  check(std::isfinite(d) && d >= 0 && d <= 1e12, "range");
  return d;
}
inline T tick(const J &v) {
  check(v.is_number_unsigned() ||
            (v.is_number_integer() && v.get<int64_t>() >= 0),
        "time");
  return v.get<T>();
}
inline Str key(const J &v) {
  auto k = v.get<Str>();
  check(!k.empty(), "id");
  return k;
}
struct Point {
  double x, y;
  Point(const J &p) {
    check(p.is_array() && p.size() == 2, "point");
    x = p.at(0);
    y = p.at(1);
    check(std::abs(x) < 1e6 && std::abs(y) < 1e6, "point");
  }
};
struct Segment {
  Point a, b;
  double side(Point p) const {
    return (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x);
  }
  double distance(Point p) const {
    double x = b.x - a.x, y = b.y - a.y;
    double u = std::clamp(((p.x - a.x) * x + (p.y - a.y) * y) /
                              std::max(1e-24, x * x + y * y),
                          0., 1.);
    return std::hypot(a.x + x * u - p.x, a.y + y * u - p.y);
  }
  bool crosses(const Segment &s) const {
    return side(s.a) * side(s.b) < 0 && s.side(a) * s.side(b) < 0;
  }
  double gap(const Segment &s) const {
    return crosses(s) ? 0
                      : std::min({distance(s.a), distance(s.b), s.distance(a),
                                  s.distance(b)});
  }
  bool hits(const J &box) const {
    double x = box.at(0), y = box.at(1), r = box.at(2), t = box.at(3);
    check(x <= r && y <= t, "box");
    Point p(J{x, y}), q(J{r, y}), u(J{r, t}), v(J{x, t});
    return (x <= a.x && a.x <= r && y <= a.y && a.y <= t) ||
           std::min({gap({p, q}), gap({q, u}), gap({u, v}), gap({v, p})}) <
               1e-9;
  }
};
struct Grid {
  J scene;
  std::map<Str, Str> upstream;
  explicit Grid(J s) : scene(std::move(s)) {
    std::set<Str> owners, inputs;
    for (auto group : {"devices", "strips", "circuits"}) {
      check(scene.at(group).is_object(), "group");
      for (auto &[id, v] : scene.at(group).items()) {
        check(!id.empty() && owners.insert(id).second, "owner");
        if (Str(group) == "devices")
          number(v);
        else {
          number(v.at("limit"));
          if (Str(group) == "circuits") {
            check(tick(v.at("dwell")) <= 1000000000000ULL &&
                      tick(v.at("cooldown")) <= 1000000000000ULL,
                  "duration");
          } else
            check(v.at("enabled").is_boolean(), "switch");
        }
      }
    }
    for (auto &[id, p] : scene.at("ports").items()) {
      auto owner = key(p.at("owner"));
      check(!id.empty() && owners.contains(owner), "port");
      auto end = tick(p.at("end"));
      check(end <= 1, "direction");
      if (end)
        check(!scene["circuits"].contains(owner) && inputs.insert(owner).second,
              "input");
      else
        check(!scene["devices"].contains(owner), "output");
      Point pt(p.at("point"));
      key(p.at("type"));
    }
    check(number(scene.at("trip_probability")) <= 1 &&
              scene.at("entangle").is_boolean(),
          "risk");
    check(tick(scene.at("window_us")) > 0, "window");
    rebuild();
  }
  void rebuild() {
    auto &cables = scene.at("cables");
    check(cables.is_object(), "cables");
    std::map<Str, std::vector<Segment>> paths;
    std::set<Str> occupied;
    upstream.clear();
    for (auto &[id, c] : cables.items()) {
      auto &ends = c.at("endpoints");
      auto points = c.at("path_points");
      check(!id.empty() && ends.is_array() && ends.size() == 2 &&
                points.is_array() && points.size() <= 256,
            "shape");
      key(c.at("owner_id"));
      key(c.at("type"));
      Str owner[2];
      for (int i : {0, 1})
        if (!ends.at(i).is_null()) {
          auto port = key(ends.at(i));
          auto &p = scene.at("ports").at(port);
          check(occupied.insert(port).second, "occupied");
          check(p.at("end") == i && p.at("type") == c.at("type"),
                "incompatible");
          owner[i] = p.at("owner");
          if (i)
            points.push_back(p.at("point"));
          else
            points.insert(points.begin(), p.at("point"));
        }
      bool connected = !owner[0].empty() && !owner[1].empty();
      if (connected)
        upstream[owner[1]] = owner[0];
      double length = 0;
      std::set<Str> zones;
      for (size_t i = 0; i < points.size(); ++i) {
        Point b(points[i]);
        if (!i)
          continue;
        Point a(points[i - 1]);
        Segment line{a, b};
        paths[id].push_back(line);
        length += std::hypot(b.x - a.x, b.y - a.y);
        for (auto &box : scene.at("blocked"))
          check(!line.hits(box), "blocked");
        for (auto &[zone, box] : scene.at("zones").items())
          if (line.hits(box))
            zones.insert(zone);
      }
      check(length <= number(c.at("length_m")), "too_long");
      c["nodes"] = points;
      c["used_m"] = length;
      c["visible_zones"] = zones;
      c["status"] = connected ? "connected" : "open";
      c["risk"] = zones.empty() ? 0. : number(scene.at("trip_probability"));
      c["crossing"] = c["crowded"] = c["entangled"] = false;
    }
    for (auto &[id, parent] : upstream) {
      std::set<Str> visited;
      for (Str x = id; upstream.contains(x); x = upstream.at(x))
        check(visited.insert(x).second, "cycle");
    }
    double nearM = number(scene.at("near_m"));
    for (auto &[i, a] : paths)
      for (auto &[j, b] : paths)
        if (i < j) {
          bool cross = false, close = false;
          for (auto &x : a)
            for (auto &y : b) {
              cross |= x.crosses(y);
              close |= x.gap(y) <= nearM;
            }
          for (auto &id : {i, j}) {
            if (close)
              cables[id]["crowded"] = true;
            if (cross) {
              cables[id]["crossing"] = true;
              if (scene.at("entangle") == true)
                cables[id]["entangled"] = true;
            }
          }
        }
  }
  J power(const std::set<Str> &tripped) const {
    J out = {{"devices", J::object()}, {"load", J::object()}};
    auto &loads = out["load"];
    for (auto group : {"circuits", "strips"})
      for (auto &[id, v] : scene.at(group).items())
        loads[id] = 0.;
    for (auto &[id, d] : scene.at("devices").items()) {
      Str x = id, why = "supplied";
      std::vector<Str> chain;
      while (upstream.contains(x)) {
        x = upstream.at(x);
        chain.push_back(x);
        if (scene.at("strips").contains(x) &&
            !scene.at("strips").at(x).at("enabled").get<bool>()) {
          why = "strip_off";
          break;
        }
      }
      if (why == "supplied") {
        if (!scene.at("circuits").contains(x))
          why = "disconnected";
        else if (tripped.contains(x))
          why = "tripped";
      }
      if (why == "supplied")
        for (auto &a : chain)
          loads[a] = number(d) + loads[a].get<double>();
      out["devices"][id] = {{"chain", chain}, {"reason", why}, {"demand_w", d}};
    }
    auto requested = loads;
    for (auto &[id, v] : out["devices"].items()) {
      if (v["reason"] == "supplied")
        for (auto &a : v["chain"]) {
          auto x = key(a);
          if (scene.at("strips").contains(x) &&
              requested[x] > scene.at("strips").at(x).at("limit")) {
            v["reason"] = "strip_limit";
            for (auto &b : v["chain"]) {
              auto k = key(b);
              loads[k] = loads[k].get<double>() - number(v["demand_w"]);
            }
            break;
          }
        }
      bool ok = v["reason"] == "supplied";
      v["available"] = ok;
      v["delivered_w"] = ok ? number(v["demand_w"]) : 0.;
    }
    out["tripped"] = tripped;
    return out;
  }
};
