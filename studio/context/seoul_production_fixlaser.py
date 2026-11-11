#!/usr/bin/env python3
"""Seoul production fixtures: the laser projector's and the bar unit's parts and their beams
(seoul_production_fixtures.py's module docstring, "Laser"). Pure Python 3, stdlib only.

API
    laser(u, m, row) -> [its models]   one laser's parts under model m, by the fixtures module's _Unit u and its _Row:
                                       the bar unit for a new set's row (one with a Set), else the projector
    laser_ray, laser_rays, standing_rise   the fixtures module's API of those names (it hands them on)
    bar_size(unit), bar_plan(unit, position, yaw)   the fixtures module's bar_size and bar_plan; unit Kit.Detail's bar
                          unit as the fixtures module reads it (_kit_unit)
    laser_sizes(size) -> (lens thickness, body length, the arms' least reach from the body's centre, the base's
                          thickness) (hang_reach reads it)

It imports seoul_production_fixtures' names when it loads; that module imports this one only inside its functions.
Its checks run through that module's test from the repo root:
    python3 studio/context/tests/seoul_production_fixtures_test.py
"""
import math

import seoul_rows as sr
from seoul_production_fixgeom import _Frame, _dir, _spread, _to_part
from seoul_production_fixtures import (ATT_ORIGIN, ATT_TARGET, BEAM_EMISSION, BEAM_SEGMENTS, FINISH_BODY, FINISH_LENS,
                                       FINISH_METAL, FLAGS_DECOR_LOCKED, FLAGS_LENS, HUNG_LASER, LASER, MOUNT_BOX,
                                       MOUNT_TOP, MOUNT_UNDERSIDE, PART, PROJECTOR, _room, _surface, _wall_bracket,
                                       hang_reach)

LEVEL = 0.0  # degrees: the bar unit's housing and lenses stand level; its beams take the row's Tilt


def laser_ray(position, yaw, elevation, reach, min_z):
    """The module docstring's laser_ray."""
    d = _dir(yaw, elevation)
    if d[2] < 0:
        reach = min(reach, (position[2] - min_z) / -d[2])
    return d, reach


def laser_rays(position, yaw, tilt, fan, rise, reach, min_z):
    """The module docstring's laser_rays."""
    n = LASER["BEAMS"]
    return [laser_ray(position, yaw + (-fan / 2 + (fan * i / (n - 1) if n > 1 else fan / 2)), tilt + rise, reach, min_z)
            for i in range(n)]


def _laser_targets(rs, lens, row, lens_pos, lt, data, pitch):
    """Origin at the lens face and LASER["BEAMS"] targets on the row's Fan, Rise and Reach, each beam clipped at
    LaserMinZ; pitch the lens part's own tilt (the row's for the projector, LEVEL for the bar). Attachment offsets are
    in the lens's own plan axes (rows.md): along sx, along sy, up."""
    if row.fan is None or row.rise is None or row.reach is None:
        raise ValueError("seoul_production_fixtures: laser %s has no Fan, Rise or Reach" % (row.id,))
    if row.position[2] < data.laser_min_z and row.set not in data.stage_sets:
        raise ValueError("seoul_production_fixtures: laser %s's lens z %r is under LaserMinZ %r"
                         % (row.id, row.position[2], data.laser_min_z))
    angles = (row.yaw, pitch, 0.0)
    origin = rs.attach(lens, ATT_ORIGIN, lt / 2, 0, 0)
    width = data.kit["laser_w"]
    rays = laser_rays(row.position, row.yaw, row.tilt, row.fan, row.rise, row.reach, data.laser_min_z)
    for i, (d, reach) in enumerate(rays):
        rel = tuple(row.position[k] + reach * d[k] - lens_pos[k] for k in range(3))
        px, py, pz = _to_part(rel, *angles)  # Roblox part space: X along sx, Y up, Z along sy toward plan -y
        target = rs.attach(lens, "%s%d" % (ATT_TARGET, i + 1), px, -pz, py)
        rs.beam(lens, origin, lens, target, width, width, BEAM_EMISSION, BEAM_SEGMENTS, True, False,
                data.finish[FINISH_LENS], data.kit["laser_t"])


def laser_sizes(size):
    """A laser's (lens thickness, body length, the arms' least reach from the body's centre, the base's thickness)."""
    l = LASER
    sx, _, sz = size
    lt, bl = l["LENS_T"] * sx, l["BODY_L"] * sx
    swing = math.hypot(bl / 2 + lt, sz / 2) + l["GAP"] * sz  # the body clears the base at any tilt
    return lt, bl, swing, l["BASE_T"] * sz


def standing_rise(size, tilt):
    """The module docstring's standing_rise: the hubs stand the flange, the base and the arms' reach over the top, and
    the Position lies the lens and half the body ahead of the hubs along the tilt."""
    lt, bl, swing, bt = laser_sizes(size)
    return LASER["FLANGE_T"] * size[2] + bt + swing + (lt + bl / 2) * math.sin(math.radians(tilt))


def bar_size(unit):
    """The module docstring's bar_size."""
    return unit["d"], unit["l"], unit["h"]


def _bar_back(unit):
    """How far the bar unit's housing's centre stands behind its Position (the centre lens's face): the lens glass,
    then half the housing."""
    return LASER["LENS_T"] * unit["d"] + unit["d"] / 2


def bar_plan(unit, position, yaw):
    """The module docstring's bar_plan."""
    t, back = math.radians(yaw), _bar_back(unit)
    return position[0] - back * math.cos(t), position[1] - back * math.sin(t)


def _projector(u, row):
    """Today's projector's Size (Detail.Fixture[PROJECTOR]), which sets a bar unit's lens height."""
    sizes = u.data.fixture_sizes
    if sizes is None or PROJECTOR not in sizes:
        raise ValueError("seoul_production_fixtures: bar unit %s needs Detail.Fixture's %s for its lens height"
                         % (row.id, PROJECTOR))
    return tuple(sizes[PROJECTOR])


def _bar(u, m, row):
    """The bar unit (seoul_production_fixtures.py's module docstring) on its post's top, its Position the centre lens's
    face: the housing behind the lens glass, the stem under the housing's centre and the flange under the stem, its
    underside standing_rise of today's projector at the row's Tilt under the Position."""
    unit = u.data.kit["unit"]
    _surface(row, (MOUNT_TOP,))
    sx, sy, sz = bar_size(unit)
    lt, plate, n = LASER["LENS_T"] * sx, unit["plate"], unit["lenses"]
    if n % 2 == 0:
        raise ValueError("seoul_production_fixtures: bar unit %s has %d lenses, no centre one for the Lens" % (row.id, n))
    stem = standing_rise(_projector(u, row), row.tilt) - plate - sz / 2
    if stem <= 0:
        raise ValueError("seoul_production_fixtures: bar unit %s's housing reaches its flange (stem %r)" % (row.id, stem))
    g = _Frame(row.position, row.yaw)
    back = -_bar_back(unit)
    u.box(PART["HOUSING"], m, g, back, 0, 0, (sx, sy, sz), FINISH_BODY)
    u.box(PART["STEM"], m, g, back, 0, -sz / 2 - stem / 2, (unit["stem"], unit["stem"], stem), FINISH_BODY)
    side = unit["stem"] + 2 * plate  # the yoke base's rule: the stem's section and a plate's thickness either side
    u.box(PART["FLANGE"], m, g, back, 0, -sz / 2 - stem - plate / 2, (side, side, plate), FINISH_METAL)
    lens = None
    for k in range(n):
        name = PART["LENS"] if 2 * k == n - 1 else PART["LENS_ROW"]
        part = u.rod(name, m, g, -lt / 2, (k - (n - 1) / 2) * unit["pitch"], 0, lt, unit["lens"] / 2, FINISH_LENS,
                     FLAGS_LENS)
        if name == PART["LENS"]:
            lens = part
    _laser_targets(u.rs, lens, row, g.point(-lt / 2, 0, 0), lt, u.data, LEVEL)
    return [m]


def _laser_centre(row, size):
    lt, bl, _, _ = laser_sizes(size)
    return _Frame(row.position, row.yaw, row.tilt).point(-lt - bl / 2, 0, 0)


def laser(u, m, row):
    """A laser: a new set's bar unit on its post's top, or the projector hung from a ring with its base on the band's
    underside or standing on a column bracket."""
    if row.set is not None:
        return _bar(u, m, row)
    rs, l = u.rs, LASER
    surface = _surface(row, (MOUNT_UNDERSIDE, MOUNT_BOX))
    hung = surface["Kind"] == MOUNT_UNDERSIDE
    if hung:
        _room(row, surface["Z"] - row.position[2], hang_reach(HUNG_LASER, row.size, row.tilt))
    size = row.size
    sx, sy, sz = size
    lt, bl, swing, bt = laser_sizes(size)
    f = _Frame(row.position, row.yaw, row.tilt)
    centre = _laser_centre(row, size)
    g = _Frame(centre, row.yaw)
    s = 1 if hung else -1  # the base's side of the tilt axis: above a hung laser, below a standing one
    arm = surface["Z"] - centre[2] - bt if hung else swing
    yt, gap = l["YOKE_T"] * sy, l["GAP"] * sy
    arm_b = sy / 2 + gap + yt / 2
    for k in (-1, 1):
        u.box(PART["ARM"], m, g, 0, k * arm_b, s * arm / 2, (l["HUB_R"] * sz * 2, yt, arm), FINISH_BODY)
        u.rod_across(PART["HUB"], m, g, 0, k * (arm_b + yt / 2 + l["HUB_T"] * sy / 2), 0, l["HUB_T"] * sy,
                     l["HUB_R"] * sz, FINISH_METAL)
    base_c = s * (arm + bt / 2)
    u.box(PART["BASE"], m, g, 0, 0, base_c, (l["BASE_L"] * sx, 2 * arm_b + yt, bt), FINISH_BODY)
    if not hung:
        _wall_bracket(u, m, g.point(0, 0, base_c), surface)
    u.box(PART["EMITTER"], m, f, -lt - bl / 2, 0, 0, (bl, sy, sz), FINISH_BODY)
    for a in _spread(-lt - bl, -lt, l["FINS"]):
        fh = l["FIN_H"] * sz
        u.box(PART["FIN"], m, f, a, 0, sz / 2 + fh / 2, (l["FIN_T"] * sx, l["FIN_W"] * sy, fh), FINISH_METAL,
              FLAGS_DECOR_LOCKED)
    lens = u.rod(PART["LENS"], m, f, -lt / 2, 0, 0, lt, l["LENS_SIDE"] * sy / 2, FINISH_LENS, FLAGS_LENS)
    _laser_targets(rs, lens, row, f.point(-lt / 2, 0, 0), lt, u.data, row.tilt)
    return [m]
