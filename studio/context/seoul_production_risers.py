#!/usr/bin/env python3
"""Seoul 2100 (brief 42): the production section's service risers, s3's.

The riser fit: each compound's service riser well (the archive shaft's section, its long side along the route) at the
plinth face whose outward normal is nearest the compound's buried cable route (docs/detail-notes/seoul/production.md,
"Compounds"), square to the compound, clear of the house detail standing on the plinth.

API
    riser_boxes(ctx) -> list of 8 dicts, by compound index: seoul_production.riser_boxes' (it calls this one), so s2's
        and s5's sections read the same boxes.
Loaded by seoul_production.py by path (its _part), which it loads by path in turn for the names it shares: the archive
roles, the ids, the geometry helpers and the core's seams.
"""
import math
import runpy
from pathlib import Path

SP = runpy.run_path(str(Path(__file__).resolve().parent / "seoul_production.py"), run_name="notmain")
# the section's shared names
(Role, CABINET_KIND, RISER_ID, L1_FLOOR_M, FIT_TOL, _by_compound, _plinths, _nearest, _fence_frame, _local, _world,
 _extent, _own_axes, _metres, _pt, _size, _r, _one, _part) = (
    SP[k] for k in ("Role", "CABINET_KIND", "RISER_ID", "L1_FLOOR_M", "FIT_TOL", "_by_compound", "_plinths",
                    "_nearest", "_fence_frame", "_local", "_world", "_extent", "_own_axes", "_metres", "_pt",
                    "_size", "_r", "_one", "_part"))


def _route_direction(ctx, centre):
    route = min(ctx.role(Role.CABLE_ROUTE), key=lambda o: math.dist(o["geometry"]["points_m"][0][:2], centre[:2]))
    pts = route["geometry"]["points_m"]
    return math.degrees(math.atan2(pts[-1][1] - pts[0][1], pts[-1][0] - pts[0][0]))


def _riser_across(blocked, limit):
    """The riser's offset across its face nearest the face's middle: within +-limit, outside every blocked
    (lo, hi) interval of offsets (touching allowed)."""
    candidates = [0.0] + [v for lo, hi in blocked for v in (lo, hi)]
    ok = [c for c in candidates if abs(c) <= limit + FIT_TOL and not any(lo < c < hi for lo, hi in blocked)]
    if not ok:
        return None
    return min(ok, key=abs)


def _house_detail(ctx):
    """The house detail on the plinth that the riser well clears, from the compounds module that builds it: (a column's
    base plate side as a multiple of the column's width, a cabinet base's reveal past its body in metres)."""
    compounds = _part("seoul_production_rows")["compounds"]
    return compounds.BASE_PLATE[0], _metres(ctx, compounds.CAB_BASE[1])


def _cabinet_spans(frame, s_n, riser, cabinets, reveal):
    """The offsets across the route face (frame: the plinth's centre and the face's normal) where a riser of size
    riser (along the normal, across) at s_n along the normal would meet a cabinet with its base's reveal."""
    depth, across = riser
    out = []
    for cab in cabinets:
        cg = cab["geometry"]
        cn, ct = _local(frame[0], frame[1], cg["center"])
        cs = _own_axes(cab, cg["size"])
        if abs(cn - s_n) < _extent(cs, cg["rotation_z_deg"], frame[1]) + reveal + depth / 2:
            reach = _extent(cs, cg["rotation_z_deg"], frame[1] + 90) + reveal + across / 2
            out.append((ct - reach, ct + reach))
    return out


def _plate_floor(frame, s_n, s_t, riser, columns, plate_share):
    """The least offset along the normal at which the riser's inner face clears every column base plate standing across
    from it on the plinth's centre side (s_n when none reaches it)."""
    depth, across = riser
    floor = s_n
    for col in columns:
        cg = col["geometry"]
        half = cg["section_width_m"] * plate_share / 2
        cn, ct = _local(frame[0], frame[1], cg["start"])
        if cn < s_n and abs(ct - s_t) < half + across / 2 and cn + half > s_n - depth / 2:
            floor = max(floor, cn + half + depth / 2)
    return floor


def _riser(ctx, index, plinth, fences, cabinets, columns, detail):
    """One riser box: the archive shaft's section, its long side along the route, at the plinth face whose outward
    normal is nearest the compound's buried cable route (the contract; the archive's shaft sits at the plinth's
    centre), square to the compound (its Yaw that normal). It stands against the fence's inner face, inside the
    plinth in the compound's frame, slid along that face to clear the cabinets and their bases, and where a column's
    base plate stands across from it, pushed out to clear the plate, into the fence line's thickness but never past the
    plinth's edge."""
    g = plinth["geometry"]
    centre, rot = g["center"], g["rotation_z_deg"]
    shaft = _nearest(ctx.role(Role.SHAFT), centre)
    sg = shaft["geometry"]
    across, depth = sg["size"][0], sg["size"][1]  # the shaft's x across the face, its longer y along the route
    route = _route_direction(ctx, centre)
    k = max(range(4), key=lambda i: math.cos(math.radians(rot + 90 * i - route)))
    frame = (centre, rot + 90 * k)
    size = _own_axes(plinth, g["size"])
    plinth_half = (size[0] / 2, size[1] / 2) if k % 2 == 0 else (size[1] / 2, size[0] / 2)
    _, fence_half, fence_t = _fence_frame(plinth, fences)
    fence_half = fence_half if k % 2 == 0 else (fence_half[1], fence_half[0])
    plate_share, reveal = detail  # _house_detail's
    s_n = min(plinth_half[0], fence_half[0] - fence_t / 2) - depth / 2
    s_t = _riser_across(_cabinet_spans(frame, s_n, (depth, across), cabinets, reveal),
                        min(plinth_half[1], fence_half[1] - fence_t / 2) - across / 2)
    if s_t is None:
        raise ValueError("seoul_production_risers: %s has no clear place for its riser on its route face"
                         % plinth["id"])
    s_n = _plate_floor(frame, s_n, s_t, (depth, across), columns, plate_share)
    if s_n > plinth_half[0] - depth / 2 + FIT_TOL:
        raise ValueError("seoul_production_risers: %s's riser can't clear its column base plates inside the plinth"
                         % plinth["id"])
    if any(lo < s_t < hi for lo, hi in _cabinet_spans(frame, s_n, (depth, across), cabinets, reveal)):
        raise ValueError("seoul_production_risers: %s's riser, pushed clear of its base plates, meets a cabinet"
                         % plinth["id"])
    street = _one(ctx, Role.STAGE)["geometry"]["z_min"]  # the riser runs from the street down to s5's L1 floor
    c = _world(centre, frame[1], s_n, s_t, (street + L1_FLOOR_M) / 2)
    return dict(Index=index, Id=RISER_ID % index, SourceObjectId=shaft["id"], C=_pt(ctx, c),
                S=_size(ctx, (depth, across, street - L1_FLOOR_M)), Yaw=_r(ctx.yaw(frame[1])))


def riser_boxes(ctx):
    """riser_boxes(ctx) -> list of 8 dicts, by compound index 1..8:
        {Index, Id ("house.production.service_riser.NNN"), SourceObjectId (the archive's basement.production_shaft),
         C (x, y, z) plan studs, S (x along Yaw, y, z) studs, Yaw plan degrees}
    Computed from ctx and the archive only (no Stadium table), so s2's section can cut its slab at the same boxes."""
    fences = _by_compound(ctx, Role.FENCE)
    columns = _by_compound(ctx, Role.COLUMN)
    detail = _house_detail(ctx)
    out = []
    for plinth in _plinths(ctx):
        i = plinth["metadata"]["tower_index"]
        cabinets = [o for role in CABINET_KIND for o in _by_compound(ctx, role)[i]]
        out.append(_riser(ctx, i, plinth, fences[i], cabinets, columns[i], detail))
    return out


