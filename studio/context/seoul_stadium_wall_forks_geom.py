"""The stadium wall's forks, the pure layout (brief 56 items 3, 14, 42 and 45; w1's contract,
docs/detail-notes/56-stadium-walls/contract.md): where each branch runs and how each crossing pair meets. No ctx: the
plan frame, the mouths' edge beams and the pier bearings are passed in. Plan studs, z above the street, bearings in
archive degrees (counter-clockwise from archive +x).
The suite: python3 studio/context/tests/seoul_stadium_wall_forks_geom_test.py

The layout (survey section 2's method):
- A mouth's edge beam is its axis polyline from end face to end face: the end face, the first oak length's start,
  every station (the lengths bridged across the reveals), the last length's end and the far end face
  (seoul_roof_edges.Mouth). An end face is the end plate's outer face; at a meeting end (the arrival mouth's, where it
  runs on into its return: a springer and no plate) it is the springer's level end, so nothing of the forks stands
  under the reveal, the station's core or the return beam past it. A bearing lies under the beam when it falls
  between the end faces' bearings.
- A fork stands on every pier bearing under a beam. Its foot is on the ring beam's centre line at its top on the
  pier's bearing. It has a branch toward each neighbouring pier, one pitch along each way. A branch lands on the edge
  beam's underside where the radial at the neighbour's bearing meets the beam's axis (EDGE_H / 2 down along the
  member's up; square under the end plate on the springing segments): the point the roof's edge module centres the
  shoe on and slides its uplight housings clear of (seoul_roof_edge_slides.crossings, read square to the axis). A
  branch whose landing bearing falls past the beam's end faces is not built (skipped, with its reason).
- The two branches between a pair of piers cross. The branch rising toward the larger bearing (counter-clockwise, the
  roof's first family) runs through; the other (clockwise) stops on the through branch's side faces in two pieces,
  each closed by an oak fill wedge (the roof's crossing). Both lie with their depth along the pair's common normal
  (the cross product of their directions, turned outward), their width in the lattice's plane, as the roof's ribs lie
  in its shell: the crossing is exact at any skew between their axes.
- The node at a crossing (the roof's node at BRANCH_SCALE): a bronze plate on the lattice's outer and inner faces,
  square, along the through branch, NODE_T thick, COPLANAR_SET off the proudest branch face; four brass bolt caps at
  its corners and the two branches' oak through-tenon ends on each plate. Where the two branches' faces stand apart by
  more than NODE_T on a side (item 45's skew pairs), a packed bronze plate fills between the plate and the recessed
  branch, inside the plate's outline: over the through branch's band, or beside it over the stopped branch's ends.

API
    Frame(root, turn): plan_dir(frame, deg) -> the plan unit vector at an archive bearing; bearing_of(frame, p).
    beam_of(mouth, key) -> Beam: a seoul_roof_edges.Mouth's axis, stations, end faces and spring undersides;
        end_face(end) -> where the beam's rows stop at one of its ends.
    branches(frame, beams, bearings, foot_r, foot_z, pitch) -> (list[Branch], list[Skipped])
    pairs(frame, branches) -> list[Pair]: each crossing pair (through, stopped), its normal, closest points and gap.
    up_of(branches, pairs) -> list[Vec]: each branch's depth axis (its pair's normal; an unpaired branch's level
        roll-0 up, which no current mouth has).
    crossing(frame, pair, branches) -> Crossing: the stopped branch's cut ends and fills, the node's plates, packs,
        bolt caps and tenon ends, as part specs (Bar, Tri, Box, Cap).
    level_up(u) -> Vec: a roll-0 member's up along u (seoul_rows.member's).
The part specs are written by seoul_stadium_wall_forks_rows.write; seoul_stadium_wall_forks_ends fits the ends.
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple, Optional, Sequence

import seoul_roof_dims as rdims
import seoul_roof_edges as redges
import seoul_roof_geom as rgeom
import seoul_roof_ribs_layout as ribs_layout
import seoul_stadium_checks as sc
import seoul_stadium_wall_dims as wd
import seoul_towers_rows as tr

Vec = tuple[float, float, float]
Vec2 = tuple[float, float]

# --- this module's values ---------------------------------------------------------------------------------------------
W, H = wd.BRANCH_SECTION                                   # item 45: 2.4 across the lattice, 4.8 deep
SCALE = wd.BRANCH_SCALE                                    # the node's parts follow the branch: the roof's at 1.5
NODE_SIDE = rdims.NODE_W * SCALE                           # the node plate's side
NODE_T = rdims.NODE_T * SCALE                              # its thickness
BOLT_D, BOLT_H = rdims.BOLT_CAP_D * SCALE, rdims.BOLT_CAP_H * SCALE
BOLT_AT = NODE_SIDE / 2 - BOLT_D                           # a cap's centre one diameter in from the plate's sides
TENON_W = W * ribs_layout.NODE_TENON_SHARE                 # a through-tenon end, square, as the roof's
TENON_AT = NODE_SIDE * ribs_layout.NODE_TENON_AT           # from the crossing along its branch
TENON_PROUD = rdims.TENON_PROUD * SCALE
PACK_MIN = NODE_T          # item 45: a branch face this far or more behind the plate gets a packed plate
COPLANAR_SET = sc.kit_detail("COPLANAR_SET")
CORNER_SIGNS = ribs_layout.CORNER_SIGNS
UP: Vec = (0.0, 0.0, 1.0)
FULL_TURN = 360.0
PARALLEL = 1e-9            # a cross product shorter than this: the two branches run parallel (no crossing)


# --- the frame --------------------------------------------------------------------------------------------------------
class Frame(NamedTuple):
    root: Vec2      # the stadium's centre, plan
    turn: float     # radians: the plan angle of archive bearing 0


def plan_dir(fr: Frame, deg: float) -> Vec2:
    a = math.radians(deg) + fr.turn
    return (math.cos(a), math.sin(a))


def bearing_of(fr: Frame, p: Sequence[float]) -> float:
    return (math.degrees(math.atan2(p[1] - fr.root[1], p[0] - fr.root[0]) - fr.turn)) % FULL_TURN


def wrap(deg: float) -> float:
    """deg in (-180, 180]."""
    d = math.fmod(deg, FULL_TURN)
    if d > FULL_TURN / 2:
        d -= FULL_TURN
    elif d <= -FULL_TURN / 2:
        d += FULL_TURN
    return d


def level_up(u: Vec) -> Vec:
    """A roll-0 member's up along u: square to u in u's vertical plane (seoul_rows.member's)."""
    rho = math.hypot(u[0], u[1])
    return (-u[2] * u[0] / rho, -u[2] * u[1] / rho, rho)


# --- the part specs ---------------------------------------------------------------------------------------------------
class Bar(NamedTuple):
    """A member from p0 to p1, w across and d deep, its depth along up (seoul_towers_rows.member)."""
    p0: Vec
    p1: Vec
    w: float
    d: float
    up: Vec


class Tri(NamedTuple):
    """A right-triangle prism, the right angle at corner, legs to a and b, thick centred on their plane."""
    corner: Vec
    a: Vec
    b: Vec
    thick: float


class Box(NamedTuple):
    """A box: centre c, local X along x (sx long), local Y along y (sz), sy across."""
    c: Vec
    x: Vec
    y: Vec
    sx: float
    sy: float
    sz: float


class Cap(NamedTuple):
    """A cylinder (a bolt cap): centre c, its axis along axis, d across, h long."""
    c: Vec
    axis: Vec
    d: float
    h: float


def write(w: Any, spec: object, *, finish: str, meta: int, flags: str, model: int) -> int:
    """One part spec as a row through w (a seoul_rows.RowWriter); returns its Parts index."""
    kw = {"finish": finish, "meta": meta, "flags": flags, "model": model}
    if isinstance(spec, Bar):
        return tr.member(w, spec.p0, spec.p1, spec.w, spec.d, up=spec.up, **kw)
    if isinstance(spec, Tri):
        return tr.right_triangle(w, spec.corner, spec.a, spec.b, spec.thick, **kw)
    if isinstance(spec, Box):
        yaw, pitch, roll = tr.angles(spec.x, spec.y)
        return w.box(spec.c[0], spec.c[1], spec.c[2], spec.sx, spec.sy, spec.sz, yaw, pitch, roll, **kw)
    if isinstance(spec, Cap):
        yaw, pitch, roll = tr.angles(spec.axis, _square_to(spec.axis))
        return w.cyl(spec.c[0], spec.c[1], spec.c[2], spec.h, spec.d, spec.d, yaw, pitch, roll, **kw)
    raise TypeError("seoul_stadium_wall_forks_geom.write: not a part spec: %r" % (spec,))


def _square_to(u: Vec) -> Vec:
    """Any unit vector square to u."""
    other = UP if abs(u[2]) < 0.9 else (1.0, 0.0, 0.0)
    return tr.unit(tr.cross(u, other))


# --- the beams --------------------------------------------------------------------------------------------------------
class Beam(NamedTuple):
    key: str                      # the mouth's two tower keys (seoul_roof_edges.MODEL_MOUTH's)
    axis: list[Vec]               # end face, first oak start, stations, last oak end, far end face
    faces: tuple[Vec, Vec]        # the end faces' centres (end_face)
    stations: list[Vec]
    lengths: list[tuple[Vec, Vec]]
    spring_from: tuple[Vec, Vec]        # each end plate's inner bottom edge's middle: the springer's underside starts
    spring_to: tuple[Vec, Vec]          # where each springing length's underside starts (its end's bottom corner)


class Landing(NamedTuple):
    point: Vec       # on the beam's underside
    on_axis: Vec     # where the radial meets the beam's axis
    seg: int         # the axis segment it lies under (0 and the last: the springing segments)


def end_face(e: Any) -> Vec:
    """Where the beam's own rows stop at an end (a seoul_roof_edges.EndFrame), at its axis height: the end plate's
    outer face; at a meeting end (ROLE_MEET, no plate) the springer's level end, the middle of its level wedge's
    vertical leg (from its top corner u down to its foot f), a reveal short of the station the return runs on from."""
    if e.role != redges.ROLE_MEET:
        return e.face
    top, foot = e.wedges[0].u, e.wedges[0].f
    return tr.scale(tr.add(top, foot), 0.5)


def beam_of(mouth: Any, key: str) -> Beam:
    ends, lengths, joints = mouth.ends, mouth.lengths, mouth.joints
    faces = (end_face(ends[0]), end_face(ends[1]))
    axis = [faces[0], lengths[0][0]] + [j.at for j in joints] + [lengths[-1][1], faces[1]]
    return Beam(key, axis, faces, [j.at for j in joints], list(lengths),
                (ends[0].wedges[0].f, ends[1].wedges[0].f), (ends[0].wedges[1].f, ends[1].wedges[1].f))


def end_bearings(fr: Frame, beam: Beam) -> tuple[float, float]:
    return bearing_of(fr, beam.faces[0]), bearing_of(fr, beam.faces[1])


def covers(fr: Frame, beam: Beam, deg: float) -> bool:
    e0, e1 = end_bearings(fr, beam)
    return 0.0 < (deg - e0) % FULL_TURN < (e1 - e0) % FULL_TURN


def under(fr: Frame, beam: Beam, deg: float) -> Optional[Landing]:
    """Where the radial at deg meets the beam's axis, on the beam's underside."""
    d = plan_dir(fr, deg)
    for i, (a, b) in enumerate(zip(beam.axis, beam.axis[1:])):
        hit = rgeom.ray_hit(fr.root, d, a[:2], b[:2])
        if hit is None or hit[0] <= 0:
            continue
        p = tr.add(a, tr.scale(tr.sub(b, a), hit[1]))
        spring = i == 0 or i == len(beam.axis) - 2
        up = UP if spring else level_up(tr.unit(tr.sub(b, a)))
        return Landing(tr.sub(p, tr.scale(up, rdims.EDGE_H / 2)), p, i)
    return None


# --- the branches -----------------------------------------------------------------------------------------------------
class Branch(NamedTuple):
    pier: float      # the foot's bearing
    to: float        # the landing's bearing (one pitch along)
    key: str         # its mouth
    foot: Vec
    land: Vec
    on_axis: Vec     # the landing's point on the beam's axis


class Skipped(NamedTuple):
    pier: float
    to: float
    key: str
    reason: str


def at(fr: Frame, deg: float, r: float, z: float) -> Vec:
    d = plan_dir(fr, deg)
    return (fr.root[0] + d[0] * r, fr.root[1] + d[1] * r, z)


def branches(fr: Frame, beams: Sequence[Beam], bearings: Sequence[float], foot_r: float, foot_z: float,
             pitch: float) -> tuple[list[Branch], list[Skipped]]:
    out: list[Branch] = []
    skipped: list[Skipped] = []
    for deg in bearings:
        beam = next((b for b in beams if covers(fr, b, deg)), None)
        if beam is None:
            continue
        foot = at(fr, deg, foot_r, foot_z)
        for side in (-1.0, 1.0):
            to = (deg + side * pitch) % FULL_TURN
            land = under(fr, beam, to) if covers(fr, beam, to) else None
            if land is None:
                skipped.append(Skipped(deg, to, beam.key, "its landing bearing falls past the beam's end faces"))
                continue
            out.append(Branch(deg, to, beam.key, foot, land.point, land.on_axis))
    return out, skipped


def direction(b: Branch) -> Vec:
    return tr.unit(tr.sub(b.land, b.foot))


def rises_ccw(b: Branch) -> bool:
    """Whether the branch rises toward the larger bearing (the through family)."""
    return wrap(b.to - b.pier) > 0


# --- the pairs --------------------------------------------------------------------------------------------------------
class Pair(NamedTuple):
    through: int     # index into branches: the counter-clockwise riser, continuous
    stopped: int     # the clockwise riser, in two pieces
    n: Vec           # the common normal, outward
    ct: Vec          # the through branch's axis point nearest the other's
    cs: Vec          # the stopped branch's
    gap: float       # their distance (along n)


def closest(p1: Vec, q1: Vec, p2: Vec, q2: Vec) -> tuple[Vec, Vec]:
    """The two lines' nearest points (they are not parallel)."""
    d1, d2, r = tr.sub(q1, p1), tr.sub(q2, p2), tr.sub(p1, p2)
    a, e, f = tr.dot(d1, d1), tr.dot(d2, d2), tr.dot(d2, r)
    c, b = tr.dot(d1, r), tr.dot(d1, d2)
    den = a * e - b * b
    s, t = (b * f - c * e) / den, (a * f - b * c) / den
    return tr.add(p1, tr.scale(d1, s)), tr.add(p2, tr.scale(d2, t))


def pairs(fr: Frame, bs: Sequence[Branch]) -> list[Pair]:
    index = {(b.key, round(b.pier, 6), round(b.to, 6)): i for i, b in enumerate(bs)}
    out = []
    for i, b in enumerate(bs):
        if not rises_ccw(b):
            continue
        j = index.get((b.key, round(b.to, 6), round(b.pier, 6)))
        if j is None:
            continue
        a, c = direction(b), direction(bs[j])
        n = tr.cross(a, c)
        if tr.length(n) < PARALLEL:
            continue
        ct, cs = closest(b.foot, b.land, bs[j].foot, bs[j].land)
        mid = tr.scale(tr.add(ct, cs), 0.5)
        radial = (mid[0] - fr.root[0], mid[1] - fr.root[1], 0.0)
        n = tr.unit(n)
        if tr.dot(n, radial) < 0:
            n = tr.scale(n, -1.0)
        out.append(Pair(i, j, n, ct, cs, abs(tr.dot(tr.sub(ct, cs), n))))
    return out


def up_of(bs: Sequence[Branch], ps: Sequence[Pair]) -> list[Vec]:
    ups = [level_up(direction(b)) for b in bs]
    for p in ps:
        ups[p.through] = p.n
        ups[p.stopped] = p.n
    return ups


# --- a crossing -------------------------------------------------------------------------------------------------------
class Cut(NamedTuple):
    """One of the stopped branch's pieces at the crossing: its end on the through branch's side face, and its fill."""
    end: Vec          # the piece's end centre (its leading corner on the face)
    fill: Tri


class Crossing(NamedTuple):
    low: Cut          # the stopped branch's foot-side piece
    high: Cut         # its top-side piece
    plates: list[Box]
    packs: list[Box]
    caps: list[Cap]
    tenons: list[Box]
    centre: Vec       # the crossing's centre (between the two axes)


def _cut(start: Vec, toward: Vec, ct: Vec, across_t: Vec, across_s: Vec) -> Cut:
    """The stopped branch from start toward its crossing point `toward`, stopped on the through branch's side face
    facing start: its leading corner on the face, an oak fill wedge (H thick along the normal) closing the rest."""
    side = 1.0 if tr.dot(tr.sub(start, ct), across_t) > 0 else -1.0
    d = tr.unit(tr.sub(toward, start))
    rate = -side * tr.dot(across_t, d)                 # the approach per stud along the branch (positive)
    offs = [tr.scale(across_s, k * W / 2) for k in (-1.0, 1.0)]
    dist = [(side * tr.dot(across_t, tr.sub(tr.add(start, o), ct)) - W / 2) / rate for o in offs]
    lead = 0 if dist[0] <= dist[1] else 1
    lag = 1 - lead
    end = tr.add(start, tr.scale(d, dist[lead]))
    corner = tr.add(end, offs[lag])
    far = tr.add(start, tr.add(tr.scale(d, dist[lag]), offs[lag]))
    return Cut(end, Tri(corner, tr.add(end, offs[lead]), far, H))


def crossing(pair: Pair, bs: Sequence[Branch]) -> Crossing:
    t, s = bs[pair.through], bs[pair.stopped]
    a, b, n = direction(t), direction(s), pair.n
    across_t = tr.unit(tr.cross(n, a))
    across_s = tr.unit(tr.cross(n, b))
    low = _cut(s.foot, pair.cs, pair.ct, across_t, across_s)
    high = _cut(s.land, pair.cs, pair.ct, across_t, across_s)
    centre = tr.scale(tr.add(pair.ct, pair.cs), 0.5)
    plates, packs, caps, tenons = [], [], [], []
    for side in (1.0, -1.0):
        nn = tr.scale(n, side)
        face_t = tr.dot(tr.sub(pair.ct, centre), nn) + H / 2      # the through branch's face on this side
        face_s = tr.dot(tr.sub(pair.cs, centre), nn) + H / 2
        inner = max(face_t, face_s) + COPLANAR_SET
        mid = tr.add(centre, tr.scale(nn, inner + NODE_T / 2))
        plates.append(Box(mid, a, nn, NODE_SIDE, NODE_SIDE, NODE_T))
        packs += _packs(centre, a, across_t, nn, face_t, face_s, inner)
        outer = inner + NODE_T
        for i, j in CORNER_SIGNS:
            c = tr.add(centre, tr.add(tr.scale(nn, outer + BOLT_H / 2),
                                      tr.add(tr.scale(a, i * BOLT_AT), tr.scale(across_t, j * BOLT_AT))))
            caps.append(Cap(c, nn, BOLT_D, BOLT_H))
        for along, k in ((a, -1.0), (b, 1.0)):
            c = tr.add(centre, tr.add(tr.scale(nn, outer + TENON_PROUD / 2), tr.scale(along, k * TENON_AT)))
            tenons.append(Box(c, along, nn, TENON_W, TENON_W, TENON_PROUD))
    return Crossing(low, high, plates, packs, caps, tenons, centre)


def _packs(centre: Vec, a: Vec, across: Vec, nn: Vec, face_t: float, face_s: float, inner: float) -> list[Box]:
    """The packed plates on one side: between the plate's inner face and a branch face more than PACK_MIN behind it."""
    out = []
    if inner - face_t > PACK_MIN + COPLANAR_SET:
        mid = tr.add(centre, tr.scale(nn, (face_t + inner) / 2))
        out.append(Box(mid, a, nn, NODE_SIDE, W, inner - face_t))
    if inner - face_s > PACK_MIN + COPLANAR_SET:
        wide = NODE_SIDE / 2 - W / 2
        for k in (-1.0, 1.0):
            mid = tr.add(centre, tr.add(tr.scale(nn, (face_s + inner) / 2), tr.scale(across, k * (W / 2 + wide / 2))))
            out.append(Box(mid, a, nn, NODE_SIDE, wide, inner - face_s))
    return out
