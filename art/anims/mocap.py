# mocap.py: real motion-captured gestures for the quest givers and named helpers (EL 213, Lane B 2026-11-22; nate:
# "animations for everything"). Reads CMU motion capture clips (mocap.cs.cmu.edu: "free for use in research and
# commercial projects worldwide"; the BVH conversion by Bruce Hahne, cgspeed.com, mirrored at
# github.com/una-dinosauria/cmu-mocap; licence noted in notes/Tools.md) and retargets their upper body onto the
# blocky R15 rig as Shared.NpcAnim joint keys (degrees, the same CFrame.Angles(rx, ry, rz) on Motor6D.Transform that
# Controllers.NpcGestures writes):
# * Waist: the chest (Spine1) relative to the hips, Neck: the head relative to the chest (rest-relative rotations;
#   the BVH rest is a T-pose with the chest and head square to the hips).
# * Shoulders and elbows by direction: each frame's upper arm and forearm, in the chest's own frame, give the
#   shoulder rotation that takes the R15 arm (hanging, elbow bending forward) onto them, and the elbow's bend.
# Every clip is cut from a window of one capture (CLIPS below), sampled at RATE keys a second, its first and last
# keys eased to the R15 rest so the gesture fades in and out like the hand-keyed ones. Output (generated):
# src/shared/NpcMocap.luau. The BVH files are fetched into build/mocap (not in git).
# Run from the repo root: python3 art/anims/mocap.py [--fetch] [--scan <clip id>]
import math
import os
import subprocess
import sys

import numpy as np

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BUILD = os.path.join(REPO, "build", "mocap")
OUT = os.path.join(REPO, "src", "shared", "NpcMocap.luau")
URL = "https://raw.githubusercontent.com/una-dinosauria/cmu-mocap/master/data/%03d/%s.bvh"
RATE = 10  # keys a second

# name -> (capture, start s, end s, what it is, mirror?). Windows picked with --scan.
CLIPS = {
    "mocapWave": ("141_16", 0.15, 1.85, {}),  # "Wave Hello": the right hand up and rocking
    "mocapWaveBig": ("143_25", 3.2, 4.9, {}),  # "Waving": both arms up overhead
    "mocapTalk": ("18_08", 9.9, 13.9, {"loop": True}),  # "conversation - explain with hand gestures"
    "mocapTalk2": ("19_08", 11.7, 15.7, {"loop": True}),  # the other speaker of the same conversation
    "mocapShrug": ("141_21", 0.5, 1.6, {}),  # "Shrug"
    "mocapShrug2": ("111_25", 0.2, 1.4, {}),  # "Shrug", another actor
    "mocapLaugh": ("13_14", 0.6, 3.0, {}),  # "laugh": the head thrown back, a hand to the chest
    # the emotes (EL 214, gaps58): the waist from upright (world), the deep bows halved for the R15 waist
    "mocapBow": ("111_02", 0.9, 3.0, {"world": True, "wscale": 0.5}),  # "Bow"
    "mocapBowGrand": ("113_02", 0.3, 2.7, {"world": True, "wscale": 0.6}),  # "Bow": one arm across, one out
    "mocapFlex": ("79_94", 2.0, 4.4, {}),  # "flexing": one arm, then both up in a double biceps
    "mocapCheer": ("79_69", 1.6, 4.0, {}),  # "very happy": fists pumped, then both arms up
    # Hero Pass season 2's emotes (EL 453, gaps58): emote bits 26 to 30
    "mocapTwist": ("141_12", 1.0, 3.4, {}),  # "Twist" (the dance)
    "mocapCurtsey": ("141_26", 0.9, 3.0, {"world": True, "wscale": 0.6}),  # "Curtsey"
    "mocapHighFive": ("141_22", 0.3, 1.5, {}),  # "High Five": the right hand up and slapped
    "mocapHappyDance": ("142_09", 2.0, 4.4, {}),  # "Happy Dance"
    "mocapChicken": ("143_34", 0.3, 2.7, {}),  # "Chicken Dance": elbows flapping
    # (EL 214, 2026-11-23) the "superhero" capture for two more emotes
    "mocapHeroPose": ("54_16", 5.5, 9.3, {}),  # "superhero": fists to the hips, chin up
    "mocapPointUp": ("54_16", 0.9, 3.4, {}),  # "superhero": the right arm thrown up to the sky
    # (EL 214, 2026-11-23) the second "superhero" capture (55_22) for Power Up and Comic Pose
    "mocapPowerUp": ("55_22", 7.0, 9.4, {}),  # fists gathered in, then both arms flung out wide
    "mocapComicPose": ("55_22", 15.0, 17.4, {}),  # fists gathered, then one fist to the sky, the other arm out
    # (first-30 polish, 2026-11-23) the Ceremony crowd's cheer: "happy", fists bouncing by the head; 1.75-4.8 s is
    # the window whose ends match best (1.9 degrees apart), so it loops with no ease back to rest
    "mocapCrowdHappy": ("80_43", 1.75, 4.8, {"loop": True, "ease": 0}),
    "mocapCrowdHappy2": ("80_43", 1.75, 4.8, {"loop": True, "ease": 0, "mirror": True}),
    # (Lane B polish, 2026-11-23) "Normal Wait" (137_28): the people's idles and the prologue stage's wait, captured
    # instead of keyed. The arms fold at 17.3 s, hold, and drop at 23 s; 4-9 s is a weight shift and a look round
    "mocapArmsFold": ("137_28", 17.0, 23.0, {}),  # arms folded, a look each way, arms dropped (one gesture)
    "mocapWaitFold": ("137_28", 18.2, 22.2, {"loop": True, "ease": 0}),  # the held fold, head turns, looped
    "mocapLookAround": ("137_28", 4.0, 9.0, {}),  # weight on one leg, a look round over the shoulder
    # (Lane B polish, 2026-11-23) "scared" (79_73): hands up by the face, peeking side to side; the citizens'
    # flinch under fights and collapses (CitizenRenderer), looped seamlessly
    "mocapScared": ("79_73", 3.9, 5.4, {"loop": True, "ease": 0}),
    # (Lane B polish, 2026-11-23) more captured idles for the people: a phone call and a point down the street
    "mocapPhone": ("79_36", 0.9, 4.2, {}),  # "answering the phone": the right hand to the ear, a word, hand down
    "mocapPoint": ("13_27", 15.1, 17.5, {}),  # "direct traffic, wave, point": the right arm out straight, a look
}


# ------------------------------------------------------------------ BVH
class Bvh:
    def __init__(self, path):
        lines = open(path).read().split("\n")
        self.joints = []  # (name, parent index, offset, channel names)
        stack = []
        i = 0
        while not lines[i].strip().startswith("MOTION"):
            t = lines[i].split()
            if t and t[0] in ("ROOT", "JOINT"):
                self.joints.append([t[1], stack[-1] if stack else -1, None, []])
                stack.append(len(self.joints) - 1)
            elif t and t[0] == "End":
                self.joints.append(["_end", stack[-1], None, []])
                stack.append(len(self.joints) - 1)
            elif t and t[0] == "OFFSET":
                self.joints[stack[-1]][2] = np.array([float(x) for x in t[1:4]])
            elif t and t[0] == "CHANNELS":
                self.joints[stack[-1]][3] = t[2:]
            elif t and t[0] == "}":
                stack.pop()
            i += 1
        self.frames = int(lines[i + 1].split()[1])
        self.dt = float(lines[i + 2].split()[2])
        data = [list(map(float, ln.split())) for ln in lines[i + 3:i + 3 + self.frames] if ln.strip()]
        self.data = np.array(data)
        self.index = {j[0]: k for k, j in enumerate(self.joints)}

    def pose(self, f):
        """World rotation and position of every joint at frame f."""
        row = self.data[f]
        c = 0
        rots, poss = [], []
        for name, parent, off, chans in self.joints:
            R = np.eye(3)
            p = np.zeros(3)
            for ch in chans:
                v = row[c]
                c += 1
                if ch.endswith("position"):
                    p["XYZ".index(ch[0])] = v
                else:
                    R = R @ axis(ch[0], v)
            if parent < 0:
                rots.append(R)
                poss.append(p + off)
            else:
                rots.append(rots[parent] @ R)
                poss.append(poss[parent] + rots[parent] @ off)
        return rots, poss


def axis(a, deg):
    t = math.radians(deg)
    c, s = math.cos(t), math.sin(t)
    if a == "X":
        return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
    if a == "Y":
        return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def unit(v):
    n = np.linalg.norm(v)
    return v / n if n > 1e-9 else v


def euler_xyz(R):
    """R = Rx(a) Ry(b) Rz(c), Roblox's CFrame.Angles order: (a, b, c) in degrees."""
    b = math.asin(max(-1.0, min(1.0, R[0, 2])))
    a = math.atan2(-R[1, 2], R[2, 2])
    c = math.atan2(-R[0, 1], R[0, 0])
    return math.degrees(a), math.degrees(b), math.degrees(c)


def basis(right, up):
    """Columns right, up, back (Roblox's X, Y, Z) from a right and an up direction."""
    r = unit(right)
    u = unit(up - r * np.dot(up, r))
    return np.stack([r, u, np.cross(r, u)], axis=1)


# ------------------------------------------------------------------ retarget
class Rig:
    def __init__(self, bvh, world=False):
        self.b = bvh
        # world: the waist bends from upright (a bow folds at the hips, which the R15 rig can only show at its
        # waist), not from the capture's hips
        self.world = world
        J = bvh.index
        self.J = J
        # the rest frame (all rotations zero): the body's right, up and back in BVH space
        rots, poss = self.rest()
        self.B0 = basis(poss[J["RightArm"]] - poss[J["LeftArm"]], poss[J["Neck"]] - poss[J["Hips"]])
        self.neck0 = None
        self.waist0 = None
        self.frame(0)

    def rest(self):
        rots, poss = [], []
        for name, parent, off, chans in self.b.joints:
            if parent < 0:
                rots.append(np.eye(3))
                poss.append(off.copy())
            else:
                rots.append(np.eye(3))
                poss.append(poss[parent] + off)
        return rots, poss

    def frame(self, f, mirror=False):
        rots, poss = self.b.pose(f)
        J = self.J
        # the hips and the chest from the joints' positions (the capture's own spine rotations carry its rest
        # calibration, a 20 degree lean that is not in the body): hips across the thighs and up the lower back,
        # the chest across the shoulders and up the spine to the neck
        hips = basis(poss[J["RightUpLeg"]] - poss[J["LeftUpLeg"]], poss[J["Spine"]] - poss[J["Hips"]])
        chest = basis(poss[J["RightArm"]] - poss[J["LeftArm"]], poss[J["Neck"]] - poss[J["Spine"]])
        out = {}
        base = hips
        if self.world:
            r = hips[:, 0].copy()
            r[1] = 0.0
            base = basis(r, np.array([0.0, 1.0, 0.0]))
        waist = euler_xyz(base.T @ chest)
        if self.waist0 is None:  # and the body's: the capture's T-pose stands upright
            self.waist0 = waist
        out["Waist"] = (waist[0] - self.waist0[0], waist[1] - self.waist0[1], waist[2] - self.waist0[2])
        # the head: its tilt from the neck's direction, its turn from the rotations (rest-relative)
        up = unit(chest.T @ (poss[J["Head"]] - poss[J["Neck1"]]))
        turn = euler_xyz((rots[J["Spine1"]] @ self.B0).T @ (rots[J["Head"]] @ self.B0))[1]
        tilt = (math.degrees(math.atan2(up[2], up[1])), math.degrees(math.atan2(-up[0], up[1])))
        if self.neck0 is None:  # the capture's first frame (its T-pose) is the head's rest: the neck bone's own lean
            self.neck0 = tilt
        out["Neck"] = (tilt[0] - self.neck0[0], turn, tilt[1] - self.neck0[1])
        for side, sign in (("Right", 1), ("Left", -1)):
            sh, el, wr = poss[J[side + "Arm"]], poss[J[side + "ForeArm"]], poss[J[side + "Hand"]]
            d = unit(chest.T @ (el - sh))  # the upper arm in the chest's frame (X right, Y up, Z back)
            fa = unit(chest.T @ (wr - el))
            bend = math.degrees(math.acos(max(-1.0, min(1.0, float(np.dot(d, fa))))))
            perp = fa - d * np.dot(fa, d)
            if np.linalg.norm(perp) < 0.15:  # nearly straight: bend toward the chest's front
                perp = np.array([0.0, 0.0, -1.0]) - d * (-d[2])
            perp = unit(perp)
            # the shoulder's rotation: rest arm (0, -1, 0) -> d, rest bend direction (0, 0, -1) -> perp
            Rm = np.stack([np.cross(-d, -perp) * 0, -d, -perp], axis=1)
            Rm[:, 0] = np.cross(Rm[:, 1], Rm[:, 2])
            out[side + "Shoulder"] = euler_xyz(Rm)
            out[side + "Elbow"] = (bend, 0.0, 0.0)
        if mirror:
            out = mirrored(out)
        return out


def mirrored(o):
    """Left for right (a wave with the other hand): x keeps, y and z flip."""
    m = {}
    for k, v in o.items():
        k2 = k.replace("Right", "#").replace("Left", "Right").replace("#", "Left")
        m[k2] = (v[0], -v[1], -v[2])
    return m


# ------------------------------------------------------------------ clips
def fetch(cap):
    os.makedirs(BUILD, exist_ok=True)
    path = os.path.join(BUILD, cap + ".bvh")
    if not os.path.exists(path):
        subj = int(cap.split("_")[0])
        subprocess.run(["curl", "-sS", "-m", "120", "-o", path, URL % (subj, cap)], check=True)
    return path


def scan(cap, world=False):
    b = Bvh(fetch(cap))
    rig = Rig(b, world)
    step = int(round(0.25 / b.dt))
    for f in range(0, b.frames, step):
        o = rig.frame(f)
        rs, re = o["RightShoulder"], o["RightElbow"]
        ls, le = o["LeftShoulder"], o["LeftElbow"]
        print("%5.2f  R sh %4.0f %4.0f %4.0f el %4.0f | L sh %4.0f %4.0f %4.0f el %4.0f | waist %4.0f %4.0f %4.0f | neck %4.0f %4.0f %4.0f"
              % (f * b.dt, *rs, re[0], *ls, le[0], *o["Waist"], *o["Neck"]))


def busiest(cap, length):
    """The window of `length` s where the hands move most (for the long conversation captures)."""
    b = Bvh(fetch(cap))
    rig = Rig(b)
    step = int(round(0.1 / b.dt))
    fr = [rig.frame(f) for f in range(0, b.frames, step)]
    sig = np.array([[f["RightShoulder"][0], f["RightShoulder"][2], f["RightElbow"][0], f["LeftShoulder"][0],
                     f["LeftShoulder"][2], f["LeftElbow"][0]] for f in fr])
    n = int(length * 10)
    best = max(range(1, len(fr) - n), key=lambda i: float(np.abs(np.diff(sig[i:i + n], axis=0)).sum()))
    print("%s: busiest %.1f s window from %.1f s" % (cap, length, best / 10))


def unwrap(vals):
    out = [vals[0]]
    for v in vals[1:]:
        p = out[-1]
        while v - p > 180:
            v -= 360
        while v - p < -180:
            v += 360
        out.append(v)
    return out


def clip(name, cap, t0, t1, mirror=False, ease=0.35, scale=1.0, loop=False, world=False, wscale=1.0):
    b = Bvh(fetch(cap))
    rig = Rig(b, world)
    n = int(round((t1 - t0) * RATE))
    joints = {}
    frames = []
    for k in range(n + 1):
        f = min(b.frames - 1, int(round((t0 + k / RATE) / b.dt)))
        frames.append(rig.frame(f, mirror))
    dur = n / RATE
    for j in frames[0]:
        chans = [unwrap([fr[j][c] for fr in frames]) for c in range(3)]
        keys = []
        for k in range(n + 1):
            t = k / RATE
            # ease in and out of the R15 rest so the gesture starts and ends at the body's own idle
            w = min(1.0, t / ease, (dur - t) / ease) if ease > 0 else 1.0
            w = w * w * (3 - 2 * w)
            js = scale * (wscale if j == "Waist" else 1.0)
            keys.append((t, chans[0][k] * w * js, chans[1][k] * w * js, chans[2][k] * w * js))
        if loop and ease <= 0:
            # a seamless loop window (no ease to rest): spread the ends' small drift over the clip so the last key
            # is the first (no pop at the wrap)
            d = [keys[-1][c] - keys[0][c] for c in (1, 2, 3)]
            keys = [(t, *(keys[i][c + 1] - d[c] * i / n for c in range(3))) for i, (t, *_) in enumerate(keys)]
            keys[-1] = (keys[-1][0], *keys[0][1:])
        joints[j] = keys
    return {"dur": dur, "loop": loop, "joints": joints, "src": "%s %.1f-%.1f s%s" % (cap, t0, t1, " mirrored" if mirror else "")}


def write(clips):
    rows = [
        "--!strict",
        "-- GENERATED by art/anims/mocap.py: do not edit by hand. Motion-captured gestures for the quest givers and",
        "-- named helpers (EL 213): CMU motion capture (mocap.cs.cmu.edu, free for commercial use; \"The data used in",
        "-- this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF",
        "-- EIA-0196217.\"), retargeted onto the blocky R15 upper body as Shared.NpcAnim clips (keys { t, rx, ry, rz, 0 }",
        "-- in degrees). Shared.NpcAnim adds them to its clip set.",
        "return {",
    ]
    for name in sorted(clips):
        c = clips[name]
        rows.append("\t%s = { -- %s" % (name, c["src"]))
        rows.append("\t\tdur = %.2f," % c["dur"])
        if c["loop"]:
            rows.append("\t\tloop = true,")
        rows.append("\t\tjoints = {")
        for j in sorted(c["joints"]):
            ks = ", ".join("{ %.1f, %.1f, %.1f, %.1f, 0, 1 }" % k for k in c["joints"][j])  # 1: linear between the dense keys
            rows.append("\t\t\t%s = { %s }," % (j, ks))
        rows.append("\t\t},")
        rows.append("\t},")
    rows.append("}")
    open(OUT, "w").write("\n".join(rows) + "\n")
    print("mocap.py: %d clips -> %s" % (len(clips), OUT))


if __name__ == "__main__":
    if "--busy" in sys.argv:
        busiest(sys.argv[sys.argv.index("--busy") + 1], float(sys.argv[sys.argv.index("--busy") + 2]))
        sys.exit(0)
    if "--scan" in sys.argv:
        scan(sys.argv[sys.argv.index("--scan") + 1], "--world" in sys.argv)
        sys.exit(0)
    write({name: clip(name, *spec[:3], **spec[3]) for name, spec in CLIPS.items()})
