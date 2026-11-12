#!/usr/bin/env python3
"""The terrace on the collar's top and its hall, their rows (brief 60's later answers: "Rebuild on the collar top", the
lift stop moved up to it; answers 96 to 98, 105 to 107 and 117 kept): seoul_towers_lobby_design.build_design_lobby
calls build_terrace for each design tower. The ledge is seoul_towers_terrace_ledge's, the plan
seoul_towers_terrace_plan's (the hall seoul_towers_terrace_hall's); the checks are seoul_towers_terrace_checks'. Rows
through s1's writer; placement only through ctx, the tower record, the lobby's plan and the lift layout.

The ledge's floor is the collar's own stone top (the kit's collar, seoul_towerkit_collar): the terrace lays no finish
on it. What it builds, in the Model `Terrace` (stream default) of the tower's Persistent model:
- Terrace.Guard: the Sky Garden's guard (stone shoe, glass, brass rail; answer 98) along the collar's edge and back
  along each end's ray to the shaft's face, one continuous run but where a rig envelope breaks it; every run through
  Kit.Joint.plan's rule (seoul_towers_terrace_joint), so the members meet flush at each turn and stop on the face.
- Terrace.Planting: the planter strip inside the guard (concrete, its foliage up to the rail's height), the end
  planter across the ledge inside each return, the shrub beds in the bays, the planter trees (seoul_towers_lobby.tree
  on the ledge: pot, stems, foliage) at the plan's one even spacing (TREE_STEP when it fits).
- Terrace.Seating: the Sky Garden's benches (seoul_towers_sky.bench: stone legs, oak slats, a Seat per SEAT_PITCH) in
  the bays facing out, their backs CLEAR_AISLE and more off the face; the bollards (post, Glow lens with a
  GardenBollard light, cap) at the bays' edge; nothing of the bays within WALK_KERB of the walk.
- Terrace.Shell: the hall's stone floor (cut round the shafts and the megacolumns), its oak ceiling one storey up (over
  the shafts), the core's skin, a downlight every HALL_LIGHT_STEP from the lift hall to each door.
- Terrace.Door: per door its glass door's jambs and head inside the skin's glass, its two leaves parked beside it
  (seoul_towers_lobby.entrance_leaves on the hall's floor) and a stone sill across the skin's depth from the face to
  the hall's floor; the skin's cut is the tower's (the Terraces row's doors' cut).
- Terrace.LiftLobby: seoul_towers_lift's landing at floor key Terrace (Kit's storey: 5층 테라스 TERRACE).
- Terrace.Stair: the lobby's open stair up to the hall (answer 97; seoul_towerkit_stair through a Sink, its chunks
  StairChunk_<n>), at the spot seoul_towers_terrace_hall.stair_place gives; the hall's floor opens over its second
  flight (the hall's well) with the house guard round the well but at the arrival.

API
    stair_plan(ctx, tower, plan, lay, zone, site, spots) -> seoul_towers_terrace_hall.StairSpot: the stair's spot, for
        the lobby's ceiling (its lobby_well) before its rows, kept off the terrace doors' approaches (the tower's
        site_of doors' door_spot)
    build_terrace(ctx, rows, tower, ids, plan, lay, site, st) -> (Lifts row, Terraces row): the Terraces row {z, outline,
        outerEdge, ends, holes, door, doors}: the ledge's walkable outline, the collar's edge between the ends, the two
        ends' {inner, outer} (CCW about the root: the roof's headroom ends), the rig columns' holes in it, the first door
        and every door (seoul_towers_terrace_plan.door_row)
    FLOOR_TERRACE, M_TERRACE, ROLE and the rest: seoul_towers_terrace_names'
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_stair as KS  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_joint as TJ  # noqa: E402
import seoul_towers_lobby as L  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402
import seoul_towers_sky as SKY  # noqa: E402
import seoul_towers_terrace_hall as TH  # noqa: E402
import seoul_towers_terrace_joint as J  # noqa: E402
import seoul_towers_terrace_ledge as LG  # noqa: E402
import seoul_towers_terrace_names as N  # noqa: E402
import seoul_towers_terrace_plan as TP  # noqa: E402
from seoul_towers_layout import (  # noqa: E402
    DOWN_FACE, DOWNLIGHT, DN, FIN2_D, FIN2_W, FIN_BRASS, FIN_CONCRETE, FIN_FIN, FIN_FOLIAGE, FIN_GLASS, FIN_GLOW,
    FIN_OAK, FIN_STAINLESS, FIN_STONE, GLASS_T, GROUP, LIGHT_DOWN, PATH_SEP, RECESS, S, SET, Chain, box_at, ccw, plate, region_plate, vlen, vsub)
from seoul_towers_lift import lift_lobby  # noqa: E402

FLOOR_TERRACE, M_TERRACE, ROLE, N_BOLLARD = N.FLOOR_TERRACE, N.M_TERRACE, N.ROLE, N.N_BOLLARD
M_GUARD, M_PLANTING, M_SEATING, M_SHELL, M_DOOR = N.M_GUARD, N.M_PLANTING, N.M_SEATING, N.M_SHELL, N.M_DOOR
COMPONENT_TERRACE = N.COMPONENT_TERRACE
LIGHT_BOLLARD = SR.LIGHT_KIT + "GardenBollard"   # Kit.Light.GardenBollard: the Sky Garden's bollards'
HALL_LIGHT_STEP = TP.TREE_STEP                   # the hall's downlights: a tree step apart, lift hall to door
SLAB_T = TH.HALL_SLAB_T                          # the hall's floor slab and the door's sill
STAIR_CHUNK = "StairChunk"                       # the stair's chunk models under Terrace.Stair (the Sink's prefix)
GLASS_MID = KV.GLASS_SET + KV.GLASS_T / 2        # the skin's glass's middle, in from the shaft's face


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


def _face_end(led, p):
    """A guard run's end at p: on the shaft's face, stopped on it (an angled abutment along the face); else free."""
    k, s = LG.nearest_edge(led.face, p)
    a, b = led.face[k], led.face[(k + 1) % len(led.face)]
    t = vsub(b, a)
    ln = vlen(t)
    q = (a[0] + t[0] * s / ln, a[1] + t[1] * s / ln)
    if vlen(vsub(q, p)) < SET:
        return {J.ABUT: 0.0, J.ALONG: (t[0] / ln, t[1] / ln, 0.0)}
    return J.FREE


def _cut_end(led, p):
    """A band's run's end at p: on an end cut (TRIM in from the ray), stopped on it; else free."""
    for nrm, c in TP.end_cuts(led):
        if abs(nrm[0] * p[0] + nrm[1] * p[1] - c) < SET:
            return {J.ABUT: 0.0, J.ALONG: (-nrm[1], nrm[0], 0.0)}
    return J.FREE


def outer_guard(rows, led, keep, kw):
    """The guard's three layers along the rail's line (Ledge.rail), broken round the keep-outs."""
    for run in TP.rail_runs(led, keep):
        for across, z0, z1, finish in _guard_layers(led.z):
            pieces = J.plan(run, {J.ACROSS: across, J.Z0: z0, J.Z1: z1}, start=_face_end(led, run[0]),
                            finish=_face_end(led, run[-1]))
            J.emit(rows, pieces, finish=finish, flags=S, **kw)


def planter_strip(rows, led, keep, kw):
    """The planter strip inside the guard (planter_span: PLANTER_SET off the walk): a concrete body, its foliage inside
    a rim up to the guard's height."""
    o0, o1 = TP.planter_span()
    z = led.z
    for run in TP.chain_runs(led, (o0 + o1) / 2, keep, (o1 - o0) / 2):
        start, finish = _cut_end(led, run[0]), _cut_end(led, run[-1])
        for across, z0, z1, fin, flags in ((o1 - o0, z, z + TP.PLANTER_H, FIN_CONCRETE, S),
                                           (o1 - o0 - 2 * TP.PLANTER_RIM, z + TP.PLANTER_H,
                                            z + TP.PLANTER_H + TP.SHRUB_H, FIN_FOLIAGE, S)):
            J.emit(rows, J.plan(run, {J.ACROSS: across, J.Z0: z0, J.Z1: z1}, start=start, finish=finish),
                   finish=fin, flags=flags, **kw)


# ---------------------------------------------------------------------------------------------------- the bays
def bed(rows, quad, z, kw):
    """A shrub bed or an end planter: its concrete body to PLANTER_H, its foliage inset by the rim up to the guard's
    height."""
    yaw = _yaw_long(quad)
    plate(rows, quad, z, z + TP.PLANTER_H, yaw, finish=FIN_CONCRETE, flags=S, **kw)
    inner = ccw(DL.offset(ccw(quad), -TP.PLANTER_RIM))
    plate(rows, inner, z + TP.PLANTER_H, z + TP.PLANTER_H + TP.SHRUB_H, yaw, finish=FIN_FOLIAGE, flags=S, **kw)


def _yaw_long(poly):
    n = len(poly)
    a, b = max(((poly[k], poly[(k + 1) % n]) for k in range(n)), key=lambda e: vlen(vsub(e[1], e[0])))
    return math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))


class _BenchSpot:
    """seoul_towers_sky.bench's floor: one face at the bench's back line, its sitters facing n."""

    def __init__(self, z, back, t, n):
        self.z = z
        self._face = (n, back, t, TP.BENCH["len"] / 2)

    def faces(self):
        return [self._face]


def bench(rows, z, front, t, n, kw):
    back = (front[0] - n[0] * TP.BENCH["d"], front[1] - n[1] * TP.BENCH["d"])
    return SKY.bench(rows, _BenchSpot(z, back, t, n), 0, 0.0, 0.0, False, kw)


def bollard(rows, p, z, kw):
    """The Sky Garden's bollard: a Fin post, a Glow lens lit GardenBollard, a Fin cap."""
    b = TP.BOLLARD
    z3 = z + b["h"]
    z2 = z3 - b["cap"]
    z1 = z2 - b["lens"]
    rows.name(rows.box(p[0], p[1], (z + z1) / 2, b["w"], b["w"], z1 - z, finish=FIN_FIN, flags=S, **kw),
              N_BOLLARD[0])
    lens = rows.box(p[0], p[1], (z1 + z2) / 2, b["w"], b["w"], z2 - z1, finish=FIN_GLOW,
                    **dict(kw, flags=DN))
    rows.name(lens, N_BOLLARD[1])
    rows.light(lens, LIGHT_BOLLARD, "", 0, 0, 0, "", shadows=False)
    rows.name(rows.box(p[0], p[1], (z2 + z3) / 2, b["w"], b["w"], z3 - z2, finish=FIN_FIN, flags=S, **kw),
              N_BOLLARD[2])


def bays(rows, led, fe, meta):
    z = led.z
    for quad in fe[TP.BEDS]:
        bed(rows, quad, z, meta(ROLE["bed"], M_PLANTING))
    for p, t in fe[TP.TREES]:
        L.tree(rows, None, p, meta(ROLE["tree"], M_PLANTING), z_floor=z, yaw=math.degrees(math.atan2(t[1], t[0])))
    for front, t, n in fe[TP.BENCHES]:
        bench(rows, z, front, t, n, meta(ROLE["bench"], M_SEATING))
    for p in fe[TP.BOLLARDS]:
        bollard(rows, p, z, meta(ROLE["bollard"], M_SEATING))


# ---------------------------------------------------------------------------------------------------- the hall
def hall(rows, led, lay, site, spots, st, bearing, meta):
    z = led.z
    rings = TH.hall_rings(led, lay, site, st.hall_well)
    region_plate(rows, rings, z - SLAB_T, z, bearing, finish=FIN_STONE, flags=S, **meta(ROLE["floor"], M_SHELL))
    region_plate(rows, rings[:1] + rings[2:], TP.hall_zc(z), TP.hall_top(z), bearing, finish=FIN_OAK, flags=S,
                 **meta(ROLE["ceiling"], M_SHELL))
    L.core_skin(rows, lay, meta(ROLE["core"], M_SHELL), z_floor=z, z_ceiling=TP.hall_zc(z))
    kw = meta(ROLE["light"], M_SHELL)
    for p in hall_lights(lay, spots, st):
        part = box_at(rows, p, (1.0, 0.0), DOWNLIGHT, DOWNLIGHT, TP.hall_zc(z) - RECESS, TP.hall_zc(z),
                      finish=FIN_GLOW, flags=DN, **kw)
        rows.light(part, LIGHT_DOWN, DOWN_FACE, 0, 0, 0, "", shadows=True)


def hall_lights(lay, spots, st):
    """A downlight every HALL_LIGHT_STEP on the line from the lift hall's mouth to each door, in from the skin, and
    one over the stair's head."""
    a = (lay["x"](lay["um"]), lay["cy"] + (lay["v0"] + lay["v1"]) / 2)
    out = []
    for spot in spots:
        inward = TH.HALL_IN + DOWNLIGHT
        b = (spot["at"][0] - spot["n"][0] * inward, spot["at"][1] - spot["n"][1] * inward)
        n = max(1, int(vlen(vsub(b, a)) / HALL_LIGHT_STEP))
        out += [(a[0] + (b[0] - a[0]) * (k + 0.5) / n, a[1] + (b[1] - a[1]) * (k + 0.5) / n) for k in range(n)]
    return out + [st.head]


def door_set(rows, spot, kw):
    """A door's jambs and head inside the skin's glass, its leaves parked beside the opening (set in as the lobby's
    street door's, seoul_towers_lobby_design_plan.leaf_set_in), and its stone sill across the skin's depth from the
    face to the hall's floor."""
    at, t, n = spot["at"], spot["t"], spot["n"]
    z0, half = spot["z0"], spot["width"] / 2

    def at_depth(along, depth):
        return (at[0] + t[0] * along - n[0] * depth, at[1] + t[1] * along - n[1] * depth)

    d_jamb = GLASS_MID + GLASS_T + FIN2_D / 2
    for sgn in (-1, 1):
        box_at(rows, at_depth(sgn * (half + FIN2_W / 2), d_jamb), t, FIN2_W, FIN2_D, z0, z0 + TP.DOOR_H + L.HEAD_H,
               finish=FIN_STAINLESS, flags=S, **kw)
    box_at(rows, at_depth(0.0, d_jamb), t, spot["width"], FIN2_D, z0 + TP.DOOR_H, z0 + TP.DOOR_H + L.HEAD_H,
           finish=FIN_STAINLESS, flags=S, **kw)
    box_at(rows, at_depth(0.0, TH.HALL_IN / 2), t, spot["width"] + 2 * FIN2_W, TH.HALL_IN, z0 - SLAB_T, z0,
           finish=FIN_STONE, flags=S, **kw)
    glass = Chain([at_depth(-half - FIN2_W - half, GLASS_MID), at_depth(half + FIN2_W + half, GLASS_MID)])
    s_at = glass.length / 2
    L.entrance_leaves(rows, {"glass": glass, "entrance": (s_at - half - FIN2_W, s_at + half + FIN2_W)}, kw,
                      set_in=GLASS_T / 2 + DP.leaf_set_in(), z_floor=z0)


# ---------------------------------------------------------------------------------------------------- the stair
def stair_plan(ctx, tower, plan, lay, zone, site, spots):
    led = TP.ledge_of(ctx, tower, plan)
    doors = [TP.door_spot(led, d) for d in TP.site_of(ctx, tower, led, lay).doors]
    return TH.stair_place(plan, lay, zone, site, spots, led, doors)


def stair_rows(rows, ids, terrace, led, st, kw):
    """The kit's stair under Terrace.Stair, and the house guard round the hall's well (kw's model)."""
    model = rows.model(N.M_STAIR, terrace, SR.STREAM_DEFAULT)
    sink = SK.Sink(rows, ids, model, STAIR_CHUNK, SR.STREAM_DEFAULT)
    out = KS.stair(sink, st.foot, st.heading, led.z, width=TH.STAIR_W, landing=st.landing)
    for across, z0, z1, finish in _guard_layers(led.z):
        J.emit(rows, J.plan(st.well_guard, {J.ACROSS: across, J.Z0: z0, J.Z1: z1}), finish=finish, flags=S, **kw)
    return out


# ---------------------------------------------------------------------------------------------------- the row
def terrace_row(led, site, spots):
    """The Terraces row (module docstring)."""
    polygon = list(led.polygon())
    outer = led.chain(KV.COLLAR_PROUD)
    doors = [TP.door_row(s) for s in spots]
    return dict(z=led.z, outline=[DP.xy_row(p) for p in polygon],
                holes=[[DP.xy_row(p) for p in hole] for hole in DP.column_holes(polygon, site, DP.ENV)],
                outerEdge=[DP.xy_row(p) for p in outer],
                ends=[{TJ.E_INNER: DP.xy_row(e.inner), TJ.E_OUTER: DP.xy_row(e.outer)} for e in led.ends],
                door=doors[0], doors=doors)


# ---------------------------------------------------------------------------------------------------- the terrace
def build_terrace(ctx, rows, tower, ids, plan, lay, site, st):
    """One tower's terrace, hall and stair (st: stair_plan's, which the lobby's ceiling was cut for); returns the
    Terrace Lifts row and the Terraces row."""
    led = TP.ledge_of(ctx, tower, plan)
    spots = [TP.door_spot(led, d) for d in TP.site_of(ctx, tower, led, lay).doors]
    terrace, meta = _models(rows, tower, ids)
    keep = TP.keep_outs(led, site)
    outer_guard(rows, led, keep, meta(ROLE["guard"], M_GUARD))
    planter_strip(rows, led, keep, meta(ROLE["planter"], M_PLANTING))
    for quad in TP.end_planters(led):
        bed(rows, quad, led.z, meta(ROLE["planter"], M_PLANTING))
    bays(rows, led, TP.features(led, spots, keep, TP.fins(ctx, tower, led)), meta)
    hall(rows, led, lay, site, spots, st, plan["bearing"], meta)
    stair_rows(rows, ids, terrace, led, st, meta(ROLE["well_guard"], M_GUARD))
    for spot in spots:
        door_set(rows, spot, meta(ROLE["door"], M_DOOR))
    _, row = lift_lobby(rows, tower, led.z, terrace, ctx=ctx, ids=ids, floor_key=FLOOR_TERRACE,
                        z_top=TP.hall_zc(led.z))
    return row, terrace_row(led, site, spots)
