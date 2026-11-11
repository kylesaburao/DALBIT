#!/usr/bin/env python3
"""Seoul production fixtures: the moving head's parts (seoul_production_fixtures.py's module docstring, "Head").
Pure Python 3, stdlib only.

API
    head(u, m, row, kit) -> [its models]   one head's parts under model m, by the fixtures module's _Unit u, its _Row
                                            and its Kit values
    head_heights(sx, sy, sz) -> (the yoke's underside, the pan bearing's foot, the base's foot and its top) above the
                                tilt axis (hang_reach reads it)

It imports seoul_production_fixtures' names when it loads; that module imports this one only inside its functions.
Its checks run through that module's test from the repo root:
    python3 studio/context/tests/seoul_production_fixtures_test.py
"""
import math

import seoul_rows as sr
from seoul_production_fixgeom import _Frame, _spread
from seoul_production_fixtures import (AT_REST_TOL, ATT_END, ATT_ORIGIN, BEAM_EMISSION, BEAM_SEGMENTS, DOWN, FACE_RIGHT,
                                       FINISH_BODY, FINISH_LENS, FINISH_METAL, FLAGS_DECOR_LOCKED, FLAGS_LENS, HEAD,
                                       HUNG_HEAD, LIGHT_HEAD, MOUNT_BOX, MOUNT_UNDERSIDE, PAN_MODEL, PART, PIVOT_ATTR,
                                       STRAIGHT_DOWN, TILT_MODEL, _room, _surface, _wall_bracket, hang_reach)


def _head_beams(rs, lens, lt, lens_r, kit, colour):
    angle, reach, _ = kit["head"]
    origin = rs.attach(lens, ATT_ORIGIN, lt / 2, 0, 0)
    stop = rs.attach(lens, ATT_END, lt / 2 + reach, 0, 0)
    w0 = 2 * lens_r * kit["core_w"]
    w1 = w0 + 2 * reach * math.tan(math.radians(angle) / 2)
    for scale, t in ((1.0, kit["core_t"]), (kit["glow_w"], kit["glow_t"])):  # Core, then Glow (Club.headBeams')
        rs.beam(lens, origin, lens, stop, w0 * scale, w1 * scale, BEAM_EMISSION, BEAM_SEGMENTS, True, False, colour,
                t)


def head_heights(sx, sy, sz):
    """A head's heights above its tilt axis: (the yoke's underside, the pan bearing's foot, the base's foot and
    its top)."""
    h = HEAD
    z_arm = h["ARM_H"] * sz - h["ARM_W"] * sy / 2
    z_pan = z_arm + h["YOKE_T"] * sz
    z_base = z_pan + h["BEARING_H"] * sz
    return z_arm, z_pan, z_base, z_base + h["BASE_H"] * sz


def head(u, m, row, kit):
    """A head; under a ring its clamp rises from the base to the band's underside, on a column a wall bracket."""
    if abs(row.tilt - STRAIGHT_DOWN) > AT_REST_TOL:
        raise ValueError("seoul_production_fixtures: head %s has Tilt %r, not straight down (%d)"
                         % (row.id, row.tilt, STRAIGHT_DOWN))
    rs, h = u.rs, HEAD
    surface = _surface(row, (MOUNT_UNDERSIDE, MOUNT_BOX))
    hung = surface["Kind"] == MOUNT_UNDERSIDE
    room = surface["Z"] - row.position[2] if hung else 0.0
    if hung:
        _room(row, room, hang_reach(HUNG_HEAD, row.size, row.tilt))
    sx, sy, sz = row.size
    f = _Frame(row.position, row.yaw)
    aw, yt = h["ARM_W"] * sy, h["YOKE_T"] * sz
    z_arm, z_pan, z_base, z_top = head_heights(sx, sy, sz)
    bh = z_top - z_base
    if hung:
        ch = room - z_top
        u.box(PART["CLAMP"], m, f, 0, 0, z_top + ch / 2, (h["CLAMP_L"] * sx, h["CLAMP_W"] * sy, ch), FINISH_METAL)
    else:
        _wall_bracket(u, m, f.point(0, 0, z_base + bh / 2), surface)
    u.box(PART["BASE"], m, f, 0, 0, z_base + bh / 2, (h["BASE_L"] * sx, h["BASE_W"] * sy, bh), FINISH_BODY)
    line = h["LINE"] * sy
    u.box(PART["DISPLAY"], m, f, 0, h["BASE_W"] * sy / 2 + line / 2, z_base + bh / 2,
          (h["DISPLAY_W"] * sx, line, h["DISPLAY_H"] * sz), FINISH_LENS, FLAGS_LENS)
    u.box(PART["VENT"], m, f, 0, -h["BASE_W"] * sy / 2 - line / 2, z_base + bh / 2,
          (h["BASE_L"] * sx / 2, line, bh / 2), FINISH_METAL, FLAGS_DECOR_LOCKED)
    u.post(PART["BEARING"], m, f, 0, 0, z_pan + h["BEARING_H"] * sz / 2, h["BEARING_H"] * sz, h["BEARING_R"] * sx,
           FINISH_METAL)
    x, y, z = row.position
    pan = rs.model(PAN_MODEL, parent=m, stream=sr.STREAM_DEFAULT, pivot_attr=PIVOT_ATTR,
                   pivot=[x, y, z + z_pan, row.yaw, 0, 0])
    bl = h["BODY_L"] * sx
    arm_a = bl / 2 + h["GAP"] * sx + yt / 2
    u.box(PART["YOKE"], pan, f, 0, 0, z_arm + yt / 2, (2 * arm_a + yt, aw, yt), FINISH_BODY)
    ah = h["ARM_H"] * sz
    for s in (-1, 1):
        u.box(PART["ARM"], pan, f, s * arm_a, 0, z_arm - ah / 2, (yt, aw, ah), FINISH_BODY)
        u.rod(PART["HUB"], pan, f, s * (arm_a + yt / 2 + h["HUB_T"] * sx / 2), 0, 0, h["HUB_T"] * sx,
              h["HUB_R"] * sz, FINISH_METAL)
    tilt = rs.model(TILT_MODEL, parent=pan, stream=sr.STREAM_DEFAULT, pivot_attr=PIVOT_ATTR,
                    pivot=[x, y, z, row.yaw, 0, 0])
    _head_body(u, tilt, f, (sx, sy, sz), kit)
    return [m, pan, tilt]


def _head_body(u, tilt, f, size, kit):
    """The tilting body: the head, its axle, side panels, fins, snout, bezel and lens with its light and beams."""
    rs, h = u.rs, HEAD
    sx, sy, sz = size
    bl, bd, bhh = h["BODY_L"] * sx, h["BODY_D"] * sy, h["BODY_H"] * sz
    line = h["LINE"] * sy
    u.box(PART["BODY"], tilt, f, 0, 0, 0, (bl, bd, bhh), FINISH_BODY)
    u.rod(PART["AXLE"], tilt, f, 0, 0, 0, bl + 2 * h["GAP"] * sx, h["HUB_R"] * sz / 2, FINISH_METAL)
    for s in (-1, 1):
        u.box(PART["PANEL"], tilt, f, 0, s * (bd / 2 + line / 2), 0, (bl - 2 * h["GAP"] * sx, line, bhh / 2),
              FINISH_METAL, FLAGS_DECOR_LOCKED)
    for a in _spread(-bl / 2, bl / 2, h["FINS"]):
        u.box(PART["FIN"], tilt, f, a, 0, bhh / 2 + h["FIN_H"] * sz / 2, (h["FIN_T"] * sx, bd, h["FIN_H"] * sz),
              FINISH_METAL, FLAGS_DECOR_LOCKED)
    z_snout = -bhh / 2
    sh, snr = h["SNOUT_H"] * sz, h["SNOUT_R"] * sx
    u.post(PART["SNOUT"], tilt, f, 0, 0, z_snout - sh / 2, sh, snr, FINISH_BODY)
    z_nose, lt = z_snout - sh, h["LENS_T"] * sz
    u.post(PART["BEZEL"], tilt, f, 0, 0, z_nose + lt / 2, lt, snr + h["BEZEL"] * sx, FINISH_BODY)
    lens_r = h["LENS_R"] * sx
    lens = u.post(PART["LENS"], tilt, f, 0, 0, z_nose - lt / 2, lt, lens_r, FINISH_LENS, FLAGS_LENS, pitch=DOWN)
    rs.light(lens, sr.LIGHT_KIT + LIGHT_HEAD, FACE_RIGHT, 0, 0, 0, "", kit["head"][2], False)
    _head_beams(rs, lens, lt, lens_r, kit, u.data.finish[FINISH_LENS])
