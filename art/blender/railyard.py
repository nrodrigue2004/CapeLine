# railyard.py: the prologue's rail yard as Blender meshes (2026-12-18; nate picked the rail yard for the Skylance duel,
# "that rail yard better look as good as the rest of the game"). The yard itself is Shared.PocketLayout's yard: its
# retaining walls wear the pocket kit's textures (Config.PocketKit subway), the two parked carriages are the city's
# tram meshes (Config.VehicleArt Tram, already imported), and these looks dress the rest once nate imports them as
# ReplicatedStorage.Art.RailYard (until then the boxes they stand over show in their kit looks):
#   RyTrack       30 studs of track: ballast shoulders, timber sleepers, base plates and clips, rails (rusty web,
#                 polished head)
#   RyBuffer      a buffer stop: raked steel frame, striped beam, sprung buffers, a red lamp
#   RyWagon       a box wagon in Brightharbor Rail navy: ribbed body, sliding doors on rails, curved roof, ladders,
#                 brake wheel, underframe, couplers, two bogies (its side lettering: Shared.VehicleKit.LETTERS)
#   RyFlatcar     a flat wagon with a load of steel beams strapped down between stakes
#   RySignal      a colour light signal: mast, ladder and cage, platform, backplate with a white rim, hoods and
#                 three lenses (red lit), a location cabinet at its foot
#   RyCabin       the signal cabin: a brick base, a painted timber operating floor glazed on three sides, a hipped
#                 slate roof with a chimney, an outside stair to its door and a warm glow inside
#   RyGantry      a catenary portal: two H-section masts on plinths, a lattice girder across the yard, drop arms with
#                 insulators over each track and the wires to the next portal
#   RyCabinet     a lineside relay cabinet: louvred doors, a plinth, a warning plate
#   RyFootbridge  the yard footbridge: Warren truss sides, a chequer plate deck, yellow handrails, wall corbels and
#                 lamps
#   RyPortal      the tunnel's stone portal: rusticated piers, a stepped lintel with a keystone and a date plaque
#   RyPortalSealed the same stonework at the far end, bricked up
#   RyYardFloor   the yard's floor laid over it whole: a gravel bed between the tracks, worn concrete walkways and an
#                 apron, stains, oil marks, puddles, drain grates, weeds at the wall feet, broken concrete, scrap and
#                 a stack of old sleepers
#   RyWallDetail  each retaining wall's concrete: panel seams, grime streaks, conduits, downpipes, junction boxes
#                 and DANGER LIVE WIRES plates
#   RyTrackPlates enamel track numbers 1 to 3 on the far wall over the buffers
# Original designs (no real railway's livery or signage), the city's chunky comic proportions, light for phones.
# Every mesh is built in Roblox studs about its look's foot point (x, up, z; a look's front faces -z), then centred
# on its own box for export. src/config/RailYardArt.luau (generated) gives each mesh's size, its centre from the
# foot, its colour, material and transparency.
# Output: art/export/RailYard.fbx, src/config/RailYardArt.luau; with --preview, renders of the yard as the game
# builds it (art/export/railyard/layout.json from `lune run art/railyard/layout.luau`) into art/preview/railyard_*.png
# and a sheet art/preview/railyard.png (--fast: low quality; --out <dir>: copy the renders there too).
# Run: $HOME/tools/bpyenv/bin/python art/blender/railyard.py [--preview] [--fast] [--out <dir>]
import json
import math
import os
import random
import shutil
import subprocess
import sys

sys.path.insert(0, os.path.dirname(__file__))
import kit  # noqa: E402
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

kit.reset()

from studs import *  # noqa: E402,F401,F403  (the colours and shape helpers)
from studs import LOOKS, INFO  # noqa: E402

RNG = random.Random(20261218)

# ---------------------------------------------------------------- the yard's own colours
BALLAST = (132, 124, 114)
SLEEPER = (96, 74, 58)
RAILWEB = (122, 84, 62)
RAILHEAD = (196, 198, 204)
PLATE = (70, 66, 64)
GALV = (156, 162, 168)
NAVYRAIL = (40, 62, 112)
NAVYDOOR = (34, 52, 96)
CREAMLINE = (240, 226, 190)
FRAME = (46, 48, 54)
BOGIE = (52, 54, 60)
PRIMER = (196, 92, 52)
STRAP = (250, 196, 40)
SIGNAL = (36, 38, 44)
SIGNALRIM = (246, 246, 240)
LAMPRED = (255, 46, 40)
LENSDIM = (70, 82, 74)
CABBRICK = (156, 86, 66)
CABPAINT = (236, 224, 196)
CABGREEN = (40, 104, 84)
ROOFSLATE = (72, 78, 92)
GLOW = (255, 214, 150)
CABGREY = (112, 132, 120)
HAZARD = (250, 200, 40)
TRUSS = (40, 140, 120)  # the line's green (the subway's band)
DECK = (112, 114, 122)
RAILYEL = (246, 196, 52)
STONE = (204, 194, 174)
STONEDK = (170, 160, 142)
BRONZEP = (176, 120, 64)
INFILL = (138, 72, 58)
COPPER = (88, 66, 50)
CERAMIC = (146, 70, 46)


def ring(sx, sy, sz, x, y, z, t):
    """A rectangular frame (4 bars) in the x-up plane at depth z: outer size sx by sy, bar thickness t, depth sz."""
    return [B(sx, t, sz, x, y + sy / 2 - t / 2, z), B(sx, t, sz, x, y - sy / 2 + t / 2, z),
            B(t, sy - 2 * t, sz, x - sx / 2 + t / 2, y, z), B(t, sy - 2 * t, sz, x + sx / 2 - t / 2, y, z)]


# ================================================================ RyTrack (foot: the track's centre on the floor;
# 30 studs along z)
L = 30.0
G = 3.0  # half gauge (Config.Story.opening.subway.yard.gauge 6)
bal = [prism([(-L / 2, 0.0), (-L / 2, 0.36), (L / 2, 0.36), (L / 2, 0.0)], -4.9, 4.9)]
# the shoulders: a lower, wider band of stones either side, and a few loose stones on top so it reads as gravel
for k in (-1, 1):
    bal.append(prism([(-L / 2, 0.0), (-L / 2, 0.22), (L / 2, 0.18), (L / 2, 0.0)], k * 4.9, k * 5.6) if k > 0 else
               prism([(-L / 2, 0.0), (-L / 2, 0.22), (L / 2, 0.18), (L / 2, 0.0)], -5.6, -4.9))
for i in range(10):  # a few loose stones on the shoulders so it reads as gravel (low poly: phones draw six yards)
    x = RNG.choice((-1, 1)) * RNG.uniform(4.0, 5.1)
    z = RNG.uniform(-L / 2 + 0.6, L / 2 - 0.6)
    s = RNG.uniform(0.2, 0.32)
    bal.append(S(s, x, 0.36, z, sc=(1.3, 0.6, 1.0), segs=5, rings=3))
mesh("RyTrack", "RyBallast", bal, BALLAST, "Pebble")
sl = []
n = 15
for i in range(n):
    z = -L / 2 + (i + 0.5) * L / n
    sl.append(B(8.0, 0.32, 0.95, RNG.uniform(-0.08, 0.08), 0.52, z, bev=0.05))
mesh("RyTrack", "RySleepers", sl, SLEEPER, "Wood")
pl = []
for i in range(n):
    z = -L / 2 + (i + 0.5) * L / n
    for k in (-1, 1):
        pl.append(B(1.1, 0.1, 0.8, k * G, 0.73, z))  # the base plate (its clips read in the rail's shadow)
mesh("RyTrack", "RyPlates", pl, PLATE, "Metal")
web, head = [], []
for k in (-1, 1):
    web += [B(0.56, 0.1, L, k * G, 0.79, 0), B(0.14, 0.34, L, k * G, 1.01, 0)]
    head.append(B(0.3, 0.17, L, k * G, 1.265, 0, bev=0.04))
mesh("RyTrack", "RyRailWeb", web, RAILWEB, "CorrodedMetal")
mesh("RyTrack", "RyRailHead", head, RAILHEAD, "Metal")

# ================================================================ RyBuffer (foot: the beam's middle on the floor;
# the buffers face -z, the way trains come)
fr = []
for x in (-2.6, 2.6):
    fr += [B(0.5, 3.0, 0.5, x, 1.9, -0.2, bev=0.05),  # the uprights
           T([(x, 0.7, 1.4), (x, 3.0, -0.1)], 0.2, segs=6),  # the raking struts back to the rails
           B(0.9, 0.3, 2.6, x, 0.85, 0.5)]
fr += [B(6.6, 0.4, 0.5, 0, 3.4, -0.2), B(6.0, 0.35, 0.4, 0, 0.9, 0.9)]
mesh("RyBuffer", "RyBufferFrame", fr, FRAME, "Metal")
red, white = [], []
for i in range(7):  # the beam's red and white chevrons
    x = -3.0 + i * 1.0
    (red if i % 2 == 0 else white).append(B(1.0, 1.1, 0.5, x, 2.6, -0.55))
mesh("RyBuffer", "RyBufferRed", red, RED)
mesh("RyBuffer", "RyBufferWhite", white, WHITE)
bh = []
for x in (-1.9, 1.9):
    bh += [C(0.32, 0.9, x, 2.6, -1.25, segs=10, axis="z"), C(0.6, 0.12, x, 2.6, -1.75, segs=14, axis="z")]
mesh("RyBuffer", "RyBufferHeads", bh, SLATE, "Metal")
mesh("RyBuffer", "RyBufferLamp", [C(0.28, 0.3, 0, 3.75, -0.2, segs=10), S(0.24, 0, 3.95, -0.2, segs=8, rings=5)],
     LAMPRED, "Neon")


# ================================================================ bogies and frames shared by the wagons
def bogie(zc, prefix_parts, wheels):
    for dz in (-2.5, 2.5):
        for k in (-1, 1):
            wheels.append(C(1.18, 0.34, k * G, 2.46, zc + dz, segs=14, axis="x"))
            wheels.append(C(1.32, 0.12, k * (G - 0.22), 2.46, zc + dz, segs=14, axis="x"))  # the flange
        wheels.append(C(0.2, 2 * G + 0.6, 0, 2.46, zc + dz, segs=8, axis="x"))
    for k in (-1, 1):
        x = k * (G + 0.45)
        prefix_parts += [B(0.32, 0.7, 7.4, x, 2.7, zc, bev=0.06),  # the side frame
                         B(0.5, 0.5, 1.1, x, 2.5, zc - 2.5), B(0.5, 0.5, 1.1, x, 2.5, zc + 2.5),  # axle boxes
                         C(0.26, 0.7, x, 3.25, zc - 0.7, segs=8), C(0.26, 0.7, x, 3.25, zc + 0.7, segs=8)]  # springs
    prefix_parts.append(B(2 * G + 1.2, 0.5, 1.4, 0, 3.0, zc))  # the bolster


def underframe(length, parts, y=3.65):
    for k in (-1, 1):
        parts.append(B(0.4, 0.9, length, k * 3.5, y, 0))  # solebars
    for zz in (-length / 2 + 0.3, length / 2 - 0.3):
        parts.append(B(7.6, 1.0, 0.6, 0, y, zz))  # headstocks
        for k in (-1, 1):
            parts += [C(0.28, 0.9, k * 2.4, y, zz + math.copysign(0.75, zz), segs=10, axis="z"),
                      C(0.5, 0.12, k * 2.4, y, zz + math.copysign(1.25, zz), segs=12, axis="z")]
        parts += [B(0.5, 0.5, 1.2, 0, y - 0.1, zz + math.copysign(0.8, zz)),  # the coupler
                  TOR(0.4, 0.1, 0, y - 0.1, zz + math.copysign(1.5, zz), axis="x", segs=10, csegs=4)]
    for zz in range(-int(length / 2) + 3, int(length / 2) - 2, 4):
        parts.append(B(6.6, 0.3, 0.3, 0, y - 0.2, zz))  # cross members


# ================================================================ RyWagon (foot: the track centre under its middle)
WL = 24.0
body = [B(7.8, 5.8, WL, 0, 6.95, 0, bev=0.12)]
for i in range(13):  # the side ribs
    z = -WL / 2 + 0.4 + i * (WL - 0.8) / 12
    if abs(z) < 3.6:
        continue
    for k in (-1, 1):
        body.append(B(0.22, 5.6, 0.34, k * 3.98, 6.95, z))
for zz in (-WL / 2, WL / 2):  # end ribs
    for x in (-2.6, 0, 2.6):
        body.append(B(0.34, 5.6, 0.2, x, 6.95, zz + math.copysign(0.08, zz)))
mesh("RyWagon", "RyWagonBody", body, NAVYRAIL, "Metal")
roof = [loft_z([(z, 4.05, 9.55, 10.25) for z in (-WL / 2 - 0.15, WL / 2 + 0.15)], segs=16, power=4.0)]
for i in range(9):
    roof.append(B(8.0, 0.12, 0.25, 0, 9.95 + 0.05 * math.cos(i), -WL / 2 + 1.5 + i * 2.6))
mesh("RyWagon", "RyWagonRoof", roof, (96, 100, 108), "Metal")
door = []
for k in (-1, 1):
    door += [B(0.18, 5.2, 6.4, k * 4.06, 6.8, 0, bev=0.05)]
    for zz in (-2.2, 0, 2.2):
        door.append(B(0.12, 5.0, 0.18, k * 4.17, 6.8, zz))
mesh("RyWagon", "RyWagonDoors", door, NAVYDOOR, "Metal")
trim = []
for k in (-1, 1):
    trim += [B(0.12, 0.35, WL - 0.6, k * 4.0, 4.4, 0), B(0.1, 0.25, 7.2, k * 4.18, 9.5, 0),  # stripe, door rail
             B(0.1, 0.25, 7.2, k * 4.18, 4.15, 0)]
    for zz in (-1.6, 1.6):
        trim.append(B(0.12, 0.6, 0.3, k * 4.25, 6.6, zz))  # handles
mesh("RyWagon", "RyWagonTrim", trim, CREAMLINE)
fr = []
underframe(WL + 0.4, fr)
bogs, wh = [], []
bogie(-WL / 2 + 4.4, bogs, wh)
bogie(WL / 2 - 4.4, bogs, wh)
fr += bogs
for k in (-1, 1):  # the end ladders and a brake wheel at one end
    zz = k * (WL / 2 + 0.25)
    fr += [B(0.12, 5.2, 0.12, 3.0, 6.6, zz), B(0.12, 5.2, 0.12, 2.2, 6.6, zz)]
    for j in range(6):
        fr.append(B(0.9, 0.1, 0.12, 2.6, 4.4 + j * 0.9, zz))
fr += [TOR(0.6, 0.08, -2.4, 7.4, WL / 2 + 0.35, axis="z", segs=14, csegs=4), C(0.08, 3.5, -2.4, 5.6, WL / 2 + 0.35)]
mesh("RyWagon", "RyWagonFrame", fr, FRAME, "Metal")
mesh("RyWagon", "RyWagonWheels", wh, BOGIE, "Metal")

# ================================================================ RyFlatcar (foot: the track centre under its middle)
FL = 20.0
ff = [B(7.6, 0.5, FL, 0, 4.15, 0, bev=0.06)]
for i in range(6):  # stakes
    z = -FL / 2 + 1.5 + i * (FL - 3) / 5
    for k in (-1, 1):
        ff.append(B(0.3, 1.8, 0.3, k * 3.6, 5.2, z))
underframe(FL + 0.4, ff)
bogs, wh = [], []
bogie(-FL / 2 + 3.8, bogs, wh)
bogie(FL / 2 - 3.8, bogs, wh)
mesh("RyFlatcar", "RyFlatFrame", ff + bogs, FRAME, "Metal")
mesh("RyFlatcar", "RyFlatWheels", wh, BOGIE, "Metal")
mesh("RyFlatcar", "RyFlatDeck", [B(7.3, 0.12, FL - 0.4, 0, 4.46, 0)], (124, 96, 70), "WoodPlanks")
load = []
for row, (y, n_) in enumerate(((4.9, 4), (5.65, 3))):
    for i in range(n_):
        x = (i - (n_ - 1) / 2) * 1.55
        # an I-beam: flanges and a web
        load += [B(1.2, 0.14, FL - 3 - row, x, y - 0.3, 0), B(1.2, 0.14, FL - 3 - row, x, y + 0.3, 0),
                 B(0.16, 0.46, FL - 3 - row, x, y, 0)]
load += [B(1.4, 0.24, 0.6, 0, 4.66, -5.2), B(1.4, 0.24, 0.6, 0, 4.66, 5.2)]  # dunnage
mesh("RyFlatcar", "RyFlatLoad", load, PRIMER, "Metal")
straps = []
for z in (-6.0, 0.0, 6.0):
    straps += [B(5.4, 0.06, 0.3, 0, 6.08, z), B(0.06, 1.8, 0.3, -2.75, 5.2, z), B(0.06, 1.8, 0.3, 2.75, 5.2, z)]
mesh("RyFlatcar", "RyFlatStraps", straps, STRAP, "Fabric")

# ================================================================ RySignal (foot: the mast on the floor; it faces -z)
po = [B(1.3, 0.5, 1.3, 0, 0.25, 0, bev=0.05), C(0.24, 11.2, 0, 5.9, 0, segs=10),
      B(1.8, 0.14, 1.4, 0, 9.4, 0.1)]  # the plinth, mast, platform
for y in range(1, 10):  # the ladder up its back
    po.append(B(0.6, 0.08, 0.08, 0, y, 0.55))
po += [B(0.08, 9.0, 0.08, -0.28, 4.8, 0.55), B(0.08, 9.0, 0.08, 0.28, 4.8, 0.55)]
for x in (-0.85, 0.85):
    po.append(B(0.06, 1.1, 0.06, x, 10.0, 0.75))
po += [B(1.8, 0.06, 0.06, 0, 10.5, 0.75), T([(0, 6, 0.55), (0, 6, 0.95), (0, 9.3, 0.95)], 0.04, segs=4)]
po += [B(1.0, 1.6, 0.8, 0.9, 0.8, 0.4, bev=0.05)]  # the location cabinet at its foot
mesh("RySignal", "RySignalPost", po, GALV, "Metal")
mesh("RySignal", "RySignalPlate", [B(1.35, 3.4, 0.2, 0, 11.4, -0.1, bev=0.08)] +
     [C(0.42, 0.5, 0, 12.4 - i * 1.0, -0.42, segs=12, axis="z", r2=0.46) for i in range(3)], SIGNAL, "SmoothPlastic")
mesh("RySignal", "RySignalRim", ring(1.6, 3.65, 0.12, 0, 11.4, 0.02, 0.14), SIGNALRIM)
mesh("RySignal", "RySignalRed", [C(0.3, 0.1, 0, 12.4, -0.24, segs=12, axis="z")], LAMPRED, "Neon")
mesh("RySignal", "RySignalLens", [C(0.3, 0.1, 0, 12.4 - i * 1.0, -0.24, segs=12, axis="z") for i in (1, 2)],
     LENSDIM, "Glass")

# ================================================================ RyCabin (foot: its middle on the floor; its
# glazed front faces -z)
cb = [B(12.0, 4.0, 10.0, 0, 2.0, 0, bev=0.06)]
cb += [B(12.4, 0.35, 10.4, 0, 4.15, 0)]
mesh("RyCabin", "RyCabinBrick", cb, CABBRICK, "Brick")
tb = []
for (sx, sz, x, z) in ((12.0, 0.4, 0, 4.8), (0.4, 10.0, -5.8, 0), (0.4, 10.0, 5.8, 0)):  # the back and sides
    tb.append(B(sx, 3.6, sz, x, 6.1, z))
tb += [B(12.0, 1.1, 0.4, 0, 4.85, -4.8), B(12.0, 0.6, 0.4, 0, 7.6, -4.8)]  # under and over the front windows
for x in (-5.8, 5.8):  # the side windows' sills and heads
    tb += [B(0.4, 0.8, 7.0, x, 4.75, -0.8)]
mesh("RyCabin", "RyCabinTimber", tb, CABPAINT, "Wood")
gr = []
for i in range(6):  # the front's mullions and a transom
    x = -5.6 + i * 2.24
    gr.append(B(0.22, 2.0, 0.5, x, 6.4, -4.85))
gr += [B(12.0, 0.18, 0.5, 0, 6.9, -4.85), B(12.4, 0.3, 0.6, 0, 5.4, -4.95)]
for x in (-5.85, 5.85):
    for z in (-3.6, -1.2, 1.2):
        gr.append(B(0.5, 2.0, 0.22, x, 6.4, z))
# the barge boards and the corner posts
for x in (-6.05, 6.05):
    for z in (-5.05, 5.05):
        gr.append(B(0.3, 3.8, 0.3, x, 6.1, z))
mesh("RyCabin", "RyCabinTrim", gr, CABGREEN, "Wood")
mesh("RyCabin", "RyCabinGlass", [B(11.6, 2.0, 0.1, 0, 6.4, -4.75), B(0.1, 2.0, 6.0, -5.75, 6.4, -1.0),
                                 B(0.1, 2.0, 6.0, 5.75, 6.4, -1.0)], (180, 210, 230), "Glass", alpha=0.45)
mesh("RyCabin", "RyCabinGlow", [B(11.2, 1.8, 0.1, 0, 6.4, -4.3), B(0.1, 1.8, 5.6, -5.3, 6.4, -1.0),
                                B(0.1, 1.8, 5.6, 5.3, 6.4, -1.0)], GLOW, "Neon", alpha=0.35)
# a hipped roof: a ridge along x, eaves out past the walls
ro = [rings_mesh([[(-6.8, 7.9, -5.8), (6.8, 7.9, -5.8), (6.8, 7.9, 5.8), (-6.8, 7.9, 5.8)],
                  [(-6.8, 8.15, -5.8), (6.8, 8.15, -5.8), (6.8, 8.15, 5.8), (-6.8, 8.15, 5.8)],
                  [(-3.2, 10.9, 0), (3.2, 10.9, 0), (3.2, 10.9, 0.01), (-3.2, 10.9, 0.01)]])]
ro += [B(1.0, 2.4, 1.0, 3.6, 10.2, 2.4, bev=0.05)]  # the chimney
mesh("RyCabin", "RyCabinRoof", ro, ROOFSLATE, "Slate")
st = []
for j in range(8):  # an outside stair up its east side to the door
    st.append(B(1.6, 0.18, 0.7, 7.0, 0.5 + j * 0.5, 3.4 - j * 0.62))
st += [T([(7.85, 1.4, 3.6), (7.85, 5.2, -1.2)], 0.07, segs=5), T([(7.85, 0.2, 3.6), (7.85, 4.2, -1.2)], 0.07, segs=5),
       B(1.6, 0.2, 2.0, 7.0, 4.4, -2.2), C(0.08, 4.4, 7.7, 2.2, -3.1, segs=6)]
st += [B(0.2, 2.6, 1.6, 6.05, 5.6, -2.2)]  # the door
mesh("RyCabin", "RyCabinStair", st, FRAME, "Metal")

# ================================================================ RyGantry (foot: the yard's centre line on the floor;
# masts at the walls, the girder across, the wires 16 studs each way)
HW = 28.4  # (Config.Story.opening.subway.chamber 60: the masts stand 1.6 in from the walls)
ma = []
for k in (-1, 1):
    x = k * HW
    ma += [B(1.6, 1.0, 1.6, x, 0.5, 0, bev=0.08),  # the plinth
           B(1.0, 21.0, 0.16, x, 11.5, -0.42), B(1.0, 21.0, 0.16, x, 11.5, 0.42), B(0.16, 21.0, 0.7, x, 11.5, 0)]
    ma += [B(1.4, 0.2, 1.4, x, 22.05, 0)]
mesh("RyGantry", "RyGantryMasts", ma, GALV, "Metal")
gi = []
span = 2 * HW
for y in (20.5, 21.7):
    for z in (-0.45, 0.45):
        gi.append(B(span, 0.14, 0.14, 0, y, z))
nb = 28
for i in range(nb):  # the lattice: diagonals on both faces
    x0 = -HW + i * span / nb
    x1 = x0 + span / nb
    for z in (-0.45, 0.45):
        a, b = (20.5, 21.7) if i % 2 == 0 else (21.7, 20.5)
        gi.append(T([(x0, a, z), (x1, b, z)], 0.05, segs=4))
mesh("RyGantry", "RyGantryGirder", gi, GALV, "Metal")
ar, ins, wi = [], [], []
for tx in (-19.0, 0.0, 19.0):
    ar += [B(0.14, 2.2, 0.14, tx, 19.3, 0), T([(tx, 18.6, 0), (tx + 2.0, 18.4, 0)], 0.06, segs=4)]
    ins += [C(0.22, 0.6, tx, 19.0, 0, segs=8), C(0.3, 0.06, tx, 18.85, 0, segs=10), C(0.3, 0.06, tx, 19.1, 0, segs=10)]
    for dz in (-16.0, 16.0):
        pass
    # the contact wire (zig-zagged a little either side of the track) and the messenger above it, droppers between
    wi += [T([(tx + 0.3, 18.2, -16), (tx - 0.3, 18.2, 0), (tx + 0.3, 18.2, 16)], 0.035, segs=4),
           T([(tx, 19.9, -16), (tx, 19.6, -8), (tx, 19.9, 0), (tx, 19.6, 8), (tx, 19.9, 16)], 0.035, segs=4)]
    for dz in (-12, -6, 6, 12):
        wi.append(B(0.03, 1.5, 0.03, tx, 18.95, dz))
mesh("RyGantry", "RyGantryArms", ar, FRAME, "Metal")
mesh("RyGantry", "RyGantryInsulators", ins, CERAMIC)
mesh("RyGantry", "RyGantryWires", wi, COPPER, "Metal")

# ================================================================ RyCabinet (foot: its middle on the floor; doors -z)
cab = [B(2.0, 3.6, 4.6, 0, 2.3, 0, bev=0.08), B(2.3, 0.25, 4.9, 0, 4.2, 0)]
mesh("RyCabinet", "RyCabinetBody", cab, CABGREY, "Metal")
ct = [B(2.4, 0.5, 5.0, 0, 0.25, 0)]  # the concrete plinth
mesh("RyCabinet", "RyCabinetPlinth", ct, (170, 166, 158), "Concrete")
lv = []
for zz in (-1.15, 1.15):
    lv += [B(0.08, 3.2, 2.1, -1.04, 2.3, zz)]  # the doors' frames, then louvres and handles
    for j in range(5):
        lv.append(B(0.12, 0.1, 1.4, -1.08, 3.3 - j * 0.22, zz))
    lv.append(B(0.14, 0.6, 0.12, -1.1, 2.1, zz + (0.8 if zz < 0 else -0.8)))
mesh("RyCabinet", "RyCabinetDoors", lv, (88, 106, 96), "Metal")
mesh("RyCabinet", "RyCabinetSign", [rings_mesh([[(-1.12, 1.0, -0.45), (-1.12, 1.0, 0.45), (-1.12, 1.78, 0.0)],
                                                [(-1.16, 1.0, -0.45), (-1.16, 1.0, 0.45), (-1.16, 1.78, 0.0)]])],
     HAZARD)

# ================================================================ RyFootbridge (foot: the deck's top at its middle;
# it spans the yard along x, 60 wide between the walls)
FW = 30.0
tr = []
for z in (-2.8, 2.8):
    tr += [B(2 * FW, 0.35, 0.35, 0, 0.18, z), B(2 * FW, 0.35, 0.35, 0, 3.45, z)]  # chords
    nb = 20
    for i in range(nb):  # Warren diagonals and verticals
        x0 = -FW + i * 2 * FW / nb
        x1 = x0 + 2 * FW / nb
        a, b = (0.3, 3.3) if i % 2 == 0 else (3.3, 0.3)
        tr.append(T([(x0, a, z), (x1, b, z)], 0.11, segs=5))
        tr.append(B(0.18, 3.3, 0.18, x0, 1.8, z))
tr += [B(2 * FW, 0.9, 0.3, 0, -0.7, z) for z in (-2.6, 2.6)]  # the deck girders below
for x in range(-28, 29, 4):
    tr.append(B(0.25, 0.6, 5.4, x, -0.5, 0))
for k in (-1, 1):  # the corbels it bears on at the walls
    tr += [B(1.4, 1.6, 6.6, k * (FW - 0.4), -1.2, 0)]
mesh("RyFootbridge", "RyBridgeTruss", tr, TRUSS, "Metal")
mesh("RyFootbridge", "RyBridgeDeck", [B(2 * FW, 0.25, 5.4, 0, -0.12, 0)], DECK, "DiamondPlate")
hr = []
for z in (-2.45, 2.45):
    hr += [B(2 * FW, 0.14, 0.14, 0, 2.2, z), B(2 * FW, 0.1, 0.1, 0, 1.1, z)]
mesh("RyFootbridge", "RyBridgeRails", hr, RAILYEL, "Metal")
lp = []
for x in (-15.0, 0.0, 15.0):
    lp += [C(0.05, 0.2, x, 3.55, -2.8, segs=6), B(0.6, 0.3, 0.6, x, 3.8, -2.8)]
mesh("RyFootbridge", "RyBridgeLampCase", lp, FRAME, "Metal")
mesh("RyFootbridge", "RyBridgeLamps", [B(0.45, 0.12, 0.45, x, 3.62, -2.8) for x in (-15.0, 0.0, 15.0)], GLOW, "Neon")


# ================================================================ RyPortal and RyPortalSealed (foot: the opening's
# middle on the floor at the wall's face; the stonework stands proud of it toward -z)
def portal(look, pre):
    OW, OH = 26.0, 24.0  # (Config.Story.opening.subway width and height)
    st = []
    for k in (-1, 1):
        for j in range(6):  # rusticated piers: alternating long and short blocks
            y = j * 4.0 + 2.0
            w = 3.0 if j % 2 == 0 else 2.4
            st.append(B(w, 3.7, 0.9, k * (OW / 2 + w / 2), y, -0.45, bev=0.18))
    # the stepped lintel: voussoir-like blocks fanning over the opening, the keystone proud
    nv = 9
    for i in range(nv):
        x = -OW / 2 - 1.2 + (i + 0.5) * (OW + 2.4) / nv
        h = 3.6 + 0.9 * (1 - abs(i - (nv - 1) / 2) / ((nv - 1) / 2))
        st.append(B((OW + 2.4) / nv - 0.2, h, 0.9, x, OH + h / 2 + 0.1, -0.45, bev=0.15))
    st.append(B(OW + 6.4, 0.6, 1.2, 0, OH + 5.3, -0.6, bev=0.1))  # the cornice
    mesh(look, pre + "Stone", st, STONE, "Limestone")
    key = [B(2.4, 5.4, 1.3, 0, OH + 2.6, -0.65, bev=0.15)]
    for k in (-1, 1):
        key.append(B(1.2, 0.8, 1.1, k * (OW / 2 + 1.5), 0.4, -0.55, bev=0.1))  # the plinths
    mesh(look, pre + "Key", key, STONEDK, "Limestone")
    # the date plaque on the keystone and two lamp brackets either side of the mouth
    mesh(look, pre + "Plaque", [B(1.6, 1.0, 0.2, 0, OH + 2.9, -1.35, bev=0.05),
                                B(1.2, 0.2, 0.18, 0, OH + 2.9, -1.48)], BRONZEP, "Metal")
    return OW, OH


portal("RyPortal", "RyPortal")
lamps = []
for k in (-1, 1):
    lamps += [B(0.3, 0.3, 1.2, k * 16.5, 14.0, -0.9), B(0.8, 1.0, 0.8, k * 16.5, 13.6, -1.6, bev=0.08)]
mesh("RyPortal", "RyPortalLampCase", lamps, FRAME, "Metal")
mesh("RyPortal", "RyPortalLamps", [B(0.5, 0.5, 0.5, k * 16.5, 13.45, -1.6) for k in (-1, 1)], GLOW, "Neon")
OW, OH = portal("RyPortalSealed", "RySealed")
fill = [B(OW, OH, 0.4, 0, OH / 2, -0.25)]
for j in range(12):  # brick courses proud of the infill so it reads at a distance
    fill.append(B(OW - 0.2, 0.12, 0.5, 0, 1.0 + j * 2.0, -0.3))
mesh("RyPortalSealed", "RySealedInfill", fill, INFILL, "Brick")
mesh("RyPortalSealed", "RySealedDoor", [B(4.2, 7.0, 0.3, -6.0, 3.5, -0.55, bev=0.05),
                                        B(0.25, 0.25, 0.4, -4.4, 3.4, -0.75)], (60, 72, 84), "Metal")


# ================================================================ the yard's floor and walls (the coordinator's finish
# pass, 2026-12-18: "the ground is flat grey everywhere"): looks laid over the yard as a whole, in the yard's own studs
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def text_mesh(text, size, x, y, z, depth=0.06):
    """Lettering as a mesh facing -z (a look's front), centred on (x, y, z), reading left to right from in front."""
    cu = bpy.data.curves.new("t", "FONT")
    cu.body = text
    cu.size = size
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    cu.extrude = 0  # a flat face against its plate (Roblox draws only its front, which is all that shows)
    cu.resolution_u = 1  # (curves as few straight runs: lettering this size reads the same at a fraction of the triangles)
    try:
        cu.font = bpy.data.fonts.load(FONT, check_existing=True)
    except Exception:
        pass
    ob = bpy.data.objects.new("t", cu)
    bpy.context.scene.collection.objects.link(ob)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bpy.data.objects.remove(ob, do_unlink=True)
    out = bpy.data.objects.new("tm", me)
    bpy.context.scene.collection.objects.link(out)
    out.data.transform(Matrix.Rotation(math.radians(180), 4, "Z") @ Matrix.Rotation(math.radians(90), 4, "X"))
    out.data.transform(Matrix.Translation(Vector(rb(x, y, z))))
    return out


def blot(cx, cz, r, y, seed, n=9, rough=0.35, thick=0.02, stretch=1.0):
    """A flat irregular patch (a stain, a puddle, an oil mark) at height y."""
    R = random.Random(seed)
    pts = []
    for i in range(n):
        a = i / n * 2 * math.pi
        k = r * (1 + R.uniform(-rough, rough))
        pts.append((cx + math.cos(a) * k * stretch, cz + math.sin(a) * k))
    return rings_mesh([[(px, y, pz) for (px, pz) in pts], [(px, y + thick, pz) for (px, pz) in pts]])


YW, YD = 30.0, 70.0  # half the yard's width and depth (Config.Story.opening.subway chamber 60, yard.depth 140)
RUN0, RUN1 = -55.0, 69.0  # the track bed's ends (the buffers at -54.4; the apron beyond them)
R2 = random.Random(1218)

# ---------------------------------------------------------------- RyYardFloor (foot: the yard's middle on the floor)
bed = [prism([(RUN0, 0.0), (RUN0 + 0.6, 0.32), (RUN1, 0.32), (RUN1, 0.0)], -24.0, 24.0)]
for i in range(34):  # loose stones on the bed between the tracks
    tx = R2.choice((-9.5, 9.5)) + R2.uniform(-3.2, 3.2)
    tz = R2.uniform(RUN0 + 2, RUN1 - 2)
    bed.append(S(R2.uniform(0.18, 0.34), tx, 0.32, tz, sc=(1.3, 0.55, 1.0), segs=5, rings=3))
mesh("RyYardFloor", "RyFloorBed", bed, (104, 98, 90), "Pebble")
walk = []
for k in (-1, 1):
    x0, x1 = (k * 24.0, k * 29.95) if k > 0 else (k * 29.95, k * 24.0)
    walk.append(B(abs(x1 - x0), 0.34, 2 * YD - 0.1, (x0 + x1) / 2, 0.17, 0))
    walk.append(B(0.35, 0.42, 2 * YD - 0.1, k * 24.1, 0.21, 0, bev=0.05))  # the kerb
walk.append(B(48.0, 0.34, YD + RUN0 - 0.1, 0, 0.17, (-YD + RUN0) / 2))  # the apron past the buffers
mesh("RyYardFloor", "RyFloorWalk", walk, (160, 154, 146), "Concrete")
stains = []
for i in range(26):
    side = R2.choice((-1, 1))
    if i < 6:
        cx, cz = R2.uniform(-20, 20), R2.uniform(-69, -57)
    else:
        cx, cz = side * R2.uniform(25, 29), R2.uniform(-68, 68)
    stains.append(blot(cx, cz, R2.uniform(0.8, 2.2), 0.345, 100 + i, stretch=R2.uniform(0.7, 1.6)))
mesh("RyYardFloor", "RyFloorStains", stains, (120, 114, 104), "SmoothPlastic")
oil = []
for i in range(12):
    if i < 4:  # under the buffers' ends and by the cabin, where engines stood
        cx, cz = R2.choice((-19.0, 0.0, 19.0)) + R2.uniform(-2, 2), R2.uniform(-60, -56)
    else:
        cx, cz = R2.choice((-1, 1)) * R2.uniform(25, 28.5), R2.uniform(-66, 66)
    oil.append(blot(cx, cz, R2.uniform(0.4, 1.1), 0.35, 200 + i, rough=0.5))
mesh("RyYardFloor", "RyFloorOil", oil, (40, 38, 36), "SmoothPlastic")
pud = []
for i in range(9):
    cx = R2.choice((-1, 1)) * R2.uniform(25.5, 28) if i > 2 else R2.uniform(-16, 16)
    cz = R2.uniform(-66, 64) if i > 2 else R2.uniform(-68, -58)
    pud.append(blot(cx, cz, R2.uniform(0.9, 1.8), 0.352, 300 + i, rough=0.25, thick=0.015, stretch=R2.uniform(1.0, 2.0)))
mesh("RyYardFloor", "RyFloorPuddles", pud, (88, 110, 128), "Glass", alpha=0.3)
gr = []
for k in (-1, 1):
    for z in range(-62, 66, 20):
        gx = k * 28.4
        gr += [B(1.1, 0.06, 1.6, gx, 0.37, z)]
        for j in range(5):
            gr.append(B(0.9, 0.05, 0.1, gx, 0.41, z - 0.6 + j * 0.3))
mesh("RyYardFloor", "RyFloorGrates", gr, (58, 60, 66), "Metal")
weeds = []


def tuft(x, z, seed, h=0.9):
    R = random.Random(seed)
    out = []
    for j in range(4):
        a = R.uniform(0, 2 * math.pi)
        lean = R.uniform(0.15, 0.45)
        hh = h * R.uniform(0.6, 1.2)
        out.append(T([(x, 0.34, z), (x + math.cos(a) * lean, 0.34 + hh, z + math.sin(a) * lean)], [0.08, 0.01], segs=3))
    return out


for i in range(30):  # along both walls' feet, in the far corners and out of the bed's edge
    k = R2.choice((-1, 1))
    weeds += tuft(k * R2.uniform(29.2, 29.8), R2.uniform(-68, 68), 400 + i)
for i in range(8):
    weeds += tuft(R2.uniform(-28, 10), R2.uniform(-69.6, -69), 500 + i, 1.2)
for i in range(10):
    weeds += tuft(R2.choice((-1, 1)) * R2.uniform(23.6, 24.0), R2.uniform(-50, 66), 600 + i, 0.6)
mesh("RyYardFloor", "RyFloorWeeds", weeds, (96, 134, 60), "Grass")
deb = []
for i in range(22):  # broken concrete by the walls and on the apron (decor: nothing to trip on)
    if i < 7:
        cx, cz = R2.uniform(-26, 10), R2.uniform(-69, -57)
    else:
        cx, cz = R2.choice((-1, 1)) * R2.uniform(24.8, 28.8), R2.uniform(-67, 67)
    s_ = R2.uniform(0.25, 0.8)
    ob = B(s_ * R2.uniform(1, 1.8), s_ * R2.uniform(0.5, 1), s_ * R2.uniform(1, 1.6), 0, 0, 0, bev=0.04)
    turn(ob, "up", R2.uniform(0, 360))
    turn(ob, "x", R2.uniform(-15, 15))
    shift(ob, rb(cx, 0.34 + s_ * 0.3, cz))
    deb.append(ob)
mesh("RyYardFloor", "RyFloorDebris", deb, (146, 140, 130), "Concrete")
scrap = [B(0.3, 0.3, 5.0, -26.6, 0.5, -64.0), B(0.3, 0.3, 4.0, -26.0, 0.5, -63.0)]  # rail offcuts
scrap[1] = turn(scrap[1], "up", 12, pivot=(-26.0, 0.5, -63.0))
for i in range(6):  # spikes and chairs off the old track
    ob = B(0.12, 0.12, 0.7, 0, 0, 0)
    turn(ob, "up", R2.uniform(0, 360))
    shift(ob, rb(R2.uniform(-27, -22), 0.4, R2.uniform(-67, -59)))
    scrap.append(ob)
mesh("RyYardFloor", "RyFloorScrap", scrap, (132, 82, 58), "CorrodedMetal")
tim = []
for j in range(4):  # a stack of old sleepers on the apron, by the west wall
    tim.append(B(8.0, 0.32, 0.9, -21.0, 0.51 + (j // 2) * 0.32, -66.6 + (j % 2) * 1.1, bev=0.05))
mesh("RyYardFloor", "RyFloorTimber", tim, (82, 64, 50), "Wood")

# ---------------------------------------------------------------- RyWallDetail (foot: the wall's face at the yard's
# middle on the floor; along the wall is local x, out into the yard local -z; the concrete stands 28 studs)
LOW = 28.0
se = []
for x in range(-64, 65, 8):
    se.append(B(0.22, LOW - 0.8, 0.06, x, LOW / 2, -0.03))
se.append(B(2 * YD - 1, 0.2, 0.06, 0, 14.0, -0.03))
mesh("RyWallDetail", "RyWallSeams", se, (130, 126, 118), "SmoothPlastic")
gm = [B(2 * YD - 1, 1.5, 0.03, 0, 0.75, -0.05)]  # the splash line at the foot
x = -68.0
while x < 68:
    w_ = R2.uniform(0.5, 1.8)
    L_ = R2.choice((R2.uniform(2.5, 7), R2.uniform(5, 12), R2.uniform(9, 19)))
    gm.append(rings_mesh([[(x - w_ / 2, LOW - 0.2, -0.05), (x + w_ / 2, LOW - 0.2, -0.05),
                           (x + w_ * 0.12, LOW - L_, -0.05), (x - w_ * 0.12, LOW - L_, -0.05)],
                          [(x - w_ / 2, LOW - 0.2, -0.07), (x + w_ / 2, LOW - 0.2, -0.07),
                           (x + w_ * 0.12, LOW - L_, -0.07), (x - w_ * 0.12, LOW - L_, -0.07)]]))
    x += R2.uniform(2.5, 11)
mesh("RyWallDetail", "RyWallGrime", gm, (104, 98, 90), "SmoothPlastic", alpha=0.62)
pp = [C(0.28, 2 * YD - 1.4, 0, 3.6, -0.55, segs=8, axis="x"), C(0.18, 2 * YD - 1.4, 0, 4.4, -0.4, segs=8, axis="x")]
for x in range(-66, 67, 6):
    pp.append(B(0.25, 1.4, 0.7, x, 4.0, -0.35))
for x in (-50.0, -8.0, 36.0):  # downpipes from the coping, with a shoe at the foot
    pp += [C(0.3, LOW - 1.2, x, LOW / 2 + 0.2, -0.45, segs=8), T([(x, 1.0, -0.45), (x, 0.5, -1.1)], 0.3, segs=8)]
    for y in range(4, int(LOW), 5):
        pp.append(B(0.75, 0.2, 0.6, x, y, -0.3))
for x in (-30.0, 20.0):
    pp.append(B(1.0, 1.3, 0.5, x, 5.4, -0.25, bev=0.06))  # junction boxes
mesh("RyWallDetail", "RyWallPipes", pp, (104, 110, 104), "Metal")
sg, ink = [], []
for x in (-40.0, 30.0):
    sg.append(B(2.6, 1.8, 0.08, x, 8.0, -0.06))
    ink += [text_mesh("DANGER", 0.42, x, 8.45, -0.12), text_mesh("LIVE WIRES", 0.3, x, 7.55, -0.12)]
    ink.append(rings_mesh([[(x - 1.15, 8.75, -0.12), (x - 0.95, 8.75, -0.12), (x - 1.05, 8.35, -0.12),
                            (x - 0.92, 8.35, -0.12), (x - 1.12, 7.85, -0.12), (x - 1.05, 8.25, -0.12),
                            (x - 1.18, 8.25, -0.12)],
                           [(x - 1.15, 8.75, -0.1), (x - 0.95, 8.75, -0.1), (x - 1.05, 8.35, -0.1),
                            (x - 0.92, 8.35, -0.1), (x - 1.12, 7.85, -0.1), (x - 1.05, 8.25, -0.1),
                            (x - 1.18, 8.25, -0.1)]]))
mesh("RyWallDetail", "RyWallSigns", sg, (250, 200, 40), "SmoothPlastic")
mesh("RyWallDetail", "RyWallSignInk", ink, (24, 22, 30), "SmoothPlastic")

# ---------------------------------------------------------------- RyTrackPlates (foot: the far wall's face on the
# floor, its front toward the yard): enamel track numbers over the buffers, 1 to 3 from the portal's left
pl_, pin = [], []
for (x, n_) in ((19.0, "1"), (0.0, "2"), (-19.0, "3")):
    pl_ += [B(2.4, 2.8, 0.1, x, 7.0, -0.06, bev=0.04)]
    pin.append(text_mesh(n_, 1.8, x, 7.0, -0.14, depth=0.05))
    pin += ring(2.2, 2.6, 0.06, x, 7.0, -0.13, 0.1)
mesh("RyTrackPlates", "RyPlatesEnamel", pl_, (240, 240, 234), "SmoothPlastic")
mesh("RyTrackPlates", "RyPlatesInk", pin, (24, 30, 60), "SmoothPlastic")


# ================================================================ the fit table and the export
def bounds(ob):
    vs = [ob.matrix_world @ v.co for v in ob.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    return lo, hi


TRIS = {}
rows = []
total = 0
for look in sorted(LOOKS):
    rows.append("\t%s = {" % look)
    for name in sorted(LOOKS[look]):
        ob = LOOKS[look][name]
        lo, hi = bounds(ob)
        c = (lo + hi) / 2
        size = hi - lo
        t = kit.tris(ob)
        TRIS[name] = t
        total += t
        rgb, mat, alpha = INFO[name]
        extra = (", alpha = %g" % alpha) if alpha else ""
        rows.append("\t\t%s = { size = { %.3f, %.3f, %.3f }, offset = { %.3f, %.3f, %.3f }, color = { %d, %d, %d }, mat = \"%s\"%s, tris = %d },"
                    % (name, max(size.x, 0.05), max(size.z, 0.05), max(size.y, 0.05), c.x, c.z, -c.y, rgb[0], rgb[1], rgb[2],
                       mat, extra, t))
    rows.append("\t},")
text = "\n".join([
    "-- GENERATED by art/blender/railyard.py: do not edit by hand.",
    "-- The prologue's rail yard in Blender meshes (ReplicatedStorage.Art.RailYard, Shared.SetPieceKit): look -> mesh ->",
    "-- its size and its centre from the look's foot point, in studs (x, up, z), its colour (a copy's tint may replace it),",
    "-- material, transparency and triangles. %d meshes in %d looks, %d triangles." % (len(INFO), len(LOOKS), total),
    "return {",
] + rows + ["}", ""])
FIT = os.path.normpath(os.path.join(kit.ROOT, "..", "src", "config", "RailYardArt.luau"))
with open(FIT, "w") as f:
    f.write(text)
_stylua = shutil.which("stylua") or os.path.expanduser("~/bin/stylua")
if os.path.exists(_stylua):
    subprocess.run([_stylua, "--config-path", os.path.join(os.path.dirname(FIT), "..", "..", "stylua.toml"), FIT], check=False)
print("rail yard: %d looks, %d meshes, %d tris" % (len(LOOKS), len(INFO), total))
for look in sorted(LOOKS):
    print("  %-16s %5d tris  (%s)" % (look, sum(TRIS[n] for n in LOOKS[look]), ", ".join(sorted(LOOKS[look]))))

if "--no-export" not in sys.argv:
    export = []
    for look in LOOKS:
        for name, ob in LOOKS[look].items():
            cp = copy(ob)
            cp.name = name + "_x"
            kit.centre(cp)
            cp.name = name
            cp.data.name = name
            export.append(cp)
    kit.export_fbx(export, os.path.join(kit.ROOT, "export", "RailYard.fbx"))
    for cp in export:
        bpy.data.objects.remove(cp, do_unlink=True)

# ================================================================ previews: the yard as the game builds it
if "--preview" in sys.argv:
    exec(open(os.path.join(os.path.dirname(__file__), "railyard_preview.py")).read())
