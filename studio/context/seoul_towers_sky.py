#!/usr/bin/env python3
"""The towers' sky floors (brief 42, s4; answers 10, 27, 31, 52, 53, 67, 79, 82, 84): seoul_towers.section(ctx) runs
this module's `add(ctx, rows, towers)` and `checks(ctx, tables)`. Each tower built here (sky_towers) gets a Model
`SkyFloor` (stream default) in its Persistent model: an observation deck round the tower's lift bank with a lounge bar.

An archive tower's level (LEVEL_M, answers 52, 10 and 53): NEEDLE 800 m, GUST 850 m, SKY GATE 750 m (ctx.z), each
snapped to the facade's floor-line grid (seoul_towers.LOBBY_TOP + j * FLOOR, the nearest j), the finished floor there;
the room is STOREYS floors tall for the view. NEEDLE's and GUST's floors fill the envelope inside the facade's glass,
which turns clear over the room (`ClearBands`: the facade builds clear P:Glass and no lit panels there). SKY GATE's
level is over its shaft's top, in the aperture: a glass pod spans the slot between the posts' inner faces (answer 53,
plan y) and the frame's pod box along plan x, past the posts both ways (pod_box).
A design tower's (DESIGN_KIND, DESIGN_LEVEL_M): NEEDLE's floor is its crown's clear-glass room (answer 82;
seoul_towers_crown.needle_room: the finished floor at its level, the floor inside the crown's glass by FLOOR_IN, an oak
board under the crown's roof; the glass is the crown's, so no ClearBands row); GUST's is an envelope floor at the floor
line nearest 850 m with its ClearBands row; SKY GATE's is the crown's glass pod on the opening's deck (answer 84;
seoul_towers_crown.sky_gate_pod: its finished floor the pod's level, the room to its roof, no ClearBands row) with its
lift lobby in the crown's body behind the opening's far face (the core moved by seoul_towers_lift.DESIGN_CORE_OFFSET
so the hall keeps a lobby strip before the face): the lobby's floor (the body's section inside its glass, cut round the
shafts), its ceiling, guards and cove; the landing through the far face's door (sky_gate_door: CLEAR_PRIMARY clear,
DOOR_H tall) to the pod's slab, one level throughout; the pod's walls glazed between mullions with the door in the wall
facing the far face (two jambs the door's width apart, a stainless head, glass over it), its guards open across the
door. Its bar, lounge and benches stand off the pod's walls as the others' stand off the core's faces (the bar on the
wall across from the door, the benches facing the frame's mouths), its telescopes on the end walls.
The design floors are roomier (answer 79): a bar of DESIGN_STOOLS stools, SOFA_GROUPS lounge sofa groups and
DESIGN_BENCHES benches, each as many as fit.

Each floor holds (placement only through ctx, the tower records and the lift layout; no world coordinates):
- the LiftLobby (seoul_towers_lobby.lift_lobby, floor key SkyFloor: the same plan x, y as the ground lobby's, so the
  landings stack), its shaft walls up to the ceiling, and the lobby's core_skin over it to the ceiling (the hall's
  upper sides and lintel, board-formed bands, brass rings);
- the floor slab (stone, cut round the shafts), the oak ceiling, a brass inlay ring round the core, and the lobby's
  cove round the glass under the ceiling (Fitout.cove's ledge, lip and glow strip, a Kit.Light Cove);
- the low guards inside the glass as the Sky Garden's (stone shoe, glass on its centre line, brass rail, the rail's
  top GUARD_H over the floor), GUARD_SET in from the glass's inner face; on the pod, none against a post, and each
  run stops an aisle short of a post so the passages beside the core keep CLEAR_AISLE;
- telescopes as the garden's observatory with a plate beside each naming the towers it looks at (Korean, then English:
  two rows on two parts), built by seoul_towers_sky_view (the towers in view, the slots, the spots);
- the bar (answers 27 and 31) on the core face looking furthest from the telescopes: a back bar on the core's
  wall (a cabinet with oak shelves over it, a lit cove under its canopy), a staff lane where the face is deep
  enough (else the counter stands at the back bar: a NOTE line says so), the counter (BlackStone front on a recessed
  kick, a stone CounterTop with a brass edge line, a lit strip under its overhang, a brass foot rail at FOOTREST_Z),
  up to BAR_STOOLS stools (a design floor's DESIGN_STOOLS; Seats at BAR_SEAT_Z), as many as leave an aisle behind
  them over the counter's length (a design floor's counter may run past the core's corners, its back bar with it);
- the lounge, floating off the glass and the walls: an archive floor's one group (a low oak table, a lounge chair at
  each end, Seats at SEAT_Z), a design floor's SOFA_GROUPS sofa groups (Moonlight's lounge group: a low table between
  two SOFA_SEATS-seat sofas, a Seat per sitter at SEAT_Z), each an aisle off the core, the guards and the rest;
- BENCHES garden benches facing the view (a design floor's DESIGN_BENCHES), floating as the lounge.
Every stool, sofa place and bench place is a Seat, one per sitter. The bars are not tagged (the main director, via
d2): no TabletPlaces or TabletSeats rows. `BarAnchors` records each bar's order point (where Kit.tabletPlace would
stand the tablet: the CounterTop's middle, TABLET_INSET in from its front, turned as the stools' sitters face) and its
seats, and the lounge's (a design lounge's: every group's seats, its order point on the first group's table), for
whoever switches them on later.

API
    add(ctx, rows, towers) -> {"ClearBands": {key: [{z0, z1}]}, "Lifts": {key: {"SkyFloor": Lifts row}},
        "SkyFloors": [...], "BarAnchors": {...}}: the floors of sky_towers(towers); every tower stays in each floor's
        view
        Lifts: the sky landings' rows in the lobby's Lifts layout (seoul_towers.section merges the nested dicts).
        SkyFloors: per tower {key, z, top, kind ("envelope" | "pod" | "room"), barFace, staffLane, stools, scopes, names
        [[ko, en], ...], benches, view (towers in view)}.
        BarAnchors: per tower key {key, orderPoint {x, y, z, yaw}, seats [{x, y, z, yaw}], lounge {key, orderPoint,
        seats}}: yaw is Kit.yaw's (the sitter faces (-sin yaw, cos yaw)), z the Seat's or the top's height.
    level(ctx, key, levels=LEVEL_M) -> (z, j): the floor line nearest levels[key] and its index.
    design_level(ctx, tower) -> (z, j): a design tower's finished floor (NEEDLE's the crown room's level) and the floor
        line nearest it.
    sky_towers(towers, stem=None) -> [tower]: the towers built here (the archive towers and the design towers whose
        kind is in DESIGN_BUILT); given stem, SKIP_NOTE for each design tower left out.
    pod_box(ctx, z) -> dict: the archive pod's plan box {x0, y0, x1, y1, z0, z1} (outer faces: floor slab's bottom to
        the roof's top) and its slot {y0, y1, xPost0, xPost1} (the posts' inner faces and their plan x span).
    gate_box(ctx, tower) -> (pod, door): the design pod's box and the far face's door (seoul_towers_sky_pod's).
    checks(ctx, tables) -> [(passed, message)]: seoul_towers_sky_checks.py's, given this module's namespace.

Modules. This file is the facade, build_floor and add()'s wiring and checks; its parts are sibling modules, each name
re-exported here (SKY.<name>), so checks() hands seoul_towers_sky_checks.py every name: seoul_towers_sky_values (the
sources, house values, decisions and names), seoul_towers_sky_geom (plan geometry), seoul_towers_sky_pod (SKY GATE's
pods), seoul_towers_sky_floor (levels, Floor), seoul_towers_sky_shell (slab, ceiling, guards, cove line),
seoul_towers_sky_bar (the bar and stools), seoul_towers_sky_lounge (the lounge, sofas, benches and their layout),
seoul_towers_sky_view.py (the view and the observatory) and seoul_towers_sky_checks.py (the checks).

The suite: python3 studio/context/tests/seoul_towers_sky_test.py
"""
import math  # noqa: F401  (re-exported: checks() hands on this namespace)
import re  # noqa: F401
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
MODULE = Path(__file__).stem   # this module's stem, for sky_towers' SKIP_NOTE
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_rows as SR  # noqa: E402,F401  (re-exported: SKY.SR)
import seoul_towers as ST  # noqa: E402,F401
import seoul_towers_rows as TR  # noqa: E402
from kit_source import kit_text  # noqa: E402,F401
import seoul_towers_layout as LY  # noqa: E402,F401
import seoul_towers_lift as LF  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402,F401
import seoul_towers_lobby as LB  # noqa: E402
import seoul_towers_sky_view as SV  # noqa: E402
# re-exported for the towers' modules, the checks and the tests (noqa F401: not all are used here)
from seoul_towers_sky_values import (  # noqa: E402,F401
    AGENT_R, AVATAR_H, BACK_BAR_D, BACK_D, BACK_T, BACK_TOP, BACK_TOP_LOUNGE, BAND_H, BAR_DEPTH, BAR_END, BAR_KEY,
    BAR_OVERHANG, BAR_SEAT_Z, BAR_STOOL_SET, BAR_STOOLS, BENCH, BENCHES, BRASS_LINE, BRASS_LINE_D, CEIL_BOARD,
    CHAIR_DEPTH, CHAIR_GAP, CHAIR_W, CLEAR_AISLE, CLEAR_PRIMARY, CORE_WALL, COUNTER_Z, CP, CUSHION_H, D, DESIGN_BENCHES,
    DESIGN_BUILT, DESIGN_KIND, DESIGN_LEVEL_M, DESIGN_STOOLS, DIFFUSER_T, DN, DOOR_H, EPS, FACE_BOTTOM, FIN_BLACKSTONE,
    FIN_BRASS, FIN_CONCRETE, FIN_GLASS, FIN_GLOW, FIN_INVISIBLE, FIN_LEATHER, FIN_LINEN, FIN_OAK, FIN_STAINLESS,
    FIN_STONE, FIN_WALNUT, FLOAT_GAP, FLOOR, FLOOR_IN, FOOTREST_Z, FOOTRING_IN, FOOTRING_R, FRAME, GLASS_IN, GLASS_T,
    GLOW_W, GROUP, GUARD_GLASS, GUARD_H, GUARD_RAIL, GUARD_RAIL_H, GUARD_SET, KEY_ANCHORS, KEY_CLEAR, KEY_FLOORS,
    KEY_LIFTS, KICK_D, KICK_H, KIND_ENVELOPE, KIND_POD, KIND_ROOM, _KIT, _kit_line, LEVEL_M, LIGHT_BACK_BAR, LIGHT_LED,
    LOBBY_TOP, LOUNGE_KEY, M_BAR, M_CORE, M_DECK, M_GLAZING, M_LOUNGE, M_SHELL, M_SKY, MIN_STOOLS, MULLION_D,
    MULLION_PITCH, MULLION_W, N, N_COUNTER_TOP, NAME_JOIN, P, PLACE_STEP, PLATE_PANEL, PLATE_SET, POD_GLASS_IN,
    POD_LEN_SET, POST_FOOT_R, RECESS, ROD, ROLE, RP, S, SCOPE, SCOPE_GAP, SCOPE_SPOT, SEAT, SEAT_PITCH,
    SEAT_T, SEAT_Z, SET, SG, SHELF_D, SHELF_STEP, SHELF_T, SHELVES, SHOE, SHOE_H, SKIP_NOTE, SKY_BUDGET, SLAB_T, SOFA_D,
    SOFA_GAP, SOFA_GROUPS, SOFA_LEN, SOFA_SEATS, SOFA_TABLE, STAFF_W, STAND_Z, STOOL_HALF, STOOL_PITCH, STOREYS,
    SWIVEL_R, SWIVEL_T, TABLE_H, TABLE_HALF, TABLET_INSET, TOL, WALL_NORMALS)
from seoul_towers_sky_geom import (  # noqa: E402,F401
    _add, _angle_gap, _bearing, box_at, ccw, clip, _corner_extend, _cyl, _dot, facing, hull, inset, inside, _len, plate,
    poly_dist, _poly_gap, ray_hit, _rect_poly, _ring_member, _strip_poly, _sub, _unit, _yaw_facing)
from seoul_towers_sky_pod import (  # noqa: E402,F401
    crown, gate_box, gate_glazing, pod_box, pod_glazing, _wall)
from seoul_towers_sky_floor import (  # noqa: E402,F401
    BAR_FACES, CORE_FACES, design_level, Floor, is_design, level, sky_towers)
from seoul_towers_sky_shell import (  # noqa: E402,F401
    _ceiling_z, cove_glass, floor_pieces, guard_line, guards, lobby_glass, _models, shell)
from seoul_towers_sky_bar import (  # noqa: E402,F401
    bar, bar_fit, bar_half, bar_need, choose_bar, counter_back, stool)
from seoul_towers_sky_lounge import (  # noqa: E402,F401
    bench, bench_foot, bench_frame, chairs, Layout, lounge, lounge_foot, place, sofa_foot, sofa_frame, sofa_group,
    sofas)

towers_in_view, scope_spots, telescope, scope_plate = SV.towers_in_view, SV.scope_spots, SV.telescope, SV.scope_plate


# ---------------------------------------------------------------------------------------------------- one floor
def build_floor(ctx, rows, tower, towers, ids):
    fl = Floor(ctx, tower)
    sky, sub, meta = _models(rows, tower, ids)
    shell(rows, fl, meta("shell", M_SHELL))
    guards(rows, fl, meta("guard", M_SHELL))
    LB.cove(rows, cove_glass(fl), meta("cove", M_SHELL), z_ceiling=_ceiling_z(fl))
    if fl.gate:
        LB.cove(rows, lobby_glass(fl), meta("cove", M_SHELL), z_ceiling=_ceiling_z(fl))
        gate_glazing(rows, fl, meta("pod", M_GLAZING))
    elif fl.kind == KIND_POD:
        pod_glazing(rows, fl, meta("pod", M_GLAZING))
    _, row = LF.lift_lobby(rows, tower, fl.z, sky, ctx=ctx, ids=ids, floor_key=M_SKY, z_top=_ceiling_z(fl))
    LB.core_skin(rows, fl.lay, meta("core", M_CORE), z_floor=fl.z, z_ceiling=_ceiling_z(fl))
    view = towers_in_view(ctx, fl, towers)
    scopes = scope_spots(fl, view)
    names = []
    for s in scopes:
        telescope(rows, fl, s, meta("scope", M_DECK))
        names.append(scope_plate(rows, fl, s, meta("plate", M_DECK)))
    layout = Layout(fl, scopes)
    bar_faces, order_faces, bench_faces, bench_variants = fl.plan_faces()
    face, staff, stools = choose_bar(fl, scopes, DESIGN_STOOLS if fl.design else (MIN_STOOLS, BAR_STOOLS), bar_faces)
    anchor, foot = bar(rows, fl, face, staff, stools, meta("bar", M_BAR), meta("stool", M_BAR))
    layout.add(foot, CLEAR_AISLE)
    gaps = (CLEAR_AISLE, FLOAT_GAP, CLEAR_AISLE)
    lounge_anchor = (sofas(rows, fl, layout, order_faces, meta) if fl.design
                     else chairs(rows, fl, layout, order_faces, gaps, meta))
    benches = 0
    most = DESIGN_BENCHES if fl.design else BENCHES
    for _ in range(most):
        spot = place(layout, fl, bench_faces, bench_foot, bench_variants, gaps)
        if spot is None:
            print("NOTE seoul_towers_sky: %s has room for %d of %d benches" % (fl.key, benches, most))
            break
        bench(rows, fl, *spot, meta("bench", M_DECK))
        benches += 1
    key = tower["key"]
    anchors = dict(key=BAR_KEY + key, orderPoint=anchor["orderPoint"], seats=[_seat(s) for s in anchor["seats"]],
                   lounge=dict(key=LOUNGE_KEY + key, orderPoint=lounge_anchor["orderPoint"],
                               seats=[_seat(s) for s in lounge_anchor["seats"]]))
    info = dict(key=key, z=fl.z, top=fl.top, kind=fl.kind, barFace=face, staffLane=staff, stools=stools,
                scopes=len(scopes),
                names=[list(x) for x in names], benches=benches, view=len(view))
    return fl, row, anchors, info


def _seat(s):
    return dict(x=s["x"], y=s["y"], z=s["z"], yaw=s["yaw"])


def add(ctx, rows, towers):
    ids = TR.HouseIds()
    bands, lifts, floors, anchors = {}, {}, [], {}
    for tower in sky_towers(towers, MODULE):   # every tower stays in view (build_floor's towers)
        fl, row, anchor, info = build_floor(ctx, rows, tower, towers, ids)
        bands[tower["key"]] = [dict(z0=fl.z, z1=fl.top)] if fl.kind == KIND_ENVELOPE else []
        lifts[tower["key"]] = {M_SKY: row}
        floors.append(info)
        anchors[tower["key"]] = anchor
    return {KEY_CLEAR: bands, KEY_LIFTS: lifts, KEY_FLOORS: floors, KEY_ANCHORS: anchors}


# ---------------------------------------------------------------------------------------------------- checks
def checks(ctx, tables):
    """The sky floors' checks (seoul_towers_sky_checks.py, given this module's namespace)."""
    mod = runpy.run_path(str(HERE / "seoul_towers_sky_checks.py"), run_name="notmain")
    return mod["checks"](ctx, tables, globals())
