# coldopen_post.py: the cold open video's finish (EL 824, 2026-11-22). Draws the comic sound words where the game
# pops them (screen spots from art/blender/coldopen.py, build/coldopen/words.json: pop in with a back-out over
# 0.18 s, tilted, cream with an ink stroke, then grow and fade) and the CAPELINE title slam (Fx.IntroFilm's: in big,
# tilted and see-through, snapping to its size, gold top to orange, held, then out), a soft vignette, then mixes the
# sound from the game's own uploaded atlases (art/export/audio: the boss theme, the sonic boom and flight hum, the
# troopers' shots, the smashes, glass, the fireball, the landing, the title's thud) as Fx.IntroFilm plays them, and
# encodes art/export/intro/ColdOpen.mp4 (H.264 + AAC) with ffmpeg.
# Run (plain python3 with numpy and PIL): python3 art/intro/coldopen_post.py [--no-audio]
import json
import math
import os
import random
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.dirname(HERE)
REPO = os.path.dirname(ART)
BUILD = os.path.join(REPO, "build", "coldopen")
FRAMES = os.path.join(BUILD, "frames")
POST = os.path.join(BUILD, "post")
AUDIO = os.path.join(ART, "export", "audio")
OUT = os.path.join(ART, "export", "intro", "ColdOpen.mp4")
W = json.load(open(os.path.join(BUILD, "words.json")))
# a word on a spot (no actor) is drawn big, as Fx.IntroFilm's word(text, at, w.actor == nil)
BIG = {w["text"] for fr in json.load(open(os.path.join(ART, "export", "intro", "film.json")))["frames"]
       for w in fr["words"] if not w.get("actor")}
FPS = W["fps"]
FONT = "/usr/share/fonts/opentype/inter/InterDisplay-BlackItalic.otf"
PAPER = (255, 226, 90)  # Fx.IntroFilm's PAPER
INK = (18, 16, 26)
RED = (235, 40, 40)
SR = 48000


def font(px):
    return ImageFont.truetype(FONT, max(8, int(px)))


def back_out(k):
    c1, c3 = 1.70158, 2.70158
    return 1 + c3 * (k - 1) ** 3 + c1 * (k - 1) ** 2


def stamp(img, text, cx, cy, height, rot, fill, alpha, grad=None, stroke=0.12):
    """Text of `height` pixels centred on (cx, cy), tilted rot degrees, with a thick ink stroke."""
    if alpha <= 0.01 or height < 4:
        return
    f = font(height)
    sw = max(2, int(height * stroke))
    l, t, r, b = f.getbbox(text, stroke_width=sw)
    w, h = r - l + sw * 2, b - t + sw * 2
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.text((sw - l, sw - t), text, font=f, fill=INK, stroke_width=sw, stroke_fill=INK)
    fillimg = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(fillimg).text((sw - l, sw - t), text, font=f, fill=(255, 255, 255, 255))
    if grad:
        top, bot = grad
        g = np.linspace(0, 1, h)[:, None, None]
        col = (np.array(top) * (1 - g) + np.array(bot) * g).astype(np.uint8)
        col = np.broadcast_to(col, (h, w, 3))
        colour = Image.fromarray(np.ascontiguousarray(col), "RGB").convert("RGBA")
    else:
        colour = Image.new("RGBA", (w, h), (*fill, 255))
    layer.paste(colour, (0, 0), fillimg)
    if alpha < 1:
        a = layer.getchannel("A").point(lambda v: int(v * alpha))
        layer.putalpha(a)
    layer = layer.rotate(rot, resample=Image.BICUBIC, expand=True)
    img.alpha_composite(layer, (int(cx - layer.width / 2), int(cy - layer.height / 2)))


def vignette(size):
    w, h = size
    y, x = np.mgrid[0:h, 0:w]
    d = np.sqrt(((x - w / 2) / (w / 2)) ** 2 + ((y - h / 2) / (h / 2)) ** 2)
    v = np.clip(1 - 0.28 * np.clip(d - 0.55, 0, None) ** 1.6, 0, 1)
    return v[..., None]


def post_frames():
    os.makedirs(POST, exist_ok=True)
    vig = None
    rots = {}
    first_title = None
    for fr in W["frames"]:
        src = os.path.join(FRAMES, "f_%04d.png" % fr["i"])
        if not os.path.exists(src):
            raise SystemExit("coldopen_post: missing %s (render it with art/blender/coldopen.py)" % src)
        img = Image.open(src).convert("RGB")
        if vig is None:
            vig = vignette(img.size)
        img = Image.fromarray((np.asarray(img).astype(np.float32) * vig).astype(np.uint8)).convert("RGBA")
        w, h = img.size
        for wd in fr["words"]:
            if not wd["front"]:
                continue
            key = (wd["text"], round(fr["t"] - wd["age"], 2))
            if key not in rots:
                rots[key] = random.Random(hash(key) & 0xFFFF).uniform(-12, 12)
            age = wd["age"]
            big = wd["text"] in BIG
            base = h * (0.16 if big else 0.1)
            if age < 0.18:
                sc, alpha = back_out(age / 0.18), 1.0
            elif age < 0.9:
                sc, alpha = 1.0, 1.0
            else:
                k = min(1, (age - 0.9) / 0.3)
                sc, alpha = 1 + 0.3 * k, 1 - k
            fill = RED if wd["text"] == "SPARK DETECTED" else PAPER
            x = min(max(wd["x"] * w, w * 0.12), w * 0.88)
            y = min(max(wd["y"] * h, h * 0.12), h * 0.85)
            stamp(img, wd["text"], x, y, base * max(0.05, sc), rots[key], fill, alpha)
        tt = fr.get("title")
        if tt is not None:
            if first_title is None:
                first_title = fr["t"]
            # Fx.IntroFilm.slamTitle: from 2.2 x 0.66 of the screen at 40% see-through, -8 degrees, to 0.7 x 0.22
            # at -3 over 0.25 s (back out), held, then out
            hold, out = 1.2, 0.35
            if tt < 0.25:
                k = back_out(tt / 0.25)
                sc, rot, alpha = 3.14 + (1 - 3.14) * k, -8 + 5 * k, 0.6 + 0.4 * min(1, tt / 0.25)
            elif tt < 0.25 + hold:
                sc, rot, alpha = 1.0, -3, 1.0
            else:
                k = min(1, (tt - 0.25 - hold) / out)
                sc, rot, alpha = 1 + 0.15 * k, -3, 1 - k
            shake = max(0.0, 1 - tt / 0.4) * h * 0.012
            jx = math.sin(tt * 90) * shake
            jy = math.cos(tt * 77) * shake
            stamp(img, "CAPELINE", w / 2 + jx, h * 0.42 + jy, h * 0.17 * sc, rot, PAPER, alpha,
                  grad=((255, 245, 170), (255, 150, 40)), stroke=0.1)
        img.convert("RGB").save(os.path.join(POST, "p_%04d.png" % fr["i"]))
    print("coldopen_post: %d frames drawn" % len(W["frames"]))


# ------------------------------------------------------------------ sound
_atlas = {}


def atlas(name):
    if name not in _atlas:
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(AUDIO, name + ".ogg"), "-f", "f32le",
                              "-ac", "2", "-ar", str(SR), "-"], capture_output=True, check=True).stdout
        _atlas[name] = np.frombuffer(raw, dtype=np.float32).reshape(-1, 2)
    return _atlas[name]


CLIPS = json.load(open(os.path.join(AUDIO, "clips.json")))
MUSIC = json.load(open(os.path.join(AUDIO, "music.json")))


def clip(set_name, key):
    if set_name == "Music":
        start, length = MUSIC[key][0], MUSIC[key][1]
    else:
        start, length = CLIPS[set_name][key][0], CLIPS[set_name][key][1]
    a = atlas(set_name)
    return a[int(start * SR):int((start + length) * SR)]


def pitched(x, pitch):
    if abs(pitch - 1) < 1e-3:
        return x
    n = int(len(x) / pitch)
    idx = np.linspace(0, len(x) - 1, n)
    return np.stack([np.interp(idx, np.arange(len(x)), x[:, c]) for c in range(2)], axis=1).astype(np.float32)


def mix_audio(seconds):
    n = int(seconds * SR)
    out = np.zeros((n, 2), dtype=np.float32)

    def put(x, t, vol=1.0, pitch=1.0, fade=0.0, length=None):
        x = pitched(x, pitch) * vol
        if length is not None:
            x = x[:int(length * SR)]
        if fade:
            k = int(fade * SR)
            if 0 < k < len(x):
                x = x.copy()
                x[-k:] *= np.linspace(1, 0, k)[:, None]
        i = int(t * SR)
        j = min(n, i + len(x))
        if j > i:
            out[i:j] += x[:j - i]

    # the boss theme for the cold open (Fx.IntroFilm's music event at 0), out over the last half second
    put(clip("Music", "boss"), 0.0, 0.55, length=seconds, fade=0.6)
    # the flight's hum under the chase, and the sonic boom as Lodestar breaks away
    hum = clip("Loops", "flyCruise")
    reps = np.concatenate([hum] * (int(9.6 * SR / max(1, len(hum))) + 1))
    put(reps, 0.0, 0.22, length=9.6, fade=0.5)
    put(clip("World", "sonicBoom_1"), 1.3, 0.8)
    rng = random.Random(7)
    for e in W["events"]:
        k, t = e["kind"], e["t"]
        if t >= seconds:
            continue
        if k == "shot":
            put(clip("Hits", "basic_%d" % rng.randint(1, 4)), t, 0.5, 1.3)
        elif k == "smash":
            put(clip("World", "collapse_1"), t, 0.9)
            put(clip("World", "wallSmash_%d" % (1 if e.get("text") != "glass" else 2)), t, 1.0)
            if e.get("text") == "glass":
                put(clip("Hits", "shatter_1"), t + 0.02, 0.8, 1.1)
        elif k == "boom":
            put(clip("Hits", "grenadeBoom_1"), t, 0.9, 0.9)
        elif k == "land":
            put(clip("World", "pound_1"), t, 1.0)
            put(clip("World", "land_1"), t, 1.0, 0.8)
        elif k == "title":
            put(clip("World", "crater_1"), t, 0.9, 0.8)
    peak = float(np.max(np.abs(out))) or 1.0
    if peak > 0.98:
        out *= 0.98 / peak
    path = os.path.join(BUILD, "coldopen.wav")
    import wave
    with wave.open(path, "wb") as wv:
        wv.setnchannels(2)
        wv.setsampwidth(2)
        wv.setframerate(SR)
        wv.writeframes((np.clip(out, -1, 1) * 32767).astype("<i2").tobytes())
    return path


def encode(wav):
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    cmd = ["ffmpeg", "-y", "-v", "error", "-framerate", str(FPS), "-i", os.path.join(POST, "p_%04d.png")]
    if wav:
        cmd += ["-i", wav, "-c:a", "aac", "-b:a", "192k", "-shortest"]
    cmd += ["-c:v", "libx264", "-preset", "slow", "-crf", "18", "-pix_fmt", "yuv420p", "-movflags", "+faststart", OUT]
    subprocess.run(cmd, check=True)
    print("coldopen_post: wrote", OUT, "%.1f MB" % (os.path.getsize(OUT) / 1e6))


if __name__ == "__main__":
    post_frames()
    seconds = len(W["frames"]) / FPS
    wav = None if "--no-audio" in sys.argv else mix_audio(seconds)
    encode(wav)
