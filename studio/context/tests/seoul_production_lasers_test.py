#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_production_lasers.py: the inner columns, the mirrored stand-off, the free
sectors and the wall fan's choice among them, the reach to the drum, a speaker aim, a pylon's layout order and targets,
and the beam samples' breaches. Prints a FAIL line per failure and one DONE line, and exits nonzero on a failure.
Run from the repo root: python3 studio/context/tests/seoul_production_lasers_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_production_lasers as lz  # noqa: E402

TOL = 1e-6
PYLONS = 8
PYLON_R = 170.0
DRUM_R = 250.0
failures = []


def check(label, ok, detail=""):
    if not ok:
        failures.append(label)
        print("FAIL %s%s" % (label, ": " + detail if detail else ""))


def compound(i):
    """A compound on a regular ring, its Yaw outward, its columns a 10-stud square about its centre."""
    a = (i - 1) * 360.0 / PYLONS
    ux, uy = math.cos(math.radians(a)), math.sin(math.radians(a))
    c = (PYLON_R * ux, PYLON_R * uy, 0.0)
    columns = []
    for n, (p, q) in enumerate(((-5, -5), (-5, 5), (5, -5), (5, 5)), 1):
        xy = (c[0] + p * ux - q * uy, c[1] + p * uy + q * ux, 0.0)
        columns.append(dict(Id="col.%d.%d" % (i, n), A=xy, B=xy, W=1, H=1))
    mods = [dict(Id="mod.%d.%d" % (i, n), C=(c[0] + 10 * ux, c[1] + 10 * uy, 76.0 - 2.5 * n), S=(6.4, 3.3, 2.0))
            for n in range(8)]
    land = dict(Id="land.%d" % i, C=(c[0], c[1], 65.0), S=(7.5, 7.5, 0.5), Yaw=a)
    return dict(Index=i, Centre=c, Yaw=a, Pylon=dict(Columns=columns, Platforms=[land], Array=dict(Modules=mods)))


def own_lasers(comp):
    """A pylon's two lasers on its fourth column, 3 out along the Yaw and 2 to the side."""
    a = lz.inner_lens(comp["Pylon"]["Columns"][3]["A"], comp["Yaw"] + 180.0, comp["Centre"], (3.0, 2.0))
    return [dict(Position=dict(x=a[0], y=a[1], z=z), Mount=comp["Pylon"]["Columns"][3]["Id"]) for z in (65.0, 72.0)]


def test_placement():
    comp = compound(1)
    inner = lz.inner_columns(comp["Pylon"]["Columns"], (0.0, 0.0))
    check("inner_columns: the two nearest the centre, by id", [c["Id"] for c in inner] == ["col.1.1", "col.1.2"])
    off = lz.stand_off((3.0, 4.0), (1.0, 1.0), 0.0)
    check("stand_off: along the yaw and across it", abs(off[0] - 2) < TOL and abs(off[1] - 3) < TOL, repr(off))
    lens = lz.inner_lens((165.0, 5.0), 0.0, (170.0, 0.0), (3.7, 2.8))
    check("inner_lens: inward along the yaw, away from the compound's axis",
          abs(lens[0] - 161.3) < TOL and abs(lens[1] - 7.8) < TOL, repr(lens))


def test_sectors():
    check("free_sectors: the gaps", lz.free_sectors([(10, 20), (40, 50)], 90) == [(0.0, 10), (20, 40), (50, 90)])
    check("free_sectors: overlaps merge", lz.free_sectors([(-5, 20), (15, 30)], 90) == [(30, 90)])
    box = dict(C=(-100.0, 50.0, 0.0), S=(8.0, 8.0, 1.0), Yaw=0.0)
    off = lz.wall_offset((0.0, 0.0), 180.0, -1, [box], lz.WALL_FAN)
    check("wall_offset: the middle of a free sector", 0 < off < lz.WALL_SECTOR_MAX, repr(off))
    wall = [dict(C=(-100.0 * math.cos(math.radians(a)), 100.0 * math.sin(math.radians(a)), 0.0), S=(8.0, 8.0, 1.0),
                 Yaw=0.0) for a in range(0, 91, 5)]
    try:
        lz.wall_offset((0.0, 0.0), 180.0, -1, wall, lz.WALL_FAN)
        check("wall_offset: raises when no sector fits", False)
    except ValueError:
        pass


def test_aims():
    r = lz.drum_reach((100.0, 0.0), 180.0, 0.0, 0.0, (0.0, 0.0), DRUM_R)
    check("drum_reach: the far crossing plus the margin", abs(r - (350 + lz.DRUM_MARGIN)) < TOL, repr(r))
    module = dict(C=(100.0, 0.0, 10.0), S=(6.0, 3.0, 2.0))
    a = lz.speaker_aim((0.0, 0.0, 10.0), module)
    check("speaker_aim: yaw, level tilt, reach", abs(a["Yaw"]) < TOL and abs(a["Tilt"]) < TOL
          and abs(a["Reach"] - 100) < TOL, repr(a))
    check("speaker_aim: the module's width as a fan", abs(a["Fan"] - 2 * math.degrees(math.atan(3 / 100))) < TOL)


def test_layout():
    comps = [compound(i) for i in range(1, PYLONS + 1)]
    rows = lz.pylon_layout(1, comps, (0.0, 0.0), DRUM_R, own_lasers(comps[0]))
    want = lz.drum_reach(rows[0]["Lens"], rows[0]["Yaw"], lz.WALL_FAN, lz.WALL_TILT, (0.0, 0.0), DRUM_R) + lz.BEHIND_DRUM
    check("layout: a wall lens reaches behind the drum", abs(rows[0]["Reach"] - want) < TOL, repr(rows[0]["Reach"]))
    check("layout: wall, wall, speaker, speaker", [r["Aim"] for r in rows]
          == [lz.AIM["Wall"], lz.AIM["Wall"], lz.AIM["Speaker"], lz.AIM["Speaker"]])
    check("layout: on the two inner columns in turn", [r["Column"] for r in rows]
          == ["col.1.1", "col.1.2", "col.1.1", "col.1.2"])
    check("layout: the lower lens the wall's, the upper the speaker's", [r["Lens"][2] for r in rows]
          == [65.0, 65.0, 72.0, 72.0])
    check("layout: the speakers at the steps' pylons, second from the top", [r["AimSpeaker"] for r in rows[2:]]
          == ["mod.%d.1" % (1 + s) for s in lz.SPEAKER_STEPS])
    check("layout: wrapped pylons", [r["AimSpeaker"] for r in lz.pylon_layout(
        7, comps, (0.0, 0.0), DRUM_R, own_lasers(comps[6]))[2:]] == ["mod.2.1", "mod.4.1"])
    check("ring_azimuths: the count, from the first",
          len(lz.ring_azimuths()) == lz.RING_DOWN_COUNT and lz.ring_azimuths()[0] == lz.RING_DOWN_FIRST)


def test_breaches():
    box = lz.landing_box(dict(C=(50.0, 0.0, 60.0), S=(8.0, 8.0, 1.0), Yaw=0.0), 6.5)
    check("landing_box: the top plus the clearance", box["Limit"] == 67.0)
    level = ((1.0, 0.0, 0.0), 100.0)
    check("beam_breaches: over a landing below its limit",
          len(lz.beam_breaches((0.0, 0.0, 66.0), [level], [box], 17.0, 1.0)) > 0)
    check("beam_breaches: over it above its limit", lz.beam_breaches((0.0, 0.0, 68.0), [level], [box], 17.0, 1.0) == [])
    check("beam_breaches: ended before it",
          lz.beam_breaches((0.0, 0.0, 66.0), [((1.0, 0.0, 0.0), 40.0)], [box], 17.0, 1.0) == [])
    check("beam_breaches: under the least height", len(lz.beam_breaches((0.0, 0.0, 10.0), [level], [], 17.0, 1.0)) > 0)
    sweep = lz.sweep_offsets(15, 0.5)
    check("sweep_offsets: both edges", sweep[0] == -7.5 and sweep[-1] == 7.5)


test_placement()
test_sectors()
test_aims()
test_layout()
test_breaches()
print("DONE seoul_production_lasers: %d failed" % len(failures))
sys.exit(1 if failures else 0)
