#!/usr/bin/env python3
"""Seoul 2100 (brief 42): the technical levels under the stadium, s5's section of SeoulPlan (`Below`). The entry.

s1's seoul_plan.py loads this file with runpy and calls:
    section(ctx) -> dict            the Below table: plan studs (x east, y north), z studs above the street
    checks(ctx, tables) -> list     (passed, message) pairs
    plate_openings(ctx) -> list     the district plate's openings for this section
    raft_slots(ctx) -> list         the towers' raft slots, the Below table's RaftSlots
    stadium_heads(ctx) -> dict      s2's slab cuts over my stairs
    layout(ctx) -> Layout           the layout in the local frame (seoul_below_layout's; the render and the tests)
    luau_types(ctx) -> dict         LiftFields' Luau type (seoul_below_lifts.LIFT_FIELDS_TYPE), which the module exports
plate_openings, raft_slots and stadium_heads come from layout(ctx), which needs no section table and reads those ctx
holds (Sources, below), so what each returns follows the tables present when it's called.

The section is split over siblings, each loaded by import with this folder on sys.path:
    seoul_below_base     house values, choices, constants, geometry, the adapter to the other sections, the Layout
    seoul_below_routes   the circulation steps: the pit and its spiral, galleries, risers, rooms, stairs
    seoul_below_layout   the service steps, layout(ctx), the Exporter and the plan records, spaces(L)
    seoul_below_checks   the layout's checks and the walk check
    seoul_below_export   the written (uniform) shape of the records and its inverse

Frames. The work is done in a local frame of studs on the archive's axes: (u, v) = archive (x, y) / M_PER_STUD, z
studs above the street, angles in archive degrees CCW from +u. Exports go through ctx: ctx.xy(u * M, v * M) for a
plan point, ctx.yaw(angle) for a plan yaw (a pure rotation, so a record's left stays its left). A record's frame:
origin (cx, cy), u along yaw, v 90 degrees to its left, z its finished floor.

Sources. Archive objects come through ctx; every other section's solid or datum (s2's slabs, deck and head limits, s3's
pads, risers, rig footings and megacolumns, s4's towers' footprints (ctx.footprints()) and Korean names (the Towers table), s1's yard) only through
`_others(ctx)`
(seoul_below_base), which reads their tables when present and otherwise derives the same shapes from the archive or
their agreed figures. House values come from Plan.luau's and Kit.luau's text and the district plate from
district_plan.py's DETAIL_GROUND text; none is retyped.

Exports: Levels, StageLevels ({z, ko, en}: the stage spiral's level names), StaffStops ({key, label, en, x, y, z}: staff
teleports that are no lift's, read by studio/lifts/LiftFields.stops), Pit, Hub, Rooms, Corridors, Galleries, Stairs, Lifts, Risers, Dock, Structure, Drainage, Zones, Heads,
RaftSlots, PlateOpenings, StaffSpots, Lowest, PartEstimate, Choices. RaftSlots (answer 100, the towers' owner cuts the
raft from it): raft_slots(ctx), per tower gallery its slot's rects {tower (its English name), poly (a plan rect,
counter-clockwise), z0 (my L1 slab's underside), z1 (the lobby floor's top, the tower interiors' design_plan
floor_top)}; seoul_below_slots places them. Records as the contract's Room, Corridor, Stair, Lift, Pit,
Riser and Dock, written in seoul_below_export's uniform shape (every record of a list with the same keys and types);
Hub is a Pit-shaped record (the round L2 hall under the pit). Room door `s` runs along the wall in the
room's +u (sides v-, v+) or +v (sides u-, u+) direction from the wall's middle. Walls and slabs are built from the
Room and Corridor records (the kit's room_shell and the corridor module); Structure holds what isn't: the perimeter
footing's segments and lintels, hall columns, the ramp's retaining walls and the sumps.
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))   # the sibling seoul_below_* modules
from seoul_below_base import (  # noqa: E402
    CHOICES, DOOR_H, PIT_STOP, PRODUCTION_KEY, S1_PLATE_CUT, STAGE_LEVELS, STOP_NAMES, grow, heading, DOCK_PASSAGE,
    RAMP_HEAD, RAMP_HEAD_KEY,
)
from seoul_below_yard import HEAD_DOOR, HEAD_DOOR_FROM, HEAD_DOOR_LINE, HEAD_DOOR_TO, NO_DOOR  # noqa: E402
from seoul_below_routes import (  # noqa: E402
    straight_head,
)
import seoul_below_export as export  # noqa: E402
import seoul_below_lifts  # noqa: E402 (LIFT_FIELDS_TYPE; its imports load nothing of district_plan.py)
import seoul_rows  # noqa: E402
from seoul_below_clear import gap  # noqa: E402
from seoul_below_checks import layout_checks  # noqa: E402
from seoul_below_layout import (  # noqa: E402
    Exporter, corridor_record, layout, lift_record, lowest, part_estimate, ring_record, room_record, stair_record,
    zones,
)

OWNER_S4 = "s4"    # a head in a tower lobby's floor (over its raft slot): s4's, no plate opening
OWNER_S1 = "s1"    # a head in the district's plate (the plaza): s1's
RECT_KEYS = ("x0", "y0", "x1", "y1")   # a plate opening's rect
DOOR_KEYS = (HEAD_DOOR, HEAD_DOOR_FROM, HEAD_DOOR_TO)   # a head's door: its face and its span along that edge
OPENING_KEYS = RECT_KEYS + ("name",) + DOOR_KEYS   # a plate opening's fields in the Below table (the Luau's rows)
EDGE_KEY = {"W": "x0", "E": "x1", "S": "y0", "N": "y1"}   # the rect key of a door face's edge
DOOR_TOL = 1e-3    # why: a door span's ends lie on their edge to well under a joint (rows round to 3 places)
RAMP_TOL = 1e-6    # why: the same layout gives the same rect; any move at all is a different ramp


def _fitout():
    """The fit-out run, imported when a section is built: its modules read district_plan.py at import, and
    district_plan.py loads this file for plate_openings(ctx), so a top-level import would load it back."""
    import seoul_below_fitout
    return seoul_below_fitout


LIFT_FIELDS = "LiftFields"     # the Below table's key for b3's lift records (seoul_below_lifts.lift_fields)


def luau_types(ctx):
    """{LiftFields: its Luau type}: the lift records' floors are maps keyed by landing name, which luau-lsp can't unify
    across the list's records from the literal alone (seoul_plan's typed tables)."""
    return {LIFT_FIELDS: seoul_below_lifts.LIFT_FIELDS_TYPE}


def rect_union_outline(rects):
    """The outline of a union of axis-aligned rects (x0, y0, x1, y1) as one counter-clockwise vertex loop (the
    union is one simply connected piece), collinear vertices dropped."""
    def coords(vals):
        out = []
        for v in sorted(vals):
            if not out or v - out[-1] > 1e-6:      # the same line met by two rects within rounding
                out.append(v)
        return out

    xs = coords(v for r in rects for v in (r[0], r[2]))
    ys = coords(v for r in rects for v in (r[1], r[3]))

    def filled(i, j):
        if not (0 <= i < len(xs) - 1 and 0 <= j < len(ys) - 1):
            return False
        cx, cy = (xs[i] + xs[i + 1]) / 2, (ys[j] + ys[j + 1]) / 2
        return any(r[0] <= cx <= r[2] and r[1] <= cy <= r[3] for r in rects)

    nxt = {}
    for i in range(len(xs) - 1):
        for j in range(len(ys) - 1):
            if not filled(i, j):
                continue
            # boundary edges with the filled cell on their left (counter-clockwise)
            if not filled(i, j - 1):
                nxt[(i, j)] = (i + 1, j)
            if not filled(i + 1, j):
                nxt[(i + 1, j)] = (i + 1, j + 1)
            if not filled(i, j + 1):
                nxt[(i + 1, j + 1)] = (i, j + 1)
            if not filled(i - 1, j):
                nxt[(i, j + 1)] = (i, j)
    start = min(nxt)
    loop, k = [start], nxt[start]
    while k != start:
        loop.append(k)
        k = nxt[k]
    pts = [(xs[i], ys[j]) for i, j in loop]
    out = []
    for n, q in enumerate(pts):
        a, b = pts[n - 1], pts[(n + 1) % len(pts)]
        if abs((q[0] - a[0]) * (b[1] - q[1]) - (q[1] - a[1]) * (b[0] - q[0])) > 1e-9:
            out.append(q)
    return out


def ccw(points):
    n = len(points)
    area = sum(points[i][0] * points[(i + 1) % n][1] - points[(i + 1) % n][0] * points[i][1] for i in range(n))
    return points if area > 0 else points[::-1]


def step_off(E, f):
    """Where people step onto a flight from the floor above: the middle of its last riser line, facing down it."""
    x, y = E.p(f["b"])
    return dict(x=x, y=y, yaw=E.y(heading(f["b"], f["a"])))


def stadium_heads(ctx):
    """s2's slab cuts, the one source of the Heads s2 owns (needing no section table, since Stadium's section calls it
    before its own table exists, and on the layout of the tables ctx holds): each straight stair's cut
    over its treads lacking DOOR_H under the slab plus the guard line, the spiral's opening over its pieces lacking
    DOOR_H under the deck. Plan studs, counter-clockwise vertices."""
    L = layout(ctx)
    E = Exporter(ctx)
    O = L.O
    out = dict(concourse=[])
    for st in L.stairs:
        if "angle" in st or st["name"].startswith("Arrival"):
            rec = dict(poly=ccw(E.poly(straight_head(L, st, O["slab_under"]))), step_off=step_off(E, st["flights"][-1]))
            if "angle" in st:
                rec["name"] = f"Concourse{round(st['angle']) % 360:03d}"
                out["concourse"].append(rec)
            else:
                rec["name"] = f"Arrival{round(L.gallery['D']['axis']) % 360:03d}"
                out["arrival"] = rec
    out["concourse"].sort(key=lambda r: r["name"])
    rects = []
    for p in L.spiral["pieces"]:
        if O["deck_under"] - p[4] < DOOR_H and p[4] < O["deck_top"] - 1e-6:
            xs, ys = [q[0] for q in p[2]], [q[1] for q in p[2]]
            rects.append((min(xs), min(ys), max(xs), max(ys)))
    last = [p[5] for p in L.spiral["pieces"] if p[0] == "flight"][-1]
    out["deck_spiral"] = dict(name="DeckSpiral", poly=ccw(E.poly(rect_union_outline(rects))), step_off=step_off(E, last),
                              pieces=[ccw(E.poly([(r[0], r[1]), (r[2], r[1]), (r[2], r[3]), (r[0], r[3])]))
                                      for r in rects])
    return out


def plate_openings(ctx):
    """Everything of mine piercing the district plate: each service head in the plate (s1's: the north-east service
    stair, the yard service stair, TruckRamp, GoodsLiftPlaza), even inside S1_PLATE_CUT (the Site's one source of
    plate openings; its district cut skips one already inside the cut), and each other head outside that cut but one
    s4 takes in its tower lobby's floor, with my walls round it, as a plan rect {x0, y0, x1, y1, name}; a head with a
    door (the north-east and yard stairs') gives its face (door: W, S, E or N) and its span along that edge (door_from <
    door_to, plan y on a W or E edge, x on an N or S edge; a head without one door NO_DOOR, 0 to 0), and the truck
    ramp's adds head {x, y}. Needs no section table and never calls ctx.district() or ctx.section(), so district_plan.py
    can call it before the sections run, on the archive's shapes; a later call is on the layout of the tables ctx holds
    (check_ramp_stable compares the two)."""
    L = layout(ctx)
    E = Exporter(ctx)
    x0, y0, x1, y1 = S1_PLATE_CUT
    out = []
    for h in L.heads:
        if h["owner"] == OWNER_S4:
            continue
        r = E.aabb(h["poly"] if h.get("walls_in") else grow(h["poly"], L.RWT), h["name"])
        inside = r["x0"] >= x0 and r["x1"] <= x1 and r["y0"] >= y0 and r["y1"] <= y1
        if h["owner"] == OWNER_S1 or not inside:
            r.update(door_fields(E, h))
            if h["name"] == RAMP_HEAD and L.dock is not None:
                x, y = E.p(L.dock["ramp"]["a"])
                r[RAMP_HEAD_KEY] = dict(x=x, y=y)
                if getattr(ctx, "_below_ramp_first", None) is None:
                    ctx._below_ramp_first = dict(r)    # what the district read first (check_ramp_stable)
            out.append(r)
    return out


def door_fields(E, h):
    """A head's door in plan: {door: its face, door_from, door_to: its span along that edge} from its layout record
    (HEAD_DOOR and HEAD_DOOR_LINE); NO_DOOR and 0 to 0 when it has none."""
    if h.get(HEAD_DOOR) is None:
        return {HEAD_DOOR: NO_DOOR, HEAD_DOOR_FROM: 0.0, HEAD_DOOR_TO: 0.0}
    a, b = (E.p(q) for q in h[HEAD_DOOR_LINE])
    along = 1 if h[HEAD_DOOR] in ("W", "E") else 0       # plan y along a W or E edge, x along an N or S edge
    lo, hi = sorted((a[along], b[along]))
    return {HEAD_DOOR: h[HEAD_DOOR], HEAD_DOOR_FROM: lo, HEAD_DOOR_TO: hi}


def check_head_doors(T):
    """Every head door in PlateOpenings on its face's edge: the span a positive length inside that edge."""
    bad, n = [], 0
    for o in T.get("PlateOpenings", []):
        if o[HEAD_DOOR] == NO_DOOR:
            continue
        n += 1
        lo, hi = (o["y0"], o["y1"]) if o[HEAD_DOOR] in ("W", "E") else (o["x0"], o["x1"])
        if not (lo - DOOR_TOL <= o[HEAD_DOOR_FROM] < o[HEAD_DOOR_TO] <= hi + DOOR_TOL):
            bad.append(f"{o['name']} {o[HEAD_DOOR]} {o[HEAD_DOOR_FROM]:.1f}..{o[HEAD_DOOR_TO]:.1f} outside {lo:.1f}.."
                       f"{hi:.1f}")
    spans = "; ".join(f"{o['name']} {o[HEAD_DOOR]} edge ({EDGE_KEY[o[HEAD_DOOR]]} {o[EDGE_KEY[o[HEAD_DOOR]]]:.1f}) "
                      f"{o[HEAD_DOOR_FROM]:.1f}..{o[HEAD_DOOR_TO]:.1f}"
                      for o in T.get("PlateOpenings", []) if o[HEAD_DOOR] != NO_DOOR)
    return (not bad and n > 0, f"{n} head doors on their faces' edges: {spans}" + (f"; bad {bad}" if bad else ""))


def check_ramp_stable(ctx, T):
    """TruckRamp's plate opening the same in the Below table as when plate_openings(ctx) first ran (district_plan
    reads it before the sections, on the archive's shapes; the table after them, on s3's), so s1's road and the
    ramp meet."""
    now = next((p for p in T.get("PlateOpenings", []) if p["name"] == RAMP_HEAD), None)
    first = getattr(ctx, "_below_ramp_first", None)
    if now is None or first is None:
        return (False, f"no {RAMP_HEAD} plate opening to compare (table {now is not None}, first run "
                f"{first is not None})")
    keys = RECT_KEYS
    moved = {k: (round(first[k], 3), round(now[k], 3)) for k in keys if abs(first[k] - now[k]) > RAMP_TOL}
    return (not moved, f"{RAMP_HEAD}'s plate opening the same before and after the sections: x {now['x0']:.1f}.."
            f"{now['x1']:.1f}, y {now['y0']:.1f}..{now['y1']:.1f}" + (f"; moved {moved}" if moved else ""))


def check_s1_heads_off_towers(ctx, T):
    """Every head in the district's plate (s1's: the north-east service stair, GoodsLiftPlaza, TruckRamp), with my
    walls round it, outside every footprint in ctx.footprints() (towers and their galleries), so the site builds its
    service head."""
    fps = [(f[ctx.FP_NAME], f[ctx.FP_PART], [tuple(q) for q in f[ctx.FP_POINTS]]) for f in ctx.footprints()]
    rwt = layout(ctx).RWT
    bad = []
    for h in T.get("Heads", []):
        if h["owner"] != OWNER_S1:
            continue
        poly = grow(ccw([tuple(q) for q in h["points"]]), rwt)
        bad += [f"{h['name']} / {n} {part}" for n, part, q in fps if gap(poly, ccw(q)) <= 0]
    return (not bad, f"every s1 head outside the {len(fps)} footprints in ctx.footprints()" +
            (f": {bad}" if bad else ""))


def raft_slots(ctx):
    """The towers' raft slots (answer 100; the module docstring's RaftSlots), plan studs: per tower gallery its rects
    {tower, poly (CCW), z0, z1}, in gallery key order (seoul_towers_raft cuts a raft by every rect naming its tower).
    On the layout of the tables ctx holds, needing none: the towers' owner calls it from its own section
    (seoul_towers_raft.load_slots), with Stadium's and Production's tables and without Towers', and the Below table's
    RaftSlots with all three."""
    L = layout(ctx)
    E = Exporter(ctx)
    return [dict(tower=sl["tower"], poly=ccw(E.poly(r)), z0=sl["z0"], z1=sl["z1"])
            for _, sl in sorted(getattr(L, "slots", {}).items()) for r in sl["polys"]]


def section(ctx):
    """The Below table (module docstring): the layout's records, then every fit-out module's rows on them (the row keys
    of docs/detail-notes/seoul/rows.md beside the records), LiftFields and StaffSpots, written in seoul_below_export's
    uniform shape (checks() reads it back with export.records). The fit-out's Parts spans are cached on ctx for
    checks()."""
    table = layout_table(ctx)
    fitout = _fitout()
    fit = fitout.build(ctx, table)
    rows = fit.w.tables()
    clash = sorted(set(rows) & set(table))
    if clash:
        raise ValueError(f"seoul_below: the row keys {clash} collide with the layout's records")
    table[LIFT_FIELDS] = fitout.lift_fields(table)
    table.update(rows)
    ctx._below_fit = (id(ctx.tables.get(PRODUCTION_KEY)), fit.spans)
    out = export.uniform(table)
    if export.records(out) != table:
        raise ValueError("seoul_below: the written table does not read back to the layout's records")
    return out


def fit_spans(ctx, table):
    """The fit-out modules' Parts spans for this table: section()'s, cached on ctx, else a fresh run on its records.
    The cache can't go stale when a later section adds its table: fitout.build reads no section table, only the records
    it's given, so the spans follow from section()'s table alone, and that is the table checks() reads back."""
    cache = getattr(ctx, "_below_fit", None)
    if cache is not None and cache[0] == id(ctx.tables.get(PRODUCTION_KEY)):
        return cache[1]
    fitout = _fitout()
    return fitout.build(ctx, {k: v for k, v in table.items() if k not in fitout.ROW_KEYS}).spans


def layout_table(ctx):
    """The layout's records as the Below table's (module docstring), plan studs, z above the street."""
    L = layout(ctx)
    E = Exporter(ctx)
    rooms = {r["name"]: room_record(E, L, r) for r in L.rooms}
    vest = {rz["vestibule"]["name"] for rz in L.risers}
    hall = L.dock["hall"]["name"] if L.dock is not None else None
    passage = L.dock[DOCK_PASSAGE]["name"] if L.dock is not None and DOCK_PASSAGE in L.dock else None
    sh = stadium_heads(ctx)
    none = door_fields(E, {})      # s2's heads have no door: one record shape
    heads = [dict(name=h["name"], owner="s2", points=h["poly"], z=L.O["concourse_top"], **none)
             for h in sh["concourse"] + [sh["arrival"]]]
    heads.append(dict(name=sh["deck_spiral"]["name"], owner="s2", points=sh["deck_spiral"]["poly"], z=L.O["deck_top"],
                      **none))
    for h in L.heads:
        if h["owner"] != "s2":
            heads.append(dict(name=h["name"], owner=h["owner"], points=E.poly(h["poly"]), z=h["z"],
                              **door_fields(E, h)))
    plate = [{k: o[k] for k in OPENING_KEYS} for o in plate_openings(ctx)]   # one record shape in the Luau
    f = L.O["perim"]
    table = dict(
        Choices=dict(CHOICES),
        Levels={k: v for k, v in L.H.items()},
        StaffStops=[dict(key=PIT_STOP, label=STOP_NAMES["PIT"][2], en=STOP_NAMES["PIT"][1], x=E.p(L.pit_stop)[0],
                         y=E.p(L.pit_stop)[1], z=L.pit["z0"])],
        StageLevels=[dict(z=z, ko=STOP_NAMES[k][0], en=STOP_NAMES[k][1])
                     for k, z in zip(STAGE_LEVELS, (L.pit["z0"], L.O["deck_top"]))],
        Pit=ring_record(E, L.pit), Hub=ring_record(E, L.hub),
        Rooms=[rooms[r["name"]] for r in L.rooms if r["name"] not in vest and r["name"] not in (hall, passage)],
        Corridors=[corridor_record(E, L, c) for c in L.corridors],
        Galleries=[dict(key=k, name=g["name"], axis=E.y(g["axis"]), level2=L.l2[k]["name"] if k in L.l2 else "",
                        tower=g.get("tower", "")) for k, g in L.gallery.items()],
        Stairs=[stair_record(E, st) for st in L.stairs],
        Lifts=[lift_record(E, L, lf, rooms) for lf in L.lifts],
        Risers=[dict(compound=rz["compound"], riser=rz["riser"]["id"],
                     well=E.box(rz["well"]["c"], rz["well"]["yaw"], rz["well"]["w"], rz["well"]["d"],
                                z0=rz["well"]["z0"], z1=rz["well"]["z1"]),
                     vestibule=rooms[rz["vestibule"]["name"]], branch=list(rz["vestibule"]["branch"]))
                for rz in L.risers],
        Structure=dict(
            Footing=[dict(E.box(((sg["poly"][0][0] + sg["poly"][1][0] + sg["poly"][2][0] + sg["poly"][3][0]) / 4,
                                 (sg["poly"][0][1] + sg["poly"][1][1] + sg["poly"][2][1] + sg["poly"][3][1]) / 4),
                                (sg["a0"] + sg["a1"]) / 2 + 90, math.dist(sg["poly"][2], sg["poly"][3]),
                                f["r1"] - f["r0"]), z0=sg["z0"], z1=sg["z1"]) for sg in L.footing],
            Lintels=[dict(E.box(li["c"], li["yaw"], li["w"], li["d"]), name=li["name"], z0=li["z0"], z1=li["z1"])
                     for li in L.lintels],
            Columns=[dict(E.box(c["c"], 0.0, c["w"], c["w"]), name=c["name"], z0=c["z0"], z1=c["z1"])
                     for c in L.columns],
            Retaining=[dict(name=w["name"], a=E.p(w["a"]), b=E.p(w["b"]), t=w["t"], z0=w["z0"], z1=w["z1"])
                       for w in L.retaining]),
        Drainage=dict(Channels=[dict(name=d["name"], a=E.p(d["a"]), b=E.p(d["b"]), width=d["width"],
                                     z_high=d["z_high"], z_low=d["z_low"], to=d["to"]) for d in L.drains],
                      Sumps=[dict(E.box(sm["c"], 0.0, sm["w"], sm["w"]), name=sm["name"], level=sm["level"],
                                  z0=sm["z0"], z1=sm["z1"]) for sm in L.sumps]),
        Zones=zones(E, L),
        Heads=heads, PlateOpenings=plate,
        RaftSlots=raft_slots(ctx),
        StaffSpots=[dict(name=n, x=E.p(p)[0], y=E.p(p)[1], z=z, yaw=E.y(a)) for n, p, z, a in L.spots],
        Lowest=lowest(L), PartEstimate=part_estimate(L),
    )
    if L.dock is not None:
        d = L.dock
        table["Dock"] = dict(hall=rooms[hall], platform=E.box(d["platform"]["c"], d["platform"]["yaw"],
                                                              d["platform"]["w"], d["platform"]["d"],
                                                              z0=d["platform"]["z0"], z1=d["platform"]["z1"]),
                             bays=[dict(E.box(b["c"], b["yaw"], b["width"], 0), width=b["width"]) for b in d["bays"]],
                             ramp=dict(a=E.p(d["ramp"]["a"]), b=E.p(d["ramp"]["b"]), width=d["ramp"]["width"],
                                       z_top=d["ramp"]["z_top"], z_bottom=d["ramp"]["z_bottom"],
                                       drain_w=d["ramp"]["drain_w"]))
        if passage is not None:
            table["Dock"][DOCK_PASSAGE] = rooms[passage]
    for b in table.get("Dock", {}).get("bays", []):
        b.pop("w", None)
        b.pop("d", None)
    return table


def checks(ctx, tables):
    """Every check as (passed, message): the layout's, then the whole section's on the fit-out's rows, on the records
    read back from the written table (seoul_below_export.records)."""
    T = export.records(tables if "Rooms" in tables else tables.get("Below", tables))
    out = layout_checks(ctx, T)
    out.append(check_ramp_stable(ctx, T))
    out.append(check_s1_heads_off_towers(ctx, T))
    out.append(check_head_doors(T))
    if seoul_rows.KEY_PARTS in T:
        fitout = _fitout()
        import seoul_below_fitchecks   # with the fit-out, for the same reason
        out += seoul_below_fitchecks.fit_checks(ctx, T, fit_spans(ctx, T), fitout.kit,
                                                fitout.dock.head_top(fitout.kit.house()))
    return out
