"""Validate both scenario files before running a custom campus."""
import json
import sys
from pathlib import Path

from jsonschema import Draft202012Validator

root = Path(__file__).resolve().parents[1] / "Data" / "Network"
source = Path(sys.argv[1]) if len(sys.argv) > 1 else root
data = {}
for name in ("school_wifi", "apps"):
    value = json.loads((source / (name + ".json")).read_text())
    schema = json.loads((root / (name + ".schema.json")).read_text())
    Draft202012Validator.check_schema(schema)
    Draft202012Validator(schema).validate(value)
    data[name] = value

cfg, apps = data["school_wifi"], data["apps"]
ids = set(map(int, cfg["nodes"]))
def require(ok, message):
    if not ok:
        raise ValueError(message)

require(not ids.intersection(range(cfg["first_client"], cfg["first_client"] + cfg["clients"])), "duplicate client ID")
require(set(cfg["aps"]) <= ids, "missing AP")
require({cfg[k] for k in ("server","dns","dhcp")} <= ids, "unknown service")
require(cfg["radio"]["standard"] in cfg["standards"], "unknown PHY")
edges = set()
for a,b,*opts in cfg["links"]:
    key = tuple(sorted((a,b)))
    require(a != b and {a,b} <= ids and key not in edges, "invalid or duplicate edge")
    edges.add(key)
require(tuple(sorted(cfg["wan"])) in edges, "WAN missing")
for f in cfg["faults"]:
    require(f["node"] in ids and f["min_s"] <= f["max_s"], "invalid fault")
require(set(apps["rotation"]) <= set(apps["applications"]), "unknown application")
require(apps["renew_us"] < apps["lease_us"], "invalid renewal time")
print("Valid network and application profiles")
