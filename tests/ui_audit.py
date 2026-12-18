#!/usr/bin/env python3
"""The UI and menu audit (nate 2026-12-18: "did you do a ui, menu audit too?", "i meant like full game audit").

Reads the uishot JSON of every screen and panel drawn at several device sizes (tests/ui_audit.sh runs uishot for
them) and lists what a player would trip over, ranked:
  Critical  the screen errors while it opens
  High      a button off the screen (outside any scroll area), two buttons on top of each other (a tap hits the
            wrong one), a panel with no visible way to close it
  Medium    a button under the touch size on a phone, text that does not fit its box
  Low       text under a readable size
Usage: python3 tests/ui_audit.py out.md shots_pc.json:PC shots_phone.json:Phone ...
"""
import json
import math
import re
import sys

PANELS_NEED_CLOSE = {
    "gear", "loadout", "shop", "settings", "journal", "map", "creator", "pass", "contracts", "badges",
    "shop_emotes", "journal_jobs", "journal_rogues", "journal_rep", "journal_lore", "emotes", "photo", "daily", "duel",
}
CLOSE_WORDS = re.compile(r"^\s*(CLOSE|BACK|DONE|X|✕|×|<|‹|CANCEL|EXIT|LEAVE|OK|GOT IT|CONTINUE|PLAY)\b", re.I)
BUTTONS = {"TextButton", "ImageButton"}


def walk(node, clip, screen, out, parents):
    x, y, w, h = node.get("x", 0), node.get("y", 0), node.get("w", 0), node.get("h", 0)
    rect = (x, y, x + w, y + h)
    out.append((node, clip, screen, tuple(parents)))
    kid_clip = clip
    if node.get("clip") or node.get("class") == "ScrollingFrame":
        kid_clip = rect if clip is None else (max(clip[0], rect[0]), max(clip[1], rect[1]), min(clip[2], rect[2]), min(clip[3], rect[3]))
    for k in node.get("kids", []):
        walk(k, kid_clip, screen, out, parents + [id(node)])


def inter(a, b):
    return max(0, min(a[2], b[2]) - max(a[0], b[0])) * max(0, min(a[3], b[3]) - max(a[1], b[1]))


def text_fits(n):
    t = n.get("text") or ""
    size = n.get("size") or 0
    if not t or not size or n.get("textT", 0) >= 0.99:
        return True
    w, h = n.get("w", 0), n.get("h", 0)
    pad = n.get("pad") or [0, 0, 0, 0]
    w -= pad[0] + pad[2]
    h -= pad[1] + pad[3]
    if w <= 4 or h <= 4:
        return True
    em = 0.52 if (n.get("font") or "").startswith("Gotham") else 0.47
    longest = max(len(s) for s in t.split("\n"))
    need = longest * size * em
    if n.get("wrap"):
        lines = sum(max(1, math.ceil(len(s) * size * em / max(w, 1))) for s in t.split("\n"))
        return lines * size * 1.15 <= h * 1.25 + 2
    return need <= w * 1.2 + 4 and size * 1.0 <= h * 1.25 + 2


def audit(shots, device):
    found = []
    for shot in shots:
        scene = shot.get("scene", "?")
        W, H = shot["w"], shot["h"]
        phone = H < 500
        for e in shot.get("errors", []):
            found.append(("Critical", device, scene, "the screen errors while it opens: " + e[:120]))
        flat = []
        for r in shot.get("roots", []):
            walk(r, None, r.get("screen"), flat, [])
        buttons = []
        has_close = False
        # covers: opaque fills drawn later (a panel over the HUD). A button mostly under one is not reachable, so it
        # is no overlap and no off-screen problem (the panel is what the player sees and taps)
        covers = []
        for idx, (n, clip, screen, parents) in enumerate(flat):
            if n.get("bgT", 1) <= 0.3 and not n.get("deco") and n.get("w", 0) * n.get("h", 0) > 4000:
                covers.append((idx, (n["x"], n["y"], n["x"] + n["w"], n["y"] + n["h"]), id(n)))

        def covered(idx, rect, node_id, parents):
            area = max(1, (rect[2] - rect[0]) * (rect[3] - rect[1]))
            for cidx, crect, cid in covers:
                if cidx <= idx or cid in parents:
                    continue
                if inter(rect, crect) / area >= 0.6:
                    # a later fill that is not inside this button
                    owner = flat[cidx][3]
                    if node_id in owner:
                        continue
                    return True
            return False

        for idx, (n, clip, screen, parents) in enumerate(flat):
            if n.get("deco"):
                continue
            x, y, w, h = n.get("x", 0), n.get("y", 0), n.get("w", 0), n.get("h", 0)
            if w <= 0 or h <= 0:
                continue
            rect = (x, y, x + w, y + h)
            visible_rect = rect if clip is None else (max(rect[0], clip[0]), max(rect[1], clip[1]), min(rect[2], clip[2]), min(rect[3], clip[3]))
            hidden_by_scroll = clip is not None and (visible_rect[2] <= visible_rect[0] or visible_rect[3] <= visible_rect[1])
            label = (n.get("text") or n.get("name") or "?").replace("\n", " ")[:40]
            if n.get("class") in BUTTONS and n.get("bgT", 0) < 0.99 or (n.get("class") in BUTTONS and n.get("text")):
                if not hidden_by_scroll and not covered(idx, rect, id(n), parents):
                    out_px = max(0 - x, 0 - y, x + w - W, y + h - H)
                    if out_px > 6 and clip is None:
                        found.append(("High", device, scene, f'the button "{label}" ({n.get("name")}) is {out_px:.0f} px off the screen'))
                    if phone and min(w, h) < 30:
                        found.append(("Medium", device, scene, f'the button "{label}" ({n.get("name")}) is {min(w, h):.0f} px, small for a thumb'))
                    buttons.append((n, visible_rect, screen, parents, label))
                if CLOSE_WORDS.match(n.get("text") or "") or re.search(r"close|back", n.get("name") or "", re.I):
                    has_close = True
            if n.get("text") and not hidden_by_scroll and n.get("textT", 0) < 0.99:
                if not text_fits(n):
                    found.append(("Medium", device, scene, f'the text "{label}" ({n.get("name")}) does not fit its box'))
                if (n.get("size") or 99) < (9 if phone else 10) and len((n.get("text") or "").strip()) > 1:
                    found.append(("Low", device, scene, f'the text "{label}" ({n.get("name")}) is {n.get("size"):.0f} px'))
        # two buttons on top of each other (not one inside the other)
        for i in range(len(buttons)):
            a = buttons[i]
            for j in range(i + 1, len(buttons)):
                b = buttons[j]
                if id(a[0]) in b[3] or id(b[0]) in a[3]:
                    continue
                ov = inter(a[1], b[1])
                small = min((a[1][2] - a[1][0]) * (a[1][3] - a[1][1]), (b[1][2] - b[1][0]) * (b[1][3] - b[1][1]))
                if small > 0 and ov / small > 0.35:
                    # two screens: the later one (an open panel) is drawn over the HUD and takes the tap, so a HUD
                    # button partly under it is only hidden there. The top row (Dock) stays in use while a panel is
                    # open, so a panel over it is still a High.
                    if a[2] != b[2] and "Dock" not in (a[2], b[2]):
                        found.append(("Low", device, scene, f'"{a[4]}" ({a[2]}) is partly under "{b[4]}" ({b[2]}), which is drawn on top'))
                    else:
                        found.append(("High", device, scene, f'the buttons "{a[4]}" and "{b[4]}" lie on top of each other'))
        if scene in PANELS_NEED_CLOSE and not has_close:
            found.append(("High", device, scene, "no visible way to close this panel"))
    return found


def main():
    out = sys.argv[1]
    allf = []
    counts = []
    for arg in sys.argv[2:]:
        path, device = arg.rsplit(":", 1)
        shots = json.load(open(path))
        counts.append(f"{device} {len(shots)} screens")
        allf += audit(shots, device)
    order = {"Critical": 0, "High": 1, "Medium": 2, "Low": 3}
    seen = set()
    uniq = []
    for f in sorted(allf, key=lambda f: (order[f[0]], f[2], f[3], f[1])):
        key = (f[0], f[2], f[3])
        if key in seen:
            continue
        seen.add(key)
        same = sorted({g[1] for g in allf if (g[0], g[2], g[3]) == key})
        uniq.append((f[0], ", ".join(same), f[2], f[3]))
    by = {k: sum(1 for f in uniq if f[0] == k) for k in order}
    lines = ["# Capeline UI and menu audit", "",
             "Written by `bash tests/ui_audit.sh` (every screen and panel drawn headless by tests/uishot.luau at each size, then tests/ui_audit.py).", "",
             f"**Findings:** {by['Critical']} Critical, {by['High']} High, {by['Medium']} Medium, {by['Low']} Low.", "",
             "**Drawn:** " + "; ".join(counts) + ".", ""]
    for sev in order:
        rows = [f for f in uniq if f[0] == sev]
        if rows:
            lines.append(f"## {sev}")
            for f in rows:
                lines.append(f"- **{f[2]}** ({f[1]}): {f[3]}")
            lines.append("")
    open(out, "w").write("\n".join(lines) + "\n")
    print(f"{len(uniq)} findings ({by['Critical']} Critical, {by['High']} High), report at {out}")


if __name__ == "__main__":
    main()
