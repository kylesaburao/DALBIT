#!/usr/bin/env python3
"""The shared tower kit's seal glyphs (studio/context/seoul_towerkit_glyphs.py): each name's strokes against its
drawing and the seal-script rules (one stroke width, no overlaps, a uniform gap). Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_glyphs_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_towerkit_glyphs as G  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402

TOL = 1e-9   # unit-square float agreement


def names():
    return (G.NAME_GUST, G.NAME_NEEDLE, G.NAME_SKYGATE)


def overlap(a, b):
    """How far two rects overlap along x and along y (negative: the gap between them)."""
    return min(a[2], b[2]) - max(a[0], b[0]), min(a[3], b[3]) - max(a[1], b[1])


def render(key):
    """The name's grid drawn back from its strokes."""
    side = G.modules(key)
    cells = [[G.BLANK] * side for _ in range(side)]
    for x0, y0, x1, y1 in G.strokes(key):
        for c in range(round(x0 * side), round(x1 * side)):
            for r in range(side - round(y1 * side), side - round(y0 * side)):
                cells[r][c] = G.INK
    return tuple("".join(row) for row in cells)


def check_names():
    """Catches a name key that isn't the tower's, or Hangul that isn't the tower's name."""
    ok = set(names()) == set(V.TOWER_KEYS) and all(G.HANGUL[k] == V.HANGUL[k] for k in names())
    return ok, "the three name keys are the towers' keys, with their Hangul (%s)" % (
        ", ".join(G.HANGUL[k] for k in names()))


def check_round_trip():
    """Catches the cut dropping, doubling or moving a module: the strokes redraw the name's grid exactly."""
    bad = [G.HANGUL[k] for k in names() if render(k) != G.ART[k]]
    return len(bad) == 0, "every name's strokes redraw its grid exactly (off: %s)" % (bad,)


def check_inside():
    """Catches a stroke outside the unit square (the seal would put it in the margin or past the block)."""
    bad = [G.HANGUL[k] for k in names()
           if any(r[0] < -TOL or r[1] < -TOL or r[2] > 1 + TOL or r[3] > 1 + TOL or r[0] >= r[2] or r[1] >= r[3]
                  for r in G.strokes(k))]
    return len(bad) == 0, "every stroke is a proper rect inside the unit square (off: %s)" % (bad,)


def check_width():
    """Catches a stroke thicker or thinner than the name's one module (strokes of two widths)."""
    bad = []
    for k in names():
        m = 1 / G.modules(k)
        bad += [(G.HANGUL[k], r) for r in G.strokes(k) if abs(min(r[2] - r[0], r[3] - r[1]) - m) > TOL]
    return len(bad) == 0, "every stroke is one module wide (off: %s)" % (bad[:4],)


def check_no_overlap():
    """Catches two strokes overlapping (a crossing not split into abutting bars: coplanar white faces)."""
    bad = []
    for k in names():
        s = G.strokes(k)
        bad += [(G.HANGUL[k], i, j) for i in range(len(s)) for j in range(i + 1, len(s))
                if min(overlap(s[i], s[j])) > TOL]
    return len(bad) == 0, "no two strokes overlap (off: %s)" % (bad[:4],)


def check_gap():
    """Catches strokes closer than one module without joining, or touching only at a corner: every pair either abuts
    along an edge (a turn or a split crossing) or stands at least one module clear (the uniform gap)."""
    bad = []
    for k in names():
        m = 1 / G.modules(k)
        s = G.strokes(k)
        for i in range(len(s)):
            for j in range(i + 1, len(s)):
                ox, oy = overlap(s[i], s[j])
                abut = (abs(ox) <= TOL and oy > TOL) or (abs(oy) <= TOL and ox > TOL)
                clear = ox <= -m + TOL or oy <= -m + TOL
                if not (abut or clear):
                    bad.append((G.HANGUL[k], i, j))
    return len(bad) == 0, "every two strokes abut along an edge or stand a module clear (off: %s)" % (bad[:4],)


def check_unknown():
    """Catches an unknown name drawing nothing instead of failing."""
    try:
        G.strokes("Nowhere")
    except ValueError:
        return True, "an unknown name key raises ValueError"
    return False, "an unknown name key raises ValueError"


def main():
    results = [check_names(), check_round_trip(), check_inside(), check_width(), check_no_overlap(), check_gap(),
               check_unknown()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
