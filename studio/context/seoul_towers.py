#!/usr/bin/env python3
"""Seoul 2100's three towers (brief 42, s4): the plan core's `Towers` section (seoul_plan.py loads it with runpy).

Answers 4, 6, 10, 16, 22, 26 and 39: 바늘 NEEDLE (A), 바람 GUST (B) and 하늘문 SKY GATE (C) at full scale
from the archive's lofts; their foundations; the podium galleries from the drum into each tower. Placement only
through ctx (seoul_plan.py's docstring lists it); no world coordinates here. Rows through ctx.rows() (s1's
seoul_rows.RowWriter, docs/detail-notes/seoul/rows.md); the towers' geometry helpers are seoul_towers_rows.py.

API (for the towers' modules: seoul_towers_frame, seoul_towers_lobby, seoul_towers_sky)
    FLOOR, LOBBY_TOP           the house floor step (context_plan OWN_TOWER_FLOOR) and the lobby's top
                               (OWN lobby_floors floors over the street), studs
    tower_records(ctx, rows=None) -> [record]: per tower, in TOWERS order, {key, letter, nameKo, nameEn, sourceId,
        centre (x, y), sides, rings [(z, [(x, y), ...]), ...], top, seed, model}: the loft's rings in plan studs
        straight from the archive's vertices through ctx (rounded to FACADE_DIGITS, as the generated table holds
        them); model the tower's Models index when a writer is given (each tower's Persistent model), else 0
    envelope(record, z) -> [(x, y), ...]: the loft's polygon at z (each vertex a + (b - a) * t between the rings round
        z, t = (z - za) / (zb - za): the archive's stitching), for lobbyTop <= z <= top or any z in the loft
    section(ctx) -> dict: the rows (Models, Parts, Meta and the rest), Facade, FacadeCount, Galleries, Lowest and the
        extra tables of each towers module that exists (`add(ctx, rows, towers) -> dict`, run in MODULES order; a
        module's `ClearBands` {towerKey: [{z0, z1}]} joins the Facade's clear bands). Each module keeps its own
        seoul_towers_rows.HouseIds, so its house roles start with its own prefix (frame_, lobby_, sky_; this
        module's are gallery_) and no two modules number the same role. NESTED_TABLES (Lifts) are merged a
        tower and floor at a time ({towerKey: {floorKey: row}}); the same tower and floor from two modules raises
    checks(ctx, tables) -> [(passed, message)], each module's `checks(ctx, tables)` after the section's own

Models: one Persistent model per tower (Needle, Gust, SkyGate; parent 0), holding its foundation and, built by
SeoulTowers.luau, its facade chunk models (<key>_Shaft_<n>: glass, facet edges and slab edges; <key>_Detail_<n>:
mullions, spandrels, lit panels and people; at most Facade.detail.chunkCap parts each); one Atomic
model per gallery (GalleryA, GalleryB, GalleryC: s2's entrance keys; parent 0). Model attrs: SeoulNames.Attr's.

THE FACADE RULE (the contract SeoulTowers.luau implements; FacadeCount is this rule's count, checked by its test)
Facade = {detail, towers = [per tower: {key, letter, nameKo, nameEn, sourceId, centre {x, y}, sides, rings, floorStep,
lobbyTop, top, seed, model, clearBands}]}. rings = [{z, v = {x1, y1, x2, y2, ...}}] (plan studs, vertex k at
v[2k - 1], v[2k]; k = 1..sides round the loft). clearBands = [{z0, z1}] (sky floors' clear glass). detail holds every
value below by the name given in brackets, and group (the towers' SemanticGroup), minLeg and unitEps
(seoul_towers_rows' MIN_LEG and UNIT_EPS) and bayTie (BAY_TIE). Vertex k + 1 wraps to 1. All arithmetic in this
order, so Luau and Python count alike:
- Sections. For each pair of rings i, i + 1 (1-based) with zHi = ring i+1's z > lobbyTop: the section runs from
  z0 = max(ring i's z, lobbyTop) to zHi. Its lower polygon is envelope(z0): vertex = a + (b - a) * t per coordinate,
  t = (z0 - za) / (zb - za) (t = 0 gives ring i's vertices exactly). The lobby band (0 to lobbyTop) is the lobby's
  (seoul_towers_lobby: it cuts the gallery and street openings); the facade builds nothing below lobbyTop.
- Glass: each facet k of a section is the quad (lower k, lower k + 1, upper k + 1, upper k), cut at every clear band
  edge strictly between z0 and zHi into pieces (the cut polygon by envelope at that z); each piece is two triangles
  (lower k, lower k + 1, upper k + 1) and (lower k, upper k + 1, upper k), each two wedges (seoul_towers_rows.triangle's
  split), so 4 parts a piece: [glassT] thick, on the inside of the plane [glassIn] inside the outline (each facet's
  plane offset inward along its normal); [glassFinish] (F:TowerGlass), [clearFinish] (P:Glass) in a clear band.
- Facet edges: per vertex k per section one straight member from lower k to upper k: [edgeFinish] (P:Fin), [finW]
  wide, [finD] deep from the glass line out to [set] inside the outline (TIER fin_w, fin_d).
- Mullions: per facet per section, w = sqrt(dx * dx + dy * dy) of the lower polygon's facet chord (dx, dy its
  difference), m = max(0, floor(w / [mullionPitch] + 0.5) - 1) members at fractions q / (m + 1), q = 1..m, along the
  facet, each straight from the lower polygon's point to the upper ring's point at that fraction: [edgeFinish],
  [fin2W] wide, [fin2D] deep from [set] into the glass outward (TIER fin2_w, fin2_d; the pitch is context_plan
  PLAIN_MULLION).
- Floor lines: z = lobbyTop + j * floorStep for j = 0, 1, ... while z < top. A floor line inside a clear band
  (z0 < z < z1 for some band: a double-height sky floor's view) gets nothing. Every other floor line gets, per facet
  of envelope(z), one slab-edge chord ([slabFinish] F:SlabEdge, 2 * [edge] tall centred on z, from [set] into the
  glass out to [slabOut] past the outline) and one spandrel ([spandrelFinish] P:Fin, [spandrel] tall under the slab
  edge, its top set [set] into the slab edge, from [set] into the glass out [spandrelOut]).
- Lit floors: floor j is lit when mix(seed, j) < [lit] * [hashMod], z + floorStep < top, and the floor (z to
  z + floorStep) touches no clear band (z < z1 and z + floorStep > z0). A lit floor gets per facet one panel
  ([litFinish] P:Glow, named [panelName]) and [people] people ([personFinish] P:Hood, named [personName]), both in
  front of the glass line, as Context.luau's floorLine (F:TowerGlass is opaque): the panel [litT] out from [set] into
  the glass, from zb = z + [edge] to zt = z + floorStep - [edge] - [spandrel], its ends clear of the facet edges (Panel
  ends, below); its people in front of it out to [personD] (from [set] into it), standing on zb. Both are built at
  their finish's own Transparency and Color, the lit look CityLights keeps.
- Panel ends (no effect on the count). The panel's lines lie panelIn = [glassIn] + ([set] - [litT]) / 2 inside the
  outline at zb and at zt. On each line L, a corner v's margin is e = [finW] / cos(h) + ([set] + [litT]) / 2
  * tan(h) + [set], h half the line's turn at v (c = the dot of v's two facet normals, cos(h) = sqrt((1 + c) / 2),
  tan(h) = sqrt((1 - c) / (1 + c))): a mitred edge member's half width along the facet, as much again for its
  drift off the line's corner where the facets turn between rings (GUST's twist: the member runs straight between
  the rings' mitred corners), its slant across the panel's depth, and a coplanar step. For facet k:
  a_L = e(k) / chord_L, b_L = 1 - e(k + 1) / chord_L; a = max over both lines, b = min; the panel is centred at
  fraction (a + b) / 2 of the facet on both lines and is (b - a) * min(chord at zb, chord at zt) wide, so neither end
  meets an edge member (check_panels).
- People (where they stand; no effect on the count). Insets from the outline: the people's centre line
  personIn = [glassIn] + ([set] - [litT] - [personD]) / 2, the mullions' mullionIn = [glassIn] + [set] - [fin2D] / 2;
  margin = max([finW], [fin2W]) / 2 + [set] + |personIn - mullionIn|. For facet k: the grid is 0, 1 and every
  mullion fraction q / (m + 1) of each section the band zb..zt overlaps (z0 < zt and zHi > zb, m that section's
  count for facet k), sorted, each once; the bays are its consecutive pairs (lo, hi). Each person p = 1..people in
  turn takes the widest bay no one has taken (among bays within [bayTie] of that width, the one whose centre
  (lo + hi) / 2 lies nearest (p - 0.5) / people, then the lower index; when all are taken the taking starts over).
  The c people of one bay split it into c equal parts, the i-th of them (in p order) centred at fraction
  lo + (hi - lo) * (i - 0.5) / c of the facet (on the people's lines at zb and zt). Person p of facet k on floor j:
  n = 2 * ((j * sides + (k - 1)) * people + (p - 1)); width = min(personW[1] + (personW[2] - personW[1])
  * mix(seed, n) / hashMod, (hi - lo) * chord / c - 2 * margin), chord the facet's length on the people's line at
  zb; height = personH[1] + (personH[2] - personH[1]) * mix(seed, n + 1) / hashMod. So no person meets a mullion
  or a facet edge (checks: check_people). Panels and people go in the tower's model with the context's
  names (context_plan CITY panel, person), so the city's lights client finds them; a panel and its people share
  their bottom (within [keyStep], CITY key_step). No other part of the towers takes those names or any of
  [reservedNames] (CITY features, which CityLights switches too).
- mix(seed, n): x = (seed + n * [hashStride]) % [hashMod]; x = (x * [hashMul]) % [hashMod]; twice; returns x.
  Integers below 2^53 throughout, so Luau's float % is exact. seed = context_plan SEED + the tower's ordinal (1, 2, 3).
- Count per tower = glass 4 a piece + sides a section + mullions + 2 * sides a floor line outside the clear bands
  + lit floors * sides * (1 + people).

The galleries (bespoke rows; answer 6): a walkable glazed gallery from the drum to each tower on the gallery's axis
(the archive box's yaw). The drum end: s2's glazing is a regular DRUM_SIDES-gon with a vertex on each gallery axis,
its outer face GALLERY_START_M from the centre at the vertices; every gallery part ends [SET] off that faceted face
(drum_u), so nothing meets it with a flat cut. To the tower's base polygon:
- floor slab (P:Stone, the house lobby floor) from the archive's ground slab bottom to the floor (both scene
  constants), to the farthest point the base polygon crosses the gallery's width (no gap outside the tower); at the
  drum, per facet a box and a wedge on the facet (drum_fill);
- roof slab (P:Concrete), its top at the archive box's top, ROOF_SLAB_T thick, notched round the portal jambs
  (stadium.portal_jamb, s2's piers, which rise through it), to the same far end; at the drum as the floor;
- clear glass walls (P:Glass, GALLERY_GLASS_T, outer face on the archive's half width) between P:Fin mullions at the
  house pitch, each wall ending where its line meets the base polygon, interrupted round the jambs; at the drum
  each wall's run starts square at the facet's nearest point across its own depth (a gap of at most the facet's
  slope over that depth, reported by the check);
- under the roof along each wall the house ceiling cove (Fitout.cove: ledge, lip, hidden Glow strip, a Cove light),
  starting at the drum as the walls do;
- a P:Brass recessed line along each roof edge, clear of s2's fin band on the roof;
- a P:Brass movement joint on the floor along the drum's facets, one member a facet.
The drum end stays open (s2's entrance). Galleries table, per gallery for the lobby and s2: {key, sourceId, tower,
origin {x, y}, yaw, axisDeg, u0 (the drum end on the axis), uFar, uWall {left, right}, uWallStart {left, right},
drum {sides, vertexR}, halfWidth, floorTop, ceiling, roofTop}; a point (u, v) of a gallery is origin + u * (cos yaw,
sin yaw) + v * (-sin yaw, cos yaw).
The foundations (P:Concrete, structural): the archive's raft at its size, footprint and yaw, sunk so its top meets
the ground slab's bottom (foundation_top, a deviation: the gallery floor and the lobby floors sit on it with no
coplanar face; the archive puts its top at the street).
"""
import math
import re
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_rows as SR  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_heads as TH  # noqa: E402
from kit_source import kit_text  # noqa: E402

CP = runpy.run_path(str(HERE / "context_plan.py"), run_name="notmain")
SG = runpy.run_path(str(HERE / "skygarden_plan.py"), run_name="notmain")   # the house guard (the Sky Garden's)
TIER, DETAIL, CITY = CP["TIER"], CP["DETAIL"], CP["CITY"]

# ---------------------------------------------------------------------------------------------------- house values
FLOOR = CP["OWN_TOWER_FLOOR"]                       # the house floor step (Plan Z_MAIN - Z_LOWER)
LOBBY_TOP = CP["OWN"]["lobby_floors"] * FLOOR       # the house lobby's double height (the own tower's podium)
MULLION_PITCH = CP["PLAIN_MULLION"]                 # the house's mullion spacing on a plain curtain wall
FACADE_SEED = CP["SEED"]                            # per-tower seeds derive from it, as the city's
_KIT = kit_text()


def kit_scalar(name):
    """A plain number of Kit.Detail in Kit's text (as district_plan.kit_scalar)."""
    return float(re.search(r"^\t" + name + r" = (-?[\d.]+),", _KIT, re.M).group(1))


SEAM_W = kit_scalar("SEAM_W")
SET = 2 * SEAM_W / 10          # Kit.Detail.COPLANAR_SET: 2 * COPLANAR_TOL, COPLANAR_TOL = JOINT_TOL = SEAM_W / 10
KIT_GLASS_T = kit_scalar("GLASS_T")
MULLION_W = kit_scalar("MULLION")           # Kit.Detail.MULLION: a mullion's face width
MULLION_D = 2 * KIT_GLASS_T                 # Kit.Detail.MULLION_D: twice the glass
BRASS_LINE = kit_scalar("BRASS_LINE")
BRASS_LINE_D = kit_scalar("BRASS_LINE_D")
COVE_D = kit_scalar("COVE_D")
COVE_DROP = kit_scalar("COVE_DROP")
COVE_T = kit_scalar("WALL_SHELF_T")         # Kit.Detail.COVE_T = WALL_SHELF_T
GLOW_W = kit_scalar("GLOW_W")
DIFFUSER_T = kit_scalar("DIFFUSER_T")

# ---------------------------------------------------------------------------------------------------- names
GROUP = TR.GROUP
ATTR_SOURCE, ATTR_GROUP, ATTR_COMPONENT, ATTR_PLACEMENT = (  # SeoulNames.Attr's names
    "SourceObjectId", "SemanticGroup", "ComponentType", "PlacementGroup")
P, F = SR.FINISH_PALETTE, SR.FINISH_CONTEXT
FIN_GLASS, FIN_CLEAR, FIN_FIN, FIN_SLAB = F + "TowerGlass", P + "Glass", P + "Fin", F + "SlabEdge"
FIN_GLOW, FIN_HOOD, FIN_BRASS = P + "Glow", P + "Hood", P + "Brass"
FIN_CONCRETE, FIN_STONE = P + "Concrete", P + "Stone"   # Stone: the house lobby floor (Shophouse's LobbyFloor)
LIGHT_COVE = SR.LIGHT_KIT + "Cove"          # Kit.Light.Cove, as Fitout.cove lights its strip
ROLE_FOUNDATION, ROLE_POST, ROLE_LINTEL, ROLE_JAMB = (
    "tower_foundation", "aperture_post", "aperture_lintel", "portal_jamb")

# The towers (answer 26): key, letter, Korean and English names, the archive's loft, foundation and gallery, and the
# gallery's model (s2's entrance keys). Order: A, B, C; the ordinal (1-based) seeds the facade.
TOWERS = (
    ("Needle", "A", "바늘", "NEEDLE", "skyscrapers.tower_mass_A.001", "skyscrapers.tower_foundation.001",
     "skyscrapers.podium_gallery.001", "GalleryA"),
    ("Gust", "B", "바람", "GUST", "skyscrapers.tower_mass_B.001", "skyscrapers.tower_foundation.002",
     "skyscrapers.podium_gallery.002", "GalleryB"),
    ("SkyGate", "C", "하늘문", "SKY GATE", "skyscrapers.tower_mass_C.001", "skyscrapers.tower_foundation.003",
     "skyscrapers.podium_gallery.003", "GalleryC"),
)
FRAME_IDS = ("skyscrapers.aperture_post.001", "skyscrapers.aperture_post.002", "skyscrapers.aperture_lintel.001")
MODULES = ("seoul_towers_frame", "seoul_towers_lobby", "seoul_towers_sky")   # the towers' modules, run in this order
CLEAR_BANDS = "ClearBands"                                                   # a module's clear bands table key
NESTED_TABLES = ("Lifts",)   # tables the modules share as {towerKey: {floorKey: row}}, merged a floor at a time

# ---------------------------------------------------------------------------------------------------- decisions
FACADE_DIGITS = 3            # seoul_plan.DIGITS: the generated tables' places; rings are rounded so the count sees
                             # the numbers Luau reads
CHUNK_CAP = 1000             # seoul_plan.CHUNK: parts a chunk model holds at most (the brief's "about 1,000")
MAX_SIZE = 2048              # Roblox's largest part size on any axis
MIN_SIZE = TR.MIN_LEG        # the smallest part side a check accepts (the helpers' degenerate limit)
SNAP = 10 ** -FACADE_DIGITS  # gallery cut points closer than the tables' places are one (the jambs' archive centres
                             # differ in their fourth decimal)
HASH_MOD = 2147483647        # mix(): the Park-Miller modulus (2^31 - 1), integers stay below 2^53 in Luau
HASH_MUL = 48271             # mix(): the Park-Miller multiplier
HASH_STRIDE = 7919           # mix(): spreads consecutive n before the two rounds (a prime)
BAY_TIE = 1e-3               # person_bays: bay widths (facet fractions) this close are equal (an even grid's
                             # q / (m + 1) steps differ in their last bits); 1e-3 survives the export's 3-place rounding
ARCHIVE_ORIGIN_M = (0.0, 0.0)   # the archive's origin, the audience floor's centre: the galleries' radial axis
GALLERY_START_M = 74.81      # s2's drum glazing: its outer face at the polygon's vertices (seoul-s2 58db2a2b)
DRUM_SIDES = 120             # s2's drum glazing: a 120-gon on the 3-degree grid, a vertex on each gallery axis
FIN_BAND_OUT_M = 75.6        # s2's fins stand on the gallery roof from GALLERY_START_M to here: nothing of ours there
GALLERY_GLASS_T = 0.4        # s4's decision with s2: the gallery's glass, inner face this far inside the half width
ROOF_SLAB_T = 2              # s4's decision: the gallery roof slab, its top at the archive's 6.2 m
JOINT_STRIP_W = BRASS_LINE   # the movement joint's width across the floor: the house's brass line height
MIN_BAY = 2 * MULLION_W      # a wall run shorter than its two end posts gets no glass (a check fails instead)
GALLERY_COMPONENT = dict(floor="floor_slab", roof="roof_slab", glass="glazing", mullion="mullion")
HOUSE_ROLE = dict(brass="gallery_brass_line", cove="gallery_cove", joint="gallery_movement_joint",
                  guard="gallery_stair_guard")
CLEAR_PRIMARY = CP["P"]["CLEAR_PRIMARY"]   # the house's primary route width, kept along each gallery past s5's heads
GUARD_NAMES = dict(n_shoe="GuardShoe", n_guard="GuardGlass", n_rail="GuardRail", n_trim="LandingTrim")
COVE_NAMES = ("CoveLedge", "CoveLip", "CoveGlow")   # Fitout.cove's part names

# Answer 39 item 2 (the approved landmarks) and the brief's loft tops, quoted for the checks only.
APPROVED_CENTRES = dict(Needle=(2183, -200), Gust=(1458, -619), SkyGate=(1458, 219))
CENTRE_TOL = 1
EXPECTED_TOPS = dict(Needle=3333.3, Gust=3000.0, SkyGate=2333.3)
SKY_GATE_FRAME_TOP = 2671.7
TOP_TOL = 0.5


# ---------------------------------------------------------------------------------------------------- the towers
def _round(v):
    return round(v, FACADE_DIGITS)


def tower_records(ctx, rows=None):
    out = []
    for ordinal, (key, letter, ko, en, mass, _, _, _) in enumerate(TOWERS, start=1):
        obj = ctx.objects[mass]
        rings = []
        for ring in obj["geometry"]["rings_m"]:
            z = _round(ctx.z(ring[0][2]))
            pts = []
            for x, y, _ in ring:
                px, py = ctx.xy(x, y)
                pts.append((_round(px), _round(py)))
            rings.append((z, pts))
        base = rings[0][1]
        centre = (_round(sum(p[0] for p in base) / len(base)), _round(sum(p[1] for p in base) / len(base)))
        model = 0
        if rows is not None:
            model = rows.model(key, 0, SR.STREAM_PERSISTENT, attrs={
                ATTR_SOURCE: mass, ATTR_GROUP: GROUP, ATTR_COMPONENT: "tower", ATTR_PLACEMENT: key})
        out.append(dict(key=key, letter=letter, nameKo=ko, nameEn=en, sourceId=mass, centre=centre,
                        sides=len(base), rings=rings, top=rings[-1][0], seed=FACADE_SEED + ordinal, model=model))
    return out


def envelope(record, z):
    rings = record["rings"]
    if not rings[0][0] <= z <= rings[-1][0]:
        raise ValueError(f"seoul_towers.envelope: z {z} is outside {record['key']}'s loft")
    for i in range(len(rings) - 1):
        (za, a), (zb, b) = rings[i], rings[i + 1]
        if za <= z <= zb:
            t = (z - za) / (zb - za)
            return [(p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t) for p, q in zip(a, b)]
    raise ValueError(f"seoul_towers.envelope: {record['key']}'s rings don't rise")


# ---------------------------------------------------------------------------------------------------- the facade
def mix(seed, n):
    x = (seed + n * HASH_STRIDE) % HASH_MOD
    x = (x * HASH_MUL) % HASH_MOD
    return (x * HASH_MUL) % HASH_MOD


def _in_band(z, bands):
    return any(b["z0"] < z < b["z1"] for b in bands)


def _touches_band(z0, z1, bands):
    return any(z0 < b["z1"] and z1 > b["z0"] for b in bands)


def facade_sections(record):
    """(z0, zHi, i) per section of the facade rule (0-based ring index i)."""
    out = []
    rings = record["rings"]
    for i in range(len(rings) - 1):
        z_hi = rings[i + 1][0]
        if z_hi > LOBBY_TOP:
            out.append((max(rings[i][0], LOBBY_TOP), z_hi, i))
    return out


def glass_cuts(z0, z_hi, bands):
    return sorted({e for b in bands for e in (b["z0"], b["z1"]) if z0 < e < z_hi})


def mullions(w):
    return max(0, math.floor(w / MULLION_PITCH + 0.5) - 1)


def floor_lines(record):
    out = []
    j = 0
    z = LOBBY_TOP
    while z < record["top"]:
        out.append((j, z))
        j += 1
        z = LOBBY_TOP + j * FLOOR
    return out


def is_lit(record, j, z, bands):
    return (mix(record["seed"], j) < TIER["lit"] * HASH_MOD and z + FLOOR < record["top"]
            and not _touches_band(z, z + FLOOR, bands))


def facade_count(record, bands):
    """The facade rule's part count (module docstring), with its parts by family."""
    n = record["sides"]
    fam = dict(glass=0, edges=0, mullions=0, slabs=0, spandrels=0, lit=0, people=0)
    for z0, z_hi, _ in facade_sections(record):
        fam["glass"] += n * 4 * (len(glass_cuts(z0, z_hi, bands)) + 1)
        fam["edges"] += n
        low = envelope(record, z0)
        for k in range(n):
            a, b = low[k], low[(k + 1) % n]
            dx, dy = b[0] - a[0], b[1] - a[1]
            fam["mullions"] += mullions(math.sqrt(dx * dx + dy * dy))
    for j, z in floor_lines(record):
        if not _in_band(z, bands):
            fam["slabs"] += n
            fam["spandrels"] += n
        if is_lit(record, j, z, bands):
            fam["lit"] += n
            fam["people"] += n * TIER["people"]
    return sum(fam.values()), fam


# ---------------------------------------------------------------------------------------------------- people
# Where the facade's people stand (the rule's "People" paragraph): pure functions of the record, mirrored in Luau.
def _normals(poly):
    """Each facet's outward unit normal (facet k from vertex k to k + 1), as SeoulTowersFacade's normals."""
    n = len(poly)
    area = sum(poly[k][0] * poly[(k + 1) % n][1] - poly[(k + 1) % n][0] * poly[k][1] for k in range(n))
    sgn = 1 if area >= 0 else -1
    out = []
    for k in range(n):
        dx, dy = poly[(k + 1) % n][0] - poly[k][0], poly[(k + 1) % n][1] - poly[k][1]
        ln = math.sqrt(dx * dx + dy * dy)
        out.append((sgn * dy / ln, -sgn * dx / ln))
    return out


def inset(poly, d):
    """The polygon d inside (negative: outside), each vertex mitred between its facets' normals (as the Luau's)."""
    ns = _normals(poly)
    n = len(poly)
    out = []
    for k in range(n):
        b, a = ns[k - 1], ns[k]
        f = 1 / (1 + b[0] * a[0] + b[1] * a[1])
        out.append((poly[k][0] - (b[0] + a[0]) * f * d, poly[k][1] - (b[1] + a[1]) * f * d))
    return out


def _chord(poly, k):
    a, b = poly[k], poly[(k + 1) % len(poly)]
    dx, dy = b[0] - a[0], b[1] - a[1]
    return math.sqrt(dx * dx + dy * dy)


def depths():
    """The facade's line insets from the outline (SeoulTowersFacade's): the people's centre line, the mullions'
    centre line, the facet edges' centre line, and the margin a person keeps from a member's centre line."""
    L = DETAIL["floor"]
    person = TIER["glass_in"] + (SET - L["lit_t"] - L["person_d"]) / 2
    mullion = TIER["glass_in"] + SET - TIER["fin2_d"] / 2
    edge = SET + TIER["fin_d"] / 2
    margin = max(TIER["fin_w"], TIER["fin2_w"]) / 2 + SET + abs(person - mullion)
    panel = TIER["glass_in"] + (SET - L["lit_t"]) / 2
    return dict(person=person, mullion=mullion, edge=edge, margin=margin, panel=panel, panel_t=SET + L["lit_t"])


def corner_margin(poly, v):
    """A lit panel's margin at corner v of its line (the rule's "Panel ends")."""
    ns = _normals(poly)
    c = ns[v - 1][0] * ns[v][0] + ns[v - 1][1] * ns[v][1]
    cos_h, tan_h = math.sqrt((1 + c) / 2), math.sqrt((1 - c) / (1 + c))
    return TIER["fin_w"] / cos_h + depths()["panel_t"] / 2 * tan_h + SET


def panel_span(lo, hi, k):
    """Facet k's (0-based) lit panel on its lines at zb (lo) and zt (hi): (centre fraction, width)."""
    k1 = (k + 1) % len(lo)
    a = max(corner_margin(L, k) / _chord(L, k) for L in (lo, hi))
    b = min(1 - corner_margin(L, k1) / _chord(L, k) for L in (lo, hi))
    return (a + b) / 2, (b - a) * min(_chord(lo, k), _chord(hi, k))


def lit_band(z):
    """A lit floor's panel band at floor line z: (bottom, top)."""
    L = DETAIL["floor"]
    return z + L["edge"], z + FLOOR - L["edge"] - TIER["spandrel"]


def person_grid(record, k, zb, zt):
    """Facet k's (0-based) member fractions over the band zb..zt: 0, 1 and every mullion fraction q / (m + 1) of each
    section the band overlaps (z0 < zt and zHi > zb), sorted, each once."""
    n = record["sides"]
    fr = {0.0, 1.0}
    for z0, z_hi, _ in facade_sections(record):
        if z0 < zt and z_hi > zb:
            low = envelope(record, z0)
            a, b = low[k], low[(k + 1) % n]
            dx, dy = b[0] - a[0], b[1] - a[1]
            m = mullions(math.sqrt(dx * dx + dy * dy))
            fr |= {q / (m + 1) for q in range(1, m + 1)}
    return sorted(fr)


def person_bays(bays, people):
    """Each person's bay index (0-based), p = 1..people in turn: the widest bay no one has taken yet, among bays within
    BAY_TIE of that width the one whose centre lies nearest (p - 0.5) / people of the facet (then the lower index);
    when every bay is taken, the taking starts over (people then share bays)."""
    picks, taken = [], set()
    for p in range(1, people + 1):
        free = [b for b in range(len(bays)) if b not in taken]
        if len(free) == 0:
            taken = set()
            free = list(range(len(bays)))
        widest = max(bays[b][1] - bays[b][0] for b in free)
        target = (p - 0.5) / people
        best = None
        for b in free:
            if bays[b][1] - bays[b][0] >= widest - BAY_TIE:
                d = abs((bays[b][0] + bays[b][1]) / 2 - target)
                if best is None or d < best[0]:
                    best = (d, b)
        picks.append(best[1])
        taken.add(best[1])
    return picks


def person_slots(record, j, z, k):
    """The people of floor j (line z) on facet k (0-based): [(fraction, width, height)] for p = 1..people, in the bays
    person_bays picks among the grid's consecutive pairs; the c people of one bay split it into c equal parts, the i-th
    (in p order) centred in part i; a width is the hashed width, at most the part's length on the people's line (the
    chord of facet k at zb) less the margin at each side."""
    zb, zt = lit_band(z)
    grid = person_grid(record, k, zb, zt)
    bays = list(zip(grid, grid[1:]))
    people = TIER["people"]
    picks = person_bays(bays, people)
    chord = _chord(inset(envelope(record, zb), depths()["person"]), k)
    L = DETAIL["floor"]
    (w0, w1), (h0, h1) = L["person_w"], L["person_h"]
    out = []
    for p in range(1, people + 1):
        lo, hi = bays[picks[p - 1]]
        mates = [q for q in range(1, people + 1) if picks[q - 1] == picks[p - 1]]
        c, i = len(mates), mates.index(p) + 1
        room = (hi - lo) * chord / c - 2 * depths()["margin"]
        n = 2 * ((j * record["sides"] + k) * people + (p - 1))
        w = min(w0 + (w1 - w0) * mix(record["seed"], n) / HASH_MOD, room)
        h = h0 + (h1 - h0) * mix(record["seed"], n + 1) / HASH_MOD
        out.append((lo + (hi - lo) * (i - 0.5) / c, w, h))
    return out


def facade_detail():
    L = DETAIL["floor"]
    return dict(
        glassFinish=FIN_GLASS, clearFinish=FIN_CLEAR, edgeFinish=FIN_FIN, slabFinish=FIN_SLAB,
        spandrelFinish=FIN_FIN, litFinish=FIN_GLOW, personFinish=FIN_HOOD,
        glassT=KIT_GLASS_T, glassIn=TIER["glass_in"], finW=TIER["fin_w"], finD=TIER["fin_d"],
        fin2W=TIER["fin2_w"], fin2D=TIER["fin2_d"], mullionPitch=MULLION_PITCH, slabOut=TIER["slab_out"],
        spandrel=TIER["spandrel"], edge=L["edge"], spandrelOut=L["spandrel_out"], litT=L["lit_t"],
        personW=list(L["person_w"]), personH=list(L["person_h"]), personD=L["person_d"], people=TIER["people"],
        lit=TIER["lit"], set=SET, hashMod=HASH_MOD, hashMul=HASH_MUL, hashStride=HASH_STRIDE,
        panelName=CITY["panel"], personName=CITY["person"], keyStep=CITY["key_step"],
        reservedNames=sorted(CITY["features"]), chunkCap=CHUNK_CAP, group=GROUP, minLeg=TR.MIN_LEG,
        unitEps=TR.UNIT_EPS, bayTie=BAY_TIE)


def facade_table(record, bands):
    rings = [dict(z=z, v=[c for p in pts for c in p]) for z, pts in record["rings"]]
    return dict(key=record["key"], letter=record["letter"], nameKo=record["nameKo"], nameEn=record["nameEn"],
                sourceId=record["sourceId"], centre=dict(x=record["centre"][0], y=record["centre"][1]),
                sides=record["sides"], rings=rings, floorStep=FLOOR, lobbyTop=LOBBY_TOP, top=record["top"],
                seed=record["seed"], model=record["model"], clearBands=[dict(b) for b in bands])


# ---------------------------------------------------------------------------------------------------- foundations
def box_parts(ctx, obj):
    """(centre (x, y, z), size (sx, sy, sz), yaw) of an archive box in plan studs."""
    g = obj["geometry"]
    x, y = ctx.xy(g["center"][0], g["center"][1])
    sx, sy, sz = (ctx.studs(s) for s in g["size"])
    return (x, y, ctx.z(g["center"][2])), (sx, sy, sz), ctx.yaw(g["rotation_z_deg"])


def foundation_top(ctx):
    return ctx.z(ctx.constants["ground_slab_bottom"])


def add_foundation(ctx, rows, record, fid):
    (x, y, _), (sx, sy, sz), yaw = box_parts(ctx, ctx.objects[fid])
    m = rows.meta(fid, GROUP, "foundation", record["key"])
    return rows.box(x, y, foundation_top(ctx) - sz / 2, sx, sy, sz, yaw, finish=FIN_CONCRETE, meta=m,
                    flags=SR.FLAG_STRUCTURAL, model=record["model"])


# ---------------------------------------------------------------------------------------------------- galleries
class Frame:
    """A gallery's frame: u along its axis from the archive's origin, v across (left positive), plan studs."""

    def __init__(self, ctx, yaw):
        self.o = ctx.xy(*ARCHIVE_ORIGIN_M)
        self.yaw = yaw
        self.d = (math.cos(math.radians(yaw)), math.sin(math.radians(yaw)))
        self.n = (-self.d[1], self.d[0])

    def plan(self, u, v):
        return (self.o[0] + u * self.d[0] + v * self.n[0], self.o[1] + u * self.d[1] + v * self.n[1])

    def uv(self, p):
        dx, dy = p[0] - self.o[0], p[1] - self.o[1]
        return (dx * self.d[0] + dy * self.d[1], dx * self.n[0] + dy * self.n[1])

    def box(self, rows, u0, u1, v0, v1, z0, z1, **kw):
        cx, cy = self.plan((u0 + u1) / 2, (v0 + v1) / 2)
        return rows.box(cx, cy, (z0 + z1) / 2, u1 - u0, v1 - v0, z1 - z0, self.yaw, **kw)


def entry_u(poly, v):
    """The least u where the line at v crosses the polygon ((u, v) points), or None."""
    best = None
    for k in range(len(poly)):
        (ua, va), (ub, vb) = poly[k], poly[(k + 1) % len(poly)]
        if (va - v) * (vb - v) > 0 or va == vb:
            continue
        u = ua + (ub - ua) * (v - va) / (vb - va)
        best = u if best is None else min(best, u)
    return best


def jamb_rects(ctx, frame, u_lo, u_hi, half):
    """The portal jambs' (u0, u1, v0, v1) in the frame, grown by SET, that meet the gallery's footprint."""
    out = []
    for obj in ctx.role(ROLE_JAMB):
        g = obj["geometry"]
        a = math.radians(g["rotation_z_deg"])
        hx, hy = g["size"][0] / 2, g["size"][1] / 2
        pts = []
        for sx in (-1, 1):
            for sy in (-1, 1):
                x = g["center"][0] + sx * hx * math.cos(a) - sy * hy * math.sin(a)
                y = g["center"][1] + sx * hx * math.sin(a) + sy * hy * math.cos(a)
                pts.append(frame.uv(ctx.xy(x, y)))
        r = (min(p[0] for p in pts) - SET, max(p[0] for p in pts) + SET,
             min(p[1] for p in pts) - SET, max(p[1] for p in pts) + SET)
        if r[0] < u_hi and r[1] > u_lo and r[2] < half and r[3] > -half:
            out.append(r)
    return out


def free_runs(u0, u1, v0, v1, obstacles):
    """The u runs between u0 and u1 that no obstacle covering any of v0..v1 interrupts."""
    cuts = sorted((r[0], r[1]) for r in obstacles if r[2] < v1 and r[3] > v0 and r[0] < u1 and r[1] > u0)
    runs, a = [], u0
    for c0, c1 in cuts:
        if c0 - a > SNAP:
            runs.append((a, c0))
        a = max(a, c1)
    if u1 - a > SNAP:
        runs.append((a, u1))
    return runs


def free_spans(v0, v1, u0, u1, obstacles):
    """The v spans across v0..v1 that no obstacle covering u0..u1 interrupts."""
    flipped = [(r[2], r[3], r[0], r[1]) for r in obstacles]
    return free_runs(v0, v1, u0, u1, flipped)


def drum_u(g, v, extra=SET):
    """u of the drum glazing's outer face, offset `extra` outward along each facet's normal, at v in the gallery's
    frame: the regular DRUM_SIDES-gon with a vertex on the axis, its vertices at radius g["drum_r"]."""
    step = 2 * math.pi / DRUM_SIDES
    r = (g["drum_r"] * math.cos(step / 2) + extra) / math.cos(step / 2)
    a = abs(v)
    i = 0
    while r * math.sin((i + 1) * step) <= a:
        i += 1
    u0, v0 = r * math.cos(i * step), r * math.sin(i * step)
    u1, v1 = r * math.cos((i + 1) * step), r * math.sin((i + 1) * step)
    return u0 + (u1 - u0) * (a - v0) / (v1 - v0)


def drum_breaks(g, v0, v1, extra=SET):
    """v0, v1 and the drum polygon's vertices (offset `extra`) between them, in order."""
    step = 2 * math.pi / DRUM_SIDES
    r = (g["drum_r"] * math.cos(step / 2) + extra) / math.cos(step / 2)
    out = {v0, v1}
    i = 0
    while r * math.sin(i * step) < max(abs(v0), abs(v1)):
        for vi in (r * math.sin(i * step), -r * math.sin(i * step)):
            if v0 + SNAP < vi < v1 - SNAP:
                out.add(vi)
        i += 1
    return sorted(out)


def drum_start(g, v0, v1):
    """The least u past the drum's face (and its joint) over v0..v1: a box starting here clears every facet."""
    return drum_u(g, 0 if v0 <= 0 <= v1 else min(abs(v0), abs(v1)))


def drum_fill(rows, frame, g, v0, v1, z0, z1, u_box, **kw):
    """The slab between the drum's facets (SET off their outer face) and u_box across v0..v1: per facet a box from
    the facet's farther end to u_box and a wedge on the facet itself (its right angle at that end's u)."""
    vs = drum_breaks(g, v0, v1)
    zm = (z0 + z1) / 2
    for va, vb in zip(vs, vs[1:]):
        (u_lo, v_lo), (u_hi, v_hi) = sorted(((drum_u(g, va), va), (drum_u(g, vb), vb)))
        if u_box - u_hi > SNAP:
            frame.box(rows, u_hi, u_box, va, vb, z0, z1, **kw)
        if u_hi - u_lo > SNAP:
            corner, a, b = ((*frame.plan(u, v), zm) for u, v in ((u_hi, v_lo), (u_hi, v_hi), (u_lo, v_lo)))
            TR.right_triangle(rows, corner, a, b, z1 - z0, **kw)


def gallery_wall(rows, frame, side, u1, g, obstacles, metas):
    """One side's glazing and mullions, then its cove, each from the drum's facet to u1 round the obstacles; False
    when a run is too short."""
    outer = side * g["half"]
    v_mid = side * (g["half"] - GALLERY_GLASS_T / 2)
    face = side * (g["half"] - GALLERY_GLASS_T / 2 - MULLION_D / 2)  # the mullions' inner face: the cove's wall
    span = sorted((outer + side * (MULLION_D - GALLERY_GLASS_T) / 2, face))   # the mullions' depth, both faces
    cove = sorted((face, face - side * COVE_D))
    ok = True
    cove_obs = obstacles + TH.band_rects(g["shafts"], cove[0], cove[1], SET)
    for a, b in free_runs(drum_start(g, *cove), u1, cove[0], cove[1], cove_obs):
        gallery_cove(rows, frame, side, face, a, b, g, metas["cove"])
    wall_obs = obstacles + TH.band_rects(g["shafts"], span[0], span[1], SET)
    for a, b in free_runs(drum_start(g, *span), u1, span[0], span[1], wall_obs):
        if b - a < MIN_BAY:
            ok = False
            continue
        bays = max(1, round((b - a) / MULLION_PITCH))
        posts = [a + MULLION_W / 2 + (b - a - MULLION_W) * q / bays for q in range(bays + 1)]
        for p in posts:
            frame.box(rows, p - MULLION_W / 2, p + MULLION_W / 2, v_mid - MULLION_D / 2, v_mid + MULLION_D / 2,
                      g["floor"], g["ceiling"], finish=FIN_FIN, meta=metas["mullion"], flags=SR.FLAG_STRUCTURAL,
                      model=g["model"])
        for p, q in zip(posts, posts[1:]):
            vs = sorted((outer, outer - side * GALLERY_GLASS_T))
            frame.box(rows, p + MULLION_W / 2, q - MULLION_W / 2, vs[0], vs[1], g["floor"], g["ceiling"],
                      finish=FIN_CLEAR, meta=metas["glass"], flags=SR.FLAG_STRUCTURAL, model=g["model"])
    return ok


def gallery_cove(rows, frame, side, face, a, b, g, meta):
    """Fitout.cove off the wall face at v = face, reaching into the gallery, hung under the ceiling."""
    z_ledge = g["ceiling"] - COVE_DROP

    def off(d0, d1, z0, z1, finish, flags):
        vs = sorted((face - side * d0, face - side * d1))
        return frame.box(rows, a, b, vs[0], vs[1], z0, z1, finish=finish, meta=meta, flags=flags, model=g["model"])

    ledge = off(0, COVE_D, z_ledge, z_ledge + COVE_T, FIN_CONCRETE, SR.FLAG_STRUCTURAL)
    lip = off(COVE_D - COVE_T, COVE_D, z_ledge + COVE_T, g["ceiling"] - COVE_DROP / 2, FIN_CONCRETE,
              SR.FLAG_STRUCTURAL)
    glow = off(COVE_D - COVE_T - GLOW_W, COVE_D - COVE_T, z_ledge + COVE_T, z_ledge + COVE_T + DIFFUSER_T, FIN_GLOW,
               SR.FLAG_DECOR + SR.FLAG_NO_SHADOW)
    for part, name in zip((ledge, lip, glow), COVE_NAMES):
        rows.name(part, name)
    rows.light(glow, LIGHT_COVE, "", 0, 0, 0, "", shadows=True)


def gallery_geometry(ctx, record, gid):
    """The gallery's frame and its measures: (frame, g) with g's u, v and z values in studs."""
    obj = ctx.objects[gid]
    geo = obj["geometry"]
    frame = Frame(ctx, ctx.yaw(geo["rotation_z_deg"]))
    poly = [frame.uv(p) for p in record["rings"][0][1]]
    half = ctx.studs(geo["size"][1]) / 2
    roof_top = ctx.z(geo["center"][2] + geo["size"][2] / 2)
    walls = {s: entry_u(poly, s * half) for s in (-1, 1)}
    inside = [u for u, v in poly if -half < v < half and u < frame.uv(record["centre"])[0]]
    far = max([w for w in walls.values() if w is not None] + inside)
    g = dict(half=half, floor=ctx.z(ctx.constants["floor_z"]), bottom=ctx.z(ctx.constants["ground_slab_bottom"]),
             roof_top=roof_top, ceiling=roof_top - ROOF_SLAB_T, drum_r=ctx.studs(GALLERY_START_M), far=far,
             walls=walls, fins=ctx.studs(FIN_BAND_OUT_M), axis_deg=geo["rotation_z_deg"])
    g["u0"] = drum_u(g, 0)
    return frame, g


def add_gallery(ctx, rows, ids, record, gid, gkey):
    frame, g = gallery_geometry(ctx, record, gid)
    g["model"] = rows.model(gkey, 0, SR.STREAM_ATOMIC, attrs={
        ATTR_SOURCE: gid, ATTR_GROUP: GROUP, ATTR_COMPONENT: "podium_gallery", ATTR_PLACEMENT: record["key"]})
    metas = {k: rows.meta(gid, GROUP, c, gkey) for k, c in GALLERY_COMPONENT.items()}
    for k, role in HOUSE_ROLE.items():
        metas[k] = rows.meta(ids.next(role), GROUP, role, gkey)
    u0, far, half = g["u0"], g["far"], g["half"]
    obstacles = jamb_rects(ctx, frame, u0, far, half)
    heads = TH.heads_uv(frame, record["letter"], half)
    g["shafts"] = [heads["shaft"]]
    floor = dict(finish=FIN_STONE, meta=metas["floor"], flags=SR.FLAG_STRUCTURAL, model=g["model"])
    TH.slab_minus(rows, frame, u0, far, -half, half, g["bottom"], g["floor"],
                  [TH.rect_poly(heads["cut"]), heads["shaft"]], **floor)
    TH.stair_guard(rows, frame, heads, g["floor"], guard_spec(g),
                   dict(meta=metas["guard"], flags=SR.FLAG_STRUCTURAL, model=g["model"]))
    drum_fill(rows, frame, g, -half, half, g["bottom"], g["floor"], u0, **floor)
    roof = dict(finish=FIN_CONCRETE, meta=metas["roof"], flags=SR.FLAG_STRUCTURAL, model=g["model"])
    drum_fill(rows, frame, g, -half, half, g["ceiling"], g["roof_top"], u0, **roof)
    roof_breaks = [u0]
    for e in sorted({e for r in obstacles for e in (r[0], r[1]) if u0 + SNAP < e < far - SNAP} | {far}):
        if e - roof_breaks[-1] > SNAP:
            roof_breaks.append(e)
    for a, b in zip(roof_breaks, roof_breaks[1:]):
        for v0, v1 in free_spans(-half, half, a + SNAP, b - SNAP, obstacles):
            frame.box(rows, a, b, v0, v1, g["ceiling"], g["roof_top"], **roof)
            for side in (-1, 1):
                edge = side * half
                if abs((v1 if side > 0 else v0) - edge) < SET:
                    gallery_brass(rows, frame, side, max(a, g["fins"]), min(b, g["walls"][side]), g, metas["brass"])
    ok = all(gallery_wall(rows, frame, s, g["walls"][s], g, obstacles, metas) for s in (-1, 1))
    gallery_joint(rows, frame, g, metas["joint"])
    starts = {s: drum_start(g, *sorted((s * g["half"], s * (g["half"] - GALLERY_GLASS_T / 2 - MULLION_D / 2))))
              for s in (-1, 1)}
    return dict(key=gkey, sourceId=gid, tower=record["key"], origin=dict(x=frame.o[0], y=frame.o[1]), yaw=frame.yaw,
                u0=u0, uFar=far, uWall=dict(left=g["walls"][1], right=g["walls"][-1]),
                uWallStart=dict(left=starts[1], right=starts[-1]), drum=dict(sides=DRUM_SIDES, vertexR=g["drum_r"]),
                halfWidth=half, floorTop=g["floor"], ceiling=g["ceiling"], roofTop=g["roof_top"],
                axisDeg=g["axis_deg"], jambs=len(obstacles), wallsOk=ok)


def guard_spec(g):
    """The house guard and the landing trim for TH.stair_guard (the Sky Garden's guard, as the sky floors')."""
    return dict(shoe=SG["GUARD"], shoe_h=SG["DECK_RISE"], glass=SG["GUARD_GLASS"], rail=SG["GUARD_RAIL"],
                rail_h=SG["GUARD_RAIL_H"], guard_h=SG["GUARD_H"], trim_w=BRASS_LINE, trim_t=BRASS_LINE_D, set=SET,
                wall_face=g["half"] - GALLERY_GLASS_T / 2 - MULLION_D / 2, stone=FIN_STONE, fin_glass=FIN_CLEAR,
                brass=FIN_BRASS, **GUARD_NAMES)


def gallery_joint(rows, frame, g, meta):
    """The brass movement joint on the floor along the drum's facets, its drum side SET off their outer face, between
    the walls' mullions."""
    inner = g["half"] - GALLERY_GLASS_T / 2 - MULLION_D / 2 - SET
    extra = SET + JOINT_STRIP_W / 2
    z = g["floor"] + BRASS_LINE_D / 2
    pts = [(*frame.plan(drum_u(g, v, extra), v), z) for v in drum_breaks(g, -inner, inner, extra)]
    for p0, p1 in zip(pts, pts[1:]):
        TR.member(rows, p0, p1, JOINT_STRIP_W, BRASS_LINE_D, finish=FIN_BRASS, meta=meta, flags=SR.FLAG_STRUCTURAL,
                  model=g["model"])


def gallery_brass(rows, frame, side, a, b, g, meta):
    """The recessed brass line along one roof edge, centred on the slab's side face."""
    if b <= a:
        return
    edge = side * g["half"]
    z = (g["ceiling"] + g["roof_top"]) / 2
    frame.box(rows, a, b, edge - BRASS_LINE_D / 2, edge + BRASS_LINE_D / 2, z - BRASS_LINE / 2, z + BRASS_LINE / 2,
              finish=FIN_BRASS, meta=meta, flags=SR.FLAG_DECOR, model=g["model"])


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


def section(ctx):
    rows = ctx.rows()
    ids = TR.HouseIds()
    towers = tower_records(ctx, rows)
    galleries = []
    for record, (_, _, _, _, _, fid, gid, gkey) in zip(towers, TOWERS):
        add_foundation(ctx, rows, record, fid)
        galleries.append(add_gallery(ctx, rows, ids, record, gid, gkey))
    extra = {}
    bands = {t["key"]: [] for t in towers}
    for stem, mod in load_modules():
        got = mod["add"](ctx, rows, towers)
        for key, value in got.items():
            if key == CLEAR_BANDS:
                for tkey, tb in value.items():
                    bands[tkey].extend(tb)
            elif key in NESTED_TABLES:
                merge_nested(extra.setdefault(key, {}), value, stem, key)
            elif key in extra:
                raise ValueError(f"seoul_towers: {stem} returns {key}, which another module already gave")
            else:
                extra[key] = value
    out = rows.tables()
    out.update(extra)
    out["Facade"] = dict(detail=facade_detail(), towers=[facade_table(t, bands[t["key"]]) for t in towers])
    out["FacadeCount"] = {t["key"]: facade_count(t, bands[t["key"]])[0] for t in towers}
    out["Galleries"] = galleries
    out["Lowest"] = min(c[2] for i in range(1, rows.count() + 1) for c in rows.corners(i))
    return out


# ---------------------------------------------------------------------------------------------------- checks
def _col(name):
    return SR.COLUMNS[SR.KEY_PARTS].index(name)


def check_ids(ctx):
    want = [t[4] for t in TOWERS] + [t[5] for t in TOWERS] + [t[6] for t in TOWERS] + list(FRAME_IDS)
    missing = [i for i in want if i not in ctx.objects]
    return [(len(missing) == 0, f"archive objects present: {len(want) - len(missing)} of {len(want)} {missing}")]


def check_lofts(ctx, towers):
    out = []
    for t in towers:
        sides = {len(pts) for _, pts in t["rings"]}
        zs = [z for z, _ in t["rings"]]
        flat = all(len({round(ctx.z(v[2]), FACADE_DIGITS) for v in ring}) == 1
                   for ring in ctx.objects[t["sourceId"]]["geometry"]["rings_m"])
        rising = all(b > a for a, b in zip(zs, zs[1:]))
        out.append((len(sides) == 1 and flat and rising and abs(t["top"] - EXPECTED_TOPS[t["key"]]) <= TOP_TOL,
                    f"{t['key']} loft: {len(zs)} rings of {sorted(sides)} sides, level and rising, top {t['top']} "
                    f"(brief {EXPECTED_TOPS[t['key']]})"))
        cx, cy = APPROVED_CENTRES[t["key"]]
        d = math.hypot(t["centre"][0] - cx, t["centre"][1] - cy)
        out.append((d <= CENTRE_TOL, f"{t['key']} centre {t['centre']} is {d:.2f} from answer 39's ({cx}, {cy})"))
    lintel = ctx.objects[FRAME_IDS[2]]["geometry"]
    top = ctx.z(lintel["center"][2] + lintel["size"][2] / 2)
    out.append((abs(top - SKY_GATE_FRAME_TOP) <= TOP_TOL,
                f"SkyGate's frame top {top:.1f} (brief {SKY_GATE_FRAME_TOP})"))
    return out


def check_rows(tables):
    parts = tables.get(SR.KEY_PARTS, [])
    n_meta, n_models = len(tables.get(SR.KEY_META, [])), len(tables.get(SR.KEY_MODELS, []))
    sizes = [_col("sx"), _col("sy"), _col("sz")]
    big = [i + 1 for i, r in enumerate(parts) if any(not MIN_SIZE <= r[c] <= MAX_SIZE for c in sizes)]
    bad_ref = [i + 1 for i, r in enumerate(parts)
               if not 1 <= r[_col("meta")] <= n_meta or not 0 <= r[_col("model")] <= n_models]
    per_model = {}
    for r in parts:
        per_model[r[_col("model")]] = per_model.get(r[_col("model")], 0) + 1
    full = {m: c for m, c in per_model.items() if c > CHUNK_CAP}
    return [(len(big) == 0, f"part sizes in [{MIN_SIZE}, {MAX_SIZE}]: {len(big)} outside"),
            (len(bad_ref) == 0, f"every part has a valid meta and model: {len(bad_ref)} without"),
            (len(full) == 0, f"models within {CHUNK_CAP} parts: {len(full)} over {full}")]


def check_galleries(ctx, tables):
    """Each gallery: on the drum's vertex grid, starting SET off the drum's face on the axis, round both jambs, no part
    inside the drum's face; with the widest gap left between the wall runs' square ends and the facet."""
    out = []
    towers = {t["key"]: t for t in tower_records(ctx)}
    decoded = SR.reader(tables).decoded()
    models = [m[0] for m in decoded[SR.KEY_MODELS]]
    grid = 360 / DRUM_SIDES
    for gal, spec in zip(tables["Galleries"], TOWERS):
        frame, g = gallery_geometry(ctx, towers[gal["tower"]], spec[6])
        on_grid = abs(gal["axisDeg"] / grid - round(gal["axisDeg"] / grid)) < 1e-9
        start = g["drum_r"] + SET / math.cos(math.pi / DRUM_SIDES)
        mi = models.index(gal["key"]) + 1
        inside = 0
        for row in decoded[SR.KEY_PARTS]:
            if row[_col("model")] == mi:
                for c in SR.corners(row):
                    u, v = frame.uv(c)
                    inside += u < drum_u(g, v, 0) - SNAP
        gap = max(gal["uWallStart"][k] - drum_u(g, s * g["half"], SET) for k, s in (("left", 1), ("right", -1)))
        out.append((on_grid and abs(gal["u0"] - start) < 1e-9 and gal["wallsOk"] and gal["jambs"] == 2 and inside == 0
                    and gal["uFar"] > gal["u0"],
                    f"{gal['key']}: axis {gal['axisDeg']} on the drum's {grid:g}-degree grid, from r {gal['u0']:.3f} "
                    f"(s2's face + {SET}) to {gal['uFar']:.2f}, walls to {gal['uWall']['left']:.2f} / "
                    f"{gal['uWall']['right']:.2f}, round {gal['jambs']} jambs, {inside} corners inside the drum, "
                    f"widest square-end gap {gap:.3f}"))
        out.append(check_heads(frame, g, gal, [r for r in decoded[SR.KEY_PARTS] if r[_col("model")] == mi],
                               decoded[SR.KEY_META], ctx, towers[gal["tower"]]))
    return out


def check_heads(frame, g, gal, parts, metas, ctx, record):
    """s5's heads in one gallery (seoul_towers_heads.check_gallery): nothing in the stair's cut or opening, the shaft
    or the landing; the floor exactly the drum-to-tower region less the cuts; the primary route kept past them."""
    h = TH.heads_uv(frame, record["letter"], g["half"])
    floor = [r for r in parts if metas[r[_col("meta")] - 1][2] == GALLERY_COMPONENT["floor"]]
    region = ([(drum_u(g, v), v) for v in drum_breaks(g, -g["half"], g["half"])]
              + [(g["far"], g["half"]), (g["far"], -g["half"])])
    face = g["half"] - GALLERY_GLASS_T / 2 - MULLION_D / 2
    jambs = [TH.rect_poly(r) for r in jamb_rects(ctx, frame, g["u0"], g["far"], g["half"])]
    blocks = [TH.rect_poly(h["cut"]), h["shaft"]] + jambs
    spaces = TH.prisms(frame, h, g["floor"], g["ceiling"], g["bottom"])
    return TH.check_gallery(frame, gal["key"], h, parts, SR.corners, floor, region, spaces,
                            (g["u0"], g["far"], TH.ROUTE_STEP, face, blocks), CLEAR_PRIMARY)


def check_facade(towers, tables):
    """The facade's glass builds as triangles (no degenerate one, no size over MAX_SIZE), and the counts."""
    out = []
    total = 0
    for t, f in zip(towers, tables["Facade"]["towers"]):
        rows = SR.RowWriter()
        m = rows.model(t["key"])
        bad = 0
        for z0, z_hi, _ in facade_sections(t):
            zs = [z0] + glass_cuts(z0, z_hi, f["clearBands"]) + [z_hi]
            for za, zb in zip(zs, zs[1:]):
                lo, hi = envelope(t, za), envelope(t, zb)
                n = t["sides"]
                for k in range(n):
                    a, b = (*lo[k], za), (*lo[(k + 1) % n], za)
                    c, d = (*hi[(k + 1) % n], zb), (*hi[k], zb)
                    for tri in ((a, b, c), (a, c, d)):
                        try:
                            TR.triangle(rows, *tri, KIT_GLASS_T, finish=FIN_GLASS, model=m)
                        except ValueError:
                            bad += 1
        sizes = [_col("sx"), _col("sy"), _col("sz")]
        big = sum(1 for r in rows.tables().get(SR.KEY_PARTS, []) if any(r[c] > MAX_SIZE for c in sizes))
        count, fam = facade_count(t, f["clearBands"])
        total += count
        out.append((bad == 0 and big == 0 and count == tables["FacadeCount"][t["key"]],
                    f"{t['key']} facade: {count} parts {fam}; glass triangles all build ({bad} degenerate, {big} "
                    f"oversize)"))
    parts = len(tables.get(SR.KEY_PARTS, []))
    out.append((True, f"rows {parts} bespoke + facade {total} = {parts + total} parts"))
    return out


def _lerp2(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def _members_at(record, k, zz, line):
    """Facet k's member points at height zz: the mullions' (on their line) and the two facet edges' (on theirs), with
    each one's half width: [((x, y), half)]."""
    n, dp = record["sides"], depths()
    k1 = (k + 1) % n
    for z0, z_hi, _ in facade_sections(record):
        if z0 <= zz <= z_hi:
            break
    u = (zz - z0) / (z_hi - z0)
    lo, hi = line(z0), line(z_hi)
    out = []
    for d, half in ((dp["edge"], TIER["fin_w"] / 2), (dp["mullion"], TIER["fin2_w"] / 2)):
        a, b = inset(lo, d), inset(hi, d)
        if d == dp["edge"]:
            fracs = (0.0, 1.0)
        else:
            m = mullions(_chord(lo, k))
            fracs = [q / (m + 1) for q in range(1, m + 1)]
        for t in fracs:
            out.append((_lerp2(_lerp2(a[k], a[k1], t), _lerp2(b[k], b[k1], t), u), half))
    return out


def check_people(towers, tables):
    """Every person of every lit floor stands clear of the facet's mullions and edges (along the facet, at its feet and
    its head) and is no narrower than MIN_LEG (so the Luau builds every one and the count holds)."""
    out = []
    dp = depths()
    for t, f in zip(towers, tables["Facade"]["towers"]):
        bands, n = f["clearBands"], t["sides"]
        cache = {}

        def line(z, t=t, cache=cache):
            if z not in cache:
                cache[z] = envelope(t, z)
            return cache[z]

        hits, least, people = 0, math.inf, 0
        for j, z in floor_lines(t):
            if not is_lit(t, j, z, bands):
                continue
            zb, zt = lit_band(z)
            plo, phi = inset(line(zb), dp["person"]), inset(line(zt), dp["person"])
            for k in range(n):
                k1 = (k + 1) % n
                dx, dy = plo[k1][0] - plo[k][0], plo[k1][1] - plo[k][1]
                ln = math.sqrt(dx * dx + dy * dy)
                for frac, w, h in person_slots(t, j, z, k):
                    people += 1
                    least = min(least, w)
                    b, top = _lerp2(plo[k], plo[k1], frac), _lerp2(phi[k], phi[k1], frac)
                    for zz in (zb, zb + h):
                        c = _lerp2(b, top, (zz - zb) / (zt - zb))
                        for pt, half in _members_at(t, k, zz, line):
                            along = ((pt[0] - c[0]) * dx + (pt[1] - c[1]) * dy) / ln
                            hits += abs(along) < w / 2 + half
        out.append((hits == 0 and least >= TR.MIN_LEG,
                    f"{t['key']} people: {people} clear of every mullion and facet edge ({hits} touching), narrowest "
                    f"{least:.2f} (personW from {DETAIL['floor']['person_w'][0]}; under it where two share a bay)"))
    return out


def _edge_at(record, k, zz, line):
    """Facet edge member k at height zz: its centre-line point and its outward bisector (unit, plan)."""
    for z0, z_hi, _ in facade_sections(record):
        if z0 <= zz <= z_hi:
            break
    lo = line(z0)
    a, b = inset(lo, depths()["edge"]), inset(line(z_hi), depths()["edge"])
    e = _lerp2(a[k], b[k], (zz - z0) / (z_hi - z0))
    bx, by = lo[k][0] - a[k][0], lo[k][1] - a[k][1]
    ln = math.sqrt(bx * bx + by * by)
    return e, (bx / ln, by / ln)


def check_panels(towers, tables):
    """No lit panel's corner lies in a facet edge member's footprint (at zb and zt), and none is degenerate."""
    out = []
    dp = depths()
    for t, f in zip(towers, tables["Facade"]["towers"]):
        n, hits, least, panels = t["sides"], 0, math.inf, 0
        cache = {}

        def line(z, t=t, cache=cache):
            if z not in cache:
                cache[z] = envelope(t, z)
            return cache[z]

        for j, z in floor_lines(t):
            if not is_lit(t, j, z, f["clearBands"]):
                continue
            zb, zt = lit_band(z)
            lo, hi = inset(line(zb), dp["panel"]), inset(line(zt), dp["panel"])
            for k in range(n):
                k1 = (k + 1) % n
                frac, w = panel_span(lo, hi, k)
                panels += 1
                least = min(least, w)
                for L, zz in ((lo, zb), (hi, zt)):
                    dx, dy = L[k1][0] - L[k][0], L[k1][1] - L[k][1]
                    ln = math.sqrt(dx * dx + dy * dy)
                    d, nrm = (dx / ln, dy / ln), _normals(L)[k]
                    c = _lerp2(L[k], L[k1], frac)
                    for v in (k, k1):
                        e, bis = _edge_at(t, v, zz, line)
                        for sa in (-1, 1):
                            for sn in (-1, 1):
                                px = c[0] + d[0] * sa * w / 2 + nrm[0] * sn * dp["panel_t"] / 2 - e[0]
                                py = c[1] + d[1] * sa * w / 2 + nrm[1] * sn * dp["panel_t"] / 2 - e[1]
                                hits += (abs(px * -bis[1] + py * bis[0]) < TIER["fin_w"] / 2
                                         and abs(px * bis[0] + py * bis[1]) < TIER["fin_d"] / 2)
        out.append((hits == 0 and least >= TR.MIN_LEG,
                    f"{t['key']} lit panels: {panels}, no corner in a facet edge's footprint ({hits} in one), "
                    f"narrowest {least:.2f}"))
    return out


def checks(ctx, tables):
    towers = tower_records(ctx)
    out = check_ids(ctx) + check_lofts(ctx, towers) + check_rows(tables) + check_galleries(ctx, tables)
    out += check_facade(towers, tables) + check_people(towers, tables) + check_panels(towers, tables)
    for stem, mod in load_modules(note=False):
        if "checks" in mod:
            out += list(mod["checks"](ctx, tables))
        else:
            out.append((False, f"{stem} has no checks(ctx, tables)"))
    return out
