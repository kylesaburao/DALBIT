#!/usr/bin/env python3
"""The stairs below the Seoul 2100 stadium (brief 42 answers 8, 44, 45 and 46; builder s5's contract): every Stair
record (the stage pit's square spiral round the stage lift, the switchbacks, the straight concourse stairs), as rows
in the writer w. Python 3, stdlib only; not run by Rojo (.py). Called by seoul_below.py as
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
- The well (cx, cy, yaw, w, d, z0, z1, beside) is the clear rect inside its walls (CORE_WALL thick, board-formed) from
  its finished floor z0 to z1, the underside of whatever is above. beside (optional): [{side, z0, z1, t}], a side ("u-"
  | "u+" | "v-" | "v+", as a Room's) whose wall another element builds from z0 to z1, t thick (a corridor alongside: one
  wall between them): the stair builds that side's wall only outside those heights and stops its slabs at the clear face
  there; the other element's wall carries the exits on that side. A well with beside or openings records cuts no foot or
  head exit of its own (its corridors' openings are its exits). openings (optional): [{side, s, width, z, height}], a
  plain opening cut in that side's wall (s from the side's middle along +u on a v side, +v on a u side; its sill z
  absolute) where a corridor ends on the well's outer face. The core (the stage lift's shaft) is another owner's; the
  flights wrap it, and its faces count as walls.
- The foot exit is an opening DOOR_H high, a flight wide, where the first flight's walking line runs back into the
  well wall; the head exit is the same where the last flight's line runs on into the wall, when the stair arrives
  inside the well (z1 + DOOR_H <= well z1). Otherwise the stair arrives through the well's head, the upper floor's
  opening (s2's deck for the spiral, the concourse slab for the concourse stairs): nothing of this module stands
  above the well's z1 but the top treads that reach the upper floor and, on a switchback, the flight guards whose
  outside lies in the opening (the well behind the last flight's head line, which the plaza and the lobbies leave
  open), and no ceiling is built.
- crown (optional, CROWN): [{side, s0, s1, z}], a stretch of a side's wall (s0..s1 along it from its middle, as an
  opening's s) raised from the well's z1 to z: the ring of an upper floor's cut where the well's walls fill it (a tower
  lobby's floor over a lobby stair, the district plate over the north-east service stair), the rest of the wall
  stopping at that floor's underside (z1).
- spine (optional, SPINE): [{v, s0, s1, z}], a wall CORE_WALL thick inside the well, on the line v (across the well
  from its middle) from s0 to s1 along it, from the well's floor to z: the wall between a three-flight stair's two
  lower flights, standing under an upper floor cut's ring (z its floor's top). Its faces count as walls (as a core's).
- head (optional, KEY_HEAD): the underside of the upper floor a stair with no well arrives through (the spiral's: s2's
  deck's underside). It stands for the well's z1 in the rule above: nothing but the top treads over it. A stair with
  neither a well nor a head has no upper floor over it.
- A single-riser flight of no run is the step onto the upper floor, its riser that floor's own edge: it isn't built,
  and nor is a landing at its top, which is that floor (the spiral's last step onto s2's deck).
- A flight or landing whose soffit would come less than DOOR_H over the floor under it is built solid to the floor
  (as the house's lower flight); over another flight or landing it is a waist or slab with DOOR_H clear, or
  ValueError. A solid flight's treads over the exit lane of a lift door at the stair's floor (seoul_below_lifts.
  exit_lane, an aisle wide and deep; layout["Lifts"]) stay on a waist, as they must keep the door walkable: ValueError
  when such a tread's soffit is under DOOR_H.
- Open edges: each tread's and landing's edge is walled (the well wall or the core beside it), joined (another tread
  or landing within a riser), or open. An open edge over a drop of more than a riser gets the glass guard.
- Joints (BUILDER.md "Joints"): a flight's guard or wall rail running on in line along a landing's edge meets the
  landing's at the last riser line (arriving) or a tread back from the first (leaving, where the nosing line meets
  the landing), top to top and bottom to bottom (sloped members CAP_RAIL_H plumb); a landing guard across a
  switchback's eye stands between the two flight guards, glass to glass face and cap rail to cap rail face, its cap
  rail ramped from one flight's cap rail to the other's.
- A landing's level plate stands AVATAR_H over it, or lower under a low head (plate_z), or not at all at the head.
- Level names come from the lift stops (layout["Lifts"][i]["stops"], {ko, en, z}): a landing at a stop's level is
  signed with it, any other landing with the level the stair climbs to.

The Pit and the Hub (the ring walls, floors, thresholds, the hub's sump and roof) are seoul_below_pit's; this module
keeps their ring geometry (ring) and names the stair cores standing inside the pit (pit_cores), the pit floor's holes.

Lights: a HwaWalkDown glow line under each flat soffit over a landing, one Led on the middle nosing of each flight.
"""
import math
import sys

import seoul_below_lifts as lifts
from seoul_below_base import AISLE
from seoul_rows import LIGHT_KIT

ROLE_STAIR = "stair"   # the Meta role of the stairs' parts: house.basement.stair.<nnn>
KIND_SPIRAL, KIND_SWITCHBACK, KIND_STRAIGHT = "spiral", "switchback", "straight"
CROWN = "crown"        # a well's raised wall stretches (the Stair record's well field; seoul_below_slots fills it)
SPINE = "spine"        # a well's inner wall between two flights (the Stair record's well field; seoul_below_slots)
SP_V, SP_S0, SP_S1, SP_Z = "v", "s0", "s1", "z"   # a spine entry's fields
KINDS = (KIND_SPIRAL, KIND_SWITCHBACK, KIND_STRAIGHT)
SURF_FLIGHT, SURF_LANDING, SURF_FLOOR = "flight", "landing", "floor"
EDGE_WALL, EDGE_JOINED, EDGE_GUARD = "wall", "joined", "guard"
END_FOOT, END_HEAD = "foot", "head"
JOINT_NONE, JOINT_TEE, JOINT_RUN = "none", "tee", "run"   # how a flight's side meets a landing (_flight_end)
KEY_HEAD = "head"            # a Stair record's head z without a well (the module docstring)
# a Stair record's flights and each flight's fields (contract "Layout records"; other sections import these)
FLIGHTS = "flights"
FL_A, FL_B, FL_WIDTH, FL_Z0, FL_Z1, FL_RISERS = "a", "b", "width", "z0", "z1", "risers"
FLIGHT_FIELDS = (FL_A, FL_B, FL_WIDTH, FL_Z0, FL_Z1, FL_RISERS)
COMP_GUARD, COMP_CAPRAIL = "guard", "caprail"   # the Meta components of the glass guards and their cap rails
LIGHT_DOWN = "HwaWalkDown"   # Kit.Light: the walkways' downlight (no shadows)
LIGHT_NOSING = "Led"         # Kit.Light: a small cool strip light
NOSING_FACE = "Left"         # the nosing strip's -x face (built along the flight's u): toward the tread below
# The well's walls are board-formed: the kit's flush courses in alternate tones (README section 7).
WELL_BANDS = True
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
        self.hollow = frozenset()   # a solid flight's treads (1 to n - 1) on a waist: over a lift's exit lane
        self.opening = None   # the upper floor's opening test (_head_opening), set by _stair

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
    (ax, ay), (bx, by) = fl[FL_A], fl[FL_B]
    L = math.hypot(bx - ax, by - ay)
    n = int(fl[FL_RISERS])
    if n < 2 or L <= EPS:
        raise ValueError("seoul_below_stair: a flight needs two risers and a run, got %d over %.3f" % (n, L))
    R = (fl[FL_Z1] - fl[FL_Z0]) / n
    if abs(R - H["STAIR_RISER"]) > RISER_TOL:
        raise ValueError("seoul_below_stair: flight %s..%s rises %.3f in %d risers: %.4f a riser, not the house's %s"
                         % (fl[FL_Z0], fl[FL_Z1], fl[FL_Z1] - fl[FL_Z0], n, R, H["STAIR_RISER"]))
    theta = math.degrees(math.atan2(by - ay, bx - ax))
    f = frame_cls(ax, ay, 0.0, theta)
    return dict(f=f, L=L, n=n, R=H["STAIR_RISER"], T=L / (n - 1), W=fl[FL_WIDTH],
                **{FL_Z0: fl[FL_Z0], FL_Z1: fl[FL_Z1]})


def surfaces(stair, H, frame_cls):
    """The stair's walking surfaces: its flights, its landings and (with a well) the floor."""
    out = []
    for i, fl in enumerate(stair[FLIGHTS]):
        g = flight_geometry(fl, H, frame_cls)
        out.append(Surface(SURF_FLIGHT, g["f"], 0.0, g["L"], -g["W"] / 2, g["W"] / 2, g[FL_Z0], "F%d" % (i + 1), g))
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


def door_lanes(lift_records, floor_z):
    """The exit lanes (plan rectangles) of the lift doors standing on the floor at floor_z."""
    return [lifts.exit_lane(rec, AISLE, AISLE) for rec in lift_records
            if any(abs(stop["z"] - floor_z) <= RISER_TOL for stop in rec["stops"])]


def hollow_treads(s, lanes, floor_z, H):
    """A solid flight's treads over any of the lanes (plan polygons): they stay on the waist. ValueError when a
    tread's soffit there is under DOOR_H over the floor."""
    if s.kind != SURF_FLIGHT or not s.solid:
        return frozenset()
    T, hollow = s.fl["T"], set()
    for lane in lanes:
        local = [_local(s.f, x, y) for x, y in lane]
        us, vs = [p[0] for p in local], [p[1] for p in local]
        for k in range(1, s.fl["n"]):
            if min(us) < k * T - EPS and max(us) > (k - 1) * T + EPS and min(vs) < s.v1 - EPS and max(vs) > s.v0 + EPS:
                soffit = s.underside((k - 1) * T, H) - floor_z
                if soffit < H["DOOR_H"] - RISER_TOL:
                    raise ValueError("seoul_below_stair: %s tread %d stands in a lift's exit lane with %.2f under it, "
                                     "under DOOR_H %s" % (s.name, k, soffit, H["DOOR_H"]))
                hollow.add(k)
    return frozenset(hollow)


def edge_state(s, x, y, z_s, surfs, well_f, well, core_f, core, floor_z, R, reach=0.0):
    """What lies beyond a surface's edge at plan (x, y) (a probe just past it), for walking height z_s: EDGE_WALL
    (outside the well, inside the core or within `reach` of it, where a guard would stand against its face, or a
    solid mass rising beside), EDGE_JOINED (another surface within a riser, or a drop of a riser at most) or EDGE_GUARD
    (a drop of more than a riser, to the floor when nothing else is under it). Returns (state, the top below)."""
    if well is not None:
        u, v = _local(well_f, x, y)
        if not (abs(u) < well["w"] / 2 and abs(v) < well["d"] / 2):
            return EDGE_WALL, None
    if _near_core(core_f, core, x, y, reach):
        return EDGE_WALL, None
    others = [o for o in surfs if o is not s and o.kind != SURF_FLOOR and o.contains(x, y, 0.0)]
    zs = [(o, o.z_at(x, y)) for o in others]
    if any(abs(z - z_s) <= R + RISER_TOL for _, z in zs):
        return EDGE_JOINED, None
    if any(o.solid and z > z_s for o, z in zs):
        return EDGE_WALL, None
    below = [z for _, z in zs if z < z_s] + [floor_z]
    top = max(below) if below else -math.inf
    return (EDGE_GUARD if z_s - top > R + RISER_TOL else EDGE_JOINED), top


def _near_core(core_f, core, x, y, reach=0.0):
    """Whether plan (x, y) lies inside the core (the stage lift's shaft) grown by reach."""
    if core is None:
        return False
    u, v = _local(core_f, x, y)
    return abs(u) <= core["w"] / 2 + reach and abs(v) <= core["d"] / 2 + reach


def guard_reach(H):
    """How far past a surface's edge its guard and cap rail stand from the probe: the glass's half and the rail's."""
    return H["GLASS_T"] / 2 + H["CAP_RAIL_W"] / 2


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
            state, top = edge_state(s, x, y, s.z_at_u(u), surfs, *ctxs, H["STAIR_RISER"], guard_reach(H))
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
    """A flight's steps (solid to the floor, or a riser each on a sloped waist with wedges filling under each step;
    a solid flight's hollow treads on a waist of their own run), its nosings and the Led on its middle nosing."""
    g, f = s.fl, s.f
    n, R, T, L, W, z0 = g["n"], g["R"], g["T"], g["L"], g["W"], g[FL_Z0]
    slab, S, FIN = H["LANDING_SLAB"], kit.FLAG_STRUCT, kit.FIN
    waisted = [k for k in range(1, n) if not s.solid or k in s.hollow]
    for k in range(1, n):
        top = z0 + k * R
        bottom = top - R if k in waisted else s.floor_z
        em.box(f, (k - 0.5) * T, 0.0, bottom, T, W, top - bottom, FIN["wall"], "step", S)
        if k in waisted:  # the notch between the step's underside and the waist: a right angle at its top front
            em.wedge(f, (k - 0.5) * T, 0.0, z0 + (k - 2) * R, W, T, R, FIN["wall"], "step", S, yaw=90.0, roll=180.0)
    if waisted:
        a = math.atan(R / T)
        sa, ca = math.sin(a), math.cos(a)
        hp = slab * ca
        top0 = z0 - R  # the waist's top line through every step's back bottom corner
        u_tl, u_end = (waisted[0] - 1) * T, waisted[-1] * T  # the run of the waisted treads
        z_tl = top0 + u_tl * R / T
        u_br, z_br = u_end + hp * sa, top0 + u_end * R / T - hp * ca
        em.box(f, (u_tl + u_br) / 2, 0.0, (z_tl + z_br) / 2 - hp / 2, W, (u_end - u_tl) / ca, hp, FIN["wall"], "waist", S,
               yaw=90.0, roll=-math.degrees(a))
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


def _landing_with(surfs, x, y, z):
    """The landing holding plan (x, y) at walking height z (within a riser's tolerance), or None."""
    for q in surfs:
        if q.kind == SURF_LANDING and abs(q.z0 - z) <= RISER_TOL and q.contains(x, y, 0.0):
            return q
    return None


def _flight_end(s, side, end, state, surfs, ctxs, H):
    """How a flight's side (side -1 v-, +1 v+) in state EDGE_GUARD or EDGE_WALL meets the landing at its foot (end 0)
    or head (end 1): JOINT_TEE when that landing's own guarded edge crosses the side's guard line there (a
    switchback's eye), JOINT_RUN when the landing's edge runs on in line with the side in the same state (the
    spiral's outer guards, a switchback's outer wall), else JOINT_NONE."""
    probe, W = H["COPLANAR_SET"], s.fl["W"]
    u = -probe if end == 0 else s.fl["L"] + probe
    z = s.fl[FL_Z0] if end == 0 else s.fl[FL_Z1]
    if state == EDGE_GUARD:
        line = side * (W / 2 + probe + H["GLASS_T"] / 2)
        if _landing_with(surfs, *s.f.pt(u, line), z) is not None:
            return JOINT_TEE
    ld = _landing_with(surfs, *s.f.pt(u, side * (W / 2 - probe)), z)
    out = s.f.pt(u, side * (W / 2 + probe))
    if ld is None or ld.contains(*out, 0.0):
        return JOINT_NONE
    got, _ = edge_state(ld, *out, ld.z0, surfs, *ctxs, H["STAIR_RISER"], guard_reach(H))
    return JOINT_RUN if got == state else JOINT_NONE


def _flight_guard_ends(s, side, t0, t1, surfs, ctxs, H):
    """A flight guard run's glass and cap rail ends: ((glass u0, cap u0), (glass u1, cap u1)). At a crossing landing
    guard (JOINT_TEE) the flight's glass runs to that guard's glass face on the landing's side and its cap rail to
    that cap rail's face there, so the landing guard stands between them; a guard running on along the landing's edge
    (JOINT_RUN) starts a tread back, where the nosing line meets the landing, so both bands share their top and bottom
    at the joint (the house's stair, Build/Stair.luau); a head running on in line ends at the last riser line, where
    the landing's guard starts."""
    g, cs, cw = H["GLASS_T"], H["COPLANAR_SET"], H["CAP_RAIL_W"]
    L = s.fl["L"]
    lap = cw / 2 - cs - g / 2  # a crossing guard's cap rail's face past its landing's edge line
    (g0, c0), (g1, c1) = (t0 * L,) * 2, (t1 * L,) * 2
    if t0 <= EPS:
        joint = _flight_end(s, side, 0, EDGE_GUARD, surfs, ctxs, H)
        if joint == JOINT_TEE:
            g0, c0 = cs, -lap
        elif joint == JOINT_RUN and _guard_clears_foot(s, H):
            g0 = c0 = -s.fl["T"]
    if t1 >= 1.0 - EPS and _flight_end(s, side, 1, EDGE_GUARD, surfs, ctxs, H) == JOINT_TEE:
        g1, c1 = L - cs, L + lap
    return (g0, c0), (g1, c1)


def _guard_clears_foot(s, H):
    """Whether a flight's guard stands to its full height at its foot under the head (else the head clips it there,
    and the landing's guard keeps the tread a guard running on in line would take)."""
    return s.head - H["BALUSTRADE_H"] - H["CAP_RAIL_H"] >= s.nose(0.0)


def _head_clip(s, u, line, slope, H):
    """Where a flight guard stops under the upper floor: its cap rail's top meets the head there, unless the guard's
    outside lies in the upper floor's opening (s.opening), which leaves that edge to the stair. None: no clip."""
    uc = (s.head - H["BALUSTRADE_H"] - H["CAP_RAIL_H"] - s.nose(0.0)) / slope
    if uc >= u:
        return None
    if s.opening is not None and s.opening(*s.f.pt((uc + u) / 2, line)):
        return None
    return uc


def _flight_guards(em, s, states, surfs, ctxs, kit, H):
    """A flight's sloped glass guards and cap rails (CAP_RAIL_H plumb, so they meet the level landing rails' tops and
    bottoms) on its open sides."""
    g, cs, cw, ch = H["GLASS_T"], H["COPLANAR_SET"], H["CAP_RAIL_W"], H["CAP_RAIL_H"]
    R, slab, bal = H["STAIR_RISER"], H["LANDING_SLAB"], H["BALUSTRADE_H"]
    S, FIN = kit.FLAG_STRUCT, kit.FIN
    slope = s.fl["R"] / s.fl["T"]
    for name, segs in states.items():
        side = -1.0 if name == "v-" else 1.0
        vc = side * (s.fl["W"] / 2 + cs + g / 2)
        for t0, t1, _, _, top in runs(segs, EDGE_GUARD):
            (g0, c0), (g1, c1) = _flight_guard_ends(s, side, t0, t1, surfs, ctxs, H)
            if top is not None:  # the band's foot stays on what is under it
                lift = (top + R + slab - s.nose(0.0)) / slope
                g0, c0 = max(g0, lift), max(c0, lift)
            clip = _head_clip(s, c1, vc, slope, H)
            if clip is not None:  # nothing over the head: the cap rail's top meets it at the clip
                g1, c1 = min(g1, clip), min(c1, clip)
            band(em, s.f, g0, g1, s.nose(g0) - R - slab, slope, R + slab + bal, vc, g, FIN["glass"], COMP_GUARD, S)
            band(em, s.f, c0, c1, s.nose(c0) + bal, slope, ch, vc, cw, FIN["trim"], COMP_CAPRAIL, S)


def _landing_guard_end(s, edge, run, end, states, order, surfs, ctxs, H):
    """One end of a landing guard run: (glass extension, cap rail extension, cap rail bottom z or None, glass top z or
    None). The guard stops on the shaft's face, runs through a free corner, stops between the flight guards beside it
    (its glass at their glass faces, its cap rail at their cap rails' faces, the cap rail's bottom theirs at its plane,
    the glass's top their cap rail's lowest over the glass), and yields a tread to a flight leaving in line, whose
    guard starts there."""
    g, cs, cw = H["GLASS_T"], H["COPLANAR_SET"], H["CAP_RAIL_W"]
    name, a, b, o = edge
    t0, t1, i0, i1, _ = run
    L = math.hypot(b[0] - a[0], b[1] - a[1])
    segs = states[name]
    at_corner = i0 == 0 if end == 0 else i1 == len(segs) - 1
    nb = order[order.index(name) - 1] if end == 0 else order[(order.index(name) + 1) % 4]
    nb_guarded = at_corner and states[nb][-1 if end == 0 else 0][2] == EDGE_GUARD
    sgn = -1 if end == 0 else 1
    corner = _edge_point(a, b, L, (t0, t1)[end] * L + sgn * (cs + g))
    _, _, core_f, core, _ = ctxs
    if _near_core(core_f, core, *s.f.pt(corner[0] + o[0] * (cs + g), corner[1] + o[1] * (cs + g))):
        return 0.0, 0.0, None, None     # the guard stops on the shaft's face
    if nb_guarded:  # a free corner: the edge ending there runs through it
        return (cs + g, cs + g / 2 + cw / 2, None, None) if end == 1 else (cs, cs + g / 2 - cw / 2, None, None)
    if not at_corner:
        idx = i0 - 1 if end == 0 else i1 + 1
        fl = _beside_flight(s, a, b, o, sum(segs[idx][:2]) / 2, surfs, cs)
        if fl is not None:
            plane = _edge_point(a, b, L, (t0, t1)[end] * L)
            u = _local(fl.f, *s.f.pt(plane[0] + o[0] * (cs + g / 2), plane[1] + o[1] * (cs + g / 2)))[0]
            zc = fl.nose(u) + H["BALUSTRADE_H"]
            return -(cs + g), -(cs + g / 2 + cw / 2), zc, zc - g / 2 * fl.fl["R"] / fl.fl["T"]
        return 0.0, 0.0, None, None
    fl = _departs_in_line(s, a, b, o, end, surfs, cs)
    if fl is not None and _guard_clears_foot(fl, H):
        return -fl.fl["T"], -fl.fl["T"], None, None
    return 0.0, 0.0, None, None


def _departs_in_line(s, a, b, o, end, surfs, probe):
    """The flight leaving landing s whose side runs on in line with edge a -> b past its corner at end (0: a, 1: b),
    or None."""
    L = math.hypot(b[0] - a[0], b[1] - a[1])
    du, dv = (b[0] - a[0]) / L, (b[1] - a[1]) / L
    base, sgn = (a, -1.0) if end == 0 else (b, 1.0)
    pu, pv = base[0] + sgn * du * probe, base[1] + sgn * dv * probe
    p_in = s.f.pt(pu - o[0] * probe, pv - o[1] * probe)
    p_out = s.f.pt(pu + o[0] * probe, pv + o[1] * probe)
    for q in surfs:
        if q.kind == SURF_FLIGHT and abs(q.fl[FL_Z0] - s.z0) <= RISER_TOL and q.contains(*p_in, 0.0) \
                and not q.contains(*p_out, 0.0):
            return q
    return None


def _landing_guards(em, s, states, surfs, ctxs, kit, H):
    """A landing's glass guards and cap rails on its open edges (EDGE_GUARD runs): level, or between two flight guards
    at different heights (a switchback's eye) a cap rail ramped from one's cap rail to the other's over glass filled up
    to it."""
    g, cs, R, slab, bal = H["GLASS_T"], H["COPLANAR_SET"], H["STAIR_RISER"], H["LANDING_SLAB"], H["BALUSTRADE_H"]
    if s.z0 + bal + H["CAP_RAIL_H"] > s.head + RISER_TOL:
        return  # the upper floor's opening guards its own edges
    order = [e[0] for e in edges(s)]
    for edge in edges(s):
        name, a, b, o = edge
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        for run in runs(states[name], EDGE_GUARD):
            e0 = _landing_guard_end(s, edge, run, 0, states, order, surfs, ctxs, H)
            e1 = _landing_guard_end(s, edge, run, 1, states, order, surfs, ctxs, H)
            top = run[4]
            zb = s.z0 - slab - R if top is None else max(s.z0 - slab - R, top)
            off = cs + g / 2
            ends = [(p[0] + o[0] * off, p[1] + o[1] * off) for p in (
                _edge_point(a, b, L, run[0] * L - e0[0]), _edge_point(a, b, L, run[1] * L + e1[0]),
                _edge_point(a, b, L, run[0] * L - e0[1]), _edge_point(a, b, L, run[1] * L + e1[1]))]
            beside = [(e[2], e[3]) for e in (e0, e1) if e[2] is not None]
            if len(beside) == 2:
                zc = beside
            else:  # one flight beside: its cap rail's height for the whole run; none: the landing's own
                zc = [beside[0] if beside else (s.z0 + bal, s.z0 + bal)] * 2
            _guard_run(em, s.f, ends, zb, zc, kit, H)


def _guard_run(em, f, ends, zb, zc, kit, H):
    """A landing guard's glass and cap rail along one run: ends = glass start, glass end, cap start, cap end (frame f's
    u, v, on the guard's plane), zb the glass's foot, zc (cap rail bottom, glass top) at its start and end. Between
    two heights the cap rail ramps and the glass fills up to it: a wedge under the ramp and, past the cap rail's high
    end, a strip up to the cap rail beside it."""
    g, cw, ch = H["GLASS_T"], H["CAP_RAIL_W"], H["CAP_RAIL_H"]
    S, FIN = kit.FLAG_STRUCT, kit.FIN
    gs, ge, cs0, ce = ends
    if zc[0][0] > zc[1][0]:  # the ramp's frame runs up its rise
        gs, ge, cs0, ce, zc = ge, gs, ce, cs0, (zc[1], zc[0])
    (lo_c, lo_g), (hi_c, hi_g) = zc
    _straight(em, f, gs, ge, zb, lo_g - zb, g, FIN["glass"], COMP_GUARD, S)
    if hi_c - lo_c <= RISER_TOL:
        _straight(em, f, cs0, ce, lo_c, ch, cw, FIN["trim"], COMP_CAPRAIL, S)
        return
    yaw = math.degrees(math.atan2(ce[1] - cs0[1], ce[0] - cs0[0]))
    rf = kit.sub_frame(f, cs0[0], cs0[1], yaw)
    lc = math.hypot(ce[0] - cs0[0], ce[1] - cs0[1])
    lg = _local(rf, *f.pt(*ge))[0]   # the glass's high end past the cap rail's
    em.wedge(rf, lc / 2, 0.0, lo_g, g, lc, hi_c - lo_g, FIN["glass"], COMP_GUARD, S, yaw=90.0)
    if lg - lc > EPS:
        em.box(rf, (lc + lg) / 2, 0.0, lo_g, lg - lc, g, hi_g - lo_g, FIN["glass"], COMP_GUARD, S)
    band(em, rf, 0.0, lc, lo_c, (hi_c - lo_c) / lc, ch, 0.0, cw, FIN["trim"], COMP_CAPRAIL, S)


def _guards(em, s, states, surfs, ctxs, kit, H):
    """The glass guards and their cap rails on a surface's open edges (EDGE_GUARD runs)."""
    if s.kind == SURF_FLIGHT:
        _flight_guards(em, s, states, surfs, ctxs, kit, H)
    else:
        _landing_guards(em, s, states, surfs, ctxs, kit, H)


def _edge_point(a, b, L, s):
    return (a[0] + (b[0] - a[0]) * s / L, a[1] + (b[1] - a[1]) * s / L)


def _beside_flight(s, a, b, o, t, surfs, probe):
    """The flight just outside edge a -> b of s at t along it, or None."""
    u, v = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
    x, y = s.f.pt(u + o[0] * probe, v + o[1] * probe)
    return next((q for q in surfs if q.kind == SURF_FLIGHT and q.contains(x, y, 0.0)), None)


def _straight(em, f, p0, p1, z0, h, thick, finish, comp, flags):
    """A level box from p0 to p1 (frame f's u, v), thick across, z0 to z0 + h."""
    L = math.hypot(p1[0] - p0[0], p1[1] - p0[1])
    if L <= EPS:
        return None
    yaw = math.degrees(math.atan2(p1[1] - p0[1], p1[0] - p0[0]))
    return em.box(f, (p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2, z0, L, thick, h, finish, comp, flags, yaw=yaw)


def _rails(em, s, states, surfs, ctxs, kit, H):
    """The brass wall rail on each walled run of a flight's sides and a landing's edges: a CAP_RAIL_W by CAP_RAIL_H
    rail (CAP_RAIL_H plumb on a flight) with its top BALUSTRADE_H over the nosing line, standing FIT_OFF off the
    wall's banded face with a rail's width of hand room behind it, on brackets. Corners of a landing's walled edges meet
    flush (the earlier edge stops at the later one's back face); a flight leaving along a landing's wall in line
    (JOINT_RUN) starts its rail a tread back, where its nosing line meets the landing, and the landing's rail yields
    that tread, so the two meet top to top and bottom to bottom, as they do at the head of the flight arriving."""
    cw, ch, bal, fit = H["CAP_RAIL_W"], H["CAP_RAIL_H"], H["BALUSTRADE_H"], H["FIT_OFF"]
    gap = cw  # why: a hand's room behind the rail, the rail's own width
    inset = fit + gap + cw / 2  # the rail's centre in from the wall face
    D, FIN = kit.FLAGS_DECOR, kit.FIN
    if s.kind == SURF_FLIGHT:
        slope = s.fl["R"] / s.fl["T"]
        for name, segs in states.items():
            side = -1.0 if name == "v-" else 1.0
            vc = side * (s.fl["W"] / 2 - inset)
            for t0, t1, _, _, _ in runs(segs, EDGE_WALL):
                u0, u1 = t0 * s.fl["L"], t1 * s.fl["L"]
                if t0 <= EPS and _flight_end(s, side, 0, EDGE_WALL, surfs, ctxs, H) == JOINT_RUN:
                    u0 = -s.fl["T"]
                u1 = min(u1, (s.head - bal - s.nose(0.0)) / slope)  # nothing over the well's head
                if u1 - u0 <= 2 * cw:
                    continue
                band(em, s.f, u0, u1, s.nose(u0) + bal - ch, slope, ch, vc, cw, FIN["trim"], "rail", D)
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
            for end, at_corner, walled in ((0, i0 == 0, prev_w), (1, i1 == m - 1, next_w)):
                fl = None if walled or not at_corner else _departs_in_line(s, a, b, o, end, surfs,
                                                                           H["COPLANAR_SET"])
                if fl is not None:  # yield a tread to the rail of the flight leaving in line
                    s0, s1 = (s0 + fl.fl["T"], s1) if end == 0 else (s0, s1 - fl.fl["T"])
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
    out.append((side, pos, first.fl["W"], first.fl[FL_Z0], END_FOOT))
    if last.fl[FL_Z1] + H["DOOR_H"] <= well["z1"] + RISER_TOL:
        a, b = last.f.pt(0.0, 0.0), last.f.pt(last.fl["L"], 0.0)
        side, pos = _ray_hit(well, wf, b, (b[0] - a[0], b[1] - a[1]))
        out.append((side, pos, last.fl["W"], last.fl[FL_Z1], END_HEAD))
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
    if well.get("beside") or well.get("openings"):
        exits = []   # the corridors beside it or ending on it carry its openings
    z0, z1 = well["z0"], well["z1"]
    if not in_pit:
        _slab(em, wf, well, t, base - slab, slab, FIN["slab"], "slab", S)
        em.box(wf, 0.0, 0.0, base, well["w"], well["d"], ft, FIN["floor"], "floor", S)
    beside = {}
    for b in well.get("beside", ()):
        beside.setdefault(b["side"], []).append(b)
    geo = {  # side: (start, end, the start's offset along the side from its centre, inward yaw)
        "v-": ((-hw - t, -hd - t / 2), (hw + t, -hd - t / 2), hw + t, 90.0),
        "v+": ((-hw - t, hd + t / 2), (hw + t, hd + t / 2), hw + t, -90.0),
        "u-": ((-hw - t / 2, -hd), (-hw - t / 2, hd), hd, 0.0),
        "u+": ((hw + t / 2, -hd), (hw + t / 2, hd), hd, 180.0),
    }
    for side, (p0, p1, off, _) in geo.items():
        ops = [(pos + off, width, zs - base + H["DOOR_H"], zs - base) for sd, pos, width, zs, _ in exits if sd == side]
        ops += [(o["s"] + off, o["width"], o["z"] - base + o["height"], o["z"] - base)
                for o in well.get("openings", ()) if o["side"] == side]
        _check_openings(ops, side, stair["name"])
        for za, zb in _uncovered(base, z1, beside.get(side, ())):
            kit.wall(em.w, wf, p0[0], p0[1], p1[0], p1[1], za, zb - za, t, finish=FIN["wall"], model=em.model,
                     openings=[(o[0], o[1], o[2] - (za - base), o[3] - (za - base)) for o in ops
                               if o[3] < zb - base and o[2] > za - base],
                     bands=WELL_BANDS, face=(z0 - za, z1 - za))
    _crown(em, wf, stair["name"], well, geo, kit, t)
    for sp in well.get(SPINE, ()):
        # on the well's finished floor (the floor runs under it), board-formed as the well's walls
        kit.wall(em.w, wf, sp[SP_S0], sp[SP_V], sp[SP_S1], sp[SP_V], z0, sp[SP_Z] - z0, t, finish=FIN["wall"],
                 model=em.model, bands=WELL_BANDS)
    if not any(e[4] == END_HEAD for e in exits):
        ceiling = False
    else:
        ceiling = True
        _slab(em, wf, well, t, z1, slab, FIN["ceiling"], "ceiling", S)
    for side, pos, width, zs, end in exits:
        _, _, _, inward = geo[side]
        face = (-hw if side == "u-" else hw) if side[0] == "u" else (-hd if side == "v-" else hd)
        fu, fv = (face, pos) if side[0] == "u" else (pos, face)
        top = zs + H["DOOR_H"] + H["SIGN_OVER_HEAD"]
        kit.sign(em.w, wf, fu, fv, top + 1.5 * H["EXIT_SIGN_H"], inward, kit.EXIT_KO, kit.EXIT_EN, model=em.model,
                 style=kit.STYLE_EXIT, off=H["FIT_OFF"])
        if end == END_FOOT:
            ph = plate_h(H)
            zc = top + 1.5 * ph
            if zc + ph / 2 > z1:
                _warn("%s: no wall over the foot exit for its level plate" % stair["name"])
                continue
            ot = beside[side][0]["t"] if side in beside else t   # the plate on that wall's outer face
            out_u, out_v = (face + (-ot if side == "u-" else ot), pos) if side[0] == "u" else \
                (pos, face + (-ot if side == "v-" else ot))
            ko, en = _level_name(levels, stair[FLIGHTS][-1][FL_Z1])
            kit.sign(em.w, wf, out_u, out_v, zc, inward + 180.0, ko, en, model=em.model, off=H["FIT_OFF"])
    kit.interior_zone(em.w, wf, -hw, -hd, hw, hd, z0, z1, model=em.model)
    return wf, ceiling


def _crown(em, wf, name, well, geo, kit, t):
    """The well's crown (module docstring): each entry's stretch of its side's wall raised from the well's z1 to its z,
    board-formed on from the well's courses."""
    z0, z1 = well["z0"], well["z1"]
    for c in well.get(CROWN, ()):
        p0, p1, off, _ = geo[c["side"]]
        if c["side"][0] == "v":
            a, b = (c["s0"], p0[1]), (c["s1"], p0[1])
        else:
            a, b = (p0[0], c["s0"]), (p0[0], c["s1"])
        if c["z"] <= z1 + EPS or c["s1"] - c["s0"] <= EPS or not -off - EPS <= c["s0"] < c["s1"] <= off + EPS:
            raise ValueError("seoul_below_stair: %s's crown on its %s side isn't over its wall" % (name, c["side"]))
        kit.wall(em.w, wf, a[0], a[1], b[0], b[1], z1, c["z"] - z1, t, finish=kit.FIN["wall"], model=em.model,
                 bands=WELL_BANDS, face=(z0 - z1, c["z"] - z1))


def spine_core(well, t, frame_cls):
    """The well's spine (module docstring) as a core rect (its frame and {w, d}), whose faces the edges read as walls;
    (None, None) without one. A well has at most one spine."""
    spines = well.get(SPINE, ())
    if not spines:
        return None, None
    if len(spines) > 1:
        raise ValueError("seoul_below_stair: a well has at most one spine, got %d" % len(spines))
    sp = spines[0]
    wf = frame_cls(well["cx"], well["cy"], 0.0, well["yaw"])
    x, y = wf.pt((sp[SP_S0] + sp[SP_S1]) / 2, sp[SP_V])
    return frame_cls(x, y, 0.0, well["yaw"]), dict(w=sp[SP_S1] - sp[SP_S0], d=t)


def _uncovered(z0, z1, covers):
    """The parts of z0..z1 a side's beside records leave to the stair's own wall: [(za, zb)]."""
    out = [(z0, z1)]
    for c in covers:
        out = [p for a, b in out for p in ((a, min(b, c["z0"])), (max(a, c["z1"]), b)) if p[1] - p[0] > EPS]
    return out


def _slab(em, wf, well, t, z, thick, finish, component, flags):
    """A slab over the well's clear rect and its walls, stopping at the clear face on a side whose height at the
    slab another element's wall covers (beside)."""
    pad = {side: t for side in ("u-", "u+", "v-", "v+")}
    for b in well.get("beside", ()):
        if b["z0"] <= z + EPS and z + thick <= b["z1"] + EPS:
            pad[b["side"]] = 0.0
    u0, u1 = -well["w"] / 2 - pad["u-"], well["w"] / 2 + pad["u+"]
    v0, v1 = -well["d"] / 2 - pad["v-"], well["d"] / 2 + pad["v+"]
    em.box(wf, (u0 + u1) / 2, (v0 + v1) / 2, z, u1 - u0, v1 - v0, thick, finish, component, flags)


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


def _landing_dress(em, s, states, surfs, ceiling_z, levels, kit, H, core_f=None, core=None):
    """A landing's level plate on its first walled run long enough (else on the core's face beside the flight arriving
    at it, as the spiral's round the stage lift), and its downlight under the flat soffit over it. Returns the
    lights."""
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
    match = [q for q in levels if abs(q[0] - s.z0) <= H["STAIR_RISER"] / 2]
    zp = plate_z(s.z0, s.head, H)
    if zp is None:
        return lit  # by rule (plate_z): no wall under the head clear of the rail and the floor takes a plate
    for name, a, b, o in edges(s):
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        for t0, t1, _, _, _ in runs(states[name], EDGE_WALL):
            if (t1 - t0) * L < H["LOWER_TILE"] / 2:
                continue  # why: a plate wants a quarter slate tile of wall each side of its middle
            p = _edge_point(a, b, L, (t0 + t1) / 2 * L)
            ko, en = (match[0][1], match[0][2]) if match else _level_name(levels, s.fl_top)
            kit.sign(em.w, s.f, p[0], p[1], zp, math.degrees(math.atan2(-o[1], -o[0])), ko, en,
                     model=em.model, off=H["FIT_OFF"])
            return lit
    if _core_plate(em, s, surfs, core_f, core, levels, match, zp, kit, H):
        return lit
    _warn("%s %s: no wall long enough for its level plate" % (s.stair, s.name))
    return lit


def plate_h(H):
    """A level plate's line: one line of SIGN_LINE at SIGN_LEADING and its share of the margin (kit.sign's plate)."""
    return H["SIGN_LINE"] * H["SIGN_LEADING"] + H["SIGN_MARGIN"]


def plate_z(z, head, H):
    """A landing's level plate's middle (its two lines' joint) for a landing at z under a head (the upper floor's
    underside): AVATAR_H over the landing; under a head too low for that, as high as the head leaves a margin over the
    plate; where that would cross the wall rail (its top BALUSTRADE_H over the landing), under the rail by a margin.
    None, by rule, when even that plate would come within a margin of the landing (a landing at the head, in the upper
    floor's opening, has no wall under the head): the upper floor's own signs name that level."""
    ph, m = plate_h(H), H["SIGN_MARGIN"]
    zp = z + H["AVATAR_H"]
    if zp + ph + m <= head + RISER_TOL:
        return zp
    zp = head - m - ph
    rail_lo, rail_hi = z + H["BALUSTRADE_H"] - H["CAP_RAIL_H"], z + H["BALUSTRADE_H"]
    if zp - ph < rail_hi + m and zp + ph > rail_lo - m:
        zp = rail_lo - m - ph
    return zp if zp - ph >= z + m else None


def _core_plate(em, s, surfs, core_f, core, levels, match, zp, kit, H):
    """The landing's level plate on the core's face the flight arriving at it runs along (the flight leaving it at the
    foot), pulled in from the corner by its half width and FIT_OFF, centred at zp (plate_z). Whether there was one to
    place it on."""
    flights = [q for q in surfs if q.kind == SURF_FLIGHT]
    arriving = [q for q in flights if abs(q.fl[FL_Z1] - s.z0) <= RISER_TOL]
    leaving = [q for q in flights if abs(q.fl[FL_Z0] - s.z0) <= RISER_TOL]
    below = sorted((q for q in flights if q.fl[FL_Z1] < s.z0), key=lambda q: q.fl[FL_Z1])
    if core is None or not (arriving or leaving or below):
        return False
    # the flight arriving (or the one below, under a top step that is the upper floor's edge), else the one leaving
    fl, end = (arriving[0], 1.0) if arriving else ((leaving[0], 0.0) if leaving else (below[-1], 1.0))
    u, v = _local(core_f, *fl.f.pt(end * fl.fl["L"], 0.0))
    hw, hd, inset = core["w"] / 2, core["d"] / 2, H["SIGN_W"] / 2 + H["FIT_OFF"]
    if abs(u) - hw >= abs(v) - hd:      # the flight runs along a u face
        pu, pv, yaw = math.copysign(hw, u), max(-hd + inset, min(hd - inset, v)), 0.0 if u > 0 else 180.0
    else:
        pu, pv, yaw = max(-hw + inset, min(hw - inset, u)), math.copysign(hd, v), 90.0 if v > 0 else -90.0
    ko, en = (match[0][1], match[0][2]) if match else _level_name(levels, s.fl_top)
    kit.sign(em.w, core_f, pu, pv, zp, yaw, ko, en, model=em.model, off=H["FIT_OFF"])
    return True


def _head_opening(stair, flights, H, frame_cls):
    """Whether a plan point lies in the upper floor's opening over a switchback arriving through its well's head: the
    well behind its last flight's head line, on the last flight's side of a spine (the plaza's and the lobbies' heads;
    the upper floor covers the rest).
    None for any other stair, whose upper floor's opening this module doesn't know."""
    well = stair.get("well")
    last = flights[-1]
    if stair["kind"] != KIND_SWITCHBACK or well is None or \
            last.fl[FL_Z1] + H["DOOR_H"] <= well["z1"] + RISER_TOL:
        return None
    wf = frame_cls(well["cx"], well["cy"], 0.0, well["yaw"])
    spine = well.get(SPINE, ())
    v_last = _local(wf, *last.f.pt(0.0, 0.0))[1]

    def inside(x, y):
        u, v = _local(wf, x, y)
        beyond = bool(spine) and (v - spine[0][SP_V]) * (v_last - spine[0][SP_V]) <= 0.0
        return abs(u) < well["w"] / 2 and abs(v) < well["d"] / 2 and _local(last.f, x, y)[0] < last.fl["L"] and \
            not beyond
    return inside


def _stair(w, kit, H, stair, counter, in_pit, levels, lift_records=()):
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
    opening = _head_opening(stair, flights, H, frame_cls)
    for s in surfs:
        s.floor_z, s.stair, s.fl_top = floor_z, stair["name"], flights[-1].fl[FL_Z1]
        s.head = well["z1"] if well is not None else stair.get(KEY_HEAD, math.inf)
        s.opening = opening
    settle(surfs, floor_z, H)
    lanes = door_lanes(lift_records, floor_z)
    for s in surfs:
        s.hollow = hollow_treads(s, lanes, floor_z, H)
    well_f = frame_cls(well["cx"], well["cy"], 0.0, well["yaw"]) if well is not None else None
    core_f = frame_cls(core["cx"], core["cy"], 0.0, core["yaw"]) if core is not None else None
    if core is None and well is not None:
        core_f, core = spine_core(well, H["CORE_WALL"], frame_cls)    # the spine's faces are the flights' walls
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
            lights += _landing_dress(em, s, states, surfs, ceiling_z, levels, kit, H, core_f, core)
        _guards(em, s, states, surfs, ctxs, kit, H)
        _rails(em, s, states, surfs, ctxs, kit, H)
    return model, lights


# ---------------------------------------------------------------- the stage pit's ring (its parts: seoul_below_pit)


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


# ---------------------------------------------------------------- entry


def _in_pit(stair, pit, rg):
    return _rect_in_pit(stair.get("well"), pit, rg)


def _rect_in_pit(well, pit, rg):
    """Whether a rect {cx, cy, yaw, w, d} lies inside the pit wall's inner face."""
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


def _is_edge_step(fl):
    return int(fl[FL_RISERS]) == 1 and math.dist(fl[FL_A], fl[FL_B]) <= EPS


def _without_edge_steps(stair):
    """The stair without its single-riser flights of no run, a step onto the upper floor whose riser is that floor's
    own edge (the spiral's last step onto s2's deck), and without a landing at such a step's top, which is that floor:
    there is nothing of this module's to build there."""
    flights = [fl for fl in stair[FLIGHTS] if not _is_edge_step(fl)]
    tops = [fl[FL_Z1] for fl in stair[FLIGHTS] if _is_edge_step(fl)]
    landings = [ld for ld in stair.get("landings", []) if not any(abs(ld["z"] - z) <= RISER_TOL for z in tops)]
    return dict(stair, **{FLIGHTS: flights}, landings=landings)


def pit_cores(layout):
    """The cores (the stage lift's shaft) of the stairs standing inside the Pit: the pit floor's holes."""
    pit = layout.get("Pit")
    if pit is None:
        return []
    rg = ring(pit)
    return [st["core"] for st in layout.get("Stairs", []) if _rect_in_pit(st.get("core"), pit, rg)]


def build(ctx, layout, w, kit):
    """Every Stair record into w: a model per stair, named for its record (seoul_below_pit builds the pit round the
    stage's spiral)."""
    H = _house(kit)
    counter = {}
    levels = _levels(layout)
    pit = layout.get("Pit")
    rg = ring(pit) if pit is not None else None
    for stair in layout.get("Stairs", []):
        stair = _without_edge_steps(stair)
        _stair(w, kit, H, stair, counter, _in_pit(stair, pit, rg), levels, layout.get("Lifts", ()))
