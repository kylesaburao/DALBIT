#!/usr/bin/env python3
"""The technical levels' dock hall and truck ramp (brief 42 answers 23, 47 and 62): s5's fit-out module for the Dock
record, by the s5 contract (seoul_below_kit.py, the layout records, the row writer), on the emitter it shares with
seoul_below_stores.py. Python 3, stdlib only; it emits rows, Luau gets only rows. Heights are relative to a frame's
floor, as the kit's.

What it owns
- The dock hall: kit.room_shell with a concrete floor, HwaWalkDown lights high over the apron; its omitted side the
  ramp comes through (built here, banded as the kit's walls, with the truck opening and its sill).
- The raised platform, held off the hall's wall faces: its bays (levellers flush in its top, bumpers, an open
  roller-door frame and a bay number each; bollards, kerb guides and wheel stops on the apron), steps up (STAIR_RISER
  risers) at one end and a trolley ramp at the other, roll cages and pallet jacks along its back. Nothing stands in
  front of the hall's doors (the goods lift's lobby side is the lifts module's).
- A parked electric box truck (decor) in the middle bay: the district's van (Traffic's composition) with a cargo box.
- The ramp: straight from the street (z_top, s1's loading yard) down to the apron (z_bottom), open to the sky:
  retaining walls inside its width rising to the street with a stone coping and a steel guard rail, a raised footpath
  on its left (+v seen from the head), lane markings, a grated drain across the foot, wall lights, a height bar at the
  head with its signs, a head wall over the hall opening with the 하역장 DOCK sign. Players may walk all of it.

API
    build(ctx, layout, w, kit) -> None      the Dock record layout["Dock"] into w (nothing when it has none)
    dock_of(layout) -> Dock or None         the layout's Dock record (the one place the layout's key is read)
    dock_layout(dock, hs) -> dict           the dock's plan: platform rect and edge, bays, steps, trolley ramp, the
                                            ramp's run and slope, the hall opening (pure)
    end_checks(dock, hs) -> [(passed, msg)] the steps and the trolley ramp at the platform's ends (answer 133; pure)
    ramp_cross(width) -> dict               the ramp's strips across its width (pure)
    head_top(hs) -> float                   how far over the ramp's head the dock builds at most (its height bar's top)
    ROLES, ROLES_SET, WALKABLE (Meta components whose tops a player walks on), SIGNS, KERB_H, the size tables

Record (the contract's): Dock {hall: Room, platform {cx, cy, yaw, w, d, z0, z1}, bays [{cx, cy, yaw, width}], ramp {a,
b, width, z_top, z_bottom, drain_w}, passage: Room (optional, kit.DOCK_PASSAGE: the yard stair's passage beside the ramp,
built here with kit.room_shell; its door in the hall's portal wall is the hall's door on that side)}. The ramp's a is
its head, b its foot on the outer face of the hall's omitted side (the portal); its width is the whole ramp's, its walls
included; it slopes all the way from a to b; drain_w the grated drain across the truck opening inside the hall, at the
apron's back against the portal (the ramp's level foot is the hall's). The platform's z0 is the hall's floor; it runs
square to the hall.

The suite: python3 studio/context/tests/seoul_below_stores_test.py
"""
import math
import os
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import seoul_below_structure as structure  # noqa: E402 (the dock sumps it builds in the hall's floor)
from seoul_below_locks import LIT, LIT_DECOR, TRIM_LOCKED  # noqa: E402
from seoul_below_stores import (  # noqa: E402
    DECOR, SOLID, Fit, Space, check_fin, door_zones, local_xy, plan_xy, rect_hits, warn,
)

WHO = "seoul_below_dock"  # the module name its warnings carry

# The district's street vocabulary (curbs, bollards, lines, guards, the van), read from its plan: one source.
_DP = runpy.run_path(os.path.join(HERE, "district_plan.py"), run_name="notmain")
_G = _DP["G"]
BOLLARD = _DP["S"]["bollard"]
VAN = _DP["CAR_TYPES"]["van"]
VAN_SHAPE = _DP["CAR_SHAPES"]["van"]
CAR_KIT = _DP["CAR_KIT"]
OVERHANG = _DP["OVERHANG"]
M_PER_STUD = _DP["M_PER_STUD"]
KERB_H = -_G["road_z"]  # the district's road sits this far under its paving: the curb's height

EPS = 1e-6   # why: a run shorter than this is none (a level stretch the slope reaches)
LAYOUT_DOCK = "Dock"  # the layout's Dock record (the contract's step A key)
LAYOUT_LIFTS = "Lifts"  # the layout's Lift records (a shaft standing in the hall's wall)
LIGHT_FACE_DOWN = "Bottom"
WALK_LIGHT = "HwaWalkDown"  # a Kit.Light kind (contract: existing kinds only)
KIT_LIGHT = "kit:"

# Finishes the kit's FIN roles don't name (Palette entries checked against the kit's list; the truck's body a
# Context.Finish entry, as the district's cars).
OWN_FIN = dict(road="P:Charcoal", paint="P:Ceramic", stone="P:Stone", glass="P:Water", body="F:TaxiBody",
               rubber="P:Hood")

ROLES = dict(
    hall_wall="dock_wall", platform="dock_platform", leveller="dock_leveller", bumper="dock_bumper",
    bay_frame="dock_bay_frame", bollard="dock_bollard", guide="dock_kerb_guide", wheel_stop="dock_wheel_stop",
    truck="dock_truck", jack="dock_pallet_jack", roll_cage="dock_roll_cage", steps="dock_steps",
    trolley_ramp="dock_trolley_ramp", dock_sign="dock_sign",
    road="ramp_road", footpath="ramp_footpath", ramp_wall="ramp_wall", coping="ramp_coping", guard="ramp_guard",
    marking="ramp_marking", drain="ramp_drain", wall_light="ramp_wall_light", height_bar="ramp_height_bar",
    head_wall="ramp_head_wall",
)
ROLES_SET = frozenset(ROLES.values())
# Components whose tops a player walks on (floors, not obstacles).
WALKABLE = frozenset((ROLES["road"], ROLES["footpath"], ROLES["platform"], ROLES["leveller"], ROLES["steps"],
                      ROLES["trolley_ramp"], ROLES["drain"], ROLES["guide"], ROLES["wheel_stop"]))
SIGNS = dict(dock=("하역장", "DOCK"), bay=("%d번", "BAY %d"), height=("높이 제한 %.1fM", "HEIGHT LIMIT %.1f M"))

PLATFORM = dict(top_t=0.3, edge=1, why="a 9 cm wearing top over the dock's concrete; props 30 cm in from its edges")
LEVELLER = dict(w=7, d=8, why="2.1 m x 2.4 m dock levellers, flush in the platform's top at each bay")
BUMPER = dict(w=1.2, h=2, proud=0.8, drop=0.3, why="rubber dock bumpers either side of the leveller")
BAY = dict(door_w=10, door_h=12, post=0.6, head=0.8, box=1.6, ceiling_clear=1,
           why="3 m x 3.6 m open roller-door frames: steel guides, a head and the roller's box over it, 0.3 m under "
               "the ceiling's services")
GUIDE = dict(w=1, gap=1, len_share=0.6, start=3,
             why="30 cm kerb guides 30 cm off the truck's tyres along 60% of it, starting clear of the bollards")
STOP = dict(len=3, d=0.8, gap=0.2, why="a 0.9 m wheel stop behind each rear wheel, as high as the curb")
STEPS = dict(w=8, nosing=0.3, nosing_t=0.05, end_gap=1, landing=6,
             why="steps the single BOH door's width with a lit nosing, a stud off the hall's end wall; 6 kept clear "
                 "at their head")
TROLLEY = dict(w=6, slope=1 / 8, why="a 1.8 m trolley ramp at answer 47's limit, 1:8")
JACK = dict(fork_l=4, fork_w=0.6, fork_gap=1.2, fork_t=0.3, body=1.2, body_h=1.6, handle=0.2, handle_h=3.6,
            grip=1.2, why="a hand pallet jack: 1.2 m forks, its pump body and an upright handle with a grip")
ROLL_CAGE = dict(l=2.4, d=2.4, h=5.6, deck_t=0.2, castor=0.4, post=0.2, wire=0.1, wires=3, rail=0.2, gap=1,
                 why="a 0.7 m roll cage, 1.7 m tall, on castors, mesh on three sides; 0.3 m between props")
PROPS = dict(cages=3, jacks=2, why="three roll cages and two pallet jacks parked along the platform's back")
TRUCK = dict(len=30, h=11, box_gap=0.5, seam=0.1, bumper_gap=0.2,
             why="an electric box truck, 9 m (the maeul bus's length, so it takes the bus's corners) and 3.3 m tall; "
                 "the district's van cab and running gear, a box behind")
RAMP = dict(slope_max=1 / 8, wall_t=1.5, coping_t=0.4, coping_over=0.3, foot_w=5, head_t=1.5,
            line_w=_G["line_w"], line_t=0.05, line_lift=0.02, line_in=0.5, dash=_G["dash"], gap=_G["gap"],
            guard_post=0.4, guard_step=8, guard_h=_G["guard_h"], rail_h=_G["rail"]["h"], rail_w=_G["rail"]["w"],
            mid_at=0.5, light_step=16, light_z=10, light=(1.2, 0.6, 0.5), lens_t=0.1, bar_post=0.8, bar_t=1.2,
            bar_set=2, sign_gap=1,
            why="answer 47: at most 1:8; 45 cm retaining walls with a stone coping and the district's guard height and "
                "rail (steel posts 2.4 m apart, a mid rail at half height); a 1.5 m raised footpath, a 0.9 m grated "
                "drain, the district's lines and dashes; a wall light every 4.8 m, 3 m up; a height bar on posts 0.6 m "
                "in from the head")
HEADROOM = dict(clear=2.3, why="the height bar and the hall opening clear the truck's box by 0.7 m")


# --- pure plans ---------------------------------------------------------------------------------------------------
def ramp_cross(width):
    """The ramp's strips across v: its walls, the footpath (+v side) and the road, each (v0, v1)."""
    h, t = width / 2, RAMP["wall_t"]
    return dict(wall_l=(h - t, h), wall_r=(-h, -h + t), foot=(h - t - RAMP["foot_w"], h - t),
                road=(-h + t, h - t - RAMP["foot_w"]), clear=(-h + t, h - t))


def _ramp_face(dock, hs):
    """Which side of the hall the ramp comes through and how far along it the hall's outer face is."""
    hall, ramp = dock["hall"], dock["ramp"]
    a, b = local_xy(hall, *ramp["a"]), local_xy(hall, *ramp["b"])
    hw, hd, t = hall["w"] / 2, hall["d"] / 2, hs["WALL_T"]
    faces = {"u-": (0, -1, -hw - t), "u+": (0, 1, hw + t), "v-": (1, -1, -hd - t), "v+": (1, 1, hd + t)}
    side = max(faces, key=lambda k: faces[k][1] * (a[faces[k][0]] - faces[k][2]))
    axis, sgn, at = faces[side]
    length = math.hypot(b[0] - a[0], b[1] - a[1])
    along = (b[axis] - a[axis]) / length
    if abs(along + sgn) > 1e-3:
        raise ValueError("seoul_below_dock: %s's ramp must meet its %s wall square" % (hall["name"], side))
    if side not in hall.get("omit", ()):
        raise ValueError("seoul_below_dock: %s must omit its %s side, the ramp's wall" % (hall["name"], side))
    s_face = (at - a[axis]) / along
    cross = b[1 - axis] + (hw + t if side[0] == "v" else hd)  # the crossing's s along the wall line (kit's sides)
    return side, s_face, cross


def _platform_rect(dock, hs):
    """The platform's rect in its own frame, held FIT_OFF off the hall's wall faces (clear of their skirting)."""
    pl, hall = dock["platform"], dock["hall"]
    turn = (pl["yaw"] - hall["yaw"]) % 90.0
    if min(turn, 90.0 - turn) > 1e-6:
        raise ValueError("seoul_below_dock: %s's platform must run square to the hall" % hall["name"])
    off = hs["FIT_OFF"]
    hw, hd = hall["w"] / 2 - off, hall["d"] / 2 - off
    pts = [local_xy(pl, *plan_xy(hall, u, v)) for u in (-hw, hw) for v in (-hd, hd)]
    lim = (min(p[0] for p in pts), min(p[1] for p in pts), max(p[0] for p in pts), max(p[1] for p in pts))
    return (max(-pl["w"] / 2, lim[0]), max(-pl["d"] / 2, lim[1]), min(pl["w"] / 2, lim[2]), min(pl["d"] / 2, lim[3]))


def dock_layout(dock, hs):
    """The dock's plan in the platform's frame: its rect (held off the hall's walls), the apron side (+1 or -1 of v),
    its edge and back, the bays' u, the parked bay,
    the steps (u centre, risers, run) and the trolley ramp (u centre, run), each None when no end has room for it
    (warned); and the ramp's run: the hall side it comes
    through, s_face (head to the hall's outer face), s_end (to its bands), s_slope, slope, drop, the opening's s and
    clear width, and the truck opening's height."""
    pl, hall, ramp = dock["platform"], dock["hall"], dock["ramp"]
    bays = [local_xy(pl, b["cx"], b["cy"]) for b in dock["bays"]]
    side = 1 if sum(v for _, v in bays) >= 0 else -1
    bay_us = sorted(u for u, _ in bays)
    rise = pl["z1"] - pl["z0"]
    risers = int(round(rise / hs["STAIR_RISER"]))
    if abs(risers * hs["STAIR_RISER"] - rise) > 1e-6:
        raise ValueError("seoul_below_dock: the platform's rise %.2f isn't whole risers" % rise)
    rect = _platform_rect(dock, hs)
    reach = BAY["door_w"] / 2 + BAY["post"] + 2 * BOLLARD["r"]
    lo_free, hi_free = bay_us[0] - reach - rect[0], rect[2] - bay_us[-1] - reach
    end = -1 if lo_free >= hi_free else 1
    if min(lo_free, hi_free) < -hs["FIT_OFF"]:
        raise ValueError("seoul_below_dock: %s's bays reach %.1f past its platform" % (hall["name"], -min(lo_free,
                                                                                                         hi_free)))
    ends = {-1: rect[0], 1: rect[2]}
    steps = trolley = None    # each at a platform end when that end has room for it, else left out with a warning
    if max(lo_free, hi_free) >= STEPS["w"] + STEPS["end_gap"]:
        steps = (ends[end] - end * (STEPS["end_gap"] + STEPS["w"] / 2), risers, (risers - 1) * hs["STAIR_TREAD"])
    else:
        warn("%s's platform ends leave %.1f, not %.1f, for its steps; left out" % (
            hall["name"], max(lo_free, hi_free), STEPS["w"] + STEPS["end_gap"]), WHO)
    if min(lo_free, hi_free) >= TROLLEY["w"] + STEPS["end_gap"]:
        trolley = (ends[-end] + end * (STEPS["end_gap"] + TROLLEY["w"] / 2), rise / TROLLEY["slope"])
    else:
        warn("%s's platform ends leave %.1f, not %.1f, for its trolley ramp; left out" % (
            hall["name"], min(lo_free, hi_free), TROLLEY["w"] + STEPS["end_gap"]), WHO)
    face_side, s_face, cross = _ramp_face(dock, hs)
    drop = ramp["z_top"] - ramp["z_bottom"]
    s_slope = s_face            # the slope runs to the portal: the level foot is inside the hall
    if drop / s_slope > RAMP["slope_max"] + 1e-9:
        raise ValueError("seoul_below_dock: the ramp falls %.2f over %.1f, steeper than 1:8" % (drop, s_slope))
    cr = ramp_cross(ramp["width"])
    open_h = min(TRUCK["h"] + HEADROOM["clear"], hall["h"] - BAY["ceiling_clear"])
    return dict(side=side, rect=rect, edge=rect[3] if side > 0 else rect[1], back=rect[1] if side > 0 else rect[3],
                bay_us=bay_us, parked=len(bay_us) // 2, rise=rise, risers=risers, reach=reach,
                steps=steps, trolley=trolley,
                face_side=face_side, s_face=s_face, s_end=s_face - hs["RECESS"], s_slope=s_slope,
                slope=drop / s_slope, drop=drop, opening_s=cross, opening_w=cr["clear"][1] - cr["clear"][0],
                open_h=open_h)

def end_checks(dock, hs):
    """(passed, message) for the steps and the trolley ramp (answer 133): each present at a platform end on its front
    edge, at least STEPS' end_gap off the hall's end wall and clear of the outer bay's door post and bollards."""
    plan = dock_layout(dock, hs)
    u0, _, u1, _ = plan["rect"]
    out = []
    for name, item, wdt in (("steps", plan["steps"], STEPS["w"]), ("trolley ramp", plan["trolley"], TROLLEY["w"])):
        if item is None:
            out.append((False, "dock %s: none, the platform's ends have no room beside the bays" % name))
            continue
        lo, hi = item[0] - wdt / 2, item[0] + wdt / 2
        wall = min(lo - u0, u1 - hi)
        bay = min(abs(u - item[0]) for u in plan["bay_us"]) - plan["reach"] - wdt / 2
        out.append((wall >= STEPS["end_gap"] - EPS and bay >= -EPS,
                    "dock %s: %g wide on the platform's front edge at u %.1f, %.2f off the end wall, %.2f clear of "
                    "the outer bay's door post and bollards, %g kept clear at its head" % (
                        name, wdt, item[0], wall, bay, STEPS["landing"])))
    return out


# --- the dock -----------------------------------------------------------------------------------------------------
def dock_of(layout):
    return layout.get(LAYOUT_DOCK)


def build(ctx, layout, w, kit):
    """The Dock record in layout (its hall, platform, bays, truck and ramp, and its passage room when it has one), into
    w."""
    dock = dock_of(layout)
    if dock is None:
        return
    check_fin(OWN_FIN, kit)
    _dock(w, kit, kit.house(), dock, {}, layout)
    passage = dock.get(kit.DOCK_PASSAGE)
    if passage is not None:
        kit.room_shell(w, passage, model=w.model(passage["name"]), lights=WALK_LIGHT,
                       finishes=dict(floor=kit.FIN["floor_plant"]))


def _drain_cut(hall, ramp, plan, hs):
    """The ramp's drain (drain_rect, inside the hall) as a hall-local rect: the tiles' cut over it."""
    a, b = ramp["a"], ramp["b"]
    L = math.hypot(b[0] - a[0], b[1] - a[1])
    du, dv = ((b[0] - a[0]) / L, (b[1] - a[1]) / L), (-(b[1] - a[1]) / L, (b[0] - a[0]) / L)
    u0, u1, v0, v1 = drain_rect(ramp, plan, hs)
    pts = [local_xy(hall, a[0] + du[0] * u + dv[0] * v, a[1] + du[1] * u + dv[1] * v) for u in (u0, u1)
           for v in (v0, v1)]
    return (min(p[0] for p in pts), min(p[1] for p in pts), max(p[0] for p in pts), max(p[1] for p in pts))


def _local_rect(hall, rec):
    """A record's rect {cx, cy, yaw, w, d} (square to the hall) as a hall-local rect (u0, v0, u1, v1)."""
    c, s = math.cos(math.radians(rec["yaw"])), math.sin(math.radians(rec["yaw"]))
    pts = [local_xy(hall, rec["cx"] + a * c - b * s, rec["cy"] + a * s + b * c)
           for a in (-rec["w"] / 2, rec["w"] / 2) for b in (-rec["d"] / 2, rec["d"] / 2)]
    return (min(p[0] for p in pts), min(p[1] for p in pts), max(p[0] for p in pts), max(p[1] for p in pts))


def _dock(w, kit, hs, dock, ids, layout):
    hall, pl, ramp = dock["hall"], dock["platform"], dock["ramp"]
    plan = dock_layout(dock, hs)
    sp = Space(w, kit, hs, hall["name"], ids)
    # a lift shaft whose door wall stands in the hall's wall (a DOOR_LIFT door) rises through the hall's slabs there
    shafts = [_local_rect(hall, lf["shaft"]) for lf in layout.get(LAYOUT_LIFTS, ())
              if any(d.get("to") == lf["id"] and d.get("kind") == kit.DOOR_LIFT for d in hall.get("doors", ()))]
    kit.room_shell(w, hall, model=sp.model, lights=WALK_LIGHT, finishes=dict(floor=kit.FIN["floor_plant"]),
                   keep=(plan["face_side"],),   # the portal wall (_hall_wall) stands on the hall's slabs
                   slab_cuts=[_local_rect(hall, sm) for sm in structure.dock_sumps(layout)] + shafts,
                   roof_cuts=shafts, floor_cuts=[_drain_cut(hall, dock["ramp"], plan, hs)])
    hfit = Fit(sp, kit.Frame.of(hall))
    _hall_wall(hfit, hall, plan)
    _ramp_drain(sp, _ramp_frame(kit, ramp), ramp, plan)
    pfit = Fit(Space(w, kit, hs, hall["name"] + " Platform", ids), kit.Frame(pl["cx"], pl["cy"], pl["z0"], pl["yaw"]))
    _platform(pfit, plan)
    for i, bu in enumerate(plan["bay_us"]):
        _bay(pfit, plan, bu, i + 1, hall["h"] - (pl["z0"] - hall["z"]))
    _steps(pfit, plan)
    _trolley_ramp(pfit, plan)
    _props(pfit, dock, plan)
    tfit = Fit(Space(w, kit, hs, hall["name"] + " Truck", ids), pfit.f)
    _truck(tfit, plan)
    rsp = Space(w, kit, hs, hall["name"] + " Ramp", ids)
    _ramp(Fit(rsp, _ramp_frame(kit, ramp)), ramp, plan)


def _ramp_frame(kit, ramp):
    """The ramp's frame: at its head, u down it to the hall, z the street's at the head."""
    a, b = ramp["a"], ramp["b"]
    return kit.Frame(a[0], a[1], ramp["z_top"], math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])))


def _ramp_drain(sp, rf, ramp, plan):
    """The grated drain across the truck opening inside the hall (drain_rect), the hall's piece."""
    u0, u1, v0, v1 = drain_rect(ramp, plan, sp.hs)
    sp.kit.drain_channel(sp.w, rf, (u0 + u1) / 2, v0, (u0 + u1) / 2, v1, -plan["drop"], u1 - u0, model=sp.model,
                         meta=sp.piece(ROLES["drain"]))


def _hall_wall(fit, hall, plan):
    """The hall's omitted side the ramp comes through: banded as the kit's walls, the truck opening its clear width,
    and a house door for each of the hall's doors on that side (the yard stair's passage)."""
    hs, kit = fit.sp.hs, fit.sp.kit
    t, ft = hs["WALL_T"], hs["FINISH_T"]
    hw, hd, h = hall["w"] / 2, hall["d"] / 2, hall["h"]
    side = plan["face_side"]
    sgn = -1 if side.endswith("-") else 1
    if side[0] == "v":
        a, b = (-hw - t, sgn * (hd + t / 2)), (hw + t, sgn * (hd + t / 2))
    else:
        a, b = (sgn * (hw + t / 2), -hd), (sgn * (hw + t / 2), hd)
    lead = hw + t if side[0] == "v" else hd      # a door's s (from the wall's middle) to the wall's start
    m = fit.sp.piece(ROLES["hall_wall"])
    doors = [d for d in hall.get("doors", ()) if d["side"] == side]
    openings = [(plan["opening_s"], plan["opening_w"], ft + plan["open_h"], ft)]
    openings += [(lead + d["s"], d["width"], hs["DOOR_OPENING_H"] + ft) for d in doors]
    kit.wall(fit.sp.w, fit.f, a[0], a[1], b[0], b[1], -ft, h + 2 * ft, t, finish=kit.FIN["wall_dark"],
             model=fit.sp.model, openings=openings, meta=m, bands=True, face=(ft, h + ft))
    wall_yaw = fit.f.run(a[0], a[1], b[0], b[1])[1]
    for d in doors:
        u, v = (d["s"], a[1]) if side[0] == "v" else (a[0], d["s"])
        kit.door(fit.sp.w, fit.f, u, v, 0, d["width"], wall_yaw, model=fit.sp.model,
                 double=d["width"] > hs["DOOR_W_SINGLE"], meta=m)


def _platform(fit, plan):
    """The platform's concrete body and wearing top, the levellers flush in the top at each bay."""
    k = fit.fin
    s, (u0, v0, u1, v1) = plan["side"], plan["rect"]
    m = fit.sp.piece(ROLES["platform"])
    zt = plan["rise"] - PLATFORM["top_t"]
    fit.rect(m, plan["rect"], 0, zt, k["slab"], SOLID)
    lv0, lv1 = sorted((plan["edge"], plan["edge"] - s * LEVELLER["d"]))
    back = (u0, v0, u1, lv0) if s > 0 else (u0, lv1, u1, v1)
    fit.rect(m, back, zt, PLATFORM["top_t"], k["floor_plant"], SOLID)
    u = u0
    for bu in plan["bay_us"]:
        a, b = bu - LEVELLER["w"] / 2, bu + LEVELLER["w"] / 2
        fit.rect(m, (u, lv0, a, lv1), zt, PLATFORM["top_t"], k["floor_plant"], SOLID)
        fit.rect(fit.sp.piece(ROLES["leveller"]), (a, lv0, b, lv1), zt, PLATFORM["top_t"], k["grate"], SOLID)
        u = b
    fit.rect(m, (u, lv0, u1, lv1), zt, PLATFORM["top_t"], k["floor_plant"], SOLID)


def _bay(fit, plan, bu, number, room_h):
    """One bay: bumpers on the platform's face, an open roller-door frame with its number, bollards in front of its
    posts, kerb guides and wheel stops on the apron."""
    k, s, e = fit.fin, plan["side"], plan["edge"]
    rise = plan["rise"]
    mb = fit.sp.piece(ROLES["bumper"])
    for d in (-1, 1):
        fit.box(mb, bu + d * (LEVELLER["w"] / 2 + BUMPER["w"] / 2), e + s * BUMPER["proud"] / 2,
                rise - BUMPER["drop"] - BUMPER["h"], BUMPER["w"], BUMPER["proud"], BUMPER["h"], OWN_FIN["rubber"])
    mf = fit.sp.piece(ROLES["bay_frame"])
    dh = min(BAY["door_h"], room_h - rise - BAY["head"] - BAY["box"] - BAY["ceiling_clear"])
    pv = e - s * BAY["post"] / 2
    for d in (-1, 1):
        fit.box(mf, bu + d * (BAY["door_w"] / 2 + BAY["post"] / 2), pv, rise, BAY["post"], BAY["post"], dh,
                k["grate"])
    span = BAY["door_w"] + 2 * BAY["post"]
    fit.box(mf, bu, pv, rise + dh, span, BAY["post"], BAY["head"], k["grate"])
    fit.box(mf, bu, e - s * BAY["box"] / 2, rise + dh + BAY["head"], span, BAY["box"], BAY["box"], k["hood"])
    text = (SIGNS["bay"][0] % number, SIGNS["bay"][1] % number)
    fit.sign(fit.sp.piece(ROLES["dock_sign"]), bu, e, rise + dh + BAY["head"] + BAY["box"] / 2,
             90.0 * s, text, off=fit.sp.hs["COPLANAR_SET"])
    for d in (-1, 1):
        _bollard(fit, bu + d * (BAY["door_w"] / 2 + BAY["post"] / 2),
                 e + s * (BUMPER["proud"] + BOLLARD["r"] + STOP["gap"]))
    half = VAN["wid"] / 2
    mg = fit.sp.piece(ROLES["guide"])
    g0 = e + s * GUIDE["start"]
    glen = TRUCK["len"] * GUIDE["len_share"]
    for d in (-1, 1):
        fit.box(mg, bu + d * (half + GUIDE["gap"] + GUIDE["w"] / 2), g0 + s * glen / 2, 0, GUIDE["w"], glen, KERB_H,
                k["slab"])
    ms = fit.sp.piece(ROLES["wheel_stop"])
    tyre = half - CAR_KIT["tyre_in"] - VAN_SHAPE["tw"] / 2
    axle = BUMPER["proud"] + TRUCK["bumper_gap"] + OVERHANG[1] * TRUCK["len"]
    sv = e + s * (axle - VAN_SHAPE["r"] - STOP["gap"] - STOP["d"] / 2)
    for d in (-1, 1):
        fit.box(ms, bu + d * tyre, sv, 0, STOP["len"], STOP["d"], KERB_H, OWN_FIN["rubber"])


def _bollard(fit, u, v):
    """The district's bollard: a stone post with a brass band and a dark cap."""
    b = BOLLARD
    m = fit.sp.piece(ROLES["bollard"])
    body = b["h"] - b["cap_h"]
    fit.vcyl(m, u, v, 0, body, 2 * b["r"], OWN_FIN["stone"])
    fit.vcyl(m, u, v, body, b["h"], 2 * b["cap_r"], fit.fin["hood"])
    fit.vcyl(m, u, v, b["band_z"], b["band_z"] + b["band_h"], 2 * b["r"] + 2 * fit.sp.hs["RECESS"],
             fit.fin["trim"], DECOR)


def _steps(fit, plan):
    """Steps up the platform's apron face at one end: STAIR_RISER risers, STAIR_TREAD treads, lit nosings."""
    hs, s, e = fit.sp.hs, plan["side"], plan["edge"]
    if plan["steps"] is None:
        return
    su, n, _ = plan["steps"]
    m = fit.sp.piece(ROLES["steps"])
    T, R = hs["STAIR_TREAD"], hs["STAIR_RISER"]
    for k in range(1, n):
        near = e + s * (n - 1 - k) * T
        far = near + s * T
        fit.rect(m, (su - STEPS["w"] / 2, min(near, far), su + STEPS["w"] / 2, max(near, far)), 0, k * R,
                 fit.fin["slab"], SOLID)
        nv = far - s * STEPS["nosing"] / 2
        fit.box(m, su, nv, k * R, STEPS["w"], STEPS["nosing"], STEPS["nosing_t"],
                fit.fin["glow"], LIT)


def _trolley_ramp(fit, plan):
    """A wedge from the apron up to the platform's top at the other end, its tall face against the platform."""
    s, e = plan["side"], plan["edge"]
    if plan["trolley"] is None:
        return
    tu, run = plan["trolley"]
    fit.wedge(fit.sp.piece(ROLES["trolley_ramp"]), tu, e + s * run / 2, 0, TROLLEY["w"], run, plan["rise"],
              fit.fin["slab"], SOLID, yaw=0.0 if s > 0 else 180.0)


def _props(fit, dock, plan):
    """Roll cages and pallet jacks parked along the platform's back, clear of the hall's door mouths, the steps' head
    and the trolley ramp's."""
    pl, hall, s = dock["platform"], dock["hall"], plan["side"]
    u0, v0, u1, v1 = plan["rect"]
    zones = []
    for z in door_zones(hall, 0.0):
        pts = [local_xy(pl, *plan_xy(hall, u, v)) for u in (z[0], z[2]) for v in (z[1], z[3])]
        zones.append((min(p[0] for p in pts), min(p[1] for p in pts), max(p[0] for p in pts), max(p[1] for p in pts)))
    for item, wdt in ((plan["steps"], STEPS["w"]), (plan["trolley"], TROLLEY["w"])):
        if item is None:
            continue
        cu = item[0]
        land = sorted((plan["edge"], plan["edge"] - s * STEPS["landing"]))
        zones.append((cu - wdt / 2, land[0], cu + wdt / 2, land[1]))
    back = plan["back"] + s * PLATFORM["edge"]
    rc = ROLL_CAGE
    depth = max(rc["d"], JACK["fork_l"] + JACK["body"])
    if v1 - v0 - LEVELLER["d"] - PLATFORM["edge"] < depth:
        raise ValueError("seoul_below_dock: %s's platform is too shallow for its props" % hall["name"])
    queue = ["cage"] * PROPS["cages"] + ["jack"] * PROPS["jacks"]
    u = u0 + PLATFORM["edge"]
    while len(queue) > 0 and u + rc["l"] <= u1 - PLATFORM["edge"]:
        lv = sorted((back, back + s * depth))
        if any(rect_hits((u, lv[0], u + rc["l"], lv[1]), z) for z in zones):
            u += 1.0  # slide past a door's mouth a stud at a time
            continue
        kind = queue.pop(0)
        if kind == "cage":
            _roll_cage(fit, u + rc["l"] / 2, back + s * rc["d"] / 2, plan["rise"])
        else:
            _jack(fit, u + rc["l"] / 2, back, s, plan["rise"])
        u += rc["l"] + rc["gap"]
    if len(queue) > 0:
        warn("%s's platform has no room for %d of its props" % (hall["name"], len(queue)), WHO)




def _roll_cage(fit, u, v, z):
    """A roll cage on castors: a deck, corner posts, a top rail and mesh wires on three sides (open to +u)."""
    rc, k = ROLL_CAGE, fit.fin
    m = fit.sp.piece(ROLES["roll_cage"])
    hl, hd, p = rc["l"] / 2, rc["d"] / 2, rc["post"]
    for du in (-1, 1):
        for dv in (-1, 1):
            fit.box(m, u + du * (hl - p), v + dv * (hd - p), z, p, p, rc["castor"], k["hood"], DECOR)
    zd = z + rc["castor"]
    fit.box(m, u, v, zd, rc["l"], rc["d"], rc["deck_t"], k["grate"])
    zp, ph = zd + rc["deck_t"], rc["h"] - rc["castor"] - rc["deck_t"]
    for du in (-1, 1):
        for dv in (-1, 1):
            fit.box(m, u + du * (hl - p / 2), v + dv * (hd - p / 2), zp, p, p, ph, k["steel"])
    sides = (((-1, 0), rc["d"] - 2 * p), ((0, -1), rc["l"] - 2 * p), ((0, 1), rc["l"] - 2 * p))
    for (du, dv), run in sides:
        cu, cv = u + du * (hl - p / 2), v + dv * (hd - p / 2)
        along_v = du != 0
        su, sv = (rc["rail"], run) if along_v else (run, rc["rail"])
        fit.box(m, cu, cv, zp + ph - rc["rail"], su, sv, rc["rail"], k["steel"])
        for i in range(rc["wires"]):
            o = -run / 2 + run * (i + 1) / (rc["wires"] + 1)
            wu, wv = (cu, cv + o) if along_v else (cu + o, cv)
            fit.box(m, wu, wv, zp, rc["wire"], rc["wire"], ph - rc["rail"], k["steel"])


def _jack(fit, u, back, s, z):
    """A hand pallet jack, its forks toward the platform's front, its body and handle at the back."""
    j, k = JACK, fit.fin
    m = fit.sp.piece(ROLES["jack"])
    bv = back + s * j["body"] / 2
    fit.box(m, u, bv, z, j["fork_gap"] + 2 * j["fork_w"], j["body"], j["body_h"], k["hood"])
    for d in (-1, 1):
        fit.box(m, u + d * (j["fork_gap"] / 2 + j["fork_w"] / 2), back + s * (j["body"] + j["fork_l"] / 2), z,
                j["fork_w"], j["fork_l"], j["fork_t"], k["hood"])
    zh = z + j["body_h"]
    fit.box(m, u, bv, zh, j["handle"], j["handle"], j["handle_h"], k["steel"])
    fit.box(m, u, bv, zh + j["handle_h"], j["grip"], j["handle"], j["handle"], k["black"])


def _truck(fit, plan):
    """The parked electric box truck (decor), backed onto the parked bay's bumpers, nose to the apron: the district's
    van (Traffic's composition: body blocks round the arches, wheels, the glazed cab, light bars, camera pods and the
    sensor) with a cargo box behind the cab."""
    s, sp, kit = plan["side"], fit.sp, fit.sp.kit
    rear = plan["edge"] + s * (BUMPER["proud"] + TRUCK["bumper_gap"])
    f = kit.sub_frame(fit.f, plan["bay_us"][plan["parked"]], rear + s * TRUCK["len"] / 2, 90.0 * s)
    t = fit.at(f)
    m = sp.piece(ROLES["truck"])
    S, K, k = VAN_SHAPE, CAR_KIT, fit.fin
    L, W, H, Hc = TRUCK["len"], VAN["wid"], TRUCK["h"], VAN["h"]
    body, d = OWN_FIN["body"], DECOR
    xf, xr = L / 2 - OVERHANG[0] * L, -L / 2 + OVERHANG[1] * L
    r = S["r"]
    a, arch = r + K["arch_gap"], 2 * r + K["arch_gap"]
    belt, top = S["belt"], Hc - K["roof"]
    shift = (L - VAN["len"]) / 2
    g0, g1 = S["glass"][0] + shift, S["glass"][1] + shift
    nose, ci = L / 2 - S["nose"], W / 2 - K["glass_in"]

    def span(x0, x1, z0, z1, wdt, fin, flags=d):
        t.box(m, (x0 + x1) / 2, 0, z0, x1 - x0, wdt, z1 - z0, fin, flags)

    for x0, x1 in ((xf + a, L / 2), (xr + a, xf - a), (-L / 2, xr - a)):
        span(x0, x1, S["clear"], arch, W, body)
    box_end = g0 - TRUCK["box_gap"]
    span(-L / 2, box_end, arch, H, W, body)
    span(box_end, nose, arch, belt, W, body)
    t.wedge(m, (nose + L / 2) / 2, 0, arch, W, S["nose"], belt - arch, body, d, yaw=-90.0)
    zl = W / 2 - K["tyre_in"] - S["tw"] - K["arch_gap"]
    for x in (xf, xr):
        span(x - a, x + a, S["clear"], arch, 2 * zl, k["hood"])
        for side in (-1, 1):
            yv = side * (W / 2 - K["tyre_in"] - S["tw"] / 2)
            t.cyl(m, x, yv, 0, S["tw"], 2 * r, k["hood"], d, yaw=90.0)
            t.cyl(m, x, yv, r - K["hub"] * r, S["tw"] + 2 * K["proud"], 2 * K["hub"] * r, k["steel"], d, yaw=90.0)
    span(g0, g1, belt, top, 2 * ci, OWN_FIN["glass"])
    t.wedge(m, g1 + S["ws"] / 2, 0, belt, 2 * ci, S["ws"], top - belt, OWN_FIN["glass"], d, yaw=-90.0)
    span(g0, g1, top, Hc, W, body)
    lw = W - 2 * K["light_in"]
    span(L / 2, L / 2 + K["light_d"], arch - K["light_h"], arch, lw, k["glow"], LIT_DECOR)
    span(-L / 2 - K["light_d"], -L / 2, arch - K["light_h"], arch, lw, k["glow"], LIT_DECOR)
    span(-L / 2 - K["proud"], -L / 2, arch, H, TRUCK["seam"], k["hood"])
    for side in (-1, 1):
        t.box(m, g1 + K["cam_l"] / 2, side * (ci + (W / 2 - ci) / 2), belt, K["cam_l"], W / 2 - ci, K["cam_h"],
              k["hood"], d)
    si = ci - K["inset"]
    x0 = S["rows"][0][0] + shift - K["seat_d"] / 2
    yc = belt - K["seat_drop"]
    span(x0, x0 + K["seat_d"], yc - K["seat_t"], yc, 2 * si, k["seat"])
    span(x0, x0 + K["back_t"], yc, yc + K["back_h"], 2 * si, k["seat"])
    span(g1 - K["inset"] - K["dash_d"], g1 - K["inset"], belt, belt + K["dash_h"], 2 * si, k["wood"])
    t.vcyl(m, (g0 + g1) / 2, 0, Hc, Hc + K["sensor_h"], 2 * K["sensor_r"], k["hood"], d)


# --- the ramp -----------------------------------------------------------------------------------------------------
def _ramp(fit, ramp, plan):
    """The truck ramp in its frame (u from the head down to the hall, z over the street at the head)."""
    D, s_slope, s_face, s_end = plan["drop"], plan["s_slope"], plan["s_face"], plan["s_end"]
    cr = ramp_cross(ramp["width"])
    k, hs = fit.fin, fit.sp.hs
    ft, slab = hs["FINISH_T"], hs["SLAB_T"]
    clear = cr["clear"]
    cw, cc = clear[1] - clear[0], (clear[0] + clear[1]) / 2
    m = fit.sp.piece(ROLES["road"])
    fit.wedge(m, s_slope / 2, cc, -D, cw, s_slope, D, OWN_FIN["road"], SOLID, yaw=-90.0)
    if s_face - s_slope > EPS:
        fit.rect(m, (s_slope, clear[0], s_face, clear[1]), -D - ft - slab, slab, k["slab"], SOLID)
    _footpath(fit, cr, D, s_slope, s_face, ft)
    _markings(fit, cr, D, s_slope)
    for key in ("wall_l", "wall_r"):
        _retaining(fit, cr[key], D, s_end, s_slope, ft + slab, key == "wall_l")
    _head_wall(fit, cr, D, s_end, plan)
    _height_bar(fit, cr)


def drain_rect(ramp, plan, hs):
    """The grated drain across the truck opening in the ramp's frame (u0, u1, v0, v1): inside the hall, from the
    portal wall's inner face drain_w in, across the road's width."""
    road = ramp_cross(ramp["width"])["road"]
    u0 = plan["s_face"] + hs["WALL_T"]
    return (u0, u0 + ramp["drain_w"], road[0], road[1])


def _slope_z(D, s_slope, u):
    """The road's height over the head at u (falling to -D at the drain)."""
    return -D * min(u, s_slope) / s_slope


def _footpath(fit, cr, D, s_slope, s_face, ft):
    """The raised footpath: a slab KERB_H thick on the slope, then flat to the portal where the slope stops short."""
    m = fit.sp.piece(ROLES["footpath"])
    v0, v1 = cr["foot"]
    th = math.atan2(D, s_slope)
    T = KERB_H * math.cos(th)
    trim = T * math.tan(th)     # its far end square to the slope: short of the run's end by this, so its foot stays in
    Ls = math.hypot(s_slope, D) - trim
    uc, zc = s_slope / 2 + math.sin(th) * T / 2 - trim * math.cos(th) / 2, -D / 2 + math.cos(th) * T / 2 + \
        trim * math.sin(th) / 2
    fit.box(m, uc, (v0 + v1) / 2, zc - T / 2, Ls, v1 - v0, T, fit.fin["floor_plant"],
            SOLID, pitch=-math.degrees(th))
    u0 = s_slope + T * math.sin(th)
    if s_face - u0 > EPS:      # a level stretch before the portal, when the slope stops short of it
        fit.rect(m, (u0, v0, s_face, v1), -D - ft, ft + KERB_H, fit.fin["floor_plant"], SOLID)


def _on_slope(fit, m, D, s_slope, u0, u1, v, width, fin):
    """A painted line from u0 to u1 (plan) at v on the slope, standing off it (decor)."""
    th = math.atan2(D, s_slope)
    lift = RAMP["line_lift"] + RAMP["line_t"] / 2
    uc = (u0 + u1) / 2
    zc = _slope_z(D, s_slope, uc) + lift * math.cos(th)
    fit.box(m, uc + lift * math.sin(th), v, zc - RAMP["line_t"] / 2, (u1 - u0) / math.cos(th), width,
            RAMP["line_t"], fin, TRIM_LOCKED, pitch=-math.degrees(th))


def _markings(fit, cr, D, s_slope):
    """Edge lines along the road and a dashed centre line (the district's widths and dashes)."""
    m = fit.sp.piece(ROLES["marking"])
    r0, r1 = cr["road"]
    lw, inset = RAMP["line_w"], RAMP["line_in"]
    end = s_slope - inset
    for v in (r0 + inset + lw / 2, r1 - inset - lw / 2):
        _on_slope(fit, m, D, s_slope, inset, end, v, lw, OWN_FIN["paint"])
    period = RAMP["dash"] + RAMP["gap"]
    n = int((end - inset + RAMP["gap"]) // period)
    start = inset + (end - inset - (n * period - RAMP["gap"])) / 2
    for i in range(n):
        p = start + i * period
        _on_slope(fit, m, D, s_slope, p, p + RAMP["dash"], (r0 + r1) / 2, lw, OWN_FIN["paint"])


def _retaining(fit, strip, D, s_end, s_slope, below, left):
    """A retaining wall over (v0, v1) from the head to the hall: concrete up to the street, a stone coping overhanging
    the ramp, a steel guard on it from behind the height bar's post, wall lights on its ramp face."""
    k = fit.fin
    v0, v1 = strip
    vc = (v0 + v1) / 2
    top = KERB_H - RAMP["coping_t"]
    mw = fit.sp.piece(ROLES["ramp_wall"])
    fit.rect(mw, (0, v0, s_end, v1), -D - below, top + D + below, k["wall"], SOLID)
    inward = -1 if left else 1
    face = v0 if left else v1
    over = 0.0 if left else RAMP["coping_over"]  # over the road only: the footpath meets the street at its top
    cv = (v0 + v1 + inward * over) / 2
    fit.box(fit.sp.piece(ROLES["coping"]), s_end / 2, cv, top, s_end, v1 - v0 + over, RAMP["coping_t"],
            OWN_FIN["stone"], SOLID)
    _guard(fit, RAMP["bar_set"] + RAMP["bar_post"], s_end, vc, KERB_H)
    _wall_lights(fit, face, inward, D, s_end, s_slope, left)


def _guard(fit, u0, u1, v, z):
    """A steel guard along u from u0 to u1 on the line v at z: posts every guard_step, a top rail over them, mid rails
    between them."""
    k, gp = fit.fin, RAMP["guard_post"]
    m = fit.sp.piece(ROLES["guard"])
    n = max(1, int(round((u1 - u0 - gp) / RAMP["guard_step"])))
    step = (u1 - u0 - gp) / n
    posts = [u0 + gp / 2 + i * step for i in range(n + 1)]
    ph = RAMP["guard_h"] - RAMP["rail_h"]
    for pu in posts:
        fit.box(m, pu, v, z, gp, gp, ph, k["steel"])
    fit.box(m, (u0 + u1) / 2, v, z + ph, u1 - u0, RAMP["rail_w"], RAMP["rail_h"], k["steel"])
    for a, b in zip(posts, posts[1:]):
        fit.box(m, (a + b) / 2, v, z + ph * RAMP["mid_at"], b - a - gp, gp / 2, RAMP["rail_h"], k["steel"])


def _wall_lights(fit, face, inward, D, s_end, s_slope, left):
    """Wall lights every light_step on the ramp face, light_z over the road or footpath, where the wall rises above."""
    ll, lp, lh = RAMP["light"]
    ground = KERB_H if left else 0.0
    m = fit.sp.piece(ROLES["wall_light"])
    u = RAMP["light_step"]
    while u < s_end - ll:
        z = _slope_z(D, s_slope, u) + ground + RAMP["light_z"]
        if z + lh <= KERB_H - RAMP["coping_t"]:
            hv = face + inward * lp / 2
            fit.box(m, u, hv, z, ll, lp, lh, fit.fin["hood"], DECOR)
            lens = fit.box(m, u, hv, z - RAMP["lens_t"], ll - 2 * RAMP["lens_t"], lp - 2 * RAMP["lens_t"],
                           RAMP["lens_t"], fit.fin["glow"], LIT)
            fit.sp.w.light(lens, KIT_LIGHT + WALK_LIGHT, LIGHT_FACE_DOWN, 0, 0, 0, "")
        u += RAMP["light_step"]


def _head_wall(fit, cr, D, s_end, plan):
    """The wall over the hall opening between the retaining walls, up to the street, with a coping, a guard and the
    DOCK sign facing up the ramp."""
    v0, v1 = cr["clear"]
    u0 = s_end - RAMP["head_t"]
    z0 = -D + plan["open_h"]
    top = KERB_H - RAMP["coping_t"]
    m = fit.sp.piece(ROLES["head_wall"])
    fit.rect(m, (u0, v0, s_end, v1), z0, top - z0, fit.fin["wall"], SOLID)
    over = RAMP["coping_over"]  # the road side's coping overhangs the head wall's end
    fit.rect(fit.sp.piece(ROLES["coping"]), (u0, v0 + over, s_end, v1), top, RAMP["coping_t"], OWN_FIN["stone"],
             SOLID)
    hs = fit.sp.hs
    ph = hs["SIGN_LINE"] * hs["SIGN_LEADING"] + hs["SIGN_MARGIN"]
    fit.sign(fit.sp.piece(ROLES["dock_sign"]), u0, (v0 + v1) / 2, z0 + RAMP["sign_gap"] + ph, 180.0, SIGNS["dock"])
    # its guard runs across between the side walls' guards
    gm = fit.sp.piece(ROLES["guard"])
    gp, ph_g = RAMP["guard_post"], RAMP["guard_h"] - RAMP["rail_h"]
    wl, wr = _walls(cr)
    a, b = wr + RAMP["rail_w"] / 2, wl - RAMP["rail_w"] / 2
    uc = s_end - RAMP["head_t"] / 2
    fit.box(gm, uc, (a + b) / 2, KERB_H, gp, gp, ph_g, fit.fin["steel"])
    fit.box(gm, uc, (a + b) / 2, KERB_H + ph_g, RAMP["rail_w"], b - a, RAMP["rail_h"], fit.fin["steel"])


def _walls(cr):
    """The retaining walls' centre lines (left, right)."""
    return (sum(cr["wall_l"]) / 2, sum(cr["wall_r"]) / 2)


def _bar(hs):
    """The height bar's underside over the ramp's head (the truck's height and headroom) and its depth (two plate rows
    and their margins)."""
    ph = hs["SIGN_LINE"] * hs["SIGN_LEADING"] + hs["SIGN_MARGIN"]
    return TRUCK["h"] + HEADROOM["clear"], 2 * ph + 2 * hs["SIGN_MARGIN"]


def head_top(hs):
    """How far over the ramp's head (z_top) the dock builds at most: the height bar's top."""
    clear_h, bar_h = _bar(hs)
    return clear_h + bar_h


def _height_bar(fit, cr):
    """The height bar at the head: posts on the copings, a bar at the truck's height plus headroom carrying the height
    limit and DOCK plates toward the street."""
    hs = fit.sp.hs
    m = fit.sp.piece(ROLES["height_bar"])
    clear_h, bar_h = _bar(hs)
    wl, wr = _walls(cr)
    u = RAMP["bar_set"] + RAMP["bar_post"] / 2
    bp = RAMP["bar_post"]
    for v in (wl, wr):
        fit.box(m, u, v, KERB_H, bp, bp, clear_h + bar_h - KERB_H, fit.fin["hood"])
    fit.box(m, u, (wl + wr) / 2, clear_h, RAMP["bar_t"], wl - wr - bp, bar_h, fit.fin["hood"])
    metres = clear_h * M_PER_STUD
    height = (SIGNS["height"][0] % metres, SIGNS["height"][1] % metres)
    zc = clear_h + bar_h / 2
    face_u = u - RAMP["bar_t"] / 2
    quarter = (wl - wr - bp) / 4
    fit.sign(fit.sp.piece(ROLES["dock_sign"]), face_u, (wl + wr) / 2 - quarter, zc, 180.0, height,
             off=hs["COPLANAR_SET"])
    fit.sign(fit.sp.piece(ROLES["dock_sign"]), face_u, (wl + wr) / 2 + quarter, zc, 180.0, SIGNS["dock"],
             off=hs["COPLANAR_SET"])
