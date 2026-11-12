#!/usr/bin/env python3
"""The towers' lift lobbies (brief 42, s4; answers 49, 52; b3's banks): the one lift-lobby builder the ground lobbies
(seoul_towers_lobby) and the sky floors (seoul_towers_sky) both call, so the landings stack, and its checks.

API
    lift_layout(ctx, tower, centre=None) -> dict: the lift bank's plan geometry (the same for every floor of the
        tower, so landings stack): s (the hall's side along plan x, +1 or -1: hall_side), faceX, door spans, shaft
        voids, the hall, the core, about core_centre(ctx, tower), or about centre (x, y) when given (SKY GATE's crown
        measures its core offset from the tower's own centre this way, so it never reads the offset back). The core is
        always square to the plan's axes, its hall's axis along plan x (LiftTowerRows builds a bank on a wall across
        plan x only), at one x, y on every floor
    hall_side(ctx, tower, cx) -> +1 or -1: the way the hall opens along plan x: the tower's kit module's
        terrace_site(ctx).lift_side (seoul_towers_kit.module, seoul_towers_terrace_plan.SITE_FN) when tower is given
        and its module supplies one, so the hall faces its terrace door; else +1 when cx stands at or past ctx.root.x,
        -1 before it (the hall opens toward the street entrance's side). A module's terrace_site lays its hall out
        with tower None, so it reads the second rule and never recurses; ValueError when a lift_side is not +1 or -1
    core_centre(ctx, tower) -> (x, y): the core's plan centre: the tower's centre, a design tower's off the kit moved
        by DESIGN_CORE_OFFSET[key] (plan dx, dy studs, or a function (ctx, tower) -> (dx, dy) where the offset is
        derived), so its Lobby, Terrace and SkyFloor landings stack; a kit tower's (seoul_towers.is_kit) its centre
    lift_lobby(rows, tower, z_floor, parent_model, *, ctx, ids, floor_key, z_base=None, z_top=None) -> (model, row):
        builds the Model `LiftLobby` under parent_model (a Models index) at finished floor z_floor and returns its
        Models index and its `Lifts` row (below). The sky floors call it with floor_key "SkyFloor" and their own
        z_floor, ids a seoul_towers_rows.HouseIds of their own (roles start lobby_ here; pass the sky's ids, the roles
        stay these). z_base: where the walls start (default z_floor less the car's floor slab, so the shaft pit is
        closed); z_top: where the shaft walls stop (default the hall's ceiling top).
        It builds: the lift wall (LobbyWall pieces, BlackStone) with two door openings (LIFT_DOOR wide, LIFT_DOOR_H
        high, shafts LIFT_SIZE wide at LIFT_PITCH), two LiftDoor leaves per door and the LiftSeam strip (Walls.door's
        "closed" two-leaf layout with Kit.Lifts.Seam; leaves and seams locked, seams decor), a LiftHeadInfill from
        LIFT_DOOR_H to DOOR_H and LobbyWall over it to LOBBY_H, a stainless sill under each door, the hall's two return
        walls (LobbyWall), the LobbyCeiling (LOBBY_H, LOBBY_CEILING_T thick), the LiftHallZone (P:Invisible, decor, an
        Interiors row LiftHall: Kit.interior's LiftHall entry), the LiftHall cladding (BlackStone wainscot and walnut
        panels on the returns, a walnut ceiling with Glow slots, a LiftDoorSpot downlight over each door) and the shaft
        enclosure (ShaftWall: back, ends, the divider, the fill beside the bank, the pit slab, the front over the hall).
        Nothing stands in a shaft void or on the lift wall's hall face: b3 builds the call panel, the floor displays,
        the held strips and the directory plate there.
    local_rect(lay, u0, u1, v0, v1), local_box(rows, lay, u0, u1, v0, v1, z0, z1, **kw), plan_box(rows, r, z0, z1,
        **kw): the core's local frame (u along plan x toward the hall, v along plan y) as plan rects and boxes; any
        {x (u -> plan x), cy} serves as lay (the design lobby's service lift shaft)
    door_leaves(rows, lay, u_mid, a0, a1, z_floor, door_h, door_kw, name=N_DOOR): one door's two leaves (LiftDoor, or
        name) and its LiftSeam (the bank's doors, and the design lobby's service lift door)
    shaft_voids(lay, z_floor), front_clear(lay, z_floor): b3's clear volumes; lifts_row(lay, tower, z_floor, path,
        floor_key=None)
    floor_storey(floor_key, z_floor) -> int: a landing's figure: Kit's storey for a floor Kit names one for
        (KIT_STOREYS: the terrace's, TERRACE_STOREY), else storey(z_floor)
    check_doors, check_clear, check_wall (view, ...): b3's doors, voids, the clear floor and the bare lift wall
    bank_problems(lifts) -> [str]: why LiftTowerRows would refuse each bank of a Lifts table ({towerKey: {floorKey:
        row}}), its rules mirrored: a row's wall not across plan x (inward not +1 or -1, the call panel off the wall's
        face, the directory behind it), a pitch not LIFT_PITCH, doors not a count, a Terrace or SkyFloor storey not
        whole, or two of the tower's rows on two walls (WALL_FIELDS, the call panel's and directory's y). A tower with
        no SkyFloor row yet is no problem (LiftTowerRows leaves it out with its own line)
    refuse_banks(tables): ValueError naming every bank_problems line of tables' Lifts table (KEY_LIFTS), so a bank
        LiftTowerRows can't place fails the export (seoul_towers.section calls it once the modules' tables are merged)
        instead of being left out at server start

The `Lifts` table (b3's fields; one row per tower and landing): Lifts[towerKey][floorKey] with floorKey "Lobby" (here),
"Terrace" (a design tower's terrace hall on the collar's top: seoul_towers_terrace) or "SkyFloor" (the sky floors),
each through lift_lobby:
    z            the finished floor's z (studs above the street)
    storey       the figure the ride counter runs to (floor_storey): storey(z), round(z * M_PER_STUD *
                 Kit.Lifts.LOWER / ALTITUDE_M) (answer 67), the street lobby (z 0) 1; the terrace's Kit's
                 (Kit.Lifts.TowerFloors.Terrace.storey, the user's 5층 테라스 TERRACE, brief 60)
    path         the LiftLobby model's dotted path, always the full form from Workspace:
                 Workspace.DalbitSeoul.Towers.<Key>.<Floor model>.LiftLobby (the lobby's Workspace.DalbitSeoul.Towers.
                 <Key>.Lobby.LiftLobby; the sky's under its SkyFloor model)
    faceX        the lift wall's hall face, plan x
    inward       +1 or -1 along plan x from the lift wall into the hall (LiftGeometry's Door.inward)
    door1Y       door 1's middle, plan y; door i's middle is door1Y + (i - 1) * pitch (plan +y), each LIFT_DOOR wide
    pitch        the shafts' pitch along y (Plan LIFT_PITCH)
    doors        the bank's cars (answer 52: two, 1호기 and 2호기)
    depth        the shaft's depth along x, the lift wall's back face to the back wall's inner face: Moonlight's
                 (LOBBY[1] - LOBBY_WALL) - (CORE[1] + CORE_WALL), the void b3's car fills
    framed       false: the doors have no architraves (FRAMED)
    bayWidth     the directory bay's clear width along the lift wall's face: door 2's far jamb to the return wall's
                 cladding face (the return wall less panelD)
    panelD       the cladding's depth off the hall's return walls (Kit.Detail.PANELLING_D)
    callPanel    {x, y, z}: the call panel's centre on the wall face, between the two doors (Kit.Lifts.CallPanel.z up)
    directory    {x, y, z}: the directory plate's centre on the wall face, in the bay past door 2
                 (Kit.Lifts.Directory.z up)
    teleport     {x, y, z}: the staff teleport point on the hall floor, in front of the directory bay
The sky module returns its rows under the same key; seoul_towers merges Lifts a floor at a time (NESTED_TABLES).
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_terrace_names as TN  # noqa: E402
from seoul_towers_layout import (  # noqa: E402
    CAR_SLAB, CORE_WALL, CP, D, DN, DOOR_H, DOWNLIGHT, DOWN_FACE, FIN_BLACKSTONE, FIN_CONCRETE, FIN_GLOW, FIN_HOOD,
    FIN_INVISIBLE, FIN_LIFT_DOOR, FIN_STAINLESS, FIN_WALNUT, GROUP, INTERIOR_LIFT_HALL, LIGHT_DOOR_SPOT, LOBBY_H,
    MCOL, MULLION_W, M_LIFT, N_CEILING, N_DOOR, N_HALL_CEILING, N_INFILL, N_PANEL, N_SEAM, N_SHAFT, N_SILL, N_SLOT,
    N_SPOT, N_WAINSCOT, N_WALL, N_ZONE, PATH_ROOT, PATH_SEP, RECESS, ROLE, RP, S, SEAM_W, SET, STAND_Z, WAINSCOT_H,
    hits, kit_detail, kit_field, kit_number)
from seoul_towers_layout import FLOOR_LOBBY, FLOOR_SKY, KEY_LIFTS  # noqa: E402

# ---------------------------------------------------------------------------------------------------- plan values
LIFT_DOOR, LIFT_DOOR_H, LIFT_SIZE = RP["LIFT_DOOR"], RP["LIFT_DOOR_H"], RP["LIFT_SIZE"]
LIFT_PITCH = RP["LIFT_PITCH"]
LOBBY_WALL = RP["LOBBY_WALL"]
# Moonlight's shaft depth: the lift lobby wall's back face to the core wall's inner face (LiftGeometry.shaft)
SHAFT_D = (RP["LOBBY"][0] - LOBBY_WALL) - (RP["CORE"][0] + CORE_WALL)

# ---------------------------------------------------------------------------------------------------- Kit values
LEAF_T = kit_detail("LEAF_T")
CAR_H = (LOBBY_H + DOOR_H) / 2                 # Kit.Lifts.CarH's rule: midway between the door head and the ceiling
PANEL_D = kit_detail("PANELLING_D")            # the lift hall's cladding off its wall
GLOW_SLOTS = int(kit_number(r"^LH\.GLOW_SLOTS = (\d+)", "Kit.LiftHall.GLOW_SLOTS"))   # the hall ceiling's glowing slots
CALL_W = kit_field(r"^\tCallPanel = \{", "w")
CALL_H = kit_field(r"^\tCallPanel = \{", "h")
CALL_Z = kit_field(r"^\tCallPanel = \{", "z")
DISPLAY_GAP = kit_field(r"^\tDisplay = \{", "gap")   # Kit.Lifts.Display (the first tab-indented Display table)
DISPLAY_H = kit_field(r"^\tDisplay = \{", "h")
DISPLAY_Z0 = LIFT_DOOR_H + MULLION_W + DISPLAY_GAP   # Kit.Lifts.Display.z0's rule
DIRECTORY_Z = kit_field(r"^\tDirectory = \{", "z")
HELD_W = kit_field(r"^\tHeldStrip = \{", "w")

# ---------------------------------------------------------------------------------------------------- decisions
LIFTS = 2                      # answer 52: two cars per tower bank (1호기, 2호기)
FRONT_CLEAR = 7.5              # b3: clear floor in front of the doors (its NPC spots)
HALL_D = FRONT_CLEAR + CORE_WALL   # the hall's depth: the clear floor plus a core wall, so the mouth stands clear of it
DIR_BAY = LIFT_PITCH - LIFT_DOOR   # the wall past the bank for the directory: as wide as the wall between two doors
TOL = 0.05                     # b3's door and void dimensions: within this
# answer 67 (the user): a landing's storey figure is the house's convention, the lower floor's key (Kit.Lifts.LOWER,
# 150) at the junction's height (context_plan ALTITUDE_M), scaled to the landing's height in metres
LOWER_STOREY = int(kit_number(r'^\tLOWER = "(\d+)",', "Kit.Lifts.LOWER"))
ALTITUDE_M = CP["ALTITUDE_M"]
M_PER_STUD = CP["M_PER_STUD"]
LOBBY_STOREY = 1               # the street lobby's figure (b3 shows it as L)
# brief 60 (the user): the terrace's stop is 5층 테라스 TERRACE on all three towers, Kit's figure for it
TERRACE_STOREY = int(kit_number(r"^Kit\.Lifts\.TowerFloors = \{\n(?:\t[^\n]*\n)*?\tTerrace = \{[^\n}]*\bstorey = (\d+)",
                                "Kit.Lifts.TowerFloors.Terrace.storey"))
KIT_STOREYS = {TN.FLOOR_TERRACE: TERRACE_STOREY}   # the floors whose figure Kit names, by floor key
# LiftTowerRows' one-wall rule: the fields every row of a tower's bank gives alike (sameWall; an optional one absent
# on a row agrees with any), and the points whose y it compares
WALL_FIELDS = ("faceX", "inward", "door1Y", "pitch", "doors")
WALL_OPTIONAL = ("depth", "panelD", "bayWidth")
WALL_POINTS = ("callPanel", "directory")
SIDES = (1, -1)                # a hall's side along plan x
FRAMED = False                 # the doors open in the lift wall's plain reveal: no brass architrave (Kit.Lifts.Floors'
                               # framed), so b3's held strip runs tight round the opening on the wall's face


def pod_core_offset(ctx, tower):
    """SKY GATE's core offset (answer 84): seoul_towers_crown.sky_gate_core_offset's, so the hall keeps its lobby strip
    before the crown's far face at the pod."""
    import seoul_towers_crown as CR   # here: the crown loads the sky module, which loads this one
    off = CR.sky_gate_core_offset(ctx, tower)
    return off["x"], off["y"]


# A design tower's core (and so its every landing) off the tower's placed centre, plan (dx, dy) studs per tower key, or
# the function that derives it. NEEDLE's and GUST's sky floors fit round the core where it stands; SKY GATE's moves away
# from the axis so its hall stands in the crown's body with a lobby strip before the far face's door to the pod.
DESIGN_CORE_OFFSET = dict(Needle=(0.0, 0.0), Gust=(0.0, 0.0), SkyGate=pod_core_offset)



# ---------------------------------------------------------------------------------------------------- the layout


def lift_layout(ctx, tower, centre=None):
    """The bank's plan geometry for the tower (every floor's): see the module docstring."""
    cx, cy = core_centre(ctx, tower) if centre is None else centre
    s = hall_side(ctx, tower, cx)
    l_u = CORE_WALL + SHAFT_D + LOBBY_WALL + HALL_D
    ub = -l_u / 2
    u_shaft = ub + CORE_WALL
    u_back = u_shaft + SHAFT_D            # the lift wall's back face
    uf = u_back + LOBBY_WALL              # its hall face
    um = uf + HALL_D                      # the hall's mouth
    bank = (LIFTS - 1) * LIFT_PITCH + LIFT_SIZE
    hall_w = bank + DIR_BAY
    v0 = -(hall_w + 2 * CORE_WALL) / 2 + CORE_WALL
    v1 = v0 + hall_w
    jamb = (LIFT_SIZE - LIFT_DOOR) / 2
    doors = [(v0 + i * LIFT_PITCH + jamb, v0 + i * LIFT_PITCH + jamb + LIFT_DOOR) for i in range(LIFTS)]
    shafts = [(v0 + i * LIFT_PITCH, v0 + i * LIFT_PITCH + LIFT_SIZE) for i in range(LIFTS)]

    def x(u):
        return cx + s * u

    return dict(s=s, cx=cx, cy=cy, x=x, ub=ub, u_shaft=u_shaft, u_back=u_back, uf=uf, um=um, v0=v0, v1=v1,
                vb0=v0 - CORE_WALL, vb1=v1 + CORE_WALL, bank=bank, doors=doors, shafts=shafts,
                faceX=x(uf), dir_v=(doors[-1][1] + v1) / 2, call_v=(doors[0][1] + doors[1][0]) / 2)


def hall_side(ctx, tower, cx):
    """The way the hall opens along plan x (module docstring)."""
    if tower is not None:
        import seoul_towers_kit as KT          # lazily: the kit glue loads the tower modules, which load this one
        import seoul_towers_terrace_plan as TP
        module = KT.module(tower["key"])
        provider = getattr(module, TP.SITE_FN, None) if module is not None else None
        if provider is not None:
            side = provider(ctx).lift_side
            if side not in SIDES:
                raise ValueError(f"seoul_towers_lift: {tower['key']}'s {TP.SITE_FN} gives lift_side {side!r}, not "
                                 f"+1 or -1")
            return side
    return 1 if cx >= ctx.root.x else -1     # toward the street entrance's side along plan x


def core_centre(ctx, tower):
    """The core's plan centre: the tower's centre, a design tower's off the kit moved by DESIGN_CORE_OFFSET (module
    docstring)."""
    cx, cy = tower["centre"]
    if tower["source"] != TL.DESIGN or ST.is_kit(tower):   # a kit tower's core stands at its centre (no crown pod)
        return cx, cy
    off = DESIGN_CORE_OFFSET[tower["key"]]
    dx, dy = off(ctx, tower) if callable(off) else off
    return cx + dx, cy + dy


def local_rect(lay, u0, u1, v0, v1):
    """A local (u, v) rectangle as plan (x0, y0, x1, y1)."""
    xa, xb = sorted((lay["x"](u0), lay["x"](u1)))
    return (xa, lay["cy"] + v0, xb, lay["cy"] + v1)


def plan_box(rows, r, z0, z1, **kw):
    x0, y0, x1, y1 = r
    return rows.box((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2, x1 - x0, y1 - y0, z1 - z0, **kw)


def local_box(rows, lay, u0, u1, v0, v1, z0, z1, **kw):
    return plan_box(rows, local_rect(lay, u0, u1, v0, v1), z0, z1, **kw)


def shaft_voids(lay, z_floor):
    """b3's clear voids: each shaft's rect (plan) and z range, its car's floor slab to its ceiling slab's top."""
    return [dict(rect=local_rect(lay, lay["u_shaft"], lay["u_back"], a, b), z0=z_floor - CAR_SLAB,
                 z1=z_floor + CAR_H + CAR_SLAB) for a, b in lay["shafts"]]


def front_clear(lay, z_floor):
    """b3's clear floor in front of the doors."""
    return dict(rect=local_rect(lay, lay["uf"], lay["uf"] + FRONT_CLEAR, lay["doors"][0][0], lay["doors"][-1][1]),
                z0=z_floor + STAND_Z, z1=z_floor + DOOR_H)


def storey(z_floor):
    """The figure a landing's ride counter runs to (answer 67): round(height_m * Kit.Lifts.LOWER / ALTITUDE_M), the
    landing's height in metres over the street; the street lobby (z 0) is LOBBY_STOREY."""
    return LOBBY_STOREY if z_floor <= 0 else round(z_floor * M_PER_STUD * LOWER_STOREY / ALTITUDE_M)


def floor_storey(floor_key, z_floor):
    """A landing's figure: Kit's for a floor it names one for (KIT_STOREYS), else answer 67's storey(z_floor)."""
    return KIT_STOREYS[floor_key] if floor_key in KIT_STOREYS else storey(z_floor)


def lifts_row(lay, tower, z_floor, path, floor_key=None):
    x = lay["faceX"]
    return dict(z=z_floor, storey=floor_storey(floor_key, z_floor), path=path, faceX=x, inward=lay["s"],
                door1Y=lay["cy"] + sum(lay["doors"][0]) / 2, pitch=LIFT_PITCH, doors=LIFTS, depth=SHAFT_D,
                framed=FRAMED, bayWidth=(lay["v1"] - PANEL_D) - lay["doors"][-1][1], panelD=PANEL_D,
                callPanel=dict(x=x, y=lay["cy"] + lay["call_v"], z=z_floor + CALL_Z),
                directory=dict(x=x, y=lay["cy"] + lay["dir_v"], z=z_floor + DIRECTORY_Z),
                teleport=dict(x=lay["x"](lay["uf"] + HALL_D / 2), y=lay["cy"] + lay["dir_v"], z=z_floor))


# ---------------------------------------------------------------------------------------------------- the lift lobby


def _lift_walls(rows, lay, z_floor, z_base, kw, door_kw):
    """The lift wall (piers, heads, infills), the doors' leaves and seams (door_kw), the sills and the hall's
    returns."""
    zt = z_floor + LOBBY_H
    ub, uf = lay["u_back"], lay["uf"]
    edges = [lay["v0"]] + [e for d in lay["doors"] for e in d] + [lay["v1"]]
    for a, b in zip(edges[0::2], edges[1::2]):
        rows.name(local_box(rows, lay, ub, uf, a, b, z_base, zt, finish=FIN_BLACKSTONE, flags=S, **kw), N_WALL)
    mid_u = (ub + uf) / 2
    for a0, a1 in lay["doors"]:
        rows.name(local_box(rows, lay, ub, uf, a0, a1, z_floor + DOOR_H, zt, finish=FIN_BLACKSTONE, flags=S, **kw),
                  N_WALL)
        rows.name(local_box(rows, lay, ub, uf, a0, a1, z_floor + LIFT_DOOR_H, z_floor + DOOR_H, finish=FIN_BLACKSTONE,
                        flags=S, **kw), N_INFILL)
        rows.name(local_box(rows, lay, ub, uf, a0, a1, z_base, z_floor, finish=FIN_STAINLESS, flags=S, **kw), N_SILL)
        door_leaves(rows, lay, mid_u, a0, a1, z_floor, LIFT_DOOR_H, door_kw)
    for v0, v1 in ((lay["vb0"], lay["v0"]), (lay["v1"], lay["vb1"])):
        rows.name(local_box(rows, lay, uf, lay["um"], v0, v1, z_floor, zt + CAR_SLAB, finish=FIN_CONCRETE, flags=S,
                        **kw), N_WALL)


def door_leaves(rows, lay, u_mid, a0, a1, z_floor, door_h, door_kw, name=N_DOOR):
    """Walls.door's "closed" two-leaf layout in lay's frame (local_box's): two leaves (named name, LiftDoor by default)
    LEAF_T thick about u_mid across a0 to a1, door_h high from z_floor, and the LiftSeam strip between them
    (Kit.Lifts.Seam; the leaves locked as all of DalbitSeoul is, the seam decor; door_kw carries no flags)."""
    mid = (a0 + a1) / 2
    for v0, v1 in ((a0, mid - SEAM_W), (mid, a1)):
        rows.name(local_box(rows, lay, u_mid - LEAF_T / 2, u_mid + LEAF_T / 2, v0, v1, z_floor, z_floor + door_h,
                            finish=FIN_LIFT_DOOR, flags=S, **door_kw), name)
    c = LEAF_T / 2 - RECESS
    rows.name(local_box(rows, lay, u_mid - c, u_mid + c, mid - SEAM_W, mid, z_floor, z_floor + door_h, finish=FIN_HOOD,
                        flags=D, **door_kw), N_SEAM)


def _lift_hall(rows, lay, z_floor, kw):
    """The hall's ceiling, its zone, its cladding, its slot ceiling and its door spots (Kit.LiftHall's look)."""
    zt = z_floor + LOBBY_H
    uf, um, v0, v1 = lay["uf"], lay["um"], lay["v0"], lay["v1"]
    rows.name(local_box(rows, lay, lay["u_back"], um, v0, v1, zt, zt + CAR_SLAB, finish=FIN_BLACKSTONE, flags=S, **kw),
              N_CEILING)
    zone = local_box(rows, lay, lay["u_back"], um, v0, v1, z_floor, zt, finish=FIN_INVISIBLE, flags=DN, **kw)
    rows.name(zone, N_ZONE)
    rows.interior(zone, INTERIOR_LIFT_HALL)
    for a, b in ((v0, v0 + PANEL_D), (v1 - PANEL_D, v1)):
        rows.name(local_box(rows, lay, uf, um, a, b, z_floor, z_floor + WAINSCOT_H, finish=FIN_BLACKSTONE, flags=S,
                        **kw), N_WAINSCOT)
        rows.name(local_box(rows, lay, uf, um, a, b, z_floor + WAINSCOT_H, zt, finish=FIN_WALNUT, flags=S, **kw),
                  N_PANEL)
    # the slot ceiling: walnut boards with GLOW_SLOTS glowing slots across the hall, a slot as wide as a downlight
    zc0 = zt - CAR_SLAB
    a, b = v0 + PANEL_D, v1 - PANEL_D
    step = (um - uf) / (GLOW_SLOTS + 1)
    cuts = [uf]
    for i in range(1, GLOW_SLOTS + 1):
        c = uf + i * step
        cuts += [c - DOWNLIGHT / 2, c + DOWNLIGHT / 2]
        rows.name(local_box(rows, lay, c - DOWNLIGHT / 2, c + DOWNLIGHT / 2, a, b, zc0 + RECESS, zt, finish=FIN_GLOW,
                        flags=DN, **kw), N_SLOT)
    cuts.append(um)
    for p, q in zip(cuts[0::2], cuts[1::2]):
        rows.name(local_box(rows, lay, p, q, a, b, zc0, zt, finish=FIN_WALNUT, flags=S, **kw), N_HALL_CEILING)
    for a0, a1 in lay["doors"]:
        mid = (a0 + a1) / 2
        spot = local_box(rows, lay, uf + LIFT_DOOR / 2 - DOWNLIGHT / 2, uf + LIFT_DOOR / 2 + DOWNLIGHT / 2,
                     mid - DOWNLIGHT / 2, mid + DOWNLIGHT / 2, zc0 - SET, zc0, finish=FIN_STAINLESS, flags=DN, **kw)
        rows.name(spot, N_SPOT)
        rows.light(spot, LIGHT_DOOR_SPOT, DOWN_FACE, 0, 0, 0, "", shadows=True)


def _shafts(rows, lay, z_floor, z_base, z_top, kw):
    """The shaft enclosure: back wall, end walls, the divider, the fill past the bank, the pit, the front over the
    hall ceiling."""
    us, ub = lay["u_shaft"], lay["u_back"]
    v0, v1, bank = lay["v0"], lay["v1"], lay["bank"]
    parts = [local_box(rows, lay, lay["ub"], us, lay["vb0"], lay["vb1"], z_base, z_top, **kw)]
    for a, b in ((lay["vb0"], v0), (v1, lay["vb1"])):
        parts.append(local_box(rows, lay, us, lay["uf"], a, b, z_base, z_top, **kw))
    for (_, a), (b, _) in zip(lay["shafts"], lay["shafts"][1:]):
        parts.append(local_box(rows, lay, us, ub, a, b, z_base, z_top, **kw))
    if v1 - (v0 + bank) > TR.MIN_LEG:
        parts.append(local_box(rows, lay, us, ub, v0 + bank, v1, z_base, z_top, **kw))
    if z_floor - CAR_SLAB - z_base > TR.MIN_LEG:
        parts.append(local_box(rows, lay, us, ub, v0, v0 + bank, z_base, z_floor - CAR_SLAB, **kw))
    z_over = z_floor + LOBBY_H + CAR_SLAB
    if z_top - z_over > TR.MIN_LEG:
        parts.append(local_box(rows, lay, ub, lay["uf"], v0, v1, z_over, z_top, **kw))
    for p in parts:
        rows.name(p, N_SHAFT)


def lift_lobby(rows, tower, z_floor, parent_model, *, ctx, ids, floor_key, z_base=None, z_top=None):
    """The LiftLobby model and its Lifts row (module docstring)."""
    lay = lift_layout(ctx, tower)
    if z_base is None:
        z_base = z_floor - CAR_SLAB
    if z_top is None:
        z_top = z_floor + LOBBY_H + CAR_SLAB
    placement = tower["key"] + PATH_SEP + floor_key
    model = rows.model(M_LIFT, parent_model, SR.STREAM_DEFAULT, attrs={
        ST.ATTR_SOURCE: ids.next(ROLE["lift"]), ST.ATTR_GROUP: GROUP, ST.ATTR_COMPONENT: ROLE["lift"],
        ST.ATTR_PLACEMENT: placement})
    kw = dict(meta=rows.meta(ids.next(ROLE["lift"]), GROUP, ROLE["lift"], placement), model=model)
    door_kw = dict(meta=rows.meta(ids.next(ROLE["door"]), GROUP, ROLE["door"], placement), model=model)
    _lift_walls(rows, lay, z_floor, z_base, kw, door_kw)
    _lift_hall(rows, lay, z_floor, kw)
    _shafts(rows, lay, z_floor, z_base, z_top, dict(kw, finish=FIN_CONCRETE, flags=S))
    path = PATH_SEP.join(model_path(rows, model))
    return model, lifts_row(lay, tower, z_floor, path, floor_key)


def model_path(rows, model):
    models = rows.decoded()[SR.KEY_MODELS]
    out = []
    m = model
    while m != 0:
        row = models[m - 1]
        out.append(row[MCOL["name"]])
        m = row[MCOL["parent"]]
    return PATH_ROOT.split(PATH_SEP) + list(reversed(out))


# ---------------------------------------------------------------------------------------------------- checks


def check_doors(view, lift, lay, z_floor, key):
    out = []
    leaves = [i for i in view.under(lift) if view.names.get(i) == N_DOOR]
    seams = [i for i in view.under(lift) if view.names.get(i) == N_SEAM]
    for n, (a0, a1) in enumerate(lay["doors"], start=1):
        lo_y, hi_y = lay["cy"] + a0 - TOL, lay["cy"] + a1 + TOL
        mine = [i for i in leaves + seams if lo_y <= view.aabb(i)[1] and view.aabb(i)[4] <= hi_y]
        lo = min(view.aabb(i)[1] for i in mine) if mine else 0
        hi = max(view.aabb(i)[4] for i in mine) if mine else 0
        heights = {round(view.aabb(i)[5] - view.aabb(i)[2], 3) for i in mine}
        n_leaves = sum(1 for i in mine if i in leaves)
        flags_ok = all(SR.FLAG_STRUCTURAL in view.col(i, "flags") for i in mine) and \
            all(SR.FLAG_DECOR in view.col(i, "flags") for i in mine if i in seams)
        ok = n_leaves == 2 and abs((hi - lo) - LIFT_DOOR) <= TOL and heights == {LIFT_DOOR_H} and flags_ok
        out.append((ok, f"{key} door {n}: {n_leaves} {N_DOOR} leaves and a seam, {hi - lo:.3f} wide (LIFT_DOOR "
                        f"{LIFT_DOOR}), {sorted(heights)} high (LIFT_DOOR_H {LIFT_DOOR_H}), leaves and seam locked"))
        infill = [i for i in view.under(lift) if view.names.get(i) == N_INFILL
                  and abs(view.aabb(i)[1] - (lay["cy"] + a0)) <= TOL]
        ok = len(infill) == 1 and abs(view.aabb(infill[0])[2] - (z_floor + LIFT_DOOR_H)) <= TOL and \
            abs(view.aabb(infill[0])[5] - (z_floor + DOOR_H)) <= TOL
        out.append((ok, f"{key} door {n}: {N_INFILL} from LIFT_DOOR_H {LIFT_DOOR_H} to DOOR_H {DOOR_H}"))
    return out


def check_clear(view, lay, z_floor, key):
    """The shaft voids and the clear floor in front of the doors: no part of the section in them (the hall's zone
    and its decor fittings at the ceiling aside)."""
    out = []
    every = range(1, len(view.parts) + 1)
    for n, void in enumerate(shaft_voids(lay, z_floor), start=1):
        x0, y0, x1, y1 = void["rect"]
        box = (x0, y0, void["z0"], x1, y1, void["z1"])
        hit = [i for i in every if hits(view, i, box)]
        depth, width = x1 - x0, y1 - y0
        ok = len(hit) == 0 and abs(width - LIFT_SIZE) <= TOL and depth >= SHAFT_D - TOL and \
            void["z1"] - void["z0"] >= CAR_H + 2 * CAR_SLAB - TOL
        out.append((ok, f"{key} shaft {n}: void {width:.2f} wide, {depth:.2f} deep, z {void['z0']:.2f} to "
                        f"{void['z1']:.2f}, {len(hit)} parts in it"))
    fc = front_clear(lay, z_floor)
    x0, y0, x1, y1 = fc["rect"]
    box = (x0, y0, fc["z0"], x1, y1, fc["z1"])
    hit = [i for i in every if hits(view, i, box) and view.names.get(i) != N_ZONE]
    out.append((len(hit) == 0 and x1 - x0 >= FRONT_CLEAR - TOL,
                f"{key}: {x1 - x0:.2f} clear in front of the doors (b3's {FRONT_CLEAR}), {len(hit)} parts there"))
    return out


def check_wall(view, lift, lay, z_floor, key):
    """The lift wall's hall face is bare for b3's call panel, displays, held strips and directory, and each of those
    spots fits on it clear of the doors."""
    x = lay["faceX"]
    s = lay["s"]
    box = (min(x, x + s), lay["cy"] + lay["v0"] + PANEL_D, z_floor + STAND_Z, max(x, x + s),
           lay["cy"] + lay["v1"] - PANEL_D, z_floor + LOBBY_H - CAR_SLAB)
    hit = [i for i in range(1, len(view.parts) + 1) if hits(view, i, box)
           and view.names.get(i) not in (N_ZONE, N_DOOR, N_SEAM)]
    d1, d2 = lay["doors"][0], lay["doors"][-1]
    call_ok = d1[1] + HELD_W < lay["call_v"] - CALL_W / 2 and lay["call_v"] + CALL_W / 2 < d2[0] - HELD_W
    dir_ok = d2[1] + HELD_W < lay["dir_v"] < lay["v1"]
    disp_ok = DISPLAY_Z0 + DISPLAY_H < LOBBY_H
    return [(len(hit) == 0 and call_ok and dir_ok and disp_ok,
             f"{key}: the lift wall's face bare ({len(hit)} parts on it); the call panel between the doors, the "
             f"displays {DISPLAY_Z0:.2f} to {DISPLAY_Z0 + DISPLAY_H:.2f} under the hall ceiling {LOBBY_H}, the "
             f"directory in the bay past door {LIFTS}")]


def _row_problem(row, floor_key):
    """Why LiftTowerRows' rowRefusal refuses row (one of lifts_row's), or None."""
    if row["inward"] not in SIDES:
        return "inward is not +1 or -1"
    if row["callPanel"]["x"] != row["faceX"]:
        return "its call panel is off its wall: only a wall across plan x is built"
    if row["inward"] * (row["directory"]["x"] - row["faceX"]) < 0:
        return "its directory plate stands behind its wall"
    if row["pitch"] != LIFT_PITCH:
        return f"its pitch {row['pitch']} is not the house's LIFT_PITCH {LIFT_PITCH}"
    if row["doors"] < 1 or row["doors"] != int(row["doors"]):
        return "doors is not a count of cars"
    if floor_key != FLOOR_LOBBY and row["storey"] != int(row["storey"]):
        return "storey (the floor's figure) is not a whole number"
    return None


def _same_wall(a, b):
    """LiftTowerRows' sameWall: the two rows give one lift wall."""
    return all(a[f] == b[f] for f in WALL_FIELDS) and all(a[p]["y"] == b[p]["y"] for p in WALL_POINTS) and \
        all(a.get(f) is None or b.get(f) is None or a[f] == b[f] for f in WALL_OPTIONAL)


def bank_problems(lifts):
    """Why LiftTowerRows would refuse each bank of the Lifts table (module docstring)."""
    out = []
    for key, floors in lifts.items():
        if FLOOR_SKY not in floors:
            continue
        for floor_key, row in floors.items():
            why = _row_problem(row, floor_key)
            if why is not None:
                out.append(f"{key}'s {floor_key} row: {why}")
        keys = list(floors)
        out += [f"{key}'s {a} and {b} rows' lift walls differ" for i, a in enumerate(keys) for b in keys[i + 1:]
                if not _same_wall(floors[a], floors[b])]
    return out


def refuse_banks(tables):
    """ValueError naming every bank LiftTowerRows can't place (module docstring)."""
    problems = bank_problems(tables.get(KEY_LIFTS, {}))
    if problems:
        raise ValueError(f"seoul_towers_lift: {len(problems)} lift bank problems LiftTowerRows would refuse the bank "
                         f"for (no bank in game): " + "; ".join(problems))
