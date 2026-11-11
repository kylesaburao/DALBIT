"""HEXA MASK (FACE slot): a faceted hexagonal mask, a shallow six-sided pyramid of black facets (the dumped Facet
wedges) whose apex stands forward at the middle, edged by an ember-orange raised rim along the six hexagon sides (the
dumped Edge bars). The mask is solid, with no eye openings. Each facet carries a recessed panel with a stepped, raised
inner triangle as relief; the rim carries an engraved line and a domed stud at each of the six corners. One mesh,
HexaMask (textured: colour and normal maps; uniform roughness and metalness of SmoothPlastic, both finishes are that
material). The colour map carries a soft mottle and darker crevices in each finish's own hue; the normal map carries a
fine engraved triangular lattice over the black facets, relief too fine for geometry.

Modelled in item units (the face's frame: x right, y up, front at -Z), converted to Blender studs at the end. The hexagon's
corners and the apex come from the dumped Facet and Edge pieces: the six Facet wedges' plan outlines give the corners
(the Edge bars' end points), the apex is the middle of the face at the Facet's front-most depth."""
import math

import bmesh
import bpy
import mathutils

from lib import frames, geometry
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS
from lib import materials

from . import _face_kit as K

DETAILS = (
    ("front, upper right", (0.2, 0.25, -0.15), 0.5, 20, 15),
    ("rim and panels", (0.38, 0.3, -0.07), 0.3, 30, 25),
    ("corner stud", (0.52, 0.08, -0.07), 0.16, 35, 20),
    ("side", (0.0, 0.08, -0.1), 1.2, 90, 5),
)

MESH_NAME = "HexaMask"
PANEL_INSET = 0.07  # the recessed panel's border, in item units (measured on the facet)
PANEL_DEPTH = 0.007  # how far the panel sits behind the facet's front
INNER_INSET = 0.045  # the raised inner triangle's border, inside the panel
INNER_RAISE = 0.005  # how far it stands back out of the panel
RIM_PROUD = 0.006  # the rim's front stands this far in front of the facets (item z)
RIM_LINE_INSET = 0.012  # the engraved line along the rim: its border
RIM_LINE_DEPTH = 0.004
EDGE_BEVEL = 0.0025  # chamfer on every sharp edge
INNER_STEP_INSET = 0.02  # a second, smaller step on the raised triangle
INNER_STEP_RAISE = 0.003
EDGE_SEGMENTS = 2
STUD_R = 0.014  # the corner studs: radius and dome height (item units), sitting on the rim's middle line
STUD_H = 0.0075
STUD_SEGMENTS = 24
# texture (studs)
MOTTLE_SCALE = 3.0  # noise features per stud
EDGE_MOTTLE_SCALE = 20.0  # the rim's finer mottle
MOTTLE_BLACK, MOTTLE_EDGE = 0.15, 0.035  # value variation of the black facets and the orange rim
CAVITY_DIST, CAVITY_AMOUNT = 0.04, 0.35
GRID_PITCH = 0.06  # the engraved lattice's line spacing on the facets
GRID_GROOVE = 0.1  # groove width as a fraction of the pitch
GRID_STRENGTH, GRID_DEPTH = 0.25, 0.003


def to_b(ctx, p):
    return frames.to_blender(tuple(c * ctx.unit for c in p))


def _corners(pieces):
    """The six hexagon corners (x, y) and the plan z of the base, from the Edge bars: each bar's centre, length and
    direction give its two ends."""
    pts = []
    for p in pieces["Edge"]:
        r = p["cf"]["rot"]
        axis = mathutils.Vector((r[0][0], r[1][0], r[2][0]))
        c = mathutils.Vector(p["cf"]["pos"])
        half = p["size"][0] / 2
        for e in (c - axis * half, c + axis * half):
            if not any((abs(e.x - q[0]) < 1e-3 and abs(e.y - q[1]) < 1e-3) for q in pts):
                pts.append((e.x, e.y))
    centre = (sum(q[0] for q in pts) / len(pts), sum(q[1] for q in pts) / len(pts))
    pts.sort(key=lambda q: math.atan2(q[1] - centre[1], q[0] - centre[0]))
    return pts, centre


def _object(name, bm):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def _solidify(obj, thickness):
    m = obj.modifiers.new("Solidify", "SOLIDIFY")
    m.thickness = thickness
    m.offset = 0.0
    m.use_rim = True
    geometry.apply_modifiers(obj)


def _facets(ctx, corners, apex, w_ring, thickness):
    """The black facet shell: a pyramid over the inner hexagon `w_ring`, each triangle inset into a recessed panel with a
    stepped, raised inner triangle, solidified."""
    u = ctx.unit
    bm = bmesh.new()
    vs = [bm.verts.new(to_b(ctx, w)) for w in w_ring]
    ap = bm.verts.new(to_b(ctx, apex))
    faces = [bm.faces.new((vs[i], vs[(i + 1) % 6], ap)) for i in range(6)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.y for f in bm.faces) < 0:  # the front is Blender +Y
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bmesh.ops.inset_individual(bm, faces=faces, thickness=PANEL_INSET * u, depth=-PANEL_DEPTH * u, use_even_offset=True)
    bmesh.ops.inset_individual(bm, faces=faces, thickness=INNER_INSET * u, depth=INNER_RAISE * u, use_even_offset=True)
    bmesh.ops.inset_individual(bm, faces=faces, thickness=INNER_STEP_INSET * u, depth=INNER_STEP_RAISE * u,
                               use_even_offset=True)
    obj = _object("Facets", bm)
    _solidify(obj, thickness * u)
    return obj


def _rim(ctx, corners, w_ring, thickness):
    """The orange rim: six quads between the hexagon's sides and the inner hexagon, brought forward a little and
    solidified; an engraved line runs along each."""
    u = ctx.unit
    bm = bmesh.new()
    outer = [bm.verts.new(to_b(ctx, (c[0], c[1], c[2] - RIM_PROUD))) for c in corners]
    inner = [bm.verts.new(to_b(ctx, (w[0], w[1], w[2] - RIM_PROUD))) for w in w_ring]
    quads = [bm.faces.new((outer[i], outer[(i + 1) % 6], inner[(i + 1) % 6], inner[i])) for i in range(6)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.y for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bmesh.ops.inset_individual(bm, faces=quads, thickness=RIM_LINE_INSET * u, depth=-RIM_LINE_DEPTH * u, use_even_offset=True)
    obj = _object("Rim", bm)
    _solidify(obj, thickness * u)
    return obj


def build(ctx):
    u = ctx.unit
    pieces = {}
    for p in ctx.worn_pieces():
        pieces.setdefault(p["name"], []).append(p)
    facet0, edge0 = pieces["Facet"][0], pieces["Edge"][0]
    corners2, centre = _corners(pieces)
    base_z = edge0["cf"]["pos"][2]  # the bars, and the hexagon's plane
    thickness = facet0["size"][0]  # the Facet wedge's thickness
    rim_w = edge0["size"][2]  # the bar's width on the face
    # the apex: the Facet wedges' centres lie half way between the base plane and the apex, so the apex is as far
    # forward of the base as twice the front-most centre
    mid_z = min(p["cf"]["pos"][2] for p in pieces["Facet"])
    apex = (centre[0], centre[1], base_z + 2 * (mid_z - base_z))
    corners = [(x, y, base_z) for x, y in corners2]
    ring_r = max(math.hypot(x - centre[0], y - centre[1]) for x, y in corners2)
    apothem = ring_r * math.cos(math.pi / 6)

    def on_surface(scale):
        """The point of the pyramid's surface at `scale` times each corner's distance from the middle (1 = the hexagon,
        0 = the apex; beyond 1 the slope runs on)."""
        return [(centre[0] + (c[0] - centre[0]) * scale, centre[1] + (c[1] - centre[1]) * scale,
                 apex[2] + (base_z - apex[2]) * scale) for c in corners]

    s_out, s_in = 1 + rim_w / 2 / apothem, 1 - rim_w / 2 / apothem  # the Edge bars straddle the hexagon's sides
    rim_outer, w_ring = on_surface(s_out), on_surface(s_in)

    facets = _facets(ctx, corners, apex, w_ring, thickness)
    rim = _rim(ctx, rim_outer, w_ring, thickness)
    mat_black = K.finish_material(ctx, facet0["finish"], "Mask")
    mat_edge = K.finish_material(ctx, edge0["finish"], "Mask")
    K.tone_variation(mat_black, (MOTTLE_SCALE,) * 3, MOTTLE_BLACK, detail=5.0)
    K.cavity(mat_black, CAVITY_DIST * u, CAVITY_AMOUNT)
    K.tri_grid(mat_black, GRID_PITCH * u, GRID_GROOVE, GRID_STRENGTH, GRID_DEPTH * u)
    K.tone_variation(mat_edge, (EDGE_MOTTLE_SCALE,) * 3, MOTTLE_EDGE, detail=5.0)
    K.cavity(mat_edge, CAVITY_DIST * u, CAVITY_AMOUNT)
    facets.data.materials.append(mat_black)
    rim.data.materials.append(mat_edge)
    for o in (facets, rim):
        geometry.bevel(o, EDGE_BEVEL * u, segments=EDGE_SEGMENTS)
    studs = _studs(ctx, corners, base_z, thickness, mat_edge)
    for o in studs:  # the domes shade smooth; the facets and rim stay crisp
        for p in o.data.polygons:
            p.use_smooth = True
    mask = geometry.join(MESH_NAME, [facets, rim] + studs)
    surf = materials.SURFACE[facet0["resolved"]["material"]]
    return [ctx.tag(mask, KIND_TEXTURED, maps=(MAP_COLOR, MAP_NORMAL),
                    uniform={MAP_ROUGHNESS: surf[0], MAP_METALNESS: surf[1]})]


def _studs(ctx, corners, base_z, thickness, mat):
    """A domed stud at each hexagon corner, on the rim's middle line, facing the front."""
    u = ctx.unit
    out = []
    face_z = base_z - RIM_PROUD - thickness / 2  # the rim's front plane at the corners
    prof = [(STUD_R * math.cos(math.pi / 2 * k / 6) * u, (STUD_H * math.sin(math.pi / 2 * k / 6) + STUD_H * 0.3) * u)
            for k in range(7)]
    prof = [(STUD_R * u, -STUD_H * u)] + prof
    for c in corners:
        o = geometry.lathe("Stud", prof, segments=STUD_SEGMENTS)
        o.data.transform(mathutils.Matrix.Rotation(-math.pi / 2, 4, "X"))  # Blender +Z to +Y, the item front
        o.data.transform(mathutils.Matrix.Translation(to_b(ctx, (c[0], c[1], face_z))))
        o.data.materials.append(mat)
        out.append(o)
    return out
