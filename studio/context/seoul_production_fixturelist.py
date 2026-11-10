#!/usr/bin/env python3
"""Seoul 2100 (brief 42): the Production table's fixture rows and LED strip runs, s3's.

API (seoul_production.py's section(ctx) calls these with its ctx):
    fixture_rows(ctx, rig, led_rows, compounds) -> list   every Fixtures row in table order, each with its BindingKey
                                                          (led_rows the LED strip runs' rows, from led_fixtures)
    led_runs(ctx, rig) -> list                            the LED strip runs over Rig.Rings, each with its Id
    led_fixtures(ctx, rig, runs) -> list                  one Fixtures row per run
    arch_domains(rig, runs) -> list                       ArchDomains: each run as the stadium Room module's
                                                          architecture domain

Loaded by seoul_production.py by path (its _part, inside section), which it loads by path in turn for the names it
shares: the archive's roles, the rows' shared shape (_fixture, _hang), s2's podium and the section's constants. Pure
Python 3, stdlib only. Its rows are checked through seoul_production.py's: python3 studio/context/seoul_plan.py --check
and python3 studio/context/tests/seoul_plan_check.py.
"""
import math
import runpy
from pathlib import Path

HERE = Path(__file__).resolve().parent
SP = runpy.run_path(str(HERE / "seoul_production.py"), run_name="notmain")
(Role, FAMILY, GROUP, NAMES, ZONE, FAMILY_ORDER, BINDING_KEY, NO_LASER, NO_PYLON, NO_SOURCE, NO_STATION, LED_ID, LEVEL,
 QUARTER_TURN, ARRIVAL_AZIMUTH, WASH_COUNT, WASH_ID, WASH_MOUNT_ID, REVEAL_ID, REVEAL_MODEL, PODIUM_KEYS,
 DJSETS_MODULE, DOMAIN_PATH, DOMAIN_ORIGIN, DOMAIN_DIRECTION) = (
    SP[k] for k in ("Role", "FAMILY", "GROUP", "NAMES", "ZONE", "FAMILY_ORDER", "BINDING_KEY", "NO_LASER", "NO_PYLON",
                    "NO_SOURCE", "NO_STATION", "LED_ID", "LEVEL", "QUARTER_TURN", "ARRIVAL_AZIMUTH", "WASH_COUNT",
                    "WASH_ID", "WASH_MOUNT_ID", "REVEAL_ID", "REVEAL_MODEL", "PODIUM_KEYS", "DJSETS_MODULE",
                    "DOMAIN_PATH", "DOMAIN_ORIGIN", "DOMAIN_DIRECTION"))
(_part, _fixture, _hang, _xyz, _r, _v, _azimuth, _radius, _unit, _extent, _mid, _centre_xy, _metres, _size, _one,
 _nearest, _by_compound, _plinths, _pa_hangs, _podium, _stadium_value, sector_of, dropped_ring_heads) = (
    SP[k] for k in ("_part", "_fixture", "_hang", "_xyz", "_r", "_v", "_azimuth", "_radius", "_unit", "_extent",
                    "_mid", "_centre_xy", "_metres", "_size", "_one", "_nearest", "_by_compound", "_plinths",
                    "_pa_hangs", "_podium", "_stadium_value", "sector_of", "dropped_ring_heads"))


def _face(obj, aim_deg):
    """The centre of a box's face toward aim_deg (archive metres)."""
    g = obj["geometry"]
    reach = _extent(g["size"], g["rotation_z_deg"], aim_deg)
    ux, uy = _unit(aim_deg)
    return g["center"][0] + reach * ux, g["center"][1] + reach * uy, g["center"][2]

def _head_yaw(ctx, p):
    """A head's mount yaw (archive degrees): mount-local -Z faces the stadium centre, as EclipseManifest's ring
    heads, so its plan Yaw is its plan azimuth about the centre plus a quarter turn: in archive degrees, its archive
    azimuth plus that quarter turn (the transform turns both alike)."""
    return _azimuth(ctx, p) + QUARTER_TURN


def _outward(row, fixtures):
    """An archive laser's row with its columns: aimed out, on the projector's fan, rise and reach."""
    l = fixtures.LASER
    row.update(Aim=NAMES["LaserAim"]["Out"], Fan=l["FAN"], Rise=l["RISE"], Reach=l["MAX_REACH"])
    return row


def _pylon_fixtures(ctx):
    fixtures = _part("seoul_production_rows")["fixtures"]
    out = []
    for i, heads in _by_compound(ctx, Role.PYLON_HEAD).items():
        columns = _by_compound(ctx, Role.COLUMN)[i]
        for o in heads:
            p = tuple(o["geometry"]["center"])
            out.append(_fixture(ctx, o, FAMILY["Head"], GROUP["Pylon"], p, _head_yaw(ctx, p), -90,
                                _nearest(columns, p)["id"], pylon=i))
        for o in _by_compound(ctx, Role.PYLON_LASER)[i]:
            rot = o["geometry"]["rotation_z_deg"]
            out.append(_outward(_fixture(ctx, o, FAMILY["Laser"], GROUP["Pylon"], _face(o, rot), rot, 0,
                                         _nearest(columns, _mid(o))["id"], pylon=i), fixtures))
        for o in _by_compound(ctx, Role.HAZE)[i]:
            g = o["geometry"]
            nozzle = (g["center"][0], g["center"][1], g["center"][2] + g["size"][2] / 2)  # the cabinet's top centre
            out.append(_fixture(ctx, o, FAMILY["Haze"], GROUP["Pylon"], nozzle, _azimuth(ctx, nozzle) + 180, 0,
                                o["id"], pylon=i))
        suspension = _by_compound(ctx, Role.ARRAY_SUSPENSION)[i][0]["id"]
        for o in _by_compound(ctx, Role.LINE_ARRAY)[i]:
            aim = o["metadata"]["outward_azimuth_deg"]
            out.append(_fixture(ctx, o, FAMILY["Speaker"], GROUP["Pylon"], _face(o, aim), aim, 0, suspension,
                                pylon=i))
    return out

def _ring_of(ctx, rings, p):
    """The Rig.Rings row an archive point (metres) hangs under: the ring whose band holds its plan radius, else the
    one whose mid radius is nearest."""
    r = ctx.studs(_radius(ctx, p))
    inside = [ring for ring in rings if ring["InnerR"] <= r <= ring["OuterR"]]
    return min(inside or rings, key=lambda ring: abs((ring["InnerR"] + ring["OuterR"]) / 2 - r))


def _house_heads(ctx, fixtures, rig):
    """The house rings' kept heads (seoul_production_rings): the production ring's places on each, at its heads' angles
    and radial offset from its mid, numbered NEW_HEAD_ID ring by ring in angle order, BindingKey NEW_HEAD_KEY."""
    rings_mod = _part("seoul_production_rings")
    archive = sorted(ctx.role(Role.RING_HEAD), key=lambda o: o["id"])
    g = _one(ctx, Role.PRODUCTION_RING)["geometry"]
    offset = (g["inner_radius_m"] + g["outer_radius_m"]) / 2 - _radius(ctx, archive[0]["geometry"]["center"])
    size = _size(ctx, archive[0]["geometry"]["size"])
    cx, cy = _centre_xy(ctx)
    angles = rings_mod["head_angles"](_azimuth(ctx, archive[0]["geometry"]["center"]), len(archive))
    house = [r for r in rig["Rings"] if r["Role"] == rings_mod["NEW_RING_ROLE"]]
    out = []
    for k, ring in enumerate(house, 1):
        radius = _metres(ctx, (ring["InnerR"] + ring["OuterR"]) / 2) - offset
        for place, (n, a) in enumerate(zip(rings_mod["head_numbers"](k, len(archive)), angles)):
            if not rings_mod["keeps_head"](place):
                continue
            ux, uy = _unit(a)
            p = (cx + radius * ux, cy + radius * uy, archive[0]["geometry"]["center"][2])
            row = _fixture(ctx, None, FAMILY["Head"], GROUP["Ring"], p, _head_yaw(ctx, p), -90, ring["Id"], size=size)
            row.update(Id=rings_mod["NEW_HEAD_ID"] % n, BindingKey=rings_mod["NEW_HEAD_KEY"] % n)
            out.append(_hang(fixtures, row, ring, "Head"))
    return out

def _ring_fixtures(ctx, rig):
    """The rings' units: the archive's heads (every place, since each takes its number; fixture_rows drops those no ring
    keeps), LED bars and lasers under their rings' thickened undersides (each LED bar
    lowered by the depth its ring gained), the house rings' heads, and the central PA's speaker modules."""
    rings = rig["Rings"]
    fixtures = _part("seoul_production_rows")["fixtures"]  # the fixture models' heights (hang_reach)
    out = []
    for o in ctx.role(Role.RING_HEAD):
        p = tuple(o["geometry"]["center"])
        ring = _ring_of(ctx, rings, p)
        row = _fixture(ctx, o, FAMILY["Head"], GROUP["Ring"], p, _head_yaw(ctx, p), -90, ring["Id"])
        out.append(_hang(fixtures, row, ring, "Head"))
    for o in ctx.role(Role.LED_BAR):
        p = tuple(o["geometry"]["center"])
        ring = _ring_of(ctx, rings, p)
        row = _fixture(ctx, o, FAMILY["LedBar"], GROUP["Ring"], p, o["geometry"]["rotation_z_deg"], -90, ring["Id"])
        gained = ctx.z(ctx.objects[ring["Id"]]["geometry"]["z_min"]) - ring["ZMin"]
        row["Position"]["z"] = _r(row["Position"]["z"] - gained)
        out.append(row)
    for o in ctx.role(Role.RING_LASER):
        rot = o["geometry"]["rotation_z_deg"]
        ring = _ring_of(ctx, rings, _mid(o))
        row = _fixture(ctx, o, FAMILY["Laser"], GROUP["Ring"], _face(o, rot), rot, 0, ring["Id"])
        out.append(_hang(fixtures, _outward(row, fixtures), ring, "Laser"))
    out += _house_heads(ctx, fixtures, rig)
    for hang in _pa_hangs(ctx):
        for row in hang["Modules"]:
            o = next(m for m in ctx.role(Role.PA_MODULE) if m["id"] == row["Id"])
            aim = o["metadata"]["audience_facing_azimuth_deg"]
            out.append(_fixture(ctx, o, FAMILY["Speaker"], GROUP["Ring"], _face(o, aim), aim, 0, hang["Hanger"]["Id"]))
    return out


def _compound_radius(ctx):
    plinths = _plinths(ctx)
    return sum(_radius(ctx, p["geometry"]["center"]) for p in plinths) / len(plinths)


def _drum_washes(ctx):
    """WASH_COUNT washes on the drum's inside face, evenly spaced and offset half a step from the arrival axis, so
    the grid is symmetric about the grand entrance and clear of the truss lines; ids by plan azimuth ascending, as
    the counters and the PA hangs. Each aims in and
    down at the floor midway between the compounds and the face. Its body is a ring head's size until a wash model
    is designed."""
    face_r = _metres(ctx, _stadium_value(ctx, "washR"))
    mount_z = _metres(ctx, (_stadium_value(ctx, "washZ0") + _stadium_value(ctx, "washZ1")) / 2)
    head = ctx.role(Role.RING_HEAD)[0]["geometry"]["size"]
    floor_z = _one(ctx, Role.STAGE)["geometry"]["z_min"]
    target_r = (_compound_radius(ctx) + face_r) / 2
    r = face_r - head[0] / 2
    tilt = _r(-math.degrees(math.atan2(mount_z - floor_z, r - target_r)))
    cx, cy = _centre_xy(ctx)
    step = 360 / WASH_COUNT
    azimuths = sorted(((ARRIVAL_AZIMUTH + step / 2 + step * k) % 360 for k in range(WASH_COUNT)),
                      key=lambda a: ctx.yaw(a) % 360)
    out = []
    for n, a in enumerate(azimuths, 1):
        ux, uy = _unit(a)
        row = _fixture(ctx, None, FAMILY["Wash"], GROUP["Drum"], (cx + r * ux, cy + r * uy, mount_z), a + 180, tilt,
                       WASH_MOUNT_ID, size=_size(ctx, head))
        row.update(Id=WASH_ID % n)
        out.append(row)
    return out

def _reveals(ctx):
    """The platform reveal: one segment per DJ set on the stage's lighting reveal (its archive band moved onto s2's
    podium, stageR), at its set's bearing over the set's span."""
    reveal = _one(ctx, Role.REVEAL)
    g = reveal["geometry"]
    have, ds = _podium(ctx), _part(DJSETS_MODULE)
    shift = _metres(ctx, have[PODIUM_KEYS["StageR"]]) - _one(ctx, Role.STAGE)["geometry"]["radius_m"]
    mid_r = (g["inner_radius_m"] + g["outer_radius_m"]) / 2 + shift
    z = (g["z_min"] + g["z_max"]) / 2
    cx, cy = g["center_xy"]
    out = []
    for record in have[PODIUM_KEYS["Sets"]]:
        n, a = record[ds["DJ_SET_N"]], record[ds["DJ_SET_DEG"]]
        size = _size(ctx, (math.radians(2 * record[ds["DJ_SET_HALF_DEG"]]) * mid_r,
                           g["outer_radius_m"] - g["inner_radius_m"], g["z_max"] - g["z_min"]))
        ux, uy = _unit(a)
        row = _fixture(ctx, None, FAMILY["Reveal"], GROUP["Platform"], (cx + mid_r * ux, cy + mid_r * uy, z),
                       a, 0, reveal["id"], station=n, size=size)
        row.update(Id=REVEAL_ID % n, SourceObjectId=reveal["id"], BindingKey=REVEAL_MODEL % n)
        out.append(row)
    return out


def fixture_rows(ctx, rig, led_rows, compounds):
    """Every fixture row in table order (led_rows the LED strip runs' rows), each with its BindingKey: the reveals' s2
    model names, the house heads' own keys (seoul_production_rings.NEW_HEAD_KEY) and the added lasers' (brief 46's, and
    brief 51's sets while Kit has them live), which sort after the rest of their family; the rest BINDING_KEY by family
    and their count in that family so far (the fixture model's name and the client's key), a dropped ring head still
    taking its number."""
    rows = _pylon_fixtures(ctx) + _ring_fixtures(ctx, rig) + _drum_washes(ctx) + _reveals(ctx) + led_rows
    laser_rows = _part("seoul_production_laserrows")
    rows += laser_rows["rows"](ctx, rig, compounds, rows) + laser_rows["rig_rows"](ctx)
    rows.sort(key=lambda f: (FAMILY_ORDER.index(f["Family"]), "BindingKey" in f, f["Id"]))
    counts = {}
    for f in rows:
        if "BindingKey" in f:
            continue
        counts[f["Family"]] = counts.get(f["Family"], 0) + 1
        f["BindingKey"] = BINDING_KEY % (f["Family"], counts[f["Family"]])
    dropped = set(dropped_ring_heads(ctx))
    return [f for f in rows if f["Id"] not in dropped]


# ---- the LED strips -----------------------------------------------------------------------------------------------

def led_runs(ctx, rig):
    """The LED strip runs (seoul_production_strips.runs: a ring's pieces in one sector, clockwise from the run's start)
    over Rig.Rings, in RING_ROLES' order then by sector, each with its Id: LED_ID numbered in that order. A piece's
    sector is sector_of its mid's archive azimuth."""
    strips = _part("seoul_production_rows")["strips"]
    turn = ctx.yaw(0)  # the plan angle of archive azimuth 0: the transform turns every angle by it

    def sector(plan_deg):
        return sector_of((plan_deg - turn) % 360)

    out = strips.runs(rig["Rings"], sector)
    for n, run in enumerate(out, 1):
        run["Id"] = LED_ID % n
    return out


def led_fixtures(ctx, rig, runs):
    """One fixture row per run, in the shared row shape: Position the run's mid point on its strips' line, Yaw the
    clockwise tangent there (the way its samples run), Size one strip part's, Mount its ring."""
    strips = _part("seoul_production_rows")["strips"]
    rings = {r["Id"]: r for r in rig["Rings"]}
    turn = ctx.yaw(0)
    out = []
    for run in runs:
        ring = rings[run["Ring"]]
        point, angle = strips.run_point(ring, run["Pieces"])
        out.append(dict(Id=run["Id"], SourceObjectId=NO_SOURCE, Family=FAMILY["LedStrip"], Group=GROUP["Ring"],
                        Sector=run["Sector"], Station=NO_STATION, Pylon=NO_PYLON, Position=_xyz(_v(point)),
                        Yaw=_r(ctx.yaw(angle - turn - QUARTER_TURN)), Tilt=LEVEL,
                        Size=_xyz(_v(strips.strip_size(ring))), Mount=ring["Id"], **NO_LASER))
    return out


def arch_domains(rig, runs):
    """ArchDomains: each run as the stadium Room module's architecture domain (b3's RoomTypes.ArchDomain with its
    group), radius its ring's mid radius over the widest ring's."""
    def mid(ring):
        return (ring["InnerR"] + ring["OuterR"]) / 2

    rings = {r["Id"]: r for r in rig["Rings"]}
    unit = max(mid(r) for r in rig["Rings"])
    return [dict(id=run["Id"], group="%s%d" % (ZONE["SectorPrefix"], run["Sector"]), topology=DOMAIN_PATH,
                 sampleCount=len(run["Pieces"]), origin=DOMAIN_ORIGIN, direction=DOMAIN_DIRECTION,
                 radius=_r(mid(rings[run["Ring"]]) / unit)) for run in runs]


