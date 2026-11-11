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
import seoul_towerkit_face as FQ  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_rhythm as RH  # noqa: E402
import seoul_towerkit_skin as S  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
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
# real blocks from the form: GUST's block 1 (560 x 430, chamfer 0.15, turned) and NEEDLE's shaft (550 square at
# the foot, chamfer 0.15, to 430 at SHAFT, a regular octagon), a cut on NEEDLE's face round CUT_Z
CENTRE, GUST_TURN, NEEDLE_TURN = (120.0, -340.0), 30.0, 15.0
GUST_W, GUST_D, GUST_H, CHAMFER = 560.0, 430.0, 680.0, 0.15
CUT_Z, CUT_H = 1500.0, 200.0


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


def build(f: F.Face, tower: str = V.TOWER_GUST, z0: float = Z0, z1: float = Z1,
          cuts: tuple[SP.Cut, ...] = (), pattern: str = V.PATTERN_BITSAL) -> tuple[SR.RowWriter, SK.Sink, S.SkinOut]:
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


def on_face(cut: tuple[float, float, float, float]) -> SP.Cut:
    """A sample face's (s0, s1, z0, z1) as the world cut on it (the face runs along plan +x at y 0)."""
    return SP.Cut((cut[0] - LEN / 2, 0.0), (cut[1] - LEN / 2, 0.0), cut[2], cut[3])


def check_cuts() -> tuple[bool, str]:
    """Catches a slot part showing inside a cut, a cut leaving a part slot, or a cut on a pier stopping a slot."""
    plain = spans(build(prism(LEN))[2], LEN)
    s0, s1 = plain[3]
    p0, p1 = plain[5][1], plain[6][0]                                  # the pier between slots 5 and 6
    cut = ((s0 + s1) / 2, s1 + SKIP, 200.0, 260.0)                     # half a slot and a little of its pier
    on_pier = (p0 + SKIP, p1 - SKIP, 400.0, 460.0)
    rows, _, out = build(prism(LEN), cuts=tuple(on_face(c) for c in (cut, on_pier)))
    runs: dict[tuple[float, float], list[tuple[float, float]]] = {}
    for sp, slot in zip(spans(out, LEN), out.slots):
        runs.setdefault(sp, []).append((slot.z0, slot.z1))
    lo, hi = Z0 + S.SILL_H, Z1 - S.SILL_H                              # inside the stone sill and head
    stopped = {sp: r for sp, r in runs.items() if r != [(lo, hi)]}
    if list(stopped) != [(s0, s1)] or stopped[(s0, s1)] != [(lo, cut[2]), (cut[3], hi)]:
        return False, "the cuts stopped %r, expected only the slot at %r round %r" % (stopped, (s0, s1), cut)
    whole = (s0 - LEN / 2, cut[1] - LEN / 2, cut[2], cut[3])        # the cut snapped out over the whole slot (x, z)
    for i in parts(rows, lambda f: f in SCREEN_FINISHES):
        (x0, x1), (z0, z1) = extent(rows, i, 0), extent(rows, i, 2)
        if x0 < whole[1] - TOL and x1 > whole[0] + TOL and z0 < whole[3] - TOL and z1 > whole[2] + TOL:
            return False, "a %s part inside the snapped cut %r" % (rows.part(i)[10], whole)
    return True, "a cut over half a slot stops the whole slot with stone; one inside a pier stops none"


def check_pockets() -> tuple[bool, str]:
    """Catches a slot's recess left open at a span end (the band or cap above or below would show into it)."""
    rows, _, out = build(prism(LEN))
    stone = [(extent(rows, i, 0), extent(rows, i, 1), extent(rows, i, 2)) for i in parts(rows, lambda f: f == V.STONE)]
    for s0, s1 in spans(out, LEN):
        x = (s0 - LEN / 2, s1 - LEN / 2)
        for end in (Z0, Z1):
            if not any(xs[0] <= x[0] + TOL and xs[1] >= x[1] - TOL and close(ds[0], 0.0) and close(ds[1], S.RECESS)
                       and zs[0] - TOL <= end <= zs[1] + TOL for xs, ds, zs in stone):
                return False, "the slot at %r is open at z %g" % ((s0, s1), end)
    for i in parts(rows, lambda f: f in SCREEN_FINISHES):
        z0, z1 = extent(rows, i, 2)
        if z0 < Z0 + S.SILL_H - TOL or z1 > Z1 - S.SILL_H + TOL:
            return False, "a %s part reaches into the stone sill or head (z %g..%g)" % (rows.part(i)[10], z0, z1)
    return True, "every slot is closed at both span ends by stone the slot wide, RECESS deep and SILL_H up the face"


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
        if not (close(z0, Z0 + S.SILL_H) or close(k, round(k))):
            return False, "a glow panel starts at %g, off the NIGHT_PANEL_H grid" % z0
    return True, "%d glow panels, each named %r, none in a dark slot, on the night grid" % (len(glow), V.PANEL)


def check_chamfer() -> tuple[bool, str]:
    """Catches a chamfer face growing slots or losing its show line (item 14), or the line's nodes off the stone
    (show_line sets the strip ACCENT_LINE_T proud from them)."""
    rows, _, out = build(prism(LEN, F.FACE_CHAMFER))
    screen = parts(rows, lambda f: f in SCREEN_FINISHES)
    if len(out.slots) != 0 or len(screen) != 0:
        return False, "a chamfer face built %d slots and %d slot parts" % (len(out.slots), len(screen))
    line = out.chamfer_line
    if len(line) != 2 or not all(close(p[1], 0.0) and close(TR.dot(n, (*OUT, 0.0)), 1) for p, n in line) \
            or not (close(line[0][0][2], Z0) and close(line[1][0][2], Z1)):
        return False, "the chamfer line %r" % (line,)
    main = build(prism(LEN))[2]
    if len(main.chamfer_line) != 0:
        return False, "a main face returned a chamfer line"
    return True, "a chamfer face is stone with no slot; its line's nodes run z0 to z1 on its stone, facing out"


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


# ---------------------------------------------------------------------------------------------------- real faces
def towers() -> list[SP.TowerSpec]:
    gust = F.chamfered(CENTRE, GUST_W, GUST_D, CHAMFER, GUST_TURN)
    foot = F.chamfered(CENTRE, FOOT, FOOT, CHAMFER, NEEDLE_TURN)
    head = F.chamfered(CENTRE, HEAD, HEAD, F.CHAMFER_OCTAGON, NEEDLE_TURN)
    return [SP.TowerSpec(V.TOWER_GUST, F.Form((F.Block(gust, gust, Z0, GUST_H),)), (), V.PATTERN_BITSAL, None, ()),
            SP.TowerSpec(V.TOWER_NEEDLE, F.Form((F.Block(foot, head, Z0, SHAFT),)), (), V.PATTERN_AJASAL, None, ())]


def edge(spec: SP.TowerSpec, fi: int, z: float) -> tuple[F.Point2, F.Point2]:
    pts = spec.form.blocks[0].outline_at(z)
    return pts[fi], pts[(fi + 1) % len(pts)]


def plane(f: F.Face) -> tuple[F.Point3, F.Point3]:
    """A point on the face's plane and its outward normal (leaning with a frustum's face)."""
    u = TR.unit((f.b0[0] - f.a0[0], f.b0[1] - f.a0[1], 0.0))
    mid0 = ((f.a0[0] + f.b0[0]) / 2, (f.a0[1] + f.b0[1]) / 2, f.z0)
    mid1 = ((f.a1[0] + f.b1[0]) / 2, (f.a1[1] + f.b1[1]) / 2, f.z1)
    n = TR.unit(TR.cross(u, TR.sub(mid1, mid0)))
    return mid0, n if n[0] * f.normal[0] + n[1] * f.normal[1] > 0 else TR.scale(n, -1)


def centred(spec: SP.TowerSpec, fi: int, p: F.Point2, z: float) -> float:
    """A plan point's offset along face fi from its centre line at z."""
    a, b = edge(spec, fi, z)
    u = TR.unit((b[0] - a[0], b[1] - a[1], 0.0))
    return (p[0] - a[0]) * u[0] + (p[1] - a[1]) * u[1] - math.dist(a, b) / 2


def check_real_faces() -> tuple[bool, str]:
    """Catches a turned or leaning face (GUST's turns, NEEDLE's taper) building off its plane, its glass off
    GLASS_SET, anything outside the recess, or slots the face query (slots_at) doesn't read at either end."""
    faces = 0
    for spec in towers():
        for f in spec.form.faces(0):
            rows, _, out = build(f, spec.key, f.z0, f.z1, pattern=spec.pattern)
            on, n = plane(f)
            for i in range(1, rows.count() + 1):
                d = [-TR.dot(TR.sub(c, on), n) for c in rows.corners(i)]
                if min(d) < -TOL or max(d) > S.RECESS + TOL:
                    return False, "%s face %d: a part %r..%r deep, outside 0..RECESS" % (spec.key, f.index, min(d),
                                                                                          max(d))
                if rows.part(i)[10] == V.GLASS and not close(min(d), V.GLASS_SET):
                    return False, "%s face %d: a pane %g deep, not GLASS_SET" % (spec.key, f.index, min(d))
            for z in (f.z0, f.z1):
                half = math.dist(*edge(spec, f.index, z)) / 2
                want = [(s0 - half, s1 - half) for s0, s1 in FQ.slots_at(spec, 0, f.index, z, cuts=False)]
                got = [(centred(spec, f.index, s.a, s.z0), centred(spec, f.index, s.b, s.z0)) for s in out.slots]
                if not same(got, want):
                    return False, "%s face %d at z %g: slots %r, slots_at %r" % (spec.key, f.index, z, got[:2],
                                                                                 want[:2])
            faces += 1
    return True, "%d faces of a turned GUST block and NEEDLE's tapering shaft: on their planes, the panes at " \
        "GLASS_SET, all within RECESS, the slots as slots_at reads them at both ends" % faces


def check_real_cut() -> tuple[bool, str]:
    """Catches the skin and the face query stopping different slots for one world cut on a tapered face."""
    spec = towers()[1]
    f = next(x for x in spec.form.faces(0) if x.kind == F.FACE_MAIN)
    s0, s1 = FQ.slots_at(spec, 0, f.index, CUT_Z, cuts=False)[1]
    a, b = edge(spec, f.index, CUT_Z)
    u = TR.unit((b[0] - a[0], b[1] - a[1], 0.0))
    pa = (a[0] + u[0] * (s0 + s1) / 2, a[1] + u[1] * (s0 + s1) / 2)
    pb = (a[0] + u[0] * (s1 + SKIP), a[1] + u[1] * (s1 + SKIP))
    z0, z1 = CUT_Z - CUT_H / 2, CUT_Z + CUT_H / 2
    cut = SP.TowerSpec(spec.key, spec.form, (), spec.pattern, None, (), (SP.Cut(pa, pb, z0, z1),))
    half = math.dist(a, b) / 2
    want = [(q0 - half, q1 - half) for q0, q1 in FQ.slots_at(cut, 0, f.index, CUT_Z)]
    out = build(f, spec.key, f.z0, f.z1, cuts=(SP.Cut(pa, pb, z0, z1),), pattern=spec.pattern)[2]
    got = sorted((centred(spec, f.index, s.a, s.z0), centred(spec, f.index, s.b, s.z0)) for s in out.slots
                 if s.z0 <= CUT_Z < s.z1)
    if not same(got, want) or len(want) != len(FQ.slots_at(spec, 0, f.index, CUT_Z, cuts=False)) - 1:
        return False, "open at %g: the skin %r, slots_at %r" % (CUT_Z, got, want)
    return True, "a cut on NEEDLE's tapering face stops the same slot in the skin and slots_at"


CHECKS = (check_rhythm, check_glass_set, check_dark, check_cuts, check_pockets, check_panels, check_chamfer,
          check_frustum,
          check_real_faces, check_real_cut,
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
