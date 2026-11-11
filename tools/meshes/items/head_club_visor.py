"""CLUB VISOR (HEAD): a black visor, two meshes.

VisorBody (colour map; uniform roughness and metalness): the headband, a soft strap round the front and sides open at
the back, with rounded ends and a stitched line along each edge; and the brim, a thick sheet tilted as the dumped
Brim is, with a rounded edge, a slight downward curl and three rows of stitching. VisorEdge (a glow mesh, finish
VisorEdge): the violet lit rail round the brim's front edge, a rounded bar that wraps the rim with rounded ends.

Modelled in item units (the head's frame: x right, y up, front at -Z), converted to Blender studs at the end."""
import math

from mathutils import Vector as V

from items import _hat_kit as kit
from lib.ctx import KIND_GLOW, KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

BODY_NAME, EDGE_NAME = "VisorBody", "VisorEdge"
HEAD_R = 0.515  # where the brim begins: the headband's outer face
BRIM_ROWS, BRIM_COLS = 44, 10
BRIM_ROUND = 0.011  # the brim edge's roundness (its half-thickness is 0.015)
BRIM_CURL = 0.008  # how far the brim's front edge curls below its plane
BRIM_STITCH = (0.028, 0.055, 0.082)  # stitch rows, this far in from the rim
STITCH_R = 0.0036
BAND_SEGMENTS = 120
BAND_CORNER = 0.4  # strap section's corner radius as a fraction of its thinner side
BAND_END_STEPS = 3  # the strap's ends round off
MOTTLE_SCALE, MOTTLE_AMOUNT = 6.0, 0.14  # moulded plastic's soft value variation (colour map)
GRAIN_SCALE, GRAIN_AMOUNT = 70.0, 0.08  # a fine matte grain in it
EDGE_SEGMENTS = 56
EDGE_END_STEPS = 4
EDGE_RADIUS_FRACTION = 1.01  # the rail's centre radius over the dumped blocks' mean radius (their chords lie inside the arc)

DETAILS = (
    ("brim front and lit edge", (0.0, -0.27, -0.85), 0.55, 15, 30),
    ("brim edge, side end", (0.3, -0.25, -0.8), 0.25, -70, 25),
    ("headband end", (0.4, -0.14, 0.3), 0.35, -20, 10),
    ("brim underside", (0.0, -0.25, -0.7), 0.9, 10, -50),
)

RENDER_LIGHTS = ((1.0, 50, 200), (0.4, 25, 60))


def build(ctx):
    kit.render_lights("VisorRim", RENDER_LIGHTS)
    pcs = kit.pieces_by_name(ctx)
    band, brim, edge = pcs["Band"], pcs["Brim"][0], pcs["Edge"]
    body_mat = ctx.material(brim["finish"])
    kit.vary_value(body_mat, MOTTLE_SCALE, MOTTLE_AMOUNT, detail=2.0)
    kit.vary_value(body_mat, GRAIN_SCALE, GRAIN_AMOUNT, detail=8.0)
    edge_mat = ctx.material(edge[0]["finish"])

    # ---- the headband: a strap on the arc the dumped blocks lie on
    mid_r = sum(math.hypot(p["cf"]["pos"][0], p["cf"]["pos"][2]) for p in band) / len(band)
    thick, height = band[0]["size"][1], band[0]["size"][2]
    y_band = band[0]["cf"]["pos"][1]
    mb = kit.MB()
    path, ups, outs = [], [], []
    n = BAND_SEGMENTS
    start, end = _arc_span(band)
    for k in range(n + 1):
        a = start + (end - start) * k / n
        out = V((math.cos(a), 0, -math.sin(a)))
        path.append(V((0, y_band, 0)) + out * mid_r)
        ups.append(V((0, 1, 0)))
        outs.append(out)
    scales = kit.end_scales(n + 1, 0, BAND_END_STEPS)
    kit.sweep(mb, path, ups, kit.rounded_rect(thick, height, BAND_CORNER, 3), mat=0, scales=scales)
    for sign in (1, -1):  # a stitched line along each edge of the strap's outer face
        sp = [p + o * (thick / 2 + STITCH_R * 0.3) + V((0, sign * (height / 2 - 0.022), 0)) for p, o in zip(path[3:-3], outs[3:-3])]
        kit.sweep(mb, sp, [V((0, 1, 0))] * len(sp), kit.circle_section(STITCH_R, 5), mat=0,
                  scales=kit.end_scales(len(sp), 0, 2))

    # ---- the brim, in the plane of the dumped Brim
    rot = brim["cf"]["rot"]
    normal = V((rot[0][0], rot[1][0], rot[2][0])).normalized()
    if normal.y < 0:
        normal = -normal
    centre = V(brim["cf"]["pos"])
    radius = brim["size"][1] / 2
    half_t = brim["size"][0] / 2

    def plane_y(x, z):
        return centre.y - normal.z / normal.y * (z - centre.z) - normal.x / normal.y * (x - centre.x)

    def exit_t(phi, t_from):
        d = V((math.sin(phi), 0, -math.cos(phi)))

        def inside(t):
            p = d * t
            p.y = plane_y(p.x, p.z)
            return (p - centre).length <= radius
        lo, hi = t_from, 2.0
        if not inside(lo):
            return None
        for _ in range(40):
            mid = (lo + hi) / 2
            if inside(mid):
                lo = mid
            else:
                hi = mid
        return lo

    def curl(xz):
        return BRIM_CURL * max(0.0, (math.hypot(xz.x, xz.z) - HEAD_R) / (radius * 2)) ** 2 * 4

    def at(phi, t, lift):
        d = V((math.sin(phi), 0, -math.cos(phi)))
        p = d * t
        p.y = plane_y(p.x, p.z) - curl(p) + lift
        return p

    # the widest sweep that still leaves the brim a little width at its ends
    phi_max = 0.0
    while exit_t(phi_max + 0.01, HEAD_R) is not None and exit_t(phi_max + 0.01, HEAD_R) - HEAD_R > 0.03:
        phi_max += 0.01
    top, bot = [], []
    for i in range(BRIM_ROWS):
        phi = -phi_max + 2 * phi_max * i / (BRIM_ROWS - 1)
        t_out = exit_t(phi, HEAD_R)
        rt, rb = [], []
        for j in range(BRIM_COLS):
            f = j / (BRIM_COLS - 1)
            # denser toward the rim, where the form turns
            t = HEAD_R + (t_out - HEAD_R) * (f ** 0.8)
            rt.append(at(phi, t, half_t))
            rb.append(at(phi, t, -half_t))
        top.append(rt)
        bot.append(rb)
    kit.thick_sheet(mb, top, bot, BRIM_ROUND, mat=0)
    for inset in BRIM_STITCH:
        sp = []
        for i in range(3, BRIM_ROWS - 3):
            phi = -phi_max + 2 * phi_max * i / (BRIM_ROWS - 1)
            t_out = exit_t(phi, HEAD_R)
            sp.append(at(phi, max(t_out - inset, HEAD_R + 0.01), half_t + STITCH_R * 0.3))
        kit.sweep(mb, sp, [V((0, 1, 0))] * len(sp), kit.circle_section(STITCH_R, 5), mat=0,
                  scales=kit.end_scales(len(sp), 0, 2))
    body = kit.to_object(ctx, BODY_NAME, mb, [body_mat])

    # ---- the lit rail: an arc in the brim's plane round its front edge, wrapping the rim
    e_x = V((1, 0, 0))
    e_f = normal.cross(e_x)
    if e_f.z > 0:
        e_f = -e_f
    rels = [V(p["cf"]["pos"]) - centre for p in edge]
    ang = [math.atan2(r.dot(e_f), r.dot(e_x)) for r in rels]
    r_edge = sum(math.hypot(r.dot(e_x), r.dot(e_f)) for r in rels) / len(rels) * EDGE_RADIUS_FRACTION
    step = (max(ang) - min(ang)) / (len(edge) - 1)
    a_lo, a_hi = min(ang) - step / 2, max(ang) + step / 2
    ew, eh = edge[0]["size"][1], edge[0]["size"][2]  # radial width, thickness
    ep, eu = [], []
    for k in range(EDGE_SEGMENTS + 1):
        a = a_lo + (a_hi - a_lo) * k / EDGE_SEGMENTS
        p = centre + (e_x * math.cos(a) + e_f * math.sin(a)) * r_edge
        p.y -= curl(p)
        ep.append(p)
        eu.append(normal)
    emb = kit.MB()
    kit.sweep(emb, ep, eu, kit.rounded_rect(ew, eh, 0.45, 3), mat=0, scales=kit.end_scales(len(ep), 0, EDGE_END_STEPS))
    rail = kit.to_object(ctx, EDGE_NAME, emb, [edge_mat])

    bsdf = body_mat.node_tree.nodes["Principled BSDF"]
    return [ctx.tag(body, KIND_TEXTURED, uniform={MAP_ROUGHNESS: bsdf.inputs["Roughness"].default_value,
                                                  MAP_METALNESS: bsdf.inputs["Metallic"].default_value}),
            ctx.tag(rail, KIND_GLOW, glow_finish=edge[0]["finish"])]


def _arc_span(band):
    """The dumped headband's start and end angle (radians from +X toward the front), unwrapped over the front."""
    angs = []
    for p in band:
        a = math.degrees(math.atan2(-p["cf"]["pos"][2], p["cf"]["pos"][0]))
        angs.append(a if a > -90 else a + 360)
    step = (max(angs) - min(angs)) / (len(band) - 1)
    return math.radians(min(angs) - step / 2), math.radians(max(angs) + step / 2)
