"""The stadium wall's forks, the branches' ends (brief 56 items 14, 17 and 41; w1's contract): the bronze seats each
branch end lands on, the bronze base on the ring beam under each fork with its uplight, and the bronze top shoe under
the mouth edge beam taking the branches that arrive over a pier. Pure: the layout (seoul_stadium_wall_forks_geom) is
passed in; the fits test their parts as rows (seoul_rows.RowWriter) with the Stadium section's own solids check
(seoul_stadium_checks.solids at PENETRATION_TOL). Plan studs, z above the street.
The suite: python3 studio/context/tests/seoul_stadium_wall_forks_ends_test.py

- A seat (the roof's springer method): a branch's square end face sits on a bronze seat whose one face is square to
  the branch and whose other is level, so the two meet exactly at any roll. The seat's square face is the end
  rectangle's bounding rectangle in the branch's level frame (its level across and its up in its vertical plane); it
  is a box and a wedge, the box only where the end stands clear of the level face.
- The ends are drawn back: the two branches meeting at a foot, or at a shoe, each stop the same distance t along
  their axes from the shared point (the foot on the ring beam, the landing on the edge beam's underside), the least t
  at which neither's end nor seat meets the other's (bisection over FIT_STEPS) and each seat keeps its level face.
- The base: a bronze plate BASE_T thick on the ring beam's top, square to the pier's bearing, wd.BASE_HALF_ALONG each
  way of the pier along the ring (the ring beam's cap stops there) and radially over the seats and the uplight's
  housing with BASE_MARGIN past them (it raises when they reach within BASE_MARGIN of its ends); four brass bolt caps
  in the margin at its corners.
- The uplight (items 10 and 17): seoul_roof_edges' housing (UPLIGHT_W along the ring, UPLIGHT_D across, UPLIGHT_H
  along its aim) on the base, HOUSING_GAP inward of the seats, its lowest edge on the base: its top faces up the fork,
  along the mean of its branches' directions (one branch's own at a fork with one), and carries the roof's
  Kit.Light.GardenUplight on that face (the emitter's).
- The top shoe: bronze under the edge beam, at least wd.SHOE_HALF_ALONG each way of the landing along the beam's axis
  (the roof's measure for its housing slides: along the axis, read square to it, seoul_roof_edge_slides') and the
  beam's EDGE_W plus SHOE_MARGIN each side across, grown where its seats' level faces reach further (with SHOE_MARGIN
  round them: the branches lean out, so their ends stand inward of the beam), clipped at the end faces; Shoe.along
  gives its reach in the roof's measure. Its top follows the beam's underside: one piece per underside span it passes
  (the end plate's level underside on a springing segment, each oak length's pitched underside); at a station two
  pieces stand SHOE_REVEAL apart past their plan bend, as the beam's own lengths do. Its bottom is SHOE_T under the
  lowest top; four brass caps on the sides of the piece under the landing.
- The slot (item 41): the beam's light line runs on unbroken through the shoe. A piece the line passes over is two
  bronze cheeks, one each side of an open slot from its top to its bottom, so the line's Soffit lights shine down
  through it; each cheek is a box and a wedge with a level bottom. The slot is as wide as the line's rows (its strips
  and corner fills, the roof's built rows passed in) reach across within the piece's length, and SLOT_REVEAL more each
  side (and along past each end); a piece with no line over it is whole. A top seat under the slot is cut the same
  way: its slices either side stop at the slot's faces (seat_spans), so nothing stands in front of the line.

API
    seat(end, u, up, plane_z, below) -> list[spec]: the seat at a branch end (end the end face's centre, u the
        branch's direction foot to top, up its depth axis, plane_z the level face's height, below True at a foot).
    seat_frame(u, up) -> (s0, up0, hs, hu): the end rectangle's level frame and half-extents.
    fit(junction, dirs, ups, sign, t0) -> float: the draw-back (above).
    foot(junction, radial, dirs, ups) -> Foot: the base, seats, ends and housing of one fork.
    features(beam) -> list[Feature]: a beam's underside stretches from its first end face; envelope(features, lo, hi):
        the lowest one over each stretch; project(axis, p) -> (along, across) against the beam's axis.
    shoe(beam, landing, on_axis, dirs, ups, line) -> Shoe: the shoe's pieces (each with its slot), its reach along
        the beam, its seats, ends, caps and how far a seat overhangs it (0 once grown); line the beam's light-line rows
        as corner lists. slot(piece, line) -> its slot's (right, left) across, or None; piece_specs(piece, bottom) ->
        its parts.
"""
from __future__ import annotations

import math
from typing import NamedTuple, Optional, Sequence

import seoul_roof_dims as rdims
import seoul_roof_edges as redges
import seoul_rows as rows
import seoul_stadium_checks as sc
import seoul_stadium_wall_dims as wd
import seoul_stadium_wall_forks_geom as geom
import seoul_towers_rows as tr

Vec = geom.Vec
Vec2 = geom.Vec2
Spec = object

# --- this module's values ---------------------------------------------------------------------------------------------
BASE_T = geom.NODE_T                  # the base plate: as thick as a node plate
BASE_MARGIN = 2 * geom.BOLT_D         # past the seats and housing, room for its bolt caps
SHOE_T = geom.W / 2                   # the shoe's depth under its lowest top: half a branch's width
SHOE_MARGIN = wd.PIER_SHOE_MARGIN     # the shoe stands this far past the beam's faces each side, as the piers' shoes
SHOE_REVEAL = redges.JOINT_REVEAL     # two shoe pieces at a station stand this far apart, as the beam's lengths
SLOT_REVEAL = redges.LINE_REVEAL      # a shoe's slot stands this far off the light line's rows, each side and along
HOUSING_GAP = geom.BOLT_D             # the uplight's housing stands this far inward of the seats
STUB = 4 * geom.H                     # a branch is tested this far from its end: the two branches only diverge past it
FIT_STEPS = 20                        # the fit's bisection steps: FIT_MAX / 2 ** FIT_STEPS is under 1e-4 studs
FIT_MAX = 6 * geom.H                  # no end draws back further (a fit that would raises)
SHOE_PASSES = 8                       # rounds growing a shoe over its seats (it settles within MIN_LEG)
MIN_LEG = tr.MIN_LEG
PROBE_FINISH = rows.FINISH_PALETTE + rdims.BRONZE   # the fits' scratch rows' finish (any valid one)
UP = geom.UP


# --- a seat -----------------------------------------------------------------------------------------------------------
def seat_frame(u: Vec, up: Vec) -> tuple[Vec, Vec, float, float]:
    up0 = geom.level_up(u)
    s0 = tr.unit(tr.cross(u, up0))
    across = tr.unit(tr.cross(up, u))
    corners = [tr.add(tr.scale(across, i * geom.W / 2), tr.scale(up, j * geom.H / 2))
               for i in (-1.0, 1.0) for j in (-1.0, 1.0)]
    return s0, up0, max(abs(tr.dot(c, s0)) for c in corners), max(abs(tr.dot(c, up0)) for c in corners)


def _flat(p: Vec, z: float) -> Vec:
    return (p[0], p[1], z)


def seat(end: Vec, u: Vec, up: Vec, plane_z: float, below: bool,
         span: Optional[tuple[float, float]] = None) -> list[Spec]:
    """The seat's parts; span (a0, a1) along its level across s0 keeps only that slice of it (the whole -hs..hs)."""
    s0, up0, hs, hu = seat_frame(u, up)
    a0, a1 = (-hs, hs) if span is None else span
    shift = tr.scale(s0, (a0 + a1) / 2)
    lo = tr.add(tr.sub(end, tr.scale(up0, hu)), shift)
    hi = tr.add(tr.add(end, tr.scale(up0, hu)), shift)
    width = a1 - a0
    out: list[Spec] = []
    if below:
        h = lo[2] - plane_z
        if h > MIN_LEG:
            mid = (lo[2] + plane_z) / 2
            out.append(geom.Bar(_flat(hi, mid), _flat(lo, mid), width, h, UP))
        out.append(geom.Tri(_flat(hi, lo[2]), hi, lo, width))
    else:
        h = plane_z - hi[2]
        if h > MIN_LEG:
            mid = (hi[2] + plane_z) / 2
            out.append(geom.Bar(_flat(hi, mid), _flat(lo, mid), width, h, UP))
        out.append(geom.Tri(_flat(lo, hi[2]), lo, hi, width))
    return out


def seat_spans(end: Vec, u: Vec, up: Vec, p: Piece) -> Optional[list[tuple[float, float]]]:
    """The slices (along the seat's level across s0) of a top seat clear of piece p's slot: every point of a slice
    stands at or outside the slot's faces across the piece, as its cheeks do, so the line's light falls clear between
    them. None when the whole seat already stands clear (or p has no slot)."""
    if p.slot is None:
        return None
    s0, up0, hs, hu = seat_frame(u, up)
    _, left, _ = _frame(p)
    c_end = (end[0] - p.p0[0]) * left[0] + (end[1] - p.p0[1]) * left[1]
    ks = s0[0] * left[0] + s0[1] * left[1]
    bh = hu * abs(up0[0] * left[0] + up0[1] * left[1])   # how far its profile (up0's plan part) reaches across
    lo, hi = p.slot
    if c_end + hs * abs(ks) + bh <= lo or c_end - hs * abs(ks) - bh >= hi:
        return None
    if abs(ks) < tr.RIGHT_TOL:
        raise ValueError("seoul_stadium_wall_forks_ends: a top seat at %r lies along the light line's slot, so no "
                         "slice of it clears the slot" % (end,))
    cuts = sorted(((lo - c_end - bh) / ks, (hi - c_end + bh) / ks))   # where it leaves the slot, each side
    out = [(a0, a1) for a0, a1 in ((-hs, min(hs, cuts[0])), (max(-hs, cuts[1]), hs)) if a1 - a0 > MIN_LEG]
    return out


def _min_t(u: Vec, up: Vec, sign: float, gap: float) -> float:
    """The least draw-back keeping the seat's level face clear of the end: gap is how far the level face stands past
    the shared point (up at a foot, down at a shoe)."""
    _, up0, _, hu = seat_frame(u, up)
    return max(0.0, (gap + hu * up0[2]) / u[2])


def _rows(junction: Vec, dirs: Sequence[Vec], ups: Sequence[Vec], sign: float, t: float, plane_z: float
          ) -> tuple[list[list[Spec]], list[Vec]]:
    """Each branch's end stub and seat at draw-back t: sign +1 at a foot (the body above the junction), -1 at a shoe."""
    groups, ends = [], []
    for u, up in zip(dirs, ups):
        body = tr.scale(u, sign)
        end = tr.add(junction, tr.scale(body, t))
        ends.append(end)
        groups.append([geom.Bar(end, tr.add(end, tr.scale(body, STUB)), geom.W, geom.H, up)]
                      + seat(end, u, up, plane_z, sign > 0))
    return groups, ends


def apart(groups: Sequence[Sequence[Spec]]) -> bool:
    """Whether no part of one group reaches into a part of another (the section's solids test, with no tolerance:
    touching is apart, so two seats' level faces never overlap in one plane)."""
    w = rows.RowWriter()
    model = w.model("Probe")
    owner = []
    for g, specs in enumerate(groups):
        for spec in specs:
            geom.write(w, spec, finish=PROBE_FINISH, meta=0, flags="", model=model)
            owner.append(g)
    found = sc.solids(w.decoded()[rows.KEY_PARTS], rows.corners, tol=0.0)["offenders"]
    return all(owner[i - 1] == owner[j - 1] for i, j, _ in found)


def fit(junction: Vec, dirs: Sequence[Vec], ups: Sequence[Vec], sign: float, plane_z: float) -> float:
    gap = sign * (plane_z - junction[2])
    lo = max(_min_t(u, up, sign, gap) for u, up in zip(dirs, ups))
    if len(dirs) < 2 or apart(_rows(junction, dirs, ups, sign, lo, plane_z)[0]):
        return lo
    hi = FIT_MAX
    if not apart(_rows(junction, dirs, ups, sign, hi, plane_z)[0]):
        raise ValueError("seoul_stadium_wall_forks_ends: two branches still meet %.1f from their junction %r"
                         % (hi, junction))
    for _ in range(FIT_STEPS):
        mid = (lo + hi) / 2
        lo, hi = (lo, mid) if apart(_rows(junction, dirs, ups, sign, mid, plane_z)[0]) else (mid, hi)
    return hi


# --- the foot ---------------------------------------------------------------------------------------------------------
class Foot(NamedTuple):
    ends: list[Vec]            # each branch's end face centre, in dirs' order
    seats: list[list[Spec]]    # each branch's seat
    base: geom.Box
    caps: list[geom.Cap]
    housing: geom.Box


def _extent(specs: Sequence[Spec], radial: Vec2) -> tuple[float, float, float, float]:
    """The specs' plan corners' extent (r0, r1, t0, t1) along radial and its left, from the origin."""
    w = rows.RowWriter()
    model = w.model("Probe")
    pts = []
    for spec in specs:
        pts += rows.corners(w.part(geom.write(w, spec, finish=PROBE_FINISH, meta=0, flags="", model=model)))
    rs = [p[0] * radial[0] + p[1] * radial[1] for p in pts]
    ts = [-p[0] * radial[1] + p[1] * radial[0] for p in pts]
    return min(rs), max(rs), min(ts), max(ts)


def foot(junction: Vec, radial: Vec2, dirs: Sequence[Vec], ups: Sequence[Vec]) -> Foot:
    top = junction[2] + BASE_T
    t = fit(junction, dirs, ups, 1.0, top)
    groups, ends = _rows(junction, dirs, ups, 1.0, t, top)
    seats = [g[1:] for g in groups]
    r0, r1, t0, t1 = _extent([s for g in seats for s in g], radial)
    tj = -junction[0] * radial[1] + junction[1] * radial[0]
    rad3, left3 = (radial[0], radial[1], 0.0), (-radial[1], radial[0], 0.0)
    aim = tr.unit(tr.scale(tr.add(dirs[0], dirs[-1]), 0.5))
    hx = tr.unit(tr.sub(left3, tr.scale(aim, tr.dot(left3, aim))))
    half = (redges.UPLIGHT_W / 2, redges.UPLIGHT_H / 2, redges.UPLIGHT_D / 2)
    axes = (hx, aim, tr.cross(hx, aim))

    def reach(v: Vec) -> float:
        """The housing's half-extent along v."""
        return sum(h * abs(tr.dot(a, v)) for h, a in zip(half, axes))

    hr = r0 - HOUSING_GAP - reach(rad3)
    r0 = min(r0, hr - reach(rad3))
    t0, t1 = min(t0, tj - reach(left3)), max(t1, tj + reach(left3))

    def point(r: float, tt: float, z: float) -> Vec:
        return tr.add(tr.add(tr.scale(rad3, r), tr.scale(left3, tt)), (0.0, 0.0, z))

    long = wd.BASE_HALF_ALONG
    if max(tj - t0, t1 - tj) + BASE_MARGIN > long:
        raise ValueError("seoul_stadium_wall_forks_ends: a fork's seats and uplight reach %.2f along the ring from its "
                         "pier, past BASE_HALF_ALONG %.2f less the base's margin" % (max(tj - t0, t1 - tj), long))
    base = geom.Box(point((r0 + r1) / 2, tj, junction[2] + BASE_T / 2), rad3, UP, r1 - r0 + 2 * BASE_MARGIN,
                    2 * long, BASE_T)
    caps = [geom.Cap(point(r0 - BASE_MARGIN / 2 if i < 0 else r1 + BASE_MARGIN / 2,
                           tj + j * (long - BASE_MARGIN / 2), top + geom.BOLT_H / 2),
                     UP, geom.BOLT_D, geom.BOLT_H) for i, j in geom.CORNER_SIGNS]
    housing = geom.Box(point(hr, tj, top + reach(UP)), hx, aim, redges.UPLIGHT_W, redges.UPLIGHT_D, redges.UPLIGHT_H)
    return Foot(ends, seats, base, caps, housing)


# --- the shoe ---------------------------------------------------------------------------------------------------------
def _plan(p: Sequence[float]) -> Vec2:
    return (p[0], p[1])


def project(axis: Sequence[Vec], p: Sequence[float]) -> tuple[float, float]:
    """A plan point's place against a beam's axis (plan): the cumulative distance along it of the nearest point, and
    the point's offset across (positive to the axis' left)."""
    best, at, side, acc = math.inf, 0.0, 0.0, 0.0
    for a, b in zip(axis, axis[1:]):
        d = (b[0] - a[0], b[1] - a[1])
        n = math.hypot(*d)
        d = (d[0] / n, d[1] / n)
        k = max(0.0, min(n, (p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1]))
        q = (a[0] + d[0] * k, a[1] + d[1] * k)
        dist = math.dist(q, _plan(p))
        if dist < best:
            best, at, side = dist, acc + k, -(p[0] - q[0]) * d[1] + (p[1] - q[1]) * d[0]
        acc += n
    return at, side


def along_3d(axis: Sequence[Vec], s: float, to_3d: bool) -> float:
    """A place along a beam's axis turned between project()'s plan measure and the measure along the axis itself
    (seoul_roof_edge_slides': the roof's housings keep clear of a shoe's reach in it)."""
    acc2 = acc3 = 0.0
    for a, b in zip(axis, axis[1:]):
        n2, n3 = math.dist(a[:2], b[:2]), math.dist(a, b)
        if (s <= acc2 + n2) if to_3d else (s <= acc3 + n3):
            return acc3 + (s - acc2) * n3 / n2 if to_3d else acc2 + (s - acc3) * n2 / n3
        acc2, acc3 = acc2 + n2, acc3 + n3
    return acc3 + (s - acc2) if to_3d else acc2 + (s - acc3)


def under_along(axis: Sequence[Vec], s3: float) -> float:
    """project()'s plan measure of the underside point at axis measure s3 (the axis point there less EDGE_H / 2 along
    its segment's up: forward of it in plan by EDGE_H / 2 times the segment's pitch's sine; level on the springing
    segments), as the roof reads its housings' places square to the axis."""
    acc3 = 0.0
    last = len(axis) - 2
    for i, (a, b) in enumerate(zip(axis, axis[1:])):
        n3 = math.dist(a, b)
        if s3 <= acc3 + n3 or i == last:
            spring = i == 0 or i == last
            return along_3d(axis, s3, False) + (0.0 if spring else rdims.EDGE_H / 2 * (b[2] - a[2]) / n3)
        acc3 += n3
    return along_3d(axis, s3, False)


class Feature(NamedTuple):
    """One straight stretch of a beam's underside: a bottom face's centre line from p0 to p1 (every such face holds
    the beam's level across, so its height runs linearly along it), and its range s0..s1 along the beam's axis."""
    p0: Vec
    p1: Vec
    s0: float
    s1: float


def features(beam: geom.Beam) -> list[Feature]:
    """The underside from the first end face: the end plate's level underside, the springer's sloped underside, each
    oak length's bottom face (its axis less half the beam's depth along its up), and the far end's two."""
    a0, a1 = beam.spring_from
    b0, b1 = beam.spring_to
    f0 = (beam.faces[0][0], beam.faces[0][1], a0[2])
    f1 = (beam.faces[1][0], beam.faces[1][1], a1[2])
    segs = [(f0, a0), (a0, b0)]
    for p, q in beam.lengths:
        up = geom.level_up(tr.unit(tr.sub(q, p)))
        drop = tr.scale(up, rdims.EDGE_H / 2)
        segs.append((tr.sub(p, drop), tr.sub(q, drop)))
    segs += [(b1, a1), (a1, f1)]
    return [Feature(p, q, project(beam.axis, p)[0], project(beam.axis, q)[0]) for p, q in segs]


def _at(f: Feature, s: float) -> Vec:
    k = (s - f.s0) / (f.s1 - f.s0)
    return tr.add(f.p0, tr.scale(tr.sub(f.p1, f.p0), k))


def envelope(fs: Sequence[Feature], lo: float, hi: float) -> list[tuple[int, float, float]]:
    """The lowest feature over each stretch of lo..hi: (feature index, s0, s1), merged; none over a reveal."""
    cuts = {lo, hi}
    for i, f in enumerate(fs):
        cuts |= {x for x in (f.s0, f.s1) if lo < x < hi}
        for g in fs[i + 1:]:
            x0, x1 = max(f.s0, g.s0), min(f.s1, g.s1)
            if x1 <= x0:
                continue
            d0, d1 = _at(f, x0)[2] - _at(g, x0)[2], _at(f, x1)[2] - _at(g, x1)[2]
            if d0 * d1 < 0:
                x = x0 + (x1 - x0) * d0 / (d0 - d1)
                if lo < x < hi:
                    cuts.add(x)
    xs = sorted(cuts)
    out: list[tuple[int, float, float]] = []
    for x0, x1 in zip(xs, xs[1:]):
        mid = (x0 + x1) / 2
        cover = [i for i, f in enumerate(fs) if f.s0 <= mid <= f.s1]
        if not cover:
            continue
        i = min(cover, key=lambda k: _at(fs[k], mid)[2])
        if out and out[-1][0] == i and abs(out[-1][2] - x0) < MIN_LEG:
            out[-1] = (i, out[-1][1], x1)
        else:
            out.append((i, x0, x1))
    return out


Slot = tuple[float, float]


class Piece(NamedTuple):
    p0: Vec2         # on its feature's plan line
    p1: Vec2
    z0: float        # its top at p0
    z1: float        # at p1
    c0: float        # its sides: across from that line (positive toward its left), the right one
    c1: float        # the left one
    slot: Optional[Slot] = None   # its open slot's right and left faces across (None: a whole piece)


class Shoe(NamedTuple):
    pieces: list[Piece]
    bottom: float
    along: tuple[float, float]   # its reach along the beam's axis from the landing, each way (the first negative)
    ends: list[Vec]
    seats: list[list[Spec]]
    caps: list[geom.Cap]
    overhang: float          # how far a seat's top reaches past the shoe's footprint (0 when inside)


def _dir(f: Feature) -> Vec2:
    d = (f.p1[0] - f.p0[0], f.p1[1] - f.p0[1])
    n = math.hypot(*d)
    return (d[0] / n, d[1] / n)


def pieces(fs: Sequence[Feature], lo: float, hi: float, c0: float, c1: float) -> list[Piece]:
    """The shoe's pieces from lo to hi along the beam, c0 to c1 across: one per stretch of the underside's lower
    envelope; two whose plan turns stand apart past the bend's bisector at every corner and SHOE_REVEAL more."""
    runs = [list(r) for r in envelope(fs, lo, hi)]
    reach = max(-c0, c1)
    for r, q in zip(runs, runs[1:]):
        da, db = _dir(fs[r[0]]), _dir(fs[q[0]])
        phi = math.acos(max(-1.0, min(1.0, da[0] * db[0] + da[1] * db[1])))
        if phi < tr.RIGHT_TOL:
            continue
        need = 2 * reach * math.tan(phi / 2) + SHOE_REVEAL
        short = need - (q[1] - r[2])
        if short > 0:
            r[2] -= short / 2
            q[1] += short / 2
    out = []
    for i, x0, x1 in runs:
        if x1 - x0 > MIN_LEG:
            a, b = _at(fs[i], x0), _at(fs[i], x1)
            out.append(Piece(_plan(a), _plan(b), a[2], b[2], c0, c1))
    return out


def _block(p: Piece, bottom: float, a0: float, a1: float) -> list[Spec]:
    """The piece's solid between across a0 and a1: a box under its lowest top and a wedge up to its sloped top."""
    d, left, _ = _frame(p)
    off = (left[0] * (a0 + a1) / 2, left[1] * (a0 + a1) / 2)
    q0, q1 = (p.p0[0] + off[0], p.p0[1] + off[1]), (p.p1[0] + off[0], p.p1[1] + off[1])
    width = a1 - a0
    low = min(p.z0, p.z1)
    out: list[Spec] = []
    if low - bottom > MIN_LEG:
        mid = (low + bottom) / 2
        out.append(geom.Bar((q0[0], q0[1], mid), (q1[0], q1[1], mid), width, low - bottom, UP))
    if abs(p.z1 - p.z0) > MIN_LEG:
        hi_end, lo_end = (q1, q0) if p.z1 > p.z0 else (q0, q1)
        corner = (hi_end[0], hi_end[1], low)
        out.append(geom.Tri(corner, (hi_end[0], hi_end[1], max(p.z0, p.z1)), (lo_end[0], lo_end[1], low), width))
    return out


def piece_specs(p: Piece, bottom: float) -> list[Spec]:
    """A whole piece's parts, or its two cheeks' either side of its slot."""
    if p.slot is None:
        return _block(p, bottom, p.c0, p.c1)
    return _block(p, bottom, p.c0, p.slot[0]) + _block(p, bottom, p.slot[1], p.c1)


def _frame(p: Piece) -> tuple[Vec2, Vec2, float]:
    """A piece's plan unit direction, its left and its length."""
    d = (p.p1[0] - p.p0[0], p.p1[1] - p.p0[1])
    n = math.hypot(*d)
    return (d[0] / n, d[1] / n), (-d[1] / n, d[0] / n), n


def _reach_across(p: Piece, pts: Sequence[Vec], lo: float, hi: float) -> list[float]:
    """Where a convex solid (its corners) stands across the piece within lo..hi along it: its corners inside, and the
    points where the segments between its corners cross the planes at lo and hi (their hull is the solid's part
    there)."""
    d, left, _ = _frame(p)
    ka = [((q[0] - p.p0[0]) * d[0] + (q[1] - p.p0[1]) * d[1], (q[0] - p.p0[0]) * left[0] + (q[1] - p.p0[1]) * left[1])
          for q in pts]
    out = [a for k, a in ka if lo <= k <= hi]
    for i, (k0, a0) in enumerate(ka):
        for k1, a1 in ka[i + 1:]:
            out += [a0 + (a1 - a0) * (plane - k0) / (k1 - k0) for plane in (lo, hi)
                    if min(k0, k1) < plane < max(k0, k1)]
    return out


def slot(p: Piece, line: Sequence[Sequence[Vec]]) -> Optional[Slot]:
    """The slot a piece needs round the light line's rows (each a convex solid's corners): how far right and left
    across they reach within its length and SLOT_REVEAL past each end, with SLOT_REVEAL more each side; None when no
    row passes over it."""
    _, _, n = _frame(p)
    across = [a for pts in line for a in _reach_across(p, pts, -SLOT_REVEAL, n + SLOT_REVEAL)]
    if len(across) == 0:
        return None
    got = (min(across) - SLOT_REVEAL, max(across) + SLOT_REVEAL)
    if got[0] <= p.c0 + MIN_LEG or got[1] >= p.c1 - MIN_LEG:
        raise ValueError("seoul_stadium_wall_forks_ends: the light line's slot %.3f..%.3f leaves no cheek inside the "
                         "shoe piece's sides %.3f..%.3f" % (got[0], got[1], p.c0, p.c1))
    return got


def _corners(specs: Sequence[Spec]) -> list[Vec]:
    w = rows.RowWriter()
    model = w.model("Probe")
    out: list[Vec] = []
    for spec in specs:
        out += rows.corners(w.part(geom.write(w, spec, finish=PROBE_FINISH, meta=0, flags="", model=model)))
    return out


def shoe(beam: geom.Beam, landing: Vec, on_axis: Vec, dirs: Sequence[Vec], ups: Sequence[Vec],
         line: Sequence[Sequence[Vec]]) -> Shoe:
    """The shoe at a landing, grown along and across over its seats (SHOE_PASSES rounds: a longer shoe may sit
    lower, which draws the ends back further), each piece slotted round the light line's rows."""
    fs = features(beam)
    total = project(beam.axis, beam.axis[-1])[0]
    centre, _ = project(beam.axis, landing)
    half_w = rdims.EDGE_W / 2 + SHOE_MARGIN
    c3 = along_3d(beam.axis, project(beam.axis, on_axis)[0], True)
    lo = under_along(beam.axis, c3 - wd.SHOE_HALF_ALONG) - centre
    hi = under_along(beam.axis, c3 + wd.SHOE_HALF_ALONG) - centre
    c0, c1 = -half_w, half_w
    held = math.nan
    for _ in range(SHOE_PASSES):
        ps = pieces(fs, max(0.0, centre + lo), min(total, centre + hi), c0, c1)
        bottom = min(min(p.z0, p.z1) for p in ps) - SHOE_T
        if bottom != held:
            held = bottom
            t = fit(landing, dirs, ups, -1.0, bottom)
            groups, ends_ = _rows(landing, dirs, ups, -1.0, t, bottom)
            seats = [g[1:] for g in groups]
            where = [project(beam.axis, c) for c in _corners([x for g in seats for x in g])]
        before, after = _past_ends(ps, [c for c in _corners([x for g in seats for x in g])
                                        if abs(c[2] - bottom) <= MIN_LEG])
        grown = (min(lo, min(a for a, _ in where) - centre - SHOE_MARGIN) - before,
                 max(hi, max(a for a, _ in where) - centre + SHOE_MARGIN) + after,
                 min(c0, min(c for _, c in where) - SHOE_MARGIN), max(c1, max(c for _, c in where) + SHOE_MARGIN))
        if max(abs(g - h) for g, h in zip(grown, (lo, hi, c0, c1))) <= MIN_LEG:
            break
        lo, hi, c0, c1 = grown
    else:
        raise ValueError("seoul_stadium_wall_forks_ends: the shoe at %r still grows after %d passes"
                         % (landing, SHOE_PASSES))
    main = min(ps, key=lambda p: _seg_dist(_plan(landing), p.p0, p.p1))
    tops = [c for c in _corners([x for g in seats for x in g]) if abs(c[2] - bottom) <= MIN_LEG]
    over = max([0.0] + [min(_outside(p, c) for p in _bridged(ps)) for c in tops])
    reach = (_axis_of(beam.axis, centre + lo) - c3, _axis_of(beam.axis, centre + hi) - c3)
    ps = [p._replace(slot=slot(p, line)) for p in ps]
    seats = [_split(e, u, up, bottom, ps, g) for e, u, up, g in zip(ends_, dirs, ups, seats)]
    return Shoe(ps, bottom, reach, ends_, seats, _shoe_caps(main, bottom), over)


def _split(end: Vec, u: Vec, up: Vec, bottom: float, ps: Sequence[Piece], whole: list[Spec]) -> list[Spec]:
    """A top seat cut either side of the slot of the piece it stands under (seat_spans), else whole."""
    p = min(ps, key=lambda q: _seg_dist(_plan(end), q.p0, q.p1))
    spans = seat_spans(end, u, up, p)
    if spans is None:
        return whole
    return [x for a in spans for x in seat(end, u, up, bottom, False, a)]


def _past_ends(ps: Sequence[Piece], tops: Sequence[Vec]) -> tuple[float, float]:
    """How far a seat's level face reaches before the first piece's start and past the last piece's end, each along
    that piece's own line (the beam's axis turns at its stations, so its projection can fall short there)."""
    first, last = ps[0], ps[-1]
    df, dl = _unit2(first), _unit2(last)
    before = max([0.0] + [-((c[0] - first.p0[0]) * df[0] + (c[1] - first.p0[1]) * df[1]) for c in tops])
    after = max([0.0] + [(c[0] - last.p1[0]) * dl[0] + (c[1] - last.p1[1]) * dl[1] for c in tops])
    return before, after


def _bridged(ps: Sequence[Piece]) -> list[Piece]:
    """The pieces each reaching across the reveal to its neighbours' bisector at every corner: the shoe's footprint,
    its reveals in (a reveal at a plan turn opens toward the turn's outside)."""
    out = list(ps)
    for k in range(len(ps) - 1):
        a, b = out[k], out[k + 1]
        mid = ((a.p1[0] + b.p0[0]) / 2, (a.p1[1] + b.p0[1]) / 2)
        da, db = _unit2(a), _unit2(b)
        phi = math.acos(max(-1.0, min(1.0, da[0] * db[0] + da[1] * db[1])))
        reach = max(-a.c0, a.c1) * math.tan(phi / 2)
        pa, pb = _onto(a, mid), _onto(b, mid)
        out[k] = a._replace(p1=(pa[0] + da[0] * reach, pa[1] + da[1] * reach))
        out[k + 1] = b._replace(p0=(pb[0] - db[0] * reach, pb[1] - db[1] * reach))
    return out


def _unit2(p: Piece) -> Vec2:
    d = (p.p1[0] - p.p0[0], p.p1[1] - p.p0[1])
    n = math.hypot(*d)
    return (d[0] / n, d[1] / n)


def _onto(p: Piece, q: Vec2) -> Vec2:
    """q moved onto the piece's line (its plan centre line, produced)."""
    d = (p.p1[0] - p.p0[0], p.p1[1] - p.p0[1])
    n = math.hypot(*d)
    k = ((q[0] - p.p0[0]) * d[0] + (q[1] - p.p0[1]) * d[1]) / n
    return (p.p0[0] + d[0] / n * k, p.p0[1] + d[1] / n * k)


def _outside(p: Piece, c: Sequence[float]) -> float:
    """How far a plan point lies outside a piece's footprint (0 inside)."""
    d = (p.p1[0] - p.p0[0], p.p1[1] - p.p0[1])
    n = math.hypot(*d)
    d = (d[0] / n, d[1] / n)
    k = (c[0] - p.p0[0]) * d[0] + (c[1] - p.p0[1]) * d[1]
    a = -(c[0] - p.p0[0]) * d[1] + (c[1] - p.p0[1]) * d[0]
    return max(0.0, -k, k - n, p.c0 - a, a - p.c1)


def _axis_of(axis: Sequence[Vec], s2: float) -> float:
    """The axis measure whose underside point lies at project()'s plan measure s2 (under_along inverted, bisection)."""
    near = along_3d(axis, s2, True)
    lo, hi = near - rdims.EDGE_H, near + rdims.EDGE_H     # the underside stands at most EDGE_H / 2 off in plan
    for _ in range(FIT_STEPS):
        mid = (lo + hi) / 2
        lo, hi = (mid, hi) if under_along(axis, mid) < s2 else (lo, mid)
    return (lo + hi) / 2


def _seg_dist(p: Vec2, a: Vec2, b: Vec2) -> float:
    d = (b[0] - a[0], b[1] - a[1])
    k = max(0.0, min(1.0, ((p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1]) / (d[0] * d[0] + d[1] * d[1])))
    return math.dist(p, (a[0] + d[0] * k, a[1] + d[1] * k))


def _shoe_caps(p: Piece, bottom: float) -> list[geom.Cap]:
    """Four brass caps on the main piece's two long sides, one bolt diameter in from its ends, half way up."""
    d = tr.unit((p.p1[0] - p.p0[0], p.p1[1] - p.p0[1], 0.0))
    left = (-d[1], d[0], 0.0)
    z = (bottom + min(p.z0, p.z1)) / 2
    length = math.dist(p.p0, p.p1)
    out = []
    for i, j in geom.CORNER_SIGNS:
        k = length / 2 + i * max(0.0, length / 2 - geom.BOLT_D)
        across = (p.c1 if j > 0 else p.c0) + j * geom.BOLT_H / 2
        c = (p.p0[0] + d[0] * k + left[0] * across, p.p0[1] + d[1] * k + left[1] * across, z)
        out.append(geom.Cap(c, tr.scale(left, j), geom.BOLT_D, geom.BOLT_H))
    return out
