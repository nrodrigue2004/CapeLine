"""Put the ids of nate's gaps129 upload (ids.json: file name -> image asset id) into the game:
the 106 people's Shirt and Pants halves into Config.ClothesSplit (their side by side image id -> the halves), the
three cursors into Config.Ui.cursor.

    python3 -I art/upload/apply_gaps129.py path/to/ids.json
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ids = json.load(open(sys.argv[1], encoding="utf-8-sig"))
ids = {k: int(str(v).strip()) for k, v in ids.items()}

looks = open(os.path.join(ROOT, "src", "config", "NpcLooks.luau")).read()
people = dict(re.findall(r"\n\t\t([A-Za-z0-9_]+) = \{ clothes = (\d+)", looks))
split_path = os.path.join(ROOT, "src", "config", "ClothesSplit.luau")
split = open(split_path).read()
have = set(int(x) for x in re.findall(r"\[(\d+)\] = \{", split))
rows = []
missing = []
for name, combined in sorted(people.items()):
    combined = int(combined)
    if combined in have:
        continue
    s, p = ids.get(name + "_Shirt.png"), ids.get(name + "_Pants.png")
    if not (s and p):
        missing.append(name)
        continue
    rows.append("\t[%d] = { %d, %d }, -- %s (gaps129)" % (combined, s, p, name))
if rows:
    i = split.rstrip().rfind("}")
    split = split[:i].rstrip("\n") + "\n" + "\n".join(rows) + "\n}\n"
    open(split_path, "w").write(split)

ui_path = os.path.join(ROOT, "src", "config", "Ui.luau")
ui = open(ui_path).read()
cur = {k: ids.get(f) for k, f in (("normal", "Cursor.png"), ("hover", "CursorHover.png"), ("press", "CursorPress.png"))}
if all(cur.values()):
    ui = re.sub(r"cursor = \{ normal = \d+, hover = \d+, press = \d+,",
                "cursor = { normal = %d, hover = %d, press = %d," % (cur["normal"], cur["hover"], cur["press"]), ui, count=1)
    open(ui_path, "w").write(ui)
print("split rows added:", len(rows), "still missing:", missing, "cursor:", cur)
