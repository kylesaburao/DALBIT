#!/usr/bin/env python3
"""The shared tower kit's pier and slot rule (studio/context/seoul_towerkit_rhythm.py). Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_rhythm_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_towerkit_rhythm as R  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402

TOL = 1e-9
STEP = 0.5          # studs: the face lengths tried step by this
LONGEST = 600       # studs: past the widest face brief 60 names


def lengths():
    return [k * STEP for k in range(1, int(LONGEST / STEP) + 1)]


def check_spans():
    """Catches a slot not SLOT_W wide, or an inner pier not PIER_SLOTS slots wide."""
    for L in lengths():
        s = R.slots(L)
        if any(abs((b - a) - V.SLOT_W) > TOL for a, b in s):
            return False, f"a slot isn't SLOT_W wide on a {L} face"
        if any(abs((s[i + 1][0] - s[i][1]) - V.PIER_SLOTS * V.SLOT_W) > TOL for i in range(len(s) - 1)):
            return False, f"an inner pier isn't PIER_SLOTS * SLOT_W on a {L} face"
    return True, "slots SLOT_W wide, inner piers PIER_SLOTS * SLOT_W"


def check_centred():
    """Catches an off-centre run or an end pier thinner than a pier."""
    for L in lengths():
        s = R.slots(L)
        if len(s) == 0:
            continue
        left, right = s[0][0], L - s[-1][1]
        if abs(left - right) > TOL or left < R.PIER_W - TOL or abs(left - R.end_pier(L)) > TOL:
            return False, f"end piers {left}, {right} on a {L} face"
    return True, "the run centred, both end piers equal and at least a pier wide"


def check_most():
    """Catches a face given fewer slots than fit (one more slot would still leave pier-wide ends)."""
    for L in lengths():
        n = len(R.slots(L))
        if (n + 1) * V.SLOT_W + n * R.PIER_W + 2 * R.PIER_W <= L - TOL:
            return False, f"{n} slots on a {L} face, where {n + 1} fit"
    return True, "every face gets as many slots as fit"


def check_short():
    """Catches a slot on a face too short for one (a chamfer-sized face)."""
    short = 2 * R.PIER_W + V.SLOT_W - STEP
    return R.slots(short) == [] and R.end_pier(short) == short / 2, f"a {short} face gets no slot, all pier"


def main():
    results = [check_spans(), check_centred(), check_most(), check_short()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
