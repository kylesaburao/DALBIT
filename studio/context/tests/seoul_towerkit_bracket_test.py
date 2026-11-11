#!/usr/bin/env python3
"""The shared tower kit's bracket sets (studio/context/seoul_towerkit_bracket.py), measured from the rows they write
(seoul_rows' own transform): the Kit's values leave the arms room, the top arm reaches the band's proud face, sets on
neighbouring piers never overlap, no face lies on the pier face's plane, nothing floats.
Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_bracket_test.py
Prints PASS or FAIL per check, the parts per set, then ALL PASS or the failure count; exits 1 on a failure.

The geometry checks run with the Kit's BRACKET_STEP when the Kit leaves the arms room, else with the largest even step
that does ((BAND_PROUD - EDGE_BRONZE_D) / BRACKET_TIERS, derived, never a literal) and say so; the Kit check fails on
its own either way.
"""
import math
import sys
from dataclasses import dataclass
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_bracket as B  # noqa: E402
import seoul_towerkit_rhythm as R  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

PREFIX = "Test"
TOL = 1e-6           # studs: float agreement
TOUCH = 1e-4         # studs: parts this near count as touching
TOP_Z = 100.0        # the band's underside in the checks: any height does
FACE_PITCHES = 6     # a test face this many slot pitches long, so it has several piers


@dataclass(frozen=True)
class Pier:
    centre: tuple
    width: float
    normal: tuple


def kit_check():
    """Catches Kit values that leave the bottom arm no reach out of its bearing plate (the brief's top arm at
    BAND_PROUD with BRACKET_TIERS arms each BRACKET_STEP shorter)."""
    try:
        B.layout(B.PIER_W)
        return True, "Kit leaves the arms room: (BRACKET_TIERS - 1) * BRACKET_STEP + EDGE_BRONZE_D < BAND_PROUD"
    except ValueError as e:
        return False, str(e)


KIT_RESULT = kit_check()   # taken before any step is derived for the geometry checks
KIT_OK = KIT_RESULT[0]
if not KIT_OK:
    V.BRACKET_STEP = (V.BAND_PROUD - B.PLATE_T) / V.BRACKET_TIERS
STEP_NOTE = "Kit's BRACKET_STEP" if KIT_OK else f"derived step {V.BRACKET_STEP:.3f} (the Kit's doesn't fit)"


def piers_on_face():
    """The rhythm's piers along a face on plan y = 0 facing -y (x from 0), as the skin would hand them over."""
    length = FACE_PITCHES * R.PITCH
    slots = R.slots(length)
    edges = [0.0] + [s for slot in slots for s in slot] + [length]
    return [Pier(((a + b) / 2, 0.0, TOP_Z), b - a, (0.0, -1.0)) for a, b in zip(edges[::2], edges[1::2])]


def build(piers):
    rows = SR.RowWriter()
    parent = rows.model(PREFIX, stream=SR.STREAM_PERSISTENT)
    sink = SK.Sink(rows, TR.HouseIds(), parent, PREFIX, SR.STREAM_PERSISTENT)
    return rows, sink, B.brackets(sink, piers, TOP_Z)


PIERS = piers_on_face()
ROWS, SINK, PARTS = build(PIERS)
PER_SET = len(PARTS) // len(PIERS)
SETS = [PARTS[k * PER_SET:(k + 1) * PER_SET] for k in range(len(PIERS))]


def bounds(i):
    pts = ROWS.corners(i)
    return tuple(min(p[k] for p in pts) for k in range(3)), tuple(max(p[k] for p in pts) for k in range(3))


def overlap(a, b, tol):
    return all(a[0][k] < b[1][k] - tol and b[0][k] < a[1][k] - tol for k in range(3))


def touch(a, b):
    return all(a[0][k] <= b[1][k] + TOUCH and b[0][k] <= a[1][k] + TOUCH for k in range(3))


def check_count():
    """Catches a set with a part count other than its stated BRACKET_SET_PARTS."""
    ok = len(PARTS) == len(PIERS) * B.BRACKET_SET_PARTS and SINK.counts() == {V.PIECE_BRACKET: len(PARTS)}
    return ok, f"{B.BRACKET_SET_PARTS} parts a set over {len(PIERS)} piers ({len(PARTS)})"


def check_reach():
    """Catches a top arm short of or past the band's proud face, or not under the band (measured from rows)."""
    finish = SR.FIELDS[SR.KEY_PARTS].index("finish")
    worst = 0.0
    for parts in SETS:
        oak = [bounds(i) for i in parts if ROWS.part(i)[finish] == V.OAK]
        top = max(oak, key=lambda b: b[1][2])
        worst = max(worst, abs(-top[0][1] - V.BAND_PROUD), abs(top[1][2] - TOP_Z))
        worst = max(worst, max(b[1][2] for b in map(bounds, parts)) - TOP_Z)
    return worst < TOL, f"top arm reaches BAND_PROUD {V.BAND_PROUD} with its top at the band's underside, {STEP_NOTE}"


def check_apart():
    """Catches two sets (neighbouring piers) overlapping, or a set wider than its pier."""
    boxes = [[bounds(i) for i in parts] for parts in SETS]
    clash = sum(1 for a in range(len(boxes)) for b in range(a + 1, len(boxes))
                for p in boxes[a] for q in boxes[b] if overlap(p, q, TOL))
    wide = sum(1 for pier, bs in zip(PIERS, boxes)
               if max(b[1][0] for b in bs) - min(b[0][0] for b in bs) > pier.width + TOL)
    return clash == 0 and wide == 0, f"sets apart ({clash} overlaps) and within their piers ({wide} too wide)"


def check_face_plane():
    """Catches a bracket face on the pier face's plane (y = 0 here), where it would z-fight with the pier."""
    on = sum(1 for i in PARTS for y in (bounds(i)[0][1], bounds(i)[1][1]) if abs(y) < TOL)
    return on == 0, f"no bracket face on the pier face's plane ({on})"


def check_laps():
    """Catches two parts of a set that lap (arm into plate) sharing a face plane on the same side, which would
    z-fight (the faces here are axis-aligned, so a shared plane is an equal bound)."""
    shared = 0
    for parts in SETS:
        bs = [bounds(i) for i in parts]
        for k, a in enumerate(bs):
            for b in bs[k + 1:]:
                if overlap(a, b, TOL) and any(abs(a[side][ax] - b[side][ax]) < TOL for side in (0, 1)
                                              for ax in range(3)):
                    shared += 1
    return shared == 0, f"lapping parts share no face plane ({shared})"


def check_floating():
    """Catches a part not tied to the pier through the set (the pier is y >= 0: its stone)."""
    loose = 0
    for parts in SETS:
        bs = {i: bounds(i) for i in parts}
        held = {i for i, b in bs.items() if b[1][1] > TOUCH}
        grew = True
        while grew:
            grew = False
            for i, b in bs.items():
                if i not in held and any(touch(b, bs[j]) for j in held):
                    held.add(i)
                    grew = True
        loose += len(bs) - len(held)
    return loose == 0, f"every part tied to the pier ({loose} loose)"


def check_turned():
    """Catches a set that doesn't follow its face's normal: on a face turned 30 degrees, the farthest corner along
    the normal is BAND_PROUD out."""
    turn = math.radians(30)
    n = (math.cos(turn), math.sin(turn))
    rows = SR.RowWriter()
    sink = SK.Sink(rows, TR.HouseIds(), rows.model(PREFIX), PREFIX, SR.STREAM_PERSISTENT)
    parts = B.bracket(sink, (10.0, 20.0, 0.0), n, TOP_Z)
    reach = max((p[0] - 10.0) * n[0] + (p[1] - 20.0) * n[1] for i in parts for p in rows.corners(i))
    return abs(reach - V.BAND_PROUD) < TOL, f"turned set reaches {reach:.4f} along its normal"


def main():
    results = [KIT_RESULT, check_count(), check_reach(), check_apart(), check_face_plane(), check_laps(),
               check_floating(), check_turned()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print(f"parts per set: {B.BRACKET_SET_PARTS} (plate, {V.BRACKET_TIERS} arms, {V.BRACKET_TIERS - 1} so-ro)")
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
