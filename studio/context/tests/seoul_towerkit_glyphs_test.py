#!/usr/bin/env python3
"""The shared tower kit's seal glyphs (studio/context/seoul_towerkit_glyphs.py): each name's strokes against its
drawing and the seal-script rules (one stroke width, no overlaps, every gap at least a stroke, no two jamo touching,
each syllable in its box). Run from the repo root:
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
# the separate ink pieces each name draws: one per jamo, ㅎ three (tick, bar, ring)
PIECES = {G.NAME_GUST: 5, G.NAME_NEEDLE: 5, G.NAME_SKYGATE: 10}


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


def abut(a, b):
    """Two strokes share an edge over a length (a turn or a split crossing: one piece of ink)."""
    ox, oy = overlap(a, b)
    return (abs(ox) <= TOL and oy > TOL) or (abs(oy) <= TOL and ox > TOL)


def clearance(a, b):
    """The clear gap between two strokes: the larger of the two axes' gaps (negative when they overlap)."""
    ox, oy = overlap(a, b)
    return max(-ox, -oy)


def pieces(rects):
    """The strokes grouped into pieces of ink: strokes joined through shared edges."""
    group = list(range(len(rects)))

    def root(i):
        while group[i] != i:
            i = group[i]
        return i

    for i in range(len(rects)):
        for j in range(i + 1, len(rects)):
            if abut(rects[i], rects[j]):
                group[root(i)] = root(j)
    out = {}
    for i in range(len(rects)):
        out.setdefault(root(i), []).append(i)
    return list(out.values())


def inside(r, box):
    return r[0] >= box[0] - TOL and r[1] >= box[1] - TOL and r[2] <= box[2] + TOL and r[3] <= box[3] + TOL


def syllable_of(key, r):
    """The index of the one syllable box holding stroke r (None when none or several do)."""
    found = [i for i, (_, box) in enumerate(G.SYLLABLES[key]) if inside(r, box)]
    return found[0] if len(found) == 1 else None


def check_gap():
    """Catches strokes closer than a stroke without joining, or touching only at a corner: every two strokes abut
    along an edge or stand at least one module clear. Prints the measured gaps in modules, within a syllable and
    between syllables."""
    bad, measured = [], []
    for k in names():
        side = G.modules(k)
        s = G.strokes(k)
        near = {True: None, False: None}   # same syllable -> the smallest clear gap, in modules
        for i in range(len(s)):
            for j in range(i + 1, len(s)):
                if abut(s[i], s[j]):
                    continue
                gap = clearance(s[i], s[j]) * side
                if gap < 1 - TOL:
                    bad.append((G.HANGUL[k], i, j))
                same = syllable_of(k, s[i]) == syllable_of(k, s[j])
                near[same] = gap if near[same] is None else min(near[same], gap)
        measured.append("%s %g within a syllable, %g between" % (G.HANGUL[k], near[True], near[False]))
    return len(bad) == 0, "every two strokes abut or stand >= 1 module clear (gaps: %s; off: %s)" % (
        "; ".join(measured), bad[:4])


def check_pieces():
    """Catches two jamo touching (ㅂ's stem against ㅏ's, ㄹ's bar run into ㅡ): the strokes fall into exactly the
    name's pieces of ink, one per jamo."""
    got = {k: len(pieces(G.strokes(k))) for k in names()}
    bad = [(G.HANGUL[k], got[k], PIECES[k]) for k in names() if got[k] != PIECES[k]]
    return len(bad) == 0, "each name draws its jamo as separate pieces (%s; off: %s)" % (
        ", ".join("%s %d" % (G.HANGUL[k], got[k]) for k in names()), bad)


def check_syllables():
    """Catches a syllable box missing or a stroke outside its syllable (a jamo straying into the next syllable): one
    box per syllable, in HANGUL's order, and every stroke inside exactly one box."""
    bad = []
    for k in names():
        if "".join(syl for syl, _ in G.SYLLABLES[k]) != G.HANGUL[k]:
            bad.append((G.HANGUL[k], "boxes"))
        bad += [(G.HANGUL[k], i) for i, r in enumerate(G.strokes(k)) if syllable_of(k, r) is None]
    return len(bad) == 0, "one box per syllable, every stroke inside exactly one (off: %s)" % (bad[:4],)


def check_unknown():
    """Catches an unknown name drawing nothing instead of failing."""
    try:
        G.strokes("Nowhere")
    except ValueError:
        return True, "an unknown name key raises ValueError"
    return False, "an unknown name key raises ValueError"


def main():
    results = [check_names(), check_round_trip(), check_inside(), check_width(), check_no_overlap(), check_gap(),
               check_pieces(), check_syllables(), check_unknown()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
