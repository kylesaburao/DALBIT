"""The stadium roof's ribs module (brief 42 answers 121 and 130; b1's section `Roof`), run by seoul_roof.section in
seoul_roof.MODULES' order: the oak lattice under the shell's deck line S.
The suite: python3 studio/context/tests/seoul_roof_ribs_test.py

What it builds (plan studs, z above the street; every size from seoul_roof_dims, Kit.Detail or named below)
- Ribs: both pencil families of each lobe (seoul_roof_geom.ribs, mouths sampled dims.EDGE_SAMPLES), each rib a run of
  straight oak pieces dims.RIB_W across and dims.RIB_H deep whose top centre runs on S between stations: its ends,
  every crossing it runs through, and more wherever a piece's chord would sag more than RIB_SAG_SHARE of dims.DECK_T
  under S, so the lattice reads curved. A piece's up is S's normal at its middle squared to its chord, so its top lies
  tangent to S. Where two pieces of one rib meet at a station their top centres share the station's point on S; where
  the rib turns, both ends draw back by the inner corner's depth times the tangent of half the turn, so their inner
  corners meet and nothing overlaps.
- Crossings: the lobe's first family (FIRST, fanning from the lobe's first tower) runs through; a second family rib
  stops wherever its section meets a first family rib's (at a crossing, or where the two only come close), at that
  rib's side faces (its pieces' side planes), each piece ending where its first corner meets the face. An oak wedge
  fills the triangle between a piece's square end and the face it meets, unless it meets it under FILL_MIN_DEG.
- Nodes: under each crossing inside both ribs' runs a dark bronze steel plate (dims.NODE_W square, dims.NODE_T thick,
  square to S's normal there, along the first family's rib), its top COPLANAR_SET under the lowest rib underside over
  its corners, dims.NODE_BOLTS brass bolt caps on its underside at its corners (centres one cap's diameter in from its
  sides), and the two ribs' through-tenon ends (oak, NODE_TENON_SHARE of the rib's width square) standing
  dims.TENON_PROUD proud of its underside: the first family's NODE_TENON_AT of the plate's side back along its rib, the
  second's as far forward along its own.
- Boundary ends: a rib ends flush on the inner face of the member it meets (its first corner on it, the wedge filling
  to the face), never into it (the spines' and edges' rule, b1 2026-11-03: no part crosses into their oak), so the
  through-tenon ends show only at the nodes. A rib whose section reaches into a spine it runs beside ends at that
  spine's face; every end stays HUB_CLEAR off the root (the plane square to the root's ray, tangent to that circle).
- Conflicts (the resolve pass over the parts' volumes and faces, the members' stand-ins included): a node whose plate
  would meet a member or another part is left out (its ribs still cut at the crossing); a fill that would meet another
  part or lie in one plane with one is left out; failing those, the shorter of two meeting rib pieces. Each is counted
  and printed (WARN).
The members' faces come from the shell and dims alone (members are plumb, as RowWriter.member builds them): a spine is
  its section's w wide about tower i's spine line (the ray at its spine angle from the root); a mouth's edge beam lies
  dims.EDGE_W inside its edge line (Shell.mouth at dims.EDGE_SAMPLES, chord by chord); a tower edge member
  dims.TOWER_EDGE_W inside the tower edge chain (Shell.tower_edge).

Models: LatticeNN (MODEL_LATTICE, Atomic, parent 0), filled in build order (lobe by lobe: the first family's ribs, the
second's, then the nodes) with at most seoul_plan.CHUNK parts each. Meta: source id RIB_ID (lobe, family, rib index)
for a rib's pieces and fills, NODE_ID (lobe, node number in crossings' order) for a node's parts; group GROUP,
components C_*, placement the model's name. Ribs, fills and plates are structural (locked); bolt caps and tenon ends
are decor.

API (seoul_roof's module contract)
    build(w, shell, dims, curves=None) -> None: writes the lattice through w. curves: seoul_roof.spine_curves' records
        (each spine's section, in the shell's order). Without them nothing is written and a PENDING line is printed:
        the ribs' ends at the spines need each spine's width.
    checks(ctx, tables, shell, dims) -> [(passed, message)]: on the lattice built with the spine sections of
        seoul_roof.spine_curves_of(seoul_roof.inputs(ctx)): every piece's ends meet their station, rib face or member
        face within JOINT_TOL; every plate square to S's normal at its crossing and on its line under the ribs; no
        coplanar overlap and no interpenetration among the lattice's parts; no rib, fill or plate inside a member's
        volume (stand-ins from the same faces); every model at most seoul_plan.CHUNK parts; the part
        count by kind (INFO). `tables` is not read.
    lattice(shell, dims, spines) -> Lattice: the pure layout (parts, joints, nodes, counts, the members' stand-ins)
        build writes and checks read; spines each seat's (w, h). sections(curves) -> those from spine_curves' records.
    angles(ex, ey) -> (yaw, pitch, roll): the row transform's angles for a part's local +X and +Y; part_row(part).
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple, Optional, Sequence

import seoul_roof_geom as geom
import seoul_rows as rows
import seoul_stadium_checks as sc

Vec = tuple[float, float, float]
Check = tuple[bool, str]
Owner = tuple[str, int, int]              # (component, lobe, the rib's or node's number in its lobe's order)

# --- names ---------------------------------------------------------------------------------------------------------
MODEL_LATTICE = "Lattice%02d"
GROUP = "roof"
RIB_ID = "house.roof.rib.%d.%d.%03d"      # lobe, family (FIRST or SECOND), rib index
NODE_ID = "house.roof.node.%d.%04d"       # lobe, node number from 1
C_RIB, C_FILL = "rib", "rib_fill"
C_PLATE, C_BOLT, C_NODE_TENON = "node_plate", "node_bolt", "node_tenon"
C_MEMBER = "member"                       # a member's stand-in box (the checks' only; never written)
FIRST, SECOND = 0, 1                      # a lobe's families: its first tower's, the next tower's
KIND_RIB = "rib"                          # a face that is a rib's side (beside geom's SPINE_KIND, MOUTH_KIND, ...)
KIND_HUB = "hub"                          # the crown hub's clearance round the root
PENDING, WARN = "PENDING", "WARN"
INFO = True                               # an INFO line passes (seoul_roof_fit's convention)
LOCKED, DECOR = rows.FLAG_STRUCTURAL, rows.FLAG_DECOR
# the counts' keys
N_RIBS, N_PIECES, N_FILLS = "ribs", "pieces", "fills"
N_NODES, N_NODE_PARTS = "nodes", "node parts"
N_NO_NODE, N_NO_FILL, N_SHORT, N_SKIPPED = (
    "nodes left out", "fills left out", "pieces under COPLANAR_SET left out",
    "crossings outside a rib's run")
N_UNRESOLVED = "conflicts left"
N_NO_PIECE = "rib pieces left out where they meet another"
N_GRAZE = "ends at a spine they pass"
N_HUB = "ends at the crown hub's clearance"
N_NO_STOP = "ends running toward none of their face's planes, left at their stations"

# --- sizes (each derived from dims or Kit; the shares are the design's proportions) ---------------------------------
RIB_SAG_SHARE = 0.5       # a piece's chord sags at most this share of the deck boards' thickness (dims.DECK_T) under S
NODE_TENON_SHARE = 0.25   # a node's tenon end is this share of the rib's width square: clear of the bolt caps at any
                          # crossing angle
NODE_TENON_AT = 0.25      # each node tenon end stands this share of the plate's side from the crossing along its rib
MAX_RESOLVE = 4           # rounds of the resolve pass
SAG_SPLIT_MAX = 64        # a station span splits into at most this many pieces (a guard)
SPINE_PASSES = 3          # refinements of where a rib's section clears a spine it passes (its tilt at that point)
FILL_MIN_DEG = 10.0       # a face met under this angle gets no fill: the rib runs into it (the wedge would reach past
                          # RIB_W / tan of it along the face)
HUB_CLEAR = 6.0           # PROVISIONAL (the spines module's message of 2026-11-03, until dims names it): every rib
                          # end stays this far off the root, outside the spines' crown hub
FAMILY_STRIDE = 1000      # an owner's number: family * FAMILY_STRIDE + rib index (over dims.FAN_MAX_RIBS)
CORNER_SIGNS = ((-1, -1), (1, -1), (1, 1), (-1, 1))   # a square's corners, CCW
NODE_TENONS = 2           # tenon ends per node: the two ribs'
PARALLEL = 1e-9           # a corner line this close to parallel with a face never meets it
FAMILIES = 2

JOINT_TOL = sc.kit_detail("JOINT_TOL")
COPLANAR_SET = sc.kit_detail("COPLANAR_SET")
PEN_TOL = sc.PENETRATION_TOL
NORMAL_DOT = sc.NORMAL_DOT

# box corner indices (seoul_rows.corners: 4 * (+X) + 2 * (+Y) + (+Z)): each end's four, and its top pair
END_CORNERS = {False: (0, 1, 2, 3), True: (4, 5, 6, 7)}
END_TOP = {False: (2, 3), True: (6, 7)}
TOP_CORNERS = (2, 3, 6, 7)
X_AXIS, Y_AXIS = (0, 4), (0, 2)           # corner pairs along local +X and local +Y


# --------------------------------------------------------------------------------------------- vectors
def _add(a: Vec, b: Vec) -> Vec:
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def _sub(a: Vec, b: Vec) -> Vec:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _mul(a: Vec, k: float) -> Vec:
    return (a[0] * k, a[1] * k, a[2] * k)


def _dot(a: Vec, b: Vec) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _cross(a: Vec, b: Vec) -> Vec:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _unit(a: Vec) -> Vec:
    n = math.sqrt(_dot(a, a))
    return (a[0] / n, a[1] / n, a[2] / n)


def _at(o: Vec, *terms: tuple[Vec, float]) -> Vec:
    """o plus each vector times its factor."""
    x, y, z = o
    for v, k in terms:
        x, y, z = x + v[0] * k, y + v[1] * k, z + v[2] * k
    return (x, y, z)


def _mid(a: Sequence[float], b: Sequence[float]) -> Vec:
    return ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2)


def angles(ex: Vec, ey: Vec) -> tuple[float, float, float]:
    """(yaw, pitch, roll) degrees of the row transform (seoul_rows "The exact transform") whose local +X is ex and
    local +Y (the part's up, its sz) is ey: plan unit vectors, ey square to ex."""
    xw = (ex[0], ex[2], -ex[1])           # plan (x, y, z) -> Roblox world (x, z, -y)
    yw = (ey[0], ey[2], -ey[1])
    pitch = math.asin(max(-1.0, min(1.0, xw[1])))
    yaw = math.atan2(-xw[2], xw[0]) if math.hypot(xw[0], xw[2]) > PARALLEL else 0.0
    y0 = (-math.sin(pitch) * math.cos(yaw), math.cos(pitch), math.sin(pitch) * math.sin(yaw))
    z0 = (math.sin(yaw), 0.0, math.cos(yaw))
    roll = math.atan2(_dot(yw, z0), _dot(yw, y0))
    return math.degrees(yaw), math.degrees(pitch), math.degrees(roll)


# --------------------------------------------------------------------------------------------- records
class Sizes(NamedTuple):
    w: float
    h: float
    node_w: float
    node_t: float
    node_tenon_w: float
    node_tenon_off: float
    bolt_d: float
    bolt_h: float
    bolt_at: float          # a bolt cap's centre from the plate's centre along each of the plate's sides
    bolts: int
    proud: float
    sag: float
    oak: str
    bronze: str
    brass: str


def sizes(dims: Any) -> Sizes:
    return Sizes(dims.RIB_W, dims.RIB_H, dims.NODE_W,
                 dims.NODE_T, dims.RIB_W * NODE_TENON_SHARE, dims.NODE_W * NODE_TENON_AT, dims.BOLT_CAP_D,
                 dims.BOLT_CAP_H, dims.NODE_W / 2 - dims.BOLT_CAP_D, dims.NODE_BOLTS, dims.TENON_PROUD,
                 dims.DECK_T * RIB_SAG_SHARE, rows.FINISH_PALETTE + dims.OAK, rows.FINISH_PALETTE + dims.BRONZE, rows.FINISH_PALETTE + dims.BRASS)


class Plane(NamedTuple):
    q: Vec
    m: Vec                  # unit, out of the solid it bounds, toward the rib


class Face(NamedTuple):
    """What a rib end stops at: a member's inner face (with its outer face, far) or a rib's side face (far None)."""
    near: Plane
    far: Optional[Plane]
    kind: str
    key: int                # the member's index, or a rib face's crossing number
    more: tuple[Plane, ...] = ()   # more planes the end stops at (a rib's other piece's side)


class Frame(NamedTuple):
    o: Vec                  # the top centre at s = 0 (a station's point on S)
    t: Vec                  # along the chord
    up: Vec
    b: Vec                  # t x up
    length: float           # the chord's length to the next station


class Part(NamedTuple):
    shape: str
    c: Vec
    sx: float               # along local X
    sy: float               # along local Z
    sz: float               # along local Y
    ex: Vec
    ey: Vec
    finish: str
    flags: str
    component: str
    sid: str
    owner: Owner


class Joint(NamedTuple):
    """A piece's end to check: at a station (its top centre `back` short of `point` along the piece) or at a face."""
    part: int
    high: bool              # the piece's +X end
    point: Optional[Vec]
    back: float
    face: Optional[Plane]


class Lattice(NamedTuple):
    parts: list[Part]
    joints: list[Joint]
    nodes: list[tuple[int, Vec, float]]  # (plate part index, the crossing's point on S, the plate top's depth)
    counts: dict[str, int]
    members: list[Part]                 # the members' stand-in boxes (the volume check's)


def part_row(p: Part) -> list[Any]:
    """The Parts row (seoul_rows FIELDS order, meta and model 0) a part is written as."""
    yaw, pitch, roll = angles(p.ex, p.ey)
    return [p.shape, p.c[0], p.c[1], p.c[2], p.sx, p.sy, p.sz, yaw, pitch, roll, p.finish, 0, p.flags, 0]


def _part(shape: str, c: Vec, size: Vec, ex: Vec, ey: Vec, finish: str, flags: str, component: str, sid: str,
          owner: Owner) -> Part:
    """A part sized (along ex, across, along ey)."""
    return Part(shape, c, size[0], size[1], size[2], ex, ey, finish, flags, component, sid, owner)


# --------------------------------------------------------------------------------------------- the members' faces
def _flat(v: Sequence[float], z: float = 0.0) -> Vec:
    return (float(v[0]), float(v[1]), z)


def _merge(a: Face, b: Face) -> Face:
    """Face a, also stopping at b's planes."""
    return a._replace(more=a.more + (b.near,) + b.more)


def _seg_distance(a: geom.Point2, b: geom.Point2, x: geom.Point2) -> float:
    e = (b[0] - a[0], b[1] - a[1])
    ll = e[0] * e[0] + e[1] * e[1]
    u = 0.0 if ll < geom.EPS else max(0.0, min(1.0, ((x[0] - a[0]) * e[0] + (x[1] - a[1]) * e[1]) / ll))
    return math.dist(x, (a[0] + u * e[0], a[1] + u * e[1]))


ChordFace = tuple[geom.Point2, geom.Point2, Face]


def _chain_faces(root: geom.Point2, chain: Sequence[geom.Point2], depth: float, kind: str, key: int
                 ) -> list[ChordFace]:
    """Each chord of an edge chain and its member's faces: the outer face on the chord, the inner `depth` inside."""
    out = []
    for a, b in zip(chain, chain[1:]):
        if math.dist(a, b) <= geom.EPS:
            continue
        d = geom.unit2((b[0] - a[0], b[1] - a[1]))
        m = (-d[1], d[0], 0.0)
        if m[0] * (root[0] - a[0]) + m[1] * (root[1] - a[1]) < 0:
            m = _mul(m, -1.0)
        q = _flat(a)
        out.append((a, b, Face(Plane(_at(q, (m, depth)), m), Plane(q, m), kind, key)))
    return out


class Members:
    """The boundary members round the lattice: the faces a rib end stops at, and stand-in boxes for the checks."""

    def __init__(self, shell: geom.Shell, dims: Any, spines: Sequence[tuple[float, float]]):
        self.shell, self.spines = shell, list(spines)
        self.chains: dict[tuple[str, int], list[ChordFace]] = {}
        for k in range(len(shell.seats)):
            mouth = [(p[0], p[1]) for p in shell.mouth(k, dims.EDGE_SAMPLES)]
            self.chains[(geom.MOUTH_KIND, k)] = _chain_faces(shell.root, mouth, dims.EDGE_W, geom.MOUTH_KIND, k)
            self.chains[(geom.TOWER_KIND, k)] = _chain_faces(shell.root, shell.tower_edge(k), dims.TOWER_EDGE_W,
                                                             geom.TOWER_KIND, k)
        self.depth = {geom.MOUTH_KIND: dims.EDGE_H, geom.TOWER_KIND: dims.TOWER_EDGE_H}
        self.reach = dims.RIB_W + dims.RIB_H + max(dims.EDGE_W, dims.TOWER_EDGE_W)   # the chords an end can meet

    def spine_face(self, i: int, x: geom.Point2) -> Face:
        """Spine i's side face toward the plan point x, and its other side face."""
        sh = self.shell
        a = sh.seats[i].spine_angle
        u, p = (math.cos(a), math.sin(a), 0.0), (-math.sin(a), math.cos(a), 0.0)
        side = 1.0 if _cross(u, (x[0] - sh.root[0], x[1] - sh.root[1], 0.0))[2] >= 0 else -1.0
        m, half = _mul(p, side), self.spines[i][0] / 2
        root = _flat(sh.root)
        return Face(Plane(_at(root, (m, half)), m), None, geom.SPINE_KIND, i)

    def face(self, bound: tuple[str, int], x: geom.Point2, inside: geom.Point2) -> Face:
        """The face of member `bound` a rib line meets near the plan point x (its end on the lobe's boundary), on the
        side of the plan point `inside` (a point of the rib inside the lobe); a chord's face carries the inner faces of
        every other chord within `reach` of x (a corner's neighbour, the tower edge beside a mouth) as more planes."""
        kind, key = bound
        if kind == geom.SPINE_KIND:
            return self.spine_face(key, inside)
        face = min(self.chains[(kind, key)], key=lambda c: _seg_distance(c[0], c[1], x))[2]
        near = tuple(f.near for chords in self.chains.values() for a, b, f in chords
                     if f is not face and _seg_distance(a, b, x) <= self.reach)
        return face._replace(more=near)

    def boxes(self, sz: Sizes) -> list[Part]:
        """Plumb stand-in boxes of the members (the spines root to start, the chords' beams), tops on S."""
        sh, out = self.shell, []
        for i, (w, h) in enumerate(self.spines):
            start = sh.seats[i].spine_start
            a = sh.spine_foot(i) if start is None else start
            out.append(_plumb(sh, a, sh.root, w, h, sz))
        for (kind, _), chords in sorted(self.chains.items()):
            for a, b, f in chords:
                inset = _dot(_sub(f.far.q, f.near.q), f.near.m) / 2 if f.far is not None else 0.0
                c0 = (a[0] - f.near.m[0] * inset, a[1] - f.near.m[1] * inset)
                c1 = (b[0] - f.near.m[0] * inset, b[1] - f.near.m[1] * inset)
                out.append(_plumb(sh, c0, c1, 2 * abs(inset), self.depth[kind], sz))
        return out


def _plumb(sh: geom.Shell, a: geom.Point2, b: geom.Point2, w: float, h: float, sz: Sizes) -> Part:
    """A plumb box from plan a to b, w wide, its top the higher of S at its ends, h deep under the lower."""
    za, zb = sh.height(*a), sh.height(*b)
    top, bottom = max(za, zb), min(za, zb) - h
    d = _unit((b[0] - a[0], b[1] - a[1], 0.0))
    c = (((a[0] + b[0]) / 2), ((a[1] + b[1]) / 2), (top + bottom) / 2)
    return _part(rows.SHAPE_BOX, c, (math.dist(a, b), w, top - bottom), d, (0.0, 0.0, 1.0), sz.oak, LOCKED,
                 C_MEMBER, C_MEMBER, (C_MEMBER, -1, -1))


# --------------------------------------------------------------------------------------------- frames and ends
def _frame(sh: geom.Shell, p0: geom.Point2, p1: geom.Point2) -> Frame:
    a, b = sh.point(*p0), sh.point(*p1)
    t = _unit(_sub(b, a))
    n = sh.normal((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2)
    up = _unit(_at(n, (t, -_dot(n, t))))
    return Frame(a, t, up, _cross(t, up), math.dist(a, b))


def _offsets(f: Frame, half_w: float, y0: float, y1: float) -> list[tuple[float, float, Vec]]:
    """(side, depth, offset) of a section's four corner lines: half_w either side, y0 and y1 under the top."""
    return [(v, y, _at((0.0, 0.0, 0.0), (f.b, v), (f.up, -y))) for v in (-half_w, half_w) for y in (y0, y1)]


def _hit(f: Frame, off: Vec, plane: Plane) -> Optional[float]:
    """Where the corner line o + off + s t meets the plane, or None when parallel."""
    den = _dot(f.t, plane.m)
    if abs(den) < PARALLEL:
        return None
    return _dot(_sub(_sub(plane.q, f.o), off), plane.m) / den


def _stop(f: Frame, sz: Sizes, planes: Sequence[Plane], high: bool
          ) -> Optional[tuple[float, float, float, Plane]]:
    """(s, far side, fill length, the plane met) of a piece end at a face (one plane or several: a rib's two pieces'
    sides, a corner's neighbouring chords): s where its first corner meets a plane it runs toward, the side of its
    last corner and the fill's along leg (the nearer of that side's two corners past s); None when it runs toward
    none of them."""
    sign = 1.0 if high else -1.0
    toward = [pl for pl in planes if sign * _dot(f.t, pl.m) < -PARALLEL]
    if len(toward) == 0:
        return None
    hits: dict[tuple[float, float], float] = {}
    met = toward[0]
    first = math.inf
    for v, y, off in _offsets(f, sz.w / 2, 0.0, sz.h):
        for plane in toward:
            got = _hit(f, off, plane)
            assert got is not None
            s = sign * got
            hits[(v, y)] = min(hits.get((v, y), math.inf), s)
            if s < first:
                first, met = s, plane
    sides = {v: min(hits[(v, 0.0)], hits[(v, sz.h)]) for v in (-sz.w / 2, sz.w / 2)}
    far = max(sides, key=lambda v: sides[v])
    return sign * first, far, sides[far] - first, met


class Piece(NamedTuple):
    f: Frame
    lo: float
    hi: float


# --------------------------------------------------------------------------------------------- one rib
class End(NamedTuple):
    """A run's end: at a face (a member's or a rib's) or nothing (a station shared with the next run)."""
    face: Optional[Face]


class Run(NamedTuple):
    a: float                # plan parameters along the rib line
    b: float
    start: End
    end: End
    stations: list[tuple[float, int]]   # inner stations: (parameter, crossing number) of the crossings a FIRST rib
                                        # runs through


class RibLine(NamedTuple):
    lobe: int
    family: int
    index: int
    line: geom.Line
    d: geom.Point2
    length: float
    start: Face
    end: Face


def _plan_hit(a: geom.Point2, d: geom.Point2, plane: Plane) -> float:
    """The plan parameter where the line a + s d crosses a plumb face's plane (a station's guess)."""
    den = d[0] * plane.m[0] + d[1] * plane.m[1]
    if abs(den) < PARALLEL:
        raise ValueError("seoul_roof_ribs: a rib runs parallel to the face it ends at")
    return ((plane.q[0] - a[0]) * plane.m[0] + (plane.q[1] - a[1]) * plane.m[1]) / den


def _xy(r: RibLine, s: float) -> geom.Point2:
    return (r.line.a[0] + r.d[0] * s, r.line.a[1] + r.d[1] * s)


def _sag_split(sh: geom.Shell, r: RibLine, s0: float, s1: float, sag: float) -> list[float]:
    """s0, the stations between, s1: the fewest equal pieces whose chords sag at most `sag` under S."""
    for n in range(1, SAG_SPLIT_MAX + 1):
        ss = [s0 + (s1 - s0) * k / n for k in range(n + 1)]
        if all(_sag(sh, _xy(r, a), _xy(r, b)) <= sag for a, b in zip(ss, ss[1:])):
            return ss
    return [s0 + (s1 - s0) * k / SAG_SPLIT_MAX for k in range(SAG_SPLIT_MAX + 1)]


def _sag(sh: geom.Shell, p: geom.Point2, q: geom.Point2) -> float:
    m = ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2)
    return sh.height(*m) - (sh.height(*p) + sh.height(*q)) / 2


def _bend_back(f1: Frame, f2: Frame, sz: Sizes) -> float:
    """How far both ends draw back where piece f1 meets the next piece f2 at a station, so their inner corners meet."""
    k = _at(f2.t, (f1.t, -_dot(f2.t, f1.t)))
    kn = math.sqrt(_dot(k, k))
    if kn < PARALLEL:
        return 0.0
    k = _mul(k, 1 / kn)
    beta = math.acos(max(-1.0, min(1.0, _dot(f1.t, f2.t))))
    depth = max(max(_dot(off, k) for _, _, off in _offsets(f, sz.w / 2, 0.0, sz.h)) for f in (f1, f2))
    return max(0.0, depth) * math.tan(beta / 2)


def _interval(g0: float, g1: float, lim: float) -> tuple[float, float]:
    """The parameters s where |g0 + s g1| <= lim."""
    if abs(g1) < PARALLEL:
        return (-math.inf, math.inf) if abs(g0) <= lim else (math.inf, -math.inf)
    a, b = (-lim - g0) / g1, (lim - g0) / g1
    return (min(a, b), max(a, b))


def _rib_side(f: Frame, sz: Sizes, across: Vec) -> float:
    """How far the rib's section reaches across a plan direction from its top centre line (tilt and all)."""
    return max(abs(_dot(off, across)) for _, _, off in _offsets(f, sz.w / 2, 0.0, sz.h))


class Builder:
    """The lattice's layout, lobe by lobe (lattice() runs it)."""

    def __init__(self, shell: geom.Shell, dims: Any, spines: Sequence[tuple[float, float]]):
        self.sh, self.dims, self.sz = shell, dims, sizes(dims)
        self.members = Members(shell, dims, spines)
        self.parts: list[Part] = []
        self.joints: list[Joint] = []
        self.nodes: list[tuple[int, Vec, float]] = []
        self.node_parts: dict[int, list[int]] = {}      # plate index -> the node's part indices
        self.first_frames: dict[tuple[int, int], list[Frame]] = {}    # (lobe, crossing) -> the FIRST rib's pieces
        self.second_frames: dict[tuple[int, int], list[Frame]] = {}   # and the SECOND rib's pieces ending there
        self.first_pieces: dict[tuple[int, int], list[tuple[float, float, Frame]]] = {}   # (lobe, rib) -> pieces
        self.first_extent: dict[tuple[int, int], tuple[float, float]] = {}   # (lobe, rib) -> its built plan range
        self.counts = {k: 0 for k in (N_RIBS, N_PIECES, N_FILLS, N_NODES, N_NODE_PARTS, N_NO_NODE, N_NO_FILL, N_SHORT, N_SKIPPED, N_UNRESOLVED, N_GRAZE, N_HUB, N_NO_STOP, N_NO_PIECE)}
        self.quads = [_foot(m) for m in self.members.boxes(self.sz)]
        self.fill_sin = math.sin(math.radians(FILL_MIN_DEG))
        self.slack = self.sz.w + self.sz.h      # past a run's end guess its corners can still reach this far

    # --- the rib lines
    def rib_line(self, lobe: int, family: int, line: geom.Line) -> RibLine:
        d = geom.unit2((line.b[0] - line.a[0], line.b[1] - line.a[1]))
        length = math.dist(line.a, line.b)
        inside = ((line.a[0] + line.b[0]) / 2, (line.a[1] + line.b[1]) / 2)
        start = self.members.face(line.start, line.a, inside)
        end = self.members.face(line.end, line.b, inside)
        return RibLine(lobe, family, line.index, line, d, length, start, end)

    def span(self, r: RibLine) -> tuple[float, float, Face, Face]:
        """A rib's run between its members' inner faces, cut back where its section reaches into a spine it passes
        (a rib fanning beside a spine): that end then stops at the spine's face."""
        s0, s1 = _plan_hit(r.line.a, r.d, r.start.near), _plan_hit(r.line.a, r.d, r.end.near)
        f0, f1 = r.start, r.end
        sh = self.sh
        for j, (w, _) in enumerate(self.members.spines):
            a = sh.seats[j].spine_angle
            u, p = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
            rel = (r.line.a[0] - sh.root[0], r.line.a[1] - sh.root[1])
            g0, g1 = rel[0] * p[0] + rel[1] * p[1], r.d[0] * p[0] + r.d[1] * p[1]
            x0, x1 = rel[0] * u[0] + rel[1] * u[1], r.d[0] * u[0] + r.d[1] * u[1]
            start = sh.seats[j].spine_start
            reach = math.dist(sh.root, sh.spine_foot(j) if start is None else start)
            lim = w / 2 + self.sz.w / 2
            got: Optional[tuple[float, float]] = None
            for _ in range(SPINE_PASSES):
                lo, hi = _interval(g0, g1, lim)
                xl, xh = _interval(x0 - reach / 2, x1, reach / 2)
                lo, hi = max(lo, xl), min(hi, xh)
                if not lo < hi or hi <= s0 or lo >= s1:
                    got = None
                    break
                got = (lo, hi)
                at = min(max(hi if lo <= s0 else lo, s0), s1)
                f = _frame(sh, _xy(r, at), _xy(r, min(at + self.sz.w, r.length)))
                lim = w / 2 + _rib_side(f, self.sz, (p[0], p[1], 0.0))
            if got is None:
                continue
            lo, hi = got
            graze = self.members.spine_face(j, _xy(r, (s0 + s1) / 2))
            if lo <= s0 and hi < s1:
                s0, f0 = hi, Face(graze.near, None, geom.SPINE_KIND, j)
                self.counts[N_GRAZE] += 1
            elif hi >= s1 and lo > s0 and r.line.end != (geom.SPINE_KIND, j):
                s1, f1 = lo, Face(graze.near, None, geom.SPINE_KIND, j)
                self.counts[N_GRAZE] += 1
        return self.hub_cut(r, s0, s1, f0, f1)

    def hub_cut(self, r: RibLine, s0: float, s1: float, f0: Face, f1: Face) -> tuple[float, float, Face, Face]:
        """A run kept HUB_CLEAR off the root (the spines' crown hub): an end inside it stops at the plane square to the
        root's ray, tangent to that circle."""
        sh = self.sh
        rel = (r.line.a[0] - sh.root[0], r.line.a[1] - sh.root[1])
        along = rel[0] * r.d[0] + rel[1] * r.d[1]
        miss = math.hypot(rel[0] - along * r.d[0], rel[1] - along * r.d[1])
        reach = HUB_CLEAR + self.sz.w / 2 + self.sz.h
        if miss >= reach:
            return s0, s1, f0, f1
        half = math.sqrt(reach * reach - miss * miss)
        lo, hi = -along - half, -along + half
        for cut, low in ((hi, True), (lo, False)):
            if (low and lo <= s0 < hi < s1) or (not low and s0 < lo < s1 <= hi):
                x = _xy(r, cut)
                m = _unit((x[0] - sh.root[0], x[1] - sh.root[1], 0.0))
                face = Face(Plane(_at(_flat(sh.root), (m, HUB_CLEAR)), m), None, KIND_HUB, 0)
                if low:
                    s0, f0 = cut, face
                else:
                    s1, f1 = cut, face
                self.counts[N_HUB] += 1
        return s0, s1, f0, f1

    def rib_face(self, first: RibLine, a0: float, a1: float, side: float, number: int) -> Face:
        """The first family rib's side faces over its parameters a0..a1 (its pieces there, else S's frame at the
        middle), on its left in plan (side 1) or its right (side -1); number the crossing's (0 where the ribs only
        come close)."""
        frames = [f for s0, s1, f in self.first_pieces.get((first.lobe, first.index), []) if s0 <= a1 and s1 >= a0]
        if len(frames) == 0:
            xy = _xy(first, (a0 + a1) / 2)
            n, t, b = self.sh.frame(xy[0], xy[1], first.d)
            frames = [Frame(self.sh.point(*xy), t, n, b, 0.0)]
        across = (-first.d[1] * side, first.d[0] * side)
        planes = []
        for f in frames:
            m = _mul(f.b, 1.0 if f.b[0] * across[0] + f.b[1] * across[1] >= 0 else -1.0)
            planes.append(Plane(_at(f.o, (m, self.sz.w / 2)), m))
        return Face(planes[0], None, KIND_RIB, number, tuple(planes[1:]))

    # --- pieces of a run
    def run(self, r: RibLine, run: Run) -> None:
        inner = sorted((s, n) for s, n in run.stations if run.a < s < run.b)
        stations = [run.a] + [s for s, _ in inner] + [run.b]
        ss: list[float] = [stations[0]]
        at: dict[int, int] = {}
        for k, (s0, s1) in enumerate(zip(stations, stations[1:])):
            ss += _sag_split(self.sh, r, s0, s1, self.sz.sag)[1:]
            if k < len(inner):
                at[inner[k][1]] = len(ss) - 1
        frames = [_frame(self.sh, _xy(r, s0), _xy(r, s1)) for s0, s1 in zip(ss, ss[1:])]
        for number, m in at.items():
            self.first_frames[(r.lobe, number)] = [frames[m - 1], frames[m]]
        if r.family == FIRST:
            self.first_pieces.setdefault((r.lobe, r.index), []).extend(
                (s0, s1, f) for s0, s1, f in zip(ss, ss[1:], frames))
        pieces: list[Optional[Piece]] = [Piece(f, 0.0, f.length) for f in frames]
        backs = [_bend_back(f1, f2, self.sz) for f1, f2 in zip(frames, frames[1:])]
        for k, back in enumerate(backs):
            p0, p1 = pieces[k], pieces[k + 1]
            assert p0 is not None and p1 is not None
            pieces[k], pieces[k + 1] = p0._replace(hi=p0.hi - back), p1._replace(lo=back)
        sid = RIB_ID % (r.lobe, r.family, r.index)
        owner = (C_RIB, r.lobe, r.family * FAMILY_STRIDE + r.index)
        extras: list[Part] = []
        face_joints: list[tuple[int, bool, Plane]] = []
        for high, end in ((False, run.start), (True, run.end)):
            if end.face is not None:
                self.end_at(pieces, end.face, high, r, sid, owner, extras, face_joints)
        live = [(k, pc) for k, pc in enumerate(pieces) if pc is not None]
        if r.family == FIRST and len(live) > 0:
            (k0, p0), (k1, p1) = live[0], live[-1]
            ext = (ss[k0] + p0.lo * (ss[k0 + 1] - ss[k0]) / p0.f.length,
                   ss[k1] + p1.hi * (ss[k1 + 1] - ss[k1]) / p1.f.length)
            was = self.first_extent.get((r.lobe, r.index), ext)
            self.first_extent[(r.lobe, r.index)] = (min(was[0], ext[0]), max(was[1], ext[1]))
        self.emit(pieces, backs, face_joints, extras, sid, owner)

    def end_at(self, pieces: list[Optional[Piece]], face: Face, high: bool, r: RibLine, sid: str, owner: Owner,
               extras: list[Part], face_joints: list[tuple[int, bool, Plane]]) -> None:
        """Cuts a run's end at a face: the end piece (or, when the face lies past it, the next one in) stops at its first
        corner's contact; its fill joins `extras`, its joint `face_joints`."""
        order = range(len(pieces) - 1, -1, -1) if high else range(len(pieces))
        for k in order:
            pc = pieces[k]
            if pc is None:
                continue
            got = _stop(pc.f, self.sz, (face.near,) + face.more, high)
            if got is None:
                self.counts[N_NO_STOP] += 1
                return
            s, far, fill_len, met = got
            if (s <= pc.lo + COPLANAR_SET) if high else (s >= pc.hi - COPLANAR_SET):
                pieces[k] = None
                self.counts[N_SHORT] += 1
                continue
            pieces[k] = pc._replace(hi=s) if high else pc._replace(lo=s)
            face_joints.append((k, high, met))
            if face.kind == KIND_RIB:
                self.second_frames.setdefault((r.lobe, face.key), []).append(pc.f)
            if fill_len > COPLANAR_SET and abs(_dot(pc.f.t, met.m)) >= self.fill_sin:
                extras.append(self.fill(pc.f, s, far, fill_len, high, sid, owner))
            return

    def emit(self, pieces: list[Optional[Piece]], backs: list[float], face_joints: list[tuple[int, bool, Plane]],
             extras: list[Part], sid: str, owner: Owner) -> None:
        sz = self.sz
        index: dict[int, int] = {}
        for k, pc in enumerate(pieces):
            if pc is None:
                continue
            if pc.hi - pc.lo < COPLANAR_SET:
                self.counts[N_SHORT] += 1
                continue
            f = pc.f
            c = _at(f.o, (f.t, (pc.lo + pc.hi) / 2), (f.up, -sz.h / 2))
            index[k] = len(self.parts)
            self.parts.append(_part(rows.SHAPE_BOX, c, (pc.hi - pc.lo, sz.w, sz.h), f.t, f.up, sz.oak, LOCKED, C_RIB,
                                    sid, owner))
            self.counts[N_PIECES] += 1
        for k, back in enumerate(backs):
            nxt = pieces[k + 1]
            if k in index and k + 1 in index and nxt is not None:
                self.joints.append(Joint(index[k], True, nxt.f.o, back, None))
                self.joints.append(Joint(index[k + 1], False, nxt.f.o, back, None))
        for k, high, plane in face_joints:
            if k in index:
                self.joints.append(Joint(index[k], high, None, 0.0, plane))
        self.parts += extras
        self.counts[N_FILLS] += len(extras)

    def fill(self, f: Frame, s: float, far: float, length: float, high: bool, sid: str, owner: Owner) -> Part:
        """The oak wedge between a piece's square end at s and the face: its right angle at the far side's top-end
        corner, one leg across the end, the other `length` along the far side (seoul_rows' wedge: local +Y leg, local
        -Z leg, local +X its thickness, the rib's depth)."""
        sz = self.sz
        corner = _at(f.o, (f.t, s), (f.b, far))
        ey = _mul(f.b, -1.0 if far > 0 else 1.0)
        along = f.t if high else _mul(f.t, -1.0)
        ez = _mul(along, -1.0)
        ex = _cross(ey, ez)
        c = _at(corner, (ey, sz.w / 2), (along, length / 2), (f.up, -sz.h / 2))
        return _part(rows.SHAPE_WEDGE, c, (sz.h, length, sz.w), ex, ey, sz.oak, LOCKED, C_FILL, sid, owner)

    # --- a node
    def node_depth(self, lobe: int, number: int, p: Vec, n: Vec, ta: Vec, ba: Vec) -> float:
        """How far under S's point the plate's top sits: COPLANAR_SET under the lowest rib underside over its corners
        (the crossing's pieces of both ribs), at least the ribs' depth and COPLANAR_SET."""
        sz = self.sz
        d = sz.h + COPLANAR_SET
        frames = self.first_frames.get((lobe, number), []) + self.second_frames.get((lobe, number), [])
        for f in frames:
            bottom = _at(f.o, (f.up, -sz.h))
            for i, j in CORNER_SIGNS:
                corner = _at(p, (ta, i * sz.node_w / 2), (ba, j * sz.node_w / 2))
                d = max(d, (_dot(_sub(corner, bottom), f.up) + COPLANAR_SET) / _dot(n, f.up))
        return d

    def node(self, lobe: int, number: int, first: RibLine, second: RibLine, xy: geom.Point2) -> None:
        sz, sh = self.sz, self.sh
        n, ta, ba = sh.frame(xy[0], xy[1], first.d)
        _, tb, _ = sh.frame(xy[0], xy[1], second.d)
        if _dot(ta, tb) < 0:
            tb = _mul(tb, -1.0)
        p = sh.point(*xy)
        sid = NODE_ID % (lobe, number)
        owner = (C_PLATE, lobe, number)
        top = self.node_depth(lobe, number, p, n, ta, ba)
        under = top + sz.node_t
        plate = _part(rows.SHAPE_BOX, _at(p, (n, -(top + sz.node_t / 2))), (sz.node_w, sz.node_w, sz.node_t), ta, n,
                      sz.bronze, LOCKED, C_PLATE, sid, owner)
        foot = _foot(plate)
        if any(geom.plan_distance(foot, q) <= PEN_TOL for q in self.quads):
            self.counts[N_NO_NODE] += 1
            return
        group = [plate]
        for i, j in CORNER_SIGNS[:sz.bolts]:
            c = _at(p, (n, -(under + sz.bolt_h / 2)), (ta, i * sz.bolt_at), (ba, j * sz.bolt_at))
            group.append(_part(rows.SHAPE_CYL, c, (sz.bolt_h, sz.bolt_d, sz.bolt_d), n, ta, sz.brass, DECOR, C_BOLT,
                               sid, owner))
        for t, k in ((ta, -1.0), (tb, 1.0)):
            c = _at(p, (n, -(under + sz.proud / 2)), (t, k * sz.node_tenon_off))
            group.append(_part(rows.SHAPE_BOX, c, (sz.node_tenon_w, sz.node_tenon_w, sz.proud), t, n, sz.oak, DECOR,
                               C_NODE_TENON, sid, owner))
        start = len(self.parts)
        self.parts += group
        self.node_parts[start] = list(range(start, start + len(group)))
        self.nodes.append((start, p, top))
        self.counts[N_NODES] += 1
        self.counts[N_NODE_PARTS] += len(group)

    # --- a lobe
    def lobe(self, k: int, firsts: Sequence[geom.Line], seconds: Sequence[geom.Line]) -> None:
        ribs = [[self.rib_line(k, fam, ln) for ln in lines] for fam, lines in ((FIRST, firsts), (SECOND, seconds))]
        spans = [[self.span(r) for r in fam] for fam in ribs]
        kept = []
        for node in geom.crossings(k, firsts, seconds):
            a, b = ribs[FIRST][node.first], ribs[SECOND][node.second]
            sa, sb = math.dist(a.line.a, node.xy), math.dist(b.line.a, node.xy)
            (a0, a1, _, _), (b0, b1, _, _) = spans[FIRST][node.first], spans[SECOND][node.second]
            if a0 < sa < a1 and b0 < sb < b1:
                kept.append((node, sa, sb))
            else:
                self.counts[N_SKIPPED] += 1
        for i, r in enumerate(ribs[FIRST]):
            s0, s1, f0, f1 = spans[FIRST][i]
            inner = [(sa, number) for number, (node, sa, _) in enumerate(kept, start=1) if node.first == i]
            self.run(r, Run(s0, s1, End(f0), End(f1), inner))
        numbers = {(node.first, node.second): number for number, (node, _, _) in enumerate(kept, start=1)}
        for j, r in enumerate(ribs[SECOND]):
            holes = []
            for i, first in enumerate(ribs[FIRST]):
                extent = self.first_extent.get((k, first.index))
                if extent is None:
                    continue
                hole = self.hole(r, first, extent, numbers.get((i, j), 0))
                if hole is not None:
                    holes.append(hole)
            for run in self.second_runs(spans[SECOND][j], holes):
                self.run(r, run)
        self.counts[N_RIBS] += len(ribs[FIRST]) + len(ribs[SECOND])
        for number, (node, _, _) in enumerate(kept, start=1):
            self.node(k, number, ribs[FIRST][node.first], ribs[SECOND][node.second], node.xy)

    def hole(self, r: RibLine, first: RibLine, extent: tuple[float, float], number: int
             ) -> Optional[tuple[float, float, Face, Face]]:
        """Where a second family rib's section meets a first family rib's (crossing it, or only coming close): its
        parameters (h0, h1) and the first rib's side faces it stops at either side; None when they stay apart. They
        meet where the second's centre line comes within RIB_W / 2 (1 + cos of the angle between them) of the
        first's, measured in S's tangent plane square to the first rib (the plan distance times the slope's stretch
        across it)."""
        rel = (r.line.a[0] - first.line.a[0], r.line.a[1] - first.line.a[1])
        g0 = first.d[0] * rel[1] - first.d[1] * rel[0]
        g1 = first.d[0] * r.d[1] - first.d[1] * r.d[0]
        x0, x1 = rel[0] * first.d[0] + rel[1] * first.d[1], r.d[0] * first.d[0] + r.d[1] * first.d[1]
        a0, a1 = extent
        near = -g0 / g1 if abs(g1) > PARALLEL else math.inf
        xy = _xy(r, min(max(near, 0.0), r.length))
        grad = self.sh.gradient(*xy)
        stretch = math.sqrt(1.0 + (grad[1] * first.d[0] - grad[0] * first.d[1]) ** 2)
        lo, hi = _interval(g0, g1, self.sz.w / 2 * (1.0 + abs(x1)) / stretch)
        xl, xh = _interval(x0 - (a0 + a1) / 2, x1, (a1 - a0) / 2 + self.slack)
        lo, hi = max(lo, xl), min(hi, xh)
        if not lo < hi:
            return None
        if lo < near < hi:      # it crosses: it comes in from one side and leaves by the other
            sides = (-1.0 if g1 > 0 else 1.0, 1.0 if g1 > 0 else -1.0)
        else:                   # it only comes close: both ends on the side it stays on
            g = g0 + g1 * (lo + hi) / 2
            sides = (1.0 if g >= 0 else -1.0,) * 2
        span = sorted((x0 + lo * x1, x0 + hi * x1))
        return (lo, hi, self.rib_face(first, span[0], span[1], sides[0], number),
                self.rib_face(first, span[0], span[1], sides[1], number))

    def second_runs(self, span: tuple[float, float, Face, Face], holes: list[tuple[float, float, Face, Face]]
                    ) -> list[Run]:
        """A second family rib's runs: its span less its holes (module docstring), each run ending at a member's face
        or a first family rib's side face. A hole within `slack` of a run's end adds its face's planes to that end's."""
        runs = []
        s, face = span[0], span[2]
        end = span[3]
        for h0, h1, f0, f1 in sorted(holes, key=lambda h: h[0]):
            if h0 >= span[1] + self.slack:
                break
            if h1 <= s - self.slack:
                continue
            if h0 >= span[1]:
                end = _merge(end, f0)
            elif h0 > s:
                runs.append(Run(s, h0, End(face), End(f0), []))
                s, face = h1, f1
            elif h1 > s:
                s, face = h1, _merge(f1, face)
            else:
                face = _merge(face, f1)
        if s < span[1]:
            runs.append(Run(s, span[1], End(face), End(end), []))
        return runs

    # --- the resolve pass
    def resolve(self) -> None:
        """Nodes and fills left out where their volumes meet another part or a member's stand-in, or their faces lie in
        one plane with another's."""
        mine = len(self.parts)
        live: list[Optional[Part]] = list(self.parts) + list(self.members.boxes(self.sz))
        for _ in range(MAX_RESOLVE):
            idx = [i for i, p in enumerate(live) if p is not None]
            prs = [part_row(p) for p in live if p is not None]
            pairs = sc.solids(prs, rows.corners)["offenders"] + sc.coplanar(prs, rows.corners)["offenders"]
            changed = False
            unresolved = 0
            for i, j, _ in pairs:
                a, b = idx[i - 1], idx[j - 1]
                if live[a] is None or live[b] is None or a >= mine:   # a < b: two members' stand-ins
                    continue
                pick = self._loser(live, a, b)
                if pick is None:
                    unresolved += 1
                    continue
                self._drop(live, pick)
                changed = True
            self.counts[N_UNRESOLVED] = unresolved
            if not changed:
                break
        self._compact(live[:mine])

    def _loser(self, live: list[Optional[Part]], a: int, b: int) -> Optional[int]:
        """The part to leave out of a meeting pair: a node, else a fill, else the shorter rib piece (never a member's
        stand-in)."""
        for comp in (C_PLATE, C_FILL):
            for x in (b, a):
                p = live[x]
                if p is not None and p.component == comp:
                    return x
        pieces = [x for x in (a, b) if live[x] is not None and live[x].component == C_RIB]  # type: ignore[union-attr]
        if len(pieces) == 0:
            return None
        return min(pieces, key=lambda x: live[x].sx)  # type: ignore[union-attr]

    def _drop(self, live: list[Optional[Part]], x: int) -> None:
        p = live[x]
        assert p is not None
        if p.component == C_PLATE:
            for y in self.node_parts.pop(x):
                live[y] = None
            self.counts[N_NO_NODE] += 1
            self.counts[N_NODES] -= 1
            self.counts[N_NODE_PARTS] -= self.sz.bolts + NODE_TENONS + 1
        elif p.component == C_FILL:
            live[x] = None
            self.counts[N_NO_FILL] += 1
            self.counts[N_FILLS] -= 1
        else:
            live[x] = None
            self.counts[N_NO_PIECE] += 1
            self.counts[N_PIECES] -= 1

    def _compact(self, live: list[Optional[Part]]) -> None:
        remap: dict[int, int] = {}
        parts: list[Part] = []
        for i, p in enumerate(live):
            if p is not None:
                remap[i] = len(parts)
                parts.append(p)
        self.parts = parts
        self.joints = [j._replace(part=remap[j.part]) for j in self.joints if j.part in remap]
        self.nodes = [(remap[i], p, d) for i, p, d in self.nodes if i in remap]


def _foot(p: Part) -> list[geom.Point2]:
    """A part's plan footprint: the convex hull of its corners."""
    return [(q[0], q[1]) for q in sc.hull([(c[0], c[1]) for c in rows.corners(part_row(p))])]


def lattice(shell: geom.Shell, dims: Any, spines: Sequence[tuple[float, float]]) -> Lattice:
    """The lattice's parts in build order, after the resolve pass (module docstring)."""
    b = Builder(shell, dims, spines)
    for k, (firsts, seconds) in enumerate(geom.ribs(shell, dims.EDGE_SAMPLES)):
        b.lobe(k, firsts, seconds)
    b.resolve()
    return Lattice(b.parts, b.joints, b.nodes, b.counts, b.members.boxes(b.sz))


# --------------------------------------------------------------------------------------------- writing
WRITERS = {rows.SHAPE_BOX: "box", rows.SHAPE_WEDGE: "wedge", rows.SHAPE_CYL: "cyl"}   # RowWriter's method per shape


def write(w: Any, lat: Lattice, chunk: int) -> tuple[list[int], list[int]]:
    """Writes the lattice's parts through w in order, a new MODEL_LATTICE model every `chunk` parts: (the Parts
    indices, the Models indices)."""
    models: list[int] = []
    name = ""
    out = []
    for i, p in enumerate(lat.parts):
        if i % chunk == 0:
            name = MODEL_LATTICE % (len(models) + 1)
            models.append(w.model(name, stream=rows.STREAM_ATOMIC))
        yaw, pitch, roll = angles(p.ex, p.ey)
        meta = w.meta(p.sid, GROUP, p.component, name)
        out.append(getattr(w, WRITERS[p.shape])(p.c[0], p.c[1], p.c[2], p.sx, p.sy, p.sz, yaw, pitch, roll,
                                                finish=p.finish, meta=meta, flags=p.flags, model=models[-1]))
    return out, models


def _chunk() -> int:
    import seoul_plan  # the core's chunk cap, read where it is used (the drum does the same)
    return seoul_plan.CHUNK


def _counts_line(counts: dict[str, int]) -> str:
    return ", ".join("%s %d" % (k, v) for k, v in counts.items())


def _left_out(counts: dict[str, int]) -> int:
    return sum(counts[k] for k in (N_NO_NODE, N_NO_FILL, N_SHORT, N_UNRESOLVED, N_NO_STOP, N_NO_PIECE))


def sections(curves: Sequence[dict[str, Any]]) -> list[tuple[float, float]]:
    """Each spine's (w, h) from seoul_roof.spine_curves' records, in the shell's order."""
    import seoul_roof as roof  # the facade, loaded before its modules
    return [(float(c[roof.K_SECTION][0]), float(c[roof.K_SECTION][1])) for c in curves]


def build(w: Any, shell: geom.Shell, dims: Any, curves: Optional[Sequence[dict[str, Any]]] = None) -> None:
    if curves is None:
        print("%s seoul_roof_ribs: build(w, shell, dims) carries no spine curves (the ribs' ends at the spines need "
              "each spine's width); the lattice is not written" % PENDING)
        return None
    lat = lattice(shell, dims, sections(curves))
    write(w, lat, _chunk())
    if _left_out(lat.counts) > 0:
        print("%s seoul_roof_ribs: %s" % (WARN, _counts_line(lat.counts)))
    return None


# --------------------------------------------------------------------------------------------- checks
def _joint_error(j: Joint, c: Sequence[Vec]) -> float:
    if j.face is not None:
        return abs(min(_dot(_sub(c[x], j.face.q), j.face.m) for x in END_CORNERS[j.high]))
    assert j.point is not None
    top = _mid(c[END_TOP[j.high][0]], c[END_TOP[j.high][1]])
    t = _unit(_sub(c[X_AXIS[1]], c[X_AXIS[0]]))
    return math.dist(top, _at(j.point, (t, -j.back if j.high else j.back)))


def _check_joints(lat: Lattice, corners: list[list[Vec]]) -> list[Check]:
    errs = [(_joint_error(j, corners[j.part]), j.part) for j in lat.joints]
    bad = [(e, i) for e, i in errs if e > JOINT_TOL]
    worst = max(errs)[0] if len(errs) > 0 else 0.0
    return [(len(bad) == 0, "every rib piece's end meets its station, rib face or member face within JOINT_TOL "
             "(%d ends, worst %.4f; %d over: %s)" % (len(errs), worst, len(bad), [i + 1 for _, i in bad[:8]]))]


def _check_nodes(lat: Lattice, corners: list[list[Vec]], shell: geom.Shell, sz: Sizes) -> list[Check]:
    bad = []
    sink = 0.0
    for i, p, d in lat.nodes:
        c = corners[i]
        n = shell.normal(p[0], p[1])
        up = _unit(_sub(c[Y_AXIS[1]], c[Y_AXIS[0]]))
        top = _mul(_sum3([c[x] for x in TOP_CORNERS]), 1 / len(TOP_CORNERS))
        if _dot(up, n) < NORMAL_DOT or math.dist(top, _at(p, (n, -d))) > JOINT_TOL or d < sz.h + COPLANAR_SET:
            bad.append(i + 1)
        sink = max(sink, d - sz.h - COPLANAR_SET)
    return [(len(bad) == 0, "every node plate square to S's normal at its crossing, on its line at least RIB_H and "
             "COPLANAR_SET under S (%d plates, at most %.3f lower; off: %s)" % (len(lat.nodes), sink, bad[:8]))]


def _sum3(vs: Sequence[Vec]) -> Vec:
    return _at((0.0, 0.0, 0.0), *[(v, 1.0) for v in vs])


def _check_volumes(lat: Lattice, prs: list[list[Any]]) -> list[Check]:
    flat = sc.coplanar(prs, rows.corners)
    solid = sc.solids(prs, rows.corners)
    first = len(lat.members)
    both = sc.solids([part_row(m) for m in lat.members] + list(prs), rows.corners)
    inside = [(j - first, i, d) for i, j, d in both["offenders"] if i <= first < j]
    return [(len(flat["offenders"]) == 0, "no coplanar overlap among the lattice's %d parts (%s)"
             % (flat["checked"], flat["offenders"][:6])),
            (len(solid["offenders"]) == 0, "no interpenetration among the lattice's %d parts beyond %.3f (%s)"
             % (solid["checked"], PEN_TOL, solid["offenders"][:6])),
            (len(inside) == 0, "no lattice part inside a spine's, edge beam's or tower edge's volume (%d inside: %s)"
             % (len(inside), inside[:6]))]


def checks(ctx: Any, tables: Any, shell: geom.Shell, dims: Any) -> list[Check]:
    import seoul_roof as roof
    lat = lattice(shell, dims, sections(roof.spine_curves_of(roof.inputs(ctx))))
    w = ctx.rows()
    chunk = _chunk()
    idx, models = write(w, lat, chunk)
    prs = [w.part(i) for i in idx]
    corners = [rows.corners(r) for r in prs]
    sz = sizes(dims)
    by_kind: dict[str, int] = {}
    for p in lat.parts:
        by_kind[p.component] = by_kind.get(p.component, 0) + 1
    return (_check_joints(lat, corners) + _check_nodes(lat, corners, shell, sz) + _check_volumes(lat, prs)
            + [(all(w.parts_in(m) <= chunk for m in models), "every Lattice model at most %d parts (%d models)"
                % (chunk, len(models))),
               (INFO, "roof lattice: %d parts (%s); %s" % (len(lat.parts), _counts_line(by_kind),
                                                          _counts_line(lat.counts)))])
