# orch.py: a small orchestra sampler for music.py (2026-11-21, nate: "I THINK THE MUSIC COULD BE MORE ORCHESTRA").
# The samples are the VS Chamber Orchestra: Community Edition (Versilian Studios, CC0 1.0, github.com/sgossner/VSCO-2-CE;
# notes/Tools.md), under <download root>/VSCO (a sparse checkout of the instruments below). Every note is the nearest
# recorded sample, pitched by varispeed and cut to length with a release fade; long notes loop the sample's steady
# middle with crossfades. The pitch of every sample is measured once (the library's octave names are not all the
# same convention) and kept in art/audio/orch_index.json, so reruns skip the analysis.
import json
import os
import re

import numpy as np

import dsp
from dsp import SR

HERE = os.path.dirname(os.path.abspath(__file__))
INDEX = os.path.join(HERE, "orch_index.json")
VS = "VSCO/"

# instrument -> folder (under VSCO/) and whether a note holds (sus) or is short (its own decay)
INSTR = {
    "trumpet": ("Brass/Trumpet/sus", True), "trumpetStac": ("Brass/Trumpet/stac", False),
    "horn": ("Brass/F Horn/sus", True), "hornStac": ("Brass/F Horn/stac", False),
    "trombone": ("Brass/Tenor Trombone/sus", True), "tromboneStac": ("Brass/Tenor Trombone/stac", False),
    "tuba": ("Brass/Tuba/sus", True), "tubaStac": ("Brass/Tuba/stac", False),
    "violins": ("Strings/Violin Section/susVib", True), "violinsSpic": ("Strings/Violin Section/Spic", False),
    "violinsPizz": ("Strings/Violin Section/Pizz", False), "violinsTrem": ("Strings/Violin Section/Trem", True),
    "violas": ("Strings/Viola Section/susvib", True), "violasSpic": ("Strings/Viola Section/spic", False),
    "celli": ("Strings/Cello Section/susvib", True), "celliSpic": ("Strings/Cello Section/spic", False),
    "celliPizz": ("Strings/Cello Section/pizzT", False),
    "bassSpic": ("Strings/Solo Contrabass/Spic", False), "bassPizz": ("Strings/Solo Contrabass/Pizz", False),
    "harp": ("Strings/Harp", False),
    "flute": ("Woodwinds/Flute/susvib", True), "fluteStac": ("Woodwinds/Flute/stac", False),
    "piccolo": ("Woodwinds/Piccolo/Sus", True), "piccoloStac": ("Woodwinds/Piccolo/Stac", False),
    "clarinet": ("Woodwinds/Clarinet/susLong", True), "clarinetStac": ("Woodwinds/Clarinet/stac", False),
    "bassoonStac": ("Woodwinds/Bassoon/stac", False),
    "glock": ("Percussion/Glock", False),
}
# unpitched percussion: name -> file patterns (the loudest layers first)
PERC = {
    "timpLow": "Percussion/Timpani/Timpani1_Hit_v3_rr*_Sum.wav", "timpMid": "Percussion/Timpani/Timpani3_Hit_v3_rr*_Sum.wav",
    "timpHigh": "Percussion/Timpani/Timpani5_Hit_v3_rr*_Sum.wav", "timpSoft": "Percussion/Timpani/Timpani2_Hit_v1_rr*_Sum.wav",
    "timpRoll": "Percussion/Timpani/Rolls/Timpani1_Roll_v5_rr1_Sum.wav",
    "bassDrum": "Percussion/BDrumNewhit_v6_rr*_Sum.wav", "crash": "Percussion/cymbal-crash1_ff_rr*.wav",
    "crashSoft": "Percussion/cymbal-crash1_mp_rr*.wav", "swell": "Percussion/susCymb1-cresc-Median_v1.wav",
    "gong": "Percussion/gongHit_f.wav", "snareDrum": "Percussion/timpsnaretenor_ff.wav",
}
NOTE = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11,
        "Db": 1, "Eb": 3, "Gb": 6, "Ab": 8, "Bb": 10}


def _f0(x):
    """The fundamental of a steady stretch of x (autocorrelation, 40 Hz to 2 kHz), Hz."""
    a = int(min(len(x) * 0.25, 0.15 * SR))
    seg = x[a:a + int(0.25 * SR)]
    if len(seg) < 2048:
        seg = x[:4096]
    seg = seg - np.mean(seg)
    n = len(seg)
    f = np.fft.rfft(seg, 2 * n)
    ac = np.fft.irfft(f * np.conj(f))[:n]
    lo, hi = int(SR / 2000), int(SR / 40)
    ac = ac / (ac[0] + 1e-12)
    k = lo + int(np.argmax(ac[lo:hi]))
    # prefer the shortest lag whose peak is nearly as tall (avoid an octave below)
    for d in (2, 3):
        k2 = int(round(k / d))
        if k2 > lo and ac[k2 - 2:k2 + 3].max() > 0.85 * ac[k]:
            k = k2 - 2 + int(np.argmax(ac[k2 - 2:k2 + 3]))
    return SR / k


def _name_pc(fname):
    m = re.search(r"(?<![A-Za-z])([A-G](?:#|b)?)(-?\d)(?!\d)", fname)
    return (NOTE[m.group(1)], int(m.group(2))) if m else (None, None)


def build_index():
    out = {}
    for name, (folder, _) in INSTR.items():
        d = os.path.join(dsp.ROOT, VS, folder)
        rows = []
        for f in sorted(os.listdir(d)):
            if not f.lower().endswith(".wav"):
                continue
            pc, octv = _name_pc(f)
            rel = VS + folder + "/" + f
            x = dsp.load(rel)
            f0 = _f0(x)
            det = 69 + 12 * np.log2(f0 / 440.0)
            v = re.search(r"_v(\d)", f)
            named = None if pc is None else pc + 12 * (octv + 1)
            rows.append([named, int(v.group(1)) if v else 1, rel, det])
        # one octave convention per folder: the median gap between the measured pitch and the name, in octaves
        gaps = sorted(max(-1, min(1, round((r[3] - r[0]) / 12))) for r in rows if r[0] is not None)  # plucks can read high
        shift = 12 * gaps[len(gaps) // 2] if gaps else 0
        rows = [[(r[0] + shift) if r[0] is not None else int(round(r[3])), r[1], r[2]] for r in rows]
        out[name] = rows
        print("orch: %s %d samples, midi %d-%d" % (name, len(rows), min(r[0] for r in rows), max(r[0] for r in rows)))
    with open(INDEX, "w") as fh:
        json.dump(out, fh, indent=0)
    return out


_idx = None
_trim = {}


def index():
    global _idx
    if _idx is None:
        _idx = json.load(open(INDEX)) if os.path.exists(INDEX) else build_index()
    return _idx


def _clean(rel):
    """A sample with its leading silence cut (to 5 ms before it reaches -40 dB of its peak)."""
    if rel in _trim:
        return _trim[rel]
    x = dsp.load(rel)
    pk = np.max(np.abs(x)) + 1e-9
    on = np.argmax(np.abs(x) > pk * 0.01)
    x = x[max(0, on - int(0.005 * SR)):] / pk
    _trim[rel] = x
    return x


_notes = {}


def note(inst, midi, dur, vel=None, rel=0.18):
    """One note: the nearest sample (and the nearest velocity layer to vel, 1 soft upward), pitched to midi and
    cut to dur seconds (a held instrument loops its steady middle past the sample's end)."""
    key = (inst, midi, round(dur, 3), vel, rel)
    if key in _notes:
        return _notes[key]
    rows = index()[inst]
    best = min(rows, key=lambda r: (abs(r[0] - midi), abs(r[1] - (vel or 9))))
    x = _clean(best[2])
    r = 2 ** ((midi - best[0]) / 12.0)
    n = int((dur + rel) * SR)
    need = int(n * r) + 256
    if len(x) > need:
        x = x[:need]
    x = dsp.rate(x, r)
    hold = INSTR[inst][1]
    if hold and len(x) < n:
        # loop the steady middle (40% to 85%) with 80 ms crossfades
        a, b = int(len(x) * 0.4), int(len(x) * 0.85)
        mid = x[a:b]
        xf = min(int(0.08 * SR), len(mid) // 3)
        y = x[:b].copy()
        ramp = np.linspace(0, 1, xf)
        while len(y) < n:
            y[-xf:] = y[-xf:] * (1 - ramp) + mid[:xf] * ramp
            y = np.concatenate([y, mid[xf:]])
        x = y
    x = x[:n].copy()
    k = min(int(rel * SR), len(x)) if hold else min(int(0.03 * SR), len(x))
    if k > 0:
        x[-k:] *= np.linspace(1, 0, k) ** 2
    _notes[key] = x
    return x


def chord(inst, ms, dur, vel=None, rel=0.18):
    y = None
    for m in ms:
        x = note(inst, m, dur, vel, rel)
        if y is None:
            y = x
        else:
            k = max(len(y), len(x))
            y = np.pad(y, (0, k - len(y))) + np.pad(x, (0, k - len(x)))
    return y / max(1.0, np.sqrt(len(ms)))


_rr = {}


def hit(name):
    """An unpitched percussion hit (round robins alternate)."""
    import glob
    files = sorted(glob.glob(os.path.join(dsp.ROOT, VS + PERC[name])))
    if not files:
        dsp.MISSING.add(VS + PERC[name])
        return np.zeros(441)
    k = _rr.get(name, 0)
    _rr[name] = k + 1
    rel = os.path.relpath(files[k % len(files)], dsp.ROOT)
    x = _clean(rel)
    keep = int(HOLD.get(name, 3.0) * SR)
    if len(x) > keep:
        x = x[:keep].copy()
        f = min(int(0.6 * SR), keep // 2)
        x[-f:] *= np.linspace(1, 0, f) ** 2
    return x


# how long each hit rings before it fades (s): the samples' own tails run to 30 s and would muddy the loops
HOLD = {"timpLow": 2.4, "timpMid": 2.0, "timpHigh": 1.8, "timpSoft": 2.0, "timpRoll": 6.0, "bassDrum": 2.0,
        "crash": 3.2, "crashSoft": 2.6, "swell": 12.83, "gong": 6.0, "snareDrum": 1.0}
