#!/usr/bin/env python3
"""A design tower's ground lobby, its plan (brief 42, s4; answers 87 to 91, 96 to 100, 105 and 106): pure Python on
ctx, the tower record (seoul_towers.tower_records, source DESIGN) and its joint with the drum
(seoul_towers_joint.joint), with no rows of its own. seoul_towers_lobby_design builds from it and
seoul_towers_lobby_checks checks against it. The rig's clearance boxes come from s3's seoul_production.rig_envelopes
and the archive's portal jambs from their archive boxes as s2's seoul_stadium_entrances builds them (ctx and the
archive only), so the plan runs before or without any other section.

API (plan studs; z above the street)
    design_plan(ctx, tower) -> dict, the lobby's plan:
        key, centre, root, bearing (plan degrees of the opening's middle about ctx.root), half (the opening's
            half-angle), frame (TowerFrame: along the axis away from the drum, toward the street; across to its left),
            axis (frame.d)
        base       the base ring (CCW); hall the foot ring's outline (the joint's J_RING: the base and the ring)
        lobby      the floor's outline: the hall and the neck, one polygon from the ring's outer face to s2's seam
        neck       the joint between the hall's drum side and the seam over the opening, roofed at s2's opening head
        band       the ring's roof (the terrace), from the base line (SET out, clear of the facade's slab edge) to the
                   ring's outer face, ending at the joint's end lines
        seam       the seam's chain over the opening, edge to edge; edges the opening's two edge points
        drum_chain the hall's drum side over the neck, end ray to end ray
        clerestory the clerestory's line: the drum chain, starting at the ring glass's end where an end ray meets
                   the end line outside the ring's glass (the end run glazes that stretch to the ceiling)
        end_glass  the end lines' two short glass runs, each from the ring's glass (its centre line's crossing of the
                   end line) to the end ray, which may cross the ring's skin (the foot band stops short of it)
        neck_walls the neck's two glass end walls [(seam edge, end line point)] along the opening's end rays
        exits      the seam's points on the exits' axes either side of the bearing (answer 91); opening its point on
                   the bearing
        glass      the ring's outer glass line (seoul_towers_layout.Chain, its centre line), CCW end to end
        entrance   the street entrance's arc (s0, s1) on glass, centred where the axis crosses it; entrance_at that
                   point, entrance_normal its outward normal
        z          {floor_top, floor_bottom (s2's slab), head (s2's opening head: the neck roof's underside), neck_top,
                   ceiling (ZC), top_glass, terrace (TERRACE_Z)}
        ring       ring_dims(ctx)
    ring_dims(ctx) -> dict: s2's fins and foot band in studs: fin_d, fin_t, pitch (the drum's FIN_STEP of arc at
        FIN_R0), bay_fins, plinth_h, glow_w, glow_h, lip_w, lip_h, and skin (the glass's outer face to the ring's
        outer face, as the drum's FIN_R0 to its plinth face)
    ring_layer(plan, out_from, out_to, inset=0.0, z0=None, z1=None) -> [quad]: the ring's band between out_from and
        out_to (studs in from its outer face), convex pieces per base facet, those across an end line (moved inset
        toward the hall) cut to the part outside it (outside_pieces, so the cut follows the end line's bends), those
        inside it left out; given z0..z1, each piece near an end also END_GAP clear of the end runs' parts standing in
        that range (the foot band, b3)
    end_cut(plan, poly, depth) -> (nrm, c): the half-plane depth toward the hall from the end line's segment across poly
    hall_side(plan, points, d), hall_normal(plan, p, q): an open chain moved d toward the hall (away from the drum's
        centre); a segment's direction and its normal toward the hall
    end_run_parts(plan) -> per end [(kind, polygon, z0, z1)]: the end runs' panes, transoms and mullions as built
    end_glazing() -> how far the end lines' glazing stands toward the hall from the end line (its glass and mullions)
    canopy_rect(plan) -> (u0, u1, half): the canopy in the entrance's frame (entrance_at, entrance_normal): from the
        glass's outer face out CANOPY_D past the ring's outer face, CANOPY_W wide
    site_obstacles(ctx) -> {COLUMNS: [{id, foot, foot_z0, foot_top, env, z0, z1}], JAMBS: [{id, poly, z0, z1}],
        RIG: [{id, role, poly, z0, z1}]}: s3's rig envelopes (seoul_production.rig_envelopes, every margin s3's) as
        plan polygons with their z ranges (RIG: the footings, columns, column feet, collecting beams and radial
        trusses), each megacolumn's foot zone (foot, foot_z0 to foot_top) and shaft (env, z0 to z1) paired from them,
        and the archive's portal jambs (jamb_block)
    envelope_block(envelope) -> (plan polygon, z0, z1): one of rig_envelopes' boxes
    jamb_block(ctx, obj) -> (plan polygon, z0, z1): an archive portal jamb as s2 builds it (seoul_stadium_entrances:
        its archive box from s2's slab top to the box's height, its brass lines BRASS_PROUD proud of it)
    meets(plan, poly) -> whether a convex plan polygon reaches into the lobby's floor outline (or it into the polygon)
    near(site, plan) -> the same, only the columns and jambs meeting the lobby (RIG whole)
    column_holes(region, site, field) -> [polygon]: each column's FIELD ("foot" or "env") grown by COLUMN_GAP and
        clipped to the region, the holes region_plate reads after the region (even-odd) so every slab leaves the gap
    outside_pieces(quad, poly) -> [quad]: the parts of a convex quad outside a convex CCW polygon, as convex pieces
        meeting flush on the polygon's vertex bisectors
    arrival_zone(plan, lay, site) -> (x0, y0, x1, y1): s5's arrival zone (answer 100), axis-aligned: ARRIVAL_DEPTH
        along plan x, ARRIVAL_STAIR_W + ARRIVAL_LIFT_W along plan y; inside the base CLEAR_AISLE in from its line,
        CLEAR_PRIMARY off the axis, the core and every column and jamb; the nearest the axis, then the nearest the
        drum, on the drum side of the centre
    route_points(plan, lay) -> {name: (x, y)}: the routes' ends: ROUTE_OPENING, ROUTE_EXIT % n, ROUTE_HALL, ROUTE_STREET
    fitout_spots(plan, lay, zone, site) -> {desk, groups, planters, pylon}: (along, across) about the centre
    terrace_plan(plan, site) -> the Terraces table's row: {z, outline, outerEdge, ends, holes}: holes the rig columns'
        cuts in the walkable outline (column_holes of the ring's roof, read even-odd with it)
    core_poly(lay), rect_poly((x0, y0, x1, y1)), xy_row(p): the core's plan footprint, a rect's polygon, a point's row
    glass_in() -> how far the glazing stands in from the ring glass's centre line (half the glass, a mullion's depth)
    leaf_set_in() -> the street door's parked leaves' middle, in from that line: SET inward of the mullions
    openings(plan) -> [(kind, polygon, z0, z1)]: the street entrance's canopy and the joint (the neck's hull)

Decisions
- The lobby is one floor at s2's slab top from the ring's outer face to the seam (answers 88 and 89). The hall (the
  base and the ring) has the house lobby's ceiling (ZC); the neck between the hall and the seam is roofed at s2's
  opening head and closed by glass end walls on the opening's end rays, and a clerestory over its roof closes the
  hall's drum side to the ceiling. The neck's roof is s2's OPENING_FRAME deep, so s2's fins over the opening, which
  start that far over an opening's head, stand on it.
- The ring's outer face takes s2's drum section (answers 57 and 87, d2's warm foot ring): glass at its inner face,
  Stainless fins at s2's pitch outside it, a BlackStone plinth under them with a Glow strip behind a stone lip.
- Every rig megacolumn the lobby meets (s3's ENVELOPE_COLUMN and ENVELOPE_COLUMN_FOOT, answers 117 and 137: the rig
  does not move) stands in a clear gap, COLUMN_GAP (a stone joint's width, Kit.Detail.JOINT): the floor is cut round
  its foot zone and the hall's ceiling, the ring's roof and the neck's roof round its shaft's envelope, each grown by
  the gap. seoul_towers_lobby_design_checks holds every lobby part that far from it.
- The routes run on a coarser grid than the archive lobby's (DESIGN_ROUTE_CELL): the design lobby has about ten times
  its floor, and both radii checked (CLEAR_PRIMARY / 2 and AgentRadius) span at least two cells.
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_production as PRODUCTION  # noqa: E402
import seoul_production_rig as PR  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_drum as SD  # noqa: E402
import seoul_stadium_entrances as SE  # noqa: E402
import seoul_stadium_geom as SG  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_joint as TJ  # noqa: E402
from seoul_towers_layout import (  # noqa: E402
    CANOPY_D, CANOPY_T, CANOPY_W, CHAIR_DEPTH, CHAIR_GAP, CLEAR_AISLE, CLEAR_PRIMARY, ENTRANCE_W, EPS, FIN2_D,
    FIN2_W, FLOOR, GLASS_T, KIND_ENTRANCE, KIND_JOINT, LOBBY_H, RP, SET, TABLE_HALF, TOP_GLASS, ZC, Chain, area,
    ccw, clip, contains, dedupe, hull, inside, kit_detail, offset_chain, seg_dist, vdot, vlen, vsub, vunit)
from seoul_towers_lift import local_rect  # noqa: E402

# ---------------------------------------------------------------------------------------------------- names
SECTION_STADIUM, SECTION_PRODUCTION = "Stadium", "Production"   # seoul_plan.SECTIONS' keys (SeoulNames.Plan's)
COLUMNS, JAMBS, RIG = "columns", "jambs", "rig"                 # site_obstacles' keys
FOOT, ENV = "foot", "env"                                       # a column's foot zone and shaft (COLUMNS')
ENV_ID, ENV_ROLE, ENV_C, ENV_S, ENV_YAW = "Id", "Role", "C", "S", "Yaw"   # s3's rig_envelopes record fields
ROUTE_OPENING, ROUTE_HALL, ROUTE_STREET = "opening", "liftHall", "street"
ROUTE_EXIT = "exit%d"                                           # route_points' exits, numbered CCW from 1
END_PANE, END_MULLION, END_TRANSOM = "pane", "mullion", "transom"   # end_run_parts' kinds

# ---------------------------------------------------------------------------------------------------- others' values
BAND = kit_detail("BAND")                               # board-formed concrete's band (seoul_towers_lobby's)
QUARTER_TURN = 90.0                                     # s2's jamb box: its own x across its archive axis

# ---------------------------------------------------------------------------------------------------- decisions
DESIGN_ROUTE_CELL = 1.0        # the design lobby's route grid (module docstring)
COLUMN_GAP = kit_detail("JOINT")   # the clear gap round each rig column the lobby meets: a stone joint (docstring)
ARRIVAL_STAIR_W = 24.0         # answer 100: s5's podium stair, a 20-riser switchback about 24 wide
ARRIVAL_LIFT_W = 20.0          # s5's service lift, about 15 by 20: its longer side, so it fits either way round
ARRIVAL_DEPTH = 60.0           # the zone about 60 deep, along plan x (the lift's door faces plan +x or -x)
ARRIVAL_STEP = 1.0             # the zone's search step, across and along the axis
DESK_D = RP["HOST_DESK_D"]     # the reception desk's depth (seoul_towers_lobby's DESK_D)
DESK_ALONG = 0.55              # the desk and the front seating group: this share of the way from the core to the
                               # street entrance (seoul_towers_lobby's)
GROUP_HALF = TABLE_HALF + CHAIR_GAP + CHAIR_DEPTH   # a seating group's half side (table, gap, chair)
PLANTER = 2 * RP["UMBRA_POT"]  # a tree planter's side (seoul_towers_lobby's)
PYLON_W, PYLON_D = 3 * BAND, BAND / 2   # the stadium sign's pylon (seoul_towers_lobby's)
END_GAP = SET                  # b3 (b1's measure): the foot band stops this far short of the end runs, every end


class TowerFrame:
    """A tower's frame: u (along) from its centre away from the drum, toward the street; v (across) to its left."""

    def __init__(self, centre, yaw):
        self.o = centre
        self.yaw = yaw
        self.d = (math.cos(math.radians(yaw)), math.sin(math.radians(yaw)))
        self.n = (-self.d[1], self.d[0])

    def plan(self, u, v):
        return (self.o[0] + u * self.d[0] + v * self.n[0], self.o[1] + u * self.d[1] + v * self.n[1])

    def uv(self, p):
        dx, dy = p[0] - self.o[0], p[1] - self.o[1]
        return (dx * self.d[0] + dy * self.d[1], dx * self.n[0] + dy * self.n[1])

    def box(self, rows, u0, u1, v0, v1, z0, z1, **kw):
        cx, cy = self.plan((u0 + u1) / 2, (v0 + v1) / 2)
        return rows.box(cx, cy, (z0 + z1) / 2, u1 - u0, v1 - v0, z1 - z0, self.yaw, **kw)


def ring_dims(ctx):
    return dict(fin_d=ctx.studs(dims.FIN_R1 - dims.FIN_R0), fin_t=ctx.studs(SD.FIN_T),
                pitch=ctx.studs(dims.FIN_R0 * math.radians(SD.FIN_STEP)), bay_fins=SD.FINS_PER_BAY,
                plinth_h=ctx.studs(SD.PLINTH_H), glow_w=ctx.studs(SD.FOOT_GLOW_W),
                glow_h=ctx.studs(SD.FOOT_GLOW_H), lip_w=ctx.studs(SD.FOOT_LIP_W), lip_h=ctx.studs(SD.FOOT_LIP_H),
                skin=ctx.studs(SD.PLINTH_APOTHEM - dims.FIN_R0))


# ---------------------------------------------------------------------------------------------------- the plan
def _at(root, deg, dist):
    r = math.radians(deg)
    return (root[0] + dist * math.cos(r), root[1] + dist * math.sin(r))


def _ray_far(ctx, poly, deg):
    root = (ctx.root.x, ctx.root.y)
    hit = DL.ray_hits(poly, root, deg)
    if hit is None:
        raise ValueError("seoul_towers_lobby_design_plan: a ray from the drum's centre misses its line")
    return _at(root, deg, hit[1])


def _axis_hit(glass, centre, d):
    """Where the ray from the centre along d first crosses the glass chain."""
    best = None
    for k in range(glass.n):
        a, b, _ = glass.edge(k)
        e = vsub(b, a)
        den = d[0] * e[1] - d[1] * e[0]
        if abs(den) < EPS:
            continue
        w = vsub(a, centre)
        t = (w[0] * e[1] - w[1] * e[0]) / den
        f = (w[0] * d[1] - w[1] * d[0]) / den
        if t > 0 and -EPS <= f <= 1 + EPS and (best is None or t < best[0]):
            best = (t, (centre[0] + d[0] * t, centre[1] + d[1] * t))
    if best is None:
        raise ValueError("seoul_towers_lobby_design_plan: the axis misses the ring's glass")
    return best[1]


def _exits(ctx, seam, bearing, half):
    out = []
    for n in range(1, len(dims.EXITS) + 1):
        deg = DL.archive_dir(ctx, dims.exit_deg(n))
        off = DL.wrap(deg - bearing)
        if abs(off) < half:
            out.append((off, _ray_far(ctx, seam, deg)))
    return [p for _, p in sorted(out)]


def _ends(ctx, base, end_line, edges, bearing):
    """The ring's two ends on the end line, the base's crossings of it and the end rays' points on it, each pair
    ordered (the outer chain's last end, its first)."""
    o_out = DL.split(DL.offset(base, TJ.TERRACE_OUT), end_line)[0]
    _, b_in = DL.split(base, end_line)
    side = 1 if DL.wrap(DL.angle_of(ctx, o_out[-1]) - bearing) > 0 else -1
    e_enter, e_leave = sorted(edges, key=lambda p: -side * DL.wrap(DL.angle_of(ctx, p) - bearing))
    p_enter = _ray_far(ctx, end_line, DL.angle_of(ctx, e_enter))
    p_leave = _ray_far(ctx, end_line, DL.angle_of(ctx, e_leave))
    return o_out, b_in, (e_enter, e_leave), (p_enter, p_leave)


def _from_point(chain, p):
    """An open chain from p on, when p lies on it (within SET): its points before p dropped; else the whole chain."""
    for k in range(len(chain) - 1):
        if seg_dist(p, chain[k], chain[k + 1]) <= SET:
            return [p] + chain[k + 1:]
    return chain


def design_plan(ctx, tower):
    j = TJ.joint(ctx, tower["nameEn"])
    base = ccw(tower["rings"][0][1])
    centre = tower["centre"]
    edges = j[TJ.J_OPENING][TJ.O_EDGES]
    a0 = DL.angle_of(ctx, edges[0])
    bearing = DL.wrap(a0 + DL.wrap(DL.angle_of(ctx, edges[1]) - a0) / 2)
    seam, end_line = DL.seam_line(ctx), DL.offset(DL.outer_line(ctx), TJ.PLANTER_W)
    o_out, b_in, (e_enter, e_leave), (p_enter, p_leave) = _ends(ctx, base, end_line, edges, bearing)
    o_leave, o_enter = o_out[0], o_out[-1]
    seam_chain = [e_enter] + DL.between(ctx, seam, e_enter, e_leave) + [e_leave]
    drum_chain = dedupe([p_enter] + DL.between(ctx, end_line, p_enter, b_in[0]) + b_in
                        + DL.between(ctx, end_line, b_in[-1], p_leave) + [p_leave])
    lobby = ccw(dedupe(o_out + DL.between(ctx, end_line, o_enter, p_enter) + [p_enter] + seam_chain + [p_leave]
                       + DL.between(ctx, end_line, p_leave, o_leave)))
    bs_out, bs_in = DL.split(DL.offset(base, SET), end_line)
    band = ccw(dedupe(o_out + DL.between(ctx, end_line, o_enter, bs_in[0]) + bs_out[::-1]
                      + DL.between(ctx, end_line, bs_in[-1], o_leave)))
    rd = ring_dims(ctx)
    glass_line = DL.offset(base, TJ.TERRACE_OUT - rd["skin"] - GLASS_T / 2)
    glass = Chain(dedupe(DL.split(glass_line, DL.offset(end_line, GLASS_T / 2))[0]))
    g_out = DL.split(glass_line, end_line)[0]
    g_leave, g_enter = g_out[0], g_out[-1]
    frame = TowerFrame(centre, bearing)
    s_e = glass.nearest(_axis_hit(glass, centre, frame.d))
    e_at, _, e_t = glass.point(s_e)
    head = ctx.z(dims.CONCOURSE_CLEAR)
    z = dict(floor_top=ctx.z(dims.SLAB_TOP), floor_bottom=ctx.z(dims.SLAB_BOTTOM), head=head,
             neck_top=head + ctx.studs(dims.OPENING_FRAME), ceiling=ZC, top_glass=TOP_GLASS, terrace=TJ.TERRACE_Z)
    if not z["neck_top"] < ZC:
        raise ValueError("seoul_towers_lobby_design_plan: the neck's roof reaches the lobby's ceiling")
    return dict(key=tower["key"], centre=centre, root=(ctx.root.x, ctx.root.y), bearing=bearing,
                half=j[TJ.J_OPENING][TJ.O_HALF], frame=frame, axis=frame.d, base=base,
                hall=ccw(j[TJ.J_RING][TJ.R_OUTLINE]), lobby=lobby, neck=ccw(dedupe(drum_chain + seam_chain[::-1])),
                band=band, seam=seam_chain, edges=[e_enter, e_leave], drum_chain=drum_chain, outer=o_out,
                end_glass=[dedupe([g_enter] + DL.between(ctx, end_line, g_enter, p_enter) + [p_enter]),
                           dedupe([p_leave] + DL.between(ctx, end_line, p_leave, g_leave) + [g_leave])],
                clerestory=_from_point(_from_point(drum_chain, g_enter)[::-1], g_leave)[::-1],
                neck_walls=[(e_enter, p_enter), (e_leave, p_leave)], joint=j, end_line=end_line, seam_line=seam,
                exits=_exits(ctx, seam, bearing, j[TJ.J_OPENING][TJ.O_HALF]), opening=_ray_far(ctx, seam, bearing),
                glass=glass, entrance=(s_e - ENTRANCE_W / 2, s_e + ENTRANCE_W / 2), entrance_at=e_at,
                entrance_normal=(e_t[1], -e_t[0]), ring=rd, z=z)


def end_cut(plan, poly, depth):
    """The half-plane (nrm, c), nrm . q >= c, that keeps what stands `depth` or more toward the hall from the end line's
    segment that crosses poly (the longest crossing; the nearest segment when none does), nrm its normal away from the
    drum's centre."""
    line, root = plan["end_line"], plan["root"]
    n = len(line)
    segs = [(line[k], line[(k + 1) % n]) for k in range(n)]

    def crossing(e):
        span = DL.segment_inside(e[0], e[1], poly)
        return -1.0 if span is None else (span[1] - span[0]) * vlen(vsub(e[1], e[0]))

    a, b = max(segs, key=lambda e: (crossing(e), -min(seg_dist(p, e[0], e[1]) for p in poly)))
    t = vunit(vsub(b, a))
    nrm = (t[1], -t[0])
    if vdot(nrm, vsub(root, a)) > 0:
        nrm = (-nrm[0], -nrm[1])
    return nrm, vdot(nrm, a) + depth


def hall_side(plan, points, d):
    """An open chain moved d toward the hall (away from the drum's centre)."""
    t = vunit(vsub(points[1], points[0]))
    left = (-t[1], t[0])
    sign = 1 if vdot(left, vsub(points[0], plan["root"])) > 0 else -1
    return offset_chain(points, sign * d)


def hall_normal(plan, p, q):
    """A run segment's unit direction and its normal toward the hall."""
    t = vunit(vsub(q, p))
    n = (-t[1], t[0])
    if vdot(n, vsub(p, plan["root"])) < 0:
        n = (-n[0], -n[1])
    return t, n


def _strip(p, q, n, d0, d1):
    """The rectangle over p..q from d0 to d1 along n, CCW."""
    return ccw([(p[0] + n[0] * d0, p[1] + n[1] * d0), (q[0] + n[0] * d0, q[1] + n[1] * d0),
                (q[0] + n[0] * d1, q[1] + n[1] * d1), (p[0] + n[0] * d1, p[1] + n[1] * d1)])


def end_run_parts(plan):
    """The end lines' glazing as seoul_towers_lobby_design.joint_glazing builds it, per end in end_glass's order:
    [(kind, plan polygon, z0, z1)]: END_PANE (its glass, GLASS_T from the end line toward the hall), END_TRANSOM (the
    storey transom inside a pane that spans FLOOR) and END_MULLION (at each inner joint and the run's far end), both
    from GLASS_T to end_glazing() toward the hall."""
    z = plan["z"]
    out = []
    for run in plan["end_glass"]:
        parts = []
        line = hall_side(plan, run, GLASS_T / 2)
        for p, q in zip(line, line[1:]):
            _, n = hall_normal(plan, p, q)
            parts.append((END_PANE, _strip(p, q, n, -GLASS_T / 2, GLASS_T / 2), z["floor_top"], ZC))
            if z["floor_top"] < FLOOR - FIN2_W < ZC - FIN2_W:
                parts.append((END_TRANSOM, _strip(p, q, n, GLASS_T / 2, GLASS_T / 2 + FIN2_D), FLOOR - FIN2_W / 2,
                              FLOOR + FIN2_W / 2))
        for i in range(1, len(line)):
            t, n = hall_normal(plan, line[i - 1], line[i])
            a = (line[i][0] - t[0] * FIN2_W / 2, line[i][1] - t[1] * FIN2_W / 2)
            b = (line[i][0] + t[0] * FIN2_W / 2, line[i][1] + t[1] * FIN2_W / 2)
            parts.append((END_MULLION, _strip(a, b, n, GLASS_T / 2, GLASS_T / 2 + FIN2_D), z["floor_top"], ZC))
        out.append(parts)
    return out


def _mid(poly):
    return (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly))


def _outward(a, b):
    """The outward unit normal of a CCW polygon's edge a to b."""
    t = vunit(vsub(b, a))
    return (t[1], -t[0])


def outside_pieces(quad, poly):
    """The parts of a convex quad outside a convex CCW polygon: the plane outside it split on each vertex's outward
    bisector, so each piece lies beyond one edge and the pieces meet flush."""
    pts = [p for k, p in enumerate(poly) if vlen(vsub(poly[(k + 1) % len(poly)], p)) > EPS]
    n = len(pts)
    nrms = [_outward(pts[k], pts[(k + 1) % n]) for k in range(n)]
    out = []
    for k in range(n):
        a, b = pts[k], pts[(k + 1) % n]
        piece = clip(quad, nrms[k], vdot(nrms[k], a))
        for v, n0, n1, toward in ((a, nrms[k - 1], nrms[k], b), (b, nrms[k], nrms[(k + 1) % n], a)):
            if len(piece) == 0:
                break
            bis = vunit((n0[0] + n1[0], n0[1] + n1[1]))
            m = (-bis[1], bis[0])
            if vdot(m, vsub(toward, v)) < 0:
                m = (-m[0], -m[1])
            piece = clip(piece, m, vdot(m, v))
        if len(piece) >= 3 and abs(area(piece)) > EPS:
            out.append(ccw(piece))
    return out


def _past_runs(plan, quad, z0, z1, parts):
    """The quad cut END_GAP clear of the end runs' parts standing within z0..z1: at the least depth from the end line
    (none, the panes', the mullions') that leaves every such part at least END_GAP away, else just past the parts still
    nearer (a mullion where the run turns away from the cut); [] when nothing is left."""
    near = [ccw(poly) for _, poly, pz0, pz1 in parts if pz0 < z1 and pz1 > z0]
    piece = quad
    for depth in sorted({0.0, GLASS_T, end_glazing()}):
        piece = clip(quad, *end_cut(plan, quad, depth + END_GAP))
        if len(piece) == 0:
            return []
        if all(DL.clearance(ccw(piece), poly) >= END_GAP - EPS for poly in near):
            return piece
    nrm, _ = end_cut(plan, quad, 0.0)
    close = [poly for poly in near if DL.clearance(ccw(piece), poly) < END_GAP - EPS]
    piece = clip(quad, nrm, max(vdot(nrm, p) for poly in close for p in poly) + END_GAP)
    if len(piece) == 0:
        return []
    if all(DL.clearance(ccw(piece), poly) >= END_GAP - EPS for poly in near):
        return piece
    raise ValueError(f"seoul_towers_lobby_design_plan: no cut leaves {plan['key']}'s ring layer clear of its end runs")


def ring_layer(plan, out_from, out_to, inset=0.0, z0=None, z1=None):
    """The ring's band between out_from and out_to (studs in from its outer face) as convex pieces per base facet:
    those inside the end line (moved inset toward the hall) left out, those across it cut to the part outside it
    (outside_pieces); given a z range, every piece within the end runs' reach cut END_GAP clear of the end runs' parts
    standing in it (_past_runs on end_run_parts)."""
    base = plan["base"]
    end_line = DL.offset(plan["end_line"], inset) if inset > 0 else plan["end_line"]
    parts = None if z0 is None else [p for run in end_run_parts(plan) for p in run]
    reach = end_line if parts is None else DL.offset(plan["end_line"], end_glazing() + END_GAP)
    a = DL.offset(base, TJ.TERRACE_OUT - out_to)
    b = DL.offset(base, TJ.TERRACE_OUT - out_from)
    out = []
    n = len(base)
    for k in range(n):
        quad = [a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]]
        flags = [DL.inside(end_line, p) for p in quad]
        if all(flags):
            continue
        pieces = outside_pieces(quad, end_line) if any(flags) else [ccw(quad)]
        if parts is not None and any(DL.inside(reach, p) for p in quad):
            pieces = [ccw(q) for q in (_past_runs(plan, piece, z0, z1, parts) for piece in pieces) if len(q) >= 3]
        out += pieces
    return out


def canopy_rect(plan):
    rd = plan["ring"]
    return GLASS_T / 2 + SET, GLASS_T / 2 + rd["skin"] + CANOPY_D, CANOPY_W / 2


def entrance_poly(plan, u0, u1, half):
    """A rectangle in the entrance's frame (u out along its normal from entrance_at, v along the glass)."""
    c, nrm = plan["entrance_at"], plan["entrance_normal"]
    t = (-nrm[1], nrm[0])
    return ccw([(c[0] + nrm[0] * u + t[0] * v, c[1] + nrm[1] * u + t[1] * v)
                for u, v in ((u0, -half), (u1, -half), (u1, half), (u0, half))])


# ---------------------------------------------------------------------------------------------------- the site
def envelope_block(envelope):
    """One of s3's rig envelopes as (its plan polygon, CCW; z0; z1)."""
    c, size = envelope[ENV_C], envelope[ENV_S]
    return ccw(SG.rect(c[0], c[1], size[0], size[1], envelope[ENV_YAW])), c[2] - size[2] / 2, c[2] + size[2] / 2


def _columns(rig):
    """Each megacolumn's shaft and foot envelopes, paired by their shared Id."""
    by_id = {}
    for e in rig:
        by_id.setdefault(e["id"], {})[e["role"]] = e
    out = []
    for cid, roles in by_id.items():
        shaft, foot = roles.get(PR.ENVELOPE_COLUMN), roles.get(PR.ENVELOPE_COLUMN_FOOT)
        if shaft is None:
            continue
        if foot is None:
            raise ValueError(f"seoul_towers_lobby_design_plan: s3's rig_envelopes give {cid} no column foot")
        out.append(dict(id=cid, foot=foot["poly"], foot_z0=foot["z0"], foot_top=foot["z1"], env=shaft["poly"],
                        z0=shaft["z0"], z1=shaft["z1"]))
    return out


def jamb_block(ctx, obj):
    """An archive portal jamb as s2 builds it (seoul_stadium_entrances._jamb): its archive box, turned on its axis,
    from s2's slab top to the box's height, its brass lines BRASS_PROUD proud of it; (plan polygon, z0, z1)."""
    g = obj[SE.A_GEOMETRY]
    size = g[SE.A_SIZE]
    c = ctx.xy(g[SE.A_CENTER][0], g[SE.A_CENTER][1])
    grow = 2 * SE.BRASS_PROUD
    poly = SG.rect(c[0], c[1], ctx.studs(size[1] + grow), ctx.studs(size[0] + grow),
                   ctx.yaw(g.get(SE.A_ROTATION, 0.0) + QUARTER_TURN))
    return ccw(poly), ctx.z(dims.SLAB_TOP), ctx.z(size[2])


def site_obstacles(ctx):
    rig = []
    for e in PRODUCTION.rig_envelopes(ctx):
        poly, z0, z1 = envelope_block(e)
        rig.append(dict(id=e[ENV_ID], role=e[ENV_ROLE], poly=poly, z0=z0, z1=z1))
    jambs = []
    for obj in ctx.role(ST.ROLE_JAMB):
        poly, z0, z1 = jamb_block(ctx, obj)
        jambs.append(dict(id=obj[SE.A_ID], poly=poly, z0=z0, z1=z1))
    return {COLUMNS: _columns(rig), JAMBS: jambs, RIG: rig}


def meets(plan, poly):
    rings = [plan["lobby"]]
    return any(contains(rings, p) for p in poly) or any(inside(poly, p) for p in plan["lobby"])


def near(site, plan):
    return {COLUMNS: [c for c in site[COLUMNS] if meets(plan, c["foot"]) or meets(plan, c["env"])],
            JAMBS: [j for j in site[JAMBS] if meets(plan, j["poly"])], RIG: site[RIG]}


def _within(region, hole):
    """The part of a region (a simple polygon) inside a convex CCW hole, clipped edge by edge."""
    out = list(region)
    n = len(hole)
    for k in range(n):
        a, b = hole[k], hole[(k + 1) % n]
        if vlen(vsub(b, a)) < EPS:
            continue
        nrm = _outward(a, b)
        out = clip(out, (-nrm[0], -nrm[1]), -vdot(nrm, a))
        if len(out) == 0:
            return []
    return out


def column_holes(region, site, field):
    out = []
    for c in site[COLUMNS]:
        piece = dedupe(_within(region, ccw(DL.offset(c[field], COLUMN_GAP))))
        if len(piece) >= 3 and abs(area(piece)) > EPS:
            out.append(piece)
    return out


def blocks(site):
    """Every standing obstacle of the site: (plan polygon, z0, z1)."""
    out = []
    for c in site[COLUMNS]:
        out += [(c["foot"], c["foot_z0"], c["foot_top"]), (c["env"], c["z0"], c["z1"])]
    out += [(j["poly"], j["z0"], j["z1"]) for j in site[JAMBS]]
    return out


# ---------------------------------------------------------------------------------------------------- s5's zone
def rect_poly(r):
    x0, y0, x1, y1 = r
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def core_poly(lay):
    return rect_poly(local_rect(lay, lay["ub"], lay["um"], lay["vb0"], lay["vb1"]))


def arrival_zone(plan, lay, site):
    f = plan["frame"]
    hx, hy = ARRIVAL_DEPTH / 2, (ARRIVAL_STAIR_W + ARRIVAL_LIFT_W) / 2
    ext_u = hx * abs(f.d[0]) + hy * abs(f.d[1])
    ext_v = hx * abs(f.n[0]) + hy * abs(f.n[1])
    room = ccw(DL.offset(plan["base"], -CLEAR_AISLE))
    keep = [core_poly(lay)] + [poly for poly, _, _ in blocks(site)]
    u_face = min(f.uv(p)[0] for p in plan["base"])
    v_room = max(abs(f.uv(p)[1]) for p in plan["base"])
    off = CLEAR_PRIMARY
    while off + 2 * ext_v < v_room:
        for side in (1, -1):
            vc = side * (off + ext_v)
            u = u_face + ext_u
            while u <= -ext_u:
                c = f.plan(u, vc)
                rect = (c[0] - hx, c[1] - hy, c[0] + hx, c[1] + hy)
                poly = rect_poly(rect)
                if all(inside(room, p) for p in poly) and all(DL.clearance(poly, b) >= CLEAR_PRIMARY for b in keep):
                    return rect
                u += ARRIVAL_STEP
        off += ARRIVAL_STEP
    raise ValueError(f"seoul_towers_lobby_design_plan: no room for s5's arrival zone in {plan['key']}'s lobby")


# ---------------------------------------------------------------------------------------------------- routes, fit-out
def route_points(plan, lay):
    root = plan["root"]

    def inward(p):
        d = vunit(vsub(p, root))
        return (p[0] + d[0] * DESIGN_ROUTE_CELL, p[1] + d[1] * DESIGN_ROUTE_CELL)

    nrm, c = plan["entrance_normal"], plan["entrance_at"]
    back = CLEAR_PRIMARY / 2 + GLASS_T
    out = {ROUTE_OPENING: inward(plan["opening"]),
           ROUTE_HALL: (lay["x"](lay["um"]), lay["cy"] + (lay["v0"] + lay["v1"]) / 2),
           ROUTE_STREET: (c[0] - nrm[0] * back, c[1] - nrm[1] * back)}
    for n, p in enumerate(plan["exits"], start=1):
        out[ROUTE_EXIT % n] = inward(p)
    return out


def _glass_cross(plan, axis, value, far):
    """Where the frame's line at coordinate `axis` = value (0: along, so the line runs across; 1: across) meets the
    ring's glass: its other coordinate, the greatest (far) or the least."""
    f = plan["frame"]
    best = None
    pts = [f.uv(p) for p in plan["glass"].poly]
    other = 1 - axis
    for p, q in zip(pts, pts[1:]):
        if (p[axis] - value) * (q[axis] - value) > 0 or abs(q[axis] - p[axis]) < EPS:
            continue
        c = p[other] + (q[other] - p[other]) * (value - p[axis]) / (q[axis] - p[axis])
        if best is None or (c > best if far else c < best):
            best = c
    if best is None:
        raise ValueError(f"seoul_towers_lobby_design_plan: a fit-out line misses {plan['key']}'s ring glass")
    return best


def glass_in():
    """How far the glazing stands in from the glass's centre line: half the glass and an inside mullion."""
    return GLASS_T / 2 + FIN2_D


def end_glazing():
    """How far the end lines' glazing (seoul_towers_lobby_design.joint_glazing, moved GLASS_T / 2 toward the hall)
    stands toward the hall from the end line: its glass and the mullions inside it."""
    return GLASS_T / 2 + glass_in()


def leaf_set_in():
    """The street door's parked leaves: their middle in from the glass's centre line, SET inward of the mullions
    (seoul_towers_lobby.entrance_leaves' leaf head is GLASS_T + 2 SET thick)."""
    return glass_in() + SET + GLASS_T / 2 + SET


def fitout_spots(plan, lay, zone, site):
    f = plan["frame"]
    reach = f.uv(plan["entrance_at"])[0]
    core_v = max(abs(f.uv(p)[1]) for p in core_poly(lay))
    side = core_v + CLEAR_PRIMARY + CLEAR_AISLE + GROUP_HALF
    front = DESK_ALONG * reach
    groups = [(front, -(CLEAR_PRIMARY + GROUP_HALF)), (0.0, side), (0.0, -side)]
    for sgn in (1, -1):   # one more each side, against the ring's glass on the cross axis
        edge = min(sgn * _glass_cross(plan, 0, u, sgn > 0) for u in (-GROUP_HALF, 0.0, GROUP_HALF))
        groups.append((0.0, sgn * (edge - glass_in() - CLEAR_AISLE - GROUP_HALF)))
    p_across = ENTRANCE_W / 2 + CLEAR_AISLE + PLANTER / 2
    planters = []
    for sgn in (-1, 1):   # inside the street door, either side of it
        edge = min(_glass_cross(plan, 1, sgn * p_across + d, True) for d in (-PLANTER / 2, PLANTER / 2))
        planters.append((edge - glass_in() - CLEAR_AISLE - PLANTER / 2, sgn * p_across))
    zone_side = 1 if f.uv(((zone[0] + zone[2]) / 2, (zone[1] + zone[3]) / 2))[1] > 0 else -1
    pylon = None
    for j in sorted(site[JAMBS], key=lambda jb: -zone_side * sum(f.uv(p)[1] for p in jb["poly"])):
        us = [f.uv(p)[0] for p in j["poly"]]
        vs = [f.uv(p)[1] for p in j["poly"]]
        mid_v = (min(vs) + max(vs)) / 2
        if pylon is None and mid_v * zone_side < 0:
            pylon = (max(us) + CLEAR_AISLE + PYLON_D / 2, mid_v)
        else:
            planters.append((max(us) + CLEAR_AISLE + PLANTER / 2, mid_v))
    if pylon is None:
        raise ValueError(f"seoul_towers_lobby_design_plan: no portal jamb across from {plan['key']}'s arrival zone")
    return dict(desk=(front, CLEAR_PRIMARY + DESK_D), groups=groups, planters=planters, pylon=pylon)


# ---------------------------------------------------------------------------------------------------- exports
def xy_row(p):
    """A plan point as a table row {x, y}."""
    return dict(x=p[0], y=p[1])


def terrace_plan(plan, site):
    ends = plan["joint"][TJ.J_TERRACE][TJ.T_ENDS]
    return dict(z=plan["z"]["terrace"], outline=[xy_row(p) for p in plan["band"]],
                holes=[[xy_row(p) for p in hole] for hole in column_holes(plan["band"], site, ENV)],
                outerEdge=[xy_row(p) for p in plan["outer"]],
                ends=[{TJ.E_INNER: xy_row(e[TJ.E_INNER]), TJ.E_OUTER: xy_row(e[TJ.E_OUTER])} for e in ends])


def openings(plan):
    return [(KIND_ENTRANCE, entrance_poly(plan, *canopy_rect(plan)), 0.0, LOBBY_H + CANOPY_T),
            (KIND_JOINT, ccw(hull(plan["neck"])), plan["z"]["floor_top"], plan["z"]["neck_top"])]
