# trailer.py: a 28-second store trailer (EL 681, Lane B 2026-11-22: "a trailer video (an optional 4th
# thumbnail)"), cut from what the game already has, nothing new rendered:
# * the cold open film's chase and smashes (build/coldopen/post, art/blender/coldopen.py + coldopen_post.py) with its
#   own sound,
# * the store art's raw renders (art/export/store/raw: the creator line-up, the world boss, the fake hero) and the
#   side quests' comic panels (art/export/panels), each slowly pushed in with a feature line stamped on it the way the
#   cold open stamps its sound words,
# * the cold open's CAPELINE slam, then an end card with the drawn logo (art/export/ui/logo.png, DRAFT until nate
#   OKs it) and PLAY NOW.
# Music: the game's own chase loop under the cards and the victory sting on the end card (art/export/audio). Every
# line is fixed text; no real show, brand or person.
# Output: art/export/intro/Trailer.mp4 (1280 x 720, 30 fps, H.264 + AAC). Roblox videos need nate's ID check first
# (the same block as the cold open; Launch Checklist).
# Run (plain python3 with numpy and PIL, after coldopen_post.py has drawn build/coldopen/post):
#   python3 art/intro/trailer.py [--no-audio] [--sheet]
import os
import subprocess
import sys
import wave

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import coldopen_post as CP  # noqa: E402  (stamp, vignette, the sound atlases)

ART = CP.ART
REPO = CP.REPO
BUILD = os.path.join(REPO, "build", "trailer")
FRAMES = os.path.join(BUILD, "frames")
OUT = os.path.join(ART, "export", "intro", "Trailer.mp4")
W, H, FPS = 1280, 720, 30
SR = CP.SR
COLD_FPS = CP.FPS

GOLD = ((255, 236, 120), (255, 150, 40))
WHITE = (250, 248, 240)

# (kind, source, seconds, line, from, to): "cold" plays the cold open from `from` to `to` s; "still" pushes in on
# an image with its line; "end" is the end card
SHOTS = [
    ("cold", None, 7.8, None, 3.0, 10.8),
    ("still", "store/raw/thumb_build.png", 2.0, "BUILD YOUR HERO", None, None),
    ("still", "panels/Panel_showstopperStory_1.png", 1.6, "UNLOCK WILD POWERS", None, None),
    ("still", "panels/Panel_lastStand_3.png", 1.6, "STOP THE ROBOT ARMY", None, None),
    ("still", "panels/Panel_lastStand_4.png", 1.6, "SMASH EVERYTHING", None, None),
    ("still", "store/raw/thumb_boss.png", 2.0, "GIANT WORLD BOSSES", None, None),
    ("still", "panels/Panel_vesperStory_1.png", 1.6, "TEAM UP WITH FRIENDS", None, None),
    ("still", "store/raw/thumb_twist.png", 2.0, "TRUST NO HERO", None, None),
    ("still", "panels/Panel_doubleCrossStory_1.png", 1.8, "HERO OR VILLAIN?", None, None),
    ("cold", None, 2.2, None, 10.8, 13.0),
    ("end", None, 4.0, None, None, None),
]


def ease(k):
    return k * k * (3 - 2 * k)


def cover(img, zoom, drift):
    """img scaled to cover W x H, zoomed by `zoom` and drifted (dx, dy in fractions of the spare room)."""
    sw, sh = img.size
    s = max(W / sw, H / sh) * zoom
    nw, nh = int(sw * s + 0.5), int(sh * s + 0.5)
    big = img.resize((nw, nh), Image.LANCZOS)
    ox = (nw - W) * (0.5 + drift[0] * 0.5)
    oy = (nh - H) * (0.5 + drift[1] * 0.5)
    return big.crop((int(ox), int(oy), int(ox) + W, int(oy) + H))


def cold_frame(t):
    i = min(int(t * COLD_FPS), len(os.listdir(CP.POST)) - 1)
    img = Image.open(os.path.join(CP.POST, "p_%04d.png" % i)).convert("RGB")
    return img.resize((W, H), Image.LANCZOS)


def halftone_back():
    y, x = np.mgrid[0:H, 0:W]
    base = np.zeros((H, W, 3), np.float32)
    base[..., 0], base[..., 1], base[..., 2] = 20, 18, 34
    d = np.hypot(x - W / 2, y - H * 0.45) / (W * 0.6)
    glow = np.clip(1 - d, 0, 1) ** 1.5
    base += glow[..., None] * np.array([90, 60, 20], np.float32)
    cell = 14
    cx, cy = (x % cell) - cell / 2, (y % cell) - cell / 2
    dots = (np.hypot(cx, cy) < (cell * 0.42 * glow)).astype(np.float32)
    base += dots[..., None] * np.array([40, 30, 10], np.float32)
    return Image.fromarray(np.clip(base, 0, 255).astype(np.uint8), "RGB")


def render():
    os.makedirs(FRAMES, exist_ok=True)
    vig = CP.vignette((W, H))
    logo = Image.open(os.path.join(ART, "export", "ui", "logo.png")).convert("RGBA")
    back = halftone_back()
    n = 0
    cues = []  # (t, kind) for the sound
    t0 = 0.0
    for si, (kind, src, secs, line, a, b) in enumerate(SHOTS):
        cues.append((t0, kind, a, b, secs))
        img = Image.open(os.path.join(ART, "export", src)).convert("RGB") if src else None
        frames = int(round(secs * FPS))
        drift = ((-1) ** si * 0.6, (-1) ** (si // 2) * 0.4)
        for f in range(frames):
            k = f / max(1, frames - 1)
            if kind == "cold":
                fr = cold_frame(a + (b - a) * k)
            elif kind == "still":
                fr = cover(img, 1.0 + 0.09 * ease(k), (drift[0] * (k - 0.5), drift[1] * (k - 0.5)))
            else:
                fr = back.copy()
            fr = Image.fromarray((np.asarray(fr).astype(np.float32) * vig).astype(np.uint8)).convert("RGBA")
            if kind == "still":
                age = f / FPS
                if age < 0.16:
                    sc, alpha = CP.back_out(age / 0.16), 1.0
                else:
                    sc, alpha = 1.0 + 0.03 * (age - 0.16), 1.0
                if secs - age < 0.12:
                    alpha = max(0.0, (secs - age) / 0.12)
                rot = (-6 if si % 2 else 5)
                CP.stamp(fr, line, W / 2, H * 0.8, H * 0.12 * sc, rot, WHITE, alpha, grad=GOLD)
                if f < 2:  # the cut's flash
                    flash = Image.new("RGBA", (W, H), (255, 255, 255, 150 if f == 0 else 70))
                    fr.alpha_composite(flash)
            elif kind == "end":
                age = f / FPS
                k1 = min(1.0, age / 0.35)
                s = 0.6 + 0.4 * CP.back_out(k1) if k1 < 1 else 1.0 + 0.02 * (age - 0.35)
                lw = int(W * 0.62 * s)
                lh = int(logo.height * lw / logo.width)
                lg = logo.resize((lw, lh), Image.LANCZOS)
                if k1 < 1:
                    lg.putalpha(lg.getchannel("A").point(lambda v: int(v * k1)))
                fr.alpha_composite(lg, (int(W / 2 - lw / 2), int(H * 0.42 - lh / 2)))
                if age > 0.7:
                    pulse = 1.0 + 0.04 * np.sin((age - 0.7) * 6)
                    CP.stamp(fr, "PLAY NOW", W / 2, H * 0.78, H * 0.1 * pulse, -4, WHITE,
                             min(1.0, (age - 0.7) / 0.2), grad=GOLD)
                if age > 1.2:
                    CP.stamp(fr, "HEROES AND VILLAINS WANTED", W / 2, H * 0.9, H * 0.045, 0, WHITE,
                             min(1.0, (age - 1.2) / 0.3), stroke=0.16)
                if secs - age < 0.5:
                    dark = Image.new("RGBA", (W, H), (0, 0, 0, int(255 * (1 - (secs - age) / 0.5))))
                    fr.alpha_composite(dark)
            fr.convert("RGB").save(os.path.join(FRAMES, "t_%04d.png" % n))
            n += 1
        t0 += secs
    print("trailer: %d frames, %.1f s" % (n, n / FPS))
    return n / FPS, cues


def read_wav(path):
    with wave.open(path) as wv:
        raw = wv.readframes(wv.getnframes())
        return np.frombuffer(raw, dtype="<i2").reshape(-1, 2).astype(np.float32) / 32767


def mix(seconds, cues):
    n = int(seconds * SR)
    out = np.zeros((n, 2), np.float32)

    def put(x, t, vol=1.0, fade_in=0.0, fade_out=0.0, length=None):
        x = x * vol
        if length is not None:
            x = x[:int(length * SR)]
        x = x.copy()
        if fade_in:
            k = min(len(x), int(fade_in * SR))
            x[:k] *= np.linspace(0, 1, k)[:, None]
        if fade_out:
            k = min(len(x), int(fade_out * SR))
            x[-k:] *= np.linspace(1, 0, k)[:, None]
        i = int(t * SR)
        j = min(n, i + len(x))
        if j > i:
            out[i:j] += x[:j - i]

    cold = read_wav(os.path.join(CP.BUILD, "coldopen.wav"))
    chase = CP.clip("Music", "chase")
    for t, kind, a, b, secs in cues:
        if kind == "cold":
            put(cold[int(a * SR):int(b * SR)], t, 0.95, 0.05, 0.3)
        elif kind == "still":
            put(CP.clip("World", "land_1"), t, 0.35)
            put(CP.clip("Hits", "basic_2"), t, 0.25, length=0.4)
    # the chase loop under the cards (from the first card to the slam), the victory sting on the end card
    first = next(c[0] for c in cues if c[1] == "still")
    last = [c for c in cues if c[1] == "cold"][-1][0]
    put(chase, first - 0.3, 0.62, 0.4, 0.5, length=last - first + 0.6)
    end = next(c[0] for c in cues if c[1] == "end")
    put(CP.clip("Music", "victory"), end + 0.1, 0.8, 0.0, 0.6)
    peak = float(np.max(np.abs(out))) or 1.0
    if peak > 0.98:
        out *= 0.98 / peak
    path = os.path.join(BUILD, "trailer.wav")
    with wave.open(path, "wb") as wv:
        wv.setnchannels(2)
        wv.setsampwidth(2)
        wv.setframerate(SR)
        wv.writeframes((np.clip(out, -1, 1) * 32767).astype("<i2").tobytes())
    return path


def encode(wav):
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    cmd = ["ffmpeg", "-y", "-v", "error", "-framerate", str(FPS), "-i", os.path.join(FRAMES, "t_%04d.png")]
    if wav:
        cmd += ["-i", wav, "-c:a", "aac", "-b:a", "192k", "-shortest"]
    cmd += ["-c:v", "libx264", "-preset", "slow", "-crf", "19", "-pix_fmt", "yuv420p", "-movflags", "+faststart", OUT]
    subprocess.run(cmd, check=True)
    print("trailer: wrote", OUT, "%.1f MB" % (os.path.getsize(OUT) / 1e6))


def sheet(total):
    files = sorted(os.listdir(FRAMES))
    picks = [files[int(i * (len(files) - 1) / 15)] for i in range(16)]
    s = Image.new("RGB", (4 * 320, 4 * 180))
    for i, f in enumerate(picks):
        s.paste(Image.open(os.path.join(FRAMES, f)).resize((320, 180)), ((i % 4) * 320, (i // 4) * 180))
    s.save(os.path.join(BUILD, "sheet.png"))


if __name__ == "__main__":
    total, cues = render()
    if "--sheet" in sys.argv:
        sheet(total)
    wav = None if "--no-audio" in sys.argv else mix(total, cues)
    encode(wav)
