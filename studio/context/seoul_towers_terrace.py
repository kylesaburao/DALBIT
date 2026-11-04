#!/usr/bin/env python3
"""The foot ring's terrace, its hall and the lobby's open stair, their rows (brief 42, s4; answers 96 to 98, 104 to
107 and 117): seoul_towers_lobby_design.build_design_lobby calls build_terrace for each design tower. The plan is
seoul_towers_terrace_plan's; the checks are seoul_towers_terrace_checks'. Rows through s1's writer; placement only
through ctx, the tower record, the lobby's plan and the lift layout.

What it builds, in the Model `Terrace` (stream default) of the tower's Persistent model, and the stair under the Lobby:
- Terrace.Guard: the Sky Garden's guard (stone shoe, glass, brass rail; answer 98) along the terrace's outer edge, and
  round the stair's well in the hall; every run through Kit.Joint.plan's rule (seoul_towers_terrace_joint), so the
  members meet flush at each facet's turn and stop on the terrace's end cuts.
- Terrace.Planting: the planter strip inside the guard (concrete, its foliage up to the rail's height), the shrub beds
  in the bays, the planter trees (seoul_towers_lobby.tree's: pot, stems, foliage) every TREE_STEP.
- Terrace.Seating: the Sky Garden's benches (seoul_towers_sky.bench: stone legs, oak slats, a Seat per SEAT_PITCH) in
  the bays facing out, their backs FLOAT_GAP and more off the glass; the bollards (post, Glow lens with a
  GardenBollard light, cap) at the walk's edge.
- Terrace.Shell: the hall's stone floor on the lobby's ceiling (cut round the shafts, the well and the megacolumns),
  its oak ceiling under the next floor line (over the shafts and the well), the core's skin, a downlight every HALL_LIGHT_STEP from the lift hall to
  the door and over the stair's head.
- Terrace.Door: the glass door's jambs and head inside the facade's glass and its two leaves parked beside it (the
  facade's own cut is the facade's: the Terraces row's door).
- Terrace.LiftLobby: seoul_towers_lift's landing at floor key Terrace (answer 104: storey 3), the bank's third stop.
- Lobby.Stair: the open stair (treads, landing, spine wall and its guards).

API
    build_terrace(ctx, rows, tower, ids, plan, lay, site, lobby, st) -> (Lifts row, door row): st the stair's plan
        (stair_plan), whose well the lobby's ceiling leaves open; lobby the Lobby model's index
    stair_plan(plan, lay, zone, site, spots, tower) -> the stair, for the lobby's ceiling before its rows
    FLOOR_TERRACE, M_TERRACE, M_STAIR, ROLE and the rest: seoul_towers_terrace_names'
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_lobby as L  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_sky as SKY  # noqa: E402
import seoul_towers_terrace_joint as J  # noqa: E402
import seoul_towers_terrace_names as N  # noqa: E402
import seoul_towers_terrace_plan as TP  # noqa: E402
from seoul_towers_layout import (  # noqa: E402
    DOWN_FACE, DOWNLIGHT, DN, FIN2_D, FIN2_W, FIN_BARK, FIN_BRASS, FIN_CONCRETE, FIN_FIN, FIN_FOLIAGE, FIN_GLASS,
    FIN_GLOW, FIN_OAK, FIN_STAINLESS, FIN_STONE, GLASS_T, GROUP, LIGHT_DOWN, PATH_SEP, RECESS, S, SET, box_at, ccw,
    plate, region_plate, vlen, vsub, vunit)
from seoul_towers_lift import lift_lobby  # noqa: E402

FLOOR_TERRACE, M_TERRACE, M_STAIR, ROLE, N_BOLLARD = N.FLOOR_TERRACE, N.M_TERRACE, N.M_STAIR, N.ROLE, N.N_BOLLARD
M_GUARD, M_PLANTING, M_SEATING, M_SHELL, M_DOOR = N.M_GUARD, N.M_PLANTING, N.M_SEATING, N.M_SHELL, N.M_DOOR
COMPONENT_TERRACE = N.COMPONENT_TERRACE
LIGHT_BOLLARD = SR.LIGHT_KIT + "GardenBollard"   # Kit.Light.GardenBollard: the Sky Garden's bollards'
HALL_LIGHT_STEP = TP.TREE_STEP                   # the hall's downlights: a tree step apart, lift hall to door


# ---------------------------------------------------------------------------------------------------- models
def _models(rows, tower, ids):
    placement = tower["key"] + PATH_SEP + M_TERRACE
    terrace = rows.model(M_TERRACE, tower["model"], SR.STREAM_DEFAULT, attrs={
        ST.ATTR_SOURCE: ids.next(ROLE["floor"]), ST.ATTR_GROUP: GROUP, ST.ATTR_COMPONENT: COMPONENT_TERRACE,
        ST.ATTR_PLACEMENT: placement})
    sub = {name: rows.model(name, terrace, SR.STREAM_DEFAULT)
           for name in (M_SHELL, M_GUARD, M_PLANTING, M_SEATING, M_DOOR)}

    def meta(role, model):
        return dict(meta=rows.meta(ids.next(role), GROUP, role, placement), model=sub[model])

    return terrace, meta


# ---------------------------------------------------------------------------------------------------- joint runs
def _guard_layers(z):
    """The Sky Garden's guard over a floor at z: (across, z0, z1, finish) per layer, shoe to rail."""
    rail0 = z + TP.GUARD_H - TP.GUARD_RAIL_H
    return ((TP.GUARD_W, z, z + TP.SHOE_H, FIN_STONE), (TP.GUARD_GLASS, z + TP.SHOE_H, rail0, FIN_GLASS),
            (TP.GUARD_RAIL, rail0, z + TP.GUARD_H, FIN_BRASS))


def _end_spec(plan, p):
    """A run's end at p: on a terrace end cut, stopped on it (an angled abutment of no width); else free."""
    for nrm, c in TP.end_cuts(plan):
        if abs(nrm[0] * p[0] + nrm[1] * p[1] - c) < SET:
            return {J.ABUT: 0.0, J.ALONG: (-nrm[1], nrm[0], 0.0)}
    return J.FREE


def outer_guard(rows, plan, keep, kw):
    """The guard's three layers along its band's middle, broken round the keep-outs."""
    o0, o1 = TP.bands()[TP.BAND_GUARD]
    for run in TP.chain_runs(plan, (o0 + o1) / 2, keep, TP.GUARD_W / 2):
        for across, z0, z1, finish in _guard_layers(TP.TERRACE_Z):
            pieces = J.plan(run, {J.ACROSS: across, J.Z0: z0, J.Z1: z1}, start=_end_spec(plan, run[0]),
                            finish=_end_spec(plan, run[-1]))
            J.emit(rows, pieces, finish=finish, flags=S, **kw)


def planter_strip(rows, plan, keep, kw):
    """The planter strip inside the guard: a concrete body, its foliage inside a rim up to the guard's height."""
    o0, o1 = TP.bands()[TP.BAND_PLANTER]
    z = TP.TERRACE_Z
    for run in TP.chain_runs(plan, (o0 + o1) / 2, keep, TP.PLANTER_BAND / 2):
        start, finish = _end_spec(plan, run[0]), _end_spec(plan, run[-1])
        for across, z0, z1, fin, flags in ((TP.PLANTER_BAND, z, z + TP.PLANTER_H, FIN_CONCRETE, S),
                                           (TP.PLANTER_BAND - 2 * TP.PLANTER_RIM, z + TP.PLANTER_H,
                                            z + TP.PLANTER_H + TP.SHRUB_H, FIN_FOLIAGE, "")):
            J.emit(rows, J.plan(run, {J.ACROSS: across, J.Z0: z0, J.Z1: z1}, start=start, finish=finish),
                   finish=fin, flags=flags, **kw)


# ---------------------------------------------------------------------------------------------------- the bays
def bed(rows, quad, kw):
    """A shrub bed: its concrete body to PLANTER_H, its foliage inset by the rim up to the guard's height."""
    z = TP.TERRACE_Z
    yaw = _yaw_long(quad)
    plate(rows, quad, z, z + TP.PLANTER_H, yaw, finish=FIN_CONCRETE, flags=S, **kw)
    inner = ccw(TP.DL.offset(ccw(quad), -TP.PLANTER_RIM))
    plate(rows, inner, z + TP.PLANTER_H, z + TP.PLANTER_H + TP.SHRUB_H, yaw, finish=FIN_FOLIAGE, **kw)


def _yaw_long(poly):
    n = len(poly)
    a, b = max(((poly[k], poly[(k + 1) % n]) for k in range(n)), key=lambda e: vlen(vsub(e[1], e[0])))
    return math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))


def tree(rows, p, t, kw):
    """seoul_towers_lobby.tree's planter tree at the terrace's floor: its pot, STEMS stems of TREE_LEVELS segments
    leaning out and a foliage cube on each joint and tip."""
    z = TP.TERRACE_Z
    yaw = math.degrees(math.atan2(t[1], t[0]))
    pot, rim = TP.TREE_POT, TP.PLANTER_RIM
    rows.box(p[0], p[1], z + TP.PLANTER_H / 2, pot, pot, TP.PLANTER_H, yaw, finish=FIN_CONCRETE, **kw)
    rows.box(p[0], p[1], z + TP.PLANTER_H - RECESS / 2 + SET, pot - 2 * rim, pot - 2 * rim, RECESS, yaw,
             finish=FIN_FOLIAGE, **kw)
    seg = L.TREE_H / L.TREE_LEVELS
    for i in range(L.STEMS):
        h = math.radians(yaw + 360 * (i + 0.5) / L.STEMS)
        heading = (math.cos(h), math.sin(h), 0.0)
        a = (p[0], p[1], z + TP.PLANTER_H - RECESS)
        w = L.TRUNK
        for level in range(L.TREE_LEVELS):
            lean = math.radians(L.TREE_LEAN * (level + 1))
            q = (a[0] + heading[0] * seg * math.sin(lean), a[1] + heading[1] * seg * math.sin(lean),
                 a[2] + seg * math.cos(lean))
            TR.member(rows, a, q, w, w, up=heading, finish=FIN_BARK, **kw)
            rows.box(q[0], q[1], q[2], L.FOLIAGE, L.FOLIAGE, L.FOLIAGE, math.degrees(h), finish=FIN_FOLIAGE, **kw)
            a, w = q, w * L.TAPER


class _BenchSpot:
    """seoul_towers_sky.bench's floor: one face at the bench's back line, its sitters facing n."""

    def __init__(self, back, t, n):
        self.z = TP.TERRACE_Z
        self._face = (n, back, t, TP.BENCH["len"] / 2)

    def faces(self):
        return [self._face]


def bench(rows, front, t, n, kw):
    back = (front[0] - n[0] * TP.BENCH["d"], front[1] - n[1] * TP.BENCH["d"])
    return SKY.bench(rows, _BenchSpot(back, t, n), 0, 0.0, 0.0, False, kw)


def bollard(rows, p, kw):
    """The Sky Garden's bollard: a Fin post, a Glow lens lit GardenBollard, a Fin cap."""
    b, z = TP.BOLLARD, TP.TERRACE_Z
    z3 = z + b["h"]
    z2 = z3 - b["cap"]
    z1 = z2 - b["lens"]
    rows.name(rows.box(p[0], p[1], (z + z1) / 2, b["w"], b["w"], z1 - z, finish=FIN_FIN, **kw), N_BOLLARD[0])
    lens = rows.box(p[0], p[1], (z1 + z2) / 2, b["w"], b["w"], z2 - z1, finish=FIN_GLOW,
                    **dict(kw, flags=DN))
    rows.name(lens, N_BOLLARD[1])
    rows.light(lens, LIGHT_BOLLARD, "", 0, 0, 0, "", shadows=False)
    rows.name(rows.box(p[0], p[1], (z2 + z3) / 2, b["w"], b["w"], z3 - z2, finish=FIN_FIN, **kw), N_BOLLARD[2])


def bays(rows, plan, fe, meta):
    for quad in fe[TP.BEDS]:
        bed(rows, quad, meta(ROLE["bed"], M_PLANTING))
    for p, t in fe[TP.TREES]:
        tree(rows, p, t, meta(ROLE["tree"], M_PLANTING))
    for front, t, n in fe[TP.BENCHES]:
        bench(rows, front, t, n, meta(ROLE["bench"], M_SEATING))
    for p in fe[TP.BOLLARDS]:
        bollard(rows, p, meta(ROLE["bollard"], M_SEATING))


# ---------------------------------------------------------------------------------------------------- the hall
def hall(rows, plan, lay, site, st, door, tower, meta):
    rings = TP.hall_rings(tower, plan, lay, site, st["well"])
    region_plate(rows, rings, TP.TOP_GLASS, TP.TERRACE_Z, plan["bearing"], finish=FIN_STONE, flags=S,
                 **meta(ROLE["floor"], M_SHELL))
    region_plate(rows, rings[:1] + rings[3:], TP.HALL_ZC, TP.HALL_TOP, plan["bearing"], finish=FIN_OAK, flags=S,
                 **meta(ROLE["ceiling"], M_SHELL))
    L.core_skin(rows, lay, meta(ROLE["core"], M_SHELL), z_floor=TP.TERRACE_Z, z_ceiling=TP.HALL_ZC)
    kw = meta(ROLE["light"], M_SHELL)
    for p in hall_lights(lay, st, door):
        part = box_at(rows, p, (1.0, 0.0), DOWNLIGHT, DOWNLIGHT, TP.HALL_ZC - RECESS, TP.HALL_ZC, finish=FIN_GLOW,
                      flags=DN, **kw)
        rows.light(part, LIGHT_DOWN, DOWN_FACE, 0, 0, 0, "", shadows=True)


def hall_lights(lay, st, door):
    """A downlight every HALL_LIGHT_STEP on the line from the lift hall's mouth to the door, and one over the stair's
    head."""
    a = (lay["x"](lay["um"]), lay["cy"] + (lay["v0"] + lay["v1"]) / 2)
    b = door["at"]
    n = max(1, int(vlen(vsub(b, a)) / HALL_LIGHT_STEP))
    pts = [(a[0] + (b[0] - a[0]) * (k + 0.5) / n, a[1] + (b[1] - a[1]) * (k + 0.5) / n) for k in range(n)]
    return pts + [st["head"]]


def door_set(rows, door, kw):
    """The door's jambs and head inside the facade's glass (its outer face on the glass line) and its leaves parked
    beside the opening, set in as the lobby's street door's (seoul_towers_lobby_design_plan.leaf_set_in)."""
    at, t, n = door["at"], door["t"], door["n"]
    inward = (-n[0], -n[1])
    z0, half = door["z0"], door["width"] / 2

    def at_depth(along, depth):
        return (at[0] + t[0] * along + inward[0] * depth, at[1] + t[1] * along + inward[1] * depth)

    d_jamb = GLASS_T + FIN2_D / 2
    for sgn in (-1, 1):
        box_at(rows, at_depth(sgn * (half + FIN2_W / 2), d_jamb), t, FIN2_W, FIN2_D, z0, z0 + TP.DOOR_H + L.HEAD_H,
               finish=FIN_STAINLESS, flags=S, **kw)
    box_at(rows, at_depth(0.0, d_jamb), t, door["width"], FIN2_D, z0 + TP.DOOR_H, z0 + TP.DOOR_H + L.HEAD_H,
           finish=FIN_STAINLESS, flags=S, **kw)
    d_leaf = GLASS_T / 2 + DP.leaf_set_in()
    for sgn in (-1, 1):
        c = at_depth(sgn * (half + FIN2_W + half / 2), d_leaf)
        box_at(rows, c, t, half, GLASS_T, z0, z0 + TP.DOOR_H - L.HEAD_H, finish=FIN_GLASS, **kw)
        box_at(rows, c, t, half, GLASS_T + 2 * SET, z0 + TP.DOOR_H - L.HEAD_H, z0 + TP.DOOR_H,
               finish=FIN_STAINLESS, **kw)


def door_row(door):
    """The Terraces row's door (for the facade's cut): its middle on the glass line, along and out, width, z range,
    the facet of the glass line at TERRACE_Z."""
    return dict(x=door["at"][0], y=door["at"][1], tx=door["t"][0], ty=door["t"][1], nx=door["n"][0],
                ny=door["n"][1], width=door["width"], z0=door["z0"], z1=door["z1"], facet=door["facet"])


# ---------------------------------------------------------------------------------------------------- the stair
def stair_plan(plan, lay, zone, site, spots, tower):
    return TP.stair(plan, lay, zone, site, spots, TP.hall_poly(tower))


def _vertical_run(rows, f, chain, v, layer, start, finish, kw):
    """A stair guard's layer in the vertical plane at v: (across, centre offset, depth, finish)."""
    across, off, depth, fin = layer
    pts = [f.plan(u, v) + (z,) for u, z in TP.guard_line(chain, off)]
    normal = (f.n[0], f.n[1], 0.0)
    J.emit(rows, J.plan(pts, {J.ACROSS: across, J.DEPTH: depth, J.NORMAL: normal}, start=start, finish=finish),
           finish=fin, flags=S, **kw)


def stair_rows(rows, plan, st, kw_tread, kw_spine, kw_guard):
    yaw = plan["bearing"]
    for poly, z0, z1 in st["treads"] + [st["landing"]]:
        plate(rows, poly, z0, z1, yaw, finish=FIN_STONE, flags=S, **kw_tread)
    poly, z0, box_top, wedge = st["spine"]
    plate(rows, poly, z0, box_top, yaw, finish=FIN_STONE, flags=S, **kw_spine)
    TR.right_triangle(rows, *wedge, TP.SPINE_W, finish=FIN_STONE, flags=S, **kw_spine)
    f = st["frame"]
    glass_h = TP.GUARD_H - TP.GUARD_RAIL_H - SET
    layers = ((glass_h, SET + glass_h / 2, TP.GUARD_GLASS, FIN_GLASS),
              (TP.GUARD_RAIL_H, TP.GUARD_H - TP.GUARD_RAIL_H / 2, TP.GUARD_RAIL, FIN_BRASS))
    plumb = {J.ABUT: 0.0, J.ALONG: J.UP}
    chain_in, v_in = st["g_in"]
    chain_out, v_out = st["g_out"]
    end_pts, z_land = st["g_end"]
    for layer in layers:
        across, off, depth, fin = layer
        _vertical_run(rows, f, chain_in, v_in, layer, plumb, {J.EXTEND: -depth / 2}, kw_guard)
        _vertical_run(rows, f, chain_out, v_out, layer, {J.EXTEND: -depth / 2}, plumb, kw_guard)
        z0 = z_land + off - across / 2
        J.emit(rows, J.plan(end_pts, {J.ACROSS: depth, J.Z0: z0, J.Z1: z0 + across},
                            start={J.EXTEND: depth / 2}, finish={J.EXTEND: depth / 2}),
               finish=fin, flags=S, **kw_guard)


def well_guard(rows, st, kw):
    for across, z0, z1, finish in _guard_layers(TP.TERRACE_Z):
        J.emit(rows, J.plan(st["well_guard"], {J.ACROSS: across, J.Z0: z0, J.Z1: z1}), finish=finish, flags=S,
               **kw)


# ---------------------------------------------------------------------------------------------------- the terrace
def build_terrace(ctx, rows, tower, ids, plan, lay, site, lobby, st):
    """One tower's terrace, hall and stair (st: stair_plan's, which the lobby's ceiling was cut for); returns the
    Terrace Lifts row and the Terraces row's door."""
    terrace, meta = _models(rows, tower, ids)
    keep = TP.keep_outs(plan, site)
    door = TP.door(ctx, tower, plan, lay)
    outer_guard(rows, plan, keep, meta(ROLE["guard"], M_GUARD))
    planter_strip(rows, plan, keep, meta(ROLE["planter"], M_PLANTING))
    bays(rows, plan, TP.features(plan, door, keep), meta)
    hall(rows, plan, lay, site, st, door, tower, meta)
    well_guard(rows, st, meta(ROLE["well_guard"], M_GUARD))
    door_set(rows, door, meta(ROLE["door"], M_DOOR))
    stair = rows.model(M_STAIR, lobby, SR.STREAM_DEFAULT)
    placement = tower["key"] + PATH_SEP + M_STAIR

    def stair_kw(role):
        return dict(meta=rows.meta(ids.next(role), GROUP, role, placement), model=stair)

    stair_rows(rows, plan, st, stair_kw(ROLE["tread"]), stair_kw(ROLE["spine"]), stair_kw(ROLE["stair_guard"]))
    _, row = lift_lobby(rows, tower, TP.TERRACE_Z, terrace, ctx=ctx, ids=ids, floor_key=FLOOR_TERRACE,
                        z_top=TP.HALL_ZC)
    return row, door_row(door)
