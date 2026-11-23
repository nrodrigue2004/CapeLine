# actprops.py: the third set of pocket props (missions lane, 2026-11-23): Acts 2 and 3's pockets, built with Act 2
# and 3's missions on box kits (PLACEHOLDER ART until now), dressed the way the first two sets are. Loaded by
# art/blender/pocketprops.py (--set 3), which hands it its helpers (box, cyl, bar, frame, body ...); each look is
# built over the exact boxes it covers (art/export/pockets/layout.json), front at -z, about its frame's middle.
# * The Archive (Act 2, mission 3): PkVaultDoor (the round vault door, also the Spark Vault's), PkArchConsole
#   (Crane's console on its desk), PkArchScanner (the security scanner posts), PkReadTable (reading tables with a
#   green banker's lamp), PkStacks (the long shelf rows full of files and boxes, both faces), PkArchCabinet (the back
#   hall's filing cabinets, Crane navy with brass labels).
# * The Old Grounds (Act 2, mission 4): PkRingLight (the training ring's floodlights), PkProjector (the grounds' old
#   hologram projectors), PkMainProjector (the main one on its plinth), PkGateFallen and PkGatePost (the Vigil's
#   broken gate), PkCache (the Syndicate's crates), PkSparkTech (old Spark tech: a battered case with its cell
#   glowing), PkHurdle, PkClimbWall (holds and a rope), PkOldTower (the cracked training tower), PkBleachers (ruined
#   stands), PkFence and PkRuinWall / PkRuinWallShort (cracked, mossy, broken tops).
# * Confession's park (Act 2, mission 5; its pocket fallback): PkMemorialStone (the old memorial stone: a carved
#   granite slab with the Vigil's star, a bronze plaque and the flowers), PkParkBench, PkParkLamp.
# * The Spark Vault (Act 3, mission 1): PkCellRack (the long cell racks: plated backs, rails and housings round the
#   cell lights, which stay the glowing parts), PkCellCrate (a crate of filled cells), PkPod (the prisoners' pods),
#   PkPen (the holding pen's bars), PkCellTank (the big cell tank on the back wall).
# * The Core (Act 3, missions 5 and 6): PkCore (the fused core in its clamp ring), PkPylon (the conduit pylons),
#   PkTap (conduit taps), PkCaptiveRig (the machines the captives are strapped to), PkCoreConsole, PkSummitLift
#   (the lift doors), PkParapet (the summit's parapet).
# Neon pieces stay flat glowing colours (never baked); everything else bakes one texture set a look (hbake.py).
import math
import random


def setup(g):
    globals().update({k: v for k, v in g.items() if not k.startswith("__")})
    globals()["lump"] = g["rk"].lump
    rounded = g["box"]

    def box(sx, sy, sz, x, y, z, rgb, mat="SmoothPlastic", bev=0.08, pat=None, tint=False):
        """A bevelled box, or a plain one (12 triangles) for the small trims and anything barely bevelled: phones."""
        if bev < 0.05 or min(sx, sy, sz) < 0.3:
            return flat_box(sx, sy, sz, x, y, z, rgb, mat, pat)
        return rounded(sx, sy, sz, x, y, z, rgb, mat, bev, pat, tint)

    globals()["box"] = box


NAVYC = (34, 46, 98)
BRASS = (214, 168, 74)
SPARKC = (160, 230, 255)
GRANITE = (150, 148, 150)
MOSS = (96, 132, 70)
PAPER = (240, 232, 206)
GREENLAMP = (40, 120, 80)
CONC = (184, 178, 168)
DCONC = (138, 132, 124)


def boxes(name):
    return look_of(name)["boxes"]


def crane_mark(x, y, z, r, face=-1):
    """Crane Industries' C (a white open ring on a navy plate) facing -z (face -1) or +z."""
    plate = box(r * 2.4, r * 2.4, 0.12, x, y, z, NAVYC, "SmoothPlastic", 0.04)
    ring = TOR(r, r * 0.26, x, y, z + face * 0.08, axis="z", segs=18, csegs=4, arc=math.radians(290))
    turn(ring, "z", 35, pivot=(x, y, z))
    return [plate, P(ring, WHITE)]


# ================================================================ the Archive
def vault_door():
    """The round vault door rolled aside: a thick steel disc with a stepped rim, radial bolts, the locking spokes and
    wheel, the Crane mark, standing on its rolling track."""
    name = "PkVaultDoor"
    sx, sy, sz = frame(name)
    hy, hz = sy / 2, sz / 2
    r = min(sx, sy) / 2 - 0.8
    parts = [cyl(r, sz - 0.8, 0, 0.1, 0, bright(STEEL, 1.02), "Metal", segs=40, axis="z")]
    parts.append(cyl(r - 1.6, 0.5, 0, 0.1, -hz + 0.55, STEEL, "Metal", segs=36, axis="z"))
    parts.append(cyl(r - 4.0, 0.4, 0, 0.1, -hz + 0.25, bright(STEEL, 0.88), "Metal", segs=32, axis="z"))
    parts.append(cyl(r - 1.6, 0.5, 0, 0.1, hz - 0.55, STEEL, "Metal", segs=36, axis="z"))
    parts.append(P(TOR(r - 0.5, 0.35, 0, 0.1, -hz + 0.45, axis="z", segs=40, csegs=4), DSTEEL, "Metal"))
    for k in range(16):
        a = k * math.pi / 8
        parts.append(cyl(0.45, 0.3, math.cos(a) * (r - 1.0), 0.1 + math.sin(a) * (r - 1.0), -hz + 0.2, GOLD, "Metal", segs=8, axis="z"))
        if k % 2 == 0:  # the locking bolts out of the rim
            ob = C(0.55, 1.2, 0, 0, 0, segs=8, axis="x")
            turn(ob, "z", math.degrees(a))
            parts.append(P(shift(ob, rb(math.cos(a) * (r + 0.1), 0.1 + math.sin(a) * (r + 0.1), 0)), DSTEEL, "Metal"))
    # the wheel and its spokes, the hub with the Crane mark
    parts.append(P(TOR(3.0, 0.32, 0, 0.1, -hz - 0.1, axis="z", segs=28, csegs=5), RED, "Metal"))
    for k in range(6):
        a = k * math.pi / 3
        parts.append(bar(0, 0.1, -hz - 0.1, math.cos(a) * 3.0, 0.1 + math.sin(a) * 3.0, -hz - 0.1, 0.16, RED))
    parts.append(cyl(1.3, 0.4, 0, 0.1, -hz - 0.05, DSTEEL, "Metal", segs=16, axis="z"))
    parts += crane_mark(0, 0.1, -hz - 0.3, 0.45)
    # the rolling track and its feet
    parts.append(box(sx, 0.6, sz + 0.4, 0, -hy + 0.3, 0, IRON, "Metal", 0.06, pat="hazard"))
    for s in (-1, 1):
        parts.append(cyl(0.7, sz - 0.4, s * 4.0, -hy + 0.9, 0, INK, "Metal", segs=12, axis="z"))
    body(name, parts)


def arch_console():
    """Crane's archive console: a dark wood desk with brass trim and drawers, a curved screen bank on top (the
    screen glows where the old glow part was), a keyboard and a stack of files."""
    name = "PkArchConsole"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    desk, scr = boxes(name)
    dy = desk["at"][1] + desk["size"][1] / 2
    wood = bright(DWOOD, 0.9)
    parts = [box(sx, 0.4, sz, 0, dy - 0.2, 0, wood, "Wood", 0.1, pat="wood")]
    for s in (-1, 1):
        parts.append(box(4.6, dy - 0.4 + hy, sz - 0.4, s * (hx - 2.5), (-hy + dy - 0.4) / 2, 0, wood, "Wood", 0.08, pat="wood"))
        for k in range(3):
            y = -hy + 0.8 + k * 1.1
            parts.append(box(3.8, 0.9, 0.12, s * (hx - 2.5), y, -hz + 0.12, bright(wood, 1.15), "Wood", 0.04))
            parts.append(box(0.8, 0.14, 0.12, s * (hx - 2.5), y + 0.1, -hz + 0.02, BRASS, "Metal", 0.02))
    parts.append(box(sx - 9.4, 0.3, 0.3, 0, dy - 0.6, -hz + 0.3, BRASS, "Metal", 0.04))
    parts.append(box(sx - 9.4, dy - 0.6 + hy, 0.3, 0, (-hy + dy - 0.6) / 2, hz - 0.3, wood, "Wood", 0.04))
    parts.append(box(sx, 0.16, sz + 0.1, 0, dy - 0.45, 0, BRASS, "Metal", 0.02))
    # the screen bank's housing round the glowing screen, its stand
    w, h, _ = scr["size"]
    _, gy, gz = scr["at"]
    parts.append(box(w + 0.8, h + 0.8, 0.5, 0, gy, gz + 0.1, INK, "Metal", 0.12))
    parts.append(box(1.6, gy - h / 2 - dy, 0.8, 0, (dy + gy - h / 2) / 2, gz + 0.1, DSTEEL, "Metal", 0.06))
    for s in (-1, 1):
        side = box(3.2, h * 0.8, 0.4, 0, 0, 0, INK, "Metal", 0.1)
        turn(side, "up", s * -28)
        parts.append(shift(side, rb(s * (w / 2 + 1.7), gy - 0.2, gz - 0.6)))
    parts.append(box(5.0, 0.2, 1.6, 0, dy + 0.1, -0.8, DSTEEL, "SmoothPlastic", 0.06))
    parts.append(flat_box(4.4, 0.1, 1.0, 0, dy + 0.25, -0.9, CREAM, "SmoothPlastic", pat="grate"))
    for k, c in enumerate((PAPER, (210, 190, 150), PAPER, (180, 70, 60))):
        parts.append(box(2.0, 0.22, 2.6, -6.0 + k * 0.08, dy + 0.11 + k * 0.22, -0.6 + k * 0.1, c, "SmoothPlastic", 0.03))
    parts += crane_mark(0, -0.4, -hz - 0.02, 0.6)
    screen = [rbox(w, h, 0.12, 0, gy, gz - 0.2, bev=0.04)]
    side_scr = []
    for s in (-1, 1):
        ob = rbox(2.6, h * 0.65, 0.1, 0, 0, 0, bev=0.03)
        turn(ob, "up", s * -28)
        side_scr.append(shift(ob, rb(s * (w / 2 + 1.7), gy - 0.2, gz - 0.85)))
    body(name, parts, [("Screen", screen + side_scr, tuple(scr["rgb"]), "Neon", 0.0, False)])


def arch_scanner():
    """A security scanner post: a white column on a steel foot with a navy stripe and a grille, a sensor head with a
    red scanner eye ring (the old red glow's place)."""
    name = "PkArchScanner"
    sx, sy, sz = frame(name)
    hy = sy / 2
    post, glow = boxes(name)
    top = post["at"][1] + post["size"][1] / 2
    parts = [box(2.0, 0.5, 2.0, 0, -hy + 0.25, 0, DSTEEL, "Metal", 0.08)]
    parts.append(box(1.5, top - 0.5 + hy, 1.5, 0, (-hy + 0.5 + top) / 2, 0, WHITE, "SmoothPlastic", 0.2))
    parts.append(box(1.56, 3.0, 0.4, 0, -hy + 3.2, -0.6, NAVYC, "SmoothPlastic", 0.05))
    parts.append(box(0.9, 1.2, 0.1, 0, -hy + 5.4, -0.78, DSTEEL, "Metal", 0.03, pat="grate"))
    gy = glow["at"][1]
    parts.append(cyl(1.15, 0.3, 0, gy - 0.55, 0, DSTEEL, "Metal", segs=16))
    parts.append(cyl(1.15, 0.3, 0, gy + 0.55, 0, DSTEEL, "Metal", segs=16))
    parts.append(P(S(0.45, 0, gy + 0.55, 0, sc=(1, 0.9, 1), segs=12, rings=6), INK, "Metal"))
    eye = [cyl(1.1, 0.75, 0, gy, 0, (255, 255, 255), segs=16)]
    body(name, parts, [("Eye", eye, tuple(glow["rgb"]), "Neon", 0.0, False)])


def read_table():
    """A reading table: dark wood top on turned legs with a stretcher, open ledgers and papers, and a green banker's
    lamp (its bulb glows where the lamp glow was)."""
    name = "PkReadTable"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    tbl, lamp = boxes(name)
    ty = tbl["at"][1] + tbl["size"][1] / 2
    parts = [box(sx, 0.4, sz, 0, ty - 0.2, 0, bright(DWOOD, 0.95), "Wood", 0.12, pat="wood")]
    parts.append(box(sx - 0.8, 0.5, sz - 0.8, 0, ty - 0.65, 0, bright(DWOOD, 0.8), "Wood", 0.04))
    for cx in (-1, 1):
        for cz in (-1, 1):
            parts.append(cyl(0.3, ty - 0.4 + hy, cx * (hx - 0.8), (-hy + ty - 0.4) / 2, cz * (hz - 0.8), bright(DWOOD, 0.8), "Wood", segs=8, r2=0.22))
    parts.append(box(sx - 1.8, 0.3, 0.3, 0, -hy + 0.8, 0, bright(DWOOD, 0.8), "Wood", 0.04))
    # ledgers, a loose sheet, a pen
    for (x, z, ry, c) in ((-4.0, 0.6, 8, (120, 40, 40)), (3.4, -0.8, -12, NAVYC), (-1.2, -1.4, 20, PAPER)):
        ob = box(2.4, 0.2, 1.8, 0, 0, 0, c, "SmoothPlastic", 0.04)
        turn(ob, "up", ry)
        parts.append(shift(ob, rb(x, ty + 0.1, z)))
    parts.append(box(2.2, 0.06, 1.6, -4.0, ty + 0.23, 0.6, PAPER, "SmoothPlastic", 0.01))
    lx, ly, lz = lamp["at"]
    parts.append(cyl(0.6, 0.15, lx, ty + 0.08, lz, BRASS, "Metal", segs=12))
    parts.append(bar(lx, ty + 0.1, lz, lx, ly - 0.1, lz, 0.08, BRASS))
    shade = C(0.55, 0.5, 0, 0, 0, segs=12, axis="x", r2=0.55)
    shade.scale = (1, 1.6, 1)
    parts.append(P(shift(kit.apply_all(shade), rb(lx, ly + 0.15, lz)), GREENLAMP, "Glass"))
    bulb = [P(C(0.32, 1.0, lx, ly - 0.15, lz, segs=10, axis="x"), (255, 240, 190))]
    body(name, parts, [("Bulb", bulb, tuple(lamp["rgb"]), "Neon", 0.0, False)])


def stacks():
    """A long row of archive shelves (both faces): a dark wood frame with uprights every 10 studs and six shelves,
    each bay a run of file boxes, binders and rolled plans in a few colours; a brass bay plate on each end."""
    name = "PkStacks"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    wood = bright(DWOOD, 0.92)
    parts = [box(sx - 0.6, sy, sz - 0.4, 0, 0, 0, bright(DWOOD, 0.6), "Wood", 0.05)]  # the back panel
    for z in [(-hz + 0.3) + i * (sz - 0.6) / 12 for i in range(13)]:
        parts.append(box(sx, sy, 0.5, 0, 0, z, wood, "Wood", 0.06, pat="wood"))
    shelf_y = [-hy + 0.4 + k * 3.0 for k in range(6)] + [hy - 0.25]
    for y in shelf_y:
        parts.append(box(sx, 0.35, sz, 0, y, 0, wood, "Wood", 0.04, pat="wood"))
    rnd = random.Random(31)
    cols = [(196, 170, 120), (176, 150, 104), NAVYC, (130, 44, 40), (60, 96, 70), PAPER, (220, 200, 150)]
    bay = (sz - 0.6) / 12
    for side in (-1, 1):
        x = side * (hx - 0.9)
        for b in range(12):
            z0 = -hz + 0.3 + b * bay + 0.35
            for k in range(6):
                y0 = shelf_y[k] + 0.18
                z = z0
                while z < z0 + bay - 2.0:
                    kind = rnd.random()
                    room = z0 + bay - 0.45 - z
                    if kind < 0.5:  # a run of file boxes, a label each
                        n = rnd.randint(2, 3)
                        w, h = min(n * 1.8, room), rnd.uniform(1.7, 2.2)
                        c = rnd.choice(cols[:2] + [cols[6]])
                        parts.append(flat_box(1.5, h, w - 0.1, x, y0 + h / 2, z + w / 2, c))
                        parts.append(flat_box(0.06, 0.4, w - 0.9, x - side * 0.76, y0 + h * 0.6, z + w / 2, PAPER))
                    elif kind < 0.88:  # a run of binders
                        n = rnd.randint(8, 13)
                        c = rnd.choice(cols[2:5])
                        w = min(n * 0.35, room)
                        parts.append(flat_box(1.4, 2.3, w, x, y0 + 1.15, z + w / 2, c))
                    else:
                        w = 1.4
                    z += w + rnd.uniform(0.05, 0.6)
    for zs in (-1, 1):
        parts.append(box(2.0, 1.0, 0.1, 0, hy - 2.2, zs * (hz + 0.05), BRASS, "Metal", 0.02))
        parts.append(box(1.4, 0.16, 0.06, 0, hy - 2.1, zs * (hz + 0.12), INK, "SmoothPlastic", 0.0))
    body(name, parts)


def arch_cabinet():
    """A tall filing cabinet bank: Crane navy steel, four drawers with brass pulls and white card labels, a plinth."""
    name = "PkArchCabinet"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    parts = [box(sx, sy - 0.5, sz, 0, 0.25, 0, NAVYC, "Metal", 0.1)]
    parts.append(box(sx - 0.2, 0.5, sz - 0.4, 0, -hy + 0.25, 0.1, INK, "Metal", 0.04))
    parts.append(box(sx + 0.1, 0.3, sz + 0.1, 0, hy - 0.15, 0, DSTEEL, "Metal", 0.06))
    for col in (-1, 1):
        x = col * hx / 2
        for k in range(4):
            y = -hy + 0.5 + 1.15 + k * 2.2
            parts.append(box(hx - 0.4, 2.0, 0.2, x, y, -hz - 0.02, bright(NAVYC, 1.25), "Metal", 0.04))
            parts.append(box(1.6, 0.3, 0.3, x, y - 0.2, -hz - 0.2, BRASS, "Metal", 0.04))
            parts.append(box(1.4, 0.55, 0.06, x, y + 0.55, -hz - 0.12, PAPER, "SmoothPlastic", 0.01))
            parts.append(box(0.9, 0.08, 0.04, x, y + 0.55, -hz - 0.16, INK, "SmoothPlastic", 0.0))
    body(name, parts)


# ================================================================ the Old Grounds
def ring_light():
    """A training ring floodlight: a lattice-braced pole on a concrete foot, a crossarm with a big lamp head facing
    the ring (its lens glows where the glow was)."""
    name = "PkRingLight"
    sx, sy, sz = frame(name)
    hy = sy / 2
    pole, glow = boxes(name)
    gy = glow["at"][1]
    parts = [box(2.2, 0.8, 2.2, 0, -hy + 0.4, 0, CONC, "Concrete", 0.12, pat="formwork")]
    parts.append(cyl(0.45, gy - 0.6 + hy - 0.8, 0, (-hy + 0.8 + gy - 0.6) / 2, 0, (70, 100, 90), "Metal", segs=10, r2=0.35))
    for k in range(4):
        y = -hy + 2.0 + k * 1.8
        parts.append(P(TOR(0.48, 0.06, 0, y, 0, segs=10, csegs=3), DSTEEL, "Metal"))
    parts.append(box(2.3, 0.3, 0.4, 0, gy - 0.65, 0.3, DSTEEL, "Metal", 0.04))
    head = box(2.3, 1.0, 1.4, 0, gy, 0.1, INK, "Metal", 0.12)
    parts.append(head)
    for s in (-1, 1):
        parts.append(box(0.1, 0.9, 0.5, s * 1.05, gy, -0.75, DSTEEL, "Metal", 0.02))
    lens = [rbox(2.0, 0.8, 0.1, 0, gy, -0.62, bev=0.04)]
    body(name, parts, [("Lens", lens, tuple(glow["rgb"]), "Neon", 0.0, False)])


def projector():
    """One of the grounds' old hologram projectors: a post with a cable, a tilting projector head with a cooling
    fin stack and a blue lens ring (its lens glows where the glow was)."""
    name = "PkProjector"
    sx, sy, sz = frame(name)
    hy = sy / 2
    post, glow = boxes(name)
    gy = glow["at"][1]
    parts = [box(1.8, 0.4, 1.8, 0, -hy + 0.2, 0, DSTEEL, "Metal", 0.06)]
    parts.append(box(1.0, gy - 1.0 + hy - 0.4, 1.0, 0, (-hy + 0.4 + gy - 1.0) / 2, 0, (90, 96, 108), "Metal", 0.08, pat="rust"))
    parts.append(box(2.8, 1.8, 0.9, 0, gy, 0.05, bright(STEEL, 0.9), "Metal", 0.14, pat="rust"))
    for k in range(4):
        parts.append(box(2.4, 0.08, 0.2, 0, gy - 0.6 + k * 0.4, 0.55, DSTEEL, "Metal", 0.0))
    parts.append(P(TOR(0.7, 0.14, 0, gy, -0.45, axis="z", segs=16, csegs=4), DSTEEL, "Metal"))
    parts.append(bar(0.4, -hy + 0.4, 0.5, 0.6, gy - 0.6, 0.45, 0.07, INK, "Rubber"))
    lens = [cyl(0.62, 0.12, 0, gy, -0.48, (255, 255, 255), segs=16, axis="z")]
    body(name, parts, [("Lens", lens, tuple(glow["rgb"]), "Neon", 0.0, False)])


def main_projector():
    """The main projector on its plinth: a cracked concrete block with a Vigil star plaque, a big projector drum on a
    yoke, a lens bank glowing (the glow's place), cables."""
    name = "PkMainProjector"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    base, glow = boxes(name)
    by = base["at"][1] + base["size"][1] / 2
    parts = [box(sx, by + hy, sz, 0, (-hy + by) / 2, 0, CONC, "Concrete", 0.14, pat="formwork")]
    parts.append(box(3.0, 1.2, 0.1, 0, (-hy + by) / 2, -hz - 0.02, BRASS, "Metal", 0.03))
    parts.append(P(star(0.45, 0.2, 0.08, 0, (-hy + by) / 2, -hz - 0.08), INK))
    w, h, _ = glow["size"]
    gy = glow["at"][1]
    parts.append(box(w + 1.0, h + 0.4, 2.4, 0, gy, 0.9, bright(STEEL, 0.92), "Metal", 0.2, pat="rust"))
    for s in (-1, 1):
        parts.append(box(0.5, gy - by, 1.0, s * (w / 2 + 0.75), (by + gy) / 2, 0.9, DSTEEL, "Metal", 0.06))
        parts.append(cyl(0.5, 0.6, s * (w / 2 + 0.75), gy, 0.9, INK, "Metal", segs=10, axis="x"))
    for k in range(5):
        parts.append(box(w + 0.6, 0.1, 0.3, 0, gy - h / 2 + 0.4 + k * 0.8, 2.15, DSTEEL, "Metal", 0.0))
    parts.append(box(w + 0.4, h + 0.1, 0.3, 0, gy, -0.4, INK, "Metal", 0.06))
    lens = []
    for i in range(3):
        lens.append(cyl(0.9, 0.12, -w / 3 + i * w / 3, gy, -0.58, (255, 255, 255), segs=16, axis="z"))
    body(name, parts, [("Lens", lens, tuple(glow["rgb"]), "Neon", 0.0, False)])


def gate_fallen():
    """The Vigil's broken gate on the ground: a steel bar gate with a bent corner, its star crest, rust."""
    name = "PkGateFallen"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    parts = []
    for s in (-1, 1):
        parts.append(box(sx, 0.5, 0.5, 0, -hy + 0.25, s * (hz - 0.25), (110, 70, 54), "Metal", 0.06, pat="rust"))
    for i in range(14):
        x = -hx + 0.8 + i * (sx - 1.6) / 13
        parts.append(bar(x, -hy + 0.3, -hz + 0.3, x, -hy + 0.3, hz - 0.3, 0.14, (90, 64, 52), "Metal", 6))
    parts.append(box(0.6, 0.6, sz, -hx + 0.3, -hy + 0.3, 0, (110, 70, 54), "Metal", 0.06))
    bent = box(4.0, 0.5, 0.5, 0, 0, 0, (110, 70, 54), "Metal", 0.06)
    turn(bent, "z", 18)
    parts.append(shift(bent, rb(hx - 2.0, -hy + 0.85, 0)))
    parts.append(cyl(1.0, 0.3, 0, -hy + 0.55, 0, GOLD, "Metal", segs=16))
    parts.append(P(star(0.8, 0.35, 0.12, 0, -hy + 0.75, 0, axis="up"), (240, 236, 220)))
    body(name, parts)


def gate_post():
    """A gate pillar: cracked board-formed concrete with a cap, a stone ball (one knocked off), a hinge, moss."""
    name = "PkGatePost"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    parts = [box(sx - 0.3, sy - 1.2, sz - 0.3, 0, -0.6, 0, CONC, "Concrete", 0.1, pat="formwork")]
    parts.append(box(sx, 0.8, sz, 0, hy - 0.8, 0, DCONC, "Concrete", 0.1))
    parts.append(box(sx - 1.0, 0.4, sz - 1.0, 0, hy - 0.2, 0, DCONC, "Concrete", 0.08))
    parts.append(box(sx + 0.0, 1.0, sz, 0, -hy + 0.5, 0, DCONC, "Concrete", 0.1))
    for k in range(3):
        parts.append(box(sx - 0.2, 0.15, 0.1, 0, -hy + 6 + k * 5, -hz + 0.12, DCONC, "Concrete", 0.0))
    for y in (-hy + 5, hy - 6):
        parts.append(box(0.8, 1.0, 0.8, hx - 0.2, y, 0, IRON, "Metal", 0.06))
    rnd = random.Random(5)
    for k in range(5):
        parts.append(P(lump(rnd.uniform(1.0, 2.2), rnd.uniform(0.8, 1.6), 0.3, rnd.uniform(-1.5, 1.5), -hy + 1.1 + rnd.uniform(0, 3), -hz + 0.05, k, 0.1), MOSS, "Grass"))
    body(name, parts)


def cache():
    """A Syndicate cache: a wooden crate with steel corners, rope handles and a stencilled sword-and-coin hex mark."""
    name = "PkCache"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    parts = [box(sx - 0.2, sy - 0.2, sz - 0.2, 0, 0, 0, WOOD, "Wood", 0.08, pat="wood")]
    for cx in (-1, 1):
        for cz in (-1, 1):
            parts.append(box(0.5, sy, 0.5, cx * (hx - 0.25), 0, cz * (hz - 0.25), DSTEEL, "Metal", 0.04))
    for y in (-hy + 0.4, hy - 0.4):
        parts.append(box(sx, 0.4, sz, 0, y, 0, bright(DWOOD, 1.0), "Wood", 0.04))
    for s in (-1, 1):
        parts.append(P(TOR(0.45, 0.09, s * (hx + 0.05), 0.6, 0, axis="x", segs=10, csegs=4, arc=math.pi), (180, 150, 100), "Fabric"))
    hexm = C(0.9, 0.06, 0, 0.2, -hz - 0.03, segs=6, axis="z")
    parts.append(P(hexm, (40, 30, 50)))
    parts.append(box(0.18, 1.0, 0.05, 0, 0.2, -hz - 0.08, (200, 60, 200), "SmoothPlastic", 0.0))
    body(name, parts)


def spark_tech():
    """Old Spark tech: a battered Vigil field case, lid open, a Spark cell in its foam glowing inside (the glow's
    place); dents and a faded Vigil star."""
    name = "PkSparkTech"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    parts = [box(sx, sy * 0.55, sz, 0, -hy + sy * 0.275, 0, (120, 130, 110), "Metal", 0.14, pat="rust")]
    parts.append(box(sx - 0.4, 0.2, sz - 0.4, 0, -hy + sy * 0.55, 0, INK, "Fabric", 0.04))
    lid = box(sx, 0.3, sz, 0, 0, 0, (120, 130, 110), "Metal", 0.1, pat="rust")
    shift(lid, rb(0, 0, -hz))
    turn(lid, "x", -35)
    parts.append(shift(lid, rb(0, -hy + sy * 0.55 + 0.15, hz - 0.15)))
    parts.append(P(star(0.4, 0.18, 0.06, 0, -hy + sy * 0.3, -hz - 0.03), (220, 214, 180)))
    for s in (-1, 1):
        parts.append(box(0.3, 0.3, 0.6, s * 0.9, -hy + sy * 0.55, -hz - 0.1, DSTEEL, "Metal", 0.04))
    parts.append(cyl(0.6, 0.2, 0, -hy + sy * 0.55 + 0.1, 0, DSTEEL, "Metal", segs=12))
    parts.append(cyl(0.6, 0.2, 0, -hy + sy * 0.55 + 1.3, 0, DSTEEL, "Metal", segs=12))
    cell = [cyl(0.42, 1.1, 0, -hy + sy * 0.55 + 0.7, 0, (255, 255, 255), segs=12)]
    body(name, parts, [("Cell", cell, SPARKC, "Neon", 0.0, False)])


def hurdle():
    """A training hurdle: a striped bar on two A-frame feet."""
    name = "PkHurdle"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    parts = []
    n = 8
    for i in range(n):
        x0 = -hx + i * sx / n
        c = RED if i % 2 == 0 else WHITE
        parts.append(box(sx / n, 0.5, 0.5, x0 + sx / n / 2, hy - 0.3, 0, c, "SmoothPlastic", 0.04))
    for s in (-1, 1):
        x = s * (hx - 0.6)
        parts.append(bar(x, hy - 0.5, 0, x, -hy, -hz + 0.1, 0.12, DSTEEL))
        parts.append(bar(x, hy - 0.5, 0, x, -hy, hz - 0.1, 0.12, DSTEEL))
        parts.append(box(0.4, 0.15, sz, x, -hy + 0.08, 0, IRON, "Metal", 0.03))
    body(name, parts)


def climb_wall():
    """A climbing wall: brick core faced with plywood panels, bright holds, a frayed rope from the top beam."""
    name = "PkClimbWall"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    parts = [box(sx - 0.6, sy, sz, 0, 0, 0, (178, 82, 62), "Brick", 0.06, pat="brick")]
    for s in (-1, 1):
        parts.append(box(0.3, sy - 1.0, sz - 1.0, s * (hx - 0.15), -0.3, 0, (214, 176, 120), "Wood", 0.04, pat="wood"))
    parts.append(box(sx, 0.6, sz, 0, hy - 0.3, 0, (124, 82, 50), "Wood", 0.06))
    rnd = random.Random(12)
    for s in (-1, 1):
        for k in range(22):
            c = rnd.choice([RED, YELLOW, BLUE, (90, 200, 90), (230, 120, 40)])
            parts.append(P(S(0.28, s * (hx + 0.08), rnd.uniform(-hy + 1.2, hy - 1.6), rnd.uniform(-hz + 1.5, hz - 1.5), sc=(0.6, 1, 1.3), segs=6, rings=4), c))
    parts.append(T([(-hx - 0.2, hy - 0.6, 6), (-hx - 0.35, 0, 6.2), (-hx - 0.3, -hy + 2.0, 6.0)], 0.12, segs=5))
    parts[-1] = P(parts[-1], CANVAS, "Fabric")
    body(name, parts)


def old_tower():
    """The cracked training tower: brick walls with concrete floor bands and corners, dark window holes on every
    storey, a jagged crack down one face, a broken railing round the roof and a water tank and siren on top."""
    name = "PkOldTower"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    parts = [box(sx - 0.4, sy - 0.4, sz - 0.4, 0, -0.2, 0, (178, 82, 62), "Brick", 0.1, pat="brick")]
    for k in range(5):
        y = -hy + 0.6 + k * 9.6
        parts.append(box(sx, 0.9, sz, 0, y, 0, CONC, "Concrete", 0.08))
    parts.append(box(sx, 0.6, sz, 0, hy - 0.3, 0, DCONC, "Concrete", 0.08))
    for cx in (-1, 1):
        for cz in (-1, 1):
            parts.append(box(1.6, sy - 0.6, 1.6, cx * (hx - 0.8), -0.3, cz * (hz - 0.8), CONC, "Concrete", 0.08, pat="formwork"))
    holes = []
    for k in range(4):
        y = -hy + 5.4 + k * 9.6
        for face in range(4):
            for i in (-1, 0, 1):
                if face == 0 and k == 0 and i == 0:
                    continue
                w, h, d = 3.6, 4.4, 0.2
                if face < 2:
                    z = (-1 if face == 0 else 1) * (hz + 0.02)
                    holes.append(B(w, h, d, i * 8.5, y, z))
                    parts.append(box(w + 0.6, 0.4, 0.5, i * 8.5, y - h / 2 - 0.15, z, CONC, "Concrete", 0.04))
                else:
                    x = (-1 if face == 2 else 1) * (hx + 0.02)
                    holes.append(B(d, h, w, x, y, i * 8.5))
                    parts.append(box(0.5, 0.4, w + 0.6, x, y - h / 2 - 0.15, i * 8.5, CONC, "Concrete", 0.04))
    # the door on the front, the crack down its face (a jagged dark seam)
    holes.append(B(4.6, 7.0, 0.2, 0, -hy + 3.6, -hz - 0.02))
    pts, x = [], 3.0
    for k in range(14):
        y = hy - 1.0 - k * 2.6
        x += random.Random(k).uniform(-1.4, 1.4)
        pts.append((x, y))
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        L = math.hypot(x1 - x0, y1 - y0)
        ob = B(0.35, L, 0.1, 0, 0, 0)
        turn(ob, "z", math.degrees(math.atan2(-(x1 - x0), (y1 - y0))))
        holes.append(shift(ob, rb((x0 + x1) / 2, (y0 + y1) / 2, -hz - 0.06)))
    # roof: a railing with a bent gap, a water tank on legs, a siren horn
    for s in (-1, 1):
        for along in (0, 1):
            for i in range(5):
                t = -hx + 1.0 + i * (sx - 2.0) / 4
                if along == 0 and s == -1 and i == 2:
                    continue
                if along == 0:
                    parts.append(flat_box(0.12, 0.45, 0.12, t, hy + 0.22, s * (hz - 0.4), IRON, "Metal"))
                else:
                    parts.append(flat_box(0.12, 0.45, 0.12, s * (hx - 0.4), hy + 0.22, t, IRON, "Metal"))
            if along == 0:
                parts.append(flat_box(sx - 2.0, 0.12, 0.12, 0, hy + 0.42, s * (hz - 0.4), IRON, "Metal"))
            else:
                parts.append(flat_box(0.12, 0.12, sz - 2.0, s * (hx - 0.4), hy + 0.42, 0, IRON, "Metal"))
    body(name, parts, [("Holes", holes, (34, 30, 34), "SmoothPlastic", 0.0, False)])


def bleachers():
    """Ruined stands: three stepped concrete tiers with faded blue bench planks, broken in places, rails at the
    ends and the back, weeds in the cracks."""
    name = "PkBleachers"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    parts = []
    for b in boxes(name):
        w, h, d = b["size"]
        x, y, z = b["at"]
        parts.append(box(w, h, d, x, y, z, CONC, "Concrete", 0.08, pat="formwork"))
    planks = []
    rnd = random.Random(9)
    for b in boxes(name):
        w, h, _ = b["size"]
        top = b["at"][1] + h / 2
        for s in (-1, 1):
            xp = s * (w / 2 - 1.0) if w > 7 else 0
            if w <= 7 and s == 1:
                continue
            z = -hz + 1.0
            while z < hz - 4.0:
                L = rnd.uniform(5.0, 9.0)
                if rnd.random() > 0.15:
                    planks.append(box(1.4, 0.3, L, xp, top + 0.2, z + L / 2, (70, 110, 180), "Wood", 0.04, pat="wood"))
                z += L + rnd.uniform(0.3, 1.5)
    for s in (-1, 1):
        parts.append(bar(-hx + 0.4, -hy + 2.0, s * (hz - 0.3), -hx + 0.4, hy, s * (hz - 0.3), 0.1, IRON))
    for k in range(5):
        parts.append(P(lump(rnd.uniform(0.6, 1.4), 0.4, rnd.uniform(0.6, 1.4), rnd.choice((-4.8, 4.8)), -hy + 2.1, rnd.uniform(-hz + 3, hz - 3), k, 0.3), MOSS, "Grass"))
    body(name, parts + planks)


def fence():
    """The grounds' fence: a board-formed concrete wall with pilasters every 12 studs, a coping, a faded painted
    stripe, cracks and moss at the foot."""
    name = "PkFence"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    parts = [box(sx, sy - 0.6, sz - 0.6, 0, -0.3, 0, CONC, "Concrete", 0.06, pat="formwork")]
    parts.append(box(sx, 0.6, sz, 0, hy - 0.3, 0, DCONC, "Concrete", 0.06))
    n = int(sx // 12)
    for i in range(n + 1):
        x = -hx + 0.6 + i * (sx - 1.2) / n
        parts.append(box(1.2, sy - 0.6, sz, x, -0.3, 0, DCONC, "Concrete", 0.06))
    for s in (-1, 1):
        parts.append(box(sx - 0.2, 0.9, 0.08, 0, -hy + 3.0, s * (hz - 0.26), (60, 90, 160), "SmoothPlastic", 0.0))
    rnd = random.Random(17)
    for k in range(8):
        s = rnd.choice((-1, 1))
        parts.append(P(lump(rnd.uniform(1.5, 4), 0.4, 0.6, rnd.uniform(-hx + 2, hx - 2), -hy + 0.3, s * (hz - 0.05), k, 0.25), MOSS, "Grass"))
    body(name, parts)


def ruin_wall(name, seed):
    """A ruined brick wall: a broken, stepped top, loose bricks at its foot, a concrete footing."""
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    parts = [box(sx, 0.8, sz, 0, -hy + 0.4, 0, DCONC, "Concrete", 0.06)]
    rnd = random.Random(seed)
    x = -hx
    while x < hx - 0.1:
        w = min(rnd.uniform(3.0, 7.0), hx - x)
        h = sy - 0.8 - rnd.choice((0, 0, 0.5, 1.0, 1.5, 2.5)) * (sy / 8)
        parts.append(box(w, h, sz - 0.2, x + w / 2, -hy + 0.8 + h / 2, 0, (178, 82, 62), "Brick", 0.06, pat="brick"))
        x += w
    for k in range(5):
        parts.append(P(lump(0.9, 0.45, 0.5, rnd.uniform(-hx + 1, hx - 1), -hy + 0.25, rnd.choice((-1, 1)) * (hz - 0.2), k + seed, 0.15), (166, 76, 58), "Brick"))
    for k in range(4):
        parts.append(P(lump(rnd.uniform(1, 2.5), 0.35, 0.5, rnd.uniform(-hx + 2, hx - 2), -hy + 0.95, rnd.choice((-1, 1)) * (hz - 0.05), k, 0.25), MOSS, "Grass"))
    body(name, parts)


# ================================================================ Confession's park
def memorial_stone():
    """The old memorial stone: a carved granite slab on a two-step base with a rounded top, the Vigil's star carved
    in, a bronze plaque (lit, the old glow's place) and a bed of red and gold flowers at its foot."""
    name = "PkMemorialStone"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    stone, plaque, flowers = boxes(name)
    s_ = stone["size"]
    sz0 = stone["at"][2]
    zf = sz0 - s_[2] / 2  # the stone's front face (the plaque side, local -z)
    parts = [box(s_[0], 0.6, s_[2], 0, -hy + 0.3, sz0, DCONC, "Concrete", 0.08)]
    parts.append(box(s_[0] - 1.2, 0.6, s_[2] - 0.4, 0, -hy + 0.9, sz0, GRANITE, "Granite", 0.08))
    body_h = sy - 1.2 - 1.4
    parts.append(box(s_[0] - 2.0, body_h, s_[2] - 0.8, 0, -hy + 1.2 + body_h / 2, sz0, GRANITE, "Granite", 0.15, pat="marble"))
    # a stepped cap with the Vigil's star carved on its front
    cap = hy - (-hy + 1.2 + body_h)
    cy = -hy + 1.2 + body_h + cap / 2
    parts.append(box(s_[0] - 3.2, cap, s_[2] - 1.0, 0, cy, sz0, GRANITE, "Granite", 0.2, pat="marble"))
    parts.append(box(s_[0] - 1.6, 0.3, s_[2] - 0.6, 0, -hy + 1.2 + body_h + 0.15, sz0, (110, 108, 112), "Granite", 0.06))
    parts.append(P(star(0.55, 0.24, 0.1, 0, cy, zf + 0.46), GOLD, "Foil"))
    pw, ph, _ = plaque["size"]
    py = plaque["at"][1]
    parts.append(box(pw + 0.5, ph + 0.5, 0.15, 0, py, zf + 0.38, (120, 84, 50), "Metal", 0.04))
    for k in range(3):
        parts.append(box(pw - 1.6, 0.14, 0.04, 0, py + 0.5 - k * 0.45, zf + 0.21, (70, 50, 30), "Metal", 0.0))
    # the flower bed
    fw, fh, fd = flowers["size"]
    fx, fy, fz = flowers["at"]
    parts.append(box(fw, 0.5, fd, fx, -hy + 0.25, fz, (110, 76, 50), "Ground", 0.06))
    rnd = random.Random(3)
    blooms = []
    for k in range(26):
        x, z = fx + rnd.uniform(-fw / 2 + 0.4, fw / 2 - 0.4), fz + rnd.uniform(-fd / 2 + 0.3, fd / 2 - 0.3)
        h = rnd.uniform(0.5, fh - 0.2)
        parts.append(bar(x, -hy + 0.4, z, x, -hy + 0.4 + h, z, 0.04, (70, 140, 60), "SmoothPlastic", 4))
        blooms.append(P(S(0.2, x, -hy + 0.45 + h, z, segs=6, rings=4), rnd.choice([RED, RED, (250, 200, 60), (250, 250, 240)])))
    body(name, parts + blooms)


def park_bench():
    """A park bench: green slats on cast-iron ends, an armrest each side, a little brass plaque on the back."""
    name = "PkParkBench"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    parts = []
    seat_y = -hy + 1.1
    for k in range(3):
        parts.append(box(sx - 0.6, 0.18, 0.55, 0, seat_y, -hz + 0.45 + k * 0.62, (60, 120, 80), "Wood", 0.05, pat="wood"))
    for k in range(2):
        parts.append(box(sx - 0.6, 0.4, 0.14, 0, seat_y + 0.5 + k * 0.48, hz - 0.15, (60, 120, 80), "Wood", 0.04, pat="wood"))
    for s in (-1, 1):
        x = s * (hx - 0.45)
        parts.append(bar(x, -hy, -hz + 0.3, x, seat_y - 0.1, -hz + 0.5, 0.1, INK))
        parts.append(bar(x, -hy, hz - 0.3, x, hy - 0.05, hz - 0.12, 0.1, INK))
        parts.append(box(0.2, 0.16, sz - 0.6, x, seat_y + 0.45, 0, INK, "Metal", 0.04))
    parts.append(box(1.0, 0.25, 0.04, 0, seat_y + 0.98, hz - 0.23, BRASS, "Metal", 0.0))
    body(name, parts)


def park_lamp():
    """A park lamp: a fluted cast-iron post on a round foot, a lantern head with a warm glowing globe."""
    name = "PkParkLamp"
    sx, sy, sz = frame(name)
    hy = sy / 2
    post, glow = boxes(name)
    gy = glow["at"][1]
    parts = [cyl(0.7, 0.6, 0, -hy + 0.3, 0, INK, "Metal", segs=12, r2=0.5)]
    parts.append(cyl(0.28, gy - 0.4 + hy - 0.6, 0, (-hy + 0.6 + gy - 0.4) / 2, 0, (40, 50, 46), "Metal", segs=8, r2=0.2))
    parts.append(cyl(0.45, 0.2, 0, gy - 0.5, 0, INK, "Metal", segs=10))
    parts.append(cyl(0.8, 0.35, 0, gy + 0.55, 0, INK, "Metal", segs=10, r2=0.1))
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        parts.append(bar(math.cos(a) * 0.7, gy - 0.4, math.sin(a) * 0.7, math.cos(a) * 0.75, gy + 0.4, math.sin(a) * 0.75, 0.05, INK))
    globe = [P(S(0.62, 0, gy, 0, sc=(1, 1.1, 1), segs=12, rings=8), (255, 255, 255))]
    body(name, parts, [("Globe", globe, tuple(glow["rgb"]), "Neon", 0.0, False)])


# ================================================================ the Spark Vault
def cell_rack():
    """A long cell rack: a plated steel back with Crane navy end posts and hazard feet, two rows of cell channels
    on its front (the cells themselves stay the glowing parts the game makes; the channels' dividers fall every 10
    studs where cells sit), conduit pipes along its back, cable trays on top, a white C at each end."""
    name = "PkCellRack"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    parts = [box(sx - 1.0, sy - 1.0, sz - 0.4, 0, 0, 0.2, bright(STEEL, 0.95), "Metal", 0.08, pat="plates")]
    parts.append(box(sx, 1.0, sz, 0, -hy + 0.5, 0, YELLOW, "Metal", 0.06, pat="hazard"))
    parts.append(box(sx, 0.5, sz, 0, hy - 0.25, 0, DSTEEL, "Metal", 0.06))
    for s in (-1, 1):
        parts.append(box(1.6, sy, sz, s * (hx - 0.8), 0, 0, NAVYC, "Metal", 0.1))
        parts += crane_mark(s * (hx - 0.8), hy - 3.0, -hz - 0.02, 0.55)
        parts += crane_mark(s * (hx - 0.8), hy - 3.0, hz + 0.02, 0.55, face=1)
    # the cell channels (rows at the cells' heights: 6 and 13 up from the floor, the rack's middle 10 up)
    for y in (-4.0, 3.0):
        for d in (-1, 1):
            parts.append(box(sx - 3.2, 0.3, 0.7, 0, y + d * 1.75, -hz - 0.15, DSTEEL, "Metal", 0.04))
        parts.append(box(sx - 3.2, 3.2, 0.1, 0, y, -hz + 0.02, (30, 36, 52), "Metal", 0.0))
        for i in range(-11, 12):
            x = i * 5.0 + 2.5 if i < 11 else None
            if x is None or abs(x) > hx - 1.8:
                continue
            parts.append(box(0.25, 3.2, 0.5, x, y, -hz - 0.05, DSTEEL, "Metal", 0.02))
    # back pipes and a top cable tray
    for k, y in enumerate((-2.0, 0.0, 6.0)):
        parts.append(cyl(0.3, sx - 3.4, 0, y, hz + 0.1, (90, 96, 110) if k else NAVYC, "Metal", segs=8, axis="x"))
    parts.append(box(sx - 3.4, 0.25, sz - 0.8, 0, hy + 0.12, 0, DSTEEL, "Metal", 0.02, pat="grate"))
    body(name, parts)


def cell_crate():
    """A crate of filled cells: a steel crate with hazard edges, an open top with six Spark cells standing in it."""
    name = "PkCellCrate"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    parts = [box(sx, sy - 1.2, sz, 0, -0.6, 0, bright(STEEL, 0.95), "Metal", 0.1, pat="plates")]
    for y in (-hy + 0.25, hy - 1.45):
        parts.append(box(sx + 0.05, 0.5, sz + 0.05, 0, y, 0, YELLOW, "Metal", 0.04, pat="hazard"))
    parts += crane_mark(0, -0.8, -hz - 0.02, 0.45)
    cells = []
    for i in range(3):
        for j in range(2):
            x, z = -1.2 + i * 1.2, -0.6 + j * 1.2
            parts.append(cyl(0.48, 0.25, x, hy - 1.05, z, DSTEEL, "Metal", segs=10))
            parts.append(cyl(0.48, 0.2, x, hy - 0.1, z, DSTEEL, "Metal", segs=10))
            cells.append(cyl(0.38, 0.8, x, hy - 0.6, z, (255, 255, 255), segs=10))
    body(name, parts, [("Cells", cells, SPARKC, "Neon", 0.0, False)])


def pod():
    """A prisoner's pod: a glass tube on a steel base with hazard trim and a control box, a lit cap ring (the old
    glow's place) and three steel ribs up the glass."""
    name = "PkPod"
    sx, sy, sz = frame(name)
    hy = sy / 2
    tube, glow = boxes(name)
    r = tube["size"][0] / 2
    gy = glow["at"][1]
    ty = tube["at"][1]
    parts = [cyl(r + 0.1, 1.2, 0, -hy + 0.6, 0, DSTEEL, "Metal", segs=24)]
    parts.append(P(TOR(r - 0.05, 0.15, 0, -hy + 1.15, 0, segs=24, csegs=4), YELLOW))
    parts.append(cyl(r, 0.8, 0, gy - 0.9, 0, DSTEEL, "Metal", segs=24))
    parts.append(cyl(r - 0.6, 0.5, 0, gy + 0.2, 0, NAVYC, "Metal", segs=16))
    for k in range(3):
        a = k * 2 * math.pi / 3 + math.pi / 2
        parts.append(box(0.3, gy - hy - 2.2 + 2 * hy - hy, 0.3, math.cos(a) * (r - 0.1), ty - 0.2, math.sin(a) * (r - 0.1), DSTEEL, "Metal", 0.03))
    parts.append(box(1.2, 1.4, 0.4, 0, -hy + 2.0, -r - 0.0, NAVYC, "Metal", 0.06))
    parts.append(box(0.6, 0.3, 0.06, 0, -hy + 2.2, -r - 0.22, (90, 230, 120), "SmoothPlastic", 0.0))
    glass = [cyl(r - 0.15, gy - 1.3 - (-hy + 1.2), 0, (-hy + 1.2 + gy - 1.3) / 2, 0, GLASS, segs=24)]
    ring = [P(TOR(r - 0.25, 0.3, 0, gy, 0, segs=24, csegs=5), (255, 255, 255))]
    body(name, parts, [("Glass", glass, (190, 235, 255), "Glass", 0.55, False),
                       ("Ring", ring, tuple(glow["rgb"]), "Neon", 0.0, False)])


def pen():
    """The holding pen's bar wall: the seven bars between a base rail and a top rail, a cross brace, a barred gate in
    its middle with a padlock, and a HOLDING stencil plate in hazard yellow."""
    name = "PkPen"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    parts = []
    for b in boxes(name):
        x = b["at"][0]
        parts.append(cyl(0.24, sy - 0.8, x, 0, 0, IRON, "Metal", segs=6))
        parts.append(cyl(0.4, 0.4, x, -hy + 0.2, 0, DSTEEL, "Metal", segs=8))
    for y in (-hy + 0.6, hy - 0.4, 0.0):
        parts.append(box(sx, 0.5, 0.5, 0, y, 0, DSTEEL, "Metal", 0.06))
    for x in [-hx + 2.5 + i * 2.5 for i in range(12)]:
        if all(abs(x - b["at"][0]) > 1.0 for b in boxes(name)):
            parts.append(cyl(0.16, sy - 1.4, x, 0, 0, IRON, "Metal", segs=6))
    parts.append(box(1.0, 1.0, 0.5, 2.5, -1.2, -0.4, GOLD, "Metal", 0.12))
    parts.append(P(TOR(0.3, 0.08, 2.5, -0.55, -0.4, axis="z", segs=10, csegs=4), DSTEEL, "Metal"))
    parts.append(box(5.0, 1.0, 0.1, -9.0, hy - 1.6, -0.3, YELLOW, "SmoothPlastic", 0.04, pat="hazard"))
    body(name, parts)


def cell_tank():
    """The big cell tank on the back wall: a heavy steel frame round a wall of Spark light (glowing, the old glow's
    place) split by mullions into panes, bolted, with conduits off its top and a gauge cluster."""
    name = "PkCellTank"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    parts = []
    for s in (-1, 1):
        parts.append(box(sx, 1.6, sz + 0.8, 0, s * (hy - 0.8), 0, NAVYC, "Metal", 0.14, pat="plates"))
        parts.append(box(1.6, sy, sz + 0.8, s * (hx - 0.8), 0, 0, NAVYC, "Metal", 0.14, pat="plates"))
    for i in range(1, 6):
        parts.append(box(0.6, sy - 3.0, 0.9, -hx + i * sx / 6, 0, -0.5, DSTEEL, "Metal", 0.06))
    parts.append(box(sx - 3.0, 0.5, 0.9, 0, 0, -0.5, DSTEEL, "Metal", 0.06))
    for k in range(24):
        t = k / 23
        for s in (-1, 1):
            parts.append(cyl(0.22, 0.2, -hx + 0.8 + t * (sx - 1.6), s * (hy - 0.8), -hz - 0.45, GOLD, "Metal", segs=6, axis="z"))
    for s in (-1, 1):
        parts.append(box(6.0, 1.2, 0.2, s * 20.0, hy - 0.8, -hz - 0.32, YELLOW, "SmoothPlastic", 0.04, pat="hazard"))
    parts += crane_mark(0, hy - 0.8, -hz - 0.32, 0.55)
    glow = [rbox(sx - 3.0, sy - 3.0, 0.4, 0, 0, 0.2, bev=0.04)]
    body(name, parts, [("Light", glow, SPARKC, "Neon", 0.0, False)])


# ================================================================ the Core
def core():
    """The fused core: a faceted crystal heart of stolen Spark light (glowing) held in a clamp ring of four Crane
    claws, with an orbit ring of light round it (the old ring's place) on four struts."""
    name = "PkCore"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    heart = []
    ob = kit.sphere("s", r=4.6, at=(0, 0, 0), segs=8, rings=5)
    heart.append(ob)
    rnd = random.Random(2)
    for k in range(10):
        a, e = rnd.uniform(0, 2 * math.pi), rnd.uniform(-0.9, 0.9)
        L = rnd.uniform(1.6, 2.4)
        sh = C(0.7, L, 0, 0, 0, segs=5, r2=0.0)
        shift(sh, rb(0, 4.4 + L / 2 - 0.4, 0))
        turn(sh, "z", math.degrees(e) + 90)
        turn(sh, "up", math.degrees(a))
        heart.append(sh)
    parts = []
    for k in range(4):
        a = k * 90 + 45
        claw = rbox(1.0, 6.0, 1.4, 0, 0, 0, bev=0.2)
        shift(claw, rb(0, 0, 0))
        turn(claw, "z", 30)
        shift(claw, rb(5.6, 0.0, 0))
        tip = C(0.6, 1.6, 0, 0, 0, segs=6, axis="up", r2=0.1)
        turn(tip, "z", 150)
        shift(tip, rb(4.7, 3.4, 0))
        for ob in (claw, tip):
            turn(ob, "up", a)
            parts.append(P(ob, NAVYC if ob is claw else WHITE, "Metal"))
    parts.append(P(TOR(6.2, 0.45, 0, -2.6, 0, segs=28, csegs=5), DSTEEL, "Metal"))
    parts.append(P(TOR(6.2, 0.45, 0, 2.6, 0, segs=28, csegs=5), DSTEEL, "Metal"))
    for k in range(4):
        a = math.radians(k * 90)
        parts.append(bar(math.cos(a) * 6.6, 0, math.sin(a) * 6.6, math.cos(a) * 12.0, 0, math.sin(a) * 12.0, 0.25, DSTEEL))
    ring = [P(TOR(12.4, 0.3, 0, 0, 0, segs=48, csegs=4), (255, 255, 255))]
    body(name, parts, [("Heart", heart, SPARKC, "Neon", 0.0, False),
                       ("Ring", ring, (255, 220, 120), "Neon", 0.0, False)])


def pylon():
    """A conduit pylon: a tall steel lattice tower (four corner posts, X braces, platforms), Crane navy plating at the
    foot with a hazard band, glass conduit tubes up its inside and a glowing emitter crown (the old glow's place)."""
    name = "PkPylon"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    body_, glow = boxes(name)
    top = body_["at"][1] + body_["size"][1] / 2
    bot = -hy
    w = 3.7
    parts = [box(8.0, 6.0, 8.0, 0, bot + 3.0, 0, NAVYC, "Metal", 0.14, pat="plates")]
    parts.append(box(8.1, 0.8, 8.1, 0, bot + 6.0, 0, YELLOW, "Metal", 0.04, pat="hazard"))
    for cx in (-1, 1):
        for cz in (-1, 1):
            parts.append(box(0.8, top - bot - 6, 0.8, cx * w, (bot + 6 + top) / 2, cz * w, DSTEEL, "Metal", 0.06))
    for k in range(5):
        y0 = bot + 6.4 + k * (top - bot - 7.5) / 5
        y1 = y0 + (top - bot - 7.5) / 5
        for s in (-1, 1):
            parts.append(sbar(-w, y0, s * w, w, y1, s * w, 0.3, STEEL))
            parts.append(sbar(w, y0, s * w, -w, y1, s * w, 0.3, STEEL))
            parts.append(sbar(s * w, y0, -w, s * w, y1, w, 0.3, STEEL))
            parts.append(sbar(s * w, y0, w, s * w, y1, -w, 0.3, STEEL))
        parts.append(box(8.0, 0.3, 8.0, 0, y1, 0, DSTEEL, "Metal", 0.02, pat="grate"))
    parts.append(box(8.6, 1.0, 8.6, 0, top - 0.5, 0, NAVYC, "Metal", 0.08))
    tubes = [cyl(0.9, top - bot - 7.0, 0, (bot + 6.5 + top - 0.5) / 2, 0, (255, 255, 255), segs=12)]
    crown = [rbox(9.0, 1.0, 9.0, 0, glow["at"][1], 0, bev=0.2)]
    body(name, parts, [("Conduit", tubes, SPARKC, "Neon", 0.0, False),
                       ("Crown", crown, tuple(glow["rgb"]), "Neon", 0.0, False)])


def tap():
    """A conduit tap: a steel junction box with a valve wheel, pipe stubs, a glowing gauge and a hazard plate."""
    name = "PkTap"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    parts = [box(sx - 0.4, sy - 0.6, sz - 0.4, 0, 0.3, 0, bright(STEEL, 0.95), "Metal", 0.14, pat="plates")]
    parts.append(box(sx, 0.6, sz, 0, -hy + 0.3, 0, YELLOW, "Metal", 0.04, pat="hazard"))
    for s in (-1, 1):
        parts.append(cyl(0.45, 0.6, s * (hx - 0.3), 0.4, 0, NAVYC, "Metal", segs=10, axis="x"))
    parts.append(P(TOR(0.7, 0.1, 0, hy - 0.1, 0, segs=14, csegs=4), RED, "Metal"))
    parts.append(bar(-0.7, hy - 0.1, 0, 0.7, hy - 0.1, 0, 0.07, RED))
    parts.append(bar(0, hy - 0.1, -0.7, 0, hy - 0.1, 0.7, 0.07, RED))
    parts.append(cyl(0.2, 0.5, 0, hy - 0.35, 0, DSTEEL, "Metal", segs=8))
    gauge = [cyl(0.4, 0.1, 0, 0.6, -hz + 0.15, (255, 255, 255), segs=12, axis="z")]
    parts.append(P(TOR(0.45, 0.07, 0, 0.6, -hz + 0.15, axis="z", segs=12, csegs=3), INK, "Metal"))
    body(name, parts, [("Gauge", gauge, SPARKC, "Neon", 0.0, False)])


def captive_rig():
    """A captive's machine: an upright Crane navy frame with padded back, cuff clamps at the wrists and a halo of
    Spark tubes over the head (the old glow's strip), cables to the floor; whoever is strapped in stands on its
    front (the glow's side)."""
    name = "PkCaptiveRig"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    slab, glow = boxes(name)
    fz = 1 if glow["at"][2] > 0 else -1  # the front: the glow's side
    sz0 = slab["at"][2]
    sd = slab["size"][2]
    parts = [box(sx, sy, sd - 0.6, 0, 0, sz0 - fz * 0.3, NAVYC, "Metal", 0.14, pat="plates")]
    parts.append(box(sx - 3.0, sy - 3.0, 0.5, 0, -0.4, sz0 + fz * (sd / 2 - 0.4), (60, 60, 70), "Fabric", 0.2))
    for s in (-1, 1):
        parts.append(box(1.4, sy, sd, s * (hx - 0.7), 0, sz0, DSTEEL, "Metal", 0.1))
        parts.append(box(1.2, 0.8, 0.9, s * 2.6, 0.6, sz0 + fz * (sd / 2 + 0.1), STEEL, "Metal", 0.1))
        parts.append(box(1.0, 0.8, 0.9, s * 1.0, -hy + 1.4, sz0 + fz * (sd / 2 + 0.1), STEEL, "Metal", 0.1))
    parts.append(box(sx, 1.0, sd + 0.2, 0, -hy + 0.5, sz0, YELLOW, "Metal", 0.06, pat="hazard"))
    gx, gy, gz = glow["at"]
    gw = glow["size"][0]
    parts.append(box(gw + 0.6, 0.6, 0.3, 0, gy + 0.6, gz - fz * 0.1, DSTEEL, "Metal", 0.04))
    for s in (-1, 1):
        parts.append(bar(s * 3.0, gy, sz0 - fz * sd / 2, s * 3.6, -hy, sz0 - fz * (sd / 2 + 0.0), 0.12, INK, "Rubber"))
    parts += crane_mark(0, gy - 1.6, sz0 - fz * (sd / 2 - 0.3) - fz * 0.02, 0.5, face=-fz)
    tubes = [rbox(gw, 0.6, 0.35, 0, gy, gz, bev=0.15)]
    body(name, parts, [("Tubes", tubes, tuple(glow["rgb"]), "Neon", 0.0, False)])


def core_console():
    """A summit console: a sloped steel desk with a hazard foot, a keyboard, buttons and its screen on a hood (the
    screen glows where the old glow was)."""
    name = "PkCoreConsole"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    desk, scr = boxes(name)
    dt = desk["at"][1] + desk["size"][1] / 2
    parts = [box(sx, dt + hy - 0.5, sz, 0, (-hy + 0.5 + dt) / 2, 0, bright(STEEL, 0.95), "Metal", 0.12, pat="plates")]
    parts.append(box(sx, 0.5, sz, 0, -hy + 0.25, 0, YELLOW, "Metal", 0.04, pat="hazard"))
    top = box(sx, 0.3, sz, 0, 0, 0, INK, "Metal", 0.06)
    turn(top, "x", -12)
    parts.append(shift(top, rb(0, dt - 0.1, 0)))
    for i in range(6):
        c = (RED, YELLOW, (90, 220, 120))[i % 3]
        parts.append(cyl(0.16, 0.12, -2.2 + i * 0.5, dt + 0.12, -0.6, c, "SmoothPlastic", segs=8))
    w, h, _ = scr["size"]
    gy = scr["at"][1]
    parts.append(box(w + 0.5, h + 0.5, 0.25, 0, gy, 0.2, INK, "Metal", 0.08))
    screen = [rbox(w, h, 0.1, 0, gy, 0.0, bev=0.03)]
    body(name, parts, [("Screen", screen, tuple(scr["rgb"]), "Neon", 0.0, False)])


def summit_lift():
    """The summit lift: a steel portal with navy pilasters, a hazard-striped sill, two lift doors with round windows
    (the doors' lit window band is the old glow), a floor indicator over them and call buttons."""
    name = "PkSummitLift"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    wall, glow = boxes(name)
    w, h, _ = glow["size"]
    gx, gy, gz = glow["at"]
    wz = wall["at"][2]
    wd = wall["size"][2]
    parts = [box(sx, sy, wd, 0, 0, wz, bright(STEEL, 0.9), "Metal", 0.1, pat="plates")]
    for s in (-1, 1):
        parts.append(box(4.6, sy, wd + 0.4, s * (hx - 2.3), 0, wz, NAVYC, "Metal", 0.14))
        parts.append(box(0.7, 1.2, 0.2, s * (w / 2 + 1.0), gy - 2.0, gz - 0.05, DSTEEL, "Metal", 0.06))
        parts.append(cyl(0.22, 0.12, s * (w / 2 + 1.0), gy - 2.0, gz - 0.18, (255, 210, 80), "SmoothPlastic", segs=10, axis="z"))
    parts.append(box(w + 2.0, h + 1.4, 0.4, 0, gy, gz + 0.1, INK, "Metal", 0.06))
    parts.append(box(w + 2.0, 0.8, 0.6, 0, gy - h / 2 - 0.3, gz, YELLOW, "Metal", 0.04, pat="hazard"))
    parts.append(box(6.0, 1.4, 0.3, 0, gy + h / 2 + 1.6, gz, INK, "Metal", 0.06))
    doors, lit = [], []
    for s in (-1, 1):
        doors.append(box(w / 2 - 0.15, h, 0.3, s * (w / 4 + 0.05), gy, gz - 0.05, bright(STEEL, 1.1), "Metal", 0.06, pat="plates"))
        lit.append(cyl(1.6, 0.1, s * (w / 4 + 0.05), gy + 3.0, gz - 0.24, (255, 255, 255), segs=16, axis="z"))
        doors.append(P(TOR(1.7, 0.2, s * (w / 4 + 0.05), gy + 3.0, gz - 0.24, axis="z", segs=16, csegs=4), DSTEEL, "Metal"))
    lit.append(rbox(4.6, 0.8, 0.1, 0, gy + h / 2 + 1.6, gz - 0.2, bev=0.03))
    body(name, parts + doors, [("Lights", lit, tuple(glow["rgb"]), "Neon", 0.0, False)])


def parapet():
    """The summit parapet: board-formed concrete with a steel cap rail, pilasters every 20 studs, drain slots."""
    name = "PkParapet"
    sx, sy, sz = frame(name)
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    parts = [box(sx - 0.4, sy - 0.4, sz, 0, -0.2, 0, CONC, "Concrete", 0.06, pat="formwork")]
    parts.append(box(sx, 0.4, sz, 0, hy - 0.2, 0, DSTEEL, "Metal", 0.04))
    n = int(sz // 20)
    for i in range(n + 1):
        z = -hz + 0.5 + i * (sz - 1.0) / n
        parts.append(box(sx, sy - 0.4, 1.0, 0, -0.2, z, DCONC, "Concrete", 0.06))
        if i < n:
            parts.append(box(sx + 0.05, 0.4, 1.4, 0, -hy + 0.4, z + (sz - 1.0) / n / 2, (60, 60, 66), "Concrete", 0.0))
    body(name, parts)


BUILDERS = [vault_door, arch_console, arch_scanner, read_table, stacks, arch_cabinet, ring_light, projector,
            main_projector, gate_fallen, gate_post, cache, spark_tech, hurdle, climb_wall, old_tower, bleachers, fence,
            lambda: ruin_wall("PkRuinWall", 4), lambda: ruin_wall("PkRuinWallShort", 8), memorial_stone, park_bench,
            park_lamp, cell_rack, cell_crate, pod, pen, cell_tank, core, pylon, tap, captive_rig, core_console,
            summit_lift, parapet]
NAMES = ["PkVaultDoor", "PkArchConsole", "PkArchScanner", "PkReadTable", "PkStacks", "PkArchCabinet", "PkRingLight",
         "PkProjector", "PkMainProjector", "PkGateFallen", "PkGatePost", "PkCache", "PkSparkTech", "PkHurdle",
         "PkClimbWall", "PkOldTower", "PkBleachers", "PkFence", "PkRuinWall", "PkRuinWallShort", "PkMemorialStone",
         "PkParkBench", "PkParkLamp", "PkCellRack", "PkCellCrate", "PkPod", "PkPen", "PkCellTank", "PkCore", "PkPylon",
         "PkTap", "PkCaptiveRig", "PkCoreConsole", "PkSummitLift", "PkParapet"]


def build_all():
    for b in BUILDERS:
        b()
    return sorted(NAMES)
