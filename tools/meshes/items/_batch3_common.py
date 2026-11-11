"""Small helpers shared by the batch 3 items (gat, najeon chopsticks, norigae charm, mugunghwa bouquet). Models are
built in Roblox axes in item units (the unit comes from the item's frame source) and turned to Blender axes in
to_object."""
import math

import bmesh
import bpy
import mathutils

from lib import frames

SHARP_ANGLE = math.radians(40)  # edges sharper than this stay hard when the mesh is smooth-shaded
RIM_COLOUR = (0.8, 0.88, 1.0)  # as midnight_velvet_scarf's approved rim light
RENDER_RIM = (2.2, 50, 200)  # render-only rim sun (strength, elevation deg, azimuth deg): lifts black silhouettes


def to_object(name, bm, materials, scale=1.0):
    """A Blender object from a bmesh in Roblox axes (item units; scale = studs per unit) with the given materials."""
    for v in bm.verts:
        v.co = frames.to_blender(v.co * scale)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for m in materials:
        obj.data.materials.append(m)
    return obj


def revolve(bm, profile, segments, closed=True, material=0, centre=(0.0, 0.0), squash=(1.0, 1.0)):
    """Spins a profile [(radius, y)] round the item's Y axis (x, z elliptical by squash) into bm; closed joins the last
    point back to the first. Returns the ring rows."""
    rows = []
    for r, y in profile:
        row = []
        for i in range(segments):
            a = 2 * math.pi * i / segments
            row.append(bm.verts.new((centre[0] + r * squash[0] * math.cos(a), y, centre[1] + r * squash[1] * math.sin(a))))
        rows.append(row)
    n = len(rows)
    for k in range(n if closed else n - 1):
        r0, r1 = rows[k], rows[(k + 1) % n]
        for i in range(segments):
            j = (i + 1) % segments
            f = bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
            f.material_index = material
    return rows


def sharpen(obj, angle=SHARP_ANGLE):
    """Hard edges where faces meet at more than `angle`; flatter ones will shade smooth."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for e in bm.edges:
        if len(e.link_faces) == 2 and e.calc_face_angle(0) > angle:
            e.smooth = False
    bm.to_mesh(obj.data)
    bm.free()


def render_rim(name="Rim", spec=RENDER_RIM):
    """A sun in the scene only for the renders (never returned, so never exported)."""
    strength, elev, az = spec
    data = bpy.data.lights.new(name, "SUN")
    data.energy = strength
    data.angle = math.radians(30)
    data.color = RIM_COLOUR
    light = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(light)
    light.rotation_euler = mathutils.Euler((math.radians(90 - elev), 0, math.radians(az)))
    return light


def tube_bm(bm, path, radii, sides=8, material=0, cap=True):
    """A round tube through path (Roblox points, item units) with a radius per point."""
    n = len(path)
    rows = []
    prev_side = None
    for i in range(n):
        a, b = path[max(i - 1, 0)], path[min(i + 1, n - 1)]
        t = (b - a).normalized()
        ref = mathutils.Vector((0, 0, 1)) if abs(t.z) < 0.9 else mathutils.Vector((1, 0, 0))
        side = (prev_side - t * prev_side.dot(t)).normalized() if prev_side is not None else t.cross(ref).normalized()
        prev_side = side
        up = t.cross(side).normalized()
        rows.append([bm.verts.new(path[i] + (side * math.cos(2 * math.pi * k / sides)
                                              + up * math.sin(2 * math.pi * k / sides)) * radii[i])
                     for k in range(sides)])
    for i in range(n - 1):
        for k in range(sides):
            k2 = (k + 1) % sides
            f = bm.faces.new((rows[i][k], rows[i][k2], rows[i + 1][k2], rows[i + 1][k]))
            f.material_index = material
    if cap:
        for row in (rows[0][::-1], rows[-1]):
            bm.faces.new(row).material_index = material
    return rows


def deep_black(mat):
    """Render-only: no specular sheen on a black cloth, so it reads deep black under the sheet's key and fill lights. The
    base colour is the finish's own and is untouched (the export bakes colour only)."""
    b = mat.node_tree.nodes["Principled BSDF"]
    b.inputs["Specular IOR Level"].default_value = 0.0
