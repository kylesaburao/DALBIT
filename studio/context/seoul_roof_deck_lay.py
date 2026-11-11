"""The stadium roof deck's layout (b1's section `Roof`): every lobe's runs laid, lifted off the lattice and the members'
rows, cleared of the fills they still meet, and holed round the kit towers' fins. Pure but for reading the lattice and
building the members' rows on a scratch writer; no ctx. seoul_roof_deck's docstring is the deck's design and its
contract.
The suite: python3 studio/context/tests/seoul_roof_deck_test.py

API
    deck(shell, dims, spines, curves=None) -> Deck: the layout (seoul_roof_deck's API), memoized on the shell.
    _add_lifts(d, others, lifts) -> bool: each board's lift raised by the deepest it meets a part of others.
    _member_rows(shell, dims, curves) -> [row]: the rows MEMBER_MODULES build.
"""
from __future__ import annotations

import importlib
from typing import Any, Sequence

import seoul_memo
import seoul_roof_deck_joints as joints_of   # the board joints under the joints gate
import seoul_roof_fin_holes as fin_holes
import seoul_roof_geom as geom
import seoul_roof_lattice as lattice
import seoul_roof_ribs as ribs
import seoul_roof_ribs_layout as rlay
import seoul_rows as rows
import seoul_stadium_checks as sc
from seoul_roof_deck_base import (
    CLEAR_ROUNDS, DECK_MEMO, LIFT_ROUNDS, LIFT_STEP, MEMBER_MODULES, N_BOARDS, N_BOXES, N_CLEARED, N_DROPPED, N_EMPTY,
    N_FIN, N_MISFIT, N_RUNS, N_SPLIT, N_WEDGES, OWNER_STRIDE, WARN, Board, Deck, Vec, sizes,
)
from seoul_roof_deck_cover import bays, cover
from seoul_roof_deck_run import CutRun, _run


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


def _member_rows(shell: geom.Shell, dims: Any, curves: Any) -> list[list[Any]]:
    """The rows MEMBER_MODULES build (each module's own, on a scratch writer)."""
    w = rows.RowWriter()
    for name in MEMBER_MODULES:
        importlib.import_module(name).build(w, shell, dims, curves)
    return [w.part(i) for i in range(1, w.count() + 1)]
