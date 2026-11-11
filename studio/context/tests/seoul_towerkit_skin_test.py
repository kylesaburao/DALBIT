#!/usr/bin/env python3
"""The kit's skin (studio/context/seoul_towerkit_skin.py) on sample faces: a main face's piers and slots where the
rhythm puts them, its glass GLASS_SET back, its dark slots deterministic per tower, cuts leaving no slot part inside
them and stopping whole slots, the glow panels named for CityLights on the night grid, a chamfer face with no slot and
its show line, and a frustum's span keeping the narrower length's slots with only the end piers widening.
Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_skin_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Callable

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_rhythm as RH  # noqa: E402
import seoul_towerkit_skin as S  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

TOL = 1e-6                 # studs: float agreement between the skin's parts and the values they come from
LEN, Z0, Z1 = 560.0, 0.0, 650.0     # the sample face: GUST's block 1 long side, one span
OUT = (0.0, -1.0)          # the sample faces run along plan +x at y 0 (CCW: outside at -y), so s is x + LEN / 2
SCREEN_FINISHES = (V.GLASS, V.BRONZE, V.GLOW, V.DARK_SCREEN)
# a frustum: NEEDLE's taper (550 at the foot to 430 at 3,000), the span between two of its tiers
FOOT, HEAD, SHAFT = 550.0, 430.0, 3000.0
SPAN = (750.0, 1500.0)
SKIP = 1.0                 # studs: how far the sample cuts reach past a slot or stay inside a pier


def face(a0: F.Point2, b0: F.Point2, a1: F.Point2, b1: F.Point2, z1: float = Z1,
         kind: str = F.FACE_MAIN) -> F.Face:
    return F.Face(0, a0, b0, a1, b1, Z0, z1, OUT, kind)


def prism(length: float, kind: str = F.FACE_MAIN) -> F.Face:
    a, b = (-length / 2, 0.0), (length / 2, 0.0)
    return face(a, b, a, b, kind=kind)


def frustum(bottom: float, top: float) -> F.Face:
    """A face whose plane leans in as it narrows (out as it widens), symmetric about x 0."""
    lean = (bottom - top) / 2
    return face((-bottom / 2, 0.0), (bottom / 2, 0.0), (-top / 2, lean), (top / 2, lean), z1=SHAFT)


def build(f: F.Face, tower: str = V.TOWER_GUST, z0: float = Z0, z1: float = Z1, cuts=(),
          pattern: str = V.PATTERN_BITSAL):
    rows = SR.RowWriter()
    sink = SK.Sink(rows, TR.HouseIds(), rows.model(tower, stream=SR.STREAM_PERSISTENT), tower, SR.STREAM_PERSISTENT)
    return rows, sink, S.skin(sink, f, z0, z1, pattern=pattern, cuts=cuts)


def parts(rows: SR.RowWriter, keep: Callable[[str], bool]) -> list[int]:
    return [i for i in range(1, rows.count() + 1) if keep(rows.part(i)[10])]


def extent(rows: SR.RowWriter, i: int, axis: int) -> tuple[float, float]:
    vals = [c[axis] for c in rows.corners(i)]
    return min(vals), max(vals)


def close(a: float, b: float) -> bool:
    return abs(a - b) <= TOL


def spans(out: S.SkinOut, length: float) -> list[tuple[float, float]]:
    """The slots' s spans along a sample face (from its start)."""
    return [(s.a[0] + length / 2, s.b[0] + length / 2) for s in out.slots]


def same(xs: list[tuple[float, float]], ys: list[tuple[float, float]]) -> bool:
    return len(xs) == len(ys) and all(close(a, c) and close(b, d) for (a, b), (c, d) in zip(xs, ys))


def check_rhythm() -> tuple[bool, str]:
    """Catches the skin re-deriving the rhythm (its slots drifting from the face query's) or misplacing the glass."""
    rows, _, out = build(prism(LEN))
    want = RH.slots(LEN)
    if len(want) == 0 or not same(spans(out, LEN), want):
        return False, "slots %r, the rhythm %r" % (spans(out, LEN)[:3], want[:3])
    widths = [RH.end_pier(LEN)] + [RH.PIER_W] * (len(want) - 1) + [RH.end_pier(LEN)]
    if len(out.piers) != len(widths) or not all(close(p.width, w) for p, w in zip(out.piers, widths)):
        return False, "pier widths %r, the rhythm's %r" % ([p.width for p in out.piers][:3], widths[:3])
    glass = sorted((x0 + LEN / 2, x1 + LEN / 2) for x0, x1 in
                   (extent(rows, i, 0) for i in parts(rows, lambda f: f == V.GLASS)))
    if not same(glass, want):
        return False, "the glass panes %r don't fill the slots" % (glass[:3],)
    return True, "%d slots and %d piers as rhythm.slots(%g) and end_pier put them, a pane in each" % (
        len(want), len(widths), LEN)


def check_glass_set() -> tuple[bool, str]:
    """Catches the glass sitting anywhere but GLASS_SET behind the pier face (item 11)."""
    rows, _, _ = build(prism(LEN))
    for i in parts(rows, lambda f: f == V.GLASS):
        front = extent(rows, i, 1)[0]
        if not close(front, V.GLASS_SET):
            return False, "a pane's outer face %g behind the pier face, not GLASS_SET %g" % (front, V.GLASS_SET)
    return True, "every pane's outer face is GLASS_SET (%g) behind the pier face" % V.GLASS_SET


def check_dark() -> tuple[bool, str]:
    """Catches a dark share that changes between builds (a rebuild flickering the night) or ignores the tower."""
    drawn = {}
    for tower in V.TOWER_KEYS:
        first = [s.lit for s in build(prism(LEN), tower)[2].slots]
        if first != [s.lit for s in build(prism(LEN), tower)[2].slots]:
            return False, "%s's dark slots differ between two builds" % tower
        want = math.floor(V.NIGHT_DARK_SHARE * len(first) + 0.5)
        if first.count(False) != want:
            return False, "%s has %d dark slots of %d, not %d" % (tower, first.count(False), len(first), want)
        drawn[tower] = tuple(first)
    if len(set(drawn.values())) == 1:
        return False, "every tower darkens the same slots"
    return True, "the same dark slots on every build, NIGHT_DARK_SHARE of them, drawn per tower"


def check_cuts() -> tuple[bool, str]:
    """Catches a slot part showing inside a cut, a cut leaving a part slot, or a cut on a pier stopping a slot."""
    plain = spans(build(prism(LEN))[2], LEN)
    s0, s1 = plain[3]
    p0, p1 = plain[5][1], plain[6][0]                                  # the pier between slots 5 and 6
    cut = ((s0 + s1) / 2, s1 + SKIP, 200.0, 260.0)                     # half a slot and a little of its pier
    on_pier = (p0 + SKIP, p1 - SKIP, 400.0, 460.0)
    rows, _, out = build(prism(LEN), cuts=(cut, on_pier))
    runs: dict[tuple[float, float], list[tuple[float, float]]] = {}
    for sp, slot in zip(spans(out, LEN), out.slots):
        runs.setdefault(sp, []).append((slot.z0, slot.z1))
    stopped = {sp: r for sp, r in runs.items() if r != [(Z0, Z1)]}
    if list(stopped) != [(s0, s1)] or stopped[(s0, s1)] != [(Z0, cut[2]), (cut[3], Z1)]:
        return False, "the cuts stopped %r, expected only the slot at %r round %r" % (stopped, (s0, s1), cut)
    whole = (s0 - LEN / 2, cut[1] - LEN / 2, cut[2], cut[3])        # the cut snapped out over the whole slot (x, z)
    for i in parts(rows, lambda f: f in SCREEN_FINISHES):
        (x0, x1), (z0, z1) = extent(rows, i, 0), extent(rows, i, 2)
        if x0 < whole[1] - TOL and x1 > whole[0] + TOL and z0 < whole[3] - TOL and z1 > whole[2] + TOL:
            return False, "a %s part inside the snapped cut %r" % (rows.part(i)[10], whole)
    return True, "a cut over half a slot stops the whole slot with stone; one inside a pier stops none"


def check_panels() -> tuple[bool, str]:
    """Catches glow panels CityLights can't switch (unnamed, so lit always), lit dark slots, or panels off the night
    grid (a face's floor lines out of step with the city's)."""
    rows, _, out = build(prism(LEN))
    named = {r[0] for r in rows.decoded()[SR.KEY_PART_NAMES] if r[1] == V.PANEL}
    glow = set(parts(rows, lambda f: f == V.GLOW))
    if named != glow or len(glow) == 0:
        return False, "%d glow parts, %d named %r" % (len(glow), len(named), V.PANEL)
    dark = [(s.a[0], s.b[0]) for s in out.slots if not s.lit]
    for i in glow:
        (x0, x1), (z0, _) = extent(rows, i, 0), extent(rows, i, 2)
        if any(x0 < b - TOL and x1 > a + TOL for a, b in dark):
            return False, "a glow panel in a dark slot at %r" % ((x0, x1),)
        k = z0 / V.NIGHT_PANEL_H
        if not (close(z0, Z0) or close(k, round(k))):
            return False, "a glow panel starts at %g, off the NIGHT_PANEL_H grid" % z0
    return True, "%d glow panels, each named %r, none in a dark slot, on the night grid" % (len(glow), V.PANEL)


def check_chamfer() -> tuple[bool, str]:
    """Catches a chamfer face growing slots or losing its show line (item 14)."""
    rows, _, out = build(prism(LEN, F.FACE_CHAMFER))
    screen = parts(rows, lambda f: f in SCREEN_FINISHES)
    if len(out.slots) != 0 or len(screen) != 0:
        return False, "a chamfer face built %d slots and %d slot parts" % (len(out.slots), len(screen))
    line = out.chamfer_line
    proud = -V.ACCENT_LINE_T / 2
    if len(line) != 2 or not all(close(p[1], proud) and close(TR.dot(n, (*OUT, 0.0)), 1) for p, n in line) \
            or not (close(line[0][0][2], Z0) and close(line[1][0][2], Z1)):
        return False, "the chamfer line %r" % (line,)
    main = build(prism(LEN))[2]
    if len(main.chamfer_line) != 0:
        return False, "a main face returned a chamfer line"
    return True, "a chamfer face is stone with no slot; its line runs z0 to z1, ACCENT_LINE_T / 2 proud, facing out"


def check_frustum() -> tuple[bool, str]:
    """Catches a frustum span stepping its slots or widening anything but its end piers (b2's frustum rule), either
    way up."""
    def length(z: float) -> float:
        return FOOT + (HEAD - FOOT) * z / SHAFT
    narrow, wide = length(SPAN[1]), length(SPAN[0])
    grow = (wide - narrow) / 2
    ref = build(prism(narrow))[2]
    centred = [(a - narrow / 2, b - narrow / 2) for a, b in spans(ref, narrow)]
    ref_w = [p.width for p in ref.piers]
    for label, f, top_grow in (("narrowing up", frustum(FOOT, HEAD), 0.0),
                               ("widening up", frustum(length(SHAFT), FOOT), None)):
        z0, z1 = SPAN if top_grow is not None else (SHAFT - SPAN[1], SHAFT - SPAN[0])
        rows, _, out = build(f, z0=z0, z1=z1)
        got = [(s.a[0], s.b[0]) for s in out.slots]
        if not same(got, centred):
            return False, "%s: the slots differ from a prism's at the narrow length %g" % (label, narrow)
        end = grow if top_grow is None else top_grow
        want = [ref_w[0] + end] + ref_w[1:-1] + [ref_w[-1] + end]
        if len(out.piers) != len(want) or not all(close(p.width, w) for p, w in zip(out.piers, want)):
            return False, "%s: pier widths at the top %r, expected %r" % (label, [p.width for p in out.piers], want)
        wedges = [i for i in range(1, rows.count() + 1) if rows.part(i)[0] == SR.SHAPE_WEDGE]
        inner = [i for i in wedges if min(abs(c[0]) for c in rows.corners(i)) < narrow / 2 - TOL]
        if len(wedges) != 2 * len(S.SIDES) or len(inner) != 0:
            return False, "%s: %d wedges (%d inside the narrow length)" % (label, len(wedges), len(inner))
    return True, "%d slots as a prism's at the narrow %g, only the end piers widening by %g, either way up" % (
        len(centred), narrow, grow)


def check_counts() -> tuple[bool, str]:
    """Catches a part written past the Sink (its counts feed the budget)."""
    rows, sink, _ = build(prism(LEN))
    counted = sum(sink.counts().values())
    if counted != rows.count():
        return False, "the Sink counted %d parts, the writer holds %d" % (counted, rows.count())
    return True, "the Sink counts every part (%r)" % (sink.counts(),)


def check_refuses() -> tuple[bool, str]:
    """Catches a skewed face, an unknown pattern, or a span off the face building silently."""
    skew = face((-100.0, 0.0), (100.0, 0.0), (-60.0, 0.0), (140.0, 20.0))
    cases = ((skew, Z0, Z1, V.PATTERN_BITSAL), (prism(LEN), Z0, Z1, "lattice"),
             (prism(LEN), Z0, Z1 + SPAN[0], V.PATTERN_BITSAL))
    for f, z0, z1, pattern in cases:
        try:
            build(f, z0=z0, z1=z1, pattern=pattern)
        except ValueError:
            continue
        return False, "skin(%r, %r, %r, %r) did not raise" % (f, z0, z1, pattern)
    return True, "a skewed face, an unknown pattern and a span off the face raise"


CHECKS = (check_rhythm, check_glass_set, check_dark, check_cuts, check_panels, check_chamfer, check_frustum,
          check_counts, check_refuses)


def main() -> int:
    failed = 0
    for check in CHECKS:
        ok, msg = check()
        print("%s %s: %s" % ("PASS" if ok else "FAIL", check.__name__, msg))
        failed += 0 if ok else 1
    print("ALL PASS" if failed == 0 else "%d FAILED" % failed)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
