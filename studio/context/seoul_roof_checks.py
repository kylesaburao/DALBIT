"""The stadium roof's whole-section checks (brief 42, answers 119 to 131 and 137 to 142; b1's section `Roof`), the last
of seoul_roof.MODULES: it writes no part and checks every Roof row, whichever of the other modules have built theirs,
after every section has run (ctx.tables holds Site, Stadium, Production, Towers, Below and Roof). With no Roof row each
line reports what it measured (0 rows) and passes; with rows, a violation FAILs. Plan studs, z above the street.
The suite: python3 studio/context/tests/seoul_roof_checks_test.py

API (seoul_roof's module contract)
    build(w, shell, dims, curves=None) -> None: writes nothing.
    checks(ctx, tables, shell, dims) -> [(passed, message)], tables the Roof's own (encoded, with seoul_roof.section's
      MODULE_ROWS). The lines:
      clearance  every Roof row's least distance (exact, between the parts' convex solids) to the peers' rows:
                   Stadium (the drum's fin crown, cornice and end screens) at least dims.OPEN_BAND_MIN, but the wall's
                     fork family (brief 56 items 21 and 40, seoul_roof_fork_rules: WALL_FORKS' FAMILY, when that
                     module is written): a top shoe may touch the mouth edge beams' structural rows (MOUTH_BEAM),
                     overlapping at most JOINT_TOL, and keeps seoul_roof_edges.LINE_REVEAL (less FIT_TOL) off their
                     light line, fills and housings (MOUTH_TRIM); every other family row's least gap to a mouth's
                     rows exceeds JOINT_TOL; every family row at least the forks' measured tower-edge clearance from
                     the tower edges' rows and their measured rib clearance from every other Roof row (WALL_FORKS'
                     fork_clearances(ctx));
                   Towers by seoul_roof_tower_rules: every row at least the slot (seoul_roof.slot_w), but the
                     shoes, SKY GATE's tip beam, the kit's fin, pilaster and cap stone and, a Roof row meeting a
                     seat (seoul_roof_fit.seat_boxes: a spring's
                     shoe and member end), a Towers row within two slot widths of that seat may touch, overlapping at
                     most JOINT_TOL; the light line, fills and housings keep LINE_REVEAL off the tip beam;
                   Production: the rings at least dims.RING_CLEAR, the exposed members' rows (s3's rig_envelopes
                     carrying Exposed: the columns and beam at a tower's glass, beside the seats) at least
                     dims.BEAM_GAP, and every other row (fixtures, speakers, pylons, columns, cross members) at least
                     dims.FIXTURE_CLEAR, a Roof row at a seat at least dims.BEAM_GAP from any; the primary hangers
                     and their saddles (the spine-hanger contacts) may touch; the radial trusses (the spines replace them) and answer
                     137's dropped beams (dims.DROPPED_RIG) are left out (INFO); a housed column's rows
                     (seoul_roof_fit.housed_ranges: its steel stands in the stone the roof meets) are left out of the
                     rig's FIXTURE_CLEAR over its housed z ranges only (housed_pieces; an INFO line names them), and
                     keep every other rule;
                   and every Roof row over a terrace (its ledge outline, the Towers section's Terraces row) at least
                     dims.TERRACE_HEADROOM over its floor (the row's z)
      fins       no deck, skin, lattice, curb or edge row (FIN_OWNERS) inside a kit tower's fin
                 (seoul_roof_fin_holes.KitFins' stone, at dims.TOWER_SAMPLES heights through the row's z range) by
                 more than JOINT_TOL: the roof's hole round NEEDLE's drum-side fin and GUST's pilasters
      towers     no Roof row inside a tower's outline (the facade's stepped outline, seoul_roof.band_outlines through
                 the row's own z range: dims.TOWER_SAMPLES heights and either side of each recess step) by more than
                 JOINT_TOL, and every Roof row off the seats at least the slot outside it
      overlap    no coplanar overlap and no interpenetration past JOINT_TOL among all the Roof rows, whichever module
                 wrote them (seoul_stadium_checks.coplanar and solids), the offenders counted by module pair; the
                 module pairs of dims' accepted figures (brief 46 item 26) pass up to the figure, each pair of rows
                 within its reach of a mouth spring
      budget     the Roof's parts per module and in all; once every module builds, inside dims.BUDGET_MIN to
                 dims.BUDGET_MAX (answers 130 and 145)
      heights    the built top (the highest Roof row's height at the point, of the rows within HEIGHT_PROBE of it) over the stage's centre and each
                 mouth's crown between S's height there (the shell's params, seoul_roof.heights) and that plus
                 dims.skin_up(), HEIGHT_TOL either way; the section's Lowest the Roof rows' lowest z, at or over the
                 dry zone's top (seoul_roof.dry_zone_of's ZMax, the contract's lowest underside)
      flags      every structural member (a row at least dims.RIB_H deep and dims.NODE_W long whose top face's centre
                 lies on S within MEMBER_TOL) flagged structural ("s", Kit.structural) and not decor; every glow row
                 (dims.GLOW) decor and not structural; no brass row (dims.BRASS, the bolt caps) structural; no row
                 both; every row stamped with a Meta row
    The pure parts (rows, solids and values passed in, no ctx), for the suite: solid_of, convex_distance,
    housed_pieces, housed_line, clearance_lines, terrace_lines, fin_lines, tower_lines, overlap_lines, budget_lines, height_lines, lowest_lines,
    flag_lines.

The modules' rows are told apart by the section's MODULE_ROWS (each module's first and last Parts row, in MODULES'
order); when the tables carry none, or its counts don't add up to the section's rows, every row is named ROOF (an INFO
line).
"""
from __future__ import annotations

import importlib
import importlib.util
import math
import os
from collections import Counter
from dataclasses import dataclass
from typing import Any, Callable, Mapping, NamedTuple, Optional, Sequence

import seoul_roof as roof
import seoul_roof_edges as edges   # its house ids' roles: the mouth edge beams' and the tower edges' rows
import seoul_roof_fit as fit
import seoul_roof_fork_rules as fr
import seoul_roof_geom as geom
import seoul_roof_pieces as roof_pieces
import seoul_roof_tower_rules as tr
import seoul_rows as sr
import seoul_stadium as stadium
import seoul_stadium_checks as sc

Check = tuple[bool, str]
Vec = tuple[float, float, float]
Box3 = tuple[float, float, float, float, float, float]
Range = tuple[float, float]   # a z range, z0 to z1 (seoul_roof_fit.Range)
INFO = True

OWN_MODULE = os.path.splitext(os.path.basename(__file__))[0]   # this module's name in seoul_roof.MODULES
ROOF = "Roof"                       # a Roof row's owner when the modules can't be told apart
STADIUM, PRODUCTION, TOWERS = "Stadium", "Production", "Towers"   # seoul_plan.SECTIONS' keys
JOINT_TOL = sc.kit_detail("JOINT_TOL")   # Kit.Detail.JOINT_TOL: flush contact, the most two parts may overlap
CELL = 16.0               # studs: the 3-D hash's cell over the Roof rows (about two rib pitches)
HEIGHT_PROBE = 2.0        # studs: the Roof rows within this of a height probe's plan point give its built top
HEIGHT_TOL = 1.0          # studs: a built top's slack either way of its band (flat pieces on the curved shell)
PLUMB_NZ = 1e-6           # a face whose normal's z share is under this is plumb: it has no height over a plan point
ON_FACE = 1e-6            # studs: a plan point this close to a face's plan polygon lies on it
MEMBER_TOL = 0.5          # studs: a member's top-face centre this close to S lies on the deck line (a piece's sag)
PROBE_SIZE = 1e-6         # studs: a row's plan size shrunk to this leaves its top face's centre (top_centre)
EPS = 1e-12
HOUSED_TOL = 1e-6         # studs: a row's end this close to a housed range's end lies on it (the envelope's c +- s/2)
MAX_LISTED = 5

# the Parts rows' fields (seoul_rows.FIELDS["Parts"] names)
F_SHAPE, F_CX, F_CY, F_CZ, F_SX, F_SY, F_SZ = "shape", "cx", "cy", "cz", "sx", "sy", "sz"
F_FINISH, F_META, F_FLAGS = "finish", "meta", "flags"
COL = {name: i for i, name in enumerate(sr.FIELDS[sr.KEY_PARTS])}
F_SOURCE, F_COMPONENT = "sourceId", "component"   # the Meta rows' fields (seoul_rows.FIELDS["Meta"] names)
META_COL = {name: i for i, name in enumerate(sr.FIELDS[sr.KEY_META])}
META_SOURCE, META_COMPONENT = META_COL[F_SOURCE], META_COL[F_COMPONENT]
F_NAME, F_PARENT = "name", "parent"               # the Models rows' fields
MODEL_COL = {name: i for i, name in enumerate(sr.FIELDS[sr.KEY_MODELS])}
MODEL_NAME, MODEL_PARENT = MODEL_COL[F_NAME], MODEL_COL[F_PARENT]
F_MODEL = "model"         # a Parts row's model field
FIN_OWNERS = ("seoul_roof_ribs", "seoul_roof_deck", "seoul_roof_skin", "seoul_roof_curb",   # the modules a fin's
              "seoul_roof_edges")                                                         # hole keeps out
WALL_FORKS = "seoul_stadium_wall_forks"   # w1's fork family and its measured clearances (brief 56), read in the checks
MOUTH_BEAM = frozenset((edges.C_BEAM, edges.C_CORE, edges.C_END, edges.C_SPRINGER))   # a mouth's structural rows
MOUTH_TRIM = frozenset((edges.C_LINE, edges.C_LINE_FILL, edges.C_UPLIGHT))   # its light line, fills and housings
ROOF_ROLES = fr.RoofRoles(edges.H_MOUTH, edges.H_TOWER, MOUTH_BEAM, MOUTH_TRIM)
ID, CENTRE, SIZE, YAW = "Id", "C", "S", "Yaw"   # the rig tables' and b3's shoes' fields (rig_envelopes' shape)

# a peer row's class (Solid.tag)
PEER_DRUM = "drum"
TOWER_TAGS = (tr.PEER_TOWER, tr.PEER_SHOE, tr.PEER_BEARER, tr.PEER_STONE)   # a Towers row's classes (seoul_roof_tower_rules)
PEER_RIG, PEER_RING, PEER_HANGER, PEER_TRUSS, PEER_DROPPED, PEER_EXPOSED = (
    "rig", "ring", "hanger", "truss", "dropped", "exposed")
PEER_HOUSED = "housed"    # a housed column's row over its housed z range: left out of LBL_RIG only
EXEMPT = (PEER_TRUSS, PEER_DROPPED)
EXEMPT_WHY = {PEER_TRUSS: "the radial trusses' rows (the spines replace them; s3's)",
              PEER_DROPPED: "answer 137's dropped beams' rows (dims.DROPPED_RIG; s3's)"}

# the clearance lines' labels, in the order they print
LBL_DRUM = "the drum (Stadium rows)"
LBL_HANGER = "the primary hangers (touching allowed)"
LBL_SEATS = "the rig from the seats"
LBL_EXPOSED = "the exposed rig members (the seats' gap)"
LBL_RING = "the rings"
LBL_RIG = "the rig, fixtures, speakers and pylons"
LABELS = (LBL_DRUM,) + tr.LABELS + (LBL_HANGER, LBL_SEATS, LBL_EXPOSED, LBL_RING, LBL_RIG)


# --------------------------------------------------------------------------------------------- solids
class Solid(NamedTuple):
    """A part as a convex solid: its shape first (seoul_stadium_checks reads a row's shape at [0]; a cyl or ball is
    the box bounding it), its owner (a section key or a roof module), its 1-based row there, its corners, their box,
    its class (a peer's PEER_* or seoul_roof_fork_rules' PEER_FORK*; a Roof row's ROOF_MOUTH_BEAM, ROOF_MOUTH_TRIM or
    ROOF_TOWER_EDGE when the wall's forks are checked, else "") and the seats it meets (indices into the seat zones)."""
    shape: str
    owner: str
    index: int
    points: tuple[Vec, ...]
    box: Box3
    tag: str = ""
    seats: frozenset = frozenset()


def _box3(points: Sequence[Vec]) -> Box3:
    return (min(p[0] for p in points), min(p[1] for p in points), min(p[2] for p in points),
            max(p[0] for p in points), max(p[1] for p in points), max(p[2] for p in points))


def _touch(a: Box3, b: Box3, pad: float) -> bool:
    return all(a[k] <= b[k + 3] + pad and b[k] <= a[k + 3] + pad for k in range(3))


def box_gap(a: Box3, b: Box3) -> float:
    """The distance between two boxes (0 when they touch or overlap): a lower bound of their parts' distance."""
    d = [max(0.0, a[k] - b[k + 3], b[k] - a[k + 3]) for k in range(3)]
    return math.sqrt(d[0] * d[0] + d[1] * d[1] + d[2] * d[2])


def seats_met(box: Box3, zones: Sequence[Box3]) -> frozenset:
    return frozenset(k for k, z in enumerate(zones) if _touch(box, z, JOINT_TOL))


def solid_of(row: Sequence[Any], owner: str, index: int, tag: str = "", zones: Sequence[Box3] = ()) -> Solid:
    """A decoded Parts row as a Solid (its corners by seoul_rows.corners, the builder's own transform)."""
    points = tuple(sr.corners(row))
    shape = sr.SHAPE_WEDGE if row[COL[F_SHAPE]] == sr.SHAPE_WEDGE else sr.SHAPE_BOX
    box = _box3(points)
    return Solid(shape, owner, index, points, box, tag, seats_met(box, zones))


def _slab(s: Solid, z0: float, z1: float, tag: str, zones: Sequence[Box3]) -> Solid:
    """A plumb box's piece from z0 to z1 (its bottom corners to z0, its top corners to z1)."""
    mid = (s.box[2] + s.box[5]) / 2
    points = tuple((p[0], p[1], z0 if p[2] < mid else z1) for p in s.points)
    box = _box3(points)
    return Solid(s.shape, s.owner, s.index, points, box, tag, seats_met(box, zones))


def housed_pieces(s: Solid, ranges: Sequence[Range], zones: Sequence[Box3] = ()) -> list[Solid]:
    """A housed column's row split at its housed z ranges (seoul_roof_fit.housed_ranges, merged): its part in a range
    tagged PEER_HOUSED, the rest keeping s's tag. A row in a range (within HOUSED_TOL) is one PEER_HOUSED piece; a
    plumb box (its corners at its bottom and top only) crossing a range's end is cut there, a piece no thicker than
    HOUSED_TOL dropped; any other row crossing one stays whole with its tag."""
    lo, hi = s.box[2], s.box[5]
    if any(z0 - HOUSED_TOL <= lo and hi <= z1 + HOUSED_TOL for z0, z1 in ranges):
        return [s._replace(tag=PEER_HOUSED)]
    cuts = sorted({lo, hi} | {z for r in ranges for z in r if lo < z < hi})
    plumb = s.shape == sr.SHAPE_BOX and all(min(abs(p[2] - lo), abs(p[2] - hi)) <= HOUSED_TOL for p in s.points)
    if not plumb or len(cuts) == 2:
        return [s]
    out = []
    for z0, z1 in zip(cuts, cuts[1:]):
        if z1 - z0 <= HOUSED_TOL:
            continue
        mid = (z0 + z1) / 2
        inside = any(a <= mid <= b for a, b in ranges)
        out.append(_slab(s, z0, z1, PEER_HOUSED if inside else s.tag, zones))
    return out


def housed_line(ranges: Mapping[str, Sequence[Range]], peers: Sequence[Solid]) -> list[Check]:
    """The INFO line naming the housed columns left out of LBL_RIG over their ranges, with their pieces in reach."""
    if len(ranges) == 0:
        return []
    named = ", ".join("%s z %s" % (key, " and ".join("%.1f to %.1f" % r for r in ranges[key]))
                      for key in sorted(ranges))
    n = sum(1 for p in peers if p.tag == PEER_HOUSED)
    return [(INFO, "roof clear of %s leaves out the housed columns over their housed ranges (seoul_roof_fit."
             "housed_ranges: the steel stands in the stone the roof meets): %s; %d of their rows' pieces in reach"
             % (LBL_RIG, named, n))]


def _corners_of(s: Solid) -> Sequence[Vec]:
    return s.points


def penetration(a: Solid, b: Solid) -> float:
    """How deep two solids overlap (seoul_stadium_checks.solids' least overlap over the separating axes), 0 when they
    are apart or only touch."""
    found = sc.solids([a, b], _corners_of, tol=0.0)["offenders"]
    return found[0][2] if len(found) > 0 else 0.0


# --------------------------------------------------------------------------------------------- exact distance
def _sub(a: Vec, b: Vec) -> Vec:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _dot(a: Vec, b: Vec) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _cross(a: Vec, b: Vec) -> Vec:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _point_segment(p: Vec, a: Vec, b: Vec) -> float:
    d = _sub(b, a)
    ll = _dot(d, d)
    t = 0.0 if ll < EPS else max(0.0, min(1.0, _dot(_sub(p, a), d) / ll))
    return math.dist(p, (a[0] + t * d[0], a[1] + t * d[1], a[2] + t * d[2]))


def segment_distance(p1: Vec, q1: Vec, p2: Vec, q2: Vec) -> float:
    """The least distance between two 3-D segments (their clamped closest points)."""
    d1, d2, r = _sub(q1, p1), _sub(q2, p2), _sub(p1, p2)
    a, e, f = _dot(d1, d1), _dot(d2, d2), _dot(d2, r)
    if a < EPS or e < EPS:
        return min(_point_segment(p1, p2, q2), _point_segment(q1, p2, q2), _point_segment(p2, p1, q1))
    c, b = _dot(d1, r), _dot(d1, d2)
    denom = a * e - b * b
    s = max(0.0, min(1.0, (b * f - c * e) / denom)) if denom > EPS else 0.0
    t = (b * s + f) / e
    if t < 0.0:
        t, s = 0.0, max(0.0, min(1.0, -c / a))
    elif t > 1.0:
        t, s = 1.0, max(0.0, min(1.0, (b - c) / a))
    c1 = (p1[0] + d1[0] * s, p1[1] + d1[1] * s, p1[2] + d1[2] * s)
    c2 = (p2[0] + d2[0] * t, p2[1] + d2[1] * t, p2[2] + d2[2] * t)
    return math.dist(c1, c2)


Face = tuple[Vec, list[Vec]]   # (unit normal, corners in boundary order)


def _topology(points: Sequence[Vec]) -> tuple[list[Face], list[tuple[Vec, Vec]]]:
    """A convex solid's faces (seoul_stadium_checks.faces) with their normals, and its edges once each."""
    faces, edges = [], set()
    for idx in sc.faces(points):
        pts = [points[i] for i in idx]
        n = _cross(_sub(pts[1], pts[0]), _sub(pts[2], pts[0]))
        length = math.sqrt(_dot(n, n))
        faces.append(((n[0] / length, n[1] / length, n[2] / length), pts))
        for a, b in zip(idx, idx[1:] + idx[:1]):
            edges.add((min(a, b), max(a, b)))
    return faces, [(points[a], points[b]) for a, b in sorted(edges)]


def _point_face(p: Vec, face: Face) -> float:
    n, pts = face
    d = _dot(n, _sub(p, pts[0]))
    q = (p[0] - d * n[0], p[1] - d * n[1], p[2] - d * n[2])
    sides = [_dot(_cross(_sub(b, a), _sub(q, a)), n) for a, b in zip(pts, pts[1:] + pts[:1])]
    if all(s >= -EPS for s in sides) or all(s <= EPS for s in sides):
        return abs(d)
    return min(_point_segment(p, a, b) for a, b in zip(pts, pts[1:] + pts[:1]))


def convex_distance(a: Solid, b: Solid) -> float:
    """The exact least distance between two convex solids, 0 when they touch or overlap: the closest features of two
    apart convex solids are a corner and a face, or two edges."""
    if penetration(a, b) > 0.0:
        return 0.0
    fa, ea = _topology(a.points)
    fb, eb = _topology(b.points)
    best = min(min(_point_face(p, f) for f in fb) for p in a.points)
    best = min(best, min(min(_point_face(p, f) for f in fa) for p in b.points))
    for p1, q1 in ea:
        for p2, q2 in eb:
            best = min(best, segment_distance(p1, q1, p2, q2))
    return best


# --------------------------------------------------------------------------------------------- the hash
Cell = tuple[int, int, int]


def _cells(box: Box3, pad: float) -> list[Cell]:
    lo = [math.floor((box[k] - pad) / CELL) for k in range(3)]
    hi = [math.floor((box[k + 3] + pad) / CELL) for k in range(3)]
    return [(x, y, z) for x in range(lo[0], hi[0] + 1) for y in range(lo[1], hi[1] + 1)
            for z in range(lo[2], hi[2] + 1)]


def grid(solids: Sequence[Solid]) -> dict[Cell, list[int]]:
    out: dict[Cell, list[int]] = {}
    for i, s in enumerate(solids):
        for c in _cells(s.box, 0.0):
            out.setdefault(c, []).append(i)
    return out


def near(cells: dict[Cell, list[int]], box: Box3, pad: float) -> set[int]:
    out: set[int] = set()
    for c in _cells(box, pad):
        out.update(cells.get(c, ()))
    return out


# --------------------------------------------------------------------------------------------- clearance
class Rule(NamedTuple):
    label: str
    clear: float      # the least distance (0 for a contact rule)
    contact: bool     # touching allowed, overlapping at most the tolerance
    allow: Optional[float] = None   # a contact rule's deepest overlap allowed, a distance rule's slack under clear
                                    # (None: the tolerance)
    strict: bool = False            # a distance rule's least gap must exceed clear (no slack)


class Values(NamedTuple):
    drum: float       # dims.OPEN_BAND_MIN
    slot: float       # seoul_roof.slot_w
    ring: float       # dims.RING_CLEAR
    fixture: float    # dims.FIXTURE_CLEAR
    beam_gap: float   # dims.BEAM_GAP
    tol: float        # JOINT_TOL
    rib: float = 0.0          # the wall's forks' measured rib clearance (seoul_roof_fork_rules.Family)
    tower_edge: float = 0.0   # the wall's forks' measured tower-edge clearance
    reveal: float = 0.0       # seoul_roof_edges.LINE_REVEAL: a top shoe's or the tip beam's gap to the light line


def rule_of(v: Values, r: Solid, p: Solid) -> Optional[Rule]:
    """The rule between a Roof row and a peer row (the module docstring's clearance), None for a peer left out."""
    if p.tag in EXEMPT:
        return None
    if p.tag in fr.FORK_TAGS:
        f = fr.rule(r.tag, p.tag, fr.ForkValues(v.rib, v.tower_edge, v.reveal, v.tol, edges.FIT_TOL))
        return Rule(f.label, f.clear, f.contact, f.allow, f.strict)
    if p.tag == PEER_DRUM:
        return Rule(LBL_DRUM, v.drum, False)
    if p.tag in TOWER_TAGS:
        t = tr.rule(r.tag, p.tag, len(r.seats & p.seats) > 0, tr.TowerValues(v.slot, v.tol, v.reveal, edges.FIT_TOL))
        return Rule(t.label, t.clear, t.contact, t.allow)
    if p.tag == PEER_HANGER:
        return Rule(LBL_HANGER, 0.0, True)
    if len(r.seats) > 0:
        return Rule(LBL_SEATS, v.beam_gap, False)
    if p.tag == PEER_EXPOSED:
        return Rule(LBL_EXPOSED, v.beam_gap, False)
    if p.tag == PEER_RING:
        return Rule(LBL_RING, v.ring, False)
    if p.tag == PEER_HOUSED:   # the steel stands in its tower's stone over the range (seoul_roof_fit.housed_ranges)
        return None
    return Rule(LBL_RIG, v.fixture, False)


def reach(v: Values) -> float:
    """The farthest any rule looks."""
    return max(v.drum, v.slot, v.ring, v.fixture, v.beam_gap, v.rib, v.tower_edge) + v.tol


@dataclass
class Tally:
    """One rule's measure: the pairs measured exactly, the least distance (or a contact rule's deepest overlap) and
    its pair, and the pairs breaking the rule."""
    clear: float
    contact: bool
    allow: float      # a contact rule's deepest overlap allowed, a distance rule's slack under clear
    strict: bool = False   # a distance rule's least gap must exceed clear
    pairs: int = 0
    least: float = math.inf
    deepest: float = 0.0
    worst: str = ""
    bad: int = 0


def _pair_name(r: Solid, p: Solid) -> str:
    return "%s row %d to %s row %d" % (r.owner, r.index, p.owner, p.index)


def _measure(t: Tally, r: Solid, p: Solid) -> None:
    if t.contact:
        if box_gap(r.box, p.box) > 0.0:
            return
        t.pairs += 1
        depth = penetration(r, p)
        if depth > t.deepest:
            t.deepest, t.worst = depth, _pair_name(r, p)
        t.bad += 1 if depth > t.allow else 0
        return
    gap = box_gap(r.box, p.box)
    if gap > t.clear or (gap == t.clear and not t.strict):
        return
    t.pairs += 1
    d = convex_distance(r, p)
    if d < t.least:
        t.least, t.worst = d, _pair_name(r, p)
    t.bad += 1 if (d <= t.clear if t.strict else d < t.clear - t.allow) else 0


def _tally_line(label: str, t: Optional[Tally], counts: tuple[int, int]) -> Check:
    if t is None or t.pairs == 0:
        return (INFO, "roof clear of %s: no pair within reach (%d Roof rows, %d peer rows)" % ((label,) + counts))
    if t.contact:
        return (t.bad == 0, "roof clear of %s: %d touching pairs, deepest overlap %.4f studs (%s; at most %g), %d past "
                "it" % (label, t.pairs, t.deepest, t.worst or "none", t.allow, t.bad))
    return (t.bad == 0, "roof clear of %s: least %.3f studs (%s; %s %g), %d pairs closer"
            % (label, t.least, t.worst, "over" if t.strict else "at least", t.clear, t.bad))


def clearance_lines(roof_solids: Sequence[Solid], peers: Sequence[Solid], v: Values) -> list[Check]:
    """The clearance lines (the module docstring): each peer row against the Roof rows near it, a line per rule."""
    tallies: dict[str, Tally] = {}
    left_out: Counter = Counter()
    cells = grid(roof_solids)
    pad = reach(v)
    for p in peers:
        if p.tag in EXEMPT:
            left_out[p.tag] += 1
            continue
        for i in near(cells, p.box, pad):
            r = roof_solids[i]
            rule = rule_of(v, r, p)
            if rule is None:
                continue
            t = tallies.setdefault(rule.label, Tally(rule.clear, rule.contact, v.tol if rule.allow is None
                                                     else rule.allow, rule.strict))
            _measure(t, r, p)
    counts = (len(roof_solids), len(peers))
    labels = LABELS + (fr.LABELS if any(p.tag in fr.FORK_TAGS for p in peers) else ())
    out = [_tally_line(label, tallies.get(label), counts) for label in labels]
    for tag, n in sorted(left_out.items()):
        out.append((INFO, "roof clearance leaves out %d of %s" % (n, EXEMPT_WHY[tag])))
    return out


class Terrace(NamedTuple):
    key: str
    region: list[geom.Point2]   # its ledge's outline (its Terraces row, seoul_roof_fit.terrace_outline_of)
    floor: float                # the terrace's floor z


def _plan_hull(s: Solid) -> list[geom.Point2]:
    return sc.hull([(p[0], p[1]) for p in s.points])


def _plan_box_apart(b: Box3, x0: float, y0: float, x1: float, y1: float) -> bool:
    return b[3] < x0 or b[0] > x1 or b[4] < y0 or b[1] > y1


def terrace_lines(roof_solids: Sequence[Solid], terraces: Sequence[Terrace], headroom: float) -> list[Check]:
    out: list[Check] = []
    for t in terraces:
        x0, y0 = min(p[0] for p in t.region), min(p[1] for p in t.region)
        x1, y1 = max(p[0] for p in t.region), max(p[1] for p in t.region)
        least, worst, over = math.inf, "", 0
        for s in roof_solids:
            if _plan_box_apart(s.box, x0, y0, x1, y1) or plan_gap(_plan_hull(s), t.region) > 0.0:
                continue
            over += 1
            if s.box[2] - t.floor < least:
                least, worst = s.box[2] - t.floor, "%s row %d" % (s.owner, s.index)
        if over == 0:
            out.append((INFO, "roof over %s's terrace: no Roof row over it (%d Roof rows)" % (t.key, len(roof_solids))))
            continue
        out.append((least >= headroom, "roof over %s's terrace: %d Roof rows over it, the lowest %.2f studs over its "
                    "floor (z %g; %s; at least %g)" % (t.key, over, least, t.floor, worst, headroom)))
    return out


# --------------------------------------------------------------------------------------------- the towers' outlines
GAP_SLACK = 1e-6          # studs over a gap's lower bound before it rules an outline out: far above their rounding
OutlineAt = Callable[[float], list[geom.Point2]]
BandOutlines = Callable[[float, float], list[list[geom.Point2]]]
BandStone = Callable[[float], list[list[geom.Point2]]]


class TowerBand(NamedTuple):
    key: str
    outline_at: OutlineAt
    samples: int                 # heights sampled through a row's z range (dims.TOWER_SAMPLES)
    outlines: Optional[BandOutlines] = None   # the outlines from z0 to z1 (seoul_roof.band_outlines: the samples and
                                              # either side of each recess step), else the samples alone


def _held_outlines(tower: Any) -> BandOutlines:
    """seoul_roof.band_outlines for the tower, each z range's worked out once (by its heights' values and signs); the
    checks only read the outlines."""
    held: dict[tuple[float, float, float, float], list[list[geom.Point2]]] = {}

    def outlines(z0: float, z1: float) -> list[list[geom.Point2]]:
        key = (z0, z1, math.copysign(1.0, z0), math.copysign(1.0, z1))
        if key not in held:
            held[key] = roof.band_outlines(tower, z0, z1)
        return held[key]

    return outlines


def _outlines(band: TowerBand, z0: float, z1: float) -> list[list[geom.Point2]]:
    """The tower's stepped outlines a row's z range meets: band.outlines when given, else band.samples heights."""
    if band.outlines is not None:
        return band.outlines(z0, z1)
    return [band.outline_at(z0 + (z1 - z0) * j / (band.samples - 1)) for j in range(band.samples)]


def plan_gap(hull: Sequence[geom.Point2], outline: Sequence[geom.Point2]) -> float:
    """How far a convex footprint stays outside an outline (any simple polygon): negative when it reaches into it,
    -inf when it passes through (their edges cross with no corner of either inside the other)."""
    gap = min(geom.polygon_distance(outline, p) for p in hull)
    gap = min(gap, min(geom.polygon_distance(hull, q) for q in outline))
    if gap <= 0.0:
        return gap
    n, m = len(hull), len(outline)
    for k in range(n):
        for j in range(m):
            if geom.segments_cross(hull[k], hull[(k + 1) % n], outline[j], outline[(j + 1) % m]) is not None:
                return -math.inf
    return gap


def _sure_further(centre: geom.Point2, reach: float, outline: Sequence[geom.Point2], past: float) -> bool:
    """Whether a footprint within `reach` of `centre` is sure to stay outside the outline by more than `past`, at least
    0. Its centre lies outside and that far plus the reach from the boundary, so no point of the footprint gets nearer
    than the difference, nothing crosses, and plan_gap can only be above `past` (GAP_SLACK covers the rounding)."""
    return (geom.boundary_distance(outline, centre) - reach > max(past, 0.0) + GAP_SLACK
            and not geom.point_in_polygon(outline, centre))


def _row_gap(s: Solid, band: TowerBand, beyond: float = math.inf) -> float:
    """The least plan_gap over the tower's outlines at the row's heights, or inf when each is sure to be further than
    `beyond`. An outline sure to be further than both beyond and the row's least so far (_sure_further) can't be the
    least or tie it, so skipping it changes no result."""
    outlines = _outlines(band, s.box[2], s.box[5])
    if len(outlines) == 0:
        raise ValueError("seoul_roof_checks: %s has no outline at %s row %d's heights" % (band.key, s.owner, s.index))
    centre = ((s.box[0] + s.box[3]) / 2, (s.box[1] + s.box[4]) / 2)
    reach = math.hypot((s.box[3] - s.box[0]) / 2, (s.box[4] - s.box[1]) / 2)
    hull: Optional[list[geom.Point2]] = None
    least = math.inf
    for outline in outlines:
        past = min(beyond, least)
        if past < math.inf and _sure_further(centre, reach, outline, past):
            continue
        hull = _plan_hull(s) if hull is None else hull
        gap = plan_gap(hull, outline)
        if gap < least:
            least = gap
    return least


def _band_box(band: TowerBand, z0: float, z1: float, pad: float) -> tuple[float, float, float, float]:
    pts = [p for outline in _outlines(band, z0, z1) for p in outline]
    return (min(p[0] for p in pts) - pad, min(p[1] for p in pts) - pad, max(p[0] for p in pts) + pad,
            max(p[1] for p in pts) + pad)


def tower_lines(roof_solids: Sequence[Solid], bands: Sequence[TowerBand], slot: float, tol: float) -> list[Check]:
    """No Roof row inside a tower's outline; those off the seats at least the slot outside it."""
    if len(roof_solids) == 0:
        return [(INFO, "roof outside the towers: 0 Roof rows measured")]
    out: list[Check] = []
    z0, z1 = min(s.box[2] for s in roof_solids), max(s.box[5] for s in roof_solids)
    for band in bands:
        x0, y0, x1, y1 = _band_box(band, z0, z1, slot)
        inside, free = (math.inf, ""), (math.inf, "")
        for s in roof_solids:
            if _plan_box_apart(s.box, x0, y0, x1, y1):
                continue
            # the bests this row could lower: a seated row counts toward the least alone, inside[0] <= free[0] holds
            beyond = inside[0] if len(s.seats) > 0 else free[0]
            here = (_row_gap(s, band, beyond), "%s row %d" % (s.owner, s.index))
            inside = min(inside, here)
            free = min(free, here) if len(s.seats) == 0 else free
        if inside[1] == "":
            out.append((INFO, "roof outside %s: no Roof row within the slot of its outline" % band.key))
            continue
        ok = inside[0] >= -tol and (free[1] == "" or free[0] >= slot - tol)
        off = "none" if free[1] == "" else "%.3f studs (%s)" % free
        out.append((ok, "roof outside %s: least %.3f studs outside its outline (%s; at most %g in), off the seats "
                    "least %s (the slot %g)" % (band.key, inside[0], inside[1], tol, off, slot)))
    return out


class FinBand(NamedTuple):
    key: str
    stone: BandStone             # z -> the tower's fins' stone outlines there (seoul_roof_fin_holes.KitFins.stone)
    samples: int                 # heights sampled through a row's z range (dims.TOWER_SAMPLES)


def _fin_gap(s: Solid, band: FinBand) -> float:
    """The least plan_gap from the row's footprint to the tower's fins at its heights (inf where none holds)."""
    hull: Optional[list[geom.Point2]] = None
    least = math.inf
    for k in range(band.samples):
        z = s.box[2] + (s.box[5] - s.box[2]) * k / (band.samples - 1)
        for outline in band.stone(z):
            hull = _plan_hull(s) if hull is None else hull
            least = min(least, plan_gap(hull, outline))
    return least


def fin_lines(roof_solids: Sequence[Solid], bands: Sequence[FinBand], owners: Sequence[str], tol: float
              ) -> list[Check]:
    """No row of the owners inside a kit tower's fin by more than tol (module docstring)."""
    out: list[Check] = []
    mine = [s for s in roof_solids if s.owner in owners]
    for band in bands:
        if len(mine) == 0:
            out.append((INFO, "roof out of %s's fins: no %s rows measured" % (band.key, ", ".join(owners))))
            continue
        pts = [p for s in mine for z in (s.box[2], s.box[5]) for o in band.stone(z) for p in o]
        if len(pts) == 0:
            out.append((INFO, "roof out of %s's fins: none at the rows' heights" % band.key))
            continue
        x0, y0 = min(p[0] for p in pts) - tol, min(p[1] for p in pts) - tol
        x1, y1 = max(p[0] for p in pts) + tol, max(p[1] for p in pts) + tol
        gaps = sorted((_fin_gap(s, band), s.owner, s.index) for s in mine if not _plan_box_apart(s.box, x0, y0, x1, y1))
        inside = [g for g in gaps if g[0] < -tol]
        least = "none near" if len(gaps) == 0 else "least %.3f studs outside (%s row %d)" % gaps[0]
        out.append((len(inside) == 0, "roof out of %s's fins: %d %s rows inside past %g (%s); %s"
                    % (band.key, len(inside), "/".join(owners), tol, inside[:MAX_LISTED], least)))
    return out


# --------------------------------------------------------------------------------------------- overlap, budget
OwnerOf = Callable[[int], str]


def _pairs_by_owner(offenders: Sequence[tuple[int, int, float]], owner_of: OwnerOf) -> str:
    pairs: Counter = Counter()
    for i, j, _ in offenders:
        pairs[tuple(sorted((owner_of(i), owner_of(j))))] += 1
    listed = ", ".join("%s x %s %d" % (a, b, n) for (a, b), n in pairs.most_common(MAX_LISTED))
    rows = ", ".join("rows %d and %d (%.4f)" % o for o in offenders[:MAX_LISTED])
    return "%s; e.g. %s" % (listed, rows)


OwnerPair = tuple[str, str]
Figures = dict[OwnerPair, Any]   # a sorted pair of owners -> its seoul_roof_dims.Accepted


class Leftovers(NamedTuple):
    """What overlap_lines lets pass (seoul_roof_dims' accepted figures, brief 46 item 26): by line, and how far a plan
    point lies from the nearest mouth spring, and the test of a figure."""
    flat: Figures
    deep: Figures
    place: Callable[[Sequence[float]], float]
    accepted: Callable[[Sequence[float], Any], bool]


def _outside_figures(offenders: Sequence[tuple[int, int, float]], rows: Sequence[Sequence[Any]], owner_of: OwnerOf,
                     figures: Figures, left: Leftovers) -> list[tuple[int, int, float]]:
    """The offenders no figure covers: every one of a pair with no figure, and all of a pair past its figure."""
    at: dict[OwnerPair, list[float]] = {}
    for i, j, _ in offenders:
        pair = (min(owner_of(i), owner_of(j)), max(owner_of(i), owner_of(j)))
        ends = [(rows[k - 1][COL[F_CX]], rows[k - 1][COL[F_CY]]) for k in (i, j)]
        at.setdefault(pair, []).append(max(left.place(ends[0]), left.place(ends[1])))
    good = {pair for pair, ds in at.items() if pair in figures and left.accepted(ds, figures[pair])}
    return [o for o in offenders if (min(owner_of(o[0]), owner_of(o[1])), max(owner_of(o[0]), owner_of(o[1]))) not in good]


def leftovers_of(shell: Any, dims: Any) -> Leftovers:
    """dims' accepted figures for the module pairs overlap_lines counts."""
    deck, ribs, skin, edges = "seoul_roof_deck", "seoul_roof_ribs", "seoul_roof_skin", "seoul_roof_edges"
    return Leftovers({(deck, skin): dims.ACCEPT_DECK_SKIN_COPLANAR},
                     {(deck, skin): dims.ACCEPT_DECK_SKIN, (skin, skin): dims.ACCEPT_SKIN_OVERLAPS,
                      (edges, skin): dims.ACCEPT_EDGES_SKIN, (ribs, skin): dims.ACCEPT_RIBS_SKIN},
                     shell.spring_distance, dims.accepted)


def overlap_lines(rows: Sequence[Sequence[Any]], owner_of: OwnerOf, tol: float,
                  left: Optional[Leftovers] = None) -> list[Check]:
    """No coplanar overlap and no interpenetration past tol among the Roof rows (seoul_stadium_checks), but for what
    left's figures cover."""
    if len(rows) == 0:
        return [(INFO, "roof coplanar faces and interpenetration: 0 Roof rows measured")]
    flat = sc.coplanar(rows, sr.corners)
    deep = sc.solids(rows, sr.corners, tol=tol)
    out: list[Check] = []
    for word, found, unit, figures in (("coplanar faces", flat, "sq studs", {} if left is None else left.flat),
                                       ("interpenetration", deep, "studs", {} if left is None else left.deep)):
        offenders = found["offenders"]
        detail = "" if len(offenders) == 0 else ": %s %s" % (_pairs_by_owner(offenders, owner_of), unit)
        missed = offenders if left is None else _outside_figures(offenders, rows, owner_of, figures, left)
        out.append((len(missed) == 0, "roof %s: %d offending pairs among %d box and wedge rows (%d cylinders and "
                    "balls skipped; tolerance %g), %d past the figures of brief 46 item 26%s"
                    % (word, len(offenders), found["checked"], found["skipped"], tol, len(missed), detail)))
    return out


def budget_lines(counts: Sequence[tuple[str, Optional[int]]], total: int, lo: int, hi: int) -> list[Check]:
    """The parts per module (None: not written) and the total against the budget (answers 130 and 145) once every
    module builds."""
    parts = ", ".join("%s %s" % (name, "not written" if n is None else "%d" % n) for name, n in counts)
    pending = [name for name, n in counts if n is None or n == 0]
    if len(pending) > 0:
        return [(INFO, "roof parts: %d (%s); the budget of answers 130 and 145, %d to %d, applies once every module "
                 "builds (pending: %s)"
                 % (total, parts, lo, hi, ", ".join(pending)))]
    within = lo <= total <= hi
    return [(within, "roof parts: %d (%s): the budget of answers 130 and 145, %d to %d, %s"
             % (total, parts, lo, hi, "within" if within else "outside"))]


# --------------------------------------------------------------------------------------------- heights
class Probe(NamedTuple):
    name: str
    xy: geom.Point2
    deck: float        # S's design height there


def _nearest_in(hull: Sequence[geom.Point2], xy: geom.Point2) -> geom.Point2:
    """The point of a convex footprint nearest a plan point (the point itself inside it)."""
    if sc.point_distance(hull, xy) <= 0.0:
        return xy
    best, least = xy, math.inf
    for a, b in zip(hull, list(hull[1:]) + [hull[0]]):
        e = (b[0] - a[0], b[1] - a[1])
        ll = e[0] * e[0] + e[1] * e[1]
        u = 0.0 if ll <= 0.0 else max(0.0, min(1.0, ((xy[0] - a[0]) * e[0] + (xy[1] - a[1]) * e[1]) / ll))
        q = (a[0] + e[0] * u, a[1] + e[1] * u)
        d = math.dist(q, xy)
        if d < least:
            best, least = q, d
    return best


def top_at(s: Solid, xy: geom.Point2) -> float:
    """The solid's top over the plan point of its footprint nearest xy: the highest of its faces' planes over that
    point, on the faces whose plan polygons hold it (brief 46 item 14: a board's height at the probe, not its whole
    top)."""
    q = _nearest_in(_plan_hull(s), xy)
    best = s.box[2]
    for idx in sc.faces(list(s.points)):
        pts = [s.points[i] for i in idx]
        n = _cross(_sub(pts[1], pts[0]), _sub(pts[2], pts[0]))
        if abs(n[2]) <= PLUMB_NZ * math.sqrt(_dot(n, n)) or sc.point_distance(sc.hull([(p[0], p[1]) for p in pts]), q) > ON_FACE:
            continue
        best = max(best, pts[0][2] - (n[0] * (q[0] - pts[0][0]) + n[1] * (q[1] - pts[0][1])) / n[2])
    return best


def built_top(roof_solids: Sequence[Solid], xy: geom.Point2, radius: float) -> Optional[float]:
    """The highest Roof row's top at a plan point (top_at) among the rows within radius of it, None when no row is."""
    best: Optional[float] = None
    for s in roof_solids:
        if _plan_box_apart(s.box, xy[0] - radius, xy[1] - radius, xy[0] + radius, xy[1] + radius):
            continue
        if sc.point_distance(_plan_hull(s), xy) <= radius:
            top = top_at(s, xy)
            best = top if best is None else max(best, top)
    return best


def height_lines(roof_solids: Sequence[Solid], probes: Sequence[Probe], skin: float, tol: float) -> list[Check]:
    out: list[Check] = []
    for pr in probes:
        top = built_top(roof_solids, pr.xy, HEIGHT_PROBE)
        lo, hi = pr.deck - tol, pr.deck + skin + tol
        if top is None:
            out.append((INFO, "roof height at %s: no Roof row within %g studs (%d Roof rows; S %g)"
                        % (pr.name, HEIGHT_PROBE, len(roof_solids), pr.deck)))
            continue
        out.append((lo <= top <= hi, "roof height at %s: built top %.2f (S %g; %.2f to %.2f)"
                    % (pr.name, top, pr.deck, lo, hi)))
    return out


def lowest_lines(roof_solids: Sequence[Solid], lowest: Optional[float], floor: float, tol: float) -> list[Check]:
    """The section's Lowest is the rows' lowest z, at or over the contract's lowest underside (floor)."""
    if len(roof_solids) == 0:
        return [(lowest is None, "roof lowest: 0 Roof rows, the section's Lowest %s" % lowest)]
    built = min(s.box[2] for s in roof_solids)
    ok = lowest is not None and abs(lowest - built) <= tol and built >= floor - tol
    return [(ok, "roof lowest: built z %.3f, the section's Lowest %s, the dry zone's top %.3f (at or under it)"
             % (built, lowest, floor))]


# --------------------------------------------------------------------------------------------- flags
class FlagValues(NamedTuple):
    depth: float       # a member is at least this deep (dims.RIB_H)
    length: float      # and this long (dims.NODE_W): a tenon end or a bolt cap is shorter
    glow: str          # the glow rows' finish key (seoul_rows.FINISH_PALETTE + dims.GLOW)
    brass: str         # the bolt caps' finish key (FINISH_PALETTE + dims.BRASS)
    tol: float         # MEMBER_TOL


MEMBER, GLOW, BRASS = "member", "glow", "brass"   # flag_lines' row kinds
KINDS = (MEMBER, GLOW, BRASS)
BAD, UNLOCKED, UNSTAMPED = "bad ", "unlocked", "unstamped"


def top_centre(row: Sequence[Any]) -> Vec:
    """The centre of a row's top face (its local up face) in plan space."""
    probe = list(row)
    probe[COL[F_SHAPE]], probe[COL[F_SX]], probe[COL[F_SY]] = sr.SHAPE_BOX, PROBE_SIZE, PROBE_SIZE
    pts = sorted(sr.corners(probe), key=lambda p: p[2])
    top = pts[len(pts) // 2:]
    return (sum(p[0] for p in top) / len(top), sum(p[1] for p in top) / len(top), sum(p[2] for p in top) / len(top))


def _finish_key(row: Sequence[Any]) -> str:
    return str(row[COL[F_FINISH]]).split(sr.FINISH_TONE_SEP)[0]


def is_member(row: Sequence[Any], height: Callable[[float, float], float], v: FlagValues) -> bool:
    if row[COL[F_SZ]] < v.depth - v.tol or row[COL[F_SX]] < v.length:
        return False
    top = top_centre(row)
    return abs(top[2] - height(top[0], top[1])) <= v.tol


def _rows_of(found: list[int]) -> str:
    return "" if len(found) == 0 else " (rows %s)" % ", ".join("%d" % i for i in found[:MAX_LISTED])


def flag_lines(rows: Sequence[Sequence[Any]], height: Callable[[float, float], float], v: FlagValues) -> list[Check]:
    """Every row locked (flagged "s", decor ones too); structural members not "d"; glow rows "d"; every row stamped with
    Meta."""
    found: dict[str, list[int]] = {k: [] for k in KINDS + tuple(BAD + k for k in KINDS) + (UNLOCKED, UNSTAMPED)}
    for i, row in enumerate(rows, start=1):
        flags, key = str(row[COL[F_FLAGS]]), _finish_key(row)
        s, d = sr.FLAG_STRUCTURAL in flags, sr.FLAG_DECOR in flags
        if not s:
            found[UNLOCKED].append(i)
        if row[COL[F_META]] == 0:
            found[UNSTAMPED].append(i)
        if key == v.glow:
            kind, bad = GLOW, not d
        elif key == v.brass:
            kind, bad = BRASS, False
        elif is_member(row, height, v):
            kind, bad = MEMBER, not s or d
        else:
            continue
        found[kind].append(i)
        if bad:
            found[BAD + kind].append(i)
    f = {k: len(x) for k, x in found.items()}
    return [(f[BAD + MEMBER] == 0, "roof structural flags: %d members on the deck line, %d not flagged structural or "
             "flagged decor%s" % (f[MEMBER], f[BAD + MEMBER], _rows_of(found[BAD + MEMBER]))),
            (f[BAD + GLOW] == 0, "roof decor flags: %d glow rows, %d not decor%s; %d brass rows"
             % (f[GLOW], f[BAD + GLOW], _rows_of(found[BAD + GLOW]), f[BRASS])),
            (f[UNSTAMPED] == 0, "roof meta: %d of %d Roof rows without a Meta row%s"
             % (f[UNSTAMPED], len(rows), _rows_of(found[UNSTAMPED]))),
            (f[UNLOCKED] == 0, "roof structural lock: %d of %d Roof rows without the flag%s"
             % (f[UNLOCKED], len(rows), _rows_of(found[UNLOCKED])))]


# --------------------------------------------------------------------------------------------- the runtime glue
def build(w: Any, shell: Any, dims: Any, curves: Any = None) -> None:
    return None


def _parts(tables: dict[str, Any]) -> list[list[Any]]:
    if sr.KEY_PARTS not in tables:
        return []
    return sr.reader(tables).decoded()[sr.KEY_PARTS]


def module_rows(tables: dict[str, Any]) -> Optional[list[tuple[str, Optional[int]]]]:
    """Each roof module's Parts rows from the section's MODULE_ROWS, in MODULES' order (None: not written), or None
    when the tables carry no MODULE_ROWS."""
    ranges = tables.get(roof.MODULE_ROWS)
    if ranges is None:
        return None
    out: list[tuple[str, Optional[int]]] = []
    for name in roof.MODULES:
        r = ranges.get(name)
        out.append((name, None if r is None else r[1] - r[0] + 1))
    return out


def owner_fn(counts: Sequence[tuple[str, Optional[int]]], total: int) -> tuple[OwnerOf, bool]:
    """Row index -> the module that wrote it, and whether the rebuilt counts add up to the section's rows."""
    ends, run = [], 0
    for name, n in counts:
        run += 0 if n is None else n
        ends.append((run, name))
    if run != total:
        return (lambda i: ROOF), False

    def owner(i: int) -> str:
        return next(name for end, name in ends if i <= end)

    return owner, True


def _zone(c: Sequence[float], size: Sequence[float], yaw: float) -> Box3:
    rect = roof_pieces.rect_corners((c[0], c[1]), size[0], size[1], yaw)
    return (min(q[0] for q in rect), min(q[1] for q in rect), c[2] - size[2] / 2,
            max(q[0] for q in rect), max(q[1] for q in rect), c[2] + size[2] / 2)


def seat_zones(ctx: Any, ins: Any) -> list[Box3]:
    """Each seat box (seoul_roof_fit.seat_boxes: every spring's end box and shoe) as its plan-
    aligned bounding box."""
    return [_zone(c, size, yaw) for _, (c, size, yaw), _ in fit.seat_boxes(ctx, ins, roof.springs_of(ins))]


def grown_zones(zones: Sequence[Box3], pad: float) -> list[Box3]:
    """The seat zones grown by pad on every side."""
    return [(z[0] - pad, z[1] - pad, z[2] - pad, z[3] + pad, z[4] + pad, z[5] + pad) for z in zones]


def production_tags(prod: dict[str, Any], dims: Any, exposed: Sequence[str] = ()) -> dict[str, str]:
    """Archive id -> peer class for the Production rows the rules tell apart (any other is PEER_RIG); exposed the ids
    of the rig envelopes carrying s3's Exposed field. s3's rig module is read here, in the checks only."""
    rig = importlib.import_module(roof.RIG_MODULE)
    table = prod.get(rig.RIG, {})
    tags = {i: PEER_EXPOSED for i in exposed}
    tags.update({e[ID]: PEER_RING for e in table.get(rig.RIG_RINGS, [])})
    tags.update({e[ID]: PEER_HANGER for e in table.get(rig.RIG_HANGERS, [])})
    tags.update({e[rig.HANGER_SADDLE][rig.SADDLE_ID]: PEER_HANGER for e in table.get(rig.RIG_HANGERS, [])
                 if rig.HANGER_SADDLE in e})
    for t in table.get(rig.RIG_TRUSSES, []):
        for key in (rig.TRUSS_CHORDS, rig.TRUSS_VERTICALS, rig.TRUSS_DIAGONALS):
            tags.update({e[ID]: PEER_TRUSS for e in t[key]})
    tags.update({i: PEER_DROPPED for i in dims.DROPPED_RIG})
    return tags


def _model_names(models: Sequence[Sequence[Any]], index: int) -> list[str]:
    """A Models row's name and each of its parents' names, nearest first (index 0: none)."""
    out = []
    while index != 0:
        out.append(models[index - 1][MODEL_NAME])
        index = models[index - 1][MODEL_PARENT]
    return out


def peer_solids(tables: dict[str, Any], owner: str, tag_of: Callable[[str, str], str], region: Box3, pad: float,
                zones: Sequence[Box3], family: Optional[fr.Family] = None,
                housed: Optional[Mapping[str, Sequence[Range]]] = None) -> list[Solid]:
    """A section's rows within pad of the region (the box round the Roof rows) as Solids, tag_of(archive id, Meta
    component) their class, but a row in the wall's fork family (when family is passed) classed by seoul_roof_fork_rules.in_family; a
    row is first kept or left by its bounding sphere, before its corners are found. A PEER_RIG row whose archive id is
    in housed (seoul_roof_fit.housed_ranges) is split by housed_pieces."""
    if sr.KEY_PARTS not in tables:
        return []
    decoded = sr.reader(tables).decoded()
    meta = decoded[sr.KEY_META]
    names: dict[int, list[str]] = {}
    out: list[Solid] = []
    for i, row in enumerate(decoded[sr.KEY_PARTS], start=1):
        c = (row[COL[F_CX]], row[COL[F_CY]], row[COL[F_CZ]])
        half = math.sqrt(row[COL[F_SX]] ** 2 + row[COL[F_SY]] ** 2 + row[COL[F_SZ]] ** 2) / 2
        if not _touch((c[0] - half, c[1] - half, c[2] - half, c[0] + half, c[1] + half, c[2] + half), region, pad):
            continue
        m = meta[row[COL[F_META]] - 1] if row[COL[F_META]] != 0 else None
        tag = ""
        if family is not None and m is not None:
            model = row[COL[F_MODEL]]
            if model not in names:
                names[model] = _model_names(decoded[sr.KEY_MODELS], model)
            tag = fr.in_family(family, names[model], m[META_COMPONENT])
        if tag == "":
            tag = tag_of("", "") if m is None else tag_of(m[META_SOURCE], m[META_COMPONENT])
        solid = solid_of(row, owner, i, tag, zones)
        if housed is not None and m is not None and tag == PEER_RIG and m[META_SOURCE] in housed:
            out += housed_pieces(solid, housed[m[META_SOURCE]], zones)
        else:
            out.append(solid)
    return out


def _terraces(tables: dict[str, Any], ins: Any) -> list[Terrace]:
    out = []
    for t in ins.towers:
        terrace = fit.terrace_outline_of(tables, t.key)
        if terrace is not None:
            out.append(Terrace(t.key, terrace[0], terrace[1]))
    return out


def _probes(shell: Any) -> list[Probe]:
    out = [Probe("the stage's centre", shell.root, shell.params.centre_z)]
    n = len(shell.seats)
    for k in range(len(shell.edges)):
        c = shell.mouth_crown(k)
        out.append(Probe("mouth %s-%s's crown" % (shell.seats[k].key, shell.seats[(k + 1) % n].key), (c[0], c[1]),
                         shell.params.mouth_crown_z))
    return out


def fork_family(ctx: Any) -> Optional[fr.Family]:
    """The wall's fork family and its measured clearances (seoul_roof_fork_rules.family over WALL_FORKS), or None
    while that module is not yet written (every Stadium row then keeps OPEN_BAND_MIN)."""
    forks = stadium.sibling(WALL_FORKS, log=None)
    return None if forks is None else fr.family(forks, ctx)


def roof_tags(tables: dict[str, Any]) -> dict[int, str]:
    """Each Roof row (1-based) of the mouth edge beams, the tower edges and the return's trim -> its class
    (seoul_roof_fork_rules' ROOF_MOUTH_BEAM, ROOF_MOUTH_TRIM, ROOF_TOWER_EDGE; seoul_roof_tower_rules'
    ROOF_RETURN_TRIM), by its Meta source id's role (seoul_roof_edges' house ids) and its Meta component."""
    if sr.KEY_PARTS not in tables:
        return {}
    decoded = sr.reader(tables).decoded()
    meta = decoded[sr.KEY_META]
    out = {}
    for i, row in enumerate(decoded[sr.KEY_PARTS], start=1):
        if row[COL[F_META]] == 0:
            continue
        m = meta[row[COL[F_META]] - 1]
        role = tr.role_of(m[META_SOURCE])
        tag = (fr.roof_class(role, m[META_COMPONENT], ROOF_ROLES) or
               tr.roof_class(role, m[META_COMPONENT], edges.H_RETURN, MOUTH_TRIM))
        if tag != "":
            out[i] = tag
    return out


def _clearance(ctx: Any, ins: Any, dims: Any, solids: list[Solid], zones: list[Box3],
               family: Optional[fr.Family]) -> list[Check]:
    v = Values(dims.OPEN_BAND_MIN, ins.slot_w, dims.RING_CLEAR, dims.FIXTURE_CLEAR, dims.BEAM_GAP, JOINT_TOL,
               reveal=edges.LINE_REVEAL)
    if family is not None:
        v = v._replace(rib=family.rib, tower_edge=family.tower_edge)
    peers: list[Solid] = []
    housed: Mapping[str, Sequence[Range]] = {}
    if len(solids) > 0:
        region = (min(s.box[0] for s in solids), min(s.box[1] for s in solids), min(s.box[2] for s in solids),
                  max(s.box[3] for s in solids), max(s.box[4] for s in solids), max(s.box[5] for s in solids))
        envelopes = roof.rig_envelopes(ctx)
        exposed = [e[ID] for e in envelopes if fit.EXPOSED in e]
        tags = production_tags(ctx.tables.get(PRODUCTION, {}), dims, exposed)
        housed = fit.housed_ranges(ctx, envelopes)
        near_seats = grown_zones(zones, 2 * v.slot)   # brief 46 item 15: Towers rows within two slot widths of a
                                                      # seat count as at that seat
        for key, tag_of, seats in ((STADIUM, lambda *_: PEER_DRUM, zones), (TOWERS, tr.tower_tag, near_seats),
                                   (PRODUCTION, lambda source, _: tags.get(source, PEER_RIG), zones)):
            peers += peer_solids(ctx.tables.get(key, {}), key, tag_of, region, reach(v), seats,
                                 family if key == STADIUM else None, housed if key == PRODUCTION else None)
    return (clearance_lines(solids, peers, v) + housed_line(housed, peers) +
            terrace_lines(solids, _terraces(ctx.tables, ins), dims.TERRACE_HEADROOM))


def checks(ctx: Any, tables: dict[str, Any], shell: Any, dims: Any) -> list[Check]:
    ins = roof.inputs(ctx)
    rows = _parts(tables)
    recorded = module_rows(tables)
    counts = [(name, None) for name in roof.MODULES] if recorded is None else recorded
    counts = [(name, n) for name, n in counts if name != OWN_MODULE]
    owner, attributed = owner_fn(counts, len(rows))
    zones = seat_zones(ctx, ins)
    family = fork_family(ctx)
    tags = roof_tags(tables)
    solids = [solid_of(row, owner(i), i, tags.get(i, ""), zones) for i, row in enumerate(rows, start=1)]
    bands = [TowerBand(t.key, t.outline_at, dims.TOWER_SAMPLES, _held_outlines(t)) for t in ins.towers]
    out = _clearance(ctx, ins, dims, solids, zones, family)
    out += tower_lines(solids, bands, ins.slot_w, JOINT_TOL)
    fins = [FinBand(t.key, t.fins.stone, dims.TOWER_SAMPLES) for t in ins.towers if t.fins is not None]
    out += (fin_lines(solids, fins, FIN_OWNERS, JOINT_TOL) if attributed else
            [(INFO, "roof out of the fins: the rows can't be told apart by module, so none is measured")])
    out += overlap_lines(rows, owner, JOINT_TOL, leftovers_of(shell, dims))
    if not attributed:
        why = ("the tables carry no %s" % roof.MODULE_ROWS if recorded is None else
               "its counts (%d) don't add up to the section's %d" % (sum(n or 0 for _, n in counts), len(rows)))
        out.append((INFO, "roof rows by module: %s, so every row is named %s" % (why, ROOF)))
    out += budget_lines(counts, len(rows), dims.BUDGET_MIN, dims.BUDGET_MAX)
    out += height_lines(solids, _probes(shell), dims.skin_up(), HEIGHT_TOL)
    out += lowest_lines(solids, tables.get(roof.LOWEST_KEY), roof.dry_zone_of(ins)[roof.DZ_ZMAX], JOINT_TOL)
    fv = FlagValues(dims.RIB_H, dims.NODE_W, sr.FINISH_PALETTE + dims.GLOW, sr.FINISH_PALETTE + dims.BRASS, MEMBER_TOL)
    return out + flag_lines(rows, shell.height, fv)
