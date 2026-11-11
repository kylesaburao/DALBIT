"""The stadium roof's ribs module's resolve pass (brief 42 answers 121 and 130; b1's section `Roof`): run once by
seoul_roof_ribs_layout.lattice over the Builder's parts, after every lobe is laid. Pure Python, no rows written and no
ctx; seoul_roof_ribs_layout's docstring is the lattice's design (its "Conflicts" are this pass).
The suite: python3 studio/context/tests/seoul_roof_ribs_test.py

What it does: up to MAX_RESOLVE rounds over the parts' volumes and faces (seoul_stadium_checks.PairSweep, the solids and
coplanar tests retesting only the pairs with a part changed since the last round, the members' stand-in boxes included,
never two stand-ins against each other). Of each meeting pair it fits or leaves
out one part (loser): a fill meeting a node (shortened clear, else left out: the plate holds a turn's corner point
under its rib), else a node (its plate, bolt caps and tenon ends together), else a fill (shortened clear when it can be, its tip drawn back toward its rib's end), else the shorter rib
piece. A rib piece is shortened from its end toward
the part it meets, the longest that clears it, so that end lands on that part, when the end is no station (two pieces
of one rib meeting) and the piece keeps at least COPLANAR_SET; else it keeps what clears the part from each end, two
stretches each holding its own joint (_split), and is left out only when neither stands. What still meets after the last
round is counted (N_UNRESOLVED). A rib piece end left touching nothing runs on along its line to what it meets next (_close_ends), and the rounds run
once more. A fill meeting a tower or mouth edge's built row (seoul_roof_edges' rows reach past their stand-ins at a
chain's bend) is then shortened clear of it (_fit_built_edges). The Builder's parts, joints and nodes are compacted to
what is left.

API
    resolve(b) -> None: the pass over Builder b (seoul_roof_ribs_layout.Builder), in place; its counts updated.
    holed(b, holes) -> [seoul_roof_fin_holes.Dropped]: after the pass, every part entering a kit tower's fin left out
        (holes: seoul_roof_fin_holes.Holes; a node's plate, bolt caps and tenon ends together, so nothing hangs off a
        plate that is gone), the parts, joints and nodes compacted; what it left out, printed (WARN).
    meets(a, b) -> bool; fill_length(p, length) -> Part; fit_fill(p, other) -> Part or None; piece_length(p, length,
        high) -> Part; fit_piece(p, other, stations) -> Part or None.
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple, Optional

import seoul_roof_fin_holes as fin_holes
import seoul_rows as rows
import seoul_stadium_checks as sc
from seoul_roof_ribs_layout import (
    C_BOLT, C_FILL, C_NODE_TENON, C_PLATE, C_RIB, COPLANAR_SET, FIT_STEPS, JOINT_TOL, MAX_RESOLVE, N_FILLS, N_FIT_FILL, N_FIT_PIECE, N_NO_FILL, N_NO_NODE, N_NO_PIECE, N_NODE_PARTS, N_NODES, N_PIECES, N_SPLIT, N_UNRESOLVED,
    NODE_TENONS, PEN_TOL, WARN, Part, _at, _cross, _dot, _sub, part_row)


FIT_SLIVER = sc.SLIVER_AREA / 2   # the pass fits to half the checks' area, so the rows' rounding can't tip a fit over it
NEAR_REACH = 1.0    # a part's own largest size counts toward its reach when searching round an end
SPARE_SPLITS = 64   # room for the rib pieces split in the pass (raises when it runs out)


def resolve(b: Any) -> None:
    """Nodes, fills and rib pieces fitted or left out where their volumes meet another part or a member's stand-in,
    or their faces lie in one plane with another's (module docstring)."""
    mine = len(b.parts) + SPARE_SPLITS
    live: list[Optional[Part]] = list(b.parts) + [None] * SPARE_SPLITS + list(b.members.boxes())
    stations = {(j.part, j.high) for j in b.joints if j.point is not None}
    after: dict[int, int] = {}     # a piece's index -> the second stretch split from it (built right after it)
    sweep = sc.PairSweep(rows.corners, sliver=FIT_SLIVER)
    _rounds(b, live, mine, stations, after, sweep)
    if _close_ends(b, live, mine, after):
        _rounds(b, live, mine, stations, after, sweep)
    _fit_built_edges(b, live, mine)
    _compact(b, live[:mine], after)


NODE_PARTS = (C_PLATE, C_BOLT, C_NODE_TENON)   # a node's parts, which go together (their Meta source id is the node's)


def holed(b: Any, holes: fin_holes.Holes) -> list[fin_holes.Dropped]:
    """The Builder's parts entering a kit tower's fin left out, a node's together (module docstring)."""
    kept, cut = fin_holes.cut(holes, range(len(b.parts)), lambda i: rows.corners(part_row(b.parts[i])))
    if len(cut) == 0:
        return cut
    gone = set(range(len(b.parts))) - set(kept)
    nodes = {b.parts[i].sid for i in gone if b.parts[i].component in NODE_PARTS}
    gone |= {i for i, p in enumerate(b.parts) if p.component in NODE_PARTS and p.sid in nodes}
    for i in gone:   # counted as _drop counts a part it leaves out
        comp = b.parts[i].component
        if comp == C_PLATE:
            b.counts[N_NODES] -= 1
        elif comp == C_FILL:
            b.counts[N_FILLS] -= 1
        elif comp not in NODE_PARTS:
            b.counts[N_PIECES] -= 1
    b.counts[N_NODE_PARTS] -= sum(1 for i in gone if b.parts[i].component in NODE_PARTS)
    _compact(b, [None if i in gone else p for i, p in enumerate(b.parts)], {})
    print("%s %s" % (WARN, fin_holes.warn_line("seoul_roof_ribs", cut)))
    return cut


def _fit_built_edges(b: Any, live: list[Optional[Part]], mine: int) -> None:
    """Each fill meeting an edge's built row, shortened clear of it (the module docstring)."""
    import seoul_roof_edges as edges   # lazily: only this pass reads the edges' rows
    w = rows.RowWriter()
    edges.emit(w, b.sh, b.dims, None)
    built = [w.part(i) for i in range(1, w.count() + 1)]
    idx = [i for i, p in enumerate(live[:mine]) if p is not None and p.component == C_FILL]
    fills = [part_row(live[i]) for i in idx]
    for i, j, _ in sc.solids(fills + built, rows.corners)["offenders"]:
        if i > len(fills) or j <= len(fills):
            continue
        p = live[idx[i - 1]]
        row = built[j - len(fills) - 1]
        fitted = _longest(p, row, fill_length, p.sy, _meets_row) if p is not None else None
        if fitted is None:
            print("%s seoul_roof_ribs_resolve: a fill at (%.1f, %.1f) can't clear an edge's row" % (WARN, p.c[0], p.c[1]))
            continue
        live[idx[i - 1]] = fitted
        b.counts[N_FIT_FILL] += 1


def _meets_row(a: Part, row: list[Any]) -> bool:
    """Whether a part overlaps a built row past half of PEN_TOL, so the rows' rounding can't tip a fit over it."""
    return len(sc.solids([part_row(a), row], rows.corners, tol=PEN_TOL / 2)["offenders"]) > 0


class _Read(NamedTuple):
    """The live parts as seoul_roof_ribs' end checks read them."""
    rows: list[list[Any]]
    corners: list[Any]
    source: list[str]
    component: list[str]


def _close_ends(b: Any, live: list[Optional[Part]], mine: int, after: dict[int, int]) -> bool:
    """A rib piece end left touching nothing (what it landed on was fitted back) runs on along its line to the first
    part it meets, within the rib's width. Whether any did."""
    import seoul_roof_ribs as ribs   # lazily: it reads the layout, which runs this pass
    moved = set(after.values())
    order: list[int] = []
    for i in range(mine):
        k: Optional[int] = None if i in moved else i
        while k is not None:
            if live[k] is not None:
                order.append(k)
            k = after.get(k)
    kept = [p for p in (live[i] for i in order) if p is not None]
    prs = [part_row(p) for p in kept]
    read = _Read(prs, [rows.corners(r) for r in prs], [p.sid for p in kept], [p.component for p in kept])
    members = [rows.corners(part_row(p)) for p in live[mine:] if p is not None]
    _, ends = ribs._stations(read, b.sh, b.sz.w * ribs.STATION_REACH_SHARE)
    hub = b.dims.HUB_CLEAR + b.sz.w / 2 + b.sz.h + JOINT_TOL
    loose, _, _ = ribs.loose_ends(read, ends, members + read.corners, b.sh, hub)
    changed = False
    for k, high in loose:
        p = kept[k]
        long = piece_length(p, p.sx + b.sz.w, high)
        best: Optional[Part] = None
        for q in live:
            if q is None or q is p or math.dist(q.c, p.c) > p.sx + b.sz.w + NEAR_REACH * max(q.sx, q.sy, q.sz):
                continue
            if meets(long, q):
                got = _longest(p, q, lambda x, length: piece_length(x, length, high), long.sx)
                if got is not None and got.sx >= p.sx and (best is None or got.sx < best.sx):
                    best = got
        if best is not None:
            live[order[k]] = best
            changed = True
    return changed


def _rounds(b: Any, live: list[Optional[Part]], mine: int, stations: set[tuple[int, bool]], after: dict[int, int],
            sweep: sc.PairSweep) -> None:
    for _ in range(MAX_RESOLVE):
        deep, flat = sweep.offenders({i: part_row(p) for i, p in enumerate(live) if p is not None})
        changed = False
        unresolved = 0
        for x, y, _ in deep + flat:
            if live[x] is None or live[y] is None or x >= mine:   # x < y: two members' stand-ins
                continue
            pick = _loser(live, x, y)
            if pick is None:
                unresolved += 1
                continue
            _fit_or_drop(b, live, pick, live[y if pick == x else x], stations, after)
            changed = True
        b.counts[N_UNRESOLVED] = unresolved
        if not changed:
            break


def _fit_or_drop(b: Any, live: list[Optional[Part]], pick: int, other: Optional[Part],
                 stations: set[tuple[int, bool]], after: dict[int, int]) -> None:
    p = live[pick]
    fitted = fit_fill(p, other) if other is not None else None
    if fitted is not None:
        live[pick] = fitted
        b.counts[N_FIT_FILL] += 1
        return
    shorter = fit_piece(p, other, {high for part, high in stations if part == pick}) if other is not None else None
    if shorter is not None:
        live[pick] = shorter
        b.counts[N_FIT_PIECE] += 1
        return
    if other is not None and _split(b, live, pick, other, stations, after):
        return
    _drop(b, live, pick)


def _split(b: Any, live: list[Optional[Part]], pick: int, other: Part, stations: set[tuple[int, bool]],
           after: dict[int, int]) -> bool:
    """A rib piece the other part runs into along its side (both its ends held at stations or on what they meet) keeps
    what clears it from each end: each stretch keeps that end's joint and lands on `other` at its cut. False when it
    isn't a rib piece or neither stretch stands."""
    p = live[pick]
    if p is None or p.component != C_RIB:
        return False
    low = _longest(p, other, lambda q, length: piece_length(q, length, True), p.sx)
    high = _longest(p, other, lambda q, length: piece_length(q, length, False), p.sx)
    if low is None and high is None:
        return False
    if low is None or high is None:
        live[pick] = low if low is not None else high
        b.counts[N_FIT_PIECE] += 1
        if (pick, low is None) in stations or (pick, low is not None) in stations:
            _run_neighbour_on(live, pick, low is None, p.sx, other)
        return True
    spare = live.index(None, len(b.parts))
    if spare >= len(b.parts) + SPARE_SPLITS:
        raise ValueError("seoul_roof_ribs_resolve: more split pieces than SPARE_SPLITS")
    live[pick], live[spare] = low, high
    if pick in after:
        after[spare] = after[pick]
    after[pick] = spare
    if (pick, True) in stations:
        stations.discard((pick, True))
        stations.add((spare, True))
    b.joints = [j._replace(part=spare) if j.part == pick and j.high else j for j in b.joints]
    b.counts[N_PIECES] += 1
    b.counts[N_SPLIT] += 1
    return True


def _run_neighbour_on(live: list[Optional[Part]], pick: int, cut_low: bool, reach: float, other: Part) -> None:
    """The piece beside a stretch cut back from their shared station runs on along its own line to land on `other`,
    the part that took the stretch's end, or, when its line passes that by within reach, on the stretch itself."""
    k = pick - 1 if cut_low else pick + 1
    q = live[k] if 0 <= k < len(live) else None
    p = live[pick]
    if q is None or p is None or q.component != C_RIB or q.sid != p.sid:
        return
    high = cut_low
    target = other if meets(piece_length(q, q.sx + reach, high), other) else p
    grown = _longest(q, target, lambda x, length: piece_length(x, length, high), q.sx + reach)
    if grown is not None:
        live[k] = grown


def _loser(live: list[Optional[Part]], a: int, b: int) -> Optional[int]:
    """The part to fit or leave out of a meeting pair: a fill meeting a node (shortened clear, else left out: a node's
    plate holds a turn's corner point under the rib), else a node, else a fill, else the shorter rib piece (never a
    member's stand-in)."""
    for x, y in ((a, b), (b, a)):
        p, q = live[x], live[y]
        if p is not None and q is not None and p.component == C_FILL and q.component == C_PLATE:
            return x
    for comp in (C_PLATE, C_FILL):
        for x in (b, a):
            p = live[x]
            if p is not None and p.component == comp:
                return x
    pieces = [(p.sx, x) for x in (a, b) for p in [live[x]] if p is not None and p.component == C_RIB]
    if len(pieces) == 0:
        return None
    return min(pieces)[1]


def _drop(b: Any, live: list[Optional[Part]], x: int) -> None:
    p = live[x]
    if p is None:
        raise ValueError("seoul_roof_ribs_resolve: part %d is already left out" % x)
    if p.component == C_PLATE:
        for y in b.node_parts.pop(x):
            live[y] = None
        b.counts[N_NO_NODE] += 1
        b.counts[N_NODES] -= 1
        b.counts[N_NODE_PARTS] -= b.sz.bolts + NODE_TENONS + 1
    elif p.component == C_FILL:
        live[x] = None
        b.counts[N_NO_FILL] += 1
        b.counts[N_FILLS] -= 1
    else:
        live[x] = None
        b.counts[N_NO_PIECE] += 1
        b.counts[N_PIECES] -= 1


def _compact(b: Any, live: list[Optional[Part]], after: dict[int, int]) -> None:
    """The parts left, in build order, a split piece's second stretch right after its first (its rib's order)."""
    remap: dict[int, int] = {}
    parts: list[Part] = []
    moved = set(after.values())

    def place(i: int) -> None:
        p = live[i]
        if p is not None:
            remap[i] = len(parts)
            parts.append(p)
        if i in after:
            place(after[i])
    for i in range(len(live)):
        if i not in moved:
            place(i)
    b.parts = parts
    b.joints = [j._replace(part=remap[j.part]) for j in b.joints if j.part in remap]
    b.nodes = [(remap[i], p, d) for i, p, d in b.nodes if i in remap]


def meets(a: Part, b: Part) -> bool:
    """Whether two parts' volumes overlap past PEN_TOL or their faces lie in one plane (the resolve pass's tests)."""
    prs = [part_row(a), part_row(b)]
    return len(sc.solids(prs, rows.corners)["offenders"]) > 0 or len(sc.coplanar(prs, rows.corners, sliver=FIT_SLIVER)["offenders"]) > 0


def fill_length(p: Part, length: float) -> Part:
    """A fill wedge with its along leg cut to `length`, its right angle and the leg across the rib's end kept."""
    ez = _cross(p.ex, p.ey)
    return p._replace(c=_at(p.c, (ez, (p.sy - length) / 2)), sy=length)


def _longest(p: Part, other: Any, cut: Any, full: float, hits: Any = None) -> Optional[Part]:
    """cut(p, length) at the longest length from COPLANAR_SET to full that clears other (bisection, FIT_STEPS; hits(part,
    other) the test, meets by default), or None when even COPLANAR_SET long it meets."""
    hits = meets if hits is None else hits
    if hits(cut(p, COPLANAR_SET), other):
        return None
    lo, hi = COPLANAR_SET, full
    for _ in range(FIT_STEPS):
        mid = (lo + hi) / 2
        lo, hi = (mid, hi) if not hits(cut(p, mid), other) else (lo, mid)
    return cut(p, lo)


def fit_fill(p: Optional[Part], other: Part) -> Optional[Part]:
    """A fill shortened (its tip drawn back toward the rib's end, so it stays inside its own triangle) until it clears
    `other`, the longest that does; None when it isn't a fill or meets `other` even COPLANAR_SET long."""
    if p is None or p.component != C_FILL:
        return None
    return _longest(p, other, fill_length, p.sy)


def piece_length(p: Part, length: float, high: bool) -> Part:
    """A rib piece cut to `length` along its X from its high (+X) or low end, the other end kept."""
    shift = (p.sx - length) / 2
    return p._replace(c=_at(p.c, (p.ex, -shift if high else shift)), sx=length)


def fit_piece(p: Optional[Part], other: Part, station_ends: set[bool]) -> Optional[Part]:
    """A rib piece shortened from its end toward `other` (by their centres along the piece) until it clears it, the
    longest that does; None when it isn't a rib piece, that end is a station (station_ends: the piece's ends that
    are), or it meets `other` even COPLANAR_SET long."""
    if p is None or p.component != C_RIB:
        return None
    high = _dot(_sub(other.c, p.c), p.ex) > 0
    if high in station_ends:
        return None
    return _longest(p, other, lambda q, length: piece_length(q, length, high), p.sx)
