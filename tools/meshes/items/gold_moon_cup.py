"""GOLD MOON CUP (CUP slot): a small heavy-based crystal cup, the wall flaring to a gold rim, a frosted crescent moon
and a small star recessed into its front (-Z). Two textured meshes: MoonCup (the crystal, with the etching cut into
the wall as Nacre-coloured recesses, and a faceted star cut on the underside of the foot) and MoonCupRim (the gold band). The Liquid piece stays parts and sits in the cup.

Modelled in item units (the cup's origin is the centre of its base underside, y up), scaled to studs at the end.
Blender axes: item y is Blender Z; the front (Roblox -Z) is Blender +Y."""
import math

import bmesh
import mathutils

from items import _cup_kit as kit
from lib import geometry
from lib.ctx import KIND_LIQUID, KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

CRYSTAL_NAME = "MoonCup"
RIM_NAME = "MoonCupRim"
FILL_NAME = "MoonCupFill"
FILL_GAP = 0.004  # item units between the fill and the glass, so they never z-fight
FILL_WALL_SHARE = 0.9  # the fill's top radius is at most the floor's inner radius plus this share of the wall there
FILL_RING_HEIGHTS = 6  # rings along the fill's side
SEGMENTS = 64  # a multiple of 8, so the foot's facets land on whole segments
CHAIKIN_PASSES = 2  # corner rounding of the hand-placed control polygons
RELIEF_HEIGHT = 0.02  # the cutter reaches this far (item units) outside the wall, so it cuts clean through
RELIEF_EMBED = 0.012  # the etching is recessed this far into the wall (a matte frosted patch)
RELIEF_CUTS = 2  # edge subdivisions so the flat patch can wrap onto the wall

# Control polygons, (radius, height) in item units. Why each: the foot is narrower than the wall so the base reads
# heavy and chamfered; the wall flares to the lip; the floor is a thick slab (inner floor at LIQUID bottom minus a hair)
# and the inner wall stays outside the liquid cylinder (r 0.41 from y 0.15) so the house pour fits.
CRYSTAL_OUTER = [(0, 0), (0.12, 0), (0.24, 0), (0.35, 0), (0.40, 0.02), (0.42, 0.08), (0.455, 0.17), (0.48, 0.3), (0.50, 0.5),
                 (0.525, 0.7), (0.55, 0.88), (0.55, 0.915)]
CRYSTAL_LIP = [(0.535, 0.935), (0.505, 0.935)]
CRYSTAL_INNER = [(0.49, 0.915), (0.475, 0.8), (0.455, 0.6), (0.435, 0.4), (0.425, 0.22), (0.41, 0.15), (0.38, 0.14),
                 (0, 0.14)]
RIM_BOX = (0.485, 0.565, 0.885, 0.955)  # r in, r out, y low, y high: the parts rim's band, wrapped over the lip
FOOT_FACETS = 8  # lobes of the star cut under the foot
FOOT_CUT_DEPTH = 0.05  # how far (item units) the cut climbs into the floor at the foot's edge
FOOT_CUT_RADIUS = 0.35  # the cut covers the flat underside out to here
STAR_POINTS = 5
STAR_OUTER, STAR_INNER = 0.05, 0.022
STAR_AT = (0.1, 0.7)
MOON_AT = (0.0765, 0.66)
MOON_R, MOON_INNER_R, MOON_INNER_D = 0.1815, 0.29, 0.1387  # the lune through the parts' etching arc
ETCH_ROUGHNESS = 0.6  # the etching is acid-frosted: matte against the polished crystal (hence the roughness map)
CRYSTAL_TONE = (12.5, 0.03)  # (cells per item unit, value swing): faint thickness variation in the clear glass
ETCH_GRAIN = (150.0, 0.35, 0.06)  # (flecks per item unit, density, value): the frosting's sparkle
GOLD_TONE = (45.0, 0.07, 0.04)  # (cells per item unit, value swing, saturation swing): hand-laid gold, uneven

DETAILS = (
    ("etched moon and star", (0.0, 0.7, -0.5), 0.42, 0, 4),
    ("gold rim", (-0.2, 0.92, -0.5), 0.42, 25, 30),
    ("faceted foot, from below", (0.0, 0.05, -0.42), 0.5, 0, -45),
)


def chaikin(pts, passes, closed=False):
    for _ in range(passes):
        out = [] if closed else [pts[0]]
        n = len(pts)
        for i in range(n if closed else n - 1):
            a, b = pts[i], pts[(i + 1) % n]
            out.append((0.75 * a[0] + 0.25 * b[0], 0.75 * a[1] + 0.25 * b[1]))
            out.append((0.25 * a[0] + 0.75 * b[0], 0.25 * a[1] + 0.75 * b[1]))
        if not closed:
            out.append(pts[-1])
        pts = out
    return pts


def wall_radius(outer, y):
    """The crystal's outer radius at height y (item units), from the smoothed outline."""
    ys = [p[1] for p in outer]
    for (r0, y0), (r1, y1) in zip(outer, outer[1:]):
        if y0 <= y <= y1 and y1 > y0:
            return r0 + (r1 - r0) * (y - y0) / (y1 - y0)
    return outer[-1][0]


def inner_radius(profile, y):
    """The crystal's inner radius at height y, from the smoothed full profile (the stretch after its top)."""
    top = max(range(len(profile)), key=lambda i: profile[i][1])
    inner = profile[top:][::-1]  # ascending height
    return wall_radius(inner, y)


def fill_profile(ctx, profile, outer):
    """The drink as a revolved profile (item units, (radius, height)): from the floor, its side follows the bowl's
    inner wall (less FILL_GAP) but never wider than the cap, a flat disc on top. The Liquid piece gives the span; the
    cap is the inner radius at the floor plus FILL_WALL_SHARE of the wall's thickness there, so a pour squashed to
    nearly nothing (the game squashes it, it does not cut it) keeps its edge inside the glass."""
    piece = ctx.liquid_piece()
    h = piece["size"][0]
    y0 = piece["cf"]["pos"][1] - h / 2
    y1 = y0 + h
    r_floor = inner_radius(profile, y0)
    cap = r_floor + FILL_WALL_SHARE * (wall_radius(outer, y0) - r_floor)
    ys = [y0 + h * k / FILL_RING_HEIGHTS for k in range(FILL_RING_HEIGHTS + 1)]
    side = [(min(inner_radius(profile, y) - FILL_GAP, cap), y) for y in ys]
    return [(0, y0)] + side + [(0, y1)]


def relief(name, face_pts, centre, outer, mat, unit):
    """A raised patch from a 2D outline (x, y in the front plane), wrapped onto the wall at `centre` (item x, y)."""
    thick = RELIEF_HEIGHT + RELIEF_EMBED
    bm = bmesh.new()
    face = bm.faces.new([bm.verts.new((x, y, 0)) for x, y in face_pts])
    bmesh.ops.triangulate(bm, faces=[face])
    bmesh.ops.subdivide_edges(bm, edges=list(bm.edges), cuts=RELIEF_CUTS, use_grid_fill=True)
    top = list(bm.faces)
    ext = bmesh.ops.extrude_face_region(bm, geom=top)
    moved = [v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=moved, vec=(0, 0, thick))
    for v in bm.verts:
        x, y, z = v.co
        iy = centre[1] + y
        r0 = wall_radius(outer, iy)
        ang = (centre[0] + x) / r0
        rr = r0 - RELIEF_EMBED + z
        v.co = mathutils.Vector((rr * math.sin(ang), rr * math.cos(ang), iy)) * unit
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # the wrap mirrors the patch (its x runs along +X while it extrudes along +Y), so it can come out inside out; an
    # inside-out cutter makes the DIFFERENCE add it as a bump instead of cutting the recess
    if bm.calc_volume(signed=True) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    mesh = geometry.bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = geometry.bpy.data.objects.new(name, mesh)
    geometry.bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def lune_outline():
    """The crescent's outline from geometry.crescent's maths (horns toward +X), as 2D points."""
    R, r, d = MOON_R, MOON_INNER_R, MOON_INNER_D
    cx = (R * R - r * r + d * d) / (2 * d)
    a = math.acos(cx / R)
    n = 40
    outer = [(R * math.cos(t), R * math.sin(t)) for t in (a + (2 * math.pi - 2 * a) * k / n for k in range(n + 1))]
    ia = math.acos((cx - d) / r)
    inner = [(d + r * math.cos(t), r * math.sin(t)) for t in
             (ia + (2 * math.pi - 2 * ia) * k / n for k in range(n + 1))][::-1]
    return outer + inner[1:-1]


def star_outline():
    pts = []
    for k in range(STAR_POINTS * 2):
        rad = STAR_OUTER if k % 2 == 0 else STAR_INNER
        a = math.pi / 2 + math.pi * k / STAR_POINTS
        pts.append((rad * math.cos(a), rad * math.sin(a)))
    return pts


def scaled(pts, unit):
    return [(r * unit, h * unit) for r, h in pts]


def star_cut(obj, unit):
    """Shallow radial facets on the flat underside of the foot: the floor's underside climbs in 8 lobes toward the
    edge, so the thick foot catches light like cut crystal."""
    lim = FOOT_CUT_RADIUS * unit * 1.001
    for v in obj.data.vertices:
        r = math.hypot(v.co.x, v.co.y)
        if abs(v.co.z) < 1e-9 and 0 < r <= lim:
            lobe = 0.5 - 0.5 * math.cos(FOOT_FACETS * math.atan2(v.co.y, v.co.x))
            v.co.z = FOOT_CUT_DEPTH * unit * lobe * (r / lim)


def glassy(mat):
    """Clear polished glass: the Glass surface's roughness, a stronger specular, and no back faces drawn
    (the streaks on the walls: the walls' back faces are culled)."""
    from lib import materials
    b = materials.principled(mat)
    b.inputs["Roughness"].default_value = materials.SURFACE["Glass"][0]
    b.inputs["Specular IOR Level"].default_value = 1.0
    mat.surface_render_method = "BLENDED"
    mat.use_backface_culling = True


def build(ctx):
    u = ctx.unit
    outer = chaikin(CRYSTAL_OUTER, CHAIKIN_PASSES)
    profile = chaikin(CRYSTAL_OUTER + CRYSTAL_LIP + CRYSTAL_INNER, CHAIKIN_PASSES)
    crystal = geometry.lathe(CRYSTAL_NAME + "Body", scaled(profile, u), segments=SEGMENTS)
    crystal.data.materials.append(ctx.material("Crystal"))

    moon = relief("Moon", lune_outline(), MOON_AT, outer, ctx.material("Nacre"), u)
    star = relief("Star", star_outline(), STAR_AT, outer, ctx.material("Nacre"), u)
    # the etching: recesses cut into the wall, their cut faces carrying the Nacre material
    crystal.data.materials.append(ctx.material("Nacre"))
    for cutter in (moon, star):
        for poly in cutter.data.polygons:
            poly.material_index = len(crystal.data.materials) - 1  # the cut faces take the Nacre slot
        m = crystal.modifiers.new("Etch", "BOOLEAN")
        m.operation = "DIFFERENCE"
        m.solver = "MANIFOLD"  # the exact solver drops these thin cuts
        m.object = cutter
        m.material_mode = "INDEX"
        geometry.apply_modifiers(crystal)
        geometry.bpy.data.objects.remove(cutter)
    cup = crystal
    cup.name = cup.data.name = CRYSTAL_NAME
    star_cut(cup, u)
    geometry.smooth(cup, weighted=False)  # a revolved wall shades cleanly without the weighting
    crystal_mat, etch_mat = ctx.material("Crystal"), ctx.material("Nacre")
    glassy(crystal_mat)
    kit.mottle(crystal_mat, u, CRYSTAL_TONE[0], CRYSTAL_TONE[1])
    kit.principled(etch_mat).inputs["Roughness"].default_value = ETCH_ROUGHNESS
    kit.speckle(etch_mat, u, ETCH_GRAIN[0], ETCH_GRAIN[1], ETCH_GRAIN[2])
    ctx.tag(cup, KIND_TEXTURED, maps=[MAP_COLOR, MAP_ROUGHNESS], uniform={MAP_METALNESS: 0.0})

    r0, r1, y0, y1 = RIM_BOX
    band = chaikin([(r0, y0), (r1, y0), (r1, y1), (r0, y1)], CHAIKIN_PASSES, closed=True)
    rim = geometry.lathe(RIM_NAME, scaled(band, u), segments=SEGMENTS, closed=True)
    rim.data.materials.append(ctx.material("Gold"))
    geometry.smooth(rim)
    gold_mat = ctx.material("Gold")
    kit.mottle(gold_mat, u, GOLD_TONE[0], GOLD_TONE[1], GOLD_TONE[2])
    gold = kit.principled(gold_mat)
    ctx.tag(rim, KIND_TEXTURED, uniform={MAP_METALNESS: gold.inputs["Metallic"].default_value,
                                         MAP_ROUGHNESS: gold.inputs["Roughness"].default_value})
    fill = geometry.lathe(FILL_NAME, scaled(fill_profile(ctx, profile, outer), u), segments=SEGMENTS)
    fill.data.materials.append(ctx.material(ctx.liquid_piece()["finish"]))
    geometry.smooth(fill, weighted=False)
    ctx.tag(fill, KIND_LIQUID)
    return [cup, rim, fill]
