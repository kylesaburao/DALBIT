"""Renders of a table item for the judge (tools/meshes/README.md "Table items"): a turnaround per stage, one stage strip
(every stage side by side at three-quarter view over the parts reference at the same stage), a tint strip for meat
(each side at every FoodTone stage), and fit.txt per stage. The same strips are drawn from the exported FBX files and
baked maps (baked mode), so the judge sees the real textures and the manifest's placements.

The sheets reuse lib/render.py's scene, camera, view and text helpers.
"""
import os

import bpy
import mathutils
import numpy as np

from . import frames, materials, reference, render
from . import table_ctx as tc

STRIP_VIEW = render.VIEWS[1]  # three-quarter
LABEL_LINE = 36  # px, a strip column's label
SIDE_VIEWS = {1: ("side 1 (down)", 35, -55), 2: ("side 2 (up)", 35, 55)}  # (label, azimuth, elevation)
BOTH_SIDES = (0, "both sides")  # (side key: neither alone, label); drawn from the side 2 view, first in the strip
TURNAROUND = "turnaround_%s.png"
STRIP = "stages.png"
TINT = "tint.png"
BAKED_STRIP = "baked_stages.png"
BAKED_TINT = "baked_tint.png"
FIT = "fit.txt"
TINT_NODE = "TableTint"
ALPHA_NODE = "TableAlpha"


# ---------------------------------------------------------------- scene sets

def fill_fraction(ctx, stage):
    """How full the item's Liquid is at a stage: its size X there over its full height, 0 when the stage omits it."""
    if ctx.liquid_piece() is None:
        return 1.0
    p = next((p for p in ctx.pieces(stage) if p["liquid"]), None)
    return 0.0 if p is None else min(p["size"][0] / ctx.liquid_frame()[1], 1.0)


def fill_matrix(cf, full_h, fraction, rider):
    """FoodDrinks.setFill's move as a Roblox 4x4 applied to a mesh placed at cf (its frame's +X the height): the liquid
    keeps its bottom and takes fraction of its height; a rider drops by the height lost."""
    x = mathutils.Vector((1, 0, 0))
    h = full_h * fraction
    if rider:
        local = mathutils.Matrix.Translation(-(full_h - h) * x)
    else:
        local = mathutils.Matrix.Translation(-(full_h - h) / 2 * x) @ mathutils.Matrix.Diagonal((fraction, 1, 1, 1))
    return cf @ local @ cf.inverted()


def _filled(o, ctx, stage, sets_name):
    """A duplicate of a liquid or rider object moved and scaled as setFill would at the stage, or the object itself
    when the stage is full; None when the stage is empty (setFill hides both)."""
    f = fill_fraction(ctx, stage)
    if f >= 1.0:
        return o
    if f <= 0.0:
        return None
    rot = ctx.liquid_frame()[0].to_3x3()
    liquid = next(x for x in sets_name if x["role"] == tc.ROLE_LIQUID)
    lo, hi = _frame_box(liquid, rot)
    cf = rot.to_4x4()
    cf.translation = rot @ mathutils.Vector([(a + b) / 2 for a, b in zip(lo, hi)])
    dup = o.copy()
    dup.name = "%s_%s" % (o.name, stage)
    bpy.context.scene.collection.objects.link(dup)
    m = fill_matrix(cf, hi[0] - lo[0], f, o["role"] == tc.ROLE_RIDER)
    dup.matrix_world = frames.P4 @ m @ frames.P4.inverted() @ o.matrix_world
    for k in ("role", "model"):
        dup[k] = o[k]
    return dup


def stage_sets(ctx, objs):
    """{stage: [objects]}: each tagged object in its stages, plus a linked duplicate per ctx.copy placement; a liquid
    and its riders are shown at each stage's fill as FoodDrinks.setFill would."""
    sets = {s: [] for s in ctx.stages}
    for o in objs:
        for s in o["stages"]:
            sets[s].append(o)
        for i, pl in enumerate(o["placements"]):
            dup = o.copy()
            dup.name = "%s_copy%d" % (o.name, i + 1)
            bpy.context.scene.collection.objects.link(dup)
            dup.matrix_world = frames.P4 @ mathutils.Matrix(pl["matrix"]) @ frames.P4.inverted() @ o.matrix_world
            for k in ("role", "side"):
                if k in o:
                    dup[k] = o[k]
            dup["model"] = pl["model"]
            for s in pl["stages"]:
                sets[s].append(dup)
    liquids = [o for o in objs if o["role"] == tc.ROLE_LIQUID]
    for s in ctx.stages:
        if liquids:
            out = []
            for o in sets[s]:
                f = _filled(o, ctx, s, liquids) if o["role"] in tc.LIQUID_FRAME_ROLES else o
                if f is not None:
                    out.append(f)
            sets[s] = out
    for o in [x for v in sets.values() for x in v]:
        o["kind"] = "liquid" if o["role"] == tc.ROLE_LIQUID else "textured"  # lib/render.py reads kind
    return sets


def stage_refs(ctx):
    """{stage: [reference objects]}: the parts version at each stage. Kept, shown parts (ctx.keep_part) are marked
    so the mesh rows draw them too."""
    shown = {(k["name"], tuple(k["path"])) for k in ctx.keep if k["show"]}
    refs = {}
    for s in ctx.stages:
        coll = bpy.data.collections.new("Reference_" + s)
        bpy.context.scene.collection.children.link(coll)
        out = []
        for i, p in enumerate(ctx.pieces(s)):
            o = reference.piece_object(ctx, p, i)
            o.name = "Ref_%s_%s_%d" % (s, p["name"], i)
            o["piece_stand"] = (p["name"], tuple(p.get("path") or ())) in shown
            o["piece_liquid"] = False
            coll.objects.link(o)
            out.append(o)
        refs[s] = out
    return refs


def kept(refs):
    return [o for o in refs if o["piece_stand"]]


def _clear_rig():
    for o in [o for o in bpy.context.scene.objects if o.type in ("CAMERA", "LIGHT")]:
        bpy.data.objects.remove(o)


# ---------------------------------------------------------------- fit

def fit_text(ctx, sets, refs):
    lines = ["fit %s (studs, item frame)" % ctx.id,
             "stage   axis  parts lo..hi (size)            mesh lo..hi (size)             size diff   centre diff"]
    for s in ctx.stages:
        mesh = sets[s] + kept(refs[s])
        if not mesh or not refs[s]:
            lines.append("%-7s (%s)" % (s, "no meshes" if not mesh else "no parts"))
            continue
        m_lo, m_hi = frames.bbox_roblox(mesh)
        r_lo, r_hi = frames.bbox_roblox(refs[s])
        for i, a in enumerate("xyz"):
            rs, ms = r_hi[i] - r_lo[i], m_hi[i] - m_lo[i]
            lines.append("%-7s %s     %8.4f..%8.4f (%7.4f)   %8.4f..%8.4f (%7.4f)   %+8.4f    %+8.4f" % (
                s, a, r_lo[i], r_hi[i], rs, m_lo[i], m_hi[i], ms, ms - rs, (m_hi[i] + m_lo[i] - r_hi[i] - r_lo[i]) / 2))
    liquid = [o for v in sets.values() for o in v if o["role"] == tc.ROLE_LIQUID]
    if liquid:
        cf, full_h = ctx.liquid_frame()
        rot = cf.to_3x3()
        lo, hi = _frame_box(liquid[0], rot)
        lines.append("liquid: mesh height along the Liquid's X %.4f (spec FullH %.4f, diff %+.4f); mesh bottom %.4f, "
                     "spec bottom %.4f" % (hi[0] - lo[0], full_h, hi[0] - lo[0] - full_h, lo[0],
                                           (rot.transposed() @ cf.translation)[0] - full_h / 2))
    return "\n".join(lines)


def _frame_box(obj, rot):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    mesh = ev.to_mesh()
    pts = [rot.transposed() @ frames.to_roblox(ev.matrix_world @ v.co) for v in mesh.vertices]
    ev.to_mesh_clear()
    return [min(p[i] for p in pts) for i in range(3)], [max(p[i] for p in pts) for i in range(3)]


# ---------------------------------------------------------------- sheets

class _StageView:
    """What lib/render.turnaround reads from a ctx, for one stage."""

    def __init__(self, ctx, stage):
        self.id = ctx.id
        self.item = {"name": "stage %s" % stage}
        self.unit = 1.0
        self.details = getattr(ctx, "details", ())


def turnarounds(ctx, sets, refs, directory, tmp):
    paths = []
    for s in ctx.stages:
        if not sets[s] and not kept(refs[s]):
            continue
        path = os.path.join(directory, TURNAROUND % s)
        mesh = sets[s] or kept(refs[s])
        render.turnaround(_StageView(ctx, s), mesh, refs[s], path, tmp)
        _clear_rig()
        paths.append(path)
    return paths


def _bounds(groups):
    objs = [o for g in groups for o in g]
    lo, hi = frames.bbox_roblox(objs)
    centre = frames.to_blender((lo + hi) / 2)
    scale = max((frames.to_blender(hi) - frames.to_blender(lo)).length, 1e-6) * render.PAD_FACTOR
    return centre, scale


def _value(v):
    return "%.3g" % v if isinstance(v, (int, float)) else ""


def strip(ctx, sets, refs, path, tmp, title):
    """Every stage at three-quarter view: the meshes over the parts reference, one column per stage."""
    stages = [s for s in ctx.stages if sets[s] or refs[s]]
    sc = render._setup_scene(render.TILE)
    cam = render._camera(sc)
    centre, scale = _bounds([sets[s] + kept(refs[s]) for s in stages] + [refs[s] for s in stages])
    _, az, el = STRIP_VIEW
    cols = []
    for i, s in enumerate(stages):
        label = render._render_text("%s  %s" % (s, _value(ctx.stage(s).get("value"))), render.TILE, LABEL_LINE, tmp)
        mesh = sets[s] + kept(refs[s])
        top = (render._render_view(mesh, cam, centre, az, el, scale, render.TILE, os.path.join(tmp, "s_%d.png" % i))
               if mesh else render._blank(render.TILE, render.TILE))
        bottom = render._render_view(refs[s], cam, centre, az, el, scale, render.TILE, os.path.join(tmp, "p_%d.png" % i))
        cols.append(np.concatenate([label, top, bottom], axis=0))
    body = np.concatenate(cols, axis=1)
    width = body.shape[1]
    head = np.concatenate([render._render_text(title, width, render.HEADER_LINE, tmp),
                           render._render_text("top row MESH, bottom row PARTS (today's version), same stage",
                                               width, render.HEADER_LINE, tmp)], axis=0)
    render._write(np.concatenate([head, body], axis=0), path)
    _clear_rig()
    return path


# ---------------------------------------------------------------- the cooking tint (FoodTone.part's maths, for renders)

def _lerp(a, b, t):
    return [x + (y - x) * t for x, y in zip(a, b)]


def tone_looks(tones, cls, side_stage):
    """{(role): (rgb 0-255, opacity)} for one side at a FoodTone stage index (fraction 0), following FoodTone.part:
    tone the stage colour; fat lerp(Fat, tone, pull); sear lerp(tone, Sear, Mix), opacity by its From..To ramp."""
    stages = tones["stages"]
    tone = tones["classes"][cls][stages[side_stage]]["rgb"]
    cooked = min(side_stage / max(len(stages) - 1, 1), 1)
    pull = tones["MarbleMix"] + (tones["FatPull"] - tones["MarbleMix"]) * cooked
    sear = tones["Sear"]
    shown = max(0.0, min(1.0, (side_stage - sear["From"]) / (sear["To"] - sear["From"])))
    return {tc.ROLE_TONE: (tone, 1.0), tc.ROLE_FAT: (_lerp(tones["Fat"]["rgb"], tone, pull), 1.0),
            tc.ROLE_SEAR: (_lerp(tone, sear["rgb"], sear["Mix"]), shown)}


def _tintable(obj):
    """Gives the object's mesh its own material copies with a multiply node on Base Color and Alpha (once)."""
    for i, mat in enumerate(list(obj.data.materials)):
        if TINT_NODE in mat.node_tree.nodes:
            continue
        m = mat.copy()
        obj.data.materials[i] = m
        nt = m.node_tree
        b = materials.principled(m)
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.name = TINT_NODE
        mix.inputs["Factor"].default_value = 1.0
        src = b.inputs["Base Color"]
        if src.is_linked:
            nt.links.new(src.links[0].from_socket, mix.inputs["A"])
        else:
            mix.inputs["A"].default_value = src.default_value
        nt.links.new(mix.outputs["Result"], src)
        mul = nt.nodes.new("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        mul.name = ALPHA_NODE
        a = b.inputs["Alpha"]
        if a.is_linked:
            nt.links.new(a.links[0].from_socket, mul.inputs[0])
        else:
            mul.inputs[0].default_value = a.default_value
        nt.links.new(mul.outputs["Value"], a)
        m.surface_render_method = "BLENDED"


def _set_tint(obj, rgb, opacity):
    for m in obj.data.materials:
        m.node_tree.nodes[TINT_NODE].inputs["B"].default_value = materials.linear_rgba(rgb)
        m.node_tree.nodes[ALPHA_NODE].inputs[1].default_value = opacity


def tint_raw(ctx, objs):
    """Tints every tone, fat and sear mesh as the game shows it raw (sear invisible), so turnarounds and strips show
    the meat's look, not its neutral map. Nothing when the dump has no tones or the item no class."""
    tones, cls = ctx.tones(), ctx.meat_class()
    if not tones or not cls:
        return
    looks = tone_looks(tones, cls, 0)
    for o in objs:
        if o.get("role") in tc.SIDED_ROLES:
            _tintable(o)
            _set_tint(o, *looks[o["role"]])


def tint_strip(ctx, objs, path, tmp, title):
    """Rows: both sides at the column's stage (as the game shows), then side 1 (from below) and side 2 (from above);
    columns: FoodTone's stages. In a side row the side shown takes the column's stage, the other stays raw. None when the item has no tinted meshes or the dump no tones."""
    tinted = [o for o in objs if o.get("role") in tc.SIDED_ROLES]
    meat = {o.get("model", "") for o in tinted}
    objs = [o for o in objs if o.get("model", "") in meat]  # the meat only: a plate would hide side 1
    tones, cls = ctx.tones(), ctx.meat_class()
    if not tinted or not tones or not cls:
        return None
    for o in tinted:
        _tintable(o)
    sc = render._setup_scene(render.TILE)
    cam = render._camera(sc)
    centre, scale = _bounds([objs])
    rows = []
    both_key, both_label = BOTH_SIDES
    views = [(both_key, both_label, *SIDE_VIEWS[2][1:])] + [(k, *v) for k, v in SIDE_VIEWS.items()]
    for side, label, az, el in views:
        cells = []
        for i, st in enumerate(tones["stages"]):
            for o in tinted:
                looks = tone_looks(tones, cls, i if side == both_key or o["side"] == side else 0)
                _set_tint(o, *looks[o["role"]])
            tile = render._render_view(objs, cam, centre, az, el, scale, render.TILE,
                                       os.path.join(tmp, "t_%d_%d.png" % (side, i)))
            cells.append(np.concatenate([render._render_text("%s  %s" % (label, st), render.TILE, LABEL_LINE, tmp),
                                         tile], axis=0))
        rows.append(np.concatenate(cells, axis=1))
    body = np.concatenate(rows, axis=0)
    head = render._render_text(title, body.shape[1], render.HEADER_LINE, tmp)
    render._write(np.concatenate([head, body], axis=0), path)
    _clear_rig()
    return path


# ---------------------------------------------------------------- baked mode: the exported files

def _image(path):
    return bpy.data.images.load(path, check_existing=True)


def baked_material(name, mesh, directory):
    """A material from the exported maps (colour with alpha, normal, roughness, metalness or their swatch value), or
    from the mesh's finish when it has no maps (a liquid or glow). Back faces are culled, as Roblox draws a MeshPart
    (DoubleSided off), so a see-through body's far inner wall doesn't wash over what is inside it."""
    mat = _baked_material(name, mesh, directory)
    mat.use_backface_culling = True
    return mat


def _baked_material(name, mesh, directory):
    if not mesh["maps"]:
        return materials.make(name, mesh["look"]) if mesh.get("look") else bpy.data.materials.new(name)
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    b = materials.principled(mat)
    for kind, mp in mesh["maps"].items():
        if mp["shared"]:
            b.inputs["Roughness" if kind == tc.MAP_ROUGHNESS else "Metallic"].default_value = mp["value"]
            continue
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = _image(os.path.join(directory, mp["file"]))
        if kind == tc.MAP_COLOR:
            nt.links.new(tex.outputs["Color"], b.inputs["Base Color"])
            if mesh.get("alpha"):
                nt.links.new(tex.outputs["Alpha"], b.inputs["Alpha"])
                mat.surface_render_method = "BLENDED"
        else:
            tex.image.colorspace_settings.name = "Non-Color"
            if kind == tc.MAP_NORMAL:
                nm = nt.nodes.new("ShaderNodeNormalMap")
                nt.links.new(tex.outputs["Color"], nm.inputs["Color"])
                nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
            else:
                nt.links.new(tex.outputs["Color"], b.inputs["Roughness" if kind == tc.MAP_ROUGHNESS else "Metallic"])
    fin = mesh.get("look")
    if fin and fin.get("transparency", 0) > 0:
        b.inputs["Alpha"].default_value = 1 - fin["transparency"]
        mat.surface_render_method = "BLENDED"
    return mat


def baked_sets(ctx, manifest, directory):
    """{stage: [objects]} from the item's exported FBX files and maps, each instance placed by its manifest cf."""
    from . import export
    templates = {}
    for m in manifest["meshes"]:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.fbx(filepath=os.path.join(directory, m["file"]), axis_forward=export.FBX_AXIS_FORWARD,
                                 axis_up=export.FBX_AXIS_UP, global_scale=export.FBX_SCALE)
        new = [o for o in bpy.data.objects if o not in before]
        obj = next(o for o in new if o.type == "MESH")
        for o in new:
            if o is not obj:
                bpy.data.objects.remove(o)
        geometry_reset(obj)
        obj.data.materials.clear()
        obj.data.materials.append(baked_material("Baked_" + m["name"], m, directory))
        obj["role"] = m["role"]
        if "side" in m:
            obj["side"] = m["side"]
        obj.hide_render = True
        templates[m["name"]] = obj
    sets = {}
    for st in manifest["stages"]:
        out = []
        frac = fill_fraction(ctx, st["name"])
        full_h = next((m["size"][0] for m in manifest["meshes"] if m["role"] == tc.ROLE_LIQUID), None)
        for inst in st["show"]:
            t = templates[inst["mesh"]]
            cf = frames.cf_matrix(inst["cf"])
            if t["role"] in tc.LIQUID_FRAME_ROLES and full_h is not None:
                if frac <= 0.0:
                    continue  # setFill hides the liquid and its riders when empty
                cf = fill_matrix(cf, full_h, frac, t["role"] == tc.ROLE_RIDER) @ cf
            o = t.copy()
            bpy.context.scene.collection.objects.link(o)
            o.hide_render = False
            o.matrix_world = frames.P4 @ cf @ frames.P4.inverted()
            o["kind"] = "liquid" if t["role"] == tc.ROLE_LIQUID else "textured"
            o["model"] = inst.get("model", "")
            out.append(o)
        sets[st["name"]] = out
    return sets


def geometry_reset(obj):
    """The imported object's transform folded into its vertices, so a copy's matrix_world is its whole placement."""
    obj.data.transform(obj.matrix_world)
    obj.matrix_world = mathutils.Matrix.Identity(4)


def first_tinted_stage(sets):
    for s, objs in sets.items():
        if any(o.get("role") in tc.SIDED_ROLES for o in objs):
            return s
    return None
