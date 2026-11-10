"""The stadium roof's ribs module's pure layout (brief 42 answers 121 and 130; b1's section `Roof`): the oak lattice's
parts, joints and nodes from the shell and dims alone, no rows written and no ctx. seoul_roof_ribs (build, write and
checks) reads it; its docstring is the lattice's design (what it builds, the members' faces, the conflicts).
The suite: python3 studio/context/tests/seoul_roof_ribs_test.py

API
    lattice(shell, dims, spines) -> Lattice (built once per shell, dims and spines, seoul_memo.on_object): the parts in
        build order after the resolve pass, the joints the checks read, the nodes (plate, crossing point, depth), the counts and the members' stand-in boxes; spines each seat's
        (w, h). sizes(dims) -> Sizes; part_row(part) -> the Parts row a part is written as; angles(ex, ey) -> (yaw,
        pitch, roll) for a part's local +X and +Y; Members(shell, dims, spines) the boundary members' faces and boxes.
    The names (MODEL_LATTICE, GROUP, RIB_ID, NODE_ID, C_*, N_*) and sizes the build and checks share.
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple, Optional, Sequence

import seoul_memo
import seoul_roof_geom as geom
import seoul_roof_lattice as roof_lattice   # the rib lines and their crossings
import seoul_roof_ribs_corner as corner   # the joints gate's corner measure (a station's draw-backs)
import seoul_roof_ribs_cross as cross   # the diamond-angle pieces (it reads this module's records back)
import seoul_roof_ribs_follow as follow
import seoul_roof_ribs_stations as stations   # a run's stations (it reads this module's records back)
import seoul_roof_ribs_wedge as wedges   # the fills' and mitres' wedges (it reads this module's records back)
from seoul_roof_ribs_follow import Vec, _add, _at, _cross, _dot, _mul, _sub, _unit
import seoul_rows as rows
import seoul_stadium_checks as sc

Check = tuple[bool, str]
Owner = tuple[str, int, int]              # (component, lobe, the rib's or node's number in its lobe's order)

# --- names ---------------------------------------------------------------------------------------------------------
MODEL_LATTICE = "Lattice%02d"
GROUP = "roof"
RIB_ID = "house.roof.rib.%d.%d.%03d"      # lobe, family (FIRST, SECOND or CROSS), rib or cross piece index
NODE_ID = "house.roof.node.%d.%04d"       # lobe, node number from 1
C_RIB, C_FILL = "rib", "rib_fill"
C_CAP = "rib_cap"                         # a piece's end drawn back off a turn's poke, refilled in its own section
C_PLATE, C_BOLT, C_NODE_TENON = "node_plate", "node_bolt", "node_tenon"
C_MEMBER = "member"                       # a member's stand-in box (the checks' only; never written)
FIRST, SECOND = 0, 1                      # a lobe's families: its first tower's, the next tower's
CROSS = 2                                 # the diamond-angle pieces in the first family's uncrossed stretches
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
N_FIT_FILL = "fills shortened to clear another"
N_FIT_PIECE = "rib pieces shortened to land on another"
N_GRAZE = "ends at a spine they pass"
N_HUB = "ends at the crown hub's clearance"
N_NO_STOP = "ends running toward none of their face's planes, left at their stations"
N_OFF_SOLID = "ends meeting none of their face's solids, left at its plane"
N_SPLIT = "rib pieces split either side of another"
N_NO_RUN = "ribs wholly inside the member they meet"
N_MITRES = "mitre fills closing a turn's outer corner at a station"
N_CAPS = "caps refilling an end drawn back off a turn's poke"
N_NO_CAP = "ends poking at a turn with no room for a cap"
N_CROSS = "diamond-angle cross pieces in uncrossed stretches"
N_CROSS_LEFT = "diamond-angle cross pieces left out (no neighbouring rib on their bearing)"

# --- sizes (each derived from dims or Kit; the shares are the design's proportions) ---------------------------------
CAP_ROUNDS = 3            # a cap moves its piece's rounded centre and so a slight turn's crossing: the caps are laid
                          # again on the pieces as built until none is added
RIB_SAG_SHARE = 0.5       # a piece's chord sags at most this share of the deck boards' thickness (dims.DECK_T) under S
NODE_TENON_SHARE = 0.25   # a node's tenon end is this share of the rib's width square: clear of the bolt caps at any
                          # crossing angle
NODE_TENON_AT = 0.25      # each node tenon end stands this share of the plate's side from the crossing along its rib
MAX_RESOLVE = 4           # rounds of the resolve pass
FIT_STEPS = 24            # bisection steps fitting a fill's length clear of a part it meets (to a micro-stud)
SAG_SPLIT_MAX = 64        # a station span splits into at most this many pieces (a guard)
STATION_REACH_SHARE = 0.5 # two pieces of one rib whose facing ends' top centres lie within this share of the rib's
                          # width meet at a station (a cut across a first family rib leaves at least its width)
TOP_STEPS = 6             # samples per line over a fill's top
TOP_PLANE_SHARE = 1e-6    # a corner this share of a rib's depth under its piece's top plane lies on it
RISE_MIN_SHARE = 0.25     # a chord this share of the rib's width long is not split again for its rise (a guard)
SPINE_PASSES = 3          # refinements of where a rib's section clears a spine it passes (its tilt at that point)
FAMILY_STRIDE = 1000      # an owner's number: family * FAMILY_STRIDE + rib index (over dims.FAN_MAX_RIBS)
CORNER_SIGNS = ((-1, -1), (1, -1), (1, 1), (-1, 1))   # a square's corners, CCW
NODE_TENONS = 2           # tenon ends per node: the two ribs'
PARALLEL = 1e-9           # a corner line this close to parallel with a face never meets it
FAMILIES = 2
LATTICE_MEMO = "roof_lattice"   # seoul_memo.on_object's name for lattice's parts on its shell

JOINT_TOL = sc.kit_detail("JOINT_TOL")
COPLANAR_SET = sc.kit_detail("COPLANAR_SET")
PEN_TOL = sc.PENETRATION_TOL
RIB_RISE = PEN_TOL / 2    # a rib's chord stands at most this over S: under the deck's tolerance, the rest for its width
NORMAL_DOT = sc.NORMAL_DOT

# box corner indices (seoul_rows.corners: 4 * (+X) + 2 * (+Y) + (+Z)): each end's four, and its top pair
END_CORNERS = {False: (0, 1, 2, 3), True: (4, 5, 6, 7)}
END_TOP = {False: (2, 3), True: (6, 7)}
TOP_CORNERS = (2, 3, 6, 7)
X_AXIS, Y_AXIS = (0, 4), (0, 2)           # corner pairs along local +X and local +Y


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


Solid = tuple[Plane, ...]    # a convex solid's face planes (each m out of it)


class Face(NamedTuple):
    """What a rib end stops at: a member's inner face (with its outer face, far) or a rib's side face (far None), and
    the solids behind it the end lands on (the member's stand-in boxes, the rib's pieces)."""
    near: Plane
    far: Optional[Plane]
    kind: str
    key: int                # the member's index, or a rib face's crossing number
    more: tuple[Plane, ...] = ()   # more planes the end stops at (a rib's other piece's side)
    solids: tuple[Solid, ...] = ()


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


def _box_solid(p: Part) -> Solid:
    """A box part's end and side planes: the prism a rib end lands on, whatever its depth against the box's (a corner
    over the box's top or under its bottom still stops at its side, never past it)."""
    ez = _cross(p.ex, p.ey)
    return tuple(Plane(_at(p.c, (a, k * half)), _mul(a, k)) for a, half in ((p.ex, p.sx / 2), (ez, p.sy / 2))
                 for k in (1.0, -1.0))


# --------------------------------------------------------------------------------------------- the members' faces
def _flat(v: Sequence[float], z: float = 0.0) -> Vec:
    return (float(v[0]), float(v[1]), z)


def _wedge_solid(p: Part, open_x: bool) -> Solid:
    """A wedge part's face planes; open_x leaves out the two across its thickness (local X), as _box_solid leaves a
    box's top and bottom (a fill whose thickness is its rib's depth)."""
    pts = rows.corners(part_row(p))
    centre = _mul(_sum3(pts), 1 / len(pts))
    out = []
    for idx in sc.faces(pts):
        a, b, c = pts[idx[0]], pts[idx[1]], pts[idx[2]]
        m = _unit(_cross(_sub(b, a), _sub(c, a)))
        m = m if _dot(_sub(a, centre), m) > 0 else _mul(m, -1.0)
        if not (open_x and abs(_dot(m, p.ex)) >= NORMAL_DOT):
            out.append(Plane(a, m))
    return tuple(out)


def _sum3(vs: Sequence[Vec]) -> Vec:
    return _at((0.0, 0.0, 0.0), *[(v, 1.0) for v in vs])


def _merge(a: Face, b: Face) -> Face:
    """Face a, also stopping at b's planes and solids."""
    return a._replace(more=a.more + (b.near,) + b.more, solids=a.solids + b.solids)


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


Placed = tuple[geom.Point2, float, Solid]   # a part's plan centre, its plan reach from it, its solid


def _placed(p: Part, solid: Optional[Solid] = None) -> Placed:
    return ((p.c[0], p.c[1]), math.hypot(p.sx, p.sy) / 2, _box_solid(p) if solid is None else solid)


def _near(placed: Sequence[Placed], x: geom.Point2, radius: float) -> list[Solid]:
    """The solids of the placed parts reaching within radius of the plan point x."""
    return [sol for c, reach, sol in placed if math.dist(c, x) <= reach + radius]


class Members:
    """The boundary members round the lattice: the faces a rib end stops at, and stand-in boxes for the checks."""

    def __init__(self, shell: geom.Shell, dims: Any, spines: Sequence[tuple[float, float]]):
        self.shell, self.spines = shell, list(spines)
        self.depth = {geom.MOUTH_KIND: dims.EDGE_H, geom.RETURN_KIND: dims.EDGE_H, geom.TOWER_KIND: dims.TOWER_EDGE_H}
        self.reach = dims.RIB_W + dims.RIB_H + max(dims.EDGE_W, dims.TOWER_EDGE_W)   # the chords an end can meet
        sz = sizes(dims)
        self.spine_boxes = []
        for i, (w, h) in enumerate(self.spines):
            start = shell.seats[i].spine_start
            a = shell.spine_foot(i) if start is None else start
            self.spine_boxes.append(_plumb(shell, a, shell.root, w, h, sz))
        self.chains: dict[tuple[str, int], list[ChordFace]] = {}
        self.chord_boxes: list[Part] = []
        for k in range(len(shell.seats)):
            mouth = [(p[0], p[1]) for p in shell.mouth(k, dims.EDGE_SAMPLES)]
            self.chains[(geom.MOUTH_KIND, k)] = _chain_faces(shell.root, mouth, dims.EDGE_W, geom.MOUTH_KIND, k)
            self.chains[(geom.TOWER_KIND, k)] = _chain_faces(shell.root, shell.tower_edge(k), dims.TOWER_EDGE_W,
                                                             geom.TOWER_KIND, k)
            ret = shell.return_edge(k)   # the arrival mouth's return: the mouth edge's section
            if ret is not None:
                self.chains[(geom.RETURN_KIND, k)] = _chain_faces(shell.root, ret, dims.EDGE_W, geom.RETURN_KIND, k)
        for key, chords in sorted(self.chains.items()):
            boxes = [self.chord_box(a, b, f, sz) for a, b, f in chords]
            self.chord_boxes += boxes
            self.chains[key] = [(a, b, f._replace(solids=(_box_solid(box),))) for (a, b, f), box in zip(chords, boxes)]
        self.placed = [_placed(box) for box in self.spine_boxes + self.chord_boxes]

    def chord_box(self, a: geom.Point2, b: geom.Point2, f: Face, sz: Sizes) -> Part:
        """A chord's member stand-in: plumb, between its inner and outer faces."""
        inset = _dot(_sub(f.far.q, f.near.q), f.near.m) / 2 if f.far is not None else 0.0
        c0 = (a[0] - f.near.m[0] * inset, a[1] - f.near.m[1] * inset)
        c1 = (b[0] - f.near.m[0] * inset, b[1] - f.near.m[1] * inset)
        return _plumb(self.shell, c0, c1, 2 * abs(inset), self.depth[f.kind], sz)

    def spine_face(self, i: int, x: geom.Point2) -> Face:
        """Spine i's side face toward the plan point x, and its other side face."""
        sh = self.shell
        a = sh.seats[i].spine_angle
        u, p = (math.cos(a), math.sin(a), 0.0), (-math.sin(a), math.cos(a), 0.0)
        side = 1.0 if _cross(u, (x[0] - sh.root[0], x[1] - sh.root[1], 0.0))[2] >= 0 else -1.0
        m, half = _mul(p, side), self.spines[i][0] / 2
        root = _flat(sh.root)
        return Face(Plane(_at(root, (m, half)), m), None, geom.SPINE_KIND, i, (), (_box_solid(self.spine_boxes[i]),))

    def face(self, bound: tuple[str, int], x: geom.Point2, inside: geom.Point2) -> Face:
        """The face of member `bound` a rib line meets near the plan point x (its end on the lobe's boundary), on the
        side of the plan point `inside` (a point of the rib inside the lobe); a chord's face carries the inner faces of
        every other chord within `reach` of x (a corner's neighbour, the tower edge beside a mouth) as more planes."""
        kind, key = bound
        if kind == geom.SPINE_KIND:
            return self.spine_face(key, inside)
        face = min(self.chains[(kind, key)], key=lambda c: _seg_distance(c[0], c[1], x))[2]
        others = [f for chords in self.chains.values() for a, b, f in chords
                  if f is not face and _seg_distance(a, b, x) <= self.reach]
        return face._replace(more=tuple(f.near for f in others), solids=face.solids + tuple(
            s for f in others for s in f.solids))

    def boxes(self) -> list[Part]:
        """Plumb stand-in boxes of the members (the spines root to start, the chords' beams), tops on S."""
        return self.spine_boxes + self.chord_boxes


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


def _enter(f: Frame, off: Vec, solid: Solid, sign: float) -> Optional[tuple[float, float, Plane]]:
    """Where the corner line o + off + s t, run toward sign, enters and leaves a convex solid (sign s) and the face it
    enters by; None when it passes by."""
    p0 = _add(f.o, off)
    u_in, u_out, met = -math.inf, math.inf, None
    for pl in solid:
        g, den = _dot(_sub(p0, pl.q), pl.m), sign * _dot(f.t, pl.m)
        if abs(den) < PARALLEL:
            if g > JOINT_TOL:
                return None
            continue
        u = -g / den
        if den < 0 and u > u_in:
            u_in, met = u, pl
        elif den > 0:
            u_out = min(u_out, u)
    if met is None or u_in > u_out + JOINT_TOL:
        return None
    return u_in, u_out, met


class Stop(NamedTuple):
    """Where a piece end stops at a face, and the fill closing the gap behind its last corners."""
    s: float
    across: bool            # the fill's leg runs across the rib (its sides lag), else up its depth (its top or bottom)
    far: float              # the lagging edge: a side's offset along b, or a depth under the top
    fill: float             # the fill's along leg
    met: Plane


def _stop(f: Frame, sz: Sizes, face: Face, near: Sequence[Solid], high: bool, ref: float
          ) -> tuple[Optional[Stop], bool]:
    """A piece end at a face (_stop_at) and whether it landed on a solid: on the face's solids where its corners meet
    one (a rib's pieces and fills, a member's stand-ins: the end lands on the part behind the face, a station's reveal
    included) or on any solid in `near` it meets first (another member its section runs into before the face);
    a face with no solids (the crown hub's) stops it at its planes or a nearer solid. A solid the corner line leaves
    behind ref (the piece's other end) is passed. Failing all, the face's planes (the caller counts it)."""
    sign = 1.0 if high else -1.0
    solids = tuple(face.solids) + tuple(near)
    toward = [] if len(face.solids) > 0 else [pl for pl in (face.near,) + face.more if sign * _dot(f.t, pl.m) < -PARALLEL]

    def meets(off: Vec, sign: float) -> list[tuple[float, Plane]]:
        out = []
        for pl in toward:
            got = _hit(f, off, pl)
            if got is not None:
                out.append((sign * got, pl))
        for x in solids:
            hit = _enter(f, off, x, sign)
            if hit is not None and hit[1] > sign * ref + COPLANAR_SET:
                out.append((hit[0], hit[2]))
        return out
    got = _stop_at(f, sz, high, meets)
    if got is not None or len(face.solids) == 0:
        return got, got is not None and len(face.solids) > 0
    return _stop_planes(f, sz, (face.near,) + face.more, high), False


def _stop_at(f: Frame, sz: Sizes, high: bool, meets: Any) -> Optional[Stop]:
    """The Stop where a piece end's first corner meets what `meets(off, sign)` gives for each corner line (its
    entries): the lagging edge is the end's side or depth edge whose nearer corner meets last (a rib
    meeting a face aslant in plan lags at a side, one pitched against a plumb face at its top or bottom), the fill's
    along leg that corner's distance past s; None when no corner meets anything."""
    sign = 1.0 if high else -1.0
    hits: dict[tuple[float, float], float] = {}
    met: Optional[Plane] = None
    first = math.inf
    for v, y, off in _offsets(f, sz.w / 2, 0.0, sz.h):
        hits[(v, y)] = math.inf
        for got in meets(off, sign):
            if got[0] < hits[(v, y)]:
                hits[(v, y)] = got[0]
                if got[0] < first:
                    first, met = got
    if met is None:
        return None
    best = Stop(sign * first, True, 0.0, 0.0, met)
    for across, edges in ((True, [((v, 0.0), (v, sz.h)) for v in (-sz.w / 2, sz.w / 2)]),
                          (False, [((-sz.w / 2, y), (sz.w / 2, y)) for y in (0.0, sz.h)])):
        for a, b in edges:
            lag = min(hits[a], hits[b]) - first
            if lag < math.inf and lag > best.fill:
                best = best._replace(across=across, far=a[0] if across else a[1], fill=lag)
    return best


def _stop_planes(f: Frame, sz: Sizes, planes: Sequence[Plane], high: bool) -> Optional[Stop]:
    """A piece end at a face's planes (one or several: a rib's two pieces' sides, a corner's neighbouring chords): s
    where its first corner meets a plane it runs toward (_stop_at's record); None when it runs toward none of them."""
    sign = 1.0 if high else -1.0
    toward = [pl for pl in planes if sign * _dot(f.t, pl.m) < -PARALLEL]

    def meets(off: Vec, sign: float) -> list[tuple[float, Plane]]:
        out = []
        for pl in toward:
            got = _hit(f, off, pl)
            if got is not None:
                out.append((sign * got, pl))
        return out
    return _stop_at(f, sz, high, meets)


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
    line: roof_lattice.Line
    d: geom.Point2
    length: float
    start: Face
    end: Face


def rib_key(r: RibLine) -> tuple[int, int]:
    """A rib's records' key: (lobe, family * FAMILY_STRIDE + index), so both families' ribs keep their own."""
    return (r.lobe, r.family * FAMILY_STRIDE + r.index)


def _plan_hit(a: geom.Point2, d: geom.Point2, plane: Plane) -> float:
    """The plan parameter where the line a + s d crosses a plumb face's plane (a station's guess)."""
    den = d[0] * plane.m[0] + d[1] * plane.m[1]
    if abs(den) < PARALLEL:
        raise ValueError("seoul_roof_ribs: a rib runs parallel to the face it ends at")
    return ((plane.q[0] - a[0]) * plane.m[0] + (plane.q[1] - a[1]) * plane.m[1]) / den


def _xy(r: RibLine, s: float) -> geom.Point2:
    return (r.line.a[0] + r.d[0] * s, r.line.a[1] + r.d[1] * s)


def _sag_split(sh: geom.Shell, r: RibLine, s0: float, s1: float, sag: float, least: float) -> list[float]:
    """s0, the stations between, s1: the fewest equal pieces whose chords sag at most `sag` under S, each then split
    at the point it stands highest over S while that passes RIB_RISE, so no top stands into the deck."""
    ss = [s0 + (s1 - s0) * k / SAG_SPLIT_MAX for k in range(SAG_SPLIT_MAX + 1)]
    for n in range(1, SAG_SPLIT_MAX + 1):
        even = [s0 + (s1 - s0) * k / n for k in range(n + 1)]
        if all(_sag(sh, _xy(r, a), _xy(r, b)) <= sag for a, b in zip(even, even[1:])):
            ss = even
            break
    out = [ss[0]]
    for a, b in zip(ss, ss[1:]):
        out += follow.rise_split(sh.height, lambda s: _xy(r, s), a, b, least, RIB_RISE)[1:]
    return out


def _sag(sh: geom.Shell, p: geom.Point2, q: geom.Point2) -> float:
    m = ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2)
    return sh.height(*m) - (sh.height(*p) + sh.height(*q)) / 2


def _centred(frames: list[Frame], depth: float) -> list[Frame]:
    """The pieces' frames with every station's centre lines meeting: each station's centre point is S's point there,
    depth / 2 under along the mean of its pieces' ups; each piece runs between its two centre points keeping its own
    up (squared to its new run), its top centre line depth / 2 over its centre line."""
    tops = [f.o for f in frames] + [_at(frames[-1].o, (frames[-1].t, frames[-1].length))]
    ups = [frames[0].up] + [_unit(_add(a.up, b.up)) for a, b in zip(frames, frames[1:])] + [frames[-1].up]
    cs = [_at(q, (n, -depth / 2)) for q, n in zip(tops, ups)]
    out = []
    for f, c0, c1 in zip(frames, cs, cs[1:]):
        t = _unit(_sub(c1, c0))
        up = _unit(_at(f.up, (t, -_dot(f.up, t))))
        out.append(Frame(_at(c0, (up, depth / 2)), t, up, _cross(t, up), math.dist(c0, c1)))
    return out


def _bend_back(f1: Frame, f2: Frame, sz: Sizes) -> tuple[float, float]:
    """How far each end draws back where piece f1 meets the next piece f2 at a station: until its end plane passes through
    the joints gate's inner corner (seoul_roof_ribs_corner.backs), so the corner of each that reaches furthest lies on
    the other's end plane. Each end's plane runs square to its piece, that far short of the station's centre point."""
    b1, b2 = corner.backs(f1.t, (f1.b, f1.up), f1.length, f2.t, (f2.b, f2.up), f2.length, sz.w, sz.h)
    if b1 + b2 > sz.w * STATION_REACH_SHARE:      # a bend this sharp is no station to the checks: its ends must touch,
        return b1 - JOINT_TOL, b2 - JOINT_TOL     # and S's roll across it keeps that corner off the other's end face
    return b1, b2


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
        # a first or second family rib's records, by its key (rib_key): what other ribs' ends land on
        self.rib_pieces: dict[tuple[int, int], list[tuple[float, float, Frame]]] = {}   # its pieces' frames
        self.rib_parts: dict[tuple[int, int], list[tuple[float, float, int]]] = {}   # its built pieces
        self.rib_fills: dict[tuple[int, int], list[Placed]] = {}   # its fills' solids
        self.rib_extent: dict[tuple[int, int], tuple[float, float]] = {}   # its built plan range
        self.counts = {k: 0 for k in (N_RIBS, N_PIECES, N_FILLS, N_NODES, N_NODE_PARTS, N_NO_NODE, N_NO_FILL, N_SHORT,
                                      N_SKIPPED, N_UNRESOLVED, N_GRAZE, N_HUB, N_NO_STOP, N_NO_PIECE, N_OFF_SOLID,
                                      N_FIT_FILL, N_FIT_PIECE, N_NO_RUN, N_SPLIT, N_MITRES, N_CAPS, N_NO_CAP,
                                      N_CROSS, N_CROSS_LEFT)}
        self.quads = [_foot(m) for m in self.members.boxes()]
        self.quad_boxes = [geom.plan_box(q) for q in self.quads]
        self.slack = self.sz.w + self.sz.h      # past a run's end guess its corners can still reach this far
        self.cross_index: dict[int, int] = {}   # lobe -> its last cross piece's index

    # --- the rib lines
    def rib_line(self, lobe: int, family: int, line: roof_lattice.Line) -> RibLine:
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
                s0, f0 = hi, graze
                self.counts[N_GRAZE] += 1
            elif hi >= s1 and lo > s0 and r.line.end != (geom.SPINE_KIND, j):
                s1, f1 = lo, graze
                self.counts[N_GRAZE] += 1
        return self.hub_cut(r, s0, s1, f0, f1)

    def hub_cut(self, r: RibLine, s0: float, s1: float, f0: Face, f1: Face) -> tuple[float, float, Face, Face]:
        """A run kept dims.HUB_CLEAR off the root (the spines' crown hub): an end inside it stops at the plane square to the
        root's ray, tangent to that circle."""
        sh = self.sh
        rel = (r.line.a[0] - sh.root[0], r.line.a[1] - sh.root[1])
        along = rel[0] * r.d[0] + rel[1] * r.d[1]
        miss = math.hypot(rel[0] - along * r.d[0], rel[1] - along * r.d[1])
        reach = self.dims.HUB_CLEAR + self.sz.w / 2 + self.sz.h
        if miss >= reach:
            return s0, s1, f0, f1
        half = math.sqrt(reach * reach - miss * miss)
        lo, hi = -along - half, -along + half
        for cut, low in ((hi, True), (lo, False)):
            if (low and lo <= s0 < hi < s1) or (not low and s0 < lo < s1 <= hi):
                x = _xy(r, cut)
                m = _unit((x[0] - sh.root[0], x[1] - sh.root[1], 0.0))
                face = Face(Plane(_at(_flat(sh.root), (m, self.dims.HUB_CLEAR)), m), None, KIND_HUB, 0)
                if low:
                    s0, f0 = cut, face
                else:
                    s1, f1 = cut, face
                self.counts[N_HUB] += 1
        return s0, s1, f0, f1

    def rib_face(self, first: RibLine, a0: float, a1: float, side: float, number: int) -> Face:
        """A rib's side faces over its parameters a0..a1 (its pieces there, else S's frame at the middle), on its left
        in plan (side 1) or its right (side -1): the first family's for a second family rib's ends, either family's
        for a cross piece's; number the crossing's (0 where the ribs only come close)."""
        frames = [f for s0, s1, f in self.rib_pieces.get(rib_key(first), []) if s0 <= a1 and s1 >= a0]
        if len(frames) == 0:
            xy = _xy(first, (a0 + a1) / 2)
            n, t, b = self.sh.frame(xy[0], xy[1], first.d)
            frames = [Frame(self.sh.point(*xy), t, n, b, 0.0)]
        across = (-first.d[1] * side, first.d[0] * side)
        planes = []
        for f in frames:
            m = _mul(f.b, 1.0 if f.b[0] * across[0] + f.b[1] * across[1] >= 0 else -1.0)
            planes.append(Plane(_at(f.o, (m, self.sz.w / 2)), m))
        solids = tuple(_box_solid(self.parts[k]) for s0, s1, k in self.rib_parts.get(rib_key(first), [])
                       if s0 <= a1 + self.slack and s1 >= a0 - self.slack)
        solids += tuple(x[2] for x in self.rib_fills.get(rib_key(first), []))
        return Face(planes[0], None, KIND_RIB, number, tuple(planes[1:]), solids)

    # --- pieces of a run
    def run(self, r: RibLine, run: Run) -> None:
        inner = sorted((s, n) for s, n in run.stations if run.a < s < run.b)
        ss, at = stations.stations(self.sh, r, run, inner, self.sz)
        frames = _centred([_frame(self.sh, _xy(r, s0), _xy(r, s1)) for s0, s1 in zip(ss, ss[1:])], self.sz.h)
        for number, m in at.items():
            self.first_frames[(r.lobe, number)] = [frames[m - 1], frames[m]]
        if r.family != CROSS:
            self.rib_pieces.setdefault(rib_key(r), []).extend(
                (s0, s1, f) for s0, s1, f in zip(ss, ss[1:], frames))
        pieces: list[Optional[Piece]] = [Piece(f, 0.0, f.length) for f in frames]
        backs = [_bend_back(f1, f2, self.sz) for f1, f2 in zip(frames, frames[1:])]
        for k, (back0, back1) in enumerate(backs):
            p0, p1 = pieces[k], pieces[k + 1]
            assert p0 is not None and p1 is not None
            pieces[k], pieces[k + 1] = p0._replace(hi=p0.hi - back0), p1._replace(lo=back1)
        sid = RIB_ID % (r.lobe, r.family, r.index)
        owner = (C_RIB, r.lobe, r.family * FAMILY_STRIDE + r.index)
        extras: list[Part] = []
        face_joints: list[tuple[int, bool, Plane]] = []
        for high, end in ((False, run.start), (True, run.end)):
            if end.face is not None:
                self.end_at(pieces, end.face, high, r, sid, owner, extras, face_joints)
        full = list(pieces)
        held: list[list[Part]] = [[] for _ in backs]
        no_room = [0 for _ in backs]
        for _ in range(CAP_ROUNDS):
            added = False
            for k in range(len(backs)):
                turn = wedges.caps(pieces[k], pieces[k + 1], self.sz, sid, owner)
                pieces[k], pieces[k + 1] = turn.pieces
                held[k] += turn.caps
                no_room[k] = turn.no_room
                added = added or len(turn.caps) > 0
            if not added:
                break
        for caps in held:
            for part in caps:
                extras.append(part)
                self.seat_cap(r, part)
                self.counts[N_CAPS] += 1
        self.counts[N_NO_CAP] += sum(no_room)
        for k in range(len(backs)):
            for part in wedges.mitre((full[k], full[k + 1]), (pieces[k], pieces[k + 1]), held[k], self.sz, sid, owner):
                extras.append(part)
                self.seat_fill(r, part, False)
                self.counts[N_MITRES] += 1
        live = [(k, pc) for k, pc in enumerate(pieces) if pc is not None]
        if r.family != CROSS and len(live) > 0:
            (k0, p0), (k1, p1) = live[0], live[-1]
            ext = (ss[k0] + p0.lo * (ss[k0 + 1] - ss[k0]) / p0.f.length,
                   ss[k1] + p1.hi * (ss[k1 + 1] - ss[k1]) / p1.f.length)
            was = self.rib_extent.get(rib_key(r), ext)
            self.rib_extent[rib_key(r)] = (min(was[0], ext[0]), max(was[1], ext[1]))
        index = self.emit(pieces, backs, face_joints, extras, sid, owner)
        if r.family != CROSS:
            self.rib_parts.setdefault(rib_key(r), []).extend((ss[k], ss[k + 1], i) for k, i in index.items())

    def end_at(self, pieces: list[Optional[Piece]], face: Face, high: bool, r: RibLine, sid: str, owner: Owner,
               extras: list[Part], face_joints: list[tuple[int, bool, Plane]]) -> None:
        """Cuts a run's end at a face: the end piece (or, when the face lies past it, the next one in) stops at its first
        corner's contact; its fill joins `extras`, its joint `face_joints`."""
        order = range(len(pieces) - 1, -1, -1) if high else range(len(pieces))
        for k in order:
            pc = pieces[k]
            if pc is None:
                continue
            end = _at(pc.f.o, (pc.f.t, pc.hi if high else pc.lo))
            near = _near(self.members.placed, (end[0], end[1]), pc.f.length + self.slack)
            got, landed = _stop(pc.f, self.sz, face, near, high, pc.lo if high else pc.hi)
            if got is None:
                self.counts[N_NO_STOP] += 1
                return
            if not landed and len(face.solids) > 0:
                self.counts[N_OFF_SOLID] += 1
            s, met = got.s, got.met
            wedge, back = None, 0.0
            if got.fill > COPLANAR_SET:
                wedge, back = self.fill(pc.f, got, high, sid, owner)
            cut = s - back if high else s + back
            if (cut <= pc.lo + COPLANAR_SET) if high else (cut >= pc.hi - COPLANAR_SET):
                pieces[k] = None
                self.counts[N_SHORT] += 1
                continue
            pieces[k] = pc._replace(hi=cut) if high else pc._replace(lo=cut)
            face_joints.append((k, high, met))
            if face.kind == KIND_RIB:
                self.second_frames.setdefault((r.lobe, face.key), []).append(pc.f)
            if wedge is not None:
                extras.append(wedge)
                self.seat_fill(r, wedge, got.across)
            return

    def seat_fill(self, r: RibLine, wedge: Part, across: bool) -> None:
        """A first or second family rib's fill, kept as a solid other ribs' ends land on (across: its thickness is the
        rib's depth, so its faces across it are left out, as _wedge_solid says)."""
        if r.family != CROSS:
            self.rib_fills.setdefault(rib_key(r), []).append(
                ((wedge.c[0], wedge.c[1]), math.hypot(wedge.sx, wedge.sy, wedge.sz) / 2, _wedge_solid(wedge, across)))

    def seat_cap(self, r: RibLine, cap: Part) -> None:
        """A first or second family rib's cap, kept as a solid other ribs' ends land on, as its piece's end was."""
        if r.family != CROSS:
            self.rib_fills.setdefault(rib_key(r), []).append(
                ((cap.c[0], cap.c[1]), math.hypot(cap.sx, cap.sy, cap.sz) / 2, _box_solid(cap)))

    def emit(self, pieces: list[Optional[Piece]], backs: list[tuple[float, float]], face_joints: list[tuple[int, bool, Plane]],
             extras: list[Part], sid: str, owner: Owner) -> dict[int, int]:
        """Appends a run's pieces, fills and joints; returns each built piece's part index by its place in the run."""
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
        for k, (back0, back1) in enumerate(backs):
            nxt = pieces[k + 1]
            if k in index and k + 1 in index and nxt is not None:
                self.joints.append(Joint(index[k], True, nxt.f.o, back0, None))
                self.joints.append(Joint(index[k + 1], False, nxt.f.o, back1, None))
        for k, high, plane in face_joints:
            if k in index:
                self.joints.append(Joint(index[k], high, None, 0.0, plane))
        self.parts += extras
        self.counts[N_FILLS] += len(extras)
        return index

    def fill(self, f: Frame, stop: Stop, high: bool, sid: str, owner: Owner) -> tuple[Part, float]:
        """The oak wedge between a piece's square end at stop.s and the face (seoul_roof_ribs_wedge.wedge). It runs
        straight on from the piece over S's curve, so it turns tip down (seoul_roof_ribs_follow.Turn) until its
        top stands at most RIB_RISE over S, the rib's own rule. Returns the wedge and how far the piece's end draws back
        to stay clear of it."""
        sz = self.sz
        part = wedges.wedge(f, sz, stop, high, sid, owner)
        ey, along = part.ey, f.t if high else _mul(f.t, -1.0)
        pivot = _at(f.o, (f.t, stop.s), (f.up, -sz.h))
        angle = follow.pitch_down(self.sh.height, _top_points(part, f, sz.h), pivot, along, f.up, RIB_RISE)
        if angle <= 0.0:
            return part, 0.0
        turn = follow.Turn(pivot, along, f.up, angle, sz.h)
        ey2 = ey if stop.across else _mul(turn.up2(), 1.0 if stop.far > 0 else -1.0)
        return part._replace(c=turn.centre(stop.fill), ex=_cross(ey2, _mul(turn.along2(), -1.0)), ey=ey2), turn.back()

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
        box = geom.plan_box(foot)
        if any(geom.plan_distance(foot, q) <= PEN_TOL for q, qb in zip(self.quads, self.quad_boxes)
               if geom.boxes_within(box, qb, PEN_TOL)):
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
    def lobe(self, k: int, firsts: Sequence[roof_lattice.Line], seconds: Sequence[roof_lattice.Line]) -> None:
        ribs = [[self.rib_line(k, fam, ln) for ln in lines] for fam, lines in ((FIRST, firsts), (SECOND, seconds))]
        spans = [[self.span(r) for r in fam] for fam in ribs]
        kept = []
        for node in roof_lattice.crossings(k, firsts, seconds):
            a, b = ribs[FIRST][node.first], ribs[SECOND][node.second]
            sa, sb = math.dist(a.line.a, node.xy), math.dist(b.line.a, node.xy)
            (a0, a1, _, _), (b0, b1, _, _) = spans[FIRST][node.first], spans[SECOND][node.second]
            if a0 < sa < a1 and b0 < sb < b1:
                kept.append((node, sa, sb))
            else:
                self.counts[N_SKIPPED] += 1
        for i, r in enumerate(ribs[FIRST]):
            s0, s1, f0, f1 = spans[FIRST][i]
            if s0 >= s1:
                self.counts[N_NO_RUN] += 1
                continue
            inner = [(sa, number) for number, (node, sa, _) in enumerate(kept, start=1) if node.first == i]
            self.run(r, Run(s0, s1, End(f0), End(f1), inner))
        numbers = {(node.first, node.second): number for number, (node, _, _) in enumerate(kept, start=1)}
        for j, r in enumerate(ribs[SECOND]):
            holes = []
            for i, first in enumerate(ribs[FIRST]):
                extent = self.rib_extent.get(rib_key(first))
                if extent is None:
                    continue
                hole = self.hole(r, first, extent, numbers.get((i, j), 0))
                if hole is not None:
                    holes.append(hole)
            if spans[SECOND][j][0] >= spans[SECOND][j][1]:
                self.counts[N_NO_RUN] += 1
                continue
            for run in self.second_runs(spans[SECOND][j], holes):
                self.run(r, run)
        self.counts[N_RIBS] += len(ribs[FIRST]) + len(ribs[SECOND])
        cross.lobe(self, k, ribs)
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


def _top_points(p: Part, f: Frame, depth: float) -> list[Vec]:
    """Points on a fill's top: along the lines between its corners that lie on its piece's top plane (a corner within
    the depth's share of it)."""
    tops = [q for q in rows.corners(part_row(p)) if _dot(_sub(q, f.o), f.up) >= -depth * TOP_PLANE_SHARE]
    return [_at(a, (_sub(b, a), k / TOP_STEPS)) for i, a in enumerate(tops) for b in tops[i + 1:]
            for k in range(TOP_STEPS + 1)]


def _foot(p: Part) -> list[geom.Point2]:
    """A part's plan footprint: the convex hull of its corners."""
    return [(q[0], q[1]) for q in sc.hull([(c[0], c[1]) for c in rows.corners(part_row(p))])]


def lattice(shell: geom.Shell, dims: Any, spines: Sequence[tuple[float, float]]) -> Lattice:
    """The lattice's parts in build order, after the resolve pass (module docstring): built once per shell, dims and
    spines (seoul_memo.on_object, LATTICE_MEMO), so the build and the checks read one."""
    return seoul_memo.on_object(shell, LATTICE_MEMO, lambda: _lattice(shell, dims, spines), (dims,),
                                [tuple(s) for s in spines])


def _lattice(shell: geom.Shell, dims: Any, spines: Sequence[tuple[float, float]]) -> Lattice:
    b = Builder(shell, dims, spines)
    for k, (firsts, seconds) in enumerate(roof_lattice.ribs(shell, dims.EDGE_SAMPLES)):
        b.lobe(k, firsts, seconds)
    import seoul_roof_ribs_resolve as resolve   # lazily: it reads this module's names at its top level
    resolve.resolve(b)
    return Lattice(b.parts, b.joints, b.nodes, b.counts, b.members.boxes())
