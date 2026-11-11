#!/usr/bin/env python3
"""Where the stadium roof seats on the towers (brief 42, s4; answer 127: "At each tower: dark bronze shoes and a lit
glass slot"). b1's roof (seoul_roof) springs from the three design towers' drum-side faces at about z 120; this
module publishes the towers' side of that seat for the roof to read, and builds it: a bronze steel shoe under each of
the roof's springs and a lit glass slot along the roof's edge in the facade, and under the roof's return SKY GATE's tip bearer
(seoul_towers_roof_brace). A towers module (seoul_towers.MODULES):
pure Python on ctx and the tower records. The facade rule (seoul_towers_facade, SeoulTowersFacade.luau) leaves each
tower's seat window to these rows (the rule's "Windows"); seoul_towers_roof_fill builds the facade inside it and
seoul_towers_roof_seat_checks checks the seat. One filler per facade cell: where the seat falls inside a facade
recess's window (seoul_towers_facade_recess, which runs first), the recess fill builds that facade with this
module's shoe holes and slot as its cuts (P_RECESS, recess_seats), and this module's window covers only the facets
outside every recess window. The shoes are always this module's rows.

The roof is read lazily (ROOF_MODULE, seoul_roof): roof_springs(ctx) -> [spring {SP_TOWER (a tower key), SP_ROLE,
SP_POINT (x, y, z) where the member's bearing face meets the tower, SP_DIR a unit plan direction away from the tower,
SP_SECTION (w, h) the member's width and height}], roof_edge(ctx, tower) -> [(x, y, z), ...] the line where the roof's
oak edge stops SLOT_W short of the tower, roof_envelopes(ctx) -> [{ENV_ID, ENV_ROLE, ENV_C, ENV_S, ENV_YAW}] (a box:
centre, size (along the yaw's direction, across, up), yaw in degrees). Each function below takes `roof` (a module or
namespace with those functions); None loads ROOF_MODULE, and when it doesn't exist the seat builds nothing (add prints
one NOTE line).

API (plan studs; z above the street; a tower is its key, "Needle", "Gust" or "SkyGate", as roof_springs' SP_TOWER)
    SLOT_W     the lit glass slot's width: the roof's oak edge stops this far out from the tower's outline (face_band's
               outline_at, stepped where the facade recesses), measured square to the outline, the least over the
               roof's band below the edge (slot_gap: wider at the edge's own height on a tapering tower); where the
               edge passes in front of an exposed rig member (farther than SLOT_ON_TOL off that), or a roof spine
               passes through it (spine_boxes), the slot breaks
    STONE_SHOE_DEPTH  the shoe's depth on a kit tower's stone: 0 (b2's ruling), so no shoe box is built there
    kit_members(ctx, tower, z0, z1, stone) -> {FB_MEMBER_FACES, FB_MEMBER_SIDES}: a kit tower's exposed rig members
        standing in z0..z1 that its stone (z -> outline, seoul_roof_kit_faces.stone_at) doesn't house; the roof reads
        a kit tower through seoul_roof_kit_faces and these, never face_band; kit_band(ctx, tower, roof=None) -> the
        same over the roof's band on the roof's stone for it (the seat checks')
    face_band(ctx, tower, z0, z1) -> dict: an iteration 2 (loft) tower's facade between z0 and z1 (z0 < z1, inside the loft
        above the lobby), whatever SOURCE builds (as seoul_towers_joint.joint). The roof places its edge on it, so it
        never reads the roof: its recess is seoul_towers_facade_recess.plan without the roof's spring band (the heads
        the band raises stand higher in the built facade, a recess the roof's edge passes in front of):
        FB_OUTLINE_AT   outline_at(z) -> [(x, y), ...]: the tower's outline at z, CCW: the loft ring interpolated at z
                        (seoul_towers.envelope), stepped in where the facade recesses behind an exposed rig member
                        (seoul_towers_facade_recess.stepped: answers 117, 118 and 137). Outside a recess window point k
                        is the loft's vertex k (0-based) at every z; inside one the outline has step points too, so
                        read each edge's facet from FB_EDGES_AT
        FB_EDGES_AT     edges_at(z) -> [(k, depth or None)]: edge i of outline_at(z) (from point i to i + 1, wrapping)
                        lies on the loft's facet k, depth studs in from it, or is a step across facet k (None)
        FB_MEMBER_FACES the exposed rig members standing in the band (seoul_towers_facade_recess.exposed): each one's
                        face toward the root, {MF_ID, MF_A, MF_B (plan ends), MF_Z0, MF_Z1, MF_OUT (outward unit
                        normal)}
        FB_MEMBER_SIDES every side face of those members (member_sides), in the same record. A spring landing on a
                        member (answer 142: SKY GATE's spine on beam 002, its return's edge_r on portal column 003's
                        face toward the arrival) puts its SP_POINT SHOE_DEPTH out from one of them along its MF_OUT,
                        so its shoe's back face sits on the member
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
        FB_SOFFIT       soffit() -> z or None: the built recess's soffit over the tower's roof seat (seat_soffit),
                        read when called: it reads the roof, which reads face_band
    seat_soffit(ctx, tower, envelopes, roof=None) -> z or None: the lowest head (over the roof's spring band) of the
        recess members the band meets on the tower record
    load_roof() -> the roof module, or None while ROOF_MODULE doesn't exist
    nearest(line, p) -> (k, u): the edge and fraction of a closed line's point nearest plan point p
        (seoul_towers_fill_cuts')
    shoe_box(spring, proud=0.0) -> {ENV_C, ENV_S, ENV_YAW}: the shoe under a spring: its front face on the spring's
        bearing face (through SP_POINT, square to SP_DIR: an edge spring stands SLOT_W back from its beam's end face,
        the lit slot between), SHOE_DEPTH + proud deep back toward the tower, SHOE_MARGIN wider than the member's
        section each side and above and below; on the facade it sits in the glass, through a hole; on an exposed
        member (FB_MEMBER_SIDES, SP_POINT SHOE_DEPTH out from one of its faces) its back face on that face
    shoe_pieces(shoe, edge, root, oak_h) -> [(plan polygon CCW, z0, z1)]: the shoe's built solids: its whole box, or, where
        the box's plan reaches past the roof's edge line (an oblique spring: the corner lies inside the roof's oak), the
        box below the oak (its underside oak_h under the edge) and above it the box cut SHOE_ROOF_GAP on the tower's side
        of that line, so the built bronze looks the same and meets no Roof row
    oak_depth(roof) -> studs: the roof's tower edge member's depth (0 when the roof doesn't publish it: no cut)
    roof_oak(ctx, tower, roof=None) -> seoul_towers_fill_cuts.Oak or None: the roof's oak along the tower; a slab edge's
        outer face within SLOT_W of its line stands flush (brief 46 item 15)
    spring_proud(tower, spring) -> studs: how far the spring's point stands out from the tower's outline at its height
        (its plan distance; 0 on or inside it), so a shoe reaches back past the outline from a spring off the face
    reach_proud(spring, proud, outline) -> studs: the proud that brings an edge shoe's back to the face: proud when a
        back corner of shoe_box(spring, proud) lies inside outline (face_band's stepped outline at the spring's height,
        as check_seats reads it), else proud plus the nearer back corner's run along -SP_DIR to the outline and SET past
        it, so that corner reads inside; proud when neither corner's run meets the outline
    ray_run(p, d, poly) -> studs or None: the least run s > 0 at which p + s d meets an edge of the closed polygon
    roof_bands(ctx, roof=None) -> {towerKey: [(plan rect, z0, z1)]}: the roof's spring band at each tower, its shoes'
        boxes, the slot's lit band along its roof edge (SLOT_W each side of each run, SLOT_H tall over its heights)
        and the roof's envelopes; {} without a roof. seoul_towers_facade_recess raises a recess's head over every
        element meeting a member's keep-out (RECESS_ROOF_GAP)
    shoes(ctx, roof=None) -> [{ENV_ID, ENV_ROLE, ENV_C, ENV_S, ENV_YAW}]: one per spring in roof_springs' order but a
        kit tower's springs bearing on its stone (STONE_SHOE_DEPTH: no shoe box there); shoe_pairs(ctx, roof=None) ->
        [(shoe, spring)] the same shoes with their springs (each
        shoe_box with its spring_proud on the design tower, none for a shoe whose back seats on an exposed member's
        face, seoul_towers_roof_seat_checks.seat_of; an edge shoe off any member, ROOF_EDGE_ROLES, reaches the face:
        reach_proud on the tower's stepped outline), ENV_ID house.skyscrapers.roofseat_shoe.NNN
        (seoul_towers_rows.HouseIds), ENV_ROLE SHOE_ROLE; [] without a roof
    check_shoe_fronts(ctx, roof=None) -> [(passed, message)]: every shoe's front face SLOT_W (within SET) from its
        spring's member end (point + SLOT_W dir); [] without a roof
    seat_plans(ctx, roof, towers, note=True, recess=None) -> [plan]: per design tower in towers with springs (with
        note, a NOTE line for each other tower with springs; recess {towerKey: seoul_towers_facade_recess.plan},
        recess_plans' when None), {P_TOWER (the record), P_SHOES [(shoe, spring)], P_PLAN (its recess plan or None),
        then the cuts (cuts_on): each shoe's reach on an outline's edge (its plan box clipped to the edge's facade
        shell, SLAB_OUT outside it to the glass's inner face, along the edge grown by its corner margins, as glass-line
        fractions [(u0, u1, z0, z1)]) and roof_edge's line on its glass line (slot_lines: [(u, z), ...] by rising u,
        only where the edge stands SLOT_W off the outline). One filler per facade cell: on a facet the recess window
        holds, the cuts within each recess row's heights, on that row's stepped outline, go to the recess fill,
        P_RECESS {row: {edge: (holes, slot)}} (None when there are none); the rest are the seat's own, on the loft's
        facets, P_FILLS [{P_WINDOW {W_FACETS (1-based), W_Z0, W_Z1}, P_HOLES {k: [hole]}, P_SLOT {k: line}}]: one
        window over the facets no recess holds, and one over the held facets' cuts above (or below) the recess window,
        each from WINDOW_PAD under its lowest hole or slot band to WINDOW_PAD over its highest, grown over every floor
        line it cuts (one a recess window shares raises) and rounded out to the tables' places, P_BEARER the tower's
        bearer under the roof's return (seoul_towers_roof_brace.bearer_of, or None; its plates cut the facade as the
        shoes do), with note the NOTE line when the roof can't place it}
    cuts_on(tower, lines, pairs, edge, zs, keep, spines=(), plates=()) -> {edge: (holes, slot)}: the cuts on lines'
        outline within heights zs, on the edges keep(i) holds (the shoes' and plates' holes), the slot broken where
        spines pass
    recess_seats(ctx, towers, recess, roof=None) -> {towerKey: P_RECESS}: the cuts each recess fill takes ({} without
        a roof); seoul_towers_facade_recess.add calls it
    recess_plans(ctx, towers, roof=None) -> {towerKey: plan}: the towers' recess plans on s3's rig, with the roof's
        spring bands (seoul_towers_facade_recess.plans)
    slot_lines(tower, lines, edge, keep=None, zs=None, reach=0.0, spines=()) -> {i: [(u, z)]}: the slot's lines on
        lines' edges (on_glass over reach; broken at each run whose slot box, slot_box, meets a spine box)
    slot_box(a, b) -> box or None: the slot's lit band along the roof edge's run a-b; slot_clear(a, b, spines) -> bool:
        no spine box meets it
    spine_boxes(ctx, roof) -> [(plan rect, z0, z1)]: the roof's spine envelopes (its ROOF_ENV_SPINE role)
    slot_gap(lines, q, reach=0.0) -> studs: q's least plan distance from lines' outline over q's z less reach to q's z
    bridged_gap(lines, q, reach=0.0) -> studs: slot_gap on the outline with each recess pocket bridged (brief 43 answer
        11: the edge runs straight past the pockets, on the line between each mouth's two corners)
    on_glass(lines, q, reach=0.0) -> bool: slot_gap within SLOT_ON_TOL of SLOT_W: the slot lies under q
    band_reach(pairs) -> studs: the roof's band below its edge, its deepest spring section (the spine's)
    plan_dist(poly, p) -> studs
    member_face(ctx, env) -> FB_MEMBER_FACES' record for one rig envelope: of its member_sides the one facing the root
    member_sides(ctx, env) -> [record]: each of the rig envelope's plan faces as FB_MEMBER_FACES' record (MF_OUT its
        outward normal)
    add(ctx, rows, towers, roof=None) -> {seoul_towers.FACADE_WINDOWS: {towerKey: [window]}} (nothing without a roof
        or a design tower; a tower whose cuts are all the recess's gives no window): per plan a model M_SEAT under the
        tower's holding its shoes (FIN_FIN, structural, one Meta each by its ENV_ID), its bearer
        (seoul_towers_roof_brace.build, one Meta by its id) and its own windows' facade
        (seoul_towers_roof_fill: glass, slot, mullions, facet edges, slab edges and spandrels), at most ST.CHUNK_CAP
        parts a model: past that in chunk models SEAT_CHUNK (M_SEAT_2, ...) under M_SEAT
    checks(ctx, tables, roof=None, sources=None) -> [(passed, message)]: seoul_towers_roof_seat_checks.checks, then
        check_shoe_fronts
    face_cuts(ctx) -> {tower key: [(a, b, z0, z1)]}: per kit tower, the rect each shoe bearing on its stone covers on
        its face (seoul_stadium_wall_forks.face_cuts' format; face_rect on seoul_roof_kit_faces.bearing_edge's line),
        for the tower's spec cuts (the skin snaps them to whole piers); none for a spring bearing on a rig member
        (answer 142) or on fin stone (no skin there). seoul_face_cuts.exported: {} while a placement runs
    face_rect(spring, a, b) -> (a, b, z0, z1): one shoe's rect on the face line a -> b: the member's end and its run
        back along -SP_DIR to the line, projected onto it
The suite: python3 studio/context/tests/seoul_towers_roof_seat_test.py
"""
import functools
import importlib
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_face_cuts as FCX  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_facade_recess as RC  # noqa: E402
import seoul_towers_facade_recess_geom as G  # noqa: E402
import seoul_towers_fill_cuts as FC  # noqa: E402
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
STONE_SHOE_DEPTH = 0.0  # b2's ruling (brief 60): on a kit tower's stone the shoe has no recess to sit in: the roof's
                        # members bear on the stone COPLANAR_SET off it (seoul_roof_kit_faces.standoff), no shoe box
SHOE_ROOF_GAP = 0.1    # studs: a shoe cut at the roof's edge line stops this far on the tower's side of it (s4's: the
                       # roof's shingles lap the line by less)
SLOT_ON_TOL = 1.0      # studs: a roof edge point this near SLOT_W off the (stepped) outline has the slot under it;
                       # farther, it passes in front of a rig member and the slot breaks there (s4's)

# ---------------------------------------------------------------------------------------------------- names
FB_OUTLINE_AT, FB_SIDES, FB_RINGS, FB_GLASS_IN, FB_GLASS_T = "outline_at", "sides", "rings", "glass_in", "glass_t"
FB_MULLION_D, FB_FIN_D, FB_SLAB_OUT, FB_SET, FB_SLABS = "mullion_d", "fin_d", "slab_out", "set", "slabs"
FB_DRUM_SIDE, FB_CENTRE = "drum_side", "centre"
FB_EDGES_AT, FB_MEMBER_FACES, FB_SOFFIT = "edges_at", "member_faces", "soffit"
FB_MEMBER_SIDES = "member_sides"
OUTLINE_MEMO = 8   # outlines a band holds: its callers ask each part's few heights in a row (all a larger one would catch)
ROOF_ENV_SPINE = "ENV_SPINE"   # the roof module's name for its spines' envelope role (roof_envelopes' ENV_ROLE)
ROOF_EDGE_ROLES = ("ROLE_EDGE_L", "ROLE_EDGE_R")   # the roof module's names for its edge springs' roles (SP_ROLE)
ROOF_DIMS, ROOF_OAK_H = "dims", "TOWER_EDGE_H"   # the roof module's dims and their tower edge member's depth
MF_ID, MF_A, MF_B, MF_Z0, MF_Z1, MF_OUT = "id", "a", "b", "z0", "z1", "out"   # a member face's fields
ROOF_MODULE = "seoul_roof"                               # b1's roof, read lazily
SP_TOWER, SP_ROLE, SP_POINT, SP_DIR, SP_SECTION = "tower", "role", "point", "dir", "section"   # roof_springs' fields
ENV_ID, ENV_ROLE, ENV_C, ENV_S, ENV_YAW = "Id", "Role", "C", "S", "Yaw"                       # an envelope's fields
W_FACETS, W_Z0, W_Z1 = "facets", "z0", "z1"              # a window's fields (the rule's "Windows")
P_TOWER, P_SHOES, P_HOLES, P_SLOT, P_WINDOW = "tower", "shoes", "holes", "slot", "window"   # a seat plan's fields
P_RECESS, P_FILLS, P_PLAN, P_PIECES, P_OAK = "recess", "fills", "plan", "pieces", "oak"
P_BEARER = "bearer"
M_SEAT = "RoofSeat"                                      # the seat's model under the tower's
SEAT_CHUNK = "%s_%d"     # a further chunk model of the seat's parts under M_SEAT (M_SEAT_2, ...), ST.CHUNK_CAP each
PUT_MOST = 2             # the parts one put() serves at most (a glass triangle's two wedges)
SHOE_ROLE = "roofseat_shoe"                              # the shoes' house role, Meta component and ENV_ROLE
SEAT_COMPONENT = "roof_seat"                             # the seat model's component attribute
FACE_CUTS_MEMO = "roof_seat_face_cuts"                   # seoul_face_cuts.exported's name on the ctx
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
    envelopes = RC.rig_envelopes(ctx)
    recess = RC.plan(t, envelopes)   # the roof reads this outline: its head before the roof's spring band raises it

    # z is the key's only part as t and recess are this band's. Exact: z enters by comparison and by z - za, so equal
    # values give the same bits; 0.0 and -0.0 never meet, as the heights asked are the roof's, over LOBBY_TOP.
    @functools.lru_cache(maxsize=OUTLINE_MEMO)
    def held_outline(z):
        return tuple(RC.stepped(t, recess, z)[0])

    def outline_at(z):
        return list(held_outline(z))   # a list of its own: the points are tuples, so no caller's edit reaches the memo

    def edges_at(z):
        return RC.stepped_edges(t, recess, z)

    standing = [e for e, _ in RC.exposed(t, envelopes) if RC.zrange(e)[0] < z1 and RC.zrange(e)[1] > z0]
    faces = [member_face(ctx, e) for e in standing]
    sides = [f for e in standing for f in member_sides(ctx, e)]

    def soffit(ctx=ctx, t=t, envelopes=envelopes):
        return seat_soffit(ctx, t, envelopes)

    return {FB_OUTLINE_AT: outline_at, FB_EDGES_AT: edges_at, FB_MEMBER_FACES: faces, FB_MEMBER_SIDES: sides,
            FB_SOFFIT: soffit,
            FB_SIDES: t["sides"],
            FB_RINGS: rings,
            FB_GLASS_IN: ST.TIER["glass_in"], FB_GLASS_T: ST.KIT_GLASS_T, FB_MULLION_D: ST.TIER["fin2_d"],
            FB_FIN_D: ST.TIER["fin_d"], FB_SLAB_OUT: ST.TIER["slab_out"], FB_SET: ST.SET,
            FB_SLABS: [z for _, z in ST.floor_lines(t) if z0 <= z <= z1],
            FB_DRUM_SIDE: sorted(facing), FB_CENTRE: j[TJ.J_CENTRE]}


def kit_members(ctx, tower, z0, z1, stone):
    """A kit tower's exposed rig members standing in z0..z1 (seoul_towers_facade_recess.exposed on its record) but
    those its stone houses (seoul_roof_kit_faces.housed: the member's plan centre inside stone(z) at the middle of its
    heights within z0..z1, as NEEDLE's portal columns in its fin): {FB_MEMBER_FACES, FB_MEMBER_SIDES} as face_band's."""
    import seoul_roof_kit_faces as RK   # lazily: the roof reads this module through its own import

    standing = []
    for e, _ in RC.exposed(design_record(ctx, tower), RC.rig_envelopes(ctx)):
        lo, hi = max(RC.zrange(e)[0], z0), min(RC.zrange(e)[1], z1)
        if lo < hi and not RK.housed(stone, tuple(e[ENV_C][:2]), (lo + hi) / 2):
            standing.append(e)
    return {FB_MEMBER_FACES: [member_face(ctx, e) for e in standing],
            FB_MEMBER_SIDES: [f for e in standing for f in member_sides(ctx, e)]}


def kit_band(ctx, tower, roof=None):
    """kit_members over the roof's band (seoul_roof.roof_band) on the roof's stone for it (seoul_roof.stone_at)."""
    roof = load_roof() if roof is None else roof
    t = next(t for t in roof.inputs(ctx).towers if t.key == tower)
    z0, z1 = roof.roof_band(ctx, roof.trusses(ctx))
    return kit_members(ctx, tower, z0, z1, roof.stone_at(t))


def seat_soffit(ctx, tower, envelopes, roof=None):
    """The recess soffit over the tower's roof seat: the lowest head (seoul_towers_facade_recess.roof_head) of the
    recess members the roof's spring band meets, or None (no roof, no recess, or none met)."""
    band = roof_bands(ctx, roof).get(tower["key"], ())
    p = RC.plan(tower, envelopes, band)
    heads = [] if p is None else [m["z1"] for m in p["members"]
                                  if any(RC.band_meets(m["near"], m["z0"], m["z1"], e) for e in band)]
    return min(heads) if heads else None


def member_sides(ctx, env):
    """An exposed rig member's plan faces, each {MF_ID, MF_A, MF_B (its plan ends, CCW about the member), MF_Z0, MF_Z1,
    MF_OUT (its outward unit plan normal)}."""
    rect = RC.plan_rect(env)
    z0, z1 = RC.zrange(env)
    return [{MF_ID: env[RC.ENV_ID], MF_A: rect[k], MF_B: rect[(k + 1) % len(rect)], MF_Z0: z0, MF_Z1: z1, MF_OUT: nrm}
            for k, nrm in enumerate(facet_normals(rect))]


def member_face(ctx, env):
    """An exposed rig member's face toward the root (the stadium): of member_sides the one whose outward normal faces
    the root most."""
    root = (ctx.root.x, ctx.root.y)

    def facing(f):
        a, b, nrm = f[MF_A], f[MF_B], f[MF_OUT]
        to_root = (root[0] - (a[0] + b[0]) / 2, root[1] - (a[1] + b[1]) / 2)
        return (nrm[0] * to_root[0] + nrm[1] * to_root[1]) / math.hypot(*to_root)

    best = None
    for f in member_sides(ctx, env):
        if best is None or facing(f) > facing(best):
            best = f
    return best


# ---------------------------------------------------------------------------------------------------- the shoes
def load_roof():
    """The roof module (already imported, or ROOF_MODULE's file beside this one), or None while it doesn't exist."""
    if ROOF_MODULE in sys.modules:
        return sys.modules[ROOF_MODULE]
    if (HERE / (ROOF_MODULE + ".py")).exists():
        return importlib.import_module(ROOF_MODULE)
    return None


def shoe_box(spring, proud=0.0):
    (px, py, pz), (dx, dy), (w, h) = spring[SP_POINT], spring[SP_DIR], spring[SP_SECTION]
    ln = math.hypot(dx, dy)
    if abs(ln - 1) > TR.UNIT_EPS:
        raise ValueError(f"seoul_towers_roof_seat: {spring[SP_TOWER]}'s {spring[SP_ROLE]} spring's dir "
                         f"{spring[SP_DIR]} isn't a unit vector")
    depth = SHOE_DEPTH + proud
    c = (px - dx * depth / 2, py - dy * depth / 2, pz)
    return {ENV_C: c, ENV_S: (depth, w + 2 * SHOE_MARGIN, h + 2 * SHOE_MARGIN),
            ENV_YAW: math.degrees(math.atan2(dy, dx))}


def oak_depth(roof):
    return getattr(getattr(roof, ROOF_DIMS, None), ROOF_OAK_H, 0.0)


def oak_of(edge, oak_h):
    """The roof's oak on its edge points, or None without an edge or a published depth."""
    if oak_h <= 0.0 or len(edge) < 2:
        return None
    top = max(q[2] for q in edge)
    return FC.Oak([(q[0], q[1]) for q in edge], top - oak_h, top, SLOT_W + ST.SET)


def roof_oak(ctx, tower, roof=None):
    roof = load_roof() if roof is None else roof
    return None if roof is None else oak_of(list(roof.roof_edge(ctx, tower)), oak_depth(roof))


def _line_in(chain, rect):
    """The chain's points in the convex rect: its vertices inside and its chords' crossings of the rect's sides, in
    the chain's order."""
    out = []
    for a, b in zip(chain, chain[1:]):
        ts = [0.0, 1.0]
        for i, p in enumerate(rect):
            q = rect[(i + 1) % len(rect)]
            ex, ey = q[0] - p[0], q[1] - p[1]
            den = (b[0] - a[0]) * ey - (b[1] - a[1]) * ex
            if den != 0.0:
                t = ((p[0] - a[0]) * ey - (p[1] - a[1]) * ex) / den
                if 0.0 < t < 1.0:
                    ts.append(t)
        for t in sorted(ts):
            c = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
            if G.inside(c, rect) or plan_dist(rect, c) <= TR.UNIT_EPS:
                out.append(c)
    return out


def shoe_pieces(shoe, edge, root, oak_h):
    rect = box_rect(shoe)
    z0, z1 = box_z(shoe)
    whole = [(rect, z0, z1)]
    top = max((q[2] for q in edge), default=z0)
    pts = _line_in([(q[0], q[1]) for q in edge], rect)
    if oak_h <= 0.0 or len(pts) < 2 or not z0 < top - oak_h < z1:
        return whole
    a, b = pts[0], pts[-1]
    ln = math.dist(a, b)
    if ln <= 0.0:
        return whole
    nx, ny = (b[1] - a[1]) / ln, -(b[0] - a[0]) / ln     # square to the line
    if nx * (root[0] - a[0]) + ny * (root[1] - a[1]) > 0:
        nx, ny = -nx, -ny                                # pointing at the tower, away from the stage
    off = max((p[0] - a[0]) * nx + (p[1] - a[1]) * ny for p in pts) + SHOE_ROOF_GAP
    kept = RC._clip(rect, lambda p: (p[0] - a[0]) * nx + (p[1] - a[1]) * ny - off)
    if len(kept) < 3:
        return [(rect, z0, top - oak_h)]
    return [(rect, z0, top - oak_h), (kept, top - oak_h, z1)]


def spring_proud(tower, spring):
    """How far the spring's point stands out from the tower's outline at its height (its plan distance from the
    outline; 0 on or inside it)."""
    px, py, pz = spring[SP_POINT]
    poly = ST.envelope(tower, pz)
    return 0.0 if G.inside((px, py), poly) else plan_dist(poly, (px, py))


def ray_run(p, d, poly):
    best = None
    for k, a in enumerate(poly):
        b = poly[(k + 1) % len(poly)]
        e = (b[0] - a[0], b[1] - a[1])
        den = d[0] * e[1] - d[1] * e[0]
        if abs(den) < G.SAT_EPS:
            continue
        w = (a[0] - p[0], a[1] - p[1])
        s, u = (w[0] * e[1] - w[1] * e[0]) / den, (w[0] * d[1] - w[1] * d[0]) / den
        if s > 0 and 0 <= u <= 1 and (best is None or s < best):
            best = s
    return best


def reach_proud(spring, proud, outline):
    rect = box_rect(shoe_box(spring, proud))
    back = (rect[0], rect[3])                            # box_rect's corners behind the bearing face
    if any(G.inside(c, outline) for c in back):
        return proud
    dx, dy = spring[SP_DIR]
    runs = [s for c in back if (s := ray_run(c, (-dx, -dy), outline)) is not None]
    return proud + min(runs) + ST.SET if runs else proud


def edge_roles(roof):
    """The roof's edge spring roles (ROOF_EDGE_ROLES it names)."""
    return {r for n in ROOF_EDGE_ROLES if (r := getattr(roof, n, None)) is not None}


def box_rect(box):
    """A box's plan corners (an upright box: its yaw only), CCW."""
    (cx, cy, _), (sa, sb, _), yaw = box[ENV_C], box[ENV_S], math.radians(box[ENV_YAW])
    u, v = (math.cos(yaw), math.sin(yaw)), (-math.sin(yaw), math.cos(yaw))
    return [(cx + u[0] * a * sa / 2 + v[0] * b * sb / 2, cy + u[1] * a * sa / 2 + v[1] * b * sb / 2)
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def box_z(box):
    return box[ENV_C][2] - box[ENV_S][2] / 2, box[ENV_C][2] + box[ENV_S][2] / 2


def roof_bands(ctx, roof=None):
    """{towerKey: [(plan rect, z0, z1)]}: the roof's spring band at each tower with springs: each spring's shoe
    (shoe_box), along each run of the tower's roof edge the slot's lit band (an upright box on the run, SLOT_W each
    side of it so it reaches the outline, SLOT_H tall over the run's heights), and every roof envelope (roof_envelopes:
    the members and shell where they come near the tower); {} without a roof."""
    roof = load_roof() if roof is None else roof
    if roof is None:
        return {}
    out = {}
    for box, spring in shoe_pairs(ctx, roof):
        out.setdefault(spring[SP_TOWER], []).append((box_rect(box), *box_z(box)))
    envelopes = [(box_rect(env), *box_z(env)) for env in roof.roof_envelopes(ctx)]
    for band in out.values():
        band += envelopes
    for key, band in out.items():
        edge = list(roof.roof_edge(ctx, key))
        band += [(box_rect(box), *box_z(box)) for a, b in zip(edge, edge[1:]) if (box := slot_box(a, b)) is not None]
    return out


def slot_box(a, b):
    """The slot's lit band along the roof edge's run a-b: an upright box on the run, SLOT_W each side of it (so it
    reaches the outline), SLOT_H tall over the run's heights; None for a run of no plan length."""
    run = math.hypot(b[0] - a[0], b[1] - a[1])
    if run <= 0:
        return None
    return {ENV_C: ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2),
            ENV_S: (run, 2 * SLOT_W, abs(b[2] - a[2]) + RF.SLOT_H),
            ENV_YAW: math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))}


def spine_boxes(ctx, roof):
    """[(plan rect, z0, z1)]: the roof's spine envelopes (ENV_ROLE the roof's ROOF_ENV_SPINE; none when the roof
    names no spine role), where the slot breaks as the spine passes through it."""
    role = getattr(roof, ROOF_ENV_SPINE, None)
    if role is None:
        return []
    return [(box_rect(env), *box_z(env)) for env in roof.roof_envelopes(ctx) if env[ENV_ROLE] == role]


def shoes(ctx, roof=None):
    return [shoe for shoe, _ in shoe_pairs(ctx, roof)]


def shoe_pairs(ctx, roof=None):
    roof = load_roof() if roof is None else roof
    if roof is None:
        return []
    import seoul_towers_roof_seat_checks as RSC   # lazily: it imports this module at its top level
    ids = TR.HouseIds()
    towers = {t["key"]: t for t in ST.tower_records(ctx, sources={k: TL.DESIGN for k in TOWER_KEYS})}
    envelopes = RC.rig_envelopes(ctx)
    faces = {k: [f for e, _ in RC.exposed(t, envelopes) for f in member_sides(ctx, e)] for k, t in towers.items()}
    edges, recess = edge_roles(roof), {}
    out = []
    for spring in roof.roof_springs(ctx):
        key = spring[SP_TOWER]
        seated = RSC.seat_of(shoe_box(spring), faces[key]) is not None   # answer 142: its back on a member's face
        if not seated and ST.is_kit(towers[key]):   # STONE_SHOE_DEPTH: the member bears on the stone, no shoe box
            continue
        proud = 0.0 if seated else spring_proud(towers[key], spring)
        if not seated and spring[SP_ROLE] in edges:      # an edge shoe reaches the face (b2's rule)
            if key not in recess:
                recess[key] = RC.plan(towers[key], envelopes)   # face_band's outline: the plan without the roof's band
            proud = reach_proud(spring, proud, RC.stepped(towers[key], recess[key], spring[SP_POINT][2])[0])
        out.append(({ENV_ID: ids.next(SHOE_ROLE), ENV_ROLE: SHOE_ROLE, **shoe_box(spring, proud)}, spring))
    return out


def check_shoe_fronts(ctx, roof=None):
    """[(passed, message)]: every shoe's front face (its centre) stands SLOT_W, within SET, from its spring's member
    end (the spring's point plus SLOT_W along its dir: the lit slot between, answer 127); [] without a roof."""
    roof = load_roof() if roof is None else roof
    if roof is None:
        return []
    off, deep = [], {}
    for shoe, spring in shoe_pairs(ctx, roof):
        (px, py, pz), (dx, dy) = spring[SP_POINT], spring[SP_DIR]
        half = shoe[ENV_S][0] / 2
        front = (shoe[ENV_C][0] + dx * half, shoe[ENV_C][1] + dy * half, shoe[ENV_C][2])
        gap = math.dist(front, (px + dx * SLOT_W, py + dy * SLOT_W, pz))
        deep[f"{spring[SP_TOWER]} {spring[SP_ROLE]}"] = round(shoe[ENV_S][0], 3)
        if abs(gap - SLOT_W) > ST.SET:
            off.append((shoe[ENV_ID], round(gap, 3)))
    return [(not off, f"roof seat: every shoe's front face SLOT_W {SLOT_W} (within SET {ST.SET}) from its spring's "
                      f"member end; shoe depths {deep}; {len(off)} off {off[:4]}")]


# ---------------------------------------------------------------------------------------------------- the holes
def shell_cut(tower, k, z, rect):
    """The plan rectangle's part in facet k's facade shell at z: SLAB_OUT outside the outline to the glass's inner
    face, along the facet grown by its two vertex margins (seoul_towers_fill_cuts.shell_cut on the loft)."""
    return loft_shell_cut(ST.envelope(tower, z), k, rect)


def loft_shell_cut(poly, k, rect):
    """shell_cut on the loft's outline at that height, poly = ST.envelope(tower, z)."""
    return FC.shell_cut(poly, k, rect, (FC.corner_margin(poly, k), FC.corner_margin(poly, (k + 1) % len(poly))))


def levels(tower, z0, z1):
    """z0, z1 and every ring between."""
    return sorted({z0, z1} | {z for z, _ in tower["rings"] if z0 < z < z1})


def shoe_holes(tower, lines, box):
    """{i: (u0, u1, z0, z1)}: the shoe's reach on each edge of lines (a seoul_towers_facade_recess.Lines: the loft's
    facets, or a recess's stepped outline) whose shell it meets, as glass-line fractions (clamped to reach the edge:
    a shoe within a corner's margin holds the edge with a hole at its end)."""
    rect = box_rect(box)
    z0, z1 = box_z(box)
    out = {}
    for i in range(len(lines.edges)):
        lo, hi = math.inf, -math.inf
        for z in levels(tower, z0, z1):
            poly, line = lines.at(z, 0.0), lines.at(z, RF.GLASS_IN)
            margins = (FC.corner_margin(poly, i), FC.corner_margin(poly, (i + 1) % len(poly)))
            for p in FC.shell_cut(poly, i, rect, margins):
                u = FC.u_on(line, i, p)
                lo, hi = min(lo, u), max(hi, u)
        if lo <= hi:
            out[i] = (min(lo, 1.0), max(hi, 0.0), z0, z1)
    return out


# ---------------------------------------------------------------------------------------------------- the slot
nearest = FC.nearest   # re-exported (API)


def slot_lines(tower, lines, edge, keep=None, zs=None, reach=0.0, spines=()):
    """roof_edge's line on the glass line per edge of lines: {i: [(u, z), ...]} by rising u, laid only between
    points standing SLOT_W (within SLOT_ON_TOL) off the outline (on_glass: not where the edge passes in front of a
    rig member, where the line breaks: seoul_towers_fill_cuts.SLOT_GAP) whose slot band reaches heights zs (when
    given), edges it crosses for at least MERGE only (and keep(i) holds, when given)."""
    def on(q):
        meets = zs is None or (q[2] - RF.SLOT_H / 2 < zs[1] and q[2] + RF.SLOT_H / 2 > zs[0])
        return meets and on_glass(lines, q, reach)

    return FC.slot_lines(lines, len(lines.edges), edge, on=on, keep=keep, laid=lambda a, b: slot_clear(a, b, spines))


def slot_clear(a, b, spines):
    """No spine box meets the slot's band along the roof edge's run a-b (slot_box)."""
    box = slot_box(a, b)
    if box is None:
        return True
    rect, z0, z1 = box_rect(box), *box_z(box)
    return not any(s0 < z1 and s1 > z0 and G.overlap(rect, srect, 0.0) for srect, s0, s1 in spines)


def slot_gap(lines, q, reach=0.0):
    """The roof edge's point q's least plan distance from lines' outline over heights q's z less reach to q's z (the
    roof keeps SLOT_W off the tower through its band there; on a tapering tower the gap at q's own height is more)."""
    zs = RC.levels(lines.tower, q[2] - reach, q[2], RC.Z_STEP) if reach > 0 else [q[2]]
    return min(plan_dist(lines.at(z, 0.0), q) for z in zs)


def bridged_gap(lines, q, reach=0.0):
    zs = RC.levels(lines.tower, q[2] - reach, q[2], RC.Z_STEP) if reach > 0 else [q[2]]
    on_loft = [e[1] is not None and e[1] <= 0.0 for e in lines.edges]
    n = len(on_loft)

    def bridged(z):
        pts = lines.at(z, 0.0)
        keep = [pts[i] for i in range(n) if on_loft[i] or on_loft[i - 1]]
        return keep if len(keep) >= 3 else pts

    return min(plan_dist(bridged(z), q) for z in zs)


def on_glass(lines, q, reach=0.0):
    """The roof edge's point q stands SLOT_W off lines' outline through its band (slot_gap, within SLOT_ON_TOL): the
    slot lies under it."""
    return abs(slot_gap(lines, q, reach) - SLOT_W) <= SLOT_ON_TOL


def band_reach(pairs):
    """The roof's band below its edge at a tower: its deepest spring member's section (the spine's)."""
    return max((spring[SP_SECTION][1] for _, spring in pairs), default=0.0)


def plan_dist(poly, p):
    """Plan point p's distance from the closed polygon's edges."""
    best = math.inf
    for k in range(len(poly)):
        a, b = poly[k], poly[(k + 1) % len(poly)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        t = max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / (dx * dx + dy * dy)))
        best = min(best, math.hypot(p[0] - a[0] - dx * t, p[1] - a[1] - dy * t))
    return best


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


def _clip(h, zs):
    """A hole (u0, u1, z0, z1) cut to heights zs = (za, zb), or None when nothing is left."""
    z0, z1 = max(h[2], zs[0]), min(h[3], zs[1])
    return (h[0], h[1], z0, z1) if z1 > z0 else None


def cuts_on(tower, lines, pairs, edge, zs, keep, spines=(), plates=()):
    """{edge of lines: (holes, slot)} on the edges keep(i) holds: the shoes' and the bearer's plates' holes (shoe_holes,
    cut to heights zs) and the roof edge's slot line (slot_lines, from the edge's points whose band reaches zs) on
    lines' outline."""
    holes = {}
    for box in [shoe for shoe, _ in pairs] + list(plates):
        for i, h in shoe_holes(tower, lines, box).items():
            if keep(i) and (got := _clip(h, zs)) is not None:
                holes.setdefault(i, []).append(got)
    slot = slot_lines(tower, lines, edge, keep, zs, band_reach(pairs), spines) if len(edge) >= 2 else {}
    return {i: (holes.get(i, []), slot.get(i, [])) for i in sorted(set(holes) | set(slot))}


def seat_plan(tower, pairs, edge, recess=None, spines=(), root=None, oak_h=0.0, bearer=None):
    """A tower's seat plan (seat_plans) from its [(shoe, spring)], roof edge, recess plan (or None), the roof's spine
    boxes (spine_boxes: the slot breaks where they pass), the stage's root and the oak's depth (shoe_pieces; without
    a root each shoe builds whole), and its bearer under the roof's return (seoul_towers_roof_brace.Bearer or None:
    the facade's holes take its plates)."""
    plates = () if bearer is None else bearer.plates
    if ST.is_kit(tower):   # a kit tower's stone: no facade fill, recess or slot glass, only the shoes and bearer
        return _kit_plan(tower, pairs, edge, root, oak_h, bearer)
    held = set() if recess is None else set(recess["held"])
    plain = RC.Lines(tower, {})
    everywhere = (-math.inf, math.inf)
    parts = [(cuts_on(tower, plain, pairs, edge, everywhere, lambda k: k not in held, spines, plates), everywhere)]
    rec = {}
    if recess is not None:
        w0, w1 = recess["window"][W_Z0], recess["window"][W_Z1]
        for zs in ((-math.inf, w0), (w1, math.inf)):
            parts.append((cuts_on(tower, plain, pairs, edge, zs, lambda k: k in held, spines, plates), zs))
        for row, r in enumerate(recess["rows"]):
            lines = RC.Lines(tower, r["profile"])
            got = cuts_on(tower, lines, pairs, edge, (r["z0"], r["z1"]), lambda i, e=lines.edges: e[i][0] in held,
                          spines, plates)
            if got:
                rec[row] = got
    fills = [own_fill(tower, cuts, zs) for cuts, zs in parts if cuts]
    pieces = _shoe_pieces(pairs, edge, root, oak_h)
    return {P_TOWER: tower, P_SHOES: pairs, P_FILLS: fills, P_RECESS: rec or None, P_PLAN: recess, P_PIECES: pieces,
            P_OAK: oak_of(edge, oak_h), P_BEARER: bearer}


def _shoe_pieces(pairs, edge, root, oak_h):
    return {s[ENV_ID]: (shoe_pieces(s, edge, root, oak_h) if root is not None else [(box_rect(s), *box_z(s))])
            for s, _ in pairs}


def _kit_plan(tower, pairs, edge, root, oak_h, bearer):
    return {P_TOWER: tower, P_SHOES: pairs, P_FILLS: [], P_RECESS: None, P_PLAN: None,
            P_PIECES: _shoe_pieces(pairs, edge, root, oak_h), P_OAK: oak_of(edge, oak_h), P_BEARER: bearer}


def own_fill(tower, cuts, zs):
    """One of the seat's own windows over cuts {facet: (holes, slot)} (on facets and heights zs outside every recess
    window): {P_WINDOW, P_HOLES, P_SLOT}. A floor line it would share with a recess window raises (one filler)."""
    holes = {k: h for k, (h, _) in cuts.items() if h}
    slot = {k: line for k, (_, line) in cuts.items() if line}
    found = [z for hs in holes.values() for h in hs for z in (h[2], h[3])]
    found += [z + s * RF.SLOT_H / 2 for line in slot.values() for _, z in line if z is not FC.SLOT_GAP
              for s in (-1, 1)]
    z0, z1 = window_z(tower, max(min(found) - RF.WINDOW_PAD, zs[0]), min(max(found) + RF.WINDOW_PAD, zs[1]))
    if z0 < zs[0] or z1 > zs[1]:
        raise ValueError(f"seoul_towers_roof_seat: {tower['key']}'s seat window {z0}..{z1} would share a floor line "
                         f"with the recess window next to it ({zs}): one filler per facade cell")
    if z0 < ST.LOBBY_TOP or z1 > tower["top"]:
        raise ValueError(f"seoul_towers_roof_seat: {tower['key']}'s seat window {z0}..{z1} leaves the facade")
    return {P_WINDOW: {W_FACETS: [k + 1 for k in sorted(cuts)], W_Z0: z0, W_Z1: z1}, P_HOLES: holes, P_SLOT: slot}


def recess_plans(ctx, towers, roof=None):
    """{towerKey: seoul_towers_facade_recess.plan} of the towers with a recess (seoul_towers_facade_recess.plans: s3's
    rig read there, lazily, with the roof's spring bands)."""
    return RC.plans(ctx, towers, roof=roof)


def seat_plans(ctx, roof, towers, note=True, recess=None):
    recess = recess_plans(ctx, towers, roof) if recess is None else recess
    by_key = {}
    for shoe, spring in shoe_pairs(ctx, roof):
        by_key.setdefault(spring[SP_TOWER], []).append((shoe, spring))
    spines = spine_boxes(ctx, roof)
    import seoul_towers_roof_brace as RB   # lazily: it imports this module at its top level
    bearer_ids = TR.HouseIds()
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
        bearer, why = RB.bearer_of(ctx, roof, tower, bearer_ids)
        if why is not None and note:
            print(why)
        out.append(seat_plan(tower, pairs, list(roof.roof_edge(ctx, tower["key"])), recess.get(tower["key"]), spines,
                             (ctx.root.x, ctx.root.y), oak_depth(roof), bearer))
    return out


def recess_seats(ctx, towers, recess, roof=None):
    """{towerKey: seat} for seoul_towers_facade_recess.fill: each tower's seat cuts that fall in its recess window,
    {row: {edge: (holes, slot)}} (P_RECESS); {} without a roof."""
    roof = load_roof() if roof is None else roof
    if roof is None:
        return {}
    plans = seat_plans(ctx, roof, towers, note=False, recess=recess)
    return {p[P_TOWER]["key"]: p[P_RECESS] for p in plans if p[P_RECESS] is not None}


# ---------------------------------------------------------------------------------------------------- the rows
def _build(rows, plan, ids):
    tower = plan[P_TOWER]
    placement = tower["key"] + PATH_SEP + M_SEAT
    model = rows.model(M_SEAT, tower["model"], SR.STREAM_DEFAULT, attrs={
        ST.ATTR_SOURCE: tower["sourceId"], ST.ATTR_GROUP: ST.GROUP, ST.ATTR_COMPONENT: SEAT_COMPONENT,
        ST.ATTR_PLACEMENT: placement})
    metas = {}
    chunk = dict(model=model, start=rows.count(), n=1)

    def put(role):
        if role not in metas:
            metas[role] = rows.meta(ids.next(role), ST.GROUP, role, placement)
        if rows.count() - chunk["start"] + PUT_MOST > ST.CHUNK_CAP:
            chunk["n"] += 1
            chunk["model"] = rows.model(SEAT_CHUNK % (M_SEAT, chunk["n"]), model, SR.STREAM_DEFAULT, attrs={
                ST.ATTR_SOURCE: tower["sourceId"], ST.ATTR_GROUP: ST.GROUP, ST.ATTR_COMPONENT: SEAT_COMPONENT,
                ST.ATTR_PLACEMENT: placement})
            chunk["start"] = rows.count()
        flags = SR.FLAG_DECOR + SR.FLAG_NO_SHADOW if role == RF.ROLE[RF.SLOT] else SR.FLAG_STRUCTURAL
        return dict(meta=metas[role], flags=flags, model=chunk["model"])

    for shoe, _ in plan[P_SHOES]:
        meta = rows.meta(shoe[ENV_ID], ST.GROUP, SHOE_ROLE, placement)
        _build_shoe(rows, shoe, plan[P_PIECES][shoe[ENV_ID]], meta, model)
    bearer = plan[P_BEARER]
    if bearer is not None:
        import seoul_towers_roof_brace as RB   # lazily: it imports this module at its top level
        RB.build(rows, bearer, lambda component: rows.meta(bearer.id, ST.GROUP, component, placement), model)
    lines = RF.Lines(tower)
    for fill in plan[P_FILLS]:
        _build_fill(rows, tower, lines, fill, put, plan[P_OAK])


def _build_shoe(rows, shoe, pieces, meta, model):
    """A shoe's pieces (shoe_pieces): a whole rectangle as a box on the shoe's yaw, a cut one as a fan of triangles."""
    (cx, cy, _), (sa, sb, _) = shoe[ENV_C], shoe[ENV_S]
    for poly, z0, z1 in pieces:
        if len(poly) == len(box_rect(shoe)) and poly == box_rect(shoe):
            rows.box(cx, cy, (z0 + z1) / 2, sa, sb, z1 - z0, shoe[ENV_YAW], finish=ST.FIN_FIN, meta=meta,
                     flags=SR.FLAG_STRUCTURAL, model=model)
            continue
        inside = (cx, cy, z1)    # the triangle lies on the piece's underside, its thickness rising from it
        for b, c in zip(poly[1:], poly[2:]):
            TR.triangle(rows, (*poly[0], z0), (*b, z0), (*c, z0), z1 - z0, finish=ST.FIN_FIN, meta=meta,
                        flags=SR.FLAG_STRUCTURAL, model=model, inside=inside)


def _build_fill(rows, tower, lines, fill, put, oak=None):
    """One of the seat's own windows: its glass and slot cells, floor lines and members (seoul_towers_roof_fill)."""
    w, holes, slot = fill[P_WINDOW], fill[P_HOLES], fill[P_SLOT]
    facets = [k - 1 for k in w[W_FACETS]]
    slivers = 0
    for k in facets:
        cs = RF.cells(tower, lines, k, w[W_Z0], w[W_Z1], holes.get(k, []), slot.get(k, []))
        slivers += RF.build_cells(rows, tower, lines, k, cs, w[W_Z0], w[W_Z1], put)[1]
        RF.build_floor_lines(rows, tower, lines, k, w[W_Z0], w[W_Z1], holes.get(k, []), slot.get(k, []), put, oak)
    RF.build_members(rows, tower, lines, facets, w[W_Z0], w[W_Z1], holes, put)
    if slivers > 0:
        print(f"WARN seoul_towers_roof_seat: {tower['key']}'s seat window {w} left out {slivers} glass slivers under "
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
    windows = {p[P_TOWER]["key"]: [f[P_WINDOW] for f in p[P_FILLS]] for p in plans if p[P_FILLS]}
    return {ST.FACADE_WINDOWS: windows} if windows else {}


def checks(ctx, tables, roof=None, sources=None):
    import seoul_towers_roof_seat_checks as RSC   # lazily: it imports this module at its top level
    return RSC.checks(ctx, tables, roof, sources) + check_shoe_fronts(ctx, roof)




def face_cuts(ctx):
    """The roof's shoes on the kit towers' faces as world rects (module docstring), through seoul_face_cuts.exported:
    {} while a placement runs on ctx, else built once per ctx."""
    return FCX.exported(ctx, FACE_CUTS_MEMO, lambda: _face_cuts(ctx))


def _face_cuts(ctx):
    roof = load_roof()
    if roof is None:
        return {}
    import seoul_roof_kit_faces as RK   # lazily: the roof reads this module through its own import
    import seoul_towers_roof_seat_checks as RSC   # lazily: it imports this module at its top level
    import seoul_towerkit_face as KF   # lazily: the face query loads the tower modules, which read this module

    out, specs, sides = {}, {}, {}
    for spring in roof.roof_springs(ctx):
        key = spring[SP_TOWER]
        if not ST.is_kit(design_record(ctx, key)):
            continue
        if key not in specs:
            specs[key], sides[key] = KF.tower_spec(ctx, key), kit_band(ctx, key, roof)[FB_MEMBER_SIDES]
            out[key] = []
        if RSC.seat_of(shoe_box(spring), sides[key]) is not None:   # answer 142: it bears on a rig member
            continue
        edge = RK.bearing_edge(specs[key], spring[SP_POINT])
        if edge.kind == KF.EDGE_FIN:   # solid stone: no skin to cut (NEEDLE's spine on its fin's toe)
            continue
        out[key].append(face_rect(spring, edge.a, edge.b))
    return out


def face_rect(spring, a, b):
    """The shoe's rect on the face line a -> b: the member's end (its section plus SHOE_MARGIN each side, square to
    SP_DIR through SP_POINT) and its run back along -SP_DIR to the line, projected square onto the line, a before b
    along it; its heights the section's plus SHOE_MARGIN above and below."""
    (px, py, pz), (dx, dy), (w, h) = spring[SP_POINT], spring[SP_DIR], spring[SP_SECTION]
    half = w / 2 + SHOE_MARGIN
    ln = math.hypot(b[0] - a[0], b[1] - a[1])
    t = ((b[0] - a[0]) / ln, (b[1] - a[1]) / ln)
    corners = [(px - dy * k, py + dx * k) for k in (-half, half)]
    corners += [hit for q in corners if (hit := _back_to_line(q, (-dx, -dy), a, t)) is not None]
    along = [(q[0] - a[0]) * t[0] + (q[1] - a[1]) * t[1] for q in corners]
    ends = [(a[0] + t[0] * u, a[1] + t[1] * u) for u in (min(along), max(along))]
    return ends[0], ends[1], pz - h / 2 - SHOE_MARGIN, pz + h / 2 + SHOE_MARGIN


def _back_to_line(q, d, a, t):
    """Where the ray from q along unit d meets the line through a along unit t (None when it runs parallel or away)."""
    den = d[0] * t[1] - d[1] * t[0]
    if abs(den) < G.SAT_EPS:
        return None
    run = ((a[0] - q[0]) * t[1] - (a[1] - q[1]) * t[0]) / den
    return None if run < 0 else (q[0] + d[0] * run, q[1] + d[1] * run)
