"""The stadium wall's forks, the bronze tie through the crossings (brief 59 item 5, the user's answers: "Through every
crossing", "All three mouths", "Bronze", "Land on the tower faces"; w1's contract,
docs/detail-notes/56-stadium-walls/contract.md). Pure: the crossings, their nodes' parts and the towers' faces are
passed in; parts are fitted as rows with the Stadium section's own solids test (seoul_stadium_wall_forks_ends.apart).
Plan studs, z above the street.
The suite: python3 studio/context/tests/seoul_stadium_wall_forks_tie_test.py

The tie, per mouth (seoul_stadium_wall_forks builds it from this module's plan):
- Its line: straight chords from crossing centre to crossing centre in the mouth's order (the forks layout's bearing
  order from the beam's first end face), so it follows the mouth's arch through every crossing's centre, and past the
  first and last crossing it runs on along the end chord's own line to the tower face it meets.
- Its section: TIE_W across the lattice by TIE_H deep, half a branch's (seoul_stadium_wall_forks_geom.W, H). A chord's
  depth axis is its two crossings' normals summed and squared to the chord (an end run's, its one crossing's normal
  squared to it): a chord leaves each crossing's plane by a few degrees, so no chord lies in both.
- At a crossing: the tie stops on the node's parts (the branches' pieces and fills, the packed plates). Each half of a
  piece (either side of its centre line) runs in until its first corner touches them; the piece's square end stands at
  the half that stops first, and a half block runs the other half on to its own stop. From each half's stop a bronze
  wedge, a right triangle from the centre line across to the piece's side and on along the centre line toward the
  crossing, closes the notch between the two branches' faces as far as it can without reaching into them (bisection
  over FIT_STEPS). The depth axis can't lie in both faces' planes, so a sliver stays open at one depth corner
  (open_corner; the checks report the widest).
- The node plates grow to take it (tabs): past each side of a node plate that a corner of a piece's end stands beyond,
  a tab of the plate's thickness runs on from that side COPLANAR_SET past the farthest corner, so the plates enclose
  every piece's end.
- The packed plates (split_packs): a side pack whose underside reaches the tie's top (a skew pair's recessed branch,
  item 45) splits in depth COPLANAR_SET over the tie's highest corner under the plate: the upper layer whole, so the
  plate stays packed, and the lower layer as boxes along the through branch either side of the tie's band, COPLANAR_SET
  clear of it.
- At a tower face (face_shoe): the end run's axis meets the tower's outline on a facet (meet: the nearest facet the
  run's plan ray crosses among the outline's polygons, which may be non-convex); a bronze shoe there:
  a plate SHOE_T thick on the facet, square to its level outward normal, with level and upright edges, and a bronze
  seat wedge on it whose sloping face is square to the tie, holding the tie's square end with SEAT_WALL to spare all
  round (the wedge's legs run out along the facet's normal and along the facet in the tie's direction, its thickness
  across both, so both its faces are exact); the plate SHOE_LIP round the seat's footprint; four brass caps (the
  roof's size) one diameter in from the plate's sides, square to it, on its front face. The plate moves along the
  normal (over FIT_STEPS, to FIT_TOL) until it stands SET off the outermost of the outline's polygons (its back
  corners, each at its own height) and the proud trim rows under its footprint (trim_at over the plate's height):
  none nearer.

API
    TIE_W, TIE_H; Line(at, out, up): a piece's axis from a crossing's centre along out, its depth axis up;
    chord_up(d, normals) -> the depth axis; band_edges(line) -> its four long edges as (point, direction).
    Node(centre, a, across, n, half, packs): a crossing's frame (its through branch's direction, across it in the
        lattice, the pair's normal) and the plates' half side; split_packs(node, lines, reach) -> the node's packed
        plates with any side pack under the tie split (above); top_of(node, lines, side, reach) -> the tie's highest
        corner along side (+-n) inside the plates' outline.
    End(face, s, fills): fit_end(line, reach, solids) -> where a piece stops at its crossing (its square end's centre,
        each half's end, its half block and wedges); open_corner(line, end, solids) -> the widest sliver left at its
        corners; end_points(line, end) -> every corner of it; tabs(node, plates, points) -> the node plates' tabs past
        each plate side the points stand beyond.
    OutlinesAt: z -> the plan polygons at z; TrimAt: (z0, z1) -> trim rows (corner lists); no_trim.
    outlines_distance(outlines, p) -> how far plan point p stands outside the polygons (negative inside one).
    Face(hit, facet, out); meet(outlines_at, at, d) -> Face or None; FaceShoe(end, plate, seat, caps, face, push);
        face_shoe(outlines_at, at, d, up, trim_at=no_trim) -> FaceShoe or None (the run meets no facet).
"""
from __future__ import annotations

import math
from typing import Callable, NamedTuple, Optional, Sequence

import seoul_roof_dims as rdims
import seoul_roof_edges as redges
import seoul_roof_geom as rgeom
import seoul_stadium_wall_dims as wd
import seoul_stadium_wall_forks_ends as ends
import seoul_stadium_wall_forks_geom as geom
import seoul_towers_rows as tr

Vec = geom.Vec
Vec2 = geom.Vec2
Spec = object
OutlinesAt = Callable[[float], Sequence[Sequence[Vec2]]]   # a tower's plan polygons at a height
TrimAt = Callable[[float, float], Sequence[Sequence[Vec]]]   # its proud trim rows (corner lists) between two heights

# --- this module's values (studs) -------------------------------------------------------------------------------------
TIE_W, TIE_H = geom.W / 2, geom.H / 2   # the director's call: half the branches' section, 1.2 across by 2.4 deep
SET = geom.COPLANAR_SET                 # a split pack's layers and boxes stand this far off the tie
SEAT_WALL = wd.PIER_SHOE_MARGIN         # the seat's face stands this far past the tie's end all round (a socket's wall)
SHOE_T = geom.NODE_T                    # the shoe's plate: as thick as a node plate
SHOE_LIP = rdims.SHOE_MARGIN            # the plate's lip round the seat's footprint (the roof's shoes', answer 127)
BOLT_D, BOLT_H = rdims.BOLT_CAP_D, rdims.BOLT_CAP_H   # the plate's caps: the roof's own size
FIT_STEPS = ends.FIT_STEPS
FIT_TOL = redges.FIT_TOL                # the face's meeting point settles to this, the rows' rounding
MIN_LEG = tr.MIN_LEG + FIT_TOL         # a wedge's least leg: a degenerate one's and the rows' rounding
UP = geom.UP
EDGE_SIGNS = ((-1.0, -1.0), (-1.0, 1.0), (1.0, -1.0), (1.0, 1.0))   # a section's four corners: across, up


# --- the line ---------------------------------------------------------------------------------------------------------
class Line(NamedTuple):
    at: Vec      # a crossing's centre
    out: Vec     # unit, along the piece away from that crossing
    up: Vec      # the depth axis, square to out


def chord_up(d: Vec, normals: Sequence[Vec]) -> Vec:
    """A piece's depth axis: its crossings' normals summed and squared to its direction d."""
    s = (0.0, 0.0, 0.0)
    for n in normals:
        s = tr.add(s, n)
    return tr.unit(tr.sub(s, tr.scale(d, tr.dot(s, d))), "chord_up")


def across_of(line: Line) -> Vec:
    return tr.unit(tr.cross(line.up, line.out), "across_of")


def band_edges(line: Line) -> list[tuple[Vec, Vec]]:
    """The piece's four long edges, each (its point level with line.at, line.out)."""
    across = across_of(line)
    return [(tr.add(line.at, tr.add(tr.scale(across, i * TIE_W / 2), tr.scale(line.up, j * TIE_H / 2))), line.out)
            for i, j in EDGE_SIGNS]


def bar(line: Line, s0: float, s1: float) -> geom.Bar:
    return geom.Bar(tr.add(line.at, tr.scale(line.out, s0)), tr.add(line.at, tr.scale(line.out, s1)), TIE_W, TIE_H,
                    line.up)


# --- the node ---------------------------------------------------------------------------------------------------------
class Node(NamedTuple):
    centre: Vec
    a: Vec          # the through branch's direction: the plates' long axis
    across: Vec     # across it in the lattice
    n: Vec          # the pair's normal
    half: float     # the plates' half side
    packs: list[geom.Box]


def _clip(p: Vec, d: Vec, lo: float, hi: float, slabs: Sequence[tuple[Vec, float, float]]
          ) -> Optional[tuple[float, float]]:
    """The t interval in [lo, hi] where p + t d lies inside every slab (axis, min, max), or None."""
    for axis, a0, a1 in slabs:
        u, v = tr.dot(p, axis), tr.dot(d, axis)
        if abs(v) < geom.PARALLEL:
            if not a0 <= u <= a1:
                return None
            continue
        t0, t1 = sorted(((a0 - u) / v, (a1 - u) / v))
        lo, hi = max(lo, t0), min(hi, t1)
        if hi < lo:
            return None
    return lo, hi


def _edge_values(node: Node, lines: Sequence[Line], reach: float, slabs: Sequence[tuple[Vec, float, float]],
                 axis: Vec) -> list[float]:
    """Along axis (from the node's centre), the values at the ends of each of the lines' edges' stretches (from the
    node's centre out to reach) inside the slabs (node-relative)."""
    out = []
    for line in lines:
        for p, d in band_edges(line):
            q = tr.sub(p, node.centre)
            span = _clip(q, d, 0.0, reach, slabs)
            if span is not None:
                out += [tr.dot(tr.add(q, tr.scale(d, t)), axis) for t in span]
    return out


def top_of(node: Node, lines: Sequence[Line], side: Vec, reach: float) -> Optional[float]:
    """The tie's highest corner along side (+-node.n) from the node's centre, inside the plates' outline, or None."""
    h = node.half
    got = _edge_values(node, lines, reach, ((node.a, -h, h), (node.across, -h, h)), side)
    return max(got) if got else None


def split_packs(node: Node, lines: Sequence[Line], reach: float) -> list[geom.Box]:
    """The node's packed plates, a side pack whose underside reaches the tie's top split (module docstring)."""
    out: list[geom.Box] = []
    for p in node.packs:
        off = tr.sub(p.c, node.centre)
        o = tr.dot(off, node.across)
        if abs(o) + p.sy / 2 <= geom.W / 2 + SET:     # over the through branch's band: the tie stops on its side
            out.append(p)
            continue
        side = p.y
        bottom, top = tr.dot(off, side) - p.sz / 2, tr.dot(off, side) + p.sz / 2
        tie_top = top_of(node, lines, side, reach)
        x0, x1 = o - p.sy / 2, o + p.sy / 2
        h = node.half
        along = _edge_values(node, lines, reach, ((node.across, x0, x1), (node.a, -h, h)), node.a)
        if tie_top is None or bottom >= tie_top + SET or not along:
            out.append(p)
            continue
        cut = tie_top + SET
        mid_a = tr.dot(off, node.a)
        if top - cut > MIN_LEG:
            out.append(geom.Box(tr.add(node.centre, tr.add(tr.scale(side, (cut + top) / 2),
                                                            tr.add(tr.scale(node.across, o),
                                                                   tr.scale(node.a, mid_a)))),
                                node.a, side, p.sx, p.sy, top - cut))
        lo, hi = min(along) - SET, max(along) + SET
        for a0, a1 in ((mid_a - p.sx / 2, lo), (hi, mid_a + p.sx / 2)):
            if a1 - a0 > MIN_LEG and cut - bottom > MIN_LEG:
                c = tr.add(node.centre, tr.add(tr.scale(side, (bottom + cut) / 2),
                                               tr.add(tr.scale(node.across, o), tr.scale(node.a, (a0 + a1) / 2))))
                out.append(geom.Box(c, node.a, side, a1 - a0, p.sy, cut - bottom))
    return out


# --- a piece's end at a crossing --------------------------------------------------------------------------------------
class End(NamedTuple):
    face: Vec                  # the square end's centre, where the piece's first corner touches its node
    s: tuple[float, float]     # each half's end (across -, +) from the crossing's centre along the piece
    fills: list[Spec]          # the half block on the side that reaches further in, then each side's wedge


def _half(line: Line, k: float, s0: float, s1: float) -> geom.Bar:
    """The piece's half on side k (across sign) from s0 to s1."""
    off = tr.scale(across_of(line), k * TIE_W / 4)
    return geom.Bar(tr.add(line.at, tr.add(off, tr.scale(line.out, s0))),
                    tr.add(line.at, tr.add(off, tr.scale(line.out, s1))), TIE_W / 2, TIE_H, line.up)


def _least(clear: Callable[[float], bool], lo: float, hi: float) -> float:
    """The least s in [lo, hi] at which clear(s) holds, clear(hi) holding (bisection over FIT_STEPS)."""
    for _ in range(FIT_STEPS):
        mid = (lo + hi) / 2
        lo, hi = (lo, mid) if clear(mid) else (mid, hi)
    return hi


def _most(fits: Callable[[float], bool], lo: float, hi: float) -> float:
    """The most s in [lo, hi] at which fits(s) holds, fits(lo) holding (bisection over FIT_STEPS)."""
    if fits(hi):
        return hi
    for _ in range(FIT_STEPS):
        mid = (lo + hi) / 2
        lo, hi = (mid, hi) if fits(mid) else (lo, mid)
    return lo


def fit_end(line: Line, reach: float, solids: Sequence[Spec]) -> End:
    """Where the piece stops at its crossing: per half (across -, +), the least s (from the centre out to reach) at
    which that half from s to reach stays out of the solids; the piece's square end at the larger, a half block on the
    other side on to its own, and each side's wedge from its own end as long as it stays out of them. Raises when even
    the stretch next to reach meets them."""
    ss = []
    for k in (-1.0, 1.0):
        def clear(s: float, k: float = k) -> bool:
            return ends.apart([[_half(line, k, s, reach)], solids])

        if not clear(reach - MIN_LEG):
            raise ValueError("seoul_stadium_wall_forks_tie: the tie at %r meets its node's parts %.2f out" % (
                line.at, reach))
        ss.append(_least(clear, 0.0, reach - MIN_LEG))
    main = max(ss)
    across = across_of(line)
    fills: list[Spec] = [_half(line, k, sk, main) for k, sk in zip((-1.0, 1.0), ss) if main - sk > MIN_LEG]
    for k, sk in zip((-1.0, 1.0), ss):
        e = tr.add(line.at, tr.scale(line.out, sk))
        side = tr.add(e, tr.scale(across, k * TIE_W / 2))

        def wedge(length: float, e: Vec = e, side: Vec = side) -> geom.Tri:
            return geom.Tri(e, side, tr.sub(e, tr.scale(line.out, length)), TIE_H)

        def fits(length: float, wedge: Callable[[float], geom.Tri] = wedge) -> bool:
            return ends.apart([[wedge(length)], solids])

        if sk > MIN_LEG and fits(MIN_LEG):
            fills.append(wedge(_most(fits, MIN_LEG, sk)))
    return End(tr.add(line.at, tr.scale(line.out, main)), (ss[0], ss[1]), fills)


def open_corner(line: Line, end: End, solids: Sequence[Spec]) -> float:
    """The widest sliver left at a fitted end: per long edge of the piece, how far a hair-thin probe along it runs on
    from its half's end toward the crossing before it meets the solids (bisection), the most (0: every corner
    touches)."""
    worst = 0.0
    for (i, _), (p, d) in zip(EDGE_SIGNS, band_edges(line)):
        sk = end.s[0] if i < 0 else end.s[1]
        corner = tr.add(p, tr.scale(d, sk))

        def clear(g: float, c: Vec = corner) -> bool:
            return ends.apart([[geom.Bar(tr.sub(c, tr.scale(line.out, g)), c, MIN_LEG, MIN_LEG, line.up)], solids])

        if sk > MIN_LEG and clear(MIN_LEG):
            worst = max(worst, _most(clear, MIN_LEG, sk))
    return worst


def end_points(line: Line, end: End) -> list[Vec]:
    """Every corner of a fitted end: the square end's four, the half block's and the wedges'."""
    main = tr.dot(tr.sub(end.face, line.at), line.out)
    out = [tr.add(p, tr.scale(d, main)) for p, d in band_edges(line)]
    for spec in end.fills:
        if isinstance(spec, geom.Tri):
            n = tr.scale(line.up, spec.thick / 2)
            out += [tr.add(q, tr.scale(n, k)) for q in (spec.corner, spec.a, spec.b) for k in (-1.0, 1.0)]
        elif isinstance(spec, geom.Bar):
            side = tr.unit(tr.cross(spec.up, tr.sub(spec.p1, spec.p0)), "end_points")
            out += [tr.add(q, tr.add(tr.scale(side, i * spec.w / 2), tr.scale(spec.up, j * spec.d / 2)))
                    for q in (spec.p0, spec.p1) for i, j in EDGE_SIGNS]
    return out


def tabs(node: Node, plates: Sequence[geom.Box], points: Sequence[Vec]) -> list[geom.Box]:
    """The node plates grown to take the tie: per plate, past each of its sides that a point of the tie's ends stands
    beyond (in the plate's plane), a tab of its own thickness running on from that side COPLANAR_SET past the
    farthest such point, over their span along that side and COPLANAR_SET more each way."""
    h = node.half
    out = []
    for plate in plates:
        for axis, other in ((node.across, node.a), (node.a, node.across)):
            for sign in (-1.0, 1.0):
                past = []
                for p in points:
                    q = tr.sub(p, node.centre)
                    u, v = sign * tr.dot(q, axis), tr.dot(q, other)
                    if u > h and (axis is node.across or abs(tr.dot(q, node.across)) <= h):
                        past.append((u, v))
                if not past:
                    continue
                far = max(u for u, _ in past) + SET
                lo, hi = min(v for _, v in past) - SET, max(v for _, v in past) + SET
                c = tr.add(plate.c, tr.add(tr.scale(axis, sign * (h + far) / 2), tr.scale(other, (lo + hi) / 2)))
                out.append(geom.Box(c, other, plate.y, hi - lo, far - h, plate.sz))
    return out


# --- the tower face ---------------------------------------------------------------------------------------------------
class Face(NamedTuple):
    hit: Vec        # where the axis meets the outline
    facet: tuple[Vec2, Vec2]
    out: Vec        # the facet's level outward normal (toward the tie)


def no_trim(z0: float, z1: float) -> Sequence[Sequence[Vec]]:
    """A face with no proud trim."""
    return ()


def outlines_distance(outlines: Sequence[Sequence[Vec2]], p: Vec2) -> float:
    """How far p stands outside the polygons (negative inside one: the deepest), inf with none."""
    return min((rgeom.polygon_distance(poly, p) for poly in outlines), default=math.inf)


def _plan_hit(outlines: Sequence[Sequence[Vec2]], o: Vec2, d: Vec2) -> Optional[tuple[float, Vec2, Vec2]]:
    """The nearest crossing ahead of the plan ray o + t d (d unit) with any polygon's edges: (t, edge)."""
    best: Optional[tuple[float, Vec2, Vec2]] = None
    for poly in outlines:
        for a, b in zip(poly, list(poly[1:]) + [poly[0]]):
            hit = rgeom.ray_hit(o, d, a, b)
            if hit is not None and hit[0] > 0 and (best is None or hit[0] < best[0]):
                best = (hit[0], a, b)
    return best


def meet(outlines_at: OutlinesAt, at: Vec, d: Vec) -> Optional[Face]:
    """Where the axis from at along d meets the tower's outline (at the height it meets it: settled over FIT_STEPS to
    FIT_TOL), or None when its plan ray misses it."""
    plan = math.hypot(d[0], d[1])
    o, d2 = (at[0], at[1]), (d[0] / plan, d[1] / plan)
    s, found = 0.0, None
    for _ in range(FIT_STEPS):
        found = _plan_hit(outlines_at(at[2] + d[2] * s), o, d2)
        if found is None:
            return None
        s_next = found[0] / plan
        if abs(s_next - s) <= FIT_TOL:
            s = s_next
            break
        s = s_next
    assert found is not None
    _, a, b = found
    f = tr.unit((b[1] - a[1], a[0] - b[0], 0.0))
    if f[0] * (at[0] - a[0]) + f[1] * (at[1] - a[1]) < 0:
        f = tr.scale(f, -1.0)
    return Face(tr.add(at, tr.scale(d, s)), (a, b), f)


class FaceShoe(NamedTuple):
    end: Vec                 # the tie's square end's centre, on the seat's sloping face
    s: float                 # its distance along the run from the crossing's centre
    plate: geom.Box
    seat: geom.Tri
    caps: list[geom.Cap]
    face: Face
    push: float              # how far the plate's back stands off the facet's plane at the hit


def _seat_frame(d: Vec, f: Vec) -> tuple[float, float, Vec, Vec]:
    """The seat's frame: d's parts along the facet's normal (negative: into it) and along the facet, the facet
    direction q the tie runs along and p square to both."""
    dm = tr.dot(d, f)
    q = tr.unit(tr.sub(d, tr.scale(f, dm)), "seat q")
    return dm, tr.dot(d, q), q, tr.unit(tr.cross(f, q), "seat p")


def _gap(outlines_at: OutlinesAt, p: Vec) -> float:
    """How far p stands outside the outline's polygons at its height (negative inside one)."""
    return outlines_distance(outlines_at(p[2]), (p[0], p[1]))


def _proud(trim: Sequence[Sequence[Vec]], face: Face, back: Vec, level: Vec, hx: float, hz: float) -> float:
    """How far the most proud trim row under the plate's back face (the rect hx by hz round back, along level and
    up) stands in front of it along the facet's normal (negative: behind it; -inf with none under it). A row counts
    when it reaches the facet's plane through the hit (trim on the facade there, not a row of another facet)."""
    worst = -math.inf
    f = face.out
    for pts in trim:
        if min(tr.dot(tr.sub(p, face.hit), f) for p in pts) > 0:
            continue
        rel = [tr.sub(p, back) for p in pts]
        xs, zs = [tr.dot(r, level) for r in rel], [tr.dot(r, UP) for r in rel]
        if max(xs) < -hx or min(xs) > hx or max(zs) < -hz or min(zs) > hz:
            continue
        worst = max(worst, max(tr.dot(r, f) for r in rel))
    return worst


def face_shoe(outlines_at: OutlinesAt, at: Vec, d: Vec, up: Vec, trim_at: TrimAt = no_trim) -> Optional[FaceShoe]:
    """The shoe where the end run from crossing centre at along d (unit, toward the tower) meets the tower's face
    (module docstring), or None when it meets no facet; trim_at the tower's proud trim rows (corner lists) between two
    heights, which the plate keeps SET off as it does the outline."""
    face = meet(outlines_at, at, d)
    if face is None:
        return None
    f = face.out
    dm, dq, q, p = _seat_frame(d, f)
    across = tr.unit(tr.cross(up, d), "face_shoe across")
    h_dir = tr.unit(tr.cross(d, p), "face_shoe h")
    e_p = TIE_W / 2 * abs(tr.dot(across, p)) + TIE_H / 2 * abs(tr.dot(up, p)) + SEAT_WALL
    e_h = TIE_W / 2 * abs(tr.dot(across, h_dir)) + TIE_H / 2 * abs(tr.dot(up, h_dir)) + SEAT_WALL
    qq = 2 * e_h * abs(dm)                # the seat's footprint along q: its sloping face 2 e_h long
    lm = 2 * e_h * dq                     # and how far it stands out along f at its tall side
    level = tr.unit(tr.cross(UP, f), "face_shoe level")
    hx = e_p * abs(tr.dot(p, level)) + qq / 2 * abs(tr.dot(q, level)) + SHOE_LIP
    hz = e_p * abs(tr.dot(p, UP)) + qq / 2 * abs(tr.dot(q, UP)) + SHOE_LIP
    if SHOE_LIP < 3 * BOLT_D / 2:
        raise ValueError("seoul_stadium_wall_forks_tie: the plate's lip can't hold its caps clear of the seat")
    back0 = tr.dot(tr.sub(at, face.hit), f)
    push = 0.0
    for _ in range(FIT_STEPS):
        s = (back0 - push - SHOE_T - lm / 2) / -dm
        end = tr.add(at, tr.scale(d, s))
        o = tr.sub(end, tr.scale(f, lm / 2))          # the seat's axis on the plate's front face
        back = tr.sub(o, tr.scale(f, SHOE_T))
        corners = [tr.add(back, tr.add(tr.scale(level, i * hx), tr.scale(UP, j * hz))) for i, j in EDGE_SIGNS]
        trim = trim_at(back[2] - hz, back[2] + hz)
        inside = max([-_gap(outlines_at, c) for c in corners] + [_proud(trim, face, back, level, hx, hz)])
        if abs(inside + SET) <= FIT_TOL:
            break
        push += inside + SET
    centre = tr.sub(o, tr.scale(f, SHOE_T / 2))
    plate = geom.Box(centre, level, f, 2 * hx, 2 * hz, SHOE_T)
    corner = tr.add(o, tr.scale(q, qq / 2))
    seat = geom.Tri(corner, tr.add(corner, tr.scale(f, lm)), tr.sub(corner, tr.scale(q, qq)), 2 * e_p)
    caps = [geom.Cap(tr.add(o, tr.add(tr.scale(f, BOLT_H / 2), tr.add(tr.scale(level, i * (hx - BOLT_D)),
                                                                      tr.scale(UP, j * (hz - BOLT_D))))),
                     f, BOLT_D, BOLT_H) for i, j in EDGE_SIGNS]
    return FaceShoe(end, s, plate, seat, caps, face, push)


def back_corners(plate: geom.Box) -> list[Vec]:
    """A shoe plate's four back corners (on the facet's side)."""
    back = tr.sub(plate.c, tr.scale(plate.y, plate.sz / 2))
    up = tr.unit(tr.cross(plate.x, plate.y), "back_corners")
    return [tr.add(back, tr.add(tr.scale(plate.x, i * plate.sx / 2), tr.scale(up, j * plate.sy / 2)))
            for i, j in EDGE_SIGNS]
