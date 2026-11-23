# build.py: Capeline's sound set (nate's playtest 2026-11-19: "need better sounds badly").
# Mixes every game sound from CC0 sources (licences in notes/Tools.md "Sounds") plus synth layers of our own
# (dsp.py: low thumps, rumbles, air, bells, horns, sirens), loudness-matched, into a few atlas files (one Roblox
# audio asset each, every sound a PlaybackRegion inside it) so the whole set is a handful of uploads:
#   Hits  - punches, impacts, blocks, robots breaking, every power path's cast, super, hit and charge
#   World - movement (leap, land, pound, boost, sonic boom, swing, dash), destruction, the living city
#   Ui    - buttons, rewards, stamps, stings, the boss siren
#   Weapons - (2026-11-22) every weapon look's own swing or shot and hit (Hits stays under Roblox's 7 minutes)
#   Feel  - (2026-11-23) the hit feel pass: the combo stamp, wall splats, bounces, knockdowns, strike tells
#   Voice - (2026-11-23) the creator's 4 voice packs, 6 lines each (Kenney Voiceover Pack, CC0, re-voiced)
#   Loops - held sounds (flight wind, super-speed rush, the Downed heartbeat) and the city beds
#   Ambient - (alive-world, 2026-11-20) the Ceremony crowd's applause loop and gasp, the scanner drone's hum, Patch's
#           radio key-up, harbour gull cries, the Docks crane's winch, the park's birdsong bed and the rain bed
#   python3 -I art/audio/build.py <download root> --only Ambient   builds just that atlas (the others' files, regions
#           and uploads stay as they are: every upload counts against Roblox's monthly audio limit)
# Writes art/export/audio/<Atlas>.ogg, art/export/audio/clips.json ({atlas: {clip: [start, length, loop]}}) and
# src/config/AudioClips.luau (the regions; asset ids from art/audio/ids.json once uploaded).
#   python3 -I art/audio/build.py <download root>     (the root holds one folder per downloaded pack)
#   python3 -I art/audio/build.py --ids               (after art/audio/upload.py: the ids into AudioClips.luau)
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)  # our own dsp.py only (the downloads are never on the path)
import dsp  # noqa: E402
from dsp import SR, bell, chord, cut, db, fade, finish, hp, horn, lp, place, rate, reverb, rumble, sat, thump, whoosh  # noqa: E402

REPO = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(REPO, "art", "export", "audio")

KI = "impact/src/addons/kenney impact sounds/"
KS = "kenney-sci-fi-sounds-for-godot/src/addons/kenney sci-fi sounds/"
KR = "kenney-rpg-audio-for-godot/src/addons/kenney rpg audio/"
KD = "kenney-digital-audio-for-godot/src/addons/kenney digital audio/"
KF = "kenney-interface-sounds/src/addons/kenney_interface_sounds/"
KU = "kenney-ui-audio/src/addons/kenney_ui_audio/"
KJ = "kenney-music-jingles-for-godot/src/addons/kenney music jingles/"
FS = "Free-SFX/src/"
RD = FS + "rubberduck/"
OW = FS + "Owlish/Sound Effects Pack/"
PIANO = "Meta-open-sound/src/systems/instruments/meta-piano/ogg/"

ATLASES = {}  # atlas -> [(clip name, array, loop)]
SOURCES = set()


def src(rel, g=0.0, r=1.0, s=0.0, d=None, hpf=None, lpf=None, fo=0.03, rev=False, peak=None):
    """A source layer: cut, varispeed, filtered, gained. `peak` moves its loudest moment to that many seconds in
    (a long whoosh whose rush comes late would lag its action)."""
    SOURCES.add(rel.split("/")[0])
    x = dsp.load(rel)
    if peak is not None and len(x):
        e = np.convolve(np.abs(x), np.ones(441) / 441, "same")
        s = max(s, np.argmax(e) / SR - peak / r)
    x = cut(x, s, d)
    x = rate(x, r)
    if hpf:
        x = hp(x, hpf)
    if lpf:
        x = lp(x, lpf)
    x = fade(x, 0.001, fo)
    if rev:
        x = x[::-1].copy()
    return x * db(g)


NOTES = {"C": 0, "Cs": 1, "D": 2, "Ds": 3, "E": 4, "F": 5, "Fs": 6, "G": 7, "Gs": 8, "A": 9, "As": 10, "B": 11}
NAMES = {v: k for k, v in NOTES.items()}


def piano(midi, vel=3, dur=1.6, g=0.0):
    """A Meta piano note (CC0), tails faded at `dur`."""
    name = "%s%d" % (NAMES[midi % 12], midi // 12 - 1)
    return fade(src(PIANO + "INSPiano_Vel%02d_%s_01.ogg" % (vel, name), g, d=dur, fo=0.3), 0.001, 0.3)


def keys(notes, gap=0.0, vel=3, dur=1.6):
    return place([(piano(n, vel, dur), i * gap) for i, n in enumerate(notes)])


def nrm(x, peak=1.0):
    return x / (np.max(np.abs(x)) + 1e-9) * peak


def add(atlas, name, x, target=-12.0, loop=False, max_len=None):
    if loop:
        y = x
    else:
        y = finish(x, target, max_len=max_len)
    ATLASES.setdefault(atlas, []).append((name, y, loop))


def loop_clip(atlas, name, x, target=-16.0, xf=0.4):
    x = dsp.hp(x, 25)
    x = x * db(target - dsp.short_rms_db(x, 0.4))
    x = dsp.limit(dsp.seamless(x, xf))
    ATLASES.setdefault(atlas, []).append((name, x, True))


def pick(seq, i):
    return seq[i % len(seq)]


# ---------------------------------------------------------------------------------------------------------
# Hits: the impact layer under every landed hit (body + crack + tail), blocks, robots, combat moments
# ---------------------------------------------------------------------------------------------------------
def build_hits():
    punch_m = [KI + "impact_punch_medium_00%d.ogg" % i for i in range(5)]
    punch_h = [KI + "impact_punch_heavy_00%d.ogg" % i for i in range(5)]
    for i in range(4):  # impact.hit: a punch with a short low body and a little grit
        add("Hits", "hit_%d" % (i + 1), place([
            (src(punch_m[i], 0, 1 + 0.04 * i), 0),
            (thump(120 - 8 * i, 48, 0.22, 0.07, 0.5) * 0.55, 0),
            (src(RD + "BreakingFalling/bfh1_hit_%02d.opus" % (9 + i), -14, 1.1, hpf=1500), 0.004),
        ]), -11)
    for i in range(3):  # impact.heavy: a heavy punch, a deep saturated thump and a crunchy tail
        add("Hits", "heavy_%d" % (i + 1), place([
            (src(punch_h[i], 0, 0.92), 0),
            (thump(95, 36, 0.5, 0.16, 0.7, 2.6) * 0.8, 0),
            (src(KI + "impact_mining_00%d.ogg" % i, -9, 0.8, lpf=3500), 0.01),
            (reverb(src(RD + "BreakingFalling/bfh1_rock_falling_0%d.opus" % (4 + i), -16), 0.6, 0.4), 0.05),
        ]), -9)
    for i in range(3):  # impact.clank: the robot shell answering
        add("Hits", "clank_%d" % (i + 1), place([
            (src(KI + "impact_metal_light_00%d.ogg" % i, 0, 0.9), 0),
            (src(KI + "impact_plate_light_00%d.ogg" % (i + 1), -6, 1.0), 0.003),
        ]), -14)
    sw_short = [FS + "qubodup/Swooshes/swosh-%02d.opus" % n for n in (6, 9, 10, 27)]
    for i in range(4):  # basic: the swing of a basic attack (the hit itself plays the impact layer)
        add("Hits", "basic_%d" % (i + 1), place([
            (src(sw_short[i], 0, 1.15 + 0.05 * i, lpf=7000, peak=0.05), 0),
            (whoosh(0.16, 900, 3500, 0.55) * 0.25, 0),
        ]), -15)
    for i in range(3):  # cast: a charged release, a whoosh with an energy edge
        add("Hits", "cast_%d" % (i + 1), place([
            (src(FS + "qubodup/Swooshes/swosh-%02d.opus" % (24, 30, 40)[i], 0, 1.05, peak=0.08), 0),
            (src(KS + "force_field_00%d.ogg" % (i + 2), -10, 1.3, d=0.5, hpf=300), 0.02),
            (thump(160, 70, 0.18, 0.06, 0.2) * 0.3, 0.03),
        ]), -13)
    for i in range(2):  # super: a rising charge, then the big boom with a sub drop and a debris tail
        riser = whoosh(0.7, 200, 3000, 0.95) * 0.5
        add("Hits", "super_%d" % (i + 1), place([
            (riser, 0),
            (src(KS + "force_field_00%d.ogg" % (1 + i), -8, 0.7, d=0.7, hpf=200), 0),
            (thump(85, 30, 1.0, 0.35, 1.0, 3.0), 0.68),
            (src(KS + "low_frequency_explosion_00%d.ogg" % i, -2, 0.9), 0.68),
            (src(KS + "explosion_crunch_00%d.ogg" % (1 + 3 * i), -6, 0.85), 0.69),
            (reverb(src(RD + "BreakingFalling/bfh1_rock_breaking_0%d.opus" % (1 + i), -12), 1.4, 0.45), 0.78),
        ]), -7, max_len=3.2)
    for i in range(2):  # crit: the heavy body plus a bright metallic ping
        add("Hits", "crit_%d" % (i + 1), place([
            (src(punch_h[3 + i], -2, 1.05), 0),
            (thump(140, 50, 0.3, 0.1, 0.8, 2.4) * 0.6, 0),
            (bell(2200 + 300 * i, 0.5, 0.18) * 0.35, 0.006),
            (src(KI + "impact_metal_light_00%d.ogg" % (3 + i), -6, 1.3), 0.004),
        ]), -9)
    for i in range(3):  # defeat: the robot breaks: a crunch, sparks, its parts clattering down
        add("Hits", "defeat_%d" % (i + 1), place([
            (src(KI + "impact_metal_heavy_00%d.ogg" % i, 0, 0.85), 0),
            (thump(110, 45, 0.3, 0.1, 0.4) * 0.5, 0),
            (src(FS + "Electricity/groundhit.opus", -8, 1.0 + 0.1 * i), 0.02),
            (src(RD + "BreakingFalling/bfh1_metal_falling_0%d.opus" % (1 + i), -4), 0.12),
            (src(RD + "WoodMetal/metal_hit_0%d.opus" % (1 + i), -10, 1.2), 0.3),
        ]), -11)
    for i in range(2):  # clash: two heavy hits meeting: a boom, a ring, a pressure wave
        add("Hits", "clash_%d" % (i + 1), place([
            (thump(70, 28, 1.0, 0.3, 1.0, 3.0), 0),
            (src(KI + "impact_metal_heavy_00%d.ogg" % (3 + i), 0, 0.7), 0),
            (src(KS + "explosion_crunch_00%d.ogg" % (2 + i), -4, 0.8), 0.005),
            (bell(320, 1.4, 0.6) * 0.18, 0.01),
            (whoosh(0.8, 3000, 300, 0.05) * 0.3, 0.02),
        ]), -7, max_len=2.5)
    for i in range(3):  # block: a dull guarded clank
        add("Hits", "block_%d" % (i + 1), place([
            (src(KI + "impact_metal_medium_00%d.ogg" % i, 0, 0.8, lpf=4000), 0),
            (src(KI + "impact_soft_medium_00%d.ogg" % i, -2), 0),
            (thump(130, 70, 0.15, 0.05, 0.2) * 0.4, 0),
        ]), -13)
    for i in range(2):  # perfectBlock: a bright ting over the clank
        add("Hits", "perfectBlock_%d" % (i + 1), place([
            (src(KI + "impact_bell_heavy_00%d.ogg" % i, -2, 1.5), 0),
            (bell(1760 * (1 + 0.12 * i), 0.9, 0.35) * 0.5, 0),
            (src(KI + "impact_metal_light_00%d.ogg" % (1 + i), -4, 1.2), 0),
        ]), -11)
    for i in range(2):  # shatter: a guard broken: glass, crunch, body
        add("Hits", "shatter_%d" % (i + 1), place([
            (src(KI + "impact_glass_heavy_00%d.ogg" % i, 0), 0),
            (src(RD + "BreakingFalling/bfh1_glass_breaking_0%d.opus" % (1 + 2 * i), -3), 0.01),
            (thump(100, 40, 0.35, 0.12, 0.6) * 0.7, 0),
        ]), -9)
    add("Hits", "interrupt", place([(src(KF + "glitch_002.wav", 0), 0), (src(KF + "scratch_002.wav", -4), 0.02),
                                    (src(punch_m[4], -4, 1.2), 0)]), -12)
    add("Hits", "chargeFull", place([(src(KD + "power_up_4.ogg", -2, 1.0, d=0.6), 0), (bell(1568, 0.7, 0.3) * 0.5, 0.05),
                                     (bell(2349, 0.6, 0.25) * 0.3, 0.1)]), -12)
    for i in range(2):  # grab: a grunt-free cloth and body grip
        add("Hits", "grab_%d" % (i + 1), place([(src(KI + "impact_soft_heavy_00%d.ogg" % i, 0), 0),
                                               (src(KR + "cloth_%d.ogg" % (1 + i), -2), 0.01),
                                               (src(KR + "drop_leather.ogg", -6), 0.04)]), -12)
    for i in range(3):  # throwLand: something big thrown down: crash, thump, debris
        add("Hits", "throwLand_%d" % (i + 1), place([
            (thump(80, 32, 0.7, 0.22, 0.8, 2.8), 0),
            (src(KI + "impact_plate_heavy_00%d.ogg" % i, -2, 0.8), 0),
            (src(KI + "impact_mining_00%d.ogg" % (2 + i), -4, 0.85), 0.01),
            (src(RD + "BreakingFalling/bfh1_falling_0%d.opus" % (2 + i), -6), 0.08),
        ]), -8)
    add("Hits", "aimLock", place([(src(KS + "computer_noise_001.ogg", -6, 1.2, d=0.4), 0),
                                  (bell(2637, 0.35, 0.12, partials=((1, 1), (3, 0.3))) * 0.6, 0),
                                  (bell(2637, 0.35, 0.12, partials=((1, 1), (3, 0.3))) * 0.6, 0.12)]), -12)
    for i in range(2):  # grenadeBoom
        add("Hits", "grenadeBoom_%d" % (i + 1), place([
            (src(KS + "explosion_crunch_00%d.ogg" % (i * 4), 0, 0.9), 0),
            (src(KS + "low_frequency_explosion_001.ogg", -3, 1.1), 0),
            (thump(90, 30, 0.6, 0.2, 0.9, 2.5) * 0.7, 0),
            (reverb(src(RD + "BreakingFalling/bfh1_rock_falling_0%d.opus" % (1 + i), -12), 1.0, 0.4), 0.1),
        ]), -8, max_len=2.4)
    add("Hits", "rally", place([(horn(147, 0.9, cutoff=1400, vib=0.006), 0), (horn(220, 0.7, cutoff=1600) * 0.6, 0.15),
                                (src(KS + "force_field_000.ogg", -8, 0.8, d=0.6), 0)]), -12)
    add("Hits", "reveal", place([(src(KF + "glitch_004.wav", 0), 0), (whoosh(0.4, 3000, 500, 0.2) * 0.6, 0),
                                 (src(KS + "door_open_001.ogg", -6, 1.4), 0.05)]), -12)
    add("Hits", "lungeWind", place([(src(KD + "phaser_up_3.ogg", -2, 1.0), 0), (whoosh(0.7, 300, 2500, 0.9) * 0.5, 0)]), -13)
    add("Hits", "braceWarn", place([(src(KS + "force_field_001.ogg", 0, 0.7), 0), (horn(73, 1.1, cutoff=500) * 0.5, 0),
                                    (src(KS + "computer_noise_002.ogg", -10, d=0.8), 0)]), -11)
    for i in range(3):  # wreckSpark: a wreck spitting sparks
        add("Hits", "wreckSpark_%d" % (i + 1), src(FS + "Electricity/crackleelectricityloop.opus", 0, 0.9 + 0.15 * i,
                                                    s=0.05 * i, d=0.3), -18)
    for i in range(2):  # wreckPop: the wreck popping apart
        add("Hits", "wreckPop_%d" % (i + 1), place([(src(KS + "explosion_crunch_00%d.ogg" % (2 + i), -2, 1.3, d=0.7), 0),
                                                   (src(RD + "BreakingFalling/bfh1_metal_falling_0%d.opus" % (4 + i), -4), 0.05),
                                                   (thump(150, 60, 0.2, 0.07, 0.4) * 0.5, 0)]), -12)
    add("Hits", "unmask", place([(src(KI + "impact_glass_medium_001.ogg", 0, 0.8), 0),
                                 (src(KI + "impact_metal_light_002.ogg", -2, 0.7), 0.03),
                                 (whoosh(0.5, 4000, 400, 0.1) * 0.4, 0), (thump(90, 40, 0.4, 0.15) * 0.6, 0)]), -10)
    add("Hits", "nemesisArrive", place([(horn(55, 1.8, cutoff=700, vib=0.004), 0), (horn(82.4, 1.6, cutoff=900) * 0.7, 0.05),
                                        (thump(60, 28, 1.0, 0.4, 0.6, 2.5), 0), (whoosh(1.0, 200, 1500, 0.15) * 0.4, 0)]), -9,
        max_len=2.5)
    add("Hits", "nemesisEscape", place([(src(FS + "Electricity/teleport.opus", 0), 0), (whoosh(0.5, 600, 6000, 0.3) * 0.5, 0)]),
        -11)


# ---------------------------------------------------------------------------------------------------------
# Paths: every power path's own layer (cast, super, hit, charge), element by element
# ---------------------------------------------------------------------------------------------------------
def build_moves():
    """Every move's own row of the Sound, Reality, Magnetism, Mimic and Energy paths (Config.Audio.moves; 2026-11-22,
    Everything Left 373: until now each played another path's recording at its own pitch). One clip each, named
    <Move>_<moment> (the row's default clip), from the same CC0 packs and our synth layers."""
    S = src
    OI = OW + "Impacts/"
    OP = OW + "Paper/"
    OS = OW + "Scifi/"
    W = RD + "WaterSplashSlime/"

    def boom(g=0, low=1.0):
        return place([(thump(75 * low, 28, 0.9, 0.3, 0.8, 3.0) * db(g), 0),
                      (S(KS + "low_frequency_explosion_000.ogg", g - 3, 0.95), 0)])

    def stutter(x, n=5, gap=0.045):
        # a glitchy digital stutter: the start of x repeated n times
        g = int(gap * SR)
        seg = fade(x[: int(0.06 * SR)], 0.001, 0.01)
        return place([(seg, k * (gap + 0.02)) for k in range(n)] + [(x, n * (gap + 0.02))])

    M = {
        # Sound: claps, sub drops, a sonic boom, a shriek with glass, a tuning fork, a sonar ping, a speaker's thump
        "SonicClap": dict(cast=place([(S(OI + "slap2.opus", 0, 1.1), 0), (thump(70, 35, 0.4, 0.15, 0.5) * 0.7, 0.01)]),
                          hit=place([(S(OI + "djembe1.opus", 0, 1.3), 0), (S(KI + "impact_glass_light_002.ogg", -8, 1.2), 0)])),
        "Supersonic": dict(cast=place([(whoosh(0.5, 300, 7000, 0.85) * 0.6, 0), (boom(-6, 1.3), 0.42)]),
                           hit=place([(S(KI + "impact_punch_heavy_002.ogg", 0, 0.9), 0), (thump(90, 40, 0.3, 0.1, 0.4) * 0.6, 0)])),
        "BassDrop": dict(cast=place([(whoosh(0.6, 2500, 60, 0.9) * 0.5, 0), (thump(55, 22, 1.0, 0.45, 0.2, 3.0) * 0.9, 0.5)]),
                         hit=place([(thump(48, 24, 0.7, 0.3, 0.3, 2.5), 0), (rumble(0.8, 100, 0.02, 0.5) * 0.5, 0)])),
        "ShatterShriek": dict(cast=place([(S(KD + "high_up.ogg", 0, 1.3), 0), (bell(3136, 0.6, 0.3, bright=1.2) * 0.3, 0.05),
                                          (S(KI + "impact_glass_medium_002.ogg", -4, 1.2), 0.25)]),
                              hit=place([(S(KI + "impact_glass_heavy_002.ogg", 0, 1.1), 0), (S(KI + "impact_glass_light_004.ogg", -6, 1.4), 0.05)])),
        "Resonance": dict(cast=bell(330, 1.2, 1.2, partials=((1, 1), (2.0, 0.15), (3.0, 0.05))) * 0.8,
                          hit=place([(bell(660, 0.5, 0.3) * 0.6, 0), (S(KI + "impact_metal_light_001.ogg", -6), 0)]),
                          done=place([(S(KI + "impact_glass_heavy_000.ogg", 0, 0.9), 0), (chord([330, 495, 660, 990], 1.6, 0.9, 0.0) * 0.3, 0),
                                      (boom(-6, 1.1), 0)])),
        "EchoPulse": dict(cast=reverb(bell(1200, 0.9, 0.35, partials=((1, 1), (2.0, 0.1))), 1.4, 0.45),
                          hit=bell(1800, 0.4, 0.15, partials=((1, 1), (2.0, 0.2))) * 0.7),
        "SonicShield": dict(cast=place([(S(KS + "force_field_000.ogg", 0, 1.1), 0), (bell(220, 1.0, 0.8) * 0.4, 0)]),
                            hit=place([(S(KI + "impact_plate_light_001.ogg", 0, 1.1), 0), (bell(440, 0.4, 0.2) * 0.3, 0)])),
        "Bassquake": dict(super=place([(rumble(2.0, 120, 0.1, 1.2) * 0.7, 0), (thump(50, 22, 1.2, 0.5, 0.4, 3.0), 0.3), (boom(0, 0.8), 0.9)]),
                          hit=thump(60, 28, 0.45, 0.18, 0.4, 2.5),
                          ring=place([(thump(70, 35, 0.35, 0.12, 0.3, 2.0) * 0.8, 0), (whoosh(0.4, 200, 900, 0.3) * 0.3, 0)]),
                          done=place([(boom(0, 0.9), 0), (S(KI + "impact_glass_heavy_004.ogg", -4, 0.9), 0.02)])),
        # Reality: paper and pencil, cartoon pops and boings, a glitch, a whole page tearing
        "PanelPop": dict(cast=place([(S(KD + "pep_sound_1.ogg", 0, 1.1), 0), (S(OP + "tissue-pull.opus", -6, 1.4, d=0.3), 0)]),
                         hit=place([(S(KD + "pep_sound_2.ogg", 0, 0.9), 0), (S(OI + "slap2.opus", -4, 1.2), 0)])),
        "UnrealStep": dict(cast=place([(S(OP + "pencil-scratch-2.opus", 0, 1.4, d=0.35), 0), (S(KD + "phase_jump_1.ogg", -4), 0.05)]),
                           hit=S(KD + "phase_jump_3.ogg", 0, 0.9)),
        "RubberReality": dict(cast=place([(fade(dsp.sweep_sine(0.35, 300, 900, 2.0), 0.005, 0.12) * 0.5, 0), (S(KD + "pep_sound_3.ogg", -4, 1.5), 0.2)]),
                              hit=place([(S(OI + "slap2.opus", 0, 0.9), 0), (fade(dsp.sweep_sine(0.25, 700, 250, 2.0), 0.005, 0.1) * 0.4, 0.02)])),
        "FlipPanel": dict(cast=S(OP + "pageturn1.opus", 0, 1.1),
                          hit=S(KI + "impact_plate_light_003.ogg", 0, 1.2),
                          done=place([(S(OP + "pageturn2.opus", 0, 0.8), 0), (boom(-8, 1.2), 0.1)])),
        "SketchDrop": dict(cast=place([(S(OP + "pencil-scratch-1.opus", 0, 1.2, d=0.5), 0), (whoosh(0.5, 3000, 400, 0.8) * 0.4, 0.3)]),
                           hit=place([(S(KI + "impact_metal_heavy_003.ogg", 0, 1.1), 0), (S(OP + "crumples1.opus", -2, 1.2, d=0.4), 0.02),
                                      (boom(-8, 1.2), 0)])),
        "GlitchSlice": dict(cast=stutter(S(KS + "computer_noise_000.ogg", 0, 1.2, d=0.4)),
                            hit=S(KD + "zap_three_tone_down.ogg", 0, 1.2)),
        "WhatIfDouble": dict(cast=place([(S(OP + "paper-sketchbook-page-flips-2.opus", 0, 1.2, d=0.6), 0),
                                         (chord([523, 659, 784], 0.8, 0.5, 0.05) * 0.25, 0.3)]),
                             hit=place([(S(OP + "tissue-pull.opus", 0, 1.5, d=0.25), 0), (S(KD + "pep_sound_4.ogg", -4), 0)])),
        "PageTear": dict(super=place([(S(OP + "tissue-pull.opus", 0, 0.55), 0), (S(OP + "crumples1.opus", -2, 0.7), 0.6), (boom(-2, 0.9), 1.0)]),
                         hit=S(OP + "tissue-pull.opus", 0, 1.6, d=0.3),
                         done=place([(S(OP + "crumples2.opus", 0, 0.8), 0), (boom(-4, 1.0), 0)])),
        # Magnetism: ringing slugs, tearing plates, hums, snaps and clangs, grinding scrap, the vortex and the crush
        "LodestoneShot": dict(cast=place([(S(KR + "metal_click.ogg", 0, 0.9), 0), (S(KS + "laser_retro_002.ogg", -4, 0.6), 0)]),
                              hit=place([(S(KI + "impact_metal_light_002.ogg", 0), 0), (bell(1480, 0.6, 0.3, bright=1.3) * 0.3, 0)])),
        "ScrapSurf": dict(cast=place([(S(OI + "scrape1.opus", 0, 0.9), 0), (whoosh(0.6, 400, 2000, 0.5) * 0.4, 0)]),
                          hit=S(KI + "impact_metal_medium_002.ogg", 0, 0.9)),
        "Attract": dict(cast=S(KS + "space_engine_low_000.ogg", 0, 1.4, d=1.0, fo=0.3),
                        hit=place([(S(RD + "RPG/chain_02.opus", 0, 1.1, d=0.4), 0), (S(KI + "impact_metal_medium_000.ogg", -4), 0.05)])),
        "PolarityFlip": dict(cast=place([(S(KD + "zap_2.ogg", 0, 0.7), 0), (S(KR + "metal_latch.ogg", 0), 0.05)]),
                             hit=S(KI + "impact_metal_heavy_001.ogg", 0, 1.0),
                             done=place([(boom(0, 1.0), 0), (S(KI + "impact_metal_heavy_004.ogg", 0, 0.8), 0)])),
        "ScrapOrbit": dict(cast=place([(S(KS + "engine_circular_001.ogg", 0, 0.9, d=0.8), 0), (S(RD + "RPG/chain_03.opus", -4), 0.1)]),
                           hit=S(KI + "impact_tin_medium_002.ogg", 0, 1.0)),
        "PlateRipper": dict(cast=place([(S(OI + "scrape2.opus", 0, 0.8), 0), (S(OP + "crumples2.opus", -4, 0.7, d=0.6), 0.1)]),
                            hit=S(KI + "impact_plate_heavy_002.ogg", 0, 0.9)),
        "RepelWave": dict(cast=place([(S(KS + "force_field_003.ogg", 0, 0.7), 0), (boom(-4, 1.1), 0.05)]),
                          hit=S(KI + "impact_metal_heavy_002.ogg", 0, 0.75)),
        "IronMaelstrom": dict(super=place([(S(KS + "space_engine_large_002.ogg", 0, 0.8, d=1.6), 0), (S(RD + "RPG/chain_01.opus", -2, 0.7), 0.4),
                                           (boom(-2, 0.8), 1.2)]),
                              hit=S(KI + "impact_metal_medium_004.ogg", 0, 0.8),
                              done=place([(S(OP + "crumples1.opus", 0, 0.5), 0), (boom(0, 0.7), 0.05), (S(KI + "impact_metal_heavy_000.ogg", 0, 0.6), 0.05)])),
        # Mimic: liquid metal, scans, slaps and skin crackles, blades, mirrors, the giant's chrome splash
        "QuicksilverJab": dict(cast=place([(S(KS + "slime_000.ogg", 0, 1.5), 0), (bell(2093, 0.5, 0.25) * 0.3, 0.03)]),
                               hit=place([(S(KS + "slime_001.ogg", -2, 1.6), 0), (S(KI + "impact_metal_light_003.ogg", -2, 1.3), 0)])),
        "LiquidSlide": dict(cast=place([(S(W + "splash_04.opus", 0, 1.2), 0), (S(KS + "slime_001.ogg", -4, 0.9), 0.05)]),
                            hit=S(W + "splash_06.opus", 0, 1.3)),
        "RobotGuise": dict(cast=place([(S(KS + "computer_noise_001.ogg", -2, 1.0, d=0.6), 0), (S(KD + "three_tone_1.ogg", -4), 0.3)]),
                           hit=S(OS + "robotics1.opus", 0, 1.2, d=0.4)),
        "MaterialSkin": dict(cast=place([(S(OI + "slap2.opus", 0, 0.9), 0), (S(KS + "explosion_crunch_001.ogg", -8, 1.6, d=0.3), 0.05)]),
                             hit=S(KI + "impact_metal_medium_001.ogg", 0, 1.1),
                             done=S(KI + "impact_glass_light_003.ogg", 0, 0.9)),
        "BladeArms": dict(cast=place([(S(RD + "RPG/blade_01.opus", 0, 1.1), 0), (S(KS + "slime_000.ogg", -6, 1.2), 0)]),
                          hit=place([(S(KR + "knife_slice.ogg", 0, 1.0), 0), (S(KI + "impact_metal_medium_003.ogg", -4, 1.2), 0)])),
        "MirrorDouble": dict(cast=chord([1047, 1319, 1568, 2093], 1.0, 0.7, 0.08) * 0.6,
                             hit=place([(S(KI + "impact_glass_heavy_001.ogg", 0, 1.0), 0), (bell(2637, 0.5, 0.2) * 0.3, 0)])),
        "EchoShot": dict(cast=place([(bell(1760, 0.5, 0.3, bright=1.2) * 0.5, 0), (S(KS + "laser_small_002.ogg", -2, 1.0), 0)]),
                         hit=place([(S(KI + "impact_glass_medium_003.ogg", 0, 1.1), 0), (bell(2349, 0.4, 0.2) * 0.3, 0)])),
        "GrandMimicry": dict(super=place([(S(W + "splash_14.opus", 0, 0.6), 0.2), (S(RD + "RPG/creature_roar_01.opus", -4, 0.9, d=1.4), 0.4),
                                          (chord([523, 784, 1047], 1.4, 0.8) * 0.25, 0.4), (boom(-2, 0.9), 0.6)]),
                             hit=S(KI + "impact_metal_heavy_003.ogg", 0, 0.9),
                             done=place([(S(W + "splash_12.opus", 0, 0.6), 0), (boom(-4, 0.9), 0)])),
        # Energy: plasma flicks, kinetic thooms, a drinking hum and its release, a lance's whine, hex clicks, the nova
        "KineticBolt": dict(cast=place([(S(KS + "laser_small_000.ogg", 0, 0.9), 0), (S(KD + "power_up_1.ogg", -8, 1.6, d=0.2), 0)]),
                            hit=place([(S(KD + "zap_1.ogg", 0, 0.9, d=0.3), 0), (thump(150, 60, 0.2, 0.06, 0.3) * 0.6, 0)])),
        "PulseBound": dict(cast=place([(thump(100, 45, 0.4, 0.12, 0.5) * 0.8, 0), (S(KD + "phaser_up_1.ogg", -4, 1.2), 0)]),
                           hit=thump(80, 36, 0.5, 0.2, 0.6, 2.5)),
        "KineticSink": dict(cast=S(KD + "phaser_down_1.ogg", 0, 0.6),
                            hit=S(KS + "force_field_001.ogg", 0, 1.3),
                            done=place([(S(KS + "low_frequency_explosion_000.ogg", 0, 1.0), 0), (chord([196, 294, 392], 1.2, 0.8) * 0.3, 0)])),
        "PrimedPitch": dict(cast=place([(S(KD + "phaser_up_2.ogg", 0, 1.1), 0), (S(KS + "laser_retro_003.ogg", -6, 1.0), 0.1)]),
                            hit=S(KD + "zap_2.ogg", 0, 1.1, d=0.3),
                            done=place([(S(KS + "explosion_crunch_002.ogg", 0, 0.9), 0), (boom(-2, 1.0), 0)])),
        "EnergyLance": dict(cast=S(KS + "laser_large_003.ogg", 0, 0.75),
                            hit=place([(S(KS + "laser_large_004.ogg", -2, 1.2, d=0.3), 0), (S(KD + "zap_1.ogg", -4, 1.1), 0)])),
        "HexBarrier": dict(cast=place([(S(KS + "force_field_004.ogg", 0, 1.2), 0), (S(KR + "metal_click.ogg", -2, 1.3), 0)]),
                           hit=S(KI + "impact_plate_light_002.ogg", 0, 1.3)),
        "BurnBright": dict(cast=place([(S(KS + "thruster_fire_001.ogg", 0, 1.0, d=0.8), 0), (S(KD + "power_up_4.ogg", -4), 0)]),
                           hit=S(KS + "explosion_crunch_000.ogg", -2, 1.3, d=0.4)),
        "GoNova": dict(super=place([(S(KD + "phaser_up_4.ogg", -2, 0.7), 0), (S(KS + "low_frequency_explosion_001.ogg", 0, 0.8), 0.7),
                                    (chord([131, 196, 262, 392], 1.8, 1.0) * 0.3, 0.72), (rumble(1.4, 140, 0.05, 0.9) * 0.5, 0.75)]),
                       hit=S(KS + "explosion_crunch_004.ogg", 0, 1.0),
                       done=place([(S(KS + "low_frequency_explosion_000.ogg", 0, 0.7), 0), (rumble(1.5, 110, 0.05, 1.0) * 0.6, 0)])),
    }
    targets = dict(cast=-13, super=-9, hit=-14, charge=-16, done=-10, ring=-14)
    lengths = dict(cast=1.2, super=3.0, hit=0.8, charge=1.2, done=2.0, ring=0.9)
    for move, row in M.items():
        for moment, x in row.items():
            add("Hits", "%s_%s" % (move, moment), x, targets[moment], max_len=lengths[moment])
    return list(M)


def build_weapons():
    """Every weapon look's own swing (or shot) and hit (Config.Audio.weapons; 2026-11-22, Everything Left 202 and
    376: until now each borrowed a power path's clip, so a Great Axe rang like ice). Two variants each, named
    W_<look>_<moment>_<n>: real foley (swooshes, blades, wood and metal, cartoon blaster zaps, never real guns)."""
    S = src
    sw = lambda n: FS + "qubodup/Swooshes/swosh-%02d.opus" % (1 + (n - 1) % 43)  # noqa: E731
    SP = FS + "Superpowers/"
    WM = RD + "WoodMetal/"
    OI = OW + "Impacts/"
    W = RD + "WaterSplashSlime/"

    def swing(n, r, g=0, lpf=None, extra=()):
        return lambda i: place([(S(sw(n + 3 * i), g, r * (1 + 0.05 * i), lpf=lpf), 0)] + [e(i) for e in extra])

    def lay(path, g=0, r=1.0, t=0.0, d=None):
        return lambda i: (S(path(i) if callable(path) else path, g, r * (1 + 0.06 * i), d=d), t)

    def tone(f, dur=0.4, decay=0.2, g=0.3, t=0.0):
        return lambda i: (bell(f * (1 + 0.04 * i), dur, decay) * g, t)

    def thud(f0=110, g=0.6, t=0.0):
        return lambda i: (thump(f0 * (1 + 0.05 * i), f0 * 0.4, 0.3, 0.1, 0.4) * g, t)

    def hits(*layers):
        return lambda i: place([lay_(i) for lay_ in layers])

    punch = lambda i: KI + "impact_punch_medium_00%d.ogg" % (1 + i)  # noqa: E731
    punchH = lambda i: KI + "impact_punch_heavy_00%d.ogg" % (2 + i)  # noqa: E731
    metalL = lambda i: KI + "impact_metal_light_00%d.ogg" % (1 + 2 * i)  # noqa: E731
    metalM = lambda i: KI + "impact_metal_medium_00%d.ogg" % (1 + 2 * i)  # noqa: E731
    metalH = lambda i: KI + "impact_metal_heavy_00%d.ogg" % (1 + 2 * i)  # noqa: E731
    woodM = lambda i: KI + "impact_wood_medium_00%d.ogg" % (1 + 2 * i)  # noqa: E731
    woodH = lambda i: KI + "impact_wood_heavy_00%d.ogg" % (1 + 2 * i)  # noqa: E731
    plateH = lambda i: KI + "impact_plate_heavy_00%d.ogg" % (1 + 2 * i)  # noqa: E731
    plateL = lambda i: KI + "impact_plate_light_00%d.ogg" % (1 + 2 * i)  # noqa: E731
    blade = lambda i: RD + "RPG/blade_0%d.opus" % (1 + i)  # noqa: E731
    hammer = lambda i: WM + "hammer_0%d.opus" % (1 + 2 * i)  # noqa: E731
    mhit = lambda i: WM + "metal_hit_0%d.opus" % (1 + 2 * i)  # noqa: E731
    laser = lambda i: KS + "laser_small_00%d.ogg" % (1 + 2 * i)  # noqa: E731
    laserR = lambda i: KS + "laser_retro_00%d.ogg" % (1 + i)  # noqa: E731
    zap = lambda i: KD + "zap_%d.ogg" % (1 + i)  # noqa: E731
    chain = lambda i: RD + "RPG/chain_0%d.opus" % (1 + i)  # noqa: E731

    WP = {
        # the looks shared by many weapons (Config.Fx.weaponLooks)
        "fists": (swing(1, 1.3, -2), hits(lay(punch), thud(100, 0.4))),
        "edge": (swing(4, 1.25, extra=(lay(blade, -8, 1.2),)), hits(lay(KR + "knife_slice.ogg", 0, 1.0), lay(metalL, -6, 1.1))),
        "heavy": (swing(7, 0.75, lpf=3000), hits(lay(metalH, 0, 0.85), thud(70, 0.6))),
        "blunt": (swing(10, 0.9, lpf=3500), hits(lay(woodH, 0, 0.9), thud(90, 0.5))),
        "pole": (swing(13, 1.05), hits(lay(woodM, 0, 1.05), thud(120, 0.3))),
        "shield": (swing(16, 0.85, lpf=3000), hits(lay(plateH, 0, 0.95), thud(80, 0.5))),
        "shot": (lambda i: S(laser(i), 0, 1.0), hits(lay(zap, 0, 1.1, d=0.3), thud(160, 0.3))),
        "arrow": (lambda i: place([(S(SP + "western-fps-2d/arrow.opus", 0, 1.0 + 0.06 * i), 0), (S(KR + "creak_1.ogg", -10, 1.6, d=0.2), 0)]),
                  hits(lay(woodM, 0, 1.3), lay(KR + "knife_slice.ogg", -6, 1.3))),
        "thrown": (swing(19, 1.15), hits(lay(metalM, 0, 1.1))),
        "tether": (lambda i: place([(S(chain(i), 0, 1.1), 0), (S(sw(22 + i), -4, 1.2), 0)]), hits(lay(metalL, 0, 0.95), lay(chain, -6, 1.3, d=0.3))),
        "tide": (lambda i: place([(S(W + "splash_0%d.opus" % (2 + 2 * i), 0, 1.2), 0), (S(sw(25 + i), -6, 1.1), 0)]),
                 hits(lay(lambda i: W + "splash_0%d.opus" % (5 + i), 0, 1.3))),
        "arcane": (lambda i: place([(S(sw(28 + i), -2, 1.2), 0), (bell(1319 * (1 + 0.05 * i), 0.6, 0.3) * 0.3, 0.02)]),
                   hits(lay(lambda i: KD + "phase_jump_%d.ogg" % (2 + i), 0, 1.0, d=0.35), tone(1760, 0.4, 0.15, 0.25))),
        "cards": (lambda i: place([(S(OW + "Paper/pageturn%d.opus" % (1 + i), 0, 1.8, d=0.25), 0), (S(sw(31 + i), -6, 1.6), 0)]),
                  hits(lay(lambda i: OW + "Paper/tissue-pull.opus", 0, 1.8, d=0.2), lay(KD + "pep_sound_1.ogg", -6, 1.4))),
        "colossal": (swing(34, 0.6, lpf=2000, extra=(thud(60, 0.4, 0.15),)), hits(lay(metalH, 0, 0.7), thud(55, 0.8),
                                                                                  lay(RD + "BreakingFalling/bfh1_rock_hit_01.opus", -4, 0.8))),
        "wind": (lambda i: whoosh(0.45, 500 + 100 * i, 4000, 0.4) * 0.8, hits(lambda i: (whoosh(0.3, 3000, 600, 0.2) * 0.7, 0),
                                                                              thud(140, 0.3))),
        # the 36 originals, each its own
        "kata": (swing(2, 1.45), hits(lay(punch, 0, 1.15), lay(OI + "slap2.opus", -6, 1.2))),
        "gauntlet": (swing(5, 0.9, extra=(lay(KS + "force_field_001.ogg", -8, 1.4, d=0.3),)), hits(lay(punchH, 0, 0.9), lay(metalM, -4, 0.8))),
        "striker": (swing(8, 1.3), hits(lay(punchH, 0, 1.1), lay(plateL, -6, 1.2))),
        "katana": (lambda i: place([(S(KR + "draw_knife_%d.ogg" % (1 + i), -4, 1.1), 0), (S(sw(11 + i), 0, 1.5), 0.03)]),
                   hits(lay(KR + "knife_slice.ogg", 0, 1.2), tone(2637, 0.4, 0.2, 0.25))),
        "hatchet": (swing(14, 1.05), hits(lay(KR + "chop.ogg", 0, 1.0), lay(woodM, -4, 0.9))),
        "baton": (swing(17, 1.25, extra=(lay(zap, -10, 1.4, d=0.2),)), hits(lay(woodM, 0, 1.3), lay(zap, -8, 1.2, d=0.2))),
        "dagger": (swing(20, 1.45, -2), hits(lay(KR + "knife_slice.ogg", 0, 1.4), lay(blade, -8, 1.4))),
        "greataxe": (swing(23, 0.7, lpf=2500), hits(lay(KR + "chop.ogg", 0, 0.7), lay(woodH, -2, 0.8), thud(65, 0.6))),
        "warhammer": (swing(26, 0.68, lpf=2200), hits(lay(hammer, 0, 0.8), lay(metalH, -4, 0.75), thud(55, 0.7))),
        "scythe": (lambda i: place([(S(sw(29 + i), 0, 0.85), 0), (S(blade(i), -8, 0.8), 0.1)]),
                   hits(lay(blade, 0, 0.9), lay(KR + "knife_slice.ogg", -6, 0.8))),
        "staff": (swing(32, 1.0), hits(lay(woodM, 0, 1.15), lay(woodM, -8, 1.6, t=0.06))),
        "twin": (lambda i: place([(S(sw(35 + i), 0, 1.5), 0), (S(sw(38 + i), -4, 1.6), 0.08)]),
                 hits(lay(blade, 0, 1.3), lay(KR + "knife_slice.ogg", -4, 1.4, t=0.05))),
        "claws": (swing(41, 1.3), hits(lay(KR + "knife_slice.ogg", 0, 1.6), lay(OW + "Impacts/scrape1.opus", -4, 1.5, d=0.3))),
        "sai": (swing(3, 1.3), hits(lay(metalL, 0, 1.3), tone(2349, 0.35, 0.15, 0.25))),
        "tonfa": (swing(6, 1.1), hits(lay(woodH, 0, 1.2), thud(110, 0.4))),
        "chucks": (lambda i: place([(S(sw(9 + i), 0, 1.7), 0), (S(sw(12 + i), -4, 1.8), 0.07), (S(chain(i), -10, 1.6, d=0.2), 0)]),
                   hits(lay(woodM, 0, 1.4), lay(chain, -8, 1.5, d=0.2))),
        "tower": (swing(15, 0.8, lpf=2500), hits(lay(plateH, 0, 0.8), thud(60, 0.7))),
        "knight": (swing(18, 1.1, extra=(lay(blade, -8, 1.0),)), hits(lay(mhit, 0, 1.0), lay(KR + "knife_slice.ogg", -6, 1.0))),
        "twinGun": (lambda i: place([(S(laser(i), 0, 1.25), 0), (S(laser(1 - i), -4, 1.35), 0.07)]), hits(lay(zap, 0, 1.3, d=0.25))),
        "rifle": (lambda i: place([(S(KS + "laser_large_00%d.ogg" % i, 0, 1.2, d=0.5), 0), (thud(150, 0.3)(i)[0], 0)]),
                  hits(lay(zap, 0, 0.9, d=0.3), thud(140, 0.4))),
        "crossbow": (lambda i: place([(S(KR + "metal_latch.ogg", -2, 1.2), 0), (S(SP + "western-fps-2d/arrow.opus", 0, 0.9 + 0.05 * i), 0.03)]),
                     hits(lay(woodM, 0, 1.2), lay(metalL, -6, 1.2))),
        "cannon": (lambda i: place([(S(laserR(i), 0, 0.6), 0), (thump(90, 40, 0.5, 0.2, 0.6) * 0.7, 0)]),
                   hits(lay(lambda i: KS + "explosion_crunch_00%d.ogg" % i, 0, 1.2, d=0.5), thud(70, 0.6))),
        "yoyo": (lambda i: place([(S(KS + "engine_circular_00%d.ogg" % i, -4, 2.0, d=0.35), 0), (S(sw(21 + i), 0, 1.8), 0)]),
                 hits(lay(lambda i: KD + "pep_sound_%d.ogg" % (2 + i), 0, 1.0), lay(woodM, -6, 1.6))),
        "dart": (lambda i: place([(S(chain(i), -4, 1.4, d=0.3), 0), (S(sw(24 + i), 0, 1.4), 0)]),
                 hits(lay(KR + "knife_slice.ogg", 0, 1.5), lay(metalL, -6, 1.4))),
        "rang": (lambda i: place([(S(sw(27 + i), 0, 1.3), 0), (S(sw(30 + i), -6, 1.1), 0.18)]), hits(lay(woodM, 0, 1.25), thud(120, 0.3))),
    }
    for look, (cast, hit) in WP.items():
        for i in range(2):
            add("Weapons", "W_%s_cast_%d" % (look, i + 1), cast(i), -15, max_len=0.9)
            add("Weapons", "W_%s_hit_%d" % (look, i + 1), hit(i), -15, max_len=0.8)
    return list(WP)


def new_paths(P, boom, sw):
    """The 2026-11-21 paths' own sounds (Everything Left 373, mixed 2026-11-22; until then they borrowed other
    paths' clips at new pitches). Same CC0 packs as the rest (notes/Tools.md "Sounds") plus our synth layers."""
    FA = FS + "Freesound/"
    OP = OW + "Paper/"
    OI = OW + "Impacts/"
    OS = OW + "Scifi/"
    GM = FS + "qubodup/Ghost Moans/qubodup-GhostMoan%02d.opus"
    lion = FA + "Animals/516829__matrixxx__lion-growl.opus"
    # Beast: growls, a roar, heavy punches
    P["Beast"] = dict(
        cast=[place([(src(lion, -2, 1.05 + 0.1 * i, s=0.1 * i, d=0.6, fo=0.2), 0), (src(sw(3 + 4 * i), -4, 0.75, lpf=2200), 0)])
              for i in range(2)],
        super=[place([(src(RD + "RPG/creature_roar_01.opus", 0, 0.8, d=1.6), 0), (src(lion, -4, 0.8, d=1.4), 0.1),
                      (boom(-2, 0.85), 0.55), (rumble(1.4, 110, 0.1, 0.9) * 0.5, 0.5)])],
        hit=[place([(src(KI + "impact_punch_heavy_00%d.ogg" % i, 0, 0.85), 0), (src(lion, -10, 1.3, s=0.4, d=0.3), 0.02)])
             for i in (1, 3)],
        charge=[place([(rumble(1.1, 130, 0.5, 1.5) * 0.6, 0), (src(lion, -6, 0.7, s=0.2, d=1.0, fo=0.4), 0.1)])],
    )
    # Nature: leaf rustles, wood knocks, a groaning great tree
    rustle = OW + "Cloth, Rustle/320138__owlstorm__blanket-movement-2.opus"
    P["Nature"] = dict(
        cast=[place([(src(rustle, 0, 1.2 + 0.15 * i, s=0.2 * i, d=0.6, fo=0.2), 0), (whoosh(0.5, 600, 2500, 0.3) * 0.4, 0),
                     (src(KI + "impact_wood_light_00%d.ogg" % (1 + i), -4), 0.12)]) for i in range(2)],
        super=[place([(rumble(1.8, 140, 0.3, 1.0) * 0.7, 0), (src(KR + "creak_1.ogg", -2, 0.6), 0.2),
                      (src(FS + "bonebrah/stone_door.opus", -4, 0.8, d=1.6), 0.3),
                      (src(KI + "impact_wood_heavy_002.ogg", 0, 0.7), 0.9), (boom(-6, 0.9), 0.9)])],
        hit=[place([(src(KI + "impact_wood_medium_00%d.ogg" % i, 0), 0), (src(RD + "RPG/item_wood_0%d.opus" % (1 + i // 2), -6, 1.1), 0)])
             for i in (1, 3)],
        charge=[place([(src(rustle, -4, 0.9, s=1.0, d=1.1, fo=0.4), 0), (chord([392, 494, 587], 1.1, 0.9, 0.15) * 0.2, 0.1)])],
    )
    # Time: a stopwatch's ticks, a great ship's bell for Zero Hour, a reel winding for the charge
    tick = FA + "Mechanical/588649__bennettfilmteacher__ticking-stopwatch.opus"
    P["Time"] = dict(
        cast=[place([(src(tick, 0, 1.0, s=0.5 + 0.5 * i, d=0.35), 0), (bell(1319 + 196 * i, 0.7, 0.3, bright=0.7) * 0.4, 0.05),
                     (whoosh(0.4, 3000, 800, 0.2) * 0.3, 0)]) for i in range(2)],
        super=[place([(src(FS + "ShipsBells/tangtang.opus", 0, 0.6, d=2.6, rev=True), 0), (boom(-4, 0.8), 0.0),
                      (src(tick, -6, 0.5, s=1.0, d=1.2), 0.4)])],
        hit=[place([(src(tick, 0, 1.6 + 0.2 * i, s=0.2 + 0.3 * i, d=0.15), 0), (bell(2637, 0.3, 0.1) * 0.3, 0)]) for i in range(2)],
        charge=[src(FA + "Mechanical/507077__paulprit__angel-fly-fish-reel-slow-wind_2.opus", 0, 1.3, d=1.2, fo=0.2)],
    )
    # Dark: wet ink splats, a swallowing black hole, a creaking pull
    mud = RD + "Mud/mud_%02d.opus"
    P["Dark"] = dict(
        cast=[place([(src(mud % (3 + 5 * i), 0, 0.7), 0), (src(KS + "slime_00%d.ogg" % i, -4, 0.6), 0.02),
                     (whoosh(0.5, 900, 150, 0.3) * 0.4, 0)]) for i in range(2)],
        super=[place([(src(OS + "blackhole.opus", 0, 0.7, d=2.2), 0),
                      (src(FA + "Stings/513329__shelbyshark__horrorsting4.opus", -8, 0.9, d=1.6), 0.2),
                      (boom(-2, 0.7), 0.8), (src(RD + "BreakingFalling/bfh1_rock_breaking_01.opus", -4, 0.6), 0.82)])],
        hit=[place([(src(mud % (11 + 4 * i), 0, 0.8), 0), (thump(80, 35, 0.3, 0.1, 0.2) * 0.4, 0)]) for i in range(2)],
        charge=[place([(src(KR + "creak_2.ogg", 0, 0.5), 0), (whoosh(1.0, 120, 600, 0.9) * 0.4, 0)])],
    )
    # Sound: claps and drum hits on a sub thump, a sonic boom with glass, a tuning fork's hum
    P["Sound"] = dict(
        cast=[place([(src(OI + "slap2.opus", 0, 1.0 + 0.1 * i), 0), (src(OI + "djembe%d.opus" % (1 + i), -4), 0),
                     (thump(60, 30, 0.5, 0.2, 0.3) * 0.6, 0.02)]) for i in range(2)],
        super=[place([(whoosh(0.6, 200, 6000, 0.9) * 0.5, 0), (boom(0, 1.1), 0.55), (src(KI + "impact_glass_heavy_001.ogg", -4, 1.1), 0.58),
                      (thump(45, 25, 1.2, 0.5, 0.2) * 0.7, 0.6)])],
        hit=[place([(src(OI + "djembe%d.opus" % (2 + i), 0, 1.1), 0), (src(OI + "slap2.opus", -6, 1.4), 0)]) for i in range(2)],
        charge=[place([(bell(440, 1.2, 1.2, partials=((1, 1), (2.0, 0.08))) * 0.6, 0), (bell(880, 1.2, 1.0, partials=((1, 1),)) * 0.15, 0.2)])],
    )
    # Morph: rubbery slime pops, a layered creature roar, wet smacks
    P["Morph"] = dict(
        cast=[place([(src(RD + "RPG/creature_slime_0%d.opus" % (1 + i), 0, 1.1), 0), (src(KD + "pep_sound_%d.ogg" % (1 + i), -6, 0.8), 0.05)])
              for i in range(2)],
        super=[place([(src(RD + "RPG/creature_roar_02.opus", 0, 0.75, d=1.8), 0), (src(RD + "RPG/creature_roar_03.opus", -3, 1.1, d=1.4), 0.08),
                      (src(RD + "RPG/creature_monster_01.opus", -6, 0.7), 0.3), (boom(-2, 0.8), 0.9)])],
        hit=[place([(src(OI + "slap2.opus", 0, 0.8), 0), (src(RD + "RPG/creature_slime_0%d.opus" % (3 + i), -4, 1.3, d=0.4), 0)])
             for i in range(2)],
        charge=[place([(src(KR + "creak_3.ogg", 0, 0.7), 0), (src(RD + "RPG/creature_slime_04.opus", -6, 0.6), 0.4)])],
    )
    # Reality: paper rips and cartoon pops, a whole sketchbook flipping, a pencil scribble
    P["Reality"] = dict(
        cast=[place([(src(OP + "tissue-pull.opus", 0, 1.1 + 0.1 * i), 0), (src(KD + "pep_sound_%d.ogg" % (3 + i), -6, 1.1), 0.12)])
              for i in range(2)],
        super=[place([(src(OP + "paper-sketchbook-page-flips-1.opus", 0, 0.9, d=1.4), 0), (src(OP + "crumples1.opus", -4, 0.8, d=0.8), 0.3),
                      (boom(-4, 1.0), 0.9), (chord([523, 784, 1047, 1568], 1.2, 0.7, 0.04) * 0.3, 0.9)])],
        hit=[place([(src(OP + "pencil-scratch-%d.opus" % (1 + i), 0, 1.3, d=0.35), 0),
                    (src(KD + "pep_sound_%d.ogg" % (1 + 2 * i), -4, 1.3), 0.05)]) for i in range(2)],
        charge=[src(OP + "pencil-scratch-1.opus", 0, 0.9, d=1.2, fo=0.2)],
    )
    # Magnetism: a motor's whirr and clicks, chains and crumpling scrap, a deep magnetic hum
    P["Magnet"] = dict(
        cast=[place([(src(KS + "engine_circular_00%d.ogg" % i, -2, 1.4, d=0.6), 0), (src(KR + "metal_click.ogg", -2, 0.8 + 0.2 * i), 0.15)])
              for i in range(2)],
        super=[place([(src(KS + "space_engine_low_001.ogg", 0, 0.8, d=1.0), 0), (src(RD + "RPG/chain_01.opus", 0, 0.8), 0.6),
                      (src(KI + "impact_metal_heavy_002.ogg", 0, 0.7), 0.85), (src(OP + "crumples2.opus", -2, 0.6), 0.9),
                      (boom(-2, 0.9), 0.85)])],
        hit=[place([(src(KI + "impact_metal_medium_00%d.ogg" % i, 0), 0), (src(RD + "RPG/chain_0%d.opus" % (2 + i // 2), -6, 1.2, d=0.4), 0)])
             for i in (1, 3)],
        charge=[src(KS + "space_engine_low_002.ogg", 0, 1.2, d=1.2, fo=0.3)],
    )
    # Energy: rising plasma whines, a kinetic thoom and crackle, zaps on a thump
    P["Energy"] = dict(
        cast=[place([(src(KD + "power_up_%d.ogg" % (2 + i), -2, 1.2), 0), (src(KS + "laser_large_00%d.ogg" % (1 + i), -2, 0.8), 0.1)])
              for i in range(2)],
        super=[place([(src(KD + "phaser_up_3.ogg", -4, 0.8), 0), (src(KS + "low_frequency_explosion_001.ogg", 0, 0.9), 0.5),
                      (src(KS + "explosion_crunch_003.ogg", -2, 0.8), 0.52), (chord([262, 392, 523, 784], 1.4, 0.8) * 0.25, 0.55)])],
        hit=[place([(src(KD + "zap_%d.ogg" % (1 + i), -2, 0.8, d=0.35), 0), (thump(140, 60, 0.25, 0.08, 0.3) * 0.6, 0)]) for i in range(2)],
        charge=[place([(src(KD + "phaser_up_5.ogg", 0, 0.9), 0), (src(KS + "force_field_002.ogg", -6, 1.3), 0.2)])],
    )
    # Mimic: liquid-metal gloops with a mirror's ring, a chrome splash, a copy-scan's sweep
    P["Mimic"] = dict(
        cast=[place([(src(KS + "slime_00%d.ogg" % i, 0, 1.25 + 0.1 * i), 0), (bell(1568 + 220 * i, 0.8, 0.4, bright=0.8) * 0.35, 0.08)])
              for i in range(2)],
        super=[place([(src(RD + "WaterSplashSlime/splash_12.opus", 0, 0.7), 0.2), (src(KS + "computer_noise_001.ogg", -6, 0.8, d=0.8), 0),
                      (chord([1319, 1760, 2349, 2637], 1.4, 0.9, 0.05) * 0.25, 0.25), (boom(-4, 1.0), 0.25)])],
        hit=[place([(src(KS + "slime_00%d.ogg" % i, -2, 1.5), 0), (src(KI + "impact_metal_light_00%d.ogg" % (1 + i), -4, 1.2), 0)])
             for i in range(2)],
        charge=[place([(src(KD + "phaser_down_2.ogg", -2, 0.7), 0), (src(KS + "computer_noise_002.ogg", -8, 1.0, d=1.0), 0)])],
    )
    # Space (id Pulse): a portal's hollow hum, a black rift's roar, glassy star shards
    P["Space"] = dict(
        cast=[place([(src(OS + "blackhole1.opus", 0, 1.1 + 0.15 * i, d=0.7, fo=0.2), 0), (src(KS + "force_field_00%d.ogg" % (1 + i), -6, 0.8), 0)])
              for i in range(2)],
        super=[place([(src(OS + "blackhole2.opus", 0, 0.8, d=2.4), 0), (boom(0, 0.8), 0.9), (src(KI + "impact_glass_heavy_003.ogg", -4, 0.7), 0.92)])],
        hit=[place([(src(KI + "impact_glass_light_00%d.ogg" % (1 + i), 0, 1.2), 0), (bell(2349 + 300 * i, 0.4, 0.15) * 0.4, 0)])
             for i in range(2)],
        charge=[src(KS + "space_engine_large_001.ogg", 0, 0.9, d=1.2, fo=0.3)],
    )
    # Soul (id Spirit): ghostly moans, a deep moan for the colossus, breathy whooshes
    P["Soul"] = dict(
        cast=[place([(src(GM % (1 + i), 0, 1.2, d=0.8, fo=0.3), 0), (src(sw(20 + i), -6, 1.1), 0)]) for i in range(2)],
        super=[place([(src(GM % 5, 0, 0.75, d=2.0), 0), (boom(-2, 0.9), 0.8),
                      (chord([294, 440, 587], 1.4, 0.9, 0.05, bright=0.5) * 0.3, 0.85)])],
        hit=[place([(src(sw(26 + i), -2, 1.3), 0), (src(GM % (3 + i), -8, 1.5, d=0.3), 0), (bell(988, 0.4, 0.2) * 0.25, 0)])
             for i in range(2)],
        charge=[src(GM % 2, -2, 0.85, d=1.2, fo=0.4)],
    )


def build_paths():
    E = FS + "Electricity/"
    sw = lambda n: FS + "qubodup/Swooshes/swosh-%02d.opus" % n  # noqa: E731

    def boom(g=0, low=1.0):
        return place([(thump(75 * low, 28, 0.9, 0.3, 0.8, 3.0) * db(g), 0),
                      (src(KS + "low_frequency_explosion_000.ogg", g - 3, 0.95), 0)])

    P = {}
    # Volt: electric snaps and zaps
    P["Volt"] = dict(
        cast=[place([(src(E + "hit.opus", 0, 1.1, d=0.5), 0), (src(KS + "laser_retro_00%d.ogg" % i, -6), 0)]) for i in (1, 4)],
        super=[place([(src(E + "powerup.opus", -2, 1.2, d=1.0), 0), (src(E + "killconfirmed.opus", 0, d=1.4), 0.5), (boom(-4), 0.55)])],
        hit=[src(E + "groundhit.opus", 0, 1.0 + 0.12 * i) for i in range(2)],
        charge=[src(E + "charge.opus", 0, 1.2, d=1.0)],
    )
    # Frost: crystal cracks, cold air
    P["Frost"] = dict(
        cast=[place([(src(KI + "impact_glass_light_00%d.ogg" % i, 0, 0.9), 0), (whoosh(0.45, 6000, 1500, 0.2) * 0.5, 0),
                     (bell(2900 + 200 * i, 0.6, 0.2) * 0.25, 0.02)]) for i in (0, 2)],
        super=[place([(whoosh(1.2, 300, 5000, 0.6) * 0.6, 0), (src(KI + "impact_glass_heavy_002.ogg", 0, 0.7), 0.7),
                      (src(RD + "BreakingFalling/bfh1_glass_breaking_06.opus", -2, 0.8), 0.72), (boom(-6, 1.2), 0.7),
                      (chord([1760, 2637, 3520], 1.2, 0.5, 0.05) * 0.2, 0.75)])],
        hit=[place([(src(KI + "impact_glass_medium_00%d.ogg" % i, 0), 0), (src(KI + "impact_glass_light_00%d.ogg" % ((i + 3) % 5), -6, 1.3), 0)])
             for i in (1, 3)],
        charge=[place([(whoosh(1.0, 2000, 7000, 0.8) * 0.5, 0), (src(KI + "impact_glass_light_001.ogg", -6, 1.6), 0.85)])],
    )
    # Fire: roaring whooshes and crackles
    fireloop = FS + "PagDev/fire_loop.opus"
    P["Fire"] = dict(
        cast=[place([(src(FS + "Superpowers/top-down-shooter/flame-thrower.opus", 0, 1.0 - 0.1 * i, peak=0.06, d=0.7, fo=0.25), 0),
                     (src(sw(7 + 9 * i), -4, 0.8, lpf=2500, peak=0.05), 0), (src(fireloop, -8, s=1 + i, d=0.5, fo=0.2), 0)]) for i in range(2)],
        super=[place([(whoosh(0.8, 150, 1800, 0.9) * 0.5, 0), (src(KS + "explosion_crunch_004.ogg", 0, 0.8), 0.7), (boom(-2), 0.7),
                      (src(fireloop, -4, s=3, d=1.6), 0.72)])],
        hit=[place([(src(fireloop, -2, 1.2, s=0.5 + i, d=0.35), 0), (src(KS + "explosion_crunch_00%d.ogg" % i, -8, 1.6, d=0.4), 0)])
             for i in range(2)],
        charge=[place([(src(fireloop, 0, 1.0, s=4, d=1.0), 0), (whoosh(1.0, 200, 900, 0.9) * 0.6, 0)])],
    )
    # Earth: rock cracks and heavy ground
    P["Earth"] = dict(
        cast=[place([(src(KI + "impact_mining_00%d.ogg" % i, 0, 0.85), 0), (thump(100, 40, 0.4, 0.14, 0.4) * 0.6, 0),
                     (src(RD + "BreakingFalling/bfh1_rock_falling_0%d.opus" % (1 + i), -6), 0.05)]) for i in (0, 3)],
        super=[place([(rumble(1.6, 120, 0.4, 0.8) * 0.7, 0), (boom(0, 0.9), 0.6), (src(RD + "BreakingFalling/bfh1_rock_breaking_01.opus", 0, 0.8), 0.6),
                      (src(KI + "impact_mining_004.ogg", -2, 0.7), 0.62)])],
        hit=[place([(src(KI + "impact_mining_00%d.ogg" % i, 0, 1.0), 0), (src(RD + "BreakingFalling/bfh1_rock_hit_01.opus", -4), 0)])
             for i in (1, 2)],
        charge=[rumble(1.0, 160, 0.6, 2.0) * 0.8],
    )
    W = RD + "WaterSplashSlime/"
    P["Tide"] = dict(
        cast=[place([(src(W + "splash_%02d.opus" % n, 0, peak=0.03), 0.02), (src(sw(5), -6, 0.9, lpf=3000, peak=0.04), 0)]) for n in (3, 7)],
        super=[place([(whoosh(0.8, 200, 1500, 0.9) * 0.5, 0), (src(W + "splash_12.opus", 0, 0.7), 0.7), (src(W + "splash_14.opus", -2, 0.8), 0.75),
                      (boom(-6), 0.7)])],
        hit=[src(W + "splash_%02d.opus" % n, 0, 1.15) for n in (1, 9)],
        charge=[place([(src(W + "bubble_0%d.opus" % n, 0, 1.0), 0.25 * k) for k, n in enumerate((1, 2, 3))])],
    )
    P["Blade"] = dict(
        cast=[place([(src(RD + "RPG/blade_0%d.opus" % i, 0), 0), (src(sw(12 + i), -2, 1.3), 0)]) for i in (1, 2)],
        super=[place([(src(sw(41), 0, 1.1), 0)] + [(src(KR + "draw_knife_%d.ogg" % k, -2), 0.25 * k) for k in (1, 2, 3)] +
                     [(src(RD + "RPG/blade_03.opus", 0, 0.8), 0.95), (boom(-8, 1.3), 0.95)])],
        hit=[place([(src(KR + "knife_slice%s.ogg" % ("" if i == 0 else "_2"), 0), 0), (src(KI + "impact_metal_light_00%d.ogg" % i, -8, 1.4), 0)])
             for i in range(2)],
        charge=[place([(src(KR + "draw_knife_1.ogg", 0, 0.8), 0), (bell(3136, 0.6, 0.25) * 0.2, 0.1)])],
    )
    WS = FS + "Superpowers/western-fps-2d/"
    P["Gunslinger"] = dict(
        cast=[place([(src(WS + "gun-%d.opus" % i, 0), 0), (thump(160, 60, 0.15, 0.05, 0.6) * 0.4, 0)]) for i in (1, 3)],
        super=[place([(src(WS + "gun-%d.opus" % (1 + k % 5), -1, 1.0 + 0.03 * k), 0.12 * k) for k in range(6)] + [(boom(-6, 1.2), 0.75)])],
        hit=[src(WS + "impact-%d.opus" % i, 0) for i in (1, 2)],
        charge=[src(WS + "reload.opus", 0)],
    )
    P["Gadgeteer"] = dict(
        cast=[place([(src(KD + "laser_%d.ogg" % i, -2, d=0.5), 0), (src(RD + "WoodMetal/tools_0%d.opus" % (i % 9 + 1), -6), 0)]) for i in (2, 4)],
        super=[place([(src(KD + "power_up_%d.ogg" % k, -4, d=0.4), 0.15 * k) for k in (1, 2, 3)] + [(src(KS + "explosion_crunch_001.ogg", 0), 0.6),
                                                                                              (boom(-6), 0.6)])],
        hit=[place([(src(KI + "impact_tin_medium_00%d.ogg" % i, 0), 0), (src(KF + "click_00%d.wav" % (i + 1), -6), 0)]) for i in (0, 2)],
        charge=[src(KS + "computer_noise_000.ogg", -2, d=1.0)],
    )
    SD = FS + "Owlish/Sound Effects Pack/Scifi/"
    P["Shadow"] = dict(
        cast=[place([(src(sw(13 + 8 * i), 0, 0.7, lpf=1800, peak=0.06), 0), (src(SD + "blackhole%s.opus" % ("" if i == 0 else "1"), -8, 1.2, d=0.6, fo=0.2), 0)])
              for i in range(2)],
        super=[place([(src(SD + "blackhole2.opus", 0, 0.8, d=1.4), 0), (whoosh(1.0, 4000, 120, 0.85) * 0.5, 0), (boom(-3, 0.8), 1.0)])],
        hit=[place([(src(sw(9 + i), 0, 0.75, lpf=2000), 0), (thump(90, 40, 0.25, 0.08, 0.2) * 0.5, 0)]) for i in range(2)],
        charge=[src(FS + "qubodup/Ghost Moans/qubodup-GhostMoan0%d.opus" % 2, -4, 0.8, d=1.0, lpf=2500)],
    )
    P["Titan"] = dict(
        cast=[place([(thump(80, 32, 0.6, 0.2, 0.8, 2.8), 0), (src(KI + "impact_punch_heavy_00%d.ogg" % i, -2, 0.75), 0),
                     (src(KI + "impact_metal_heavy_00%d.ogg" % i, -6, 0.7), 0)]) for i in (0, 2)],
        super=[place([(rumble(1.2, 100, 0.6, 0.7) * 0.6, 0), (boom(0, 0.8), 0.7), (src(KI + "impact_plate_heavy_001.ogg", 0, 0.6), 0.7),
                      (src(RD + "BreakingFalling/bfh1_falling_04.opus", -4), 0.8)])],
        hit=[place([(src(KI + "impact_punch_heavy_00%d.ogg" % i, 0, 0.8), 0), (thump(70, 30, 0.4, 0.14, 0.6, 2.6) * 0.8, 0)])
             for i in (1, 4)],
        charge=[rumble(1.0, 110, 0.8, 2.0)],
    )
    P["Martial"] = dict(
        cast=[place([(src(sw(16 + i), 0, 1.2), 0), (src(sw(19 + i), -4, 1.4), 0.08)]) for i in range(2)],
        super=[place([(src(sw(n), -1, 1.2), 0.1 * k) for k, n in enumerate((5, 14, 16, 19, 21))] +
                     [(src(KI + "impact_punch_heavy_003.ogg", 0, 0.8), 0.55), (boom(-4, 1.1), 0.56)])],
        hit=[place([(src(FS + "Owlish/Sound Effects Pack/Impacts/slap2.opus", 0), 0), (src(KI + "impact_punch_medium_00%d.ogg" % i, -4, 1.1), 0)])
             for i in (1, 3)],
        charge=[place([(whoosh(0.9, 400, 1800, 0.85) * 0.5, 0), (src(KR + "cloth_belt.ogg", -4), 0.7)])],
    )
    P["Juggernaut"] = dict(
        cast=[place([(src(KI + "impact_metal_heavy_00%d.ogg" % i, 0, 0.6), 0), (thump(70, 30, 0.5, 0.18, 0.5, 2.6) * 0.7, 0),
                     (src(KS + "engine_circular_00%d.ogg" % i, -10, 0.7, d=0.5), 0)]) for i in (1, 3)],
        super=[place([(src(KS + "space_engine_large_001.ogg", -2, 0.7, d=1.2), 0), (boom(0, 0.7), 1.0), (src(KI + "impact_metal_heavy_004.ogg", 0, 0.5), 1.0)])],
        hit=[place([(src(RD + "WoodMetal/metal_hit_0%d.opus" % i, 0, 0.7), 0), (thump(80, 34, 0.3, 0.1, 0.4) * 0.6, 0)]) for i in (2, 4)],
        charge=[src(KS + "engine_circular_002.ogg", 0, 0.6, d=1.0)],
    )
    P["Colossus"] = dict(
        cast=[place([(thump(55, 24, 0.9, 0.3, 0.6, 3.0), 0), (src(KS + "low_frequency_explosion_001.ogg", -4, 0.7), 0),
                     (src(KI + "impact_mining_00%d.ogg" % i, -6, 0.6), 0)]) for i in (0, 4)],
        super=[place([(rumble(1.8, 90, 0.8, 1.0), 0), (boom(0, 0.6), 1.0), (src(RD + "BreakingFalling/bfh1_rock_breaking_02.opus", 0, 0.6), 1.0),
                      (src(KS + "low_frequency_explosion_000.ogg", 0, 0.7), 1.02)])],
        hit=[place([(thump(60, 26, 0.5, 0.2, 0.5, 3.0), 0), (src(KI + "impact_soft_heavy_00%d.ogg" % i, 0, 0.7), 0)]) for i in (0, 2)],
        charge=[rumble(1.2, 70, 1.0, 3.0)],
    )
    P["Pulse"] = dict(
        cast=[place([(src(KS + "force_field_00%d.ogg" % i, 0, 0.9, d=0.6), 0), (thump(120, 60, 0.3, 0.1, 0.1) * 0.6, 0)]) for i in (0, 3)],
        super=[place([(src(KD + "phaser_up_5.ogg", -2), 0), (whoosh(0.8, 5000, 200, 0.05) * 0.6, 0.6), (boom(-2), 0.6),
                      (src(KS + "force_field_004.ogg", 0, 0.6), 0.62)])],
        hit=[place([(src(KD + "zap_%d.ogg" % i, -2, 0.7, d=0.35), 0), (thump(150, 70, 0.2, 0.06, 0.1) * 0.5, 0)]) for i in (1, 2)],
        charge=[src(KS + "force_field_001.ogg", 0, 0.7)],
    )
    P["Mind"] = dict(
        cast=[place([(src(KD + "phaser_up_%d.ogg" % i, 0), 0), (bell(740 * (1 + 0.1 * i), 0.8, 0.4, bright=0.6) * 0.3, 0)]) for i in (1, 4)],
        super=[place([(src(SD + "alien effects.opus", 0, d=1.4), 0)] + [(src(KD + "phase_jump_%d.ogg" % k, -4), 0.2 * k) for k in (1, 3)] +
                     [(boom(-6, 1.2), 0.8), (chord([370, 554, 740], 1.4, 0.8, 0.0, bright=0.5) * 0.3, 0.8)])],
        hit=[src(KD + "phase_jump_%d.ogg" % i, 0, d=0.4) for i in (2, 5)],
        charge=[src(KD + "phaser_up_7.ogg", 0)],
    )
    P["Spirit"] = dict(
        cast=[place([(src(FS + "JaggedStone/Magic Spell SFX/magical_1.opus", 0, 1.0 + 0.1 * i, d=0.8), 0),
                     (chord([880 * (1 + 0.06 * i), 1319, 1760], 0.9, 0.5, 0.04) * 0.25, 0)]) for i in range(2)],
        super=[place([(whoosh(1.0, 300, 4000, 0.85) * 0.4, 0), (chord([523, 659, 784, 1047, 1319], 1.6, 0.9, 0.08) * 0.4, 0.4),
                      (boom(-6, 1.1), 0.9), (src(FS + "qubodup/Ghost Moans/qubodup-GhostMoan04.opus", -8, 1.2, d=1.2, lpf=4000), 0.3)])],
        hit=[place([(bell(1175 + 220 * i, 0.5, 0.2) * 0.6, 0), (src(sw(25), -4, 1.4), 0)]) for i in range(2)],
        charge=[place([(chord([659, 988, 1319], 1.0, 0.8, 0.15) * 0.6, 0), (whoosh(1.0, 800, 3000, 0.9) * 0.3, 0)])],
    )
    P["Light"] = dict(
        cast=[place([(src(KS + "laser_large_00%d.ogg" % i, 0, 1.0), 0), (bell(2093 + 300 * i, 0.5, 0.2) * 0.3, 0)]) for i in (0, 2)],
        super=[place([(src(KD + "power_up_%d.ogg" % k, -6), 0.1 * k) for k in (5, 6, 7)] + [(src(KS + "laser_large_004.ogg", 0, 0.7), 0.7),
                                                                                       (boom(-4, 1.2), 0.7),
                                                                                       (chord([1047, 1319, 1568, 2093], 1.4, 0.6, 0.0) * 0.35, 0.72)])],
        hit=[place([(src(KS + "laser_small_00%d.ogg" % i, 0), 0), (bell(2637, 0.35, 0.12) * 0.4, 0)]) for i in (0, 4)],
        charge=[place([(src(KD + "power_up_11.ogg", 0, d=0.9), 0), (whoosh(1.0, 1500, 7000, 0.9) * 0.3, 0)])],
    )
    new_paths(P, boom, sw)
    PATH_CLIPS.update(P)
    targets = dict(cast=-13, super=-9, hit=-14, charge=-16)
    lengths = dict(cast=1.2, super=3.0, hit=0.8, charge=1.2)
    for path, row in P.items():
        for moment, variants in row.items():
            for i, x in enumerate(variants):
                add("Hits", "%s_%s_%d" % (path, moment, i + 1), x, targets[moment], max_len=lengths[moment])
    return list(P)


PATH_CLIPS = {}  # build_paths' recordings, for build_path_moves


def build_path_moves():
    """Every move's own cast and hit on the paths without hand-made move rows (EL 888, Lane B 2026-11-23: "power-cast
    juice and sounds for every path"). art/audio/moves.json (lune run art/audio/moves.luau) lists them. Each move
    takes its path's own recording at its own pitch (a fixed step from its name, so no two moves of a path sound
    alike) under a layer for its shape: bolts zip, beams hum, chains stutter, arcs swish, cones blow, novas thump,
    fields and walls swell, buffs chime, dashes and leaps rush, throws whip. Basics are lighter and shorter. Clips go
    in their own atlas, Moves (<Move>_cast, <Move>_hit), so Hits stays under the upload length."""
    import zlib
    if not PATH_CLIPS:
        build_paths()  # for its recordings only (an --only Moves build leaves Hits as it is)
    moves = json.load(open(os.path.join(HERE, "moves.json")))
    MOVE_LIST[:] = moves
    sw = lambda n: FS + "qubodup/Swooshes/swosh-%02d.opus" % n  # noqa: E731

    def stutter(x, n=4, gap=0.04):
        seg = fade(x[: int(0.05 * SR)], 0.001, 0.01)
        return place([(seg, k * (gap + 0.015)) for k in range(n)] + [(x, n * (gap + 0.015))])

    def layer(shape, h):
        if shape == "bolt":
            return whoosh(0.22, 2400 + 600 * h, 700, 0.25) * 0.45
        if shape == "line":
            return place([(whoosh(0.55, 500, 4200, 0.6) * 0.4, 0), (bell(220 + 110 * h, 0.5, 0.3, partials=((1, 1), (2.0, 0.3))) * 0.25, 0)])
        if shape == "chain":
            return stutter(whoosh(0.25, 3000, 900, 0.2) * 0.5, 3 + h)
        if shape == "arc":
            return src(sw(1 + h % 8), -2, 1.0 + 0.08 * h, d=0.5)
        if shape == "cone":
            return whoosh(0.6, 260, 2600, 0.45) * 0.55
        if shape == "nova":
            return place([(thump(80 - 6 * h, 32, 0.5, 0.2, 0.6, 2.5) * 0.8, 0), (whoosh(0.5, 200, 1800, 0.15) * 0.35, 0)])
        if shape in ("field", "place", "wall", "ramp"):
            return place([(whoosh(0.7, 150, 900, 0.85) * 0.4, 0), (bell(110 * (2 + h % 3), 0.7, 0.5, partials=((1, 1), (1.5, 0.3))) * 0.25, 0.25)])
        if shape == "buff":
            base = (330, 392, 440, 494)[h % 4]
            return chord([base, base * 1.25, base * 1.5], 0.7, 0.45, 0.06) * 0.25
        if shape in ("dash", "leap", "launch", "ride"):
            return whoosh(0.42, 220, 3200, 0.75) * 0.6
        if shape == "throw":
            return place([(src(sw(2 + h % 6), -2, 1.2, d=0.4), 0), (thump(140, 60, 0.2, 0.08, 0.5) * 0.4, 0.2)])
        return whoosh(0.3, 600, 2000, 0.4) * 0.4

    def hit_tail(shape, h):
        if shape in ("nova", "launch", "leap"):
            return thump(70, 30, 0.4, 0.16, 0.5, 2.5) * 0.6
        if shape == "chain":
            return stutter(whoosh(0.12, 3000, 1200, 0.2) * 0.4, 2)
        if shape in ("arc", "dash"):
            return src(KI + "impact_punch_medium_00%d.ogg" % (h % 5), -6, 1.0 + 0.05 * h)
        return None

    for m in moves:
        row = PATH_CLIPS.get(m["set"])
        if not row:
            continue
        h = zlib.crc32(m["id"].encode()) % 9
        semis = (-4, -3, -2, -1, 1, 2, 3, 4, 5)[h]
        r = 2 ** (semis / 12)
        basic = m["slot"] == "basic"
        cast = rate(pick(row["cast"], h), r)
        x = place([(cast * (0.8 if basic else 1.0), 0), (layer(m["shape"], h) * (0.7 if basic else 1.0), 0)])
        add("Moves", "%s_cast" % m["id"], x, -15 if basic else -13, max_len=0.6 if basic else 1.0)
        hit = rate(pick(row["hit"], h + 1), 2 ** (-semis / 24))
        t = hit_tail(m["shape"], h)
        y = hit if t is None else place([(hit, 0), (t, 0.01)])
        add("Moves", "%s_hit" % m["id"], y, -15 if basic else -14, max_len=0.6)
        for k in (-2, -1):  # spiky splashes and cracks overshoot in the ogg: keep peaks at 0.8
            name, z, lp_ = ATLASES["Moves"][k]
            ATLASES["Moves"][k] = (name, z * min(1.0, 0.8 / (np.max(np.abs(z)) + 1e-9)), lp_)
    return [m["id"] for m in moves]


MOVE_LIST = []


def write_move_sounds():
    """src/config/MoveSounds.luau: which moves build_path_moves recorded, and their path (Config.Audio gives each a
    row from its path's row with its own clips)."""
    L = ["-- MoveSounds: GENERATED by art/audio/build.py (do not edit by hand; EL 888, Lane B 2026-11-23). The moves with",
         "-- their own cast and hit recordings from build_path_moves (the Moves atlas, <Move>_cast and <Move>_hit) and their",
         "-- path: Config.Audio gives each a row in Audio.moves copied from its path's cast and hit rows, playing its own clips.",
         "", "return {", "\tmoves = {"]
    for m in sorted(MOVE_LIST, key=lambda m: m["id"]):
        L.append("\t\t%s = \"%s\"," % (m["id"], m["set"]))
    L += ["\t},", "}"]
    open(os.path.join(REPO, "src", "config", "MoveSounds.luau"), "w").write("\n".join(L) + "\n")


# ---------------------------------------------------------------------------------------------------------
# World: moving, breaking, the living city
# ---------------------------------------------------------------------------------------------------------
def build_world():
    sw = lambda n: FS + "qubodup/Swooshes/swosh-%02d.opus" % n  # noqa: E731
    for i in range(2):  # leap: the take-off push and the rush of air
        add("World", "leap_%d" % (i + 1), place([(thump(110, 55, 0.25, 0.08, 0.3) * 0.6, 0), (src(KI + "footstep_concrete_00%d.ogg" % i, -4, 0.7), 0),
                                                 (src(sw((37, 24)[i]), 0, 0.9, peak=0.08), 0.02), (whoosh(0.6, 300, 1800, 0.35) * 0.4, 0.02)]), -12)
    for i in range(3):  # land: a heavy thud, the body and grit
        add("World", "land_%d" % (i + 1), place([(thump(85, 34, 0.55, 0.18, 0.6, 2.8), 0), (src(KI + "impact_soft_heavy_00%d.ogg" % i, 0, 0.85), 0),
                                                 (src(KI + "impact_mining_00%d.ogg" % (i + 1), -8, 0.9, lpf=5000), 0.01),
                                                 (src(RD + "BreakingFalling/bfh1_rock_falling_0%d.opus" % (5 + i), -14), 0.06)]), -9)
    add("World", "glide", place([(whoosh(1.2, 250, 900, 0.4, kind="pink") * 0.7, 0), (src(sw(23), -6, 0.8, d=1.2, lpf=2500), 0)]), -16)
    for i in range(2):  # boost: thruster burst and a big whoosh
        add("World", "boost_%d" % (i + 1), place([(src(KS + "thruster_fire_00%d.ogg" % (1 + i), -2, 0.9, d=0.9, fo=0.4), 0),
                                                  (src(sw(32 - i), 0, 0.8, peak=0.1), 0), (thump(120, 60, 0.3, 0.1, 0.3) * 0.5, 0)]), -11)
    for i in range(2):  # sonicBoom: crossing the top speed: a crack, a double boom, the air tearing
        add("World", "sonicBoom_%d" % (i + 1), place([
            (dsp.hp(dsp.noise(0.02), 2000) * dsp.env_exp(int(0.02 * SR), 0.004), 0),
            (thump(70, 28, 1.0, 0.3, 1.0, 3.2), 0), (thump(60, 26, 0.9, 0.3, 0.5, 3.0) * 0.8, 0.09),
            (src(KS + "low_frequency_explosion_00%d.ogg" % i, -3, 1.1), 0),
            (whoosh(1.2, 2500, 200, 0.05) * 0.5, 0.01),
        ]), -7, max_len=2.6)
    add("World", "dash", place([(src(sw(14), 0, 1.1), 0), (whoosh(0.3, 800, 4000, 0.4) * 0.4, 0)]), -13)
    # Gale (2026-11-23, the missions lane's season 2 wind path, the Elemental's tenth; were PLACEHOLDER SOUND rows at
    # new pitches): all air, no recordings: band-passed wind swept and swirled, low pressure thumps. One clip per
    # move's moment, Gale<Move>_<moment> (Config.Audio rows point at them by `clip`)
    wg = np.random.default_rng(1123)

    def swirl(dur, f0, f1, rate, depth=0.7, kind="pink"):
        x = whoosh(dur, f0, f1, 0.5, kind=kind)
        tt = np.arange(len(x)) / SR
        return x * (1 - depth + depth * (0.5 + 0.5 * np.sin(2 * np.pi * rate * tt + wg.uniform(0, 6))))

    def airslap(g=1.0):
        burst = dsp.bp(dsp.noise(0.18, "pink"), 300, 5000) * dsp.env_exp(int(0.18 * SR), 0.03)
        return place([(burst * g, 0), (thump(95, 45, 0.3, 0.1, 0.3) * 0.6 * g, 0)])

    GALE = {
        "GustDart": dict(cast=place([(whoosh(0.35, 600, 6000, 0.7) * 0.9, 0), (whoosh(0.2, 2000, 8000, 0.8) * 0.3, 0.1)]),
                         hit=airslap()),
        "JetStream": dict(cast=place([(swirl(1.4, 300, 2200, 3.0, 0.35), 0), (rumble(1.4, 160, 0.1, 1.0) * 0.4, 0)]),
                          hit=airslap(0.8)),
        "Cyclone": dict(cast=place([(swirl(2.2, 400, 1800, 6.0, 0.8), 0), (swirl(2.2, 1200, 3500, 4.5, 0.6) * 0.4, 0.1),
                                    (rumble(2.2, 120, 0.2, 1.4) * 0.5, 0)]),
                        hit=place([(airslap(0.9), 0), (whoosh(0.4, 3000, 800, 0.2) * 0.4, 0.03)])),
        "Updraft": dict(cast=place([(thump(80, 40, 0.4, 0.12, 0.4) * 0.6, 0), (whoosh(0.9, 200, 3200, 0.75) * 0.9, 0)]),
                        hit=airslap(0.8)),
        "PressureWall": dict(cast=place([(thump(60, 28, 0.8, 0.3, 0.6, 2.6) * 0.9, 0), (whoosh(1.0, 900, 700, 0.15, q=0.8) * 0.6, 0.02)]),
                             hit=place([(thump(70, 32, 0.5, 0.15, 0.3), 0), (airslap(0.6), 0)])),
        "Vacuum": dict(cast=place([(fade(whoosh(0.8, 4500, 250, 0.9), 0.3, 0.02) * 0.9, 0), (thump(110, 50, 0.25, 0.06, 0.2) * 0.7, 0.78)]),
                       hit=place([(thump(90, 40, 0.3, 0.08, 0.2), 0), (whoosh(0.3, 3000, 300, 0.3) * 0.5, 0)])),
        "Tailwind": dict(cast=place([(whoosh(0.9, 500, 4000, 0.6) * 0.6, 0), (bell(1568, 0.8, 0.5, bright=0.8) * 0.25, 0.25),
                                     (bell(2093, 0.7, 0.4, bright=0.8) * 0.2, 0.4)])),
        "Tornado": dict(super=place([(swirl(3.2, 200, 1500, 2.5, 0.6), 0), (swirl(3.2, 800, 3000, 7.0, 0.7) * 0.5, 0.3),
                                     (rumble(3.4, 110, 0.4, 2.0) * 0.8, 0), (thump(50, 22, 1.2, 0.5, 0.8, 3.0) * 0.8, 0.2)]),
                        hit=place([(airslap(1.0), 0), (rumble(0.8, 140, 0.02, 0.4) * 0.5, 0)])),
    }
    gt = dict(cast=-13, super=-9, hit=-14)
    gl = dict(cast=2.4, super=3.6, hit=0.8)
    for move, row in GALE.items():
        for moment, x in row.items():
            add("World", "Gale%s_%s" % (move, moment), x, gt[moment], max_len=gl[moment])
    for i in range(3):  # the path's own hit (Config.Audio.paths Gale hit, 3 variants): an air punch, each its own
        add("World", "GaleHit_%d" % (i + 1), place([(airslap((1.0, 0.9, 1.1)[i]), 0),
                                                    (whoosh(0.25, (2500, 3200, 2000)[i], (600, 900, 500)[i], 0.15) * 0.45, 0.02)]),
            -14, max_len=0.7)
    # thunder (EL 858, 2026-11-23: lightning now lights the city; was the collapse rumble pitched down): a far roll
    # (no crack, dark, long, lumpy) and a near clap (a sharp tearing crack, a boom, then the roll), 2 of each
    tg = np.random.default_rng(858)

    def roll(dur, cut, bumps):
        n = int(dur * SR)
        x = lp(dsp.noise(dur, "brown"), cut, 4)
        env = np.zeros(n)
        tt = np.arange(n) / SR
        for _ in range(bumps):
            c, w, a = tg.uniform(0.1, dur * 0.7), tg.uniform(0.25, 0.9), tg.uniform(0.4, 1.0)
            env += a * np.exp(-((tt - c) / w) ** 2)
        env = env / max(env.max(), 1e-6) * np.minimum(1, tt / 0.08) * np.exp(-tt / (dur * 0.45))
        return x * env

    for i in range(2):
        add("World", "thunderFar_%d" % (i + 1), reverb(place([(roll(5.5, 220 + 60 * i, 6), 0), (thump(45, 22, 1.4, 0.6, 0.8, 2.4) * 0.5, 0.1)]),
                                                         2.2, 0.35, lowcut=1200), -14, max_len=6.5)
        crack = dsp.hp(dsp.noise(0.25), 1800) * dsp.env_exp(int(0.25 * SR), 0.05)
        tear = lp(dsp.noise(0.6, "pink"), 4000) * dsp.env_exp(int(0.6 * SR), 0.15)
        add("World", "thunderNear_%d" % (i + 1), reverb(place([(crack, 0), (tear * 0.6, 0.01), (thump(55, 24, 1.2, 0.4, 1.0, 3.0), 0.02),
                                                              (src(KS + "low_frequency_explosion_00%d.ogg" % i, -4, 0.6), 0.03),
                                                              (roll(5.0, 300, 7) * 0.9, 0.25)]), 2.0, 0.3, lowcut=2500), -8, max_len=6.0)
    # the original eleven paths' supers, each its own recording (2026-11-23, EL 888, handed over by the missions lane;
    # were other clips pitched down, PLACEHOLDER SOUND): Config.Audio.moves[<super>].super plays "S_<super>"
    B = RD + "Bang/"

    def swell(dur, lo, hi, kind="pink"):
        n = int(dur * SR)
        return dsp.bp(dsp.noise(dur, kind), lo, hi) * (np.arange(n) / n) ** 2

    def boom(g=0.0):
        return place([(thump(55, 22, 1.3, 0.45, 1.0, 3.0), 0), (src(KS + "low_frequency_explosion_001.ogg", -2 + g, 0.8), 0)])

    sup = {}
    crack = dsp.hp(dsp.noise(0.25), 1800) * dsp.env_exp(int(0.25 * SR), 0.05)
    sup["ThunderDrop"] = reverb(place([(swell(0.8, 200, 2000) * 0.5, 0), (crack, 0.8), (boom(), 0.8),
                                       (src(KS + "laser_large_001.ogg", -6, 0.5), 0.78), (roll(3.5, 260, 5) * 0.9, 1.0)]), 1.8, 0.3)
    sup["BlizzardDome"] = reverb(place([(swell(0.9, 2000, 9000, "white") * 0.4, 0)]
                                       + [(src(KI + "impact_glass_light_00%d.ogg" % (k % 5), -10, 0.8 + 0.1 * k), 0.08 * k) for k in range(10)]
                                       + [(src(RD + "BreakingFalling/bfh1_glass_breaking_04.opus", 0, 0.8), 0.9), (boom(-2), 0.9),
                                          (bell(1568, 1.6, 0.6) * 0.3, 0.92), (bell(2349, 1.6, 0.6) * 0.25, 0.95)]), 1.6, 0.35)
    sup["Sunfall"] = reverb(place([(swell(1.0, 150, 1500, "brown") * 0.8, 0), (src(KS + "thruster_fire_001.ogg", 0, 0.6, d=1.6, fo=0.5), 0.2),
                                   (boom(1), 1.0), (src(B + "cannon_02.opus", -2, 0.7), 1.0),
                                   (dsp.bp(dsp.noise(1.5), 800, 5000) * dsp.env_exp(int(1.5 * SR), 0.5) * 0.4, 1.05)]), 1.4, 0.3)
    sup["Overgrowth"] = place([(rumble(2.4, 120, 0.3, 1.2), 0), (src(RD + "WoodMetal/wood_cracking_01.opus", -2, 0.7), 0.1),
                               (src(RD + "BreakingFalling/bfh1_rock_breaking_02.opus", 0, 0.7), 0.5), (boom(), 0.55),
                               (src(RD + "BreakingFalling/bfh1_rock_falling_03.opus", -4, 0.8), 0.8),
                               (src(RD + "WoodMetal/wood_cracking_02.opus", -6, 0.9), 1.0)])
    sup["Tsunami"] = reverb(place([(swell(1.4, 200, 3000) * 0.7, 0), (src(RD + "WaterSplashSlime/loop_water_03.opus", -4, 0.7, d=1.5, fo=0.4), 0),
                                   (src(RD + "WaterSplashSlime/splash_09.opus", 0, 0.6), 1.3), (src(RD + "WaterSplashSlime/splash_12.opus", -2, 0.55), 1.35),
                                   (boom(-3), 1.3), (lp(dsp.noise(1.8, "pink"), 2500) * dsp.env_exp(int(1.8 * SR), 0.6) * 0.5, 1.4)]), 1.2, 0.25)
    n = int(1.1 * SR)
    tt = np.arange(n) / SR
    whistle = np.sin(2 * np.pi * np.cumsum(2400 - 1700 * (tt / 1.1)) / SR) * (tt / 1.1) * 0.25
    sup["MeteorLeap"] = place([(whistle, 0), (swell(1.1, 300, 3000) * 0.5, 0), (boom(2), 1.1), (src(B + "cannon_04.opus", 0, 0.6), 1.1),
                               (src(RD + "BreakingFalling/bfh1_rock_falling_02.opus", -4, 0.8), 1.3), (rumble(2.0, 110, 0.05, 1.0) * 0.8, 1.1)])
    sup["HeavenfallBeam"] = reverb(place([(chord([523, 659, 784, 1047], 1.6, 0.9, 0.08) * 0.35, 0), (swell(1.1, 1500, 8000, "white") * 0.3, 0),
                                          (src(KS + "laser_large_004.ogg", 0, 0.55, d=1.4, fo=0.5), 1.0), (boom(), 1.05),
                                          (bell(2093, 1.8, 0.7) * 0.3, 1.05)]), 2.0, 0.35)
    sup["SiegeMode"] = place([(src(KI + "impact_metal_heavy_00%d.ogg" % k, -2, 0.6), 0.28 * k) for k in range(3)]
                             + [(src(KS + "force_field_000.ogg", -8, 0.6, d=0.8, fo=0.3), 0.2), (dsp.bp(dsp.noise(0.5), 3000, 9000) * dsp.env_exp(int(0.5 * SR), 0.2) * 0.4, 0.84),
                                (boom(), 0.86), (src(RD + "WoodMetal/metal_sheet_06.opus", -4, 0.6), 0.9)])
    m = int(1.2 * SR)
    tm = np.arange(m) / SR
    warble = np.sin(2 * np.pi * (220 + 60 * np.sin(2 * np.pi * 6 * tm)) * tm) * (tm / 1.2) ** 1.5 * 0.4
    sup["PsychicStorm"] = reverb(place([(warble, 0), (swell(1.2, 400, 4000) * 0.4, 0), (boom(-2), 1.2),
                                        (bell(1245, 1.4, 0.5) * 0.3, 1.2), (bell(1661, 1.4, 0.5) * 0.25, 1.25), (roll(2.5, 400, 4) * 0.5, 1.3)]), 2.2, 0.4)
    sup["Dawnburst"] = reverb(place([(chord([392, 494, 587, 784], 1.6, 0.9, 0.1) * 0.35, 0), (swell(1.0, 2000, 9000, "white") * 0.25, 0.2),
                                     (boom(-2), 1.1), (bell(1568, 1.8, 0.7) * 0.35, 1.1), (bell(2349, 1.8, 0.7) * 0.3, 1.18), (bell(3136, 1.8, 0.7) * 0.25, 1.26)]), 2.0, 0.4)
    sup["HeavenSplitter"] = reverb(place([(swell(0.7, 1000, 6000) * 0.4, 0), (whoosh(0.6, 400, 6000, 0.7), 0.4),
                                          (src(RD + "WoodMetal/metal_hit_05.opus", 0, 0.8), 0.8), (bell(3520, 2.0, 0.8) * 0.3, 0.8),
                                          (crack * 0.8, 0.8), (boom(-1), 0.82), (lp(dsp.noise(1.2, "pink"), 3000) * dsp.env_exp(int(1.2 * SR), 0.4) * 0.4, 0.85)]), 1.8, 0.3)
    for name, y in sup.items():
        add("World", "S_" + name, y, -7, max_len=4.5)
    # cinematic movement (EL 842 and 849-852, 2026-11-23, the missions lane's asks): a close pass by a building at
    # speed (a short doppler whoosh-by, 3 variants), the superhero landing from a big fall (a heavy ground thump,
    # rumble and grit, longer than land_) and a skill's wind-up (a rising suck-in of air before the cast)
    for i in range(3):
        add("World", "passWhoosh_%d" % (i + 1), place([(whoosh(0.4, (700, 900, 600)[i], (3200, 4200, 2600)[i], 0.55) * 0.8, 0),
                                                       (src(sw((12, 17, 21)[i]), -4, (1.3, 1.45, 1.2)[i], d=0.4, fo=0.12), 0.03)]), -12)
    add("World", "superLand", place([(thump(60, 24, 1.2, 0.4, 1.0, 3.4), 0), (thump(95, 40, 0.5, 0.15, 0.4, 2.6) * 0.7, 0),
                                     (src(KS + "explosion_crunch_002.ogg", -4, 0.7), 0), (src(KI + "impact_mining_002.ogg", -2, 0.6), 0.01),
                                     (rumble(1.6, 90, 0.05, 1.2) * 0.5, 0.05),
                                     (reverb(src(RD + "BreakingFalling/bfh1_rock_falling_06.opus", -10), 1.2, 0.35), 0.12)]), -6, max_len=2.6)
    add("World", "castCharge", place([(fade(whoosh(0.45, 200, 2600, 0.95), 0.08, 0.02) * 0.8, 0),
                                      (fade(dsp.sweep_sine(0.45, 180, 520, 1.0), 0.15, 0.03) * 0.25, 0)]), -13)
    for i in range(2):  # pound: the ground pound slam (dive whoosh into a crater boom)
        add("World", "pound_%d" % (i + 1), place([(thump(70, 26, 1.0, 0.32, 1.0, 3.2), 0), (src(KS + "explosion_crunch_00%d.ogg" % (4 - i), -2, 0.8), 0),
                                                  (src(KI + "impact_mining_00%d.ogg" % i, -2, 0.7), 0),
                                                  (reverb(src(RD + "BreakingFalling/bfh1_rock_breaking_0%d.opus" % (1 + i), -8), 1.0, 0.4), 0.05)]),
            -7, max_len=2.5)
    add("World", "bounce", place([(src(RD + "SFX100/spring_0%d.opus" % 3, 0), 0), (thump(160, 80, 0.2, 0.07, 0.2) * 0.5, 0),
                                  (src(sw(19), -4, 1.2), 0.03)]), -12)
    add("World", "splash", place([(src(RD + "WaterSplashSlime/splash_13.opus", 0), 0), (src(RD + "WaterSplashSlime/splash_05.opus", -4, 0.8), 0.05),
                                  (thump(90, 40, 0.3, 0.1, 0.1) * 0.4, 0)]), -11)
    for i in range(2):
        add("World", "swingShoot_%d" % (i + 1), place([(src(sw(9 + i), 0, 1.6), 0), (src(KU + "click%d.wav" % (2 + i), -6, 0.8), 0),
                                                       (whoosh(0.18, 3000, 7000, 0.3) * 0.3, 0)]), -14)
    for i in range(2):
        add("World", "swingRelease_%d" % (i + 1), place([(src(sw((24, 30)[i]), 0, 0.95, peak=0.05), 0), (whoosh(0.7, 400, 2200, 0.4) * 0.35, 0)]), -12)
    add("World", "swingMiss", place([(src(KF + "back_002.wav", 0, 0.8), 0), (src(sw(2), -6, 0.8), 0)]), -16)
    for i in range(2):
        add("World", "styleBurst_%d" % (i + 1), place([(src(sw((30, 40)[i]), 0, 1.0, peak=0.06), 0), (src(KD + "power_up_%d.ogg" % (8 + i), -8, d=0.5), 0.05)]), -12)
    add("World", "fastTravel", place([(whoosh(1.4, 200, 5000, 0.7) * 0.7, 0), (src(KD + "phaser_up_6.ogg", -6), 0.2), (src(sw(23), -4, d=1.6), 0)]), -12)
    add("World", "respawn", place([(src(KD + "power_up_2.ogg", -2), 0), (chord([523, 784, 1047], 1.0, 0.6, 0.1) * 0.3, 0.1),
                                   (src(KS + "force_field_002.ogg", -8, 1.1), 0)]), -13)
    add("World", "revive", place([(chord([392, 523, 659, 784, 1047], 1.2, 0.7, 0.07) * 0.6, 0), (src(KD + "power_up_5.ogg", -6), 0)]), -12)
    add("World", "moveTrain", place([(whoosh(0.9, 300, 3500, 0.85) * 0.6, 0), (chord([784, 1175, 1568], 0.8, 0.4, 0.05) * 0.35, 0.7)]), -12)
    for i in range(2):  # collapse: a building going down: groan, a deep rumble, cracking, the long debris rain
        add("World", "collapse_%d" % (i + 1), place([
            (src(RD + "WoodMetal/wood_cracking_0%d.opus" % (1 + i), -6, 0.6, lpf=2500), 0),
            (rumble(4.5, 110, 0.4, 2.0) * 0.9, 0.1),
            (thump(55, 24, 1.4, 0.5, 0.5, 3.0), 0.35),
            (src(KS + "low_frequency_explosion_000.ogg", -2, 0.75), 0.35),
            (src(RD + "BreakingFalling/bfh1_breaking_0%d.opus" % (1 + i), -2, 0.7), 0.4),
            (src(RD + "BreakingFalling/bfh1_rock_breaking_0%d.opus" % (2 + i), -4, 0.75), 0.9),
            (src(RD + "BreakingFalling/bfh1_glass_falling_0%d.opus" % (1 + i), -8), 1.2),
            (reverb(src(RD + "BreakingFalling/bfh1_rock_falling_0%d.opus" % (1 + 2 * i), -6, 0.8), 1.6, 0.5), 1.6),
            (reverb(src(RD + "BreakingFalling/bfh1_falling_0%d.opus" % (4 + i), -6, 0.8), 1.6, 0.5), 2.2),
        ]), -7, max_len=5.5)
    for i in range(2):  # crater: a crunch into the ground
        add("World", "crater_%d" % (i + 1), place([(thump(75, 28, 0.8, 0.25, 0.8, 3.0), 0), (src(KI + "impact_mining_00%d.ogg" % (2 + i), 0, 0.75), 0),
                                                   (src(RD + "BreakingFalling/bfh1_rock_breaking_03.opus", -4), 0.03),
                                                   (src(RD + "BreakingFalling/bfh1_rock_falling_0%d.opus" % (8 + i), -8), 0.2)]), -8)
    for i in range(3):  # wallSmash: crashing through a wall: crunch, boom, glass and chunks
        add("World", "wallSmash_%d" % (i + 1), place([(thump(80, 30, 0.8, 0.25, 0.9, 3.0), 0), (src(KI + "impact_plate_heavy_00%d.ogg" % (2 + i), 0, 0.75), 0),
                                                      (src(RD + "BreakingFalling/bfh1_breaking_0%d.opus" % (1 + i), -1), 0.01),
                                                      (src(RD + "BreakingFalling/bfh1_glass_breaking_0%d.opus" % (2 + i), -8), 0.04),
                                                      (src(RD + "BreakingFalling/bfh1_rock_falling_0%d.opus" % (3 + i), -6), 0.25)]), -7)
    for i in range(2):  # vehicleFlip: a car going over: metal whomp and rattle
        add("World", "vehicleFlip_%d" % (i + 1), place([(thump(90, 36, 0.6, 0.2, 0.6, 2.6) * 0.8, 0), (src(KI + "impact_metal_heavy_00%d.ogg" % (1 + i), 0, 0.6), 0),
                                                        (src(RD + "WoodMetal/metal_sheet_0%d.opus" % (2 + i), -4, 0.8), 0.05),
                                                        (src(KI + "impact_glass_light_00%d.ogg" % i, -10), 0.08)]), -9)
    # the living city (Config.Life.sounds)
    for i in range(2):  # honk: a cartoon car horn (two detuned square tones through a speaker band)
        f = (392, 349)[i]
        h = place([(horn(f, 0.32, "square", 3200, detune=0.002, a=0.01, r=0.06), 0), (horn(f * 1.26, 0.32, "square", 3200, detune=0.002, a=0.01, r=0.06) * 0.8, 0)])
        h = dsp.bp(h, 300, 3500)
        add("World", "honk_%d" % (i + 1), place([(h, 0), (h * 0.9, 0.42)]) if i == 0 else h, -15)
    flap = place([(dsp.bp(dsp.noise(0.04), 600, 4000) * dsp.env_exp(int(0.04 * SR), 0.012), k * 0.055 + 0.004 * ((k * 7) % 3)) for k in range(12)])
    add("World", "flutter", flap * np.linspace(1, 0.4, len(flap)), -16)
    add("World", "spray", place([(src(RD + "WaterSplashSlime/loop_water_02.opus", 0, d=1.5, fo=0.5), 0), (whoosh(1.5, 3000, 2000, 0.1) * 0.4, 0)]), -16)
    for i in range(2):
        add("World", "cans_%d" % (i + 1), place([(src(KI + "impact_tin_medium_00%d.ogg" % (2 * i + k % 2), -2, 1.0 + 0.1 * k), 0.07 * k + 0.02 * i) for k in range(4)]), -14)
    add("World", "pop", place([(src(KI + "impact_plate_medium_002.ogg", 0), 0), (thump(140, 60, 0.25, 0.08, 0.5) * 0.6, 0),
                               (src(RD + "WoodMetal/metal_hit_03.opus", -6), 0.02)]), -12)
    n = int(1.2 * SR)
    t = np.arange(n) / SR
    buzz = sum(np.sin(2 * np.pi * f * t * (1 + 0.01 * np.sin(2 * np.pi * 3 * t))) / (k + 1) for k, f in enumerate((180, 360, 540, 720)))
    buzz = dsp.bp(buzz + 0.3 * dsp.noise(1.2), 150, 3000) * dsp.adsr(n, 0.2, 0.1, 1, 0.3)
    add("World", "drone", buzz, -20)
    # lore, collectables and the rest of the world one-shots
    add("World", "collectNear", bell(2349, 0.6, 0.25) * 0.8, -22)
    add("World", "loreNear", place([(bell(1568, 0.8, 0.35) * 0.6, 0), (bell(2093, 0.7, 0.3) * 0.4, 0.12)]), -22)
    # (gaps51, Everything Left 370, 371, 233) the last rows that borrowed other clips get their own
    for i in range(2):  # robotSwing: a robot's melee blow: a servo whir into the swoosh, a faint metal tick
        n = int(0.28 * SR)
        t = np.arange(n) / SR
        f = 380 + 900 * (t / 0.28) ** 0.7 * (1 + 0.15 * i)
        servo = dsp.bp(np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * 0.5, 300, 3000) * dsp.adsr(n, 0.02, 0.05, 0.7, 0.1)
        add("World", "robotSwing_%d" % (i + 1), place([(servo * 0.5, 0), (src(sw((5, 12)[i]), 0, 1.15), 0.05),
                                                       (src(KI + "impact_metal_light_00%d.ogg" % (1 + i), -12, 1.3), 0.02)]), -14)
    # (2026-11-23, Everything Left 839: "game just isnt satisfying to play") your killing blow flings the robot
    # (EnemyRenderer.fling): robotLaunch as it leaves (a metal whomp into a tearing whoosh), robotCrash where it
    # comes down (a heavy metal slam, a body thud, then scrap and bolts clattering out)
    for i in range(2):
        add("World", "robotLaunch_%d" % (i + 1), place([(thump(100, 40, 0.4, 0.12, 0.6, 2.6) * 0.8, 0),
                                                        (src(KI + "impact_metal_heavy_00%d.ogg" % (3 + i), -2, 0.85), 0),
                                                        (src(sw((19, 28)[i]), -2, 0.95, peak=0.1), 0.03),
                                                        (whoosh(0.5, 400, 2600, 0.3) * 0.35, 0.03)]), -10)
    for i in range(3):
        add("World", "robotCrash_%d" % (i + 1), place([(thump(70, 28, 0.9, 0.25, 0.9, 3.0), 0),
                                                       (src(KI + "impact_metal_heavy_00%d.ogg" % i, 0, 0.7), 0),
                                                       (src(RD + "WoodMetal/metal_sheet_0%d.opus" % (1 + i), -4, 0.9), 0.02),
                                                       (src(KI + "impact_plate_heavy_00%d.ogg" % (i + 1), -6, 0.8), 0.04)]
                                                      + [(src(KI + "impact_metal_light_00%d.ogg" % ((k + i) % 5), -10 - 2 * k, 1.1 + 0.08 * k), 0.12 + 0.07 * k + 0.02 * i) for k in range(5)]), -8)
    # heat vision and frost breath (2026-11-23, Everything Left 884, nate: "add a heat ray vision ... and a frost breath"):
    # recorded ahead of the powers (the missions lane wires the rows): the beam's held hum and sizzle, its start, the
    # scorch where it lands; the breath's held icy rush, its start, a robot freezing solid and the ice shattering
    n = int(2.0 * SR)
    t = np.arange(n) / SR
    trem = 1 + 0.18 * np.sin(2 * np.pi * 8 * t)  # 2 s: 16 whole wobbles, so the loop is seamless
    hum = sum(np.sin(2 * np.pi * f * t) / (k + 1) for k, f in enumerate((110, 220, 330, 440, 660, 880))) * trem
    pops = dsp.hp(dsp.noise(2.0), 2500) * (np.random.default_rng(7).random(n) < 0.004) * 6
    sizzle = dsp.bp(dsp.noise(2.0), 3000, 9000) * 0.35 + dsp.lp(pops, 9000)
    loop_clip("World", "heatBeam", place([(sat(hum * 0.5, 2.5), 0), (sizzle, 0),
                                          (src(KS + "laser_large_002.ogg", -8, 0.5, d=2.0, fo=0.4), 0)]), -14)
    for i in range(2):
        add("World", "heatBeamStart_%d" % (i + 1), place([(src(KS + "laser_large_00%d.ogg" % (3 + i), 0, 0.7), 0),
                                                          (thump(160, 60, 0.3, 0.1, 0.6, 2.4) * 0.6, 0),
                                                          (whoosh(0.4, 3000, 600, 0.1) * 0.4, 0)]), -10)
    for i in range(2):
        add("World", "heatScorch_%d" % (i + 1), place([(src(KS + "explosion_crunch_00%d.ogg" % (1 + i), -4, 1.2), 0),
                                                       (dsp.bp(dsp.noise(0.8), 2500, 8000) * dsp.env_exp(int(0.8 * SR), 0.25) * 0.5, 0.02)]), -12)
    n = int(2.0 * SR)
    t = np.arange(n) / SR
    rush = dsp.bp(dsp.noise(2.0, "pink"), 700, 6000) * (0.85 + 0.15 * np.sin(2 * np.pi * 1.5 * t))
    rng = np.random.default_rng(11)
    glints = np.zeros(n)
    for k in range(14):
        b = bell(2600 + 1600 * rng.random(), 0.25, 0.08) * 0.12
        at = int(rng.random() * (n - len(b)))
        glints[at:at + len(b)] += b
    loop_clip("World", "frostBreath", place([(rush, 0), (glints, 0)]), -15)
    for i in range(2):
        add("World", "frostBreathStart_%d" % (i + 1), place([(whoosh(0.7, 600, 5000, 0.25), 0),
                                                             (src(KS + "force_field_00%d.ogg" % (2 + i), -6, 1.3, d=0.7, fo=0.3), 0.05),
                                                             (bell(2349 + 200 * i, 0.6, 0.2) * 0.25, 0.1)]), -12)
    for i in range(2):
        cracks = place([(dsp.hp(dsp.noise(0.01), 3000) * 0.8, 0.03 * k ** 1.3 + 0.01 * i) for k in range(12)])
        add("World", "freezeSolid_%d" % (i + 1), place([(cracks, 0), (src(KI + "impact_glass_light_00%d.ogg" % (1 + i), -6, 1.4), 0.3),
                                                        (bell(1760 + 300 * i, 0.9, 0.3) * 0.35, 0.3)]), -12)
    for i in range(3):
        add("World", "iceShatter_%d" % (i + 1), place([(src(RD + "BreakingFalling/bfh1_glass_breaking_0%d.opus" % (1 + i), 0, 1.15), 0),
                                                       (thump(120, 50, 0.3, 0.1, 0.8, 2.4) * 0.6, 0),
                                                       (src(KI + "impact_glass_heavy_00%d.ogg" % i, -4, 1.2), 0.01),
                                                       (bell(3136, 0.5, 0.15) * 0.2, 0.03)]), -9)
    for i in range(2):  # barrelRoll (EL 874, Flight's roll that replaced Phase): a spinning whoosh, the air fluttering
        n = int(0.6 * SR)
        t = np.arange(n) / SR
        flutter = 0.55 + 0.45 * np.abs(np.sin(2 * np.pi * (5 + i) * t))
        add("World", "barrelRoll_%d" % (i + 1), place([(whoosh(0.6, 500, 3200, 0.45) * flutter, 0), (src(sw((8, 17)[i]), -2, 1.0), 0.02),
                                                       (thump(130, 55, 0.25, 0.08, 0.4, 2.2) * 0.4, 0)]), -11)
    # the feel moves (2026-11-23, Everything Left 880, the missions lane's slide, roll, wall kick, vault, ground-pound
    # bounce, dolphin leap and lamp-post swing): their own clips, replacing the PLACEHOLDER SOUND rows
    for i in range(2):  # feelSlide: shoes skidding on concrete into a gritty scrape
        n = int(0.7 * SR)
        scrape = dsp.bp(dsp.noise(0.7, "pink"), 900, 5000) * dsp.adsr(n, 0.02, 0.1, 0.7, 0.35)
        add("World", "feelSlide_%d" % (i + 1), place([(scrape * 0.8, 0), (src(KI + "footstep_concrete_00%d.ogg" % (2 + i), -2, 0.8), 0),
                                                      (src(RD + "BreakingFalling/bfh1_rock_falling_0%d.opus" % (5 + i), -12, 1.2, d=0.6, fo=0.3), 0.1)]), -13)
    for i in range(2):  # feelRoll: a tumble and pop-up, a soft thud with cloth rustle
        add("World", "feelRoll_%d" % (i + 1), place([(thump(95, 45, 0.3, 0.1, 0.3, 2.0) * 0.6, 0), (src(KI + "impact_soft_medium_00%d.ogg" % (1 + i), -2, 1.0), 0.02),
                                                     (whoosh(0.4, 700, 2200, 0.4, kind="pink") * 0.35, 0.05), (src(KI + "footstep_concrete_00%d.ogg" % i, -6, 1.1), 0.32)]), -13)
    for i in range(2):  # feelKick: a foot slapping off a wall and the push away
        add("World", "feelKick_%d" % (i + 1), place([(src(KI + "impact_punch_medium_00%d.ogg" % (1 + i), 0, 0.85), 0), (thump(120, 60, 0.2, 0.06, 0.5, 2.0) * 0.5, 0),
                                                     (src(sw((22, 26)[i]), -4, 1.1), 0.03)]), -12)
    for i in range(2):  # feelVault: hands slapping a ledge, a quick whoosh over
        add("World", "feelVault_%d" % (i + 1), place([(src(KI + "impact_soft_medium_00%d.ogg" % (3 + i), -2, 1.2), 0), (src(KI + "impact_plate_light_00%d.ogg" % (1 + i), -10, 1.1), 0),
                                                      (whoosh(0.35, 600, 2600, 0.5) * 0.4, 0.05)]), -13)
    for i in range(2):  # feelBounce: the ground-pound bounce: a springy boing over a low thud
        n = int(0.45 * SR)
        t = np.arange(n) / SR
        boing = np.sin(2 * np.pi * np.cumsum(180 + 260 * np.exp(-t * 7) * (1 + 0.4 * np.sin(2 * np.pi * 14 * t))) / SR) * dsp.env_exp(n, 0.16)
        add("World", "feelBounce_%d" % (i + 1), place([(thump(80, 32, 0.5, 0.15, 0.7, 2.6), 0), (boing * 0.4, 0.01),
                                                       (src(KI + "impact_mining_00%d.ogg" % (1 + i), -8, 0.9), 0)]), -11)
    n = int(0.7 * SR)  # feelBouncePerfect: the timed bounce: the boing plus a bright rising chime
    add("World", "feelBouncePerfect", place([(thump(80, 32, 0.5, 0.15, 0.7, 2.6), 0), (whoosh(0.5, 600, 4000, 0.3) * 0.4, 0.02),
                                             (bell(1568, 0.5, 0.2) * 0.35, 0.04), (bell(2093, 0.5, 0.2) * 0.35, 0.1), (bell(3136, 0.6, 0.25) * 0.3, 0.16)]), -10)
    for i in range(2):  # feelDolphin: bursting out of the water: a splash and the spray falling back
        add("World", "feelDolphin_%d" % (i + 1), place([(src(RD + "WaterSplashSlime/splash_0%d.opus" % (2 + i), 0, 1.0), 0),
                                                        (whoosh(0.5, 500, 3000, 0.3) * 0.35, 0),
                                                        (dsp.bp(dsp.noise(0.6), 2000, 8000) * dsp.env_exp(int(0.6 * SR), 0.2) * 0.25, 0.25)]), -12)
    for i in range(2):  # feelPoleCatch: a hand grabbing a metal pole: a ringing clang
        add("World", "feelPoleCatch_%d" % (i + 1), place([(src(RD + "WoodMetal/metal_hit_0%d.opus" % (1 + i), 0, 1.1), 0),
                                                          (bell(740 + 90 * i, 0.8, 0.3) * 0.2, 0)]), -12)
    for i in range(2):  # feelPoleFling: whipping round and off the pole: a rising whoosh
        add("World", "feelPoleFling_%d" % (i + 1), place([(whoosh(0.6, 400, 3600, 0.55), 0), (src(sw((30, 35)[i]), -3, 1.05), 0.05),
                                                          (src(RD + "WoodMetal/metal_hit_0%d.opus" % (3 + i), -14, 1.4), 0)]), -11)
    for i in range(2):  # bossWindup (EL 884's telegraphs): a boss charging a big attack: a rising servo whine with a
        # building power hum and a hiss, about 1.5 s, peaking at the end where the blow lands
        dur = 1.5
        n = int(dur * SR)
        t = np.arange(n) / SR
        f = (220 + 30 * i) * (1 + 3.2 * (t / dur) ** 1.6)
        whine = dsp.bp(np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * 0.4 + np.sin(2 * np.pi * np.cumsum(f * 2) / SR) * 0.3, 150, 6000)
        swell = (t / dur) ** 1.4
        hum = np.sin(2 * np.pi * np.cumsum(55 + 40 * t / dur) / SR) * swell
        hiss = dsp.bp(dsp.noise(dur), 3000, 9000) * swell ** 2 * 0.3
        add("World", "bossWindup_%d" % (i + 1), place([(whine * swell * 0.7, 0), (sat(hum, 2.0) * 0.6, 0), (hiss, 0)]), -11)
    # recorded ahead for the missions lane's next movement job (EL 880: car and tram surfing, the squadmate carry,
    # the mobility time trials); rows in Config.Audio.sounds
    for i in range(2):  # surfLand: boots landing on a car roof: a hollow metal boom and a creak
        add("World", "surfLand_%d" % (i + 1), place([(thump(90, 40, 0.4, 0.12, 0.6, 2.4) * 0.7, 0), (src(KI + "impact_metal_heavy_00%d.ogg" % (1 + 2 * i), -2, 0.9), 0),
                                                     (src(RD + "WoodMetal/metal_sheet_0%d.opus" % (4 + i), -8, 1.1), 0.04)]), -11)
    for i in range(2):  # surfJump: kicking off a moving car: a metal pop and the air
        add("World", "surfJump_%d" % (i + 1), place([(src(KI + "impact_metal_light_00%d.ogg" % (2 + i), -2, 0.9), 0), (whoosh(0.45, 500, 2800, 0.35) * 0.5, 0.02)]), -12)
    for i in range(2):  # carryLift: hoisting a squadmate: a grunt-free heave (cloth and a low swell)
        add("World", "carryLift_%d" % (i + 1), place([(whoosh(0.5, 300, 1200, 0.6, kind="pink") * 0.5, 0), (src(KI + "impact_soft_medium_00%d.ogg" % (2 + i), -4, 0.8), 0.25),
                                                      (thump(110, 60, 0.3, 0.1, 0.2, 1.8) * 0.4, 0.25)]), -14)
    add("World", "carryDrop", place([(thump(100, 45, 0.35, 0.1, 0.4, 2.0) * 0.6, 0), (src(KI + "impact_soft_heavy_001.ogg", -2, 1.0), 0),
                                     (src(KI + "footstep_concrete_003.ogg", -8, 0.9), 0.1)]), -13)
    add("World", "trialCount", place([(bell(880, 0.35, 0.12) * 0.6, 0), (dsp.bp(dsp.noise(0.02), 2000, 6000) * 0.2, 0)]), -14)
    add("World", "trialGo", place([(bell(1760, 0.7, 0.3) * 0.6, 0), (bell(2637, 0.7, 0.3) * 0.4, 0), (whoosh(0.5, 800, 4000, 0.2) * 0.3, 0)]), -11)
    for i in range(2):  # trialGate: passing a checkpoint ring: a bright rising two-note chime and a swish
        f = (1319, 1480)[i]
        add("World", "trialGate_%d" % (i + 1), place([(bell(f, 0.5, 0.18) * 0.5, 0), (bell(f * 1.5, 0.6, 0.22) * 0.45, 0.07),
                                                      (whoosh(0.35, 1500, 5000, 0.3) * 0.25, 0)]), -12)
    add("World", "trialFinish", reverb(place([(bell(1047, 1.2, 0.5) * 0.5, 0), (bell(1319, 1.2, 0.5) * 0.45, 0.08), (bell(1568, 1.2, 0.5) * 0.45, 0.16),
                                              (bell(2093, 1.6, 0.7) * 0.5, 0.26), (thump(90, 40, 0.4, 0.15, 0.4, 2.0) * 0.4, 0.26)]), 1.2, 0.3), -10)
    add("World", "trialRecord", reverb(place([(bell(1568, 0.9, 0.35) * 0.45, 0), (bell(2093, 0.9, 0.35) * 0.45, 0.1), (bell(2637, 0.9, 0.35) * 0.45, 0.2),
                                              (bell(3136, 1.5, 0.6) * 0.5, 0.3), (chord([1047, 1319, 1568], 1.4, 0.7, 0.04) * 0.3, 0.3)]), 1.4, 0.35), -10)
    add("World", "takedown", place([(thump(95, 38, 0.5, 0.15, 0.7, 2.6), 0), (src(KI + "impact_punch_heavy_000.ogg", 0, 0.9), 0),
                                    (src(KI + "impact_metal_heavy_002.ogg", -6, 0.8), 0.04), (src(sw(3), -6, 1.2), 0)]), -10)
    add("World", "cloak", place([(whoosh(0.8, 4000, 600, 0.3, kind="pink") * 0.5, 0), (src(KS + "force_field_001.ogg", -6, 1.4, d=0.8, fo=0.4), 0),
                                 (reverb(place([(bell(1760, 0.5, 0.2) * 0.4, 0), (bell(1319, 0.5, 0.2) * 0.4, 0.08),
                                                (bell(988, 0.6, 0.25) * 0.4, 0.16)]), 0.8, 0.4), 0.05)]), -15)
    add("World", "ghostRun", reverb(place([(chord([311, 466, 622], 1.4, 0.9, 0.12) * 0.5, 0), (bell(1245, 1.0, 0.5) * 0.3, 0.2),
                                           (whoosh(1.4, 300, 900, 0.5, kind="pink") * 0.3, 0)]), 1.6, 0.5), -16)
    add("World", "rageFull", place([(rumble(1.4, 70, 0.5, 1.0) * 0.8, 0), (thump(60, 26, 1.0, 0.3, 0.9, 3.0), 0),
                                    (src(KS + "low_frequency_explosion_001.ogg", -2, 0.8), 0.02),
                                    (src(KS + "engine_circular_002.ogg", -6, 0.6, d=1.2, fo=0.5), 0.05),
                                    (sat(dsp.bp(dsp.noise(1.0), 120, 900) * dsp.adsr(int(1.0 * SR), 0.15, 0.2, 0.6, 0.4), 3.0) * 0.4, 0.05)]),
        -8, max_len=2.2)


# ---------------------------------------------------------------------------------------------------------
# Ui: buttons, rewards and stings (bells and the CC0 piano for the musical bits, Kenney's interface clicks)
# ---------------------------------------------------------------------------------------------------------
def build_feel():
    """The hit feel pass's own sounds (Feel atlas; 2026-11-23, Lane B)."""
    # the hit feel pass's own sounds (2026-11-23, Lane B, for the missions lane's gaps75 rows, Everything Left 839:
    # until now the combo stamp borrowed crit, the wall splat robotCrash, the bounce and knockdown a low clank, and
    # the strike tell had none). In their own small atlas (Feel) so no other atlas is rebuilt or uploaded again.
    # comboStamp: the combo counter's tier word slams on (a punchy stamp, a bright rising two-note ping)
    for i in range(3):
        add("Feel", "comboStamp_%d" % (i + 1), place([(thump(180, 70, 0.18, 0.06, 0.8, 2.4) * 0.7, 0),
                                                    (src(KI + "impact_punch_heavy_00%d.ogg" % i, -4, 1.2), 0),
                                                    (bell(1047 * (1 + 0.12 * i), 0.35, 0.15) * 0.35, 0.03),
                                                    (bell(1568 * (1 + 0.12 * i), 0.5, 0.2) * 0.35, 0.09)]), -12)
    # robotSplat: a robot slammed flat into a wall (a plate crunch, a body thud, the panel rattling after)
    for i in range(3):
        add("Feel", "robotSplat_%d" % (i + 1), place([(thump(90, 35, 0.5, 0.18, 0.9, 2.8), 0),
                                                    (src(KI + "impact_plate_heavy_00%d.ogg" % i, 0, 0.85), 0),
                                                    (src(KI + "impact_punch_heavy_00%d.ogg" % (2 + i), -6, 0.8), 0.01),
                                                    (src(KI + "impact_plate_light_00%d.ogg" % (1 + i), -12, 1.1), 0.14),
                                                    (src(KI + "impact_plate_light_00%d.ogg" % (2 + i), -16, 1.2), 0.24)]), -9)
    # robotBounce: a thrown robot off the ground (a springy metal boing over a light thud)
    for i in range(3):
        n = int(0.4 * SR)
        t = np.arange(n) / SR
        boing = np.sin(2 * np.pi * np.cumsum(320 + 260 * np.exp(-t * 9)) / SR) * np.exp(-t * 9)
        add("Feel", "robotBounce_%d" % (i + 1), place([(thump(130, 55, 0.22, 0.08, 0.6, 2.2) * 0.8, 0),
                                                     (src(KI + "impact_metal_medium_00%d.ogg" % i, -2, 1.0 + 0.06 * i), 0),
                                                     (boing * 0.25, 0.01)]), -12)
    # robotDown: knocked flat (a heavier slam and a scrape as it skids)
    for i in range(2):
        add("Feel", "robotDown_%d" % (i + 1), place([(thump(75, 30, 0.6, 0.2, 0.7, 2.8), 0),
                                                   (src(KI + "impact_metal_heavy_00%d.ogg" % (1 + i), -2, 0.75), 0),
                                                   (dsp.bp(dsp.noise(0.45), 900, 4000) * dsp.adsr(int(0.45 * SR), 0.02, 0.1, 0.6, 0.25) * 0.25, 0.08)]), -10)
    # strikeTell: a robot winding up a blow aimed at you (a short rising servo whine ending in a bright glint)
    for i in range(2):
        n = int(0.42 * SR)
        t = np.arange(n) / SR
        f = 500 + 1400 * (t / t[-1]) ** 1.5 * (1 + 0.1 * i)
        whine = dsp.bp(np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * 0.4, 400, 5000) * np.minimum(1, t * 6)
        add("Feel", "strikeTell_%d" % (i + 1), place([(whine * 0.5, 0), (bell(2637 + 200 * i, 0.4, 0.12) * 0.5, 0.36)]), -14)


def build_ui():
    for i, f in enumerate(("click_002.wav", "click_003.wav", "click_005.wav")):
        add("Ui", "ui_%d" % (i + 1), place([(src(KF + f, 0), 0), (src(KU + "click%d.wav" % (i + 1), -8), 0)]), -18)
    C4 = 60

    def stack(*parts):
        return place(list(parts))

    major = [0, 4, 7, 12]
    add("Ui", "rescue", stack((keys([C4 + 7 + n for n in major], 0.07, 3), 0), (bell(1568, 1.0, 0.5) * 0.3, 0.25)), -12)
    add("Ui", "incidentClear", stack((keys([C4, C4 + 4, C4 + 7], 0.09, 3), 0), (keys([C4 + 12, C4 + 16, C4 + 19, C4 + 24], 0.0, 4, 2.0), 0.3),
                                     (src(KI + "impact_bell_heavy_002.ogg", -10, 1.6), 0.3)), -10)
    add("Ui", "levelUp", stack((keys([C4 + n for n in (0, 4, 7, 12, 16, 19, 24)], 0.06, 4, 1.8), 0), (chord([2093, 2637, 3136], 1.4, 0.7, 0.04) * 0.3, 0.4),
                               (src(KD + "power_up_12.ogg", -10), 0)), -9)
    add("Ui", "skillRank", stack((src(KF + "select_004.wav", 0), 0), (bell(1319, 0.6, 0.25) * 0.5, 0.04)), -15)
    add("Ui", "gearDrop", stack((bell(1047, 1.0, 0.45) * 0.7, 0), (bell(1568, 0.9, 0.4) * 0.5, 0.06), (src(KF + "glass_002.wav", -6), 0)), -13)
    add("Ui", "bossDefeated", stack((keys([C4 - 5, C4, C4 + 4, C4 + 7, C4 + 12], 0.1, 4, 2.4), 0), (keys([C4 - 12, C4 - 5, C4 + 12, C4 + 16], 0.0, 4, 2.4), 0.55),
                                    (src(RD + "Bang/fw_0%d.opus" % 1, -6), 0.6), (src(RD + "Bang/fw_0%d.opus" % 3, -8), 1.1)), -9, max_len=3.4)
    add("Ui", "combo", stack((keys([C4 + 7, C4 + 11, C4 + 14], 0.0, 3, 1.2), 0), (src(KF + "confirmation_002.wav", -8), 0)), -13)
    add("Ui", "purchase", stack((src(RD + "RPG/item_coins_0%d.opus" % 2, 0), 0), (bell(1760, 0.9, 0.4) * 0.5, 0.05)), -13)
    add("Ui", "photo", stack((src(KF + "switch_005.wav", 0, 0.8), 0), (dsp.hp(dsp.noise(0.05), 1500) * dsp.env_exp(int(0.05 * SR), 0.015) * 0.6, 0.04),
                             (src(KF + "switch_003.wav", -2, 1.2), 0.09)), -14)
    add("Ui", "contractDone", stack((src(KF + "confirmation_004.wav", 0), 0), (keys([C4 + 12, C4 + 19], 0.08, 3), 0.05)), -12)
    add("Ui", "pvpFlag", stack((horn(196, 0.7, cutoff=1800, vib=0.004), 0), (horn(294, 0.5, cutoff=2000) * 0.7, 0.1)), -12)
    sirenx = dsp.siren(3.2, 600, 1250, 1.6)
    add("Ui", "bossWarning", stack((reverb(dsp.bp(sirenx, 400, 3500) * dsp.adsr(len(sirenx), 0.2, 0.1, 1, 0.6), 1.4, 0.35), 0),
                                   (horn(49, 2.6, cutoff=500, vib=0.003, a=0.2, r=0.8), 0.2), (thump(60, 30, 1.0, 0.4, 0.2) * 0.6, 0.2)), -8, max_len=4.2)
    roar = src(RD + "RPG/creature_roar_0%d.opus" % 2, 0, 0.7, lpf=4000)
    add("Ui", "bossPhase", stack((roar, 0), (thump(60, 24, 1.2, 0.4, 0.6, 3.0), 0), (src(KS + "low_frequency_explosion_000.ogg", -4, 0.8), 0.05)), -8, max_len=3.0)
    add("Ui", "mentorPanel", stack((src(FS + "Owlish/Sound Effects Pack/Paper/pageturn1.opus", 0), 0), (src(KR + "book_flip_2.ogg", -4), 0)), -15)
    add("Ui", "mentorReward", stack((chord([1047, 1319, 1568, 2093], 1.2, 0.6, 0.06) * 0.7, 0), (src(KD + "power_up_3.ogg", -10), 0)), -12)
    add("Ui", "badgeEarned", stack((src(KI + "impact_plank_medium_001.ogg", 0, 0.7), 0), (thump(120, 50, 0.25, 0.08, 0.5) * 0.6, 0),
                                   (keys([C4 + 12, C4 + 16, C4 + 19], 0.06, 3), 0.12)), -11)
    add("Ui", "collectFind", stack((chord([1568, 2093, 2637], 0.8, 0.4, 0.05) * 0.7, 0), (src(KF + "glass_005.wav", -6), 0)), -13)
    add("Ui", "lorePage", stack((src(FS + "Owlish/Sound Effects Pack/Paper/paper-sketchbook-page-flips-1.opus", 0, d=0.7), 0),
                                (keys([C4 + 9, C4 + 12, C4 + 16], 0.1, 2, 1.8), 0.15)), -13)
    add("Ui", "contestCall", stack((horn(262, 0.5, cutoff=2200), 0), (horn(392, 0.7, cutoff=2400) * 0.9, 0.18), (src(FS + "qubodup/Swooshes/swosh-31.opus", -6), 0)), -11)
    add("Ui", "contestWin", stack((keys([C4 + 5, C4 + 9, C4 + 12, C4 + 17], 0.07, 4), 0), (src(RD + "Bang/fw_0%d.opus" % 2, -10), 0.3)), -10)
    add("Ui", "roguePage", stack((src(KR + "book_flip_1.ogg", 0), 0), (bell(1175, 0.7, 0.3) * 0.5, 0.1)), -13)
    add("Ui", "passTier", stack((keys([C4 + 2, C4 + 7, C4 + 11, C4 + 14], 0.06, 3), 0), (src(FS + "qubodup/Swooshes/swosh-26.opus", -6, 1.2), 0)), -12)
    add("Ui", "passClaim", stack((src(RD + "RPG/item_coins_0%d.opus" % 1, 0), 0), (bell(2349, 0.6, 0.25) * 0.4, 0.04)), -13)
    add("Ui", "episodeIntro", stack((src(FS + "Owlish/Sound Effects Pack/Paper/pageturn2.opus", 0), 0), (keys([C4 - 3, C4 + 4], 0.12, 2, 1.6), 0.1)), -14)
    add("Ui", "boardReward", stack((keys([C4 + 7, C4 + 12, C4 + 16, C4 + 19], 0.08, 4), 0), (src(KI + "impact_bell_heavy_001.ogg", -10, 1.4), 0.3)), -11)
    add("Ui", "dailyClaim", stack((src(RD + "RPG/item_coins_0%d.opus" % 3, 0), 0), (src(RD + "RPG/item_coins_0%d.opus" % 4, -4), 0.12),
                                  (keys([C4 + 12, C4 + 16, C4 + 19], 0.07, 3), 0.1)), -11)
    add("Ui", "dailyQuest", stack((bell(1568, 0.8, 0.35) * 0.6, 0), (bell(2093, 0.8, 0.35) * 0.5, 0.08), (src(KF + "confirmation_001.wav", -8), 0)), -13)
    add("Ui", "questAccept", stack((src(FS + "qubodup/Swooshes/swosh-29.opus", 0, 1.1), 0), (keys([C4 + 2, C4 + 9], 0.1, 3), 0.1)), -12)
    add("Ui", "questStep", stack((bell(1319, 0.8, 0.35) * 0.6, 0), (bell(1976, 0.7, 0.3) * 0.5, 0.07), (src(KF + "select_002.wav", -8), 0)), -13)
    add("Ui", "questVillain", stack((keys([C4 - 24, C4 - 23, C4 - 12], 0.0, 4, 2.0), 0), (horn(55, 1.6, cutoff=600, vib=0.004), 0),
                                    (thump(60, 28, 0.8, 0.3, 0.3) * 0.6, 0)), -10)
    add("Ui", "questEncore", stack((horn(98, 0.9, cutoff=1400), 0), (horn(147, 0.8, cutoff=1500) * 0.7, 0.05), (src(FS + "qubodup/Swooshes/swosh-41.opus", -4, 0.8), 0)), -10)
    add("Ui", "questFinale", stack((thump(70, 28, 0.9, 0.3, 0.8, 3.0), 0), (src(KS + "explosion_crunch_001.ogg", -6), 0),
                                   (keys([C4, C4 + 7, C4 + 12, C4 + 16], 0.0, 4, 2.0), 0.1)), -9)
    add("Ui", "questDone", stack((keys([C4 + 7, C4 + 12, C4 + 16, C4 + 19, C4 + 24], 0.08, 4, 2.0), 0), (chord([2093, 2637, 3136], 1.2, 0.6, 0.0) * 0.3, 0.45)), -10)
    add("Ui", "questRetry", stack((keys([C4 + 7, C4 + 3, C4 - 2], 0.14, 2, 1.4), 0),), -15)
    for nm, f, part in (("radio", 2400, (src(KF + "tick_002.wav", -4), 0)), ("guideLodestar", 880, (src(KF + "tick_004.wav", -6, 0.7), 0)),
                        ("guideCrane", 660, (src(KF + "drop_002.wav", -4, 0.9), 0)), ("guideInsider", 1760, (src(KF + "tick_001.wav", -6), 0)),
                        ("guideFake", 1320, (src(KF + "glitch_001.wav", -10), 0))):
        add("Ui", nm, stack((bell(f, 0.25, 0.06, partials=((1, 1), (2, 0.3))) * 0.6, 0), part), -20)


# ---------------------------------------------------------------------------------------------------------
# Loops: held sounds and the city beds (each a seamless loop, played with a LoopRegion)
# ---------------------------------------------------------------------------------------------------------
def wind(dur, lo=200, hi=1200, gust=0.15, seed_shift=0.0):
    """Wind: pink noise in a slowly wandering band, with gusts."""
    n = int(dur * SR)
    x = dsp.noise(dur, "pink")
    t = np.arange(n) / SR
    g = 0.65 + gust * np.sin(2 * np.pi * (t / 3.7 + seed_shift)) + gust * 0.7 * np.sin(2 * np.pi * (t / 1.9 + 0.3))
    a = dsp.bp(x, lo, hi) * g
    b = dsp.bp(x[::-1].copy(), hi * 0.8, hi * 2.2) * (1.2 - g) * 0.4
    return a + b


def build_loops():
    loop_clip("Loops", "flyCruise", wind(6.4, 180, 1100, 0.18), -14)
    run = wind(4.4, 500, 2500, 0.1) + dsp.bp(dsp.sweep_sine(4.4, 1800, 1800, 0) * 0.2, 1000, 3000) * 0.3
    loop_clip("Loops", "speedRun", run, -14)
    beat = place([(thump(62, 40, 0.18, 0.06, 0.05, 1.6), 0), (thump(55, 38, 0.2, 0.07, 0.05, 1.6) * 0.75, 0.24)])
    hb = np.zeros(int(0.92 * SR))
    hb[: len(beat)] += beat
    hb = lp(hb, 500, 2)
    hb = np.concatenate([hb, hb])
    ATLASES.setdefault("Loops", []).append(("downed", dsp.limit(hb * db(-14 - dsp.short_rms_db(hb))), True))
    # Downtown: the traffic hum (CC0 highway loop under a low city drone), far sirens and a horn or two
    hw = src(RD + "SFX100V2/sfx100v2_loop_highway.opus", 0, lpf=2600)
    traffic = np.concatenate([hw, hw[::-1].copy(), hw])[: int(44 * SR)]
    drone = lp(dsp.noise(44, "brown"), 160, 2) * 0.5
    far = lambda x, d=0.0: reverb(lp(x, 1800, 2), 2.0, 0.6)  # noqa: E731
    s1 = far(dsp.siren(7.0, 680, 1300, 2.4)) * 0.06
    s2 = far(dsp.siren(5.0, 900, 1500, 0.5, "yelp")) * 0.04
    h1 = far(dsp.bp(horn(415, 0.25, "square", 3000, a=0.01, r=0.05), 300, 3000)) * 0.05
    down = place([(traffic, 0), (drone, 0), (s1, 9.0), (s2, 29.0), (h1, 17.5), (h1 * 0.8, 38.0)])[: int(44 * SR)]
    loop_clip("Loops", "bedDowntown", down, -22, 1.5)
    # Docks: water lapping, a harbour bell, a far foghorn, gulls, a breeze
    w1 = src(RD + "SFX100V2/sfx100v2_loop_water_02.opus", 0, lpf=3000)
    water = np.concatenate([w1, w1[::-1].copy(), w1, w1[::-1].copy(), w1])[: int(40 * SR)]

    def gull(f=1500):
        n = int(0.42 * SR)
        t = np.linspace(0, 1, n)
        fr = f * (1 + 0.5 * np.sin(np.pi * t) - 0.35 * t)
        ph = 2 * np.pi * np.cumsum(fr) / SR
        g = (np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.3 * np.sin(3 * ph)) * np.sin(np.pi * t) ** 0.6
        return dsp.bp(g + 0.1 * dsp.noise(0.42), 800, 5000)

    cries = place([(gull(1400 + 120 * k) * (0.8 if k % 2 else 1), k * 0.5) for k in range(3)])
    foghorn = horn(73, 3.2, cutoff=420, a=0.4, r=1.0)
    docks = place([(water, 0), (wind(40, 200, 800, 0.2) * 0.25, 0), (far(src(FS + "ShipsBells/tang.opus", 0)) * 0.12, 6.0),
                   (far(foghorn) * 0.16, 15.0), (far(cries) * 0.1, 3.0), (far(cries[::-1].copy()) * 0.08, 24.0),
                   (far(cries) * 0.07, 33.0), (far(src(FS + "ShipsBells/tang.opus", 0)) * 0.1, 30.0)])[: int(40 * SR)]
    loop_clip("Loops", "bedDocks", docks, -22, 1.5)
    # Outskirts: open air, far traffic, a crow or two
    out = place([(wind(40, 150, 700, 0.22) * 0.6, 0), (lp(traffic[: int(40 * SR)], 900) * 0.25, 0),
                 (far(src(FS + "Superpowers/western-fps-2d/raven-2.opus", 0)) * 0.12, 12.0)])[: int(40 * SR)]
    loop_clip("Loops", "bedOutskirts", out, -24, 1.5)
    # Rooftops: the wind up high (mixed in by camera height)
    loop_clip("Loops", "bedRooftop", wind(24, 250, 1600, 0.28, 0.4) + wind(24, 100, 400, 0.2) * 0.5, -20, 1.2)


# ---------------------------------------------------------------------------------------------------------
# Ambient (alive-world, 2026-11-20): the sounds the city and the prologue still lacked. Sources: Owlish's CC0 clap
# and gasp and rubberduck's CC0 rain loops (OpenGameArt, in Free-SFX), Kenney's CC0 sci-fi engines and RPG clicks,
# and our own synth (gulls, birds, the crowd's murmur, the radio's static and beep)
# ---------------------------------------------------------------------------------------------------------
def vari(x, ratio):
    """Resample with a time-varying speed (ratio: an array as long as the output, 1 = as recorded)."""
    pos = np.cumsum(ratio)
    pos = pos[pos < len(x) - 2]
    i = pos.astype(int)
    f = pos - i
    return x[i] * (1 - f) + x[i + 1] * f


def onsets(x, thr_db=-30, gap=0.12):
    """The starts of the separate hits in a clip (a clap take): where the 5 ms envelope jumps over thr_db."""
    w = int(0.005 * SR)
    e = np.convolve(np.abs(x), np.ones(w) / w, "same")
    thr = np.max(e) * db(thr_db)
    out, last = [], -1e9
    for k in np.where(e > thr)[0]:
        if k - last > gap * SR:
            out.append(k)
        last = k if k - last > gap * SR else last
    return out


# ---------------------------------------------------------------------------------------------------------
# Voice (EL 106/374, 2026-11-23): the creator's 4 voice packs, 6 lines each (Config.Audio.voice.lines: super,
# rescue, incidentClear, levelUp, downed, emote). Kenney's Voiceover Pack (CC0, two voices) re-voiced per pack:
# pitch moved without changing speed (ffmpeg rubberband), plus each pack's own colour (an arena hall for the
# Showboat, a radio band for Night Patrol, a growl for Gravel). Clips voice_<pack>_<line>.
# ---------------------------------------------------------------------------------------------------------
KV = "kenney-voiceover-fighter-for-godot/addons/kenney voiceover pack/voice type %d/%s.ogg"
VOICE_LINES = ["super", "rescue", "incidentClear", "levelUp", "downed", "emote"]
# pack: (voice type, semitones, the six source clips in VOICE_LINES order)
VOICE_PACKS = {
    "plucky": (1, 1.5, ["power_up", "objective_achieved", "mission_completed", "level_up", "war_medic", "war_go_go_go"]),
    "gravel": (2, -4.0, ["power_up", "war_target_destroyed", "objective_achieved", "level_up", "war_medic", "ready"]),
    "showboat": (1, -1.0, ["power_up", "congratulations", "you_win", "new_highscore", "war_cover_me", "you_win"]),
    "patrol": (2, -2.0, ["power_up", "objective_achieved", "war_target_destroyed", "level_up", "war_call_for_backup", "war_watch_my_back"]),
}


def vox(rel, semis):
    """A voice clip, pitch moved by `semis` semitones at the same speed (ffmpeg's rubberband)."""
    SOURCES.add(rel.split("/")[0])
    path = os.path.join(dsp.ROOT, rel)
    if not os.path.isfile(path):
        dsp.MISSING.add(rel)
        return np.zeros(441)
    import subprocess
    ratio = 2 ** (semis / 12)
    out = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-af", "rubberband=pitch=%.5f:formant=shifted" % ratio,
                          "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(out, dtype=np.float32).astype(np.float64)


def build_voice():
    for pack, (kind, semis, srcs) in VOICE_PACKS.items():
        for line, name in zip(VOICE_LINES, srcs):
            x = vox(KV % (kind, name), semis)
            if pack == "gravel":
                x = sat(lp(x, 5200), 1.6)  # a rougher, darker throat
            elif pack == "showboat":
                x = reverb(x, t60=1.4, mix=0.3)  # the arena announcer
            elif pack == "patrol":
                x = sat(lp(hp(x, 380, 4), 3200, 4), 2.2)  # over the comm radio
                click = hp(dsp.rng.standard_normal(int(0.045 * SR)), 1800) * np.exp(-np.arange(int(0.045 * SR)) / (0.012 * SR))
                x = place([(click * 0.25, 0.0), (x, 0.03), (click * 0.2, 0.05 + len(x) / SR)])
            else:
                x = hp(x, 140)  # plucky: light and bright
            add("Voice", "voice_%s_%s" % (pack, line), fade(x, 0.002, 0.04), target=-11.0)


def build_ambient():
    g = np.random.default_rng(20261120)
    # --- applause: 46 people clapping, each their own rate and hands (the single clap take's claps), near ones
    # brighter, far ones darker; a few whistles; a low murmur of voices under it (filtered noise in vowel bands)
    take = dsp.load(OW + "Human/solo-clap.opus")
    claps = []
    for k in onsets(take):
        c = take[max(0, k - int(0.004 * SR)): k + int(0.11 * SR)]
        if len(c) > int(0.05 * SR):
            claps.append(fade(c.copy(), 0.0005, 0.04))
    dur = 16.0
    n = int(dur * SR)
    gen = dur + 2.5  # clap on past the loop's end, so its crossfade blends clapping into clapping
    clapping = np.zeros(int(gen * SR) + SR)
    for person in range(46):
        near = g.random()
        hz = 3.2 + g.random() * 2.4
        t = g.random() * 0.4
        tone = rate(claps[person % len(claps)], 0.85 + g.random() * 0.4)
        tone = lp(tone, 2500 + 6000 * near) * (0.25 + 0.75 * near)
        while t < gen:
            a = int(t * SR)
            clapping[a: a + len(tone)] += tone * (0.7 + 0.3 * g.random())
            t += (1 / hz) * (0.9 + 0.2 * g.random())
    n = int(gen * SR)
    clapping = clapping[:n]
    murmur = np.zeros(n)
    base = dsp.noise(gen, "pink")
    for lo, hi, rate_hz in ((300, 700, 2.1), (800, 1300, 3.3), (1700, 2600, 2.7)):
        tt = np.arange(n) / SR
        wob = 0.55 + 0.45 * np.sin(2 * np.pi * (rate_hz * tt + g.random())) * np.sin(2 * np.pi * (0.37 * tt + g.random()))
        murmur += dsp.bp(base, lo, hi) * wob
    whistles = []
    for path in (OW + "Human/wolf-whistle.opus", OW + "Human/attention-whistle.opus"):
        whistles.append(reverb(lp(src(path, -4), 6000), 1.4, 0.35))
    crowd = place([(clapping, 0), (murmur * 0.05, 0), (whistles[0] * 0.18, 3.1), (whistles[1] * 0.14, 9.4),
                   (rate(whistles[0], 1.12) * 0.12, 13.0)])[:n]
    crowd = reverb(crowd, 1.6, 0.22)[int(1.0 * SR): n]  # the reverb settled at the head, the tail still clapping
    loop_clip("Ambient", "crowdCheer", crowd, -17, 0.8)
    # --- the crowd's gasp: the one gasp take (its first breath in) as fourteen voices, pitched for men, women and
    # kids, a hair apart, in the plaza's reverb
    gasp = cut(dsp.load(OW + "Human/gasp1.opus"), 0.12, 0.55)
    gasp = fade(hp(gasp, 180), 0.004, 0.12)
    for v in range(2):
        layers = []
        for k in range(14):
            r = (0.82, 0.95, 1.08, 1.25)[k % 4] * (0.95 + 0.1 * g.random())
            layers.append((lp(rate(gasp, r), 3000 + 5000 * g.random()) * (0.5 + 0.5 * g.random()), 0.12 * g.random()))
        add("Ambient", "crowdGasp_%d" % (v + 1), reverb(place(layers), 1.3, 0.3), -14)
    # --- the scanner drone's hum: Kenney's low engine under a slow electric throb and a faint high whine
    eng = src(KS + "space_engine_low_002.ogg", 0, 0.8, lpf=1800)
    eng = np.concatenate([eng, eng[::-1].copy()] * 4)[: int(8 * SR)]
    tt = np.arange(int(8 * SR)) / SR
    throb = (np.sin(2 * np.pi * 55 * tt) + 0.5 * np.sin(2 * np.pi * 110 * tt)) * (0.6 + 0.4 * np.sin(2 * np.pi * 1.0 * tt))
    whine = np.sin(2 * np.pi * (1760 * tt + 6 * np.sin(2 * np.pi * 0.5 * tt))) * 0.04
    loop_clip("Ambient", "scanHum", eng * 0.7 + throb * 0.25 + whine, -20, 0.5)
    # --- Patch's radio: a key-up click, a squelch of band-passed static and a two-tone beep (a walkie-talkie)
    static = dsp.bp(dsp.noise(0.16), 900, 3200) * np.linspace(1, 0.2, int(0.16 * SR))
    beep = np.concatenate([np.sin(2 * np.pi * 1320 * np.arange(int(0.06 * SR)) / SR),
                           np.sin(2 * np.pi * 1760 * np.arange(int(0.07 * SR)) / SR)])
    radio = place([(src(KF + "tick_002.wav", -2), 0), (static * 2.2, 0.01), (fade(beep, 0.003, 0.02) * 0.5, 0.11)])
    add("Ambient", "patchRadio", dsp.bp(radio, 300, 3800), -18)
    # --- harbour gulls: a "kee-ow" call (a rising then falling cry with a rough edge), two to four in a row
    def cry(f, dur):
        m = int(dur * SR)
        t = np.linspace(0, 1, m)
        fr = f * (1 + 0.55 * np.sin(np.pi * np.minimum(t * 1.4, 1)) - 0.45 * t)
        ph = 2 * np.pi * np.cumsum(fr) / SR
        rough = 1 + 0.35 * np.sin(2 * np.pi * 42 * t * dur)
        y = (np.sin(ph) + 0.6 * np.sin(2 * ph) + 0.35 * np.sin(3 * ph) + 0.2 * np.sin(4 * ph)) * rough
        y *= np.sin(np.pi * t) ** 0.5 * (1 - 0.6 * t)
        return dsp.bp(y + 0.08 * dsp.noise(dur), 700, 6000)
    for v in range(3):
        calls = []
        t = 0.0
        for k in range(2 + v):
            d = 0.28 + 0.14 * g.random()
            calls.append((cry(1300 + 260 * g.random(), d) * (1 - 0.15 * k), t))
            t += d + 0.06 + 0.1 * g.random()
        add("Ambient", "gull_%d" % (v + 1), reverb(place(calls), 0.9, 0.18), -15)
    # --- the crane's winch: a motor whine that spins up, runs and spins down (Kenney's circular engine at a
    # varying speed), a ratchet's clicks at the gear's rate, a clunk at the start and the stop. As long as one run
    # of the trolley (Config.Life.cranes: |b - a| / speed x 1.5 = 11.57 s), easing like it
    run = 11.57
    motor = src(KS + "engine_circular_001.ogg", 0)
    motor = np.concatenate([motor, motor[::-1].copy()] * 16)
    m = int(run * SR)
    curve = ([0, 1.0, run - 1.6, run], [0.45, 1.2, 1.2, 0.4])
    sp = np.interp(np.arange(m) / SR, *curve)
    whine = fade(vari(motor, sp)[:m], 0.05, 0.8)
    clicks = []
    t = 0.3
    while t < run - 0.5:
        clicks.append((src(KR + "metal_click.ogg", -14, 1.6), t))
        t += 0.11 / float(np.interp(t, *curve))
    winch = place([(whine, 0), (src(KI + "impact_metal_heavy_001.ogg", -6, 0.8), 0),
                   (src(KI + "impact_metal_heavy_003.ogg", -8, 0.85), run - 0.3)] + clicks)
    add("Ambient", "winch", winch, -16)
    # --- the park's bed: birds (several kinds of chirp, trill and whistle, scattered), a breeze in the leaves and
    # the far city under it
    def chirp(f0, f1, d):
        m = int(d * SR)
        t = np.linspace(0, 1, m)
        fr = f0 + (f1 - f0) * t ** 0.7
        y = np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.sin(np.pi * t) ** 1.5
        return y

    def song(kind):
        if kind == 0:  # a quick rising chirp, repeated
            return place([(chirp(3200, 4800, 0.06), 0.09 * k) for k in range(4)])
        if kind == 1:  # a trill
            return place([(chirp(5200, 4400, 0.03), 0.045 * k) for k in range(12)])
        if kind == 2:  # a two-note whistle, falling
            return place([(chirp(2600, 2700, 0.18), 0), (chirp(2100, 2000, 0.22), 0.24)])
        return place([(chirp(4000, 2800, 0.08), 0), (chirp(3600, 4200, 0.07), 0.12), (chirp(4400, 3000, 0.1), 0.22)])

    pdur = 32.0
    birds = []
    t = 0.3
    while t < pdur - 1.5:
        kind = int(g.integers(0, 4))
        dist = g.random()
        b = song(kind)
        b = rate(b, 0.9 + 0.2 * g.random())
        birds.append((reverb(lp(b, 9000 - 5000 * dist), 0.8, 0.2 + 0.3 * dist) * (0.5 - 0.35 * dist), t))
        t += 0.35 + 1.4 * g.random()
    hw = src(RD + "SFX100V2/sfx100v2_loop_highway.opus", 0, lpf=900)
    far = np.concatenate([hw, hw[::-1].copy()] * 8)[: int(pdur * SR)]
    park = place([(wind(pdur, 300, 2200, 0.25, 0.7) * 0.18, 0), (far * 0.08, 0)] + birds)[: int(pdur * SR)]
    loop_clip("Ambient", "bedPark", park, -24, 1.5)
    # --- rain: two CC0 rain loops (a steady wash and a closer patter), long enough not to repeat by ear, with the
    # roofs' low drumming under it
    r1 = src(RD + "Loops/rain.opus", 0)
    r2 = src(RD + "WaterSplashSlime/loop_rain.opus", 0)
    rdur = 14.0
    a = np.concatenate([r1, r1[::-1].copy()] * 3)[: int(rdur * SR)]
    b = np.concatenate([r2, r2[::-1].copy()] * 2)[: int(rdur * SR)]
    drum = lp(dsp.noise(rdur, "brown"), 220) * 0.35
    loop_clip("Ambient", "rain", place([(a, 0), (b * 0.7, 0), (drum, 0)])[: int(rdur * SR)], -20, 1.0)


GAP = 0.25


def merged(meta):
    """The clips.json on disk with this run's atlases replaced (an --only build)."""
    path = os.path.join(OUT, "clips.json")
    out = json.load(open(path)) if os.path.isfile(path) else {}
    out.update(meta)
    json.dump(out, open(path, "w"), indent=1)
    return out


def write_atlases(dump=True):
    os.makedirs(OUT, exist_ok=True)
    meta = {}
    for atlas, clips in ATLASES.items():
        parts, t, rows = [], 0.0, {}
        parts.append(np.zeros(int(0.05 * SR)))
        t = 0.05
        for name, x, loop in clips:
            n = len(x)
            rows[name] = [round(t, 4), round(n / SR, 4), loop]
            parts.append(x)
            parts.append(np.zeros(int(GAP * SR)))
            t += n / SR + GAP
        y = np.concatenate(parts)
        dsp.write_ogg(y, os.path.join(OUT, atlas + ".ogg"), 5 if atlas != "Loops" else 4)
        meta[atlas] = rows
        print("build.py: %s %d clips, %.1f s" % (atlas, len(clips), len(y) / SR))
    if dump:
        json.dump(meta, open(os.path.join(OUT, "clips.json"), "w"), indent=1)
    return meta


def write_luau(meta):
    meta = dict(meta)
    mj = os.path.join(OUT, "music.json")
    if os.path.isfile(mj):
        meta["Music"] = json.load(open(mj))  # music.py's tracks (one stereo atlas)
    ids_path = os.path.join(HERE, "ids.json")
    ids = json.load(open(ids_path)) if os.path.isfile(ids_path) else {}
    L = ["-- AudioClips: GENERATED by art/audio/build.py (do not edit by hand). The sound atlases (one Roblox audio asset",
         "-- each, art/export/audio/<Atlas>.ogg uploaded by art/audio/upload.py) and every clip's region inside its atlas:",
         "-- clips[name] = { atlas, start, length, loop }. Config.Audio and Config.Life rows name clips (`clip`, variants",
         "-- `clip_1`..`clip_n`); Shared.SoundPick resolves a row to its atlas id and a region. Sources and licences:",
         "-- notes/Tools.md \"Sounds\" (all CC0, plus our own synth layers). An atlas id of 0 means not uploaded yet",
         "-- (the row's built-in fallback plays).", "", "return {", "\tatlases = {"]
    for atlas in sorted(meta):
        L.append("\t\t%s = %d," % (atlas, int(ids.get(atlas, 0))))
    L.append("\t},")
    L.append("\tclips = {")
    for atlas in sorted(meta):
        for name, (s, n, loop) in meta[atlas].items():
            L.append("\t\t%s = { \"%s\", %s, %s%s }," % (name, atlas, repr(s), repr(n), ", true" if loop else ""))
    L.append("\t},")
    L.append("}")
    open(os.path.join(REPO, "src", "config", "AudioClips.luau"), "w").write("\n".join(L) + "\n")


def main():
    if len(sys.argv) >= 2 and sys.argv[1] == "--ids":  # only rewrite AudioClips.luau (after an upload)
        write_luau(json.load(open(os.path.join(OUT, "clips.json"))))
        return 0
    if len(sys.argv) < 2:
        print("usage: python3 -I art/audio/build.py <download root> | --ids")
        return 1
    dsp.ROOT = sys.argv[1]
    only = sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None
    builders = {"Hits": [build_hits, build_paths, build_moves], "Moves": [build_path_moves], "Weapons": [build_weapons], "World": [build_world], "Ui": [build_ui], "Loops": [build_loops],
                "Ambient": [build_ambient], "Feel": [build_feel], "Voice": [build_voice]}
    for name, fns in builders.items():
        if only is None or only == name:
            for fn in fns:
                fn()
    if dsp.MISSING:
        print("build.py: missing sources:\n  " + "\n  ".join(sorted(dsp.MISSING)))
        return 1
    if only == "Moves":
        ATLASES.pop("Hits", None)  # build_paths ran only for its recordings: Hits is not rewritten
    if MOVE_LIST:
        write_move_sounds()
    meta = write_atlases(dump=only is None)
    if only:
        meta = merged(meta)  # keep the other atlases' regions as they were built (their files are not rewritten)
    write_luau(meta)
    print("build.py: sources used:", ", ".join(sorted(SOURCES)))
    return 0


sys.exit(main())
