"""The stadium roof's deck module (brief 42 answers 121, 126 and 130; b1's section `Roof`): the pale oak sarking boards
lying on the lattice's tops, so the roof's underside reads as oak between the ribs (answer 121's "curved pale oak ribs
in a crossing lattice", answer 126's "steady warm uplight on the oak underside").
The suite: python3 studio/context/tests/seoul_roof_deck_test.py

What it builds (plan studs, z above the street; every size from seoul_roof_dims, Kit.Detail or named below)
- The layer: seoul_roof_dims' deck, S to S + dims.DECK_T, on the ribs' tops (S) and under the skin (S + DECK_T). Each
  board is flat, a chord: its underside runs between its two end lines, each through S's point on the run's axis at
  the board's end, lifted along S's normal until S stays under the underside over the board's footprint (sampled on a
  FIT_GRID grid, FIT_MARGIN / 2 to spare; the rise split between the ends by where S stands highest, CHAIN_ROUNDS
  rounds), its across direction square to S's normal at its plan centre. It is DECK_T less DECK_SAG_SHARE of DECK_T
  less SKIN_DIP thick, so while S strays from its plane by at most that share less FIT_MARGIN over the footprint, the
  whole board lies inside the layer and under the skin's plates, which dip up to SKIN_DIP under its line.
  A board that would still meet a lattice part or a member's row past PEN_TOL (a member's top standing over S: a spine's
  spring end keeps its height) has its underside lifted along its normal by what it meets (_add_lifts, LIFT_ROUNDS
  rounds), thinner by the lift down to LIFT_THIN_MIN of its thickness so its top stays under the skin's plates. A
  board still meeting a rib's fill after those rounds (a fill's sliver reaching farther into it than the sliver is
  thick, so each round lifts it by the overlap the solids test reads, short of the reach) has its region clipped
  COPLANAR_SET clear of the fill's corners by whichever cut along its run or across it keeps the most of the board
  (_clear, CLEAR_ROUNDS rounds); slivers left under COPLANAR_SET go as any board's do.
- The cover: each lobe of seoul_roof_lattice.lobe_bounds whole, over its members' tops (every member's top is on S, so
  the layer above it is the deck's: the boards run to the spines' lines, each mouth's edge line chord by chord at
  dims.EDGE_SAMPLES and each tower edge's chain, and the skin never stands off the deck over a member), less the
  crown hub dims.HUB_CLEAR round the root; every face a plumb plane, consecutive faces mitred (a step between
  near-parallel ones), a face whose edge would run backward left out (cover()).
- The runs: one board run per bay of the lobe's first rib family (seoul_roof_lattice.ribs; each bay, the one between the
  spine's line and rib 1 too, laid along its two sides' bisector), and, past the family's last rib where no first rib
  bounds a bay, parallel strips dims.RIB_PITCH wide laid along that last rib. A run's sides keep SEAM_W / 2 off each
  rib's and the spine's plumb centre plane (so the seam between two runs sits on the rib's top, or the spine's) and its
  boards are at most BOARD_L long, short enough that their sides stay over the rib's top (the fan's taper), split in
  two while S strays from a board's plane past the share and the halves stay at least BOARD_MIN long.
- The joints: consecutive boards of a run butt, no reveal: the earlier board's end square on the joint, the later
  board's every corner on its end face or past it. Two narrow boards (at least CHAIN_ASPECT times as long as wide)
  share their end line and keep their sides even about the run's axis (unless that alone would make a board a misfit),
  so they meet on one line in plane, height and centre; any other end lifts on its own. Within a board, two bars in
  line that share a side line run as one box over the narrower's width (_align).
- The ends: a board's corners all stay FACE_SET inside the cover's plumb faces, the outermost there (the conservative
  side of its top and underside), so its ends lie flush on the roof's edge, a spine's line or the hub; where a face
  crosses the board obliquely the board is a box and the oak wedges filling to the face (the board's region cut at
  its outline's corners into trapezoids, each a box and up to two right-angled wedges in the board's plane).
- The fins' holes: a part entering a kit tower's fin (NEEDLE's drum-side fin rises through the roof) is left out, so
  the deck stops COPLANAR_SET off its faces (seoul_roof_fin_holes; its curb, seoul_roof_curb, covers the rim).
- Misfits: a board still over the share at BOARD_MIN, or over a crease of S (a bend sharper than a BOARD_MIN board
  can follow within the share, Sizes.crease), is kept at that size and listed with its plan point (WARN): S's creases
  along the tower edges are the shell's to smooth, never worked round with smaller boards. Their count and places are
  held to dims.ACCEPT_MISFIT_BOARDS (brief 46 item 26).

Models: DeckNN (MODEL_DECK, Atomic, parent 0), filled in build order (lobe by lobe: the first family's bays from the
spine, then the strips) with at most seoul_plan.CHUNK parts each. Meta: source id BOARD_ID (lobe, pass, bay, board)
for every part of a board; group ribs.GROUP, components C_BOARD (its boxes) and C_BOARD_CUT (its wedges), placement
the model's name. Every board part is structural (locked): the skin bears on it.

API (seoul_roof's module contract)
    build(w, shell, dims, curves=None) -> None: writes the deck through w. curves: seoul_roof.spine_curves' records
        (each spine's section, in the shell's order); without them nothing is written and a PENDING line is printed.
    checks(ctx, tables, shell, dims) -> [(passed, message)]: on the deck built with the spine sections of
        seoul_roof.spine_curves_of(seoul_roof.inputs(ctx)), against seoul_roof_ribs.lattice's parts and the rows the
        spines and edges modules (MEMBER_MODULES) build (brief 46 item 14: the real members): every board corner inside the layer within LAYER_TOL; every point of the cover on a COVER_STEP
        grid under a board, a rib's top or within COVER_TOL of a board; no coplanar overlap and no interpenetration
        beyond PEN_TOL among the deck's parts or with the lattice's parts and the members' rows; every model at
        most seoul_plan.CHUNK parts; the part count (INFO). What another owner's geometry causes is listed by place
        (WARN) instead of failing: parts of misfit boards and points open within BOARD_MIN of one (S's creases),
        meetings with lattice parts standing over S (the deck line every member's top keeps to), and open points on a
        seam's rib line where the lattice has no rib top. `tables` is not read.
    deck(shell, dims, spines, curves=None) -> Deck: the pure layout build writes and checks read; curves (the spine
        curves) let the boards lift over the members' rows as well as the lattice's (built once per shell, dims and
        spines, seoul_memo.on_object); spines each seat's (w, h).
    cover(shell, dims, spines) -> [Poly]: each lobe's cover outline (plan points, each with the plumb face its edge to
        the next lies on).
"""
from __future__ import annotations

import importlib
import math
from typing import Any, NamedTuple, Optional, Sequence

import seoul_memo
import seoul_roof_geom as geom
import seoul_roof_lattice as lattice
import seoul_roof_deck_joints as joints_of   # the board joints under the joints gate
import seoul_roof_fin_holes as fin_holes
import seoul_roof_ribs as ribs
import seoul_roof_ribs_corner as corr   # the gate's corner measure's boxes
import seoul_roof_ribs_layout as rlay
import seoul_rows as rows
import seoul_stadium_checks as sc

Vec = tuple[float, float, float]
P2 = geom.Point2
Check = tuple[bool, str]

# --- names ---------------------------------------------------------------------------------------------------------
MODEL_DECK = "Deck%02d"
DECK_MEMO = "roof_deck"   # seoul_memo.on_object's name for deck's boards on its shell
BOARD_ID = "house.roof.deck.%d.%d.%03d.%03d"   # lobe, pass (PASS_FAN or PASS_STRIP), bay, board from the run's start
C_BOARD, C_BOARD_CUT = "deck_board", "deck_board_cut"
MEMBER_MODULES = ("seoul_roof_spines", "seoul_roof_edges")   # the modules whose rows are the members the boards run over
PASS_FAN, PASS_STRIP = 0, 1                   # the first family's bays, the strips past its last rib
PENDING, WARN, INFO = ribs.PENDING, ribs.WARN, ribs.INFO
LOCKED = rows.FLAG_STRUCTURAL
# the counts' keys
N_RUNS, N_BOARDS, N_BOXES, N_WEDGES = "runs", "boards", "boxes", "wedges"
N_SPLIT, N_MISFIT, N_DROPPED = "boards split for S's curve", "misfits", "slices under COPLANAR_SET left out"
N_EMPTY = "boards with no cover in their window"
N_FIN = "parts left out round a kit tower's fin"
N_CLEARED = "boards clipped clear of a rib's fill"

# --- sizes (each derived from dims or Kit; the shares are the design's proportions) ---------------------------------
DECK_SAG_SHARE = 0.5      # S strays at most this share of dims.DECK_T from a board's plane; the board is the rest thick,
                          # less SKIN_DIP
BOARD_L = 16.0            # a board at most this long along its run (about 5 m, a sarking board's length)
BOARD_MIN = 4.0           # a board splits for S's curve no shorter than this; under it the misfit is reported
FIT_GRID = 8              # S sampled on this many steps each way over a board's footprint (and at its corners)
SPLIT_ROUNDS = 8          # rounds of splitting a run's boards for S's curve (and of halving an empty trapezoid)
FIT_ROUNDS = 4            # rounds of a flat board's fit (its underside's height moves its conservative faces)
WINDOW_ROUNDS = 3         # rounds of settling a board's ends and sides against each other
CHAIN_ROUNDS = 8          # rounds of lifting a run's end lines until every board's underside clears S
OWNER_STRIDE = 1000       # an owner's number: (pass * OWNER_STRIDE + bay) * OWNER_STRIDE + board, over any real count
HUB_STEP_DEG = 15.0       # the crown hub's clearance circle in chords of at most this much bearing (circumscribed)
MITER_MIN_DEG = 1.0       # consecutive faces closer to parallel than this join by a step, not a mitre
COVER_STEP = 2.0          # the cover check's grid
COVER_CELL = 8.0          # the cover check's plan hash
BIG = 1.0e6               # an open end of a board's window
LIFT_THIN_MIN = 0.25      # a lifted board keeps at least this share of its thickness
LIFT_STEP = sc.kit_detail("JOINT_TOL")   # consecutive boards' lifts differ by at most this, their centre lines
                          # within half of it (seoul_roof_deck_joints)
LIFT_ROUNDS = 4           # rounds of lifting boards off what they meet (a lift can change the axis their overlap reads on)
CLEAR_ROUNDS = 2          # rounds of clipping boards clear of the fills they still meet (a clipped edge can reach another)
CHAIN_SHARE = 0.5         # a construction parameter: a board at least this share of a joint member's aspect
                          # (Kit.Detail.JOINT_ASPECT) long for its width shares its end lines with such neighbours, so
                          # boards near the gate's member length already meet it on one line before they reach it
SAGITTA_DIV = 8.0         # a chord L long on a curve bending k per stud stands k L^2 / SAGITTA_DIV off it

SEAM_W = sc.kit_detail("SEAM_W")
BAR_ASPECT = sc.kit_detail("JOINT_ASPECT")   # a box at least this many times as long as wide is a joint member (bar)
CHAIN_ASPECT = CHAIN_SHARE * BAR_ASPECT   # a construction parameter: the aspect CHAIN_SHARE gives (above)
COPLANAR_SET = ribs.COPLANAR_SET
SKIN_DIP = 3 * COPLANAR_SET   # a skin plate strays half seoul_roof_skin.SAG_MAX (2 COPLANAR_SET) under the boards' line:
                              # the board's top stays under it, COPLANAR_SET to spare so the two never share a plane
JOINT_TOL = ribs.JOINT_TOL
PEN_TOL = ribs.PEN_TOL
COVER_TOL = SEAM_W        # a point within one reveal of a board is covered
LAYER_TOL = JOINT_TOL
FIT_TOL = JOINT_TOL / 10  # a board's fit is settled when its underside moves less than this
FIT_MARGIN = 2 * LAYER_TOL   # the fit keeps this much of the layer spare for S between its samples: the underside
                             # half of it over S's highest sample, the stray half of it under the share
SLICE_MIN = COPLANAR_SET  # a board piece thinner than this is left out
FACE_SET = COPLANAR_SET   # a board stops this short of a cover face: flush to the eye, never in its plane
MEMBER_DEPTH = 0.0        # a cover face's depth inside its lobe boundary: on it, the boards over the members' tops
TOWER_DEPTH = 4 * COPLANAR_SET   # and at a tower edge this far inside it: a board's height spans the tower's lean, and
                                 # the slot to the tower's glass stays whole
BOX_CORNERS = 8           # seoul_rows.corners of a box (4 * (+X) + 2 * (+Y) + (+Z)); its underside's are at local -Y
BOX_BOTTOM = (0, 1, 4, 5)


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


def _dot2(a: Sequence[float], b: Sequence[float]) -> float:
    return a[0] * b[0] + a[1] * b[1]


def _cross2(a: Sequence[float], b: Sequence[float]) -> float:
    return a[0] * b[1] - a[1] * b[0]


def _left(d: P2) -> P2:
    return (-d[1], d[0])


def _along(p: P2, d: P2, k: float) -> P2:
    return (p[0] + d[0] * k, p[1] + d[1] * k)


# --------------------------------------------------------------------------------------------- records
class Face2(NamedTuple):
    """A plumb half-plane in plan: m . (p - q) >= 0 inside (m unit)."""
    m: P2
    q: P2


Poly = list[tuple[P2, Optional[Face2]]]   # CCW points, each with the face its edge to the next lies on (None: a clip)


class Sizes(NamedTuple):
    t: float                # a board's thickness
    sag: float              # S's stray from a board's plane, at most
    rib_w: float
    oak: str
    crease: float           # S bending more sharply than this (per stud) is a crease: its stray over a BOARD_MIN chord
                            # passes the share (sagitta = bend L^2 / 8)


def sizes(dims: Any) -> Sizes:
    sag = dims.DECK_T * DECK_SAG_SHARE
    return Sizes(dims.DECK_T - sag - SKIN_DIP, sag, dims.RIB_W, rows.FINISH_PALETTE + dims.OAK,
                 SAGITTA_DIV * sag / (BOARD_MIN * BOARD_MIN))


class Bay(NamedTuple):
    lobe: int
    pass_: int
    index: int
    mid: P2                 # a point on the run's axis (x = 0 there)
    axis: P2                # the run's plan direction
    sides: tuple[Face2, Face2]   # each side's line (a rib's, the spine's or a strip's), m into the bay
    taper: float            # the tangent of the widest angle between the axis and a side
    poly: Poly              # the cover inside the bay (with a margin past its sides)


class Frame(NamedTuple):
    o: Vec                  # S's point at the board's plan centre
    t: Vec                  # along the run, in S's tangent plane
    b: Vec                  # across (n x t)
    n: Vec                  # S's normal


class Board(NamedTuple):
    sid: str
    centre: P2
    length: float           # its plan length along the run
    sag: float              # S's stray from its plane over its footprint
    bend: float             # S's sharpest bend over it (per stud)
    misfit: bool
    parts: list[rlay.Part]


class Deck(NamedTuple):
    parts: list[rlay.Part]
    boards: list[Board]
    counts: dict[str, int]
    cover: list[Poly]
    fin_cut: tuple[fin_holes.Dropped, ...] = ()   # the parts a fin's hole left out (seoul_roof_fin_holes)


# --------------------------------------------------------------------------------------------- the cover
def _face_on(a: P2, b: P2, depth: float) -> Face2:
    """The inner face `depth` inside the edge a -> b of a CCW outline (inside on its left)."""
    m = _left(geom.unit2((b[0] - a[0], b[1] - a[1])))
    return Face2(m, _along(a, m, depth))


def _meet(f: Face2, g: Face2) -> Optional[P2]:
    """Where two faces' lines meet, or None when they are closer to parallel than MITER_MIN_DEG."""
    den = _cross2(f.m, g.m)
    if abs(den) < math.sin(math.radians(MITER_MIN_DEG)):
        return None
    cf, cg = _dot2(f.m, f.q), _dot2(g.m, g.q)
    return ((cf * g.m[1] - cg * f.m[1]) / den, (f.m[0] * cg - g.m[0] * cf) / den)


def _chord_face(p: P2, q: P2) -> Face2:
    return Face2(_left(geom.unit2((q[0] - p[0], q[1] - p[1]))), p)


def _circle_hits(f: Face2, d: P2, root: P2, r: float) -> Optional[tuple[P2, P2]]:
    """The line of face f (direction d) meets the circle (root, r): its two points in d's order, or None."""
    rel = (f.q[0] - root[0], f.q[1] - root[1])
    b = _dot2(rel, d)
    disc = b * b - (_dot2(rel, rel) - r * r)
    if disc <= 0:
        return None
    k = math.sqrt(disc)
    return _along(f.q, d, -b - k), _along(f.q, d, -b + k)


def _hub(root: P2, last: Face2, d_last: P2, first: Face2, d_first: P2, hub: float) -> list[Face2]:
    """The faces round the crown hub, from the incoming spine face (last) round to the outgoing one (first): chords
    circumscribing the circle of radius `hub`, clockwise about the root (none when a face misses the circle)."""
    step = math.radians(HUB_STEP_DEG)
    rc = hub / math.cos(step / 2)
    a, b = _circle_hits(last, d_last, root, rc), _circle_hits(first, d_first, root, rc)
    if a is None or b is None:
        return []
    pa, pb = a[0], b[1]
    ta = math.atan2(pa[1] - root[1], pa[0] - root[0])
    span = geom.ccw_from(math.atan2(pb[1] - root[1], pb[0] - root[0]), ta)
    n = max(1, math.ceil(span / step))
    pts = [pa] + [(root[0] + rc * math.cos(ta - span * i / n), root[1] + rc * math.sin(ta - span * i / n))
                  for i in range(1, n)] + [pb]
    return [_chord_face(p, q) for p, q in zip(pts, pts[1:])]


def _foot(f: Face2, v: P2) -> P2:
    """The point of f's line nearest v."""
    return _along(v, f.m, _dot2(f.m, (f.q[0] - v[0], f.q[1] - v[1])))


def _faces(shell: geom.Shell, dims: Any, spines: Sequence[tuple[float, float]], k: int, hub: float) -> list[Face2]:
    """Lobe k's inner faces in order round it: the hub's chords, then each boundary edge's face on the edge itself (the
    spines' lines, the edge lines and, TOWER_DEPTH in, the tower edges: every member's top is on S, so the boards run over it and the
    skin never stands off the deck there), a step between two near-parallel faces at different depths, one face for
    two on one line. A tower edge's faces stand TOWER_DEPTH inside it. spines (each seat's (w, h)) is accepted for the contract and not read."""
    bounds = lattice.lobe_bounds(shell, k, dims.EDGE_SAMPLES)
    faces = [_face_on(b.a, b.b, TOWER_DEPTH if b.kind == geom.TOWER_KIND else MEMBER_DEPTH) for b in bounds]
    dirs = [geom.unit2((b.b[0] - b.a[0], b.b[1] - b.a[1])) for b in bounds]
    out = _hub(shell.root, faces[-1], dirs[-1], faces[0], dirs[0], hub)
    for i, f in enumerate(faces):
        prev = out[-1] if len(out) > 0 else None
        if prev is not None and _meet(prev, f) is None and _dot2(prev.m, f.m) > 0:
            a, b = _foot(prev, bounds[i].a), _foot(f, bounds[i].a)
            if math.dist(a, b) <= JOINT_TOL:
                continue
            out.append(_chord_face(a, b))
        out.append(f)
    return out


def _corners(fs: list[Face2]) -> list[P2]:
    out = []
    for i, f in enumerate(fs):
        p = _meet(fs[i - 1], f)
        out.append(_foot(f, fs[i - 1].q) if p is None else p)
    return out


def _outline(fs: list[Face2]) -> Poly:
    """The outline the faces bound in order: each corner where consecutive faces meet, a face whose edge would run
    backward (shorter than its neighbours' offsets allow) left out, one at a time."""
    fs = list(fs)
    for _ in range(len(fs)):
        pts = _corners(fs)
        runs = [_dot2((pts[(i + 1) % len(fs)][0] - pts[i][0], pts[(i + 1) % len(fs)][1] - pts[i][1]),
                      (f.m[1], -f.m[0])) for i, f in enumerate(fs)]
        worst = min(range(len(fs)), key=lambda i: runs[i])
        if runs[worst] >= -geom.EPS:
            return [(p, f) for p, f in zip(pts, fs)]
        fs.pop(worst)
    raise ValueError("seoul_roof_deck: a lobe's cover outline did not settle")


def cover(shell: geom.Shell, dims: Any, spines: Sequence[tuple[float, float]]) -> list[Poly]:
    return [_outline(_faces(shell, dims, spines, k, dims.HUB_CLEAR)) for k in range(len(shell.seats))]


def clip(poly: Poly, f: Face2, label: Optional[Face2]) -> Poly:
    """The polygon cut to f's inside (Sutherland-Hodgman); the new edges along f's line carry `label`."""
    out: Poly = []
    n = len(poly)
    for i in range(n):
        p, lab = poly[i]
        q = poly[(i + 1) % n][0]
        fp = _dot2(f.m, (p[0] - f.q[0], p[1] - f.q[1]))
        fq = _dot2(f.m, (q[0] - f.q[0], q[1] - f.q[1]))
        if fp >= 0:
            out.append((p, lab))
        if (fp >= 0) != (fq >= 0):
            x = (p[0] + (q[0] - p[0]) * fp / (fp - fq), p[1] + (q[1] - p[1]) * fp / (fp - fq))
            out.append((x, label if fp >= 0 else lab))
    return out


# --------------------------------------------------------------------------------------------- the bays
def _side(origin: P2, d: P2, toward: P2) -> Face2:
    """The plumb line through origin along d, its normal toward the direction `toward`."""
    m = _left(d)
    if _dot2(m, toward) < 0:
        m = (-m[0], -m[1])
    return Face2(m, origin)


def _bay_poly(lobe_cover: Poly, sides: tuple[Face2, Face2], margin: float) -> Poly:
    poly = lobe_cover
    for f in sides:
        poly = clip(poly, Face2(f.m, _along(f.q, f.m, -margin)), None)
    return poly


def bays(shell: geom.Shell, dims: Any, k: int, firsts: Sequence[lattice.Line], lobe_cover: Poly) -> list[Bay]:
    """Lobe k's runs in order: its first family's bays from the spine's, then the strips past the last rib."""
    if len(firsts) == 0:
        raise ValueError("seoul_roof_deck: lobe %d has no first family rib to lay its runs by" % k)
    f = lattice.focus(shell, k)
    spine = geom.unit2((shell.root[0] - f[0], shell.root[1] - f[1]))
    dirs = [spine] + [geom.unit2((ln.b[0] - ln.a[0], ln.b[1] - ln.a[1])) for ln in firsts]
    margin = dims.RIB_W
    out = []
    for j in range(len(dirs) - 1):
        d0, d1 = dirs[j], dirs[j + 1]
        axis = geom.unit2((d0[0] + d1[0], d0[1] + d1[1]))
        sides = (_side(f, d0, d1), _side(f, d1, d0))
        taper = max(abs(_cross2(axis, d0)), abs(_cross2(axis, d1)))
        out.append(Bay(k, PASS_FAN, j, f, axis, sides, taper, _bay_poly(lobe_cover, sides, margin)))
    last = dirs[-1]
    beyond = _side(f, last, (-dirs[-2][0], -dirs[-2][1])).m   # away from the rib before it
    reach = max([_dot2(beyond, (p[0] - f[0], p[1] - f[1])) for p, _ in lobe_cover] + [0.0])
    pitch = dims.RIB_PITCH
    for i in range(math.ceil(reach / pitch)):
        near, far = _along(f, beyond, i * pitch), _along(f, beyond, (i + 1) * pitch)
        sides = (Face2(beyond, near), Face2((-beyond[0], -beyond[1]), far))
        poly = _bay_poly(lobe_cover, sides, margin)
        if len(poly) >= 3:
            out.append(Bay(k, PASS_STRIP, i, _along(f, beyond, (i + 0.5) * pitch), last, sides, 0.0, poly))
    return out


# --------------------------------------------------------------------------------------------- a board's frame
def _plan(fr: Frame, s: float, w: float, h: float) -> Vec:
    return _add(_add(_add(fr.o, _mul(fr.t, s)), _mul(fr.b, w)), _mul(fr.n, h))


def _to_sw(fr: Frame, p: P2, h: float) -> P2:
    """The board coordinates (s, w) of the point over plan p at height h above the board's plane."""
    rx, ry = p[0] - fr.o[0] - h * fr.n[0], p[1] - fr.o[1] - h * fr.n[1]
    det = fr.t[0] * fr.b[1] - fr.t[1] * fr.b[0]
    return ((rx * fr.b[1] - ry * fr.b[0]) / det, (fr.t[0] * ry - fr.t[1] * rx) / det)


Line3 = tuple[float, float, float]   # A s + B w + C >= 0 inside


def _face_line(fr: Frame, f: Face2, h0: float, h1: float) -> Line3:
    """A plumb face as a board-coordinate half-plane holding the board's points at both heights h0 and h1 FACE_SET
    inside it."""
    a, b, mn = _dot2(f.m, fr.t), _dot2(f.m, fr.b), _dot2(f.m, fr.n)
    c = _dot2(f.m, (fr.o[0] - f.q[0], fr.o[1] - f.q[1])) + min(h0 * mn, h1 * mn) - FACE_SET
    return (a, b, c)


def _meet_sw(l0: Line3, l1: Line3) -> Optional[P2]:
    den = l0[0] * l1[1] - l1[0] * l0[1]
    n0, n1 = math.hypot(l0[0], l0[1]), math.hypot(l1[0], l1[1])
    if abs(den) < math.sin(math.radians(MITER_MIN_DEG)) * n0 * n1:
        return None
    return ((l0[1] * l1[2] - l1[1] * l0[2]) / den, (l1[0] * l0[2] - l0[0] * l1[2]) / den)


def _map(fr: Frame, poly: Poly, h0: float, h1: float) -> list[P2]:
    """The bay's cover in the board's coordinates: each face edge on its conservative line (both heights inside),
    each clip edge through its mapped ends; the corners where consecutive lines meet."""
    n = len(poly)
    pts = [_to_sw(fr, p, h0) for p, _ in poly]
    lines: list[Line3] = []
    for i in range(n):
        lab = poly[i][1]
        if lab is not None:
            lines.append(_face_line(fr, lab, h0, h1))
        else:
            p, q = pts[i], pts[(i + 1) % n]
            dx, dy = q[0] - p[0], q[1] - p[1]
            lines.append((-dy, dx, dy * p[0] - dx * p[1]))
    out = []
    for i in range(n):
        got = _meet_sw(lines[i - 1], lines[i]) if math.hypot(*lines[i][:2]) > geom.EPS else None
        out.append(_onto(pts[i], lines[i]) if got is None else got)
    return out


def _onto(p: P2, line: Line3) -> P2:
    """p moved square onto the line (two consecutive edges on one face, or nearly so, meet there)."""
    nn = line[0] * line[0] + line[1] * line[1]
    if nn < geom.EPS:
        return p
    k = (line[0] * p[0] + line[1] * p[1] + line[2]) / nn
    return (p[0] - line[0] * k, p[1] - line[1] * k)


def _clip_sw(pts: list[P2], line: Line3) -> list[P2]:
    out = []
    n = len(pts)
    for i in range(n):
        p, q = pts[i], pts[(i + 1) % n]
        fp = line[0] * p[0] + line[1] * p[1] + line[2]
        fq = line[0] * q[0] + line[1] * q[1] + line[2]
        if fp >= 0:
            out.append(p)
        if (fp >= 0) != (fq >= 0):
            k = fp / (fp - fq)
            out.append((p[0] + (q[0] - p[0]) * k, p[1] + (q[1] - p[1]) * k))
    return out


def _clear(fr: Frame, region: list[P2], fills: Sequence[Sequence[Vec]]) -> list[P2]:
    """A board's region clipped COPLANAR_SET clear of each fill's corners (seen square to the board's plane, along
    which its parts stand), by whichever cut along its run or across it keeps the most of the board."""
    for cs in fills:
        if len(region) < 3:
            return []
        ss = [_dot(_sub(c, fr.o), fr.t) for c in cs]
        ws = [_dot(_sub(c, fr.o), fr.b) for c in cs]
        lines = ((1.0, 0.0, -max(ss) - COPLANAR_SET), (-1.0, 0.0, min(ss) - COPLANAR_SET),
                 (0.0, 1.0, -max(ws) - COPLANAR_SET), (0.0, -1.0, min(ws) - COPLANAR_SET))
        region = max((_clip_sw(region, line) for line in lines),
                     key=lambda r: abs(geom.polygon_area(r)) if len(r) >= 3 else 0.0)
    return region


# --------------------------------------------------------------------------------------------- one board
class Window(NamedTuple):
    s0: float
    s1: float
    w0: float
    w1: float


Joint = tuple[Vec, Vec]   # a point on two boards' shared end line and the unit normal of the plane they butt about


def _joint_s(fr: Frame, joint: Joint, ws: Sequence[float], hs: Sequence[float], start: bool) -> float:
    """The s where the board's end butts the joint's plane: every corner (w, h) on it or behind it."""
    q, m = joint
    mt, mb, mn = _dot(m, fr.t), _dot(m, fr.b), _dot(m, fr.n)
    base = _dot(m, _sub(fr.o, q))
    ss = [(-base - w * mb - h * mn) / mt for w in ws for h in hs]
    return max(ss) if start else min(ss)


def _side_w(fr: Frame, f: Face2, ss: Sequence[float], hs: Sequence[float]) -> tuple[float, float]:
    """The w range a side's plumb line leaves the board: every corner (s, h) SEAM_W / 2 inside it."""
    lo, hi = -BIG, BIG
    a, b, mn = _dot2(f.m, fr.t), _dot2(f.m, fr.b), _dot2(f.m, fr.n)
    base = _dot2(f.m, (fr.o[0] - f.q[0], fr.o[1] - f.q[1]))
    if abs(b) < geom.EPS:
        return lo, hi
    for s in ss:
        for h in hs:
            w = (SEAM_W / 2 - base - s * a - h * mn) / b
            lo, hi = (max(lo, w), hi) if b > 0 else (lo, min(hi, w))
    return lo, hi


def _window(fr: Frame, bay: Bay, cov: list[P2], joints: tuple[Optional[Joint], Optional[Joint]],
            hs: Sequence[float], even: bool) -> Window:
    """The board's s and w ranges: its ends at its joints for its w range, its sides inside the bay's for its s range and
    even about the run's axis (so consecutive boards share a centre line), each settled against the other WINDOW_ROUNDS
    times from the cover's ranges (so an end stands no farther back than the board's own corners need)."""
    cs0, cs1 = min(p[0] for p in cov), max(p[0] for p in cov)
    cw0, cw1 = min(p[1] for p in cov), max(p[1] for p in cov)
    s0, s1, w0, w1 = cs0, cs1, cw0, cw1
    for _ in range(WINDOW_ROUNDS):
        s0 = cs0 if joints[0] is None else max(cs0, _joint_s(fr, joints[0], (w0, w1), hs, True))
        s1 = cs1 if joints[1] is None else min(cs1, _joint_s(fr, joints[1], (w0, w1), hs, False))
        lo, hi = -BIG, BIG
        for f in bay.sides:
            a, b = _side_w(fr, f, (s0, s1), hs)
            lo, hi = max(lo, a), min(hi, b)
        half = min(-lo, hi)
        w0, w1 = (max(cw0, -half), min(cw1, half)) if even else (max(cw0, lo), min(cw1, hi))
    return Window(s0, s1, w0, w1)


def _region(fr: Frame, bay: Bay, joints: tuple[Optional[Joint], Optional[Joint]], h0: float, h1: float, even: bool
            ) -> list[P2]:
    cov = _map(fr, bay.poly, h0, h1)
    if len(cov) < 3:
        return []
    win = _window(fr, bay, cov, joints, (h0, h1), even)
    if win.s1 - win.s0 < SLICE_MIN or win.w1 - win.w0 < SLICE_MIN:
        return []
    for line in ((1.0, 0.0, -win.s0), (-1.0, 0.0, win.s1), (0.0, 1.0, -win.w0), (0.0, -1.0, win.w1)):
        cov = _clip_sw(cov, line)
        if len(cov) < 3:
            return []
    return cov


def _toward(p: P2, c: P2) -> P2:
    """p moved FIT_TOL toward c (a grid point on the region's edge counts as inside it)."""
    d = math.dist(p, c)
    return p if d < FIT_TOL else (p[0] + (c[0] - p[0]) * FIT_TOL / d, p[1] + (c[1] - p[1]) * FIT_TOL / d)


def _stray(shell: geom.Shell, fr: Frame, s: float, w: float) -> float:
    x = _plan(fr, s, w, 0.0)
    return _dot(_sub(shell.point(x[0], x[1]), x), fr.n)


def _strays(shell: geom.Shell, fr: Frame, region: list[P2]) -> tuple[list[tuple[float, float]], float]:
    """S's height over the board's plane (along its normal) at the region's corners and the grid points inside it, each
    with its s, and S's sharpest bend over the grid (its second differences along s and w, per stud squared)."""
    ss, ws = [p[0] for p in region], [p[1] for p in region]
    s0, w0 = min(ss), min(ws)
    hs, hw = (max(ss) - s0) / FIT_GRID, (max(ws) - w0) / FIT_GRID
    grid = [[_stray(shell, fr, s0 + hs * i, w0 + hw * j) for j in range(FIT_GRID + 1)] for i in range(FIT_GRID + 1)]
    out = [(s, _stray(shell, fr, s, w)) for s, w in region]
    mid = (sum(ss) / len(ss), sum(ws) / len(ws))
    out += [(s0 + hs * i, grid[i][j]) for i in range(FIT_GRID + 1) for j in range(FIT_GRID + 1)
            if geom.point_in_polygon(region, _toward((s0 + hs * i, w0 + hw * j), mid))]
    bend = 0.0
    for i in range(1, FIT_GRID):
        for j in range(FIT_GRID + 1):
            if hs > geom.EPS:
                bend = max(bend, abs(grid[i - 1][j] - 2 * grid[i][j] + grid[i + 1][j]) / (hs * hs))
            if hw > geom.EPS:
                bend = max(bend, abs(grid[j][i - 1] - 2 * grid[j][i] + grid[j][i + 1]) / (hw * hw))
    return out, bend


# --------------------------------------------------------------------------------------------- the pieces
Piece = tuple[str, float, float, float, float, int, int]   # (shape, s, w, s length, w length, s sign, w sign)


def _trapezoid(sa: float, sb: float, lo: tuple[float, float], hi: tuple[float, float], out: list[Piece],
               depth: int = 0) -> None:
    """A slice between sa and sb whose lower and upper bounds run straight from lo[0] to lo[1] and hi[0] to hi[1]:
    a box and up to two right-angled wedges (split in two while the box would be empty)."""
    wl, wh = max(lo), min(hi)
    if wl > wh:
        if depth >= SPLIT_ROUNDS or (sb - sa) / 2 < SLICE_MIN:
            return
        sm = (sa + sb) / 2
        lm, hm = (lo[0] + lo[1]) / 2, (hi[0] + hi[1]) / 2
        _trapezoid(sa, sm, (lo[0], lm), (hi[0], hm), out, depth + 1)
        _trapezoid(sm, sb, (lm, lo[1]), (hm, hi[1]), out, depth + 1)
        return
    if wh - wl >= SLICE_MIN:
        out.append((rows.SHAPE_BOX, sa, wl, sb - sa, wh - wl, 1, 1))
    if abs(lo[1] - lo[0]) >= SLICE_MIN:   # the wedge under the box: its right angle on the box's lower side
        out.append((rows.SHAPE_WEDGE, sa, wl, sb - sa, wl - lo[0], 1, -1) if lo[0] < lo[1]
                   else (rows.SHAPE_WEDGE, sb, wl, sb - sa, wl - lo[1], -1, -1))
    if abs(hi[1] - hi[0]) >= SLICE_MIN:
        out.append((rows.SHAPE_WEDGE, sa, wh, sb - sa, hi[0] - wh, 1, 1) if hi[0] > hi[1]
                   else (rows.SHAPE_WEDGE, sb, wh, sb - sa, hi[1] - wh, -1, 1))


def _at_s(p: P2, q: P2, s: float) -> float:
    return p[1] + (q[1] - p[1]) * (s - p[0]) / (q[0] - p[0])


def pieces(region: list[P2]) -> tuple[list[Piece], int]:
    """The region cut at its corners' s into slices, each pair of edges across a slice a trapezoid (_trapezoid);
    neighbouring boxes of one w range merged. Returns the pieces and how many slivers were left out."""
    cuts = sorted({p[0] for p in region})
    n = len(region)
    out: list[Piece] = []
    dropped = 0
    for sa, sb in zip(cuts, cuts[1:]):
        if sb - sa < SLICE_MIN:
            dropped += 1
            continue
        sm = (sa + sb) / 2
        edges = []
        for i in range(n):
            p, q = region[i], region[(i + 1) % n]
            if min(p[0], q[0]) <= sm <= max(p[0], q[0]) and p[0] != q[0]:
                edges.append(((_at_s(p, q, sa), _at_s(p, q, sb)), _at_s(p, q, sm)))
        edges.sort(key=lambda e: e[1])
        for k in range(0, len(edges) - 1, 2):
            if edges[k + 1][1] - edges[k][1] >= SLICE_MIN:
                _trapezoid(sa, sb, edges[k][0], edges[k + 1][0], out)
    return _align(_merge(out)), dropped


def _align(ps: list[Piece]) -> list[Piece]:
    """Two bars end to end in a board (each at least BAR_ASPECT times as long as wide) that share one side line: one
    box over the narrower's w range runs through both slices and the wider's leftover is a box of its own (the same
    count), so a board's boxes in line share a centre line."""
    out: list[Piece] = []
    last: Optional[int] = None   # out's index of the box in line with the next slice's
    for p in ps:
        q = out[last] if last is not None else None
        if p[0] != rows.SHAPE_BOX or q is None or abs(q[1] + q[3] - p[1]) >= JOINT_TOL:
            if p[0] == rows.SHAPE_BOX:
                last = len(out)
            out.append(p)
            continue
        same_lo, same_hi = abs(q[2] - p[2]) < JOINT_TOL, abs(q[2] + q[4] - p[2] - p[4]) < JOINT_TOL
        lo, hi = max(q[2], p[2]), min(q[2] + q[4], p[2] + p[4])
        wide = q if q[4] > p[4] else p
        rest = (hi, wide[2] + wide[4]) if same_lo else (wide[2], lo)
        if (same_lo == same_hi or q[3] < BAR_ASPECT * q[4] or p[3] < BAR_ASPECT * p[4]
                or rest[1] - rest[0] < SLICE_MIN):
            last = len(out)
            out.append(p)
            continue
        out[last] = (rows.SHAPE_BOX, q[1], lo, q[3] + p[3], hi - lo, 1, 1)
        out.append((rows.SHAPE_BOX, wide[1], rest[0], wide[3], rest[1] - rest[0], 1, 1))
    return out


def _merge(ps: list[Piece]) -> list[Piece]:
    out: list[Piece] = []
    for p in ps:
        prev = out[-1] if len(out) > 0 else None
        if (prev is not None and p[0] == prev[0] == rows.SHAPE_BOX and abs(prev[1] + prev[3] - p[1]) < JOINT_TOL
                and abs(prev[2] - p[2]) < JOINT_TOL and abs(prev[4] - p[4]) < JOINT_TOL):
            w0, w1 = max(prev[2], p[2]), min(prev[2] + prev[4], p[2] + p[4])
            out[-1] = (rows.SHAPE_BOX, prev[1], w0, p[1] + p[3] - prev[1], w1 - w0, 1, 1)
        else:
            out.append(p)
    return out


def _part(fr: Frame, pc: Piece, under: float, sz: Sizes, sid: str, owner: rlay.Owner) -> rlay.Part:
    shape, s, w, ls, lw, ks, kw = pc
    mid = under + sz.t / 2
    if shape == rows.SHAPE_BOX:
        c = _plan(fr, s + ls / 2, w + lw / 2, mid)
        return rlay.Part(shape, c, ls, lw, sz.t, fr.t, fr.n, sz.oak, LOCKED, C_BOARD, sid, owner)
    ey = _mul(fr.b, float(kw))            # the w leg, from the right angle
    along = _mul(fr.t, float(ks))         # the s leg
    ex = _cross(ey, _mul(along, -1.0))
    c = _add(_add(_plan(fr, s, w, mid), _mul(ey, lw / 2)), _mul(along, ls / 2))
    return rlay.Part(shape, c, sz.t, ls, lw, ex, ey, sz.oak, LOCKED, C_BOARD_CUT, sid, (C_BOARD_CUT,) + owner[1:])


# --------------------------------------------------------------------------------------------- a run
class Fit(NamedTuple):
    fr: Frame
    region: list[P2]
    under: float            # a flat board's underside over its plane; a chord's rise still needed for S to stay under it
    sag: float
    bend: float
    at: float               # where along a chord (0 its start, 1 its end) S stands highest over the underside
    even: bool = False      # a chord: its sides even about the run's axis


Ends = tuple[Optional[Joint], Optional[Joint]]


def _chord(shell: geom.Shell, bay: Bay, a: Vec, b: Vec, x0: float, x1: float) -> Frame:
    """A board's frame on the chord from end line point a to b: o their midpoint, t along the chord, n S's normal at the
    board's plan centre square to t, b across (n x t)."""
    c = _along(bay.mid, bay.axis, (x0 + x1) / 2)
    t = _unit(_sub(b, a))
    n0 = shell.normal(c[0], c[1])
    n = _unit(_sub(n0, _mul(t, _dot(n0, t))))
    return Frame(_mul(_add(a, b), 0.5), t, _cross(n, t), n)


def _rise(f: Fit) -> tuple[float, float]:
    """How far a board still dipping under S raises its start and end: its rise split between them by where S stands
    highest (the least squares split that lifts that point by the rise)."""
    if len(f.region) < 3 or f.under <= FIT_TOL:
        return 0.0, 0.0
    a, b = 1.0 - f.at, f.at
    k2 = a * a + b * b
    return f.under * a / k2, f.under * b / k2


def _narrow(f: Fit) -> bool:
    """Whether a board is long for its width (CHAIN_ASPECT): its region's s extent over its w extent."""
    if len(f.region) < 3:
        return False
    ss, ws = [p[0] for p in f.region], [p[1] for p in f.region]
    return max(ss) - min(ss) >= CHAIN_ASPECT * (max(ws) - min(ws))


Lifts = list[list[float]]   # each board's start and end lifted along S's normal at its cuts


class Layout(NamedTuple):
    """How a run's boards lie: which joints share an end line (by cut), which boards are chords (else flat) and which
    keep their sides even about the run's axis (a shared end)."""
    shared: set[int]
    chord: list[bool]
    even: list[bool]


def _lay_run(shell: geom.Shell, bay: Bay, cuts: list[float], feet: list[tuple[Vec, Vec]], lifts: Lifts, lay: Layout,
             sz: Sizes) -> tuple[list[Fit], list[Ends]]:
    """The run's boards (feet: S's point and normal at each cut): a chord between its lifted end points, or flat on S's
    tangent plane at its plan centre. Each butts the next about its own end face (through the shared end point, or S's
    point at the cut): the earlier board's end square on the joint, the later board's every corner on it or past it."""
    n = len(cuts) - 1
    starts = [_add(feet[k][0], _mul(feet[k][1], lifts[k][0])) for k in range(n)]
    stops = [_add(feet[k + 1][0], _mul(feet[k + 1][1], lifts[k][1])) for k in range(n)]
    frames = [_chord(shell, bay, starts[k], stops[k], cuts[k], cuts[k + 1]) if lay.chord[k]
              else _frame(shell, _along(bay.mid, bay.axis, (cuts[k] + cuts[k + 1]) / 2), bay.axis) for k in range(n)]
    joints: list[Joint] = [(stops[k - 1] if k in lay.shared else feet[k][0], frames[k - 1].t) for k in range(1, n)]
    ends: list[Ends] = [(None if k == 0 else joints[k - 1], None if k == n - 1 else joints[k]) for k in range(n)]
    fits = [_fit(shell, bay, frames[k], ends[k], sz, math.dist(starts[k], stops[k]), lay.even[k]) if lay.chord[k]
            else _flat_fit(shell, bay, frames[k], ends[k], sz) for k in range(n)]
    return fits, ends


def _fit_run(shell: geom.Shell, bay: Bay, cuts: list[float], sz: Sizes) -> tuple[list[Fit], list[Ends]]:
    """The run's boards as chords, each end line through S's point on the axis at its cut, lifted along S's normal
    until no chord's underside dips under S (FIT_MARGIN / 2 to spare), CHAIN_ROUNDS rounds at most. Where two narrow
    boards meet (_narrow, read off the boards laid flat on S's tangent planes first), both share that end line and keep
    their sides even about the axis, so they meet on one line in plane and height; any other end lifts on its own."""
    plan = [_along(bay.mid, bay.axis, x) for x in cuts]
    feet = [(shell.point(p[0], p[1]), shell.normal(p[0], p[1])) for p in plan]
    n = len(cuts) - 1
    lifts: Lifts = [[0.0, 0.0] for _ in range(n)]
    fits, ends = _lay_run(shell, bay, cuts, feet, lifts, Layout(set(), [False] * n, [False] * n), sz)
    narrow = [_narrow(f) for f in fits]
    shared = {k for k in range(1, n) if narrow[k - 1] and narrow[k]}
    lay = Layout(shared, [True] * n, [k in shared or k + 1 in shared for k in range(n)])
    for _ in range(CHAIN_ROUNDS):
        fits, ends = _lay_run(shell, bay, cuts, feet, lifts, lay, sz)
        rise = [list(_rise(f)) for f in fits]
        for k in shared:
            rise[k - 1][1] = rise[k][0] = max(rise[k - 1][1], rise[k][0])
        if max(max(r) for r in rise) <= 0.0:
            break
        lifts = [[a + ra, b + rb] for (a, b), (ra, rb) in zip(lifts, rise)]
    else:
        print("%s seoul_roof_deck: a run's end lines did not settle in %d rounds at (%.1f, %.1f); a board still under S "
              "lifts off its end lines" % (WARN, CHAIN_ROUNDS, bay.mid[0], bay.mid[1]))
    out = [f._replace(under=max(f.under, 0.0)) for f in fits]
    for k, f in enumerate(out):
        if f.even and _misfit(f, sz):
            free = _fit(shell, bay, f.fr, ends[k], sz, math.inf, False)   # its rise's place is not read
            if len(free.region) >= 3 and not _misfit(free, sz):
                out[k] = f._replace(region=free.region, sag=free.sag, bend=free.bend, even=False)
    return out, ends


def _frame(shell: geom.Shell, c: P2, axis: P2) -> Frame:
    n, t, b = shell.frame(c[0], c[1], axis)
    return Frame(shell.point(*c), t, b, n)


def _flat_fit(shell: geom.Shell, bay: Bay, fr: Frame, joints: Ends, sz: Sizes) -> Fit:
    """One board flat on S's tangent plane at its plan centre, its underside lifted to the highest point of S over it
    (FIT_MARGIN / 2 to spare), FIT_ROUNDS rounds (the underside's height moves its conservative faces)."""
    under, sag, bend = 0.0, 0.0, 0.0
    region: list[P2] = []
    for _ in range(FIT_ROUNDS):
        region = _region(fr, bay, joints, under, under + sz.t, False)
        if len(region) < 3:
            return Fit(fr, [], 0.0, 0.0, 0.0, 0.0)
        strays, bend = _strays(shell, fr, region)
        top = max(v for _, v in strays)
        settled = abs(top + FIT_MARGIN / 2 - under) <= FIT_TOL
        under, sag = max(under, top + FIT_MARGIN / 2), top - min(v for _, v in strays)
        if settled:
            break
    return Fit(fr, region, under, sag, bend, 0.0)


def _fit(shell: geom.Shell, bay: Bay, fr: Frame, joints: Ends, sz: Sizes, length: float, even: bool) -> Fit:
    """One board on its chord (`length` long, its frame's o at the middle; even: its sides even about the axis): its
    region, how far its underside must still rise for S to stay under it (FIT_MARGIN / 2 to spare), S's stray from its
    plane, S's sharpest bend over it and where S stands highest."""
    region = _region(fr, bay, joints, 0.0, sz.t, even)
    if len(region) < 3:
        return Fit(fr, [], 0.0, 0.0, 0.0, 0.0, even)
    strays, bend = _strays(shell, fr, region)
    top_s, top = max(strays, key=lambda v: v[1])
    lo = min(v for _, v in strays)
    return Fit(fr, region, top + FIT_MARGIN / 2, top - lo, bend, min(1.0, max(0.0, 0.5 + top_s / length)), even)


def _misfit(f: Fit, sz: Sizes) -> bool:
    """Whether a board strays past the share or lies over a crease of S."""
    return _over(f, sz) or f.bend > sz.crease


def _over(f: Fit, sz: Sizes) -> bool:
    """Whether S strays from the board's plane past the share (with the layer's tolerance to spare)."""
    return f.sag > sz.sag - FIT_MARGIN


def _extent(bay: Bay) -> tuple[float, float]:
    xs = [_dot2(bay.axis, (p[0] - bay.mid[0], p[1] - bay.mid[1])) for p, _ in bay.poly]
    return min(xs), max(xs)


CutRun = tuple[list[float], list[Fit], list[Ends], int]   # (cuts, each board's fit, each board's ends, splits made)


def _cut_run(shell: geom.Shell, bay: Bay, sz: Sizes) -> CutRun:
    x0, x1 = _extent(bay)
    cap = BOARD_L if bay.taper <= 0 else min(BOARD_L, (sz.rib_w - SEAM_W) / 2 / bay.taper)
    n = max(1, math.ceil((x1 - x0) / cap))
    cuts = [x0 + (x1 - x0) * i / n for i in range(n + 1)]
    fits: list[Fit] = []
    ends: list[Ends] = []
    splits = 0
    for r in range(SPLIT_ROUNDS + 1):
        fits, ends = _fit_run(shell, bay, cuts, sz)
        turns = joints_of.corner_turns([_box(f, sz) for f in fits], BAR_ASPECT, JOINT_TOL)
        longer = {k if cuts[k + 1] - cuts[k] >= cuts[k + 2] - cuts[k + 1] else k + 1 for k in turns}
        split = [k for k, f in enumerate(fits)
                 if (_over(f, sz) or k in longer) and (cuts[k + 1] - cuts[k]) / 2 >= BOARD_MIN]
        if len(split) == 0 or r == SPLIT_ROUNDS:
            break
        splits += len(split)
        for k in reversed(split):
            cuts.insert(k + 1, (cuts[k] + cuts[k + 1]) / 2)
    return cuts, fits, ends, splits


def _box(f: Fit, sz: Sizes) -> corr.Box:
    """A board as the joints gate reads it (seoul_roof_ribs_corner.Box): its region's s and w extents, sz.t thick."""
    if len(f.region) < 3:
        return corr.box(f.fr.o, f.fr.t, f.fr.n, 0.0, 0.0, sz.t)
    ss, ws = [p[0] for p in f.region], [p[1] for p in f.region]
    return corr.box(f.fr.o, f.fr.t, f.fr.n, max(ss) - min(ss), max(ws) - min(ws), sz.t)


def _lifted(f: Fit, bay: Bay, ends: Ends, sz: Sizes, lift: float) -> tuple[list[P2], float, Sizes]:
    """A board's region, underside and sizes with its lift (its fit's own when it has none, or when the lift empties
    it): thinner by the lift, down to LIFT_THIN_MIN of its thickness."""
    if lift <= 0.0:
        return f.region, f.under, sz
    t = max(sz.t - lift, sz.t * LIFT_THIN_MIN)
    region = _region(f.fr, bay, ends, f.under + lift, f.under + lift + t, f.even)
    if len(region) < 3:
        print("%s seoul_roof_deck: a lift of %.3f empties a board at (%.1f, %.1f); it stays at its fit"
              % (WARN, lift, f.fr.o[0], f.fr.o[1]))
        return f.region, f.under, sz
    return region, f.under + lift, sz._replace(t=t)


def _run(shell: geom.Shell, bay: Bay, sz: Sizes, counts: dict[str, int], lifts: dict[str, float],
         held: dict[str, CutRun], clears: dict[str, list[list[Vec]]]) -> list[Board]:
    # Exact: _cut_run reads only the shell (one per _deck), the bay and the sizes, whose repr tells apart every value,
    # and never the lifts, and nothing below edits its result; so a later lay of an equal bay gets the same run. Its
    # one effect, the splits it counts, is added again per lay.
    key = repr((bay, sz))
    run = held.get(key)
    if run is None:
        run = _cut_run(shell, bay, sz)
        held[key] = run
    cuts, fits, ends, splits = run
    counts[N_SPLIT] += splits
    out = []
    number = 0
    for k, f in enumerate(fits):
        if len(f.region) < 3:
            counts[N_EMPTY] += 1
            continue
        number += 1
        sid = BOARD_ID % (bay.lobe, bay.pass_, bay.index, number)
        owner = (C_BOARD, bay.lobe, (bay.pass_ * OWNER_STRIDE + bay.index) * OWNER_STRIDE + number)
        region, under, fitted = _lifted(f, bay, ends[k], sz, lifts.get(sid, 0.0))
        fills = clears.get(sid, [])
        if len(fills) > 0:
            region = _clear(f.fr, region, fills)
            counts[N_CLEARED] += 1
        got, dropped = pieces(region)
        counts[N_DROPPED] += dropped
        parts = [_part(f.fr, pc, under, fitted, sid, owner) for pc in got]
        if len(parts) == 0:
            if len(fills) > 0:
                print("%s seoul_roof_deck: clearing %d fills leaves nothing of the board at (%.1f, %.1f)"
                      % (WARN, len(fills), f.fr.o[0], f.fr.o[1]))
            continue
        misfit = _misfit(f, sz)
        counts[N_MISFIT] += 1 if misfit else 0
        out.append(Board(sid, (f.fr.o[0], f.fr.o[1]), cuts[k + 1] - cuts[k], f.sag, f.bend, misfit, parts))
    return out


def deck(shell: geom.Shell, dims: Any, spines: Sequence[tuple[float, float]], curves: Any = None) -> Deck:
    """The deck's boards in build order (module docstring): built once per shell, dims and spines (seoul_memo.on_object,
    DECK_MEMO), so the build and the checks read one."""
    return seoul_memo.on_object(shell, DECK_MEMO, lambda: _deck(shell, dims, spines, curves), (dims,),
                                [[tuple(s) for s in spines], curves is not None])


def _deck(shell: geom.Shell, dims: Any, spines: Sequence[tuple[float, float]], curves: Any) -> Deck:
    """The boards, laid again with their lifts until they meet nothing under them, LIFT_ROUNDS rounds at most, then
    with the fills they still meet cleared (_clear), CLEAR_ROUNDS rounds at most."""
    lat_parts = ribs.lattice(shell, dims, spines).parts
    others = [ribs.part_row(p) for p in lat_parts]
    fills = [ribs.part_row(p) for p in lat_parts if p.component == rlay.C_FILL]
    if curves is not None:
        others += _member_rows(shell, dims, curves)
    lifts: dict[str, float] = {}
    held: dict[str, CutRun] = {}
    clears: dict[str, list[list[Vec]]] = {}
    d = _lay_deck(shell, dims, spines, lifts, held, clears)
    for _ in range(LIFT_ROUNDS):
        met = _add_lifts(d, others, lifts)
        if not (joints_of.even(_runs(d), lifts, LIFT_STEP) or met):
            break
        d = _lay_deck(shell, dims, spines, lifts, held, clears)
    for _ in range(CLEAR_ROUNDS):
        if not _add_clears(d, fills, clears):
            break
        d = _lay_deck(shell, dims, spines, lifts, held, clears)
    return _holed(shell, dims, d)


def _holed(shell: geom.Shell, dims: Any, d: Deck) -> Deck:
    """The deck less its parts entering a kit tower's fin (seoul_roof_fin_holes), each board keeping the rest."""
    holes = fin_holes.of(shell, dims.TOWER_SAMPLES)
    kept, cut = fin_holes.cut(holes, d.parts, lambda p: rows.corners(ribs.part_row(p)))
    if len(cut) == 0:
        return d
    print("%s %s" % (WARN, fin_holes.warn_line("seoul_roof_deck", cut)))
    keep = {id(p) for p in kept}
    boards = [b._replace(parts=[p for p in b.parts if id(p) in keep]) for b in d.boards]
    counts = dict(d.counts)
    counts[N_FIN] = len(cut)
    return d._replace(parts=kept, boards=[b for b in boards if len(b.parts) > 0], counts=counts, fin_cut=tuple(cut))


def _runs(d: Deck) -> list[list[str]]:
    """The boards' ids by run, in order (a run is a bay's: its owner number less the board's)."""
    out: dict[tuple[int, int], list[str]] = {}
    for b in d.boards:
        owner = b.parts[0].owner
        out.setdefault((owner[1], owner[2] // OWNER_STRIDE), []).append(b.sid)
    return list(out.values())


def _add_lifts(d: Deck, others: list[list[Any]], lifts: dict[str, float]) -> bool:
    """Each board's lift raised by the deepest it meets a part of others past PEN_TOL; whether any board meets one."""
    mine = [ribs.part_row(p) for p in d.parts]
    deepest: dict[str, float] = {}
    for i, j, depth in sc.solids(mine + others, rows.corners)["offenders"]:
        if i <= len(mine) < j:
            sid = d.parts[i - 1].sid
            deepest[sid] = max(deepest.get(sid, 0.0), depth)
    for sid, depth in deepest.items():
        lifts[sid] = lifts.get(sid, 0.0) + depth
    return len(deepest) > 0


def _add_clears(d: Deck, fills: list[list[Any]], clears: dict[str, list[list[Vec]]]) -> bool:
    """Each board meeting a fill's row past PEN_TOL takes that fill's corners to clear (_clear); whether any took one."""
    mine = [ribs.part_row(p) for p in d.parts]
    added = False
    for i, j, _ in sc.solids(mine + fills, rows.corners)["offenders"]:
        if i <= len(mine) < j:
            got = clears.setdefault(d.parts[i - 1].sid, [])
            cs = [tuple(c) for c in rows.corners(fills[j - len(mine) - 1])]
            if cs not in got:
                got.append(cs)
                added = True
    return added


def _lay_deck(shell: geom.Shell, dims: Any, spines: Sequence[tuple[float, float]], lifts: dict[str, float],
              held: dict[str, CutRun], clears: dict[str, list[list[Vec]]]) -> Deck:
    """The boards with these lifts and fills to clear; held: the bays' cut runs so far, across this shell's lays
    (_run)."""
    sz = sizes(dims)
    covers = cover(shell, dims, spines)
    counts = {k: 0 for k in (N_RUNS, N_BOARDS, N_BOXES, N_WEDGES, N_SPLIT, N_MISFIT, N_DROPPED, N_EMPTY, N_CLEARED)}
    boards: list[Board] = []
    for k, (firsts, _) in enumerate(lattice.ribs(shell, dims.EDGE_SAMPLES)):
        for bay in bays(shell, dims, k, firsts, covers[k]):
            got = _run(shell, bay, sz, counts, lifts, held, clears)
            counts[N_RUNS] += 1 if len(got) > 0 else 0
            boards += got
    parts = [p for b in boards for p in b.parts]
    counts[N_BOARDS] = len(boards)
    counts[N_BOXES] = sum(1 for p in parts if p.shape == rows.SHAPE_BOX)
    counts[N_WEDGES] = len(parts) - counts[N_BOXES]
    return Deck(parts, boards, counts, covers)


# --------------------------------------------------------------------------------------------- writing
def write(w: Any, d: Deck, chunk: int) -> tuple[list[int], list[int]]:
    """Writes the deck's parts through w in order, a new MODEL_DECK model every `chunk` parts: (the Parts indices,
    the Models indices)."""
    models: list[int] = []
    name = ""
    out = []
    for i, p in enumerate(d.parts):
        if i % chunk == 0:
            name = MODEL_DECK % (len(models) + 1)
            models.append(w.model(name, stream=rows.STREAM_ATOMIC))
        yaw, pitch, roll = ribs.angles(p.ex, p.ey)
        meta = w.meta(p.sid, ribs.GROUP, p.component, name)
        out.append(getattr(w, ribs.WRITERS[p.shape])(p.c[0], p.c[1], p.c[2], p.sx, p.sy, p.sz, yaw, pitch, roll,
                                                      finish=p.finish, meta=meta, flags=p.flags, model=models[-1]))
    return out, models


def _chunk() -> int:
    import seoul_plan  # the core's chunk cap, read where it is used (the ribs do the same)
    return seoul_plan.CHUNK


def _counts_line(counts: dict[str, int]) -> str:
    return ", ".join("%s %d" % (k, v) for k, v in counts.items())


def _misfit_line(d: Deck) -> str:
    bad = [b for b in d.boards if b.misfit]
    return ("%d misfit boards (S strays past DECK_SAG_SHARE at BOARD_MIN or creases under them; id at plan point, "
            "stray, bend): %s" % (len(bad), ["%s at (%.1f, %.1f) %.2f %.3f" % (b.sid, b.centre[0], b.centre[1], b.sag,
                                                                               b.bend) for b in bad[:12]]))


def build(w: Any, shell: geom.Shell, dims: Any, curves: Optional[Sequence[dict[str, Any]]] = None) -> None:
    if curves is None:
        print("%s seoul_roof_deck: build(w, shell, dims) carries no spine curves (the deck's edges at the spines need "
              "each spine's width); the deck is not written" % PENDING)
        return None
    d = deck(shell, dims, ribs.sections(curves), curves)
    write(w, d, _chunk())
    if d.counts[N_MISFIT] > 0 or d.counts[N_DROPPED] > 0:
        print("%s seoul_roof_deck: %s; %s" % (WARN, _counts_line(d.counts), _misfit_line(d)))
    return None


# --------------------------------------------------------------------------------------------- checks
def _owners(d: Deck) -> tuple[list[int], set[int]]:
    """Each part's board number in d.boards, and the misfit boards' numbers."""
    of = [k for k, b in enumerate(d.boards) for _ in b.parts]
    return of, {k for k, b in enumerate(d.boards) if b.misfit}


def _sum(vs: Sequence[Vec]) -> Vec:
    out = (0.0, 0.0, 0.0)
    for v in vs:
        out = _add(out, v)
    return out


def _check_layer(shell: geom.Shell, dims: Any, d: Deck, corners: list[list[Vec]]) -> list[Check]:
    of, misfit = _owners(d)
    bad, warn = [], []
    worst = 0.0
    for i, cs in enumerate(corners):
        pts = list(cs) + ([_mul(_sum([cs[x] for x in BOX_BOTTOM]), 1.0 / len(BOX_BOTTOM))]
                          if len(cs) == BOX_CORNERS else [])
        err = 0.0
        for c in pts:
            n = shell.normal(c[0], c[1])
            h = _dot(_sub(c, shell.point(c[0], c[1])), n)
            err = max(err, -h, h - dims.DECK_T)
        if err > LAYER_TOL:
            (warn if of[i] in misfit else bad).append((i + 1, round(err, 3), tuple(round(v, 1) for v in cs[0][:2])))
        worst = max(worst, err if of[i] not in misfit else 0.0)
    return [(len(bad) == 0, "every deck part's corners inside the deck layer (S to S + DECK_T) within LAYER_TOL "
             "(%d parts, worst past it %.4f outside misfits; %d over: %s)" % (len(corners), worst, len(bad), bad[:6])),
            (INFO, "%s deck layer: %d parts of misfit boards past it: %s; %s"
             % (WARN, len(warn), warn[:8], _misfit_line(d)))]


def _check_misfits(shell: geom.Shell, dims: Any, d: Deck) -> list[Check]:
    """The misfit boards within dims' accepted figure (brief 46 item 26)."""
    fig = dims.ACCEPT_MISFIT_BOARDS
    at = [shell.spring_distance(b.centre) for b in d.boards if b.misfit]
    return [(dims.accepted(at, fig), "misfit boards: %d (at most %d, within %g of a mouth spring: brief 46 item 26; the "
             "farthest %.1f)" % (len(at), fig.limit, fig.reach, max(at, default=0.0)))]


def _hash(polys: list[list[P2]]) -> dict[tuple[int, int], list[int]]:
    cells: dict[tuple[int, int], list[int]] = {}
    for i, poly in enumerate(polys):
        xs, ys = [p[0] for p in poly], [p[1] for p in poly]
        for cx in range(math.floor((min(xs) - COVER_TOL) / COVER_CELL), math.floor((max(xs) + COVER_TOL) / COVER_CELL)
                        + 1):
            for cy in range(math.floor((min(ys) - COVER_TOL) / COVER_CELL),
                            math.floor((max(ys) + COVER_TOL) / COVER_CELL) + 1):
                cells.setdefault((cx, cy), []).append(i)
    return cells


def _covered(p: P2, polys: list[list[P2]], cells: dict[tuple[int, int], list[int]], tol: float) -> bool:
    for i in cells.get((math.floor(p[0] / COVER_CELL), math.floor(p[1] / COVER_CELL)), []):
        if sc.point_distance(polys[i], p) <= tol if tol > 0 else geom.point_in_polygon(polys[i], p):
            return True
    return False


def _near(p: P2, polys: list[list[P2]], cells: dict[tuple[int, int], list[int]], within: float) -> list[int]:
    """The polygons within `within` of p among those hashed in p's cell and its neighbours."""
    cx, cy = math.floor(p[0] / COVER_CELL), math.floor(p[1] / COVER_CELL)
    near = {i for dx in (-1, 0, 1) for dy in (-1, 0, 1) for i in cells.get((cx + dx, cy + dy), [])}
    return [i for i in near if sc.point_distance(polys[i], p) <= within]


def _grid(pts: list[P2]) -> list[P2]:
    """The COVER_STEP grid's points inside the polygon."""
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    i0, j0 = math.floor(min(xs) / COVER_STEP), math.floor(min(ys) / COVER_STEP)
    i1, j1 = math.ceil(max(xs) / COVER_STEP), math.ceil(max(ys) / COVER_STEP)
    return [(i * COVER_STEP, j * COVER_STEP) for i in range(i0, i1 + 1) for j in range(j0, j1 + 1)
            if geom.point_in_polygon(pts, (i * COVER_STEP, j * COVER_STEP))]


def _seg_dist(a: P2, b: P2, p: P2) -> float:
    e = (b[0] - a[0], b[1] - a[1])
    ll = _dot2(e, e)
    u = 0.0 if ll < geom.EPS else max(0.0, min(1.0, _dot2((p[0] - a[0], p[1] - a[1]), e) / ll))
    return math.dist(p, _along(a, e, u))


def _seam_lines(shell: geom.Shell, dims: Any) -> list[tuple[P2, P2]]:
    """The first families' rib lines (plan), each run's seam over its rib."""
    return [(ln.a, ln.b) for firsts, _ in lattice.ribs(shell, dims.EDGE_SAMPLES) for ln in firsts]


def _spine_tops(shell: geom.Shell, dims: Any, spines: Sequence[tuple[float, float]]) -> list[tuple[P2, P2, float]]:
    """Each spine's line (plan) and half its width: the spine's top, which the boards beside it run up to."""
    return [(b.a, b.b, spines[b.key][0] / 2) for k in range(len(shell.seats))
            for b in lattice.lobe_bounds(shell, k, dims.EDGE_SAMPLES) if b.kind == geom.SPINE_KIND]


def _check_cover(shell: geom.Shell, dims: Any, d: Deck, corners: list[list[Vec]], lat: ribs.Lattice,
                 spines: Sequence[tuple[float, float]]) -> list[Check]:
    """Every point of the cover on the grid under a board, a rib's or a spine's top or within COVER_TOL of a board; a
    point left open within BOARD_MIN of a misfit board is S's crease's, and one on a seam's rib line where the lattice
    has no rib top is the lattice's: each listed by place."""
    of, misfit = _owners(d)
    seams = _seam_lines(shell, dims)
    feet = [[(q[0], q[1]) for q in sc.hull([(c[0], c[1]) for c in cs])] for cs in corners]
    tops = []
    for p in lat.parts:
        if p.component in (ribs.C_RIB, rlay.C_CAP):   # a cap is its piece's end, drawn back off a turn
            cs = rows.corners(ribs.part_row(p))
            tops.append([(q[0], q[1]) for q in sc.hull([(cs[x][0], cs[x][1]) for x in ribs.TOP_CORNERS])])
    fh, th = _hash(feet), _hash(tops)
    spine_tops = _spine_tops(shell, dims, spines)
    total, missed, creased, no_rib, opened = 0, [], [], [], 0
    for p in (q for poly in d.cover for q in _grid([v for v, _ in poly])):
        total += 1
        if (_covered(p, feet, fh, COVER_TOL) or _covered(p, tops, th, 0.0)
                or any(_seg_dist(a, b, p) <= half for a, b, half in spine_tops)):
            continue
        if fin_holes.left_open(d.fin_cut, p, COVER_TOL):
            opened += 1
            continue
        if any(of[i] in misfit for i in _near(p, feet, fh, BOARD_MIN)):
            creased.append(p)
        elif any(_seg_dist(a, b, p) <= dims.RIB_W / 2 for a, b in seams):
            no_rib.append(p)
        else:
            missed.append(p)
    return [(len(missed) == 0, "every point of the cover (a %g stud grid, %d points) under a deck board, a rib's or a "
             "spine's top or within COVER_TOL of a board, outside misfit boards (%d not: %s)"
             % (COVER_STEP, total, len(missed), missed[:10])),
            (INFO, "%s deck cover: %d points not covered within BOARD_MIN of misfit boards (%s); %d on a seam's rib "
             "line with no rib top over them (%s); %d left open round a kit tower's fin (seoul_roof_fin_holes)"
             % (WARN, len(creased), creased[:12], len(no_rib), no_rib[:12], opened))]


def _above(shell: geom.Shell, cs: Sequence[Vec]) -> float:
    """How far a part stands over S at most (along S's normal), at its corners and the midpoints between them (its
    faces' middles, where a flat top over a convex S stands highest)."""
    pts = list(cs) + [_mul(_add(a, b), 0.5) for i, a in enumerate(cs) for b in cs[i + 1:]]
    return max(_dot(_sub(c, shell.point(c[0], c[1])), shell.normal(c[0], c[1])) for c in pts)


def _member_rows(shell: geom.Shell, dims: Any, curves: Any) -> list[list[Any]]:
    """The rows MEMBER_MODULES build (each module's own, on a scratch writer)."""
    w = rows.RowWriter()
    for name in MEMBER_MODULES:
        importlib.import_module(name).build(w, shell, dims, curves)
    return [w.part(i) for i in range(1, w.count() + 1)]


def _check_volumes(shell: geom.Shell, d: Deck, prs: list[list[Any]], lat: ribs.Lattice,
                   members: list[list[Any]]) -> list[Check]:
    """Coplanar faces and interpenetration of the deck's parts; a meeting is the deck's unless its board is a misfit
    or the lattice part it meets stands over S (the deck line every member's top keeps to), each listed by place."""
    of, misfit = _owners(d)
    mine, ribs_n = len(prs), len(lat.parts)
    others = [ribs.part_row(p) for p in lat.parts] + members
    allp = list(prs) + others
    flat_all = [o for o in sc.coplanar(allp, rows.corners)["offenders"] if o[0] <= mine]
    flat = [o for o in flat_all if of[o[0] - 1] not in misfit and (o[1] > mine or of[o[1] - 1] not in misfit)]
    solid = [o for o in sc.solids(allp, rows.corners)["offenders"] if o[0] <= mine]
    hard, at_misfit, over_s = [], [], []
    for o in solid:
        where = tuple(round(v, 1) for v in d.parts[o[0] - 1].c[:2])
        if of[o[0] - 1] in misfit or (o[1] <= mine and of[o[1] - 1] in misfit):
            at_misfit.append((o, where))
        elif mine < o[1] <= mine + ribs_n and _above(shell, rows.corners(allp[o[1] - 1])) > LAYER_TOL:
            over_s.append((lat.parts[o[1] - mine - 1].component, round(o[2], 3), where))
        else:
            hard.append((o, where))
    return [(len(flat) == 0, "no coplanar overlap among the deck's %d parts or with the lattice's %d parts and the "
             "members' rows outside misfit boards (%s)" % (mine, len(others), flat[:6])),
            (len(hard) == 0, "no deck part into another, a lattice part under S or a member's row beyond %.3f "
             "outside misfit boards (%d: %s)" % (PEN_TOL, len(hard), hard[:6])),
            (INFO, "%s deck volumes: %d meetings and %d coplanar overlaps at misfit boards (%s)"
             % (WARN, len(at_misfit), len(flat_all) - len(flat), at_misfit[:8])),
            (INFO, "%s deck volumes: %d meetings with lattice parts standing over S (component, depth, deck part's "
             "plan point: %s)" % (WARN, len(over_s), over_s[:12]))]


def checks(ctx: Any, tables: Any, shell: geom.Shell, dims: Any) -> list[Check]:
    import seoul_roof as roof   # the facade, loaded before its modules
    curves = roof.spine_curves_of(roof.inputs(ctx))
    spines = ribs.sections(curves)
    d = deck(shell, dims, spines, curves)
    lat = ribs.lattice(shell, dims, spines)
    w = ctx.rows()
    chunk = _chunk()
    idx, models = write(w, d, chunk)
    prs = [w.part(i) for i in idx]
    corners = [rows.corners(r) for r in prs]
    by_kind: dict[str, int] = {}
    for p in d.parts:
        by_kind[p.component] = by_kind.get(p.component, 0) + 1
    return (_check_layer(shell, dims, d, corners) + _check_misfits(shell, dims, d) + _check_cover(shell, dims, d, corners, lat, spines)
            + _check_volumes(shell, d, prs, lat, _member_rows(shell, dims, curves))
            + [(all(w.parts_in(m) <= chunk for m in models), "every Deck model at most %d parts (%d models)"
                % (chunk, len(models))),
               (INFO, "roof deck: %d parts (%s); %s" % (len(d.parts), _counts_line(by_kind), _counts_line(d.counts)))])
