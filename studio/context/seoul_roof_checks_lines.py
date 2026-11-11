"""The stadium roof's section-wide lines (brief 42; b1's section `Roof`; seoul_roof_checks' header): overlap, budget,
heights, lowest and flags, pure (rows, Solids and values passed in, no ctx). seoul_roof_checks re-exports this module's
API. Plan studs, z above the street.
The suite: python3 studio/context/tests/seoul_roof_checks_test.py

API
    Leftovers; leftovers_of(shell, dims) -> Leftovers; overlap_lines(rows, owner_of, tol, left=None) -> [Check].
    budget_lines(counts, total, lo, hi) -> [Check].
    Probe; top_at(s, xy) -> float; built_top(roof_solids, xy, radius) -> float or None;
      height_lines(roof_solids, probes, skin, tol) -> [Check]; lowest_lines(roof_solids, lowest, floor, tol) -> [Check].
    FlagValues; top_centre(row) -> Vec; is_member(row, height, v) -> bool; flag_lines(rows, height, v) -> [Check].
"""
from __future__ import annotations

import math
from collections import Counter
from typing import Any, Callable, NamedTuple, Optional, Sequence

import seoul_roof_geom as geom
import seoul_rows as sr
import seoul_stadium_checks as sc
from seoul_roof_checks_names import (
    COL, F_CX, F_CY, F_FINISH, F_FLAGS, F_META, F_SHAPE, F_SX, F_SY, F_SZ, HEIGHT_PROBE, INFO, MAX_LISTED, ON_FACE,
    PLUMB_NZ, PROBE_SIZE, Check, Vec,
)
from seoul_roof_checks_solids import Solid, _cross, _dot, _plan_box_apart, _plan_hull, _sub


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
