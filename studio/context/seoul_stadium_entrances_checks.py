"""The checks of the Seoul 2100 stadium's entrances (seoul_stadium_entrances, brief 42, s2): they rebuild the
entrances on a fresh writer (ctx.rows(); the build is pure) and read the parts through the module's Out notes, so they
do not depend on the section tables' row format. seoul_stadium_entrances.checks is the entry the facade calls; it
delegates here.

API
- checks(ctx, tables, openings=None) -> list[(bool, str)]: each portal_jamb and exit_threshold id once, the 16 records
  and that `tables` carries them, each door's clear width (a joint's and its exits' in the glazing line), each path
  walkable from the glazing line through the inner wall below the door head (only thresholds there; a joint's head is
  under its exits' signs), the inner wall cut on all 16 paths and clear of every well, the arrival stair's lanes, the
  inner wall opened round each concourse well (no part of it nearer the head than ROUTE_MIN_STUDS), parts per model
  (under MAX_PARTS), no coplanar overlap or interpenetration, no middle dot, and the inner wall's own
  (seoul_stadium_innerwall.checks: its piers and models). Without `openings` it reads the facade's peer_openings (the
  same the facade builds with).

Units: archive metres and degrees, as seoul_stadium_entrances'; plan studs through ctx.xy, ctx.z and ctx.studs.
"""
from __future__ import annotations

import math
from typing import Any, Optional

import seoul_rows as rows
import seoul_stadium_checks as sc
import seoul_stadium_dims as dims
import seoul_stadium_entrances as ent
import seoul_stadium_geom as geom
import seoul_stadium_innerwall as iw

Polygon = ent.Polygon
Check = ent.Check

CHECK_EPS = 1e-6          # studs: a walk or lane check's tolerance
MAX_PARTS = 1000          # the brief's cap per model
MAX_LISTED = 5


def _aabb(ctx: Any, theta: float, n: ent.Note) -> tuple[float, float, float, float, float, float]:
    t0, t1, r0, r1 = ent._extent(ctx, theta, n.foot)
    return t0, t1, r0, r1, n.z0, n.z1


def _overlaps(a0: float, a1: float, b0: float, b1: float) -> bool:
    return a0 < b1 - CHECK_EPS and b0 < a1 - CHECK_EPS


def _in_band(ctx: Any, theta: float, notes: list[ent.Note], r0: float, r1: float, z0: float, z1: float,
             near: float) -> list[tuple[float, float]]:
    """The (t0, t1) of the parts within `near` studs of the axis that cross the band r0..r1, z0..z1 (studs)."""
    out = []
    for n in notes:
        t0, t1, a0, a1, b0, b1 = _aabb(ctx, theta, n)
        if t1 > -near and t0 < near and _overlaps(a0, a1, r0, r1) and _overlaps(b0, b1, z0, z1):
            out.append((t0, t1))
    return out


def _gap(spans: list[tuple[float, float]], lo: float, hi: float) -> float:
    """The clear width round t 0 between the spans (0 when one crosses it), within lo..hi."""
    left = max([b for a, b in spans if b <= CHECK_EPS] + [lo])
    right = min([a for a, b in spans if a >= -CHECK_EPS] + [hi])
    crossing = any(a < -CHECK_EPS and b > CHECK_EPS for a, b in spans)
    return 0.0 if crossing else right - left


def _check_ids(ctx: Any, o: ent.Out) -> list[Check]:
    out = []
    for role in (ent.JAMB_ROLE, ent.EXIT_ROLE):
        ids = [obj[ent.A_ID] for obj in ctx.role(role)]
        models = {i: {n.model for n in o.notes if n.source == i} for i in ids}
        bad = [i for i in ids if len(models[i]) != 1]
        out.append((len(bad) == 0, "every archive %s (%d) built in one model (%d not: %s)" % (
            role, len(ids), len(bad), bad[:MAX_LISTED])))
    off = [s for s in dims.EXITS if abs(_archive_angle(ctx, s[2]) - s[1]) > ent.ANGLE_TOL]
    out.append((len(off) == 0, "the exits on their archive thresholds' angles (%d off)" % len(off)))
    return out


def _archive_angle(ctx: Any, obj_id: str) -> float:
    x, y = ctx.objects[obj_id][ent.A_GEOMETRY][ent.A_POSITION][:2]
    return math.degrees(math.atan2(y, x)) % ent.FULL_TURN


def _check_records(records: list[dict[str, Any]], tables: dict[str, Any]) -> list[Check]:
    keys = [r[ent.R_KEY] for r in records]
    want = [g[0] for g in dims.GALLERIES] + [dims.ARRIVAL[0]] + [e[0] for e in dims.EXITS]
    kinds = [r[ent.R_KIND] for r in records]
    want_kinds = [ent.KIND_JOINT] * len(dims.GALLERIES) + [ent.KIND_GRAND] + [ent.KIND_EXIT] * len(dims.EXITS)
    return [(keys == want, "16 entrance records, keys %s" % ", ".join(keys)),
            (kinds == want_kinds, "their kinds: %d joints, %d grand, %d exits" % (
                kinds.count(ent.KIND_JOINT), kinds.count(ent.KIND_GRAND), kinds.count(ent.KIND_EXIT))),
            (tables.get(ent.ENTRANCES_KEY) == records, "the section's entrances table is this module's records")]


def _check_paths(ctx: Any, o: ent.Out, spec_list: list[ent.Spec]) -> list[Check]:
    out = []
    top = ctx.z(dims.SLAB_TOP + ent.THRESHOLD_PROUD)
    wall = [n for n in o.notes if n.model.startswith(iw.MODEL_INNER_WALL[:-4])]
    for s in spec_list:
        head, wide = ctx.z(s.door_head), ctx.studs(s.clear) * 2
        band0, band1 = (ctx.studs(r) for r in _path_band(s))
        clear = _gap(_in_band(ctx, s.theta, o.notes, band0, band1, top, head, wide), -wide, wide)
        lo, hi = ctx.studs(s.t_lo), ctx.studs(s.t_hi)
        inside = [n.index for n in o.notes if _blocks(ctx, s, n, lo, hi, top, head)]
        reach = ctx.studs(iw.CUT_REACH)
        rw = ctx.studs(iw.wall_radius())
        cut = _gap(_in_band(ctx, s.theta, wall, rw - reach, rw + reach, top, head, wide), -wide, wide)
        out.append((clear >= ctx.studs(s.clear) - CHECK_EPS and len(inside) == 0 and cut >= hi - lo - CHECK_EPS,
                    "%s: door clear %.2f studs (at least %.2f), path walkable (%d parts in it: %s), inner wall cut "
                    "%.2f (at least %.2f)" % (s.key, clear, ctx.studs(s.clear), len(inside), inside[:MAX_LISTED],
                                               cut, hi - lo)))
    return out


def _path_band(s: ent.Spec) -> tuple[float, float]:
    """Where a door's clear width is measured along its axis (metres): its door assembly; for an exit inside a joint
    (no doors) the glazing line; for a joint the glazing line out to its ends, a bay past them."""
    if s.kind == ent.KIND_JOINT:
        return ent.INNER_APOTHEM * math.cos(math.radians(dims.JOINT_HALF_DEG + dims.BAY_DEG)), ent.R_OUT
    if s.host != "":
        return ent.R_IN, ent.R_OUT
    return ent.door_band(s)


def _blocks(ctx: Any, s: ent.Spec, n: ent.Note, lo: float, hi: float, z0: float, z1: float) -> bool:
    """The part stands in the opening's path (lo..hi across, glazing line in through the inner wall) below the head."""
    t0, t1, r0, r1, b0, b1 = _aabb(ctx, s.theta, n)
    r_in = ctx.studs(iw.wall_radius() - iw.CUT_REACH)
    r_out = ctx.studs(dims.GLAZING_R + dims.GLAZING_T / 2)
    return _overlaps(t0, t1, lo, hi) and _overlaps(r0, r1, r_in, r_out) and _overlaps(b0, b1, z0, z1)


def _check_wells(ctx: Any, o: ent.Out, openings: dict[str, list[Polygon]]) -> list[Check]:
    """The inner wall clear of every well's head (the well grown by the floor's head reach and WELL_HEAD_GAP), and no
    other part below the house door head over a well (the lobby's ceiling panel hangs above the arrival's)."""
    heads = ent.well_heads(ctx, openings)
    wells = [p for key in (ent.OPEN_WELLS, ent.OPEN_ARRIVAL) for p in openings[key]]
    low = [n for n in o.notes if n.z0 < ctx.z(ent.DOOR_HEAD_HOUSE)]
    hits = [n.index for n in low
            for p in (heads if n.model.startswith(iw.MODEL_INNER_WALL[:-4]) else wells)
            if len(c := geom.clip_convex(n.foot, p)) >= geom.MIN_POLYGON_SIDES and geom.polygon_area(c) > CHECK_EPS]
    return [(len(hits) == 0, "the inner wall clear of the %d well heads, nothing else below the door head over a well "
             "(%d parts in one: %s)" % (len(heads), len(hits), hits[:MAX_LISTED]))]


def _check_lanes(ctx: Any, o: ent.Out, s: ent.Spec, openings: dict[str, list[Polygon]]) -> list[Check]:
    out = []
    top, head = ctx.z(dims.SLAB_TOP + ent.THRESHOLD_PROUD), ctx.z(s.door_head)
    lobby0, lobby1 = ctx.studs(iw.wall_radius() - iw.CUT_REACH), ctx.studs(ent.R_OUT)
    for poly in ent._grown(ctx, openings[ent.OPEN_ARRIVAL]):
        w0, w1, r0, r1 = ent._extent(ctx, s.theta, poly)
        spans = [(t0, t1) for t0, t1, a0, a1, b0, b1 in (_aabb(ctx, s.theta, n) for n in o.notes)
                 if _overlaps(a0, a1, max(r0, lobby0), min(r1, lobby1)) and _overlaps(b0, b1, top, head)]
        left = w0 - max([t1 for t0, t1 in spans if t1 <= w0 + CHECK_EPS] + [-math.inf])
        right = min([t0 for t0, t1 in spans if t0 >= w1 - CHECK_EPS] + [math.inf]) - w1
        inside = [sp for sp in spans if _overlaps(sp[0], sp[1], w0, w1)]
        out.append((min(left, right) >= ent.ROUTE_MIN_STUDS - CHECK_EPS and len(inside) == 0,
                    "the arrival stair's lanes from its head %.2f and %.2f studs (at least %g), nothing over it "
                    "(%d)" % (right, left, ent.ROUTE_MIN_STUDS, len(inside))))
    return out


def _check_well_lanes(ctx: Any, o: ent.Out, openings: dict[str, list[Polygon]]) -> list[Check]:
    """The inner wall opened round each concourse well: none of its parts below the house door head nearer the well's
    head (the well grown by the floor's head reach) than ROUTE_MIN_STUDS."""
    import seoul_stadium_floor as floor  # its head reach; loaded where it runs, as the entrances' checks are

    wall = [n for n in o.notes if n.model.startswith(iw.MODEL_INNER_WALL[:-4]) and n.z0 < ctx.z(ent.DOOR_HEAD_HOUSE)]
    out = []
    for poly in openings[ent.OPEN_WELLS]:
        head = ent.grow(poly, floor.head_reach(ctx))
        near = min(sc.polygon_distance(n.foot, head) for n in wall)
        out.append((near >= ent.ROUTE_MIN_STUDS - CHECK_EPS, "the inner wall opened round the concourse well's head: "
                    "its nearest part %.2f studs off (at least %g)" % (near, ent.ROUTE_MIN_STUDS)))
    return out


def _check_counts(ctx: Any, o: ent.Out) -> list[Check]:
    counts: dict[str, int] = {}
    for n in o.notes:
        counts[n.model] = counts.get(n.model, 0) + 1
    big = [(k, c) for k, c in counts.items() if c >= MAX_PARTS]
    out: list[Check] = [(len(big) == 0, "every entrances model under %d parts (%d models, %d parts; over: %s)" % (
        MAX_PARTS, len(counts), len(o.notes), big))]
    mine = [o.w.part(n.index) for n in o.notes]
    corners = getattr(ctx, "corners", rows.corners)
    for label, fn in (("coplanar overlap", sc.coplanar), ("interpenetration", sc.solids)):
        found = fn(mine, corners)
        out.append((len(found["offenders"]) == 0, "no %s among the entrances' %d parts (%d pairs: %s)" % (
            label, found["checked"], len(found["offenders"]), found["offenders"][:MAX_LISTED])))
    dotted = [t for _, _, t in o.signs if rows.MIDDLE_DOT in t]
    out.append((len(dotted) == 0, "%d signs, no middle dot (%d with one)" % (len(o.signs), len(dotted))))
    return out


def checks(ctx: Any, tables: dict[str, Any], openings: Optional[dict[str, list[Polygon]]] = None) -> list[Check]:
    if openings is None:
        import seoul_stadium  # the facade's openings, the ones it built with; loaded here to keep imports one-way

        openings = seoul_stadium.peer_openings(ctx, log=lambda _line: None)
    o, records, spec_list = ent._build(ctx, ctx.rows(), openings)
    arrival = [s for s in spec_list if s.key == dims.ARRIVAL[0]][0]
    return (_check_ids(ctx, o) + _check_records(records, tables) + _check_paths(ctx, o, spec_list)
            + _check_wells(ctx, o, openings) + _check_lanes(ctx, o, arrival, openings)
            + _check_well_lanes(ctx, o, openings) + _check_counts(ctx, o) + iw.checks(ctx, o, spec_list, openings))
