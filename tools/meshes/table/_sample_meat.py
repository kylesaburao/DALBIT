"""Throwaway proof item (not a real item): a stone plate with two raw meat pieces from the hand fixture (sample_meat),
proving the meat paths: per side a tone mesh and a fat mesh (an exact partition of the side), a sear overlay per side
(alpha-cut marks), the untinted cut face, and one piece's meshes placed twice (Piece1 and, by ctx.copy, Piece2), each
in its nested model and its own stages."""
from lib.table_ctx import MAP_COLOR, MAP_ROUGHNESS, ROLE_FAT, ROLE_SEAR, ROLE_SOLID, ROLE_TONE, roblox_matrix
from lib import geometry
from table import _kit as kit

ITEM_ID = "sample_meat"
NAME = "SampleMeatPlate"
ATLAS_UV = "item"  # proves the module-made atlas path: kit.atlas_grid lays the final UVs
FAT_SHARE = 0.2  # the fat strip's share of the piece's length, on +x
SEAR_LIFT = 0.0015  # studs, how far a sear overlay sits off its side
MEAT_ROUGHNESS = 0.6
STONE_ROUGHNESS = 0.8


def _box(name, lo, hi):
    """A box between two Roblox item-frame corners (studs), in Blender axes."""
    size = (hi[0] - lo[0], hi[2] - lo[2], hi[1] - lo[1])
    centre = ((hi[0] + lo[0]) / 2, -(hi[2] + lo[2]) / 2, (hi[1] + lo[1]) / 2)
    return geometry.bevelled_box(name, size, 0.0, centre=centre)


def _neutral(ctx, finish):
    """The finish's material lightened to white with a grain, so the live tint gives the colour."""
    mat = ctx.material(finish).copy()
    nt = mat.node_tree
    n = nt.nodes.new("ShaderNodeTexWave")
    n.inputs["Scale"].default_value = 40.0
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (0.82, 0.82, 0.82, 1)
    ramp.color_ramp.elements[1].color = (1, 1, 1, 1)
    nt.links.new(n.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])
    return mat


def _sear(ctx, name, y):
    lo, hi = _span(ctx)
    obj = _box(name, (lo[0], y, lo[2]), (hi[0], y + 0.0005, hi[2]))
    mat = ctx.material("Food.Models.Finish.BeefRaw").copy()
    nt = mat.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (1, 1, 1, 1)
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.inputs["Scale"].default_value = 3.0
    wave.inputs["Distortion"].default_value = 2.0
    nt.links.new(wave.outputs["Fac"], b.inputs["Alpha"])
    mat.surface_render_method = "BLENDED"
    obj.data.materials.append(mat)
    return obj


def _span(ctx):
    bottom, top = ctx.piece("BottomCrust", path=["Piece1"]), ctx.piece("TopCrust", path=["Piece1"])
    p, s = bottom["cf"]["pos"], bottom["size"]
    lo = (p[0] - s[0] / 2, p[1] - s[1] / 2, p[2] - s[2] / 2)
    hi = (p[0] + s[0] / 2, top["cf"]["pos"][1] + top["size"][1] / 2, p[2] + s[2] / 2)
    return lo, hi


def build(ctx):
    slab_p = ctx.piece("Slab")
    s = slab_p["size"]
    slab = geometry.bevelled_box(NAME + "Slab", (s[0], s[2], s[1]), 0.01, centre=(0, 0, slab_p["cf"]["pos"][1]))
    slab.data.materials.append(ctx.material("Palette.Stone"))
    out = [ctx.tag(slab, ROLE_SOLID, uniform={MAP_ROUGHNESS: STONE_ROUGHNESS})]
    lo, hi = _span(ctx)
    crust = ctx.piece("TopCrust", path=["Piece1"])["size"][1]
    fat_x = hi[0] - (hi[0] - lo[0]) * FAT_SHARE
    held = ["n2", "n1"]
    tone_mat = _neutral(ctx, "Food.Models.Finish.BeefRaw")
    meshes = [
        (_box("SampleCutBottomTone", lo, (fat_x, lo[1] + crust, hi[2])), ROLE_TONE, 1, tone_mat),
        (_box("SampleCutBottomFat", (fat_x, lo[1], lo[2]), (hi[0], lo[1] + crust, hi[2])), ROLE_FAT, 1, tone_mat),
        (_box("SampleCutTopTone", (lo[0], hi[1] - crust, lo[2]), (fat_x, hi[1], hi[2])), ROLE_TONE, 2, tone_mat),
        (_box("SampleCutTopFat", (fat_x, hi[1] - crust, lo[2]), hi), ROLE_FAT, 2, tone_mat),
    ]
    for obj, role, side, mat in meshes:
        obj.data.materials.append(mat)
        out.append(ctx.tag(obj, role, side=side, stages=held, model="Piece1", uniform={MAP_ROUGHNESS: MEAT_ROUGHNESS}))
    cut = _box("SampleCutFace", (lo[0], lo[1] + crust, lo[2]), (hi[0], hi[1] - crust, hi[2]))
    cut.data.materials.append(ctx.material("Food.Models.Finish.LeanCut"))
    out.append(ctx.tag(cut, ROLE_SOLID, stages=held, model="Piece1"))
    for side, y in ((1, lo[1] - SEAR_LIFT - 0.0005), (2, hi[1] + SEAR_LIFT)):
        out.append(ctx.tag(_sear(ctx, "SampleCutSear%d" % side, y), ROLE_SEAR, side=side, stages=held,
                           model="Piece1", maps=[MAP_COLOR]))
    kit.atlas_grid(out)
    p1 = ctx.models()["Piece1"]["pos"]
    p2 = ctx.models()["Piece2"]["pos"]
    move = roblox_matrix(offset=[b - a for a, b in zip(p1, p2)])
    for o in out[1:]:
        ctx.copy(o, move, stages=["n2"], model="Piece2")
    return out
