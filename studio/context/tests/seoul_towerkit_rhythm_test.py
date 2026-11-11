#!/usr/bin/env python3
"""The shared tower kit's pier and slot rule (studio/context/seoul_towerkit_rhythm.py): the slots and end piers, and
kept_piers' symmetric keep rule. Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_rhythm_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
from __future__ import annotations

import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_towerkit_rhythm as R  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402

TOL = 1e-9
STEP = 0.5          # studs: the face lengths tried step by this
LONGEST = 600       # studs: past the widest face brief 60 names
KEEP_TWO = 2        # the junction zone's keep_every (the director's runs are stated for it)
KEEP_STEPS = (1, 2, 3)   # the keep_every values tried
PIER_COUNTS = 16    # pier counts tried: 1 up to this (exclusive)


def lengths() -> list[float]:
    return [k * STEP for k in range(1, int(LONGEST / STEP) + 1)]


def check_spans() -> tuple[bool, str]:
    """Catches a slot not SLOT_W wide, or an inner pier not PIER_SLOTS slots wide."""
    for L in lengths():
        s = R.slots(L)
        if any(abs((b - a) - V.SLOT_W) > TOL for a, b in s):
            return False, f"a slot isn't SLOT_W wide on a {L} face"
        if any(abs((s[i + 1][0] - s[i][1]) - V.PIER_SLOTS * V.SLOT_W) > TOL for i in range(len(s) - 1)):
            return False, f"an inner pier isn't PIER_SLOTS * SLOT_W on a {L} face"
    return True, "slots SLOT_W wide, inner piers PIER_SLOTS * SLOT_W"


def check_centred() -> tuple[bool, str]:
    """Catches an off-centre run or an end pier thinner than a pier."""
    for L in lengths():
        s = R.slots(L)
        if len(s) == 0:
            continue
        left, right = s[0][0], L - s[-1][1]
        if abs(left - right) > TOL or left < R.PIER_W - TOL or abs(left - R.end_pier(L)) > TOL:
            return False, f"end piers {left}, {right} on a {L} face"
    return True, "the run centred, both end piers equal and at least a pier wide"


def check_most() -> tuple[bool, str]:
    """Catches a face given fewer slots than fit (one more slot would still leave pier-wide ends)."""
    for L in lengths():
        n = len(R.slots(L))
        if (n + 1) * V.SLOT_W + n * R.PIER_W + 2 * R.PIER_W <= L - TOL:
            return False, f"{n} slots on a {L} face, where {n + 1} fit"
    return True, "every face gets as many slots as fit"


def check_short() -> tuple[bool, str]:
    """Catches a slot on a face too short for one (a chamfer-sized face)."""
    short = 2 * R.PIER_W + V.SLOT_W - STEP
    return R.slots(short) == [] and R.end_pier(short) == short / 2, f"a {short} face gets no slot, all pier"


def openings(kept: tuple[bool, ...]) -> list[int]:
    """The slots each opening spans: the gaps between consecutive kept piers."""
    at = [k for k, keep in enumerate(kept) if keep]
    return [b - a for a, b in zip(at, at[1:])]


def check_kept_runs() -> tuple[bool, str]:
    """Catches a keep rule counted from one end only (2, 2, 2, 1 on 7 slots; 2, 2, 1 on 5) instead of symmetric on
    the face: the director's runs (brief 60) are 2, 3, 2 on 7 slots and 2, 1, 2 on 5."""
    want = {7: [2, 3, 2], 5: [2, 1, 2]}
    got = {n: openings(R.kept_piers(n + 1, KEEP_TWO)) for n in want}
    return got == want, "keep_every %d on 7 and 5 slots: openings %r (want %r)" % (KEEP_TWO, got, want)


def check_kept_piers() -> tuple[bool, str]:
    """Catches a keep rule that drops an end pier, isn't symmetric on the face, keeps a pier within keep_every of an
    end, leaves a pier out at keep_every 1, or accepts keep_every 0."""
    for count in range(1, PIER_COUNTS):
        for k in KEEP_STEPS:
            kept = R.kept_piers(count, k)
            if len(kept) != count or not (kept[0] and kept[-1]) or kept != kept[::-1]:
                return False, "kept_piers(%d, %d) = %r" % (count, k, kept)
            if k == 1 and not all(kept):
                return False, "kept_piers(%d, 1) leaves a pier out" % count
            if any(kept[i] for i in range(1, min(k, count // 2))):
                return False, "kept_piers(%d, %d) keeps a pier within keep_every of an end" % (count, k)
    try:
        R.kept_piers(PIER_COUNTS, 0)
    except ValueError:
        return True, "end piers always kept, symmetric, every keep_every-th from each end; 0 raises"
    return False, "kept_piers(%d, 0) did not raise" % PIER_COUNTS


def main() -> int:
    results = [check_spans(), check_centred(), check_most(), check_short(), check_kept_runs(), check_kept_piers()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
