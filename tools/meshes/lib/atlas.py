"""A table item's texture set: every textured mesh of every stage UV-packed into one atlas per item (one image per map
kind), so each extra stage costs one FBX and no new images. A mesh tagged own_maps gets its own set instead (a vessel
shared by several items: one set for all of them).

Each mesh is baked on its own into a scratch image (Cycles CPU, lib/bake.py's emit routing for colour and metalness),
with a coverage mask, and the results are composited with numpy: margins first, then every island's own pixels, so no
mesh's margin overwrites another's island. A mesh tagged alpha bakes its material's Alpha input into the colour map's
alpha channel (an overlay: SurfaceAppearance AlphaMode Transparency at run time); the rest of the atlas is opaque.
The NORMAL and ROUGHNESS bakes run with every Principled Alpha forced to 1 (_opaque): a transparent mix contributes
a null normal and no roughness, so a glass or overlay material would bake flat grey. The value and link are restored
in a finally. Colour, metalness, mask and alpha bakes read the material as it stands.
"""
import contextlib
import os

import bpy
import numpy as np

from . import bake
from . import table_ctx as tc

PACK_MARGIN = 0.008  # UV units between packed islands: wider than twice the bake margin at 1024 px
MASK_LEVEL = 0.5  # a mask pixel at or above this is covered
ALPHA_INPUT = "Alpha"
WHITE = (1.0, 1.0, 1.0, 1.0)


def atlas_objects(objs):
    return [o for o in objs if o["role"] in tc.TEXTURED_ROLES and not o["own_maps"]]


def own_objects(objs):
    return [o for o in objs if o["role"] in tc.TEXTURED_ROLES and o["own_maps"]]


def _edit_uv(objs, fn):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    fn()
    bpy.ops.object.mode_set(mode="OBJECT")


def pack(ctx, objs):
    """Gives every atlas mesh UVs (its own, else smart UV) and packs them all into one 0..1 square, island scale
    evened out by surface area. With ATLAS_UV "item" the module's UVs are the final layout and are kept as made."""
    for o in objs:
        if ctx.atlas_uv == tc.ATLAS_ITEM:
            assert o.data.uv_layers, "%s: ATLAS_UV is item but the mesh has no UVs" % o.name
        else:
            bake.ensure_uv(o)
    if ctx.atlas_uv == tc.ATLAS_PACK and objs:
        def run():
            bpy.ops.uv.average_islands_scale()
            bpy.ops.uv.pack_islands(rotate=True, margin=PACK_MARGIN)
        _edit_uv(objs, run)


def _pixels(img):
    w, h = img.size
    arr = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(arr)
    return arr.reshape(h, w, 4)


def _emit_constant(obj, rgba):
    """Every material of obj emits one colour (the coverage mask); returns what to undo."""
    undo = []
    for mat in obj.data.materials:
        nt = mat.node_tree
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        old = out.inputs["Surface"].links[0].from_socket
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = rgba
        nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
        undo.append((nt, out, old, em))
    return undo


@contextlib.contextmanager
def _opaque(obj):
    """Forces every Principled Alpha input of obj's materials to 1 (unlinking any link into it) for the with block,
    then restores the original value and link exactly, even if the bake raises."""
    saved = []
    for mat in obj.data.materials:
        nt = mat.node_tree
        for node in nt.nodes:
            if node.type != "BSDF_PRINCIPLED":
                continue
            sock = node.inputs[ALPHA_INPUT]
            src = sock.links[0].from_socket if sock.is_linked else None
            saved.append((nt, sock, sock.default_value, src))
    try:
        for nt, sock, _value, src in saved:
            if src is not None:
                nt.links.remove(sock.links[0])
            sock.default_value = 1.0
        yield
    finally:
        for nt, sock, value, src in saved:
            sock.default_value = value
            if src is not None and not sock.is_linked:
                nt.links.new(src, sock)


def _bake_into(obj, kind, size, high=None, margin=bake.MARGIN_PX, emit=None):
    """Bakes one map kind (or, with emit, a mask or alpha routing) of one object into a new scratch image; returns
    its pixels (rows bottom first, RGBA floats)."""
    img = bpy.data.images.new("Scratch", size, size, alpha=True)
    img.colorspace_settings.name = "sRGB" if kind == tc.MAP_COLOR and emit is None else bake.NON_COLOR
    nodes = bake._target_nodes(obj, img)
    if emit == "mask":
        undo = _emit_constant(obj, WHITE)
    elif emit == "alpha":
        undo = bake._emit_input(obj, ALPHA_INPUT)
    elif kind in bake.EMIT_INPUT:
        undo = bake._emit_input(obj, bake.EMIT_INPUT[kind])
    else:
        undo = []
    b = bpy.context.scene.render.bake
    b.margin = margin
    b.use_clear = True
    b.use_selected_to_active = False
    normal_high = high is not None and kind == tc.MAP_NORMAL and emit is None
    if emit is not None or kind in bake.EMIT_INPUT:
        btype = "EMIT"
    elif kind == tc.MAP_NORMAL:
        btype = "NORMAL"
        if normal_high:
            b.use_selected_to_active = True
            b.cage_extrusion = bake.CAGE_EXTRUSION
    else:
        btype = "ROUGHNESS"
    bpy.ops.object.select_all(action="DESELECT")
    if normal_high:
        high.hide_viewport = False
        high.hide_render = False
        high.select_set(True)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    if emit is None and btype != "EMIT":
        with _opaque(obj):
            bpy.ops.object.bake(type=btype)
    else:
        bpy.ops.object.bake(type=btype)
    if normal_high:
        high.hide_viewport = True
        high.hide_render = True
    bake._restore(undo)
    bake._drop(nodes)
    px = _pixels(img)
    bpy.data.images.remove(img)
    return px


def _dilate(mask, steps):
    out = mask.copy()
    for _ in range(steps):
        grown = out.copy()
        grown[1:, :] |= out[:-1, :]
        grown[:-1, :] |= out[1:, :]
        grown[:, 1:] |= out[:, :-1]
        grown[:, :-1] |= out[:, 1:]
        out = grown
    return out


def _save(px, name, kind, directory, alpha):
    h, w = px.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=alpha)
    img.colorspace_settings.name = "sRGB" if kind == tc.MAP_COLOR else bake.NON_COLOR
    if not alpha:
        px = px.copy()
        px[..., 3] = 1.0
    img.pixels.foreach_set(px.ravel())
    path = os.path.join(directory, name + ".png")
    img.filepath_raw = path
    img.file_format = "PNG"
    img.alpha_mode = "STRAIGHT"
    img.save()
    bpy.data.images.remove(img)
    return path


def bake_set(ctx, objs, base_name, size, directory):
    """Bakes the maps the objects ask for (the union of their `maps`) into one image per kind named
    base_name + Color/Normal/Roughness/Metalness; returns {kind: png path}. The colour map carries alpha when any
    object is tagged alpha (opaque everywhere else)."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = bake.SAMPLES
    sc.cycles.use_denoising = False
    kinds = [k for k in tc.MAPS if any(k in o["maps"] for o in objs)]
    alpha = any(o["alpha"] for o in objs)
    cores, rims = [], []
    for o in objs:
        core = _bake_into(o, tc.MAP_COLOR, size, margin=0, emit="mask")[..., 0] >= MASK_LEVEL
        cores.append(core)
        rims.append(_dilate(core, bake.MARGIN_PX))
    paths = {}
    for kind in kinds:
        out = np.zeros((size, size, 4), dtype=np.float32)
        out[..., 3] = 1.0
        layers = []
        for o in objs:
            px = _bake_into(o, kind, size, ctx.highs.get(o.name))
            if kind == tc.MAP_COLOR:
                px[..., 3] = _bake_into(o, kind, size, emit="alpha")[..., 0] if o["alpha"] else 1.0
            layers.append(px)
        for masks in (rims, cores):  # margins first, then each island's own pixels on top
            for m, px in zip(masks, layers):
                out[m] = px[m]
        name = bake.map_name(base_name, kind)
        paths[kind] = _save(out, name, kind, directory, alpha and kind == tc.MAP_COLOR)
    return paths
