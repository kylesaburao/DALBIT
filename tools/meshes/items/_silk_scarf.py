"""SILK SCARF shared by the five silk NECK scarves (ivory, oxblood, royal blue, signal red, teal): one mesh, SilkScarf.

The same neckerchief as midnight_velvet_scarf (_neck_kit.Scarf: snug band, the fold under it, the tied knot at the
wearer's left front, two unequal tails with a rolled hem) in silk: thinner cloth, a fine rolled hem, crisper lengthwise
drape folds and diagonal creases on the band. Each item module calls build(ctx, finish, colour_map_name); the mesh and
its UVs are identical for all five (nothing depends on the item or finish; same upload name SilkScarf, one upload) and
only the colour map differs per item (obj["map_prefix"]). Roughness and metalness are uniform swatches.

The colour map (value shifts of the finish's own colour only): a fine twill (two crossed sets of faint bands),
slubs (thread-thickness streaks along the hang), the rolled hem a touch brighter where it catches light, and the
folds, creases and the knot's tuck deeper (baked self-occlusion). No normal map: a shared mesh's maps are named per
item (map_prefix), so a weave normal would be five identical uploads; the weave lives in the colour map."""
from items import _neck_kit as kit
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

MESH_NAME = "SilkScarf"
DETAILS = (
    ("tails", (-0.06, -0.25, -0.37), 0.4, 20, 20),
    ("knot", (-0.06, -0.02, -0.33), 0.3, 25, 25),
)
SILK_ROUGHNESS = 0.38  # uniform: a satin lustre, between the SmoothPlastic default and a matte cloth
SHEEN = (0.7, 0.35)  # render-only sheen (weight, roughness)

STYLE = kit.ScarfStyle(
    section_exponent=2.6,
    waves=((5, 0.6, 0.004), (9, 2.1, 0.002)),
    band_wobble=0.0,
    fold_wobble=0.04,
    creases=(14, 2.6, 0.006),
    tail_thickness=0.016,
    hem_thickness=0.03,  # the dumped tail sheet (0.015 units) times the unit: the hem keeps the parts' edge
    tail_curl=0.012,
    tail_folds=(0.8, 0.018),
    fold_sharpness=0.6,
    tail_wave=0.03,
    tail_twist=(0.12, -0.15),
    knot_wrap=(0.5, 0.18),
)
TWILL = (30.0, 0.035)  # (wave texture scale per stud: about 10 texels a band at 512 px, value amplitude) per set
SLUB = (60.0, 16.0, 0.05)  # (noise scale across, along the hang (Blender Z), value amplitude) of the slub streaks
HEM_LIFT = 0.05  # value the rolled hem gains
SILK_AO = (0.05, 0.72)  # (distance studs, value in a full recess)
RENDER_RIM = ((2.2, 50, 200),)


def _silk_colour(mat):
    sh = kit.Shade(mat)
    twill = sh.op("ADD", sh.wave(TWILL[0], "X", distortion=0.4), sh.wave(TWILL[0] * 1.07, "Z", distortion=0.4))
    twill = sh.op("ADD", sh.op("MULTIPLY", sh.op("SUBTRACT", twill, 1.0), TWILL[1]), 1.0)  # the sets sum to 0..2
    slub = sh.span(sh.noise((SLUB[0], SLUB[0], SLUB[1]), detail=2.0), 1 - SLUB[2], 1 + SLUB[2])
    hem = sh.op("ADD", sh.op("MULTIPLY", sh.attribute("hem"), HEM_LIFT), 1.0)
    ao = sh.span(sh.ao(SILK_AO[0]), SILK_AO[1], 1.0)
    value = sh.op("MULTIPLY", sh.op("MULTIPLY", twill, slub), sh.op("MULTIPLY", hem, ao))
    sh.apply(value)


def build(ctx, finish, colour_map_name):
    mat = ctx.material(finish)
    b = mat.node_tree.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = SILK_ROUGHNESS
    b.inputs["Sheen Weight"].default_value = SHEEN[0]
    b.inputs["Sheen Roughness"].default_value = SHEEN[1]
    _silk_colour(mat)
    kit.render_suns("ScarfRim", RENDER_RIM)
    mesh = kit.Scarf(ctx, STYLE).body(MESH_NAME, mat)
    suffix = "Color"
    mesh["map_prefix"] = colour_map_name[:-len(suffix)] if colour_map_name.endswith(suffix) else colour_map_name
    return [ctx.tag(mesh, KIND_TEXTURED, maps=(MAP_COLOR,),
                    uniform={MAP_ROUGHNESS: SILK_ROUGHNESS, MAP_METALNESS: 0.0})]
