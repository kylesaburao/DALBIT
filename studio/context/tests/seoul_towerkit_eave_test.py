#!/usr/bin/env python3
"""The shared tower kit's eave law and slab writer (studio/context/seoul_towerkit_eave.py). Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_eave_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.

The surface and z-fight checks on a non-convex outline borrow seoul_towerkit_band_test's probes (imported where used,
as that suite imports this one). Also the kit tests' part geometry, read back from the emitted rows
(seoul_towerkit_band_test and seoul_towerkit_cap_test import it): part_faces(row) and inside(row, p).
"""
import math
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_band as B  # noqa: E402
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
    return E.eave_ring(outline() if of is None else of, 0.0, V.BAND_H, V.BAND_PROUD, V.BAND_LIFT, V.BAND_LIFT_RUN,
                       V.BAND_TIP, V.EAVE_SEGS)


# ---------------------------------------------------------------------------------------------------- checks
def check_joints(of=None):
    """Catches neighbouring segments that don't share their end points exactly (a gap or step at a joint)."""
    ring = band_ring(of)
    bad = 0
    for k, seg in enumerate(ring):
        nxt = ring[(k + 1) % len(ring)]
        for field in ("inner", "bottom", "top", "top_inner", "bottom_inner", "mitre"):
            bad += 0 if getattr(seg, field)[1] == getattr(nxt, field)[0] else 1
    what = "plain outline" if of is None else ("Shape" if isinstance(of, F.Shape) else "wrapped outline")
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
    at the vertex, a top not level across the depth, or a slab that lifts by thickening (the outer face's bottom must
    rise with the lift, the soffit's wall line stay at z)."""
    ring = band_ring()
    pts = outline()
    ok = True
    for seg in ring:
        for e in (0, 1):
            at_vertex = seg.inner[e] in pts
            if at_vertex:
                ok = ok and seg.lift[e] == V.BAND_LIFT and abs(seg.proj[e] - (V.BAND_PROUD + V.BAND_TIP)) <= TOL
                ok = ok and abs(seg.top[e][2] - (V.BAND_H + V.BAND_LIFT)) <= TOL
            ok = ok and seg.top_inner[e][2] == seg.top[e][2] and seg.bottom_inner[e][2] == 0.0
            ok = ok and abs(seg.top[e][2] - seg.bottom[e][2] - V.BAND_H) <= TOL and seg.bottom[e][2] == seg.lift[e]
        if seg.level:
            ok = ok and seg.lift == (0.0, 0.0) and seg.top[0][2] == V.BAND_H
    mids = [s for s in ring if s.level]
    return ok and len(mids) > 0, ("lift 0 on the level runs (mid-side), BAND_LIFT and BAND_PROUD + BAND_TIP at "
                                  "vertices, the face BAND_H tall from the lift")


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
    """Catches a clockwise outline, one with a straight vertex (no mitre there) or a corner sharper than square
    accepted."""
    square = ((0.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0))
    straight = ((0.0, 0.0), (5.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0))
    sharp = ((0.0, 0.0), (10.0, 0.0), (2.0, 10.0))
    refused = 0
    for pts in (tuple(reversed(square)), straight, sharp):
        try:
            E.eave_ring(pts, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1)
        except ValueError:
            refused += 1
    return refused == 3, f"{refused} of 3 bad outlines refused (clockwise, straight, sharper than square)"


def wrapped():
    """A block with a fin wrapped on its south side: two reflex vertices where the fin meets the block, its two
    sides shorter than BAND_LIFT_RUN (one corner each) and its front shorter than two runs."""
    run = V.BAND_LIFT_RUN
    w, d, fin, out = 6 * run, 4 * run, 0.4 * run, 0.5 * run
    a, b = (w - fin) / 2, (w + fin) / 2
    return ((0.0, 0.0), (a, 0.0), (a, -out), (b, -out), (b, 0.0), (w, 0.0), (w, d), (0.0, d))


REFLEX = (1, 4)          # wrapped()'s reflex vertices
FIN_SIDES = (1, 3)       # its sides with one corner (the fin's sides)


def check_reflex():
    """Catches a reflex vertex that lifts or takes the tip (it must stand level, BAND_PROUD out on its plain mitre), a
    one-corner side whose ease doesn't come down to the plain projection at its reflex end, or a reflex vertex whose
    neighbours don't share its station exactly."""
    pts = wrapped()
    ring = band_ring(pts)
    bad = []
    for k, seg in enumerate(ring):
        for e in (0, 1):
            i = pts.index(seg.inner[e]) if seg.inner[e] in pts else None
            if i in REFLEX:
                n0 = F.edge_normal(pts[i - 1], pts[i])
                n1 = F.edge_normal(pts[i], pts[(i + 1) % len(pts)])
                m = E._mitre(n0, n1)
                want = (pts[i][0] + m[0] * V.BAND_PROUD, pts[i][1] + m[1] * V.BAND_PROUD)
                if seg.lift[e] != 0.0 or seg.proj[e] != V.BAND_PROUD or math.dist(seg.bottom[e][:2], want) > TOL:
                    bad.append((k, e))
    for side in FIN_SIDES:
        segs = [s for s in ring if s.side == side]
        lifted = [s for s in segs if not s.level]
        if len(lifted) != V.EAVE_SEGS or len(segs) != V.EAVE_SEGS:
            bad.append(("side", side, len(segs)))
    return len(bad) == 0, (f"reflex vertices level at BAND_PROUD on their mitres; the fin's sides ease over their "
                           f"length ({bad})")


def check_split():
    """Catches a split segment whose halves don't share the cut exactly or don't lie on the segment."""
    seg = [s for s in band_ring() if not s.level][2]
    a, b = E.split(seg, 0.25)
    ok = a.bottom[1] == b.bottom[0] and a.top[1] == b.top[0] and a.inner[1] == b.inner[0]
    ok = ok and a.bottom[0] == seg.bottom[0] and b.top[1] == seg.top[1]
    want = tuple(seg.top[0][k] + (seg.top[1][k] - seg.top[0][k]) * 0.25 for k in range(3))
    ok = ok and math.dist(a.top[1], want) <= TOL and a.normal == seg.normal
    return ok, "split at a quarter: halves meet on the segment's own lines"


def _stone_rows(ring, breaks=None):
    """Every segment of ring through stone with the band's skin (no gaps), and the rows."""
    rows, sink, meta = fresh()
    for k, seg in enumerate(ring):
        ends = () if breaks is None else breaks.get(k, ())
        E.stone(sink, V.PIECE_EAVE, seg, skin=B.SKIN, finish=V.BAND, underside=V.SOFFIT, meta=meta,
                component=COMPONENT, breaks=ends, flags=V.LOCKED)
    return [rows.part(i + 1) for i in range(rows.count())]


def _samples(seg):
    """(point, outward normal, finish) on the segment's outer face (down to just over its bottom arris), underside
    and top (seoul_towerkit_band_test's)."""
    import seoul_towerkit_band_test as BT
    n = (seg.normal[0], seg.normal[1], 0.0)
    out = []
    for u in BT.GRID:
        o = BT.lerp(seg.bottom[0], seg.bottom[1], u)
        top = seg.top[0][2] + (seg.top[1][2] - seg.top[0][2]) * u
        out += [((o[0], o[1], o[2] + (top - o[2]) * h), n, V.BAND) for h in BT.GRID]
    out += BT.arris_samples(seg) + [(p, nn, V.SOFFIT) for p, nn in BT.soffit_samples(seg)]
    return out + [(p, nn, V.BAND) for p, nn in BT.top_samples(seg)]


def _surface_faults(ring, parts):
    import seoul_towerkit_band_test as BT
    gaps, proud = [], []
    for k, seg in enumerate(ring):
        for p, n, finish in _samples(seg):
            if not BT.hits(parts, TR.add(p, TR.scale(n, -BT.PROBE)), finish):
                gaps.append(k)
            if BT.hits(parts, TR.add(p, TR.scale(n, BT.PROBE))):
                proud.append(k)
    return gaps, proud


def check_reflex_stone():
    """Catches stone on a non-convex outline (the fin's square corners, its reflex vertices) with a gap in its
    surfaces, stone proud of them, or two faces z-fighting (the joints gate's rule, seoul_towerkit_band_test)."""
    import seoul_towerkit_band_test as BT
    ring = band_ring(wrapped())
    parts = _stone_rows(ring)
    gaps, proud = _surface_faults(ring, parts)
    fights = BT.zfights(parts)
    ok = len(gaps) == 0 and len(proud) == 0 and len(fights) == 0
    return ok, (f"stone round the wrapped outline: {len(parts)} parts, {len(gaps)} gaps, {len(proud)} proud, "
                f"{len(fights)} z-fights {fights[:3]}")


LEG = (107.5, 375.0)     # SKY GATE's leg above 1,700: square convex corners, sides shorter than two runs


def check_square_corners():
    """Catches stone round a plain rectangle (SKY GATE's leg: every corner square) refused, a square corner without
    its full lift and tip, or its two sides' segments not meeting on its mitre: a gap in the surfaces, stone proud of
    them, or a z-fight."""
    import seoul_towerkit_band_test as BT
    w, d = LEG
    pts = ((0.0, 0.0), (w, 0.0), (w, d), (0.0, d))
    ring = band_ring(pts)
    parts = _stone_rows(ring)
    gaps, proud = _surface_faults(ring, parts)
    fights = BT.zfights(parts)
    tips = [seg for seg in ring if seg.inner[0] in pts]
    lifted = all(seg.lift[0] == V.BAND_LIFT and abs(seg.proj[0] - V.BAND_PROUD - V.BAND_TIP) <= TOL for seg in tips)
    ok = len(gaps) == 0 and len(proud) == 0 and len(fights) == 0 and lifted and len(tips) == 4
    return ok, (f"stone round a {w:g} x {d:g} rectangle: {len(parts)} parts, corners lifted {lifted}, "
                f"{len(gaps)} gaps, {len(proud)} proud, {len(fights)} z-fights {fights[:3]}")


def check_breaks():
    """Catches a broken ring's end left open (a probe just inside the end's station plane finds no stone), stone past
    it, or a z-fight at the end plates: the fin's front side dropped, its neighbours broken at the fin's corners."""
    import seoul_towerkit_band_test as BT
    ring = band_ring(wrapped())
    front = 2
    keep = [k for k, s in enumerate(ring) if s.side != front]
    kept = [ring[k] for k in keep]
    breaks = {}
    for j, k in enumerate(keep):
        if ring[(k + 1) % len(ring)].side == front:
            breaks[j] = (1,)
        if ring[k - 1].side == front:
            breaks[j] = (0,)
    parts = _stone_rows(kept, breaks)
    bad = []
    for j, ends in breaks.items():
        seg = kept[j]
        for e in ends:
            q = seg.quad(e)
            t = TR.unit(TR.sub(seg.bottom[1], seg.bottom[0]))
            away = TR.scale(t, -1.0 if e == 0 else 1.0)
            for wa, wb in ((0.25, 0.5), (0.5, 0.25), (0.75, 0.75)):
                p = BT.lerp(BT.lerp(q[0], q[1], wa), BT.lerp(q[3], q[2], wa), wb)
                if not BT.hits(parts, TR.add(p, TR.scale(away, BT.PROBE)), V.BAND):
                    bad.append((j, e, "open"))
                if BT.hits(parts, TR.add(p, TR.scale(away, 3 * BT.PROBE + B.SKIN))):
                    bad.append((j, e, "past"))
    fights = BT.zfights(parts)
    return len(bad) == 0 and len(fights) == 0 and len(breaks) == 2, (
        f"a broken ring's {len(breaks)} ends closed by their plates ({bad[:4]}), {len(fights)} z-fights")


SCAN = 0.02            # studs: the vertical scan's step before its ends are bisected
SCAN_IN = 1e-4         # studs: the scan line's depth behind the outer face
THICK_TOL = 1e-3       # studs: the read-back thickness's agreement (the scan line's depth times the soffit's slope)
NEAR_TIP = 0.05        # share of a corner segment from its vertex where the face is read


def stone_span(parts, p2, lo, hi):
    """The lowest and highest z of stone (BAND or SOFFIT parts) on the vertical line at plan point p2 between lo and
    hi, read back from the rows: a scan, its ends bisected."""
    stone = [r for r in parts if r[COL["finish"]] in (V.BAND, V.SOFFIT)]

    def solid(z):
        return any(inside(r, (p2[0], p2[1], z)) for r in stone)
    zs = [lo + SCAN * k for k in range(int((hi - lo) / SCAN) + 1)]
    hit = [z for z in zs if solid(z)]
    if len(hit) == 0:
        return None
    ends = []
    for z_in, z_out in ((hit[0], hit[0] - SCAN), (hit[-1], hit[-1] + SCAN)):
        for _ in range(40):
            mid = (z_in + z_out) / 2
            z_in, z_out = (mid, z_out) if solid(mid) else (z_in, mid)
        ends.append(z_in)
    return ends[0], ends[1]


def face_span(parts, seg, u):
    """The stone's (bottom, top) just behind the outer face at share u of seg, and the face's own there."""
    o = TR.add(TR.add(seg.bottom[0], TR.scale(TR.sub(seg.bottom[1], seg.bottom[0]), u)),
               (-seg.normal[0] * SCAN_IN, -seg.normal[1] * SCAN_IN, 0.0))
    want = (seg.bottom[0][2] + (seg.bottom[1][2] - seg.bottom[0][2]) * u,
            seg.top[0][2] + (seg.top[1][2] - seg.top[0][2]) * u)
    return stone_span(parts, o[:2], want[0] - 2 * V.BAND_H, want[1] + 2 * V.BAND_H), want


def check_thickness():
    """Catches an eave that lifts by thickening, read back from stone's rows round the Shape: beside each corner the
    stone behind the outer face must be exactly BAND_H thick, from z + the lift up (the soffit at the outer edge
    rising by the lift, BAND_LIFT at a chamfer face), and mid-side BAND_H thick from z, as before."""
    ring = band_ring(shape())
    parts = _stone_rows(ring)
    bad, seen = [], 0
    for k, seg in enumerate(ring):
        if seg.level:
            cases = [(0.5, 0.0)]
        elif seg.lift == (V.BAND_LIFT, V.BAND_LIFT):
            cases = [(0.5, V.BAND_LIFT)]
        else:
            continue
        for u, lift in cases:
            got, want = face_span(parts, seg, u)
            seen += 1
            if got is None or abs(got[1] - got[0] - V.BAND_H) > THICK_TOL or abs(got[0] - lift) > THICK_TOL:
                bad.append((k, got, want))
    for k, seg in enumerate(ring):
        for e in (0, 1):
            nxt = ring[(k + 1) % len(ring)]
            if e == 1 and nxt.lift == (V.BAND_LIFT, V.BAND_LIFT) and not seg.level:
                got, want = face_span(parts, seg, 1 - NEAR_TIP)
                seen += 1
                if got is None or abs(got[1] - got[0] - V.BAND_H) > THICK_TOL or abs(got[0] - want[0]) > THICK_TOL:
                    bad.append((k, got, want))
    return len(bad) == 0 and seen > 0, (f"stone behind the face BAND_H thick at {seen} reads (the chamfer faces' "
                                        f"soffits at BAND_LIFT, mid-side at z; off {bad[:3]})")


def check_back_closed():
    """Catches a lifted segment left open at the wall line above the wall's top (the level top, z + h): the band at a
    step under a turned block read as a thin lip with a dark trough behind it, its hollow showing through its back.
    Round the Shape and the wrapped outline, at every lifted segment, a probe just outside the wall line at every
    height of the lift there (between the level top and the stone's top) must find stone."""
    import seoul_towerkit_band_test as BT
    bad, seen = [], 0
    for of in (shape(), wrapped()):
        ring = band_ring(of)
        parts = _stone_rows(ring)
        for k, seg in enumerate(ring):
            if seg.level:
                continue
            for u in BT.GRID:
                lift = seg.lift[0] + (seg.lift[1] - seg.lift[0]) * u
                if lift <= BT.PROBE:
                    continue
                wall = BT.lerp(seg.top_inner[0], seg.top_inner[1], u)
                for h in BT.GRID:
                    seen += 1
                    p = (wall[0] + seg.normal[0] * BT.PROBE, wall[1] + seg.normal[1] * BT.PROBE, wall[2] - lift * h)
                    if not BT.hits(parts, p, V.BAND):
                        bad.append((k, u, h))
    return len(bad) == 0 and seen > 0, (f"lifted stone closed at the wall line through the lift: {seen} probes, "
                                        f"{len(bad)} open {bad[:3]}")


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
        parts = E.slab_polygon(sink, V.PIECE_EAVE, pts, 1.0, inside_pt, finish=V.STONE, meta=meta, flags=V.LOCKED)
        area = sum(polygon_area(f) for i in parts for n, f in part_faces(rows.part(i))
                   if all(_on_polygon_plane(p, pts) for p in f) and TR.dot(n, _plane_normal(pts)) > 0.5)
        want_area = polygon_area(pts[:3]) + (polygon_area((pts[0], pts[2], pts[3])) if len(pts) == 4 else 0.0)
        if len(parts) != want or (_planar(pts) and abs(area - want_area) > AREA_TOL):
            bad.append((len(pts), len(parts), want, round(area, 6), round(want_area, 6)))
    rows, sink, meta = fresh()
    needle = ((0, 0, 0), (12, 0, 0), (0.005, 0.1, 0))   # a half under MIN_LEG: refused, never written thin
    try:
        E.slab_polygon(sink, V.PIECE_EAVE, needle, 1.0, (0, 0, -1), finish=V.STONE, meta=meta,
                       flags=V.LOCKED)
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
    parts = E.face_course(sink, V.PIECE_EAVE, (o0, o1), lo, hi, n, 0.5, finish=V.STONE, meta=meta,
                           flags=V.LOCKED)
    outer = [f for i in parts for nn, f in part_faces(rows.part(i))
             if nn[1] < -1 + TOL and all(abs(p[1]) <= TOL for p in f)]
    area = sum(polygon_area(f) for f in outer)
    want = 20 * ((30 - 0) + (34 - 2)) / 2
    behind = all(c[1] >= -TOL for i in parts for c in rows.corners(i))
    return len(parts) == 3 and abs(area - want) <= AREA_TOL and behind, (
        f"face course: {len(parts)} parts, outer face {area:.6f} of {want}, all behind the face: {behind}")


def main():
    results = [check_joints(), check_joints(shape()), check_joints(wrapped()), check_count(), check_lift_law(),
               check_ease(), check_chamfer_share(), check_shape_corners(), check_shape_clamp(), check_mitre(),
               check_refusals(), check_reflex(), check_split(), check_slabs(), check_course(), check_reflex_stone(),
               check_square_corners(), check_breaks(), check_thickness(), check_back_closed()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
