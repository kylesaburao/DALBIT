#!/usr/bin/env python3
"""SKY GATE's sky pod (brief 42, s4; answer 53), as seoul_towers_sky.py's header describes.

    pod_box(ctx, z) -> dict: the pod's plan box and the slot it spans (the frame's pod frame and aperture posts)
    pod_glazing(rows, fl, kw): the pod's walls (clear glass between stainless mullions) and its slabs' fascia
The suite: python3 studio/context/tests/seoul_towers_sky_test.py
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towers as ST  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from seoul_towers_sky_values import (  # noqa: E402
    BAND_H, FIN_GLASS, FIN_STAINLESS, FRAME, GLASS_T, MULLION_D, MULLION_PITCH, MULLION_W, N, POD_GLASS_IN, POD_LEN_SET,
    S, SET, SLAB_T)
from seoul_towers_sky_geom import (  # noqa: E402
    _add, box_at, _len, _sub, _unit)


# ---------------------------------------------------------------------------------------------------- the pod
def pod_box(ctx, z):
    """The pod's outer box and the slot it spans (module docstring)."""
    c, u, _, slot = FRAME["pod_frame"](ctx)
    ys = sorted(c[1] + u[1] * s for s in slot)
    posts = [b for b in FRAME["aperture_boxes"](ctx) if b[1] == ST.ROLE_POST]
    xs = [p[2][0] + sgn * TR.length(TR.scale(TR.axes(p[4], 0, 0)[2], p[3][1])) / 2 for p in posts for sgn in (-1, 1)]
    half = FRAME["POD_HALF"] - POD_LEN_SET
    return dict(x0=c[0] - half, x1=c[0] + half, y0=ys[0] + SET, y1=ys[1] - SET, z0=z - SLAB_T, z1=z + BAND_H,
                slot=dict(y0=ys[0], y1=ys[1], xPost0=min(xs), xPost1=max(xs)))


def _wall(rows, a, c, ends, z0, z1, kw):
    """Clear glass from plan a to c between stainless mullions at the house pitch; ends (start, end): a mullion at that
    end, or the glass running to it (a post's face, a corner mullion's)."""
    t, length = _unit(_sub(c, a)), _len(_sub(c, a))
    bays = max(1, round(length / MULLION_PITCH))
    at = [min(max(length * q / bays, MULLION_W / 2), length - MULLION_W / 2) for q in range(bays + 1)]
    has = [0 < q < bays or (q == 0 and ends[0]) or (q == bays and ends[1]) for q in range(bays + 1)]
    for q in range(bays + 1):
        if has[q]:
            rows.name(box_at(rows, _add(a, t, at[q]), t, MULLION_W, MULLION_D, z0, z1, finish=FIN_STAINLESS, flags=S,
                             **kw), N["mullion"])
    for q in range(bays):
        s0 = at[q] + MULLION_W / 2 if has[q] else 0.0
        s1 = at[q + 1] - MULLION_W / 2 if has[q + 1] else length
        rows.name(box_at(rows, _add(a, t, (s0 + s1) / 2), t, s1 - s0, GLASS_T, z0, z1, finish=FIN_GLASS, flags=S,
                         **kw), N["pod_wall"])


def pod_glazing(rows, fl, kw):
    """The pod's walls: clear glass between stainless mullions at both ends (corner mullions included) and along each
    long side from the corner mullion to the post's face (the post is the jamb, so nothing stands proud of it into
    the passage beside the core), and a stainless fascia round the floor and roof slabs' edges."""
    b, sl = fl.pod, fl.pod["slot"]
    z0, z1 = fl.z, fl.top - SLAB_T
    g = POD_GLASS_IN
    for x in (b["x0"] + g, b["x1"] - g):
        _wall(rows, (x, b["y0"] + g), (x, b["y1"] - g), (True, True), z0, z1, kw)
    for y in (b["y0"] + g, b["y1"] - g):
        _wall(rows, (b["x0"] + g + MULLION_D / 2, y), (sl["xPost0"] - SET, y), (False, False), z0, z1, kw)
        _wall(rows, (sl["xPost1"] + SET, y), (b["x1"] - g - MULLION_D / 2, y), (False, False), z0, z1, kw)
    fd = MULLION_D / 2
    for zs0, zs1 in ((fl.z - SLAB_T - SET, fl.z - SET), (fl.top - SLAB_T + SET, fl.top + SET)):
        for (x0, y0, x1, y1) in ((b["x0"] - fd, b["y0"], b["x0"], b["y1"]), (b["x1"], b["y0"], b["x1"] + fd, b["y1"])):
            rows.name(rows.box((x0 + x1) / 2, (y0 + y1) / 2, (zs0 + zs1) / 2, x1 - x0, y1 - y0, zs1 - zs0,
                               finish=FIN_STAINLESS, flags=S, **kw), N["fascia"])
        for y0, y1 in ((b["y0"] - fd, b["y0"]), (b["y1"], b["y1"] + fd)):
            for x0, x1 in ((b["x0"] - fd, sl["xPost0"] - SET), (sl["xPost1"] + SET, b["x1"] + fd)):
                rows.name(rows.box((x0 + x1) / 2, (y0 + y1) / 2, (zs0 + zs1) / 2, x1 - x0, y1 - y0, zs1 - zs0,
                                   finish=FIN_STAINLESS, flags=S, **kw), N["fascia"])
