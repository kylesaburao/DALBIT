#!/usr/bin/env python3
"""The towers' facade (brief 42, s4): the rule SeoulTowersFacade.luau implements, its count, where its people and lit
panels stand, and its checks. seoul_towers builds the Facade table and FacadeCount from it and re-exports its names.

API: envelope, mix, facade_sections, glass_cuts, window_holds, window_spans, floor_extent, mullions, floor_lines, is_lit, facade_count, inset, depths,
corner_margin, panel_span, lit_band, person_grid, person_bays, person_slots, facade_detail, facade_table,
check_facade, check_people, check_panels (each below). The suite: python3 studio/context/tests/seoul_towers_test.py.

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
  their bottom (within [keyStep], CITY key_step). No other part of the towers takes those names (but a window's
  fill: Windows below) or any of [reservedNames] (CITY features, which CityLights switches too).
- Windows (a tower's optional windows = [{facets = {k, ...}, z0, z1}], facets 1-based; seoul_towers_facade_recess's,
  where the glass steps in behind the rig, and seoul_towers_roof_seat's, where the roof seats outside every recess:
  the rule leaves each window's facets between z0 and z1 to the section's rows, which may take the panel and person
  names there; no two windows of a tower share a facet over overlapping heights, seoul_towers.merge_module). A
  window holds facet k when k is in its facets; a vertex k is inside a window that holds both facets k - 1 and k. On
  a facet a window holds, the glass's cut levels also take that window's z0 and z1 (strictly between z0 and zHi) and
  a piece with window.z0 <= za and zb <= window.z1 gets no glass. A member (a facet edge at a vertex inside a window,
  a mullion of a facet a window holds) is built only where its section's z0..zHi lies outside those windows: per
  remaining span za..zb with zb - za >= [minLeg], the part of the member's straight line between za and zb (as
  t = (z - z0) / (zHi - z0) along it). On a facet a window holds, a floor line whose parts (z - [edge] - [spandrel]
  + [set] to z + [edge]) overlap the window (lo < window.z1 and hi > window.z0) gets no slab edge or spandrel, and a
  lit floor whose band (zb to zt) overlaps it no panel and no people. A tower without windows builds as above.
- mix(seed, n): x = (seed + n * [hashStride]) % [hashMod]; x = (x * [hashMul]) % [hashMod]; twice; returns x.
  Integers below 2^53 throughout, so Luau's float % is exact. seed = context_plan SEED + the tower's ordinal (1, 2, 3).
- Count per tower = glass 4 a piece + sides a section + mullions + 2 * sides a floor line outside the clear bands
  + lit floors * sides * (1 + people), each less what the windows leave out (facade_count).
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_rows as SR  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from seoul_towers_values import (  # noqa: E402
    CITY, CHUNK_CAP, DETAIL, FIN_CLEAR, FIN_FIN, FIN_GLASS, FIN_GLOW, FIN_HOOD, FIN_SLAB, FLOOR,
    GROUP, KIT_GLASS_T, LOBBY_TOP, MAX_SIZE, MULLION_PITCH, SET, TIER, part_col)

HASH_MOD = 2147483647        # mix(): the Park-Miller modulus (2^31 - 1), integers stay below 2^53 in Luau
HASH_MUL = 48271             # mix(): the Park-Miller multiplier
HASH_STRIDE = 7919           # mix(): spreads consecutive n before the two rounds (a prime)
ROW_WINDOWS = "windows"      # a Facade tower row's windows (facade_table; the rule's "Windows")
BAY_TIE = 1e-3               # person_bays: bay widths (facet fractions) this close are equal (an even grid's
                             # q / (m + 1) steps differ in their last bits); 1e-3 survives the export's 3-place rounding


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


def mix(seed, n):
    x = (seed + n * HASH_STRIDE) % HASH_MOD
    x = (x * HASH_MUL) % HASH_MOD
    return (x * HASH_MUL) % HASH_MOD


def in_band(z, bands):
    """A floor line at z lies inside a clear band (the rule's Floor lines: z0 < z < z1)."""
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


def window_holds(windows, k):
    """The windows holding facet k (0-based) (the rule's "Windows"; a window's facets are 1-based)."""
    return [w for w in windows if k + 1 in w["facets"]]


def window_spans(za, zb, windows):
    """za..zb less every window's z0..z1: the spans at least MIN_LEG tall, bottom up."""
    spans = [(za, zb)]
    for w in windows:
        spans = [piece for lo, hi in spans for piece in ((lo, min(hi, w["z0"])), (max(lo, w["z1"]), hi))]
    return [(lo, hi) for lo, hi in spans if hi - lo >= TR.MIN_LEG]


def floor_extent(z):
    """A floor line's parts' z range: the spandrel's bottom to the slab edge's top."""
    L = DETAIL["floor"]
    return z - L["edge"] - TIER["spandrel"] + SET, z + L["edge"]


def _overlaps(lo, hi, windows):
    return any(lo < w["z1"] and hi > w["z0"] for w in windows)


def _glass_levels(z0, z_hi, bands, held):
    return [z0] + sorted(set(glass_cuts(z0, z_hi, bands)) | {e for w in held for e in (w["z0"], w["z1"])
                                                             if z0 < e < z_hi}) + [z_hi]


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


def facade_count(record, bands, windows=()):
    """The facade rule's part count (module docstring), with its parts by family; windows the tower's (the rule's
    "Windows"), none by default."""
    n = record["sides"]
    held = [window_holds(windows, k) for k in range(n)]
    inner = [[w for w in held[k] if w in held[k - 1]] for k in range(n)]   # the windows vertex k is inside
    fam = dict(glass=0, edges=0, mullions=0, slabs=0, spandrels=0, lit=0, people=0)
    for z0, z_hi, _ in facade_sections(record):
        low = envelope(record, z0)
        for k in range(n):
            zs = _glass_levels(z0, z_hi, bands, held[k])
            fam["glass"] += 4 * sum(1 for za, zb in zip(zs, zs[1:])
                                    if not any(w["z0"] <= za and zb <= w["z1"] for w in held[k]))
            fam["edges"] += len(window_spans(z0, z_hi, inner[k]))
            a, b = low[k], low[(k + 1) % n]
            dx, dy = b[0] - a[0], b[1] - a[1]
            fam["mullions"] += mullions(math.sqrt(dx * dx + dy * dy)) * len(window_spans(z0, z_hi, held[k]))
    for j, z in floor_lines(record):
        if not in_band(z, bands):
            lo, hi = floor_extent(z)
            kept = sum(1 for k in range(n) if not _overlaps(lo, hi, held[k]))
            fam["slabs"] += kept
            fam["spandrels"] += kept
        if is_lit(record, j, z, bands):
            zb, zt = lit_band(z)
            kept = sum(1 for k in range(n) if not _overlaps(zb, zt, held[k]))
            fam["lit"] += kept
            fam["people"] += kept * TIER["people"]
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


def facade_table(record, bands, windows=()):
    """A tower's Facade row; windows (the rule's "Windows") on every tower, empty when it has none, so every row has one
    shape and the exported table type-checks."""
    rings = [dict(z=z, v=[c for p in pts for c in p]) for z, pts in record["rings"]]
    out = dict(key=record["key"], letter=record["letter"], nameKo=record["nameKo"], nameEn=record["nameEn"],
                sourceId=record["sourceId"], centre=dict(x=record["centre"][0], y=record["centre"][1]),
                sides=record["sides"], rings=rings, floorStep=FLOOR, lobbyTop=LOBBY_TOP, top=record["top"],
                seed=record["seed"], model=record["model"], clearBands=[dict(b) for b in bands])
    out[ROW_WINDOWS] = [dict(facets=list(w["facets"]), z0=w["z0"], z1=w["z1"]) for w in windows]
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
        sizes = [part_col("sx"), part_col("sy"), part_col("sz")]
        big = sum(1 for r in rows.tables().get(SR.KEY_PARTS, []) if any(r[c] > MAX_SIZE for c in sizes))
        count, fam = facade_count(t, f["clearBands"], f.get(ROW_WINDOWS, ()))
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

