"""Bakes a textured mesh object's maps to PNGs with Cycles on the CPU: one atlas per mesh.

Only the maps the item asks for (obj["maps"], default colour only) are baked. UVs the item provides are kept; otherwise
the mesh is smart-unwrapped. The normal map comes from the high-detail object ctx.high registered, else from the
mesh's own bump. Colour and metalness are baked by routing the Principled input through an emission shader (Cycles' diffuse pass of a
metal is black, and it has no metalness pass), restored after.
"""
import math
import os

import bpy

from . import ctx as ctxmod

SAMPLES = 8
MARGIN_PX = 4
ISLAND_MARGIN = 0.02
SMART_ANGLE_DEG = 66.0
CAGE_EXTRUSION = 0.02  # studs, how far the high object is searched from the low one
SUFFIX = {ctxmod.MAP_COLOR: "Color", ctxmod.MAP_NORMAL: "Normal", ctxmod.MAP_ROUGHNESS: "Roughness",
          ctxmod.MAP_METALNESS: "Metalness"}
# Maps baked by emitting a Principled input: colour (diffuse is black for a metal) and metalness (no Cycles pass)
EMIT_INPUT = {ctxmod.MAP_COLOR: "Base Color", ctxmod.MAP_METALNESS: "Metallic"}
NON_COLOR = "Non-Color"
UV_NAME = "UVMap"
SWATCH_PX = 4  # side of a uniform-value swatch PNG
SWATCH_PERCENT = 100  # a swatch's value is quantised to whole percent
SWATCH_DIR = "swatches"  # under the out dir, shared by every item exported there


def map_name(mesh_name, map_kind):
    """The upload name of a map: the mesh's name plus its kind (GoldMoonCupColor)."""
    return mesh_name + SUFFIX[map_kind]


def swatch_name(map_kind, value):
    """The upload name of the shared swatch for a uniform roughness or metalness: kind plus whole percent
    (SwatchMetalness100, SwatchRoughness030). Equal values share one upload across meshes and batches."""
    return "Swatch%s%03d" % (SUFFIX[map_kind], round(value * SWATCH_PERCENT))


def write_swatch(map_kind, value, directory):
    """Writes the swatch PNG (a small grey square, grey level = the quantised value, no colour transform); returns
    (upload name, path). Roblox resamples a map over the whole UV, so a tiny uniform image is exact: the mesh gets
    that one value everywhere, with no bake and one shared upload."""
    name = swatch_name(map_kind, value)
    level = round(value * SWATCH_PERCENT) / SWATCH_PERCENT
    img = bpy.data.images.new(name, SWATCH_PX, SWATCH_PX, alpha=False)
    img.colorspace_settings.name = NON_COLOR
    img.pixels = [level, level, level, 1.0] * (SWATCH_PX * SWATCH_PX)
    os.makedirs(directory, exist_ok=True)
    path = os.path.join(directory, name + ".png")
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    return name, path


def ensure_uv(obj):
    if obj.data.uv_layers:
        return
    obj.data.uv_layers.new(name=UV_NAME)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(SMART_ANGLE_DEG), island_margin=ISLAND_MARGIN)
    bpy.ops.object.mode_set(mode="OBJECT")


def _target_nodes(obj, image):
    """An image node in each of the object's materials, active, as the bake target. Returns the nodes."""
    made = []
    for i, mat in enumerate(obj.data.materials):
        assert mat is not None, "%s: material slot %d is empty, so its faces would bake black" % (obj.name, i)
        nodes = mat.node_tree.nodes
        n = nodes.new("ShaderNodeTexImage")
        n.image = image
        nodes.active = n
        for other in nodes:
            other.select = other == n
        made.append((mat, n))
    return made


def _drop(nodes):
    for mat, n in nodes:
        mat.node_tree.nodes.remove(n)


def _emit_input(obj, input_name):
    """Routes each Principled's named input (Base Color, Metallic) into an Emission shader on the output; returns what
    to undo. Colour is baked this way too: Cycles' diffuse pass of a metal is black, the albedo is what the game wants."""
    undo = []
    for mat in obj.data.materials:
        nt = mat.node_tree
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        old = out.inputs["Surface"].links[0].from_socket
        em = nt.nodes.new("ShaderNodeEmission")
        src = bsdf.inputs[input_name]
        if src.is_linked:
            nt.links.new(src.links[0].from_socket, em.inputs["Color"])
        elif input_name == "Base Color":
            em.inputs["Color"].default_value = src.default_value
        else:
            v = src.default_value
            em.inputs["Color"].default_value = (v, v, v, 1.0)
        nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
        undo.append((nt, out, old, em))
    return undo


def _restore(undo):
    for nt, out, old, em in undo:
        nt.links.new(old, out.inputs["Surface"])
        nt.nodes.remove(em)


def _bake_one(obj, kind, size, directory, high=None):
    name = map_name(obj.get("map_prefix", obj.name), kind)  # a mesh shared by several items names each item's maps by its map_prefix
    img = bpy.data.images.new(name, size, size, alpha=False)
    img.colorspace_settings.name = "sRGB" if kind == ctxmod.MAP_COLOR else NON_COLOR
    nodes = _target_nodes(obj, img)
    undo = _emit_input(obj, EMIT_INPUT[kind]) if kind in EMIT_INPUT else []
    bake = bpy.context.scene.render.bake
    bake.margin = MARGIN_PX
    bake.use_selected_to_active = False
    kwargs = {}
    if kind in EMIT_INPUT:
        btype = "EMIT"
    elif kind == ctxmod.MAP_NORMAL:
        btype = "NORMAL"
        if high is not None:
            bake.use_selected_to_active = True
            bake.cage_extrusion = CAGE_EXTRUSION
    else:
        btype = "ROUGHNESS"
    bpy.ops.object.select_all(action="DESELECT")
    if high is not None and kind == ctxmod.MAP_NORMAL:
        high.hide_viewport = False
        high.hide_render = False
        high.select_set(True)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.bake(type=btype, **kwargs)
    if high is not None and kind == ctxmod.MAP_NORMAL:
        high.hide_viewport = True
        high.hide_render = True
    _restore(undo)
    _drop(nodes)
    path = os.path.join(directory, name + ".png")
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    return path


def bake_object(ctx, obj, size, directory):
    """Bakes the maps obj asks for; returns {map kind: png path}."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = SAMPLES
    sc.cycles.use_denoising = False
    ensure_uv(obj)
    return {k: _bake_one(obj, k, size, directory, ctx.highs.get(obj.name)) for k in obj["maps"]}
