#!/usr/bin/env python3
"""Writes SlideUI/MapData.lua and MapDataForever.lua: the pictures of all map areas, explored or not, from the game's own tables.
Run it after a patch that brings new zones."""
import collections, csv, io, os, re, urllib.request

def table(name, product):
    request = urllib.request.Request(f"https://wago.tools/db2/{name}/csv{product}", headers={"User-Agent": "Mozilla/5.0"})
    return list(csv.DictReader(io.StringIO(urllib.request.urlopen(request, timeout=60).read().decode())))

def areas(product):
    tiles = collections.defaultdict(list)
    for row in table("WorldMapOverlayTile", product):
        if row["LayerIndex"] == "0":
            tiles[row["WorldMapOverlayID"]].append((int(row["RowIndex"]), int(row["ColIndex"]), int(row["FileDataID"])))

    arts = collections.defaultdict(list)
    for row in table("WorldMapOverlay", product):
        files = [file for _, _, file in sorted(tiles[row["ID"]])]
        # Areas with a condition or shown under the mouse only are none that wait to be explored.
        if not files or row["PlayerConditionID"] != "0" or int(row["Flags"]) & 1:
            continue
        runs = []
        for file in files:
            if runs and file == runs[-1][0] + runs[-1][1]:
                runs[-1][1] += 1
            else:
                runs.append([file, 1])
        spot = [row[key] for key in ("TextureWidth", "TextureHeight", "OffsetX", "OffsetY")]
        arts[int(row["UiMapArtID"])].append(":".join(spot) + ":" + ",".join(f"{first}" if count == 1 else f"{first}+{count}" for first, count in runs))
    return arts

def write(product, name, first, opening, closing):
    arts = areas(product)
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../SlideUI", name)
    with open(path, "w") as out:
        out.write(first + "\nlocal _, ns = ...\n" + opening)
        for art in sorted(arts):
            out.write(f'    [{art}] = "{" ".join(arts[art])}",\n')
        out.write(closing)
    print(name, len(arts), "maps,", sum(map(len, arts.values())), "areas,", os.path.getsize(path) // 1024, "KB")

# Ships and zeppelins of WoW Forever: [path] = the maps of its stops in their order. The game knows where they stop, not in which zone.
# 295 is what 11167 was before it had a third stop.
ROUTES = {241: (1413, 1434), 285: (1434, 1411), 292: (1437, 1445), 293: (1438, 1439), 301: (1434, 1420), 302: (1411, 1420), 303: (1444, 1444),
          11167: (1437, 1424, 1439), 11391: (1446, 2548), 11398: (1421, 2521), 11457: (1412, 2521), 11616: (1439, 1453)}
NO_DOOR = {44, 269, 309, 409, 469, 509, 531} # an unused monastery, the Caverns of Time without a dungeon, and the raids WoW Forever hasn't opened
# Where its new dungeons and raids are entered no table tells: {map of the dungeon: [(zone, x, y in percent), ...]}.
NEW_DOORS = {2959: [(1416, 8.5, 59.3)], 2970: [(1434, 21.4, 27.8)], 2974: [(1447, 38.6, 33.2)], 2994: [(1445, 75.3, 14.1)], 2998: [(1437, 47.8, 56.2)],
             2999: [(1458, 72.5, 11.4)], 3001: [(1449, 48.1, 6.1)], 3039: [(2548, 37.5, 37.3)], 3065: [(1455, 27.7, 47.9)],
             3052: [(1452, 49.8, 47.2), (2482, 68.9, 62.5)], 2981: [(2482, 89.8, 32.7)]}
CITIES = {"Stormwind": (1453, 1), "Ironforge": (1455, 1), "Darnassus": (1457, 1), "Orgrimmar": (1454, 2), "The Undercity": (1458, 2), "Undercity": (1458, 2), "Thunder Bluff": (1456, 2)}

def travel(product):
    """Where dungeons are entered (that is where ghosts go in) and where ships stop."""
    doors, ships, stops = [], [], collections.defaultdict(list)
    zones = table("UiMapAssignment", product)
    def lies(stop, zone):
        return any(int(row["UiMapID"]) == zone and int(row["MapID"]) == stop[0] and float(row["Region_0"]) < stop[1] < float(row["Region_3"])
                   and float(row["Region_1"]) < stop[2] < float(row["Region_4"]) for row in zones)
    maps = table("Map", product)
    for row in maps:
        for zone, x, y in NEW_DOORS.get(int(row["ID"]), []):
            on = next(at for at in zones if int(at["UiMapID"]) == zone)
            region = [float(on[f"Region_{i}"]) for i in range(6)]
            doors.append((int(row["ID"]), row["InstanceType"] == "2", int(on["MapID"]), round(region[3] - y / 100 * (region[3] - region[0])),
                          round(region[4] - x / 100 * (region[4] - region[1])), row["MapName_lang"]))
        spot = float(row["Corpse_0"]), float(row["Corpse_1"])
        if row["InstanceType"] in ("1", "2") and int(row["CorpseMapID"]) >= 0 and any(spot) and int(row["ID"]) not in NO_DOOR:
            doors.append((int(row["ID"]), row["InstanceType"] == "2", int(row["CorpseMapID"]), *map(round, spot), row["MapName_lang"]))
    for row in sorted(table("TaxiPathNode", product), key=lambda row: int(row["NodeIndex"])):
        stop = int(row["ContinentID"]), round(float(row["Loc_0"])), round(float(row["Loc_1"]))
        if int(row["Delay"]) > 0 and stop not in stops[int(row["PathID"])]:
            stops[int(row["PathID"])].append(stop)
    for path, found in sorted(stops.items()):
        if path in ROUTES:
            assert len(found) == len(ROUTES[path]) and all(map(lies, found, ROUTES[path])), (path, found)
            for i, stop in enumerate(found):
                ships.append((*stop, [to for at, to in enumerate(ROUTES[path]) if at != i]))
        elif len(found) > 1 and path != 295:
            print("A route that is not in ROUTES:", path, found)
    text = "-- {map of the dungeon, raid, continent, x, y}\nns.MAP_DOORS = {\n"
    for number, raid, continent, x, y, name in doors:
        text += f"    {{{number}, {str(raid).lower()}, {continent}, {x}, {y}}}, -- {name}\n"
    text += "}\n-- {continent, x, y, {the maps it goes to}}\nns.MAP_SHIPS = {\n"
    for continent, x, y, to in ships:
        text += f"    {{{continent}, {x}, {y}, {{{', '.join(map(str, to))}}}}},\n"
    text += "}\n-- {map of the city, 1 = Alliance 2 = Horde, continent, x, y}\nns.MAP_CITIES = {\n"
    for row in table("AreaPOI", product):
        if row["Icon"] == "5" and row["Name_lang"] in CITIES:
            zone, side = CITIES[row["Name_lang"]]
            text += f"    {{{zone}, {side}, {row['ContinentID']}, {round(float(row['Pos_0']))}, {round(float(row['Pos_1']))}}}, -- {row['Name_lang']}\n"
    return text + "}\n"

ALLIANCE, HORDE = "-1321907123", "1309324210" # the first number of the races in a condition
OURS = ("Stormwind", "Wizard's Sanctum", "Eastern Earthshrine", "Boralus", "Sanctum of the Sages", "Greyfang", "Silver Enclave", "Darnassus", "Exodar", "Ironforge", "Stormshield", "Lion's Watch")
# Class halls, test names, and ways that are written down at their end instead of their beginning.
NO_PORTAL = ("DNT", "leave", "Netherlight Temple", "Fel Hammer", "Sanctum of Light")
AT_END = {("Stormwind", 0), ("Orgrimmar", 1), ("Oribos", 2222)}
THEIRS = ("Orgrimmar", "Pathfinder's Den", "Western Earthshrine", "Hall of Ancient Paths", "Dazar'alor", "Windrunner", "Sunreaver", "Warspear", "Undercity", "Ruins of Lordaeron", "Thunder Bluff", "Vol'mar")

def portals(product):
    """The portals of the live game, from what its way points know. What only a quest, a class or an event opens stays out."""
    spots = {row["ID"]: row for row in table("WaypointSafeLocs", product)}
    rules = {row["ID"]: row for row in table("PlayerCondition", product)}
    shown = [row for row in table("AreaPOI", product) if "ortal to" in row["Name_lang"]] # those are on the game's map already
    found = []
    for row in table("WaypointNode", product):
        to = re.search(r"[Pp]ortal.* to (?:the )?(.+)$", row["Name_lang"])
        spot, rule = spots.get(row["SafeLocID"]), rules.get(row["PlayerConditionID"], {})
        if row["Type"] != "1" or not to or not spot or "within" in to[1] or "Gala of" in to[1] or any(word in to[1] for word in NO_PORTAL):
            continue
        if any(rule.get(key, "0") != "0" for key in ("ClassMask", "CurrQuestLogic", "AreaLogic", "CurrencyCount_0")):
            continue
        races, name = rule.get("RaceMasks_0"), row["Name_lang"]
        side = 1 if races == ALLIANCE else 2 if races == HORDE else 1 if any(place in name for place in OURS) else 2 if any(place in name for place in THEIRS) else 0
        place = int(spot["MapID"]), round(float(spot["Pos_0"])), round(float(spot["Pos_1"]))
        if (to[1], place[0]) in AT_END and (place[0] == 2222 or place[1] < -8500 or 1300 < place[1] < 2100):
            continue
        def near(other, x, y):
            return other == place[0] and abs(x - place[1]) < 80 and abs(y - place[2]) < 80
        if any(near(int(poi["ContinentID"]), float(poi["Pos_0"]), float(poi["Pos_1"])) and to[1].split(" (")[0] in poi["Name_lang"] for poi in shown):
            continue
        if not any(near(*other[:3]) and other[3:] == (side, to[1]) for other in found):
            found.append((*place, side, to[1]))
    text = "-- {continent, x, y, 1 = Alliance 2 = Horde 0 = both, where to}\nns.MAP_PORTALS = {\n"
    for continent, x, y, side, to in sorted(found):
        text += f'    {{{continent}, {x}, {y}, {side}, "{to}"}},\n'
    print(len(found), "portals")
    return text + "}\n"

write("", "MapData.lua", "-- Made by tools/mapdata.py, not by hand. [art of a map] = areas as width:height:x:y:files, 7+3 means 7, 8 and 9.",
      "ns.MAP_AREAS = {\n", "}\n" + portals("?product=wow"))
write("?product=wowf", "MapDataForever.lua", "-- Made by tools/mapdata.py, not by hand: the maps of WoW Forever, which share no number with the others.",
      "for art, areas in pairs({\n", "}) do\n    ns.MAP_AREAS[art] = areas\nend\n" + travel("?product=wowf"))
