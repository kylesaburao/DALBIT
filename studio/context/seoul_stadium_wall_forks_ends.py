"""The stadium wall's forks, the top shoes (brief 56 items 14, 41 and 68; w1's contract): the bronze shoe under the
mouth edge beam taking the branches that arrive over a pier, the plate the top knuckle hangs from
(seoul_stadium_wall_forks_knuckle.top). Also the solids test and fit values the knuckles share. Pure: the layout
(seoul_stadium_wall_forks_geom) is passed in; parts are tested as rows (seoul_rows.RowWriter) with the Stadium
section's own solids check (seoul_stadium_checks.solids). Plan studs, z above the street.
The suite: python3 studio/context/tests/seoul_stadium_wall_forks_ends_test.py

- The top shoe: bronze under the edge beam, wd.SHOE_HALF_ALONG each way of the landing along the beam's axis (the
  roof's measure for its housing slides: along the axis, read square to it, seoul_roof_edge_slides'), clipped at the
  end faces, and inside the beam's underside across (EDGE_W, SHOE_SET in from each face: nothing of it stands past
  the beam, item 68); Shoe.along gives its reach in the roof's measure. Its top follows the beam's underside: one
  piece per underside span it passes (the end plate's level underside on a springing segment, each oak length's
  pitched underside); at a station two pieces stand SHOE_REVEAL apart past their plan bend, as the beam's own
  lengths do. Its bottom is level, SHOE_T under the lowest top; four brass caps (the piers' shoes' size) on it, square
  to it, two at each end of the shoe, one diameter in from its sides (on the cheeks) and from the outer end of the
  outermost piece long enough to hold one (CAP_ROOM): clear of the knuckle hung at the landing.
- The slot (item 41): the beam's light line runs on unbroken through the shoe. A piece the line passes over is two
  bronze cheeks, one each side of an open slot from its top to its bottom, so the line's Soffit lights shine down
  through it; each cheek is a box and a wedge with a level bottom. The slot is as wide as the line's rows (its strips
  and corner fills, the roof's built rows passed in) reach across within the piece's length, and SLOT_REVEAL more each
  side (and along past each end); a piece with no line over it is whole.
- The knuckle's anchor: on the shoe's bottom, across at the middle of the cheek on the side the branches arrive from
  (cheek), along at the landing; the knuckle slides it along the cheek's run (Shoe.run) to stand under its arms.
  cheek_past measures how far the knuckle's foot stands off those cheeks.

API
    apart(groups, tol=0) -> whether no part of one group reaches into another's by more than tol.
    features(beam) -> list[Feature]: a beam's underside stretches from its first end face; envelope(features, lo, hi):
        the lowest one over each stretch; project(axis, p) -> (along, across) against the beam's axis.
    shoe(beam, landing, on_axis, dirs, line) -> Shoe: the shoe's pieces (each with its slot), its bottom, its reach
        along the beam, its caps, how far it stands past the beam's faces (0), the knuckle's anchor, side and run; line
        the beam's light-line rows as corner lists. slot(piece, line) -> its slot's (right, left) across, or None;
        piece_specs(piece, bottom) -> its parts; caps(pieces, bottom) -> the four caps; cheek(piece, side) and
        cheek_past(shoe, points).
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
SHOE_T = geom.W / 2                   # the shoe's depth under its lowest top: half a branch's width
SHOE_SET = geom.COPLANAR_SET          # the shoe stands this far in from the edge beam's faces: inside its underside
SHOE_BOLT_D, SHOE_BOLT_H = rdims.BOLT_CAP_D, rdims.BOLT_CAP_H   # its caps: the piers' shoes' (the roof's own size)
CAP_ROOM = 2 * SHOE_BOLT_D            # a piece holds an end cap: its centre one diameter in, half a diameter to spare
SHOE_REVEAL = redges.JOINT_REVEAL     # two shoe pieces at a station stand this far apart, as the beam's lengths
SLOT_REVEAL = redges.LINE_REVEAL      # a shoe's slot stands this far off the light line's rows, each side and along
STUB = 4 * geom.H                     # a branch is tested this far from its end: the two branches only diverge past it
FIT_STEPS = 20                        # the fit's bisection steps: FIT_MAX / 2 ** FIT_STEPS is under 1e-4 studs
FIT_MAX = 6 * geom.H                  # no end draws back further (a fit that would raises)
MIN_LEG = tr.MIN_LEG
PROBE_FINISH = rows.FINISH_PALETTE + rdims.BRONZE   # the fits' scratch rows' finish (any valid one)
UP = geom.UP
DOWN: Vec = (0.0, 0.0, -1.0)


def apart(groups: Sequence[Sequence[Spec]], tol: float = 0.0) -> bool:
    """Whether no part of one group reaches into a part of another by more than tol (the section's solids test; with
    no tolerance touching is apart)."""
    w = rows.RowWriter()
    model = w.model("Probe")
    owner = []
    for g, specs in enumerate(groups):
        for spec in specs:
            geom.write(w, spec, finish=PROBE_FINISH, meta=0, flags="", model=model)
            owner.append(g)
    found = sc.solids(w.decoded()[rows.KEY_PARTS], rows.corners, tol=tol)["offenders"]
    return all(owner[i - 1] == owner[j - 1] for i, j, _ in found)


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
    oak length's bottom face (its axis less half the beam's depth along its up), and the far end's two (a meeting
    end has no plate: its end face stands over the springer's foot, seoul_stadium_wall_forks_geom.end_face)."""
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
    return [Feature(p, q, project(beam.axis, p)[0], project(beam.axis, q)[0]) for p, q in segs
            if math.dist(_plan(p), _plan(q)) > MIN_LEG]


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
    caps: list[geom.Cap]
    overhang: float          # how far a piece stands past the edge beam's faces across (0 when inside)
    anchor: Vec              # the knuckle's anchor: on its bottom, mid-cheek on the branches' side, at the landing
    side: float              # the branches' side across (+1 left of the beam's axis, -1 right)
    run: Vec2                # the plan direction of the piece under the landing: its cheek's run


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


def shoe(beam: geom.Beam, landing: Vec, on_axis: Vec, dirs: Sequence[Vec], line: Sequence[Sequence[Vec]]) -> Shoe:
    """The shoe at a landing (the module docstring): SHOE_HALF_ALONG each way along the beam, inside its underside
    across, each piece slotted round the light line's rows; dirs the arriving branches' directions (foot to top)."""
    fs = features(beam)
    total = project(beam.axis, beam.axis[-1])[0]
    centre, _ = project(beam.axis, landing)
    half_w = rdims.EDGE_W / 2 - SHOE_SET
    c3 = along_3d(beam.axis, project(beam.axis, on_axis)[0], True)
    lo = under_along(beam.axis, c3 - wd.SHOE_HALF_ALONG) - centre
    hi = under_along(beam.axis, c3 + wd.SHOE_HALF_ALONG) - centre
    ps = pieces(fs, max(0.0, centre + lo), min(total, centre + hi), -half_w, half_w)
    bottom = min(min(p.z0, p.z1) for p in ps) - SHOE_T
    ps = [p._replace(slot=slot(p, line)) for p in ps]
    main = min(ps, key=lambda p: _seg_dist(_plan(landing), p.p0, p.p1))
    d, left, _ = _frame(main)
    side = 1.0 if sum(-(u[0] * left[0] + u[1] * left[1]) for u in dirs) >= 0 else -1.0
    c0, c1 = cheek(main, side)
    k = (landing[0] - main.p0[0]) * d[0] + (landing[1] - main.p0[1]) * d[1]
    mid = (c0 + c1) / 2
    anchor = (main.p0[0] + d[0] * k + left[0] * mid, main.p0[1] + d[1] * k + left[1] * mid, bottom)
    over = max([0.0] + [max(p.c1, -p.c0) - rdims.EDGE_W / 2 for p in ps])
    reach = (_axis_of(beam.axis, centre + lo) - c3, _axis_of(beam.axis, centre + hi) - c3)
    return Shoe(ps, bottom, reach, caps(ps, bottom), over, anchor, side, d)


def cheek(p: Piece, side: float) -> tuple[float, float]:
    """A piece's cheek across on one side of its slot (the side's half of a whole piece)."""
    if side > 0:
        return (p.slot[1] if p.slot is not None else 0.0), p.c1
    return p.c0, (p.slot[0] if p.slot is not None else 0.0)


def cheek_past(sh: Shoe, points: Sequence[Sequence[float]]) -> float:
    """How far plan points stand outside the shoe's cheeks on its branches' side (its pieces reaching across their
    reveals, as _bridged), 0 when every point is under one."""
    worst = 0.0
    for c in points:
        worst = max(worst, min(_outside(p._replace(c0=cheek(p, sh.side)[0], c1=cheek(p, sh.side)[1]), c)
                               for p in _bridged(sh.pieces)))
    return worst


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


def caps(ps: Sequence[Piece], bottom: float) -> list[geom.Cap]:
    """Four brass caps on the shoe's bottom, square to it (axis down), two at each end: on the outermost piece at
    least CAP_ROOM long, one diameter in from its outer end and from its sides, each on a cheek."""
    out = []
    for order, first in ((list(ps), True), (list(ps)[::-1], False)):
        p = next((q for q in order if _frame(q)[2] >= CAP_ROOM), None)
        if p is None:
            raise ValueError("seoul_stadium_wall_forks_ends: no shoe piece is %.2f long for its end caps" % CAP_ROOM)
        d, left, n = _frame(p)
        k = SHOE_BOLT_D if first else n - SHOE_BOLT_D
        for across in (p.c0 + SHOE_BOLT_D, p.c1 - SHOE_BOLT_D):
            if p.slot is not None and p.slot[0] < across + SHOE_BOLT_D / 2 and across - SHOE_BOLT_D / 2 < p.slot[1]:
                raise ValueError("seoul_stadium_wall_forks_ends: a cap %.3f across reaches the slot %r" % (across,
                                                                                                         p.slot))
            c = (p.p0[0] + d[0] * k + left[0] * across, p.p0[1] + d[1] * k + left[1] * across,
                 bottom - SHOE_BOLT_H / 2)
            out.append(geom.Cap(c, DOWN, SHOE_BOLT_D, SHOE_BOLT_H))
    return out
