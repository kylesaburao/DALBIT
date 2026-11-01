"""The club animations by name (ANIMATIONS: the ECLIPSE moves, the hard and club moves, the shop's dances), which go
to out/Hardstyle (HARDSTYLE), out/Shop (the shop's SHOP) or out/ itself, their beats (BEATS, check_beats), and
studio/club/client/DanceBeats.luau (dance_beats_luau). build_dances builds, checks and writes them.
"""
import os

from ..emit import HARDSTYLE_DIR, num, OUT_DIR, SHOP_DIR, write_animation
from ..rig import check, FPS, mirrored, NOMINAL_BPM, on_frame
from .eclipse import (
    arm_sway, bounce, dj_decks, dj_hands_up, dj_headphone, dj_point, dj_wave, fist_pump, hands_up_wave, jump,
    shuffle, spin, two_step,
)
from .hardstyle import berlin_sway, cutting_shapes, hakken, jacking, jumpstyle, liquid, running_man, stomp, t_step
from .shop import hardstyle_kick, heel_turn, SHOP, shuffle_kick, steel_stomp, tutting, waacking
from ..sources import REPO

ANIMATIONS = {
    "Bounce": bounce, "TwoStep": two_step, "ArmSway": arm_sway,
    "FistPump": fist_pump, "Shuffle": shuffle, "Jump": jump,
    "Spin": spin, "HandsUpWave": hands_up_wave,
    "DjDecks": dj_decks, "DjHeadphone": dj_headphone, "DjHandsUp": dj_hands_up,
    "DjPoint": dj_point, "DjWave": dj_wave,
    "Hakken": hakken, "Jumpstyle": jumpstyle, "JumpstyleMirror": mirrored(jumpstyle),
    "RunningMan": running_man, "TStep": t_step, "Stomp": stomp, "Jacking": jacking,
    "CuttingShapes": cutting_shapes, "BerlinSway": berlin_sway, "Liquid": liquid,
    "Tutting": tutting, "Waacking": waacking, "ShuffleKick": shuffle_kick, "HeelTurn": heel_turn,
    "SteelStomp": steel_stomp, "HardstyleKick": hardstyle_kick,
}
# The brief 18 item 16 dances (the hard, club and arm moves), written to HARDSTYLE_DIR.
HARDSTYLE = ["Hakken", "Jumpstyle", "JumpstyleMirror", "RunningMan", "TStep", "Stomp", "Jacking",
             "CuttingShapes", "BerlinSway", "Liquid"]
# Moves allowed to lift both feet / rise above the spot.
AIRBORNE = {"Jump", "Jumpstyle", "JumpstyleMirror"}

# Name -> the beats in one loop as authored, and its phase: the seconds into the loop where
# beat 0 (a hit: a dip, a landing, a stomp) falls; the club lines that beat up with the
# track's (DanceBeats). Counted from each move's keyframes at NOMINAL_BPM.
BEATS = {
    "Bounce": dict(beats=2, phase=0.25), "TwoStep": dict(beats=4, phase=0.0),
    "ArmSway": dict(beats=4, phase=0.0), "FistPump": dict(beats=2, phase=0.25),
    "Shuffle": dict(beats=2, phase=0.25), "Jump": dict(beats=2, phase=0.2),
    "Spin": dict(beats=4, phase=0.25), "HandsUpWave": dict(beats=4, phase=0.0),
    "DjDecks": dict(beats=2, phase=0.25), "DjHeadphone": dict(beats=4, phase=0.25),
    "DjHandsUp": dict(beats=4, phase=0.2), "DjPoint": dict(beats=3, phase=0.1),
    "DjWave": dict(beats=4, phase=0.2),
    "Hakken": dict(beats=2, phase=0.0), "Jumpstyle": dict(beats=4, phase=0.0),
    "JumpstyleMirror": dict(beats=4, phase=0.0), "RunningMan": dict(beats=2, phase=0.0),
    "TStep": dict(beats=4, phase=0.0), "Stomp": dict(beats=2, phase=0.0),
    "Jacking": dict(beats=4, phase=0.0), "CuttingShapes": dict(beats=4, phase=0.0),
    "BerlinSway": dict(beats=4, phase=0.0), "Liquid": dict(beats=4, phase=0.0),
    "Tutting": dict(beats=4, phase=0.0), "Waacking": dict(beats=4, phase=0.0),
    "ShuffleKick": dict(beats=2, phase=0.0), "HeelTurn": dict(beats=4, phase=0.0),
    "SteelStomp": dict(beats=4, phase=0.0), "HardstyleKick": dict(beats=2, phase=0.0),
}
# Hina's DjHandsUp and DjPoint pulse 0.6 s apart, a little slower than NOMINAL_BPM's beat: their
# phase puts the first pulse's run-up on a beat, and the beat-check of their dips is waived.
LOOSE_HITS = {"DjHandsUp", "DjPoint"}
TEMPO_FOLD = 2     # a base tempo may sit at NOMINAL_BPM, half it or double it (a move counted
                   # in half or double time)

def check_beats(name, period, loop, frames, table=None):
    """BEATS: a whole number of beats per loop, its base tempo NOMINAL_BPM or a TEMPO_FOLD
    fold of it, each beat on a 60 fps frame, the phase on a frame in [0, period), and every
    dip of the body (a keyframe lower than both its neighbours) on a beat."""
    entry = (BEATS if table is None else table).get(name)
    if entry is None:
        return ["no BEATS entry"], None
    errs = []
    beats, phase = entry["beats"], entry["phase"]
    if not isinstance(beats, int) or beats < 1:
        return [f"beats {beats!r} is not a whole number"], None
    beat = period / beats
    base = 60 / beat
    if not any(abs(base - NOMINAL_BPM * f) < 1e-6 for f in (1 / TEMPO_FOLD, 1, TEMPO_FOLD)):
        errs.append(f"base tempo {base:g} BPM is not {NOMINAL_BPM} or a fold of it")
    if not on_frame(beat):
        errs.append(f"a beat of {beat:g} s is not on {FPS} fps frames")
    if not (0 <= phase < period) or not on_frame(phase):
        errs.append(f"phase {phase} is not a {FPS} fps frame in [0, {period})")
    if name not in LOOSE_HITS:
        ys = [f["pose"]["LowerTorso"][1][1] for f in frames]
        n = len(frames) - 1 if loop else len(frames)
        for i in range(n):
            if not loop and i in (0, len(frames) - 1):
                continue
            before, after = ys[(i - 1) % n], ys[(i + 1) % n]
            if ys[i] < before - 1e-9 and ys[i] < after - 1e-9:
                k = (frames[i]["t"] - phase) / beat
                if abs(k - round(k)) > 1e-6:
                    errs.append(f"the dip at t={frames[i]['t']} is off the beat (phase {phase})")
    return errs, base


DANCE_BEATS = os.path.join(REPO, "studio", "club", "client", "DanceBeats.luau")


def dance_beats_luau(periods, dj_beats):
    """DanceBeats.luau: each club animation's (and each DJ gear loop's, dj_beats: the DJ set's DJ_BEATS) authored loop
    length, beats, phase and whether it is airborne."""
    lines = ["--!strict",
             "-- DanceBeats: generated by studio/anim/build_anims.py from its BEATS table; never edit by hand,",
             "-- change BEATS there and re-run it. For each club animation (ANIMATIONS there; DJ_BEATS, the DJ gear loops): period, the",
             "-- seconds of one loop as authored; beats, the beats in it; phase, the seconds into the loop where",
             "-- beat 0 (the move's hit) falls; airborne, whether it leaves the floor (AIRBORNE there). A move's",
             "-- base tempo is 60 * beats / period BPM.",
             "export type Beat = { period: number, beats: number, phase: number, airborne: boolean }",
             "local beats: { [string]: Beat } = {"]
    for name in list(ANIMATIONS) + list(dj_beats):
        e = BEATS[name] if name in ANIMATIONS else dj_beats[name]
        airborne = "true" if name in AIRBORNE else "false"
        lines.append(f"\t{name} = {{ period = {num(periods[name])}, beats = {e['beats']}, phase = {num(e['phase'])},"
                     f" airborne = {airborne} }},")
    return "\n".join(lines + ["}", "return table.freeze(beats) :: { [string]: Beat }", ""])


def build_dances(periods):
    """Builds, checks and writes ANIMATIONS: the HARDSTYLE ones into HARDSTYLE_DIR, the SHOP ones into SHOP_DIR, the
    rest into OUT_DIR. Each one's period goes in periods for DanceBeats. Returns whether a check failed."""
    failed = False
    for name, build in ANIMATIONS.items():
        period, loop, frames = build()
        periods[name] = period
        errs, info = check(name, period, loop, frames, name in AIRBORNE)
        beat_errs, base = check_beats(name, period, loop, frames)
        errs += beat_errs
        if base is not None:
            info += f", {BEATS[name]['beats']} beats at {base:g} BPM"
        status = "ok" if not errs else "FAIL"
        print(f"{name:15s} {period:.2f}s loop={str(loop).lower():5s} keys={len(frames):2d}  {info}  {status}")
        for e in errs:
            print("    " + e)
        failed |= bool(errs)
        folder = HARDSTYLE_DIR if name in HARDSTYLE else SHOP_DIR if name in SHOP else OUT_DIR
        write_animation(folder, name, loop, frames)
    return failed
