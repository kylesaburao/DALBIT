#!/usr/bin/env python3
"""Seoul 2100's three towers (brief 42, s4): the plan core's `Towers` section (seoul_plan.py loads it with runpy).

Answers 4, 6, 10, 16, 22, 26 and 39: 바늘 NEEDLE (A), 바람 GUST (B) and 하늘문 SKY GATE (C) at full scale
from the archive's lofts; their foundations; the podium galleries from the drum into each tower. Placement only
through ctx (seoul_plan.py's docstring lists it); no world coordinates here. Rows through ctx.rows() (s1's
seoul_rows.RowWriter, docs/detail-notes/seoul/rows.md) wrapped in seoul_towers_locks.Writer, one view per writer (the
kit tower modules and each towers module), so a part written without seoul_rows.FLAG_STRUCTURAL raises at its write
(everything in DalbitSeoul is locked, lights included); the towers' geometry helpers are seoul_towers_rows.py.

API (for the towers' modules: seoul_towers_frame, seoul_towers_lobby, seoul_towers_crown,
seoul_towers_sky, seoul_towers_lines, seoul_towers_facade_recess, seoul_towers_roof_seat)
    FLOOR, LOBBY_TOP           the house floor step (context_plan OWN_TOWER_FLOOR) and the lobby's top
                               (OWN lobby_floors floors over the street), studs
    tower_records(ctx, rows=None, sources=None) -> [record]: per tower, in TOWERS order, {key, letter, nameKo,
        nameEn, sourceId, source, centre (x, y), sides, rings [(z, [(x, y), ...]), ...], top, reach, seed, model}: the
        loft's rings in plan studs from seoul_towers_loft.loft (its SOURCE per tower, or sources {key: source}
        given: the archive's vertices through ctx or the tower's design spec, rounded to FACADE_DIGITS as the
        generated table holds them); centre the archive base's (answer 39's spot) for an archive loft, the placed
        centre against the drum on its pad's bearing for a design loft (answers 88 and 109, seoul_towers_loft.PADS),
        which everything downstream follows; sourceId the tower's own archive mass whatever its pad; reach the widest
        plan radius of the shaft above the lobby; model the tower's Models index when a writer is given (each tower's
        Persistent model), else 0; kit (KIT) the tower's seoul_towerkit_spec.TowerSpec when its kit tower module exists
        and its source is DESIGN (brief 60, seoul_towers_kit), else None. A kit tower keeps source DESIGN, so the
        modules that build every design tower's lobby, lift, sky floor, terrace and roof seat keep running on it; its
        centre is seoul_towers_kit.centre and its rings seoul_towers_kit.rings (the kit form as an envelope)
    is_kit(record) -> bool: the tower is built by its kit tower module
    design_towers(towers, stem=None) -> [record]: the design towers off the kit, the ones the iteration 2 shell modules
        build (seoul_towers_lines, seoul_towers_crown, the foot ring in seoul_towers_lobby_design,
        seoul_towers_facade_recess); given a module's stem, one NOTE line naming the kit towers it skips
    facade_view(record) -> record: what the curtain-wall facade reads: the record, or a kit tower's empty facade (no
        section, no floor line: its Facade row builds nothing, FacadeCount 0, the Luau unchanged)
    foundation_box(ctx, record) -> ((x, y), (sx, sy, sz), yaw): the raft: seoul_towers_loft.foundation_box, or
        kit_foundation_box for a kit tower (its +u side at the collar's line)
    footprints(ctx, sources=None) -> [{name, part, points}]: the iteration 2 footprint, published ahead of the build
        (answers 88-89): every tower from FOOTPRINT_SOURCE (DESIGN) unless sources {key: source} says otherwise,
        whatever SOURCE builds. Per tower (name its nameEn), points the CCW plan polygon in studs, simple (it needn't
        be convex). A kit tower gives one part "tower": the convex hull of its raft and its collar's outline at grade
        (seoul_towers_kit.collar_outline), cut along the drum's outer line. A design tower gives one part "tower":
        the convex hull of its raft, its base ring and
        its foot ring's horseshoe (seoul_towers_joint.foot_ring: the terrace out TERRACE_OUT, answers 105-106), cut
        along the drum's outer line (seoul_towers_drum_line.cut_outside: the hull's chord between the horseshoe's
        ends dips into the drum, so the footprint follows the drum's outer line there and is concave along it); no
        gallery (answer 88), and no canopy (the lobby step places it). An archive tower gives part "tower" (the hull
        of the raft, the lobby's base envelope and the entrance canopy's box) and part "gallery" (the podium
        gallery's plan rectangle). From the archive and the lofts alone: it never runs section(), ctx.section(),
        ctx.district() or ctx.plate_openings(), so s1's district_plan can read it while it builds its streets
    archive_towers(towers, stem=None) -> [record]: the archive towers among towers, the ones the archive modules (frame,
        lobby, sky) build (iteration 2: a design tower is built by its v2 modules, seoul_towers_lines its lit lines);
        given a module's stem, one NOTE line naming it and the design towers it skips, when there are any. Each archive
        module's add() (with its stem) and checks() filter their towers through it
    joint(ctx, name) -> dict: a design tower's joint with the drum (seoul_towers_joint's, re-exported)
    reach(ctx, sources=None) -> {nameEn: studs}: each tower's widest plan radius above the lobby
    box_parts(ctx, obj)         an archive box in plan studs (seoul_towers_loft's)
    envelope(record, z) -> [(x, y), ...]: the loft's polygon at z (each vertex a + (b - a) * t between the rings round
        z, t = (z - za) / (zb - za): the archive's stitching), for lobbyTop <= z <= top or any z in the loft
    section(ctx) -> dict: the rows (Models, Parts, Meta and the rest), Facade, FacadeCount, Galleries, Lowest and the
        extra tables of each kit tower (seoul_towers_kit.build: its parts under its tower model, its show runs' ArchDomains
        and Show, merged first, with an INFO line of its parts) and of each towers module that exists (`add(ctx, rows, towers) -> dict`, run in MODULES order; an add
        with a BANDS_PARAM parameter also gets the clear bands the modules before it gave, a copy; a
        module's `ClearBands` {towerKey: [{z0, z1}]} joins the Facade's clear bands, its `FacadeWindows`
        {towerKey: [{facets, z0, z1}]} the tower's facade windows, where the rule leaves the facade to the rows). Each
        module keeps its own seoul_towers_rows.HouseIds, so its house roles start with its own prefix (frame_, lobby_,
        sky_; this module's are gallery_ and raft_) and no two modules number the same role. Tables two
        modules return merge by merge_module: NESTED_TABLES (Lifts) a tower and floor at a time ({towerKey: {floorKey:
        row}}; the same tower and floor from two modules raises), LIST_TABLES (ArchDomains) concatenated in MODULES
        order, SHOW_TABLES (Show = {Venue, Runs}) by merge_show (one venue, else it raises; the runs concatenated); any
        other key from two modules raises. The merged Lifts rows go through seoul_towers_lift.refuse_banks: a bank
        LiftTowerRows would refuse raises here
    merge_module(extra, bands, stem, got, windows=None, owners=None): one module's add() output into the section's
        tables, clear bands and facade windows (section() calls it per module with the towers' windows; tests that
        build a few modules on their own writer merge through it too; a module's FacadeWindows with windows None
        raises; two windows on one tower sharing a facet over overlapping heights raise, naming both modules: owners
        {(towerKey, index): stem} carried across the calls, as section() does)
    windows_overlap(a, b) -> bool: two facade windows share a facet over overlapping heights
    checks(ctx, tables) -> [(passed, message)], each module's `checks(ctx, tables)` after the section's own, then
        seoul_towers_venue_checks.checks (s3's venue run checks and the towers against the rig's envelopes) and
        seoul_towers_stadium_checks.lines (the blocking towers.clear-stadium-envelope: no Towers row in the stadium's
        roof, bowl or rig clearance)
    client(ctx, tables) -> {ArchDomains}: SeoulShowPlan.Towers, the section's ArchDomains rows as they are, in their order
    add_foundation(ctx, rows, record, fid, ids=None, slots=()) -> the first piece's Parts index: the tower's raft less
        its slots' openings (seoul_towers_raft.cut), every piece Meta component FOUNDATION_COMPONENT, placement the
        tower's key; the first piece (the whole raft with no slots) under the archive's id fid, each further one under
        ids.next(RAFT_PIECE) (ids a seoul_towers_rows.HouseIds, needed only when a slot cuts the raft)
    check_rafts(ctx, tables, towers) -> [(passed, message)]: answer 100: each tower's FOUNDATION_COMPONENT parts are its
        raft less its slots' openings, the slot an intended opening (seoul_towers_raft.check)
    check_lofts(ctx, towers) -> [(passed, message)]: per kit tower check_kit; per other tower, for either source:
        every ring the same sides, level,
        strictly rising, strictly convex and CCW; the top within TOP_TOL of the brief's (EXPECTED_TOPS; a design loft's
        top_m through ctx.z, or top_share of it); no section twisting more than MAX_TWIST_STEP; and an INFO line
        (source, base extents, reach, sections) that never fails. An archive tower's centre within CENTRE_TOL of
        answer 39's (APPROVED_CENTRES); a design tower's (answer 88) on the archive centre's bearing within CENTRE_TOL,
        its base ring clearing the drum's outer line by SET within TOUCH_TOL, its envelope never nearer the drum than
        that at DRUM_STEP steps up to the drum's top (dims.DRUM_TOP), and an INFO line with the centre and its distance
        from the root; the bearing is its pad's (seoul_towers_loft.PADS, answer 109)
    check_kit(record) -> [(passed, message)]: a kit tower's form (seoul_towerkit_form.checks) and an INFO line
    segments_cross(a, b, c, d) -> bool: the segments cross at a point inside both (a touch at an end isn't one)
    simple_ccw(poly) -> bool: no two non-adjacent edges cross and the polygon winds counter-clockwise
    check_drum_clear(ctx, sources=None) -> [(passed, message)]: answers 88, 105 and 106: per design tower, no edge of
        its footprint, raft, base ring, foot ring (a kit tower's collar) or terrace ends (a kit tower has none here:
        its ledge's are the terrace module's) reaches more than TOUCH_TOL inside the drum's outer
        line (every point of every edge, seoul_towers_drum_line.entering_edges), the footprint simple and CCW, and an
        INFO line with the least distance of the footprint's edges from the root

Models: one Persistent model per tower (Needle, Gust, SkyGate; parent 0), holding its foundation and, built by
SeoulTowers.luau, its facade chunk models (<key>_Shaft_<n>: glass, facet edges and slab edges; <key>_Detail_<n>:
mullions, spandrels, lit panels and people; at most Facade.detail.chunkCap parts each); one Atomic
model per gallery (GalleryA, GalleryB, GalleryC: s2's entrance keys; parent 0). Model attrs: SeoulNames.Attr's.

The facade (THE FACADE RULE, its count, people and lit panels) is seoul_towers_facade.py's, the galleries
seoul_towers_gallery.py's (s5's heads in them seoul_towers_heads.py's), the shared house values, names and the archive's
towers seoul_towers_values.py's. This module re-exports every name of those three that the towers' modules and tests
read (ST.<name>, or a runpy namespace's keys), so they reach all of them here.

The galleries are archive towers' only: section() builds none for a design tower (answer 88).

The foundations (P:Concrete, structural): seoul_towers_loft.foundation_box (the archive's raft at its size, footprint
and yaw; a design loft's raft on its axes, the archive raft's margin round its base on the three outer sides and
none on the drum side), sunk so its top meets the ground slab's
bottom (foundation_top, a deviation: the gallery floor and the lobby floors sit on it with no coplanar face; the
archive puts its top at the street). Answer 100: section() cuts each raft by the Below owner's slots
(seoul_towers_raft.load_slots: seoul_below.raft_slots(ctx), by tower nameEn), each removing its z0..z1 overlap with the
raft; until seoul_below exports raft_slots every raft builds whole and section() prints one NOTE line.
"""
import inspect
import math
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_stadium_dims as SDIM  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_heads as TH  # noqa: E402,F401  (re-exported: ST.TH)
import seoul_towers_joint as TJ  # noqa: E402
import seoul_towers_locks as TK  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_raft as RF  # noqa: E402
from seoul_towers_joint import joint  # noqa: E402,F401  (re-exported: ST.joint)
import seoul_towers_rows as TR  # noqa: E402
from seoul_towers_loft import box_parts  # noqa: E402,F401  (re-exported: ST.box_parts)
# re-exported for the towers' modules and tests (noqa F401: not all are used here)
from seoul_towers_values import (  # noqa: E402,F401
    ATTR_COMPONENT, ATTR_GROUP, ATTR_PLACEMENT, ATTR_SOURCE,
    BRASS_LINE, BRASS_LINE_D, CHUNK_CAP, CITY, COVE_D, COVE_DROP, COVE_NAMES, COVE_T, CP, DETAIL, DIFFUSER_T,
    FACADE_DIGITS, FACADE_SEED, FIN_BRASS, FIN_CLEAR, FIN_CONCRETE, FIN_FIN, FIN_GLASS, FIN_GLOW, FIN_HOOD, FIN_SLAB,
    FIN_STONE, FLOOR, FRAME_IDS, GLOW_W, GROUP, KIT_GLASS_T, LIGHT_COVE, LOBBY_TOP, MAX_SIZE, MIN_SIZE, MULLION_D,
    MULLION_PITCH, MULLION_W, ROLE_FOUNDATION, ROLE_JAMB, ROLE_LINTEL, ROLE_POST, SEAM_W, SET, TIER, TOWERS,
    kit_scalar, part_col)
from seoul_towers_facade import (  # noqa: E402,F401
    BAY_TIE, HASH_MOD, HASH_MUL, HASH_STRIDE, check_facade,
    check_panels, check_people, corner_margin, depths, envelope, facade_count, facade_detail, facade_sections,
    facade_table, floor_extent, floor_lines, glass_cuts, in_band, inset, is_lit, lit_band, mix, mullions, panel_span,
    person_bays, window_holds, window_spans, ROW_WINDOWS,
    person_grid, person_slots)
from seoul_towers_gallery import (  # noqa: E402,F401
    ARCHIVE_ORIGIN_M, CLEAR_PRIMARY, DRUM_SIDES,
    FIN_BAND_OUT_M, Frame, GALLERY_COMPONENT, GALLERY_GLASS_T, GALLERY_START_M, GUARD_NAMES, HOUSE_ROLE,
    JOINT_STRIP_W, MIN_BAY, ROOF_SLAB_T, SG, SNAP, add_gallery, check_galleries, check_heads, drum_breaks, drum_fill,
    drum_start, drum_u, entry_u, free_runs, free_spans, gallery_brass, gallery_cove, gallery_geometry, gallery_joint,
    gallery_wall, guard_spec, jamb_rects)

MODULES = ("seoul_towers_frame", "seoul_towers_lobby", "seoul_towers_crown",   # the towers' modules, in order
           "seoul_towers_sky", "seoul_towers_lines", "seoul_towers_facade_recess",
           "seoul_towers_roof_seat", "seoul_stadium_wall_line_runs")
SKIP_NOTE = "NOTE %s: iteration 2: built by its v2 module, skipped here: %s"   # archive_towers' line: stem, keys
CLEAR_BANDS = "ClearBands"                                                   # a module's clear bands table key
FACADE_WINDOWS = "FacadeWindows"   # a module's facade windows table key ({towerKey: [window]}, the rule's "Windows")
BANDS_PARAM = "bands"              # a module add()'s parameter taking the clear bands so far ({towerKey: [{z0, z1}]})
NESTED_TABLES = ("Lifts",)   # tables the modules share as {towerKey: {floorKey: row}}, merged a floor at a time
ARCH_DOMAINS = "ArchDomains"                         # the section's show domains: one list, every module's rows
SHOW, SHOW_VENUE, SHOW_RUNS = "Show", "Venue", "Runs"   # SeoulPlan.Towers.Show = {Venue, Runs}: one venue, every run
LIST_TABLES = (ARCH_DOMAINS,)   # list tables the modules share, concatenated in MODULES order
SHOW_TABLES = (SHOW,)           # {Venue, Runs} tables the modules share: one venue, the runs concatenated

# Answer 39 item 2 (the approved landmarks) and the brief's loft tops, quoted for the checks only.
APPROVED_CENTRES = dict(Needle=(2183, -200), Gust=(1458, -619), SkyGate=(1458, 219))
CENTRE_TOL = 1
EXPECTED_TOPS = dict(Needle=3333.3, Gust=3000.0, SkyGate=2333.3)
SKY_GATE_FRAME_TOP = 2671.7
TOP_TOL = 0.5
TOUCH_TOL = 2 * 10 ** -FACADE_DIGITS   # studs: a design base's clearance off the drum against SET, after the centre's
                                       # and every vertex's rounding to the tables' places
DRUM_STEP = FLOOR      # studs: the design envelope is checked against the drum once a house storey up to its top
FOOTPRINT_SOURCE = TL.DESIGN   # footprints() publishes iteration 2 ahead of the build (answers 88-89)
MAX_TWIST_STEP = 5.0   # degrees a section may turn at most (s4's decision): GUST's facets stay near-planar quads
FOOTPRINT_TOWER, FOOTPRINT_GALLERY = "tower", "gallery"   # footprints' parts
CROSS_TOL = 1e-9       # a cross product this near zero is a touch, not a crossing (the simple-polygon check)
FOUNDATION_COMPONENT = "foundation"   # every raft piece's Meta component
KIT = "kit"                           # a record's field: its kit TowerSpec (seoul_towers_kit), None off the kit
KIT_SKIP_NOTE = "NOTE %s: brief 60: built by its kit tower module, skipped here: %s"   # design_towers' line
KIT_COUNTS_NOTE = "INFO seoul_towers: %s built by %s: %d parts %s"                   # a kit tower's build
RAFT_PIECE = "raft_piece"             # the house role of a raft's pieces after its first (answer 100's slots)


# ---------------------------------------------------------------------------------------------------- the towers
def tower_records(ctx, rows=None, sources=None):
    import seoul_towers_kit as KT   # lazily: the kit's values import modules that import this one
    out = []
    for ordinal, (key, letter, ko, en, mass, _, _, _) in enumerate(TOWERS, start=1):
        source = TL.SOURCE[key] if sources is None or key not in sources else sources[key]
        kit = KT.spec(ctx, key) if source == TL.DESIGN else None
        if kit is None:
            centre, rings = TL.loft(ctx, key, source)
        else:
            centre, rings = KT.centre(kit), KT.rings(kit)
        model = 0
        if rows is not None:
            model = rows.model(key, 0, SR.STREAM_PERSISTENT, attrs={
                ATTR_SOURCE: mass, ATTR_GROUP: GROUP, ATTR_COMPONENT: "tower", ATTR_PLACEMENT: key})
        out.append(dict(key=key, letter=letter, nameKo=ko, nameEn=en, sourceId=mass, source=source, centre=centre,
                        sides=len(rings[0][1]), rings=rings, top=rings[-1][0], reach=TL.reach(rings, centre),
                        seed=FACADE_SEED + ordinal, model=model, kit=kit))
    return out


def is_kit(record):
    """The tower is built by its kit tower module (seoul_towers_kit)."""
    return record[KIT] is not None


def design_towers(towers, stem=None):
    """The design towers off the kit (the ones the iteration 2 shell modules build: the lines, the crowns, the foot
    ring, the facade's recesses); given stem, a NOTE names the kit towers it skips."""
    skipped = [t["key"] for t in towers if t["source"] == TL.DESIGN and is_kit(t)]
    if stem is not None and skipped:
        print(KIT_SKIP_NOTE % (stem, ", ".join(skipped)))
    return [t for t in towers if t["source"] == TL.DESIGN and not is_kit(t)]


def facade_view(record):
    """The record the curtain-wall facade reads: the tower's own, or for a kit tower an empty facade (one ring pair up
    to LOBBY_TOP and its top there: no section and no floor line, so the rule and SeoulTowersFacade.luau build
    nothing and count 0)."""
    if not is_kit(record):
        return record
    base = record["rings"][0][1]
    return dict(record, rings=[(record["rings"][0][0], base), (LOBBY_TOP, base)], top=LOBBY_TOP)


def archive_towers(towers, stem=None):
    """The archive towers among towers (the ones the archive modules build); given stem, a NOTE names the design ones
    it skips."""
    skipped = [t["key"] for t in towers if t["source"] != TL.ARCHIVE]
    if stem is not None and skipped:
        print(SKIP_NOTE % (stem, ", ".join(skipped)))
    return [t for t in towers if t["source"] == TL.ARCHIVE]


# ---------------------------------------------------------------------------------------------------- foundations
def foundation_top(ctx):
    return ctx.z(ctx.constants["ground_slab_bottom"])


def foundation_box(ctx, record):
    """The tower's raft ((x, y), (sx, sy, sz), yaw): seoul_towers_loft.foundation_box, or for a kit tower
    kit_foundation_box on its grade and collar outlines."""
    import seoul_towers_kit as KT   # lazily: the kit's values import modules that import this one
    if is_kit(record):
        return TL.kit_foundation_box(ctx, record["key"], KT.grade_outline(record[KIT]), KT.collar_outline(record[KIT]))
    return TL.foundation_box(ctx, record["key"], record["rings"], record["source"])


def add_foundation(ctx, rows, record, fid, ids=None, slots=()):
    """The raft less its slots' openings (seoul_towers_raft.cut): the first piece under the archive's id fid, the rest
    under ids' RAFT_PIECE ids; the first piece's Parts index."""
    raft = foundation_box(ctx, record)
    first = None
    for k, ((x, y, z), (sx, sy, sz), yaw) in enumerate(RF.cut(raft, foundation_top(ctx), slots)):
        m = rows.meta(fid if k == 0 else ids.next(RAFT_PIECE), GROUP, FOUNDATION_COMPONENT, record["key"])
        part = rows.box(x, y, z, sx, sy, sz, yaw, finish=FIN_CONCRETE, meta=m, flags=SR.FLAG_STRUCTURAL,
                        model=record["model"])
        if first is None:
            first = part
    return first


def raft_corners(ctx, record):
    """The foundation raft's four plan corners."""
    (x, y), (sx, sy, _), yaw = foundation_box(ctx, record)
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    return [(x + c * u - s * v, y + s * u + c * v) for u, v in ((-sx / 2, -sy / 2), (sx / 2, -sy / 2),
                                                                (sx / 2, sy / 2), (-sx / 2, sy / 2))]


# ---------------------------------------------------------------------------------------------------- footprints
def footprints(ctx, sources=None):
    import seoul_towers_kit as KT   # lazily: the kit's values import modules that import this one
    import seoul_towers_layout as TLY   # lazily: it imports this module at its top level
    chosen = {key: FOOTPRINT_SOURCE for key in TL.SOURCE}
    chosen.update(sources or {})
    out = []
    for record in tower_records(ctx, sources=chosen):
        if is_kit(record):
            tower = TLY.ccw(TLY.hull(raft_corners(ctx, record) + list(KT.collar_outline(record[KIT]))))
            points = DL.cut_outside(ctx, tower, DL.outer_line(ctx))
            out.append(dict(name=record["nameEn"], part=FOOTPRINT_TOWER, points=TLY.ccw(points)))
            continue
        if record["source"] == TL.DESIGN:
            outline, _ = TJ.foot_ring(ctx, record["rings"][0][1])
            tower = TLY.ccw(TLY.hull(raft_corners(ctx, record) + record["rings"][0][1] + outline))
            points = DL.cut_outside(ctx, tower, DL.outer_line(ctx))
            out.append(dict(name=record["nameEn"], part=FOOTPRINT_TOWER, points=TLY.ccw(points)))
            continue
        plan = TLY.lobby_plan(ctx, record)
        frame, g = plan["frame"], plan["g"]
        u0, u1, half = TLY.canopy_box(plan)
        canopy = [frame.plan(u, v) for u in (u0, u1) for v in (-half, half)]
        tower = TLY.hull(raft_corners(ctx, record) + plan["env"] + canopy)
        gallery = [frame.plan(g["u0"], -g["half"]), frame.plan(g["far"], -g["half"]),
                   frame.plan(g["far"], g["half"]), frame.plan(g["u0"], g["half"])]
        out.append(dict(name=record["nameEn"], part=FOOTPRINT_TOWER, points=TLY.ccw(tower)))
        out.append(dict(name=record["nameEn"], part=FOOTPRINT_GALLERY, points=TLY.ccw(gallery)))
    return out


def reach(ctx, sources=None):
    return {t["nameEn"]: t["reach"] for t in tower_records(ctx, sources=sources)}


# ---------------------------------------------------------------------------------------------------- the section
def load_modules(note=True):
    """The towers' modules that exist, in MODULES order, as runpy namespaces; a missing one prints a NOTE."""
    out = []
    for stem in MODULES:
        path = HERE / (stem + ".py")
        if path.exists():
            out.append((stem, runpy.run_path(str(path), run_name="notmain")))
        elif note:
            print(f"NOTE seoul_towers: {stem}.py not yet written")
    return out


def merge_nested(into, value, stem, key):
    """Merges a module's {towerKey: {floorKey: row}} into the section's; the same tower and floor twice raises."""
    for tkey, floors in value.items():
        have = into.setdefault(tkey, {})
        for fkey, row in floors.items():
            if fkey in have:
                raise ValueError(f"seoul_towers: {stem} returns {key}[{tkey}][{fkey}], which another module gave")
            have[fkey] = row


def merge_show(into, value, stem, key):
    """Merges a module's {Venue, Runs} into the section's: the same venue, its runs after the others'."""
    if SHOW_VENUE in into and into[SHOW_VENUE] != value[SHOW_VENUE]:
        raise ValueError(f"seoul_towers: {stem} returns {key}.{SHOW_VENUE} {value[SHOW_VENUE]}, another module "
                         f"gave {into[SHOW_VENUE]}")
    into[SHOW_VENUE] = value[SHOW_VENUE]
    into.setdefault(SHOW_RUNS, []).extend(value[SHOW_RUNS])


def windows_overlap(a, b):
    """Two facade windows share a facet over overlapping heights (one facade cell, two fillers)."""
    return bool(set(a["facets"]) & set(b["facets"])) and a["z0"] < b["z1"] and b["z0"] < a["z1"]


def merge_windows(windows, owners, stem, tkey, got):
    """A module's windows for one tower into windows[tkey]; one overlapping a window already there raises, naming both
    modules (owners {(towerKey, index): stem}, kept alongside so the windows stay the rule's own records)."""
    have = windows[tkey]
    for w in got:
        for i, old in enumerate(have):
            if windows_overlap(w, old):
                raise ValueError(f"seoul_towers: {stem}'s facade window {w} on {tkey} overlaps "
                                 f"{owners.get((tkey, i), 'another module')}'s {old}: one filler per facade cell")
        owners[(tkey, len(have))] = stem
        have.append(w)


def merge_module(extra, bands, stem, got, windows=None, owners=None):
    """Merges one module's add() output into the section's extra tables, clear bands and facade windows: ClearBands
    joined per tower, FacadeWindows joined per tower into windows ({towerKey: [window]}; a module returning them with
    windows None raises, and a window overlapping one already there, on a shared facet over overlapping heights,
    raises naming both modules: owners {(towerKey, index): stem}, kept across calls when given), NESTED_TABLES a tower
    and floor at a time, LIST_TABLES concatenated, SHOW_TABLES by merge_show; any other key two modules return
    raises."""
    owners = {} if owners is None else owners
    for key, value in got.items():
        if key == CLEAR_BANDS:
            for tkey, tb in value.items():
                bands[tkey].extend(tb)
        elif key == FACADE_WINDOWS:
            if windows is None:
                raise ValueError(f"seoul_towers: {stem} returns {key}, but this merge takes no facade windows")
            for tkey, tw in value.items():
                merge_windows(windows, owners, stem, tkey, tw)
        elif key in NESTED_TABLES:
            merge_nested(extra.setdefault(key, {}), value, stem, key)
        elif key in LIST_TABLES:
            extra.setdefault(key, []).extend(value)
        elif key in SHOW_TABLES:
            merge_show(extra.setdefault(key, {}), value, stem, key)
        elif key in extra:
            raise ValueError(f"seoul_towers: {stem} returns {key}, which another module already gave")
        else:
            extra[key] = value


def section(ctx):
    import seoul_towers_kit as KT   # lazily: the kit's values import modules that import this one
    import seoul_towers_lift as LF  # lazily: it imports this one
    rows = TK.Writer(ctx.rows())   # every part locked, refused at its write (seoul_towers_locks)
    ids = TR.HouseIds()
    towers = tower_records(ctx, rows)
    slots = RF.by_tower(RF.load_slots(ctx) or [], [t["nameEn"] for t in towers])
    galleries = []
    for record, (_, _, _, _, _, fid, gid, gkey) in zip(towers, TOWERS):
        add_foundation(ctx, rows, record, fid, ids, slots[record["nameEn"]])
        if record["source"] == TL.ARCHIVE:     # answer 88: the galleries go for design towers
            galleries.append(add_gallery(ctx, rows, ids, record, gid, gkey))
    extra = {}
    bands = {t["key"]: [] for t in towers}
    windows = {t["key"]: [] for t in towers}
    owners = {}
    for record in towers:
        if is_kit(record):
            got, counts = KT.build(ctx, rows.for_writer(KT.MODULES[record["key"]]), ids, record, record[KIT])
            print(KIT_COUNTS_NOTE % (record["key"], KT.MODULES[record["key"]], sum(counts.values()), counts))
            merge_module(extra, bands, KT.MODULES[record["key"]], got, windows, owners)
    for stem, mod in load_modules():
        add = mod["add"]
        kw = {}
        if BANDS_PARAM in inspect.signature(add).parameters:
            kw[BANDS_PARAM] = {key: [dict(b) for b in got] for key, got in bands.items()}
        merge_module(extra, bands, stem, add(ctx, rows.for_writer(stem), towers, **kw), windows, owners)
    LF.refuse_banks(extra)
    out = rows.tables()
    out.update(extra)
    views = [facade_view(t) for t in towers]
    out["Facade"] = dict(detail=facade_detail(),
                         towers=[facade_table(t, bands[t["key"]], windows[t["key"]]) for t in views])
    out["FacadeCount"] = {t["key"]: facade_count(t, bands[t["key"]], windows[t["key"]])[0] for t in views}
    out["Galleries"] = galleries
    out["Lowest"] = min(c[2] for i in range(1, rows.count() + 1) for c in rows.corners(i))
    return out


# ---------------------------------------------------------------------------------------------------- checks
def check_ids(ctx):
    want = [t[4] for t in TOWERS] + [t[5] for t in TOWERS] + [t[6] for t in TOWERS] + list(FRAME_IDS)
    missing = [i for i in want if i not in ctx.objects]
    return [(len(missing) == 0, f"archive objects present: {len(want) - len(missing)} of {len(want)} {missing}")]


def _level(ctx, t):
    """An archive loft's rings each at one height (a design loft's are by construction)."""
    if t["source"] != TL.ARCHIVE:
        return True
    return all(len({round(ctx.z(v[2]), FACADE_DIGITS) for v in ring}) == 1
               for ring in ctx.objects[t["sourceId"]]["geometry"]["rings_m"])


def expected_top(ctx, t):
    """The brief's top for the tower's loft: EXPECTED_TOPS, or a design spec's top_m (through ctx.z) or top_share of
    it."""
    if t["source"] == TL.ARCHIVE:
        return EXPECTED_TOPS[t["key"]]
    spec = TL.DESIGN_SPECS[t["key"]]
    if spec.get("top_m") is not None:
        return ctx.z(spec["top_m"])
    return EXPECTED_TOPS[t["key"]] * spec.get("top_share", 1.0)


def check_placed(ctx, t):
    """Answer 88: a design tower on its pad's archive bearing (answer 109), its base against the drum's outer line,
    clear of it to the drum's top."""
    root = (ctx.root.x, ctx.root.y)
    ax, ay = TL.pad_centre(ctx, t["key"])
    far = math.hypot(ax - root[0], ay - root[1])
    cx, cy = t["centre"][0] - root[0], t["centre"][1] - root[1]
    off = abs(cx * (ay - root[1]) - cy * (ax - root[0])) / far
    ahead = cx * (ax - root[0]) + cy * (ay - root[1]) > 0
    drum = DL.outer_line(ctx)
    base_gap = DL.clearance(t["rings"][0][1], drum)
    drum_top = ctx.z(SDIM.DRUM_TOP)
    zs = sorted({z for z, _ in t["rings"] if z <= drum_top}
                | {min(drum_top, k * DRUM_STEP) for k in range(int(drum_top // DRUM_STEP) + 2)})
    least = min(DL.clearance(envelope(t, z), drum) for z in zs)
    dist = math.hypot(cx, cy)
    return [(off <= CENTRE_TOL and ahead, f"{t['key']} centre {t['centre']} is {off:.3f} off its pad "
                                         f"{TL.PADS[t['key']]}'s slid bearing from the root (answers 109 and 112)"),
            (abs(base_gap - SET) <= TOUCH_TOL, f"{t['key']} base clears the drum's outer line by {base_gap:.4f} "
                                               f"(SET {SET}, TOUCH_TOL {TOUCH_TOL})"),
            (least >= SET - TOUCH_TOL, f"{t['key']} envelope at least {least:.4f} off the drum's outer line at "
                                       f"{len(zs)} heights to the drum's top z {drum_top:.1f}"),
            (True, f"INFO {t['key']} placed: centre ({t['centre'][0]:.3f}, {t['centre'][1]:.3f}), {dist:.3f} from "
                   f"the root (the archive's {far:.3f})")]


def segments_cross(a, b, c, d):
    """Segments a-b and c-d cross at a point inside both (a touch at an end isn't a crossing)."""
    def side(p, q, r):
        return (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])
    return (side(a, b, c) * side(a, b, d) < -CROSS_TOL) and (side(c, d, a) * side(c, d, b) < -CROSS_TOL)


def simple_ccw(poly):
    """No two non-adjacent edges cross, and the polygon winds counter-clockwise."""
    n = len(poly)
    edges = [(poly[k], poly[(k + 1) % n]) for k in range(n)]
    for i in range(n):
        for j in range(i + 2, n):
            if i == 0 and j == n - 1:
                continue
            if segments_cross(*edges[i], *edges[j]):
                return False
    return TL.area(poly) > 0


def check_drum_clear(ctx, sources=None):
    import seoul_towers_kit as KT   # lazily: the kit's values import modules that import this one
    import seoul_towers_layout as TLY   # lazily: it imports this module at its top level
    chosen = {key: FOOTPRINT_SOURCE for key in TL.SOURCE}
    chosen.update(sources or {})
    drum = DL.outer_line(ctx)
    prints = {f["name"]: f["points"] for f in footprints(ctx, chosen) if f["part"] == FOOTPRINT_TOWER}
    root = (ctx.root.x, ctx.root.y)
    out = []
    for t in tower_records(ctx, sources=chosen):
        if t["source"] != TL.DESIGN:
            continue
        fp = prints[t["nameEn"]]
        if is_kit(t):   # its ledge's ends are the terrace module's (the joint names none)
            ring, ends = list(KT.collar_outline(t[KIT])), []
        else:
            ring, ends = TJ.foot_ring(ctx, t["rings"][0][1])
        parts = dict(footprint=fp, raft=raft_corners(ctx, t), base=t["rings"][0][1], ring=ring)
        bad = {name: DL.entering_edges(poly, drum, TOUCH_TOL) for name, poly in parts.items()}
        bad["terrace ends"] = [k for k, e in enumerate(ends)
                               if DL.entering_edges([e[TJ.E_INNER], e[TJ.E_OUTER]], drum, TOUCH_TOL, closed=False)]
        bad = {name: ks for name, ks in bad.items() if ks}
        least = min(TLY.seg_dist(root, fp[k], fp[(k + 1) % len(fp)]) for k in range(len(fp)))
        out += [(not bad, f"{t['nameEn']} clear of the drum's outer line (TOUCH_TOL {TOUCH_TOL}): edges reaching in "
                          f"{bad}"),
                (simple_ccw(fp), f"{t['nameEn']} footprint: {len(fp)} points, simple and CCW"),
                (True, f"INFO {t['nameEn']} footprint edges at least {least:.3f} from the root")]
    return out


def check_loft(ctx, t):
    sides = {len(pts) for _, pts in t["rings"]}
    zs = [z for z, _ in t["rings"]]
    rising = all(b > a for a, b in zip(zs, zs[1:]))
    bad = [i for i, (_, pts) in enumerate(t["rings"]) if not TL.convex_ccw(pts)]
    twist = max(TL.ring_twists(t["rings"]))
    want = expected_top(ctx, t)
    out = [(len(sides) == 1 and _level(ctx, t) and rising and abs(t["top"] - want) <= TOP_TOL,
            f"{t['key']} loft ({t['source']}): {len(zs)} rings of {sorted(sides)} sides, level and rising, top "
            f"{t['top']} (brief {want:.1f})"),
           (len(bad) == 0, f"{t['key']} loft: every ring strictly convex and CCW ({len(bad)} not: {bad[:5]})"),
           (twist <= MAX_TWIST_STEP, f"{t['key']} loft: the most a section turns is {twist:.2f} degrees "
                                     f"(MAX_TWIST_STEP {MAX_TWIST_STEP})")]
    if t["source"] == TL.ARCHIVE:
        cx, cy = APPROVED_CENTRES[t["key"]]
        d = math.hypot(t["centre"][0] - cx, t["centre"][1] - cy)
        out.append((d <= CENTRE_TOL, f"{t['key']} centre {t['centre']} is {d:.2f} from answer 39's ({cx}, {cy})"))
    else:
        out += check_placed(ctx, t)
    base = t["rings"][0][1]
    out.append((True, f"INFO {t['key']} loft: source {t['source']}, base plan x {min(p[0] for p in base):.1f} to "
                      f"{max(p[0] for p in base):.1f}, y {min(p[1] for p in base):.1f} to "
                      f"{max(p[1] for p in base):.1f}, reach {t['reach']:.1f}, {len(zs) - 1} sections"))
    return out


def check_kit(t):
    """A kit tower's form (seoul_towerkit_form.checks) and an INFO line, in place of its loft's checks."""
    import seoul_towers_kit as KT   # lazily: the kit's values import modules that import this one
    import seoul_towerkit_form as KF   # lazily, as seoul_towers_kit
    out = [(ok, f"{t['key']} kit form: {message}") for ok, message in KF.checks(t[KIT].form)]
    cx, cy = t["centre"]
    return out + [(True, f"INFO {t['key']} kit form ({KT.MODULES[t['key']]}): {len(t[KIT].form.blocks)} blocks to "
                         f"z {t[KIT].form.top:.1f}, centre ({cx:.3f}, {cy:.3f}), reach {t['reach']:.1f}")]


def check_lofts(ctx, towers):
    out = []
    for t in towers:
        out += check_kit(t) if is_kit(t) else check_loft(ctx, t)
    lintel = ctx.objects[FRAME_IDS[2]]["geometry"]
    top = ctx.z(lintel["center"][2] + lintel["size"][2] / 2)
    out.append((abs(top - SKY_GATE_FRAME_TOP) <= TOP_TOL,
                f"SkyGate's frame top {top:.1f} (brief {SKY_GATE_FRAME_TOP})"))
    return out


def check_rafts(ctx, tables, towers):
    """Answer 100: each raft in the tables is its foundation box less its slots' openings (seoul_towers_raft.check);
    the whole raft when seoul_below's slots aren't available."""
    slots = RF.by_tower(RF.load_slots(ctx, note=None) or [], [t["nameEn"] for t in towers])
    reader = SR.reader(tables)
    cols = [part_col(c) for c in ("cx", "cy", "cz", "sx", "sy", "sz", "yaw")]
    pieces = {t["key"]: [] for t in towers}
    for i in range(1, reader.count() + 1):
        row = reader.part(i)
        if row[part_col("meta")] == 0:
            continue
        m = reader.meta(row[part_col("meta")])
        if m["component"] == FOUNDATION_COMPONENT and m["placement"] in pieces:
            x, y, z, sx, sy, sz, yaw = (row[c] for c in cols)
            pieces[m["placement"]].append(((x, y, z), (sx, sy, sz), yaw))
    out = []
    for t in towers:
        raft = foundation_box(ctx, t)
        out += RF.check(raft, foundation_top(ctx), slots[t["nameEn"]], pieces[t["key"]], t["nameEn"])
    return out


def check_rows(tables):
    parts = tables.get(SR.KEY_PARTS, [])
    n_meta, n_models = len(tables.get(SR.KEY_META, [])), len(tables.get(SR.KEY_MODELS, []))
    sizes = [part_col("sx"), part_col("sy"), part_col("sz")]
    big = [i + 1 for i, r in enumerate(parts) if any(not MIN_SIZE <= r[c] <= MAX_SIZE for c in sizes)]
    bad_ref = [i + 1 for i, r in enumerate(parts)
               if not 1 <= r[part_col("meta")] <= n_meta or not 0 <= r[part_col("model")] <= n_models]
    per_model = {}
    for r in parts:
        per_model[r[part_col("model")]] = per_model.get(r[part_col("model")], 0) + 1
    full = {m: c for m, c in per_model.items() if c > CHUNK_CAP}
    return [(len(big) == 0, f"part sizes in [{MIN_SIZE}, {MAX_SIZE}]: {len(big)} outside"),
            (len(bad_ref) == 0, f"every part has a valid meta and model: {len(bad_ref)} without"),
            (len(full) == 0, f"models within {CHUNK_CAP} parts: {len(full)} over {full}")]


def client(ctx, tables):
    """The module docstring's client."""
    return {ARCH_DOMAINS: tables.get(ARCH_DOMAINS, [])}


def checks(ctx, tables):
    towers = tower_records(ctx)
    out = check_ids(ctx) + check_lofts(ctx, towers) + check_drum_clear(ctx) + check_rafts(ctx, tables, towers)
    out += check_rows(tables)
    out += check_galleries(ctx, tables, towers)
    views = [facade_view(t) for t in towers]
    out += check_facade(views, tables) + check_people(views, tables) + check_panels(views, tables)
    for stem, mod in load_modules(note=False):
        if "checks" in mod:
            out += list(mod["checks"](ctx, tables))
        else:
            out.append((False, f"{stem} has no checks(ctx, tables)"))
    import seoul_towers_venue_checks as TV   # lazily: it imports this module at its top level
    import seoul_towers_stadium_checks as TSC   # lazily: it reads the roof, which reads the towers
    return out + TV.checks(ctx, tables, towers) + TSC.lines(ctx, tables, towers)

