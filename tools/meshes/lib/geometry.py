"""Geometry helpers for item scripts. Everything works in Blender axes, in studs; each helper returns a new object
linked to the active collection, its origin at the world origin unless stated."""
import math

import bmesh
import bpy
import mathutils

SEGMENTS_DEFAULT = 32  # round parts' segment count when a script gives none
BEVEL_CLAMP = 0.99  # a bevel never reaches a part's half-thickness exactly
BEVEL_ANGLE_DEG = 30.0  # edges sharper than this get bevelled; flatter ones stay smooth


def _object(name, bm):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def _turn_axis(bm, axis):
    """Turns a Z-axis shape onto another Blender axis."""
    if axis != "Z":
        rot = mathutils.Matrix.Rotation(math.pi / 2, 4, "Y" if axis == "X" else "X")
        bmesh.ops.transform(bm, matrix=rot, verts=bm.verts)


def bevel(obj, width, segments=3):
    """Adds a Bevel modifier (by angle, so flat faces stay flat)."""
    m = obj.modifiers.new("Bevel", "BEVEL")
    m.width = width
    m.segments = segments
    m.limit_method = "ANGLE"
    m.angle_limit = math.radians(BEVEL_ANGLE_DEG)
    return m


def bevelled_box(name, size, bevel_width, segments=3, centre=(0, 0, 0)):
    """A box of size (x, y, z) in Blender axes, bevelled; the bevel is clamped to the smallest half-side."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = mathutils.Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2])) + mathutils.Vector(centre)
    obj = _object(name, bm)
    if bevel_width > 0:
        bevel(obj, min(bevel_width, min(size) / 2 * BEVEL_CLAMP), segments)
    return obj


def cylinder(name, radius, height, segments=SEGMENTS_DEFAULT, bevel_width=0.0, axis="Z"):
    """A capped cylinder centred on the origin along a Blender axis."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments, radius1=radius, radius2=radius,
                          depth=height)
    _turn_axis(bm, axis)
    obj = _object(name, bm)
    if bevel_width > 0:
        bevel(obj, min(bevel_width, radius * BEVEL_CLAMP, height / 2 * BEVEL_CLAMP))
    return obj


def sphere(name, radius, segments=SEGMENTS_DEFAULT):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=segments // 2, radius=radius)
    return _object(name, bm)


def lathe(name, profile, segments=SEGMENTS_DEFAULT, axis="Z", closed=False):
    """Spins a profile, a list of (radius, height) points, round the Z axis. `closed` joins the last point back to
    the first (a solid of revolution)."""
    bm = bmesh.new()
    verts = [bm.verts.new((r, 0.0, h)) for r, h in profile]
    edges = [bm.edges.new((verts[i], verts[i + 1])) for i in range(len(verts) - 1)]
    if closed:
        edges.append(bm.edges.new((verts[-1], verts[0])))
    bmesh.ops.spin(bm, geom=verts + edges, angle=2 * math.pi, steps=segments, axis=(0, 0, 1), cent=(0, 0, 0))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    _turn_axis(bm, axis)
    return _object(name, bm)


def torus(name, major_radius, minor_radius, major_segments=SEGMENTS_DEFAULT, minor_segments=12):
    """A ring in the XY plane (axis Z)."""
    bm = bmesh.new()
    verts = []
    for i in range(major_segments):
        a = 2 * math.pi * i / major_segments
        out = mathutils.Vector((math.cos(a), math.sin(a), 0))
        for j in range(minor_segments):
            b = 2 * math.pi * j / minor_segments
            verts.append(bm.verts.new(out * (major_radius + minor_radius * math.cos(b))
                                      + mathutils.Vector((0, 0, minor_radius * math.sin(b)))))
    for i in range(major_segments):
        for j in range(minor_segments):
            a0, a1 = i, (i + 1) % major_segments
            b0, b1 = j, (j + 1) % minor_segments
            bm.faces.new((verts[a0 * minor_segments + b0], verts[a1 * minor_segments + b0],
                          verts[a1 * minor_segments + b1], verts[a0 * minor_segments + b1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _object(name, bm)


def circle_profile(radius, segments=12):
    return [(radius * math.cos(2 * math.pi * k / segments), radius * math.sin(2 * math.pi * k / segments))
            for k in range(segments)]


def sweep(name, profile, path, closed_path=False, cap=True, twist=0.0):
    """Sweeps a closed 2D profile (list of (u, v)) along a 3D path (list of points) with rotation-minimising frames;
    u is the frame's side, v its up. `twist` is the total turn along the path, in radians."""
    pts = [mathutils.Vector(p) for p in path]
    n = len(pts)
    tangents = []
    for i in range(n):
        a = pts[(i - 1) % n] if closed_path else pts[max(i - 1, 0)]
        b = pts[(i + 1) % n] if closed_path else pts[min(i + 1, n - 1)]
        tangents.append((b - a).normalized())
    ref = mathutils.Vector((0, 0, 1)) if abs(tangents[0].z) < 0.99 else mathutils.Vector((1, 0, 0))
    side = tangents[0].cross(ref).normalized()
    bm = bmesh.new()
    rings = []
    for i in range(n):
        if i:
            axis = tangents[i - 1].cross(tangents[i])
            if axis.length > 1e-9:
                side = mathutils.Quaternion(axis.normalized(), tangents[i - 1].angle(tangents[i])) @ side
        up = tangents[i].cross(side).normalized()
        s2 = side
        if twist:
            q = mathutils.Quaternion(tangents[i], twist * i / max(n - 1, 1))
            s2, up = q @ side, q @ up
        rings.append([bm.verts.new(pts[i] + s2 * u + up * v) for u, v in profile])
    m = len(profile)
    for i in range(n if closed_path else n - 1):
        r0, r1 = rings[i], rings[(i + 1) % n]
        for j in range(m):
            bm.faces.new((r0[j], r0[(j + 1) % m], r1[(j + 1) % m], r1[j]))
    if cap and not closed_path:
        bm.faces.new(rings[0][::-1])
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _object(name, bm)


def crescent(name, outer_radius, inner_radius, inner_offset, thickness, segments=48, bevel_width=0.0):
    """A lune in the XY plane, extruded `thickness` along Z (centred): the outer disc minus an inner disc whose centre
    is `inner_offset` along +X, so the horns point to +X. The inner circle must cut the outer one."""
    R, r, d = outer_radius, inner_radius, inner_offset
    cx = (R * R - r * r + d * d) / (2 * d)  # x of the points where the two circles meet
    if abs(cx) >= R or abs(cx - d) >= r:
        raise ValueError("the inner circle does not cut the outer one")
    a = math.acos(cx / R)
    outer = [(R * math.cos(t), R * math.sin(t))
             for t in (a + (2 * math.pi - 2 * a) * k / segments for k in range(segments + 1))]
    ia = math.acos((cx - d) / r)
    # the inner arc returns from the lower horn to the upper, through the inner circle's far (-X) side
    inner = [(d + r * math.cos(t), r * math.sin(t)) for t in
             (ia + (2 * math.pi - 2 * ia) * k / segments for k in range(segments + 1))][::-1]
    poly = outer + inner[1:-1]
    bm = bmesh.new()
    face = bm.faces.new([bm.verts.new((x, y, -thickness / 2)) for x, y in poly])
    ext = bmesh.ops.extrude_face_region(bm, geom=[face])
    moved = [v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=moved, vec=(0, 0, thickness))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = _object(name, bm)
    if bevel_width > 0:
        bevel(obj, min(bevel_width, thickness / 2 * BEVEL_CLAMP))
    return obj


def smooth(obj, subdiv_levels=0, weighted=True):
    """Subdivision (when levels > 0) and weighted normals, shaded smooth."""
    if subdiv_levels:
        m = obj.modifiers.new("Subsurf", "SUBSURF")
        m.levels = subdiv_levels
        m.render_levels = subdiv_levels
    for p in obj.data.polygons:
        p.use_smooth = True
    if weighted:
        w = obj.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
        w.keep_sharp = True
    return obj


def apply_modifiers(obj):
    """Bakes the modifier stack into the mesh."""
    dg = bpy.context.evaluated_depsgraph_get()
    new = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    old = obj.data
    obj.modifiers.clear()
    obj.data = new
    if old.users == 0:
        bpy.data.meshes.remove(old)
    return obj


def bake_transform(obj):
    """Moves the object's transform into its vertices (its origin goes to the world origin)."""
    obj.data.transform(obj.matrix_world)
    obj.matrix_world = mathutils.Matrix.Identity(4)
    return obj


def join(name, objs):
    """Joins objects (modifiers applied first) into one new object; the originals are consumed."""
    for o in objs:
        apply_modifiers(o)
        bake_transform(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    out = bpy.context.view_layer.objects.active
    out.name = name
    out.data.name = name
    return out


def tri_count(objs):
    """Triangles of the evaluated meshes."""
    dg = bpy.context.evaluated_depsgraph_get()
    total = 0
    for o in objs:
        ev = o.evaluated_get(dg)
        mesh = ev.to_mesh()
        mesh.calc_loop_triangles()
        total += len(mesh.loop_triangles)
        ev.to_mesh_clear()
    return total
