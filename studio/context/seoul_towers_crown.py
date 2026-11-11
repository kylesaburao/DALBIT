#!/usr/bin/env python3
"""The towers' crowns (brief 42, s4; answers 51, 63, 71, 76, 81 to 84, 93 to 95, 102, 103): a module of
seoul_towers.py's section, which loads it with runpy and calls `add(ctx, rows, towers)` then `checks(ctx, tables)`.
Crowns build only for towers whose loft is the design source (seoul_towers_loft DESIGN); an archive tower (today's
committed plan, SOURCE archive) gets nothing here, and add() then returns {} so SeoulPlan doesn't change.

Every crown stands on its loft's crown foot (crown_foot: the loft's own design top, seoul_towers_loft.design_top, so
the loft ends exactly there) and takes its plan from the loft's polygon at that height (seoul_towers envelope), its
centre the polygon's vertex mean; nothing assumes a tower's spot. The crown's parts go in the tower's Persistent chunk
models <Key>_Crown_<n> (at most CHUNK_CAP parts each); its lit show lines in one run model each.
- NEEDLE (answers 51, 82, 95, 102): the glass point from the foot (the 800 m level). Its first tier is the sky floor's
  room: clear P:Glass STOREYS floors tall (seoul_towers_sky BAND_H; no slab edges, the facade's clear-band rule), "the
  lit ring" of answer 102, roofed by a ledge. Then TIERS stepped tiers, each a setback ledge (a roof slab SLAB_OUT past
  the tier below) and a shorter, narrower F:TowerGlass band in the facade's look, then the faceted glass point to its
  apex at the archive's top (1,000 m), then the mast in diminishing sections to NEEDLE_TOP (seoul_towers_frame's, answer
  51) with the house mast lamp at its tip: a P:Glow cube named MastGlow, DETAIL mast glow on a side, steady (CityLights
  never switches the name). No show lines here (the bands and node plates are seoul_towers_lines').
- GUST (answers 81, 93, 109): the stepped top. A flat roof over the whole loft top at the foot (97% of the archive's
  top), and on the outer half (the half on the spec's step_tall side, away from the arrival axis, cut by the line
  through the top's centre along the axis: seoul_towers_loft.axis_side resolves the side from the axis and the pad, so
  it follows the tower wherever its pad is) a glazed band in the facade's look up to
  the archive's top, roofed. The roof outline is the show run house.Gust.outline.001 (ring): both roofs' outer edges
  and the riser's two ends, four separate strips' chains (the Runs API's gaps between them).
- SKY GATE (answers 71, 76, 83, 84, 94, 103): seoul_towers_crown_gate.py's (its docstring).
The facade (seoul_towers_facade) builds nothing above a loft's top, so nothing here meets it except at the foot, where a
slab-edge ring or a roof covers the joint.

The crowns' lit lines go through seoul_towers_lines' Runs API (one Runs per tower): one run model per run under the
tower's model, named by its run id house.<Key>.<role>.<nnn>; an ArchDomains row; a Show.Runs row {Model, Run}; each
strip part Tower white with PartAttrs ShowDomain and ShowSample, LINE_W across and the lines' BAND_D deep. add() returns
them under the section's shared keys (seoul_towers ARCH_DOMAINS and SHOW), which seoul_towers.merge_module joins with
the lines module's, so the Towers section has one ArchDomains list and one Show.Runs list; seoul_towers_lines'
EXPECTED counts the crowns' runs with its own and its checks check them.

API
    add(ctx, rows, towers) -> {} with no design tower, else {Crowns: [per design tower {key, foot, archiveTop, parts,
        chunks, runs (its run ids), figures [{name, value}] (its shape's figures, nested names joined by ".", e.g.
        room.z0; one record shape for every tower, so the exported table type-checks)}], ArchDomains: [the crowns'
        domain rows], Show: {Venue, Runs: [{Model, Run}]}}
    figure(entry, name) -> value: a Crowns entry's figure
    checks(ctx, tables, towers=None) -> [(passed, message)]: seoul_towers_crown_checks.py's on the design towers among
        towers (default seoul_towers.tower_records(ctx)); an INFO line when there is none
    archive_top(ctx, key) -> z: the archive loft's top (the brief's heights: NEEDLE 1,000 m, GUST 900 m, SKY GATE 800 m)
    crown_foot(ctx, record) -> z: where the crown starts: the design loft's top (seoul_towers_loft.design_top: NEEDLE
        800 m, GUST 97% of the archive's top, SKY GATE the archive's top, 700 m)
    nodes(points, normals) -> [(point, normal)]: Runs API nodes, each point closer than TR.MIN_LEG to the last kept
        dropped (so no segment is degenerate)
    is_design(record) -> bool: a design tower off the kit (a kit tower's crown is its tower module's)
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
        need LOBBY_STRIP, have the strip without the offset (seoul_towers_lift.DESIGN_CORE_OFFSET derives SKY GATE's
        from it)
    sky_gate_door(ctx, record) -> {t, width, frame, sill, head, centre, sFloor, sPod, landing, along, across, origin}:
        the far face's door to the pod: t its middle along the axis (from origin, the crown's centre), width its clear
        width between the jambs (frame wide each), sill the pod's floor and head DOOR_H over it, centre its plan middle
        on the glass, sFloor the body's floor edge at the sill and sPod the pod's near side (across from origin), landing
        the plan quad (CCW) between them as wide as the frame, along and across the crown's units
    sky_gate_body(ctx, record, z) -> [(x, y)]: the crown body's plan polygon at height z (CCW), the coplanar set inside
        its glass's inner face on the facets and the far face: a floor or a ceiling there
The module is four files under the house's size: this one (the API, the writer, NEEDLE and GUST),
seoul_towers_crown_band.py (the solids and the glazed bands), seoul_towers_crown_gate.py (SKY GATE) and
seoul_towers_crown_checks.py (the checks).

The suite: python3 studio/context/tests/seoul_towers_crown_test.py
"""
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
import seoul_towers_lines as LN  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

SKY = runpy.run_path(str(HERE / "seoul_towers_sky.py"), run_name="notmain")   # the sky floors' BAND_H

# ---------------------------------------------------------------------------------------------------- names
CROWNS_KEY = "Crowns"                              # add()'s own table
FIGURES_KEY, FIGURE_NAME, FIGURE_VALUE = "figures", "name", "value"   # a Crowns entry's figures records
FIGURE_JOIN = "."                                  # a nested figure's name: <outer>.<inner>
STEP_TALL, FRAME_SIDE = "step_tall", "frame_side"  # the design specs' side fields (seoul_towers_loft DESIGN_SPECS)
DOMAINS_KEY, SHOW_KEY = ST.ARCH_DOMAINS, ST.SHOW   # the section's shared tables (seoul_towers.merge_module)
SHOW_VENUE, SHOW_RUNS = ST.SHOW_VENUE, ST.SHOW_RUNS
RUN_MODEL_KEY, RUN_ID_KEY = LN.RUN_MODEL, LN.RUN_ID   # a Show.Runs row's keys
CHUNK_MARK = "_Crown_"                             # a tower's crown chunk model: <Key>_Crown_<n>, n from 1
TOPOLOGY_PATH, TOPOLOGY_RING = FR.TOPOLOGY_PATH, FR.TOPOLOGY_RING
OUTLINE = LN.OUTLINE                               # GUST's roof outline run's role
C_MAST, C_GLOW, C_POINT = "crown_mast", "crown_mast_lamp", "crown_point"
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

# ---------------------------------------------------------------------------------------------------- decisions
# NEEDLE's point (answer 82: 4 or 5 stepped tiers under the tip; the board's stepped crown).
TIERS = 5                # stepped tiers above the room
LAST_SCALE = 0.4         # the top tier's plan over the room's: the tiers narrow evenly to it, the point's base
TIER_RATIO = 0.8         # each tier's height over the one below's, the point's the next term: shorter going up
MIN_POINT = ST.FLOOR     # the point keeps at least a floor's height over the top tier (checked)
# The lit lines (answer 74: "few bold lit lines"): a strip's section, between the frame's 1-stud member strips and
# NEEDLE's 10-stud bands, read from Moonlight's plaza.
LINE_W = 2.0             # across the line, on its face
LINE_D = LN.BAND_D       # off its face: the Runs API's band depth
LINE_OUT = CB.SLAB_OUT + ST.SET + LINE_D / 2   # a line's centre off the outline: clear of the slab edges' outer line


# ---------------------------------------------------------------------------------------------------- heights
def _row(key):
    for row in ST.TOWERS:
        if row[0] == key:
            return row
    raise ValueError("seoul_towers_crown: %s isn't one of seoul_towers.TOWERS" % key)


def is_design(record):
    """A design tower off the kit (seoul_towers.is_kit: a kit tower's crown is its module's)."""
    return record["source"] == TL.DESIGN and not ST.is_kit(record)


def archive_top(ctx, key):
    return TL.record_base(ctx, key)["rings"][-1][0]


def crown_foot(ctx, record):
    """The design loft's top (seoul_towers_loft.design_top, rounded to FACADE_DIGITS as the rings are)."""
    key = record["key"]
    return TL.design_top(ctx, TL.record_base(ctx, key), TL.DESIGN_SPECS[key])


def foot_polygon(ctx, record):
    """The loft's plan polygon at the crown's foot (CCW) and its vertex mean."""
    poly = LY.ccw(ST.envelope(record, crown_foot(ctx, record)))
    return poly, TL.vertex_mean(poly)


def boulevard(ctx, key):
    """The arrival axis's plan unit toward the boulevard (seoul_towers_loft.axis_side ALONG_AXIS, key's pad)."""
    return TL.axis_side(ctx, key, TL.ALONG_AXIS)


def spec_side(ctx, key, field):
    """The plan unit the design spec's side field names (GUST step_tall, SKY GATE frame_side), resolved from the
    arrival axis and key's pad by seoul_towers_loft.axis_side: the one source for toward and away from the axis."""
    return TL.axis_side(ctx, key, TL.DESIGN_SPECS[key][field])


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


def nodes(points, normals):
    """Runs API nodes [(point, normal)], each point closer than TR.MIN_LEG to the last kept dropped."""
    out = []
    for p, n in zip(points, normals):
        if len(out) == 0 or TR.length(TR.sub(p, out[-1][0])) > TR.MIN_LEG:
            out.append((p, n))
    return out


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
    """{foot, top, outer (the taller half's plan polygon: the half on the spec's step_tall side, away from the axis),
    whole (the foot polygon), centre, out (that side's plan unit)}."""
    poly, centre = foot_polygon(ctx, record)
    tall = spec_side(ctx, record["key"], STEP_TALL)
    outer = LY.clip(poly, tall, tall[0] * centre[0] + tall[1] * centre[1])
    return dict(foot=crown_foot(ctx, record), top=archive_top(ctx, record["key"]), whole=poly,
                outer=LY.ccw(outer), centre=centre, out=tall)


def gust(ctx, w, runs, record):
    g = gust_step(ctx, record)
    low = g["foot"] + ROOF_T
    count = CB.plate(w, LY.inset(g["whole"], -CB.SLAB_OUT), g["foot"], low, CB.C_ROOF, CB.FIN_SLAB)
    count += CB.band(w, CB.Solid(g["outer"], low, g["top"]))
    count += gust_outline(runs, g, low)
    return dict(step=dict(z0=g["foot"], low=low, top=g["top"]), outerSides=len(g["outer"]))


def gust_outline(runs, g, low):
    """house.Gust.outline.001: on the high roof's outer edges, down the riser's far end, round the low roof's outer
    edges and up the riser's near end (a ring)."""
    off = CB.SLAB_OUT + ST.SET - LINE_W / 2        # the strip's outer face SET past the roof's edge
    hi = LY.inset(g["outer"], -off)
    c0 = g["out"][0] * g["centre"][0] + g["out"][1] * g["centre"][1]
    lo = LY.clip(LY.inset(g["whole"], -off), (-g["out"][0], -g["out"][1]), -c0)
    hi_chain = _chain(hi, g, inward=False)
    lo_chain = _chain(LY.ccw(lo), g, inward=True)
    zt, zl = g["top"] + LINE_D / 2, low + LINE_D / 2
    up = TR.UP
    inward = TR.scale((g["out"][0], g["out"][1], 0.0), -1)   # the riser strips face the low roof
    end, start = _riser_foot(hi_chain[-1], g), _riser_foot(hi_chain[0], g)
    high = nodes([(*p, zt) for p in hi_chain], [up] * len(hi_chain))
    down = [((*end, zt + LINE_D / 2), inward), ((*end, low), inward)]
    lower = nodes([(*p, zl) for p in lo_chain], [up] * len(lo_chain))
    back = [((*start, low), inward), ((*start, zt + LINE_D / 2), inward)]
    chain = high + down + lower + back
    gaps = {len(high) - 1, len(high) + 1, len(high) + 2 + len(lower) - 1, len(chain) - 1}   # between the four chains
    runs.ring(OUTLINE, chain, LINE_W, gaps=gaps)
    return runs.domains[-1]["sampleCount"]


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
    out, domains, show = [], [], []
    for t in design:
        w = CrownWriter(rows, ids, t)
        runs = LN.Runs(rows, ids, t, LN.roof_keepouts(ctx, t["key"]))
        before = rows.count()
        if t["letter"] == NEEDLE:
            info = needle(ctx, w, t)
        elif t["letter"] == GUST:
            info = gust(ctx, w, runs, t)
        else:
            info = gate["sky_gate"](ctx, w, runs, t)
        out.append(dict(key=t["key"], foot=_r(crown_foot(ctx, t)), archiveTop=_r(archive_top(ctx, t["key"])),
                        parts=rows.count() - before, chunks=len(w.models),
                        runs=[r[RUN_ID_KEY] for r in runs.show], **{FIGURES_KEY: figures(info)}))
        domains += runs.domains
        show += runs.show
    return {CROWNS_KEY: out, DOMAINS_KEY: domains, SHOW_KEY: {SHOW_VENUE: SR.VENUE_ID, SHOW_RUNS: show}}


def _r(v):
    return round(v, ST.FACADE_DIGITS)


def figures(info, prefix=""):
    """A shape's figures as [{name, value}] (nested names joined by FIGURE_JOIN, values rounded): one record shape for
    every tower, so the exported Crowns table type-checks."""
    out = []
    for k, v in info.items():
        name = prefix + k
        if isinstance(v, dict):
            out += figures(v, name + FIGURE_JOIN)
        else:
            out.append({FIGURE_NAME: name, FIGURE_VALUE: _r(v) if isinstance(v, float) else v})
    return out


def figure(entry, name):
    """A Crowns entry's figure (figures' record named name)."""
    return next(f[FIGURE_VALUE] for f in entry[FIGURES_KEY] if f[FIGURE_NAME] == name)


# ---------------------------------------------------------------------------------------------------- the sky step
def _gate():
    """seoul_towers_crown_gate, imported when first asked (the lift layout asks for SKY GATE's core offset often)."""
    import seoul_towers_crown_gate as GATE
    return GATE


def sky_gate_pod(ctx, record):
    return _gate().pod(ctx, record)


def sky_gate_core_offset(ctx, record):
    return _gate().core_offset(ctx, record)


def sky_gate_door(ctx, record):
    return _gate().door(ctx, record)


def sky_gate_body(ctx, record, z):
    return _gate().body(ctx, record, z)


# ---------------------------------------------------------------------------------------------------- checks
def checks(ctx, tables, towers=None):
    mod = runpy.run_path(str(HERE / "seoul_towers_crown_checks.py"), run_name="notmain")
    return mod["checks"](ctx, tables, ST.tower_records(ctx) if towers is None else towers)
