#!/usr/bin/env python3
"""Seoul 2100's three towers (brief 42, s4): the plan core's `Towers` section (seoul_plan.py loads it with runpy).

Answers 4, 6, 10, 16, 22, 26 and 39: 바늘 NEEDLE (A), 바람 GUST (B) and 하늘문 SKY GATE (C) at full scale
from the archive's lofts; their foundations; the podium galleries from the drum into each tower. Placement only
through ctx (seoul_plan.py's docstring lists it); no world coordinates here. Rows through ctx.rows() (s1's seoul_rows.RowWriter,
docs/detail-notes/seoul/rows.md); the towers' geometry helpers are seoul_towers_rows.py.

API (for the towers' modules: seoul_towers_frame, seoul_towers_lobby, seoul_towers_sky)
    FLOOR, LOBBY_TOP           the house floor step (context_plan OWN_TOWER_FLOOR) and the lobby's top
                               (OWN lobby_floors floors over the street), studs
    tower_records(ctx, rows=None) -> [record]: per tower, in TOWERS order, {key, letter, nameKo, nameEn, sourceId,
        centre (x, y), sides, rings [(z, [(x, y), ...]), ...], top, seed, model}: the loft's rings in plan studs
        straight from the archive's vertices through ctx (rounded to FACADE_DIGITS, as the generated table holds them); model
        the tower's Models index when a writer is given (each tower's Persistent model), else 0
    envelope(record, z) -> [(x, y), ...]: the loft's polygon at z (each vertex a + (b - a) * t between the rings round
        z, t = (z - za) / (zb - za): the archive's stitching), for lobbyTop <= z <= top or any z in the loft
    section(ctx) -> dict: the rows (Models, Parts, Meta and the rest), Facade, FacadeCount, Galleries, Lowest and the
        extra tables of each towers module that exists (`add(ctx, rows, towers) -> dict`, run in MODULES order; a
        module's `ClearBands` {towerKey: [{z0, z1}]} joins the Facade's clear bands). Each module keeps its own
        seoul_towers_rows.HouseIds, so its house roles start with its own prefix (frame_, lobby_, sky_; this
        module's are gallery_) and no two modules number the same role
    checks(ctx, tables) -> [(passed, message)], each module's `checks(ctx, tables)` after the section's own

Models: one Persistent model per tower (Needle, Gust, SkyGate; parent 0), holding its foundation and, built by
SeoulTowers.luau, its facade chunk models (named <key>_<n>, at most Facade.detail.chunkCap parts each); one Atomic
model per gallery (GalleryA, GalleryB, GalleryC: s2's entrance keys; parent 0). Model attrs: SeoulNames.Attr's.

THE FACADE RULE (the contract SeoulTowers.luau implements; FacadeCount is this rule's count, checked by its test)
Facade = {detail, towers = [per tower: {key, letter, nameKo, nameEn, sourceId, centre {x, y}, sides, rings, floorStep,
lobbyTop, top, seed, model, clearBands}]}. rings = [{z, v = {x1, y1, x2, y2, ...}}] (plan studs, vertex k at
v[2k - 1], v[2k]; k = 1..sides round the loft). clearBands = [{z0, z1}] (sky floors' clear glass). detail holds every
value below by the name given in brackets. Vertex k + 1 wraps to 1. All arithmetic in this order, so Luau and Python
count alike:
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
  [fin2W] wide, [fin2D] deep off the glass (TIER fin2_w, fin2_d; the pitch is context_plan PLAIN_MULLION).
- Floor lines: z = lobbyTop + j * floorStep for j = 0, 1, ... while z < top. Per facet of envelope(z): one slab-edge
  chord ([slabFinish] F:SlabEdge, 2 * [edge] tall centred on z, from the glass line out to [slabOut] past the outline)
  and, unless z0 < z < z1 for some clear band, one spandrel ([spandrelFinish] P:Fin, [spandrel] tall under the slab
  edge, [spandrelOut] proud of the glass line).
- Lit floors: floor j is lit when mix(seed, j) < [lit] * [hashMod], z + floorStep < top, and the floor (z to
  z + floorStep) touches no clear band (z < z1 and z + floorStep > z0). A lit floor gets per facet one panel
  ([litFinish] P:Glow, named [panelName], [litT] thick, just inside the glass, from z + [edge] to z + floorStep - [edge]
  - [spandrel], along the chord less [finW] / 2 + [set] at each end; built at the finish's own Transparency and
  Color, the lit look CityLights keeps) and [people] people ([personFinish] P:Hood,
  named [personName], [personD] deep between the glass and the panel, person p (1-based) centred at fraction
  p / (people + 1) of the chord, standing on z + [edge]). Person p of facet k on floor j: width = personW[1] +
  (personW[2] - personW[1]) * mix(seed, n) / hashMod and height likewise from personH with mix(seed, n + 1), where
  n = 2 * ((j * sides + (k - 1)) * people + (p - 1)). Panels and people go in the tower's model with the context's
  names (context_plan CITY panel, person), so the city's lights client finds them; a panel and its people share
  their bottom (within [keyStep], CITY key_step). No other part of the towers takes those names or any of
  [reservedNames] (CITY features, which CityLights switches too).
- mix(seed, n): x = (seed + n * [hashStride]) % [hashMod]; x = (x * [hashMul]) % [hashMod]; twice; returns x.
  Integers below 2^53 throughout, so Luau's float % is exact. seed = context_plan SEED + the tower's ordinal (1, 2, 3).
- Count per tower = glass 4 a piece + sides a section + mullions + floor lines (sides, + sides without spandrels'
  exceptions) + lit floors * sides * (1 + people).

The galleries (bespoke rows; answer 6): a walkable glazed gallery from the drum to each tower on the gallery's axis
(the archive box's yaw), from GALLERY_START_M (s2's glazing face) plus a coplanar step to the tower's base polygon:
- floor slab (P:Stone, the house lobby floor) from the archive's ground slab bottom to the floor (both scene
  constants), to the farthest point the base polygon crosses the gallery's width (no gap outside the tower);
- roof slab (P:Concrete), its top at the archive box's top, ROOF_SLAB_T thick, notched round the portal jambs
  (stadium.portal_jamb, s2's piers, which rise through it), to the same far end;
- clear glass walls (P:Glass, GALLERY_GLASS_T, outer face on the archive's half width) between P:Fin mullions at the
  house pitch, each wall ending where its line meets the base polygon, interrupted round the jambs;
- under the roof along each wall the house ceiling cove (Fitout.cove: ledge, lip, hidden Glow strip, a Cove light);
- a P:Brass recessed line along each roof edge, clear of s2's fin band on the roof;
- a P:Brass movement-joint strip across the floor at the drum end.
The drum end stays open (s2's entrance). Galleries table, per gallery for the lobby and s2: {key, sourceId, tower,
origin {x, y}, yaw, u0, uFar, uWall {left, right}, halfWidth, floorTop, ceiling, roofTop}; a point (u, v) of a
gallery is origin + u * (cos yaw, sin yaw) + v * (-sin yaw, cos yaw).
The foundations (P:Concrete, structural): the archive's raft at its size, footprint and yaw, sunk so its top meets
the ground slab's bottom (FOUNDATION_TOP, a deviation: the gallery floor and the lobby floors sit on it with no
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
from kit_source import kit_text  # noqa: E402

CP = runpy.run_path(str(HERE / "context_plan.py"), run_name="notmain")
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
ARCHIVE_ORIGIN_M = (0.0, 0.0)   # the archive's origin, the audience floor's centre: the galleries' radial axis
GALLERY_START_M = 74.81      # s2's glazing outer face (settled with s2): the gallery's drum end
FIN_BAND_OUT_M = 75.6        # s2's fins stand on the gallery roof from GALLERY_START_M to here: nothing of ours there
GALLERY_GLASS_T = 0.4        # s4's decision with s2: the gallery's glass, inner face this far inside the half width
ROOF_SLAB_T = 2              # s4's decision: the gallery roof slab, its top at the archive's 6.2 m
JOINT_STRIP_W = BRASS_LINE   # the movement joint's width across the floor: the house's brass line height
MIN_BAY = 2 * MULLION_W      # a wall run shorter than its two end posts gets no glass (a check fails instead)
GALLERY_COMPONENT = dict(floor="floor_slab", roof="roof_slab", glass="glazing", mullion="mullion")
HOUSE_ROLE = dict(brass="gallery_brass_line", cove="gallery_cove", joint="gallery_movement_joint")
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
        fam["slabs"] += n
        if not _in_band(z, bands):
            fam["spandrels"] += n
        if is_lit(record, j, z, bands):
            fam["lit"] += n
            fam["people"] += n * TIER["people"]
    return sum(fam.values()), fam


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
        reservedNames=sorted(CITY["features"]), chunkCap=CHUNK_CAP)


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


def gallery_wall(rows, frame, side, u0, u1, g, obstacles, metas):
    """One side's glazing, mullions and cove from u0 to u1 round the obstacles; False when a run is too short."""
    outer = side * g["half"]
    v_mid = side * (g["half"] - GALLERY_GLASS_T / 2)
    face = side * (g["half"] - GALLERY_GLASS_T / 2 - MULLION_D / 2)  # the mullions' inner face: the cove's wall
    span = sorted((outer, face - side * COVE_D))
    ok = True
    for a, b in free_runs(u0, u1, span[0], span[1], obstacles):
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
        gallery_cove(rows, frame, side, face, a, b, g, metas["cove"])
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
             roof_top=roof_top, ceiling=roof_top - ROOF_SLAB_T, u0=ctx.studs(GALLERY_START_M) + SET, far=far,
             walls=walls, fins=ctx.studs(FIN_BAND_OUT_M))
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
    frame.box(rows, u0, far, -half, half, g["bottom"], g["floor"], finish=FIN_STONE, meta=metas["floor"],
              flags=SR.FLAG_STRUCTURAL, model=g["model"])
    roof_breaks = [u0]
    for e in sorted({e for r in obstacles for e in (r[0], r[1]) if u0 + SNAP < e < far - SNAP} | {far}):
        if e - roof_breaks[-1] > SNAP:
            roof_breaks.append(e)
    for a, b in zip(roof_breaks, roof_breaks[1:]):
        for v0, v1 in free_spans(-half, half, a + SNAP, b - SNAP, obstacles):
            frame.box(rows, a, b, v0, v1, g["ceiling"], g["roof_top"], finish=FIN_CONCRETE, meta=metas["roof"],
                      flags=SR.FLAG_STRUCTURAL, model=g["model"])
            for side in (-1, 1):
                edge = side * half
                if abs((v1 if side > 0 else v0) - edge) < SET:
                    gallery_brass(rows, frame, side, max(a, g["fins"]), min(b, g["walls"][side]), g, metas["brass"])
    ok = all(gallery_wall(rows, frame, s, u0, g["walls"][s], g, obstacles, metas) for s in (-1, 1))
    inner = half - GALLERY_GLASS_T / 2 - MULLION_D / 2 - SET
    frame.box(rows, u0, u0 + JOINT_STRIP_W, -inner, inner, g["floor"], g["floor"] + BRASS_LINE_D, finish=FIN_BRASS,
              meta=metas["joint"], flags=SR.FLAG_STRUCTURAL, model=g["model"])
    return dict(key=gkey, sourceId=gid, tower=record["key"], origin=dict(x=frame.o[0], y=frame.o[1]), yaw=frame.yaw,
                u0=u0, uFar=far, uWall=dict(left=g["walls"][1], right=g["walls"][-1]), halfWidth=half,
                floorTop=g["floor"], ceiling=g["ceiling"], roofTop=g["roof_top"], jambs=len(obstacles), wallsOk=ok)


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
    out = []
    start = ctx.studs(GALLERY_START_M) + SET
    for g in tables["Galleries"]:
        out.append((abs(g["u0"] - start) < 1e-9 and g["wallsOk"] and g["jambs"] == 2 and g["uFar"] > g["u0"],
                    f"{g['key']}: from r {g['u0']:.2f} (s2's face + {SET}) to {g['uFar']:.2f}, walls to "
                    f"{g['uWall']['left']:.2f} / {g['uWall']['right']:.2f}, round {g['jambs']} jambs"))
    return out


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


def checks(ctx, tables):
    towers = tower_records(ctx)
    out = check_ids(ctx) + check_lofts(ctx, towers) + check_rows(tables) + check_galleries(ctx, tables)
    out += check_facade(towers, tables)
    for _, mod in load_modules(note=False):
        out += list(mod["checks"](ctx, tables))
    return out
