#!/usr/bin/env python3
"""The kit's lattice screens (studio/context/seoul_towerkit_lattice.py), at the slot's real screen size (SLOT_W less
the frame both sides) and at a wide panel: every bar inside the panel, each pattern non-empty and distinct from the
others, the same bars on every call, the X screen's two diagonals, and an unknown pattern refused.
Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_lattice_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
from __future__ import annotations

import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_towerkit_lattice as LT  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402

SCREEN = (V.SLOT_W - 2 * V.FRAME_W, 50 * V.LATTICE_CELL)   # a slot's screen opening, a tall span
WIDE = (7 * V.LATTICE_CELL, 5 * V.LATTICE_CELL)            # a panel wider than a cell, so every motif shows whole
PANELS = (SCREEN, WIDE)


def check_inside() -> tuple[bool, str]:
    """Catches a bar that pokes out of the frame's opening (a clip error)."""
    for w, h in PANELS:
        for pattern in V.PATTERNS:
            for seg in LT.bars(pattern, w, h):
                for x, y in seg:
                    if not (0 <= x <= w and 0 <= y <= h):
                        return False, "%s at %r x %r: a bar end %r outside the panel" % (pattern, w, h, (x, y))
    return True, "every bar of every pattern stays inside the panel"


def check_patterns() -> tuple[bool, str]:
    """Catches a pattern that draws nothing at a slot's real size, or two towers drawing the same screen."""
    for w, h in PANELS:
        drawn = {p: frozenset(LT.bars(p, w, h)) for p in V.PATTERNS}
        for p, segs in drawn.items():
            if len(segs) == 0:
                return False, "%s draws no bar at %r x %r" % (p, w, h)
        if len(set(drawn.values())) != len(V.PATTERNS):
            return False, "two patterns draw the same bars at %r x %r" % (w, h)
    return True, "each pattern draws bars, and the %d differ, at the slot's screen and a wide panel" % len(V.PATTERNS)


def check_deterministic() -> tuple[bool, str]:
    """Catches any order or randomness leaking into the bars (a rebuild must write the same rows)."""
    for w, h in PANELS:
        for p in V.PATTERNS:
            if LT.bars(p, w, h) != LT.bars(p, w, h):
                return False, "%s gives different bars on two calls" % p
    return True, "the same bars, in the same order, on every call"


def check_x() -> tuple[bool, str]:
    """Catches the X screen drawing anything but its panel's two diagonals, corner to corner."""
    for w, h in PANELS:
        want = {((0.0, 0.0), (w, h)), ((0.0, h), (w, 0.0))}
        if set(LT.bars(V.PATTERN_X, w, h)) != want:
            return False, "x at %r x %r draws %r" % (w, h, LT.bars(V.PATTERN_X, w, h))
    return True, "x draws one X per panel, corner to corner"


def check_refuses() -> tuple[bool, str]:
    """Catches a typo'd pattern or an empty panel building silently."""
    for args in (("lattice", 10, 10), (V.PATTERN_BITSAL, 0, 10), (V.PATTERN_BITSAL, 10, -1)):
        try:
            LT.bars(*args)
        except ValueError:
            continue
        return False, "bars%r did not raise" % (args,)
    return True, "an unknown pattern and a non-positive panel raise"


def main() -> int:
    failed = 0
    for check in (check_inside, check_patterns, check_deterministic, check_x, check_refuses):
        ok, msg = check()
        print("%s %s: %s" % ("PASS" if ok else "FAIL", check.__name__, msg))
        failed += 0 if ok else 1
    print("ALL PASS" if failed == 0 else "%d FAILED" % failed)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
