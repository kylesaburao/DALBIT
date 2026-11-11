#!/usr/bin/env python3
"""The Seoul 2100 development's plan core (brief 42, answer 39): the source of truth for Workspace.DalbitSeoul.

Usage, from the repo root:
    python3 studio/context/seoul_plan.py            prints every check and writes SeoulPlan.luau, its section
                                                    modules and SeoulShowPlan.luau ("Outputs" below)
    python3 studio/context/seoul_plan.py --check    prints every check and writes nothing
Exit status 1 on any FAIL. A GATED line (the fall limit) and an INFO line never fail the run.

It reads the archive (data only, never its code): docs/detail-notes/seoul/archive/geometry/chunks/*.ndjson (every
object: id, name, parent_group, role, kind, material, geometry, tags, physical, metadata) and scene.json's `constants`.
GROUND_Z and M_PER_STUD come from context_plan.py. The one placement value here is ROOT_XY, the DJ platform's centre on
the plan; nothing else carries world coordinates.

Frames. Archive: metres, x east, y north, z up, origin at the audience floor's centre at grade, angles in degrees
counter-clockwise from +x. Plan: studs, x east, y north (as ContextPlan), z in studs above the street (the street is 0,
as DistrictPlan's levels; world height = Root.z + z, Root.z = GROUND_Z). The archive's south faces the city (plan west):
plan (x, y) = (ROOT x + y_m / M_PER_STUD, ROOT y - x_m / M_PER_STUD), a pure rotation, so plan angle = archive angle - 90.

Sections. Each of SECTIONS (seoul_site, seoul_stadium, seoul_production, seoul_towers, seoul_below, seoul_roof, beside
this file) is loaded with runpy when its file exists; a missing one prints "not yet written" and its table is empty; an
error inside a present one raises. They run in that fixed order, so a later section's section() may read an earlier
one's tables (ctx.section); every checks() and client() runs after all the sections, so a check sees every section's
tables in ctx.tables. A section script exposes:
    section(ctx) -> dict            its plan table, in plan studs (SeoulPlan.<Key>)
    checks(ctx, tables) -> list     of (passed, message), printed after the core's
    check_jobs(ctx, tables) -> list optional: checks() as independent callables returning such lists, whose results
                                    joined in order are checks()'s; each runs in a process of its own forked from the
                                    state after the last section, so none may read what another writes
    client(ctx, tables) -> dict     optional: its client-readable table (fixtures, zones, spots), SeoulShowPlan.<Key>
    plate_openings(ctx) -> list     optional: rects {x0, y0, x1, y1} the district's ground plate leaves open for it
                                    (wells, the truck ramp), from the archive alone: it never calls ctx.district() or
                                    ctx.section(), since district_interface runs it while district_plan.py is loading
    footprints(ctx) -> list         optional: {name, part, points} per plan polygon of what it stands on or cuts the
                                    ground with: points a simple (non-self-intersecting) CCW polygon in plan studs,
                                    convex or not (a tower clipped to the drum's line is concave along its arc); name
                                    one of TOWER_NAMES' values for a tower's parts; part PART_TOWER (a tower's ground
                                    footprint, the default when absent) or PART_GALLERY (a podium gallery: the site
                                    walks beside it), which matters only under a tower's name. Callable without
                                    section(), under plate_openings' rule (never ctx.district() or ctx.section())
    COMPACT_KEEP                    optional: a tuple of Meta components the part compaction never removes or joins
    luau_types(ctx) -> dict         optional, called after its section(): {key: Luau type text} for top-level keys of its
                                    table that luau-lsp can't type from the literal alone (a list whose records hold
                                    maps with different keys): its section module exports `type <key> = <text>` and
                                    writes that table through a local annotated with it (typed_tables), so the literal
                                    is checked against the type rather than unified element by element. A key must
                                    name a non-paged entry of its table and be a plain Luau name, as must its local
A section table may carry `Lowest` (LOWEST_KEY): its lowest built z, studs above the street; the core compares the
lowest of them with context_plan's FALL_Z. Large tables are flat rows of numbers, a string column written as an index
into a names list (SkyCeilingPlan's ROLES), so luau-lsp's type inference stays inside its complexity limit.

The ctx a section receives:
    ctx.objects               archive id -> object (dicts as in the ndjson)
    ctx.role(role)            the objects of a role, sorted by id
    ctx.group(group)          the objects of a parent_group, sorted by id
    ctx.constants             scene.json's constants (radii, angles, heights in metres and degrees)
    ctx.xy(x_m, y_m)          archive metres -> plan studs (x, y)
    ctx.z(m)                  archive height -> studs above the street
    ctx.studs(m)              a length in metres -> studs
    ctx.yaw(deg)              an archive angle -> a plan yaw in degrees, CCW from plan +x (Kit.yaw, Kit.boxAt), in
                              (-180, 180]
    ctx.outline(obj)          plan points (x, y) sampling the object's footprint: a box's turned corners; a cylinder's,
                              annulus's, arc wall's or sector's rims over its sweep (RIM_SAMPLES a full turn); a beam's,
                              polyline's or point's points; every ring point of a loft
    ctx.bounds(obj)           (x0, y0, x1, y1) of its outline
    ctx.beam(obj)             ((x0, y0, z0), (x1, y1, z1), w, h): a beam's plan ends (z above the street) and its
                              section's width and height, all in studs
    ctx.box(obj)              ((x, y, z), (sx, sy, sz), yaw): a box's plan centre, its size in studs (sx along the box's
                              own x, sy its own y, sz vertical) and its plan yaw, for Kit.boxAt
    ctx.rows()                a new seoul_rows.RowWriter: the shared part-row writer (docs/detail-notes/seoul/rows.md);
                              a section emits its geometry through it and returns its tables() in its own table
    ctx.section(key)          the table of a section already run ("Site", "Stadium", ...); ctx.tables holds them all
    ctx.plate_openings()      every section's plate_openings(ctx) in SECTIONS order (rects {x0, y0, x1, y1, name}),
                              gathered once per ctx; seoul_site reads s5's truck ramp from it
    ctx.footprints()          every section's footprints(ctx) in SECTIONS order (dicts {name, part, points}), gathered
                              once per ctx. While seoul_towers.py defines none (or is absent) the towers' are the
                              archive's (archive_footprints): per tower (TOWER_NAMES, A, B, C) its tower_foundation
                              outline as PART_TOWER (with its tower_mass loft's points hulled in where any lies
                              outside it) and its podium_gallery outline as PART_GALLERY; ctx.footprint_source() is
                              then ARCHIVE_SOURCE and the run prints a NOTE line
    ctx.tower_footprint(id)   the polygons of the tower with archive id (A, B, C) among ctx.footprints(), every part
    side_tower(ctx, side)     (a module function) the archive id of the tower standing on a side of the stadium, found
                              by position, never by name (answer 109): SIDE_EAST, SIDE_SOUTH or SIDE_NORTH
    tower_centre(ctx, id)     (a module function) the area centroid of the tower's PART_TOWER footprints: what
                              side_tower compares and, with seoul_towers' footprints, the tower's Root.landmarks point
    ctx.ground_objects()      the archive's objects but the towers' (foundations, galleries, masses), in id order:
                              with ctx.footprints(), what stands on the ground
    ctx.district()            district_plan.py's namespace (its STREETS, ST, roadways(), SITE_PROFILE and the rest),
                              loaded once per ctx; check 3 reads it too
    ctx.root                  Root(x, y, z): the DJ platform's centre and the street's world height (GROUND_Z)
    ctx.M_PER_STUD, ctx.GROUND_Z
    ctx.FP_NAME, ctx.FP_PART, ctx.FP_POINTS, ctx.PART_TOWER, ctx.PART_GALLERY, ctx.TOWER_NAMES   the footprint
                              protocol's names (this module's constants of the same names)
Points are tuples of floats. Tables reach Luau rounded to DIGITS places.

The district's side. district_interface(profile) (no side effects, cached per profile) gives district_plan.py the
Site's district-facing values (seoul_site.district(ctx, profile): Boulevard, ServiceRoad, Yard, PlateCuts),
PlateOpenings (ctx.plate_openings()) and Footprints (ctx.footprints()). It runs only load_archive, Ctx,
seoul_site.district and the plate_openings and footprints functions, never a section's section() or check 3, so
district_plan.py, which calls it while it builds its STREETS, never loads itself back: this module loads
district_plan.py only at a run (ctx.district()), never at its top level, so the chain ends there, and both run on their
own.

The part compaction (brief 43): after every check and client, each section's tables pass once through
seoul_plan_compact.compact_sections (seoul_rows_compact: duplicate and hidden rows removed, touching boxes joined, every
Parts index remapped), which logs one "INFO compact" line per section; the outputs hold the compacted tables, the
checks the rows as the generators wrote them.

Outputs, never hand-edited: studio/context/SeoulPlan.luau (ServerStorage.DalbitContext.SeoulPlan: Root and one
table per section), each non-empty section's module SeoulPlan<Section>.luau beside it (with numbered page modules when
it would pass MODULE_CAP bytes), and studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau (the clients'
part).
seoul_plan_luau.py, the Luau writer beside this file, writes them from this run's tables (its docstring gives the
modules, the paging, the typed tables and SeoulShowPlan's type); this module passes it the section keys in SECTIONS
order and each section's luau_types by key (ctx.luau_types, checked by section_types), and re-exports the writer's
names other scripts read from here (normalise, lua_string, DIGITS, MODULE_CAP, MODULE_EXT, PLAN_MODULE, PLAN_OUT,
SHOW_OUT, SHOW_ROOT_FIELDS, SHOW_PLAN_MODULE, SHOW_PLAN_TYPE, SHOW_PLAN_LOCAL).
studio/context/tests/seoul_plan_check.py checks that the committed files are what this script writes now.

The hold (studio/gates/hold.py, docs/BUILDER.md "Heavy runs" item 3): while one exists, a run from the command line,
--check included (both generate in full), prints one REFUSED line and exits hold.HOLD_EXIT unless the environment's
hold.SEOUL_REGEN_ENV is the hold's regeneration tag (hold.regen_refusal); a hold file that can't be read refuses too.
Loading this module and calling generate() (seoul_plan_check.py, the section suites) never reads the hold.
"""
import collections
import copy
import functools
import json
import math
import os
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))
import seoul_memo as MEMO  # noqa: E402 (the per-process memo district_interface shares across runpy loads)
import seoul_fork as FORK  # noqa: E402 (the sections' checks, each in a forked process)
CP = runpy.run_path(str(HERE / "context_plan.py"), run_name="notmain")
GROUND_Z = CP["GROUND_Z"]
M_PER_STUD = CP["M_PER_STUD"]

# The root (answer 39 item 1): the DJ platform's centre on the plan, on Dalbit-daero's centre line. The one placement
# value in this file.
ROOT_XY = (1700, -200)

ROWS = runpy.run_path(str(HERE / "seoul_rows.py"), run_name="notmain")   # the shared part-row writer
GEOM = runpy.run_path(str(HERE / "seoul_landscape_geom.py"), run_name="notmain")   # plan polygons (pure)
ARCHIVE = REPO / "docs" / "detail-notes" / "seoul" / "archive" / "geometry"
CHUNKS = ARCHIVE / "chunks"
CHUNK_GLOB = "*.ndjson"
SCENE = ARCHIVE / "scene.json"
SCENE_INDEX = ARCHIVE / "scene_index.json"

# The Luau writer (seoul_plan_luau.py), which writes the generated modules from this run's tables; the writer's names
# that other scripts read from the core are re-exported here.
LUAU = runpy.run_path(str(HERE / "seoul_plan_luau.py"), run_name="notmain")
normalise, lua_string, lua_key = LUAU["normalise"], LUAU["lua_string"], LUAU["lua_key"]   # lua_key: tests write Luau keys
DIGITS, MODULE_CAP = LUAU["DIGITS"], LUAU["MODULE_CAP"]
MODULE_EXT, PLAN_MODULE, PLAN_OUT = LUAU["MODULE_EXT"], LUAU["PLAN_MODULE"], LUAU["PLAN_OUT"]
SHOW_PLAN_MODULE, SHOW_OUT, SHOW_ROOT_FIELDS = LUAU["SHOW_PLAN_MODULE"], LUAU["SHOW_OUT"], LUAU["SHOW_ROOT_FIELDS"]
SHOW_PLAN_TYPE, SHOW_PLAN_LOCAL = LUAU["SHOW_PLAN_TYPE"], LUAU["SHOW_PLAN_LOCAL"]

# The sections in build order: (SeoulPlan key, script stem). The order is fixed: a section may read the tables of the
# ones before it. The keys are SeoulNames.Plan's.
SITE_KEY = "Site"
SECTIONS = (
    (SITE_KEY, "seoul_site"),
    ("Stadium", "seoul_stadium"),
    ("Production", "seoul_production"),
    ("Towers", "seoul_towers"),
    ("Below", "seoul_below"),
    ("Roof", "seoul_roof"),
)
DISTRICT_PLAN = HERE / "district_plan.py"
DISTRICT_FN = "district"               # seoul_site's district-facing function
OPENINGS_FN = "plate_openings"         # a section's optional ground plate openings
TYPES_FN = "luau_types"                # a section's optional typed tables (typed_tables)
CHECK_JOBS_FN = "check_jobs"           # a section's optional checks() as independent jobs
COMPACT_KEEP = "COMPACT_KEEP"          # a section's optional Meta components the part compaction never removes or joins
OPENINGS_KEY = "PlateOpenings"
# The footprints protocol (the module docstring): a section's function, its entries' keys and parts, the tower names by
# archive id (scene.json super_towers; s4's names), and where the towers' footprints come from.
FOOTPRINTS_FN = "footprints"
FOOTPRINTS_KEY = "Footprints"          # district_interface's key of ctx.footprints()
FP_NAME, FP_PART, FP_POINTS = "name", "part", "points"
PART_TOWER, PART_GALLERY = "tower", "gallery"
FP_PARTS = (PART_TOWER, PART_GALLERY)
TOWER_NAMES = {"A": "NEEDLE", "B": "GUST", "C": "SKY GATE"}
TOWERS_STEM = "seoul_towers"
TOWERS_SOURCE, ARCHIVE_SOURCE = TOWERS_STEM, "archive"
FOUNDATION_ROLE = "tower_foundation"
GALLERY_ROLE = "podium_gallery"
TOWER_META = "tower"                   # a foundation's metadata key: its tower's archive id
LOWEST_KEY = "Lowest"

# parts per chunk model, at most (the brief's "about 1,000"); SeoulBuild.swap's limit is this plus Kit.SeoulSwap.overCap
CHUNK = 1000
RIM_SAMPLES = 72      # outline samples per full turn of a round footprint
FULL_TURN = 360.0
HALF_TURN = 180.0
PLAN_FROM_ARCHIVE = -90.0   # plan angle = archive angle + this (the archive's south faces plan west)

# The grand entrance's landmark: the drum's facade column on the south axis, where the entrance's centre line meets
# the facade (answer 39 item 2's "grand entrance (4th)").
ENTRANCE_ID = "stadium.perimeter_column.017"
# The supertowers' archive ids (scene.json constants super_towers) and their landmark names in Root.landmarks.
TOWER_LANDMARKS = (("B", "gust"), ("C", "skyGate"), ("A", "needle"))
ENTRANCE_LANDMARK = "entrance"
DJ_COUNTER_ROLE = "dj_counter"
TOWER_MASS_ROLE = "tower_mass_"
# The towers' sides of the stadium (side_tower): found by where each footprint stands, so no derivation names a tower
# for its side (answer 109).
SIDE_EAST, SIDE_SOUTH, SIDE_NORTH = "east", "south", "north"

# The record answer 39 approved (the user, "Approve as written") for the archive's extents, reproduced by check 3 within
# APPROVED_TOLERANCE while the footprints stay inside the archive's span, and compared on INFO lines once they pass it
# (check 3's rules then decide). These are the approved figures, not inputs: each is measured afresh.
APPROVED_LANDMARKS = dict(entrance=(1455, -200), gust=(1458, -619), skyGate=(1458, 219), needle=(2183, -200))
APPROVED_SPAN = (1335, -742, 2273, 342)
APPROVED_CLEARANCE = dict(bamboo=199, jade=433, plate=143, district=319, taxi=337)
LANDMARK_TOLERANCE = 1
APPROVED_TOLERANCE = 2
BAMBOO_PRISM = "ESE-mid"     # context_plan TOWERS names
JADE_PAGODA = "E"
EAST_TAXI = "east"           # context_plan TAXI_ROUTES name

Root = collections.namedtuple("Root", "x y z")


# ---------------------------------------------------------------------------------------------------- the archive
def load_archive():
    """(objects by id in id order, constants, scene_index) from the archive's data files."""
    objects = {}
    for path in sorted(CHUNKS.glob(CHUNK_GLOB)):
        with open(path, encoding="utf-8") as f:
            for line in f:
                if line.strip():
                    o = json.loads(line)
                    if o["id"] in objects:
                        raise ValueError(f"seoul_plan: archive id {o['id']} appears twice")
                    objects[o["id"]] = o
    with open(SCENE, encoding="utf-8") as f:
        constants = json.load(f)["constants"]
    with open(SCENE_INDEX, encoding="utf-8") as f:
        index = json.load(f)
    return dict(sorted(objects.items())), constants, index


# ---------------------------------------------------------------------------------------------------- the ctx
class Ctx:
    """What a section script receives (the module docstring lists the API)."""

    FP_NAME, FP_PART, FP_POINTS = FP_NAME, FP_PART, FP_POINTS
    PART_TOWER, PART_GALLERY = PART_TOWER, PART_GALLERY
    TOWER_NAMES = TOWER_NAMES

    def __init__(self, objects, constants):
        self.objects = objects
        self.constants = constants
        self.root = Root(float(ROOT_XY[0]), float(ROOT_XY[1]), GROUND_Z)
        self.M_PER_STUD = M_PER_STUD
        self.GROUND_Z = GROUND_Z
        self.tables = {}
        self.luau_types = {}                  # section key -> its luau_types(ctx), for the writer
        self.compact_keep = {}                # section key -> its COMPACT_KEEP, for the part compaction
        self._district = None
        self._openings = None
        self._footprints = None
        self._footprint_source = None
        self._modules = {}
        self._roles = collections.defaultdict(list)
        self._groups = collections.defaultdict(list)
        for o in objects.values():
            self._roles[o["role"]].append(o)
            self._groups[o["parent_group"]].append(o)

    def role(self, role):
        return list(self._roles.get(role, ()))

    def group(self, group):
        return list(self._groups.get(group, ()))

    def rows(self):
        return ROWS["RowWriter"]()

    def district(self):
        if self._district is None:
            self._district = runpy.run_path(str(DISTRICT_PLAN), run_name="notmain")
        return self._district

    def _module(self, stem):
        """A section's namespace (None when its file doesn't exist), loaded once for the protocol's functions."""
        if stem not in self._modules:
            self._modules[stem] = load_section(stem, lambda _: None)
        return self._modules[stem]

    def plate_openings(self):
        if self._openings is None:
            self._openings = []
            for _, stem in SECTIONS:
                mod = self._module(stem)
                if mod is not None and OPENINGS_FN in mod:
                    self._openings += [dict(o) for o in mod[OPENINGS_FN](self)]
        return [dict(o) for o in self._openings]

    def footprints(self):
        if self._footprints is None:
            found, source = [], ARCHIVE_SOURCE
            for _, stem in SECTIONS:
                mod = self._module(stem)
                if mod is not None and FOOTPRINTS_FN in mod:
                    found += [footprint_entry(f, stem) for f in mod[FOOTPRINTS_FN](self)]
                    source = TOWERS_SOURCE if stem == TOWERS_STEM else source
            if source == ARCHIVE_SOURCE:
                found += archive_footprints(self)
            self._footprints, self._footprint_source = found, source
        return copy.deepcopy(self._footprints)

    def footprint_source(self):
        self.footprints()
        return self._footprint_source

    def ground_objects(self):
        return [o for o in self.objects.values() if not is_tower_object(o)]

    def tower_footprint(self, tower_id):
        name = TOWER_NAMES[tower_id]
        polys = [f[FP_POINTS] for f in self.footprints() if f[FP_NAME] == name]
        if not polys:
            raise KeyError(f"seoul_plan: no footprint is named {name} (tower {tower_id}); "
                           f"{self.footprint_source()} gives {sorted({f[FP_NAME] for f in self.footprints()})}")
        return polys

    def section(self, key):
        if key not in self.tables:
            raise KeyError(f"seoul_plan: section {key} has not run yet (the order is {[k for k, _ in SECTIONS]})")
        return self.tables[key]

    def studs(self, m):
        return m / M_PER_STUD

    def z(self, m):
        return m / M_PER_STUD

    def xy(self, x_m, y_m):
        return (self.root.x + y_m / M_PER_STUD, self.root.y - x_m / M_PER_STUD)

    def yaw(self, deg):
        a = math.fmod(deg + PLAN_FROM_ARCHIVE, FULL_TURN)
        if a <= -HALF_TURN:
            a += FULL_TURN
        elif a > HALF_TURN:
            a -= FULL_TURN
        return a + 0.0

    def _rim(self, centre, r, start, sweep):
        n = max(2, math.ceil(RIM_SAMPLES * abs(sweep) / FULL_TURN) + 1)
        out = []
        for i in range(n):
            a = math.radians(start + sweep * i / (n - 1))
            out.append(self.xy(centre[0] + r * math.cos(a), centre[1] + r * math.sin(a)))
        return out

    def outline(self, obj):
        g, kind = obj["geometry"], obj["kind"]
        if kind == "box":
            (cx, cy, _), (sx, sy, _) = g["center"], g["size"]
            r = math.radians(g.get("rotation_z_deg", 0))
            c, s = math.cos(r), math.sin(r)
            return [self.xy(cx + a * sx / 2 * c - b * sy / 2 * s, cy + a * sx / 2 * s + b * sy / 2 * c)
                    for a, b in ((1, 1), (1, -1), (-1, -1), (-1, 1))]
        if kind == "cylinder":
            return self._rim(g["center_xy"], g["radius_m"], 0, FULL_TURN)
        if kind == "annulus":
            return self._rim(g["center_xy"], g["outer_radius_m"], 0, FULL_TURN)
        if kind == "arc_wall":
            c, r, t = g["center_xy"], g["centerline_radius_m"], g["thickness_m"] / 2
            return self._rim(c, r + t, g["start_deg"], g["sweep_deg"]) + self._rim(c, r - t, g["start_deg"], g["sweep_deg"])
        if kind == "annular_sector":
            c = g["center_xy"]
            return (self._rim(c, g["outer_radius_m"], g["start_deg"], g["sweep_deg"])
                    + self._rim(c, g["inner_radius_m"], g["start_deg"], g["sweep_deg"]))
        if kind == "beam":
            return [self.xy(*g["start"][:2]), self.xy(*g["end"][:2])]
        if kind == "polyline":
            return [self.xy(*p[:2]) for p in g["points_m"]]
        if kind == "point":
            return [self.xy(*g["position_m"][:2])]
        if kind == "loft":
            return [self.xy(*p[:2]) for ring in g["rings_m"] for p in ring]
        raise ValueError(f"seoul_plan: {obj['id']} has kind {kind}, which ctx.outline doesn't know")

    def bounds(self, obj):
        pts = self.outline(obj)
        return (min(p[0] for p in pts), min(p[1] for p in pts), max(p[0] for p in pts), max(p[1] for p in pts))

    def beam(self, obj):
        g = obj["geometry"]
        ends = tuple((*self.xy(p[0], p[1]), self.z(p[2])) for p in (g["start"], g["end"]))
        return ends[0], ends[1], self.studs(g["section_width_m"]), self.studs(g["section_height_m"])

    def box(self, obj):
        g = obj["geometry"]
        (cx, cy, cz), (sx, sy, sz) = g["center"], g["size"]
        return ((*self.xy(cx, cy), self.z(cz)), (self.studs(sx), self.studs(sy), self.studs(sz)),
                self.yaw(g.get("rotation_z_deg", 0)))


# ---------------------------------------------------------------------------------------------------- footprints
def footprint_entry(f, stem):
    """A section's footprint as {name, part, points}, checked: a name, a part of FP_PARTS (PART_TOWER when absent),
    three or more points forming a simple CCW polygon (no edge meeting another but its neighbours at their shared
    vertex; convex or not)."""
    name, part, pts = f.get(FP_NAME), f.get(FP_PART, PART_TOWER), f.get(FP_POINTS)
    ok = (isinstance(name, str) and part in FP_PARTS and isinstance(pts, (list, tuple)) and len(pts) >= 3
          and all(len(q) == 2 and all(isinstance(v, (int, float)) and math.isfinite(v) for v in q) for q in pts))
    if not ok:
        raise ValueError(f"seoul_plan: {stem}.{FOOTPRINTS_FN} gave {f!r}: an entry is {{{FP_NAME}: str, "
                         f"{FP_PART}: one of {FP_PARTS}, {FP_POINTS}: three or more (x, y)}}")
    points = [(float(x), float(y)) for x, y in pts]
    if not GEOM["is_simple"](points) or GEOM["ccw"](points) != points:
        raise ValueError(f"seoul_plan: {stem}.{FOOTPRINTS_FN} gave {name}'s {part} as {points}: not a simple CCW "
                         "polygon (it crosses itself, has no area or winds clockwise)")
    return {FP_NAME: name, FP_PART: part, FP_POINTS: points}


def is_tower_object(obj):
    """Whether an archive object is one of the towers' (a foundation, gallery or mass), which ctx.footprints() stands
    for."""
    return obj["role"] in (FOUNDATION_ROLE, GALLERY_ROLE) or obj["role"].startswith(TOWER_MASS_ROLE)


def archive_footprints(ctx):
    """The towers' footprints from the archive (ctx.footprints' fallback), per tower in TOWER_NAMES order: its
    foundation's outline as PART_TOWER (hulled with its mass loft where any of the loft lies outside it), then the
    gallery nearest the foundation as PART_GALLERY."""
    centre = {o["metadata"][TOWER_META]: GEOM["poly_center"](ctx.outline(o)) for o in ctx.role(FOUNDATION_ROLE)}
    out = []
    for tid, name in TOWER_NAMES.items():
        base = ctx.outline(next(o for o in ctx.role(FOUNDATION_ROLE) if o["metadata"][TOWER_META] == tid))
        mass = [p for o in ctx.role(TOWER_MASS_ROLE + tid) for p in ctx.outline(o)]
        if not all(GEOM["in_poly"](p, base) for p in mass):
            base = GEOM["ccw"](GEOM["convex_hull"](base + mass))
        out.append({FP_NAME: name, FP_PART: PART_TOWER, FP_POINTS: base})
        for g in ctx.role(GALLERY_ROLE):
            mid = GEOM["poly_center"](ctx.outline(g))
            if min(centre, key=lambda t, mid=mid: math.dist(centre[t], mid)) == tid:
                out.append({FP_NAME: name, FP_PART: PART_GALLERY, FP_POINTS: ctx.outline(g)})
    return out


def footprint_points(ctx):
    return [p for f in ctx.footprints() for p in f[FP_POINTS]]


def ground_points(ctx):
    """The development's outline for checks 3 and 4: every archive object's but the towers', and the footprints'."""
    return [p for o in ctx.ground_objects() for p in ctx.outline(o)] + footprint_points(ctx)


# ---------------------------------------------------------------------------------------------------- Root
def development_points(ctx):
    return [p for o in ctx.objects.values() for p in ctx.outline(o)]


def span(points):
    return (min(p[0] for p in points), min(p[1] for p in points), max(p[0] for p in points), max(p[1] for p in points))


def tower_point(ctx, tower_id):
    t = next(t for t in ctx.constants["super_towers"] if t["id"] == tower_id)
    a = math.radians(t["angle_deg"])
    return ctx.xy(t["radius_m"] * math.cos(a), t["radius_m"] * math.sin(a))


def tower_centre(ctx, tower_id):
    """The area centroid of the PART_TOWER footprints named for the tower with archive id tower_id (A, B, C): its
    centre whatever the vertices' spacing (a footprint cut along the drum's arc has a dense run of them there)."""
    name = TOWER_NAMES[tower_id]
    polys = [f[FP_POINTS] for f in ctx.footprints() if f[FP_NAME] == name and f[FP_PART] == PART_TOWER]
    if not polys:
        raise KeyError(f"seoul_plan: {ctx.footprint_source()} gives no {PART_TOWER} footprint named {name} "
                       f"(tower {tower_id})")
    return GEOM["poly_centroid"](polys)


def side_tower(ctx, side):
    """The archive id of the tower on `side` of the stadium, by its centre (tower_centre): SIDE_EAST the one furthest
    east (on the axis, east of the drum); of the other two, SIDE_SOUTH the one whose centre lies south of the root's y
    and SIDE_NORTH the one north of it. Raises when the two don't stand one each side."""
    centres = {tid: tower_centre(ctx, tid) for tid in TOWER_NAMES}
    east = max(centres, key=lambda t: centres[t][0])
    if side == SIDE_EAST:
        return east
    rest = [t for t in centres if t != east]
    south = [t for t in rest if centres[t][1] < ctx.root.y]
    north = [t for t in rest if centres[t][1] > ctx.root.y]
    if len(south) != 1 or len(north) != 1:
        raise ValueError(f"seoul_plan: the towers but the east one ({TOWER_NAMES[east]}) don't stand one south and one "
                         f"north of the axis y {ctx.root.y}: centres {centres}")
    if side not in (SIDE_SOUTH, SIDE_NORTH):
        raise KeyError(f"seoul_plan: side {side!r} isn't one of {(SIDE_EAST, SIDE_SOUTH, SIDE_NORTH)}")
    return (south if side == SIDE_SOUTH else north)[0]


def tower_landmark(ctx, tower_id):
    """A tower's plan point: its footprint's centre (tower_centre) when seoul_towers gives the footprints, else the
    archive's (scene.json super_towers)."""
    if ctx.footprint_source() == ARCHIVE_SOURCE:
        return tower_point(ctx, tower_id)
    return tower_centre(ctx, tower_id)


def landmarks(ctx):
    c = ctx.objects[ENTRANCE_ID]["geometry"]["center"]
    out = {ENTRANCE_LANDMARK: ctx.xy(c[0], c[1])}
    for tower_id, name in TOWER_LANDMARKS:
        out[name] = tower_landmark(ctx, tower_id)
    return out


def root_table(ctx, points):
    return {
        "x": ctx.root.x,
        "y": ctx.root.y,
        "z": ctx.root.z,
        "mPerStud": M_PER_STUD,
        "chunk": CHUNK,
        "bounds": list(span(points)),
        "landmarks": {k: list(v) for k, v in landmarks(ctx).items()},
    }


# ---------------------------------------------------------------------------------------------------- core checks
def check_counts(ctx, index):
    """1. The archive's acceptance counts (scene.json's constants and scene_index.json)."""
    k = ctx.constants
    roles = collections.Counter(o["role"] for o in ctx.objects.values())
    towers = [t["id"] for t in k["super_towers"]]
    expected = {
        "compound_plinth": k["production_compounds"],
        DJ_COUNTER_ROLE: k["dj_stations"],
        "dj_console": k["dj_stations"],
        "portal_column": 2 * len(towers),     # a pair of rig megacolumns at each tower's portal
        **{TOWER_MASS_ROLE + t: 1 for t in towers},
        "production_annulus": 1,
    }
    out = [(roles[r] == n, f"role {r}: {roles[r]} (expect {n})") for r, n in expected.items()]
    ring = ctx.role("production_annulus")[0]["geometry"]["outer_radius_m"]
    out.append((ring == k["production_ring_outer_radius"],
                f"production_annulus outer radius {ring} m (expect {k['production_ring_outer_radius']})"))
    for role, want in (("stage_base", k["stage_z"]), ("grade_slab", k["floor_z"]), ("concourse_slab", k["floor_z"])):
        tops = [o["geometry"]["z_max"] for o in ctx.role(role)]
        out.append((bool(tops) and all(t == want for t in tops), f"{role} z_max {tops} m (expect {want})"))
    out.append((len(ctx.objects) == index["object_count"],
                f"objects {len(ctx.objects)} (scene_index {index['object_count']})"))
    groups = collections.Counter(o["parent_group"] for o in ctx.objects.values())
    bad = [g["id"] for g in index["groups"] if groups[g["id"]] != g["object_count"]]
    out.append((not bad and len(groups) == len(index["groups"]),
                f"per-group counts equal scene_index's over {len(index['groups'])} groups"
                + (f" (differ: {bad})" if bad else "")))
    return out


def check_transform(ctx):
    """2. The transform and the landmarks. Returns (checks, info lines): a tower's landmark against the approved one is
    an INFO line once seoul_towers gives the footprints (the approval was for the archive's towers)."""
    out, info = [], []
    marks = landmarks(ctx)
    moved = ctx.footprint_source() != ARCHIVE_SOURCE
    towers = {name for _, name in TOWER_LANDMARKS}
    for name, want in APPROVED_LANDMARKS.items():
        got = marks[name]
        d = math.hypot(got[0] - want[0], got[1] - want[1])
        msg = f"{name} at ({got[0]:.1f}, {got[1]:.1f}), approved {want}, off {d:.2f}"
        if moved and name in towers:
            info.append(msg + f" ({TOWERS_STEM}'s footprint)")
        else:
            out.append((d <= LANDMARK_TOLERANCE, msg))
    needle = marks["needle"]
    out.append((needle[0] > ctx.root.x and abs(needle[1] - ctx.root.y) <= LANDMARK_TOLERANCE,
                "tower A (archive angle 90) lands east of the centre on its axis"))
    counter = ctx.objects[f"stage.{DJ_COUNTER_ROLE}.001"]["metadata"]["facing_azimuth_deg"]
    out.append((ctx.yaw(counter) == 0, f"DJ01's facing azimuth {counter} maps to plan yaw {ctx.yaw(counter)} (expect 0)"))
    return out, info


def tower_slot(name):
    return CP["rect"](next(t for t in CP["TOWERS"] if t["name"] == name))


def clearance(points, rect):
    return min(CP["rect_dist"](x, y, rect) for x, y in points)


def plate_seams(plates, dev):
    """The ground plates' y edges inside the development's span, on plates under it (the seams the cut absorbs); plates
    as tiled, before the district cuts them."""
    under = [r for r in plates if r[0] < dev[2] and r[2] > dev[0]]
    return sorted({e for r in under for e in (r[1], r[3]) if dev[1] < e < dev[3]})


def poly_clearance(ctx, points, rect):
    """The least distance from the development (its outline points and every footprint polygon) to a plan rect."""
    box = GEOM["box_poly"](rect)
    return min([clearance(points, rect)] + [GEOM["dist_poly_poly"](f[FP_POINTS], box) for f in ctx.footprints()])


def route_clearance(ctx, points, route):
    """The least distance from the development (outline points and footprint polygons) to the route's points."""
    near = min(math.hypot(x - q[0], y - q[1]) for x, y in points for q in route)
    return min([near] + [GEOM["dist_pt_poly"](q, f[FP_POINTS]) for f in ctx.footprints() for q in route])


def check_clearances(ctx, points):
    """3. The development's span and clearances (answer 39 item 3). The rules pass or fail: the plate's east edge (its
    run east's, district_plan.g_plate_east, where it has one) and the district's east edge clear (> 0), the Bamboo Prism's and the Jade Pagoda's slots at least the district's
    SETBACK off, the east taxi route's waypoints at least TAXI_TOWER_MARGIN (check 4 holds its spline to the same).
    The approved figures are reproduced (pass or fail) while the outline stays inside the archive's span, and become
    INFO lines once the footprints pass it (the approval was for the archive's extents). Returns (checks, info)."""
    district = ctx.district()
    edge = district["g_district_bounds"]()
    run_east = district["g_plate_east"]()   # the ground's run east under a tower past the haze plate's edge, if any
    plate_east = edge[2] + district["G"]["reach"] if run_east is None else run_east[2]
    setback, margin = district["SETBACK"], CP["TAXI_TOWER_MARGIN"]
    dev = span(points)
    beyond = dev != span(development_points(ctx))
    out, info = [], []
    for n, got, want in zip(("x0", "y0", "x1", "y1"), dev, APPROVED_SPAN):
        line = f"span {n} {got:.1f} (approved {want})"
        if beyond:
            info.append(line)
        else:
            out.append((abs(got - want) <= APPROVED_TOLERANCE, line))
    measured = dict(
        bamboo=poly_clearance(ctx, points, tower_slot(BAMBOO_PRISM)),
        jade=poly_clearance(ctx, points, tower_slot(JADE_PAGODA)),
        plate=plate_east - dev[2],
        district=dev[0] - edge[2],
        taxi=route_clearance(ctx, points, east_route()["pts"]),
    )
    what = dict(bamboo=f"the Bamboo Prism ({BAMBOO_PRISM} slot)", jade=f"the Jade Pagoda ({JADE_PAGODA} slot)",
                plate=f"the ground plate's east edge (x {plate_east:.0f})",
                district=f"the district's east edge (x {edge[2]:.0f})",
                taxi=f"the {EAST_TAXI} taxi route's waypoints")
    least = dict(bamboo=setback, jade=setback, plate=0, district=0, taxi=margin)
    for k, want in APPROVED_CLEARANCE.items():
        line = f"{measured[k]:.1f} to {what[k]} (approved {want})"
        if beyond:
            info.append(line)
        else:
            out.append((abs(measured[k] - want) <= APPROVED_TOLERANCE, line))
        strict = k in ("plate", "district")
        ok = measured[k] > least[k] if strict else measured[k] >= least[k]
        out.append((ok, f"rule: {measured[k]:.1f} to {what[k]}, {'more than' if strict else 'at least'} {least[k]}"))
    if beyond:
        info = [f"the footprints ({ctx.footprint_source()}) pass the archive's span: the approved figures are compared "
                "here and the rules decide"] + info
    seams = plate_seams(district["g_plate_tiles"](), dev)
    south_id = side_tower(ctx, SIDE_SOUTH)
    south = min(y for poly in ctx.tower_footprint(south_id) for _, y in poly)
    crossed = [s for s in seams if south < s]
    info.append(f"the south tower ({TOWER_NAMES[south_id]})'s footprint reaches plan y {south:.1f}; plate seams under "
                "the development at "
                f"y {[round(s) for s in seams]}; it crosses {[round(s) for s in crossed]} (absorbed by the plate cut)")
    return out, info


def east_route():
    return next(r for r in CP["TAXI_ROUTES"] if r["name"] == EAST_TAXI)


def check_taxi_spline(ctx, points):
    """4. The east taxi route's flown spline (TaxiMotion's Catmull-Rom) to the development's outline and footprints."""
    pts, samples = east_route()["pts"], CP["TAXI_SAMPLES"]
    n = len(pts)
    spline = [CP["catmull"](pts[(i - 1) % n], pts[i], pts[(i + 1) % n], pts[(i + 2) % n], s / samples)
              for i in range(n) for s in range(samples)]
    d = route_clearance(ctx, points, spline)
    margin = CP["TAXI_TOWER_MARGIN"]
    return [(d >= margin, f"{d:.1f} from the {EAST_TAXI} taxi route's spline to the outline (margin {margin})")]


def fall_line(tables):
    """The lowest Lowest over the sections against context_plan's FALL_Z: (word, message); GATED never fails."""
    lows = {k: t[LOWEST_KEY] for k, t in tables.items() if LOWEST_KEY in t}
    if not lows:
        return "PASS", "fall limit: no section reports a Lowest yet"
    key = min(lows, key=lows.get)
    world = GROUND_Z + lows[key]
    msg = f"{key}'s lowest z {lows[key]} is world y {world:.1f}; FALL_Z {CP['FALL_Z']:.1f}"
    if world < CP["FALL_Z"]:
        return "GATED", f"fall limit: {msg}: below it; moving the fall limit is b3's (answer 39 item 8)"
    return "PASS", f"fall limit: {msg}"


# ---------------------------------------------------------------------------------------------------- sections
def load_section(stem, log):
    """The section script's namespace, or None (with a "not yet written" line) when its file doesn't exist."""
    path = HERE / (stem + ".py")
    if not path.exists():
        log(f"NOTE {stem}.py not yet written: its table is empty")
        return None
    return runpy.run_path(str(path), run_name="notmain")


INTERFACE_MEMO = "district_interface"   # seoul_memo.process's name for district_interface's values


def district_interface(profile):
    """district_plan.py's view of the site (the module docstring, "The district's side"): the Site's district-facing
    values for district_plan's street profile, plus PlateOpenings. Cached per profile once per process
    (seoul_memo.process: every runpy load of this file shares it); a copy each call."""
    return MEMO.process(INTERFACE_MEMO, tuple(sorted(profile.items())), lambda: _district_values(profile))


def _district_values(profile):
    objects, constants, _ = load_archive()
    ctx = Ctx(objects, constants)
    stems = dict(SECTIONS)
    site = load_section(stems[SITE_KEY], lambda _: None)
    if site is None:
        raise FileNotFoundError(f"seoul_plan: {stems[SITE_KEY]}.py is missing; the district reads its values")
    values = site[DISTRICT_FN](ctx, dict(profile))
    return dict(values, **{OPENINGS_KEY: ctx.plate_openings(), FOOTPRINTS_KEY: ctx.footprints()})


def run_sections(ctx, log):
    """Runs every section's section() in order, then every section's checks() and client(), so each check sees every
    section's tables in ctx.tables: (tables by key, client tables by key, check results as (key, passed, msg)). The
    sections' checks and clients are independent of each other, so each section's run in a forked process
    (seoul_fork.run_ordered), a section with CHECK_JOBS_FN one per job, all in one call so WORKERS_MAX bounds the whole
    run; their output and results taken in SECTIONS order."""
    clients, results, mods = {}, [], []
    for key, stem in SECTIONS:
        mod = load_section(stem, log)
        if mod is None:
            ctx.tables[key] = {}
            continue
        tables = mod["section"](ctx)
        if not isinstance(tables, dict):
            raise TypeError(f"seoul_plan: {stem}.section returned {type(tables).__name__}, not a dict")
        ctx.tables[key] = tables
        if TYPES_FN in mod:
            ctx.luau_types[key] = section_types(stem, tables, mod[TYPES_FN](ctx))
        ctx.compact_keep[key] = tuple(mod.get(COMPACT_KEEP, ()))
        mods.append((key, stem, mod))
    owners, jobs = [], []
    for key, stem, mod in mods:
        section_jobs = _section_jobs(ctx, key, mod)
        owners += [(key, stem)] * len(section_jobs)
        jobs += section_jobs
    for (key, stem), (checked, client) in zip(owners, FORK.run_ordered(jobs)):
        results += [(key, passed, msg) for passed, msg in checked]
        if client is not None:
            if not isinstance(client, dict):
                raise TypeError(f"seoul_plan: {stem}.client returned {type(client).__name__}, not a dict")
            clients[key] = client
    return dict(ctx.tables), clients, results


def _section_jobs(ctx, key, mod):
    """A section's jobs for run_sections: its check_jobs(), else its checks() as one job; its client() (None without
    one) runs after its last job's checks, in that job's process."""
    tables = ctx.tables[key]
    checks = (mod[CHECK_JOBS_FN](ctx, tables) if CHECK_JOBS_FN in mod
              else [functools.partial(mod["checks"], ctx, tables)])
    client = functools.partial(mod["client"], ctx, tables) if "client" in mod else None
    return [functools.partial(_check_job, job, client if job is checks[-1] else None) for job in checks]


def _check_job(checks, client):
    """A check job and the client after it, if any: ([(passed, msg)], client's table or None)."""
    checked = [(bool(passed), msg) for passed, msg in checks()]
    return checked, (client() if client is not None else None)


def section_types(stem, tables, types):
    """A section's luau_types(ctx), checked: a dict of type text by a plain-name key its table holds, whose typed local
    (the writer's typed_local) is neither a Luau keyword nor its section module's join."""
    ident, reserved, local = LUAU["IDENT"], LUAU["RESERVED"], LUAU["typed_local"]
    if not isinstance(types, dict):
        raise TypeError(f"seoul_plan: {stem}.{TYPES_FN} returned {type(types).__name__}, not a dict")
    for k, text in types.items():
        if not (isinstance(k, str) and ident.fullmatch(k) and k not in reserved and k in tables):
            raise ValueError(f"seoul_plan: {stem}.{TYPES_FN} types {k!r}, not a plain-name key of its table")
        if local(k) in reserved or local(k) == LUAU["JOIN_FN"]:
            raise ValueError(f"seoul_plan: {stem}.{TYPES_FN}'s {k} would be written through {local(k)!r}, "
                             "a Luau keyword or its section module's join")
        if not isinstance(text, str) or not text.strip():
            raise TypeError(f"seoul_plan: {stem}.{TYPES_FN}'s {k} is not Luau type text")
    return dict(types)


# ---------------------------------------------------------------------------------------------------- the run
def generate(log=print):
    """Runs every check, printing each through log. Returns (passed, {path: text})."""
    objects, constants, index = load_archive()
    ctx = Ctx(objects, constants)
    points = ground_points(ctx)
    ok = True

    def report(num, results):
        nonlocal ok
        for passed, msg in results:
            ok &= passed
            log(f"{'PASS' if passed else 'FAIL'} {num} {msg}")

    if ctx.footprint_source() == ARCHIVE_SOURCE:
        log(f"NOTE {TOWERS_STEM}.py defines no {FOOTPRINTS_FN}(ctx): the towers' footprints are the archive's "
            f"{FOUNDATION_ROLE}, {GALLERY_ROLE} and {TOWER_MASS_ROLE}* outlines")
    report("1.", check_counts(ctx, index))
    for num, (results, info) in (("2.", check_transform(ctx)), ("3.", check_clearances(ctx, points))):
        report(num, results)
        for line in info:
            log(f"INFO {num} {line}")
    report("4.", check_taxi_spline(ctx, points))
    tables, clients, section_results = run_sections(ctx, log)
    word, msg = fall_line(tables)
    log(f"{word} {msg}")
    for key, passed, msg in section_results:
        ok &= passed
        log(f"{'PASS' if passed else 'FAIL'} {key}: {msg}")
    log(f"client tables: {len(clients)} sections")
    import seoul_plan_compact  # the part compaction; loaded here, where it runs, so the core's import stays light
    tables = seoul_plan_compact.compact_sections(tables, ctx.compact_keep, normalise, DIGITS, log)
    keys = [k for k, _ in SECTIONS]
    return ok, LUAU["outputs"](root_table(ctx, development_points(ctx)), tables, clients, keys, log,
                               types=ctx.luau_types)


GATES_DIR = "gates"  # studio/gates, beside this folder: hold.py, appended to the path so no module here is shadowed


def hold_refusal():
    """hold.regen_refusal for this process's environment under the hold file's hold, or a HoldError's line."""
    sys.path.append(str(HERE.parent / GATES_DIR))
    import hold  # loaded only by a run from the command line, never by generate()'s callers
    try:
        return hold.regen_refusal(hold.read_hold(), os.environ), hold.HOLD_EXIT
    except hold.HoldError as e:
        return str(e), hold.HOLD_EXIT


def main(argv):
    refusal, refused_exit = hold_refusal()
    if refusal is not None:
        print(refusal)
        return refused_exit
    check_only = "--check" in argv
    ok, texts = generate()
    if not check_only:
        for path, text in texts.items():
            path.write_text(text, encoding="utf-8")
            print(f"wrote {path.relative_to(REPO)}")
    print("ALL PASS" if ok else "FAILED")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
