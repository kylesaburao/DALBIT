#!/usr/bin/env python3
"""s5's heads in the towers' podium galleries (brief 42, s4): the back-of-house stairs and service lifts that come up
through each gallery's floor, and the gallery's side of them. seoul_towers.add_gallery calls it; pure geometry over
s1's row writer and seoul_towers_rows, values passed in.

The heads (seoul-s5 89467ae6, SeoulPlan.Below.Heads: the ones in the podium galleries, plan studs, z 0 the street).
The core runs Below after Towers, so this section can't read them from ctx.section("Below"); they are quoted here,
and check_quoted (seoul_towers_test) compares them with s5's table when Below's is present.
- Podium stair <L>: the switchback's slab opening, aligned with the gallery; s5's well walls (S5_WALL_T) stand round
  it up to the floor's top. Its top flight (S5_FLIGHT_W wide, beside the gallery wall) arrives at the opening's edge
  farthest from the drum: that stretch is the arrival, open; the other open sides get the house guard (the Sky
  Garden's: stone shoe, glass on its centre line, brass top rail, GUARD_H over the floor) standing on the well's wall,
  and the arrival a P:Brass landing trim on the gallery floor along it. The side against the gallery's glass wall
  needs none (the glass stands on the well's wall there).
- Service lift <L> shaft: its enclosure (s5's walls included, up about 14 over the floor) stands on the floor's cut
  edge; nothing of the gallery's inside it. Beside A it lies inside the gallery; beside B and C it is turned with the
  plan's axes and crosses the gallery's side wall, which stops round it (as round a jamb).
- Service lift <L> landing: in front of the lift door, on the gallery floor, kept clear.

API
    HEADS: {letter: {stair, shaft, landing: plan polygons}}; S5_WALL_T, S5_FLIGHT_W
    heads_uv(frame, letter, half) -> {stair: uv rect (u0, u1, v0, v1), cut: the stair's floor cut (grown by
        S5_WALL_T), shaft, landing: uv polygons, side: the stair's wall side (+1 or -1)}
    slab_minus(rows, frame, u0, u1, v0, v1, z0, z1, holes, **kw) -> parts: the slab u0..u1 x v0..v1 less the convex
        uv polygons `holes`, as boxes and right-angle wedges (per strip between the holes' vertices, each free run's
        box and a wedge on each slanted side)
    stair_guard(rows, frame, h, z, spec, kw) -> parts: the guard runs and the landing trim of one stair (spec: widths
        shoe, glass, rail; heights shoe_h, rail_h, guard_h; trim_w, trim_t; set; wall_face (|v| of the wall's
        inner face); finishes stone, fin_glass, brass; part names n_shoe, n_guard, n_rail, n_trim)
    band_rects(polys, v0, v1, grow) -> [(u0, u1, v0, v1)]: each polygon's u-extent within the band v0..v1, grown
    rect_poly((u0, u1, v0, v1)) -> the rectangle's four corners
    route(u0, u1, step, wall_face, blocks) -> (least, at): the widest free v run at each u (sampled every step), the
        least of them and where; blocks: uv polygons a walker can't cross
    prisms(frame, h, floor, ceiling, bottom) -> [(name, plan polygon, z0, z1)]: the spaces no gallery part enters
    check_gallery(frame, key, h, parts, corners, floor_parts, region, spaces, route_args, need) -> (passed,
        message): route_args route's, need the width the route keeps
    overlap(p, q, tol) -> bool: two convex plan polygons overlap by more than tol (separating axes)
    hull(points) -> the convex hull (counter-clockwise) of plan points
The suite: python3 studio/context/tests/seoul_towers_heads_test.py
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towers_rows as TR  # noqa: E402

SNAP = 1e-3            # studs: points closer than the tables' three places are one
AREA_TOL = 1e-2        # square studs: the floor parts' area against the region less the cuts (float sums)
ROUTE_STEP = 0.5       # studs: the route check's sampling along the gallery (README section 4's walk grid)
S5_WALL_T = 2          # s5's WALL_T: its well walls round each stair opening, up to the floor's top
S5_FLIGHT_W = 8        # s5's BOH: the podium stair's flight width, so the top flight's arrival
HEADS = {
    "A": dict(
        stair=((2033.3333, -226.3333), (2062.3333, -226.3333), (2062.3333, -208.3333), (2033.3333, -208.3333)),
        shaft=((2023.3333, -177.4167), (2023.3333, -192.4167), (2043.3333, -192.4167), (2043.3333, -177.4167)),
        landing=((2043.3333, -177.4167), (2043.3333, -192.4167), (2055.3333, -192.4167), (2055.3333, -177.4167))),
    "B": dict(
        stair=((1510.5281, -475.5085), (1496.0281, -500.6233), (1511.6166, -509.6233), (1526.1166, -484.5085)),
        shaft=((1549.0694, -497.7659), (1549.0694, -512.7659), (1569.0694, -512.7659), (1569.0694, -497.7659)),
        landing=((1541.0694, -497.7659), (1541.0694, -512.7659), (1549.0694, -512.7659), (1549.0694, -497.7659))),
    "C": dict(
        stair=((1526.1166, 84.5085), (1511.6166, 109.6233), (1496.0281, 100.6233), (1510.5281, 75.5085)),
        shaft=((1549.0694, 112.7659), (1549.0694, 97.7659), (1569.0694, 97.7659), (1569.0694, 112.7659)),
        landing=((1541.0694, 112.7659), (1541.0694, 97.7659), (1549.0694, 97.7659), (1549.0694, 112.7659))),
}


# ---------------------------------------------------------------------------------------------------- polygons
def hull(points):
    pts = sorted(set((round(p[0], 9), round(p[1], 9)) for p in points))
    if len(pts) <= 2:
        return pts

    def turn(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and turn(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and turn(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def overlap(p, q, tol):
    for poly in (p, q):
        n = len(poly)
        for k in range(n):
            ax, ay = poly[(k + 1) % n][0] - poly[k][0], poly[(k + 1) % n][1] - poly[k][1]
            ln = math.hypot(ax, ay)
            if ln < SNAP:
                continue
            nx, ny = -ay / ln, ax / ln
            pa = [x * nx + y * ny for x, y in p]
            qa = [x * nx + y * ny for x, y in q]
            if min(max(pa), max(qa)) - max(min(pa), min(qa)) <= tol:
                return False
    return True


def _clip(poly, axis, value, keep_above):
    """The polygon's part on one side of the line coordinate[axis] = value."""
    out = []
    n = len(poly)
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        ia, ib = (a[axis] >= value) == keep_above, (b[axis] >= value) == keep_above
        if ia:
            out.append(a)
        if ia != ib and a[axis] != b[axis]:
            t = (value - a[axis]) / (b[axis] - a[axis])
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return out


def clip_rect(poly, u0, u1, v0, v1):
    for axis, value, above in ((0, u0, True), (0, u1, False), (1, v0, True), (1, v1, False)):
        poly = _clip(poly, axis, value, above)
        if len(poly) < 3:
            return []
    return poly


def band_rects(polys, v0, v1, grow):
    out = []
    for poly in polys:
        part = _clip(_clip(list(poly), 1, v0 - grow, True), 1, v1 + grow, False)
        if len(part) >= 3:
            us = [p[0] for p in part]
            out.append((min(us) - grow, max(us) + grow, v0, v1))
    return out


def _section(poly, u):
    """The polygon's v interval at u (a convex polygon), or None."""
    vs = []
    n = len(poly)
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        if (a[0] - u) * (b[0] - u) <= 0 and a[0] != b[0]:
            vs.append(a[1] + (b[1] - a[1]) * (u - a[0]) / (b[0] - a[0]))
        elif a[0] == u:
            vs.append(a[1])
    return (min(vs), max(vs)) if vs else None


# ---------------------------------------------------------------------------------------------------- the heads
def heads_uv(frame, letter, half):
    h = HEADS[letter]
    stair = [frame.uv(p) for p in h["stair"]]
    us, vs = [p[0] for p in stair], [p[1] for p in stair]
    rect = (min(us), max(us), min(vs), max(vs))
    if any(min(abs(p[0] - rect[0]), abs(p[0] - rect[1])) > SNAP or min(abs(p[1] - rect[2]), abs(p[1] - rect[3])) > SNAP
           for p in stair):
        raise ValueError(f"seoul_towers_heads: podium stair {letter} isn't aligned with its gallery")
    g = S5_WALL_T
    cut = (rect[0] - g, rect[1] + g, rect[2] - g, rect[3] + g)
    side = 1 if abs(rect[3] - half) < abs(rect[2] + half) else -1
    return dict(stair=rect, cut=cut, side=side, shaft=[frame.uv(p) for p in h["shaft"]],
                landing=[frame.uv(p) for p in h["landing"]])


def rect_poly(r):
    return [(r[0], r[2]), (r[1], r[2]), (r[1], r[3]), (r[0], r[3])]


# ---------------------------------------------------------------------------------------------------- the slab
def slab_minus(rows, frame, u0, u1, v0, v1, z0, z1, holes, **kw):
    clipped = [c for c in (clip_rect(list(h), u0, u1, v0, v1) for h in holes) if len(c) >= 3]
    breaks = sorted({u0, u1} | {p[0] for c in clipped for p in c if u0 + SNAP < p[0] < u1 - SNAP})
    zm, count = (z0 + z1) / 2, 0
    for a, b in zip(breaks, breaks[1:]):
        if b - a <= SNAP:
            continue
        mid = (a + b) / 2
        active = sorted((c for c in clipped if _section(c, mid) is not None), key=lambda c: _section(c, mid)[0])
        edges = [(v0, v0)]
        for c in active:
            edges += [_end(c, a, b, 0), _end(c, a, b, 1)]
        edges.append((v1, v1))
        for lo, hi in zip(edges[0::2], edges[1::2]):
            count += _trapezoid(rows, frame, a, b, lo, hi, z0, z1, zm, kw)
    return count


def _end(poly, a, b, which):
    """The polygon's lower (which 0) or upper (1) v bound at u = a and u = b, inside the strip a..b."""
    out = []
    for u in (a, b):
        s = _section(poly, u)
        if s is None:
            s = _section(poly, (a + b) / 2)
        out.append(s[which])
    return tuple(out)


def _trapezoid(rows, frame, a, b, lo, hi, z0, z1, zm, kw):
    """The free strip a..b between the lines lo (v at a, at b) and hi: a box over the part both ends share, a wedge
    on each slanted side (a triangle alone where the box is empty against a flat side)."""
    l_top, h_bot = max(lo), min(hi)
    if max(hi[0] - lo[0], hi[1] - lo[1]) <= SNAP:
        return 0
    count = 0
    if h_bot - l_top > SNAP:
        frame.box(rows, a, b, l_top, h_bot, z0, z1, **kw)
        count += 1
    elif abs(lo[0] - lo[1]) > SNAP and abs(hi[0] - hi[1]) > SNAP:
        raise ValueError("seoul_towers_heads.slab_minus: a free strip narrows to nothing between two slanted sides")
    for line, inner in ((lo, l_top), (hi, h_bot)):
        if abs(line[0] - line[1]) > SNAP:
            far_u, near_u = (a, b) if abs(line[0] - inner) > abs(line[1] - inner) else (b, a)
            far_v = line[0] if far_u == a else line[1]
            corner, p_a, p_b = ((*frame.plan(u, v), zm) for u, v in ((far_u, inner), (far_u, far_v), (near_u, inner)))
            TR.right_triangle(rows, corner, p_a, p_b, z1 - z0, **kw)
            count += 1
    return count


# ---------------------------------------------------------------------------------------------------- the guard
def stair_guard(rows, frame, h, z, spec, kw):
    """The guard round a stair's open sides on its well's wall, and the arrival's landing trim (module docstring)."""
    u0, u1, v0, v1 = h["stair"]
    side = h["side"]
    ring = S5_WALL_T / 2
    inner_v = v0 - ring if side > 0 else v1 + ring          # the well's side toward the gallery's middle
    wall_v = side * (spec["wall_face"] - spec["set"])       # the glass wall's inner face, a step off
    arrival_v = (v1 if side > 0 else v0) - side * S5_FLIGHT_W   # the arrival flight's inner edge at the far end
    ua, ub = u0 - ring, u1 + ring
    count = 0
    layers = ((spec["shoe"], z, z + spec["shoe_h"], spec["stone"], spec["n_shoe"]),
              (spec["glass"], z + spec["shoe_h"], z + spec["guard_h"] - spec["rail_h"], spec["fin_glass"],
               spec["n_guard"]),
              (spec["rail"], z + spec["guard_h"] - spec["rail_h"], z + spec["guard_h"], spec["brass"], spec["n_rail"]))
    for w, za, zb, finish, name in layers:
        # along u on the inner side, corner to corner past both ends; the two ends across, butting into it
        runs = (((ua - w / 2, inner_v), (ub + w / 2, inner_v)),
                ((ua, inner_v + side * w / 2), (ua, wall_v)),
                ((ub, inner_v + side * w / 2), (ub, arrival_v)))
        for (pa, pb) in runs:
            lo_u, hi_u = sorted((pa[0], pb[0]))
            lo_v, hi_v = sorted((pa[1], pb[1]))
            if pa[0] == pb[0]:
                lo_u, hi_u = pa[0] - w / 2, pa[0] + w / 2
            else:
                lo_v, hi_v = pa[1] - w / 2, pa[1] + w / 2
            rows.name(frame.box(rows, lo_u, hi_u, lo_v, hi_v, za, zb, **dict(kw, finish=finish)), name)
            count += 1
    lo_v, hi_v = sorted((arrival_v, (v1 if side > 0 else v0)))
    trim = frame.box(rows, h["cut"][1] + spec["set"], h["cut"][1] + spec["set"] + spec["trim_w"], lo_v, hi_v, z,
                     z + spec["trim_t"], **dict(kw, finish=spec["brass"]))
    rows.name(trim, spec["n_trim"])
    return count + 1


# ---------------------------------------------------------------------------------------------------- the route
def route(u0, u1, step, wall_face, blocks):
    least, at = math.inf, u0
    n = max(1, math.ceil((u1 - u0) / step))
    for i in range(n + 1):
        u = u0 + (u1 - u0) * i / n
        cuts = sorted(s for s in (_section(b, u) for b in blocks) if s is not None)
        best, v = 0.0, -wall_face
        for lo, hi in cuts:
            best = max(best, min(lo, wall_face) - v)
            v = max(v, hi)
        best = max(best, wall_face - v)
        if best < least:
            least, at = best, u
    return least, at


# ---------------------------------------------------------------------------------------------------- the checks
def area(poly):
    n = len(poly)
    return abs(sum(poly[k][0] * poly[(k + 1) % n][1] - poly[(k + 1) % n][0] * poly[k][1] for k in range(n))) / 2


def prisms(frame, h, floor, ceiling, bottom):
    """The spaces no gallery part may enter: (name, plan polygon, z0, z1). Below the floor's top: the stair's cut (its
    well and s5's walls round it) and the shaft; above it: the stair's opening, the shaft and the lift's landing."""
    plan = [frame.plan(*p) for p in rect_poly(h["cut"])]
    out = [("stair cut", plan, bottom, floor),
           ("stair opening", [frame.plan(*p) for p in rect_poly(h["stair"])], floor, ceiling),
           ("shaft", [frame.plan(*p) for p in h["shaft"]], bottom, ceiling),
           ("landing", [frame.plan(*p) for p in h["landing"]], floor, ceiling)]
    return out


def check_gallery(frame, key, h, parts, corners, floor_parts, region, spaces, route_args, need):
    """(passed, message) for one gallery: no part in any of `spaces`, the floor's parts covering `region` (a uv
    polygon) less the holes exactly, and the route's least width."""
    hits = []
    for row in parts:
        cs = corners(row)
        foot = hull([(c[0], c[1]) for c in cs])
        z0, z1 = min(c[2] for c in cs), max(c[2] for c in cs)
        for name, poly, s0, s1 in spaces:
            if z0 < s1 - SNAP and z1 > s0 + SNAP and len(foot) >= 3 and overlap(foot, poly, SNAP):
                hits.append(name)
    got = sum(area(hull([(c[0], c[1]) for c in corners(r)])) for r in floor_parts)
    holes = [rect_poly(h["cut"]), h["shaft"]]
    us, vs = [p[0] for p in region], [p[1] for p in region]
    want = area(region) - sum(area(clip_rect(list(x), min(us), max(us), min(vs), max(vs)) or [(0, 0)] * 3)
                              for x in holes)
    least, at = route(*route_args)
    ok = len(hits) == 0 and abs(got - want) < AREA_TOL and least >= need
    return ok, (f"{key} heads: 0 parts in the stair's cut, its opening, the shaft or the landing ({len(hits)} in: "
                f"{sorted(set(hits))}); floor {got:.2f} of {want:.2f} sq studs (the drum to the tower less the "
                f"cuts); the route at least {least:.2f} wide (at u {at:.1f}; {need} needed)")
