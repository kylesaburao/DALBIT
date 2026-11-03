#!/usr/bin/env python3
"""The stairs and the stage pit below the Seoul 2100 stadium (brief 42 answers 8, 44, 45 and 46; builder s5's
contract): every Stair record (the stage pit's square spiral round the stage lift, the switchbacks, the straight
concourse stairs) and the Pit record (the stage pit's 60-gon retaining wall, its gallery openings and its floor), as
rows in the writer w. Python 3, stdlib only; not run by Rojo (.py). Called by seoul_below.py as
`build(ctx, layout, w, kit)`; every helper and house constant comes through `kit` (seoul_below_kit), so a test may pass
a wrapper.

The house's stair language (studio/build/Build/Stair.luau, Circulation.stair; README sections 5 and 17): board-formed
concrete flights of STAIR_RISER risers on the record's tread, a sloped waist (or solid to the floor where the soffit
would come under a door's height), a warm Glow nosing strip on the top of every riser, glass guards hung outside the
flight on every open edge over a drop with a brass cap rail (CAP_RAIL_W by CAP_RAIL_H) on top, BALUSTRADE_H over the
nosing line, ends cut plumb; a brass wall rail on the walled sides.

Reading a Stair record (contract "Layout records")
- A flight's a and b are its walking line's ends, on the flight's centre line: a is its first riser (the foot), b its
  last (the nosing at the upper floor). risers n rise exactly STAIR_RISER each from z0 to z1 (ValueError otherwise),
  over n - 1 treads of the record's tread |ab| / (n - 1). The flight is width wide, centred on ab.
- A landing is a flat rect (cx, cy, yaw, w, d) at z, LANDING_SLAB thick; a landing at the well's floor is the floor.
- The well (cx, cy, yaw, w, d, z0, z1) is the clear rect inside its walls (CORE_WALL thick, board-formed) from its
  finished floor z0 to z1, the underside of whatever is above. The core (the stage lift's shaft) is another owner's;
  the flights wrap it, and its faces count as walls.
- The foot exit is an opening DOOR_H high, a flight wide, where the first flight's walking line runs back into the
  well wall; the head exit is the same where the last flight's line runs on into the wall, when the stair arrives
  inside the well (z1 + DOOR_H <= well z1). Otherwise the stair arrives through the well's head, the upper floor's
  opening (s2's deck for the spiral, the concourse slab for the concourse stairs): nothing of this module stands
  above the well's z1 but the top treads that reach the upper floor, and no ceiling is built.
- A flight or landing whose soffit would come less than DOOR_H over the floor under it is built solid to the floor
  (as the house's lower flight); over another flight or landing it is a waist or slab with DOOR_H clear, or
  ValueError.
- Open edges: each tread's and landing's edge is walled (the well wall or the core beside it), joined (another tread
  or landing within a riser), or open. An open edge over a drop of more than a riser gets the glass guard.
- Level names come from the lift stops (layout["Lifts"][i]["stops"], {ko, en, z}): a landing at a stop's level is
  signed with it, any other landing with the level the stair climbs to.

Reading the Pit record
- A ring wall t thick between two regular n-gons inscribed in r - t/2 and r + t/2 (s2's convention: vertices on the
  radius, one at vertex_yaw), so its outer face meets s2's slab hole; finished floor z0 to z1; each facet a box on
  the inner chord with right-triangle wedges closing the outer corner at each vertex. Each opening {yaw, width,
  height} is cut where the wall's centre line lies within width / 2 of the radial line at yaw, from z0 to z0 +
  height; the wall over it is its lintel.
- The floor: a FINISH_T BlackStone finish over a LANDING_SLAB slab, in strips inside the outer face (under the wall,
  so the thresholds run through), cut round every Stair core inside the pit. The ring between the spiral's well and
  the pit wall gets nothing else.

Lights: a HwaWalkDown glow line under each flat soffit over a landing, one Led on the middle nosing of each flight,
a HwaWalkDown wash under the pit wall's head on every PIT_WASH_EVERY-th whole facet.
"""
import math
import sys

from seoul_rows import LIGHT_KIT

ROLE_STAIR = "stair"   # the Meta role of the stairs' parts: house.basement.stair.<nnn>
ROLE_PIT = "pit"       # the stage pit's: house.basement.pit.<nnn>
KIND_SPIRAL, KIND_SWITCHBACK, KIND_STRAIGHT = "spiral", "switchback", "straight"
KINDS = (KIND_SPIRAL, KIND_SWITCHBACK, KIND_STRAIGHT)
SURF_FLIGHT, SURF_LANDING, SURF_FLOOR = "flight", "landing", "floor"
EDGE_WALL, EDGE_JOINED, EDGE_GUARD = "wall", "joined", "guard"
END_FOOT, END_HEAD = "foot", "head"
PIT_MODEL = "StagePit"
LIGHT_DOWN = "HwaWalkDown"   # Kit.Light: the walkways' downlight (no shadows)
LIGHT_NOSING = "Led"         # Kit.Light: a small cool strip light
NOSING_FACE = "Left"         # the nosing strip's -x face (built along the flight's u): toward the tread below
# The well's walls are board-formed: the kit's flush courses in alternate tones (README section 7).
WELL_BANDS = True
PIT_WASH_EVERY = 6           # why: one wash per 36 degrees of the 60-gon, the stage's ten stations
RISER_TOL = 1e-3             # why: rows round to 3 decimals (seoul_plan.DIGITS)
EPS = 1e-9

# Every house constant this module reads, through kit.house() (exact Plan / Kit.Detail names).
HOUSE_KEYS = ("DOOR_H", "STAIR_RISER", "STAIR_TREAD", "LANDING_SLAB", "BALUSTRADE_H", "CORE_WALL", "FINISH_T",
              "AVATAR_H", "GLASS_T", "CAP_RAIL_W", "CAP_RAIL_H", "DIFFUSER_T", "GLOW_W", "COPLANAR_SET", "RECESS",
              "FIT_OFF", "MULLION", "SIGN_OVER_HEAD", "EXIT_SIGN_H", "SIGN_LINE", "SIGN_LEADING", "SIGN_MARGIN",
              "DOWNLIGHT_RING", "LOWER_TILE", "HWA_CEILING_CLEAR")


def _house(kit):
    h = kit.house()
    missing = [k for k in HOUSE_KEYS if k not in h]
    if missing:
        raise KeyError("seoul_below_stair: kit.house() lacks %s" % ", ".join(missing))
    return h


def _warn(why):
    print("seoul_below_stair: WARN %s" % why, file=sys.stderr)


# ---------------------------------------------------------------- frames and ids


def _local(f, x, y):
    """A plan point in frame f's (u, v)."""
    c, s = math.cos(math.radians(f.a)), math.sin(math.radians(f.a))
    dx, dy = x - f.cx, y - f.cy
    return (dx * c + dy * s, -dx * s + dy * c)


class _Emit:
    """One model's part emission: every part its own Meta id under the role (the counter lives here, per build)."""

    def __init__(self, w, kit, role, counter, model, placement):
        self.w, self.kit, self.role, self.counter, self.model, self.placement = w, kit, role, counter, model, placement

    def meta(self, component):
        self.counter[self.role] = self.counter.get(self.role, 0) + 1
        return self.kit.meta(self.w, self.role, self.counter[self.role], component, self.placement)

    def box(self, f, u, v, z0, su, sv, sz, finish, component, flags, yaw=0.0, roll=0.0, pitch=0.0):
        return f.box(self.w, u, v, z0, su, sv, sz, finish=finish, model=self.model, flags=flags,
                     meta=self.meta(component), yaw=yaw, roll=roll, pitch=pitch)

    def wedge(self, f, u, v, z0, su, sv, sz, finish, component, flags, yaw=0.0, roll=0.0, pitch=0.0):
        return f.wedge(self.w, u, v, z0, su, sv, sz, finish=finish, model=self.model, flags=flags,
                       meta=self.meta(component), yaw=yaw, roll=roll, pitch=pitch)


def band(em, f, u0, u1, zb0, slope, h, vc, thick, finish, component, flags):
    """A band in the vertical plane v = vc of frame f from u0 to u1 with plumb ends: its bottom line zb0 at u0 rising
    by slope, h tall (vertically), thick across. Level: one box. Sloped: a box square to the slope and a right-angle
    wedge at each end (yaw 90 puts a part's own z along u; roll -a tips it up the slope). Returns the parts."""
    if u1 - u0 <= EPS:
        return []
    if abs(slope) <= EPS:
        return [em.box(f, (u0 + u1) / 2, vc, zb0, u1 - u0, thick, h, finish, component, flags)]
    a = math.atan(slope)
    s, c = math.sin(a), math.cos(a)
    if u1 - u0 <= h * s * c:
        raise ValueError("seoul_below_stair: a sloped %s %.3f long is shorter than its plumb cuts" % (component,
                                                                                                    u1 - u0))
    zb1 = zb0 + (u1 - u0) * slope
    deg = math.degrees(a)
    hp = h * c  # the band's depth square to the slope
    uc, zc = (u0 + u1) / 2, (zb0 + h + zb1) / 2  # the box's centre: its top-left and bottom-right corners' midpoint
    parts = [em.box(f, uc, vc, zc - hp / 2, thick, (u1 - u0 - h * s * c) / c, hp, finish, component, flags,
                    yaw=90.0, roll=-deg)]
    parts.append(em.wedge(f, u0, vc, zb0 + h / 2 - hp / 2, thick, h * s, hp, finish, component, flags, yaw=90.0,
                          roll=-deg))
    parts.append(em.wedge(f, u1, vc, zb1 + h / 2 - hp / 2, thick, h * s, hp, finish, component, flags, yaw=90.0,
                          roll=180.0 - deg))
    return parts


# ---------------------------------------------------------------- walking surfaces (pure)


class Surface:
    """A flight, a landing or the well's floor: a rect in its own frame (u along the flight's rise), its walking
    height at a point, its nosing line (flights) and whether it is built solid to the floor."""

    def __init__(self, kind, f, u0, u1, v0, v1, z0, name, flight=None):
        self.kind, self.f, self.u0, self.u1, self.v0, self.v1, self.z0 = kind, f, u0, u1, v0, v1, z0
        self.name, self.fl = name, flight
        self.solid = False

    def contains(self, x, y, tol=EPS):
        u, v = _local(self.f, x, y)
        return self.u0 + tol < u < self.u1 - tol and self.v0 + tol < v < self.v1 - tol

    def z_at_u(self, u):
        if self.kind != SURF_FLIGHT:
            return self.z0
        n, R, T = self.fl["n"], self.fl["R"], self.fl["T"]
        k = min(max(int(math.floor(u / T + EPS)), 0), n - 2)
        return self.z0 + (k + 1) * R  # tread k + 1's top

    def z_at(self, x, y):
        return self.z_at_u(_local(self.f, x, y)[0])

    def nose(self, u):
        if self.kind != SURF_FLIGHT:
            return self.z0
        return self.z0 + self.fl["R"] + u * self.fl["R"] / self.fl["T"]

    def underside(self, u, H):
        """The structure's lowest point under (u, *) when not solid: the waist's bottom, or the landing's slab."""
        if self.kind != SURF_FLIGHT:
            return self.z0 - H["LANDING_SLAB"]
        return self.nose(u) - 2 * self.fl["R"] - H["LANDING_SLAB"]


def flight_geometry(fl, H, frame_cls):
    """A Flight record's frame and numbers: L run, theta yaw, n risers, R riser, T tread, W width."""
    (ax, ay), (bx, by) = fl["a"], fl["b"]
    L = math.hypot(bx - ax, by - ay)
    n = int(fl["risers"])
    if n < 2 or L <= EPS:
        raise ValueError("seoul_below_stair: a flight needs two risers and a run, got %d over %.3f" % (n, L))
    R = (fl["z1"] - fl["z0"]) / n
    if abs(R - H["STAIR_RISER"]) > RISER_TOL:
        raise ValueError("seoul_below_stair: flight %s..%s rises %.3f in %d risers: %.4f a riser, not the house's %s"
                         % (fl["z0"], fl["z1"], fl["z1"] - fl["z0"], n, R, H["STAIR_RISER"]))
    theta = math.degrees(math.atan2(by - ay, bx - ax))
    f = frame_cls(ax, ay, 0.0, theta)
    return dict(f=f, L=L, n=n, R=H["STAIR_RISER"], T=L / (n - 1), W=fl["width"], z0=fl["z0"], z1=fl["z1"])


def surfaces(stair, H, frame_cls):
    """The stair's walking surfaces: its flights, its landings and (with a well) the floor."""
    out = []
    for i, fl in enumerate(stair["flights"]):
        g = flight_geometry(fl, H, frame_cls)
        out.append(Surface(SURF_FLIGHT, g["f"], 0.0, g["L"], -g["W"] / 2, g["W"] / 2, g["z0"], "F%d" % (i + 1), g))
    for i, ld in enumerate(stair.get("landings", [])):
        f = frame_cls(ld["cx"], ld["cy"], 0.0, ld["yaw"])
        out.append(Surface(SURF_LANDING, f, -ld["w"] / 2, ld["w"] / 2, -ld["d"] / 2, ld["d"] / 2, ld["z"],
                           "L%d" % (i + 1)))
    well = stair.get("well")
    if well is not None:
        f = frame_cls(well["cx"], well["cy"], 0.0, well["yaw"])
        out.append(Surface(SURF_FLOOR, f, -well["w"] / 2, well["w"] / 2, -well["d"] / 2, well["d"] / 2, well["z0"],
                           "floor"))
    return out


def _footprint_points(s, H):
    """Sample points (x, y, u) over a surface: each tread's centre (flights) or a grid (landings), three across."""
    if s.kind == SURF_FLIGHT:
        us = [(k + 0.5) * s.fl["T"] for k in range(s.fl["n"] - 1)]
    else:
        m = max(1, int(math.ceil((s.u1 - s.u0) / (H["STAIR_TREAD"] / 2))))
        us = [s.u0 + (i + 0.5) * (s.u1 - s.u0) / m for i in range(m)]
    vs = [s.v0 + (s.v1 - s.v0) * q for q in (0.25, 0.5, 0.75)]
    return [s.f.pt(u, v) + (u,) for u in us for v in vs]


def settle(surfs, floor_z, H):
    """Mark each flight and landing solid to the floor where its soffit would come under DOOR_H over the floor, and
    check DOOR_H clear over every surface under another (ValueError)."""
    for s in surfs:
        if s.kind == SURF_FLOOR:
            continue
        clear = math.inf
        for x, y, u in _footprint_points(s, H):
            under = [o for o in surfs if o is not s and o.kind != SURF_FLOOR and o.contains(x, y)
                     and o.z_at(x, y) < s.z_at_u(u)]
            if under:
                top = max(o.z_at(x, y) for o in under)
                if s.underside(u, H) - top < H["DOOR_H"] - RISER_TOL:
                    raise ValueError("seoul_below_stair: %s's soffit is %.2f over %s, under DOOR_H %s" % (
                        s.name, s.underside(u, H) - top, [o.name for o in under], H["DOOR_H"]))
            else:
                clear = min(clear, s.underside(u, H) - floor_z)
        s.solid = clear < H["DOOR_H"]


def edge_state(s, x, y, z_s, surfs, well_f, well, core_f, core, floor_z, R):
    """What lies beyond a surface's edge at plan (x, y) (a probe just past it), for walking height z_s: EDGE_WALL
    (outside the well, inside the core, or a solid mass rising beside), EDGE_JOINED (another surface within a riser,
    or a drop of a riser at most) or EDGE_GUARD (a drop of more than a riser). Returns (state, the top below)."""
    if well is not None:
        u, v = _local(well_f, x, y)
        if not (abs(u) < well["w"] / 2 and abs(v) < well["d"] / 2):
            return EDGE_WALL, None
    if core is not None:
        u, v = _local(core_f, x, y)
        if abs(u) <= core["w"] / 2 and abs(v) <= core["d"] / 2:
            return EDGE_WALL, None
    others = [o for o in surfs if o is not s and o.kind != SURF_FLOOR and o.contains(x, y, 0.0)]
    zs = [(o, o.z_at(x, y)) for o in others]
    if any(abs(z - z_s) <= R + RISER_TOL for _, z in zs):
        return EDGE_JOINED, None
    if any(o.solid and z > z_s for o, z in zs):
        return EDGE_WALL, None
    below = [z for _, z in zs if z < z_s] + ([floor_z] if well is not None else [])
    top = max(below) if below else -math.inf
    return (EDGE_GUARD if z_s - top > R + RISER_TOL else EDGE_JOINED), top


def edges(s):
    """A surface's edges: (name, start (u, v), end (u, v), outward (du, dv)). A flight's sides only (its ends are
    where it is walked on and off); a landing's four, CCW."""
    if s.kind == SURF_FLIGHT:
        return [("v-", (s.u0, s.v0), (s.u1, s.v0), (0.0, -1.0)), ("v+", (s.u0, s.v1), (s.u1, s.v1), (0.0, 1.0))]
    corners = [(s.u0, s.v0), (s.u1, s.v0), (s.u1, s.v1), (s.u0, s.v1)]
    names, outs = ("v-", "u+", "v+", "u-"), ((0.0, -1.0), (1.0, 0.0), (0.0, 1.0), (-1.0, 0.0))
    return [(names[i], corners[i], corners[(i + 1) % 4], outs[i]) for i in range(4)]


def _rect_crossings(f, hw0, hw1, hd0, hd1, p, q):
    """The params t in (0, 1) where the plan segment p -> q crosses the lines bounding a rect in frame f."""
    a, b = _local(f, *p), _local(f, *q)
    out = []
    for k, lines in ((0, (hw0, hw1)), (1, (hd0, hd1))):
        d = b[k] - a[k]
        if abs(d) > EPS:
            out += [(x - a[k]) / d for x in lines if EPS < (x - a[k]) / d < 1 - EPS]
    return out


def breaks(s, a, b, o, surfs, ctxs, H):
    """An edge's split params: every half tread (flights) or half STAIR_TREAD (landings), and wherever the probe
    line crosses another surface's, the well's or the core's bounds, so a narrow eye is its own segment."""
    probe = H["COPLANAR_SET"]
    L = math.hypot(b[0] - a[0], b[1] - a[1])
    step = s.fl["T"] / 2 if s.kind == SURF_FLIGHT else H["STAIR_TREAD"] / 2
    m = max(1, int(round(L / step))) if s.kind == SURF_FLIGHT else max(1, int(math.ceil(L / step)))
    ts = {i / m for i in range(m + 1)}
    p = s.f.pt(a[0] + o[0] * probe, a[1] + o[1] * probe)
    q = s.f.pt(b[0] + o[0] * probe, b[1] + o[1] * probe)
    for x in surfs:
        if x is not s and x.kind != SURF_FLOOR:
            ts.update(_rect_crossings(x.f, x.u0, x.u1, x.v0, x.v1, p, q))
    well_f, well, core_f, core, _ = ctxs
    for f, r in ((well_f, well), (core_f, core)):
        if r is not None:
            ts.update(_rect_crossings(f, -r["w"] / 2, r["w"] / 2, -r["d"] / 2, r["d"] / 2, p, q))
    return sorted(ts)


def classify(s, surfs, ctxs, H):
    """Each edge's segments' states: {edge name: [(t0, t1, state, top below)]} with t along the edge (0..1)."""
    probe = H["COPLANAR_SET"]
    out = {}
    for name, a, b, o in edges(s):
        ts = breaks(s, a, b, o, surfs, ctxs, H)
        segs = []
        for t0, t1 in zip(ts, ts[1:]):
            t = (t0 + t1) / 2
            u, v = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            x, y = s.f.pt(u + o[0] * probe, v + o[1] * probe)
            state, top = edge_state(s, x, y, s.z_at_u(u), surfs, *ctxs, H["STAIR_RISER"])
            segs.append((t0, t1, state, top))
        out[name] = segs
    return out


def runs(segs, state):
    """Maximal runs of consecutive segments in a state: [(t0, t1, i0, i1, lowest top below... highest)]."""
    out, cur = [], None
    for i, (t0, t1, st, top) in enumerate(segs):
        if st == state:
            if cur is None:
                cur = [t0, t1, i, i, top]
            else:
                cur[1], cur[3] = t1, i
                cur[4] = top if cur[4] is None else (cur[4] if top is None else max(cur[4], top))
        elif cur is not None:
            out.append(tuple(cur))
            cur = None
    if cur is not None:
        out.append(tuple(cur))
    return out


# ---------------------------------------------------------------- the stair's parts


def _flight(em, s, kit, H):
    """A flight's steps (solid to the floor, or a riser each on a sloped waist with wedges filling under each step),
    its nosings and the Led on its middle nosing."""
    g, f = s.fl, s.f
    n, R, T, L, W, z0 = g["n"], g["R"], g["T"], g["L"], g["W"], g["z0"]
    slab, S, FIN = H["LANDING_SLAB"], kit.FLAG_STRUCT, kit.FIN
    for k in range(1, n):
        top = z0 + k * R
        bottom = s.floor_z if s.solid else top - R
        em.box(f, (k - 0.5) * T, 0.0, bottom, T, W, top - bottom, FIN["wall"], "step", S)
        if not s.solid:  # the notch between the step's underside and the waist: a right angle at its top front
            em.wedge(f, (k - 0.5) * T, 0.0, z0 + (k - 2) * R, W, T, R, FIN["wall"], "step", S, yaw=90.0, roll=180.0)
    if not s.solid:
        a = math.atan(R / T)
        sa, ca = math.sin(a), math.cos(a)
        hp = slab * ca
        top0 = z0 - R  # the waist's top line through every step's back bottom corner
        u_br, z_br = L + hp * sa, top0 + L * R / T - hp * ca
        em.box(f, u_br / 2, 0.0, (top0 + z_br) / 2 - hp / 2, W, L / ca, hp, FIN["wall"], "waist", S, yaw=90.0,
               roll=-math.degrees(a))
    gt, gw = H["DIFFUSER_T"], H["GLOW_W"]
    lights = 0
    for i in range(n):  # a Glow strip on the top of every riser face, the top one the upper landing's edge
        zt = z0 + (i + 1) * R
        p = em.box(f, i * T - gt / 2, 0.0, zt - gw, gt, W, gw, FIN["glow"], "nosing", kit.FLAGS_DECOR)
        if i == n // 2:
            em.w.light(p, LIGHT_KIT + LIGHT_NOSING, NOSING_FACE, 0, 0, 0, "")
            lights += 1
    return lights


def _landing(em, s, kit, H):
    if abs(s.z0 - s.floor_z) <= RISER_TOL:
        return  # a landing at the floor is the floor
    bottom = s.floor_z if s.solid else s.z0 - H["LANDING_SLAB"]
    em.box(s.f, (s.u0 + s.u1) / 2, (s.v0 + s.v1) / 2, bottom, s.u1 - s.u0, s.v1 - s.v0, s.z0 - bottom,
           kit.FIN["wall"], "landing", kit.FLAG_STRUCT)


def _guards(em, s, states, surfs, kit, H):
    """The glass guards and their cap rails on a surface's open edges (EDGE_GUARD runs)."""
    g, cs, cw, ch = H["GLASS_T"], H["COPLANAR_SET"], H["CAP_RAIL_W"], H["CAP_RAIL_H"]
    R, slab, bal = H["STAIR_RISER"], H["LANDING_SLAB"], H["BALUSTRADE_H"]
    S, FIN = kit.FLAG_STRUCT, kit.FIN
    if s.kind == SURF_FLIGHT:
        slope = s.fl["R"] / s.fl["T"]
        for name, segs in states.items():
            side = -1.0 if name == "v-" else 1.0
            for t0, t1, _, _, top in runs(segs, EDGE_GUARD):
                u0, u1 = t0 * s.fl["L"], t1 * s.fl["L"]
                if top is not None:  # the band's foot stays on what is under it
                    u0 = max(u0, (top + R + slab - s.nose(0.0)) / slope)
                u1 = min(u1, (s.head - bal - ch - s.nose(0.0)) / slope)  # nothing over the well's head
                hg = R + slab + bal
                vc = side * (s.fl["W"] / 2 + cs + g / 2)
                zb0 = s.nose(u0) - R - slab
                band(em, s.f, u0, u1, zb0, slope, hg, vc, g, FIN["glass"], "guard", S)
                c = math.cos(math.atan(slope))
                band(em, s.f, u0, u1, zb0 + hg, slope, ch / c, vc, cw, FIN["trim"], "caprail", S)
        return
    lines = {e[0]: e for e in edges(s)}
    order = [e[0] for e in edges(s)]
    for name, segs in states.items():
        _, a, b, o = lines[name]
        m = len(segs)
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        i_edge = order.index(name)
        prev_name, next_name = order[i_edge - 1], order[(i_edge + 1) % 4]
        for t0, t1, i0, i1, top in runs(segs, EDGE_GUARD):
            ext = {}
            for end, at_corner, idx, nb in ((0, i0 == 0, i0 - 1, prev_name), (1, i1 == m - 1, i1 + 1, next_name)):
                nb_guarded = at_corner and states[nb][-1 if end == 0 else 0][2] == EDGE_GUARD
                if at_corner and nb_guarded:  # a free corner: the edge ending there runs through it
                    ext[end] = (cs + g, cs + g / 2 + cw / 2) if end == 1 else (cs, cs + g / 2 - cw / 2)
                elif not at_corner and _beside_flight(s, a, b, o, sum(segs[idx][:2]) / 2, surfs, cs):
                    ext[end] = (-(cs + g / 2 + cw / 2),) * 2  # stop at the flight guard's cap rail's face
                else:
                    ext[end] = (0.0, 0.0)
            if s.z0 + bal + ch > s.head + RISER_TOL:
                continue  # the upper floor's opening guards its own edges
            zb = s.z0 - slab - R if top is None else max(s.z0 - slab - R, top)
            hg = s.z0 + bal - zb
            for k, (finish, thick, z_lo, h, comp) in enumerate((
                    (FIN["glass"], g, zb, hg, "guard"), (FIN["trim"], cw, s.z0 + bal, ch, "caprail"))):
                s0, s1 = t0 * L - ext[0][k], t1 * L + ext[1][k]
                p0, p1 = _edge_point(a, b, L, s0), _edge_point(a, b, L, s1)
                off = cs + g / 2
                _straight(em, s.f, (p0[0] + o[0] * off, p0[1] + o[1] * off), (p1[0] + o[0] * off, p1[1] + o[1] * off),
                          z_lo, h, thick, finish, comp, S)


def _edge_point(a, b, L, s):
    return (a[0] + (b[0] - a[0]) * s / L, a[1] + (b[1] - a[1]) * s / L)


def _beside_flight(s, a, b, o, t, surfs, probe):
    u, v = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
    x, y = s.f.pt(u + o[0] * probe, v + o[1] * probe)
    return any(q.kind == SURF_FLIGHT and q.contains(x, y, 0.0) for q in surfs)


def _straight(em, f, p0, p1, z0, h, thick, finish, comp, flags):
    """A level box from p0 to p1 (frame f's u, v), thick across, z0 to z0 + h."""
    L = math.hypot(p1[0] - p0[0], p1[1] - p0[1])
    if L <= EPS:
        return None
    yaw = math.degrees(math.atan2(p1[1] - p0[1], p1[0] - p0[0]))
    return em.box(f, (p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2, z0, L, thick, h, finish, comp, flags, yaw=yaw)


def _rails(em, s, states, kit, H):
    """The brass wall rail on each walled run of a flight's sides and a landing's edges: a CAP_RAIL_W by CAP_RAIL_H
    rail with its top BALUSTRADE_H over the nosing line, standing FIT_OFF off the wall's banded face with a rail's
    width of hand room behind it, on brackets. Corners of a landing's walled edges meet flush (the earlier edge
    stops at the later one's back face)."""
    cw, ch, bal, fit = H["CAP_RAIL_W"], H["CAP_RAIL_H"], H["BALUSTRADE_H"], H["FIT_OFF"]
    gap = cw  # why: a hand's room behind the rail, the rail's own width
    inset = fit + gap + cw / 2  # the rail's centre in from the wall face
    D, FIN = kit.FLAGS_DECOR, kit.FIN
    if s.kind == SURF_FLIGHT:
        slope = s.fl["R"] / s.fl["T"]
        c = math.cos(math.atan(slope))
        for name, segs in states.items():
            side = -1.0 if name == "v-" else 1.0
            vc = side * (s.fl["W"] / 2 - inset)
            for t0, t1, _, _, _ in runs(segs, EDGE_WALL):
                u0, u1 = t0 * s.fl["L"], t1 * s.fl["L"]
                u1 = min(u1, (s.head - bal - s.nose(0.0)) / slope)  # nothing over the well's head
                if u1 - u0 <= 2 * cw:
                    continue
                band(em, s.f, u0, u1, s.nose(u0) + bal - ch / c, slope, ch / c, vc, cw, FIN["trim"], "rail", D)
                for u in (u0 + cw, u1 - cw):
                    _bracket(em, s.f, u, side * (s.fl["W"] / 2), -side, s.nose(u) + bal - ch, fit + gap, H, FIN, D)
        return
    if s.z0 + bal > s.head + RISER_TOL:
        return  # over the well's head: the upper floor's
    order = [e[0] for e in edges(s)]
    for i_edge, (name, a, b, o) in enumerate(edges(s)):
        m = len(states[name])
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        for t0, t1, i0, i1, _ in runs(states[name], EDGE_WALL):
            s0, s1 = t0 * L, t1 * L
            prev_w = i0 == 0 and states[order[i_edge - 1]][-1][2] == EDGE_WALL
            next_w = i1 == m - 1 and states[order[(i_edge + 1) % 4]][0][2] == EDGE_WALL
            s0 += (inset + cw / 2) if prev_w else 0.0  # start at the previous edge's rail's inner face
            s1 -= (inset - cw / 2) if next_w else 0.0  # run on to the next edge's rail's back face
            if s1 - s0 <= cw:
                continue
            p0, p1 = _edge_point(a, b, L, s0), _edge_point(a, b, L, s1)
            q0 = (p0[0] - o[0] * inset, p0[1] - o[1] * inset)
            q1 = (p1[0] - o[0] * inset, p1[1] - o[1] * inset)
            _straight(em, s.f, q0, q1, s.z0 + bal - ch, ch, cw, FIN["trim"], "rail", D)
            for sb in (s0 + cw, s1 - cw):
                pb = _edge_point(a, b, L, sb)
                _bracket_at(em, s.f, pb, o, s.z0 + bal - ch, fit + gap, H, FIN, D)


def _bracket(em, f, u, v_face, inward, z_top, reach, H, FIN, D):
    """A rail bracket from the wall face at (u, v_face) reaching `reach` inward (sign) under the rail at z_top."""
    mb = H["MULLION"]
    em.box(f, u, v_face + inward * reach / 2, z_top - mb, mb, reach, mb, FIN["trim"], "bracket", D)


def _bracket_at(em, f, p, o, z_top, reach, H, FIN, D):
    mb = H["MULLION"]
    c = (p[0] - o[0] * reach / 2, p[1] - o[1] * reach / 2)
    yaw = math.degrees(math.atan2(o[1], o[0]))
    em.box(f, c[0], c[1], z_top - mb, reach, mb, mb, FIN["trim"], "bracket", D, yaw=yaw)


# ---------------------------------------------------------------- the well


def _ray_hit(well, wf, p, d):
    """Where a ray from plan point p along plan direction d meets the well's clear rect: (side, position along that
    side from its centre) in the well frame, side "u-"|"u+"|"v-"|"v+"."""
    pu, pv = _local(wf, *p)
    c, s = math.cos(math.radians(wf.a)), math.sin(math.radians(wf.a))
    du, dv = d[0] * c + d[1] * s, -d[0] * s + d[1] * c
    hw, hd = well["w"] / 2, well["d"] / 2
    best = None
    for side, t in (("u+", (hw - pu) / du if du > EPS else None), ("u-", (-hw - pu) / du if du < -EPS else None),
                    ("v+", (hd - pv) / dv if dv > EPS else None), ("v-", (-hd - pv) / dv if dv < -EPS else None)):
        if t is not None and t >= -EPS and (best is None or t < best[1]):
            best = (side, t)
    if best is None:
        raise ValueError("seoul_below_stair: a walking line never meets its well's wall")
    side, t = best
    return side, (pv + t * dv) if side[0] == "u" else (pu + t * du)


def _exits(stair, surfs, H, frame_cls):
    """The well's exits: [(side, position, width, z_sill, END_FOOT | END_HEAD)]."""
    well = stair["well"]
    wf = frame_cls(well["cx"], well["cy"], 0.0, well["yaw"])
    flights = [s for s in surfs if s.kind == SURF_FLIGHT]
    first, last = flights[0], flights[-1]
    out = []
    a, b = first.f.pt(0.0, 0.0), first.f.pt(1.0, 0.0)
    side, pos = _ray_hit(well, wf, a, (a[0] - b[0], a[1] - b[1]))
    out.append((side, pos, first.fl["W"], first.fl["z0"], END_FOOT))
    if last.fl["z1"] + H["DOOR_H"] <= well["z1"] + RISER_TOL:
        a, b = last.f.pt(0.0, 0.0), last.f.pt(last.fl["L"], 0.0)
        side, pos = _ray_hit(well, wf, b, (b[0] - a[0], b[1] - a[1]))
        out.append((side, pos, last.fl["W"], last.fl["z1"], END_HEAD))
    return wf, out


def _well(em, stair, surfs, base, in_pit, kit, H, levels):
    """The well's floor (unless the pit's), its four board-formed walls with the exits cut, its ceiling (when the
    stair arrives inside it), the exit signs inside over each exit, the level plate outside over the foot, and the
    interior zone."""
    well = stair["well"]
    t, ft, slab = H["CORE_WALL"], H["FINISH_T"], H["LANDING_SLAB"]
    hw, hd = well["w"] / 2, well["d"] / 2
    S, FIN = kit.FLAG_STRUCT, kit.FIN
    wf, exits = _exits(stair, surfs, H, kit.Frame)
    z0, z1 = well["z0"], well["z1"]
    if not in_pit:
        em.box(wf, 0.0, 0.0, base - slab, well["w"] + 2 * t, well["d"] + 2 * t, slab, FIN["slab"], "slab", S)
        em.box(wf, 0.0, 0.0, base, well["w"], well["d"], ft, FIN["floor"], "floor", S)
    geo = {  # side: (start, end, the start's offset along the side from its centre, inward yaw)
        "v-": ((-hw - t, -hd - t / 2), (hw + t, -hd - t / 2), hw + t, 90.0),
        "v+": ((-hw - t, hd + t / 2), (hw + t, hd + t / 2), hw + t, -90.0),
        "u-": ((-hw - t / 2, -hd), (-hw - t / 2, hd), hd, 0.0),
        "u+": ((hw + t / 2, -hd), (hw + t / 2, hd), hd, 180.0),
    }
    for side, (p0, p1, off, _) in geo.items():
        ops = [(pos + off, width, zs - base + H["DOOR_H"], zs - base) for sd, pos, width, zs, _ in exits if sd == side]
        _check_openings(ops, side, stair["name"])
        kit.wall(em.w, wf, p0[0], p0[1], p1[0], p1[1], base, z1 - base, t, finish=FIN["wall"], model=em.model,
                 openings=ops, bands=WELL_BANDS, face=(z0 - base, z1 - base))
    if not any(e[4] == END_HEAD for e in exits):
        ceiling = False
    else:
        ceiling = True
        em.box(wf, 0.0, 0.0, z1, well["w"] + 2 * t, well["d"] + 2 * t, slab, FIN["ceiling"], "ceiling", S)
    for side, pos, width, zs, end in exits:
        _, _, _, inward = geo[side]
        face = (-hw if side == "u-" else hw) if side[0] == "u" else (-hd if side == "v-" else hd)
        fu, fv = (face, pos) if side[0] == "u" else (pos, face)
        top = zs + H["DOOR_H"] + H["SIGN_OVER_HEAD"]
        kit.sign(em.w, wf, fu, fv, top + 1.5 * H["EXIT_SIGN_H"], inward, kit.EXIT_KO, kit.EXIT_EN, model=em.model,
                 style=kit.STYLE_EXIT, off=H["FIT_OFF"])
        if end == END_FOOT:
            ph = H["SIGN_LINE"] * H["SIGN_LEADING"] + H["SIGN_MARGIN"]
            zc = top + 1.5 * ph
            if zc + ph / 2 > z1:
                _warn("%s: no wall over the foot exit for its level plate" % stair["name"])
                continue
            out_u, out_v = (face + (-t if side == "u-" else t), pos) if side[0] == "u" else \
                (pos, face + (-t if side == "v-" else t))
            ko, en = _level_name(levels, stair["flights"][-1]["z1"])
            kit.sign(em.w, wf, out_u, out_v, zc, inward + 180.0, ko, en, model=em.model, off=H["FIT_OFF"])
    kit.interior_zone(em.w, wf, -hw, -hd, hw, hd, z0, z1, model=em.model)
    return wf, ceiling


def _check_openings(ops, side, name):
    for i, a in enumerate(ops):
        for b in ops[i + 1:]:
            if abs(a[0] - b[0]) < (a[1] + b[1]) / 2 and a[3] < b[2] and b[3] < a[2]:
                raise ValueError("seoul_below_stair: %s's exits overlap on its %s wall" % (name, side))


def _levels(layout):
    out = []
    for lift in layout.get("Lifts", []):
        for st in lift.get("stops", []):
            out.append((st["z"], st["ko"], st["en"]))
    return out


def _level_name(levels, z):
    if not levels:
        raise ValueError("seoul_below_stair: no lift stops to name the levels (layout['Lifts'])")
    best = min(levels, key=lambda q: abs(q[0] - z))
    return best[1], best[2]


def _landing_dress(em, s, states, surfs, ceiling_z, levels, kit, H):
    """A landing's level plate on its first walled run long enough, and its downlight under the flat soffit over it.
    Returns the lights."""
    lit = 0
    cx, cy = s.f.pt((s.u0 + s.u1) / 2, (s.v0 + s.v1) / 2)
    over = [o for o in surfs if o.kind == SURF_LANDING and o is not s and o.contains(cx, cy) and o.z0 > s.z0]
    flights_over = [o for o in surfs if o.kind == SURF_FLIGHT and o.contains(cx, cy) and o.z0 > s.z0]
    soffit = min([o.z0 - H["LANDING_SLAB"] for o in over] + ([ceiling_z] if ceiling_z is not None else []),
                 default=None)
    if soffit is not None and not any(o.underside(0.0, H) < soffit for o in flights_over):
        half = min(s.u1 - s.u0, s.v1 - s.v0) / 2 - H["HWA_CEILING_CLEAR"]
        if half > 0:
            u, v = (s.u0 + s.u1) / 2, (s.v0 + s.v1) / 2
            kit.glow_line(em.w, s.f, u - half, v, u + half, v, soffit, model=em.model, light_kind=LIGHT_DOWN)
            lit += 1
    ph = H["SIGN_LINE"] * H["SIGN_LEADING"] + H["SIGN_MARGIN"]
    match = [q for q in levels if abs(q[0] - s.z0) <= H["STAIR_RISER"] / 2]
    if s.z0 + H["AVATAR_H"] + ph / 2 > s.head + RISER_TOL:
        _warn("%s %s: its level plate would stand over the well's head" % (s.stair, s.name))
        return lit
    for name, a, b, o in edges(s):
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        for t0, t1, _, _, _ in runs(states[name], EDGE_WALL):
            if (t1 - t0) * L < H["LOWER_TILE"] / 2:
                continue  # why: a plate wants a quarter slate tile of wall each side of its middle
            p = _edge_point(a, b, L, (t0 + t1) / 2 * L)
            ko, en = (match[0][1], match[0][2]) if match else _level_name(levels, s.fl_top)
            kit.sign(em.w, s.f, p[0], p[1], s.z0 + H["AVATAR_H"], math.degrees(math.atan2(-o[1], -o[0])), ko, en,
                     model=em.model, off=H["FIT_OFF"])
            return lit
    _warn("%s %s: no wall long enough for its level plate" % (s.stair, s.name))
    return lit


def _stair(w, kit, H, stair, counter, in_pit, levels):
    """One Stair record into its own model. Returns (model, lights)."""
    if stair.get("kind") not in KINDS:
        raise ValueError("seoul_below_stair: %s's kind %r isn't one of %s" % (stair.get("name"), stair.get("kind"),
                                                                            KINDS))
    model = w.model(stair["name"])
    em = _Emit(w, kit, ROLE_STAIR, counter, model, stair["name"])
    frame_cls = kit.Frame
    surfs = surfaces(stair, H, frame_cls)
    flights = [s for s in surfs if s.kind == SURF_FLIGHT]
    well, core = stair.get("well"), stair.get("core")
    floor_z = well["z0"] if well is not None else min(s.z0 for s in surfs)
    for s in surfs:
        s.floor_z, s.stair, s.fl_top = floor_z, stair["name"], flights[-1].fl["z1"]
        s.head = well["z1"] if well is not None else math.inf
    settle(surfs, floor_z, H)
    well_f = frame_cls(well["cx"], well["cy"], 0.0, well["yaw"]) if well is not None else None
    core_f = frame_cls(core["cx"], core["cy"], 0.0, core["yaw"]) if core is not None else None
    ctxs = (well_f, well, core_f, core, floor_z)
    lights = 0
    ceiling_z = None
    if well is not None:
        base = well["z0"] if in_pit else well["z0"] - H["FINISH_T"]
        _, ceiling = _well(em, stair, surfs, base, in_pit, kit, H, levels)
        ceiling_z = well["z1"] if ceiling else None
    for s in surfs:
        if s.kind == SURF_FLOOR:
            continue
        states = classify(s, surfs, ctxs, H)
        if s.kind == SURF_FLIGHT:
            lights += _flight(em, s, kit, H)
        else:
            _landing(em, s, kit, H)
            lights += _landing_dress(em, s, states, surfs, ceiling_z, levels, kit, H)
        _guards(em, s, states, surfs, kit, H)
        _rails(em, s, states, kit, H)
    return model, lights


# ---------------------------------------------------------------- the stage pit (pure geometry, then parts)


def ring(pit):
    """The pit wall's polygons and facet numbers: inner and outer vertex lists (plan), facet depth d (square to each
    facet), inner chord c, the outer corner wedge's leg e, and each facet's outward angle (degrees)."""
    n, r, t = int(pit["sides"]), pit["r"], pit["t"]
    step = 360.0 / n
    half = math.radians(step / 2)
    ri, ro = r - t / 2, r + t / 2

    def poly(rad):
        return [(pit["cx"] + rad * math.cos(math.radians(pit["vertex_yaw"] + i * step)),
                 pit["cy"] + rad * math.sin(math.radians(pit["vertex_yaw"] + i * step))) for i in range(n)]

    normals = [pit["vertex_yaw"] + (i + 0.5) * step for i in range(n)]
    return dict(n=n, inner=poly(ri), outer=poly(ro), d=t * math.cos(half), c=2 * ri * math.sin(half),
                e=t * math.cos(half) * math.tan(half), normals=normals, ri=ri, ro=ro, half=half)


def _lateral(pit, op, x, y):
    """A point's (lateral, forward) distance from an opening's radial line."""
    a = math.radians(op["yaw"])
    dx, dy = x - pit["cx"], y - pit["cy"]
    return (-dx * math.sin(a) + dy * math.cos(a), dx * math.cos(a) + dy * math.sin(a))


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
                raise ValueError("seoul_below_stair: the pit floor can't be stripped at v %.3f" % v)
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


def _pit(w, kit, H, pit, cores, counter):
    """The Pit record into its own model. Returns (model, lights)."""
    model = w.model(PIT_MODEL)
    em = _Emit(w, kit, ROLE_PIT, counter, model, PIT_MODEL)
    rg = ring(pit)
    S, FIN = kit.FLAG_STRUCT, kit.FIN
    z0, z1 = pit["z0"], pit["z1"]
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
    _pit_signs(em, kit, H, pit, rg)
    _pit_floor(em, kit, H, pit, rg, cores)
    pf = kit.Frame(pit["cx"], pit["cy"], 0.0, 0.0)
    ri = rg["ri"]
    kit.interior_zone(w, pf, -ri, -ri, ri, ri, z0, z1, model=model)
    return model, lights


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


def _pit_signs(em, kit, H, pit, rg):
    """An exit sign over each opening on the wall's inner face, when the lintel has room for it."""
    step = 360.0 / rg["n"]
    for op in pit.get("openings", []):
        i = int(math.floor(((op["yaw"] - pit["vertex_yaw"]) % 360.0) / step)) % rg["n"]
        p0, p1 = rg["inner"][i], rg["inner"][(i + 1) % rg["n"]]
        f = kit.Frame((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2, 0.0, rg["normals"][i] + 90.0)
        top = pit["z0"] + op["height"] + H["SIGN_OVER_HEAD"]
        zc = top + 1.5 * H["EXIT_SIGN_H"]
        if zc + H["EXIT_SIGN_H"] / 2 > pit["z1"]:
            _warn("pit opening at yaw %s: no lintel room for its exit sign" % op["yaw"])
            continue
        u = rg["ri"] * math.cos(rg["half"]) * math.tan(math.radians(op["yaw"] - rg["normals"][i]))
        kit.sign(em.w, f, u, 0.0, zc, 90.0, kit.EXIT_KO, kit.EXIT_EN, model=em.model, style=kit.STYLE_EXIT,
                 off=H["COPLANAR_SET"])


def _pit_floor(em, kit, H, pit, rg, cores):
    """The pit floor: strips of BlackStone finish on a slab, cut round each core inside the pit."""
    yaw = cores[0]["yaw"] if cores else 0.0
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    holes = []
    for core in cores:
        if abs(((core["yaw"] - yaw) + 45.0) % 90.0 - 45.0) > RISER_TOL:
            raise ValueError("seoul_below_stair: the pit's cores aren't square to each other")
        dx, dy = core["cx"] - pit["cx"], core["cy"] - pit["cy"]
        cu, cv = dx * c + dy * s, -dx * s + dy * c
        turned = abs(((core["yaw"] - yaw) % 180.0) - 90.0) < RISER_TOL
        hw, hd = (core["d"], core["w"]) if turned else (core["w"], core["d"])
        holes.append((cu - hw / 2, cv - hd / 2, cu + hw / 2, cv + hd / 2))
    strips = floor_strips(pit, rg, holes, yaw, H["LOWER_TILE"] / 2)
    pf = kit.Frame(pit["cx"], pit["cy"], 0.0, yaw)
    ft, slab = H["FINISH_T"], H["LANDING_SLAB"]
    for u0, v0, u1, v1 in strips:
        um, vm = (u0 + u1) / 2, (v0 + v1) / 2
        em.box(pf, um, vm, pit["z0"] - ft, u1 - u0, v1 - v0, ft, kit.FIN["floor"], "floor", kit.FLAG_STRUCT)
        em.box(pf, um, vm, pit["z0"] - ft - slab, u1 - u0, v1 - v0, slab, kit.FIN["slab"], "slab", kit.FLAG_STRUCT)


# ---------------------------------------------------------------- entry


def _in_pit(stair, pit, rg):
    well = stair.get("well")
    if well is None or pit is None:
        return False
    apothem = rg["ri"] * math.cos(rg["half"])
    c, s = math.cos(math.radians(well["yaw"])), math.sin(math.radians(well["yaw"]))
    for su in (-1, 1):
        for sv in (-1, 1):
            u, v = su * well["w"] / 2, sv * well["d"] / 2
            x, y = well["cx"] + u * c - v * s, well["cy"] + u * s + v * c
            if math.hypot(x - pit["cx"], y - pit["cy"]) >= apothem:
                return False
    return True


def _without_edge_steps(stair):
    """The stair without its single-riser flights of no run: a step onto the upper floor whose riser is that floor's
    own edge (the spiral's last step onto s2's deck), so there is nothing of this module's to build there."""
    flights = [fl for fl in stair["flights"]
               if not (int(fl["risers"]) == 1 and math.dist(fl["a"], fl["b"]) <= EPS)]
    return dict(stair, flights=flights)


def build(ctx, layout, w, kit):
    """Every Stair record and the Pit record into w: a model per stair (named for its record) and the StagePit."""
    H = _house(kit)
    counter = {}
    levels = _levels(layout)
    pit = layout.get("Pit")
    rg = ring(pit) if pit is not None else None
    cores = []
    for stair in layout.get("Stairs", []):
        stair = _without_edge_steps(stair)
        in_pit = _in_pit(stair, pit, rg)
        _stair(w, kit, H, stair, counter, in_pit, levels)
        if in_pit and stair.get("core") is not None:
            cores.append(stair["core"])
    if pit is not None:
        _pit(w, kit, H, pit, cores, counter)
