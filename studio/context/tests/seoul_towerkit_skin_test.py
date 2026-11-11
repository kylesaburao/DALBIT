#!/usr/bin/env python3
"""The kit's skin (studio/context/seoul_towerkit_skin.py) on sample faces: a main face's piers and slots where the
rhythm puts them, its glass GLASS_SET back, its dark slots deterministic per tower, cuts leaving no slot part inside
them and stopping whole slots, the glow panels named for CityLights on the night grid, a chamfer face with no slot and
its show line, a frustum's span keeping the narrower length's slots with only the end piers widening, each part kind's
palette role, the piers' recessed panel joints at every joint_pitch with no coplanar faces, joint_count matching the
joints the skin builds, grading turning only the reveals BAND, pier_finish on the piers alone, and the screen zones:
their pattern, role and glass set, the piers and pocket unbroken across a zone line, the step plates, and keep_every's
through piers, stubs and merged openings.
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
import seoul_towerkit_lattice as LT  # noqa: E402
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
          cuts: tuple[SP.Cut, ...] = (), pattern: str = V.PATTERN_BITSAL, graded: bool = False,
          joint_pitch: float = V.JOINT_PITCH, screens: tuple[S.ScreenZone, ...] = (),
          pier_finish: str = V.STONE) -> tuple[SR.RowWriter, SK.Sink, S.SkinOut]:
    rows = SR.RowWriter()
    sink = SK.Sink(rows, TR.HouseIds(), rows.model(tower, stream=SR.STREAM_PERSISTENT), tower, SR.STREAM_PERSISTENT)
    return rows, sink, S.skin(sink, f, z0, z1, pattern=pattern, joint_pitch=joint_pitch, graded=graded, cuts=cuts,
                              screens=screens, pier_finish=pier_finish)


_FINISH = SR.FIELDS[SR.KEY_PARTS].index("finish")
_META = SR.FIELDS[SR.KEY_PARTS].index("meta")
_COMPONENT = SR.FIELDS[SR.KEY_META].index("component")


def components(rows: SR.RowWriter) -> dict[int, str]:
    """Each part's Meta component."""
    metas = rows.decoded()[SR.KEY_META]
    return {i: metas[rows.part(i)[_META] - 1][_COMPONENT] for i in range(1, rows.count() + 1)}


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


def on_face(cut: tuple[float, float, float, float], kind: str = V.CUT_STONE) -> SP.Cut:
    """A sample face's (s0, s1, z0, z1) as the world cut on it (the face runs along plan +x at y 0)."""
    return SP.Cut((cut[0] - LEN / 2, 0.0), (cut[1] - LEN / 2, 0.0), cut[2], cut[3], kind)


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


def check_cut_fields() -> tuple[bool, str]:
    """Catches the kind field breaking a 4-field Cut (every existing caller), defaulting to anything but stone, or
    taking an unknown kind."""
    a, b = (0.0, 0.0), (1.0, 0.0)
    if SP.Cut(a, b, Z0, Z1).kind != V.CUT_STONE or SP.Cut(a, b, Z0, Z1, V.CUT_OPEN).kind != V.CUT_OPEN:
        return False, "a 4-field Cut isn't CUT_STONE, or a 5-field Cut drops its kind"
    try:
        SP.Cut(a, b, Z0, Z1, "door")
    except ValueError:
        return True, "a 4-field Cut constructs as CUT_STONE; an unknown kind raises"
    return False, "a Cut of unknown kind constructs"


def check_stone_cut() -> tuple[bool, str]:
    """Catches a CUT_STONE cut no longer filling: the slot it overlaps must be stone RECESS deep over its heights, and
    an explicit CUT_STONE must build exactly what a 4-field cut does."""
    s0, s1 = spans(build(prism(LEN))[2], LEN)[3]
    cut = (s0 + SKIP, s1 - SKIP, 200.0, 260.0)
    rows = build(prism(LEN), cuts=(on_face(cut, V.CUT_STONE),))[0]
    plain = build(prism(LEN), cuts=(SP.Cut((cut[0] - LEN / 2, 0.0), (cut[1] - LEN / 2, 0.0), cut[2], cut[3]),))[0]
    if rows.count() != plain.count() or any(rows.part(i) != plain.part(i) for i in range(1, rows.count() + 1)):
        return False, "an explicit CUT_STONE builds differently from a 4-field cut"
    x = (s0 - LEN / 2, s1 - LEN / 2)
    filled = any(close(xs[0], x[0]) and close(xs[1], x[1]) and close(ds[0], 0.0) and close(ds[1], S.RECESS)
                 and zs[0] <= cut[2] + TOL and zs[1] >= cut[3] - TOL
                 for xs, ds, zs in ((extent(rows, i, 0), extent(rows, i, 1), extent(rows, i, 2))
                                    for i in parts(rows, lambda f: f == V.STONE)))
    if not filled:
        return False, "no stone fills the slot %r over the stone cut's %g..%g" % (x, cut[2], cut[3])
    return True, "a stone cut fills its slot with stone RECESS deep, as a 4-field cut does"


OPEN_Z = (200.0, 300.0)    # the sample opening's heights: a door's, well inside the span


def open_build(z: tuple[float, float], *more: tuple[float, float]) -> tuple[SR.RowWriter, tuple[float, float], SP.Cut]:
    """A prism with an open cut over z (and one over each of more, stacked on the same slots) from inside a pier to
    inside a slot, the opening's x it snaps out to, and the first cut."""
    plain = spans(build(prism(LEN))[2], LEN)
    lo, hi = plain[2][1] + SKIP, plain[5][1] - SKIP          # inside the pier after slot 2, inside slot 5
    cuts = tuple(on_face((lo, hi, h[0], h[1]), V.CUT_OPEN) for h in (z,) + more)
    return build(prism(LEN), cuts=cuts)[0], (plain[2][1] - LEN / 2, plain[5][1] - LEN / 2), cuts[0]


def boxes(rows: SR.RowWriter) -> list[tuple[int, tuple[float, float], tuple[float, float], tuple[float, float]]]:
    return [(i, extent(rows, i, 0), extent(rows, i, 1), extent(rows, i, 2)) for i in range(1, rows.count() + 1)]


def check_open_void() -> tuple[bool, str]:
    """Catches an open cut that still builds glass, screen, slot, pier, course or joint inside it (a walled-off door):
    no part may reach into the opening between its reveals, its sill and its head, at any depth; the same at the span's
    foot, where it has no sill, and for two openings stacked on the same slots (each column's stone between them)."""
    gap = 2 * S.SILL_H + 2 * V.FRAME_W + 2 * V.MIN_SIZE      # head, a slot run just over its frame, sill
    above = (OPEN_Z[1] + gap, OPEN_Z[1] + gap + (OPEN_Z[1] - OPEN_Z[0]))
    for zs_open in ((OPEN_Z,), ((Z0, OPEN_Z[1]),), (OPEN_Z, above)):
        rows, (x0, x1), _ = open_build(*zs_open)
        clear = (x0 + S.REVEAL_W, x1 - S.REVEAL_W)
        for z in zs_open:
            for i, xs, _ds, zs in boxes(rows):
                if overlap(xs, clear) > TOL and overlap(zs, z) > TOL:
                    return False, "a %s part %r x %r inside the opening %r x %r" % (rows.part(i)[10], xs, zs, clear, z)
    return True, "nothing inside an open cut's opening, mid-span, at the span's foot or stacked two on one column"


def check_open_lining() -> tuple[bool, str]:
    """Catches an opening left unlined (the slots' pockets and the pier cores showing): a reveal plate on each jamb, a
    stone head above and a sill below, each RECESS deep from the pier face; no sill at the span's foot; joint_count
    still matching the joints built; and no two faces fighting."""
    rows, (x0, x1), cut = open_build(OPEN_Z)
    comp = components(rows)
    z0, z1 = OPEN_Z
    want = [((x0, x0 + S.REVEAL_W), (z0, z1), S.COMPONENT_REVEAL),
            ((x1 - S.REVEAL_W, x1), (z0, z1), S.COMPONENT_REVEAL),
            ((x0, x1), (z1, z1 + S.SILL_H), V.PIECE_SLOT), ((x0, x1), (z0 - S.SILL_H, z0), V.PIECE_SLOT)]
    for xw, zw, kind in want:
        if not any(comp[i] == kind and rows.part(i)[10] == V.STONE and close(xs[0], xw[0]) and close(xs[1], xw[1])
                   and close(zs[0], zw[0]) and close(zs[1], zw[1]) and close(ds[0], 0.0) and close(ds[1], S.RECESS)
                   for i, xs, ds, zs in boxes(rows)):
            return False, "no %s stone %r x %r RECESS deep lining the opening" % (kind, xw, zw)
    foot = open_build((Z0, z1))[0]
    if any(overlap(xs, (x0, x1)) > TOL and zs[1] < z1 - TOL for _i, xs, _ds, zs in boxes(foot)):
        return False, "an opening at the span's foot has stone under it"
    built = sum(1 for k in comp.values() if k == S.COMPONENT_JOINT)
    if S.joint_count(prism(LEN), Z0, Z1, V.JOINT_PITCH, cuts=(cut,)) != built:
        return False, "joint_count misses the joints the opening removes (%d built)" % built
    ok, msg = coplanar(rows)
    return ok, "jamb reveals, head and sill RECESS deep line the opening, none at the foot; %s" % msg if ok else msg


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
    """Catches a skewed face, an unknown pattern, a span off the face, or a joint pitch leaving no course between
    joints building silently."""
    skew = face((-100.0, 0.0), (100.0, 0.0), (-60.0, 0.0), (140.0, 20.0))
    cases = ((skew, Z0, Z1, V.PATTERN_BITSAL, V.JOINT_PITCH), (prism(LEN), Z0, Z1, "lattice", V.JOINT_PITCH),
             (prism(LEN), Z0, Z1 + SPAN[0], V.PATTERN_BITSAL, V.JOINT_PITCH),
             (prism(LEN), Z0, Z1, V.PATTERN_BITSAL, V.JOINT_H))
    for f, z0, z1, pattern, pitch in cases:
        try:
            build(f, z0=z0, z1=z1, pattern=pattern, joint_pitch=pitch)
        except ValueError:
            continue
        return False, "skin(%r, %r, %r, %r, joint_pitch=%r) did not raise" % (f, z0, z1, pattern, pitch)
    return True, "a skewed face, an unknown pattern, a span off the face and a joint pitch of JOINT_H raise"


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


def real_cut() -> tuple[SP.TowerSpec, F.Face, SP.Cut]:
    """NEEDLE's first main face and a world cut on it round CUT_Z, CUT_H tall, over half its second slot and SKIP
    of the pier past it."""
    spec = towers()[1]
    f = next(x for x in spec.form.faces(0) if x.kind == F.FACE_MAIN)
    s0, s1 = FQ.slots_at(spec, 0, f.index, CUT_Z, cuts=False)[1]
    a, b = edge(spec, f.index, CUT_Z)
    u = TR.unit((b[0] - a[0], b[1] - a[1], 0.0))
    pa = (a[0] + u[0] * (s0 + s1) / 2, a[1] + u[1] * (s0 + s1) / 2)
    pb = (a[0] + u[0] * (s1 + SKIP), a[1] + u[1] * (s1 + SKIP))
    return spec, f, SP.Cut(pa, pb, CUT_Z - CUT_H / 2, CUT_Z + CUT_H / 2)


def check_real_cut() -> tuple[bool, str]:
    """Catches the skin and the face query stopping different slots for one world cut on a tapered face."""
    spec, f, c = real_cut()
    cut = SP.TowerSpec(spec.key, spec.form, (), spec.pattern, None, (), (c,))
    half = math.dist(*edge(spec, f.index, CUT_Z)) / 2
    want = [(q0 - half, q1 - half) for q0, q1 in FQ.slots_at(cut, 0, f.index, CUT_Z)]
    out = build(f, spec.key, f.z0, f.z1, cuts=(c,), pattern=spec.pattern)[2]
    got = sorted((centred(spec, f.index, s.a, s.z0), centred(spec, f.index, s.b, s.z0)) for s in out.slots
                 if s.z0 <= CUT_Z < s.z1)
    if not same(got, want) or len(want) != len(FQ.slots_at(spec, 0, f.index, CUT_Z, cuts=False)) - 1:
        return False, "open at %g: the skin %r, slots_at %r" % (CUT_Z, got, want)
    return True, "a cut on NEEDLE's tapering face stops the same slot in the skin and slots_at"


# ---------------------------------------------------------------------------------------------------- palette
# the slot's layers by depth behind the pier face (the skin's module docstring), each with its palette role
LAYERS = (((S.GLASS_D, S.GLASS_D + V.GLASS_T), V.GLASS), ((S.FRAME_D, S.GLOW_D), V.BRONZE),
          ((S.GLOW_D, S.BACK_D), V.GLOW), ((S.BACK_D, S.RECESS), V.DARK_SCREEN), ((0.0, S.RECESS), V.STONE))


def kinds(rows: SR.RowWriter) -> dict[int, str]:
    """Each part's kind: its Meta component, and for the slot's own parts its layer's role."""
    comp, out = components(rows), {}
    for i, c in comp.items():
        if c != V.PIECE_SLOT:
            out[i] = c
            continue
        d = extent(rows, i, 1)
        out[i] = next((role for (d0, d1), role in LAYERS if close(d[0], d0) and close(d[1], d1)), "unknown")
    return out


def check_roles() -> tuple[bool, str]:
    """Catches a part kind writing a role other than the palette's (brief 60): piers, heads and sills not STONE, the
    reveals not STONE ungraded, the joints not JOINT, the glass not GLASS, the screen frame or lattice not BRONZE, or a
    part of no known kind."""
    rows, _, _ = build(prism(LEN))
    want = {V.STONE: {V.STONE}, V.GLASS: {V.GLASS}, V.BRONZE: {V.BRONZE}, V.GLOW: {V.GLOW},
            V.DARK_SCREEN: {V.DARK_SCREEN}, V.PIECE_LATTICE: {V.BRONZE}, S.COMPONENT_REVEAL: {V.STONE},
            S.COMPONENT_JOINT: {V.JOINT}}
    got: dict[str, set[str]] = {}
    for i, kind in kinds(rows).items():
        got.setdefault(kind, set()).add(rows.part(i)[_FINISH])
    if got != want:
        return False, "roles per kind %r, expected %r" % (got, want)
    return True, "every part kind writes its palette role: %d kinds" % len(want)


def pier_faces(out: S.SkinOut) -> list[tuple[float, float]]:
    """Each pier's stone face along the sample face (x), between its reveals."""
    edges = [-LEN / 2] + [x for sp in spans(out, LEN) for x in (sp[0] - LEN / 2, sp[1] - LEN / 2)] + [LEN / 2]
    last = len(edges) // 2 - 1
    return [(edges[2 * k] + (S.REVEAL_W if k > 0 else 0.0), edges[2 * k + 1] - (S.REVEAL_W if k < last else 0.0))
            for k in range(last + 1)]


def check_joints() -> tuple[bool, str]:
    """Catches a pier missing a joint at a multiple of joint_pitch (or a stray one), a joint not JOINT_H tall,
    not set JOINT_D back to RECESS, not across the pier's whole stone face, or off the world grid on a span that
    doesn't start at a multiple of the pitch."""
    total = 0
    for f, (z0, z1) in ((prism(LEN), (Z0, Z1)), (face((-LEN / 2, 0.0), (LEN / 2, 0.0), (-LEN / 2, 0.0),
                                                      (LEN / 2, 0.0), z1=SHAFT), SPAN)):
        rows, _, out = build(f, z0=z0, z1=z1)
        comp = components(rows)
        joints = sorted((extent(rows, i, 0), extent(rows, i, 1), extent(rows, i, 2)) for i, c in comp.items()
                        if c == S.COMPONENT_JOINT)
        levels = [k * V.JOINT_PITCH for k in range(math.floor(z0 / V.JOINT_PITCH) + 1, math.ceil(z1 / V.JOINT_PITCH))
                  if z0 + V.JOINT_H / 2 + V.MIN_SIZE <= k * V.JOINT_PITCH <= z1 - V.JOINT_H / 2 - V.MIN_SIZE]
        want = sorted(((x0, x1), (V.JOINT_D, S.RECESS), (z - V.JOINT_H / 2, z + V.JOINT_H / 2))
                      for x0, x1 in pier_faces(out) for z in levels)
        if len(levels) == 0 or len(joints) != len(want) or not all(
                close(a, b) for g, w in zip(joints, want) for ga, wa in zip(g, w) for a, b in zip(ga, wa)):
            return False, "span %g..%g: %d joints, expected %d (%d piers x %d levels)" % (
                z0, z1, len(joints), len(want), len(out.piers), len(levels))
        total += len(joints)
    return True, "%d joints: one per pier at every multiple of JOINT_PITCH (%g), JOINT_H tall, JOINT_D to RECESS " \
        "deep, across each pier's stone face, on two spans" % (total, V.JOINT_PITCH)


def check_joint_count() -> tuple[bool, str]:
    """Catches joint_count drifting from the skin: a count that misses or adds a pier, a joint band or a part of a
    split strip, counts joints on a chamfer face, or reads a cut the skin doesn't, on every face of a turned GUST
    block and NEEDLE's tapering shaft (whole and over SPAN, off the pitch grid), at JOINT_PITCH and JOINT_PITCH_WIDE,
    and on NEEDLE's face with a cut."""
    spec, f, c = real_cut()
    cases = [(s, x, z0, z1, ()) for s in towers() for x in s.form.faces(0)
             for z0, z1 in ((x.z0, x.z1), SPAN) if z1 <= x.z1] + [(spec, f, f.z0, f.z1, (c,))]
    total = 0
    for s, x, z0, z1, cuts in cases:
        for pitch in (V.JOINT_PITCH, V.JOINT_PITCH_WIDE):
            rows = build(x, s.key, z0, z1, cuts=cuts, pattern=s.pattern, joint_pitch=pitch)[0]
            built = sum(1 for k in components(rows).values() if k == S.COMPONENT_JOINT)
            counted = S.joint_count(x, z0, z1, pitch, cuts=cuts)
            if counted != built:
                return False, "%s face %d (%s) %g..%g at pitch %g with %d cuts: joint_count %d, the skin built %d" % (
                    s.key, x.index, x.kind, z0, z1, pitch, len(cuts), counted, built)
            total += built
    for pitch in (V.JOINT_PITCH, V.JOINT_PITCH_WIDE):
        rows = build(prism(LEN), joint_pitch=pitch, screens=(KEEP_ZONE,))[0]
        built = sum(1 for k in components(rows).values() if k == S.COMPONENT_JOINT)
        counted = S.joint_count(prism(LEN), Z0, Z1, pitch, screens=(KEEP_ZONE,))
        if counted != built:
            return False, "the keep_every zone at pitch %g: joint_count %d, the skin built %d" % (pitch, counted, built)
    if total == 0:
        return False, "no joints built on any of %d spans" % len(cases)
    return True, "joint_count matches the %d joints the skin builds over %d spans at two pitches, one with a cut, " \
        "and with a keep_every zone's stubs" % (total, len(cases))


def faces_of(rows: SR.RowWriter, i: int) -> list[tuple[int, int, float, tuple[float, float], tuple[float, float]]]:
    """A box's six faces on the sample face's axes: (axis, outward sign, plane, and its extents on the other two)."""
    ext = [extent(rows, i, a) for a in range(3)]
    out = []
    for a in range(3):
        u, v = (a + 1) % 3, (a + 2) % 3
        for sign, plane in ((-1, ext[a][0]), (1, ext[a][1])):
            out.append((a, sign, plane, ext[u], ext[v]))
    return out


def overlap(p: tuple[float, float], q: tuple[float, float]) -> float:
    return min(p[1], q[1]) - max(p[0], q[0])


def check_coplanar() -> tuple[bool, str]:
    """Catches z-fighting: two parts' faces facing the same way in one plane over a shared area (a joint flush with
    the pier face, a reveal on a course, a step plate or stub on a slot layer), on a plain span and on spans with a
    glass-set zone and a keep_every zone. Faces that touch back to back or only meet at an edge are fine; the
    lattice's turned bars are left out (they lie inside the frame)."""
    total = 0
    for screens in ((), (SET_ZONE,), (KEEP_ZONE,)):
        rows = build(prism(LEN), screens=screens)[0]
        ok, msg = coplanar(rows)
        if not ok:
            return False, "zones %r: %s" % (screens, msg)
        total += rows.count()
    return True, "no two of %d parts share a face over any area, on three spans" % total


def coplanar(rows: SR.RowWriter) -> tuple[bool, str]:
    comp = components(rows)
    buckets: dict[tuple[int, int, float], list[tuple[int, tuple[float, float], tuple[float, float]]]] = {}
    for i, c in comp.items():
        if c == V.PIECE_LATTICE:
            continue
        for a, sign, plane, eu, ev in faces_of(rows, i):
            buckets.setdefault((a, sign, round(plane, 4)), []).append((i, eu, ev))
    for key, faces in buckets.items():
        for k, (i, eu, ev) in enumerate(faces):
            for j, fu, fv in faces[k + 1:]:
                if overlap(eu, fu) > TOL and overlap(ev, fv) > TOL:
                    return False, "parts %d (%s) and %d (%s) share a face in plane %r" % (i, comp[i], j, comp[j], key)
    return True, "no two of %d parts share a face over any area" % rows.count()


def check_graded() -> tuple[bool, str]:
    """Catches grading that moves a part, changes any part but the reveals, or leaves a reveal STONE."""
    plain, _, _ = build(prism(LEN))
    graded, _, _ = build(prism(LEN), graded=True)
    comp = components(plain)
    if plain.count() != graded.count():
        return False, "graded built %d parts, ungraded %d" % (graded.count(), plain.count())
    flipped = 0
    for i in range(1, plain.count() + 1):
        a, b = plain.part(i), graded.part(i)
        reveal = comp[i] == S.COMPONENT_REVEAL
        want = (a[:_FINISH] + [V.BAND] + a[_FINISH + 1:]) if reveal else a
        if b != want:
            return False, "part %d (%s): %r graded, %r ungraded" % (i, comp[i], b, a)
        flipped += 1 if reveal else 0
    if flipped == 0:
        return False, "no reveal parts"
    return True, "graded turns only the %d reveals BAND; every other part is the same" % flipped


# ---------------------------------------------------------------------------------------------------- screen zones
# Sample zones on the sample face: a band of the span (whole joint courses either side), its role a finish no default
# screen part writes, so a part's finish says which screen built it.
ZONE = (200.0, 400.0)
ZONE_ROLE = V.ACCENT
SET_ZONE = S.ScreenZone(ZONE[0], ZONE[1], V.PATTERN_X, ZONE_ROLE, glass_set=V.GLASS_SET / 2)
OPENING = (ZONE[0] + V.JOINT_PITCH / 2, ZONE[1] - V.JOINT_PITCH / 2)
KEEP_ZONE = S.ScreenZone(ZONE[0], ZONE[1], V.PATTERN_X, ZONE_ROLE, keep_every=2, opening=OPENING)


def inside(z: tuple[float, float], band: tuple[float, float]) -> bool:
    return z[0] >= band[0] - TOL and z[1] <= band[1] + TOL


def check_zone_screens() -> tuple[bool, str]:
    """Catches a zone's screens not taking its pattern and role (or leaking them outside it), a pier broken at a zone
    line, or a head or sill (stone across a slot) at a zone line: the pocket must end only at the span's ends."""
    rows, _, out = build(prism(LEN), screens=(SET_ZONE,))
    comp = components(rows)
    lattice = [i for i, c in comp.items() if c == V.PIECE_LATTICE]
    in_zone = [i for i in lattice if inside(extent(rows, i, 2), ZONE)]
    if any(rows.part(i)[_FINISH] != ZONE_ROLE for i in in_zone) or \
            any(rows.part(i)[_FINISH] != V.BRONZE for i in lattice if i not in in_zone):
        return False, "lattice finishes in and out of the zone are wrong"
    zone_slots = [x for x in out.slots if close(x.z0, ZONE[0]) and close(x.z1, ZONE[1])]
    if len(zone_slots) == 0 or len(in_zone) != len(LT.bars(V.PATTERN_X, 1.0, 1.0)) * len(zone_slots):
        return False, "%d lattice bars in %d zone stretches, not one X each" % (len(in_zone), len(zone_slots))
    reveals = [extent(rows, i, 2) for i, c in comp.items() if c == S.COMPONENT_REVEAL]
    if len(reveals) == 0 or any(not (close(z0, Z0) and close(z1, Z1)) for z0, z1 in reveals):
        return False, "a reveal plate stops short of the span's ends: the pier breaks at a zone line"
    for s0, s1 in set(spans(out, LEN)):
        x = (s0 - LEN / 2, s1 - LEN / 2)
        for i in parts(rows, lambda f: f == V.STONE):
            if comp[i] == S.COMPONENT_STEP:
                continue                         # the step plates: check_zone_glass
            xs, zs = extent(rows, i, 0), extent(rows, i, 2)
            if overlap(xs, x) > TOL and zs[0] > Z0 + S.SILL_H + TOL and zs[1] < Z1 - S.SILL_H - TOL:
                return False, "stone %r across the slot %r inside the span: a head or sill at a zone line" % (zs, x)
    return True, "%d X bars in the zone's role, one X per stretch; reveals run Z0 to Z1; stone ends the pocket only " \
        "at the span's ends" % len(in_zone)


def check_zone_glass() -> tuple[bool, str]:
    """Catches a zone's glass off its glass_set, a back that no longer reaches RECESS (the pocket open behind it), or
    a missing step plate where the glass depth changes."""
    rows, _, out = build(prism(LEN), screens=(SET_ZONE,))
    want = SET_ZONE.glass_set
    for i in parts(rows, lambda f: f == V.GLASS):
        z, front = extent(rows, i, 2), extent(rows, i, 1)[0]
        expect = want if inside(z, ZONE) else V.GLASS_SET
        if not close(front, expect):
            return False, "a pane at z %r is %g behind the pier face, not %g" % (z, front, expect)
    for i in parts(rows, lambda f: f == V.DARK_SCREEN):
        if not close(extent(rows, i, 1)[1], S.RECESS):
            return False, "a back panel at z %r ends %g deep, not RECESS" % (extent(rows, i, 2), extent(rows, i, 1)[1])
    comp = components(rows)
    steps = [i for i, c in comp.items() if c == S.COMPONENT_STEP]
    slots = len(set(spans(out, LEN)))
    if len(steps) != 2 * slots:
        return False, "%d step plates for %d slots and two zone lines" % (len(steps), slots)
    for i in steps:
        d, z = extent(rows, i, 1), extent(rows, i, 2)
        if not (close(d[0], want) and close(d[1], V.GLASS_SET)) or rows.part(i)[_FINISH] != V.STONE:
            return False, "a step plate %r deep (%s), not %r to GLASS_SET in the pier finish" % (
                d, rows.part(i)[_FINISH], want)
        if inside(z, ZONE) or not any(close(z[0], e - S.SILL_H) or close(z[1], e + S.SILL_H) for e in ZONE):
            return False, "a step plate at z %r is not on the deeper side of a zone line" % (z,)
    return True, "the zone's panes are its glass_set behind the face, the backs reach RECESS, and %d step plates " \
        "close the depth change on the deeper side" % len(steps)


def pier_parts(rows: SR.RowWriter, comp: dict[int, str], x: tuple[float, float]) -> list[int]:
    """The pier parts (courses, joints, reveals) over x along the face: the stone courses lie RECESS deep from the
    face, the joints and reveals are their own components."""
    out = []
    for i, c in comp.items():
        d = extent(rows, i, 1)
        pier = c in (S.COMPONENT_REVEAL, S.COMPONENT_JOINT) or (c == V.PIECE_SLOT and rows.part(i)[_FINISH] == V.STONE
                                                                and close(d[0], 0.0))
        if pier and overlap(extent(rows, i, 0), x) > TOL:
            out.append(i)
    return out


def check_keep_every() -> tuple[bool, str]:
    """Catches keep_every leaving out the wrong piers, a through pier broken, an omitted pier with a part inside the
    opening or without its stubs, or a merged opening not 2 x SLOT_W + PIER_W wide with one pane across it."""
    plain = spans(build(prism(LEN))[2], LEN)
    rows, _, out = build(prism(LEN), screens=(KEEP_ZONE,))
    comp = components(rows)
    kept = RH.kept_piers(len(plain) + 1, KEEP_ZONE.keep_every)
    edges = [0.0] + [e for sp in plain for e in sp] + [LEN]
    for k, keep in enumerate(kept):
        x = (edges[2 * k] - LEN / 2, edges[2 * k + 1] - LEN / 2)
        zs = [extent(rows, i, 2) for i in pier_parts(rows, comp, x)]
        if keep and not any(close(z[0], Z0) for z in zs) or keep and not any(close(z[1], Z1) for z in zs):
            return False, "through pier %d doesn't run the span" % k
        if keep and any(z[0] < OPENING[1] - TOL and z[1] > OPENING[0] + TOL for z in zs) is False:
            return False, "through pier %d has nothing across the opening" % k
        if not keep:
            if any(z[0] < OPENING[1] - TOL and z[1] > OPENING[0] + TOL for z in zs):
                return False, "omitted pier %d has a part inside the opening %r" % (k, OPENING)
            if not (any(close(z[1], OPENING[0]) for z in zs) and any(close(z[0], OPENING[1]) for z in zs)):
                return False, "omitted pier %d has no stub ending at the opening's ends" % k
    width = 2 * V.SLOT_W + RH.PIER_W
    merged = [x for x in out.slots if close(x.z0, OPENING[0]) and close(x.z1, OPENING[1])]
    if len(merged) == 0 or any(not close(math.dist(x.a, x.b), width) for x in merged):
        return False, "openings %r wide, not 2 x SLOT_W + PIER_W %g" % ([math.dist(x.a, x.b) for x in merged], width)
    panes = [extent(rows, i, 0) for i in parts(rows, lambda f: f == V.GLASS) if inside(extent(rows, i, 2), OPENING)]
    if len(panes) != len(merged) or any(not close(x1 - x0, width) for x0, x1 in panes):
        return False, "%d panes in %d openings, not one across each" % (len(panes), len(merged))
    return True, "%d of %d piers stand through, the others stop at the opening %r; %d openings %g wide, a pane each" % (
        sum(kept), len(kept), OPENING, len(merged), width)


def check_zone_query() -> tuple[bool, str]:
    """Catches the skin and the face query keeping different piers in a keep_every zone: a face with an odd slot count
    (where a rule counted from one end differs from the symmetric one) whose skin openings over KEEP_ZONE's opening
    aren't the openings slots_at reads in the matching spec.Zone, so its piers (the stone between them) differ too."""
    gust = towers()[0]
    zoned = SP.TowerSpec(gust.key, gust.form, (), gust.pattern, None, (), (),
                         (SP.Zone(KEEP_ZONE.z0, KEEP_ZONE.z1, KEEP_ZONE.keep_every),))
    z = (OPENING[0] + OPENING[1]) / 2
    odd = 0
    for f in gust.form.faces(0):
        if f.kind != F.FACE_MAIN:
            continue
        out = build(f, gust.key, f.z0, f.z1, pattern=gust.pattern, screens=(KEEP_ZONE,))[2]
        half = math.dist(*edge(gust, f.index, z)) / 2
        want = [(s0 - half, s1 - half) for s0, s1 in FQ.slots_at(zoned, 0, f.index, z, cuts=False)]
        got = [(centred(gust, f.index, x.a, x.z0), centred(gust, f.index, x.b, x.z0)) for x in out.slots
               if x.z0 < z < x.z1]
        if not same(got, want):
            return False, "%s face %d at z %g: skin openings %r, slots_at %r" % (gust.key, f.index, z, got, want)
        odd += len(FQ.slots_at(gust, 0, f.index, z, cuts=False)) % 2
    if odd == 0:
        return False, "no main face with an odd slot count: the check can't tell the rules apart"
    return True, "keep_every %d: the skin's openings (and so its piers) are slots_at's on every main face of a " \
        "turned GUST block, %d of them with an odd slot count" % (KEEP_ZONE.keep_every, odd)


def check_pier_finish() -> tuple[bool, str]:
    """Catches pier_finish missing the courses or ungraded reveals, or reaching the joints, heads and sills."""
    rows = build(prism(LEN), pier_finish=V.FIN)[0]
    want = {S.COMPONENT_REVEAL: {V.FIN}, S.COMPONENT_JOINT: {V.JOINT}, "course": {V.FIN}, "lip": {V.STONE}}
    got: dict[str, set[str]] = {}
    for i, c in components(rows).items():
        if c == V.PIECE_SLOT and close(extent(rows, i, 1)[1], S.RECESS) and close(extent(rows, i, 1)[0], 0.0):
            c = "lip" if any(close(extent(rows, i, 0)[0], a) for a, _ in
                             ((x0 - LEN / 2, x1) for x0, x1 in spans(build(prism(LEN))[2], LEN))) else "course"
        if c in want:
            got.setdefault(c, set()).add(rows.part(i)[_FINISH])
    graded = build(prism(LEN), pier_finish=V.FIN, graded=True)[0]
    reveals = {graded.part(i)[_FINISH] for i, c in components(graded).items() if c == S.COMPONENT_REVEAL}
    if got != want or reveals != {V.BAND}:
        return False, "finishes %r (expected %r), graded reveals %r" % (got, want, reveals)
    return True, "pier_finish on the courses and reveals; joints JOINT, heads and sills STONE, graded reveals BAND"


def check_zone_refuses() -> tuple[bool, str]:
    """Catches overlapping zones, a bad zone value or a cut inside a zone building silently."""
    cut = on_face((LEN / 2 - SKIP, LEN / 2 + SKIP, ZONE[0], ZONE[1]))
    cases = (dict(screens=(SET_ZONE, KEEP_ZONE)), dict(screens=(SET_ZONE._replace(role="Nope"),)),
             dict(screens=(SET_ZONE._replace(glass_set=0.0),)), dict(screens=(KEEP_ZONE._replace(keep_every=0),)),
             dict(screens=(KEEP_ZONE._replace(opening=(Z0, Z1)),)), dict(screens=(SET_ZONE,), cuts=(cut,)))
    for kw in cases:
        try:
            build(prism(LEN), **kw)
        except ValueError:
            continue
        return False, "skin(%r) did not raise" % (kw,)
    return True, "%d bad zone cases raise" % len(cases)


CHECKS = (check_rhythm, check_glass_set, check_dark, check_cuts, check_cut_fields, check_stone_cut, check_open_void,
          check_open_lining, check_pockets, check_panels, check_chamfer,
          check_frustum,
          check_real_faces, check_real_cut,
          check_roles, check_joints, check_joint_count, check_coplanar, check_graded,
          check_counts, check_refuses, check_zone_screens, check_zone_glass, check_keep_every, check_zone_query,
          check_pier_finish, check_zone_refuses)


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
