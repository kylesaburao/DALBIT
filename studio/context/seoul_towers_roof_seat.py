#!/usr/bin/env python3
"""Where the stadium roof seats on the towers (brief 42, s4; answer 127: "At each tower: dark bronze shoes and a lit
glass slot"). b1's roof (seoul_roof) springs from the three design towers' drum-side faces at about z 120; this
module publishes the towers' side of that seat for the roof to read, and builds it: a bronze steel shoe under each of
the roof's springs and a lit glass slot along the roof's edge in the facade. A towers module (seoul_towers.MODULES):
pure Python on ctx and the tower records. The facade rule (seoul_towers_facade, SeoulTowersFacade.luau) leaves each
tower's seat window to these rows (the rule's "Windows"); seoul_towers_roof_fill builds the facade inside it and
seoul_towers_roof_seat_checks checks the seat.

The roof is read lazily (ROOF_MODULE, seoul_roof): roof_springs(ctx) -> [spring {SP_TOWER (a tower key), SP_ROLE,
SP_POINT (x, y, z) where the member's bearing face meets the tower, SP_DIR a unit plan direction away from the tower,
SP_SECTION (w, h) the member's width and height}], roof_edge(ctx, tower) -> [(x, y, z), ...] the line where the roof's
oak edge stops SLOT_W short of the tower, roof_envelopes(ctx) -> [{ENV_ID, ENV_ROLE, ENV_C, ENV_S, ENV_YAW}] (a box:
centre, size (along the yaw's direction, across, up), yaw in degrees). Each function below takes `roof` (a module or
namespace with those functions); None loads ROOF_MODULE, and when it doesn't exist the seat builds nothing (add prints
one NOTE line).

API (plan studs; z above the street; a tower is its key, "Needle", "Gust" or "SkyGate", as roof_springs' SP_TOWER)
    SLOT_W     the lit glass slot's width: the roof's oak edge stops this far out from the tower's outline (the loft
               ring at that z), measured square to the outline
    face_band(ctx, tower, z0, z1) -> dict: the design tower's facade between z0 and z1 (z0 < z1, inside the loft
        above the lobby), whatever SOURCE builds (as seoul_towers_joint.joint):
        FB_OUTLINE_AT   outline_at(z) -> [(x, y), ...]: the loft ring interpolated at z (seoul_towers.envelope), CCW;
                        vertex k (0-based) keeps its index at every z, facet k runs from vertex k to k + 1 (wrapping)
        FB_SIDES        the facet count
        FB_RINGS        the loft's ring heights strictly between z0 and z1 (the facets bend there)
        FB_GLASS_IN     the glass's outer face, this far inside the outline (TIER glass_in)
        FB_GLASS_T      the glass's thickness (Kit's glass thickness), so its inner face is FB_GLASS_IN + FB_GLASS_T in
        FB_MULLION_D    the mullions' depth, standing from SET inside the glass's outer face outward (TIER fin2_d)
        FB_FIN_D        the facet edges' depth, from SET inside the outline inward (TIER fin_d)
        FB_SLAB_OUT     how far the slab edges stand past the outline (TIER slab_out)
        FB_SET          the house's coplanar step (SET)
        FB_SLABS        the z of every floor line in z0..z1 (slab edge 2 * DETAIL floor edge tall centred on it,
                        spandrel TIER spandrel tall under it); clear bands aren't applied (the sky floors' clear
                        glass stands far above the roof)
        FB_DRUM_SIDE    the facets (0-based, as FB_OUTLINE_AT's) facing the drum anywhere in the band: a facet of
                        outline_at(z) at z0, z1 or a ring between whose chord midpoint lies within the joint's opening
                        half angle (joint O_HALF) of the tower's bearing from the root and whose outward normal faces
                        the root, sorted
        FB_CENTRE       the placed design centre (joint J_CENTRE)
    load_roof() -> the roof module, or None while ROOF_MODULE doesn't exist
    nearest(line, p) -> (k, u): the facet and fraction of a closed line's point nearest plan point p
    shoe_box(spring) -> {ENV_C, ENV_S, ENV_YAW}: the shoe under a spring: its front face on the spring's bearing face
        (through SP_POINT, square to SP_DIR), SHOE_DEPTH deep back toward the tower, SHOE_MARGIN wider than the
        member's section each side and above and below
    shoes(ctx, roof=None) -> [{ENV_ID, ENV_ROLE, ENV_C, ENV_S, ENV_YAW}]: one per spring in roof_springs' order, ENV_ID
        house.skyscrapers.roofseat_shoe.NNN (seoul_towers_rows.HouseIds), ENV_ROLE SHOE_ROLE; [] without a roof
    seat_plans(ctx, roof, towers, note=True) -> [plan]: per design tower in towers with springs (with note, a NOTE
        line for each other tower with springs), {P_TOWER (the record),
        P_SHOES [(shoe, spring)], P_HOLES {k: [(u0, u1, z0, z1)]} (each shoe's reach on facet k: its plan box clipped
        to the facade's shell, SLAB_OUT outside the outline to the glass's inner face, and to the facet grown by its
        vertex margins, as glass-line fractions; seoul_towers_roof_fill's), P_SLOT {k: [(u, z), ...]} (roof_edge's line
        on the glass line, by rising u), P_WINDOW {W_FACETS (1-based), W_Z0, W_Z1}: every facet with a hole or the
        slot, from WINDOW_PAD under the lowest hole or slot band to WINDOW_PAD over the highest, grown over every
        floor line it cuts and rounded out to the tables' places}
    add(ctx, rows, towers, roof=None) -> {seoul_towers.FACADE_WINDOWS: {towerKey: [window]}} (nothing without a roof
        or a design tower): per plan a model M_SEAT under the tower's holding its shoes (FIN_FIN, structural, one Meta
        each by its ENV_ID) and the window's facade (seoul_towers_roof_fill: glass, slot, mullions, facet edges, slab
        edges and spandrels)
    checks(ctx, tables, roof=None, sources=None) -> [(passed, message)]: seoul_towers_roof_seat_checks.checks
The suite: python3 studio/context/tests/seoul_towers_roof_seat_test.py
"""
import importlib
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_joint as TJ  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_roof_fill as RF  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from seoul_towers_layout import PATH_SEP  # noqa: E402

# ---------------------------------------------------------------------------------------------------- decisions
SLOT_W = 2.0   # answer 127: "a narrow lit glass slot runs between the roof's oak edge and the tower's glass, so roof
               # and tower read as separate pieces": the gap from the outline to the oak edge (b3's value)
SHOE_MARGIN = 1.0      # answer 127's shoe: its lip round the member's section, each side and above and below (s4's)
SHOE_DEPTH = RF.DEEP   # the shoe's depth back from the bearing face: from the outline to the glass's inner face, so
                       # the facade's glass beside it meets its sides (a spring's point is on the outline)

# ---------------------------------------------------------------------------------------------------- names
FB_OUTLINE_AT, FB_SIDES, FB_RINGS, FB_GLASS_IN, FB_GLASS_T = "outline_at", "sides", "rings", "glass_in", "glass_t"
FB_MULLION_D, FB_FIN_D, FB_SLAB_OUT, FB_SET, FB_SLABS = "mullion_d", "fin_d", "slab_out", "set", "slabs"
FB_DRUM_SIDE, FB_CENTRE = "drum_side", "centre"
ROOF_MODULE = "seoul_roof"                               # b1's roof, read lazily
SP_TOWER, SP_ROLE, SP_POINT, SP_DIR, SP_SECTION = "tower", "role", "point", "dir", "section"   # roof_springs' fields
ENV_ID, ENV_ROLE, ENV_C, ENV_S, ENV_YAW = "Id", "Role", "C", "S", "Yaw"                       # an envelope's fields
W_FACETS, W_Z0, W_Z1 = "facets", "z0", "z1"              # a window's fields (the rule's "Windows")
P_TOWER, P_SHOES, P_HOLES, P_SLOT, P_WINDOW = "tower", "shoes", "holes", "slot", "window"   # a seat plan's fields
M_SEAT = "RoofSeat"                                      # the seat's model under the tower's
SHOE_ROLE = "roofseat_shoe"                              # the shoes' house role, Meta component and ENV_ROLE
SEAT_COMPONENT = "roof_seat"                             # the seat model's component attribute
TOWER_KEYS = tuple(row[0] for row in ST.TOWERS)
NAME_EN = {row[0]: row[3] for row in ST.TOWERS}          # joint() takes the English name
PLACES = 10 ** ST.FACADE_DIGITS


# ---------------------------------------------------------------------------------------------------- the towers
def design_record(ctx, tower):
    """The tower's design record (seoul_towers.tower_records with every tower's DESIGN source)."""
    if tower not in TOWER_KEYS:
        raise ValueError(f"seoul_towers_roof_seat: {tower!r} isn't one of {TOWER_KEYS}")
    for t in ST.tower_records(ctx, sources={k: TL.DESIGN for k in TOWER_KEYS}):
        if t["key"] == tower:
            return t
    raise ValueError(f"seoul_towers_roof_seat: tower_records gave no {tower}")


def facet_normals(poly):
    """Each facet's outward unit plan normal (facet k from vertex k to k + 1; the polygon CCW)."""
    n = len(poly)
    out = []
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        ln = math.hypot(b[0] - a[0], b[1] - a[1])
        out.append(((b[1] - a[1]) / ln, -(b[0] - a[0]) / ln))
    return out


def drum_side(ctx, poly, bearing, half):
    """The facets of poly (0-based) facing the drum: chord midpoint within half of the bearing about the root, outward
    normal facing the root."""
    out = []
    root = (ctx.root.x, ctx.root.y)
    for k, nrm in enumerate(facet_normals(poly)):
        a, b = poly[k], poly[(k + 1) % len(poly)]
        mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        faces = nrm[0] * (root[0] - mid[0]) + nrm[1] * (root[1] - mid[1]) > 0
        if faces and abs(DL.wrap(DL.angle_of(ctx, mid) - bearing)) <= half:
            out.append(k)
    return out


def tower_bearing(ctx, centre):
    """The tower's bearing from the root (degrees): its placed centre's (on its pad's bearing, check_placed)."""
    return DL.angle_of(ctx, centre)


# ---------------------------------------------------------------------------------------------------- face_band
def face_band(ctx, tower, z0, z1):
    t = design_record(ctx, tower)
    if not (ST.LOBBY_TOP <= z0 < z1 <= t["top"]):
        raise ValueError(f"seoul_towers_roof_seat.face_band: {tower}'s band {z0}..{z1} isn't inside its facade "
                         f"({ST.LOBBY_TOP}..{t['top']})")
    j = ST.joint(ctx, NAME_EN[tower])
    bearing, half = tower_bearing(ctx, j[TJ.J_CENTRE]), j[TJ.J_OPENING][TJ.O_HALF]
    rings = [z for z, _ in t["rings"] if z0 < z < z1]
    facing = set()
    for z in [z0] + rings + [z1]:
        facing |= set(drum_side(ctx, ST.envelope(t, z), bearing, half))

    def outline_at(z, t=t):
        return ST.envelope(t, z)

    return {FB_OUTLINE_AT: outline_at, FB_SIDES: t["sides"], FB_RINGS: rings,
            FB_GLASS_IN: ST.TIER["glass_in"], FB_GLASS_T: ST.KIT_GLASS_T, FB_MULLION_D: ST.TIER["fin2_d"],
            FB_FIN_D: ST.TIER["fin_d"], FB_SLAB_OUT: ST.TIER["slab_out"], FB_SET: ST.SET,
            FB_SLABS: [z for _, z in ST.floor_lines(t) if z0 <= z <= z1],
            FB_DRUM_SIDE: sorted(facing), FB_CENTRE: j[TJ.J_CENTRE]}


# ---------------------------------------------------------------------------------------------------- the shoes
def load_roof():
    """The roof module (already imported, or ROOF_MODULE's file beside this one), or None while it doesn't exist."""
    if ROOF_MODULE in sys.modules:
        return sys.modules[ROOF_MODULE]
    if (HERE / (ROOF_MODULE + ".py")).exists():
        return importlib.import_module(ROOF_MODULE)
    return None


def shoe_box(spring):
    (px, py, pz), (dx, dy), (w, h) = spring[SP_POINT], spring[SP_DIR], spring[SP_SECTION]
    ln = math.hypot(dx, dy)
    if abs(ln - 1) > TR.UNIT_EPS:
        raise ValueError(f"seoul_towers_roof_seat: {spring[SP_TOWER]}'s {spring[SP_ROLE]} spring's dir "
                         f"{spring[SP_DIR]} isn't a unit vector")
    c = (px - dx * SHOE_DEPTH / 2, py - dy * SHOE_DEPTH / 2, pz)
    return {ENV_C: c, ENV_S: (SHOE_DEPTH, w + 2 * SHOE_MARGIN, h + 2 * SHOE_MARGIN),
            ENV_YAW: math.degrees(math.atan2(dy, dx))}


def box_rect(box):
    """A box's plan corners (an upright box: its yaw only), CCW."""
    (cx, cy, _), (sa, sb, _), yaw = box[ENV_C], box[ENV_S], math.radians(box[ENV_YAW])
    u, v = (math.cos(yaw), math.sin(yaw)), (-math.sin(yaw), math.cos(yaw))
    return [(cx + u[0] * a * sa / 2 + v[0] * b * sb / 2, cy + u[1] * a * sa / 2 + v[1] * b * sb / 2)
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def box_z(box):
    return box[ENV_C][2] - box[ENV_S][2] / 2, box[ENV_C][2] + box[ENV_S][2] / 2


def shoes(ctx, roof=None):
    roof = load_roof() if roof is None else roof
    if roof is None:
        return []
    ids = TR.HouseIds()
    out = []
    for spring in roof.roof_springs(ctx):
        out.append({ENV_ID: ids.next(SHOE_ROLE), ENV_ROLE: SHOE_ROLE, **shoe_box(spring)})
    return out


# ---------------------------------------------------------------------------------------------------- the holes
def _clip(poly, f):
    """The part of a convex plan polygon where f(p) >= 0 (f linear)."""
    out = []
    for i, a in enumerate(poly):
        b = poly[(i + 1) % len(poly)]
        fa, fb = f(a), f(b)
        if fa >= 0:
            out.append(a)
        if (fa >= 0) != (fb >= 0):
            t = fa / (fa - fb)
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return out


def shell_cut(tower, k, z, rect):
    """The plan rectangle's part in facet k's facade shell at z: SLAB_OUT outside the outline to the glass's inner
    face, along the facet grown by its two vertex margins (seoul_towers_roof_fill.vertex_margin)."""
    poly = ST.envelope(tower, z)
    n = len(poly)
    o, b = poly[k], poly[(k + 1) % n]
    ln = math.hypot(b[0] - o[0], b[1] - o[1])
    d = ((b[0] - o[0]) / ln, (b[1] - o[1]) / ln)
    nin = (-d[1], d[0])
    e0, e1 = RF.vertex_margin(tower, k, z), RF.vertex_margin(tower, (k + 1) % n, z)

    def s_of(p):
        return (p[0] - o[0]) * d[0] + (p[1] - o[1]) * d[1]

    def depth_of(p):
        return (p[0] - o[0]) * nin[0] + (p[1] - o[1]) * nin[1]

    cut = list(rect)
    for f in (lambda p: depth_of(p) + RF.SLAB_OUT, lambda p: RF.DEEP - depth_of(p),
              lambda p: s_of(p) + e0, lambda p: ln + e1 - s_of(p)):
        cut = _clip(cut, f) if cut else []
    return cut


def levels(tower, z0, z1):
    """z0, z1 and every ring between."""
    return sorted({z0, z1} | {z for z, _ in tower["rings"] if z0 < z < z1})


def shoe_holes(tower, lines, box):
    """{k: (u0, u1, z0, z1)}: the shoe's reach on each facet whose shell it meets, as glass-line fractions (clamped to
    reach the facet: a shoe within a vertex's margin holds the facet with a hole at its end)."""
    rect = box_rect(box)
    z0, z1 = box_z(box)
    out = {}
    for k in range(tower["sides"]):
        lo, hi = math.inf, -math.inf
        for z in levels(tower, z0, z1):
            line = lines.at(z, RF.GLASS_IN)
            for p in shell_cut(tower, k, z, rect):
                u = RF.u_on(line, k, p)
                lo, hi = min(lo, u), max(hi, u)
        if lo <= hi:
            out[k] = (min(lo, 1.0), max(hi, 0.0), z0, z1)
    return out


# ---------------------------------------------------------------------------------------------------- the slot
def nearest(line, p):
    """(k, u) of the point of the closed line nearest plan point p, u clamped to the facet."""
    best = None
    n = len(line)
    for k in range(n):
        u = min(1.0, max(0.0, RF.u_on(line, k, p)))
        a, b = line[k], line[(k + 1) % n]
        q = (a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u)
        d = math.hypot(p[0] - q[0], p[1] - q[1])
        if best is None or d < best[0]:
            best = (d, k, u)
    return best[1], best[2]


def _walk(lines, n, a, b):
    """The edge's line from glass-line position a (k, u, z) to b along the facets between (the shorter way round),
    z shared out by plan length: [(k, u, z)] with a point at each vertex passed."""
    (ka, ua, za), (kb, ub, zb) = a, b
    if ka == kb:
        return [a, b]
    step = 1 if (kb - ka) % n <= n // 2 else -1
    zm = (za + zb) / 2
    pts = [(ka, ua)]
    k = ka
    while k != kb:
        end = 1.0 if step == 1 else 0.0
        pts.append((k, end))
        k = (k + step) % n
        pts.append((k, 1.0 - end))
    pts.append((kb, ub))
    lens = [0.0]
    for (k0, u0), (k1, u1) in zip(pts, pts[1:]):
        lens.append(lens[-1] + (abs(u1 - u0) * lines.chord(k0, zm) if k0 == k1 else 0.0))
    total = lens[-1]
    return [(k, u, za + (zb - za) * (s / total if total > 0 else 0.0)) for (k, u), s in zip(pts, lens)]


def slot_lines(tower, lines, edge):
    """roof_edge's line on the glass line per facet: {k: [(u, z), ...]} by rising u, facets it crosses for at least
    MERGE only."""
    n = tower["sides"]
    on = []
    for x, y, z in edge:
        k, u = nearest(lines.at(z, RF.GLASS_IN), (x, y))
        on.append((k, u, z))
    out = {}
    for a, b in zip(on, on[1:]):
        for k, u, z in _walk(lines, n, a, b):
            out.setdefault(k, {})[u] = z
    slot = {}
    for k, pts in out.items():
        line = sorted(pts.items())
        if len(line) >= 2 and (line[-1][0] - line[0][0]) * lines.chord(k, line[0][1]) >= RF.MERGE:
            slot[k] = line
    return slot


# ---------------------------------------------------------------------------------------------------- the plans
def window_z(tower, z0, z1):
    """z0..z1 grown over every floor line whose parts it cuts, rounded outward to the tables' places."""
    grown = True
    while grown:
        grown = False
        for _, z in ST.floor_lines(tower):
            lo, hi = ST.floor_extent(z)
            if lo < z1 and hi > z0 and (lo < z0 or hi > z1):
                z0, z1, grown = min(z0, lo), max(z1, hi), True
    return math.floor(z0 * PLACES) / PLACES, math.ceil(z1 * PLACES) / PLACES


def seat_plan(tower, pairs, edge):
    """A tower's seat plan (seat_plans) from its [(shoe, spring)] and roof edge."""
    lines = RF.Lines(tower)
    holes = {}
    for shoe, _ in pairs:
        for k, h in shoe_holes(tower, lines, shoe).items():
            holes.setdefault(k, []).append(h)
    slot = slot_lines(tower, lines, edge) if len(edge) >= 2 else {}
    zs = [z for hs in holes.values() for h in hs for z in (h[2], h[3])]
    zs += [z + s * RF.SLOT_H / 2 for line in slot.values() for _, z in line for s in (-1, 1)]
    if not zs:
        return None
    z0, z1 = window_z(tower, min(zs) - RF.WINDOW_PAD, max(zs) + RF.WINDOW_PAD)
    if z0 < ST.LOBBY_TOP or z1 > tower["top"]:
        raise ValueError(f"seoul_towers_roof_seat: {tower['key']}'s seat window {z0}..{z1} leaves the facade")
    facets = sorted(set(holes) | set(slot))
    return {P_TOWER: tower, P_SHOES: pairs, P_HOLES: holes, P_SLOT: slot,
            P_WINDOW: {W_FACETS: [k + 1 for k in facets], W_Z0: z0, W_Z1: z1}}


def seat_plans(ctx, roof, towers, note=True):
    springs = list(roof.roof_springs(ctx))
    by_key = {}
    for shoe, spring in zip(shoes(ctx, roof), springs):
        by_key.setdefault(spring[SP_TOWER], []).append((shoe, spring))
    out = []
    for tower in towers:
        pairs = by_key.get(tower["key"], [])
        if not pairs:
            continue
        if tower["source"] != TL.DESIGN:
            if note:
                print(f"NOTE seoul_towers_roof_seat: {tower['key']} builds its {tower['source']} loft: no roof seat "
                      f"(the roof springs from the design towers)")
            continue
        plan = seat_plan(tower, pairs, list(roof.roof_edge(ctx, tower["key"])))
        if plan is not None:
            out.append(plan)
    return out


# ---------------------------------------------------------------------------------------------------- the rows
def _build(rows, plan, ids):
    tower, w = plan[P_TOWER], plan[P_WINDOW]
    placement = tower["key"] + PATH_SEP + M_SEAT
    model = rows.model(M_SEAT, tower["model"], SR.STREAM_DEFAULT, attrs={
        ST.ATTR_SOURCE: tower["sourceId"], ST.ATTR_GROUP: ST.GROUP, ST.ATTR_COMPONENT: SEAT_COMPONENT,
        ST.ATTR_PLACEMENT: placement})
    metas = {}

    def put(role):
        if role not in metas:
            metas[role] = rows.meta(ids.next(role), ST.GROUP, role, placement)
        flags = SR.FLAG_DECOR + SR.FLAG_NO_SHADOW if role == RF.ROLE[RF.SLOT] else SR.FLAG_STRUCTURAL
        return dict(meta=metas[role], flags=flags, model=model)

    for shoe, _ in plan[P_SHOES]:
        (cx, cy, cz), (sa, sb, sc) = shoe[ENV_C], shoe[ENV_S]
        meta = rows.meta(shoe[ENV_ID], ST.GROUP, SHOE_ROLE, placement)
        rows.box(cx, cy, cz, sa, sb, sc, shoe[ENV_YAW], finish=ST.FIN_FIN, meta=meta, flags=SR.FLAG_STRUCTURAL,
                 model=model)
    lines = RF.Lines(tower)
    facets = [k - 1 for k in w[W_FACETS]]
    slivers = 0
    for k in facets:
        cs = RF.cells(tower, lines, k, w[W_Z0], w[W_Z1], plan[P_HOLES].get(k, []), plan[P_SLOT].get(k, []))
        slivers += RF.build_cells(rows, tower, lines, k, cs, w[W_Z0], w[W_Z1], put)[1]
        RF.build_floor_lines(rows, tower, lines, k, w[W_Z0], w[W_Z1], plan[P_HOLES].get(k, []),
                             plan[P_SLOT].get(k, []), put)
    RF.build_members(rows, tower, lines, facets, w[W_Z0], w[W_Z1], plan[P_HOLES], put)
    if slivers > 0:
        print(f"WARN seoul_towers_roof_seat: {tower['key']}'s seat window left out {slivers} glass slivers under "
              f"MIN_LEG")


def add(ctx, rows, towers, roof=None):
    roof = load_roof() if roof is None else roof
    if roof is None:
        print(f"NOTE seoul_towers_roof_seat: {ROOF_MODULE}.py not yet written: no roof shoes or slot")
        return {}
    plans = seat_plans(ctx, roof, towers)
    if not plans:
        return {}
    ids = TR.HouseIds()   # the fill's roles; the shoes' Meta take shoes()' ids
    for plan in plans:
        _build(rows, plan, ids)
    return {ST.FACADE_WINDOWS: {p[P_TOWER]["key"]: [p[P_WINDOW]] for p in plans}}


def checks(ctx, tables, roof=None, sources=None):
    import seoul_towers_roof_seat_checks as RC   # lazily: it imports this module at its top level
    return RC.checks(ctx, tables, roof, sources)
