#!/usr/bin/env python3
"""The towers' sky floors' shell (brief 42, s4), as seoul_towers_sky.py's header describes.

    _models(rows, tower, ids) -> (sky, sub, meta): the SkyFloor model, its sub-models and a meta(role, model) maker
    floor_pieces(fl), shell(rows, fl, kw): the slab round the shafts, the ceiling, the brass inlay ring; a design
        pod's: the lobby's slab round the shafts, the landing (PodLanding) and the pod's slab, the lobby's ceiling
    guards(rows, fl, kw): the guards on the floor's runs (a design pod's lobby's too); guard_line(rows, runs, closed,
        z, kw): the Sky Garden's guard on runs
    cove_glass(fl), lobby_glass(fl), _ceiling_z(fl): the glass line the cove takes (a design pod's lobby's), the
        ceiling's underside
The suite: python3 studio/context/tests/seoul_towers_sky_test.py
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
from seoul_towers_sky_values import (  # noqa: E402
    BRASS_LINE, BRASS_LINE_D, CEIL_BOARD, CORE_WALL, D, EPS, FIN_BRASS, FIN_CONCRETE, FIN_GLASS, FIN_OAK, FIN_STONE,
    GLASS_T, GROUP, GUARD_GLASS, GUARD_H, GUARD_RAIL, GUARD_RAIL_H, KIND_ENVELOPE, KIND_POD, KIND_ROOM, M_BAR, M_CORE,
    M_DECK, M_GLAZING, M_LOUNGE, M_SHELL, M_SKY, MULLION_D, N, ROLE, S, SET, SHOE, SHOE_H, SLAB_T)
from seoul_towers_sky_geom import (  # noqa: E402
    _add, box_at, ccw, clip, _corner_extend, inset, _len, plate, _rect_poly, _ring_member, _sub, _unit)


# ---------------------------------------------------------------------------------------------------- the shell
def _models(rows, tower, ids):
    key = tower["key"]
    placement = key + LY.PATH_SEP + M_SKY
    sky = rows.model(M_SKY, tower["model"], SR.STREAM_DEFAULT, attrs={
        ST.ATTR_SOURCE: ids.next(ROLE["shell"]), ST.ATTR_GROUP: GROUP, ST.ATTR_COMPONENT: "sky_floor",
        ST.ATTR_PLACEMENT: placement})
    sub = {name: rows.model(name, sky, SR.STREAM_DEFAULT)
           for name in (M_SHELL, M_GLAZING, M_CORE, M_DECK, M_BAR, M_LOUNGE)}

    def meta(role, model):
        return dict(meta=rows.meta(ids.next(ROLE[role]), GROUP, ROLE[role], placement), model=sub[model])

    return sky, sub, meta


def floor_pieces(fl):
    """The floor's outline less the lift wall and the shafts (the core from its back to the lift wall's hall face); a
    design pod's: its lobby's so, then the pod's box whole (the core stands in the lobby)."""
    if fl.gate:
        return _cut_core(fl, fl.lobby["floor"]) + [ccw(_rect_poly((fl.pod["x0"], fl.pod["y0"], fl.pod["x1"],
                                                                   fl.pod["y1"])))]
    env = fl.glass if fl.kind != KIND_POD else ccw(_rect_poly((fl.pod["x0"], fl.pod["y0"], fl.pod["x1"],
                                                                  fl.pod["y1"])))
    return _cut_core(fl, env)


def _cut_core(fl, env):
    L = fl.lay
    x0, y0, x1, y1 = fl.rect(L["ub"], L["uf"], L["vb0"], L["vb1"])
    band = clip(clip(env, (0.0, 1.0), y0), (0.0, -1.0), -y1)
    pieces = [clip(env, (0.0, -1.0), -y0), clip(env, (0.0, 1.0), y1), clip(band, (-1.0, 0.0), -x0),
              clip(band, (1.0, 0.0), x1)]
    return [ccw(p) for p in pieces if len(p) > 0]


def shell(rows, fl, kw):
    """The floor slab, the ceiling (the crown's room: an oak board under the crown's roof), the brass inlay ring round
    the core."""
    for piece in floor_pieces(fl):
        for part in plate(rows, piece, fl.z - SLAB_T, fl.z, finish=FIN_STONE, flags=S, **kw):
            rows.name(part, N["floor"])
    if fl.gate:
        _gate_shell(rows, fl, kw)
    if fl.kind == KIND_POD:
        b = fl.pod
        rows.name(rows.box((b["x0"] + b["x1"]) / 2, (b["y0"] + b["y1"]) / 2, fl.top - SLAB_T / 2, b["x1"] - b["x0"],
                           b["y1"] - b["y0"], SLAB_T, finish=FIN_CONCRETE, flags=S, **kw), N["ceiling"])
        inner = ccw(inset(fl.glass, GLASS_T / 2 + MULLION_D / 2 + SET))
        for part in plate(rows, inner, fl.top - SLAB_T - CEIL_BOARD, fl.top - SLAB_T, finish=FIN_OAK, flags=S, **kw):
            rows.name(part, N["ceiling"])
    elif fl.kind == KIND_ROOM:
        for part in plate(rows, fl.ceiling_poly, _ceiling_z(fl), fl.top - SLAB_T, finish=FIN_OAK, flags=S, **kw):
            rows.name(part, N["ceiling"])
    else:
        for part in plate(rows, fl.ceiling_poly, fl.top - SLAB_T, fl.top, finish=FIN_OAK, flags=S, **kw):
            rows.name(part, N["ceiling"])
    L = fl.lay
    x0, y0, x1, y1 = fl.rect(L["ub"] - CORE_WALL, L["um"] + CORE_WALL, L["vb0"] - CORE_WALL, L["vb1"] + CORE_WALL)
    w, z0, z1 = BRASS_LINE, fl.z + SET - BRASS_LINE_D, fl.z + SET
    for p, q in (((x0 - w / 2, y0), (x1 + w / 2, y0)), ((x0 - w / 2, y1), (x1 + w / 2, y1)),
                 ((x0, y0 + w / 2), (x0, y1 - w / 2)), ((x1, y0 + w / 2), (x1, y1 - w / 2))):
        rows.name(box_at(rows, _add(p, _sub(q, p), 0.5), _unit(_sub(q, p)), _len(_sub(q, p)), w, z0, z1,
                         finish=FIN_BRASS, flags=D, **kw), N["inlay"])


def _gate_shell(rows, fl, kw):
    """A design pod's landing (the lobby's floor through the far face's door to the pod's slab, its top the floor's)
    and its lobby's ceiling (concrete, an oak board under it, as the pod's roof)."""
    for part in plate(rows, ccw(fl.door["landing"]), fl.z - SLAB_T, fl.z, finish=FIN_STONE, flags=S, **kw):
        rows.name(part, N["landing"])
    board = fl.top - SLAB_T - CEIL_BOARD
    for z0, z1, finish in ((fl.top - SLAB_T, fl.top, FIN_CONCRETE), (board, fl.top - SLAB_T, FIN_OAK)):
        for part in plate(rows, fl.lobby["ceiling"], z0, z1, finish=finish, flags=S, **kw):
            rows.name(part, N["ceiling"])


def guards(rows, fl, kw):
    """The Sky Garden's guard on each run: stone shoe, glass on its centre line, brass top rail (a design pod's lobby's
    too)."""
    guard_line(rows, fl.guard_runs(), fl.kind != KIND_POD, fl.z, kw)
    if fl.gate:
        guard_line(rows, fl.lobby_runs(), False, fl.z, kw)


def guard_line(rows, runs, closed, z, kw):
    """The guard on runs at floor z: closed, a ring mitred at every corner; else mitred only where a run meets the
    next."""
    n = len(runs)
    for k, (a, b) in enumerate(runs):
        prev, nxt = runs[k - 1][0], runs[(k + 1) % n][1]
        for w, z0, z1, finish, name in ((SHOE, z, z + SHOE_H, FIN_STONE, N["shoe"]),
                                        (GUARD_GLASS, z + SHOE_H, z + GUARD_H - GUARD_RAIL_H, FIN_GLASS, N["guard"]),
                                        (GUARD_RAIL, z + GUARD_H - GUARD_RAIL_H, z + GUARD_H, FIN_BRASS, N["rail"])):
            ext = (_corner_extend(prev, a, b, w) if closed or _len(_sub(runs[k - 1][1], a)) < EPS else 0.0,
                   _corner_extend(a, b, nxt, w) if closed or _len(_sub(runs[(k + 1) % n][0], b)) < EPS else 0.0)
            rows.name(_ring_member(rows, a, b, ext, w, z0, z1, dict(kw, finish=finish, flags=S)), name)


def cove_glass(fl):
    """The glass line the lobby's cove takes (it runs the cove's wall GLASS_T / 2 inside it): the envelope floors' and
    the crown room's cove stands on the glass's inner face less the coplanar set; the pod's on its mullions' inner
    faces."""
    wall = fl.ceiling_poly if fl.kind != KIND_POD else ccw(inset(fl.glass, GLASS_T / 2 + MULLION_D / 2))
    return ccw(inset(wall, -GLASS_T / 2))


def lobby_glass(fl):
    """The glass line a design pod's lobby's cove takes: its ceiling's outline (the coplanar set inside the body's
    glass) less half the glass."""
    return ccw(inset(fl.lobby["ceiling"], -GLASS_T / 2))


def _ceiling_z(fl):
    """The ceiling's underside: under the slab, and under the oak board where the roof is the pod's or the crown's."""
    return fl.top - SLAB_T - (CEIL_BOARD if fl.kind != KIND_ENVELOPE else 0.0)
