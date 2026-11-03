#!/usr/bin/env python3
"""The towers' crowns (brief 42, s4; answers 51, 63, 71, 76, 81 to 84, 93 to 95, 102, 103): a module of
seoul_towers.py's section, which loads it with runpy and calls `add(ctx, rows, towers)` then `checks(ctx, tables)`.
Crowns build only for towers whose loft is the design source (seoul_towers_loft DESIGN); an archive tower (today's
committed plan, SOURCE archive) gets nothing here, and add() then returns {} so SeoulPlan doesn't change.

Every crown stands on its loft's crown foot (crown_foot: the spec's level, not the record's top, so the crown is right
before and after the loft is trimmed there) and takes its plan from the loft's polygon at that height (seoul_towers
envelope), its centre the polygon's vertex mean; nothing assumes a tower's spot. The crown's parts go in the tower's
Persistent chunk models <Key>_Crown_<n> (at most CHUNK_CAP parts each); its lit show lines in one run model each.
- NEEDLE (answers 51, 82, 95, 102): the glass point from the foot (the 800 m level). Its first tier is the sky floor's
  room: clear P:Glass STOREYS floors tall (seoul_towers_sky BAND_H; no slab edges, the facade's clear-band rule), "the
  lit ring" of answer 102, roofed by a ledge. Then TIERS stepped tiers, each a setback ledge (a roof slab SLAB_OUT past
  the tier below) and a shorter, narrower F:TowerGlass band in the facade's look, then the faceted glass point to its
  apex at the archive's top (1,000 m), then the mast in diminishing sections to NEEDLE_TOP (seoul_towers_frame's, answer
  51) with the house mast lamp at its tip: a P:Glow cube named MastGlow, DETAIL mast glow on a side, steady (CityLights
  never switches the name). No show lines here (the bands and node plates are seoul_towers_lines').
- GUST (answers 81, 93): the stepped top. A flat roof over the whole loft top at the foot (97% of the archive's top),
  and on the outer half (away from the arrival axis: the plan -y side of the line through the top's centre along the
  axis) a glazed band in the facade's look up to the archive's top, roofed. The roof outline is the show run
  house.Gust.outline.001 (ring): both roofs' outer edges and the riser's two ends.
- SKY GATE (answers 71, 76, 83, 84, 94, 103): seoul_towers_crown_gate.py's (its docstring).
The facade (seoul_towers_facade) builds nothing above a loft's top, so nothing here meets it except at the foot, where a
slab-edge ring or a roof covers the joint.

THE RUNS ADAPTER (LocalRuns, below): the crowns' lit lines go through it, with the contract of s4-lines' Runs API
(seoul_towers_lines): one run model per run under the tower's model; an ArchDomains row {id, group (the tower key),
topology "ring" | "path", sampleCount, origin 0, direction 1, radius 1}; a Show.Runs row {Model, Run}; and each strip
part with PartAttrs ShowDomain (the run id) and ShowSample (its 1-based sample). Run ids are house.<Key>.<kind>.<nnn>.
Its tables go out under this module's own keys (CROWN_DOMAINS, CROWN_SHOW), since seoul_towers_frame already returns
ArchDomains: switching to the Runs API is the one line marked RUNS ADAPTER in add().

API
    add(ctx, rows, towers) -> {} with no design tower, else {Crowns: [per design tower {key, foot, archiveTop, parts,
        chunks, runs, ...its shape's figures}], CrownDomains: [ArchDomains rows], CrownShow: {Venue, Runs: [{Model,
        Run}]}}
    checks(ctx, tables, towers=None) -> [(passed, message)]: seoul_towers_crown_checks.py's on the design towers among
        towers (default seoul_towers.tower_records(ctx)); an INFO line when there is none
    archive_top(ctx, key) -> z: the archive loft's top (the brief's heights: NEEDLE 1,000 m, GUST 900 m, SKY GATE 800 m)
    crown_foot(ctx, record) -> z: where the crown starts: NEEDLE the spec's body_top_m, GUST the archive's top less the
        spec's top_step of it, SKY GATE the spec's frame_foot_m
    is_design(record) -> bool
    For the sky step:
    needle_room(ctx, record) -> {key, z0, level, z1, outline, glass}: the room tier: z0 the loft's top (the floor slab's
        underside), level z0 + the towers' slab (the finished floor), z1 the clear band's top (the ledge slab's
        underside), outline the room's plan polygon (CCW, vertical walls), glass its glass line (GLASS_IN in: the
        glass's outer face; it is GLASS_T thick inward)
    sky_gate_pod(ctx, record) -> {key, x0, y0, x1, y1, z0, level, z1, corners, along, across, opening}: the glass pod's
        plan box (outer faces; corners CCW; along the arrival axis's unit toward the boulevard, across toward the axis),
        z0 its floor slab's underside on the deck, level its finished floor, z1 its roof's top; opening the deck's plan
        polygon (the opening's floor between the post and the body)
    sky_gate_core_offset(ctx, record) -> {x, y, studs, need, have}: the plan offset (studs) the lift core takes at both
        landings so the hall keeps LOBBY_STRIP of floor between the core and the opening's far face at the sky floor:
        need LOBBY_STRIP, have the strip without the offset
The module is four files under the house's size: this one (the API, the writer, the runs adapter, NEEDLE and GUST),
seoul_towers_crown_band.py (the solids and the glazed bands), seoul_towers_crown_gate.py (SKY GATE) and
seoul_towers_crown_checks.py (the checks).

The suite: python3 studio/context/tests/seoul_towers_crown_test.py
"""
import math
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_crown_band as CB  # noqa: E402
import seoul_towers_frame as FR  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

SKY = runpy.run_path(str(HERE / "seoul_towers_sky.py"), run_name="notmain")   # the sky floors' BAND_H

# ---------------------------------------------------------------------------------------------------- names
CROWNS_KEY, DOMAINS_KEY, SHOW_KEY = "Crowns", "CrownDomains", "CrownShow"     # add()'s tables
SHOW_VENUE, SHOW_RUNS = "Venue", "Runs"            # SeoulNames.Production.Show's keys (a Show table's shape)
RUN_MODEL_KEY, RUN_ID_KEY = "Model", "Run"         # a Show.Runs row's keys (SeoulNames.Production.Show.RunModel, RunId)
CHUNK_MARK = "_Crown_"                             # a tower's crown chunk model: <Key>_Crown_<n>, n from 1
RUN_MODEL = "%s_CrownLine_%s_%03d"                 # a run's model: <Key>_CrownLine_<kind>_<nnn>
RUN_ID = TR.HOUSE_PREFIX + ".%s.%s.%0" + str(TR.HOUSE_DIGITS) + "d"   # house.<Key>.<kind>.<nnn> (the brief's run ids)
STRIP_NAME = "ShowStrip"                           # every lit strip part's name (not a CityLights name)
TOPOLOGY_PATH, TOPOLOGY_RING = FR.TOPOLOGY_PATH, FR.TOPOLOGY_RING
DOMAIN_ORIGIN, DOMAIN_DIRECTION, DOMAIN_RADIUS = FR.DOMAIN_ORIGIN, FR.DOMAIN_DIRECTION, FR.DOMAIN_RADIUS
OUTLINE = "outline"                                # GUST's roof outline run kind
C_LINE, C_MAST, C_GLOW, C_POINT = "crown_line", "crown_mast", "crown_mast_lamp", "crown_point"
GLOW_NAME = "MastGlow"                             # the house mast lamp's name (Context.mast's; CityLights keeps it on)
NEEDLE, GUST, SKY_GATE = FR.NEEDLE, FR.GUST, FR.SKY_GATE   # the archive's tower letters

# ---------------------------------------------------------------------------------------------------- sources
WHITE, LIT, STEEL = FR.WHITE, FR.LIT, FR.STEEL     # answer 54's Tower white, the strips' flags, the frame's steel
FIN_CLEAR, FIN_GLOW = ST.FIN_CLEAR, ST.FIN_GLOW
CHUNK_CAP = ST.CHUNK_CAP
BAND_H = SKY["BAND_H"]                             # the sky floor's clear band: STOREYS floors
ROOF_T = CB.ROOF_T
NEEDLE_TOP = FR.NEEDLE_TOP                         # the mast's top (answer 51, d2's settlement)
MAST_PIECES, MAST_D, MAST_TAPER = FR.MAST_PIECES, FR.MAST_D, FR.MAST_TAPER
MAST_RING_H, MAST_RING_OUT = FR.MAST_RING_H, FR.MAST_RING_OUT
GLOW = ST.DETAIL["mast"]["glow"]                   # Context.mast's MastGlow cube side
ARCHIVE_SOUTH = -90.0    # the archive's south (degrees CCW from its east): the grand entrance's side, where the
                         # arrival axis runs out from the root to the boulevard (seoul_plan: its south faces the city)

# ---------------------------------------------------------------------------------------------------- decisions
# NEEDLE's point (answer 82: 4 or 5 stepped tiers under the tip; the board's stepped crown).
TIERS = 5                # stepped tiers above the room
LAST_SCALE = 0.4         # the top tier's plan over the room's: the tiers narrow evenly to it, the point's base
TIER_RATIO = 0.8         # each tier's height over the one below's, the point's the next term: shorter going up
MIN_POINT = ST.FLOOR     # the point keeps at least a floor's height over the top tier (checked)
# The lit lines (answer 74: "few bold lit lines"): a strip's section, between the frame's 1-stud member strips and
# NEEDLE's 10-stud bands, read from Moonlight's plaza.
LINE_W = 2.0             # across the line, on its face
LINE_D = 1.0             # off its face
LINE_OUT = CB.SLAB_OUT + ST.SET + LINE_D / 2   # a line's centre off the outline: clear of the slab edges' outer line


# ---------------------------------------------------------------------------------------------------- heights
def _row(key):
    for row in ST.TOWERS:
        if row[0] == key:
            return row
    raise ValueError("seoul_towers_crown: %s isn't one of seoul_towers.TOWERS" % key)


def is_design(record):
    return record["source"] == TL.DESIGN


def archive_top(ctx, key):
    return TL.record_base(ctx, key)["rings"][-1][0]


def crown_foot(ctx, record):
    """Rounded to FACADE_DIGITS, as the loft's rings are, so a loft trimmed there ends exactly on it."""
    key, letter = record["key"], record["letter"]
    spec = TL.DESIGN_SPECS[key]
    if letter == NEEDLE:
        return _r(ctx.z(spec["body_top_m"]))
    if letter == GUST:
        return _r(archive_top(ctx, key) * (1 - spec["top_step"]))
    if letter == SKY_GATE:
        return _r(ctx.z(spec["frame_foot_m"]))
    raise ValueError("seoul_towers_crown: no crown foot for %s" % key)


def foot_polygon(ctx, record):
    """The loft's plan polygon at the crown's foot (CCW) and its vertex mean."""
    poly = LY.ccw(ST.envelope(record, crown_foot(ctx, record)))
    return poly, TL.vertex_mean(poly)


def boulevard(ctx):
    """The arrival axis's plan unit toward the boulevard."""
    yaw = math.radians(ctx.yaw(ARCHIVE_SOUTH))
    return (math.cos(yaw), math.sin(yaw))


def toward_axis(ctx, centre):
    """The plan unit square to the arrival axis pointing from centre toward the axis (through the root)."""
    a = boulevard(ctx)
    c = (-a[1], a[0])
    if c[0] * (ctx.root.x - centre[0]) + c[1] * (ctx.root.y - centre[1]) < 0:
        c = (-c[0], -c[1])
    return c


# ---------------------------------------------------------------------------------------------------- the writer
class CrownWriter:
    """A tower's crown parts: CB.Writer's put() over the tower's crown chunk models, one Meta per component."""

    def __init__(self, rows, ids, tower):
        self.rows, self.ids, self.tower = rows, ids, tower
        self.models, self.count, self.metas = [], 0, {}

    def put(self, component, n):
        if len(self.models) == 0 or self.count + n > CHUNK_CAP:
            name = "%s%s%d" % (self.tower["key"], CHUNK_MARK, len(self.models) + 1)
            self.models.append(self.rows.model(name, self.tower["model"], SR.STREAM_PERSISTENT, attrs={
                ST.ATTR_SOURCE: self.tower["sourceId"], ST.ATTR_GROUP: ST.GROUP, ST.ATTR_COMPONENT: CROWNS_KEY,
                ST.ATTR_PLACEMENT: self.tower["key"]}))
            self.count = 0
        self.count += n
        if component not in self.metas:
            self.metas[component] = self.rows.meta(self.ids.next(component), ST.GROUP, component, self.tower["key"])
        return self.models[-1], self.metas[component]


class LocalRuns:
    """THE RUNS ADAPTER (module docstring): lit show lines with the Runs API's contract, until s4-lines' lands."""

    def __init__(self, rows):
        self.rows = rows
        self.runs = []

    def open(self, tower, kind, topology):
        n = 1 + sum(1 for r in self.runs if r["group"] == tower["key"] and r["kind"] == kind)
        rid = RUN_ID % (tower["key"], kind, n)
        model = self.rows.model(RUN_MODEL % (tower["key"], kind, n), tower["model"], SR.STREAM_PERSISTENT, attrs={
            ST.ATTR_SOURCE: rid, ST.ATTR_GROUP: ST.GROUP, ST.ATTR_COMPONENT: C_LINE,
            ST.ATTR_PLACEMENT: tower["key"]})
        run = dict(id=rid, kind=kind, group=tower["key"], topology=topology, model=model, samples=0,
                   meta=self.rows.meta(rid, ST.GROUP, C_LINE, tower["key"]))
        self.runs.append(run)
        return run

    def strip(self, run, p0, p1, up):
        """The run's next sample: a Tower white strip p0 to p1, LINE_W across and LINE_D along `up` (a plan
        3-vector square to it)."""
        run["samples"] += 1
        part = TR.member(self.rows, p0, p1, LINE_W, LINE_D, finish=WHITE, meta=run["meta"], flags=LIT,
                         model=run["model"], up=up)
        self.rows.name(part, STRIP_NAME)
        self.rows.attr(part, SR.ATTR_SHOW_DOMAIN, run["id"])
        self.rows.attr(part, SR.ATTR_SHOW_SAMPLE, run["samples"])
        return part

    def path(self, run, points, ups):
        """Strips between consecutive points (ups[i] for segment i)."""
        for i in range(len(points) - 1):
            if TR.length(TR.sub(points[i + 1], points[i])) > TR.MIN_LEG:
                self.strip(run, points[i], points[i + 1], ups[i])

    def tables(self):
        domains = [dict(id=r["id"], group=r["group"], topology=r["topology"], sampleCount=r["samples"],
                        origin=DOMAIN_ORIGIN, direction=DOMAIN_DIRECTION, radius=DOMAIN_RADIUS) for r in self.runs]
        show = {SHOW_VENUE: SR.VENUE_ID,
                SHOW_RUNS: [{RUN_MODEL_KEY: r["model"], RUN_ID_KEY: r["id"]} for r in self.runs]}
        return domains, show


# ---------------------------------------------------------------------------------------------------- NEEDLE
def needle_room(ctx, record):
    foot = crown_foot(ctx, record)
    poly, _ = foot_polygon(ctx, record)
    return dict(key=record["key"], z0=foot, level=foot + ROOF_T, z1=foot + BAND_H, outline=poly,
                glass=LY.inset(poly, CB.GLASS_IN))


def needle_tiers(ctx, record):
    """[(polygon, z0, z1)] of the stepped tiers above the room (each band's glass z0 to z1 - ROOF_T under its ledge
    roof), then the point: (base polygon, z0, apex (x, y, z))."""
    room = needle_room(ctx, record)
    base, about = room["outline"], TL.vertex_mean(room["outline"])
    tip = archive_top(ctx, record["key"])
    z = room["z1"] + ROOF_T
    weights = [TIER_RATIO ** i for i in range(TIERS + 1)]
    unit = (tip - z - TIERS * ROOF_T) / sum(weights)
    tiers = []
    for i in range(1, TIERS + 1):
        h = ST.FLOOR * max(1, round(weights[i - 1] * unit / ST.FLOOR)) + ROOF_T
        k = 1 - i * (1 - LAST_SCALE) / TIERS
        tiers.append((CB.scaled(base, k, about), z, z + h))
        z += h
    return tiers, (LY.inset(tiers[-1][0], CB.GLASS_IN), z, (about[0], about[1], tip))


def needle(ctx, w, record):
    room = needle_room(ctx, record)
    count = CB.slab_ring(w, room["outline"], room["z0"])
    count += CB.band(w, CB.Solid(room["outline"], room["z0"], room["z1"] + ROOF_T), glass=FIN_CLEAR,
                     lines=CB.NO_LINES, on_ring=True)
    tiers, (pbase, pz, apex) = needle_tiers(ctx, record)
    for poly, z0, z1 in tiers:
        count += CB.band(w, CB.Solid(poly, z0, z1))
    inside = (apex[0], apex[1], pz)
    n = len(pbase)
    for k in range(n):
        tri = [(*pbase[k], pz), (*pbase[(k + 1) % n], pz), apex]
        count += CB.slab(w, tri, CB.GLASS_T, inside, C_POINT, CB.FIN_GLASS)
    count += mast(w, apex, pbase, pz)
    return dict(room=dict(z0=room["z0"], level=room["level"], z1=room["z1"]), tiers=len(tiers), pointBase=pz,
                apex=apex[2], mastTop=NEEDLE_TOP)


def mast(w, apex, pbase, pz):
    """The mast from inside the point (where the point is MAST_D across; pz its base's z) to NEEDLE_TOP: MAST_PIECES
    diminishing sections with a ring at each joint, the lamp's cube on the last."""
    rows = w.rows
    reach = min(TR.length((p[0] - apex[0], p[1] - apex[1], 0.0)) for p in pbase)
    z0 = apex[2] - (apex[2] - pz) * (MAST_D / 2) / reach
    z1 = NEEDLE_TOP - GLOW
    piece = (z1 - z0) / MAST_PIECES
    yaw, pitch, roll = TR.angles(TR.UP, (1.0, 0.0, 0.0))
    count = 0
    for i in range(MAST_PIECES):
        d = MAST_D * MAST_TAPER ** i
        model, meta = w.put(C_MAST, 2)
        rows.cyl(apex[0], apex[1], z0 + piece * (i + 0.5), piece, d, d, yaw, pitch, roll, finish=STEEL, meta=meta,
                 flags=CB.STRUCT, model=model)
        count += 1
        if i > 0:
            ring = d / MAST_TAPER + 2 * MAST_RING_OUT
            rows.cyl(apex[0], apex[1], z0 + piece * i, MAST_RING_H, ring, ring, yaw, pitch, roll, finish=STEEL,
                     meta=meta, flags=CB.STRUCT, model=model)
            count += 1
    model, meta = w.put(C_GLOW, 1)
    lamp = rows.box(apex[0], apex[1], NEEDLE_TOP - GLOW / 2, GLOW, GLOW, GLOW, finish=FIN_GLOW, meta=meta,
                    flags=LIT, model=model)
    rows.name(lamp, GLOW_NAME)
    return count + 1


# ---------------------------------------------------------------------------------------------------- GUST
def gust_step(ctx, record):
    """{foot, top, outer (the taller half's plan polygon), whole (the foot polygon), centre, out (plan unit away from
    the axis)}."""
    poly, centre = foot_polygon(ctx, record)
    away = toward_axis(ctx, centre)
    away = (-away[0], -away[1])
    outer = LY.clip(poly, away, away[0] * centre[0] + away[1] * centre[1])
    return dict(foot=crown_foot(ctx, record), top=archive_top(ctx, record["key"]), whole=poly,
                outer=LY.ccw(outer), centre=centre, out=away)


def gust(ctx, w, runs, record):
    g = gust_step(ctx, record)
    low = g["foot"] + ROOF_T
    count = CB.plate(w, LY.inset(g["whole"], -CB.SLAB_OUT), g["foot"], low, CB.C_ROOF, CB.FIN_SLAB)
    count += CB.band(w, CB.Solid(g["outer"], low, g["top"]))
    count += gust_outline(runs, record, g, low)
    return dict(step=dict(z0=g["foot"], low=low, top=g["top"]), outerSides=len(g["outer"]))


def gust_outline(runs, record, g, low):
    """house.Gust.outline.001: on the high roof's outer edges, down the riser's far end, round the low roof's outer
    edges and up the riser's near end (a ring)."""
    off = CB.SLAB_OUT + ST.SET - LINE_W / 2        # the strip's outer face SET past the roof's edge
    hi = LY.inset(g["outer"], -off)
    c0 = g["out"][0] * g["centre"][0] + g["out"][1] * g["centre"][1]
    lo = LY.clip(LY.inset(g["whole"], -off), (-g["out"][0], -g["out"][1]), -c0)
    hi_chain = _chain(hi, g, inward=False)
    lo_chain = _chain(LY.ccw(lo), g, inward=True)
    run = runs.open(record, OUTLINE, TOPOLOGY_RING)
    zt, zl = g["top"] + LINE_D / 2, low + LINE_D / 2
    up = TR.UP
    runs.path(run, [(*p, zt) for p in hi_chain], [up] * len(hi_chain))
    riser = (g["out"][0], g["out"][1], 0.0)
    end = _riser_foot(hi_chain[-1], g)
    runs.strip(run, (*end, zt + LINE_D / 2), (*end, low), TR.scale(riser, -1))
    runs.path(run, [(*p, zl) for p in lo_chain], [up] * len(lo_chain))
    start = _riser_foot(hi_chain[0], g)
    runs.strip(run, (*start, low), (*start, zt + LINE_D / 2), TR.scale(riser, -1))
    return run["samples"]


def _riser_foot(p, g):
    """A riser end's vertical strip: at the end's plan point, LINE_D / 2 + SET off the riser onto the low roof."""
    d = LINE_D / 2 + ST.SET
    s = (p[0] - g["centre"][0]) * g["out"][0] + (p[1] - g["centre"][1]) * g["out"][1]
    return (p[0] - g["out"][0] * (s + d), p[1] - g["out"][1] * (s + d))


def _chain(poly, g, inward):
    """The polygon's vertices from one riser end round its outer side to the other (the riser edge left out): the edge
    with both ends on the step line's side nearest it is the riser."""
    n = len(poly)
    sides = [(p[0] - g["centre"][0]) * g["out"][0] + (p[1] - g["centre"][1]) * g["out"][1] for p in poly]
    near = min(range(n), key=lambda k: abs(sides[k]) + abs(sides[(k + 1) % n]))   # the riser edge k -> k + 1
    return [poly[(near + 1 + i) % n] for i in range(n)]


# ---------------------------------------------------------------------------------------------------- add
def add(ctx, rows, towers):
    design = [t for t in towers if is_design(t)]
    if len(design) == 0:
        print("NOTE seoul_towers_crown: no tower's loft is the design source; no crowns built (archive towers keep "
              "seoul_towers_frame's iteration 1 tops)")
        return {}
    gate = runpy.run_path(str(HERE / "seoul_towers_crown_gate.py"), run_name="notmain")
    ids = TR.HouseIds()
    runs = LocalRuns(rows)          # RUNS ADAPTER: becomes s4-lines' Runs API (seoul_towers_lines) by this one call
    out = []
    for t in design:
        w = CrownWriter(rows, ids, t)
        before, before_runs = rows.count(), len(runs.runs)
        if t["letter"] == NEEDLE:
            info = needle(ctx, w, t)
        elif t["letter"] == GUST:
            info = gust(ctx, w, runs, t)
        else:
            info = gate["sky_gate"](ctx, w, runs, t)
        out.append(dict(key=t["key"], foot=_r(crown_foot(ctx, t)), archiveTop=_r(archive_top(ctx, t["key"])),
                        parts=rows.count() - before, chunks=len(w.models),
                        runs=[r["id"] for r in runs.runs[before_runs:]], **_rounded(info)))
    domains, show = runs.tables()
    return {CROWNS_KEY: out, DOMAINS_KEY: domains, SHOW_KEY: show}


def _r(v):
    return round(v, ST.FACADE_DIGITS)


def _rounded(v):
    if isinstance(v, float):
        return _r(v)
    if isinstance(v, dict):
        return {k: _rounded(x) for k, x in v.items()}
    if isinstance(v, (list, tuple)):
        return [_rounded(x) for x in v]
    return v


# ---------------------------------------------------------------------------------------------------- the sky step
def sky_gate_pod(ctx, record):
    return runpy.run_path(str(HERE / "seoul_towers_crown_gate.py"), run_name="notmain")["pod"](ctx, record)


def sky_gate_core_offset(ctx, record):
    return runpy.run_path(str(HERE / "seoul_towers_crown_gate.py"), run_name="notmain")["core_offset"](ctx, record)


# ---------------------------------------------------------------------------------------------------- checks
def checks(ctx, tables, towers=None):
    mod = runpy.run_path(str(HERE / "seoul_towers_crown_checks.py"), run_name="notmain")
    return mod["checks"](ctx, tables, ST.tower_records(ctx) if towers is None else towers)
