"""The stadium roof's ribs module's resolve pass (brief 42 answers 121 and 130; b1's section `Roof`): run once by
seoul_roof_ribs_layout.lattice over the Builder's parts, after every lobe is laid. Pure Python, no rows written and no
ctx; seoul_roof_ribs_layout's docstring is the lattice's design (its "Conflicts" are this pass).
The suite: python3 studio/context/tests/seoul_roof_ribs_test.py

What it does: up to MAX_RESOLVE rounds over the parts' volumes and faces (seoul_stadium_checks.solids and coplanar,
the members' stand-in boxes included, never two stand-ins against each other). Of each meeting pair it fits or leaves
out one part (loser): a node (its plate, bolt caps and tenon ends together), else a fill (shortened clear when it can
be, its tip drawn back toward its rib's end), else the shorter rib piece. A rib piece is shortened from its end toward
the part it meets, the longest that clears it, so that end lands on that part, when the end is no station (two pieces
of one rib meeting) and the piece keeps at least COPLANAR_SET; else it is left out. What still meets after the last
round is counted (N_UNRESOLVED). The Builder's parts, joints and nodes are compacted to what is left.

API
    resolve(b) -> None: the pass over Builder b (seoul_roof_ribs_layout.Builder), in place; its counts updated.
    meets(a, b) -> bool; fill_length(p, length) -> Part; fit_fill(p, other) -> Part or None; piece_length(p, length,
        high) -> Part; fit_piece(p, other, stations) -> Part or None.
"""
from __future__ import annotations

from typing import Any, Optional

import seoul_rows as rows
import seoul_stadium_checks as sc
from seoul_roof_ribs_layout import (
    C_FILL, C_PLATE, C_RIB, COPLANAR_SET, FIT_STEPS, MAX_RESOLVE, N_FILLS, N_FIT_FILL, N_FIT_PIECE, N_NO_FILL,
    N_NO_NODE, N_NO_PIECE, N_NODE_PARTS, N_NODES, N_PIECES, N_UNRESOLVED, NODE_TENONS, Part, _at, _cross, _dot, _sub,
    part_row)


def resolve(b: Any) -> None:
    """Nodes, fills and rib pieces fitted or left out where their volumes meet another part or a member's stand-in,
    or their faces lie in one plane with another's (module docstring)."""
    mine = len(b.parts)
    live: list[Optional[Part]] = list(b.parts) + list(b.members.boxes())
    stations = {(j.part, j.high) for j in b.joints if j.point is not None}
    for _ in range(MAX_RESOLVE):
        idx = [i for i, p in enumerate(live) if p is not None]
        prs = [part_row(p) for p in live if p is not None]
        pairs = sc.solids(prs, rows.corners)["offenders"] + sc.coplanar(prs, rows.corners)["offenders"]
        changed = False
        unresolved = 0
        for i, j, _ in pairs:
            x, y = idx[i - 1], idx[j - 1]
            if live[x] is None or live[y] is None or x >= mine:   # x < y: two members' stand-ins
                continue
            pick = _loser(live, x, y)
            if pick is None:
                unresolved += 1
                continue
            _fit_or_drop(b, live, pick, live[y if pick == x else x], stations)
            changed = True
        b.counts[N_UNRESOLVED] = unresolved
        if not changed:
            break
    _compact(b, live[:mine])


def _fit_or_drop(b: Any, live: list[Optional[Part]], pick: int, other: Optional[Part],
                 stations: set[tuple[int, bool]]) -> None:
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
    _drop(b, live, pick)


def _loser(live: list[Optional[Part]], a: int, b: int) -> Optional[int]:
    """The part to fit or leave out of a meeting pair: a node, else a fill (shortened clear when it can be), else the
    shorter rib piece (never a member's stand-in)."""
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


def _compact(b: Any, live: list[Optional[Part]]) -> None:
    remap: dict[int, int] = {}
    parts: list[Part] = []
    for i, p in enumerate(live):
        if p is not None:
            remap[i] = len(parts)
            parts.append(p)
    b.parts = parts
    b.joints = [j._replace(part=remap[j.part]) for j in b.joints if j.part in remap]
    b.nodes = [(remap[i], p, d) for i, p, d in b.nodes if i in remap]


def meets(a: Part, b: Part) -> bool:
    """Whether two parts' volumes overlap past PEN_TOL or their faces lie in one plane (the resolve pass's tests)."""
    prs = [part_row(a), part_row(b)]
    return len(sc.solids(prs, rows.corners)["offenders"]) > 0 or len(sc.coplanar(prs, rows.corners)["offenders"]) > 0


def fill_length(p: Part, length: float) -> Part:
    """A fill wedge with its along leg cut to `length`, its right angle and the leg across the rib's end kept."""
    ez = _cross(p.ex, p.ey)
    return p._replace(c=_at(p.c, (ez, (p.sy - length) / 2)), sy=length)


def _longest(p: Part, other: Part, cut: Any, full: float) -> Optional[Part]:
    """cut(p, length) at the longest length from COPLANAR_SET to full that clears other (bisection, FIT_STEPS), or None
    when even COPLANAR_SET long it meets."""
    if meets(cut(p, COPLANAR_SET), other):
        return None
    lo, hi = COPLANAR_SET, full
    for _ in range(FIT_STEPS):
        mid = (lo + hi) / 2
        lo, hi = (mid, hi) if not meets(cut(p, mid), other) else (lo, mid)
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
