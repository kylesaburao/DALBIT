#!/usr/bin/env python3
"""The towers' sky floors (brief 42, s4; answers 10, 52, 53, 67, 82, 84; brief 60's later answers: "Empty shells,
interiors next"): seoul_towers.section(ctx) runs this module's `add(ctx, rows, towers)` and `checks(ctx, tables)`.
Each tower built here (sky_towers) gets a Model `SkyFloor` (stream default) in its Persistent model: an empty shell
round the tower's lift bank (floor, glazing, ceiling and the lift stop) until brief 60's item 17 furnishes it.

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
door.

Each floor holds (placement only through ctx, the tower records and the lift layout; no world coordinates):
- the LiftLobby (seoul_towers_lift.lift_lobby, floor key SkyFloor: the same plan x, y as the ground lobby's, so the
  landings stack), its shaft walls up to the ceiling, and the lobby's core_skin over it to the ceiling (the hall's
  upper sides and lintel, board-formed bands, brass rings);
- the floor slab (stone, cut round the shafts), the oak ceiling, a brass inlay ring round the core, and the lobby's
  cove round the glass under the ceiling (Fitout.cove's ledge, lip and glow strip, a Kit.Light Cove);
- the low guards inside the glass as the Sky Garden's (stone shoe, glass on its centre line, brass rail, the rail's
  top GUARD_H over the floor), GUARD_SET in from the glass's inner face; on the pod, none against a post, and each
  run stops an aisle short of a post so the passages beside the core keep CLEAR_AISLE.
Nothing else: no bar, stools, sofas, benches, telescopes or plates (brief 60's later answers).

API
    add(ctx, rows, towers) -> {"ClearBands": {key: [{z0, z1}]}, "Lifts": {key: {"SkyFloor": Lifts row}},
        "SkyFloors": [...]}: the floors of sky_towers(towers)
        Lifts: the sky landings' rows in the lobby's Lifts layout (seoul_towers.section merges the nested dicts).
        SkyFloors: per tower {key, z, top, kind ("envelope" | "pod" | "room")}.
    level(ctx, key, levels=LEVEL_M) -> (z, j): the floor line nearest levels[key] and its index.
    design_level(ctx, tower) -> (z, j): a design tower's finished floor (NEEDLE's the crown room's level) and the floor
        line nearest it.
    sky_towers(towers, stem=None) -> [tower]: the towers built here (the archive towers and the design towers whose
        kind is in DESIGN_BUILT); given stem, SKIP_NOTE for each design tower left out.
    pod_box(ctx, z) -> dict: the archive pod's plan box {x0, y0, x1, y1, z0, z1} (outer faces: floor slab's bottom to
        the roof's top) and its slot {y0, y1, xPost0, xPost1} (the posts' inner faces and their plan x span).
    gate_box(ctx, tower) -> (pod, door): the design pod's box and the far face's door (seoul_towers_sky_pod's).
    bench(rows, fl, face, along, d, radial, kw): the Sky Garden's bench (seoul_towers_sky_bench), which the terrace seats
    checks(ctx, tables) -> [(passed, message)]: seoul_towers_sky_checks.py's, given this module's namespace.

Modules. This file is the facade, build_floor and add()'s wiring and checks; its parts are sibling modules, each name
re-exported here (SKY.<name>), so checks() hands seoul_towers_sky_checks.py every name: seoul_towers_sky_values (the
sources, house values, decisions and names), seoul_towers_sky_geom (plan geometry), seoul_towers_sky_pod (SKY GATE's
pods), seoul_towers_sky_floor (levels, Floor), seoul_towers_sky_shell (slab, ceiling, guards, cove line),
seoul_towers_sky_bench (the garden's bench) and seoul_towers_sky_checks.py (the checks).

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
# re-exported for the towers' modules, the checks and the tests (noqa F401: not all are used here)
from seoul_towers_sky_values import (  # noqa: E402,F401
    AGENT_R, AVATAR_H, BAND_H, BENCH, BRASS_LINE, BRASS_LINE_D, CEIL_BOARD, CLEAR_AISLE, CLEAR_PRIMARY, CORE_WALL, CP,
    D, DESIGN_BUILT, DESIGN_KIND, DESIGN_LEVEL_M, DIFFUSER_T, DN, DOOR_H, EPS, FIN_BLACKSTONE, FIN_BRASS, FIN_CONCRETE,
    FIN_GLASS, FIN_GLOW, FIN_INVISIBLE, FIN_OAK, FIN_STAINLESS, FIN_STONE, FLOAT_GAP, FLOOR, FLOOR_IN, FRAME, GLASS_IN,
    GLASS_T, GLOW_W, GROUP, GUARD_GLASS, GUARD_H, GUARD_RAIL, GUARD_RAIL_H, GUARD_SET, KEY_CLEAR, KEY_FLOORS,
    KEY_LIFTS, KIND_ENVELOPE, KIND_POD, KIND_ROOM, _KIT, _kit_line, LEVEL_M, LOBBY_TOP, M_CORE, M_GLAZING, M_SHELL,
    M_SKY, MULLION_D, MULLION_PITCH, MULLION_W, N, P, POD_GLASS_IN, POD_LEN_SET, RECESS, ROLE, RP, S, SEAT, SEAT_PITCH,
    SEAT_T, SEAT_Z, SET, SG, SHELF_T, SHELL_MODELS, SHOE, SHOE_H, SKIP_NOTE, SKY_BUDGET, SLAB_T, STAND_Z, STOREYS, TOL,
    WALL_NORMALS)
from seoul_towers_sky_geom import (  # noqa: E402,F401
    _add, box_at, ccw, clip, _corner_extend, _dot, facing, hull, inset, inside, _len, plate, poly_dist, _poly_gap,
    ray_hit, _rect_poly, _ring_member, _sub, _unit)
from seoul_towers_sky_pod import (  # noqa: E402,F401
    crown, gate_box, gate_glazing, pod_box, pod_glazing, _wall)
from seoul_towers_sky_floor import (  # noqa: E402,F401
    CORE_FACES, design_level, Floor, glass_in, is_design, level, outline, sky_towers)
from seoul_towers_sky_shell import (  # noqa: E402,F401
    _ceiling_z, cove_glass, floor_pieces, guard_line, guards, lobby_glass, _models, shell)
from seoul_towers_sky_bench import (  # noqa: E402,F401
    bench, bench_frame)


# ---------------------------------------------------------------------------------------------------- one floor
def build_floor(ctx, rows, tower, ids):
    """One tower's empty shell: its floor, ceiling, guards, cove, glazing (the pods'), the lift stop and the core's
    skin."""
    fl = Floor(ctx, tower)
    sky, _, meta = _models(rows, tower, ids)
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
    return fl, row, dict(key=tower["key"], z=fl.z, top=fl.top, kind=fl.kind)


def add(ctx, rows, towers):
    ids = TR.HouseIds()
    bands, lifts, floors = {}, {}, []
    for tower in sky_towers(towers, MODULE):
        fl, row, info = build_floor(ctx, rows, tower, ids)
        bands[tower["key"]] = [dict(z0=fl.z, z1=fl.top)] if fl.kind == KIND_ENVELOPE else []
        lifts[tower["key"]] = {M_SKY: row}
        floors.append(info)
    return {KEY_CLEAR: bands, KEY_LIFTS: lifts, KEY_FLOORS: floors}


# ---------------------------------------------------------------------------------------------------- checks
def checks(ctx, tables):
    """The sky floors' checks (seoul_towers_sky_checks.py, given this module's namespace)."""
    mod = runpy.run_path(str(HERE / "seoul_towers_sky_checks.py"), run_name="notmain")
    return mod["checks"](ctx, tables, globals())
