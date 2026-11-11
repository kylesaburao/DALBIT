#!/usr/bin/env python3
"""A design tower's ground lobby, its rows (brief 42, s4; answers 6, 49, 87 to 91, 96 to 100, 104 to 106):
seoul_towers_lobby.add() builds every tower whose record's source is DESIGN here, and every ARCHIVE one as before.
The plan is seoul_towers_lobby_design_plan's; the checks are seoul_towers_lobby_design_checks'. Rows through s1's
writer (seoul_rows.RowWriter, docs/detail-notes/seoul/rows.md); placement only through ctx, the tower record and the
joint, never world coordinates.

What it builds, in the Model `Lobby` (stream default) of the tower's Persistent model. A kit tower (seoul_towers.is_kit;
its hall seoul_towers_lobby_hall's) gets the shell, the ceiling over the hall inside the skin, the neck's roof and glass
end walls, the cove round the hall's walls, the street door's leaves parked inside them (hall_lobby), the core, the
fit-out, the heads and the terrace below: no foot ring, ring roof, ring glass, end runs or clerestory (the collar and
the joint block close the hall). Any other design tower gets all of it (ring_lobby the foot ring's own):
- Shell: the stone floor at s2's slab (its top s2's SLAB_TOP), from the ring's outer face to s2's seam over the
  opening, cut round the core's shafts and each megacolumn's foot zone (s3's base plate and stiffeners, which stand on
  it); the neck's roof at s2's opening head; the cove along the ring's glass; downlights under the neck's roof; a
  brass ring round the core. The apron (apron): the same stone from the raft's top to the floor's top over the
  tower's published footprint (seoul_towers.footprints) less the floor, so the ground meets the tower with no gap.
- Ceiling: the hall's oak ceiling slab (ZC to TOP_GLASS) over the base and the ring.
- Ring: the ring's roof layer from TOP_GLASS to TERRACE_Z (flat: the terrace's floor, answer 96, built on next) and its
  outer face's foot band (s2's section, answers 57 and 87): a fluted Charcoal plinth (brief 56 items 49, 50 and 59:
  its body FLUTE_D back and ribs in front, seoul_towers_ring_plan.plinth_flutes), a Glow strip and a stone lip, the
  foot band stopping at the street door and SET short of the end lines' glazing, following its bends, the strip and
  the lip SET short of each pier's shoe. The ring's roof and the hall's ceiling stop on the ring beam's
  inner face (seoul_towers_ring_plan.slab_regions).
- The ring's frame (brief 56 items 8 and 59; seoul_towers_ring, in the RingFrame chunk models): piers at the stadium's
  rhythm through the ring's glass (fluted charcoal below the show band, oak above and inside), dark bronze louvres
  between them, the band's carrier, the oak ring beam under the terrace's edge with its shingle cap and warm light
  line, and the ring's white show lines (seoul_towers_ring_plan gives the section).
- The ceiling, the ring's roof and the neck's roof are cut round each megacolumn's envelope they meet, the floor round
  its foot zone, each COLUMN_GAP clear of it (seoul_towers_lobby_design_plan.column_holes).
- Glazing: the ring's glass (a bay mullion midway between two piers, the piers' sides ending the panes beside them,
  mullions stopping under the cove's ledge and a storey transom inside the glass, the street entrance's head and its
  leaves parked inward of the mullions, no bay mullion where they park), the end lines' glass from the ring's glass
  to the end rays, the neck's two glass end walls (floor to s2's head) and the clerestory over the neck's roof along
  the hall's drum side.
- Core and LiftLobby: seoul_towers_lift's lift lobby at floor key Lobby (its Lifts row), the board-formed core skin and
  the tower's bilingual name.
- Fitout: the reception desk, floating seating groups, planted trees, the stadium sign's pylon.
- Heads (answer 100; seoul_towers_lobby_design_plan.below_heads, "The heads"): the floor open over the below-street
  stair's cut and the service lift's shaft; the house guard (the Sky Garden's: stone shoe, glass, brass rail,
  GUARD_H) on the centre line of the well's wall round the cut but over the arrival, a brass line flush in the floor
  along the arrival; the shaft's enclosure from the floor to the hall's ceiling (BlackStone, its walls on the floor's
  cut edge) with the landing door on its door side (seoul_towers_lift.door_leaves, the house's service lift door).
  b3 builds the car and drives the door from Below's lift record (b2 takes its LOBBY stop from the shaft).
- The terrace on the collar's top, its hall and the open stair up to it (seoul_towers_terrace): the hall's ceiling
  leaves the shafts and the stair's well open, and the shafts' walls run up to the terrace's landing. The heads come
  first: s5's arrival zone is their rect, and the open stair is placed round it.
The street entrance's canopy (Shell) stands on the side away from the drum: where the axis crosses the ring, or
outside a kit tower's door on its collar's face.

API
    build_design_lobby(ctx, rows, tower, ids, site, footprint) -> (Lifts row, the Terrace Lifts row, LobbyOpenings
        rows, Arrivals row, Terraces row, BelowHeads row): site is seoul_towers_lobby_design_plan.site_obstacles(ctx)
        and footprint the tower's FOOTPRINT_TOWER points from seoul_towers.footprints(ctx), each read once per section
    add_design(ctx, rows, towers, ids) -> {KEY_LIFTS, KEY_OPENINGS, KEY_ARRIVALS, KEY_TERRACES, KEY_BELOW_HEADS} for the
        design towers (seoul_towers_lobby.add merges them with the archive towers')
    slabs, trapezoids(rings, yaw), apron(ctx, rows, plan, footprint, kw), stair_guard(rows, plan, stair, kw,
        trim_kw), service_shaft(rows, plan, shaft, kw, door_kw), ring_lobby(ctx, rows, plan, lobby, tower, meta),
        hall_lobby(rows, plan, mine, meta), neck_walls(rows, plan, kw) and the rest: the pieces build_design_lobby calls

The `Arrivals` table (answer 100, for s5): per tower key {x0, y0, x1, y1, z, stairW, liftW, depth}: the plan rect
round the below-street heads (s4 publishes the heads' rects in BelowHeads; Below fits under them), z the floor's top,
stairW the stair's cut across its flights (STAIR_CUT_W), liftW the shaft's door face (SHAFT_Y), depth the rect along
plan x.
The `BelowHeads` table (answer 100, for b2's Below and Luau readers): per tower key the heads' row
(seoul_towers_lobby_design_plan.heads_row: {z, stair, shaft, landing}, the plan module's "The heads").
The `Lifts` rows: per tower key {Lobby, Terrace} (seoul_towers_terrace.FLOOR_TERRACE).
The `Terraces` table (answers 96 to 98): per tower key seoul_towers_terrace.build_terrace's row {z, outline, outerEdge,
ends, holes, door, doors}: the ledge's walkable polygon on the collar's top, the collar's edge (the glass rail's line),
the two ends ({inner, outer} points, CCW about the drum), the rig columns' holes in the outline (read even-odd with it),
and the glass doors the tower's skin cuts for (seoul_towers_terrace_plan.door_row).
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_rows as SR  # noqa: E402
import seoul_stadium_drum as SD  # noqa: E402
import seoul_towerkit_stair as KS  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_gallery as TG  # noqa: E402
import seoul_towers_lobby as L  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402
import seoul_towers_lobby_hall as HALL  # noqa: E402
import seoul_towers_ring as TRING  # noqa: E402
import seoul_towers_ring_plan as RP  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_terrace as T  # noqa: E402
from seoul_towers_layout import (  # noqa: E402
    CAR_SLAB, COMPONENT_LOBBY, CORE_WALL, D, DN, DOOR_H, DOWNLIGHT, DOWN_FACE, ENTRANCE_W, EPS, FIN2_D, FIN2_W,
    FIN_BLACKSTONE, FIN_BRASS, FIN_CONCRETE, FIN_GLASS, FIN_GLOW, FIN_OAK, FIN_STAINLESS, FIN_STONE, FLOOR,
    FLOOR_LOBBY, GLASS_T, GROUP, KEY_ARRIVALS, KEY_LIFTS, KEY_OPENINGS, KEY_TERRACES, LIGHT_COVE, LIGHT_DOWN,
    M_CEILING, M_CORE, M_FITOUT, M_GLAZING, M_LOBBY, M_RING, M_SHELL, N_COVE, N_SHAFT, N_WALL, PATH_SEP, RECESS, ROLE,
    S, SET, STADIUM_EN, STADIUM_KO, ZC, Chain, Ring, box_at, ccw, clip, facing, hull, offset_chain, plate,
    region_plate, vdot, vlen, vlerp, vsub, vunit)
from seoul_towers_lift import door_leaves, lift_layout, lift_lobby, local_box, local_rect  # noqa: E402

HEAD_H = L.HEAD_H              # the entrance's head member (seoul_towers_lobby's)
MIN_BAY = ST.MIN_BAY           # no mullion closer than this to an opening's edge (the facade's)
PYLON_H = L.PYLON_H             # the stadium sign's pylon: a door's height (seoul_towers_lobby's)
ROLES = dict(ROLE, **DP.HEAD_ROLES, **TRING.ROLES)   # the lobby's Meta roles, the heads' and the ring frame's
SG = TG.SG                      # the house guard (the Sky Garden's, as the galleries' and the sky floors')
GUARD_NAMES = TG.GUARD_NAMES    # its parts' names (GuardShoe, GuardGlass, GuardRail) and the arrival's LandingTrim


# ---------------------------------------------------------------------------------------------------- the models
def _models(rows, tower, ids):
    placement = tower["key"] + PATH_SEP + M_LOBBY
    lobby = rows.model(M_LOBBY, tower["model"], SR.STREAM_DEFAULT, attrs={
        ST.ATTR_SOURCE: ids.next(ROLE["glazing"]), ST.ATTR_GROUP: GROUP, ST.ATTR_COMPONENT: COMPONENT_LOBBY,
        ST.ATTR_PLACEMENT: placement})
    sub = {name: rows.model(name, lobby, SR.STREAM_DEFAULT)
           for name in (M_SHELL, M_CEILING, M_GLAZING, M_RING, M_CORE, M_FITOUT, DP.M_HEADS)}

    def meta(role, model):
        return dict(meta=rows.meta(ids.next(ROLES[role]), GROUP, ROLES[role], placement), model=sub[model])

    return lobby, meta


# ---------------------------------------------------------------------------------------------------- slabs
def slabs(rows, plan, lay, site, heads, stair, regions, kw):
    """The floor (cut round the core's shafts, the columns' foot zones, the stair's cut and the service lift's shaft),
    the hall's ceiling (cut round the core's shafts, which run on to the terrace's landing, and the open stair's well),
    the floor and the ceiling SET off the open stair's stringers (stair_holes; stair: the terrace's StairSpot),
    the ring's roof layer and the neck's roof (each cut round the columns' envelopes), every column cut COLUMN_GAP
    clear (DP.column_holes). regions: (hall, band), the ceiling's and the ring roof's outlines, which stop on the ring
    beam's inner face (seoul_towers_ring_plan.slab_regions); band None for a kit tower (its hall's ceiling stops on
    the skin, and the collar's top is the terrace). kw: {floor, ceiling, roof, neck} -> row kwargs."""
    z, yaw = plan["z"], plan["bearing"]
    core = DP.rect_poly(local_rect(lay, lay["ub"], lay["uf"], lay["vb0"], lay["vb1"]))
    stringers, well = stair_holes(stair.layout, stair.lobby_well, z)
    floor_holes = [core, heads[DP.HEAD_STAIR]["poly"], heads[DP.HEAD_SHAFT]["poly"]] + stringers
    layers = [(plan["lobby"], floor_holes, DP.FOOT, z["floor_bottom"], z["floor_top"], FIN_STONE, kw["floor"]),
              (regions[0], [core, well], DP.ENV, z["ceiling"], z["top_glass"], FIN_OAK, kw["ceiling"]),
              (plan["neck"], [], DP.ENV, z["head"], z["neck_top"], FIN_CONCRETE, kw["neck"])]
    if regions[1] is not None:
        layers.append((regions[1], [], DP.ENV, z["top_glass"], z["terrace"], FIN_CONCRETE, kw["roof"]))
    for region, holes, field, z0, z1, finish, row_kw in layers:
        region_plate(rows, [region] + holes + DP.column_holes(region, site, field), z0, z1, yaw, finish=finish,
                     flags=S, **row_kw)


def stringer_boxes(sp):
    """The open stair's two stringers as seoul_towerkit_stair.stair builds them from its layout sp (each a member
    STRINGER_W wide and STRINGER_D deep, its top on its flight's nosing line): per stringer its eight corners."""
    r = sp.riser
    drop = KS.STRINGER_D / 2 / math.cos(math.atan2(r, KS.STAIR_TREAD))
    out = []
    for c, za, zb in ((sp.outer[0] + KS.STRINGER_W / 2, sp.foot_z + r, sp.land_z),
                      (sp.outer[1] - KS.STRINGER_W / 2, sp.top_z, sp.land_z + r)):
        p0, p1 = sp.point(0.0, c, za - drop), sp.point(sp.end, c, zb - drop)
        x = tuple(b - a for a, b in zip(p0, p1))
        x = tuple(v / math.sqrt(sum(w * w for w in x)) for v in x)
        h = (x[1], -x[0], 0.0)
        h = tuple(v / math.hypot(h[0], h[1]) for v in h)
        v = (h[1] * x[2] - h[2] * x[1], h[2] * x[0] - h[0] * x[2], h[0] * x[1] - h[1] * x[0])
        out.append([tuple(e[i] + sa * KS.STRINGER_W / 2 * h[i] + sb * KS.STRINGER_D / 2 * v[i] for i in range(3))
                    for e in (p0, p1) for sa in (-1, 1) for sb in (-1, 1)])
    return out


def box_band(corners, z0, z1):
    """The plan hull of a box (its eight corners, as stringer_boxes gives them: two ends, each four) between z0 and
    z1, or None when it stands clear of that range."""
    edges = [(i, j) for i in range(8) for j in range(i + 1, 8) if bin(i ^ j).count("1") == 1]
    pts = [(q[0], q[1]) for q in corners if z0 <= q[2] <= z1]
    for i, j in edges:
        a, b = corners[i], corners[j]
        for z in (z0, z1):
            if (a[2] - z) * (b[2] - z) < 0:
                f = (z - a[2]) / (b[2] - a[2])
                pts.append((a[0] + f * (b[0] - a[0]), a[1] + f * (b[1] - a[1])))
    return ccw(hull(pts)) if len(pts) >= 3 and len(hull(pts)) >= 3 else None


def stair_holes(sp, well, z):
    """The floor's and the ceiling's holes for the open stair (sp its layout, well its lobby well): the floor's round
    each stringer where it reaches into the slab, the ceiling's the well grown to take in each stringer reaching its
    slab; each SET off the stringers. (floor holes, ceiling hole)."""
    boxes = stringer_boxes(sp)
    floor = [ccw(DL.offset(b, SET)) for b in (box_band(c, z["floor_bottom"], z["floor_top"]) for c in boxes)
             if b is not None]
    ceiling = [b for b in (box_band(c, z["ceiling"], z["top_glass"]) for c in boxes) if b is not None]
    return floor, ccw(hull(list(well) + [p for b in ceiling for p in DL.offset(b, SET)]))


def trapezoids(rings, yaw):
    """A region of closed polygons read even-odd as convex quads (plan points, CCW) in the frame turned yaw: swept
    across levels at every ring's vertices as region_plate sweeps them, a band's pair of edges carried on across the
    levels while the same two edges bound it, so a level set by a far vertex doesn't split it. Quads narrower than
    seoul_towers_rows.MIN_LEG at both ends (two rings' shared edges) are left out."""
    ax = (math.cos(math.radians(yaw)), math.sin(math.radians(yaw)))
    ay = (-ax[1], ax[0])
    locs = [[(vdot(p, ax), vdot(p, ay)) for p in ring] for ring in rings]
    levels = []
    for t in sorted(p[1] for loc in locs for p in loc):
        if len(levels) == 0 or t - levels[-1] > TR.MIN_LEG:
            levels.append(t)
    edges = [((r, k), loc[k], loc[(k + 1) % len(loc)]) for r, loc in enumerate(locs) for k in range(len(loc))]
    runs, out = {}, []

    def close(key, t1):
        t0, left, right = runs.pop(key)
        quad = [(_s_at(left, t0), t0), (_s_at(right, t0), t0), (_s_at(right, t1), t1), (_s_at(left, t1), t1)]
        if quad[1][0] - quad[0][0] > TR.MIN_LEG or quad[2][0] - quad[3][0] > TR.MIN_LEG:
            out.append([(ax[0] * u + ay[0] * v, ax[1] * u + ay[1] * v) for u, v in quad])

    for t0, t1 in zip(levels, levels[1:]):
        mid = (t0 + t1) / 2
        hits = sorted(((_s_at((a, b), mid), key, (a, b)) for key, a, b in edges if (a[1] - mid) * (b[1] - mid) < 0),
                      key=lambda h: h[0])
        if len(hits) % 2 != 0:
            raise ValueError("seoul_towers_lobby_design: a region's rings cross a level an odd number of times")
        now = {(a[1], b[1]): (a[2], b[2]) for a, b in zip(hits[0::2], hits[1::2])}
        for key in [k for k in runs if k not in now]:
            close(key, t0)
        for key, (left, right) in now.items():
            if key not in runs:
                runs[key] = (t0, left, right)
    for key in list(runs):
        close(key, levels[-1])
    return out


def _s_at(edge, t):
    (a, b) = edge
    return a[0] + (b[0] - a[0]) * (t - a[1]) / (b[1] - a[1])


def apron(ctx, rows, plan, footprint, kw):
    """The stone apron: the tower's published footprint (seoul_towers.footprints) less the lobby's floor, from the
    raft's top (seoul_towers.foundation_top) to the floor's top, so the ground meets the tower everywhere the footprint
    keeps the Site's paving off. The lobby is first cut to the footprint (its convex hull's half-planes, then outside
    the drum's outer line, as footprints cuts it), so the two rings read even-odd leave exactly the footprint less the
    floor. Their trapezoids (swept on the tower's bearing) are each one plate along its longest edge (_yaw_long)."""
    edges = hull(footprint)
    inner = list(plan["lobby"])
    for k in range(len(edges)):
        a, b = edges[k], edges[(k + 1) % len(edges)]
        inner = clip(inner, (a[1] - b[1], b[0] - a[0]), a[0] * (a[1] - b[1]) + a[1] * (b[0] - a[0]))
        if len(inner) == 0:
            raise ValueError(f"seoul_towers_lobby_design: {plan['key']}'s lobby lies outside its footprint")
    inner = DL.cut_outside(ctx, inner, DL.outer_line(ctx))
    for quad in trapezoids([footprint, inner], plan["bearing"]):
        plate(rows, ccw(quad), ST.foundation_top(ctx), plan["z"]["floor_top"], _yaw_long(quad), finish=FIN_STONE,
              flags=S, **kw)


def core_inlay(rows, lay, kw):
    """A brass line round the core, a core wall out from it, flush in the floor (seoul_towers_lobby.inlays' ring)."""
    pad = CORE_WALL
    z0, z1 = SET - ST.BRASS_LINE_D, SET
    x0, y0, x1, y1 = local_rect(lay, lay["ub"] - pad, lay["um"] + pad, lay["vb0"] - pad, lay["vb1"] + pad)
    w = ST.BRASS_LINE
    for p, q in (((x0 - w / 2, y0), (x1 + w / 2, y0)), ((x0 - w / 2, y1), (x1 + w / 2, y1)),
                 ((x0, y0 + w / 2), (x0, y1 - w / 2)), ((x1, y0 + w / 2), (x1, y1 - w / 2))):
        box_at(rows, vlerp(p, q, 0.5), vunit(vsub(q, p)), vlen(vsub(q, p)), w, z0, z1, finish=FIN_BRASS, flags=D,
               **kw)


# ---------------------------------------------------------------------------------------------------- the heads
def _guard_layers(z):
    """The house guard's layers over a floor at z: (width, z0, z1, finish, name)."""
    rail = z + SG["GUARD_H"] - SG["GUARD_RAIL_H"]
    return ((SG["GUARD"], z, z + SG["DECK_RISE"], FIN_STONE, GUARD_NAMES["n_shoe"]),
            (SG["GUARD_GLASS"], z + SG["DECK_RISE"], rail, FIN_GLASS, GUARD_NAMES["n_guard"]),
            (SG["GUARD_RAIL"], rail, z + SG["GUARD_H"], FIN_BRASS, GUARD_NAMES["n_rail"]))


def stair_guard(rows, plan, stair, kw, trim_kw):
    """The house guard round the stair's cut, in the stair's frame, on its centre lines (the stair's guard): on the
    well's wall along both long sides and the drum end, and at the arrival end on the floor past the opening's line
    (no wall there) from the axis side to the top flight; the axis side's run corner to corner, the drum end and the
    arrival end butting into it and the outer side, which stops on the opening's line beside the arrival (open). A
    brass line flush in the floor along the arrival, SET off the opening's line."""
    f, z = plan["frame"], stair["z"]
    u1 = stair["rect"][1]
    ua, ub, va, vb = stair["guard"]
    side = stair["side"]
    v_in, v_out = (va, vb) if side > 0 else (vb, va)
    arrival_v, out_v = stair["arrivalV"]
    for w, za, zb, finish, name in _guard_layers(z):
        h = w / 2
        lo, hi = sorted((v_in + side * h, arrival_v))
        a0, a1 = sorted((v_in + side * h, v_out - side * h))
        for r in ((ua - h, ub + h, v_in - h, v_in + h), (ua - h, u1, v_out - h, v_out + h), (ua - h, ua + h, a0, a1),
                  (ub - h, ub + h, lo, hi)):
            rows.name(f.box(rows, *r, za, zb, finish=finish, flags=S, **kw), name)
    lo, hi = sorted((arrival_v, out_v))
    rows.name(f.box(rows, u1 + SET, u1 + SET + ST.BRASS_LINE, lo, hi, z + SET - ST.BRASS_LINE_D, z + SET,
                    finish=FIN_BRASS, flags=D, **trim_kw), GUARD_NAMES["n_trim"])


def service_shaft(rows, plan, shaft, kw, door_kw):
    """The service lift's enclosure over the floor, from its top to the hall's ceiling: walls the shaft's wallT thick
    on the floor's cut edge (the back and the ends ShaftWall, the door side LobbyWall), the landing door on the door
    side (seoul_towers_lift.door_leaves: SERVICE_DOOR_W wide, SERVICE_DOOR_H high, its leaves SERVICE_DOOR_NAME, the
    house service lift's Kit.Lifts.Service.DoorName) and the wall over it."""
    (cx, cy), dx, t = shaft["centre"], shaft["doorX"], shaft["wallT"]
    lay = dict(x=lambda u: cx + dx * u, cy=cy)      # u toward the door, along plan x; v along plan y
    z0, z1 = shaft["z"], plan["z"]["ceiling"]
    hu, hv, a = DP.SHAFT_X / 2, DP.SHAFT_Y / 2, DP.SERVICE_DOOR_W / 2
    wall = dict(finish=FIN_BLACKSTONE, flags=S, **kw)
    for r in ((-hu, -hu + t, -hv, hv), (-hu + t, hu - t, -hv, -hv + t), (-hu + t, hu - t, hv - t, hv)):
        rows.name(local_box(rows, lay, *r, z0, z1, **wall), N_SHAFT)
    for r in ((hu - t, hu, -hv, -a, z0), (hu - t, hu, a, hv, z0), (hu - t, hu, -a, a, z0 + DP.SERVICE_DOOR_H)):
        rows.name(local_box(rows, lay, *r, z1, **wall), N_WALL)
    door_leaves(rows, lay, hu - t / 2, -a, a, z0, DP.SERVICE_DOOR_H, door_kw, name=DP.SERVICE_DOOR_NAME)


# ---------------------------------------------------------------------------------------------------- the ring's face
def _yaw_long(poly):
    """The yaw of a polygon's longest edge: plate()'s frame, so a band along it is one box and two wedges."""
    n = len(poly)
    a, b = max(((poly[k], poly[(k + 1) % n]) for k in range(n)), key=lambda e: vlen(vsub(e[1], e[0])))
    return math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))


def _off_door(plan, quad):
    """The quad less the street door's opening (its width across the glass), as 0 to 2 convex pieces."""
    c, nrm = plan["entrance_at"], plan["entrance_normal"]
    t = (-nrm[1], nrm[0])
    mid = (sum(p[0] for p in quad) / len(quad), sum(p[1] for p in quad) / len(quad))
    if vlen(vsub(mid, c)) > L.CANOPY_W + max(vlen(vsub(p, mid)) for p in quad):
        return [quad]
    w0 = vdot(t, c)
    half = (plan["entrance"][1] - plan["entrance"][0]) / 2
    return [ccw(p) for p in (clip(quad, t, w0 + half), clip(quad, (-t[0], -t[1]), -(w0 - half))) if len(p) > 0]


def foot_band(rows, plan, piers, kw):
    """s2's foot band along the ring's outer face: the plinth under the louvres and the piers' shoes (Charcoal, its body
    FLUTE_D back with the ribs between its flutes in front, items 49, 50 and 59), the Glow strip,
    the stone lip, each layer stopping END_GAP short of the end runs' parts beside it at both ends (DP.ring_layer with
    its z range; an end run may cross the ring's skin); the Glow strip and the lip stop SET short of each pier's shoe
    (seoul_towers_ring_plan.shoe_half), which stands on the plinth."""
    rd = plan["ring"]
    for quad in DP.ring_layer(plan, RP.FLUTE_D, rd["skin"], z0=0.0, z1=rd["plinth_h"]):
        for piece in _off_door(plan, quad):
            plate(rows, piece, 0.0, rd["plinth_h"], _yaw_long(piece), finish=TRING.FIN_CHARCOAL, flags=SD.LOCKED, **kw)
    for quad in DP.ring_layer(plan, 0.0, RP.FLUTE_D, z0=0.0, z1=rd["plinth_h"]):
        for piece in _off_door(plan, quad):
            for rib in RP.plinth_flutes(plan, piece):
                plate(rows, rib, 0.0, rd["plinth_h"], _yaw_long(rib), finish=TRING.FIN_CHARCOAL, flags=SD.LOCKED,
                      **kw)
    layers = ((rd["lip_w"], rd["lip_w"] + rd["glow_w"], rd["plinth_h"], rd["plinth_h"] + rd["glow_h"], SD.GLOW,
               SD.GLOW_FLAGS, True),
              (0.0, rd["lip_w"], rd["plinth_h"], rd["plinth_h"] + rd["lip_h"], SD.STONE, SD.PLAIN, True))
    for out_from, out_to, z0, z1, finish, flags, shoes in layers:
        for quad in DP.ring_layer(plan, out_from, out_to, z0=z0, z1=z1):
            for piece in _off_door(plan, quad):
                parts = [piece]
                if shoes:
                    parts = RP.cut_spans(piece, piers, (out_from + out_to) / 2, RP.shoe_half() + SET)
                for part in parts:
                    plate(rows, part, z0, z1, _yaw_long(part), finish=finish, flags=flags, **kw)


# ---------------------------------------------------------------------------------------------------- the glazing
def _in(t):
    """The inward normal of a CCW chain's segment with unit tangent t."""
    return (-t[1], t[0])


def _mullion(rows, p, t, z0, z1, kw):
    """A mullion inside the glass (the louvres stand outside it)."""
    n = _in(t)
    c = (p[0] + n[0] * (GLASS_T + FIN2_D) / 2, p[1] + n[1] * (GLASS_T + FIN2_D) / 2)
    box_at(rows, c, t, FIN2_W, FIN2_D, z0, z1, finish=FIN_STAINLESS, flags=S, **kw)


def _pane(rows, p0, p1, t, z0, z1, kw, transom=True):
    """Glass from z0 to z1 on p0..p1, cut by a transom inside it at the storey line when it spans it."""
    mid, length = vlerp(p0, p1, 0.5), vlen(vsub(p1, p0))
    cuts = [(z0, z1)]
    if transom and z0 < FLOOR - FIN2_W < z1 - FIN2_W:
        cuts = [(z0, FLOOR - FIN2_W / 2), (FLOOR + FIN2_W / 2, z1)]
        n = _in(t)
        c = (mid[0] + n[0] * (GLASS_T + FIN2_D) / 2, mid[1] + n[1] * (GLASS_T + FIN2_D) / 2)
        box_at(rows, c, t, length - FIN2_W, FIN2_D, FLOOR - FIN2_W / 2, FLOOR + FIN2_W / 2, finish=FIN_STAINLESS,
               flags=S, **kw)
    for a, b in cuts:
        box_at(rows, mid, t, length, GLASS_T, a, b, finish=FIN_GLASS, flags=S, **kw)


def _bay_marks(plan, cuts):
    """The bay mullions' arcs on the ring's glass: midway between neighbouring piers, and from each end pier toward
    the glass's ends every half pitch."""
    glass, half = plan["glass"], plan["ring"]["pier_pitch"] / 2
    mids = [(c0 + c1) / 2 for c0, c1 in cuts]
    if len(mids) == 0:
        return []
    out = [(a + b) / 2 for a, b in zip(mids, mids[1:])]
    out += [mids[0] - j * half for j in range(1, int(mids[0] // half) + 1)]
    out += [mids[-1] + j * half for j in range(1, int((glass.length - mids[-1]) // half) + 1)]
    return out


def glass_splits(plan, k, cuts):
    """Facet k's split arcs on the ring's glass, its ends included: the bay mullions (_bay_marks), the door's edges and
    the piers' sides (cuts: seoul_towers_ring_plan.glass_cuts); no bay mullion in the door or within ENTRANCE_W / 2
    of its edges (where its leaves park), nor within MIN_BAY of a facet's end or a pier."""
    glass = plan["glass"]
    a, b = glass.cum[k], glass.cum[k + 1]
    e0, e1 = plan["entrance"]
    edges = [e for e in (e0, e1) if a + MIN_BAY < e < b - MIN_BAY]
    sides = [c for cut in cuts for c in cut if a < c < b]
    pts = [s for s in _bay_marks(plan, cuts)
           if a + MIN_BAY < s < b - MIN_BAY and not e0 - ENTRANCE_W / 2 < s < e1 + ENTRANCE_W / 2
           and all(s < c0 - MIN_BAY or s > c1 + MIN_BAY for c0, c1 in cuts)]
    return sorted([a, b] + pts + edges + sides)


def _in_cut(s, cuts):
    return any(c0 - EPS <= s <= c1 + EPS for c0, c1 in cuts)


def _door_head(rows, plan, p0, p1, t, s0, s1, kw):
    """The door's head member over p0..p1 (arcs s0..s1), short of the full-height mullions at the door's edges."""
    e0, e1 = plan["entrance"]
    cut0 = FIN2_W / 2 if abs(s0 - e0) < EPS else 0.0
    cut1 = FIN2_W / 2 if abs(s1 - e1) < EPS else 0.0
    length = vlen(vsub(p1, p0))
    a, b = vlerp(p0, p1, cut0 / length), vlerp(p0, p1, 1 - cut1 / length)
    box_at(rows, vlerp(a, b, 0.5), t, length - cut0 - cut1, FIN2_D, DOOR_H, DOOR_H + HEAD_H, finish=FIN_STAINLESS,
           flags=S, **kw)


def ring_glazing(rows, plan, cuts, kw):
    """The ring's glass bays, its mullions (stopping under the cove's ledge, ZC - COVE_DROP) and the street door's head
    and transom; none across a pier (cuts: seoul_towers_ring_plan.glass_cuts), whose sides end the panes beside it."""
    glass = plan["glass"]
    e0, e1 = plan["entrance"]
    top = ZC - ST.COVE_DROP - SET
    sides = [c for cut in cuts for c in cut]
    for k in range(glass.n):
        a, b, t = glass.edge(k)
        splits = glass_splits(plan, k, cuts)
        for i, s in enumerate(splits[:-1]):
            if any(abs(s - c) <= EPS for c in sides):
                continue
            p = glass.point(s)[0] if i > 0 else a
            tt = t if i > 0 or k == 0 else vunit((t[0] + glass.edge(k - 1)[2][0], t[1] + glass.edge(k - 1)[2][1]))
            inside_door = e0 + SET < s < e1 - SET
            _mullion(rows, p, tt, DOOR_H + HEAD_H if inside_door else 0.0, top, kw)
        for s0, s1 in zip(splits, splits[1:]):
            if _in_cut((s0 + s1) / 2, cuts):
                continue
            f = glass.cum[k + 1] - glass.cum[k]
            p0, p1 = vlerp(a, b, (s0 - glass.cum[k]) / f), vlerp(a, b, (s1 - glass.cum[k]) / f)
            if e0 - SET <= (s0 + s1) / 2 <= e1 + SET:
                _door_head(rows, plan, p0, p1, t, s0, s1, kw)
                _pane(rows, p0, p1, t, DOOR_H + HEAD_H, ZC, kw)
            else:
                _pane(rows, p0, p1, t, 0.0, ZC, kw)
    _mullion(rows, glass.poly[-1], glass.edge(glass.n - 1)[2], 0.0, top, kw)


def _run(rows, plan, points, z0, z1, kw):
    """Glass along an open chain (moved GLASS_T / 2 toward the hall), a mullion at each inner joint and its far end."""
    line = DP.hall_side(plan, points, GLASS_T / 2)
    for p, q in zip(line, line[1:]):
        t = vunit(vsub(q, p))
        if vdot(_in(t), vsub(p, plan["root"])) < 0:
            t = (-t[0], -t[1])
        _pane(rows, p, q, t, z0, z1, kw)
    for i in range(1, len(line)):
        t = vunit(vsub(line[i], line[i - 1]))
        if vdot(_in(t), vsub(line[i], plan["root"])) < 0:
            t = (-t[0], -t[1])
        _mullion(rows, line[i], t, z0, z1, kw)


def joint_glazing(rows, plan, kw):
    """The end lines' glass (floor to ceiling), the neck's end walls and the clerestory over the neck's roof along the
    hall's drum side (to the ceiling)."""
    z = plan["z"]
    for run in plan["end_glass"]:
        _run(rows, plan, run, z["floor_top"], ZC, kw)
    _run(rows, plan, plan["clerestory"], z["neck_top"], ZC, kw)
    neck_walls(rows, plan, kw)


def neck_walls(rows, plan, kw):
    """The neck's glass end walls along the opening's end rays, floor to s2's head."""
    z = plan["z"]
    for e, p in plan["neck_walls"]:   # just inside the opening's span, so s2's drum stopping at its edge stays clear
        t = vunit(vsub(p, e))
        n = (-t[1], t[0])
        if vdot(n, vsub(plan["opening"], e)) < 0:
            n = (-n[0], -n[1])
        mid = vlerp(e, p, 0.5)
        c = (mid[0] + n[0] * (GLASS_T / 2 + SET), mid[1] + n[1] * (GLASS_T / 2 + SET))
        box_at(rows, c, t, vlen(vsub(p, e)), GLASS_T, z["floor_top"], z["head"], finish=FIN_GLASS, flags=S, **kw)


def chain_cove(rows, plan, kw):
    """Fitout.cove's ledge, lip and glow along the ring's glass under the ceiling, stopping COVE_D short of its ends."""
    glass = plan["glass"]
    cove_run(rows, glass.part(ST.COVE_D, glass.length - ST.COVE_D), GLASS_T / 2, kw)


def hall_cove(rows, plan, site, kw):
    """The cove round a kit tower's hall walls: one closed ring (L.cove), or where a megacolumn's envelope reaching
    the cove's height comes within COLUMN_GAP of its band (the walls to COVE_D in), open runs (cove_run) that stop
    where the envelope grown by COLUMN_GAP projects on the walls."""
    hall = plan["hall"]
    ring = Ring(hall)
    z0 = ZC - ST.COVE_DROP
    cut = []
    for c in site[DP.COLUMNS]:
        if c["z1"] <= z0 or c["z0"] >= ZC:
            continue
        grown = ccw(DL.offset(c["env"], DP.COLUMN_GAP))
        for k in range(ring.n):
            a, b, t = ring.edge(k)
            n_in = (-t[1], t[0])
            band = ccw([a, b, (b[0] + n_in[0] * ST.COVE_D, b[1] + n_in[1] * ST.COVE_D),
                        (a[0] + n_in[0] * ST.COVE_D, a[1] + n_in[1] * ST.COVE_D)])
            if DL.clearance(band, c["env"]) >= DP.COLUMN_GAP:
                continue
            along = [vdot(vsub(q, a), t) for q in grown]
            span = ring.cum[k + 1] - ring.cum[k]
            cut.append((ring.cum[k] + max(0.0, min(along)), ring.cum[k] + min(span, max(along))))
    if len(cut) == 0:
        L.cove(rows, ccw(DL.offset(hall, GLASS_T / 2)), kw)   # L.cove's glass line GLASS_T / 2 out: its wall the hall's
        return
    cut.sort()
    merged = [list(cut[0])]
    for c0, c1 in cut[1:]:
        if c0 <= merged[-1][1]:
            merged[-1][1] = max(merged[-1][1], c1)
        else:
            merged.append([c0, c1])
    twice = Chain(hall + hall + hall[:1])   # the walls twice round, so a run may pass the ring's start
    for (_, s0), (s1, _) in zip(merged, merged[1:] + [[merged[0][0] + ring.length, 0.0]]):
        if s1 - s0 > ST.COVE_D:
            cove_run(rows, twice.part(s0, s1), 0.0, kw)


def cove_run(rows, pts, wall_in, kw):
    """Fitout.cove's ledge, lip and glow under the ceiling along an open chain whose inside is on its left, the
    cove's wall wall_in in from it."""
    wall = offset_chain(pts, wall_in)
    inner = offset_chain(pts, wall_in + ST.COVE_D)
    lip = offset_chain(pts, wall_in + ST.COVE_D - ST.COVE_T / 2)
    glow = offset_chain(pts, wall_in + ST.COVE_D - ST.COVE_T - ST.GLOW_W / 2)
    z0 = ZC - ST.COVE_DROP
    z_top = z0 + ST.COVE_T
    z_lip = ZC - ST.COVE_DROP / 2
    for k in range(len(pts) - 1):
        t = vunit(vsub(wall[k + 1], wall[k]))
        yaw = math.degrees(math.atan2(t[1], t[0]))
        for part in plate(rows, [wall[k], wall[k + 1], inner[k + 1], inner[k]], z0, z_top, yaw, finish=FIN_CONCRETE,
                          flags=S, **kw):
            rows.name(part, N_COVE[0])
        zl = (z_top + z_lip) / 2
        rows.name(TR.member(rows, lip[k] + (zl,), lip[k + 1] + (zl,), ST.COVE_T, z_lip - z_top, finish=FIN_CONCRETE,
                            flags=S, **kw), N_COVE[1])
        zg = z_top + ST.DIFFUSER_T / 2
        part = TR.member(rows, glow[k] + (zg,), glow[k + 1] + (zg,), ST.GLOW_W, ST.DIFFUSER_T, finish=FIN_GLOW,
                         flags=DN, **kw)
        rows.name(part, N_COVE[2])
        rows.light(part, LIGHT_COVE, "", 0, 0, 0, "", shadows=True)


def _chain_hit(points, a, d):
    """The first crossing of the ray from a along d with an open chain, or None."""
    best = None
    for p, q in zip(points, points[1:]):
        e = vsub(q, p)
        den = d[0] * e[1] - d[1] * e[0]
        if abs(den) < EPS:
            continue
        w = vsub(p, a)
        t = (w[0] * e[1] - w[1] * e[0]) / den
        f = (w[0] * d[1] - w[1] * d[0]) / den
        if t > 0 and 0 <= f <= 1 and (best is None or t < best):
            best = t
    return None if best is None else (a[0] + d[0] * best, a[1] + d[1] * best)


def neck_lights(rows, plan, kw):
    """A downlight under the neck's roof on the opening's axis and each exit's, midway from the seam to the hall."""
    for p in [plan["opening"]] + plan["exits"]:
        d = vunit(vsub(p, plan["root"]))
        q = _chain_hit(plan["drum_chain"], p, d)
        if q is None:
            raise ValueError(f"seoul_towers_lobby_design: {plan['key']}'s neck has no hall side behind {p}")
        c = vlerp(p, q, 0.5)
        part = box_at(rows, c, d, DOWNLIGHT, DOWNLIGHT, plan["z"]["head"] - RECESS, plan["z"]["head"], finish=FIN_GLOW,
                      flags=DN, **kw)
        rows.light(part, LIGHT_DOWN, DOWN_FACE, 0, 0, 0, "", shadows=True)


# ---------------------------------------------------------------------------------------------------- fit-out
def stadium_sign(rows, plan, at, kw):
    """The way to the stadium (answer 21): a stone pylon by a portal jamb, its plates facing the lobby."""
    frame = plan["frame"]
    c = frame.plan(*at)
    facing(rows, c, frame.d, DP.PYLON_W, DP.PYLON_D, 0.0, PYLON_H, finish=FIN_BLACKSTONE, **dict(kw, flags=""))
    off = DP.PYLON_D / 2 + L.PLATE_T / 2
    pc = (c[0] + frame.d[0] * off, c[1] + frame.d[1] * off)
    top = PYLON_H - DP.BAND / 2
    L.plates(rows, pc, frame.d, DP.PYLON_W - 2 * L.MULLION_W, [(STADIUM_KO, top - DP.BAND, top),
                                                                (STADIUM_EN, top - 2 * DP.BAND, top - 3 * DP.BAND / 2)],
             dict(kw, flags=""))


def fitout(rows, plan, lay, spots, tower, meta):
    L.core_skin(rows, lay, meta("core", M_CORE))
    L.name_sign(rows, plan, lay, tower, meta("sign", M_CORE))
    L.desk(rows, plan, *spots["desk"], meta("desk", M_FITOUT))
    for along, across in spots["groups"]:
        L.seating(rows, plan, along, across, meta("seating", M_FITOUT))
    for along, across in spots["planters"]:
        L.tree(rows, plan, plan["frame"].plan(along, across), meta("planter", M_FITOUT))
    stadium_sign(rows, plan, spots["pylon"], meta("sign", M_FITOUT))


# ---------------------------------------------------------------------------------------------------- the lobby
def ring_lobby(ctx, rows, plan, lobby, tower, meta):
    """The foot ring's own parts (a design tower off the kit): its foot band, frame, glass, street door leaves, the
    joint's glazing and the cove along the ring's glass."""
    piers = RP.pier_spots(plan)
    foot_band(rows, plan, piers, meta("foot", M_RING))
    ring_metas = {key: meta(key, M_RING)["meta"] for key in TRING.ROLES}
    TRING.build(rows, plan, lobby, ring_metas.__getitem__, tower["model"], RP.ring_number(ctx, plan),
                RP.band_stops(ctx, plan))
    ring_glazing(rows, plan, RP.glass_cuts(plan, piers), meta("glazing", M_GLAZING))
    L.entrance_leaves(rows, plan, meta("entrance", M_GLAZING), set_in=DP.leaf_set_in())
    joint_glazing(rows, plan, meta("neck_glass", M_GLAZING))
    chain_cove(rows, plan, meta("cove", M_SHELL))


def hall_lobby(rows, plan, site, meta):
    """A kit tower's hall's own parts: the street door's leaves parked inside its walls (when it has a street door;
    else HALL's NOTE, once per build), the neck's glass end walls and the cove round the walls under the ceiling
    (hall_cove)."""
    if not plan["street_door"]:
        print(HALL.no_door_note(plan["key"]))
    else:
        L.entrance_leaves(rows, dict(glass=plan["wall"], entrance=plan["entrance"]), meta("entrance", M_GLAZING),
                          set_in=HALL.LEAF_SET_IN)
    neck_walls(rows, plan, meta("neck_glass", M_GLAZING))
    hall_cove(rows, plan, site, meta("cove", M_SHELL))


def build_design_lobby(ctx, rows, tower, ids, site, footprint):
    plan = DP.design_plan(ctx, tower)
    kit = ST.is_kit(tower)
    lay = lift_layout(ctx, tower)
    mine = DP.near(site, plan)
    heads = DP.below_heads(ctx, tower, site)
    zone = DP.arrival_zone(heads)
    spots = DP.fitout_spots(plan, lay, zone, mine)
    lobby, meta = _models(rows, tower, ids)
    regions = (plan["hall"], None) if kit else RP.slab_regions(ctx, plan)
    st = T.stair_plan(ctx, tower, plan, lay, zone, mine, spots)
    slabs(rows, plan, lay, mine, heads, st, regions, dict(floor=meta("floor", M_SHELL),
                                                                      ceiling=meta("ceiling", M_CEILING),
                                                                      roof=meta("roof", M_RING),
                                                                      neck=meta("neck", M_SHELL)))
    apron(ctx, rows, plan, footprint, meta("floor", M_SHELL))
    stair_guard(rows, plan, heads[DP.HEAD_STAIR], meta("guard", DP.M_HEADS), meta("guard", DP.M_HEADS))
    service_shaft(rows, plan, heads[DP.HEAD_SHAFT], meta("shaft", DP.M_HEADS), meta("shaft_door", DP.M_HEADS))
    if kit:
        hall_lobby(rows, plan, mine, meta)
    else:
        ring_lobby(ctx, rows, plan, lobby, tower, meta)
    neck_lights(rows, plan, meta("light", M_SHELL))
    core_inlay(rows, lay, meta("inlay", M_SHELL))
    if plan["street_door"]:
        e_frame = DP.TowerFrame(plan["entrance_at"], math.degrees(math.atan2(plan["entrance_normal"][1],
                                                                             plan["entrance_normal"][0])))
        L.canopy(rows, dict(frame=e_frame), meta("canopy", M_SHELL), box=DP.canopy_rect(plan))
    _, row = lift_lobby(rows, tower, plan["z"]["floor_top"], lobby, ctx=ctx, ids=ids, floor_key=FLOOR_LOBBY,
                        z_base=plan["z"]["floor_bottom"], z_top=plan["z"]["terrace"] - CAR_SLAB)
    fitout(rows, plan, lay, spots, tower, meta)
    terrace_row, terrace = T.build_terrace(ctx, rows, tower, ids, plan, lay, mine, st)
    opens = [dict(kind=kind, poly=[DP.xy_row(p) for p in poly], z0=z0, z1=z1)
             for kind, poly, z0, z1 in DP.openings(plan)]
    x0, y0, x1, y1 = zone
    arrival = dict(x0=x0, y0=y0, x1=x1, y1=y1, z=plan["z"]["floor_top"], stairW=DP.STAIR_CUT_W, liftW=DP.SHAFT_Y,
                   depth=x1 - x0)
    return row, terrace_row, opens, arrival, terrace, DP.heads_row(heads)


def add_design(ctx, rows, towers, ids):
    site = DP.site_obstacles(ctx)
    feet = {f["name"]: f["points"] for f in ST.footprints(ctx) if f["part"] == ST.FOOTPRINT_TOWER}
    out = {KEY_LIFTS: {}, KEY_OPENINGS: {}, KEY_ARRIVALS: {}, KEY_TERRACES: {}, DP.KEY_BELOW_HEADS: {}}
    for tower in towers:
        row, terrace_row, opens, arrival, terrace, heads = build_design_lobby(ctx, rows, tower, ids, site,
                                                                              feet[tower["nameEn"]])
        out[KEY_LIFTS][tower["key"]] = {FLOOR_LOBBY: row, T.FLOOR_TERRACE: terrace_row}
        out[KEY_OPENINGS][tower["key"]] = opens
        out[KEY_ARRIVALS][tower["key"]] = arrival
        out[KEY_TERRACES][tower["key"]] = terrace
        out[DP.KEY_BELOW_HEADS][tower["key"]] = heads
    return out
