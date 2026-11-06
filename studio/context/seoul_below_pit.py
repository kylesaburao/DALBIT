#!/usr/bin/env python3
"""The stage pit and the hub below the Seoul 2100 stadium (brief 42 answers 8, 43 and 45; builder s5's contract): the
Pit record (the stage pit's 60-gon retaining wall, its gallery openings, its floor round the stage spiral's core, the core, and a
threshold wedge at each gallery entry where the pit's floor stands over the gallery's), and the Hub record (the round
L2 hall under the pit, Pit-shaped: its wall, its floor round the Hub sump, the sump itself and its roof). Python 3,
stdlib only; not run by Rojo (.py). Called by seoul_below.py as `build(ctx, layout, w, kit)`; the ring geometry, the
stairs' part emitter and the house values are seoul_below_stair's (ring, _Emit, _house), every helper the kit's.

Reading a Pit-shaped record (contract "Layout records"): a ring wall t thick between two regular n-gons inscribed in
r - t/2 and r + t/2 (vertices on the radius, one at vertex_yaw), finished floor z0 to z1; each facet a box on the inner
chord with right-triangle wedges closing the outer corner at each vertex. Each opening {yaw, width, height, to,
offset, portal} is cut where the wall's centre line lies within width / 2 of the line at yaw offset (default 0)
to its left of the centre, from z0 to z0 + height; the wall over it is its lintel; an exit sign over it when the
lintel has room. The opening is the ring's: with a portal {reach, half, z0, z1} (the corridor meeting it starts,
open, on the line `reach` out along yaw, its walls' outer faces `half` either side of its axis, its slab's underside
z0 and roof's top z1), the ring squares the opening off to that line: between its outer face and the line, across
the corridor's walls a cheek from z0 to z1, across its clear width the floor (slab and finish to the ring's floor)
and the lintel (over the opening to z1), as boxes and right wedges, so the corridor's layers stop flush on it.
- The pit (model StagePit): the wall to z1 (s2's slab); the floor (a FINISH_T BlackStone finish over a LANDING_SLAB
  slab, in strips inside the outer face, so the thresholds run through) cut round every stair core inside the pit;
  each such core (seoul_below_stair.pit_cores) stands in its hole, one solid block of the walls' finish from the
  slab's underside to its stair's head, the wall its stair's flights run along;
  at each opening whose `to` is a Corridor record with a lower floor, a threshold wedge on that floor from the wall's
  outer face (the portal's line when it has one), the opening's width, rising the step over THRESHOLD_RUN times its
  height.
- The hub (model Hub): z1 is its roof's top: the wall stops under the roof, a LANDING_SLAB slab with the ceiling's
  FINISH_T lining under it spans the ring, the slab's strips running the pit floor's way, so the two slabs' strips never
  cross, one over the other; the floor is cut
  round each Drainage sump inside the ring, and each such sump is built: its bottom slab, CORE_WALL walls up to the
  floor's finish and a Grate cover flush with the floor.
Lights: a HwaWalkDown wash under the wall's head on every PIT_WASH_EVERY-th whole facet.

The suite: python3 studio/context/tests/seoul_below_stair_test.py
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from seoul_below_corridor import right_wedge  # noqa: E402 (a plan right triangle as a WedgePart)
from seoul_below_stair import EPS, LIGHT_DOWN, RISER_TOL, _Emit, _house, _warn, pit_cores, ring  # noqa: E402

PIT_MODEL = "StagePit"
HUB_MODEL = "Hub"
ROLE_PIT = "pit"       # the stage pit's: house.basement.pit.<nnn>
ROLE_HUB = "hub"       # the hub's: house.basement.hub.<nnn>
COMP_CORE = "core"     # a stair core's block (seoul_below_fitchecks.coplanar_core)
PIT_WASH_EVERY = 6     # why: one wash per 36 degrees of the 60-gon, the stage's ten stations
THRESHOLD_RUN = 12     # why: a threshold rises 1 in 12, the gentlest step-free ramp, so a trolley rolls over it
# The layout's keys (the contract's step A tables) this module reads.
PIT, HUB, CORRIDORS, DRAINAGE, SUMPS = "Pit", "Hub", "Corridors", "Drainage", "Sumps"


# ---------------------------------------------------------------- the ring (pure geometry, then parts)


def _lateral(pit, op, x, y):
    """A point's (lateral, forward) distance from an opening's centre line (its radial line moved offset to the
    left)."""
    a = math.radians(op["yaw"])
    dx, dy = x - pit["cx"], y - pit["cy"]
    return (-dx * math.sin(a) + dy * math.cos(a) - op.get("offset", 0.0), dx * math.cos(a) + dy * math.sin(a))


def facet_cuts(pit, rg, i):
    """The openings crossing facet i: [(u0, u1, top)] in the facet frame (u along the inner chord from its middle),
    where the wall's centre line lies within each opening's half width."""
    p0, p1 = rg["inner"][i], rg["inner"][(i + 1) % rg["n"]]
    mx, my = (p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2
    nrm = math.radians(rg["normals"][i])
    nx, ny = math.cos(nrm), math.sin(nrm)
    ux, uy = -ny, nx
    cx, cy = mx + nx * rg["d"] / 2, my + ny * rg["d"] / 2  # the centre line's middle
    out = []
    for op in pit.get("openings", []):
        l0, fwd = _lateral(pit, op, cx, cy)
        if fwd <= 0:
            continue
        a = math.radians(op["yaw"])
        dl = -ux * math.sin(a) + uy * math.cos(a)  # lateral change per u
        if abs(dl) <= EPS:
            if abs(l0) < op["width"] / 2:
                out.append((-rg["c"] / 2, rg["c"] / 2, pit["z0"] + op["height"]))
            continue
        ua, ub = sorted(((-op["width"] / 2 - l0) / dl, (op["width"] / 2 - l0) / dl))
        ua, ub = max(ua, -rg["c"] / 2), min(ub, rg["c"] / 2)
        if ub > ua:
            out.append((ua, ub, pit["z0"] + op["height"]))
    return out


def vertex_low(pit, rg, i):
    """The lowest wall height at vertex i's outer corner: z0, or an opening's top when the corner is in it."""
    vin, vout = rg["inner"][i], rg["outer"][i]
    x, y = (vin[0] + vout[0]) / 2, (vin[1] + vout[1]) / 2
    low = pit["z0"]
    for op in pit.get("openings", []):
        lat, fwd = _lateral(pit, op, x, y)
        if fwd > 0 and abs(lat) < op["width"] / 2:
            low = max(low, pit["z0"] + op["height"])
    return low


def floor_strips(pit, rg, holes, frame_yaw, max_strip):
    """The pit floor's strips: [(u0, v0, u1, v1)] in the frame at the pit's centre turned frame_yaw, covering the inner
    polygon, each inside the outer one, none crossing a hole (rects (u0, v0, u1, v1) in that frame)."""
    c, s = math.cos(math.radians(frame_yaw)), math.sin(math.radians(frame_yaw))

    def loc(p):
        dx, dy = p[0] - pit["cx"], p[1] - pit["cy"]
        return (dx * c + dy * s, -dx * s + dy * c)

    pin, pout = [loc(p) for p in rg["inner"]], [loc(p) for p in rg["outer"]]
    vlo, vhi = min(p[1] for p in pin), max(p[1] for p in pin)
    breaks = sorted({h[1] for h in holes} | {h[3] for h in holes})

    def span(poly, v):
        xs = []
        for (a, b) in zip(poly, poly[1:] + poly[:1]):
            if (a[1] - v) * (b[1] - v) <= 0 and abs(b[1] - a[1]) > EPS:
                xs.append(a[0] + (v - a[1]) * (b[0] - a[0]) / (b[1] - a[1]))
        return (min(xs), max(xs)) if xs else None

    def reach(va, vb):
        vs = [va, vb] + [p[1] for p in pin if va < p[1] < vb]
        sp = [span(pin, v) for v in vs]
        sp = [q for q in sp if q is not None]
        return min(q[0] for q in sp), max(q[1] for q in sp)

    def inside_out(u, v):
        for (a, b) in zip(pout, pout[1:] + pout[:1]):
            if (b[0] - a[0]) * (v - a[1]) - (b[1] - a[1]) * (u - a[0]) < -EPS:
                return False
        return True

    def fits(va, vb):
        u0, u1 = reach(va, vb)
        return all(inside_out(u, v) for u in (u0, u1) for v in (va, vb))

    out, v = [], vlo
    while v < vhi - EPS:
        cap = min(vhi, v + max_strip)
        nxt = [b for b in breaks if b > v + EPS]
        if nxt:
            cap = min(cap, nxt[0])
        if fits(v, cap):
            h = cap - v
        else:
            lo, hi = 0.0, cap - v
            for _ in range(40):
                mid = (lo + hi) / 2
                lo, hi = (mid, hi) if fits(v, v + mid) else (lo, mid)
            h = lo
            if h <= EPS:
                raise ValueError("seoul_below_pit: the floor can't be stripped at v %.3f" % v)
        vb = v + h
        u0, u1 = reach(v, vb)
        pieces = [(u0, u1)]
        for hu0, hv0, hu1, hv1 in holes:
            if hv0 - EPS <= v and vb <= hv1 + EPS:
                cut = []
                for a, b in pieces:
                    if hu1 <= a or hu0 >= b:
                        cut.append((a, b))
                        continue
                    if hu0 > a:
                        cut.append((a, hu0))
                    if hu1 < b:
                        cut.append((hu1, b))
                pieces = cut
        out += [(a, v, b, vb) for a, b in pieces if b - a > EPS]
        v = vb
    return out


def _ring_room(w, kit, H, pit, holes, counter, name, role, z1):
    """A Pit-shaped record into its own model `name`: the ring wall from its floor to z1, its signs, its floor cut
    round each hole (a core or a sump: {cx, cy, yaw, w, d}) and its interior zone. Returns (em, rg, lights)."""
    model = w.model(name)
    em = _Emit(w, kit, role, counter, model, name)
    rg = ring(pit)
    S, FIN = kit.FLAG_STRUCT, kit.FIN
    z0 = pit["z0"]
    lights = 0
    origin = kit.Frame(0.0, 0.0, 0.0, 0.0)  # plan studs as they are
    for i in range(rg["n"]):
        p0, p1 = rg["inner"][i], rg["inner"][(i + 1) % rg["n"]]
        f = kit.Frame((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2, 0.0, rg["normals"][i] + 90.0)
        # in f, u runs p0 -> p1 along the inner chord and +v points into the pit: the wall is v -d..0
        cuts = facet_cuts(pit, rg, i)
        edges_u = sorted({-rg["c"] / 2, rg["c"] / 2} | {x for c in cuts for x in c[:2]})
        whole = True
        for ua, ub in zip(edges_u, edges_u[1:]):
            mid = (ua + ub) / 2
            low = max([z0] + [c[2] for c in cuts if c[0] - EPS <= mid <= c[1] + EPS])
            whole = whole and low == z0
            if low < z1 - EPS:
                em.box(f, mid, -rg["d"] / 2, low, ub - ua, rg["d"], z1 - low, FIN["wall"], "wall", S)
        low = vertex_low(pit, rg, i)
        if low < z1 - EPS:
            _kites(em, rg, i, low, z1, origin, FIN, S)
        if whole and i % PIT_WASH_EVERY == 0:
            gw, ring_w = H["GLOW_W"], H["DOWNLIGHT_RING"]
            vg = H["COPLANAR_SET"] + gw / 2 + ring_w
            kit.glow_line(w, f, -rg["c"] / 2 + ring_w, vg, rg["c"] / 2 - ring_w, vg, z1, model=model,
                          light_kind=LIGHT_DOWN)
            lights += 1
    _pit_signs(em, kit, H, pit, rg, z1)
    _pit_floor(em, kit, H, pit, rg, holes)
    pf = kit.Frame(pit["cx"], pit["cy"], 0.0, 0.0)
    ri = rg["ri"]
    kit.interior_zone(w, pf, -ri, -ri, ri, ri, z0, z1, model=model)
    return em, rg, lights


def _kites(em, rg, i, z_lo, z_hi, origin, FIN, S):
    """The outer corner at vertex i between facet i - 1's and facet i's boxes: two right-triangle wedges, each pitched
    upright (its own x vertical), from z_lo to z_hi."""
    n = rg["n"]
    vin, vout = rg["inner"][i], rg["outer"][i]
    cx, cy = (vin[0] + vout[0]) / 2, (vin[1] + vout[1]) / 2
    h, d, e = z_hi - z_lo, rg["d"], rg["e"]
    a_prev, a_this = rg["normals"][(i - 1) % n], rg["normals"][i]
    em.wedge(origin, cx, cy, z_lo + h / 2 - d / 2, h, e, d, FIN["wall"], "wall", S, yaw=a_prev, pitch=90.0)
    em.wedge(origin, cx, cy, z_lo + h / 2 - e / 2, h, d, e, FIN["wall"], "wall", S, yaw=a_this + 90.0, pitch=90.0)


def _pit_signs(em, kit, H, pit, rg, z1):
    """An exit sign over each opening on the wall's inner face, when the lintel has room for it."""
    step = 360.0 / rg["n"]
    for op in pit.get("openings", []):
        i = int(math.floor(((op["yaw"] - pit["vertex_yaw"]) % 360.0) / step)) % rg["n"]
        p0, p1 = rg["inner"][i], rg["inner"][(i + 1) % rg["n"]]
        f = kit.Frame((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2, 0.0, rg["normals"][i] + 90.0)
        top = pit["z0"] + op["height"] + H["SIGN_OVER_HEAD"]
        zc = top + 1.5 * H["EXIT_SIGN_H"]
        if zc + H["EXIT_SIGN_H"] / 2 > z1:
            _warn("pit opening at yaw %s: no lintel room for its exit sign" % op["yaw"])
            continue
        u = rg["ri"] * math.cos(rg["half"]) * math.tan(math.radians(op["yaw"] - rg["normals"][i]))
        kit.sign(em.w, f, u, 0.0, zc, 90.0, kit.EXIT_KO, kit.EXIT_EN, model=em.model, style=kit.STYLE_EXIT,
                 off=H["COPLANAR_SET"])


def _pit_floor(em, kit, H, pit, rg, cores):
    """The floor: strips of BlackStone finish on a slab, cut round each hole (a core or a sump) inside the ring."""
    yaw, holes = _holes(pit, cores)
    strips = floor_strips(pit, rg, holes, yaw, H["LOWER_TILE"] / 2)
    pf = kit.Frame(pit["cx"], pit["cy"], 0.0, yaw)
    ft, slab = H["FINISH_T"], H["LANDING_SLAB"]
    for u0, v0, u1, v1 in strips:
        um, vm = (u0 + u1) / 2, (v0 + v1) / 2
        em.box(pf, um, vm, pit["z0"] - ft, u1 - u0, v1 - v0, ft, kit.FIN["floor"], "floor", kit.FLAG_STRUCT)
        em.box(pf, um, vm, pit["z0"] - ft - slab, u1 - u0, v1 - v0, slab, kit.FIN["slab"], "slab", kit.FLAG_STRUCT)


# ---------------------------------------------------------------- thresholds, the sump and the roof


def outer_reach(pit, rg, yaw):
    """The distance from the ring's centre to its outer face along the plan yaw (the facet the radial line meets)."""
    step = 360.0 / rg["n"]
    off = ((yaw - rg["normals"][0]) + step / 2) % step - step / 2  # from the nearest facet's normal
    return rg["ro"] * math.cos(rg["half"]) / math.cos(math.radians(off))


def _thresholds(em, kit, pit, rg, corridors):
    """A wedge at each opening onto a lower corridor floor: from the outer face out, rising to the ring's floor."""
    for op in pit.get("openings", []):
        cor = corridors.get(op.get("to"))
        if cor is None:
            _warn("%s opening at yaw %s: no Corridor record %r for its threshold" % (em.placement, op["yaw"],
                                                                                     op.get("to")))
            continue
        step = pit["z0"] - cor["z"]
        if step <= RISER_TOL:
            continue
        run = THRESHOLD_RUN * step
        f = kit.Frame(pit["cx"], pit["cy"], 0.0, op["yaw"] - 90.0)  # its v runs out along the opening's radial line
        portal = op.get("portal")
        start = outer_reach(pit, rg, op["yaw"]) if portal is None else portal["reach"]
        em.wedge(f, -op.get("offset", 0.0), start + run / 2, cor["z"], op["width"], run, step, kit.FIN["floor"],
                 "threshold", kit.FLAG_STRUCT)


def _front(pts, x):
    """The outer polygon's farthest forward reach at lateral x (pts as (lateral, forward) round the polygon)."""
    best = None
    for (la, fa), (lb, fb) in zip(pts, pts[1:] + pts[:1]):
        if min(la, lb) - EPS <= x <= max(la, lb) + EPS and abs(lb - la) > EPS:
            f = fa + (fb - fa) * (x - la) / (lb - la)
            best = f if best is None else max(best, f)
    return best


def _portals(em, kit, H, pit, rg):
    """Each opening's portal (module docstring): the fill between the ring's outer face and the portal's line, in
    lateral strips broken at the outer polygon's vertices, the opening's jambs and the corridor's wall faces; each
    strip a box from its farther reach out to the line and a right wedge filling the facet's slant behind it."""
    S, FIN = kit.FLAG_STRUCT, kit.FIN
    for op in pit.get("openings", []):
        pt = op.get("portal")
        if pt is None:
            continue
        a = math.radians(op["yaw"])
        fwd, lat = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
        off = op.get("offset", 0.0)

        def plan(f, x):
            return (pit["cx"] + fwd[0] * f + lat[0] * (x + off), pit["cy"] + fwd[1] * f + lat[1] * (x + off))

        pts = [_lateral(pit, op, *q) for q in rg["outer"]]   # (lateral, forward) round the outer polygon
        half, jamb, reach = pt["half"], op["width"] / 2, pt["reach"]
        xs = sorted({-half, -jamb, jamb, half} | {lt for lt, fw in pts if -half < lt < half and fw > 0})
        ft, top = H["FINISH_T"], pit["z0"] + op["height"]
        for x0, x1 in zip(xs, xs[1:]):
            f0, f1 = _front(pts, x0), _front(pts, x1)
            if f0 is None or f1 is None or x1 - x0 <= EPS:
                continue
            mid = (x0 + x1) / 2
            if abs(mid) < jamb:   # the opening: its floor up to the ring's, its lintel over it
                layers = [(pt["z0"], pit["z0"] - ft, FIN["slab"], "portal_slab"),
                          (pit["z0"] - ft, pit["z0"], FIN["floor"], "portal_floor"),
                          (top, pt["z1"], FIN["wall"], "portal_lintel")]
            else:                 # a cheek across the corridor's wall
                layers = [(pt["z0"], pt["z1"], FIN["wall"], "portal_cheek")]
            far, near_x = max(f0, f1), (x0 if f0 < f1 else x1)
            for z0, z1, fin, comp in layers:
                if z1 - z0 <= EPS:
                    continue
                if reach - far > EPS:
                    c0, c1 = plan(far, x0), plan(reach, x1)
                    em.box(kit.Frame(0.0, 0.0, 0.0, 0.0), (c0[0] + c1[0]) / 2, (c0[1] + c1[1]) / 2, z0, reach - far,
                           x1 - x0, z1 - z0, fin, comp, S, yaw=op["yaw"])
                if abs(f1 - f0) > EPS:
                    far_x = x1 if near_x == x0 else x0
                    right_wedge(em.w, plan(far, near_x), plan(min(f0, f1), near_x), plan(far, far_x), z0, z1,
                                finish=fin, meta=em.meta(comp), flags=S, model=em.model)


def _sump(em, kit, H, sump, floor_z):
    """A sump in the floor's hole: its bottom slab, walls up to the floor's finish, a Grate cover flush with it."""
    f = kit.Frame(sump["cx"], sump["cy"], 0.0, sump["yaw"])
    S, FIN = kit.FLAG_STRUCT, kit.FIN
    hw, hd, t = sump["w"] / 2, sump["d"] / 2, H["CORE_WALL"]
    z0, top, slab = sump["z0"], floor_z - H["FINISH_T"], H["LANDING_SLAB"]
    if top - z0 <= slab or min(hw, hd) <= t:
        raise ValueError("seoul_below_pit: sump %s is too small for its slab and walls" % sump.get("name"))
    em.box(f, 0.0, 0.0, z0, 2 * hw, 2 * hd, slab, FIN["slab"], "sump", S)
    for sv in (-1, 1):  # the v walls full length, the u walls between them
        em.box(f, 0.0, sv * (hd - t / 2), z0 + slab, 2 * hw, t, top - z0 - slab, FIN["wall"], "sump", S)
    for su in (-1, 1):
        em.box(f, su * (hw - t / 2), 0.0, z0 + slab, t, 2 * hd - 2 * t, top - z0 - slab, FIN["wall"], "sump", S)
    em.box(f, 0.0, 0.0, top, 2 * hw, 2 * hd, H["FINISH_T"], FIN["grate"], "sump_cover", S)


def _holes(rec, cores):
    """Cores {cx, cy, yaw, w, d} square to each other as rects (u0, v0, u1, v1) in the frame at the ring's centre
    turned to the first one's yaw; (that yaw, the rects)."""
    yaw = cores[0]["yaw"] if cores else 0.0
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    holes = []
    for core in cores:
        if abs(((core["yaw"] - yaw) + 45.0) % 90.0 - 45.0) > RISER_TOL:
            raise ValueError("seoul_below_pit: %s's holes aren't square to each other" % rec.get("name", "a ring"))
        dx, dy = core["cx"] - rec["cx"], core["cy"] - rec["cy"]
        cu, cv = dx * c + dy * s, -dx * s + dy * c
        turned = abs(((core["yaw"] - yaw) % 180.0) - 90.0) < RISER_TOL
        hw, hd = (core["d"], core["w"]) if turned else (core["w"], core["d"])
        holes.append((cu - hw / 2, cv - hd / 2, cu + hw / 2, cv + hd / 2))
    return yaw, holes


def _roof(em, kit, H, rec, rg, wall_top, slab_yaw):
    """The roof over the ring: its ceiling lining from wall_top and a LANDING_SLAB slab over it to the record's z1, the
    slab's strips turned slab_yaw (the frame of the floor over it)."""
    ft, slab = H["FINISH_T"], H["LANDING_SLAB"]
    for z, t, fin, comp, yaw in ((wall_top, ft, kit.FIN["ceiling"], "ceiling", 0.0),
                                 (wall_top + ft, slab, kit.FIN["slab"], "slab", slab_yaw)):
        pf = kit.Frame(rec["cx"], rec["cy"], 0.0, yaw)
        for u0, v0, u1, v1 in floor_strips(rec, rg, [], yaw, H["LOWER_TILE"] / 2):
            em.box(pf, (u0 + u1) / 2, (v0 + v1) / 2, z, u1 - u0, v1 - v0, t, fin, comp, kit.FLAG_STRUCT)


def _core_block(em, kit, H, pit, core):
    """A stair core (pit_cores' record) in the pit floor's hole: a solid block to its stair's head."""
    z0 = pit["z0"] - H["FINISH_T"] - H["LANDING_SLAB"]
    f = kit.Frame(core["cx"], core["cy"], 0.0, core["yaw"])
    em.box(f, 0.0, 0.0, z0, core["w"], core["d"], core["top"] - z0, kit.FIN["wall"], COMP_CORE, kit.FLAG_STRUCT)


def _inside(rec, rg, p):
    return math.hypot(p["cx"] - rec["cx"], p["cy"] - rec["cy"]) < rg["ri"] * math.cos(rg["half"])


# ---------------------------------------------------------------- entry


def build(ctx, layout, w, kit):
    """The Pit record (StagePit, with its thresholds) and the Hub record (Hub, with its sumps and roof) into w."""
    del ctx  # the records carry every position
    H = _house(kit)
    counter = {}
    corridors = {c["name"]: c for c in layout.get(CORRIDORS, [])}
    pit = layout.get(PIT)
    pit_yaw = 0.0   # the pit floor's strip frame, the hub roof's under it
    if pit is not None:
        cores = pit_cores(layout)
        pit_yaw = _holes(pit, cores)[0]
        em, rg, _ = _ring_room(w, kit, H, pit, cores, counter, PIT_MODEL, ROLE_PIT, pit["z1"])
        for core in cores:
            _core_block(em, kit, H, pit, core)
        _thresholds(em, kit, pit, rg, corridors)
        _portals(em, kit, H, pit, rg)
    hub = layout.get(HUB)
    if hub is not None:
        rg = ring(hub)
        sumps = [s for s in (layout.get(DRAINAGE) or {}).get(SUMPS, []) if _inside(hub, rg, s)]
        wall_top = hub["z1"] - H["LANDING_SLAB"] - H["FINISH_T"]
        em, rg, _ = _ring_room(w, kit, H, hub, sumps, counter, HUB_MODEL, ROLE_HUB, wall_top)
        _roof(em, kit, H, hub, rg, wall_top, pit_yaw)
        for s in sumps:
            _sump(em, kit, H, s, hub["z0"])
        _thresholds(em, kit, hub, rg, corridors)
        _portals(em, kit, H, hub, rg)
