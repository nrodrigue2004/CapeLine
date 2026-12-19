"""The side quests' people in Roblox catalog clothes (nate, 2026-12-19: the 102 drawn outfits that were never
uploaded give way to real catalog Shirt and Pants; the story cast keeps its own suits).

art/clothes/catalog_people.json names each person's catalog Shirt and Pants (picked by search, filtered for
brands, shows and logos, checked to cover the torso, sleeves and legs, and looked over front and back). Each
item's template image id goes into Config.ClothesSplit under that person's clothes id, so NpcRig.dress wears it as
a real Shirt and Pants on Roblox's own body. Rows this script wrote end in "(catalog)" and are rewritten each run.

    python3 -I art/clothes/catalog_people.py
"""
import json
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
picks = json.load(open(os.path.join(ROOT, "art", "clothes", "catalog_people.json"), encoding="utf-8"))
looks = open(os.path.join(ROOT, "src", "config", "NpcLooks.luau"), encoding="utf-8").read()
people = dict(re.findall(r"\n\t\t([A-Za-z0-9_]+) = \{ clothes = (\d+)", looks))
path = os.path.join(ROOT, "src", "config", "ClothesSplit.luau")
lines = [ln for ln in open(path, encoding="utf-8").read().rstrip().split("\n") if not ln.endswith("(catalog)")]
have = set(int(x) for x in re.findall(r"\[(\d+)\] = \{", "\n".join(lines)))
rows = []
for name in sorted(picks):
    p = picks[name]
    cid = int(people[name])
    if cid in have:
        raise SystemExit(f"{name} already has its own uploaded Shirt and Pants")
    rows.append(
        "\t[%d] = { %d, %d }, -- %s: catalog Shirt %d, Pants %d (catalog)"
        % (cid, p["shirt"]["template"], p["pants"]["template"], name, p["shirt"]["id"], p["pants"]["id"])
    )
assert lines[-1].strip() == "}"
open(path, "w", encoding="utf-8").write("\n".join(lines[:-1] + rows + ["}"]) + "\n")
print(len(rows), "catalog rows")
