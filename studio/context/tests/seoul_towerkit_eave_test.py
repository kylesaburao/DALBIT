#!/usr/bin/env python3
"""The shared tower kit's eave law and slab writer (studio/context/seoul_towerkit_eave.py). Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_eave_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.

Also the kit tests' part geometry, read back from the emitted rows (seoul_towerkit_band_test and
seoul_towerkit_cap_test import it): part_faces(row) and inside(row, p).
"""
import math
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_eave as E  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

TOL = 1e-9              # studs: float agreement
AREA_TOL = 1e-6         # square studs: the brief's area agreement
PREFIX = "Eave"
COMPONENT = "eave_test"
# The test outline: GUST's first block as the brief gives it, 560 by 430 with the 0.15 chamfer.
W, D, CHAMFER = 560, 430, 0.15
COL = {c: i for i, c in enumerate(SR.FIELDS[SR.KEY_PARTS])}


# ---------------------------------------------------------------------------------------------------- part geometry
def _frame(row):
    axes = TR.axes(row[COL["yaw"]], row[COL["pitch"]], row[COL["roll"]])
    centre = (row[COL["cx"]], row[COL["cy"]], row[COL["cz"]])
    half = (row[COL["sx"]] / 2, row[COL["sz"]] / 2, row[COL["sy"]] / 2)   # local X, Y (sz), Z (sy)
    return centre, axes, half


def _to_plan(centre, axes, local):
    return tuple(centre[i] + sum(local[k] * axes[k][i] for k in range(3)) for i in range(3))


def part_faces(row):
    """A box's or wedge's faces as (outward unit normal, plan points), from its row alone."""
    centre, axes, (hx, hy, hz) = _frame(row)
    if row[COL["shape"]] == SR.SHAPE_BOX:
        local = []
        for k, h in enumerate((hx, hy, hz)):
            for s in (-1, 1):
                a, b = [j for j in range(3) if j != k]
                ha, hb = (hx, hy, hz)[a], (hx, hy, hz)[b]
                quad = []
                for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    p = [0.0, 0.0, 0.0]
                    p[k], p[a], p[b] = s * h, u * ha, v * hb
                    quad.append(tuple(p))
                n = [0.0, 0.0, 0.0]
                n[k] = s
                local.append((tuple(n), quad))
    else:
        slope = TR.unit((0.0, hz, -hy))
        local = [((0.0, 0.0, 1.0), [(-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz)]),
                 ((0.0, -1.0, 0.0), [(-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz), (-hx, -hy, hz)]),
                 (slope, [(-hx, hy, hz), (hx, hy, hz), (hx, -hy, -hz), (-hx, -hy, -hz)]),
                 ((1.0, 0.0, 0.0), [(hx, -hy, hz), (hx, hy, hz), (hx, -hy, -hz)]),
                 ((-1.0, 0.0, 0.0), [(-hx, -hy, hz), (-hx, hy, hz), (-hx, -hy, -hz)])]
    out = []
    for n, pts in local:
        normal = tuple(sum(n[k] * axes[k][i] for k in range(3)) for i in range(3))
        out.append((normal, [_to_plan(centre, axes, p) for p in pts]))
    return out


def inside(row, p, tol=TOL):
    """Whether plan point p lies in the part (within tol), from its row alone."""
    centre, axes, (hx, hy, hz) = _frame(row)
    d = TR.sub(p, centre)
    x, y, z = (TR.dot(d, a) for a in axes)
    if abs(x) > hx + tol or abs(y) > hy + tol or abs(z) > hz + tol:
        return False
    if row[COL["shape"]] == SR.SHAPE_WEDGE:
        n = TR.unit((0.0, hz, -hy))
        return n[1] * (y + hy) + n[2] * (z + hz) <= tol
    return True


def polygon_area(pts):
    """A plane polygon's area."""
    total = (0.0, 0.0, 0.0)
    for i in range(1, len(pts) - 1):
        total = TR.add(total, TR.cross(TR.sub(pts[i], pts[0]), TR.sub(pts[i + 1], pts[0])))
    return TR.length(total) / 2


def fresh():
    rows = SR.RowWriter()
    parent = rows.model(PREFIX, stream=SR.STREAM_PERSISTENT)
    sink = SK.Sink(rows, TR.HouseIds(), parent, PREFIX, SR.STREAM_PERSISTENT)
    return rows, sink, sink.meta(V.PIECE_EAVE, COMPONENT)


def shape():
    return F.chamfered((0.0, 0.0), W, D, CHAMFER, 0.0)


def outline():
    return shape().points


def band_ring(of=None):
    return E.eave_ring(outline() if of is None else of, 0.0, V.BAND_H, V.BAND_PROUD, V.BAND_LIFT, V.BAND_LIFT_RUN, V.BAND_TIP, V.EAVE_SEGS)


# ---------------------------------------------------------------------------------------------------- checks
def check_joints(of=None):
    """Catches neighbouring segments that don't share their end points exactly (a gap or step at a joint)."""
    ring = band_ring(of)
    bad = 0
    for k, seg in enumerate(ring):
        nxt = ring[(k + 1) % len(ring)]
        for field in ("inner", "bottom", "top", "top_inner", "bottom_inner", "mitre"):
            bad += 0 if getattr(seg, field)[1] == getattr(nxt, field)[0] else 1
    what = "plain outline" if of is None else "Shape"
    return bad == 0, f"{what}: segment ends shared exactly round the ring ({len(ring)} segments, {bad} off)"


def check_count():
    """Catches the wrong number of segments per corner (EAVE_SEGS each side) or a missing level run (a plain
    outline: every vertex a corner)."""
    pts = outline()
    want = 0
    for i in range(len(pts)):
        L = math.dist(pts[i], pts[(i + 1) % len(pts)])
        want += 2 * V.EAVE_SEGS + (1 if L > 2 * V.BAND_LIFT_RUN else 0)
    ring = band_ring()
    level = sum(1 for s in ring if s.level)
    return len(ring) == want and level == 4, f"{len(ring)} segments (want {want}), {level} level runs"


def check_lift_law():
    """Catches a lift that isn't 0 mid-side or BAND_LIFT at a vertex, a projection that isn't BAND_PROUD + BAND_TIP
    at the vertex, or a top not level across the depth."""
    ring = band_ring()
    pts = outline()
    ok = True
    for seg in ring:
        for e in (0, 1):
            at_vertex = seg.inner[e] in pts
            if at_vertex:
                ok = ok and seg.lift[e] == V.BAND_LIFT and abs(seg.proj[e] - (V.BAND_PROUD + V.BAND_TIP)) <= TOL
                ok = ok and abs(seg.top[e][2] - (V.BAND_H + V.BAND_LIFT)) <= TOL
            ok = ok and seg.top_inner[e][2] == seg.top[e][2] and seg.bottom[e][2] == 0.0
        if seg.level:
            ok = ok and seg.lift == (0.0, 0.0) and seg.top[0][2] == V.BAND_H
    mids = [s for s in ring if s.level]
    return ok and len(mids) > 0, "lift 0 on the level runs (mid-side), BAND_LIFT and BAND_PROUD + BAND_TIP at vertices"


def check_ease():
    """Catches an ease that isn't tangent to the level run (a kink where the lift starts) or not full at the
    vertex."""
    run = V.BAND_LIFT_RUN
    start = E.eave_ease(run, run)
    full = E.eave_ease(0.0, run)
    step = run / V.EAVE_SEGS
    first, last = E.eave_ease(run - step, run), 1.0 - E.eave_ease(step, run)
    return start == 0.0 and abs(full - 1.0) <= TOL and first < last, (
        f"e(run) {start}, e(0) {full}, first segment's rise {first:.4f} under the last's {last:.4f}")


def check_chamfer_share():
    """Catches a chamfer edge shorter than 2 * run that drops to the level run (or steps) in its middle instead of
    sharing the lift."""
    ring = band_ring()
    pts = outline()
    n = len(pts)
    ok, seen = True, 0
    for side in range(n):
        L = math.dist(pts[side], pts[(side + 1) % n])
        if L >= 2 * V.BAND_LIFT_RUN:
            continue
        segs = [s for s in ring if s.side == side]
        mid = segs[len(segs) // 2 - 1]
        want = V.BAND_LIFT * E.eave_ease(L / 2, V.BAND_LIFT_RUN)
        ok = ok and len(segs) == 2 * V.EAVE_SEGS and abs(mid.lift[1] - want) <= TOL and mid.lift[1] > 0
        ok = ok and abs(math.dist(mid.inner[1], pts[side]) - L / 2) <= TOL
        seen += 1
    return ok and seen == 4, f"the {seen} chamfer edges share the lift: lifted {want:.3f} at their middles"


def check_shape_corners():
    """Catches a Shape's chamfer face that isn't one segment lifted the full BAND_LIFT and standing BAND_PROUD +
    BAND_TIP out along its length, a main face lifted at its middle, or a lift that doesn't ease in over the run
    before each chamfer (b2's ruling)."""
    sh = shape()
    ring = band_ring(sh)
    tip = V.BAND_PROUD + V.BAND_TIP
    ok, bad = True, []
    for side, kind in enumerate(sh.kinds):
        segs = [s for s in ring if s.side == side]
        if kind == F.FACE_CHAMFER:
            ok = len(segs) == 1 and segs[0].lift == (V.BAND_LIFT, V.BAND_LIFT)
            ok = ok and all(abs(p - tip) <= TOL for p in segs[0].proj)
            ok = ok and all(abs(t[2] - (V.BAND_H + V.BAND_LIFT)) <= TOL for t in segs[0].top)
        else:
            level = [s for s in segs if s.level]
            near = [s for s in segs if not s.level]
            reach = [math.dist(s.inner[0], sh.points[side]) for s in segs]
            ok = len(segs) == 2 * V.EAVE_SEGS + 1 and len(level) == 1 and level[0].lift == (0.0, 0.0)
            ok = ok and abs(reach[V.EAVE_SEGS] - V.BAND_LIFT_RUN) <= TOL          # the level run starts at `run`
            ok = ok and all(s.lift[0] > 0 or s.lift[1] > 0 for s in near)
            ok = ok and segs[0].lift[0] == V.BAND_LIFT and segs[-1].lift[1] == V.BAND_LIFT
        if not ok:
            bad.append(side)
    return len(bad) == 0, f"Shape: chamfer faces lifted whole, main faces ease in over the run, level mid-face ({bad})"


def check_shape_clamp():
    """Catches a Shape's main face too short for two runs that doesn't clamp each run to half the face (its lift
    must come down to 0 at the middle)."""
    small = F.chamfered((0.0, 0.0), V.BAND_LIFT_RUN * 1.5, V.BAND_LIFT_RUN * 1.2, CHAMFER, 0.0)
    ring = band_ring(small)
    mids = []
    for side, kind in enumerate(small.kinds):
        if kind == F.FACE_MAIN:
            segs = [s for s in ring if s.side == side]
            mids.append(segs[V.EAVE_SEGS - 1].lift[1])
    return all(m == 0.0 for m in mids) and len(mids) == 4, f"short main faces come down to 0 mid-face ({mids})"


def check_mitre():
    """Catches a joint's mitre that doesn't set a point square inside both faces (the plates' and lines' joints)."""
    ring = band_ring()
    worst = 0.0
    for k, seg in enumerate(ring):
        prev = ring[k - 1]
        p = seg.bottom[0][:2]
        q = (p[0] - seg.mitre[0][0], p[1] - seg.mitre[0][1])
        for n in (seg.normal, prev.normal):
            worst = max(worst, abs(((p[0] - q[0]) * n[0] + (p[1] - q[1]) * n[1]) - 1.0))
    return worst <= TOL, f"a unit step on each mitre is a unit inside both faces (worst {worst:.2e})"


def check_refusals():
    """Catches a clockwise or non-convex outline accepted (the skin and the mitres assume convex)."""
    square = ((0.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0))
    dent = ((0.0, 0.0), (10.0, 0.0), (5.0, 2.0), (10.0, 10.0), (0.0, 10.0))
    refused = 0
    for pts in (tuple(reversed(square)), dent):
        try:
            E.eave_ring(pts, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1)
        except ValueError:
            refused += 1
    return refused == 2, f"{refused} of 2 bad outlines refused"


def check_slabs():
    """Catches a slab whose footprint read back from its rows isn't the polygon given (a mirrored or misplaced
    wedge), or more parts than the shape needs."""
    cases = [  # (points, parts wanted)
        (((0, 0, 0), (12, 0, 0), (12, 5, 0), (0, 5, 0)), 1),          # rectangle: a box
        (((0, 0, 0), (12, 0, 0), (12, 8, 0), (0, 5, 0)), 2),          # right trapezoid: a box and a wedge
        (((0, 0, 0), (12, 0, 0), (0, 5, 0)), 1),                      # right triangle: a wedge
        (((0, 0, 0), (12, 0, 0), (4, 5, 0)), 2),                      # any triangle: two wedges
        (((0, 0, 3), (12, 0, 4), (13, 6, 5), (1, 7, 2)), 4),          # a quad off its plane: two triangles
    ]
    bad = []
    for pts, want in cases:
        rows, sink, meta = fresh()
        inside_pt = TR.add(TR.scale(TR.add(pts[0], pts[2]), 0.5), (0.0, 0.0, -1.0))
        parts = E.slab_polygon(sink, V.PIECE_EAVE, pts, 1.0, inside_pt, finish=V.STONE, meta=meta)
        area = sum(polygon_area(f) for i in parts for n, f in part_faces(rows.part(i))
                   if all(_on_polygon_plane(p, pts) for p in f) and TR.dot(n, _plane_normal(pts)) > 0.5)
        want_area = polygon_area(pts[:3]) + (polygon_area((pts[0], pts[2], pts[3])) if len(pts) == 4 else 0.0)
        if len(parts) != want or (_planar(pts) and abs(area - want_area) > AREA_TOL):
            bad.append((len(pts), len(parts), want, round(area, 6), round(want_area, 6)))
    rows, sink, meta = fresh()
    needle = ((0, 0, 0), (12, 0, 0), (0.005, 0.1, 0))   # a half under MIN_LEG: refused, never written thin
    try:
        E.slab_polygon(sink, V.PIECE_EAVE, needle, 1.0, (0, 0, -1), finish=V.STONE, meta=meta)
        bad.append("needle written")
    except ValueError:
        pass
    return len(bad) == 0, f"slab footprints read back from rows, parts per shape, a needle refused (off: {bad})"


def _plane_normal(pts):
    return TR.unit(TR.cross(TR.sub(pts[1], pts[0]), TR.sub(pts[2], pts[0])))


def _planar(pts):
    return len(pts) == 3 or abs(TR.dot(TR.sub(pts[3], pts[0]), _plane_normal(pts))) <= TOL


def _on_polygon_plane(p, pts):
    return abs(TR.dot(TR.sub(p, pts[0]), _plane_normal(pts))) <= 1e-6


def check_course():
    """Catches a face course whose outer face read back from its rows isn't the quad given, or that needs more than a
    box and two wedges."""
    rows, sink, meta = fresh()
    o0, o1, n = (0.0, 0.0), (20.0, 0.0), (0.0, -1.0)
    lo, hi = (0.0, 2.0), (30.0, 34.0)
    parts = E.face_course(sink, V.PIECE_EAVE, (o0, o1), lo, hi, n, 0.5, finish=V.STONE, meta=meta)
    outer = [f for i in parts for nn, f in part_faces(rows.part(i))
             if nn[1] < -1 + TOL and all(abs(p[1]) <= TOL for p in f)]
    area = sum(polygon_area(f) for f in outer)
    want = 20 * ((30 - 0) + (34 - 2)) / 2
    behind = all(c[1] >= -TOL for i in parts for c in rows.corners(i))
    return len(parts) == 3 and abs(area - want) <= AREA_TOL and behind, (
        f"face course: {len(parts)} parts, outer face {area:.6f} of {want}, all behind the face: {behind}")


def main():
    results = [check_joints(), check_joints(shape()), check_count(), check_lift_law(), check_ease(),
               check_chamfer_share(), check_shape_corners(), check_shape_clamp(), check_mitre(),
               check_refusals(), check_slabs(), check_course()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
