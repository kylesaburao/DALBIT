"""The stadium roof's pure geometry (brief 42, answers 119 to 131, 139; brief 59 item 4): the shell's surface, its plan
outline, the three mouths, the arrival mouth's return, the tower edges, the three spines, the two rib families, their
nodes and the shingle courses. Pure Python, stdlib only: no ctx, no repo modules. seoul_roof.py gathers the inputs (the
towers' faces, the trusses' lines, the drum) and builds a Shell; the roof's modules read everything else from it.
The suite: python3 studio/context/tests/seoul_roof_geom_test.py

Frame: plan studs, x east, y north, z above the street; angles in radians, counter-clockwise from plan +x about the
shell's root (the DJ platform's centre); every polygon and chain runs counter-clockwise about the root.

The parametrisation. S is the deck line (seoul_roof_dims' layers): the top of every structural member.
    The plan outline is star-shaped about the root, given in polar form r = R(theta):
      - at each tower, between its face's two end rays, the tower edge (a chain the caller passes, slot_edge's: the
        points slot_w off the tower's outlines through the roof's band), so R is that chain's radius on the ray;
      - between two towers, a mouth: with s in [0, 1] the share of the bearing from the first tower edge's end ray to
        the next one's start ray, R = lerp(rA, rB, s) + (mouth_r - lerp(rA, rB, 1/2)) sin(pi s), where rA, rB are the
        tower edges' end radii, so the mouth's plan reaches mouth_r at its middle;
      - the arrival mouth (the one whose middle bearing is params.arrival_axis) is symmetric about that axis: rB = rA,
        so R = rA + (mouth_r - rA) sin(pi s) and its counter-clockwise end E stands at rA on the next tower edge's start
        ray. From E the return, a level straight chord, runs to J, the first point of the next tower's edge chain at
        or past params.return_landing; between that ray and J's bearing R is the chord's radius (RETURN_KIND), and the
        tower edge starts at J (tower_edge; the seat's own edge keeps its whole chain). R stays single-valued and
        continuous at E and J.
    The edge height Z(theta): a tower's deck_z all along its edge and along a return to it; across a mouth
      Z = lerp(zA, zB, s) + (mouth_crown_z - lerp(zA, zB, 1/2)) A(s),
      A(s) = ((sin(pi s) + e) ** q - e ** q) / ((1 + e) ** q - e ** q), q = arch_power and e = arch_ease,
    so each mouth arches from the springs (A 0) to mouth_crown_z at its middle (A 1), springing steeply but with a
    finite slope (arch_ease keeps sin's power from turning vertical at the springs).
    The surface: S(r, theta) = centre_z + K(theta, r) r ** p, with p = crown_power and the edge coefficient
      K(theta) = (Z(theta) - centre_z) / R(theta) ** p,
    smoothed in bearing inside the outline: K(theta, r) is K's triangular-weighted mean over theta +- w(r) (the
    weight falling linearly from the middle to 0 at the window's ends), w the larger of smooth_max (1 - r / R_in) **
    SMOOTH_POWER for r < R_in (the outline's least radius) and the outline window, outline_slope min(outline_band,
    R - r) / r for r < R (so near the outline w opens with the distance in from it, whatever R_in is), and 0 past the
    outline; eased into K(theta) (a smoothstep) over the first BLEND_STEPS grid steps of w. The triangular weight leaves
    the mean's second derivative in bearing on K's values alone (never its slope, which jumps at the tower edges'
    corners and steps and runs steep at the springs). The outline window spreads what a step in a tower edge's radius
    or a mouth's spring would otherwise project inward along its ray as a cliff or crease. So S = centre_z at the root
    with a level crown, S = Z exactly on the outline (where w is 0), and S is defined everywhere (beyond the outline it
    runs on), so a normal by central differences is good at the edge too.
The spines: per tower, the plan line from the tower edge on its spine bearing (the truss's line) to the root, lifted
    onto S: the spines rise with the shell to the crown (answer 139). A spine's centre is S less half its depth.
The lattice (answer 121): between two neighbouring spines lies a lobe (the root, a spine, a tower edge, a mouth, its
    return where it has one, the next tower edge, the next spine). Each tower has a focus on its spine's line,
    focus_back behind its spine spring; the lobe's two rib families are the pencils of straight plan lines from its two
    towers' foci, rib k of a family at k d_alpha off the spine's line toward the lobe, kept while the line enters the
    lobe through its own tower's edge (or, past it, the lobe's return or mouth).
    Each line is clipped to the lobe and lifted onto S, so the ribs fan out from each tower and cross the other
    family's in a diamond lattice. A node is a crossing of the two families inside the lobe. Shingle courses are the
    same pencils at d_alpha / div, so the seams follow the ribs; a cell (i, j) between courses is a raised tile when
    (i a + j b) % m is 0.

API
    Params(...) and Seat(...): the inputs (below); Shell(root, seats, params): the shell, its methods:
      height(x, y), point(x, y), normal(x, y), frame(x, y, along) -> (normal, tangent, binormal)
      edge_radius(theta), edge_height(theta), inside(x, y)
      outline() -> the plan outline, CCW (a return's E then J); tower_edge(i) -> its chain from its clockwise end (J
      for a tower a return lands on); spine_foot(i); sector(theta) -> (kind, index, share)
      mouth(k, n) -> n + 1 points (x, y, z) of mouth k (from seat k's tower to the next, or to E), on S; mouth_crown(k)
      return_edge(k) -> [E, J] (plan) for the mouth with a return, else None
      mouth_springs() -> each tower edge's two ends, then each return's E; spring_distance(p)
      spine(i, n) -> n + 1 points on S from tower i's spine start (its edge, or its seat's spine_start) to the root
      spring_points(i) -> {"spine", "right", "left"}: on the face, plan (x, y)
      mouth_dir(i, side) -> the unit plan direction the mouth leaves tower i's edge by on that side (on the right side
        of a tower a return lands on, the direction it leaves E by)
    slot_edge(root, outlines, a_right, a_left, slot, step, sag, keep_off=()) -> the tower edge chain (keep_off
      [(polygon, gap)]: each polygon the chain also stays gap outside); chord_clear(outlines, a, b)
    near_chain, nearest_chain, along_chain, ray_point, nearest_hit, polygon_distance, boundary_distance (its size),
    polygon_area, convex_ccw, rect_corners, prism_distance, plan_distance, plan_box and boxes_within (plan_distance's
    box test); Fan(root, chain): a chain's chords by bearing (the tower edges' radius)
    pencils(shell, d_alpha) -> [Line]; ribs(shell) and courses(shell, div); crossings(lines) -> [Node]
    lift(shell, a, b, n), raised(i, j, a, b, m), convex_pieces(root, outline), box_around(points, yaw)
"""
from __future__ import annotations

import bisect
import math
from typing import NamedTuple, Optional, Sequence

Point2 = tuple[float, float]
Point3 = tuple[float, float, float]

TURN = 2.0 * math.pi
EPS = 1e-9
BLEND_STEPS = 2           # K(theta, r) eases from K(theta) into the mean over this many grid steps of w
SMOOTH_POWER = 2.0        # the smoothing window closes as (1 - r / R_in) to this power at the outline's least radius
NEAR_TOL = 1e-6          # studs: a vertex this close to the ray's nearest crossing faces the root
SLOT_ITERATIONS = 40      # bisection steps of a tower edge point (a span of 300 studs to under a micro-stud)
SLOT_REFINE = 24          # passes adding a ray inside each chord that dips under the slot (each quarters its sag)
TANGENT_STEP = 1e-5       # radians: a mouth's end tangent is its chord over this much bearing
FAN_MARGIN = 1e-6         # radians: a tower edge's chord is tried for a ray this far past its ends' bearings (Fan)
FAN_MIN_R = 1.0           # studs: a chain with a point nearer the root than this is scanned whole (Fan)
BOX_MARGIN = 1e-6         # studs: boxes_within's allowance past its tolerance
FAN_MAX_REACH = 100.0     # a chord longer than this many times its nearer end's radius sends its chain to a whole scan
ROOT_KIND, SPINE_KIND, TOWER_KIND, MOUTH_KIND, RETURN_KIND = "root", "spine", "tower", "mouth", "return"
ARRIVAL_TOL = 1e-6        # radians: the arrival mouth's middle bearing lies this close to params.arrival_axis
RIGHT, LEFT = "right", "left"   # a tower edge's clockwise and counter-clockwise ends, seen from the root
SPINE = "spine"


class Params(NamedTuple):
    centre_z: float        # S at the root
    mouth_crown_z: float   # S at each mouth's middle
    mouth_r: float         # the mouths' plan radius at their middles
    crown_power: float
    arch_power: float
    arch_ease: float       # A(s)'s offset under sin's power: the arch's slope at its springs stays finite
    smooth_max: float      # radians
    smooth_grid: int
    normal_step: float
    focus_back: float
    rib_pitch: float
    fan_ref: float
    fan_max: int
    outline_band: float = 0.0    # the outline window's reach in from the outline, studs of arc at most (module docstring)
    outline_slope: float = 0.0   # that window's half-width in arc per stud in from the outline
    arrival_axis: Optional[float] = None     # the entry axis (plan radians): its mouth is mirrored and has a return
    return_landing: Optional[float] = None   # the bearing (plan radians) the return lands on the next tower's edge at


class Seat(NamedTuple):
    """A tower's input: its key, its drum-side face (a plan chain CCW about the root, end to end over the face's span),
    its tower edge (the roof's edge along that face, slot_edge's chain over the same rays), its spine's plan bearing
    (radians) and S along its edge."""
    key: str
    face: Sequence[Point2]
    edge: Sequence[Point2]
    spine_angle: float
    deck_z: float
    spine_start: Optional[Point2] = None   # where the spine starts when it doesn't start at the tower edge (a beam)


class Line(NamedTuple):
    """A rib or course line: its lobe, the tower its pencil fans from, its index (1 next to the spine), its plan ends
    and the boundary kinds and keys it enters and leaves the lobe by."""
    lobe: int
    tower: int
    index: int
    a: Point2
    b: Point2
    start: tuple[str, int]
    end: tuple[str, int]


class Node(NamedTuple):
    lobe: int
    first: int    # index into the lines of the lobe's first tower's family
    second: int   # and of the next tower's
    xy: Point2


# --------------------------------------------------------------------------------------------- plane helpers
def wrap(a: float) -> float:
    """An angle in [0, 2 pi)."""
    return a % TURN


def ccw_from(a0: float, a: float) -> float:
    """How far a lies counter-clockwise of a0, in [0, 2 pi)."""
    return (a - a0) % TURN


def _sub(a: Point2, b: Point2) -> Point2:
    return (a[0] - b[0], a[1] - b[1])


def _cross(a: Point2, b: Point2) -> float:
    return a[0] * b[1] - a[1] * b[0]


def _unit(v: Sequence[float]) -> tuple[float, ...]:
    n = math.sqrt(sum(c * c for c in v))
    return tuple(c / n for c in v)


def _normal_of(gx: float, gy: float) -> Point3:
    """S's unit normal from its gradient."""
    n = _unit((-gx, -gy, 1.0))
    return (n[0], n[1], n[2])


def ray_hit(o: Point2, d: Point2, a: Point2, b: Point2) -> Optional[tuple[float, float]]:
    """(t, u): the ray o + t d meets the segment a + u (b - a), u in [0, 1]; None when parallel or off the segment."""
    e = _sub(b, a)
    den = _cross(d, e)
    if abs(den) < EPS:
        return None
    w = _sub(a, o)
    t, u = _cross(w, e) / den, _cross(w, d) / den
    if -EPS <= u <= 1.0 + EPS:
        return t, u
    return None


def segments_cross(a: Point2, b: Point2, c: Point2, d: Point2) -> Optional[Point2]:
    """The point where segment ab crosses segment cd inside both (not at an end), else None."""
    hit = ray_hit(a, _sub(b, a), c, d)
    if hit is None or not EPS < hit[0] < 1.0 - EPS or not EPS < hit[1] < 1.0 - EPS:
        return None
    return (a[0] + hit[0] * (b[0] - a[0]), a[1] + hit[0] * (b[1] - a[1]))


def unit2(v: Point2) -> Point2:
    n = math.hypot(v[0], v[1])
    return (v[0] / n, v[1] / n)


def polygon_area(poly: Sequence[Point2]) -> float:
    """The signed area, positive for a CCW polygon."""
    n = len(poly)
    return sum(poly[k][0] * poly[(k + 1) % n][1] - poly[(k + 1) % n][0] * poly[k][1] for k in range(n)) / 2


def nearest_hit(root: Point2, poly: Sequence[Point2], a: float) -> float:
    """How far the ray from root at bearing a runs to the polygon's boundary (its nearest crossing)."""
    d = (math.cos(a), math.sin(a))
    n = len(poly)
    hits = [h[0] for k in range(n) for h in [ray_hit(root, d, poly[k], poly[(k + 1) % n])]
            if h is not None and h[0] > 0]
    if len(hits) == 0:
        raise ValueError("seoul_roof_geom: the ray at %g misses the polygon" % a)
    return min(hits)


def near_chain(root: Point2, poly: Sequence[Point2], a_right: float, a_left: float) -> list[Point2]:
    """The polygon's side facing root between the rays at bearings a_right and a_left (a_left counter-clockwise of
    a_right): the two rays' nearest crossings and every vertex between them on that side, CCW about root."""
    span = ccw_from(a_right, a_left)
    ends = [(0.0, a_right), (span, a_right + span)]
    mids = []
    for v in poly:
        a = math.atan2(v[1] - root[1], v[0] - root[0])
        off = ccw_from(a_right, a)
        if EPS < off < span - EPS and math.isclose(nearest_hit(root, poly, a), math.dist(root, v), abs_tol=NEAR_TOL):
            mids.append((off, (float(v[0]), float(v[1]))))
    out = []
    for off, p in sorted(mids + [(o, None) for o, _ in ends], key=lambda t: t[0]):
        if p is None:
            a = a_right + off
            r = nearest_hit(root, poly, a)
            p = (root[0] + r * math.cos(a), root[1] + r * math.sin(a))
        out.append(p)
    return out


def ray_point(root: Point2, chain: Sequence[Point2], a: float) -> Point2:
    """Where the ray from root at bearing a first meets the chain (an open polyline)."""
    d = (math.cos(a), math.sin(a))
    hits = [h[0] for p, q in zip(chain, chain[1:]) for h in [ray_hit(root, d, p, q)] if h is not None and h[0] > 0]
    if len(hits) == 0:
        raise ValueError("seoul_roof_geom: the ray at %g misses the chain" % a)
    t = min(hits)
    return (root[0] + t * d[0], root[1] + t * d[1])


def nearest_chain(root: Point2, outlines: Sequence[Sequence[Point2]], a_right: float, a_left: float,
                  step: float) -> list[Point2]:
    """The side facing root nearest it over several outlines, between the rays at a_right and a_left: on each ray at
    a vertex of any outline's near chain, or step apart, the nearest crossing of them all; CCW about root."""
    span = ccw_from(a_right, a_left)
    offs = {0.0, span} | {span * j / math.ceil(span / step) for j in range(1, math.ceil(span / step))}
    for poly in outlines:
        for v in near_chain(root, poly, a_right, a_left)[1:-1]:
            offs.add(ccw_from(a_right, math.atan2(v[1] - root[1], v[0] - root[0])))
    out = []
    for off in sorted(offs):
        a = a_right + off
        r = min(nearest_hit(root, poly, a) for poly in outlines)
        p = (root[0] + r * math.cos(a), root[1] + r * math.sin(a))
        if len(out) == 0 or math.dist(out[-1], p) > NEAR_TOL:
            out.append(p)
    return out


def _outside(outlines: Sequence[Sequence[Point2]], p: Point2) -> float:
    """The least distance from p to the outlines, negative inside any of them."""
    return min(polygon_distance(poly, p) for poly in outlines)


KeepOff = Sequence[tuple[Sequence[Point2], float]]   # (polygon, gap): a tower edge stays gap outside each polygon


def _edge_distance(px: float, py: float, a: Point2, b: Point2) -> float:
    """p's distance to the edge ab, as boundary_distance measures it."""
    ax, ay = a[0], a[1]
    ex, ey = b[0] - ax, b[1] - ay
    ll = ex * ex + ey * ey
    u = 0.0 if ll < EPS else max(0.0, min(1.0, ((px - ax) * ex + (py - ay) * ey) / ll))
    return math.hypot(px - (ax + u * ex), py - (ay + u * ey))


def _near_edge(px: float, py: float, a: Point2, b: Point2, reach: float) -> bool:
    """Whether p lies within reach of the edge ab's box (further off, p is more than reach from the edge)."""
    return (min(a[0], b[0]) - reach <= px <= max(a[0], b[0]) + reach
            and min(a[1], b[1]) - reach <= py <= max(a[1], b[1]) + reach)


def _distance_under(poly: Sequence[Point2], p: Point2, limit: float) -> bool:
    """Whether polygon_distance(poly, p) < limit, for limit > 0: p inside, or an edge nearer than limit (an edge whose
    box p lies more than limit and BOX_MARGIN off is further than limit whatever the rounding, so it is skipped)."""
    px, py = p[0], p[1]
    reach = limit + BOX_MARGIN
    n = len(poly)
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        if _near_edge(px, py, a, b, reach) and _edge_distance(px, py, a, b) < limit:
            return True
    return point_in_polygon(poly, p)


def _outside_over(outlines: Sequence[Sequence[Point2]], p: Point2, limit: float) -> bool:
    """Whether _outside(outlines, p) > limit."""
    if limit < 0:
        return _outside(outlines, p) > limit
    return not any(_distance_under(poly, p, math.nextafter(limit, math.inf)) for poly in outlines)


def _capsule_entry(root: Point2, d: Point2, a: Point2, b: Point2, gap: float) -> float:
    """How far along the ray from root (unit direction d) it first comes within gap of the segment ab (inf when it
    never does): the nearer of its crossings of the circles round a and b and of the two sides gap off the segment."""
    if _point_segment(root, a, b) <= gap:
        return 0.0
    best = math.inf
    for c in (a, b):
        w = _sub(c, root)
        along = w[0] * d[0] + w[1] * d[1]
        disc = along * along - (w[0] * w[0] + w[1] * w[1] - gap * gap)
        if disc >= 0.0 and along - math.sqrt(disc) >= 0.0:
            best = min(best, along - math.sqrt(disc))
    e = _sub(b, a)
    ln = math.hypot(e[0], e[1])
    if ln < EPS:
        return best
    n = (-e[1] / ln, e[0] / ln)
    dn = d[0] * n[0] + d[1] * n[1]
    if abs(dn) < EPS:
        return best
    for side in (-gap, gap):
        t = ((a[0] + side * n[0] - root[0]) * n[0] + (a[1] + side * n[1] - root[1]) * n[1]) / dn
        q = (root[0] + t * d[0], root[1] + t * d[1])
        u = ((q[0] - a[0]) * e[0] + (q[1] - a[1]) * e[1]) / (ln * ln)
        if t >= 0.0 and 0.0 <= u <= 1.0:
            best = min(best, t)
    return best


def _keep_off_entry(root: Point2, d: Point2, keep_off: KeepOff) -> float:
    """How far along the ray from root (unit direction d) it first comes within a keep_off polygon's gap of it."""
    return min([math.inf] + [_capsule_entry(root, d, poly[k], poly[(k + 1) % len(poly)], gap)
                             for poly, gap in keep_off for k in range(len(poly))])


def _slot_point(root: Point2, outlines: Sequence[Sequence[Point2]], a: float, slot: float,
                keep_off: KeepOff = ()) -> Point2:
    """The point on the ray from root at bearing a slot from the nearest of the outlines, short of where the ray first
    comes within a keep_off polygon's gap of it (bisection between root and the nearer of the outlines' nearest
    crossing and that entry)."""
    d = (math.cos(a), math.sin(a))
    lo, hi = 0.0, min([nearest_hit(root, poly, a) for poly in outlines] + [_keep_off_entry(root, d, keep_off)])
    for _ in range(SLOT_ITERATIONS):
        mid = (lo + hi) / 2
        if _outside_over(outlines, (root[0] + mid * d[0], root[1] + mid * d[1]), slot):
            lo = mid
        else:
            hi = mid
    return (root[0] + lo * d[0], root[1] + lo * d[1])


def _point_segment(p: Point2, a: Point2, b: Point2) -> float:
    e = _sub(b, a)
    ll = e[0] * e[0] + e[1] * e[1]
    u = 0.0 if ll < EPS else max(0.0, min(1.0, ((p[0] - a[0]) * e[0] + (p[1] - a[1]) * e[1]) / ll))
    return math.dist(p, (a[0] + u * e[0], a[1] + u * e[1]))


def chord_clear(outlines: Sequence[Sequence[Point2]], a: Point2, b: Point2) -> float:
    """The least distance from the chord ab to the outlines: its midpoint's and its ends' (negative inside one), and
    every outline vertex's to the chord."""
    mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    out = min(_outside(outlines, p) for p in (a, mid, b))
    return min([out] + [_point_segment(v, a, b) for poly in outlines for v in poly])


def _chord_under(outlines: Sequence[Sequence[Point2]], a: Point2, b: Point2, limit: float) -> bool:
    """Whether chord_clear(outlines, a, b) < limit: an end or the midpoint nearer than limit to an outline (or inside
    one), or an outline vertex nearer than limit to the chord (a vertex more than limit and BOX_MARGIN off the chord's
    box is further than limit whatever the rounding, so it is skipped)."""
    if limit <= 0:
        return chord_clear(outlines, a, b) < limit
    mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    if any(_distance_under(poly, p, limit) for p in (a, mid, b) for poly in outlines):
        return True
    reach = limit + BOX_MARGIN
    return any(_near_edge(v[0], v[1], a, b, reach) and _point_segment(v, a, b) < limit for poly in outlines for v in poly)


def _dips(outlines: Sequence[Sequence[Point2]], keep_off: KeepOff, a: Point2, b: Point2, slot: float,
          sag: float) -> bool:
    """Whether the chord ab comes closer than slot less sag to the outlines, or than a keep_off polygon's gap less sag
    to it (chord_clear, through _chord_under)."""
    if _chord_under(outlines, a, b, slot - sag):
        return True
    return any(_chord_under([poly], a, b, gap - sag) for poly, gap in keep_off)


def slot_edge(root: Point2, outlines: Sequence[Sequence[Point2]], a_right: float, a_left: float, slot: float,
              step: float, sag: float, keep_off: KeepOff = ()) -> list[Point2]:
    """The roof's edge along a tower: on each ray from root between a_right and a_left (the ends, a ray every step and
    one through each vertex of each outline's near chain and of each keep_off polygon inside the span), the point slot
    from the nearest of the outlines and each keep_off polygon's gap outside it, CCW about root; then, pass by pass (at
    most SLOT_REFINE), a ray halfway between the two ends of every chord that comes closer than slot less sag to the
    outlines or than a keep_off polygon's gap less sag to it (chord_clear), until none does."""
    span = ccw_from(a_right, a_left)
    offs = {0.0, span} | {span * j / math.ceil(span / step) for j in range(1, math.ceil(span / step))}
    for poly in outlines:
        for v in near_chain(root, poly, a_right, a_left)[1:-1]:
            offs.add(ccw_from(a_right, math.atan2(v[1] - root[1], v[0] - root[0])))
    for poly, _ in keep_off:
        offs |= {o for o in (ccw_from(a_right, math.atan2(v[1] - root[1], v[0] - root[0])) for v in poly) if o < span}
    pts = {off: _slot_point(root, outlines, a_right + off, slot, keep_off) for off in offs}
    for _ in range(SLOT_REFINE):
        order = sorted(pts)
        dips = [(o0 + o1) / 2 for o0, o1 in zip(order, order[1:])
                if math.dist(pts[o0], pts[o1]) > NEAR_TOL and _dips(outlines, keep_off, pts[o0], pts[o1], slot, sag)]
        if len(dips) == 0:
            break
        pts.update({off: _slot_point(root, outlines, a_right + off, slot, keep_off) for off in dips})
    else:
        raise ValueError("seoul_roof_geom: the tower edge still dips under its slot after %d passes" % SLOT_REFINE)
    out: list[Point2] = []
    for off in sorted(pts):
        p = pts[off]
        if len(out) == 0 or math.dist(out[-1], p) > NEAR_TOL:
            out.append(p)
    return out


def along_chain(chain: Sequence[Point2], dist: float) -> Point2:
    """The point dist along the polyline from its start (its end when the chain is shorter)."""
    for a, b in zip(chain, chain[1:]):
        step = math.dist(a, b)
        if dist <= step and step > 0:
            f = dist / step
            return (a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f)
        dist -= step
    return (float(chain[-1][0]), float(chain[-1][1]))


def point_in_polygon(poly: Sequence[Point2], p: Point2) -> bool:
    inside = False
    px, py = p[0], p[1]
    b = poly[-1] if len(poly) > 0 else None
    for a in poly:   # each edge (b, a) with b the vertex before a: the edges (poly[k], poly[k + 1]) in turn
        if (b[1] > py) != (a[1] > py):
            x = b[0] + (py - b[1]) * (a[0] - b[0]) / (a[1] - b[1])
            if x > px:
                inside = not inside
        b = a
    return inside


def boundary_distance(poly: Sequence[Point2], p: Point2) -> float:
    """The least distance from p to the polygon's boundary (polygon_distance's size)."""
    best = math.inf
    px, py = p[0], p[1]
    n = len(poly)
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        ax, ay = a[0], a[1]
        ex, ey = b[0] - ax, b[1] - ay
        ll = ex * ex + ey * ey
        u = 0.0 if ll < EPS else max(0.0, min(1.0, ((px - ax) * ex + (py - ay) * ey) / ll))
        d = math.hypot(px - (ax + u * ex), py - (ay + u * ey))
        if d < best:
            best = d
    return best


def polygon_distance(poly: Sequence[Point2], p: Point2) -> float:
    """The least distance from p to the polygon's boundary, negative inside it."""
    best = boundary_distance(poly, p)
    return -best if point_in_polygon(poly, p) else best


# --------------------------------------------------------------------------------------------- the shell
class _Edge(NamedTuple):
    chain: list[Point2]    # the tower edge, from its clockwise (right) end
    a0: float              # the right end's bearing
    span: float            # how far counter-clockwise the left end lies


class Fan:
    """A chain's chords by bearing about a root, for the rays from it: candidates(theta) gives the chords a ray at
    bearing theta can meet (ray_hit with t > 0) in chain order, every chord when the chain doesn't turn steadily
    counter-clockwise about the root. A steady chain's chord j spans its ends' bearings (each step under half a turn),
    so a ray past them by more than FAN_MARGIN misses it: the margin covers ray_hit's EPS overhang at the chord's ends
    (EPS of its length, under FAN_MARGIN while a chord is at most FAN_MAX_REACH times its nearer end's radius) and the
    bearings' rounding."""

    def __init__(self, root: Point2, chain: Sequence[Point2]):
        self.count = max(0, len(chain) - 1)
        self.steady = False
        if self.count == 0:
            return
        rs = [math.dist(root, p) for p in chain]
        if min(rs) < FAN_MIN_R:
            return
        self.a0 = math.atan2(chain[0][1] - root[1], chain[0][0] - root[0])
        offs = [ccw_from(self.a0, math.atan2(p[1] - root[1], p[0] - root[0])) for p in chain]
        offs[0] = 0.0
        for j in range(self.count):
            step = offs[j + 1] - offs[j]
            if not 0.0 <= step < math.pi or math.dist(chain[j], chain[j + 1]) > FAN_MAX_REACH * min(rs[j], rs[j + 1]):
                return
        if offs[-1] >= TURN - 2 * FAN_MARGIN:
            return
        self.lo = [offs[j] - FAN_MARGIN for j in range(self.count)]
        self.hi = [offs[j + 1] + FAN_MARGIN for j in range(self.count)]
        self.steady = True

    def candidates(self, theta: float) -> Sequence[int]:
        if not self.steady:
            return range(self.count)
        q = ccw_from(self.a0, theta)
        out = self._span(q)
        if q > TURN - 2 * FAN_MARGIN:
            out = self._span(q - TURN) + out
        return out

    def _span(self, q: float) -> list[int]:
        out = []
        j = bisect.bisect_left(self.hi, q)
        while j < self.count and self.lo[j] <= q:
            out.append(j)
            j += 1
        return out


class _Return(NamedTuple):
    e: Point2              # the arrival mouth's counter-clockwise end, on the next tower edge's start ray
    j: Point2              # where the return lands: the next tower's edge starts here
    ray: float             # E's bearing (the mouth's end ray)
    width: float           # how far counter-clockwise J's bearing lies


class Shell:
    """The roof's surface and outline (module docstring). Immutable once built."""

    def __init__(self, root: Point2, seats: Sequence[Seat], params: Params):
        self.root, self.params = (float(root[0]), float(root[1])), params
        self.seats = sorted(seats, key=lambda s: wrap(s.spine_angle))
        self.edges = [self._edge(s) for s in self.seats]
        self._returns: dict[int, _Return] = {}
        self._returns = self._find_returns()
        self._fans = {id(e.chain): Fan(self.root, e.chain) for e in self.edges}   # by the edges' chains (held)
        self.r_in = min(self._grid_radii()) - EPS
        self._table()

    # --- the outline
    def _edge(self, seat: Seat) -> _Edge:
        return self._chain_edge([(float(p[0]), float(p[1])) for p in seat.edge])

    def _chain_edge(self, chain: list[Point2]) -> _Edge:
        a0 = self.bearing(chain[0])
        return _Edge(chain, a0, ccw_from(a0, self.bearing(chain[-1])))

    def _find_returns(self) -> dict[int, _Return]:
        """{k: its return} for the arrival mouth k (params.arrival_axis), whose next tower's edge is cut to start at
        J; {} without an arrival axis."""
        axis, landing = self.params.arrival_axis, self.params.return_landing
        if axis is None:
            return {}
        if landing is None:
            raise ValueError("seoul_roof_geom: an arrival axis needs a return landing")
        n = len(self.edges)
        k = min(range(n), key=lambda m: abs(math.remainder(self._mouth_mid(m) - axis, TURN)))
        if abs(math.remainder(self._mouth_mid(k) - axis, TURN)) > ARRIVAL_TOL:
            raise ValueError("seoul_roof_geom: no mouth's middle lies on the arrival axis %g" % axis)
        nxt = (k + 1) % n
        e, key = self.edges[nxt], self.seats[nxt].key
        want = ccw_from(e.a0, landing)
        if want > e.span:
            raise ValueError("seoul_roof_geom: the return's landing %g lies off %s's edge" % (landing, key))
        at = next(m for m, p in enumerate(e.chain) if ccw_from(e.a0, self.bearing(p)) >= want - EPS)
        j = e.chain[at]
        if ccw_from(e.a0, self.bearing(j)) >= ccw_from(e.a0, self.seats[nxt].spine_angle):
            raise ValueError("seoul_roof_geom: the return's landing %r lies at or past %s's spine" % (j, key))
        ra = math.dist(self.root, self.edges[k].chain[-1])
        point_e = (self.root[0] + ra * math.cos(e.a0), self.root[1] + ra * math.sin(e.a0))
        self.edges[nxt] = self._chain_edge(e.chain[at:])
        return {k: _Return(point_e, j, e.a0, ccw_from(e.a0, self.bearing(j)))}

    def _mouth_mid(self, k: int) -> float:
        start, width = self._mouth_range(k)
        return start + width / 2

    def bearing(self, p: Sequence[float]) -> float:
        return wrap(math.atan2(p[1] - self.root[1], p[0] - self.root[0]))

    def _mouth_range(self, k: int) -> tuple[float, float]:
        """(start, width): mouth k's bearings, from tower k's edge's end to the next tower edge's start ray (E's ray
        where the mouth has a return)."""
        e, ret = self.edges[k], self._returns.get(k)
        start = e.a0 + e.span
        end = self.edges[(k + 1) % len(self.edges)].a0 if ret is None else ret.ray
        return start, ccw_from(start, end)

    def sector(self, theta: float) -> tuple[str, int, float]:
        """(TOWER_KIND, i, 0) on tower i's edge, (MOUTH_KIND, k, s) on mouth k at share s, or (RETURN_KIND, k, s) on
        mouth k's return at share s from E."""
        for i, e in enumerate(self.edges):
            if ccw_from(e.a0, theta) <= e.span:
                return TOWER_KIND, i, 0.0
        for k in range(len(self.edges)):
            start, width = self._mouth_range(k)
            off = ccw_from(start, theta)
            if off <= width:
                return MOUTH_KIND, k, off / width
        for k, ret in self._returns.items():
            off = ccw_from(ret.ray, theta)
            if off <= ret.width:
                return RETURN_KIND, k, off / ret.width
        raise ValueError("seoul_roof_geom: bearing %g lies in no sector" % theta)

    def return_edge(self, k: int) -> Optional[list[Point2]]:
        """[E, J]: mouth k's return in plan, or None when it has none."""
        ret = self._returns.get(k)
        return None if ret is None else [ret.e, ret.j]

    def _chain_radius(self, chain: Sequence[Point2], theta: float) -> float:
        """The nearest crossing of the ray at theta with the chain (its chords Fan's candidates when it is a tower
        edge's)."""
        d = (math.cos(theta), math.sin(theta))
        fan = self._fans.get(id(chain))
        best = None
        for j in (range(len(chain) - 1) if fan is None else fan.candidates(theta)):
            hit = ray_hit(self.root, d, chain[j], chain[j + 1])
            if hit is not None and hit[0] > 0 and (best is None or hit[0] < best):
                best = hit[0]
        if best is None:
            raise ValueError("seoul_roof_geom: the ray at %g misses the tower edge" % theta)
        return best

    def _mouth_ends(self, k: int) -> tuple[float, float, float, float]:
        """(rA, rB, zA, zB): mouth k's end radii and heights (rB = rA where it has a return: the mirrored mouth)."""
        e, nxt = self.edges[k], self.edges[(k + 1) % len(self.edges)]
        ra = math.dist(self.root, e.chain[-1])
        rb = ra if k in self._returns else math.dist(self.root, nxt.chain[0])
        za, zb = self.seats[k].deck_z, self.seats[(k + 1) % len(self.seats)].deck_z
        return ra, rb, za, zb

    def _return_radius(self, k: int, theta: float) -> float:
        """The return chord's radius on the ray at theta (the chord's line, so its ends' rays give E and J)."""
        ret = self._returns[k]
        d, run = (math.cos(theta), math.sin(theta)), _sub(ret.j, ret.e)
        return _cross(_sub(ret.e, self.root), run) / _cross(d, run)

    def edge_radius(self, theta: float) -> float:
        return self._radius_in(self.sector(wrap(theta)), wrap(theta))

    def _radius_in(self, sector: tuple[str, int, float], theta: float) -> float:
        """R at bearing theta (wrapped) in its sector (sector(theta)'s)."""
        kind, k, s = sector
        if kind == TOWER_KIND:
            return self._chain_radius(self.edges[k].chain, theta)
        if kind == RETURN_KIND:
            return self._return_radius(k, theta)
        ra, rb, _, _ = self._mouth_ends(k)
        mid = (ra + rb) / 2
        return ra + (rb - ra) * s + (self.params.mouth_r - mid) * math.sin(math.pi * s)

    def edge_height(self, theta: float) -> float:
        return self._height_in(self.sector(wrap(theta)))

    def _height_in(self, sector: tuple[str, int, float]) -> float:
        """Z in a sector (sector(theta)'s)."""
        kind, k, s = sector
        if kind == TOWER_KIND:
            return self.seats[k].deck_z
        if kind == RETURN_KIND:
            return self.seats[(k + 1) % len(self.seats)].deck_z
        _, _, za, zb = self._mouth_ends(k)
        mid = (za + zb) / 2
        return za + (zb - za) * s + (self.params.mouth_crown_z - mid) * self._arch(s)

    def _arch(self, s: float) -> float:
        """A(s): 0 at the springs, 1 at the crown, steep but finite at the springs (module docstring)."""
        p, e = self.params.arch_power, self.params.arch_ease
        return ((max(0.0, math.sin(math.pi * s)) + e) ** p - e ** p) / ((1.0 + e) ** p - e ** p)

    def inside(self, x: float, y: float) -> bool:
        return math.hypot(x - self.root[0], y - self.root[1]) <= self.edge_radius(self.bearing((x, y))) + EPS

    # --- the smoothed coefficient
    def _k(self, theta: float) -> float:
        t = wrap(theta)
        sector = self.sector(t)
        return self._k_in(sector, self._radius_in(sector, t))

    def _k_in(self, sector: tuple[str, int, float], radius: float) -> float:
        """K in a sector (sector(theta)'s) whose R at the bearing is radius."""
        return (self._height_in(sector) - self.params.centre_z) / radius ** self.params.crown_power

    def _grid_radii(self) -> list[float]:
        n = self.params.smooth_grid
        return [self.edge_radius(TURN * j / n) for j in range(n)] + [math.dist(self.root, p)
                                                                       for e in self.edges for p in e.chain]

    def _table(self) -> None:
        """K's first and second integrals over the grid: I1 by the trapezoid rule (piecewise linear between the grid's
        points), I2 exactly over that I1."""
        n = self.params.smooth_grid
        self._step = TURN / n
        ks = [self._k(self._step * j) for j in range(n)] + [self._k(0.0)]
        cum, cum2 = [0.0], [0.0]
        for j in range(n):
            cum.append(cum[-1] + (ks[j] + ks[j + 1]) / 2 * self._step)
            cum2.append(cum2[-1] + (cum[j] + cum[j + 1]) / 2 * self._step)
        self._cum, self._cum2 = cum, cum2

    def _integral2(self, theta: float) -> float:
        """K's second integral from bearing 0 to theta (any real bearing: the turn repeats)."""
        n = self.params.smooth_grid
        cycles, rest = divmod(theta, TURN)
        q = rest / self._step
        j = min(int(q), n - 1)
        f = q - j
        a, b = self._cum[j], self._cum[j + 1]
        part = self._cum2[j] + self._step * (a * f + (b - a) * f * f / 2)
        whole = cycles * self._cum2[n] + TURN * self._cum[n] * cycles * (cycles - 1) / 2
        return whole + rest * cycles * self._cum[n] + part

    def _window(self, theta: float, r: float) -> float:
        """The smoothing window's half-width in bearing at (theta, r) (module docstring)."""
        return self._window_in(self.edge_radius(theta), r)

    def _window_in(self, edge_r: float, r: float) -> float:
        """_window at radius r on a bearing whose R is edge_r."""
        w = self.params.smooth_max * (1.0 - r / self.r_in) ** SMOOTH_POWER if r < self.r_in else 0.0
        reach = edge_r - r
        if reach <= 0.0:
            return w
        return max(w, self.params.outline_slope * min(self.params.outline_band, reach) / r)

    def _k_smooth(self, theta: float, r: float) -> float:
        t = wrap(theta)
        sector = self.sector(t)
        radius = self._radius_in(sector, t)   # one bearing's: _k's radius and _window's edge_radius are the same value
        exact = self._k_in(sector, radius)
        w = self._window_in(radius, r)
        if w <= 0.0:
            return exact
        blend = BLEND_STEPS * self._step
        mean = (self._integral2(theta + w) - 2.0 * self._integral2(theta) + self._integral2(theta - w)) / (w * w)
        if w < blend:
            t = w / blend
            return exact + (mean - exact) * t * t * (3.0 - 2.0 * t)
        return mean

    # --- the surface
    def height(self, x: float, y: float) -> float:
        r = math.hypot(x - self.root[0], y - self.root[1])
        if r < EPS:
            return self.params.centre_z
        return self.params.centre_z + self._k_smooth(self.bearing((x, y)), r) * r ** self.params.crown_power

    def point(self, x: float, y: float) -> Point3:
        return (x, y, self.height(x, y))

    def gradient(self, x: float, y: float) -> Point2:
        h = self.params.normal_step
        return ((self.height(x + h, y) - self.height(x - h, y)) / (2 * h),
                (self.height(x, y + h) - self.height(x, y - h)) / (2 * h))

    def normal(self, x: float, y: float) -> Point3:
        gx, gy = self.gradient(x, y)
        return _normal_of(gx, gy)

    def frame(self, x: float, y: float, along: Point2) -> tuple[Point3, Point3, Point3]:
        """(normal, tangent, binormal) at a plan point: the tangent the plan direction `along` lifted onto S (one
        gradient for both)."""
        gx, gy = self.gradient(x, y)
        n = _normal_of(gx, gy)
        t = _unit((along[0], along[1], gx * along[0] + gy * along[1]))
        b = _unit((n[1] * t[2] - n[2] * t[1], n[2] * t[0] - n[0] * t[2], n[0] * t[1] - n[1] * t[0]))
        return n, (t[0], t[1], t[2]), (b[0], b[1], b[2])

    # --- the members' lines
    def mouth_springs(self) -> list[Point2]:
        """The mouths' springs: each tower edge's two ends, then each return's E."""
        ends = [q for i in range(len(self.seats)) for q in (self.tower_edge(i)[0], self.tower_edge(i)[-1])]
        return ends + [ret.e for ret in self._returns.values()]

    def spring_distance(self, p: Sequence[float]) -> float:
        """A plan point's distance from the nearest mouth spring."""
        return min(math.dist(p[:2], q) for q in self.mouth_springs())

    def tower_edge(self, i: int) -> list[Point2]:
        return list(self.edges[i].chain)

    def mouth(self, k: int, n: int) -> list[Point3]:
        start, width = self._mouth_range(k)
        out = []
        for j in range(n + 1):
            a = start + width * j / n
            r = self.edge_radius(a)
            out.append((self.root[0] + r * math.cos(a), self.root[1] + r * math.sin(a), self.edge_height(a)))
        return out

    def mouth_crown(self, k: int) -> Point3:
        a = self._mouth_mid(k)
        r = self.edge_radius(a)
        return (self.root[0] + r * math.cos(a), self.root[1] + r * math.sin(a), self.edge_height(a))

    def spine_foot(self, i: int) -> Point2:
        """Where tower i's spine meets its tower edge (plan)."""
        a = self.seats[i].spine_angle
        r = self._chain_radius(self.edges[i].chain, wrap(a))
        return (self.root[0] + r * math.cos(a), self.root[1] + r * math.sin(a))

    def spine(self, i: int, n: int) -> list[Point3]:
        """n + 1 points on S from tower i's spine start (its seat's spine_start, else its spine foot) to the root."""
        start = self.seats[i].spine_start
        return lift(self, self.spine_foot(i) if start is None else start, self.root, n)

    def spring_points(self, i: int) -> dict[str, Point2]:
        """Tower i's three springs on its face (plan): the spine's on its bearing, the edges' at the face's ends."""
        seat = self.seats[i]
        a = seat.spine_angle
        r = self._chain_radius(list(seat.face), wrap(a))
        return {SPINE: (self.root[0] + r * math.cos(a), self.root[1] + r * math.sin(a)),
                RIGHT: tuple(seat.face[0]), LEFT: tuple(seat.face[-1])}

    def mouth_dir(self, i: int, side: str) -> Point2:
        """The unit plan direction the mouth leaves tower i's edge by on that side (at E, on its end ray, where a
        return lands on tower i): the chord to the mouth's point TANGENT_STEP of bearing on, which stands for its
        tangent."""
        e = self.edges[i]
        landing = [ret for k, ret in self._returns.items() if (k + 1) % len(self.edges) == i]
        a = e.a0 + e.span if side == LEFT else (e.a0 if len(landing) == 0 else landing[0].ray)
        b = a + TANGENT_STEP if side == LEFT else a - TANGENT_STEP
        ra, rb = self.edge_radius(a), self.edge_radius(b)
        u = _unit((rb * math.cos(b) - ra * math.cos(a), rb * math.sin(b) - ra * math.sin(a)))
        return (u[0], u[1])

    def outline(self, per_mouth: int) -> list[Point2]:
        """The plan outline, CCW: each tower edge, then its mouth's inner points and the mouth's return's E."""
        out: list[Point2] = []
        for k, e in enumerate(self.edges):
            ret = self._returns.get(k)
            tail = [] if ret is None else [ret.e]
            for p in list(e.chain) + [(q[0], q[1]) for q in self.mouth(k, per_mouth)[1:-1]] + tail:
                if len(out) == 0 or math.dist(out[-1], p) > NEAR_TOL:
                    out.append(p)
        return out


# --------------------------------------------------------------------------------------------- lifting
def lift(shell: Shell, a: Point2, b: Point2, n: int) -> list[Point3]:
    """n + 1 points of the plan segment ab lifted onto S."""
    return [shell.point(a[0] + (b[0] - a[0]) * j / n, a[1] + (b[1] - a[1]) * j / n) for j in range(n + 1)]


# --------------------------------------------------------------------------------------------- the lattice
class _Bound(NamedTuple):
    a: Point2
    b: Point2
    kind: str
    key: int


def lobe_bounds(shell: Shell, k: int, per_mouth: int) -> list[_Bound]:
    """Lobe k's boundary, CCW: the root out along spine k, tower k's edge to its left end, mouth k (and its return,
    E to J), the next tower's edge from its right end to its spine, back to the root."""
    n = len(shell.edges)
    j = (k + 1) % n
    fk, fj = shell.spine_foot(k), shell.spine_foot(j)
    out = [_Bound(shell.root, fk, SPINE_KIND, k)]
    left = [fk] + [p for p in shell.edges[k].chain if ccw_from(shell.seats[k].spine_angle, shell.bearing(p)) < math.pi]
    right = [p for p in shell.edges[j].chain if ccw_from(shell.bearing(p), shell.seats[j].spine_angle) < math.pi] + [fj]
    out += [_Bound(a, b, TOWER_KIND, k) for a, b in zip(left, left[1:]) if math.dist(a, b) > EPS]
    m = [(p[0], p[1]) for p in shell.mouth(k, per_mouth)]
    out += [_Bound(a, b, MOUTH_KIND, k) for a, b in zip(m, m[1:])]
    if shell.return_edge(k) is not None:
        out.append(_Bound(m[-1], shell.edges[j].chain[0], RETURN_KIND, k))
    out += [_Bound(a, b, TOWER_KIND, j) for a, b in zip(right, right[1:]) if math.dist(a, b) > EPS]
    out.append(_Bound(fj, shell.root, SPINE_KIND, j))
    return out


def focus(shell: Shell, i: int) -> Point2:
    sp = shell.spring_points(i)[SPINE]
    d = _unit(_sub(sp, shell.root))
    return (sp[0] + shell.params.focus_back * d[0], sp[1] + shell.params.focus_back * d[1])


def _clip(bounds: Sequence[_Bound], o: Point2, d: Point2) -> Optional[tuple[Point2, Point2, _Bound, _Bound]]:
    """The ray's first stretch inside the lobe: its entry and exit points and boundaries."""
    hits = sorted((h[0], b) for b in bounds for h in [ray_hit(o, d, b.a, b.b)] if h is not None and h[0] > EPS)
    poly = [b.a for b in bounds]
    for (t0, b0), (t1, b1) in zip(hits, hits[1:]):
        mid = (o[0] + d[0] * (t0 + t1) / 2, o[1] + d[1] * (t0 + t1) / 2)
        if t1 - t0 > EPS and point_in_polygon(poly, mid):
            return (o[0] + d[0] * t0, o[1] + d[1] * t0), (o[0] + d[0] * t1, o[1] + d[1] * t1), b0, b1
    return None


def pencil(shell: Shell, lobe: int, tower: int, d_alpha: float, bounds: Sequence[_Bound]) -> list[Line]:
    """The family of lobe `lobe` fanning from tower `tower` (the lobe's first or next tower), d_alpha apart: every ray
    from the focus whose first stretch inside the lobe enters by the tower's own edge or, past it, by the lobe's return
    or mouth (so the family reaches the mouth's crown, answer 121); the fan ends at the first ray entering otherwise."""
    o = focus(shell, tower)
    inward = shell.seats[tower].spine_angle + math.pi
    sign = -1.0 if tower == lobe else 1.0   # the lobe lies counter-clockwise of its first spine, clockwise of the next
    out = []
    for k in range(1, shell.params.fan_max + 1):
        a = inward + sign * k * d_alpha
        got = _clip(bounds, o, (math.cos(a), math.sin(a)))
        entries = ((TOWER_KIND, tower), (MOUTH_KIND, lobe), (RETURN_KIND, lobe))
        if got is None or (got[2].kind, got[2].key) not in entries:
            break
        p, q, b0, b1 = got
        out.append(Line(lobe, tower, k, p, q, (b0.kind, b0.key), (b1.kind, b1.key)))
    return out


def pencils(shell: Shell, d_alpha: float, per_mouth: int) -> list[list[Line]]:
    """Per lobe, [its first tower's family, its next tower's family]."""
    n = len(shell.edges)
    out = []
    for k in range(n):
        bounds = lobe_bounds(shell, k, per_mouth)
        out.append([pencil(shell, k, k, d_alpha, bounds), pencil(shell, k, (k + 1) % n, d_alpha, bounds)])
    return out


def rib_step(params: Params) -> float:
    """The angle between neighbouring ribs of one family."""
    return params.rib_pitch / params.fan_ref


def ribs(shell: Shell, per_mouth: int) -> list[list[Line]]:
    return pencils(shell, rib_step(shell.params), per_mouth)


def courses(shell: Shell, div: int, per_mouth: int) -> list[list[Line]]:
    """The shingle courses: the ribs' pencils div times as dense (every div-th course lies on a rib)."""
    return pencils(shell, rib_step(shell.params) / div, per_mouth)


def crossings(lobe: int, first: Sequence[Line], second: Sequence[Line]) -> list[Node]:
    out = []
    for ia, la in enumerate(first):
        for ib, lb in enumerate(second):
            p = segments_cross(la.a, la.b, lb.a, lb.b)
            if p is not None:
                out.append(Node(lobe, ia, ib, p))
    return out


def raised(i: int, j: int, a: int, b: int, m: int) -> bool:
    """Whether shingle cell (i, j) is a raised tile: the even scatter (seoul_roof_dims TILE_*)."""
    return (i * a + j * b) % m == 0


# --------------------------------------------------------------------------------------------- pieces and boxes
def convex_ccw(poly: Sequence[Point2]) -> bool:
    n = len(poly)
    return all(_cross(_sub(poly[(k + 1) % n], poly[k]), _sub(poly[(k + 2) % n], poly[(k + 1) % n])) > -EPS
               for k in range(n))


def convex_pieces(root: Point2, outline: Sequence[Point2]) -> list[list[Point2]]:
    """A star-shaped outline (CCW about root) cut into convex CCW pieces, each a fan from the root over consecutive
    outline points grown while it stays convex."""
    n = len(outline)
    out, k = [], 0
    while k < n:
        piece = [root, outline[k], outline[(k + 1) % n]]
        m = k + 1
        while m < n and convex_ccw(piece + [outline[(m + 1) % n]]):
            piece.append(outline[(m + 1) % n])
            m += 1
        out.append(piece)
        k = m
    return out


def box_around(points: Sequence[Point3], yaw_deg: float, pad: Sequence[float] = (0.0, 0.0, 0.0)
               ) -> tuple[Point3, Point3]:
    """(centre, size): the box turned yaw_deg in plan that holds every point, grown by pad each side (x along yaw)."""
    t = math.radians(yaw_deg)
    c, s = math.cos(t), math.sin(t)
    us = [p[0] * c + p[1] * s for p in points]
    vs = [-p[0] * s + p[1] * c for p in points]
    zs = [p[2] for p in points]
    u0, u1, v0, v1 = min(us) - pad[0], max(us) + pad[0], min(vs) - pad[1], max(vs) + pad[1]
    z0, z1 = min(zs) - pad[2], max(zs) + pad[2]
    um, vm = (u0 + u1) / 2, (v0 + v1) / 2
    return (um * c - vm * s, um * s + vm * c, (z0 + z1) / 2), (u1 - u0, v1 - v0, z1 - z0)


def rect_corners(c: Point2, sx: float, sy: float, yaw_deg: float) -> list[Point2]:
    """A plan rectangle's corners, CCW: sx along yaw_deg, sy across, centred on c."""
    t = math.radians(yaw_deg)
    u, v = (math.cos(t), math.sin(t)), (-math.sin(t), math.cos(t))
    return [(c[0] + i * sx / 2 * u[0] + j * sy / 2 * v[0], c[1] + i * sx / 2 * u[1] + j * sy / 2 * v[1])
            for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def _convex_overlap(a: Sequence[Point2], b: Sequence[Point2]) -> bool:
    """Whether two convex polygons overlap (no separating edge axis)."""
    for poly in (a, b):
        n = len(poly)
        for k in range(n):
            e = _sub(poly[(k + 1) % n], poly[k])
            axis = (-e[1], e[0])
            pa = [axis[0] * p[0] + axis[1] * p[1] for p in a]
            pb = [axis[0] * p[0] + axis[1] * p[1] for p in b]
            if max(pa) < min(pb) or max(pb) < min(pa):
                return False
    return True


def plan_box(poly: Sequence[Point2]) -> tuple[float, float, float, float]:
    """(x0, y0, x1, y1): a plan polygon's bounding box."""
    return (min(p[0] for p in poly), min(p[1] for p in poly), max(p[0] for p in poly), max(p[1] for p in poly))


def boxes_within(a: Sequence[float], b: Sequence[float], tol: float) -> bool:
    """Whether two plan_box boxes come within tol (and BOX_MARGIN) of each other. When they don't, the polygons they
    bound stand more than tol apart whatever plan_distance's rounding, so a test of plan_distance <= tol may skip them."""
    reach = tol + BOX_MARGIN
    return a[0] - reach <= b[2] and b[0] - reach <= a[2] and a[1] - reach <= b[3] and b[1] - reach <= a[3]


def plan_distance(a: Sequence[Point2], b: Sequence[Point2]) -> float:
    """The least distance between two convex plan polygons, 0 when they overlap."""
    if _convex_overlap(a, b):
        return 0.0
    return min(boundary_distance(q, p) for q, other in ((a, b), (b, a)) for p in other)


def prism_distance(a: tuple[Sequence[Point2], float, float], b: tuple[Sequence[Point2], float, float]) -> float:
    """The least distance between two upright prisms (a convex plan polygon, z0, z1)."""
    dz = max(0.0, a[1] - b[2], b[1] - a[2])
    return math.hypot(plan_distance(a[0], b[0]), dz)
