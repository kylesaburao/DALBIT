"""HEXA MASK (FACE slot): a faceted hexagonal mask, a shallow six-sided pyramid of black facets (the dumped Facet
wedges) whose apex stands forward at the middle, edged by an ember-orange raised rim along the six hexagon sides (the
dumped Edge bars). Each facet carries a recessed panel with a raised inner triangle as relief, the rim an engraved line, and
two angular eye slits are cut through the upper facets. One mesh, HexaMask (textured: colour only; uniform roughness and
metalness of SmoothPlastic, both finishes are that material).

Modelled in item units (the face's frame: x right, y up, front at -Z), converted to Blender studs at the end. The hexagon's
corners and the apex come from the dumped Facet and Edge pieces: the six Facet wedges' plan outlines give the corners
(the Edge bars' end points), the apex is the middle of the face at the Facet's front-most depth."""
import math

import bmesh
import bpy
import mathutils

from lib import frames, geometry
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS
from lib import materials

DETAILS = (
    ("front, upper right", (0.2, 0.25, -0.15), 0.5, 20, 15),
    ("rim and panels", (0.38, 0.3, -0.07), 0.3, 30, 25),
    ("eye slit", (0.18, 0.13, -0.15), 0.3, 0, 10),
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
SLIT_CENTRE = (0.2, 0.13)  # the right eye slit's middle (x, y); the left mirrors it
SLIT_OUTLINE = ((-0.105, 0.012), (-0.055, 0.032), (0.075, 0.032), (0.108, 0.006), (0.06, -0.022), (-0.075, -0.022))
SLIT_REACH = 0.5  # the slit prism's half depth, long enough to cut through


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


def _slit_object(ctx, sign):
    """An angular eye slit as a prism along item z, in Blender studs."""
    u = ctx.unit
    bm = bmesh.new()
    pts = [(sign * (SLIT_CENTRE[0] + x * sign), SLIT_CENTRE[1] + y) for x, y in SLIT_OUTLINE]
    if sign < 0:
        pts = pts[::-1]
    face = bm.faces.new([bm.verts.new(to_b(ctx, (x, y, -SLIT_REACH))) for x, y in pts])
    ext = bmesh.ops.extrude_face_region(bm, geom=[face])
    moved = [v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=moved, vec=to_b(ctx, (0, 0, 2 * SLIT_REACH)) )
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Slit")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("Slit", mesh)
    bpy.context.collection.objects.link(obj)
    return obj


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
    raised inner triangle, solidified."""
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
    mat_black = ctx.material(facet0["finish"])
    mat_edge = ctx.material(edge0["finish"])
    facets.data.materials.append(mat_black)
    rim.data.materials.append(mat_edge)

    # eye slits cut through the facets
    for sign in (1, -1):
        slit = _slit_object(ctx, sign)
        m = facets.modifiers.new("Slit", "BOOLEAN")
        m.operation = "DIFFERENCE"
        m.object = slit
        m.solver = "MANIFOLD"
        geometry.apply_modifiers(facets)
        bpy.data.objects.remove(slit)

    for o in (facets, rim):
        geometry.bevel(o, EDGE_BEVEL * u, segments=1)
    mask = geometry.join(MESH_NAME, [facets, rim])
    for p in mask.data.polygons:
        p.use_smooth = False
    surf = materials.SURFACE[facet0["resolved"]["material"]]
    return [ctx.tag(mask, KIND_TEXTURED, uniform={MAP_ROUGHNESS: surf[0], MAP_METALNESS: surf[1]})]
