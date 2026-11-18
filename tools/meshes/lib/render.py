"""Turnaround sheets: an item's mesh from five views on the house black, over a row of its parts reference, as one PNG.

Views are rendered separately in EEVEE with a transparent film and composited onto the background with numpy, text
included (rendered as Blender text objects), so the sheet needs nothing outside Blender. Blender's front is +Y, and the
wearer's front (Roblox -Z) is Blender +Y, so the 'front' camera sits on +Y and sees the item's face.

Exposure: the suns ride the camera, so a steep view meets a horizontal surface far more squarely than the reference
three-quarter view does, and the 'Standard' transform clips the pale colours to white. Each view's exposure is
log2(E_ref / E_view) in stops, capped at 0 so no view brightens and 0 for any view no steeper than REF_VIEW: E is the irradiance of an upward-facing surface, the
world term plus each sun's strength times max(0, -direction.z) in that view's own aim, and E_ref is the same quantity
for REF_VIEW under the same lights. Only views steeper than the reference are pulled down.
"""
import math
import os

import bpy
import mathutils
import numpy as np

from . import ctx as ctxmod
from . import fit, frames, geometry, reference

ENGINE = "BLENDER_EEVEE"
# The house black: near-black, since the dump has no Palette. A little blue keeps metals from reading dead.
BG_RGB = (10, 10, 12)
TILE = 384  # px, a main view's side
REF_TILE = 288  # px, a parts-reference view's side
HEADER_LINE = 44  # px, one line of header text
SAMPLES = 24
PAD_FACTOR = 1.2  # ortho scale over the bounding sphere's diameter
TEXT_FRACTION = 0.7  # a text line's glyph height over its cell
TEXT_PAD = 12  # px
# (name, azimuth degrees from the front toward Blender +X, elevation degrees)
VIEWS = (("front", 0, 0), ("three-quarter", 35, 15), ("side", 90, 0), ("back", 180, 0), ("top three-quarter", 35, 50))
REF_VIEWS = (VIEWS[0], VIEWS[1])
KEY = (3.0, 50, -40)  # (strength, tilt, pan) degrees, camera relative: the soft key
FILL = (0.8, 60, 50)
RIM = (2.5, 120, 160)  # from behind, for edges
WORLD_STRENGTH = 0.6  # the grey environment metals reflect
BG_FLOAT = tuple(c / 255 for c in BG_RGB)
WHITE = (1.0, 1.0, 1.0)
CLIP_START_SHARE = 0.01  # the near clip as a share of the framed width: the camera sits at twice the width
DETAIL_SPEC = (4.0, 2.0, 40, -15)  # (strength, sun angle degrees, tilt, pan): a tight light that gives metal sharp highlights
DETAIL_LABEL_LINE = 30  # px, a detail tile's label strip
RIG = (KEY, FILL, RIM)  # (strength, tilt, pan) of every camera-parented sun in a main view
DETAIL_RIG = RIG + ((DETAIL_SPEC[0], DETAIL_SPEC[2], DETAIL_SPEC[3]),)
REF_VIEW = VIEWS[1]  # the view every other view's brightness is matched to
SUN_AXIS = mathutils.Vector((0.0, 0.0, -1.0))  # a sun shines along its local -Z
UP = mathutils.Vector((0.0, 0.0, 1.0))


def _setup_scene(res):
    sc = bpy.context.scene
    sc.render.engine = ENGINE
    sc.render.resolution_x = sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    sc.eevee.taa_render_samples = SAMPLES
    world = bpy.data.worlds.new("Studio")
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.6, 0.62, 0.66, 1.0)
    bg.inputs["Strength"].default_value = WORLD_STRENGTH
    sc.world = world
    return sc


def _camera(sc):
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.data.type = "ORTHO"
    sc.collection.objects.link(cam)
    sc.camera = cam
    for name, (strength, tilt, pan) in (("Key", KEY), ("Fill", FILL), ("Rim", RIM)):
        data = bpy.data.lights.new(name, "SUN")
        data.energy = strength
        data.angle = math.radians(25)  # soft shadows
        light = bpy.data.objects.new(name, data)
        sc.collection.objects.link(light)
        light.parent = cam
        light.rotation_euler = (math.radians(tilt), 0, math.radians(pan))
    return cam


def _view_direction(az, el):
    """The unit vector from the framed centre toward the camera."""
    a, e = math.radians(az), math.radians(el)
    return mathutils.Vector((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)))


def _aim(cam, centre, az, el, distance):
    direction = _view_direction(az, el)
    cam.location = centre + direction * distance
    cam.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()


def _up_irradiance(lights, az, el):
    """What an upward-facing surface receives in a view aimed (az, el): the world term plus each camera-parented sun's
    strength times its cosine to up. `lights` is (strength, tilt, pan) degrees, as the rig is parented."""
    cam_rot = (-_view_direction(az, el)).to_track_quat("-Z", "Y").to_matrix()
    total = WORLD_STRENGTH
    for strength, tilt, pan in lights:
        local = mathutils.Euler((math.radians(tilt), 0, math.radians(pan))).to_matrix()
        total += strength * max(0.0, -(cam_rot @ local @ SUN_AXIS).dot(UP))
    return total


def _exposure(lights, az, el):
    """Stops that bring a steeper-than-REF_VIEW view's upward-facing brightness down to REF_VIEW's; 0 otherwise."""
    if el <= REF_VIEW[2]:
        return 0.0
    ref = _up_irradiance(lights, REF_VIEW[1], REF_VIEW[2])
    return min(0.0, math.log2(ref / _up_irradiance(lights, az, el)))


def _show_only(objs):
    keep = set(objs)
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            o.hide_render = o not in keep


def _read(path):
    img = bpy.data.images.load(path)
    w, h = img.size
    arr = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(arr)
    bpy.data.images.remove(img)
    return np.flipud(arr.reshape(h, w, 4))  # top row first


def _over_bg(rgba):
    a = rgba[..., 3:4]
    return rgba[..., :3] * a + np.array(BG_FLOAT, dtype=np.float32) * (1 - a)


def _render_view(objs, cam, centre, az, el, scale, res, path, lights=RIG):
    sc = bpy.context.scene
    sc.render.resolution_x = sc.render.resolution_y = res
    cam.data.ortho_scale = scale
    _aim(cam, centre, az, el, scale * 2)
    cam.data.clip_end = scale * 8
    cam.data.clip_start = scale * CLIP_START_SHARE  # Blender's default 0.1 studs clips small close-ups
    _show_only(objs)
    sc.render.filepath = path
    sc.view_settings.exposure = _exposure(lights, az, el)
    bpy.ops.render.render(write_still=True)
    sc.view_settings.exposure = 0.0
    return _over_bg(_read(path))


def _render_text(text, width, height, tmp):
    """A line of white text on the background, width x height px."""
    sc = bpy.data.scenes.new("Text")
    sc.render.engine = ENGINE
    sc.render.resolution_x, sc.render.resolution_y = width, height
    sc.render.resolution_percentage = 100
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "Standard"
    cam = bpy.data.objects.new("TextCam", bpy.data.cameras.new("TextCam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = width  # one unit per px
    cam.location = (0, 0, 10)
    sc.collection.objects.link(cam)
    sc.camera = cam
    curve = bpy.data.curves.new("T", "FONT")
    curve.body = text
    curve.align_x = "LEFT"
    curve.align_y = "CENTER"
    obj = bpy.data.objects.new("T", curve)
    sc.collection.objects.link(obj)
    mat = bpy.data.materials.new("TextMat")
    mat.use_nodes = True
    nt = mat.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*WHITE, 1.0)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    curve.materials.append(mat)
    bpy.context.view_layer.update()
    dims = obj.dimensions
    f = min(height * TEXT_FRACTION / max(dims.y, 1e-6), (width - 2 * TEXT_PAD) / max(dims.x, 1e-6))
    obj.scale = (f, f, f)
    obj.location = (-width / 2 + TEXT_PAD, 0, 0)
    path = os.path.join(tmp, "text.png")
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True, scene=sc.name)
    arr = _read(path)
    bpy.data.scenes.remove(sc)
    a = arr[..., 3:4]
    bg = np.array(BG_FLOAT, dtype=np.float32)
    return arr[..., :3] * a + bg * (1 - a)


def _blank(w, h):
    return np.ones((h, w, 3), dtype=np.float32) * np.array(BG_FLOAT, dtype=np.float32)


def _write(arr, path):
    h, w = arr.shape[:2]
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[..., :3] = arr
    img = bpy.data.images.new("sheet", w, h, alpha=False)
    img.pixels.foreach_set(np.flipud(rgba).ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def _detail_row(ctx, mesh_set, cam, tmp, width):
    """The item's DETAILS (label, centre [x,y,z] item units, framed width item units, azimuth, elevation) as a row of
    close-up tiles, each under a label; None when the item has none."""
    details = getattr(ctx, "details", None)
    if not details:
        return None
    data = bpy.data.lights.new("Spec", "SUN")
    data.energy, data.angle = DETAIL_SPEC[0], math.radians(DETAIL_SPEC[1])
    spec = bpy.data.objects.new("Spec", data)
    bpy.context.scene.collection.objects.link(spec)
    spec.parent = cam
    spec.rotation_euler = (math.radians(DETAIL_SPEC[2]), 0, math.radians(DETAIL_SPEC[3]))
    cells = []
    for i, (label, centre, w, az, el) in enumerate(details):
        c = frames.to_blender([v * ctx.unit for v in centre])
        tile = _render_view(mesh_set, cam, c, az, el, w * ctx.unit, TILE, os.path.join(tmp, "d_%d.png" % i),
                            DETAIL_RIG)
        cells.append(np.concatenate([_render_text(label, TILE, DETAIL_LABEL_LINE, tmp), tile], axis=0))
    bpy.data.objects.remove(spec)
    blank = np.concatenate([_blank(TILE, DETAIL_LABEL_LINE), _blank(TILE, TILE)], axis=0)
    per_row = max(width // TILE, 1)
    rows = []
    for k in range(0, len(cells), per_row):
        row = cells[k:k + per_row]
        row += [blank] * (per_row - len(row))
        rows.append(np.concatenate(row, axis=1))
    return np.concatenate(rows, axis=0)


def turnaround(ctx, mesh_objs, ref_objs, path, tmp):
    """Writes the sheet to `path`. mesh_objs: the item's meshes (every kind). ref_objs: all reference objects."""
    has_liquid_mesh = any(o["kind"] == ctxmod.KIND_LIQUID for o in mesh_objs)
    # a liquid mesh is drawn in place of the reference parts Liquid
    parts_drawn = [o for o in reference.kept_as_parts(ref_objs) if not (has_liquid_mesh and o["piece_liquid"])]
    mesh_set = list(mesh_objs) + parts_drawn
    ref_set = list(ref_objs)
    sc = _setup_scene(TILE)
    cam = _camera(sc)
    lo, hi = frames.bbox_roblox(mesh_set + ref_set)
    centre = frames.to_blender((lo + hi) / 2)
    scale = max((frames.to_blender(hi) - frames.to_blender(lo)).length, 1e-6) * PAD_FACTOR
    tiles = [_render_view(mesh_set, cam, centre, az, el, scale, TILE, os.path.join(tmp, "v_%d.png" % i))
             for i, (_, az, el) in enumerate(VIEWS)]
    main = np.concatenate(tiles, axis=1)
    width = main.shape[1]
    detail = _detail_row(ctx, mesh_set, cam, tmp, width)
    if detail is not None:
        main = np.concatenate([main, detail], axis=0)
    refs = [_render_view(ref_set, cam, centre, az, el, scale, REF_TILE, os.path.join(tmp, "r_%d.png" % i))
            for i, (_, az, el) in enumerate(REF_VIEWS)]
    label_w = width - REF_TILE * len(refs)
    label = np.concatenate([_render_text("PARTS", label_w, REF_TILE // 3, tmp),
                            _render_text("today's parts version", label_w, REF_TILE // 3, tmp),
                            _blank(label_w, REF_TILE - 2 * (REF_TILE // 3))], axis=0)
    bottom = np.concatenate([label] + refs, axis=1)
    lo_m, hi_m = frames.bbox_roblox(mesh_objs)
    size = (hi_m - lo_m) / ctx.unit
    head = np.concatenate([
        _render_text("%s   %s" % (ctx.item.get("name") or ctx.id, ctx.id), width, HEADER_LINE, tmp),
        _render_text("%d triangles   mesh box %.3f x %.3f x %.3f units (1 unit = %.4g studs)" % (
            geometry.tri_count(mesh_objs), size.x, size.y, size.z, ctx.unit), width, HEADER_LINE, tmp)], axis=0)
    _write(np.concatenate([head, main, bottom], axis=0), path)
    return path
