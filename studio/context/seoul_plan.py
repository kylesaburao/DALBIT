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

Sections. Each of SECTIONS (seoul_site, seoul_stadium, seoul_production, seoul_towers, seoul_below, beside this file) is
loaded with runpy when its file exists; a missing one prints "not yet written" and its table is empty; an error inside a
present one raises. They run in that fixed order, so a later section's section() may read an earlier one's tables
(ctx.section); every checks() and client() runs after all the sections, so a check sees every section's tables in
ctx.tables. A
section script exposes:
    section(ctx) -> dict            its plan table, in plan studs (SeoulPlan.<Key>)
    checks(ctx, tables) -> list     of (passed, message), printed after the core's
    client(ctx, tables) -> dict     optional: its client-readable table (fixtures, zones, spots), SeoulShowPlan.<Key>
    plate_openings(ctx) -> list     optional: rects {x0, y0, x1, y1} the district's ground plate leaves open for it
                                    (wells, the truck ramp), from the archive alone: it never calls ctx.district() or
                                    ctx.section(), since district_interface runs it while district_plan.py is loading
    footprints(ctx) -> list         optional: {name, part, points} per plan polygon of what it stands on or cuts the
                                    ground with: points a convex CCW polygon in plan studs; name one of TOWER_NAMES'
                                    values for a tower's parts; part PART_TOWER (a tower's ground footprint, the default
                                    when absent) or PART_GALLERY (a podium gallery: the site walks beside it), which
                                    matters only under a tower's name. Callable without section(), under
                                    plate_openings' rule (never ctx.district() or ctx.section())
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

Outputs, never hand-edited: studio/context/SeoulPlan.luau (ServerStorage.DalbitContext.SeoulPlan: Root and one
table per section), each non-empty section's own module beside it, SeoulPlan<Section>.luau (SeoulPlanSite,
SeoulPlanStadium, SeoulPlanProduction, SeoulPlanTowers, SeoulPlanBelow), which SeoulPlan requires as
`<Section> = require("./SeoulPlan<Section>")` (an empty section is an inline {}; a table its script types through
luau_types is written through a local of its exported type), and
studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau (the clients' part: Root's x, y, z, mPerStud and
version, and each section's client table). Every module stays under MODULE_CAP bytes: a section whose module would pass
it moves its largest row lists (top-level lists of flat numeric rows: Parts first) to numbered page modules
(SeoulPlan<Section>1, SeoulPlan<Section>2, ...), each packed under the cap, and the section module joins each list back
in page order, so `require(SeoulPlan)` returns the same table (plan.Production.Parts is one list, every row at its
index); Strings and the other lists stay in the section module. The run prints each module's size, with a WARN line
above the cap. A section or page module an earlier run wrote that this run doesn't need is never deleted (a delete under
a Rojo-watched path crashes the serve): it is written as an empty table that nothing requires. SeoulShowPlan also
exports `type SeoulShowPlan`, the full type of the table it returns, derived from the same data (luau_type): numbers,
strings and booleans as themselves, a dict as a table type of its fields, a list as `{ T }` over the union of its
elements' types, and an empty list as `{ number }` (EMPTY_LIST_TYPE: the flat numeric row a section writes), so a
consumer reads it as `require(...).SeoulShowPlan`. All pass through StyLua with the repo's stylua.toml, and SeoulPlan
and SeoulShowPlan carry the same Root.version, a hash of the whole content of both (every section, paged or not).
studio/context/tests/seoul_plan_check.py checks that the committed files are what this script writes now.
"""
import collections
import copy
import hashlib
import json
import math
import re
import runpy
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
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

MODULE_EXT = ".luau"
PLAN_MODULE = "SeoulPlan"
PLAN_OUT = HERE / (PLAN_MODULE + MODULE_EXT)
# The most a generated plan module may hold, in bytes after StyLua: DistrictPlan's 657 KB is proven through Rojo and
# Studio, so every SeoulPlan module stays under this. A module above it prints a WARN line.
MODULE_CAP = 700_000
# Pages are packed to this share of the cap by a per-row estimate, then measured after StyLua; a page that still comes
# out above the cap repacks at PAGE_FILL_STEP times the fill, at most PACK_TRIES times.
PAGE_FILL = 0.9
PAGE_FILL_STEP = 0.85
PACK_TRIES = 4
# The estimate's per-row overhead over lua(row): the row's two leading tabs, its ",\n" and StyLua's spaces inside "{ }".
ROW_OVERHEAD = 6
ROW_DEPTH = 2         # a paged row's indent depth in a page module (return { Key = { row } })
REQUIRE_PREFIX = "./"
PAGE_LOCAL = "Page"   # a section module's local for its page n is PAGE_LOCAL .. n
JOIN_FN = "join"
# The clients' module. s3's Kit.ShowVenues entry for the stadium names it in its Plan field.
SHOW_PLAN_MODULE = "SeoulShowPlan"
SHOW_OUT = REPO / "studio" / "services" / "ReplicatedStorage" / "DalbitShared" / (SHOW_PLAN_MODULE + ".luau")
# The type SeoulShowPlan exports (the full type of its table) and the local it returns, typed with it.
SHOW_PLAN_TYPE = SHOW_PLAN_MODULE
SHOW_PLAN_LOCAL = "plan"
STYLUA = "stylua"
STYLUA_CONFIG = REPO / "stylua.toml"

# The sections in build order: (SeoulPlan key, script stem). The order is fixed: a section may read the tables of the
# ones before it. The keys are SeoulNames.Plan's.
SITE_KEY = "Site"
SECTIONS = (
    (SITE_KEY, "seoul_site"),
    ("Stadium", "seoul_stadium"),
    ("Production", "seoul_production"),
    ("Towers", "seoul_towers"),
    ("Below", "seoul_below"),
)
ROOT_KEY = "Root"
DISTRICT_PLAN = HERE / "district_plan.py"
DISTRICT_FN = "district"               # seoul_site's district-facing function
OPENINGS_FN = "plate_openings"         # a section's optional ground plate openings
TYPES_FN = "luau_types"                # a section's optional typed tables (typed_tables)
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
SHOW_ROOT_FIELDS = ("x", "y", "z", "mPerStud", "version")

CHUNK = 1000          # parts per chunk model, and per write of a swap, at most (the brief's "about 1,000")
RIM_SAMPLES = 72      # outline samples per full turn of a round footprint
DIGITS = 3            # decimal places in the generated tables
VERSION_LEN = 12      # hex digits of Root.version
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
GUST_ID = "B"                # the archive id of the tower whose footprint check 3's plate-seam line follows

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
    three or more points."""
    name, part, pts = f.get(FP_NAME), f.get(FP_PART, PART_TOWER), f.get(FP_POINTS)
    ok = (isinstance(name, str) and part in FP_PARTS and isinstance(pts, (list, tuple)) and len(pts) >= 3
          and all(len(q) == 2 and all(isinstance(v, (int, float)) and math.isfinite(v) for v in q) for q in pts))
    if not ok:
        raise ValueError(f"seoul_plan: {stem}.{FOOTPRINTS_FN} gave {f!r}: an entry is {{{FP_NAME}: str, "
                         f"{FP_PART}: one of {FP_PARTS}, {FP_POINTS}: three or more (x, y)}}")
    return {FP_NAME: name, FP_PART: part, FP_POINTS: [(float(x), float(y)) for x, y in pts]}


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


def tower_landmark(ctx, tower_id):
    """A tower's plan point: its PART_TOWER footprint's centre (the polygon's vertex mean) when seoul_towers gives the
    footprints, else the archive's (scene.json super_towers)."""
    if ctx.footprint_source() == ARCHIVE_SOURCE:
        return tower_point(ctx, tower_id)
    name = TOWER_NAMES[tower_id]
    pts = [p for f in ctx.footprints() if f[FP_NAME] == name and f[FP_PART] == PART_TOWER for p in f[FP_POINTS]]
    if not pts:
        raise KeyError(f"seoul_plan: {TOWERS_STEM}.{FOOTPRINTS_FN} gives no {PART_TOWER} part named {name}")
    return GEOM["poly_center"](pts)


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
    """3. The development's span and clearances (answer 39 item 3). The rules pass or fail: the plate's east edge and
    the district's east edge clear (> 0), the Bamboo Prism's and the Jade Pagoda's slots at least the district's
    SETBACK off, the east taxi route's waypoints at least TAXI_TOWER_MARGIN (check 4 holds its spline to the same).
    The approved figures are reproduced (pass or fail) while the outline stays inside the archive's span, and become
    INFO lines once the footprints pass it (the approval was for the archive's extents). Returns (checks, info)."""
    district = ctx.district()
    edge = district["g_district_bounds"]()
    plate_east = edge[2] + district["G"]["reach"]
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
    south = min(y for poly in ctx.tower_footprint(GUST_ID) for _, y in poly)
    crossed = [s for s in seams if south < s]
    info.append(f"{TOWER_NAMES[GUST_ID]}'s footprint reaches plan y {south:.1f}; plate seams under the development at "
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


_INTERFACE = {}


def district_interface(profile):
    """district_plan.py's view of the site (the module docstring, "The district's side"): the Site's district-facing
    values for district_plan's street profile, plus PlateOpenings. Cached per profile; a copy each call."""
    key = tuple(sorted(profile.items()))
    if key not in _INTERFACE:
        objects, constants, _ = load_archive()
        ctx = Ctx(objects, constants)
        stems = dict(SECTIONS)
        site = load_section(stems[SITE_KEY], lambda _: None)
        if site is None:
            raise FileNotFoundError(f"seoul_plan: {stems[SITE_KEY]}.py is missing; the district reads its values")
        values = site[DISTRICT_FN](ctx, dict(profile))
        _INTERFACE[key] = dict(values, **{OPENINGS_KEY: ctx.plate_openings(), FOOTPRINTS_KEY: ctx.footprints()})
    return copy.deepcopy(_INTERFACE[key])


def run_sections(ctx, log):
    """Runs every section's section() in order, then every section's checks() and client() in the same order, so each
    check sees every section's tables in ctx.tables: (tables by key, client tables by key, check results as (key,
    passed, msg))."""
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
        mods.append((key, stem, mod))
    for key, stem, mod in mods:
        tables = ctx.tables[key]
        for passed, msg in mod["checks"](ctx, tables):
            results.append((key, bool(passed), msg))
        if "client" in mod:
            client = mod["client"](ctx, tables)
            if not isinstance(client, dict):
                raise TypeError(f"seoul_plan: {stem}.client returned {type(client).__name__}, not a dict")
            clients[key] = client
    return dict(ctx.tables), clients, results


def section_types(stem, tables, types):
    """A section's luau_types(ctx), checked: a dict of type text by a plain-name key its table holds."""
    if not isinstance(types, dict):
        raise TypeError(f"seoul_plan: {stem}.{TYPES_FN} returned {type(types).__name__}, not a dict")
    for k, text in types.items():
        if not (isinstance(k, str) and IDENT.fullmatch(k) and k not in RESERVED and k in tables):
            raise ValueError(f"seoul_plan: {stem}.{TYPES_FN} types {k!r}, not a plain-name key of its table")
        if typed_local(k) in RESERVED or typed_local(k) == JOIN_FN:
            raise ValueError(f"seoul_plan: {stem}.{TYPES_FN}'s {k} would be written through {typed_local(k)!r}, "
                             "a Luau keyword or its section module's join")
        if not isinstance(text, str) or not text.strip():
            raise TypeError(f"seoul_plan: {stem}.{TYPES_FN}'s {k} is not Luau type text")
    return dict(types)


# ---------------------------------------------------------------------------------------------------- the Luau writer
IDENT = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")
RESERVED = frozenset(("and", "break", "do", "else", "elseif", "end", "false", "for", "function", "if", "in", "local",
                      "nil", "not", "or", "repeat", "return", "then", "true", "until", "while", "continue", "export",
                      "type", "typeof"))
ESCAPES = {"\\": "\\\\", '"': '\\"', "\n": "\\n", "\r": "\\r", "\t": "\\t"}
CONTROL = 0x20
# Luau types of the written values (luau_type). An empty list has no element to type: it is the flat numeric row a
# section writes (no `any`).
BOOLEAN_TYPE = "boolean"
NUMBER_TYPE = "number"
STRING_TYPE = "string"
EMPTY_LIST_TYPE = "{ " + NUMBER_TYPE + " }"


def normalise(v, path="plan"):
    """The value as it is written: tuples as lists, floats rounded to DIGITS places, -0 as 0, integral floats as ints.
    None, a non-finite number or another type is an error naming its path."""
    if isinstance(v, bool):
        return v
    if isinstance(v, int):
        return v
    if isinstance(v, float):
        if not math.isfinite(v):
            raise ValueError(f"seoul_plan: {path} is {v}")
        r = round(v, DIGITS)
        return int(r) if r == int(r) else r
    if isinstance(v, str):
        return v
    if isinstance(v, dict):
        out = {}
        for k, x in v.items():
            if not isinstance(k, str):
                raise TypeError(f"seoul_plan: {path} has the key {k!r}, not a string")
            out[k] = normalise(x, f"{path}.{k}")
        return out
    if isinstance(v, (list, tuple)):
        return [normalise(x, f"{path}[{i + 1}]") for i, x in enumerate(v)]
    raise TypeError(f"seoul_plan: {path} is {v!r} ({type(v).__name__}), which SeoulPlan can't hold")


def lua_string(s):
    out = []
    for ch in s:
        if ch in ESCAPES:
            out.append(ESCAPES[ch])
        elif ord(ch) < CONTROL:
            out.append(f"\\{ord(ch)}")
        else:
            out.append(ch)
    return '"' + "".join(out) + '"'


def lua_key(k):
    return k if IDENT.fullmatch(k) and k not in RESERVED else f"[{lua_string(k)}]"


class Expr(str):
    """Luau source the writer emits as is (a section's require, a page join), never as a string literal."""


def lua(v, ind):
    """A normalised value as Luau; StyLua then sets the layout (a dict or a list of tables one entry a line)."""
    if isinstance(v, Expr):
        return str(v)
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, str):
        return lua_string(v)
    pad = "\t" * (ind + 1)
    if isinstance(v, dict):
        if not v:
            return "{}"
        body = "".join(f"{pad}{lua_key(k)} = {lua(x, ind + 1)},\n" for k, x in v.items())
        return "{\n" + body + "\t" * ind + "}"
    if any(isinstance(x, (dict, list)) for x in v):
        return "{\n" + "".join(f"{pad}{lua(x, ind + 1)},\n" for x in v) + "\t" * ind + "}"
    return "{" + ", ".join(lua(x, ind) for x in v) + "}"


def luau_type(v):
    """A normalised value's Luau type, on one line (StyLua then sets the layout): a dict as `{ key: T }` (a key that
    isn't a plain name as `["key"]: T`), a list as `{ T }` over the union of its elements' distinct types in the order
    they first appear, an empty list as EMPTY_LIST_TYPE."""
    if isinstance(v, bool):
        return BOOLEAN_TYPE
    if isinstance(v, (int, float)):
        return NUMBER_TYPE
    if isinstance(v, str):
        return STRING_TYPE
    if isinstance(v, dict):
        if not v:
            return "{}"
        return "{ " + ", ".join(f"{lua_key(k)}: {luau_type(x)}" for k, x in v.items()) + " }"
    if not v:
        return EMPTY_LIST_TYPE
    return "{ " + " | ".join(dict.fromkeys(luau_type(x) for x in v)) + " }"


def stylua(text, path):
    """text formatted by StyLua with the repo's config, as the code-quality gate checks it."""
    try:
        done = subprocess.run([STYLUA, "--config-path", str(STYLUA_CONFIG), "--stdin-filepath", str(path), "-"],
                              input=text, capture_output=True, text=True, check=False)
    except FileNotFoundError:
        raise RuntimeError(f"seoul_plan: {STYLUA} isn't on PATH (the code-quality gate needs it too)") from None
    if done.returncode != 0:
        raise RuntimeError(f"seoul_plan: {STYLUA} failed on {path.name}: {done.stderr.strip()}")
    return done.stdout


PLAN_HEADER = """--!strict
-- Generated by studio/context/seoul_plan.py (brief 42, Seoul 2100): the development's plan. Never hand-edit: change
-- seoul_plan.py or its section script (seoul_<section>.py) and re-run it from the repo root.
-- Units: studs. Plan x east, y north (as ContextPlan); every z is studs above the street, at world height Root.z + z.
-- Root: x, y the DJ platform's centre; z the street's world height (ContextPlan.GROUND_Z); mPerStud the metres a stud;
-- chunk the parts a chunk model holds at most; bounds x0, y0, x1, y1 over every archive object; landmarks {x, y}: the
-- grand entrance (the south axis's facade column), GUST (B), SKY GATE (C) and NEEDLE (A); version a hash of the whole
-- plan (the root's BuildVersion attribute). Then one table per section, from its script: Site, Stadium, Production,
-- Towers, Below; a section's Lowest is its lowest built z. A non-empty section's table is its own generated module,
-- SeoulPlan<Section> beside this one (each under seoul_plan.py's MODULE_CAP bytes); an empty section is {} here.
-- ModuleScript at ServerStorage.DalbitContext.SeoulPlan. Mirror of studio/context/SeoulPlan.luau in the project folder.
"""

# A section's module, its pages and a module nothing requires; formatted with the section key, the module names and the
# paging line (wrapped to the header's width).
GENERATED_BY = "-- Generated by studio/context/seoul_plan.py (brief 42, Seoul 2100): "
HAND_EDIT = ("Never hand-edit: change seoul_plan.py or its section script (seoul_<section>.py) and re-run it from the "
             "repo root.")
MIRROR = "ModuleScript at ServerStorage.DalbitContext.{name}. Mirror of studio/context/{name}.luau in the project folder."
SECTION_SUMMARY = "SeoulPlan.{key}, the {key} section's plan table (SeoulPlan's header gives its units). "
SECTION_PAGED = ("Its row lists ({lists}) are paged across {first} to {last}, each under MODULE_CAP bytes; join puts each "
                 "list back together in page order, so every row keeps its index. ")
PAGE_SUMMARY = "page {n} of SeoulPlan.{key}'s row lists, which {section} joins back in page order: {ranges}. "
PAGE_RANGE = "{list} rows {first} to {last}"
UNUSED_SUMMARY = ("nothing requires this module now: SeoulPlan.{key} needs no module of this name, so it returns an "
                  "empty table. It stays because deleting a file under a Rojo-watched path crashes the serve. ")
HEADER_WIDTH = 120
COMMENT = "-- "
STRICT_LINE = "--!strict\n"

# The section module's helper when it has pages (every paged list is a list of flat numeric rows).
JOIN_SOURCE = """-- The pages' slices of one row list, in page order, as one list (each row keeps its index).
local function join(slices: { { { number } } }): { { number } }
\tlocal out: { { number } } = {}
\tfor _, slice in slices do
\t\ttable.move(slice, 1, #slice, #out + 1, out)
\tend
\treturn out
end
"""

SHOW_HEADER = """--!strict
-- Generated by studio/context/seoul_plan.py (brief 42, Seoul 2100): the clients' part of the Seoul plan. Never
-- hand-edit: change seoul_plan.py or its section script and re-run it from the repo root.
-- Root: x, y, z, mPerStud and version, the same as SeoulPlan.Root's (plan studs; z the street's world height). Then
-- each section's client table (its fixtures, zones and spots, from its script's client()), in plan studs above the
-- street. The exported type SeoulShowPlan is the full type of the returned table, generated from the same data; an
-- empty list is typed as a row of numbers. A consumer names it as require(...).SeoulShowPlan.
-- ModuleScript at ReplicatedStorage.DalbitShared.SeoulShowPlan. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau in the project folder.
"""


def module_text(header, data, path):
    return stylua(header + "return " + lua(data, 0) + "\n", path)


def typed_local(key):
    """The local a typed table is written through: its key with a lower-case first letter."""
    return key[0].lower() + key[1:]


def typed_tables(table, types):
    """(prelude, table): for each key of types, `export type <key> = <text>` and `local <typed_local(key)>: <key> =` its
    table, which the returned table names in its place (luau-lsp checks the literal against the type)."""
    if not types:
        return "", table
    out, parts = dict(table), []
    for k, text in types.items():
        parts.append(f"export type {k} = {text}\n\nlocal {typed_local(k)}: {k} = {lua(table[k], 0)}\n\n")
        out[k] = Expr(typed_local(k))
    return "".join(parts), out


def typed_module_text(header, data, path, type_name, local):
    """A module that exports type_name (data's full type) and returns data through a local typed with it."""
    body = (f"export type {type_name} = {luau_type(data)}\n\n"
            f"local {local}: {type_name} = {lua(data, 0)}\n\nreturn {local}\n")
    return stylua(header + body, path)


def version_of(plan, show):
    blob = json.dumps([plan, show], sort_keys=True, ensure_ascii=False, separators=(",", ":"))
    return hashlib.sha256(blob.encode("utf-8")).hexdigest()[:VERSION_LEN]


# ---------------------------------------------------------------------------------------------------- the modules
def section_module(key):
    return PLAN_MODULE + key


def page_module(key, n):
    return PLAN_MODULE + key + str(n)


def module_path(out_dir, name):
    return out_dir / (name + MODULE_EXT)


def require_expr(name):
    return Expr(f'require("{REQUIRE_PREFIX}{name}")')


def byte_size(text):
    return len(text.encode("utf-8"))


def wrapped(first, text):
    """text as comment lines of at most HEADER_WIDTH, the first starting with first."""
    lines, line = [], first.rstrip()
    for w in text.split():
        if len(line) + 1 + len(w) > HEADER_WIDTH:
            lines.append(line)
            line = COMMENT + w
        else:
            line += " " + w
    return lines + [line]


def generated_header(summary, name):
    """--!strict and the comment block: summary and the hand-edit line, then the mirror line, wrapped to HEADER_WIDTH."""
    lines = wrapped(GENERATED_BY, summary + HAND_EDIT) + wrapped(COMMENT, MIRROR.format(name=name))
    return STRICT_LINE + "\n".join(lines) + "\n"


def is_row(v):
    return isinstance(v, list) and all(isinstance(x, (int, float)) and not isinstance(x, bool) for x in v)


def row_lists(table):
    """A section's pageable keys: its top-level non-empty lists whose every entry is a flat numeric row."""
    return [k for k, v in table.items() if isinstance(v, list) and v and all(is_row(r) for r in v)]


def pack(table, budget):
    """(moved keys in the table's order, pages): the largest row lists move out until the rest's estimate fits budget
    bytes; their rows fill pages ({key: rows}) in order, each up to budget bytes by estimate."""
    sizes = {k: len(lua(v, 1)) for k, v in table.items()}
    rest = sum(sizes.values())
    moved = set()
    for k in sorted(row_lists(table), key=lambda k: -sizes[k]):
        if rest <= budget:
            break
        moved.add(k)
        rest -= sizes[k]
    pages, page, used = [], {}, 0
    for k in (k for k in table if k in moved):
        for row in table[k]:
            size = len(lua(row, ROW_DEPTH)) + ROW_OVERHEAD
            if page and used + size > budget:
                pages.append(page)
                page, used = {}, 0
            page.setdefault(k, []).append(row)
            used += size
    if page:
        pages.append(page)
    return [k for k in table if k in moved], pages


def page_ranges(pages):
    """Per page, its lists' 1-based row ranges in the joined list: [[(key, first, last)]]."""
    seen, out = collections.Counter(), []
    for page in pages:
        out.append([(k, seen[k] + 1, seen[k] + len(rows)) for k, rows in page.items()])
        for k, rows in page.items():
            seen[k] += len(rows)
    return out


def paged_texts(key, table, out_dir, fill, types=None):
    """{path: text}: the section module, which requires its pages and joins each moved list (and writes its typed
    tables, typed_tables), then the pages."""
    moved, pages = pack(table, MODULE_CAP * fill)
    paged_typed = sorted(set(moved) & set(types or ()))
    if paged_typed:
        raise ValueError(f"seoul_plan: {key}'s typed tables {paged_typed} are paged row lists")
    name = section_module(key)
    out = {}
    for n, (page, ranges) in enumerate(zip(pages, page_ranges(pages)), 1):
        pname = page_module(key, n)
        listed = "; ".join(PAGE_RANGE.format(list=k, first=f"{a:,}", last=f"{b:,}") for k, a, b in ranges)
        summary = PAGE_SUMMARY.format(n=n, key=key, section=name, ranges=listed)
        out[module_path(out_dir, pname)] = module_text(generated_header(summary, pname), page,
                                                       module_path(out_dir, pname))
    joined = dict(table)
    for k in moved:
        slices = ", ".join(f"{PAGE_LOCAL}{n}.{k}" for n, page in enumerate(pages, 1) if k in page)
        joined[k] = Expr(f"{JOIN_FN}({{ {slices} }})")
    requires = "".join(f"local {PAGE_LOCAL}{n} = {require_expr(page_module(key, n))}\n"
                       for n in range(1, len(pages) + 1))
    summary = (SECTION_SUMMARY.format(key=key)
               + SECTION_PAGED.format(lists=", ".join(moved), first=page_module(key, 1),
                                      last=page_module(key, len(pages))))
    path = module_path(out_dir, name)
    prelude, joined = typed_tables(joined, types)
    body = requires + "\n" + JOIN_SOURCE + "\n" + prelude + "return " + lua(joined, 0) + "\n"
    return {path: stylua(generated_header(summary, name) + body, path), **out}


def section_texts(key, table, out_dir, types=None):
    """{path: text} for a non-empty section: its module alone when that fits MODULE_CAP, else the module and its pages,
    repacked at a smaller fill while a page comes out above the cap (PACK_TRIES at most). types: its luau_types, the
    tables written through a typed local (typed_tables)."""
    name = section_module(key)
    path = module_path(out_dir, name)
    prelude, typed = typed_tables(table, types)
    whole = stylua(generated_header(SECTION_SUMMARY.format(key=key), name) + prelude + "return " + lua(typed, 0) + "\n",
                   path)
    if byte_size(whole) <= MODULE_CAP:
        return {path: whole}
    fill = PAGE_FILL
    for _ in range(PACK_TRIES):
        texts = paged_texts(key, table, out_dir, fill, types)
        if all(byte_size(t) <= MODULE_CAP for t in texts.values()):
            break
        fill *= PAGE_FILL_STEP
    return texts


def unused_texts(out_dir, written):
    """{path: text} for every earlier-written section or page module in out_dir that this run doesn't write: an empty
    table, since a file under a Rojo-watched path is never deleted."""
    keys = "|".join(re.escape(k) for k, _ in SECTIONS)
    pattern = re.compile(rf"^{re.escape(PLAN_MODULE)}({keys})\d*{re.escape(MODULE_EXT)}$")
    out = {}
    for path in sorted(out_dir.glob(PLAN_MODULE + "*" + MODULE_EXT)):
        m = pattern.match(path.name)
        if m is not None and path not in written:
            out[path] = module_text(generated_header(UNUSED_SUMMARY.format(key=m.group(1)), path.stem), {}, path)
    return out


def outputs(root, tables, clients, log=print, out_dir=HERE, show_out=SHOW_OUT, types=None):
    """{path: text} for every generated module, sharing one version (a hash of the whole plan and show content):
    SeoulPlan (Root, one require per non-empty section), each section's module and pages (types: each section's
    luau_types by key), any unused module, and SeoulShowPlan. Logs each module's size, with a WARN above MODULE_CAP."""
    plan = normalise({ROOT_KEY: root, **{k: tables[k] for k, _ in SECTIONS}})
    show = normalise({ROOT_KEY: {k: root[k] for k in SHOW_ROOT_FIELDS if k in root},
                      **{k: clients[k] for k, _ in SECTIONS if k in clients}})
    version = version_of(plan, show)
    plan[ROOT_KEY]["version"] = version
    show[ROOT_KEY]["version"] = version
    top, sections = {ROOT_KEY: plan[ROOT_KEY]}, {}
    for key, _ in SECTIONS:
        if plan[key]:
            top[key] = require_expr(section_module(key))
            sections.update(section_texts(key, plan[key], out_dir, (types or {}).get(key)))
        else:
            top[key] = {}
    plan_out = module_path(out_dir, PLAN_MODULE)
    texts = {plan_out: module_text(PLAN_HEADER, top, plan_out), **sections}
    texts.update(unused_texts(out_dir, texts))
    texts[show_out] = typed_module_text(SHOW_HEADER, show, show_out, SHOW_PLAN_TYPE, SHOW_PLAN_LOCAL)
    for path, text in texts.items():
        size = byte_size(text)
        word = "WARN" if size > MODULE_CAP else "SIZE"
        above = f", above MODULE_CAP {MODULE_CAP:,}" if size > MODULE_CAP else ""
        log(f"{word} {path.name} {size:,} bytes{above}")
    return texts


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
    return ok, outputs(root_table(ctx, development_points(ctx)), tables, clients, log, types=ctx.luau_types)


def main(argv):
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
