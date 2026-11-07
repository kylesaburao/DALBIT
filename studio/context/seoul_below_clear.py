"""Seoul 2100 (brief 42), s5's Below section: what a placement must keep clear of (seoul_below.py is the entry).

The searches that place the raft slots, show control, the north-east service stair, the dock and the gallery rooms
ask the same questions: which of my elements already stand on a level (`blocks`), whether a polygon is clear of them
(`clear`), how far it stands from the towers' footprints (`gap`, `tower_gap`), whether it lies on the plaza outside the
drum (`on_plaza`), how far it stands from the public exits' paved bands (`exit_bands`, `exit_gap`, `exits_under`), and
where a tower's axis enters its footprint (`axis_entry`). Pure geometry on the Layout (seoul_below_base) in the local
frame; nothing here places anything.
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))   # the sibling seoul_below_* modules
from seoul_below_base import (  # noqa: E402
    L12_STAIRS, PLANT_L2, PRIMARY, SITE_PLAZA_R, STAIR_RISER, STAIR_TREAD, at, box_poly, cpoly, dirv, grow, heading,
    inside_convex, level_z, rect_poly, rpoly, sat_depth, seg_poly,
)

TOL = 1e-6
EDGE = 1e-3     # why: polygons closer than this to touching count as touching (rows round to 3 decimals)
NEAR_MARGIN = 1e-6   # studs: gap_under measures a vertex-edge pair within the limit and this of the edge's box;
                     # overlap runs point_in for a vertex within this of the polygon's box
HELD_BOXES = 4096    # polygons _held_box keeps


def _seg_dist(p, a, b):
    """The distance from point p to the segment a-b."""
    d = (b[0] - a[0], b[1] - a[1])
    n = d[0] ** 2 + d[1] ** 2
    k = 0.0 if n < TOL else max(0.0, min(1.0, ((p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1]) / n))
    return math.dist(p, (a[0] + k * d[0], a[1] + k * d[1]))


def point_in(poly, p):
    """Whether p lies inside a simple polygon (convex or not, either winding), by the crossings of a ray to +x."""
    inside = False
    for a, b in zip(poly, poly[1:] + poly[:1]):
        if (a[1] > p[1]) != (b[1] > p[1]) and p[0] < a[0] + (p[1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1]):
            inside = not inside
    return inside


def _cross(a, b, c):
    return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])


def _edges_cross(P, Q):
    """Whether an edge of P properly crosses an edge of Q."""
    for a, b in zip(P, P[1:] + P[:1]):
        for c, d in zip(Q, Q[1:] + Q[:1]):
            if _cross(a, b, c) * _cross(a, b, d) < -TOL and _cross(c, d, a) * _cross(c, d, b) < -TOL:
                return True
    return False


def _in_box(box, p):
    """Whether p lies within box (x0, y0, x1, y1) or NEAR_MARGIN of it. Further off, point_in on the polygon the box
    bounds is False: no edge spans p's y, or every crossing lies on one side of it (an even count when all lie past
    it), whatever the crossings' rounding."""
    return box[0] - NEAR_MARGIN <= p[0] <= box[2] + NEAR_MARGIN and box[1] - NEAR_MARGIN <= p[1] <= box[3] + NEAR_MARGIN


def overlap(P, Q, q_box=None):
    """Whether convex P and simple Q (convex or not) share area: a vertex of one inside the other, or crossing edges.
    P is shrunk by EDGE first, so polygons that only touch don't count. q_box: Q's _bbox when the caller holds it."""
    Ps = grow(P, -EDGE)
    qb = _bbox(Q) if q_box is None else q_box
    return (any(_in_box(qb, p) and point_in(Q, p) for p in Ps) or any(inside_convex(q, Ps) for q in Q)
            or _edges_cross(Ps, Q))


def gap(P, Q):
    """The clear distance between two simple polygons, convex or not (0 when they overlap)."""
    if overlap(P, Q):
        return 0.0
    best = math.inf
    for A, B in ((P, Q), (Q, P)):
        for p in A:
            for i in range(len(B)):
                best = min(best, _seg_dist(p, B[i], B[(i + 1) % len(B)]))
    return best


def gap_under(P, Q, limit, q_box=None):
    """Whether gap(P, Q) < limit, stopping at the first vertex-edge pair nearer than limit. A pair is measured only
    where the vertex lies within limit (and NEAR_MARGIN) of the edge's box: further off, the pair's distance passes
    limit whatever its rounding, so leaving it out never changes the answer. q_box: Q's _bbox when the caller holds
    it."""
    qb = _bbox(Q) if q_box is None else q_box
    if overlap(P, Q, qb):
        return 0.0 < limit
    reach = limit + NEAR_MARGIN
    for A, B, near in ((P, Q, _bbox(P)), (Q, P, qb)):
        n = len(B)
        for i in range(n):
            a, b = B[i], B[(i + 1) % n]
            x0, x1 = (a[0], b[0]) if a[0] <= b[0] else (b[0], a[0])
            y0, y1 = (a[1], b[1]) if a[1] <= b[1] else (b[1], a[1])
            if x0 - reach > near[2] or near[0] > x1 + reach or y0 - reach > near[3] or near[1] > y1 + reach:
                continue
            for p in A:
                if (x0 - reach <= p[0] <= x1 + reach and y0 - reach <= p[1] <= y1 + reach
                        and _seg_dist(p, a, b) < limit):
                    return True
    return math.inf < limit


def towers_clear(L, poly, need):
    """Whether poly stands at least `need` off every tower's footprint (need 0: merely outside them). Footprints may
    be concave (s4's are cut along the drum's outer line): the test is the true gap (gap_under), bounding boxes
    first."""
    a = _bbox(poly)
    for tw in L.O["towers"].values():
        b = tw.get("bbox") or _held_box(tw["poly"])
        if a[0] - b[2] >= need or b[0] - a[2] >= need or a[1] - b[3] >= need or b[1] - a[3] >= need:
            continue
        if overlap(poly, tw["poly"], b) if need <= 0 else gap_under(poly, tw["poly"], need - TOL, b):
            return False
    return True


_HELD_BOXES = {}   # _held_box: id(polygon) -> (the polygon, its _bbox)


def _held_box(poly):
    """A layout polygon's _bbox, worked out once per polygon object (held with it, so its id stays its own; the
    layout never edits a tower's footprint in place); at most HELD_BOXES polygons before it starts afresh."""
    held = _HELD_BOXES.get(id(poly))
    if held is None or held[0] is not poly:
        if len(_HELD_BOXES) >= HELD_BOXES:
            _HELD_BOXES.clear()
        held = (poly, _bbox(poly))
        _HELD_BOXES[id(poly)] = held
    return held[1]


def frame_rect(g, s0, s1, t0, t1):
    """The rect s0..s1 along corridor g's axis (from its origin o) by t0..t1 to its left."""
    t0, t1 = min(t0, t1), max(t0, t1)
    c = at(g["o"], g["yaw"], (s0 + s1) / 2, (t0 + t1) / 2)
    return rect_poly(c, g["yaw"], s1 - s0, t1 - t0)


def tower_gap(L, poly, keys=None):
    """The least gap from poly to the towers' footprints (all, or the gallery keys in keys): (gap, key)."""
    out = (math.inf, None)
    for key, tw in L.O["towers"].items():
        if keys is None or key in keys:
            out = min(out, (gap(poly, tw["poly"]), key))
    return out


def gallery_gap(L, poly):
    """The least gap from poly to any tower's gallery footprint (the archive's podium galleries), inf with none."""
    return min([gap(poly, q) for tw in L.O["towers"].values() for q in tw["galleries"]] + [math.inf])


def on_plaza(L, poly):
    """Whether every point of poly lies outside the drum's plaza line (O['plaza_r'] from the stadium's centre)."""
    return all(math.hypot(*q) >= L.O["plaza_r"] - TOL for q in poly)


def exit_band(route, reach_r):
    """An exit route's paved band (an O['exits'] record): from its first point on along its polyline's heading to
    where its axis reaches radius reach_r from the stadium's centre, 2 * half wide."""
    a, yaw = route["a"], heading(route["a"], route["b"])
    d = dirv(yaw)
    p = a[0] * d[0] + a[1] * d[1]          # |a + k d| = reach_r: the axis's far crossing of that circle
    disc = p * p - (a[0] ** 2 + a[1] ** 2 - reach_r ** 2)
    k = -p + math.sqrt(disc) if disc >= 0 else 0.0
    if k <= TOL:
        raise ValueError(f"seoul_below_clear: exit route {route['id']} never runs out to r {reach_r:g}")
    return seg_poly(a, at(a, yaw, k, 0), 2 * route["half"])


def exit_bands(L, reach_r=SITE_PLAZA_R):
    """Every exit route's paved band out to the Site's plaza edge: [(route id, band)]."""
    return [(r["id"], exit_band(r, reach_r)) for r in L.O["exits"]]


def exit_gap(bands, poly):
    """The least gap from poly to the exit bands (exit_bands'): (gap, route id); (inf, None) with none."""
    return min([(gap(poly, band), rid) for rid, band in bands] + [(math.inf, None)])


def exits_under(bands, poly, limit):
    """Whether exit_gap(bands, poly)'s gap is under a finite limit. Exact: the least gap is under it just when one
    band's is, which gap_under answers without measuring every pair; the empty least, inf, is not."""
    return any(gap_under(poly, band, limit) for _, band in bands)


def axis_entry(poly, origin, yaw):
    """The distance along the ray from origin at yaw where it first enters the convex polygon (None if it misses)."""
    d = dirv(yaw)
    best = None
    for i in range(len(poly)):
        a, b = poly[i], poly[(i + 1) % len(poly)]
        e = (b[0] - a[0], b[1] - a[1])
        den = d[0] * e[1] - d[1] * e[0]
        if abs(den) < TOL:
            continue
        w = (a[0] - origin[0], a[1] - origin[1])
        s = (w[0] * e[1] - w[1] * e[0]) / den
        k = (w[0] * d[1] - w[1] * d[0]) / den
        if s >= -TOL and -TOL <= k <= 1 + TOL and (best is None or s < best):
            best = s
    return best


OTHER_SOLIDS = ("pad ", "footing ", "foot zone ")   # the name prefixes blocks gives the other sections' solids


def blocks(L, level, skip=()):
    """My elements standing on a level so far, with their walls, as (name, poly): rooms, corridors, stair wells, lift
    shafts, riser wells, the pit (or hub), and the other sections' pads, rig footings and megacolumn foot zones that
    reach the level. Names in skip are left out."""
    O = L.O
    zb, zt = level_z(L, level)[:2]
    out = []
    for r in L.rooms:
        if r["level"] == level:
            out.append((r["name"], grow(rpoly(r), L.RWT)))
    for c in L.corridors:
        if c["level"] == level:
            out.append((c["name"], grow(cpoly(c), L.WT)))
    for st in L.stairs:
        w = st.get("well")
        if w is not None and (st["level"] == level or "-" in st["level"]):
            out.append((st["name"], grow(box_poly(w), L.RWT)))
    floor = level_z(L, level)[2]
    for lf in L.lifts:
        zs = [s[1] for s in lf["stops"]]
        if min(zs) - TOL <= floor <= max(zs) + TOL:
            w, d = (lf["face"], lf["deep"]) if abs(lf["door_yaw"]) == 90 else (lf["deep"], lf["face"])
            out.append((lf["id"], rect_poly(lf["c"], 0, w, d)))
    if level == "L1":
        for rz in L.risers:
            out.append((f"Riser well T0{rz['compound']}", grow(box_poly(rz["well"]), L.WT)))
        if L.pit is not None:
            out.append(("pit", L.pit["outer"]))
    elif L.hub is not None:
        out.append(("hub", L.hub["outer"]))
    for kind, boxes in (("pad", O["pads"]), ("footing", O["footings"])):
        for b in boxes:
            if b["z0"] < zt and b["z1"] > zb:
                out.append((f"{kind} {b['id']}", box_poly(b)))
    for name, poly in O["foot_zones"]:
        out.append((name, poly))
    return [(n, Block(p)) for n, p in out if n not in skip]


class Block(list):
    """A block's polygon with its bounding box worked out once (clear() tests boxes first)."""

    def __init__(self, poly):
        super().__init__(poly)
        self.bbox = _bbox(poly)


def _bbox(poly):
    return (min(q[0] for q in poly), min(q[1] for q in poly), max(q[0] for q in poly), max(q[1] for q in poly))


def clear(poly, blks):
    """The names of the blocks poly overlaps (empty when it is clear); bounding boxes first, the oriented test after."""
    a = _bbox(poly)
    out = []
    for n, q in blks:
        b = q.bbox if isinstance(q, Block) else _bbox(q)
        if a[0] >= b[2] or b[0] >= a[2] or a[1] >= b[3] or b[1] >= a[3]:
            continue
        if sat_depth(poly, q) > 1e-3:
            out.append(n)
    return out


def inside(poly, outer):
    """Whether every point of poly lies inside the simple polygon outer (convex or not) and no edges cross."""
    return all(point_in(outer, q) for q in poly) and not _edges_cross(poly, outer)


def l12_reserve(L):
    """The L1<->L2 switchbacks' envelopes (seoul_below_routes.l12_stairs places them after the dock), so the searches
    keep off them now: (name, poly) as blocks gives."""
    H = L.H
    n = math.ceil((H["L1"] - H["L2"]) / STAIR_RISER - 1e-9)
    run1 = (n - n // 2 - 1) * STAIR_TREAD
    out = []
    for key, (side, s0) in L12_STAIRS.items():
        g = L.gallery[key]
        t_in = g["width"] / 2 + L.WT
        t_out = t_in + 2 * PRIMARY + L.RWT
        out.append((f"Stair L1-L2 {key}", Block(frame_rect(g, s0 - L.RWT, s0 + 2 * PRIMARY + run1 + L.RWT,
                                                           side * (t_in - L.RWT), side * (t_out + L.RWT)))))
    return out


def l2_reserve(L):
    """The L2 plant rooms' envelopes (seoul_below_layout.level2 places them after the dock, on the galleries' axes
    from the hub), so the goods lift's L2 passage keeps off them now: (name, poly) as blocks gives."""
    out = []
    t_face = L.GW / 2 + L.WT
    for name, kind, key, side, s0, length, depth in PLANT_L2:
        g = L.gallery[key]
        out.append((name, Block(frame_rect(g, s0 - L.RWT, s0 + length + L.RWT, side * t_face,
                                           side * (t_face + depth + L.RWT)))))
    return out
