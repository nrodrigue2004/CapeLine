# music.py: Capeline's own music (composed here, so licence-clean: the orchestra is the VS Chamber Orchestra CE's CC0
# samples through orch.py, since 2026-11-21; the light drums are synth from dsp.py): the three loops of the spec (city patrol by day and by night, the boss theme), the victory
# sting and the context loops (combat, mission, chase, ceremony, deep, hq; first-30 2026-11-20), as one stereo atlas art/export/audio/Music.ogg + art/export/audio/music.json ({track: [start, length, loop]}).
# Each loop is a whole number of bars with its reverb tail wrapped onto its head, so it loops with no seam.
#   python3 -I art/audio/music.py <download root>
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import dsp  # noqa: E402
import orch  # noqa: E402
from dsp import SR, db, horn, hp, lp, thump  # noqa: E402

REPO = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(REPO, "art", "export", "audio")
PIANO = "Meta-open-sound/src/systems/instruments/meta-piano/ogg/"
NAMES = {0: "C", 1: "Cs", 2: "D", 3: "Ds", 4: "E", 5: "F", 6: "Fs", 7: "G", 8: "Gs", 9: "A", 10: "As", 11: "B"}
rng = np.random.default_rng(11)


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def piano(m, vel=2, dur=2.0):
    x = dsp.load(PIANO + "INSPiano_Vel%02d_%s%d_01.ogg" % (vel, NAMES[m % 12], m // 12 - 1))[: int(dur * SR)]
    return dsp.fade(x, 0.001, 0.25)


def kick():
    return thump(130, 45, 0.4, 0.11, 0.6, 2.2)


def snare():
    n = int(0.25 * SR)
    x = dsp.bp(dsp.noise(0.25), 1200, 7000) * dsp.env_exp(n, 0.06)
    t = np.arange(n) / SR
    return x * 0.8 + np.sin(2 * np.pi * 190 * t) * dsp.env_exp(n, 0.04) * 0.6


def hat(open_=False):
    d = 0.3 if open_ else 0.06
    n = int(d * SR)
    return hp(dsp.noise(d), 7000) * dsp.env_exp(n, 0.09 if open_ else 0.018) * 0.5


def tom(f=110):
    return thump(f * 1.6, f, 0.5, 0.16, 0.3, 1.6)


def crash():
    n = int(2.0 * SR)
    return hp(dsp.noise(2.0), 3500) * dsp.env_exp(n, 0.6) * 0.5


def pad(ms, dur, cutoff=1400):
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for m in ms:
        for d in (-0.006, 0.0, 0.007):
            ph = 2 * np.pi * hz(m) * (1 + d) * t + rng.uniform(0, 6)
            x += 2 * ((ph / (2 * np.pi)) % 1) - 1
    x = lp(x, cutoff, 2) * dsp.adsr(n, min(0.4, dur / 3), 0.2, 0.9, min(0.5, dur / 3))
    return x / (np.max(np.abs(x)) + 1e-9)


def bass(m, dur, cutoff=500):
    n = int(dur * SR)
    t = np.arange(n) / SR
    ph = 2 * np.pi * hz(m) * t
    x = (2 * ((ph / (2 * np.pi)) % 1) - 1) * 0.6 + np.sin(ph) * 0.7
    return lp(x, cutoff, 2) * dsp.adsr(n, 0.005, 0.08, 0.7, 0.05)


def brass(m, dur, cutoff=2200):
    return horn(hz(m), dur, cutoff=cutoff, vib=0.004, a=0.04, r=0.12) * 0.9


class Track:
    def __init__(self, bpm, bars, tail=3.0):
        self.beat = 60.0 / bpm
        self.len = bars * 4 * self.beat
        n = int((self.len + tail) * SR)
        self.L = np.zeros(n)
        self.R = np.zeros(n)

    def put(self, x, beat, g=0.0, pan=0.0):
        o = int(beat * self.beat * SR)
        if o >= len(self.L):
            return
        x = x[: len(self.L) - o] * db(g)
        self.L[o:o + len(x)] += x * np.sqrt((1 - pan) / 2)
        self.R[o:o + len(x)] += x * np.sqrt((1 + pan) / 2)

    def render(self, room=1.6, mix=0.22, target=-14.0):
        n = int(self.len * SR)
        out = []
        for ch, seed in ((self.L, 0), (self.R, 1)):
            dsp.rng = np.random.default_rng(100 + seed)
            w = dsp.reverb(ch, room, mix)
            y = w[:n].copy()
            tail = w[n:]
            k = min(len(tail), n)
            y[:k] += tail[:k]  # the tail wraps onto the head: a seamless loop
            out.append(y)
        y = np.stack(out, 1)
        y = hp(y.T, 30).T
        rms = 10 * np.log10(np.mean(y ** 2) + 1e-12)
        y = y * db(target - rms)
        k = 96  # a 2 ms dip at the seam so no loop point can click
        y[:k] *= np.linspace(0, 1, k)[:, None]
        y[-k:] *= np.linspace(1, 0, k)[:, None]
        return dsp.limit(y, 0.85)


def chords_of(prog, oct_=48):
    q = {"C": [0, 4, 7], "G": [7, 11, 14], "Am": [9, 12, 16], "F": [5, 9, 12], "Em": [4, 7, 11], "Dm": [2, 5, 9],
         "Bb": [10, 14, 17], "A": [9, 13, 16], "Dsus": [2, 7, 9], "Eb": [3, 7, 10], "Gm": [7, 10, 14]}
    return [[oct_ + i for i in q[c]] for c in prog]


# -- the orchestra (nate, 2026-11-21: "I THINK THE MUSIC COULD BE MORE ORCHESTRA. like lego batman"): every theme is
# a big, heroic, playful orchestra from orch.py (VS Chamber Orchestra CE, CC0): brass melodies and stabs, string
# ostinatos, pizzicato, timpani, cymbal swells, choir hits and rising stingers into each section. The tunes are our
# own: the hero motif (HERO, C major) and the villain motif (VILLAIN, D minor) are Capeline's, written here.
HERO = [(0, 0, 67, .5), (0, .5, 72, .5), (0, 1, 76, 1), (0, 2, 74, .5), (0, 2.5, 72, .5), (0, 3, 79, 1),
        (1, 0, 81, 1.5), (1, 1.5, 79, .5), (1, 2, 77, .5), (1, 2.5, 76, .5), (1, 3, 74, 1),
        (2, 0, 76, .5), (2, .5, 77, .5), (2, 1, 79, 1), (2, 2, 84, 1.5), (2, 3.5, 83, .5), (3, 0, 84, 3),
        (4, 0, 79, .5), (4, .5, 77, .5), (4, 1, 76, 1), (4, 2, 74, 1), (4, 3, 72, 1),
        (5, 0, 74, 1.5), (5, 1.5, 76, .5), (5, 2, 77, 2), (6, 0, 76, .5), (6, .5, 74, .5), (6, 1, 72, 1), (6, 2, 71, 1),
        (6, 3, 72, 1), (7, 0, 74, 4)]
HERO_CHORDS = ["C", "F", "Am", "C", "C", "Dm", "C", "G"]
VILLAIN = [(0, 0, 62, 1), (0, 1, 65, .5), (0, 1.5, 64, .5), (0, 2, 62, 1), (0, 3, 69, 1),
           (1, 0, 70, 1.5), (1, 1.5, 69, .5), (1, 2, 67, 1), (1, 3, 65, 1),
           (2, 0, 64, .5), (2, .5, 65, .5), (2, 1, 67, 1), (2, 2, 69, 1), (2, 3, 73, 1), (3, 0, 74, 4)]
VILLAIN_CHORDS = ["Dm", "Bb", "A", "Dm"]
Q = {"C": [0, 4, 7], "G": [7, 11, 14], "Am": [9, 12, 16], "F": [5, 9, 12], "Em": [4, 7, 11], "Dm": [2, 5, 9],
     "Bb": [10, 14, 17], "A": [9, 13, 16], "Eb": [3, 7, 10], "Gm": [7, 10, 14], "B": [11, 15, 18], "E": [4, 8, 11],
     "D": [2, 6, 9], "Ab": [8, 12, 15], "Cm": [0, 3, 7], "Fm": [5, 8, 12], "Bm": [11, 14, 18]}
ROOT = {"C": 36, "G": 31, "Am": 33, "F": 29, "Em": 28, "Dm": 38, "Bb": 34, "A": 33, "Eb": 39, "Gm": 31, "B": 35,
        "E": 28, "D": 38, "Ab": 32, "Cm": 36, "Fm": 29, "Bm": 35}


def tr(tune, k, bars=0):
    return [(b + bars, bt, m + k, d) for b, bt, m, d in tune]


def tones(c, lo):
    """The chord's tones in the octave from lo up."""
    out = []
    for i in Q[c]:
        m = (i % 12)
        while m < lo:
            m += 12
        out.append(m)
    return sorted(out)


def choir(ms, dur, vowel="ah", a=0.12):
    """A choir 'aah' (no choir in the library): detuned voices with vibrato through three vowel formants."""
    n = int((dur + 0.3) * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for m in ms:
        for d in (-0.008, -0.003, 0.002, 0.007):
            vib = 1 + 0.004 * np.sin(2 * np.pi * (5.0 + d * 100) * t + rng.uniform(0, 6))
            ph = np.cumsum(2 * np.pi * hz(m) * (1 + d) * vib / SR)
            x += 2 * ((ph / (2 * np.pi)) % 1) - 1
    F = {"ah": ((730, 1.0), (1090, 0.5), (2440, 0.18)), "oh": ((570, 1.0), (840, 0.45), (2410, 0.12))}[vowel]
    y = sum(dsp.bp(x, f * 0.88, f * 1.12) * g for f, g in F)
    y = y * dsp.adsr(n, a, 0.15, 0.85, 0.3)
    return y / (np.max(np.abs(y)) + 1e-9)


class Orch:
    """A Track with orchestra parts: every time is in beats, every length in beats."""

    def __init__(self, bpm, bars, tail=3.0):
        self.T = Track(bpm, bars, tail)
        self.b = self.T.beat

    def n(self, inst, m, at, beats, g=0.0, pan=0.0, vel=None, rel=0.18):
        self.T.put(orch.note(inst, m, beats * self.b, vel, rel), at, g, pan)

    def ch(self, inst, ms, at, beats, g=0.0, pan=0.0, vel=None, rel=0.18):
        for k, m in enumerate(ms):
            self.n(inst, m, at, beats, g - 1.5 * np.log2(len(ms)), pan + 0.12 * (k - len(ms) / 2), vel, rel)

    def hit(self, name, at, g=0.0, pan=0.0):
        self.T.put(orch.hit(name), at, g, pan)

    def choir(self, ms, at, beats, g=0.0, pan=0.0, vowel="ah", a=0.12):
        self.T.put(choir(ms, beats * self.b, vowel, a), at, g, pan)

    def tune(self, tune, inst, g=0.0, pan=0.0, k=0, legato=0.95, vel=None):
        for bar, beat, m, d in tune:
            self.n(inst, m + k, bar * 4 + beat, d * legato, g, pan, vel)

    def swell(self, at, g=-6.0):
        """A suspended cymbal swell that peaks on at (a rising stinger)."""
        x = orch.hit("swell")
        pk = int(np.argmax(np.abs(x)))
        self.T.put(x, at - pk / SR / self.b, g, 0.3)

    def run(self, at, beats, lo, hi, inst="violinsSpic", g=-8.0, scale=(0, 2, 4, 5, 7, 9, 11)):
        """A rising string run from lo to hi ending on at (a stinger into the next section)."""
        ms = [m for m in range(lo, hi + 1) if m % 12 in scale]
        step = beats / len(ms)
        for i, m in enumerate(ms):
            self.n(inst, m, at - beats + i * step, step * 1.2, g + 4 * i / len(ms), -0.3 + 0.6 * i / len(ms), vel=3)

    def render(self, room, mix, target):
        return self.T.render(room, mix, target)


def big_hit(O, at, c, g=0.0):
    """The orchestra hit: brass, strings, choir, timpani and a crash together on one chord."""
    O.ch("tromboneStac", tones(c, 48), at, 1, g - 4)
    O.ch("hornStac", tones(c, 55), at, 1, g - 5)
    O.ch("trumpetStac", tones(c, 67), at, 1, g - 6)
    O.ch("violinsSpic", tones(c, 72), at, 1, g - 7)
    O.n("tubaStac", ROOT[c] - 12 if ROOT[c] >= 40 else ROOT[c], at, 1, g - 4)
    O.choir(tones(c, 60), at, 1.2, g - 10)
    O.hit("timpLow", at, g - 2)
    O.hit("crash", at, g - 9, 0.4)


def strings_pad(O, at, c, beats, g=-12.0, top=True):
    O.ch("celli", tones(c, 43), at, beats, g, -0.3)
    O.ch("violas", tones(c, 55), at, beats, g - 2, 0.1)
    if top:
        O.ch("violins", tones(c, 67), at, beats, g - 3, 0.35)


def ostinato(O, at, c, g=-10.0, inst="violinsSpic", lo=64, pattern=(0, 1, 2, 1, 0, 2, 1, 2)):
    t = tones(c, lo)
    for k, i in enumerate(pattern):
        O.n(inst, t[i], at + k * 0.5, 0.45, g + (2 if k % 4 == 0 else 0), 0.25, vel=3)


def low_drive(O, at, c, g=-8.0, rhythm=(0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5)):
    r = ROOT[c] + (12 if ROOT[c] < 36 else 0)
    for k, s in enumerate(rhythm):
        O.n("celliSpic", r, at + s, 0.45, g + (2 if s % 1 == 0 else 0), -0.25, vel=3)
        O.n("bassSpic", r - 12, at + s, 0.45, g - 1, -0.1, vel=3)


def brass_stabs(O, at, c, beats, g=-8.0):
    for s in beats:
        O.ch("tromboneStac", tones(c, 50), at + s, 0.5, g, -0.2)
        O.ch("hornStac", tones(c, 57), at + s, 0.5, g - 2, 0.2)


def drum_kit(O, at, kick_at=(0, 2), snare_at=(1, 3), g=-8.0, hats=True):
    """A light pulse under the orchestra (the playful action-movie drums): bass drum, snare, closed hats."""
    for s in kick_at:
        O.T.put(kick(), at + s, g)
    for s in snare_at:
        O.hit("snareDrum", at + s, g - 2, 0.1)
        O.T.put(snare(), at + s, g - 8, 0.1)
    if hats:
        for k in range(8):
            O.T.put(hat(), at + k * 0.5, g - 12 if k % 2 else g - 9, -0.4)


def patrol_day():
    # the city by day: a sneaky-heroic march (pizzicato, staccato woodwinds, a glockenspiel wink), then the hero
    # motif on horns and trumpets
    O = Orch(112, 16)
    prog = HERO_CHORDS + HERO_CHORDS
    for bar, c in enumerate(prog):
        b0 = bar * 4
        r = ROOT[c] + (12 if ROOT[c] < 36 else 0)
        for s, d in ((0, 1), (1.5, 0.5), (2, 1), (3, 0.5), (3.5, 0.5)):
            O.n("bassPizz", r - 12 + (7 if s == 2 else 0), b0 + s, d, -5, -0.2)
            O.n("celliPizz", r + (7 if s == 2 else 0), b0 + s, d, -9, -0.25)
        t = tones(c, 67)
        for k, s in enumerate((0.5, 1.5, 2.5, 3.5)):
            O.ch("violinsPizz", t, b0 + s, 0.5, -10, 0.3)
        for k, s in enumerate((0, 0.75, 1, 2, 2.75, 3)):
            O.n("clarinetStac", tones(c, 60)[k % 3], b0 + s, 0.3, -13, 0.4)
            if bar < 8:
                O.n("bassoonStac", tones(c, 48)[(k + 1) % 3], b0 + s + 0.5, 0.3, -14, -0.4)
        O.hit("timpSoft", b0, -10, -0.1)
        drum_kit(O, b0, (0, 2.5), (1, 3), -16, hats=bar >= 8)
        if bar >= 8:
            strings_pad(O, b0, c, 4, -17, top=False)
    # the first half: the motif's head, sly, on clarinet and flute
    O.tune(HERO[:6], "clarinet", -9, -0.1, -12)
    O.tune(tr(HERO[:6], 0, 2), "flute", -10, 0.2, 0)
    for bar, beat, m in ((1, 3.5, 91), (3, 3.5, 96), (5, 3.5, 91), (7, 3.5, 98)):
        O.n("glock", m, bar * 4 + beat, 1, -12, 0.5)
    O.swell(32, -9)
    O.run(32, 1.5, 60, 84, g=-12)
    # the second half: the whole hero motif, horns and trumpets in octaves
    O.tune(tr(HERO, 0, 8), "trumpet", -7, 0.15)
    O.tune(tr(HERO, -12, 8), "horn", -8, -0.15)
    big_hit(O, 32, "C", -6)
    O.n("glock", 96, 60, 2, -11, 0.4)
    return O.render(1.4, 0.2, -15)


def patrol_night():
    # the city by night: harp and soft strings, the hero motif slow and lonely on a horn, flute above
    O = Orch(84, 16)
    prog = ["Am", "F", "C", "G"] * 2 + ["Dm", "Am", "F", "G", "Am", "F", "Em", "Am"]
    for bar, c in enumerate(prog):
        b0 = bar * 4
        t = tones(c, 57) + tones(c, 69)
        for k in range(8):  # the harp's arpeggio
            O.n("harp", t[[0, 1, 2, 3, 4, 3, 2, 1][k]], b0 + k * 0.5, 1.5, -9, -0.3 + 0.1 * k)
        strings_pad(O, b0, c, 4, -15, top=bar >= 8)
        O.n("bassPizz", ROOT[c] - (12 if ROOT[c] >= 40 else 0), b0, 2, -8)
        if bar % 2 == 0:
            O.hit("timpSoft", b0, -14)
    O.tune([(2, 0, 64, 1), (2, 1, 69, 1), (2, 2, 72, 1.5), (2, 3.5, 71, .5), (3, 0, 67, 4),
            (6, 0, 64, 1), (6, 1, 69, 1), (6, 2, 72, 1), (6, 3, 76, 1), (7, 0, 74, 4)], "horn", -9, -0.1)
    O.tune([(8, 0, 76, 2), (9, 0, 72, 2), (9, 2, 74, 2), (10, 0, 72, 3), (10, 3, 74, 1), (11, 0, 71, 4),
            (12, 0, 76, 2), (13, 0, 77, 1), (13, 1, 76, 1), (13, 2, 74, 2), (14, 0, 71, 2), (14, 2, 72, 2),
            (15, 0, 69, 4)], "flute", -9, 0.2, 12)
    O.choir([57, 64, 69], 32, 16, -22, 0, "oh", 1.0)
    return O.render(2.2, 0.3, -17)


def boss_theme():
    # the world boss: the villain motif in the low brass over driving strings, timpani and choir hits
    O = Orch(144, 16)
    prog = VILLAIN_CHORDS * 2 + ["Gm", "Dm", "Bb", "A", "Gm", "Bb", "A", "A"]
    for bar, c in enumerate(prog):
        b0 = bar * 4
        low_drive(O, b0, c, -7)
        ostinato(O, b0, c, -11, lo=62, pattern=(0, 1, 2, 1, 0, 1, 2, 2))
        brass_stabs(O, b0, c, (0, 1.5, 3), -9)
        O.hit("timpLow", b0, -4)
        O.hit("timpMid", b0 + 1.5, -8)
        O.hit("timpHigh", b0 + 3, -9)
        drum_kit(O, b0, (0, 1, 2, 3), (1, 3), -11)
        if bar % 4 == 0:
            O.hit("crash", b0, -9, 0.4)
            O.choir(tones(c, 57), b0, 2, -10)
    O.tune(tr(VILLAIN, -12), "trombone", -5, -0.15)
    O.tune(tr(VILLAIN, -24), "tuba", -8, 0)
    O.tune(tr(VILLAIN, -12, 4), "horn", -6, 0.1)
    O.tune(tr(VILLAIN, 0, 4), "trumpet", -10, 0.2)
    O.swell(32, -7)
    O.run(32, 2, 62, 86, g=-9, scale=(2, 4, 5, 7, 9, 10, 1))
    # the climb: horns and trumpets in octaves, choir behind
    climb = [(8, 0, 74, 2), (8, 2, 77, 2), (9, 0, 76, 1), (9, 1, 74, 1), (9, 2, 69, 2), (10, 0, 70, 2), (10, 2, 74, 2),
             (11, 0, 73, 4), (12, 0, 74, 2), (12, 2, 79, 2), (13, 0, 77, 2), (13, 2, 74, 2), (14, 0, 76, 4), (15, 0, 73, 4)]
    O.tune(climb, "trumpet", -6, 0.15)
    O.tune(climb, "horn", -6, -0.15, -12)
    for bar, c in ((8, "Gm"), (10, "Bb"), (12, "Gm"), (14, "A")):
        O.choir(tones(c, 57) + tones(c, 69), bar * 4, 8, -14, 0, "ah", 0.3)
    O.hit("gong", 32, -8, 0)
    for b in (60, 61, 62, 62.5, 63, 63.5):
        big_hit(O, b, "A", -8)
    return O.render(1.2, 0.18, -13)


def victory():
    # the win: a trumpet fanfare on the hero motif's head, the whole orchestra on the last chord
    O = Orch(120, 2, tail=0.1)
    O.T.len = 4.2
    for k, m in enumerate((67, 72, 76)):
        O.n("trumpetStac", m, k * 0.33, 0.3, -4)
        O.n("hornStac", m - 12, k * 0.33, 0.3, -7)
        O.hit("snareDrum", k * 0.33, -10)
    O.ch("trumpet", [72, 76, 79, 84], 1.0, 4.4, -4)
    O.ch("horn", [60, 64, 67], 1.0, 4.4, -5)
    O.ch("trombone", [48, 55, 60], 1.0, 4.4, -5)
    O.n("tuba", 36, 1.0, 4.4, -6)
    strings_pad(O, 1.0, "C", 4.4, -8)
    O.run(1.0, 0.9, 60, 84, g=-8)
    O.choir([60, 64, 67, 72], 1.0, 4.0, -8)
    O.hit("timpLow", 1.0, -1)
    O.hit("crash", 1.0, -5, 0.3)
    O.hit("bassDrum", 1.0, -4)
    O.n("glock", 96, 1.0, 2, -10, 0.4)
    y = O.render(1.6, 0.2, -13)
    n = len(y)
    y[-int(0.6 * SR):] *= np.linspace(1, 0, int(0.6 * SR))[:, None]
    return y[:n]


# -- the context loops (first-30, nate 2026-11-20: "Music should change according to context"): Shared.MusicPlan picks
# one by what is going on (a fight, a mission, the prologue's chase and Ceremony, the deep, an HQ or the creator)


def combat_theme():
    # a street fight: galloping strings, brass stabs, timpani, the hero motif in E minor on the horns
    O = Orch(132, 16)
    prog = ["Em", "Em", "C", "D"] * 2 + ["Am", "Em", "C", "D", "Am", "C", "B", "B"]
    for bar, c in enumerate(prog):
        b0 = bar * 4
        low_drive(O, b0, c, -8, (0, 0.25, 0.5, 1, 1.25, 1.5, 2, 2.25, 2.5, 3, 3.25, 3.5))
        ostinato(O, b0, c, -12, lo=64, pattern=(0, 2, 1, 2, 0, 2, 1, 2))
        brass_stabs(O, b0, c, (0, 0.75, 2.5), -10)
        O.hit("timpLow" if bar % 2 == 0 else "timpMid", b0, -6)
        drum_kit(O, b0, (0, 2), (1, 3), -9)
        if bar % 4 == 3:
            for k, t in enumerate(("timpHigh", "timpMid", "timpLow", "timpLow")):
                O.hit(t, b0 + 3 + k * 0.25, -9 + k)
        if bar % 8 == 0:
            O.hit("crash", b0, -10, 0.4)
            O.choir(tones(c, 59), b0, 1.5, -12)
    hook = [(0, 0, 64, 1.5), (0, 1.5, 67, .5), (0, 2, 71, 2), (1, 0, 69, 1), (1, 1, 67, 1), (1, 2, 64, 2),
            (2, 0, 60, 1.5), (2, 1.5, 64, .5), (2, 2, 67, 2), (3, 0, 66, 2), (3, 2, 62, 2)]
    O.tune(tr(hook, 0, 4), "horn", -7, -0.1)
    O.swell(32, -8)
    O.run(32, 1.5, 64, 88, g=-10, scale=(4, 6, 7, 9, 11, 0, 2))
    climb = [(8, 0, 76, 1.5), (8, 1.5, 79, 0.5), (8, 2, 83, 2), (9, 0, 81, 2), (9, 2, 79, 2), (10, 0, 76, 1),
             (10, 1, 79, 1), (10, 2, 84, 2), (11, 0, 83, 4), (12, 0, 81, 2), (12, 2, 79, 2), (13, 0, 76, 2),
             (13, 2, 79, 2), (14, 0, 78, 4), (15, 0, 75, 4)]
    O.tune(climb, "trumpet", -7, 0.15, -12)
    O.tune(climb, "horn", -8, -0.15, -24)
    O.tune(climb, "violins", -10, 0.3)
    big_hit(O, 32, "Am", -7)
    for b in (62, 62.5, 63, 63.5):
        O.ch("trumpetStac", tones("B", 66), b, 0.4, -9)
    return O.render(1.1, 0.16, -13)


def mission_theme():
    # a mission: a ticking pizzicato clock, low strings, the villain motif sneaking on clarinet then horns
    O = Orch(96, 16)
    prog = ["Dm", "Dm", "Bb", "Bb", "Gm", "Gm", "A", "A"] * 2
    for bar, c in enumerate(prog):
        b0 = bar * 4
        strings_pad(O, b0, c, 4, -15, top=bar >= 8)
        t = tones(c, 62)
        for k in range(8):  # the clock
            O.n("violinsPizz", t[k % 3] if k % 2 else t[0] + 12, b0 + k * 0.5, 0.5, -11 if k % 2 == 0 else -14, 0.3)
        for k in range(4):
            O.n("bassPizz", ROOT[c] - (12 if ROOT[c] >= 40 else 0), b0 + k, 1, -7 if k % 2 == 0 else -11)
        O.hit("timpSoft", b0, -10)
        if bar >= 8:
            O.hit("timpMid", b0 + 2.5, -12)
            drum_kit(O, b0, (0, 1.5), (3,), -15, hats=False)
    O.tune(tr(VILLAIN, -12, 0), "clarinet", -8, 0.1)
    O.tune(tr(VILLAIN, -12, 4), "bassoonStac", -11, -0.1, legato=0.6)
    O.swell(32, -10)
    O.tune(tr(VILLAIN, 0, 8), "horn", -7, -0.1, -12)
    O.tune(tr(VILLAIN, 0, 12), "trumpet", -9, 0.15)
    O.tune(tr(VILLAIN, -12, 12), "horn", -9, -0.15)
    big_hit(O, 32, "Dm", -9)
    return O.render(1.8, 0.24, -16)


def chase_theme():
    # the chase: racing spiccato and snare, the hero motif in A minor on trumpets, stingers into every phrase
    O = Orch(156, 16)
    prog = ["Am", "F", "G", "Em"] * 2 + ["F", "G", "Am", "Am", "F", "G", "A", "A"]
    for bar, c in enumerate(prog):
        b0 = bar * 4
        low_drive(O, b0, c, -8)
        t = tones(c, 69)
        for k in range(16):
            O.n("violinsSpic", t[[0, 1, 2, 1][k % 4]], b0 + k * 0.25, 0.22, -13 if k % 4 else -10, 0.3, vel=3)
        brass_stabs(O, b0, c, (0, 2.5), -10)
        drum_kit(O, b0, (0, 1, 2, 3), (1, 3), -8)
        for k in range(4):
            O.hit("snareDrum", b0 + k + 0.5, -14, 0.1)
        if bar % 4 == 0:
            O.hit("crash", b0, -10, 0.4)
            O.hit("timpLow", b0, -6)
        if bar % 4 == 3:
            O.run(b0 + 4, 1, 69, 93, g=-14, scale=(9, 11, 0, 2, 4, 5, 7))
    O.tune(tr(HERO[:11], -3, 0), "horn", -8, -0.1, -12)
    tune = [(8, 0, 76, 2), (8, 2, 77, 2), (9, 0, 79, 3), (9, 3, 77, 1), (10, 0, 76, 2), (10, 2, 72, 2),
            (11, 0, 76, 4), (12, 0, 77, 2), (12, 2, 79, 2), (13, 0, 81, 3), (13, 3, 79, 1), (14, 0, 81, 2),
            (14, 2, 83, 2), (15, 0, 81, 4)]
    O.tune(tune, "trumpet", -6, 0.15, -12)
    O.tune(tune, "trombone", -8, -0.15, -24)
    O.choir([57, 64, 69], 48, 8, -14)
    O.swell(32, -8)
    big_hit(O, 32, "F", -7)
    return O.render(1.0, 0.14, -13)


def ceremony_theme():
    # the Ceremony: the city's proud show, the hero motif in full on brass with timpani and choir
    O = Orch(100, 8)
    for bar, c in enumerate(HERO_CHORDS):
        b0 = bar * 4
        strings_pad(O, b0, c, 4, -12)
        O.ch("trombone", tones(c, 48), b0, 3.8, -12, -0.2)
        O.n("tuba", ROOT[c] - (12 if ROOT[c] >= 36 else 0), b0, 3.8, -10)
        O.hit("timpLow", b0, -6)
        O.hit("timpMid", b0 + 2.5, -11)
        O.hit("snareDrum", b0 + 3.5, -14, 0.1)
        O.hit("snareDrum", b0 + 3.75, -12, 0.1)
        O.choir(tones(c, 60), b0, 4, -17, 0, "ah", 0.4)
        if bar % 4 == 0:
            O.hit("crash", b0, -10, 0.4)
    O.tune(HERO, "trumpet", -5, 0.1)
    O.tune(tr(HERO, -12), "horn", -6, -0.1)
    O.tune(tr(HERO, 12), "piccoloStac", -16, 0.3, legato=0.5)
    O.n("glock", 96, 12, 2, -12, 0.4)
    O.run(16, 1.5, 60, 84, g=-11)
    O.swell(32, -10)
    return O.render(2.0, 0.26, -15)


def deep_theme():
    # the deep: slow strings and an 'oh' choir, harp drops, a flute far above
    O = Orch(70, 8)
    prog = ["Dm", "Bb", "F", "A"] * 2
    for bar, c in enumerate(prog):
        b0 = bar * 4
        strings_pad(O, b0, c, 4, -11)
        O.n("celli", ROOT[c] + (0 if ROOT[c] >= 36 else 12) - 12, b0, 4, -10, -0.2)
        O.choir(tones(c, 57), b0, 4, -15, 0.1, "oh", 1.2)
        for k, m in enumerate(tones(c, 74)):
            O.n("harp", m, b0 + k * 1.33, 3, -12, -0.4 + 0.4 * k)
        if bar % 4 == 0:
            O.hit("timpSoft", b0, -14)
    O.tune([(1, 0, 81, 2), (1, 2, 77, 2), (2, 0, 76, 4), (3, 0, 73, 4), (5, 0, 81, 2), (5, 2, 82, 2), (6, 0, 81, 4),
            (7, 0, 76, 4)], "flute", -13, 0.3)
    return O.render(3.4, 0.45, -18)


def hq_theme():
    # the HQ and the creator: a cheeky pizzicato and bassoon tune, clarinet answers, glockenspiel winks
    O = Orch(90, 8)
    prog = ["F", "Em", "Dm", "C"] * 2
    for bar, c in enumerate(prog):
        b0 = bar * 4
        for s in (0, 1, 2, 3):
            O.n("bassPizz", ROOT[c] - (12 if ROOT[c] >= 40 else 0) + (7 if s % 2 else 0), b0 + s, 1, -7)
        for s in (0.5, 1.5, 2.5, 3.5):
            O.ch("violinsPizz", tones(c, 62), b0 + s, 0.5, -11, 0.3)
        O.ch("violas", tones(c, 55), b0, 4, -19, 0.1)
        O.hit("timpSoft", b0, -14)
        drum_kit(O, b0, (0, 2.5), (1, 3), -19, hats=True)
    tune = [(0, 0, 65, .5), (0, .5, 69, .5), (0, 1, 72, 1), (0, 2.5, 69, .5), (0, 3, 70, 1), (1, 0, 67, 1.5),
            (1, 2, 71, 1), (1, 3, 72, 1), (2, 0, 74, .5), (2, .5, 72, .5), (2, 1, 69, 1), (2, 2, 65, 1.5), (3, 0, 67, 3)]
    O.tune(tr(tune, -12), "bassoonStac", -8, -0.15, legato=0.6)
    O.tune(tr(tune, 0, 4), "clarinetStac", -9, 0.15, legato=0.6)
    for bar, beat, m in ((3, 3, 91), (7, 3, 96)):
        O.n("glock", m, bar * 4 + beat, 1, -12, 0.4)
    return O.render(1.6, 0.22, -17)


# -- the boss warning (nate's playtest 2026-11-21: "I absolutely hate that alarm noise"): the siren is gone; a world boss
# is called by a deep brass swell over a low drum hit instead (Config.Audio.sounds.bossWarning plays this region);
# 2026-11-21 orchestral: low brass and a timpani roll into a gong and bass drum
def boss_horn():
    O = Orch(120, 2, tail=0.1)
    O.T.len = 3.8
    O.T.put(orch.hit("timpRoll")[: int(0.9 * SR)] * np.linspace(0.3, 1, int(0.9 * SR)), 0.0, -6)
    O.ch("trombone", [43, 50], 0.2, 5.0, -4, 0, rel=0.6)
    O.n("tuba", 31, 0.2, 5.0, -4, 0, rel=0.6)
    O.ch("horn", [55, 62], 0.2, 5.0, -8, 0, rel=0.6)
    O.hit("gong", 2.0, -6)
    O.hit("bassDrum", 2.0, -3)
    O.hit("timpLow", 2.0, -4)
    O.choir([43, 50, 55], 2.0, 3.0, -14, 0, "oh")
    y = O.render(1.8, 0.3, -13)
    n = len(y)
    y[:int(0.08 * SR)] *= np.linspace(0, 1, int(0.08 * SR))[:, None]
    y[-int(1.0 * SR):] *= np.linspace(1, 0, int(1.0 * SR))[:, None]
    return y[:n]


# -- the orchestral stingers (2026-11-22, Lane B; nate: "need better sounds badly" and "MORE ORCHESTRA"): the reward
# and story moments that were piano phrases (build.py's Ui atlas) are played by the same orchestra as the music, in the
# hero key (C) or the villain key (D minor). (A chain's end, questDone, keeps its jingle under the victory sting.) Each is a one-shot (no loop wrap); Config.Audio.orchestral points those
# rows at these regions ("orch_<row>"), and the Ui atlas clips stay for the rows not listed.
def sting(beats, build, target=-13.0, room=1.4, mix=0.24, bpm=132):
    O = Orch(bpm, 1, tail=0.1)
    O.T.len = beats * O.b + 1.6  # room for the ring-out; the wrap at the end is near silence
    n = int((O.T.len + 0.1) * SR)
    O.T.L, O.T.R = np.zeros(n), np.zeros(n)
    build(O)
    y = O.render(room, mix, target)
    f = int(0.5 * SR)
    y[-f:] *= np.linspace(1, 0, f)[:, None] ** 2
    return y


def _level_up(O):  # a rising trumpet arpeggio to a full C chord, timpani and crash, glock sparkle
    for i, m in enumerate((60, 64, 67, 72)):
        O.n("trumpetStac", m, i * 0.25, 0.3, -6, 0.1 * i - 0.15)
    O.ch("trumpet", [72, 76, 79], 1.0, 2.2, -5, 0.1, rel=0.5)
    O.ch("horn", [55, 60, 64], 1.0, 2.2, -7, -0.2, rel=0.5)
    O.n("trombone", 48, 1.0, 2.2, -6, 0, rel=0.5)
    O.ch("violins", [76, 79, 84], 1.0, 2.2, -10, 0.3, rel=0.5)
    O.hit("timpMid", 1.0, -4)
    O.hit("crash", 1.0, -10, 0.4)
    for i, m in enumerate((84, 88, 91, 96)):
        O.n("glock", m, 1.0 + i * 0.18, 1, -12, 0.4)


def _boss_defeated(O):  # a timpani roll into the whole orchestra on C, gong and crash, then a second, higher chord
    roll = orch.hit("timpRoll")[: int(0.8 * SR)] * np.linspace(0.3, 1, int(0.8 * SR))
    O.T.put(roll, 0.0, -6)
    O.choir([48, 55, 60, 64], 1.4, 3.0, -12, 0, "ah")
    for at, top in ((1.4, 72), (2.6, 79)):
        O.ch("trumpet", [top, top + 4, top + 7], at, 2.4 if at > 2 else 1.2, -6, 0.1, rel=0.7)
        O.ch("horn", [55, 60, 64], at, 2.4 if at > 2 else 1.2, -8, -0.2, rel=0.7)
        O.ch("trombone", [43, 48, 55], at, 2.4 if at > 2 else 1.2, -7, 0, rel=0.7)
        O.n("tuba", 36, at, 2.4 if at > 2 else 1.2, -7, 0, rel=0.7)
        O.ch("violins", [top + 4, top + 12], at, 2.4 if at > 2 else 1.2, -10, 0.3, rel=0.7)
    O.hit("gong", 1.4, -8)
    O.hit("bassDrum", 1.4, -3)
    O.hit("crash", 2.6, -8, 0.4)
    O.hit("timpLow", 2.6, -4)


def _incident_clear(O):  # horns and strings rise three notes to a bright chord
    for i, m in enumerate((60, 64, 67)):
        O.n("hornStac", m, i * 0.33, 0.4, -7, -0.1)
        O.n("violinsSpic", m + 12, i * 0.33, 0.4, -10, 0.25)
    O.ch("horn", [60, 64, 67], 1.0, 1.8, -8, -0.1, rel=0.5)
    O.ch("violins", [72, 76, 79, 84], 1.0, 1.8, -10, 0.25, rel=0.5)
    O.hit("timpHigh", 1.0, -8)
    O.n("glock", 84, 1.0, 1, -12, 0.4)


def _rescue(O):  # a harp glissando up into a warm string chord and a flute note
    for i, m in enumerate((60, 62, 64, 67, 69, 72, 74, 76, 79, 84)):
        O.n("harp", m, i * 0.07, 1.2, -8, -0.3 + 0.06 * i)
    O.ch("violins", [72, 76, 79], 0.75, 1.8, -11, 0.2, rel=0.6)
    O.ch("violas", [60, 64], 0.75, 1.8, -12, -0.1, rel=0.6)
    O.n("flute", 84, 0.75, 1.6, -10, 0.3, rel=0.5)


def _reward_small(O):  # glock and flute arpeggio over a pizzicato (mentor rewards, badges, board titles)
    for i, m in enumerate((72, 76, 79, 84)):
        O.n("glock", m + 12, i * 0.2, 1, -10, 0.3)
        O.n("fluteStac", m, i * 0.2, 0.3, -10, -0.2)
    O.ch("violinsPizz", [60, 64, 67], 0.0, 1, -10, 0)
    O.ch("horn", [60, 64, 67], 0.8, 1.6, -11, -0.1, rel=0.5)


def _contest_win(O):  # two trumpet calls and a crash
    O.ch("trumpetStac", [67, 72], 0.0, 0.3, -7, 0.1)
    O.ch("trumpetStac", [67, 72], 0.5, 0.3, -7, 0.1)
    O.ch("trumpet", [72, 76, 79], 1.0, 1.8, -6, 0.1, rel=0.5)
    O.ch("trombone", [48, 55], 1.0, 1.8, -8, 0, rel=0.5)
    O.hit("crash", 1.0, -10, 0.4)
    O.hit("timpMid", 1.0, -6)


def _pass_tier(O):  # a quick pizzicato climb and a glock ping (a Hero Pass tier)
    for i, m in enumerate((60, 64, 67, 72, 76)):
        O.n("violinsPizz", m, i * 0.15, 0.5, -9, -0.2 + 0.1 * i)
    O.n("glock", 96, 0.75, 1, -11, 0.3)
    O.ch("horn", [64, 67, 72], 0.75, 1.2, -12, 0, rel=0.4)


def _quest_villain(O):  # the villain's name: low brass on D minor, a timpani hit and tremolo strings
    O.T.put(orch.hit("timpLow"), 0.0, -3)
    O.hit("bassDrum", 0.0, -5)
    O.ch("trombone", [38, 45, 50], 0.0, 2.6, -5, 0, rel=0.8)
    O.n("tuba", 26, 0.0, 2.6, -6, 0, rel=0.8)
    O.ch("violinsTrem", [62, 65, 69], 0.1, 2.4, -12, 0.3, rel=0.8)
    O.ch("celli", [38, 45], 0.0, 2.6, -10, -0.3, rel=0.8)
    O.choir([50, 57, 62], 0.2, 2.2, -14, 0, "oh")


def _quest_encore(O):  # the villain comes back: two low brass stabs
    for at in (0.0, 0.6):
        O.ch("tromboneStac", [38, 45, 50], at, 0.5, -5, 0)
        O.n("tubaStac", 26, at, 0.5, -6, 0)
        O.hit("timpLow", at, -5)
    O.ch("horn", [50, 53, 57], 1.2, 1.6, -9, 0, rel=0.6)
    O.hit("crashSoft", 1.2, -14, 0.4)


def _boss_intro(O):  # a boss arrives (its name card, EL 882 "boss fights aren't cinematic"): a timpani roll swells into
    # two low brass hits with the bass drum and gong, then the whole orchestra and choir hold a dark C minor chord
    roll = orch.hit("timpRoll")[: int(0.9 * SR)] * np.linspace(0.15, 1, int(0.9 * SR))
    O.T.put(roll, 0.0, -7)
    for at in (0.9, 1.35):
        O.ch("tromboneStac", [36, 43, 48], at, 0.4, -4, 0)
        O.n("tubaStac", 24, at, 0.4, -5, 0)
        O.hit("bassDrum", at, -3)
        O.hit("timpLow", at, -4)
    O.hit("gong", 1.8, -6)
    O.hit("crash", 1.8, -10, 0.4)
    O.ch("trombone", [36, 43, 48, 51], 1.8, 2.6, -5, 0, rel=0.9)
    O.ch("horn", [55, 60, 63], 1.8, 2.6, -7, -0.2, rel=0.9)
    O.n("tuba", 24, 1.8, 2.6, -6, 0, rel=0.9)
    O.ch("violinsTrem", [63, 67, 72], 1.8, 2.4, -11, 0.3, rel=0.9)
    O.ch("celli", [36, 43], 1.8, 2.6, -9, -0.3, rel=0.9)
    O.choir([48, 55, 60, 63], 1.8, 2.4, -11, 0, "ah")


def _boss_stagger(O):  # a boss staggers or its armour breaks: a brass sforzando and a big drum, short and sharp
    O.ch("trumpetStac", [67, 72, 75], 0.0, 0.35, -5, 0.1)
    O.ch("tromboneStac", [43, 48, 55], 0.0, 0.35, -4, 0)
    O.hit("timpMid", 0.0, -3)
    O.hit("bassDrum", 0.0, -2)
    O.hit("crash", 0.0, -9, 0.4)
    O.ch("violinsSpic", [79, 84], 0.0, 0.3, -10, 0.3)


STINGS = [("levelUp", 3.4, _level_up), ("bossDefeated", 5.2, _boss_defeated),
          ("incidentClear", 2.8, _incident_clear), ("rescue", 2.6, _rescue), ("mentorReward", 2.4, _reward_small),
          ("badgeEarned", 2.4, _reward_small), ("boardReward", 2.4, _reward_small), ("contestWin", 2.8, _contest_win),
          ("passTier", 2.0, _pass_tier), ("questVillain", 2.8, _quest_villain), ("questEncore", 2.8, _quest_encore),
          ("bossIntro", 4.8, _boss_intro), ("bossStagger", 1.4, _boss_stagger)]


def main():
    if len(sys.argv) < 2:
        print("usage: python3 -I art/audio/music.py <download root>")
        return 1
    dsp.ROOT = sys.argv[1]
    tracks = [("patrolDay", patrol_day(), True), ("patrolNight", patrol_night(), True), ("boss", boss_theme(), True),
              ("victory", victory(), False), ("combat", combat_theme(), True), ("mission", mission_theme(), True),
              ("chase", chase_theme(), True), ("ceremony", ceremony_theme(), True), ("deep", deep_theme(), True),
              ("hq", hq_theme(), True), ("bossHorn", boss_horn(), False)]
    tracks += [("orch_" + name, sting(beats, fn), False) for name, beats, fn in STINGS]
    if dsp.MISSING:
        print("music.py: missing", sorted(dsp.MISSING))
        return 1
    parts, meta, t = [np.zeros((int(0.05 * SR), 2))], {}, 0.05
    for name, y, loop in tracks:
        meta[name] = [round(t, 4), round(len(y) / SR, 4), loop]
        parts += [y, np.zeros((int(0.25 * SR), 2))]
        t += len(y) / SR + 0.25
    y = np.concatenate(parts)
    import subprocess
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis",
                    "-q:a", "5", os.path.join(OUT, "Music.ogg")], input=np.clip(y, -1, 1).astype(np.float32).tobytes(), check=True)
    json.dump(meta, open(os.path.join(OUT, "music.json"), "w"), indent=1)
    for k, v in meta.items():
        print("music.py: %s %.1f s%s" % (k, v[1], " loop" if v[2] else ""))
    return 0


sys.exit(main())
