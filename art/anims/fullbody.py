# fullbody.py: full-body motion capture on the blocky R15 body, for the pre-rendered films (EL 831, Lane B
# 2026-11-23: nate picked "Pre-rendered video" for the prologue and said "The animations are shit"). The same CMU
# captures as mocap.py (mocap.cs.cmu.edu, free for commercial use; the BVH conversion by Bruce Hahne, mirrored at
# github.com/una-dinosauria/cmu-mocap; notes/Tools.md), but every part of the body, root motion included:
# * Each part's orientation comes from where the capture's joints are (directions, not the capture's own joint
#   rotations, which carry its calibration lean): the hips across the thighs and up the lower back, the chest
#   across the shoulders and up the spine, each thigh and upper arm along its bone with the knee's or elbow's bend
#   plane for its twist, each shin and forearm along its bone hinged on its parent's X axis (a real hinge, so a
#   knee never bends sideways), each foot along the toe, the head turned by the capture's neck.
# * Lengths: the capture is scaled so its legs are the R15 body's legs (hip to sole, 2 studs), so strides land
#   where the feet are. Feet on the ground: in contact frames the lowest sole is set on the floor.
# * The clip's frame: at its first sample the body faces -Z (Roblox's forward) with its hips over the origin.
# Every matrix here is in Roblox's axes (x right, y up, z back), studs, feet frame (the floor at y = 0); the films
# convert to Blender's axes themselves. Pure numpy, so Blender's python and plain python3 both run it.
import json
import math
import os
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
from mocap import Bvh, unit, URL, BUILD  # noqa: E402

RIG = json.load(open(os.path.join(REPO, "art", "thumbs", "pieces.json")))["rig"]
G = RIG["ground"]
PIVOT = {j["part1"]: np.array([j["pivot"][0], j["pivot"][1] + G, j["pivot"][2]]) for j in RIG["joints"]}
PARENT = {j["part1"]: j["part0"] for j in RIG["joints"]}
ORDER = [j["part1"] for j in RIG["joints"]]
HIP_Y = PIVOT["LeftUpperLeg"][1]  # the R15 hip joints' height over the soles
HIPS_AT = np.array([0.0, HIP_Y, 0.0])


def fetch(cap):
    os.makedirs(BUILD, exist_ok=True)
    path = os.path.join(BUILD, cap + ".bvh")
    if not os.path.exists(path):
        subj = int(cap.split("_")[0])
        subprocess.run(["curl", "-sS", "-m", "120", "-o", path, URL % (subj, cap)], check=True)
    return path


def frame_of(x, y, z):
    """Columns x, y, z: a rotation."""
    return np.stack([unit(x), unit(y), unit(z)], axis=1)


def ortho(v, n):
    """v with its n part taken out."""
    return v - n * np.dot(v, n)


def rot_y(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def m4(R=None, p=None):
    M = np.eye(4)
    if R is not None:
        M[:3, :3] = R
    if p is not None:
        M[:3, 3] = p
    return M


class Clip:
    """One capture window as the R15 body's poses: sample(t) -> ({part: 4x4 in the clip's frame}, contact)."""

    def __init__(self, cap, t0=0.0, t1=None, mirror=False):
        self.cap = cap
        self.b = Bvh(fetch(cap))
        b = self.b
        self.J = b.index
        self.mirror = mirror
        self.t0 = t0
        self.t1 = t1 if t1 is not None else (b.frames - 1) * b.dt
        self.dur = self.t1 - self.t0
        J = self.J
        # the capture's own axes turned into the body's: at rest (its T-pose) the hips' right, up and back are the
        # body's x, y and z, so a part's rest is the identity like the R15 body's
        self.C = np.eye(3)
        _, rp = self._rest()
        self.C = self._hips(rp)
        _, rp = self._rest()
        leg = rp[J["LeftUpLeg"]][1] - min(rp[J["LeftToeBase"]][1], rp[J["LeftFoot"]][1] - 1.0)
        self.s = HIP_Y / max(leg, 1e-6)
        # the chest's and hips' rest bases (the capture's T-pose), so a part at rest is square to the body
        self.chest0 = self._chest(rp)
        self.hips0 = self._hips(rp)
        # the floor: the lowest toe over the window
        lows = []
        for f in self._frames():
            _, p = self._pose(f)
            lows.append(min(p[J["LeftToeBase"]][1], p[J["RightToeBase"]][1], p[J["LeftFoot"]][1],
                            p[J["RightFoot"]][1]))
        self.floor = float(np.percentile(lows, 3))
        # the clip's frame: heading and position at its first sample
        _, p0 = self._pose(self._f(self.t0))
        H = self._hips(p0)
        back = H[:, 2].copy()
        back[1] = 0
        back = unit(back)
        # turn about y so `back` becomes +z
        self.turn = rot_y(-math.atan2(back[0], back[2]))
        mid = (p0[J["LeftUpLeg"]] + p0[J["RightUpLeg"]]) / 2
        self.origin = np.array([mid[0], self.floor, mid[2]])

    def _rest(self):
        rots, poss = [], []
        for name, parent, off, chans in self.b.joints:
            rots.append(np.eye(3))
            poss.append(off.copy() if parent < 0 else poss[parent] + off)
        return rots, [self.C.T @ v for v in poss]

    def _frames(self):
        b = self.b
        return range(self._f(self.t0), self._f(self.t1) + 1, max(1, int(round(0.05 / b.dt))))

    def _pose(self, f):
        rots, p = self.b.pose(f)
        C = self.C
        return [C.T @ R @ C for R in rots], [C.T @ v for v in p]

    def _f(self, t):
        return max(0, min(self.b.frames - 1, int(round(t / self.b.dt))))

    def _hips(self, p):
        J = self.J
        return frame_of(*self._xyz(p[J["RightUpLeg"]] - p[J["LeftUpLeg"]], p[J["Spine"]] - p[J["Hips"]]))

    def _chest(self, p):
        J = self.J
        return frame_of(*self._xyz(p[J["RightArm"]] - p[J["LeftArm"]], p[J["Neck"]] - p[J["Spine"]]))

    @staticmethod
    def _xyz(right, up):
        r = unit(right)
        u = unit(ortho(up, r))
        return r, u, np.cross(r, u)

    def pose_at(self, t):
        """{part: 3x3 world orientation} and the hips' midpoint and soles, in the capture's space (unturned)."""
        b, J = self.b, self.J
        # between captured frames: the nearer one (120 fps captures: plenty)
        rots, p = self._pose(self._f(self.t0 + t))
        if self.mirror:
            p = [np.array([-v[0], v[1], v[2]]) for v in p]
            swap = {}
            for name, k in J.items():
                if name.startswith("Left"):
                    swap[k] = J.get("Right" + name[4:], k)
                elif name.startswith("Right"):
                    swap[k] = J.get("Left" + name[5:], k)
                elif name.startswith("L") and name[1:] in ("HipJoint", "Thumb"):
                    swap[k] = J.get("R" + name[1:], k)
                elif name.startswith("R") and name[1:] in ("HipJoint", "Thumb"):
                    swap[k] = J.get("L" + name[1:], k)
            p = [p[swap.get(k, k)] for k in range(len(p))]
        O = {}
        hips = self._hips(p)
        chest = self._chest(p) @ self.chest0.T
        O["LowerTorso"] = hips
        O["UpperTorso"] = chest
        # the head: the chest's frame, tipped along the neck and turned toward where the face points
        neck_up = unit(p[J["Head"]] - p[J["Neck1"]])
        hd = rots[J["Head"]]
        fwd = -hd[:, 2]
        fwd = unit(ortho(fwd, neck_up)) if np.linalg.norm(ortho(fwd, neck_up)) > 0.2 else -chest[:, 2]
        O["Head"] = frame_of(np.cross(neck_up, -fwd), neck_up, -fwd)
        for side in ("Left", "Right"):
            hip, knee, ank, toe = (p[J[side + n]] for n in ("UpLeg", "Leg", "Foot", "ToeBase"))
            d = unit(knee - hip)
            shin = unit(ank - knee)
            back = ortho(shin, d)
            if np.linalg.norm(back) < 0.12:  # nearly straight: the hips' back
                back = ortho(hips[:, 2], d)
            Z = unit(back)
            Y = -d
            X = np.cross(Y, Z)
            O[side + "UpperLeg"] = frame_of(X, Y, Z)
            Y2 = -shin
            X2 = unit(ortho(X, Y2))
            O[side + "LowerLeg"] = frame_of(X2, Y2, np.cross(X2, Y2))
            f = toe - ank
            Z3 = unit(-ortho(f, -Y2 * 0 + np.array([0.0, 1.0, 0.0])) if np.linalg.norm(f) > 1e-6 else -f)
            Z3 = unit(-f)
            X3 = unit(ortho(X2, Z3))
            O[side + "Foot"] = frame_of(X3, np.cross(Z3, X3), Z3)
            sh, el, wr = (p[J[side + n]] for n in ("Arm", "ForeArm", "Hand"))
            ua = unit(el - sh)
            fa = unit(wr - el)
            front = ortho(fa, ua)
            if np.linalg.norm(front) < 0.15:
                front = ortho(-chest[:, 2], ua)
            Z = -unit(front)
            Y = -ua
            X = np.cross(Y, Z)
            O[side + "UpperArm"] = frame_of(X, Y, Z)
            Y2 = -fa
            X2 = unit(ortho(X, Y2))
            O[side + "LowerArm"] = frame_of(X2, Y2, np.cross(X2, Y2))
            O[side + "Hand"] = O[side + "LowerArm"]
        mid = (p[J["LeftUpLeg"]] + p[J["RightUpLeg"]]) / 2
        soles = [p[J["LeftToeBase"]][1], p[J["RightToeBase"]][1], p[J["LeftFoot"]][1], p[J["RightFoot"]][1]]
        return O, mid, min(soles)

    def sample(self, t, in_place=False, ground=True):
        """{part: 4x4} in the clip's frame (feet frame: the floor at y = 0, facing -z at t = 0)."""
        t = max(0.0, min(self.dur, t))
        O, mid, sole = self.pose_at(t)
        T = self.turn
        O = {k: T @ v for k, v in O.items()}
        at = T @ (mid - self.origin) * self.s
        if in_place:
            at[0] = at[2] = 0.0
        W = {"HumanoidRootPart": m4()}
        Lt = O["LowerTorso"]
        W["LowerTorso"] = m4(Lt, at - Lt @ HIPS_AT)
        for part in ORDER[1:]:
            par = PARENT[part]
            Rp = W[par][:3, :3]
            Rel = Rp.T @ O[part]
            pv = PIVOT[part]
            W[part] = W[par] @ m4(None, pv) @ m4(Rel) @ m4(None, -pv)
        if ground:
            low = min(self._sole_y(W, side) for side in ("Left", "Right"))
            air = (sole - self.floor) * self.s
            # in contact (the capture's lowest sole near its floor) the lowest R15 sole sits on y = 0; in the air
            # the capture's own height over the floor
            lift = -low if air < 0.25 else air - low
            for k in W:
                W[k][1, 3] += lift
        return W

    @staticmethod
    def _sole_y(W, side):
        M = W[side + "Foot"]
        ys = []
        for dx in (-0.3, 0.3):
            for dz in (-0.6, 0.45):
                ys.append((M @ np.array([PIVOT[side + "Foot"][0] + dx, 0.0, dz, 1.0]))[1])
        return min(ys)

    def speed(self):
        """Average ground speed over the window, studs a second."""
        a = self.sample(0.0)["LowerTorso"][:3, 3]
        b = self.sample(self.dur)["LowerTorso"][:3, 3]
        return float(np.linalg.norm((b - a)[[0, 2]]) / max(self.dur, 1e-6))


if __name__ == "__main__":
    c = Clip(sys.argv[1] if len(sys.argv) > 1 else "127_03")
    print("scale", c.s, "dur", c.dur, "speed", c.speed())
    for t in np.arange(0, c.dur, 0.25):
        W = c.sample(t)
        lt = W["LowerTorso"][:3, 3]
        print("%.2f hips %.2f %.2f %.2f  Lfoot %.2f Rfoot %.2f" % (t, *lt, W["LeftFoot"][1, 3], W["RightFoot"][1, 3]))
