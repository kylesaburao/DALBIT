#!/usr/bin/env python3
"""Seoul 2100 (brief 42): the Production table's sound points, spots, sensors, monitors and Detail, s3's.

API (seoul_production.py's section(ctx) calls these with its ctx; its _spots, _detail and _monitors hand the last
three to the siblings that read them):
    sound_points(ctx, compounds, rig) -> list   SoundPoints: each pylon's array and each central PA hang, by name
    spots(ctx) -> dict                          Spots: b4's spots (the DJ sets, walk, stage, floor, entrances, exits,
                                                zone)
    detail(ctx) -> dict                         Detail: the ring sag, climb pitch, laser rule, gate clearance and
                                                each fixture role's model size
    point_rows(ctx, role) -> list               a point role's rows {Id, Position}, by id (Sensors)
    monitors(ctx) -> list                       Monitors: the perimeter monitors' rows

Loaded by seoul_production.py by path (its _part), which it loads by path in turn for the names it shares: the
archive's roles, s2's podium and stadium values and the section's constants. Pure Python 3, stdlib only. Its tables
are checked through seoul_production.py's: python3 studio/context/seoul_plan.py --check and
python3 studio/context/tests/seoul_plan_check.py.
"""
import runpy
from pathlib import Path

HERE = Path(__file__).resolve().parent
SP = runpy.run_path(str(HERE / "seoul_production.py"), run_name="notmain")
(Role, PODIUM_KEYS, DJSETS_MODULE, SOUND_PREFIX, MONITOR_CLEAR, FLOOR_EDGE_MARGIN, PRECISION, AVATAR_H,
 CLIMB_PITCH_SHARE, LASER_HEAD_CLEAR, GATE_CLEARANCE, ENTRANCE_KINDS, ENTRANCES_PLACEHOLDER, EXIT_KINDS,
 EXITS_PLACEHOLDER) = (
    SP[k] for k in ("Role", "PODIUM_KEYS", "DJSETS_MODULE", "SOUND_PREFIX", "MONITOR_CLEAR", "FLOOR_EDGE_MARGIN",
                    "PRECISION", "AVATAR_H", "CLIMB_PITCH_SHARE", "LASER_HEAD_CLEAR", "GATE_CLEARANCE",
                    "ENTRANCE_KINDS", "ENTRANCES_PLACEHOLDER", "EXIT_KINDS", "EXITS_PLACEHOLDER"))
(_part, _r, _v, _pt, _size, _one, _mean, _by_compound, _plinths, _fence_frame, _podium, _stadium_value,
 _entrance_keys, _sag_limit) = (
    SP[k] for k in ("_part", "_r", "_v", "_pt", "_size", "_one", "_mean", "_by_compound", "_plinths", "_fence_frame",
                    "_podium", "_stadium_value", "_entrance_keys", "_sag_limit"))


def _fixture_sizes(ctx):
    """Detail.Fixture: each fixture role's model size (studs), from its archive objects (one size per role)."""
    out = {}
    for role in (Role.PYLON_HEAD, Role.RING_HEAD, Role.PYLON_LASER, Role.RING_LASER, Role.LED_BAR, Role.HAZE,
                 Role.LINE_ARRAY, Role.PA_MODULE):
        sizes = {tuple(o["geometry"]["size"]) for o in ctx.role(role)}
        if len(sizes) != 1:
            raise ValueError("seoul_production: %s comes in %d sizes, expected one" % (role, len(sizes)))
        out["".join(w.title() for w in role.split("_"))] = _size(ctx, sizes.pop())
    return out


def sound_points(ctx, compounds, rig):
    out = []
    for c in compounds:
        mods = c["Pylon"]["Array"]["Modules"]
        out.append(dict(Name="%s%02d" % (SOUND_PREFIX["Pylon"], c["Index"]), Position=_mean([m["C"] for m in mods]),
                        Yaw=mods[0]["Aim"]))
    for n, hang in enumerate(rig["Pa"], 1):
        mods = hang["Modules"]
        out.append(dict(Name="%s%02d" % (SOUND_PREFIX["Pa"], n), Position=_mean([m["C"] for m in mods]),
                        Yaw=mods[0]["Aim"]))
    return out


def _fence_box(ctx, compound_plinth, fences):
    g = compound_plinth["geometry"]
    _, half, t = _fence_frame(compound_plinth, fences)
    centre = (g["center"][0], g["center"][1], g["center"][2])
    return dict(Id=compound_plinth["id"], C=_pt(ctx, centre),
                S=_size(ctx, (2 * half[0] + t, 2 * half[1] + t, g["size"][2])), Yaw=_r(ctx.yaw(g["rotation_z_deg"])))


def _floor(ctx):
    stage = _one(ctx, Role.STAGE)["geometry"]
    cx, cy = ctx.xy(*stage["center_xy"])
    z = ctx.z(stage["z_min"])
    fences = _by_compound(ctx, Role.FENCE)
    exclusions = [_fence_box(ctx, p, fences[p["metadata"]["tower_index"]]) for p in _plinths(ctx)]
    for m in monitors(ctx):
        p = m["Position"]
        exclusions.append(dict(Id=m["Id"], C=_v((p[0], p[1], (z + p[2]) / 2)),
                               S=_v((MONITOR_CLEAR, MONITOR_CLEAR, p[2] - z)), Yaw=0))
    return dict(Centre=_v((cx, cy, z)), InnerR=_r(_podium(ctx)[PODIUM_KEYS["StageR"]]),
                OuterR=_r(_stadium_value(ctx, "washR") - FLOOR_EDGE_MARGIN), Z=_r(z),
                Exclusions=exclusions)


def spots(ctx):
    """b4's spots. Sets: s2's two DJ sets (brief 53), the main set first, each {Id, Set, Facing (the plan yaw its DJs
    face), Stands (left to right as they face)}; Walk: the DJs' walk band {R0, R1} and
    the plan yaw of the side its walk between the sets passes {Via}; Stage: the parapet's centreline
    radius and top, where the stage jets stand {ParapetR, ParapetTop}; Approach: each stand's walk from the spiral
    stair's step-off along the walk band {Set, Stand, Points} (s2's djApproach, none before the stage is built)."""
    have, ds = _podium(ctx), _part(DJSETS_MODULE)
    sets = [dict(Id=r[ds["DJ_SET_ID"]], Set=r[ds["DJ_SET_N"]], Facing=_r(r[ds["DJ_SET_YAW"]]),
                 Stands=[_v(p) for p in r[ds["DJ_SET_STANDS"]]]) for r in have[PODIUM_KEYS["Sets"]]]
    approach = [dict(Set=w[ds["WALK_SET"]], Stand=w[ds["WALK_STAND"]], Points=[_v(p) for p in w[ds["WALK_POINTS"]]])
                for w in have.get(PODIUM_KEYS["Approach"], [])]
    floor = _floor(ctx)
    face = _stadium_value(ctx, "washR")
    top = _stadium_value(ctx, "drumTop")
    fc = floor["Centre"]
    return dict(Sets=sets, Approach=approach,
                Walk=dict(R0=_r(have[PODIUM_KEYS["WalkR0"]]), R1=_r(have[PODIUM_KEYS["WalkR1"]]),
                          Via=_r(have[PODIUM_KEYS["WalkVia"]])),
                Stage=dict(ParapetR=_r(have[PODIUM_KEYS["ParapetR"]]), ParapetTop=_r(have[PODIUM_KEYS["ParapetTop"]])),
                Floor=floor, Entrances=_entrance_keys(ctx, ENTRANCE_KINDS, ENTRANCES_PLACEHOLDER),
                Exits=_entrance_keys(ctx, EXIT_KINDS, EXITS_PLACEHOLDER),
                Zone=dict(Min=_v((fc[0] - face, fc[1] - face, fc[2])), Max=_v((fc[0] + face, fc[1] + face, top))))


def detail(ctx):
    counter_top = max(o["geometry"]["z_max"] for o in ctx.role(Role.COUNTER))
    return dict(
        RingSag=_sag_limit(ctx),
        ClimbPitch=_r(AVATAR_H * CLIMB_PITCH_SHARE),
        # Kit's laser rule (Kit.Detail.LASER_MIN_Z): the highest standable surface the beams pass over, plus a
        # standing avatar and LASER_HEAD_CLEAR. The lasers scan over the floor and the deck, whose highest top is the DJ
        # counters'; the pylon landings stand higher, so the client shortens a beam at each one's own limit (the client
        # table's Landings, BeamLimit).
        LaserMinZ=_r(ctx.z(counter_top) + AVATAR_H + LASER_HEAD_CLEAR),
        GateClearance=GATE_CLEARANCE,
        Fixture=_fixture_sizes(ctx),
    )


def point_rows(ctx, role):
    return [dict(Id=o["id"], Position=_pt(ctx, o["geometry"]["position_m"]))
            for o in sorted(ctx.role(role), key=lambda o: o["id"])]


def monitors(ctx):
    """The perimeter monitors' rows, any in a stair well's keep-out moved along its ring (seoul_production_monitors)."""
    centre = ctx.xy(*_one(ctx, Role.STAGE)["geometry"]["center_xy"])
    return _part("seoul_production_monitors")["rows"](ctx, point_rows(ctx, Role.MONITOR), centre, MONITOR_CLEAR,
                                                      PRECISION)


