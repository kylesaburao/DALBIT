"""Frames and units.

An item's frame is Roblox's: x right, y up, z back (the wearer faces -Z). Blender's world is z up with the front on
+Y, so a Roblox point (x, y, z) is the Blender point (x, -z, y). One Blender unit is one stud. The spec dump is in
item units (an item's unit is a length in studs, Ctx.unit); an item script models in studs, so a length from the dump
is multiplied by Ctx.unit. Boxes in manifests are divided by it again.
"""
import math

import mathutils

# Roblox -> Blender: (x, y, z) -> (x, -z, y). A proper rotation (determinant 1), so it keeps handedness.
P = mathutils.Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
P4 = P.to_4x4()
P_INV = P.inverted()


def to_blender(v):
    """A Roblox point or direction as a Blender Vector."""
    return P @ mathutils.Vector(v)


def to_roblox(v):
    """A Blender point or direction as a Roblox Vector."""
    return P_INV @ mathutils.Vector(v)


def cf_matrix(cf, scale=1.0):
    """A dumped cf ({pos, rot} in item units, rot row-major) as a 4x4 in Roblox axes, positions times scale."""
    m = mathutils.Matrix(cf["rot"]).to_4x4()
    m.translation = mathutils.Vector(cf["pos"]) * scale
    return m


def world_matrix(cf, scale=1.0):
    """A dumped cf as the 4x4 that places an object, whose mesh is in Roblox-local axes, in the Blender world."""
    return P4 @ cf_matrix(cf, scale)


def bbox_roblox(objs):
    """The (lo, hi) Roblox-frame corners of the evaluated vertices of the Blender objects, in studs."""
    import bpy

    dg = bpy.context.evaluated_depsgraph_get()
    lo = [math.inf] * 3
    hi = [-math.inf] * 3
    for o in objs:
        ev = o.evaluated_get(dg)
        mesh = ev.to_mesh()
        for v in mesh.vertices:
            r = to_roblox(ev.matrix_world @ v.co)
            for i in range(3):
                lo[i] = min(lo[i], r[i])
                hi[i] = max(hi[i], r[i])
        ev.to_mesh_clear()
    return mathutils.Vector(lo), mathutils.Vector(hi)
