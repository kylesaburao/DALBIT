"""The stadium roof's clearance lines (brief 42; b1's section `Roof`; the rules in seoul_roof_checks' header): each
peer row's rule against the Roof rows near it, the housed columns' INFO line and the terraces' headroom, pure (Solids
and values passed in, no ctx). seoul_roof_checks re-exports this module's API. Plan studs, z above the street.
The suite: python3 studio/context/tests/seoul_roof_checks_test.py

API
    Rule, Values, Tally: a rule between a Roof row and a peer row, the values the rules read, and a rule's measure.
    rule_of(v, r, p) -> Rule or None: the rule between a Roof row and a peer row; reach(v) -> float.
    clearance_lines(roof_solids, peers, v) -> [Check]; housed_line(ranges, peers) -> [Check].
    Terrace; terrace_lines(roof_solids, terraces, headroom) -> [Check].
"""
from __future__ import annotations

import math
from collections import Counter
from dataclasses import dataclass
from typing import Mapping, NamedTuple, Optional, Sequence

import seoul_roof_edges as edges   # its house ids' roles: the mouth edge beams' and the tower edges' rows
import seoul_roof_fork_rules as fr
import seoul_roof_geom as geom
import seoul_roof_tower_rules as tr
from seoul_roof_checks_names import (
    EXEMPT, EXEMPT_WHY, INFO, LABELS, LBL_DRUM, LBL_EXPOSED, LBL_HANGER, LBL_RIG, LBL_RING, LBL_SEATS, PEER_DRUM,
    PEER_EXPOSED, PEER_HANGER, PEER_HOUSED, PEER_RING, TOWER_TAGS, Check, Range,
)
from seoul_roof_checks_outlines import plan_gap
from seoul_roof_checks_solids import (
    Solid, _plan_box_apart, _plan_hull, box_gap, convex_distance, grid, near, penetration,
)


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


class Terrace(NamedTuple):
    key: str
    region: list[geom.Point2]   # its ledge's outline (its Terraces row, seoul_roof_fit.terrace_outline_of)
    floor: float                # the terrace's floor z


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
