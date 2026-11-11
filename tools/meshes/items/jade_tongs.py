"""jade_tongs: grill tongs with carved jade arms and a gold hinge barrel and collars. The arms are the tongs form every
tongs item shares (items/_batch4_forms.py: thinner where they spring from the hinge, a fuller groove down each shaft, a
scalloped gripping edge and pillowed ridges on each head, rounded section, flat underside), built as this item's own
mesh; the pin is jade with a domed head on a washer; the barrel is turned gold with a bead round each rim and a fluted
waist, and each collar a gold ring swelling round its arm.
Surface (procedural, baked): the jade carries thin darker veins and deeper cloudy patches within its own green, a slow
mottle and softly polished edges; the gold a mottle, rubbed bright edges and darker hollows in the flutes. Two
textured meshes (colour map only; each is one finish, so metalness and roughness are uniform): the jade, and the gold."""
from items import _batch4_forms as F
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

DETAILS = (
    ("hinge and collars", (-0.37, 0.02, 0.0), 0.3, 30, 50),
    ("heads, ridges", (0.34, 0.01, 0.0), 0.34, 25, 50),
    ("heads, top", (0.35, 0.01, 0.0), 0.34, 0, 85),
)

JADE_MESH, GOLD_MESH = "JadeTongs", "GoldTongs"
JADE_ROUGHNESS = 0.32  # waxy: softer than the finish's plastic gloss
JADE = dict(
    rough=JADE_ROUGHNESS,
    mottle=dict(scale=9.0, amount=0.06),
    veins=dict(scale=22.0, colour=(0.55, 1.5), amount=0.7, width=0.04, distortion=1.8, cloud=(0.74, 1.35),
               cloud_amount=0.75),
    wear=dict(colour=(1.08, 0.9), amount=0.3, rough=0.22, breakup=90.0),
)
GOLD = dict(mottle=dict(scale=9.0, amount=0.05), wear=dict(colour=(1.25, 0.95), amount=0.7, rough=0.12),
            cavity=dict(colour=(0.55, 1.05), amount=0.8, rough=0.35))


def build(ctx):
    jade_f = F.pieces(ctx, "Shaft")[0]["finish"]
    gold_f = F.pieces(ctx, "Hinge")[0]["finish"]
    jade = F.dressed(ctx, jade_f, "Jade", **JADE)
    gold = F.dressed(ctx, gold_f, "JadeGold", **GOLD)
    jade_parts = F.tong_arm_parts(ctx) + [F.tong_pin(ctx, p) for p in F.pieces(ctx, "Pin")]
    jade_mesh = F.drop_uvs(F.dressed_mesh(JADE_MESH, jade_parts, (jade,)))  # its own mesh: the smart unwrap lays it out
    gold_parts = [F.tong_barrel(ctx, p) for p in F.pieces(ctx, "Hinge")]
    gold_parts += [F.tong_collar(ctx, "Collar", b) for b in F.pieces(ctx, "Band")]
    gold_mesh = F.dressed_mesh(GOLD_MESH, gold_parts, (gold,))
    jade_metal = F.surface(ctx, jade_f)[1]
    g_rough, g_metal = F.surface(ctx, gold_f)
    return [
        ctx.tag(jade_mesh, KIND_TEXTURED, uniform={MAP_METALNESS: jade_metal, MAP_ROUGHNESS: JADE_ROUGHNESS}),
        ctx.tag(gold_mesh, KIND_TEXTURED, uniform={MAP_METALNESS: g_metal, MAP_ROUGHNESS: g_rough}),
    ]
