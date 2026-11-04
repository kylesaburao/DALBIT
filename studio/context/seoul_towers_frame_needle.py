#!/usr/bin/env python3
"""NEEDLE's point and mast (brief 42, s4; answer 51), on a built Frame (seoul_towers_frame_writer), as
seoul_towers_frame.py's header describes.

    point_heights(tower) -> (apex z, crown z, mast top z)
    needle_top(frame, sizes): the point's glass, its ridges, the crown and the mast
    mast(frame, z0, z1): the mast's diminishing sections and their collars
The suite: python3 studio/context/tests/seoul_towers_frame_test.py
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towers as ST  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from seoul_towers_frame_geom import (  # noqa: E402
    _toward)
from seoul_towers_frame_values import (  # noqa: E402
    C_CROWN, C_MAST, C_POINT, C_RIDGE, COLLAR_SPAN, CROWN_AT, CROWN_LIP, GLASS, MAST_D, MAST_PIECES, MAST_RING_H,
    MAST_RING_OUT, MAST_TAPER, NEEDLE_TOP, POINT_GLASS_T, POINT_H, RIDGE, RISE, ROLE_PREFIX, STEEL, STRIP, STRUCT, UP)


# ---------------------------------------------------------------------------------------------------- the needle
def point_heights(tower):
    """(apex z, crown z, mast top z): the point's apex POINT_H over the loft's top, the crown's foot CROWN_AT of
    the way up, and NEEDLE_TOP."""
    apex = tower["top"] + POINT_H
    return apex, tower["top"] + CROWN_AT * POINT_H, NEEDLE_TOP



def needle_top(frame, sizes):
    """The point: per facet a glass trapezoid from the top ring to the crown's foot (toward the apex), the ridges on
    the diagrid's rising lines ending on the crown, the crown (a cap from its foot to the apex) and the mast on it."""
    t, rows = frame.tower, frame.rows
    apex_z, crown_z, mast_top = point_heights(t)
    apex = (t["centre"][0], t["centre"][1], apex_z)
    z, pts = frame.levels[frame.last], frame.polys[frame.last]   # the loft's top ring
    sides = len(pts)
    meta = rows.meta(frame.ids.next(ROLE_PREFIX + C_POINT), ST.GROUP, C_POINT, t["key"])
    inside = (t["centre"][0], t["centre"][1], z)
    for k in range(sides):
        a, b = (*pts[k], z), (*pts[(k + 1) % sides], z)
        a1, b1 = _toward(a, apex, CROWN_AT), _toward(b, apex, CROWN_AT)
        for tri in ((a, b, b1), (a, b1, a1)):
            TR.triangle(rows, *tri, POINT_GLASS_T, finish=GLASS, meta=meta, flags=STRUCT, model=frame.chunks.take(2),
                        inside=inside)
            frame.parts += 2
    reach = 0.0
    for k in range(0, frame.n, 2):
        key = frame.vertex(frame.last, k)
        p0 = frame.nodes[key][0]
        end = _toward(p0, apex, (crown_z - p0[2]) / (apex_z - p0[2]))
        reach = max(reach, math.hypot(end[0] - apex[0], end[1] - apex[1]))
        run = frame.run(RISE, (k - frame.last) % frame.n // 2)   # the rising diagonal ending at this node goes on
        frame.runs[run][1] += 1
        frame.member(p0, end, RIDGE[0], RIDGE[1], C_RIDGE, (COLLAR_SPAN * sizes[key][0] / 2, 0.0),
                     (run, frame.runs[run][1]))
    radius = reach + math.hypot(RIDGE[0] / 2 + STRIP / 2, RIDGE[1] / 2 + STRIP / 2) + CROWN_LIP
    frame.collar((apex[0], apex[1], (crown_z + apex_z) / 2), UP, apex_z - crown_z, 2 * radius, C_CROWN)
    mast(frame, apex_z, mast_top)


def mast(frame, z0, z1):
    t, rows = frame.tower, frame.rows
    meta = rows.meta(frame.ids.next(ROLE_PREFIX + C_MAST), ST.GROUP, C_MAST, t["key"])
    piece = (z1 - z0) / MAST_PIECES
    yaw, pitch, roll = TR.angles(UP, (1.0, 0.0, 0.0))
    x, y = t["centre"]
    for i in range(MAST_PIECES):
        d = MAST_D * MAST_TAPER ** i
        model = frame.chunks.take(1 if i == 0 else 2)
        rows.cyl(x, y, z0 + piece * (i + 0.5), piece, d, d, yaw, pitch, roll, finish=STEEL, meta=meta, flags=STRUCT,
                 model=model)
        frame.parts += 1
        if i > 0:
            ring = d / MAST_TAPER + 2 * MAST_RING_OUT
            rows.cyl(x, y, z0 + piece * i, MAST_RING_H, ring, ring, yaw, pitch, roll, finish=STEEL, meta=meta,
                     flags=STRUCT, model=model)
            frame.parts += 1
