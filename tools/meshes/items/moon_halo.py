"""MOON HALO (HEAD slot): a thin lit ring floating over the crown with a softer glass ring round it. Two meshes: the
lit ring (HaloGlow, an untextured glow mesh: the game breathes it) and the glass ring (HaloGlass, textured).
Both are solids of revolution about the item's Y axis (Blender Z), modelled in item units and scaled to studs."""
import math

from lib import geometry
from lib.ctx import KIND_GLOW, KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

DETAILS = (
    ("rings, front edge", (0.0, 0.3, -0.46), 0.14, 0, 40),
    ("rings, side edge", (0.46, 0.3, 0.0), 0.14, 90, 40),
)

GLOW_NAME = "HaloGlow"
GLASS_NAME = "HaloGlass"
LIT_PIECE, GLASS_PIECE = "Halo", "Soft"
SEGMENTS = 96
SECTION_POINTS = 20
GLOW_SQUARENESS = 2.4  # superellipse exponent of the lit ring's section: a soft rounded bar
GLASS_SQUARENESS = 3.0  # a flatter, crisper band
# the parts rings' radial placement: the ring's d is its outer-edge diameter around the block centres
PART_CENTRE = {LIT_PIECE: 0.45, GLASS_PIECE: 0.465}


def section(radius, half_w, half_h, power, n=SECTION_POINTS):
    """A closed superellipse (radius, height) profile, in item units."""
    pts = []
    for k in range(n):
        a = 2 * math.pi * k / n
        c, s = math.cos(a), math.sin(a)
        pts.append((radius + half_w * math.copysign(abs(c) ** (2 / power), c), half_h * math.copysign(abs(s) ** (2 / power), s)))
    return pts


def ring(name, piece, ctx, power):
    t, h = piece["size"][0], piece["size"][1]
    cx = PART_CENTRE[piece["name"]]
    u = ctx.unit
    prof = [(r * u, (piece["cf"]["pos"][1] + y) * u) for r, y in section(cx, t / 2, h / 2, power)]
    return geometry.lathe(name, prof, segments=SEGMENTS, closed=True)


def build(ctx):
    pieces = {p["name"]: p for p in ctx.worn_pieces()}
    lit = ring(GLOW_NAME, pieces[LIT_PIECE], ctx, GLOW_SQUARENESS)
    geometry.smooth(lit, weighted=False)
    glass = ring(GLASS_NAME, pieces[GLASS_PIECE], ctx, GLASS_SQUARENESS)
    mat = ctx.material(pieces[GLASS_PIECE]["finish"])
    glass.data.materials.append(mat)
    mat.surface_render_method = "BLENDED"
    mat.use_backface_culling = True
    geometry.smooth(glass, weighted=False)
    b = mat.node_tree.nodes["Principled BSDF"]
    lit.data.materials.append(ctx.material(pieces[LIT_PIECE]["finish"]))
    return [
        ctx.tag(lit, KIND_GLOW, glow_finish=pieces[LIT_PIECE]["finish"]),
        ctx.tag(glass, KIND_TEXTURED, uniform={MAP_METALNESS: b.inputs["Metallic"].default_value,
                                               MAP_ROUGHNESS: b.inputs["Roughness"].default_value}),
    ]
