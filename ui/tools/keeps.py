#!/usr/bin/env python3
"""Weapons and armour of WoW Forever that can't be disenchanted, written into SlideUI/Professions.lua.

keeps.py [ItemSparse.csv]   Without a file it is fetched from wago.tools.
"""
import csv, io, pathlib, re, sys, urllib.request

URL = "https://wago.tools/db2/ItemSparse/csv?product=wowf"
NO_DISENCHANT, WORN = 0x8000, {1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 20, 21, 22, 23, 25, 26}
DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"


def short(number):
    text = ""
    while number:
        number, rest = divmod(number, 36)
        text = DIGITS[rest] + text
    return text


if len(sys.argv) > 1:
    source = open(sys.argv[1], encoding="utf-8-sig")
else:
    request = urllib.request.Request(URL, headers={"User-Agent": "Mozilla/5.0"})
    source = io.StringIO(urllib.request.urlopen(request, timeout=300).read().decode("utf-8-sig"))
ids = sorted(int(row["ID"]) for row in csv.DictReader(source)
             if row["OverallQualityID"] in "234" and int(row["InventoryType"]) in WORN and int(row["Flags_0"]) & NO_DISENCHANT)
assert len(ids) > 1000, len(ids)
steps = [short(b - a) for a, b in zip([0] + ids, ids)]
file = pathlib.Path(__file__).parent.parent / "SlideUI" / "Professions.lua"
text = file.read_text()
new, count = re.subn(r"(-- KEEPS BEGIN[^\n]*\n).*?(-- KEEPS END)", lambda m: m[1] + 'local KEEPS = "' + " ".join(steps) + '"\n' + m[2], text, flags=re.S)
assert count == 1
file.write_text(new)
print(len(ids), "items")
