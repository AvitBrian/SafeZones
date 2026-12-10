"""Download Kigali's road features and places from OpenStreetMap.

    python scripts/fetch_road_features.py

Writes ``geodata/kigali_road_features.json``, which the classifier reads (see
``safezones_server/road_features.py``). Uses the public Overpass API; run it again
to pick up new mapping. Map data (c) OpenStreetMap contributors, ODbL.
"""

from __future__ import annotations

import argparse
import json
import sys
import urllib.parse
import urllib.request
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path
from typing import Dict, List

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from safezones_server.road_features import DEFAULT_PATH  # noqa: E402

OVERPASS_URL = "https://overpass-api.de/api/interpreter"
# south, west, north, east: Kigali and its edges.
BBOX = (-2.08, 29.98, -1.85, 30.25)
DRIVABLE = ("motorway|trunk|primary|secondary|tertiary|unclassified|residential|living_street|"
            "motorway_link|trunk_link|primary_link|secondary_link|tertiary_link")
POINT_KINDS = ("speed_camera", "traffic_signals", "crossing")
# OpenStreetMap amenity -> place kind in the file.
AMENITY_KINDS = {"bar": "nightlife", "pub": "nightlife", "nightclub": "nightlife",
                 "bank": "bank", "atm": "bank",
                 "school": "school", "college": "school", "university": "school",
                 "marketplace": "marketplace"}
PLACE_KINDS = ("nightlife", "bank", "school", "marketplace")


def overpass_query(bbox=BBOX) -> str:
    area = ",".join(str(v) for v in bbox)
    amenities = "|".join(AMENITY_KINDS)
    return f"""[out:json][timeout:180];
(
  node["highway"="speed_camera"]({area});
  node["highway"="traffic_signals"]({area});
  node["highway"="crossing"]({area});
);
out;
nwr["amenity"~"^({amenities})$"]({area});
out center tags;
way["highway"]["lit"="yes"]({area});
out geom tags;
way["highway"~"^({DRIVABLE})$"]({area});
out body;
>;
out skel qt;
"""


def junction_ids(ways: List[dict]) -> List[int]:
    """Nodes where three or more road segments meet (a way's end counts 1, its middle 2)."""
    degree: Counter = Counter()
    for way in ways:
        nodes = way.get("nodes", [])
        for index, node in enumerate(nodes):
            degree[node] += 1 if index in (0, len(nodes) - 1) else 2
    return [node for node, count in degree.items() if count >= 3]


def road_features(elements: List[dict]) -> Dict[str, List[List[float]]]:
    """Place lists by kind from an Overpass response's elements."""
    coords = {e["id"]: (e["lat"], e["lon"]) for e in elements if e["type"] == "node" and "lat" in e}
    result: Dict[str, List[List[float]]] = {kind: [] for kind in POINT_KINDS + PLACE_KINDS + ("lit_road",)}
    for element in elements:
        tags = element.get("tags", {})
        if "geometry" in element:  # a lit road, with its points
            result["lit_road"] += [[round(p["lat"], 6), round(p["lon"], 6)] for p in element["geometry"]]
            continue
        point = element.get("center") or element
        kind = AMENITY_KINDS.get(tags.get("amenity", ""))
        if kind is None and element["type"] == "node":
            kind = tags.get("highway")
        if kind in result and "lat" in point:
            result[kind].append([round(point["lat"], 6), round(point["lon"], 6)])
    # Drivable roads come with node ids (``out body``); lit roads only with points.
    ways = [e for e in elements if e["type"] == "way" and "nodes" in e]
    result["junction"] = [[round(coords[n][0], 6), round(coords[n][1], 6)]
                          for n in sorted(junction_ids(ways)) if n in coords]
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--output", default=str(DEFAULT_PATH))
    args = parser.parse_args()

    body = urllib.parse.urlencode({"data": overpass_query()}).encode()
    request = urllib.request.Request(OVERPASS_URL, data=body,
                                     headers={"User-Agent": "SafeZones prediction server"})
    with urllib.request.urlopen(request, timeout=240) as response:
        elements = json.load(response)["elements"]

    features = road_features(elements)
    output = {
        "source": "OpenStreetMap contributors, ODbL (https://www.openstreetmap.org/copyright)",
        "fetched": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "bbox": list(BBOX),
        **features,
    }
    path = Path(args.output)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(output, separators=(",", ":")))
    counts = ", ".join(f"{len(points)} {kind}" for kind, points in features.items())
    print(f"Wrote {path}: {counts}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
