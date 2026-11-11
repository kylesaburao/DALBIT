"""PEARL STRAND (NECK): a single strand of round pearls with a brass clasp and a drop pearl, two meshes.

PearlStrand (colour; uniform roughness and metalness): the 66 pearls where the spec's Pearl balls lie, pulled in so the
strand just clears the neck form, and the larger Drop pearl at the front V. Each pearl is a smooth sphere, a touch
smaller than the dump's where pulling the strand in shortens the spacing, so neighbours touch.
PearlClasp (colour; uniform roughness and metalness): the brass barrel clasp at the back, with a raised band at each
end. Two meshes because a pearl is non-metal and brass is metal.
The NECK stand stays parts. Shapes are modelled in the item frame (Roblox axes, studs) and turned to Blender axes at
the end."""
import math

import bmesh
import bpy
import mathutils

from lib import frames, geometry
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

ITEM_ID = "neck_pearl_strand"
PEARL_NAME = "PearlStrand"
CLASP_NAME = "PearlClasp"
DETAILS = (
    ("front pearls and drop", (0.0, -0.12, -0.3), 0.35, 0, 15),
    ("clasp", (0.0, 0.03, 0.31), 0.2, 180, 15),
)
PEARL_ROUGHNESS = 0.14  # uniform: a pearl's lustre (glossier than the finish's SmoothPlastic default)
CLASP_ROUGHNESS = 0.3
NECK_GAP = 0.012  # studs between the neck form and the strand's inside
PULL_FULL_Y, PULL_NONE_Y = 0.0, -0.2  # studs: at/above full pull toward the neck, below it none
TOUCH = 1.02  # a pearl's diameter as a fraction of the typical spacing to the nearest neighbour
SPHERE_U, SPHERE_V = 12, 8
DROP_STRETCH = 1.12  # the drop pearl's height over its width
SIDE_BAND = 0.18  # a clasp end band's length as a fraction of the clasp's length


def _pull(y):
    return min(1.0, max(0.0, (y - PULL_NONE_Y) / (PULL_FULL_Y - PULL_NONE_Y)))


def _to_object(name, bm, material):
    for v in bm.verts:
        v.co = frames.to_blender(v.co)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    return obj


def _sphere(bm, centre, radius, stretch_y=1.0, u=SPHERE_U, v=SPHERE_V):
    mat = mathutils.Matrix.Translation(centre) @ mathutils.Matrix.Diagonal((radius, radius * stretch_y, radius, 1))
    bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=1.0, matrix=mat)


def _box(bm, centre, size, radial):
    """A box with its depth axis along `radial` (horizontal unit vector), width along the tangent."""
    tangent = mathutils.Vector((-radial.z, 0, radial.x))
    m = mathutils.Matrix(((tangent.x, 0, radial.x, centre.x), (tangent.y, 1, radial.y, centre.y),
                          (tangent.z, 0, radial.z, centre.z), (0, 0, 0, 1)))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=m @ mathutils.Matrix.Diagonal((size[0], size[1], size[2], 1)))
    return ret["verts"]


def build(ctx):
    u = ctx.unit
    neck = next(p for p in ctx.pieces if p["name"] == "StandNeck")
    neck_r = neck["size"][1] * u / 2
    groups = {}
    for p in ctx.worn_pieces():
        groups.setdefault(p["name"], []).append(p)
    pearls, drop, clasp = groups["Pearl"], groups["Drop"][0], groups["Clasp"][0]
    spec_r = pearls[0]["size"][0] * u / 2
    pts = [mathutils.Vector(ctx.studs(p["cf"]["pos"])) for p in pearls]
    # pulled in toward the neck by the pearl's own radius plus the gap
    rest_r = neck_r + NECK_GAP + spec_r
    pulled = []
    for v in pts:
        r = math.hypot(v.x, v.z)
        r2 = r + (min(r, rest_r) - r) * _pull(v.y)
        pulled.append(mathutils.Vector((v.x * r2 / r, v.y, v.z * r2 / r)))
    nearest = sorted(min((a - b).length for j, b in enumerate(pulled) if j != i) for i, a in enumerate(pulled))
    spacing = nearest[len(nearest) // 2]  # the median: a few tighter pairs overlap by a hair, never a gap
    radius = min(spec_r, TOUCH * spacing / 2)

    pearl_mat = ctx.material(pearls[0]["finish"])
    bm = bmesh.new()
    for c in pulled:
        _sphere(bm, c, radius)
    dc = mathutils.Vector(ctx.studs(drop["cf"]["pos"]))
    dr = drop["size"][0] * u / 2
    _sphere(bm, dc, dr, DROP_STRETCH, 18, 12)
    pearl = _to_object(PEARL_NAME, bm, pearl_mat)
    geometry.smooth(pearl)

    # the clasp: a small barrel at the back, centred on the strand, with a raised band at each end
    cc = mathutils.Vector(ctx.studs(clasp["cf"]["pos"]))
    cr = math.hypot(cc.x, cc.z)
    r_clasp = rest_r
    cc = mathutils.Vector((cc.x * r_clasp / cr, cc.y, cc.z * r_clasp / cr))
    radial = mathutils.Vector((cc.x, 0, cc.z)).normalized()
    sx, sy, sz = ctx.studs(clasp["size"])
    bm = bmesh.new()
    _box(bm, cc, (sx, sy, sz), radial)
    tangent = mathutils.Vector((-radial.z, 0, radial.x))
    for sign in (1, -1):
        _box(bm, cc + tangent * (sign * sx * (0.5 - SIDE_BAND / 2)), (sx * SIDE_BAND, sy * 1.2, sz * 1.25), radial)
    clasp_mat = ctx.material(clasp["finish"])
    cl = _to_object(CLASP_NAME, bm, clasp_mat)
    bev = cl.modifiers.new("Bevel", "BEVEL")
    bev.width = min(sy, sz) * 0.22
    bev.segments = 3
    bev.limit_method = "ANGLE"
    geometry.smooth(cl)

    return [
        ctx.tag(pearl, KIND_TEXTURED, maps=(MAP_COLOR,), uniform={MAP_ROUGHNESS: PEARL_ROUGHNESS, MAP_METALNESS: 0.0}),
        ctx.tag(cl, KIND_TEXTURED, maps=(MAP_COLOR,), uniform={MAP_ROUGHNESS: CLASP_ROUGHNESS, MAP_METALNESS: 1.0}),
    ]
