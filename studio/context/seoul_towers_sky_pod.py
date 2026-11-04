#!/usr/bin/env python3
"""SKY GATE's sky pods (brief 42, s4; answers 53 and 84), as seoul_towers_sky.py's header describes: the archive
tower's pod in the frame's slot, and the design tower's pod on the crown's deck with its door from the lift lobby in
the crown's body.

    crown(): seoul_towers_crown, imported when first asked (it loads seoul_towers_sky itself as it imports)
    pod_box(ctx, z) -> dict: the archive pod's plan box and the slot it spans (the frame's pod frame and aperture posts)
    pod_glazing(rows, fl, kw): the archive pod's walls (clear glass between stainless mullions) and its slabs' fascia
    gate_box(ctx, tower) -> (pod, door): the design pod's box {x0, y0, x1, y1, z0, level, z1} (seoul_towers_crown.
        sky_gate_pod's: outer faces, z0 its slab's underside on the deck, level its finished floor, z1 its roof's top)
        and the far face's door (sky_gate_door's: its landing joins the lobby's floor to the pod's); it raises when the
        pod isn't square to plan x and y
    gate_glazing(rows, fl, kw): the design pod's walls, the door in the wall facing the far face (two jamb mullions
        the door's clear width apart, a stainless head DOOR_H over the floor, glass over it) and its slabs' fascia,
        the floor's stopping at the landing's sides
The suite: python3 studio/context/tests/seoul_towers_sky_test.py
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towers as ST  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from seoul_towers_sky_values import (  # noqa: E402
    BAND_H, DOOR_H, EPS, FIN_GLASS, FIN_STAINLESS, FRAME, GLASS_T, MULLION_D, MULLION_PITCH, MULLION_W, N, POD_GLASS_IN,
    POD_LEN_SET, S, SET, SLAB_T)
from seoul_towers_sky_geom import (  # noqa: E402
    _add, box_at, _len, _sub, _unit)


def crown():
    """seoul_towers_crown, imported when first asked: it loads seoul_towers_sky itself (its BAND_H) as it imports."""
    import seoul_towers_crown as CR
    return CR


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


# ---------------------------------------------------------------------------------------------------- the design pod
def gate_box(ctx, tower):
    """The design pod's box and the far face's door (module docstring)."""
    cr = crown()
    p = cr.sky_gate_pod(ctx, tower)
    if abs(p["along"][0] * p["along"][1]) > EPS:
        raise ValueError("seoul_towers_sky_pod: %s's pod isn't square to plan x and y" % tower["key"])
    box = dict(x0=p["x0"], y0=p["y0"], x1=p["x1"], y1=p["y1"], z0=p["z0"], level=p["level"], z1=p["z1"])
    return box, cr.sky_gate_door(ctx, tower)


def gate_glazing(rows, fl, kw):
    """The design pod's walls, its door and its fascia (module docstring). fl.door_y is the door wall's glass line."""
    b, d = fl.pod, fl.door
    z0, z1 = fl.z, fl.top - SLAB_T
    g = POD_GLASS_IN
    for x in (b["x0"] + g, b["x1"] - g):
        _wall(rows, (x, b["y0"] + g), (x, b["y1"] - g), (True, True), z0, z1, kw)
    door_y = fl.door_y
    other_y = b["y0"] + g if door_y > (b["y0"] + b["y1"]) / 2 else b["y1"] - g
    xa, xb = b["x0"] + g + MULLION_D / 2, b["x1"] - g - MULLION_D / 2
    _wall(rows, (xa, other_y), (xb, other_y), (False, False), z0, z1, kw)
    xd, half = d["centre"][0], d["width"] / 2
    _wall(rows, (xa, door_y), (xd - half, door_y), (False, True), z0, z1, kw)   # the jambs: each wall's end mullion,
    _wall(rows, (xd + half, door_y), (xb, door_y), (True, False), z0, z1, kw)   # its inner face on the clear width
    head = box_at(rows, (xd, door_y), (1.0, 0.0), 2 * half, MULLION_D, z0 + DOOR_H, z0 + DOOR_H + MULLION_W,
                  finish=FIN_STAINLESS, flags=S, **kw)
    rows.name(head, N["door_head"])
    _wall(rows, (xd - half, door_y), (xd + half, door_y), (False, False), z0 + DOOR_H + MULLION_W, z1, kw)
    _gate_fascia(rows, fl, kw)


def _gate_fascia(rows, fl, kw):
    """The stainless fascia round the pod's floor and roof slabs, the floor's open across the landing."""
    b, fd = fl.pod, MULLION_D / 2
    lx = sorted(q[0] for q in fl.door["landing"])
    door_edge = b["y1"] if fl.door_y > (b["y0"] + b["y1"]) / 2 else b["y0"] - fd
    floor = (fl.z - SLAB_T - SET, fl.z - SET)
    for zs0, zs1 in (floor, (fl.top - SLAB_T + SET, fl.top + SET)):
        boxes = [(b["x0"] - fd, b["y0"], b["x0"], b["y1"]), (b["x1"], b["y0"], b["x1"] + fd, b["y1"])]
        for y0 in (b["y0"] - fd, b["y1"]):
            spans = [(b["x0"] - fd, b["x1"] + fd)]
            if zs0 == floor[0] and abs(y0 - door_edge) < EPS:
                spans = [(b["x0"] - fd, lx[0]), (lx[-1], b["x1"] + fd)]
            boxes += [(x0, y0, x1, y0 + fd) for x0, x1 in spans]
        for x0, y0, x1, y1 in boxes:
            rows.name(rows.box((x0 + x1) / 2, (y0 + y1) / 2, (zs0 + zs1) / 2, x1 - x0, y1 - y0, zs1 - zs0,
                               finish=FIN_STAINLESS, flags=S, **kw), N["fascia"])
