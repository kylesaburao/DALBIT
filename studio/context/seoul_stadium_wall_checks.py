"""The outer wall's checks (brief 56 items 18, 26, 30 and 49 to 56): they rebuild the drum and then the wall on one
fresh writer (ctx.rows()) and read it through the writer, so they do not depend on the section tables' row format.
seoul_stadium_wall.checks is the entry the facade calls; it delegates here. The section's own checks
(seoul_stadium._section_checks) hold the wall against every other stadium part: no coplanar overlap, no two parts
interpenetrating, the joints' lanes and towers.

API
- checks(ctx, tables) -> list[(bool, str)]: `tables` is not read.
  - piers: every built bearing of seoul_stadium_wall_grid's table built, the counts by kind, the bearings not built;
  - fork support (item 67): every fork bearing (seoul_stadium_wall_forks') has a pier head, the arrival pier's tie, a
    fork saddle or the arch beam merged into the ring beam under its plate, as built;
  - openings (item 26): no wall part inside an exit's, the arrival's or a joint's clear width (dims.EXIT_CLEAR,
    dims.GRAND_CLEAR, seoul_stadium_joints.clear_region) below the opening's head;
  - lanes (item 26): a seoul_stadium_floor.LANE_W lane (the house's 12-stud primary route) on each exit's and the
    arrival's axis, from the concourse's inner edge out past the wall, clear of every wall part below the head;
  - louvres (items 15 and 35): every louvre's corners inside seoul_stadium_wall_dims.louvre_r's band, along its ray;
  - parts (items 18 and 30): every model at most seoul_plan.CHUNK parts, the total against seoul_stadium.WALL_BUDGET,
    reported against item 18's 10,000 to 14,000 with each component's count;
  - show lines (items 50 to 56 and 63): every run of seoul_stadium_wall_strips.ROLES has a strip, each run's count;
  - no coplanar overlap and no two parts interpenetrating among the wall's parts and the drum's (the base and its lit
    grooves' and band's strips, the end screens, the concourse roof).

Units: archive metres and degrees; plan studs back to metres through ctx.
"""
from __future__ import annotations

import math
from typing import Any, Sequence

import seoul_rows as rows
import seoul_stadium as stadium
import seoul_stadium_checks as sc
import seoul_stadium_dims as dims
import seoul_stadium_drum as drum
import seoul_stadium_drum_checks as dc
import seoul_stadium_floor as floor
import seoul_stadium_geom as geom
import seoul_stadium_joints as joints
import seoul_stadium_wall as wall
import seoul_stadium_wall_beams as beams
import seoul_stadium_wall_dims as wdims
import seoul_stadium_wall_grid as grid
import seoul_stadium_wall_lines as lines
import seoul_stadium_wall_strips as strips

Check = tuple[bool, str]
ITEM_18 = (10000, 14000)   # brief 56 item 18: the parts the director's estimate added (reported, not a limit)
BAND_TOL = 1e-3           # metres: a louvre's corner this close outside its band (its half-thickness off the ray)
MAX_LISTED = 5


def _listed(bad: Sequence[Any]) -> str:
    return "%d%s" % (len(bad), (": " + ", ".join(str(b) for b in bad[:MAX_LISTED])) if len(bad) > 0 else "")


def _check_piers(rec: wall.Record, plan: wall.Plan) -> list[Check]:
    want = {p.bearing: p.kind for p in plan.table if p.kind in grid.BUILT_KINDS}
    missing = sorted(b for b in want if rec.piers.get(b) != want[b])
    counts = {k: len([p for p in plan.table if p.kind == k]) for k in grid.KINDS}
    none = ", ".join("%.0f" % p.bearing for p in plan.table if p.kind == grid.KIND_NONE) or "none"
    return [(len(missing) == 0, "every pier the grid builds is built: %d (%s; not built, the arch merged into the "
             "ring beam: %s; missing %s)" % (len(want), ", ".join("%s %d" % kv for kv in counts.items()), none,
                                             _listed(missing)))]


def _check_fork_support(ctx: Any, rec: wall.Record, plan: wall.Plan) -> list[Check]:
    """Every fork bearing's plate on the ring beam has something under it, as built: a pier head, the arrival pier's
    tie, a fork saddle, or the arch beam merged into the ring beam (the pier row's foot at its underside or above)."""
    found: dict[str, list[str]] = {}
    for f in beams.fork_bearings(ctx):
        row = next(p for p in plan.table if abs(wall.stadium.wrap(p.bearing - f)) < grid.ANGLE_EPS)
        kind = rec.piers.get(row.bearing)
        if kind == grid.KIND_ARRIVAL:
            how = "tied"
        elif kind is not None:
            how = "pier head"
        elif len(rec.saddles.get(row.bearing, [])) > 0:
            how = "saddle"
        elif plan.m(row.foot) >= plan.ring_z[0]:
            how = "arch contact"
        else:
            how = "nothing"
        found.setdefault(how, []).append("%.0f" % f)
    bare = found.get("nothing", [])
    listing = "; ".join("%s %d%s" % (how, len(degs), "" if how == "pier head" else " (" + ", ".join(degs) + ")")
                        for how, degs in sorted(found.items()))
    return [(len(bare) == 0, "every fork's plate on the ring beam bears on a pier head, a tie, a fork saddle or the "
             "merged arch beam (%s)" % listing)]


def _clear_region(span: drum.Span) -> drum.Region:
    if span[drum.SPAN_KIND] == drum.KIND_JOINT:
        return joints.clear_region(span[drum.SPAN_DEG])
    clear = dims.EXIT_CLEAR if span[drum.SPAN_KIND] == drum.KIND_EXIT else dims.GRAND_CLEAR
    return drum.strip(span[drum.SPAN_DEG], clear / 2)


def _solids(ctx: Any, rec: wall.Record) -> list[dc.Solid]:
    """Each part's plan hull (archive metres, ctx.xy inverted) and z range."""
    per_m = ctx.studs(1.0)
    ox, oy = ctx.xy(0.0, 0.0)
    out = []
    for i in rec.parts:
        pts = rec.w.corners(i)
        xy = [((oy - p[1]) / per_m, (p[0] - ox) / per_m) for p in pts]
        out.append(dc.Solid(i, dc.hull(xy), min(p[2] for p in pts) / per_m, max(p[2] for p in pts) / per_m))
    return out


def _hits(solids: Sequence[dc.Solid], region: Sequence[drum.Point], head: float) -> list[int]:
    out = []
    for s in solids:
        if s.z0 >= head - drum.LENGTH_EPS:
            continue
        clipped = geom.clip_convex(s.hull, region)
        if len(clipped) >= geom.MIN_POLYGON_SIDES and geom.polygon_area(clipped) > drum.AREA_EPS:
            out.append(s.index)
    return out


def _check_openings(solids: Sequence[dc.Solid], plan: wall.Plan) -> list[Check]:
    bad = []
    for span in plan.spans:
        region = _clear_region(span)
        for s in solids:
            if s.z0 >= span[drum.SPAN_HEAD] - drum.LENGTH_EPS:
                continue
            clipped = drum.clip(s.hull, region)
            if len(clipped) >= geom.MIN_POLYGON_SIDES and geom.polygon_area(clipped) > drum.AREA_EPS:
                bad.append((span[drum.SPAN_KEY], s.index))
    return [(len(bad) == 0, "no pier, louvre or beam inside an exit's, the arrival's or a joint's clear width below "
             "its head (%s)" % _listed(bad))]


def _check_lanes(solids: Sequence[dc.Solid], plan: wall.Plan) -> list[Check]:
    out: list[Check] = []
    reach = max(plan.arrival_r[1], plan.pier_r[1]) + plan.margin
    for span in plan.spans:
        if span[drum.SPAN_KIND] == drum.KIND_JOINT:
            continue   # the joints' lanes are seoul_stadium_joints' checks, on every section part
        deg = span[drum.SPAN_DEG]
        mid = (dims.INNER_FASCIA_R + reach) / 2
        lane = geom.rect(*drum.polar(mid, deg), reach - dims.INNER_FASCIA_R, floor.LANE_W, deg)
        found = _hits(solids, lane, span[drum.SPAN_HEAD])
        out.append((len(found) == 0, "%s: a %.1f m lane on its axis from r %.1f to %.1f m clear of the wall below its "
                    "head (%s)" % (span[drum.SPAN_KEY], floor.LANE_W, dims.INNER_FASCIA_R, reach, _listed(found))))
    return out


def _check_louvres(ctx: Any, rec: wall.Record, plan: wall.Plan) -> list[Check]:
    per_m = ctx.studs(1.0)
    ox, oy = ctx.xy(0.0, 0.0)
    lo, hi = plan.louvre_r
    bad = []
    for i in rec.louvres:
        for p in rec.w.corners(i):
            r = math.hypot((oy - p[1]) / per_m, (p[0] - ox) / per_m)
            if r < lo - BAND_TOL or r > math.hypot(hi, plan.m(wdims.LOUVRE_T) / 2) + BAND_TOL:
                bad.append(i)
                break
    return [(len(bad) == 0 and len(rec.louvres) > 0, "%d louvres, every corner inside the set-back band r %.3f to "
             "%.3f m (%s)" % (len(rec.louvres), lo, hi, _listed(bad)))]


def _check_parts(rec: wall.Record) -> list[Check]:
    import seoul_plan  # the core's chunk cap, read where it is checked (the facade does the same)

    big = [(n, c) for n, c in sorted(rec.counts.items()) if c > seoul_plan.CHUNK]
    total = sum(rec.counts.values())
    per: dict[str, int] = {}
    for i in rec.parts:
        per[rec.kinds.get(i, "?")] = per.get(rec.kinds.get(i, "?"), 0) + 1
    listing = ", ".join("%s %d" % (n, c) for n, c in sorted(rec.counts.items()))
    parts = ", ".join("%s %d" % kv for kv in sorted(per.items()))
    return [(len(big) == 0, "every wall model at most %d parts (%s)" % (seoul_plan.CHUNK, listing)),
            (total <= stadium.WALL_BUDGET, "the wall's %d parts against its budget %d (item 30; item 18 estimated "
             "%d to %d added); %d lights; by component: %s; %d slivers left out" % (
                 total, stadium.WALL_BUDGET, ITEM_18[0], ITEM_18[1], rec.lights, parts, rec.dropped))]


def _check_lines(rec: wall.Record) -> list[Check]:
    empty = [lines.line_model(role, n) for role in strips.ROLES for n in range(1, lines.count(role) + 1)
             if rec.counts.get(lines.line_model(role, n), 0) == 0]
    listing = ", ".join("%s %d" % kv for kv in rec.written.items())
    return [(len(empty) == 0, "every white show line run has its strips, one a sample (%s; empty %s)" % (
        listing, _listed(empty)))]


def _check_overlaps(rec: wall.Record, others: Sequence[int]) -> list[Check]:
    every = list(rec.parts) + list(others)
    rows_ = [rec.w.part(i) for i in every]
    flat = sc.coplanar(rows_, rows.corners)
    deep = sc.solids(rows_, rows.corners)
    pairs = [(every[i - 1], every[j - 1]) for i, j, _ in flat["offenders"]]
    into = [(every[i - 1], every[j - 1], round(d, 4)) for i, j, d in deep["offenders"]]
    return [(len(pairs) == 0, "no coplanar overlap among the wall's and the drum's %d parts (%s)" % (
        flat["checked"], _listed(pairs))),
            (len(into) == 0, "no two of the wall's and the drum's parts interpenetrate (%s)" % _listed(into))]


def checks(ctx: Any, tables: dict[str, Any]) -> list[Check]:
    """The wall's checks (module docstring)."""
    w = ctx.rows()
    drum_rec, _ = drum.emit(ctx, w)
    rec, plan = wall.emit(ctx, w)
    solids = _solids(ctx, rec)
    return (_check_piers(rec, plan) + _check_fork_support(ctx, rec, plan) + _check_openings(solids, plan)
            + _check_lanes(solids, plan) + _check_louvres(ctx, rec, plan) + _check_parts(rec) + _check_lines(rec)
            + _check_overlaps(rec, drum_rec.parts))
