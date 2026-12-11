"""Writes assets/data/safe_places.json from a Rwanda OpenStreetMap extract.

    curl -L -o rwanda.osm.pbf https://download.geofabrik.de/africa/rwanda-latest.osm.pbf
    pip install osmium
    python tool/build_safe_places.py rwanda.osm.pbf

The elements have the shape of an Overpass response, so the app reads them
with the same rules as live map data.
"""
import argparse
import json

import osmium

KEEP = ('name', 'name:en', 'amenity', 'healthcare', 'highway', 'man_made',
        'maxspeed')
AMENITY = {'police', 'hospital', 'clinic', 'fire_station', 'bus_station'}


def wanted(tags):
    return (tags.get('amenity') in AMENITY
            or tags.get('healthcare') in ('hospital', 'clinic')
            or tags.get('highway') == 'speed_camera'
            or tags.get('man_made') == 'surveillance')


class Places(osmium.SimpleHandler):
    def __init__(self):
        super().__init__()
        self.found = []

    def keep(self, kind, obj, lat, lon):
        tags = {k: v for k, v in obj.tags if k in KEEP}
        place = {'type': kind, 'id': obj.id, 'tags': tags}
        if kind == 'node':
            place.update(lat=round(lat, 6), lon=round(lon, 6))
        else:
            place['center'] = {'lat': round(lat, 6), 'lon': round(lon, 6)}
        self.found.append(place)

    def node(self, n):
        if wanted(n.tags) and n.location.valid():
            self.keep('node', n, n.location.lat, n.location.lon)

    def way(self, w):
        if not wanted(w.tags):
            return
        points = [(n.lat, n.lon) for n in w.nodes if n.location.valid()]
        if points:
            self.keep('way', w, sum(p[0] for p in points) / len(points),
                      sum(p[1] for p in points) / len(points))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('extract', help='Rwanda OpenStreetMap extract (.osm.pbf)')
    args = parser.parse_args()
    places = Places()
    places.apply_file(args.extract, locations=True)
    places.found.sort(key=lambda p: (p['type'], p['id']))
    with open('assets/data/safe_places.json', 'w') as out:
        json.dump({'elements': places.found}, out, separators=(',', ':'),
                  ensure_ascii=False)
    print(len(places.found), 'places')
