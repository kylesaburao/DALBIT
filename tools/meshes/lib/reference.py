"""The parts version of an item as Blender objects, built from the spec dump, for side-by-side renders and the fit
report. Each piece's mesh is in Roblox-local axes and its matrix_world carries the Roblox -> Blender change, so a
piece sits exactly where the game puts it."""
import math

import bmesh
import bpy
import mathutils

from . import ctx as ctxmod
from . import geometry

REFERENCE_COLLECTION = "Reference"
SEGMENTS_ROUND = 32
ROBLOX_BLOCK = "Block"
ROBLOX_CYLINDER = "Cylinder"
ROBLOX_BALL = "Ball"
ROBLOX_WEDGE = "WedgePart"  # a piece's class (its shape says Block)


def _mesh_object(name, bm):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    return bpy.data.objects.new(name, mesh)


def _block(name, size):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = mathutils.Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    return _mesh_object(name, bm)


def _wedge(name, size):
    """A WedgePart: tall at the back (+Z), sloping down to the bottom front (-Z) edge."""
    x, y, z = (s / 2 for s in size)
    bm = bmesh.new()
    fb = [bm.verts.new(p) for p in ((-x, -y, -z), (x, -y, -z), (x, -y, z), (-x, -y, z))]
    tb = [bm.verts.new(p) for p in ((-x, y, z), (x, y, z))]
    bm.faces.new((fb[0], fb[1], fb[2], fb[3]))  # bottom
    bm.faces.new((fb[3], fb[2], tb[1], tb[0]))  # back
    bm.faces.new((fb[0], fb[3], tb[0]))  # side -x
    bm.faces.new((fb[1], tb[1], fb[2]))  # side +x
    bm.faces.new((fb[0], tb[0], tb[1], fb[1]))  # slope
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _mesh_object(name, bm)


def _cylinder(name, size):
    """A Roblox Cylinder: its axis is local X (length size.x), diameter size.y."""
    obj = geometry.cylinder(name, size[1] / 2, size[0], SEGMENTS_ROUND, axis="X")
    bpy.context.collection.objects.unlink(obj)
    return obj


def _ball(name, size):
    obj = geometry.sphere(name, size[0] / 2, SEGMENTS_ROUND)
    bpy.context.collection.objects.unlink(obj)
    return obj


def piece_object(ctx, piece, index):
    size = ctx.studs(piece["size"])
    name = "Ref_%s_%d" % (piece["name"], index)
    if piece["class"] == ROBLOX_WEDGE:
        obj = _wedge(name, size)
    elif piece["shape"] == ROBLOX_CYLINDER:
        obj = _cylinder(name, size)
    elif piece["shape"] == ROBLOX_BALL:
        obj = _ball(name, size)
    else:
        obj = _block(name, size)
    for p in obj.data.polygons:
        p.use_smooth = piece["shape"] != ROBLOX_BLOCK
    obj.data.materials.append(ctx.material(piece["finish"]))
    obj.matrix_world = ctx.piece_matrix(piece)
    obj["piece_stand"] = piece["stand"]
    obj["piece_liquid"] = piece["liquid"]
    obj["piece_lit"] = ctx.is_lit(piece)
    obj["kind"] = "reference"
    return obj


def build(ctx):
    """Builds every piece into the 'Reference' collection (a child of the scene's); returns the objects."""
    coll = bpy.data.collections.new(REFERENCE_COLLECTION)
    bpy.context.scene.collection.children.link(coll)
    out = []
    for i, piece in enumerate(ctx.pieces):
        obj = piece_object(ctx, piece, i)
        coll.objects.link(obj)
        out.append(obj)
    return out


def worn(objs):
    """The reference objects that are the item itself (no stand)."""
    return [o for o in objs if not o["piece_stand"]]


def kept_as_parts(objs):
    """The reference objects an exported mesh doesn't replace and renders still draw: stand pieces and liquids."""
    return [o for o in objs if o["piece_stand"] or o["piece_liquid"]]
