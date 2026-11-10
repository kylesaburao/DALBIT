"""The stadium wall's forks, the knuckle shoe at each fork's foot and the knuckle under each top shoe (brief 56 items
14, 41, 61 and 68; w1's contract): the dark bronze bearing plate on the pier's head, the knuckle the fork's branches
spring from, the socket each branch end seats into, the plate's brass bolt caps and the fork's uplight; at the top,
the same knuckle and sockets upside down, hung from the shoe. Pure: the junction, the branches' directions and depth
axes and the plate's bounds are passed in. Plan studs, z above the street.
The suite: python3 studio/context/tests/seoul_stadium_wall_forks_knuckle_test.py

The fork's branch axes meet at its junction, on the ring beam's top over the pier's bearing (seoul_stadium_wall_forks
puts it there). The knuckle carries them down onto the plate:
- The plate: BASE_T thick, level, on the ring beam's top from the junction up; the caller's Plate bounds it (inside
  the ring beam's top and the pier's width, item 68). Four brass bolt caps (the piers' shoes' size, BOLT_D by
  BOLT_H), one diameter in from its sides (the node plates' rule), each square to the plate and seated on its top.
- The knuckle plane: parallel to the plane holding the branch axes (one branch: its own plane, its depth axis as the
  normal), through the plate's top over the junction; its normal n turned up, h its level direction, v its steepest
  rise. In it the arms' lines meet at origin, the junction moved BASE_T times n's rise along n, a little under the
  plate's top.
- The knuckle: a bronze slab KNUCKLE_T thick along n, centred on its plane. Its body stands on the plate on a foot
  FOOT_W long along h, centred under origin, and rises to the arms' feet, spanning their outer edges there: a
  rectangle, a wedge out to each side, and a wedge under its upper face down to the plate (the roof springer's
  method: one face square to the slab, one level). An arm ARM_W wide runs from the body along each branch's line to
  the branch's socket, a wedge under its cut end down onto the body. The arms start where their facing edges cross
  (no lower than KNUCKLE_T over the body's foot, and high enough for the uplight's housing).
- A socket per branch, on the branch's own axis and at its own roll: a base SOCKET_BASE long with the branch's
  section and SOCKET_WALL more each side, the branch end's square face bearing on it, and four cheeks SOCKET_DEPTH
  long round the branch's end (two across its full depth, two between them on its faces). Each arm's end lies inside
  its socket base's face. Every socket starts the same distance along its axis from the junction: the least at which
  no socket, arm or branch reaches into the knuckle, the plate, its caps, the housing, the other branch's, or the
  ring beam's top and cap and the pier's head round the plate (to CAP_TOP over the junction; bisection over
  FIT_STEPS).
- The uplight: seoul_roof_edges' housing (UPLIGHT_W along h, UPLIGHT_D along n, UPLIGHT_H along v) on the body's upper
  (+n) face, its foot on the plate, its top facing up the knuckle plane (along v), where it carries the roof's
  Kit.Light.GardenUplight.
- The top (top()): the same knuckle mirrored through a level plane, hung from the shoe's level bottom under the cheek
  on the branches' side (seoul_stadium_wall_forks_ends), its sockets on the arriving branches' axes below the landing;
  no housing. Its plane passes through the cheek's middle; its foot slides along the cheek's run to stand where the
  arms' outer edges meet the shoe's bottom. KNUCKLE_T thick, else each of TOP_THINNER, its foot each of TOP_FEET long,
  the first that stands wholly under the cheek, clear of the shoe's caps and of the kept roof rows, with each arm's
  end inside its socket's base. The sockets fit as at the foot, each at least its keep distance from the kept rows.

API
    Plate(dr0, dr1, half): the plate's bounds, along the fork's radial from the junction (dr0 inward, negative) and
        each way along the ring; Ground(ring0, ring1, pier0, pier_half): what stands round it (its docstring).
    foot(junction, radial, dirs, ups, plate, ground) -> Foot: the plate, caps, knuckle, sockets, branch ends and
        housing; raises when the knuckle, its caps or its housing would leave the plate or meet each other.
    top(landing, dirs, ups, anchor, along, fixed, keep, past) -> Knuckle: the top's knuckle, sockets, branch ends,
        plane and thickness (its docstring); raises when no thickness and foot fit. flip_spec(spec): a spec mirrored
        through z = 0. Keep: (seoul_roof_checks.Solid, least distance) pairs; clear_of(specs, keep) and solids(specs).
    socket(start, u, up) -> list[Spec]: a socket's base and cheeks from start along u; its axis is the line through
        start along u. socket_end(start, u) -> the branch end's face centre in it.
    knuckle_plane(dirs, ups) -> (n, h, v); inside(points, junction, radial, plate) -> how far points stand outside the
        plate in plan; footprint(specs) -> their corners; boxed(cap, radial) -> a plate cap's bounding box (the solids
        test leaves cylinders out).
"""
from __future__ import annotations

import math
from typing import Callable, NamedTuple, Optional, Sequence

import seoul_roof_dims as rdims
import seoul_roof_edges as redges
import seoul_rows as rows
import seoul_stadium_wall as wall
import seoul_stadium_wall_dims as wd
import seoul_stadium_wall_forks_ends as ends
import seoul_stadium_wall_forks_geom as geom
import seoul_towers_rows as tr

Vec = geom.Vec
Vec2 = geom.Vec2
Spec = object

# --- this module's values (studs) -------------------------------------------------------------------------------------
BASE_T = geom.NODE_T                  # the bearing plate: as thick as a node plate
KNUCKLE_T = geom.W / 2                # the knuckle slab, along the knuckle plane's normal: half a branch's width
TOP_THINNER = (geom.W / 3, geom.W / 4)   # under a shoe where KNUCKLE_T doesn't fit: a third (w1's ruling), then a
                                        # quarter (the steepest landing: its plane stands furthest off the axis)
ARM_W = geom.W / 2                    # an arm's width in the plane: the knuckle stays inside the pier's width
SOCKET_WALL = wd.PIER_SHOE_MARGIN     # a socket's wall round the branch, as the piers' shoes stand past their faces
SOCKET_BASE = geom.NODE_T             # the socket's base under the branch end: as thick as a node plate
SOCKET_DEPTH = geom.W                 # the branch end seats this far into its socket: a branch's width
FOOT_W = wd.PIER_W / 2                # the knuckle's foot along its plane: half the pier's width
TOP_FEET = (FOOT_W, ARM_W)            # a top knuckle's foot: FOOT_W, else as long as an arm is wide (a skew plane's
                                      # foot reaches across its cheek)
BOLT_D, BOLT_H = rdims.BOLT_CAP_D, rdims.BOLT_CAP_H   # the plate's caps: the piers' shoes' (the roof's own size)
CAP_TOP = wall.SHINGLE_COURSES * rdims.SHINGLE_T + rdims.RAISED_PROUD   # the ring beam's cap's highest tile
KEEP_DEPTH = rdims.EDGE_H             # the ring beam's depth: how far down the keep-out round the plate reaches
KEEP_REACH = wd.PIER_D                # and how far out in plan
TOUCH = 1e-6                          # the fit's solids test: faces laid on each other meet by float noise only
UP = geom.UP


class Plate(NamedTuple):
    dr0: float     # its inner side, along the radial from the junction (negative: inward)
    dr1: float     # its outer side
    half: float    # half its length along the ring, each way of the pier's bearing


class Ground(NamedTuple):
    """Round the plate, along the fork's radial from the junction: the ring beam's top (its inner and outer faces,
    KEEP_REACH along the ring either way) and the pier's head (its inner face, and half its width along the ring)."""
    ring0: float
    ring1: float
    pier0: float
    pier_half: float


class Foot(NamedTuple):
    ends: list[Vec]              # each branch's end face centre (in its socket), in dirs' order
    sockets: list[list[Spec]]    # each branch's socket: its base first, then its four cheeks
    knuckle: list[Spec]          # the foot block, its wedge, each arm and its wedge
    base: geom.Box               # the bearing plate
    caps: list[geom.Cap]
    housing: geom.Box
    plane: tuple[Vec, Vec, Vec]  # the knuckle plane's n, h, v


# --- the socket -------------------------------------------------------------------------------------------------------
def socket_end(start: Vec, u: Vec) -> Vec:
    return tr.add(start, tr.scale(u, SOCKET_BASE))


def socket(start: Vec, u: Vec, up: Vec) -> list[Spec]:
    """The base (the branch's section and SOCKET_WALL more each side) from start along u, then the four cheeks round
    the branch's end: two across its full depth on its sides, two on its faces between them."""
    m = SOCKET_WALL
    mouth = socket_end(start, u)
    tip = tr.add(mouth, tr.scale(u, SOCKET_DEPTH))
    across = tr.unit(tr.cross(up, u))
    out: list[Spec] = [geom.Bar(start, mouth, geom.W + 2 * m, geom.H + 2 * m, up)]
    for k in (-1.0, 1.0):
        o = tr.scale(across, k * (geom.W + m) / 2)
        out.append(geom.Bar(tr.add(mouth, o), tr.add(tip, o), m, geom.H + 2 * m, up))
    for k in (-1.0, 1.0):
        o = tr.scale(up, k * (geom.H + m) / 2)
        out.append(geom.Bar(tr.add(mouth, o), tr.add(tip, o), geom.W, m, up))
    return out


# --- the knuckle plane ------------------------------------------------------------------------------------------------
def knuckle_plane(dirs: Sequence[Vec], ups: Sequence[Vec]) -> tuple[Vec, Vec, Vec]:
    n = tr.unit(tr.cross(dirs[0], dirs[-1])) if len(dirs) > 1 else tr.unit(ups[0])
    if n[2] < 0:
        n = tr.scale(n, -1.0)
    rise = tr.sub(UP, tr.scale(n, n[2]))
    if tr.length(rise) < tr.UNIT_EPS:
        raise ValueError("seoul_stadium_wall_forks_knuckle: the branches %r lie in a level plane" % (list(dirs),))
    v = tr.unit(rise)
    return n, tr.unit(tr.cross(v, n)), v


def _hv(p: Vec, h: Vec, v: Vec) -> Vec2:
    return tr.dot(p, h), tr.dot(p, v)


def _meet(p: Vec2, d: Vec2, q: Vec2, e: Vec2) -> Vec2:
    """Where the line through p along d meets the line through q along e (in the plane's coordinates)."""
    den = d[0] * e[1] - d[1] * e[0]
    k = ((q[0] - p[0]) * e[1] - (q[1] - p[1]) * e[0]) / den
    return p[0] + d[0] * k, p[1] + d[1] * k


Line = tuple[Vec2, Vec2]     # a point and a direction in the knuckle plane's (h, v)


def _edges(dirs: Sequence[Vec], n: Vec, h: Vec, v: Vec) -> tuple[Line, Line, float]:
    """The arms' outer edges (the one toward -h, the one toward +h) and the height (along v) where the two arms'
    facing edges cross; one arm: its own two edges, and -inf."""
    arms = []
    for u in sorted(dirs, key=lambda d: tr.dot(d, h) / tr.dot(d, v)):
        a = _hv(tr.unit(tr.cross(n, u)), h, v)
        a = a if a[0] >= 0 else (-a[0], -a[1])          # its width axis turned toward +h
        arms.append((a, _hv(u, h, v)))

    def edge(k: int, side: float) -> Line:
        a, d = arms[k]
        return (a[0] * side * ARM_W / 2, a[1] * side * ARM_W / 2), d

    left, right = edge(0, -1.0), edge(len(arms) - 1, 1.0)
    if len(arms) < 2:
        return left, right, -math.inf
    (p, d), (q, e) = edge(0, 1.0), edge(1, -1.0)
    return left, right, _meet(p, d, q, e)[1]


def _h_at(line: Line, vv: float) -> float:
    (p, d) = line
    return p[0] + d[0] * (vv - p[1]) / d[1]


# --- the knuckle (one frame for both ends: the branches rise from the junction, the bearing face is level) ---------
class _Arm(NamedTuple):
    u: Vec
    s_lo: float           # where its cut end's lower corner reaches the knuckle body's top
    wedge: object         # geom.Tri or None (an arm square to the body's top needs none)


def _arm(origin: Vec, u: Vec, n: Vec, v: Vec, top_v: float, t: float) -> _Arm:
    a = tr.unit(tr.cross(n, u))
    uv, av = tr.dot(u, v), tr.dot(a, v)
    if uv <= tr.UNIT_EPS:
        raise ValueError("seoul_stadium_wall_forks_knuckle: a branch %r doesn't rise in its knuckle plane" % (u,))
    sgn = 1.0 if av >= 0 else -1.0
    s_lo = (top_v + ARM_W / 2 * abs(av)) / uv
    end = tr.add(origin, tr.scale(u, s_lo))
    low = tr.sub(end, tr.scale(a, sgn * ARM_W / 2))
    high = tr.add(end, tr.scale(a, sgn * ARM_W / 2))
    rise = ARM_W * abs(av) / uv
    wedge = geom.Tri(high, low, tr.sub(high, tr.scale(u, rise)), t) if rise > tr.MIN_LEG else None
    return _Arm(u, s_lo, wedge)


def _side(at: Callable[[float, float], Vec], x: float, edge_b: float, edge_t: float, bottom_v: float,
          top_v: float, t: float) -> list[Spec]:
    """The wedge between the body's rectangle side at x and an arm's outer edge (from edge_b at the bottom to edge_t
    at the top): its right angle where the edge stands furthest in."""
    if abs(edge_t - edge_b) <= tr.MIN_LEG:
        return []
    if abs(edge_t - x) > abs(edge_b - x):
        return [geom.Tri(at(x, top_v), at(x, bottom_v), at(edge_t, top_v), t)]
    return [geom.Tri(at(x, bottom_v), at(x, top_v), at(edge_b, bottom_v), t)]


class _Plane(NamedTuple):
    """The knuckle plane: its normal n, level direction h and rise v; origin, where the arms' lines meet in it (the
    junction moved along n into the plane); face_v and face_h, the bearing face's anchor in it (along v and h from
    origin: the face's level line is v = face_v); t, the slab's thickness."""
    n: Vec
    h: Vec
    v: Vec
    origin: Vec
    face_v: float
    face_h: float
    t: float

    def at(self, hh: float, vv: float, nn: float = 0.0) -> Vec:
        return tr.add(self.origin, tr.add(tr.scale(self.h, hh), tr.add(tr.scale(self.v, vv), tr.scale(self.n, nn))))

    def bottom_v(self) -> float:
        """Where a face square to v, t across the plane, has its lower (-n) edge on the bearing face."""
        return self.face_v + self.t / 2 * self.n[2] / self.v[2]

    def low_v(self) -> float:
        """Where the plane's upper (+n) face meets the bearing face."""
        return self.face_v - self.t / 2 * self.n[2] / self.v[2]


def plane_at(junction: Vec, dirs: Sequence[Vec], ups: Sequence[Vec], anchor: Vec, t: float) -> _Plane:
    """The knuckle plane through anchor (on the level bearing face), parallel to the branch axes' own plane."""
    n, h, v = knuckle_plane(dirs, ups)
    origin = tr.add(junction, tr.scale(n, tr.dot(tr.sub(anchor, junction), n)))
    q = tr.sub(anchor, origin)
    return _Plane(n, h, v, origin, tr.dot(q, v), tr.dot(q, h), t)


def _body(pl: _Plane, left: Line, right: Line, top_v: float, foot_w: float) -> list[Spec]:
    """The knuckle's body from its foot on the bearing face (foot_w along h, centred on the anchor) up to top_v, where
    it spans the arms' outer edges: a rectangle where both sides stand, a wedge out to each side, and a wedge under
    it down to the face."""
    t = pl.t
    bottom_v = pl.bottom_v()
    lb, lt = pl.face_h - foot_w / 2, _h_at(left, top_v)
    rb, rt = pl.face_h + foot_w / 2, _h_at(right, top_v)
    x0, x1 = max(lb, lt), min(rb, rt)
    if x1 - x0 <= tr.MIN_LEG:
        raise ValueError("seoul_stadium_wall_forks_knuckle: the arms at %r leave no body between them" % (pl.origin,))
    mid = (bottom_v + top_v) / 2
    out: list[Spec] = [geom.Bar(pl.at(x0, mid), pl.at(x1, mid), top_v - bottom_v, t, pl.n)]
    out += _side(pl.at, x0, lb, lt, bottom_v, top_v, t) + _side(pl.at, x1, rb, rt, bottom_v, top_v, t)
    drop = bottom_v - pl.low_v()
    if drop > tr.MIN_LEG:
        p1 = pl.at((lb + rb) / 2, bottom_v, t / 2)
        out.append(geom.Tri(p1, pl.at((lb + rb) / 2, bottom_v, -t / 2), tr.sub(p1, tr.scale(pl.v, drop)), rb - lb))
    return out


def _housing(pl: _Plane) -> geom.Box:
    """On the knuckle body's upper (+n) face, its foot on the plate, its top facing up the plane (along v)."""
    c = pl.at(pl.face_h, pl.low_v() + redges.UPLIGHT_H / 2, (pl.t + redges.UPLIGHT_D) / 2)
    return geom.Box(c, pl.h, pl.v, redges.UPLIGHT_W, redges.UPLIGHT_D, redges.UPLIGHT_H)


def _shape(pl: _Plane, dirs: Sequence[Vec], housing: bool, foot_w: float) -> tuple[list[_Arm], list[Spec]]:
    """The arms (cut where they start) and the body under them."""
    left, right, cross_v = _edges(dirs, pl.n, pl.h, pl.v)
    top_v = max(cross_v, pl.bottom_v() + pl.t, pl.low_v() + redges.UPLIGHT_H if housing else -math.inf)
    return [_arm(pl.origin, u, pl.n, pl.v, top_v, pl.t) for u in dirs], _body(pl, left, right, top_v, foot_w)


def _foot_centre(pl: _Plane, dirs: Sequence[Vec]) -> float:
    """Along h, the middle of the arms' outer edges where the slab's lower edge meets the bearing face."""
    left, right, _ = _edges(dirs, pl.n, pl.h, pl.v)
    b = pl.bottom_v()
    return (_h_at(left, b) + _h_at(right, b)) / 2


def _seated(junction: Vec, u: Vec, up: Vec, pl: _Plane) -> bool:
    """Whether an arm's end (ARM_W along the plane, t along n, off the branch's axis by the plane's offset) lies
    inside its socket base's face (the branch's section and SOCKET_WALL more each side, at its own roll)."""
    n = pl.n
    off = tr.sub(pl.origin, junction)
    a, across = tr.unit(tr.cross(n, u)), tr.unit(tr.cross(up, u))
    half_w, half_d = geom.W / 2 + SOCKET_WALL, geom.H / 2 + SOCKET_WALL
    for i, j in geom.CORNER_SIGNS:
        c = tr.add(off, tr.add(tr.scale(a, i * ARM_W / 2), tr.scale(n, j * pl.t / 2)))
        if abs(tr.dot(c, across)) > half_w or abs(tr.dot(c, up)) > half_d:
            return False
    return True


def _arm_specs(pl: _Plane, u: Vec, arm: _Arm, s: float) -> list[Spec]:
    """An arm from its cut end on the body to s along its line (where its socket starts), and its wedge."""
    bar = geom.Bar(tr.add(pl.origin, tr.scale(u, arm.s_lo)), tr.add(pl.origin, tr.scale(u, s)), ARM_W, pl.t, pl.n)
    return [bar] + ([arm.wedge] if arm.wedge is not None else [])


Keep = list[tuple[object, float]]   # seoul_roof_checks.Solid and the least distance any arm or socket keeps from it


def solids(specs: Sequence[Spec]) -> list[object]:
    """The specs as seoul_roof_checks.Solid (their rows' corners)."""
    import seoul_roof_checks as rc  # loaded here: the roof's checks import the forks' family names

    w = rows.RowWriter()
    model = w.model("Probe")
    out = []
    for spec in specs:
        i = geom.write(w, spec, finish=ends.PROBE_FINISH, meta=0, flags="", model=model)
        out.append(rc.solid_of(w.part(i), "Probe", i))
    return out


def clear_of(specs: Sequence[Spec], keep: Keep) -> bool:
    """Whether every spec keeps its distance from every kept solid."""
    if not keep:
        return True
    import seoul_roof_checks as rc

    for a in solids(specs):
        for b, need in keep:
            if rc.box_gap(a.box, b.box) < need and rc.convex_distance(a, b) < need:  # type: ignore[attr-defined]
                return False
    return True


def _groups(junction: Vec, dirs: Sequence[Vec], ups: Sequence[Vec], pl: _Plane, arms: Sequence[_Arm],
            fixed: list[Spec], s: float) -> list[list[Spec]]:
    """The fixed parts, then per branch its arm (to s), its socket from s and a stub of the branch past it."""
    out = [fixed]
    for u, up, arm in zip(dirs, ups, arms):
        start = tr.add(junction, tr.scale(u, s))
        mouth = socket_end(start, u)
        group = _arm_specs(pl, u, arm, s) + socket(start, u, up)
        group.append(geom.Bar(mouth, tr.add(mouth, tr.scale(u, ends.STUB)), geom.W, geom.H, up))
        out.append(group)
    return out


def _fit(junction: Vec, dirs: Sequence[Vec], ups: Sequence[Vec], pl: _Plane, arms: Sequence[_Arm],
         fixed: list[Spec], keep: Keep) -> float:
    """The least distance along the axes at which every socket starts clear (the module docstring)."""
    lo = max(a.s_lo for a in arms) + tr.MIN_LEG
    hi = ends.FIT_MAX

    def clear(at: float) -> bool:
        groups = _groups(junction, dirs, ups, pl, arms, fixed, at)
        if not ends.apart(groups, TOUCH):
            return False
        return clear_of([x for g in groups[1:] for x in g[:-1]], keep)   # the branch stubs are oak, not the shoe's

    if not clear(hi):
        raise ValueError("seoul_stadium_wall_forks_knuckle: the sockets at %r still meet %.1f along their axes"
                         % (junction, hi))
    if clear(lo):
        return lo
    for _ in range(ends.FIT_STEPS):
        mid = (lo + hi) / 2
        lo, hi = (lo, mid) if clear(mid) else (mid, hi)
    return hi


class Knuckle(NamedTuple):
    ends: list[Vec]              # each branch's end face centre (in its socket), in dirs' order
    sockets: list[list[Spec]]    # each branch's socket: its base first, then its four cheeks
    knuckle: list[Spec]          # the body, its wedges, each arm and its wedge
    housing: Optional[geom.Box]
    plane: tuple[Vec, Vec, Vec]  # the knuckle plane's n, h, v
    t: float                     # the slab's thickness


def _assemble(junction: Vec, dirs: Sequence[Vec], ups: Sequence[Vec], pl: _Plane, arms: Sequence[_Arm],
              body: list[Spec], housing: Optional[geom.Box], s: float) -> Knuckle:
    knuckle = list(body)
    sockets, ends_ = [], []
    for u, up, arm in zip(dirs, ups, arms):
        knuckle += _arm_specs(pl, u, arm, s)
        start = tr.add(junction, tr.scale(u, s))
        sockets.append(socket(start, u, up))
        ends_.append(socket_end(start, u))
    return Knuckle(ends_, sockets, knuckle, housing, (pl.n, pl.h, pl.v), pl.t)


# --- the foot ---------------------------------------------------------------------------------------------------------
def _box(junction: Vec, radial: Vec2, r: tuple[float, float], a: tuple[float, float], z: tuple[float, float]) -> Spec:
    rad3, left3 = (radial[0], radial[1], 0.0), (-radial[1], radial[0], 0.0)
    c = tr.add(junction, tr.add(tr.scale(rad3, (r[0] + r[1]) / 2), tr.scale(left3, (a[0] + a[1]) / 2)))
    return geom.Box((c[0], c[1], (z[0] + z[1]) / 2), rad3, UP, r[1] - r[0], a[1] - a[0], z[1] - z[0])


def _keep_out(junction: Vec, radial: Vec2, plate: Plate, ground: Ground) -> list[Spec]:
    """What the sockets and arms keep above round the plate, KEEP_REACH out each way along the ring: the ring beam's
    top with its cap (its raised tiles' top, CAP_TOP over the junction), and from the pier's inner face out, the pier's
    head (and an arrival pier's tie) to the ring beam's top."""
    far = KEEP_REACH
    jz = junction[2]
    cap, head = (jz + CAP_TOP - KEEP_DEPTH, jz + CAP_TOP), (jz - KEEP_DEPTH, jz)
    band = (ground.ring0, ground.ring1)
    out = [_box(junction, radial, band, (-far, -plate.half), cap), _box(junction, radial, band, (plate.half, far), cap)]
    for r in ((ground.ring0, plate.dr0), (plate.dr1, ground.ring1)):
        if r[1] - r[0] > tr.MIN_LEG:
            out.append(_box(junction, radial, r, (-plate.half, plate.half), cap))
    out.append(_box(junction, radial, (ground.pier0, far), (-ground.pier_half, ground.pier_half), head))
    return out


def boxed(cap: geom.Cap, x: Vec2) -> geom.Box:
    """A cap's bounding box, its sides along the plan direction x (the solids test leaves cylinders out)."""
    return geom.Box(cap.c, (x[0], x[1], 0.0), cap.axis, cap.d, cap.d, cap.h)


def footprint(specs: Sequence[Spec]) -> list[Vec]:
    return ends._corners(specs)


def _plate(junction: Vec, radial: Vec2, plate: Plate) -> tuple[geom.Box, list[geom.Cap]]:
    """The plate from the junction's height up BASE_T, and its four caps one diameter in from its sides."""
    rad3, left3 = (radial[0], radial[1], 0.0), (-radial[1], radial[0], 0.0)
    mid = (plate.dr0 + plate.dr1) / 2
    c = tr.add(junction, (radial[0] * mid, radial[1] * mid, BASE_T / 2))
    base = geom.Box(c, rad3, UP, plate.dr1 - plate.dr0, 2 * plate.half, BASE_T)
    caps = []
    for i, j in geom.CORNER_SIGNS:
        r = mid + i * ((plate.dr1 - plate.dr0) / 2 - BOLT_D)
        a = j * (plate.half - BOLT_D)
        p = tr.add(junction, tr.add(tr.scale(rad3, r), tr.scale(left3, a)))
        caps.append(geom.Cap(tr.add(p, (0.0, 0.0, BASE_T + BOLT_H / 2)), UP, BOLT_D, BOLT_H))
    return base, caps


def inside(points: Sequence[Vec], junction: Vec, radial: Vec2, plate: Plate) -> float:
    """How far the points stand outside the plate in plan (0 when inside)."""
    worst = 0.0
    for p in points:
        d = (p[0] - junction[0], p[1] - junction[1])
        r = d[0] * radial[0] + d[1] * radial[1]
        a = -d[0] * radial[1] + d[1] * radial[0]
        worst = max(worst, plate.dr0 - r, r - plate.dr1, abs(a) - plate.half)
    return worst


def foot(junction: Vec, radial: Vec2, dirs: Sequence[Vec], ups: Sequence[Vec], plate: Plate, ground: Ground) -> Foot:
    pl = plane_at(junction, dirs, ups, tr.add(junction, (0.0, 0.0, BASE_T)), KNUCKLE_T)
    arms, body = _shape(pl, dirs, True, FOOT_W)
    housing = _housing(pl)
    top = junction[2] + BASE_T
    bottom = [q for q in footprint(body) if abs(q[2] - top) <= tr.MIN_LEG]
    base, caps = _plate(junction, radial, plate)
    out = inside(bottom, junction, radial, plate)
    if out > 0.0:
        raise ValueError("seoul_stadium_wall_forks_knuckle: the knuckle at %r stands %.3f past its plate"
                         % (junction, out))
    boxes = [boxed(c, radial) for c in caps]
    if not ends.apart([body, [housing], boxes], TOUCH):
        raise ValueError("seoul_stadium_wall_forks_knuckle: the knuckle, its housing and its plate's bolt caps meet "
                         "at %r" % (junction,))
    for u, up in zip(dirs, ups):
        if not _seated(junction, u, up, pl):
            raise ValueError("seoul_stadium_wall_forks_knuckle: an arm along %r leaves its socket's base" % (u,))
    fixed = body + [base, housing] + boxes + _keep_out(junction, radial, plate, ground)
    k = _assemble(junction, dirs, ups, pl, arms, body, housing,
                  _fit(junction, dirs, ups, pl, arms, fixed, []))
    return Foot(k.ends, k.sockets, k.knuckle, base, caps, housing, k.plane)


# --- the top (the same knuckle, upside down: hung from the shoe's level bottom) -----------------------------------------
def _flip(p: Sequence[float]) -> Vec:
    return (p[0], p[1], -p[2])


def flip_spec(spec: Spec) -> Spec:
    """A part spec mirrored through the level plane z = 0 (a box, member or wedge stays the same shape)."""
    if isinstance(spec, geom.Bar):
        return geom.Bar(_flip(spec.p0), _flip(spec.p1), spec.w, spec.d, _flip(spec.up))
    if isinstance(spec, geom.Tri):
        return geom.Tri(_flip(spec.corner), _flip(spec.a), _flip(spec.b), spec.thick)
    if isinstance(spec, geom.Box):
        return geom.Box(_flip(spec.c), _flip(spec.x), _flip(spec.y), spec.sx, spec.sy, spec.sz)
    if isinstance(spec, geom.Cap):
        return geom.Cap(_flip(spec.c), _flip(spec.axis), spec.d, spec.h)
    raise TypeError("seoul_stadium_wall_forks_knuckle.flip_spec: not a part spec: %r" % (spec,))


def _flip_keep(keep: Keep) -> Keep:
    import seoul_roof_checks as rc

    out: Keep = []
    for s, need in keep:
        pts = tuple(_flip(p) for p in s.points)  # type: ignore[attr-defined]
        box = (s.box[0], s.box[1], -s.box[5], s.box[3], s.box[4], -s.box[2])  # type: ignore[attr-defined]
        out.append((rc.Solid(s.shape, s.owner, s.index, pts, box), need))  # type: ignore[attr-defined]
    return out


def top(landing: Vec, dirs: Sequence[Vec], ups: Sequence[Vec], anchor: Vec, along: Vec2, fixed: Sequence[Spec],
        keep: Keep, past: Callable[[Sequence[Vec]], float]) -> Knuckle:
    """The knuckle hung from a shoe's level bottom down to a socket on each branch's axis below the landing (dirs foot
    to top), each socket at least its keep distance from every kept solid (the edge beam's rows, its light line, fills
    and housings, the space in front of its lit faces). anchor: on the shoe's bottom, across at the middle of the cheek
    it hangs from; its foot slides from there along the level plan direction along (the cheek's run) to stand where
    the arms' outer edges meet the bottom. past(points) says how far the knuckle's corners on the shoe's bottom stand
    off the cheek. The slab is KNUCKLE_T thick where it fits, else each of TOP_THINNER in turn, its foot each of
    TOP_FEET long in turn."""
    j, a = _flip(landing), _flip(anchor)
    down = [_flip(tr.scale(u, -1.0)) for u in dirs]
    ups_f = [_flip(up) for up in ups]
    fixed_f = [flip_spec(x) for x in fixed]
    keep_f = _flip_keep(keep)
    why = []
    for t in (KNUCKLE_T,) + TOP_THINNER:
        for foot_w in TOP_FEET:
            try:
                k = _top_at(j, a, along, down, ups_f, t, foot_w, fixed_f, keep_f, past)
            except ValueError as e:
                why.append(str(e))
                continue
            n, h, v = k.plane
            return Knuckle([_flip(e) for e in k.ends], [[flip_spec(x) for x in g] for g in k.sockets],
                           [flip_spec(x) for x in k.knuckle], None, (_flip(n), _flip(h), _flip(v)), k.t)
    raise ValueError("seoul_stadium_wall_forks_knuckle: no knuckle fits under the shoe at %r (%s)"
                     % (landing, "; ".join(why)))


def _slide(j: Vec, a: Vec, along: Vec2, dirs: Sequence[Vec], ups: Sequence[Vec], t: float) -> _Plane:
    """The knuckle plane once the anchor has slid along the level direction along until the foot's middle stands
    where the arms' outer edges meet the bearing face (_foot_centre). The plane, its anchor and that middle all move
    linearly with the slide, so one secant step from two trial slides lands it."""
    d = (along[0], along[1], 0.0)

    def miss(s: float) -> float:
        pl = plane_at(j, dirs, ups, tr.add(a, tr.scale(d, s)), t)
        return _foot_centre(pl, dirs) - pl.face_h

    m0 = miss(0.0)
    m1 = miss(1.0)
    if abs(m1 - m0) < tr.UNIT_EPS:
        raise ValueError("the cheek runs square to the knuckle plane at %.2f thick" % t)
    s = m0 / (m0 - m1)
    if abs(miss(s)) > TOUCH:
        raise ValueError("its foot doesn't settle along the cheek at %.2f thick" % t)
    return plane_at(j, dirs, ups, tr.add(a, tr.scale(d, s)), t)


def _top_at(j: Vec, a: Vec, along: Vec2, down: Sequence[Vec], ups: Sequence[Vec], t: float, foot_w: float,
            fixed: list[Spec], keep: Keep, past: Callable[[Sequence[Vec]], float]) -> Knuckle:
    """top() in the mirrored frame at one thickness and foot length."""
    pl = _slide(j, a, along, down, ups, t)
    arms, body = _shape(pl, down, False, foot_w)
    face = [_flip(q) for q in footprint(body) if abs(q[2] - a[2]) <= tr.MIN_LEG]
    off = past(face)
    if off > 0.0:
        raise ValueError("its foot stands %.3f off the cheek at %.2f thick, %.2f long" % (off, t, foot_w))
    if not clear_of(body, keep):
        raise ValueError("its body comes within its keep distance of the roof's rows at %.2f thick" % t)
    if not ends.apart([body, fixed], TOUCH):
        raise ValueError("its body meets the shoe or its caps at %.2f thick, %.2f long" % (t, foot_w))
    for u, up in zip(down, ups):
        if not _seated(j, u, up, pl):
            raise ValueError("an arm leaves its socket's base at %.2f thick" % t)
    s = _fit(j, down, ups, pl, arms, body + fixed, keep)
    return _assemble(j, down, ups, pl, arms, body, None, s)
