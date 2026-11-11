"""CHARCOAL BERET (HEAD): a charcoal wool beret worn tilted, one mesh, CharcoalBeret (colour map and a baked wool-nap
normal map; uniform roughness and metalness). A pillowy crown that swells past the rim and flattens on top with soft
radial gathers, a rolled binding at the rim, a hollow underside that clears the head, and a short stalk on top. The
whole beret shares the dumped Crown tilt; its widths and heights along the tilted axis come from the dumped Crown
discs, the binding from the Edge ring and the stalk from the Stalk piece.

Modelled in item units (the head's frame: x right, y up, front at -Z), converted to Blender studs at the end."""
import math

from mathutils import Vector as V

from items import _hat_kit as kit
from lib import materials
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS

MESH_NAME = "CharcoalBeret"
THETAS = 96
NAP_SCALE, NAP_STRENGTH, NAP_DISTANCE = 140.0, 0.6, 0.012  # wool nap bump, baked into the normal map
FLECK_SCALE, FLECK_AMOUNT = 60.0, 0.16  # heathered wool: fine lighter and darker fibres in the charcoal
MOTTLE_SCALE, MOTTLE_AMOUNT = 4.0, 0.07  # a broad, soft unevenness of the felted cloth
BIND_R = 0.027  # the rim binding's tube radius
HEAD_R = 0.5  # the head's radius: the inside of the rim
UNDER_DOME = 0.075  # how high the hollow underside rises at its middle
GATHERS = 7  # soft radial gathers on top
GATHER_DEPTH = 0.011
DRAPE = 0.012  # how far the crown's edge swells and sags unevenly round the rim

DETAILS = (
    ("crown from the front", (0.05, 0.05, -0.3), 1.1, 5, 15),
    ("stalk and top", (0.07, 0.19, 0.0), 0.5, 30, 50),
    ("rim binding", (0.5, -0.17, -0.25), 0.5, 60, 10),
    ("underside", (0.0, -0.1, 0.0), 1.2, 20, -60),
)

RENDER_LIGHTS = ((1.6, 50, 200), (0.8, 30, 60))


def build(ctx):
    kit.render_lights("BeretRim", RENDER_LIGHTS)
    pcs = kit.pieces_by_name(ctx)
    crown = pcs["Crown"]
    stalk, edge = pcs["Stalk"][0], pcs["Edge"][0]
    # the crown's tilted axis: the first column of a Crown disc's rotation (a cylinder's axis is its local X)
    rot = crown[0]["cf"]["rot"]
    axis = V((rot[0][0], rot[1][0], rot[2][0])).normalized()
    origin = V(crown[0]["cf"]["pos"]) - axis * (crown[0]["size"][0] / 2)  # the crown's base centre
    slabs = sorted(((V(p["cf"]["pos"]) - origin).dot(axis), p["size"][0], p["size"][1] / 2) for p in crown)
    top_h = max(h + t / 2 for h, t, _ in slabs)
    r_max = max(r for _, _, r in slabs)
    h_wide = max(h for h, _, r in slabs if r == r_max)
    r_top = slabs[-1][2]
    stalk_r, stalk_len = stalk["size"][1] / 2, stalk["size"][0]
    stalk_top = (V(stalk["cf"]["pos"]) - origin).dot(axis) + stalk_len / 2
    rim_t = edge["size"][0]  # the binding's radial thickness (the dumped ring's)
    bind_r = rim_t * 0.9

    mat = ctx.material(crown[0]["finish"])
    materials.noise_bump(mat, scale=NAP_SCALE, strength=NAP_STRENGTH, distance=NAP_DISTANCE)
    kit.vary_value(mat, FLECK_SCALE, FLECK_AMOUNT, detail=8.0, sat=0.1)
    kit.vary_value(mat, MOTTLE_SCALE, MOTTLE_AMOUNT, detail=2.0)
    mb = kit.MB()

    # profile (radius, height along the axis): the hollow underside from its middle out to the rim, round the rolled
    # binding, up the swelling crown to the flat top, then the stalk
    under = [(0.0, UNDER_DOME), (0.2, UNDER_DOME * 0.93), (0.36, UNDER_DOME * 0.6), (HEAD_R - 0.03, UNDER_DOME * 0.16),
             (HEAD_R, 0.0)]
    bind = [(HEAD_R + bind_r * (1 + math.sin(math.radians(a))), bind_r * (0.2 - math.cos(math.radians(a))))
            for a in (-100, -60, -20, 20, 60, 90)]
    h_neck = bind[-1][1]
    crown_pts = [(r_max * 0.96, h_neck + 0.04), (r_max, h_wide - 0.03), (r_max, h_wide), (r_max * 0.985, h_wide + 0.04),
                 (r_max * 0.93, top_h - 0.05), (r_top * 1.1, top_h - 0.012), (r_top * 0.8, top_h),
                 (r_top * 0.45, top_h + 0.012), (stalk_r * 1.7, top_h + 0.016)]
    stalk_pts = [(stalk_r * 1.15, top_h + 0.02), (stalk_r, top_h + 0.03), (stalk_r, stalk_top - 0.012),
                 (stalk_r * 0.7, stalk_top - 0.002), (0.0, stalk_top)]
    profile = kit.chaikin(under + bind + crown_pts + stalk_pts, 1)

    def swell(h):
        return (kit.smoothstep((h - h_neck) / max(h_wide - h_neck, 1e-6))
                * (1 - kit.smoothstep((h - h_wide) / max(top_h - h_wide, 1e-6))))

    def mod(k, r, h, theta):
        # soft drape round the rim and gathers on top; both vanish toward the axis
        h2 = h
        if h > top_h - 0.06 and r > stalk_r * 1.8:
            f = r / r_max
            h2 += GATHER_DEPTH * math.sin(GATHERS * theta + 0.6) * min(1.0, f * 1.6) * (1 - min(1.0, max(0.0, (f - 0.8) * 5)))
        r2 = r * (1 + DRAPE * 0.5 * (math.sin(2 * theta + 0.4) + math.sin(3 * theta + 2.0)) * swell(h))
        return r2, h2

    kit.revolve(mb, profile, kit.even_thetas(THETAS), origin=origin, axis=axis, e1=V((1, 0, 0)), mat=0, mod=mod)
    obj = kit.to_object(ctx, MESH_NAME, mb, [mat])
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    return [ctx.tag(obj, KIND_TEXTURED, maps=(MAP_COLOR, MAP_NORMAL),
                    uniform={MAP_ROUGHNESS: bsdf.inputs["Roughness"].default_value,
                             MAP_METALNESS: bsdf.inputs["Metallic"].default_value})]
