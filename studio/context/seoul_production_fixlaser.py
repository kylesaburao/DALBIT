#!/usr/bin/env python3
"""Seoul production fixtures: the laser projector's parts and its beams (seoul_production_fixtures.py's module
docstring, "Laser"). Pure Python 3, stdlib only.

API
    laser(u, m, row) -> [its models]   one laser's parts under model m, by the fixtures module's _Unit u and its _Row
    laser_ray, laser_rays, standing_rise   the fixtures module's API of those names (it hands them on)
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
                                       FINISH_METAL, HUNG_LASER, LASER, MOUNT_BOX, MOUNT_TOP, MOUNT_UNDERSIDE, PART,
                                       _room, _surface, _wall_bracket, hang_reach)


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


def _laser_targets(rs, lens, row, lens_pos, lt, data):
    """Origin at the lens face and LASER["BEAMS"] targets on the row's Fan, Rise and Reach, each beam clipped at
    LaserMinZ. Attachment offsets are in the lens's own plan axes (rows.md): along sx, along sy, up."""
    if row.fan is None or row.rise is None or row.reach is None:
        raise ValueError("seoul_production_fixtures: laser %s has no Fan, Rise or Reach" % (row.id,))
    if row.position[2] < data.laser_min_z and row.set not in data.stage_sets:
        raise ValueError("seoul_production_fixtures: laser %s's lens z %r is under LaserMinZ %r"
                         % (row.id, row.position[2], data.laser_min_z))
    angles = (row.yaw, row.tilt, 0.0)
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


def _laser_centre(row, size):
    lt, bl, _, _ = laser_sizes(size)
    return _Frame(row.position, row.yaw, row.tilt).point(-lt - bl / 2, 0, 0)


def laser(u, m, row):
    """A laser: hung from a ring with its base on the band's underside, standing on a column bracket, or standing on
    a flange on a post's top."""
    rs, l = u.rs, LASER
    surface = _surface(row, (MOUNT_UNDERSIDE, MOUNT_BOX, MOUNT_TOP))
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
    if surface["Kind"] == MOUNT_TOP:
        ft = l["FLANGE_T"] * sz
        u.box(PART["FLANGE"], m, g, 0, 0, base_c - bt / 2 - ft / 2, (l["BASE_L"] * sx, 2 * arm_b + yt, ft),
              FINISH_METAL)
    elif not hung:
        _wall_bracket(u, m, g.point(0, 0, base_c), surface)
    u.box(PART["EMITTER"], m, f, -lt - bl / 2, 0, 0, (bl, sy, sz), FINISH_BODY)
    for a in _spread(-lt - bl, -lt, l["FINS"]):
        fh = l["FIN_H"] * sz
        u.box(PART["FIN"], m, f, a, 0, sz / 2 + fh / 2, (l["FIN_T"] * sx, l["FIN_W"] * sy, fh), FINISH_METAL,
              sr.FLAG_DECOR)
    lens = u.rod(PART["LENS"], m, f, -lt / 2, 0, 0, lt, l["LENS_SIDE"] * sy / 2, FINISH_LENS, sr.FLAG_DECOR)
    _laser_targets(rs, lens, row, f.point(-lt / 2, 0, 0), lt, u.data)
    return [m]
