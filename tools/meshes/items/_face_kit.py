"""Surface helpers for the face group (starlight_shades, face_hexa_mask, face_round_tinted, face_shield_shades_2100,
neon_fan, hand_brass_fan, hand_mugunghwa_bouquet): colour variation inside a finish's own hue and procedural relief,
built from shader nodes that both the EEVEE turnaround and the Cycles bake evaluate (object-space noise, gradients,
ambient occlusion, UV masks; never Pointiness, which EEVEE lacks), plus two small fittings (a milgrain ring, a
slotted screw head).

Every helper wraps whatever already feeds the Principled BSDF's input, so calls compose. Colours only ever come from a
finish (finish_material, finish_rgb); a helper changes value and saturation, never hue.
"""
import math

import bmesh
import bpy
import mathutils

from lib import geometry, materials

HSV_NEUTRAL = 1.0  # the Hue/Saturation/Value node's identity factor
NOISE_SPREAD = (0.3, 0.7)  # the range a noise texture's Fac mostly covers; mapped to the full variation


def finish_material(ctx, finish, tag):
    """A private copy of a finish's material, so node changes for one mesh never reach another that shares the finish."""
    mat = ctx.material(finish).copy()
    mat.name = "%s%s" % (finish, tag)
    return mat


def finish_rgb(ctx, finish):
    """A finish's colour as linear RGBA (from the dump)."""
    return materials.linear_rgba(ctx.specs["finishes"][finish]["rgb"])


def _nt(mat):
    return mat.node_tree.nodes, mat.node_tree.links


def _object_coords(mat, scale):
    nodes, links = _nt(mat)
    tc = nodes.new("ShaderNodeTexCoord")
    mp = nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = scale
    links.new(tc.outputs["Object"], mp.inputs["Vector"])
    return mp.outputs["Vector"]


def _input_source(mat, name):
    """The socket feeding the Principled input `name`, or a new constant node holding its value."""
    nodes, links = _nt(mat)
    b = materials.principled(mat)
    sock = b.inputs[name]
    if sock.is_linked:
        return sock.links[0].from_socket
    if name == "Base Color":
        rgb = nodes.new("ShaderNodeRGB")
        rgb.outputs[0].default_value = sock.default_value
        return rgb.outputs[0]
    val = nodes.new("ShaderNodeValue")
    val.outputs[0].default_value = sock.default_value
    return val.outputs[0]


def _map(mat, src, from_lo, from_hi, to_lo, to_hi):
    nodes, links = _nt(mat)
    mr = nodes.new("ShaderNodeMapRange")
    mr.clamp = True
    mr.inputs["From Min"].default_value = from_lo
    mr.inputs["From Max"].default_value = from_hi
    mr.inputs["To Min"].default_value = to_lo
    mr.inputs["To Max"].default_value = to_hi
    links.new(src, mr.inputs["Value"])
    return mr.outputs["Result"]


def _hsv(mat, value_socket=None, sat_socket=None):
    """Wraps the base colour in a Hue/Saturation/Value node driven by the given sockets (hue untouched)."""
    nodes, links = _nt(mat)
    src = _input_source(mat, "Base Color")
    hsv = nodes.new("ShaderNodeHueSaturation")
    hsv.inputs["Hue"].default_value = 0.5  # 0.5 is no hue shift
    hsv.inputs["Fac"].default_value = HSV_NEUTRAL
    links.new(src, hsv.inputs["Color"])
    if value_socket is not None:
        links.new(value_socket, hsv.inputs["Value"])
    if sat_socket is not None:
        links.new(sat_socket, hsv.inputs["Saturation"])
    links.new(hsv.outputs["Color"], materials.principled(mat).inputs["Base Color"])


def _noise(mat, scale, detail, distortion=0.0, roughness=0.55):
    nodes, links = _nt(mat)
    n = nodes.new("ShaderNodeTexNoise")
    n.inputs["Detail"].default_value = detail
    n.inputs["Roughness"].default_value = roughness
    n.inputs["Distortion"].default_value = distortion
    links.new(_object_coords(mat, scale), n.inputs["Vector"])
    return n.outputs["Fac"]


def tone_variation(mat, scale, value=0.1, saturation=0.0, detail=4.0, distortion=0.0):
    """Mottling: object-space noise (scale per stud, x y z) moves the value by +-value and the saturation by
    +-saturation (fractions)."""
    fac = _noise(mat, scale, detail, distortion)
    v = _map(mat, fac, *NOISE_SPREAD, 1 - value, 1 + value)
    s = _map(mat, fac, *NOISE_SPREAD, 1 + saturation, 1 - saturation) if saturation else None
    _hsv(mat, v, s)


def gradient_value(mat, axis, lo, hi, value_lo, value_hi):
    """A linear value ramp along a Blender object axis ('X', 'Y' or 'Z'), from value_lo at lo to value_hi at hi (studs);
    clamped beyond."""
    nodes, links = _nt(mat)
    tc = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tc.outputs["Object"], sep.inputs["Vector"])
    _hsv(mat, _map(mat, sep.outputs[axis], lo, hi, value_lo, value_hi))


def cavity(mat, distance, amount):
    """Darker in crevices and tight inside corners: ambient occlusion over `distance` studs lowers the value by up to
    `amount`."""
    nodes, links = _nt(mat)
    ao = nodes.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = distance
    ao.samples = 16
    _hsv(mat, _map(mat, ao.outputs["AO"], 0.0, 1.0, 1 - amount, 1.0))


def _bump(mat, height, strength, distance):
    nodes, links = _nt(mat)
    b = materials.principled(mat)
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = strength
    bump.inputs["Distance"].default_value = distance
    links.new(height, bump.inputs["Height"])
    if b.inputs["Normal"].is_linked:
        links.new(b.inputs["Normal"].links[0].from_socket, bump.inputs["Normal"])
    links.new(bump.outputs["Normal"], b.inputs["Normal"])


def hammered(mat, scale, strength, distance):
    """Hammer marks: shallow round dimples from a Voronoi cell distance (scale cells per stud)."""
    nodes, links = _nt(mat)
    v = nodes.new("ShaderNodeTexVoronoi")
    v.feature = "F1"
    v.inputs["Randomness"].default_value = 0.85
    links.new(_object_coords(mat, (scale,) * 3), v.inputs["Vector"])
    sq = nodes.new("ShaderNodeMath")
    sq.operation = "POWER"
    sq.inputs[1].default_value = 0.5
    links.new(v.outputs["Distance"], sq.inputs[0])
    _bump(mat, sq.outputs[0], strength, distance)


def tri_grid(mat, pitch, groove, strength, distance, plane=("X", "Z")):
    """Fine engraved grooves on a triangular lattice in a Blender object plane: three line sets 60 degrees apart,
    `pitch` studs apart, each groove `groove` (fraction of the pitch) wide. Returns nothing; adds a bump."""
    nodes, links = _nt(mat)
    tc = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tc.outputs["Object"], sep.inputs["Vector"])
    a, b = sep.outputs[plane[0]], sep.outputs[plane[1]]
    level = None
    for ang in (0.0, 60.0, 120.0):
        c, s = math.cos(math.radians(ang)) / pitch, math.sin(math.radians(ang)) / pitch
        ma = nodes.new("ShaderNodeMath")
        ma.operation = "MULTIPLY"
        ma.inputs[1].default_value = c
        links.new(a, ma.inputs[0])
        mb = nodes.new("ShaderNodeMath")
        mb.operation = "MULTIPLY_ADD"
        mb.inputs[1].default_value = s
        links.new(b, mb.inputs[0])
        links.new(ma.outputs[0], mb.inputs[2])
        pp = nodes.new("ShaderNodeMath")  # distance to the nearest line, 0..0.5
        pp.operation = "PINGPONG"
        pp.inputs[1].default_value = 0.5
        links.new(mb.outputs[0], pp.inputs[0])
        g = _map(mat, pp.outputs[0], 0.0, groove / 2, 0.0, 1.0)  # 0 in the groove, 1 on the land
        if level is None:
            level = g
        else:
            mn = nodes.new("ShaderNodeMath")
            mn.operation = "MINIMUM"
            links.new(level, mn.inputs[0])
            links.new(g, mn.inputs[1])
            level = mn.outputs[0]
    _bump(mat, level, strength, distance)


# ---------------------------------------------------------------- small fittings (geometry, Blender studs)

def bead_ring(name, centre, radius, bead_r, spacing, steps=4, minor=4, waist=0.45):
    """Milgrain round Blender +Y through `centre`, in the XZ plane: one continuous half tube (open toward -Y, onto the
    surface behind) whose radius swells into a bead every `bead_r * spacing` and pinches to `waist` of it between. One
    strip of geometry, so the UV unwrap keeps it in a few long islands rather than one per bead."""
    count = max(int(2 * math.pi * radius / (bead_r * spacing)), 3)
    n = count * steps
    bm = bmesh.new()
    c = mathutils.Vector(centre)
    rows = []
    for k in range(n):
        a = 2 * math.pi * k / n
        out = mathutils.Vector((math.cos(a), 0.0, math.sin(a)))
        rm = bead_r * (waist + (1 - waist) * math.sin(math.pi * (k % steps) / steps) ** 0.5)
        rows.append([bm.verts.new(c + out * (radius + rm * math.cos(t)) + mathutils.Vector((0.0, rm * math.sin(t), 0.0)))
                     for t in (math.pi * j / minor for j in range(minor + 1))])  # from the outer side over the front
    for k in range(n):
        r0, r1 = rows[k], rows[(k + 1) % n]
        for j in range(minor):
            bm.faces.new((r0[j], r1[j], r1[j + 1], r0[j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def screw_head(name, radius, height, slot_width, location):
    """A slotted cheese-head screw on Blender +Z at `location` (its underside): a bevelled disc with a cross slot cut by
    a shallow groove. One object."""
    head = geometry.lathe(name, [(0.0, height), (radius * 0.75, height), (radius * 0.95, height * 0.8),
                                 (radius, height * 0.45), (radius, 0.0), (0.0, 0.0)], segments=20, closed=True)
    cut = geometry.bevelled_box(name + "Slot", (radius * 2.4, slot_width, height), 0.0, centre=(0, 0, height))
    m = head.modifiers.new("Slot", "BOOLEAN")
    m.operation = "DIFFERENCE"
    m.object = cut
    m.solver = "MANIFOLD"
    geometry.apply_modifiers(head)
    bpy.data.objects.remove(cut)
    head.data.transform(mathutils.Matrix.Translation(location))
    for p in head.data.polygons:
        p.use_smooth = False
    return head
