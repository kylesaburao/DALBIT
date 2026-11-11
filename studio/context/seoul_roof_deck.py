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

Files (this module is the facade seoul_roof calls; each part is a sibling module in this folder)
    seoul_roof_deck_base.py     the names, the sizes, the vector helpers and the records
    seoul_roof_deck_cover.py    the cover and the bays
    seoul_roof_deck_board.py    one board: its frame's coordinates, its region, S's stray under it, its pieces
    seoul_roof_deck_run.py      one run: its cuts, its chords' fit, its splits, its boards with their lifts
    seoul_roof_deck_joints.py   the board joints under the joints gate
    seoul_roof_deck_lay.py      the layout: the lift and clear rounds, the fins' holes, the members' rows
    seoul_roof_deck_write.py    writing the parts and the printed lines
    seoul_roof_deck_checks.py   the checks
    this file                   build, and the names the deck's importers and its suite read
"""
from __future__ import annotations

from typing import Any, Optional, Sequence

import seoul_roof_geom as geom
import seoul_roof_ribs as ribs
import seoul_stadium_checks as sc   # read through this module by the suite (deck.sc)
from seoul_roof_deck_base import (
    BAR_ASPECT, BOARD_ID, BOARD_L, BOARD_MIN, C_BOARD, C_BOARD_CUT, COPLANAR_SET, COVER_TOL, DECK_MEMO, DECK_SAG_SHARE,
    FACE_SET, INFO, JOINT_TOL, LAYER_TOL, LIFT_STEP, LOCKED, MEMBER_MODULES, MODEL_DECK, N_DROPPED, N_MISFIT,
    PASS_FAN, PASS_STRIP, PEN_TOL, PENDING, SEAM_W, SKIN_DIP, WARN, Bay, Board, Check, Deck, Face2, Frame, P2, Poly,
    Sizes, Vec, sizes,
)
from seoul_roof_deck_board import Piece, _clear, _part, _plan, pieces
from seoul_roof_deck_checks import checks
from seoul_roof_deck_cover import bays, clip, cover
from seoul_roof_deck_lay import _add_lifts, _deck, _member_rows, deck
from seoul_roof_deck_run import CutRun, Fit, _cut_run, _lifted
from seoul_roof_deck_write import _chunk, _counts_line, _misfit_line, write

__all__ = (  # the API (module docstring), and the names the deck's importers, its suite and its siblings' docs read
    "build", "checks", "deck", "cover", "clip", "bays", "pieces", "write", "sizes", "ribs", "sc",
    "BAR_ASPECT", "BOARD_ID", "BOARD_L", "BOARD_MIN", "C_BOARD", "C_BOARD_CUT", "COPLANAR_SET", "COVER_TOL",
    "DECK_MEMO", "DECK_SAG_SHARE", "FACE_SET", "INFO", "JOINT_TOL", "LAYER_TOL", "LIFT_STEP", "LOCKED",
    "MEMBER_MODULES", "MODEL_DECK", "PASS_FAN", "PASS_STRIP", "PEN_TOL", "PENDING", "SEAM_W", "SKIN_DIP", "WARN",
    "Bay", "Board", "Check", "CutRun", "Deck", "Face2", "Fit", "Frame", "P2", "Piece", "Poly", "Sizes", "Vec",
    "_add_lifts", "_chunk", "_clear", "_cut_run", "_deck", "_lifted", "_member_rows", "_part", "_plan",
)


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
