"""MIDNIGHT VELVET SCARF (NECK): a black velvet neckerchief with a thin gold edge, two meshes.

VelvetScarf (colour + a baked nap normal; roughness and metalness are uniform swatches): the snug neck band, the fold
under it, the tied knot at the wearer's left front and the two unequal hemmed tails (the form is _neck_kit.Scarf with
this item's heavy, close drape). The colour map is crushed velvet: the nap's pile catches light in soft patches (value
shifts of the black only), deeper in the creases and where the knot meets the band (baked self-occlusion). The normal
map carries the nap's fine pile, stroked downward.
ScarfGoldEdge (colour; uniform metalness and roughness): the piping along the band's top, and the piping and a stitched
line at each tail's end; its colour map is rubbed gold (value shifts of the gold, darker in the stitch recesses). Two
meshes instead of one because gold needs metalness 1 and low roughness while velvet needs 0 and high: one mesh would
bake a metalness and a roughness map too (4 PNGs against 3 here, with one more FBX).

Placement and sizes come from the dumped pieces: Band and Fold rings, Knot, TailLong and TailShort and the gold Edge."""
import bmesh

from items import _neck_kit as kit
from lib import materials
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS

ITEM_ID = "midnight_velvet_scarf"
VELVET_NAME = "VelvetScarf"
GOLD_NAME = "ScarfGoldEdge"
DETAILS = (
    ("tails and gold edge", (-0.06, -0.25, -0.37), 0.4, 20, 20),
    ("knot", (-0.06, -0.02, -0.33), 0.3, 25, 25),
)

STYLE = kit.ScarfStyle(
    section_exponent=3.0,
    waves=((13, 0.6, 0.0025), (21, 2.1, 0.0015)),
    band_wobble=0.03,
    fold_wobble=0.05,
    creases=(18, 2.2, 0.004),
    tail_thickness=0.03,  # studs: the dumped tail sheet (0.015 units) times the unit
    hem_thickness=0.038,
    tail_curl=0.008,
    tail_folds=(0.55, 0.012),
    fold_sharpness=0.8,
    tail_wave=0.018,
    tail_twist=(0.12, -0.15),
    knot_wrap=(0.55, 0.22),
)
PIPE_ALONG, PIPE_ACROSS = 0.017, 0.021  # the end piping's half-sizes along the tail and out of its face
STITCH_LIFT = 0.002  # studs the stitched line stands off the face
STITCH_UP = 0.075  # studs from a tail's end to its stitched line
NAP_SCALE, NAP_STRETCH, NAP_STRENGTH, NAP_DISTANCE = 160.0, 2.5, 0.5, 0.01  # velvet nap bump (stroked down: Blender Z)
CRUSH = (9.0, 0.75, 1.3)  # crushed-velvet patches: (scale per stud, linear value low, high) of the black
VELVET_AO = (0.05, 0.75)  # (distance studs, value in a full recess)
GOLD_RUB = (40.0, 0.72, 1.12)  # rubbed gold: (scale, linear value low, high)
GOLD_AO = (0.02, 0.8)
RENDER_RIM = ((2.2, 50, 200),)


def _velvet_colour(mat):
    sh = kit.Shade(mat)
    crush = sh.span(sh.noise((CRUSH[0], CRUSH[0], CRUSH[0] * 0.6), detail=3.0, distortion=0.6), CRUSH[1], CRUSH[2])
    ao = sh.span(sh.ao(VELVET_AO[0]), VELVET_AO[1], 1.0)
    sh.apply(sh.op("MULTIPLY", crush, ao))


def _nap(mat):
    """The pile: fine noise stretched downward (Blender Z), into the bump the normal map bakes."""
    sh = kit.Shade(mat)
    n = sh.noise((NAP_SCALE, NAP_SCALE, NAP_SCALE / NAP_STRETCH), detail=6.0)
    bump = sh.nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = NAP_STRENGTH
    bump.inputs["Distance"].default_value = NAP_DISTANCE
    sh.nt.links.new(n, bump.inputs["Height"])
    sh.nt.links.new(bump.outputs["Normal"], sh.bsdf.inputs["Normal"])


def _gold_colour(mat):
    sh = kit.Shade(mat)
    rub = sh.span(sh.noise((GOLD_RUB[0],) * 3, detail=5.0), GOLD_RUB[1], GOLD_RUB[2])
    ao = sh.span(sh.ao(GOLD_AO[0]), GOLD_AO[1], 1.0)
    sh.apply(sh.op("MULTIPLY", rub, ao))


def build(ctx):
    scarf = kit.Scarf(ctx, STYLE)
    velvet_mat = ctx.material(scarf.pieces["Band"][0]["finish"])
    gold_mat = ctx.material(scarf.pieces["Edge"][0]["finish"])
    _velvet_colour(velvet_mat)
    _nap(velvet_mat)
    kit.deep_black(velvet_mat)
    _gold_colour(gold_mat)
    kit.render_suns("ScarfRim", RENDER_RIM)

    velvet = scarf.body(VELVET_NAME, velvet_mat)

    bm = bmesh.new()
    path, ups = scarf.band_top_path()
    kit.tube(bm, path, ups, PIPE_ALONG * 0.8, PIPE_ACROSS * 0.7, True)
    for t in scarf.tails:
        path, ups = t.edge_path(1.0)
        kit.tube(bm, path, ups, PIPE_ALONG, PIPE_ACROSS, False)
        s = 1.0 - STITCH_UP / t.hl
        path, ups = t.edge_path(s)
        path = [p + n * (t.thickness(s, 0) / 2 + STITCH_LIFT) for p, n in zip(path, ups)]
        kit.tube(bm, path, ups, PIPE_ALONG * 0.4, PIPE_ACROSS * 0.4, False, steps=6)
    gold = kit.shade_smooth(kit.to_object(GOLD_NAME, bm, gold_mat))

    vel_surface = materials.SURFACE[velvet_mat["roblox_material"]]
    gold_surface = materials.SURFACE[gold_mat["roblox_material"]]
    return [
        ctx.tag(velvet, KIND_TEXTURED, maps=(MAP_COLOR, MAP_NORMAL),
                uniform={MAP_ROUGHNESS: vel_surface[0], MAP_METALNESS: vel_surface[1]}),
        ctx.tag(gold, KIND_TEXTURED, maps=(MAP_COLOR,),
                uniform={MAP_ROUGHNESS: gold_surface[0], MAP_METALNESS: gold_surface[1]}),
    ]
