# patch.py: puts a few re-rendered or new tiles into the existing sheets without re-rendering every cell (the
# cells in art/thumbs/cells are not committed, so a full thumbs.py run needs every Blender set rendered first).
# Reads art/thumbs/pieces.json and whatever renders are in art/thumbs/cells; for each creator piece whose render is
# there: replaces its cell if Config.Thumbs has one, else takes the first free cell before the pose sheet. Changed
# sheets get id 0 in art/thumbs/sheets.json and Config.Thumbs (run art/thumbs/upload.py, then this again with
# --ids to write the new ids). New weapons with a render and no cell go on a fresh sheet after the last.
# Run from the repo root: python3 art/thumbs/patch.py [--ids]
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import thumbs as T  # noqa: E402

CFG = os.path.join(T.ROOT, "src", "config", "Thumbs.luau")


def read_cfg():
    s = open(CFG).read()
    ids = [int(x) for x in re.findall(r"\d+", s.split("sheets = {", 1)[1].split("}", 1)[0])]
    cells = {k: int(v) for k, v in re.findall(r'\["([^"]+)"\] = (\d+),', s)}
    return ids, cells


def main():
    ids, cells = read_cfg()
    rec = T.load(os.path.join(T.ART, "thumbs", "sheets.json"))
    if "--ids" in sys.argv:
        ids = [rec["Thumbs_%d.png" % (i + 1)]["id"] for i in range(len(ids))]
        T.write_config(ids, cells)
        import json
        with open(os.path.join(T.ART, "thumbs", "ids.json"), "w") as fh:
            json.dump({"rbxassetid://%d" % i: os.path.join("art", "export", "thumbs", "Thumbs_%d.png" % (s + 1))
                       for s, i in enumerate(ids) if i}, fh, indent=1, sort_keys=True)
        print("ids written", ids)
        return
    per = T.PER * T.PER
    P = T.load(os.path.join(T.ART, "thumbs", "pieces.json"))
    poses = [v for k, v in cells.items() if k.startswith("emote/")]
    pose_sheet = min((v - 1) // per for v in poses) if poses else len(ids)
    used = set(cells.values())
    free = [c for c in range(1, pose_sheet * per + 1) if c not in used]
    # then the free cells on sheets added after the pose sheets (the look-alike pieces' sheet, 2026-11-21)
    last_pose = max((v - 1) // per for v in poses) if poses else len(ids) - 1
    free += [c for c in range((last_pose + 1) * per + 1, len(ids) * per + 1) if c not in used]
    sheets = {}
    changed = []
    done = set()
    for p in P["creator"]:
        key = p.get("key")
        if not key or key in done:
            continue
        if p["tab"] == "trail" or p["tab"] == "aura":
            # the drawn effect tiles (2026-11-21: new auras and trails), only for pieces without a cell yet
            if key in cells and key not in os.environ.get("THUMB_REDO", "").split(","):
                continue
            if p["tab"] == "trail":
                art = T.trail(p["kit"])
                im = T.card(art, T.CARD["trail"], fit=0.9, outline=3) if art else None
            else:
                layers = P["auras"].get(p["kit"])
                im = T.card(T.aura(p["kit"], layers), T.CARD["fx"], fit=0.92, outline=2) if layers else None
            if im is None:
                continue
        elif p["tab"] == "emblem":
            # the drawn emblem tiles (gaps58: the friend emblems), only for pieces without a cell yet
            if key in cells and key not in os.environ.get("THUMB_REDO", "").split(","):
                continue
            art = T.emblem(p["kit"])
            if art is None:
                continue
            im = T.card(art, T.CARD.get(T.AREA.get("emblem", "torso"), T.PAPER), fit=0.8)
        elif p["tab"] not in T.SETS:
            continue
        else:
            src = T.render_cell(T.SETS[p["tab"]], p["kit"])
            if src is None:
                continue
            im = T.framed_render(src, T.CARD.get(T.AREA.get(p["tab"], "torso"), T.PAPER))
        done.add(key)
        if key not in cells:
            if not free:
                # every sheet is full (2026-11-21, the look-alike pieces): a new blank sheet after the last
                free = list(range(len(ids) * per + 1, (len(ids) + 1) * per + 1))
                ids.append(0)
            cells[key] = free.pop(0)
        s, k = divmod(cells[key] - 1, per)
        if s not in sheets:
            path = os.path.join(T.OUT, "Thumbs_%d.png" % (s + 1))
            sheets[s] = (T.Image.open(path).convert("RGBA") if os.path.exists(path) else
                         T.Image.new("RGBA", (T.PER * T.CELL, T.PER * T.CELL), (0, 0, 0, 0)))
        x, y = (k % T.PER) * T.CELL, (k // T.PER) * T.CELL
        sheets[s].paste(T.Image.new("RGBA", (T.CELL, T.CELL), (0, 0, 0, 0)), (x, y))
        sheets[s].alpha_composite(im, (x, y))
        changed.append(key)
    # new weapons (2026-11-21, the arsenal 4: `weapons.py --thumbs --only 37,38,39,40`): a weapon with a render and no
    # cell goes on a fresh sheet after the last, so no uploaded sheet changes (the shop's weapon tiles reuse them)
    fresh = []
    for w in P["weapons"]:
        if w["key"] in cells:
            continue
        src = T.render_cell(["weapons"], str(w["id"]))
        if src is None:
            continue
        if not fresh:
            fresh = list(range(len(ids) * per + 1, (len(ids) + 1) * per + 1))
            ids.append(0)
        cells[w["key"]] = fresh.pop(0)
        s, k = divmod(cells[w["key"]] - 1, per)
        if s not in sheets:
            sheets[s] = T.Image.new("RGBA", (T.PER * T.CELL, T.PER * T.CELL), (0, 0, 0, 0))
        im = T.card(src.crop(src.getbbox() or (0, 0, 1, 1)), T.CARD["weapon"], fit=0.84)
        sheets[s].alpha_composite(im, ((k % T.PER) * T.CELL, (k // T.PER) * T.CELL))
        changed.append(w["key"])
    # new emotes (gaps58: Hero Pass season 2): a pose with a render and no cell takes the next free cell after the
    # last pose tile on the pose sheets (else a fresh sheet), framed as thumbs.pose_tiles frames them
    pose_free = [c for c in range(max(poses) + 1, (last_pose + 1) * per + 1) if c not in used] if poses else []
    redo = os.environ.get("THUMB_REDO", "").split(",")
    for t in T.pose_tiles({"poses": [q for q in P.get("poses", []) if q["key"] not in cells or q["key"] in redo]}):
        key, im = t[0], t[1]
        if key in cells:
            s, k = divmod(cells[key] - 1, per)
            if s not in sheets:
                sheets[s] = T.Image.open(os.path.join(T.OUT, "Thumbs_%d.png" % (s + 1))).convert("RGBA")
            x, y = (k % T.PER) * T.CELL, (k // T.PER) * T.CELL
            sheets[s].paste(T.Image.new("RGBA", (T.CELL, T.CELL), (0, 0, 0, 0)), (x, y))
            sheets[s].alpha_composite(im, (x, y))
            changed.append(key)
            continue
        if not pose_free:
            pose_free = list(range(len(ids) * per + 1, (len(ids) + 1) * per + 1))
            ids.append(0)
        cells[key] = pose_free.pop(0)
        s, k = divmod(cells[key] - 1, per)
        if s not in sheets:
            path = os.path.join(T.OUT, "Thumbs_%d.png" % (s + 1))
            sheets[s] = (T.Image.open(path).convert("RGBA") if os.path.exists(path) else
                         T.Image.new("RGBA", (T.PER * T.CELL, T.PER * T.CELL), (0, 0, 0, 0)))
        sheets[s].alpha_composite(im, ((k % T.PER) * T.CELL, (k // T.PER) * T.CELL))
        changed.append(key)
    for s, im in sheets.items():
        name = "Thumbs_%d.png" % (s + 1)
        im.save(os.path.join(T.OUT, name))
        rec[name] = {"hash": T.sheet_hash(im), "id": 0}
        ids[s] = 0
    import json
    with open(os.path.join(T.ART, "thumbs", "sheets.json"), "w") as fh:
        json.dump(rec, fh, indent=1, sort_keys=True)
    T.write_config(ids, cells)
    print("patched %d tiles on sheets %s" % (len(changed), sorted(s + 1 for s in sheets)), changed)


if __name__ == "__main__":
    main()
