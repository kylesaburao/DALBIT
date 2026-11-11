"""The stadium roof deck's layout (b1's section `Roof`): every lobe's runs laid, lifted off the lattice and the members'
rows, and holed round the kit towers' fins. Pure but for reading the lattice and building the members' rows on a
scratch writer; no ctx. seoul_roof_deck's docstring is the deck's design and its contract.
The suite: python3 studio/context/tests/seoul_roof_deck_test.py

API
    deck(shell, dims, spines, curves=None) -> Deck: the layout (seoul_roof_deck's API), memoized on the shell.
    _add_lifts(d, others, lifts) -> bool: each board's lift raised by the most a part of others it meets stands over
        its underside (rise).
    rise(board, n, other) -> float: how far a solid's highest point inside a board part's footprint, seen along the
        board's normal n, stands over the part's underside (corners each; 0 when none does).
    _member_rows(shell, dims, curves) -> [row]: the rows MEMBER_MODULES build.
"""
from __future__ import annotations

import importlib
import itertools
from typing import Any, Optional, Sequence

import seoul_memo
import seoul_roof_deck_joints as joints_of   # the board joints under the joints gate
import seoul_roof_fin_holes as fin_holes
import seoul_roof_geom as geom
import seoul_roof_lattice as lattice
import seoul_roof_ribs as ribs
import seoul_rows as rows
import seoul_stadium_checks as sc
from seoul_roof_deck_base import (
    DECK_MEMO, LIFT_ROUNDS, LIFT_STEP, MEMBER_MODULES, N_BOARDS, N_BOXES, N_DROPPED, N_EMPTY, N_FIN, N_MISFIT, N_RUNS,
    N_SPLIT, N_WEDGES, OWNER_STRIDE, WARN, Board, Deck, Vec, _cross, _dot, _mul, _sub, _unit, sizes,
)
from seoul_roof_deck_cover import bays, cover
from seoul_roof_deck_run import CutRun, _run

SIDE_DOT = 0.5   # a construction parameter: a board part's face is a side when its normal is nearer square to the
                 # board's normal than along it (each face is exactly one or the other, so any share between holds)


def deck(shell: geom.Shell, dims: Any, spines: Sequence[tuple[float, float]], curves: Any = None) -> Deck:
    """The deck's boards in build order (module docstring): built once per shell, dims and spines (seoul_memo.on_object,
    DECK_MEMO), so the build and the checks read one."""
    return seoul_memo.on_object(shell, DECK_MEMO, lambda: _deck(shell, dims, spines, curves), (dims,),
                                [[tuple(s) for s in spines], curves is not None])


def _deck(shell: geom.Shell, dims: Any, spines: Sequence[tuple[float, float]], curves: Any) -> Deck:
    """The boards, laid again with their lifts until they meet nothing under them, LIFT_ROUNDS rounds at most."""
    others = [ribs.part_row(p) for p in ribs.lattice(shell, dims, spines).parts]
    if curves is not None:
        others += _member_rows(shell, dims, curves)
    lifts: dict[str, float] = {}
    held: dict[str, CutRun] = {}
    d = _lay_deck(shell, dims, spines, lifts, held)
    for _ in range(LIFT_ROUNDS):
        met = _add_lifts(d, others, lifts)
        if not (joints_of.even(_runs(d), lifts, LIFT_STEP) or met):
            break
        d = _lay_deck(shell, dims, spines, lifts, held)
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
    """Each board's lift raised by the most a part of others it meets past PEN_TOL stands over its underside inside
    its footprint (rise), so one lay seats it on that part's top however thin the part (the overlap the solids test
    reads is a thin part's own thickness, short of its reach); whether any board meets one."""
    mine = [ribs.part_row(p) for p in d.parts]
    normal = {b.sid: b.n for b in d.boards}
    highest: dict[str, float] = {}
    for i, j, _ in sc.solids(mine + others, rows.corners)["offenders"]:
        if i <= len(mine) < j:
            sid = d.parts[i - 1].sid
            got = rise(rows.corners(mine[i - 1]), normal[sid], rows.corners(others[j - len(mine) - 1]))
            highest[sid] = max(highest.get(sid, 0.0), got)
    for sid, up in highest.items():
        lifts[sid] = lifts.get(sid, 0.0) + up
    return len(highest) > 0


Plane = tuple[Vec, float]   # an outward unit normal m and its offset: the solid lies where m . x <= offset


def _planes(points: Sequence[Vec]) -> list[Plane]:
    """A convex solid's face planes (seoul_stadium_checks.faces), each facing out."""
    centre = _mul(tuple(sum(p[k] for p in points) for k in range(3)), 1.0 / len(points))
    out = []
    for face in sc.faces(points):
        a, b, c = points[face[0]], points[face[1]], points[face[2]]
        m = _unit(_cross(_sub(b, a), _sub(c, a)))
        if _dot(m, _sub(centre, a)) > 0.0:
            m = _mul(m, -1.0)
        out.append((m, _dot(m, a)))
    return out


def _meet(p: Plane, q: Plane, r: Plane) -> Optional[Vec]:
    """The point on all three planes; None where they share no single point."""
    det = _dot(p[0], _cross(q[0], r[0]))
    if abs(det) <= geom.EPS:
        return None
    qr, rp, pq = _cross(q[0], r[0]), _cross(r[0], p[0]), _cross(p[0], q[0])
    return tuple((p[1] * qr[k] + q[1] * rp[k] + r[1] * pq[k]) / det for k in range(3))   # type: ignore[return-value]


def rise(board: Sequence[Vec], n: Vec, other: Sequence[Vec]) -> float:
    """How far the solid with corners `other` stands over the board part's underside (its corners `board`, n its
    board's normal) at its highest point inside the part's footprint: the most n . x over the solid cut by the part's
    sides (its faces square to n), found at the corners of that cut (three planes meeting inside all the rest)."""
    sides = [p for p in _planes(board) if abs(_dot(p[0], n)) < SIDE_DOT]
    cut = sides + _planes(other)
    under = min(_dot(n, p) for p in board)
    tol = sc.PLANE_EPS * max(abs(c) for p in list(board) + list(other) for c in p)   # the meets' float error
    top = under
    for planes in itertools.combinations(cut, 3):
        x = _meet(*planes)
        if x is not None and all(_dot(m, x) <= at + tol for m, at in cut):
            top = max(top, _dot(n, x))
    return top - under


def _lay_deck(shell: geom.Shell, dims: Any, spines: Sequence[tuple[float, float]], lifts: dict[str, float],
              held: dict[str, CutRun]) -> Deck:
    """The boards with these lifts; held: the bays' cut runs so far, across this shell's lays (_run)."""
    sz = sizes(dims)
    covers = cover(shell, dims, spines)
    counts = {k: 0 for k in (N_RUNS, N_BOARDS, N_BOXES, N_WEDGES, N_SPLIT, N_MISFIT, N_DROPPED, N_EMPTY)}
    boards: list[Board] = []
    for k, (firsts, _) in enumerate(lattice.ribs(shell, dims.EDGE_SAMPLES)):
        for bay in bays(shell, dims, k, firsts, covers[k]):
            got = _run(shell, bay, sz, counts, lifts, held)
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
