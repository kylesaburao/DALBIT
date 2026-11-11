"""MOON HALO (HEAD slot): a thin lit ring floating over the crown with a softer glass ring round it. Two meshes: the
lit ring (HaloGlow, an untextured glow mesh: the game breathes it) and the glass ring (HaloGlass, textured).
Both are solids of revolution about the item's Y axis (Blender Z), modelled in item units and scaled to studs."""
import math

import bmesh
import mathutils

from lib import frames, geometry
from lib.ctx import KIND_GLOW, KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

DETAILS = (
    ("crescent", (0.0, 0.37, -0.45), 0.2, 0, 10),
    ("crescent, three-quarter", (0.0, 0.37, -0.45), 0.2, 40, 25),
    ("stars", (0.37, 0.34, -0.26), 0.3, 40, 25),
)

# The moon and stars riding the lit ring (item units). Why: a slim crescent stands upright on the ring's front and
# four small four-point stars sit round it, some on the ring and some floating just above; the tallest point is
# MOON_BASE + 2 * MOON_R, about 0.13 above the ring.
MOON_R, MOON_INNER_R, MOON_INNER_D, MOON_THICK = 0.065, 0.052, 0.03, 0.02
MOON_EMBED = 0.01  # the crescent's foot sinks this far into the ring
STAR_ARM, STAR_WAIST, STAR_DEPTH = 0.022, 0.0042, 0.006
STAR_SHORT = 0.42  # a diagonal ray's length over a main ray's
MOON_SEGMENTS = 72
MOON_BEVEL = 0.15  # the crescent's edge bevel over its thickness: small, so the horn tips stay sharp
STARS = ((55, 0.0), (-70, 0.04), (125, 0.0), (-150, 0.06))  # (azimuth from the front, deg; height above the ring, item units)
STAR_RADIUS = 0.45
STAR_FLOAT_BASE = 0.03  # a star's centre sits this far above the ring's top when its height is 0, so it rests on it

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


def crescent(ctx, ring_top):
    """The moon: geometry.crescent (horns +X, in Blender's XY plane) stood upright in the item's XY plane, horns up,
    thickness toward the front, its foot sunk into the ring's front (-Z)."""
    u = ctx.unit
    moon = geometry.crescent("Moon", MOON_R * u, MOON_INNER_R * u, MOON_INNER_D * u, MOON_THICK * u,
                             segments=MOON_SEGMENTS, bevel_width=MOON_THICK * u * MOON_BEVEL)
    geometry.apply_modifiers(moon)
    # lune plane XY -> XZ (rotate about X by 90), then horns +X -> +Z (rotate about Y by -90 turns +X to +Z)
    moon.data.transform(mathutils.Matrix.Rotation(math.pi / 2, 4, "X"))
    moon.data.transform(mathutils.Matrix.Rotation(-math.pi / 2, 4, "Y"))
    # the lune's bounding centre sits off its circle centre toward the horns; measure and place its lowest point
    lo = min(v.co.z for v in moon.data.vertices)
    moon.location = mathutils.Vector((0, -(-STAR_RADIUS) * u, (ring_top - MOON_EMBED) * u - lo))
    return moon


def star(ctx, azimuth, height, ring_top):
    """A twinkle: four long rays and four short diagonal ones between them, with fine waists, so the silhouette (all a lit
    mesh shows) reads as a star rather than a cross."""
    u = ctx.unit
    bm = bmesh.new()
    pts = []
    for k in range(16):
        rad = (STAR_ARM if k % 4 == 0 else STAR_ARM * STAR_SHORT) if k % 2 == 0 else STAR_WAIST
        a = math.pi / 8 * k
        pts.append((rad * math.cos(a), rad * math.sin(a)))
    face = bm.faces.new([bm.verts.new((x * u, 0, y * u)) for x, y in pts])
    ext = bmesh.ops.extrude_face_region(bm, geom=[face])
    moved = [v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=moved, vec=(0, STAR_DEPTH * u, 0))
    bmesh.ops.translate(bm, verts=bm.verts, vec=(0, -STAR_DEPTH * u / 2, 0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = geometry.bpy.data.meshes.new("Star")
    bm.to_mesh(mesh)
    bm.free()
    obj = geometry.bpy.data.objects.new("Star", mesh)
    geometry.bpy.context.collection.objects.link(obj)
    geometry.bevel(obj, STAR_DEPTH * u * 0.25, segments=2)
    geometry.apply_modifiers(obj)
    th = math.radians(azimuth)
    obj.data.transform(mathutils.Matrix.Rotation(-th, 4, "Z"))
    pos = frames.to_blender((STAR_RADIUS * math.sin(th) * u, (ring_top + STAR_FLOAT_BASE + height) * u,
                             -STAR_RADIUS * math.cos(th) * u))
    obj.location = pos
    return obj


def build(ctx):
    pieces = {p["name"]: p for p in ctx.worn_pieces()}
    lit = ring(GLOW_NAME, pieces[LIT_PIECE], ctx, GLOW_SQUARENESS)
    lit_p = pieces[LIT_PIECE]
    ring_top = lit_p["cf"]["pos"][1] + lit_p["size"][1] / 2
    extras = [crescent(ctx, ring_top)] + [star(ctx, a, h, ring_top) for a, h in STARS]
    lit = geometry.join(GLOW_NAME, [lit] + extras)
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
