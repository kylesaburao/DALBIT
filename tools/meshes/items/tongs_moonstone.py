"""tongs_moonstone: grill tongs in brushed stainless steel with a pale moonstone sleeve over each grip: two arms
(thinner where they spring from the hinge, a fuller groove down each shaft, a scalloped gripping edge and pillowed
ridges on each head) on a turned hinge barrel with a fluted waist and a pin on a washer; each sleeve a rounded polished
bar with a slight bead at both ends.
Surface (procedural, baked): steel brushed along the arms (fine streaks in value and roughness), edges rubbed bright and
smooth, hollows darker; the moonstone milky, with soft clouds and faint darker veils within its own pale tone.
Meshes: TongArms (colour and roughness: the brushing and the rubbed edges vary the sheen) and TongHinge (colour; one
metal roughness) shared with the other tongs items, and the sleeves (colour; one polished roughness)."""
from items import _batch4_forms as F
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

DETAILS = (
    ("hinge and sleeve ends", (-0.4, 0.02, 0.0), 0.3, 30, 50),
    ("heads, ridges", (0.34, 0.01, 0.0), 0.34, 25, 50),
    ("sleeves, top", (-0.26, 0.012, 0.0), 0.34, 0, 85),
)

ARMS_MESH, HINGE_MESH, SLEEVE_MESH = "TongArms", "TongHinge", "MoonstoneSleeves"
PREFIX = "Moonstone"
END_BEAD = 0.06
SLEEVE_STATION = 0.014  # a plain polished bar needs fewer rings than a ribbed pad
STEEL = dict(
    streak=dict(scale=(4.0, 420.0, 420.0), amount=0.06, rough=0.1),
    mottle=dict(scale=6.0, amount=0.04),
    wear=dict(colour=(1.18, 1.0), amount=0.6, rough=0.14, breakup=150.0),
    cavity=dict(colour=(0.6, 1.0), amount=0.6, rough=0.45),
)
STONE = dict(
    mottle=dict(scale=22.0, amount=0.025),
    veins=dict(scale=30.0, colour=(0.7, 1.8), amount=0.6, width=0.05, distortion=1.4, cloud=(0.8, 1.5),
               cloud_amount=0.8),
    wear=dict(colour=(1.05, 0.7), amount=0.5, rough=0.06),
)


def build(ctx):
    arms, hinge = F.tong_core(ctx, ARMS_MESH, HINGE_MESH, PREFIX, STEEL, STEEL, STEEL)
    sleeve_f = F.pieces(ctx, "Sleeve")[0]["finish"]
    sleeve_mat = F.dressed(ctx, sleeve_f, PREFIX + "Stone", **STONE)
    sleeves = F.dressed_mesh(SLEEVE_MESH, [F.tong_sleeve(ctx, "Sleeve", p, end_bead=END_BEAD, station=SLEEVE_STATION)
                                           for p in F.pieces(ctx, "Sleeve")], (sleeve_mat,))
    metal = F.surface(ctx, F.pieces(ctx, "Shaft")[0]["finish"])[1]
    h_rough, h_metal = F.surface(ctx, F.pieces(ctx, "Hinge")[0]["finish"])
    s_rough, s_metal = F.surface(ctx, sleeve_f)
    return [ctx.tag(arms, KIND_TEXTURED, maps=(MAP_COLOR, MAP_ROUGHNESS), uniform={MAP_METALNESS: metal}),
            ctx.tag(hinge, KIND_TEXTURED, uniform={MAP_METALNESS: h_metal, MAP_ROUGHNESS: h_rough}),
            ctx.tag(sleeves, KIND_TEXTURED, uniform={MAP_METALNESS: s_metal, MAP_ROUGHNESS: s_rough})]
