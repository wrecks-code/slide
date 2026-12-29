#!/usr/bin/env python3
"""Writes SlideUI/FlightData.lua and FlightDataForever.lua: how many seconds a flight master's flight takes from one point to the next.
The game tells no time, but its tables have every point a flight goes through. 30 yards a second is what players have measured in
the old world; what differs from that Flights.lua learns with the first flight. Run it after a patch that brings new zones."""
import collections, csv, io, math, os, urllib.request

SPEED = 30

def table(name, product):
    request = urllib.request.Request(f"https://wago.tools/db2/{name}/csv{product}", headers={"User-Agent": "Mozilla/5.0"})
    return list(csv.DictReader(io.StringIO(urllib.request.urlopen(request, timeout=60).read().decode())))

def write(product, name, first):
    fliers = {row["ID"] for row in table("TaxiNodes", product) if int(row["Flags"]) & 3} # of the Alliance, the Horde or both
    points = collections.defaultdict(list)
    for row in table("TaxiPathNode", product):
        points[row["PathID"]].append((int(row["NodeIndex"]), row["ContinentID"], float(row["Loc_0"]), float(row["Loc_1"]), float(row["Loc_2"]), int(row["Delay"])))
    routes = collections.defaultdict(dict)
    for row in table("TaxiPath", product):
        way = sorted(points[row["ID"]])
        if row["FromTaxiNode"] in fliers and row["ToTaxiNode"] in fliers and way and not any(point[5] for point in way): # ships wait at their stops
            yards = sum(math.dist(one[2:5], two[2:5]) for one, two in zip(way, way[1:]) if one[1] == two[1])
            routes[int(row["FromTaxiNode"])][int(row["ToTaxiNode"])] = round(yards / SPEED)
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../SlideUI", name)
    with open(path, "w") as out:
        out.write(first + "\nlocal _, ns = ...\nns.FLIGHTS = {\n")
        for start in sorted(routes):
            out.write(f'    [{start}] = " {" ".join(f"{to}:{seconds}" for to, seconds in sorted(routes[start].items()))} ",\n')
        out.write("}\n")
    print(name, sum(map(len, routes.values())), "flights,", os.path.getsize(path) // 1024, "KB")

if __name__ == "__main__":
    write("?product=wow", "FlightData.lua", "-- Made by tools/flightdata.py, not by hand. [flight point] = where it goes:seconds.")
    write("?product=wowf", "FlightDataForever.lua", "-- Made by tools/flightdata.py, not by hand: the flights of WoW Forever.")
