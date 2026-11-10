"""The stadium wall's forks, the checks (brief 56 items 18, 21, 26, 40 and 41): seoul_stadium_wall_forks.checks and
fork_clearances, on the built rows (the Stadium section's tables and, once it has run, the Roof's in ctx.tables),
never a rebuild of the rows. Plan studs.
The suite: python3 studio/context/tests/seoul_stadium_wall_forks_test.py (with the module's)

API
    checks(ctx, tables, lay) -> [(passed, message)]: seoul_stadium_wall_forks.checks' lines (its docstring).
    fork_clearances(ctx) -> {forks.RIB_CLEAR, forks.TOWER_EDGE_CLEAR}: seoul_stadium_wall_forks' (its docstring).
    Pure parts, rows passed in: family_rows(models, parts, metas) -> {component: [row index]};
    least_distance(solids_a, solids_b, reach) -> studs (reach when none is nearer).
"""
from __future__ import annotations

import collections
from typing import Any, Sequence

import seoul_roof_edges as redges
import seoul_rows as rows
import seoul_stadium_wall_forks as forks

Check = tuple[bool, str]
INFO = True
F_MODEL = rows.FIELDS[rows.KEY_PARTS].index("model")
F_META = rows.FIELDS[rows.KEY_PARTS].index("meta")
M_NAME = rows.FIELDS[rows.KEY_MODELS].index("name")
META_SOURCE = rows.FIELDS[rows.KEY_META].index("sourceId")
META_COMPONENT = rows.FIELDS[rows.KEY_META].index("component")
BEAM_COMPONENTS = (redges.C_BEAM, redges.C_CORE, redges.C_END, redges.C_SPRINGER)   # the edge beam itself
LINE_COMPONENTS = (redges.C_LINE, redges.C_LINE_FILL, redges.C_UPLIGHT)            # item 41 moves these off the shoes
PREFIX = "wall forks: "
MAX_LISTED = 5


class Decoded:
    """A section's encoded tables decoded once: parts, models, metas."""

    def __init__(self, tables: dict[str, Any]):
        d = rows.reader(tables).decoded()
        self.parts, self.models, self.metas = d[rows.KEY_PARTS], d[rows.KEY_MODELS], d[rows.KEY_META]

    def model_name(self, i: int) -> str:
        m = self.parts[i - 1][F_MODEL]
        return "" if m == 0 else self.models[m - 1][M_NAME]

    def meta(self, i: int) -> Sequence[Any]:
        return self.metas[self.parts[i - 1][F_META] - 1]

    def select(self, prefix: str) -> list[int]:
        return [i for i in range(1, len(self.parts) + 1) if self.model_name(i).startswith(prefix)]


def family_rows(dec: Decoded) -> dict[str, list[int]]:
    out: dict[str, list[int]] = collections.defaultdict(list)
    for i in dec.select(forks.FAMILY.MODEL_PREFIX):
        out[dec.meta(i)[META_COMPONENT]].append(i)
    return dict(out)


def _solids(dec: Decoded, idx: Sequence[int], owner: str) -> list[Any]:
    import seoul_roof_checks as rc  # loaded here: the roof's checks may import the forks module

    return [rc.solid_of(dec.parts[i - 1], owner, i) for i in idx]


def least_distance(a: Sequence[Any], b: Sequence[Any], reach: float) -> float:
    """The least exact distance between any solid of a and any of b (seoul_roof_checks.Solid), reach at most: b's
    solids found through the roof checks' cell hash round each of a's boxes, the pairs taken in their boxes' gap
    order, stopping once a box gap passes the best found."""
    import seoul_roof_checks as rc

    cells = rc.grid(b)
    cand = sorted((g, i, j) for i, sa in enumerate(a) for j in rc.near(cells, sa.box, reach)
                  if (g := rc.box_gap(sa.box, b[j].box)) < reach)
    best = reach
    for g, i, j in cand:
        if g >= best:
            break
        best = min(best, rc.convex_distance(a[i], b[j]))
    return best


def _near(a: Sequence[Any], b: Sequence[Any], reach: float) -> list[Any]:
    """The solids of b whose box comes within reach of a's boxes' overall box (a shoe's pieces)."""
    lo = [min(s.box[k] for s in a) - reach for k in range(3)]
    hi = [max(s.box[k + 3] for s in a) + reach for k in range(3)]
    return [s for s in b if all(s.box[k] <= hi[k] and s.box[k + 3] >= lo[k] for k in range(3))]


def fork_clearances(ctx: Any) -> dict[str, float]:
    """Without both sections' rows (the roof's checks run alone) nothing is measured: REACH each, the farthest looked."""
    tables = getattr(ctx, "tables", {})
    if not tables.get(forks.STADIUM) or not tables.get(forks.ROOF):
        return {forks.RIB_CLEAR: forks.REACH, forks.TOWER_EDGE_CLEAR: forks.REACH}
    st, rf = Decoded(tables[forks.STADIUM]), Decoded(tables[forks.ROOF])
    mine = _solids(st, st.select(forks.FAMILY.MODEL_PREFIX), forks.STADIUM)
    edges = _solids(rf, rf.select(forks.TOWER_EDGE_PREFIX), forks.ROOF)
    rest = [i for i in range(1, len(rf.parts) + 1)
            if not rf.model_name(i).startswith((forks.MOUTH_PREFIX, forks.TOWER_EDGE_PREFIX))]
    others = _solids(rf, rest, forks.ROOF)
    return {forks.RIB_CLEAR: least_distance(mine, others, forks.REACH),
            forks.TOWER_EDGE_CLEAR: least_distance(mine, edges, forks.REACH)}


# --- the checks -------------------------------------------------------------------------------------------------------
def checks(ctx: Any, tables: dict[str, Any], lay: Any) -> list[Check]:
    dec = Decoded(tables)
    fam = family_rows(dec)
    if not fam:
        return [(False, PREFIX + "no row in a %s model" % forks.FAMILY.MODEL_PREFIX)]
    return (_count_lines(dec, fam, lay) + _chunk_lines(dec) + _landing_lines(dec, fam, lay)
            + _roof_lines(ctx, dec, fam))


def _count_lines(dec: Decoded, fam: dict[str, list[int]], lay: Any) -> list[Check]:
    total = sum(len(v) for v in fam.values())
    want = len(lay.branches)
    landed = sum(len(s.branches) for s in lay.shoes)
    out: list[Check] = [
        (INFO, PREFIX + "%d parts: %s" % (total, ", ".join("%s %d" % (k, len(v)) for k, v in sorted(fam.items())))),
        (INFO, PREFIX + "%d forks, %d branches, %d crossings, %d top shoes; %d branches not built (%s)" % (
            len(lay.forks), want, len(lay.pairs), len(lay.shoes), len(lay.skipped),
            "; ".join("%s %.0f>%.0f" % (s.key, s.pier, s.to) for s in lay.skipped))),
        (landed == want and all(len(f.branches) > 0 for f in lay.forks),
         PREFIX + "every branch has a foot and a shoe (%d of %d land)" % (landed, want)),
        (INFO, PREFIX + "part count %d against item 18's %d to %d for the whole wall" % (
            total, forks.BRIEF_PARTS[0], forks.BRIEF_PARTS[1]))]
    return out


def _chunk_lines(dec: Decoded) -> list[Check]:
    import seoul_plan  # the core's chunk cap

    per = collections.Counter(dec.model_name(i) for i in dec.select(forks.FAMILY.MODEL_PREFIX))
    big = sorted((n, m) for m, n in per.items() if n > seoul_plan.CHUNK)
    return [(len(big) == 0, PREFIX + "%d models, every one at most %d parts (over: %s)" % (
        len(per), seoul_plan.CHUNK, big[:MAX_LISTED]))]


def _by_source(dec: Decoded, idx: Sequence[int]) -> dict[str, list[int]]:
    out: dict[str, list[int]] = collections.defaultdict(list)
    for i in idx:
        out[dec.meta(i)[META_SOURCE]].append(i)
    return out


def _landing_lines(dec: Decoded, fam: dict[str, list[int]], lay: Any) -> list[Check]:
    """Each branch's top seat reaches its shoe's bottom (the shoe's lowest corner) with a part touching a shoe piece,
    one such part per branch the layout lands there, and every seat inside its shoe's footprint."""
    import seoul_roof_checks as rc

    seats = _by_source(dec, fam.get(forks.FAMILY.TOP_SEAT, []))
    shoes = _by_source(dec, fam.get(forks.FAMILY.TOP_SHOE, []))
    want = {forks.SHOE_ID % k: len(s.branches) for k, s in enumerate(lay.shoes, start=1)}
    bad, worst = [], 0.0
    for sid, n in want.items():
        pieces = _solids(dec, shoes.get(sid, []), forks.STADIUM)
        bottom = min((p[2] for s in pieces for p in s.points), default=0.0)
        tops = [s for s in _solids(dec, seats.get(sid, []), forks.STADIUM)
                if abs(max(p[2] for p in s.points) - bottom) <= forks.JOINT_TOL]
        gaps = [min((rc.convex_distance(s, p) for p in pieces), default=float("inf")) for s in tops]
        worst = max([worst] + gaps)
        if len(tops) != n or any(g > forks.JOINT_TOL for g in gaps):
            bad.append(sid)
    over = max((s.shoe.overhang for s in lay.shoes), default=0.0)
    reach = max((max(-s.shoe.along[0], s.shoe.along[1]) for s in lay.shoes), default=0.0)
    return [(len(bad) == 0 and len(shoes) == len(want),
             PREFIX + "every branch lands in a shoe: %d shoes, each arriving branch's seat on its shoe's bottom "
             "(widest gap %.4f, at most %g; %d short: %s)" % (len(shoes), worst, forks.JOINT_TOL, len(bad),
                                                              sorted(bad)[:MAX_LISTED])),
            (over <= forks.JOINT_TOL,
             PREFIX + "every top seat inside its shoe's footprint (furthest past %.3f)" % over),
            (reach <= forks.SHOE_HALF_ALONG + forks.JOINT_TOL,
             PREFIX + "every shoe within seoul_stadium_wall_dims.SHOE_HALF_ALONG %.2f of its pier's bearing along the "
             "beam, where the roof breaks its light line (item 41): the longest reaches %.2f" % (
                 forks.SHOE_HALF_ALONG, reach))]


def _roof_lines(ctx: Any, dec: Decoded, fam: dict[str, list[int]]) -> list[Check]:
    """Each shoe against its mouth's edge beam rows: touching, reaching in at most JOINT_TOL; the light line's and the
    uplights' overlaps (item 41's break, the roof's, not yet in)."""
    import seoul_roof_checks as rc

    roof_tables = getattr(ctx, "tables", {}).get(forks.ROOF, {})
    if not roof_tables:
        return [(True, PREFIX + "%s the shoes against the edge beams: the Roof section hasn't run" % forks.PENDING)]
    rf = Decoded(roof_tables)
    mouth = rf.select(forks.MOUTH_PREFIX)
    beam = _solids(rf, [i for i in mouth if rf.meta(i)[META_COMPONENT] in BEAM_COMPONENTS], forks.ROOF)
    line = _solids(rf, [i for i in mouth if rf.meta(i)[META_COMPONENT] in LINE_COMPONENTS], forks.ROOF)
    shoes = _by_source(dec, fam.get(forks.FAMILY.TOP_SHOE, []))
    apart, deep, worst, hits = [], [], 0.0, 0
    for sid, idx in shoes.items():
        pieces = _solids(dec, idx, forks.STADIUM)
        near = _near(pieces, beam, forks.JOINT_TOL)
        if least_distance(pieces, near, 1.0) > forks.JOINT_TOL:
            apart.append(sid)
        d = max((rc.penetration(p, b) for p in pieces for b in near), default=0.0)
        worst = max(worst, d)
        if d > forks.JOINT_TOL:
            deep.append(sid)
        hits += sum(1 for p in pieces for q in _near([p], line, 0.0) if rc.penetration(p, q) > forks.JOINT_TOL)
    return [(len(apart) == 0, PREFIX + "every shoe touches its mouth's edge beam (%d of %d apart: %s)" % (
                len(apart), len(shoes), sorted(apart)[:MAX_LISTED])),
            (len(deep) == 0, PREFIX + "no shoe reaches into the edge beam past %g (deepest %.4f; %d over: %s)" % (
                forks.JOINT_TOL, worst, len(deep), sorted(deep)[:MAX_LISTED])),
            (True, PREFIX + "%s the shoes meet the edge beam's light line and uplight housings %d times (item 41's "
             "break at each shoe, the roof's edge module)" % (forks.PENDING, hits))]
