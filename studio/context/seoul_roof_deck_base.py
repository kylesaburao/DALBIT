"""The stadium roof deck's names, sizes, vector helpers and records (b1's section `Roof`): pure, no rows and no ctx.
seoul_roof_deck's docstring is the deck's design and its contract; every part of the deck reads its values from here.
The suite: python3 studio/context/tests/seoul_roof_deck_test.py

What it holds
- The names: the models' and boards' ids, the components, the passes, the counts' keys (seoul_roof_deck "Models").
- The sizes: each derived from seoul_roof_dims, Kit.Detail (seoul_stadium_checks.kit_detail) or named here, with the
  design's shares.
- The vectors: 3D and plan helpers on plain tuples.
- The records: Face2, Poly, Sizes (sizes(dims)), Bay, Frame, Board and Deck.
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple, Optional, Sequence

import seoul_roof_fin_holes as fin_holes
import seoul_roof_geom as geom
import seoul_roof_ribs as ribs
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
