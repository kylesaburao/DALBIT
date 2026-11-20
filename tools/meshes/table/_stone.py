"""The grey stone serving plate (Kit.Food.Models.StonePlate: the mushroom plate's and the meat plates' slab) as one
mesh: every root box piece the caller passes (Slab, Inset, LipLong, LipShort) a bevelled box at its dumped cf, joined,
in a honed grey granite: the finish's colour mottled darker and lighter, a fine speckle of dark and pale grains, and a
faint relief of the stone's grain. Sizes and colour come from the dump's pieces; the caller names the mesh and tags it.

    stone_plate(ctx, name, pieces, seed=1)  -> object (untagged): pieces are dumped box pieces (ctx.piece / ctx.find);
                                            its UVs are laid final in 0..1 here, so tag it own_maps=True (its own
                                            texture set, out of the item atlas)
    ROUGHNESS                               the honed stone's one roughness (tag it uniform={MAP_ROUGHNESS: ROUGHNESS})
    MAPS                                    the maps it needs baked: colour and normal

Use: obj = _stone.stone_plate(ctx, ctx.mesh_name("Slab"), [ctx.piece("Slab"), ctx.piece("Inset")])
     ctx.tag(obj, "solid", maps=_stone.MAPS, uniform={MAP_ROUGHNESS: _stone.ROUGHNESS}, own_maps=True)
"""
import math

import bpy
import mathutils

from lib import frames, geometry
from lib import materials as libmat
from lib.table_ctx import MAP_COLOR, MAP_NORMAL

ROUGHNESS = 0.72  # honed granite: a soft sheen, no mirror
MAPS = [MAP_COLOR, MAP_NORMAL]
BEVEL = 0.006  # studs, every edge's rounding (a cut stone's arris, eased)
BEVEL_SEGMENTS = 2
MOTTLE_SCALE = 9.0  # per stud: the stone's cloudy mottle
MOTTLE = 0.16  # the mottle's swing in brightness, either way
GRAIN_SCALE = 260.0  # per stud: the speckle of mineral grains
DARK_GRAINS = 0.2  # the share of grain cells that are dark (a cell's random value below it)
PALE_GRAINS = 0.9  # above which a cell is a pale (quartz) grain
DARK = 0.55  # a dark grain's brightness over the finish
PALE = 1.3  # a pale grain's
RELIEF = 0.0004  # studs, the grain's relief in the normal map
UV_ANGLE = 66.0  # degrees, the smart projection's angle limit: each flat face of the slab its own island
UV_MARGIN = 0.01  # UV units between islands, so the bake's margin stays inside them


def _box(name, piece):
    s = piece["size"]
    obj = geometry.bevelled_box(name, (s[0], s[2], s[1]), BEVEL, segments=BEVEL_SEGMENTS)
    geometry.apply_modifiers(obj)
    obj.matrix_world = frames.world_matrix(piece["cf"], 1.0) @ frames.P4.inverted()
    return obj


def _material(name, rgb, seed):
    mat = libmat.make(name, {"material": "Slate", "rgb": rgb, "transparency": 0, "reflectance": 0})
    nt = mat.node_tree
    b = libmat.principled(mat)
    b.inputs["Metallic"].default_value = 0.0
    b.inputs["Roughness"].default_value = ROUGHNESS
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Location"].default_value = (seed * 3.7, seed * 1.9, seed * 5.3)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    cloud = nt.nodes.new("ShaderNodeTexNoise")
    cloud.inputs["Scale"].default_value = MOTTLE_SCALE
    cloud.inputs["Detail"].default_value = 6.0
    nt.links.new(mp.outputs["Vector"], cloud.inputs["Vector"])
    grains = nt.nodes.new("ShaderNodeTexVoronoi")
    grains.feature = "F1"
    grains.inputs["Scale"].default_value = GRAIN_SCALE
    grains.inputs["Randomness"].default_value = 1.0
    nt.links.new(mp.outputs["Vector"], grains.inputs["Vector"])
    base = libmat.linear_rgba(rgb)
    # the mottle: the finish's colour scaled darker and lighter
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.25
    ramp.color_ramp.elements[1].position = 0.75
    ramp.color_ramp.elements[0].color = tuple(c * (1 - MOTTLE) for c in base[:3]) + (1.0,)
    ramp.color_ramp.elements[1].color = tuple(min(c * (1 + MOTTLE), 1.0) for c in base[:3]) + (1.0,)
    nt.links.new(cloud.outputs["Fac"], ramp.inputs["Fac"])
    # the grains: a random value per Voronoi cell picks dark, plain or pale
    sel = nt.nodes.new("ShaderNodeValToRGB")
    sel.color_ramp.interpolation = "CONSTANT"
    els = sel.color_ramp.elements
    els[0].position, els[0].color = 0.0, (DARK,) * 3 + (1.0,)
    els[1].position, els[1].color = DARK_GRAINS, (1.0,) * 3 + (1.0,)
    pale = els.new(PALE_GRAINS)
    pale.color = (PALE,) * 3 + (1.0,)
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(grains.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Red"], sel.inputs["Fac"])
    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs["Factor"].default_value = 1.0
    nt.links.new(ramp.outputs["Color"], mul.inputs["A"])
    nt.links.new(sel.outputs["Color"], mul.inputs["B"])
    nt.links.new(mul.outputs["Result"], b.inputs["Base Color"])
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Distance"].default_value = RELIEF
    bump.inputs["Strength"].default_value = 1.0
    nt.links.new(grains.outputs["Distance"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], b.inputs["Normal"])
    return mat


def stone_plate(ctx, name, pieces, seed=1):
    """The joined, bevelled stone of the given box pieces, in the item frame, with its stone material."""
    rgb = pieces[0]["resolved"]["rgb"]
    objs = [_box("%sPart%d" % (name, i), p) for i, p in enumerate(pieces)]
    obj = geometry.join(name, objs)
    obj.data.materials.clear()
    obj.data.materials.append(_material(name + "Stone", rgb, seed))
    for p in obj.data.polygons:
        p.use_smooth = False
    obj.matrix_world = mathutils.Matrix.Identity(4)
    _lay_uv(obj)
    return obj


def _lay_uv(obj):
    """Final UVs in 0..1, the same for the same pieces in every item: a smart projection packed to the square."""
    for layer in list(obj.data.uv_layers):
        obj.data.uv_layers.remove(layer)
    obj.data.uv_layers.new(name="UVMap")
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(UV_ANGLE), island_margin=UV_MARGIN)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, margin=UV_MARGIN)
    bpy.ops.object.mode_set(mode="OBJECT")
