"""tongs_titanium: grill tongs in bead-blasted titanium with a black ribbed hood pad over each grip: two arms (thinner
where they spring from the hinge, a fuller groove down each shaft, a scalloped gripping edge and pillowed ridges on each
head) on a turned hinge barrel with a fluted waist and a pin on a washer; each pad a rounded bar with fine grip ribs
modelled as geometry.
Surface (procedural, baked): titanium with a fine blasted speckle and a slow mottle, edges and ridges burnished brighter
and smoother, hollows darker; the pads a near-black with a faint mottle and the rib crests worn a shade lighter.
Meshes: TongArms (colour and roughness: blasted flats against burnished edges) and TongHinge (colour; one metal
roughness) shared with the other tongs items, and the pads (colour; one plastic roughness)."""
from items import _batch4_forms as F
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

DETAILS = (
    ("hinge and pad ends", (-0.4, 0.02, 0.0), 0.3, 30, 50),
    ("heads, ridges", (0.34, 0.01, 0.0), 0.34, 25, 50),
    ("pads, top", (-0.27, 0.012, 0.0), 0.3, 0, 85),
)

ARMS_MESH, HINGE_MESH, PAD_MESH = "TongArms", "TongHinge", "TitaniumTongPads"
PREFIX = "Titanium"
RIB = (0.016, 0.07)  # rib period (item units), depth as a fraction of the pad's section
BLASTED = 0.5  # the blasted flats' roughness: matter than the finish's bare metal
TI = dict(
    rough=BLASTED,
    streak=dict(scale=(900.0, 900.0, 900.0), amount=0.06, rough=0.06),
    mottle=dict(scale=7.0, amount=0.05),
    wear=dict(colour=(1.3, 1.0), amount=0.75, rough=0.2, breakup=170.0),
    cavity=dict(colour=(0.6, 1.0), amount=0.6, rough=0.6),
)
PAD = dict(mottle=dict(scale=30.0, amount=0.12), wear=dict(colour=(1.6, 1.0), amount=0.6, rough=0.2))


def build(ctx):
    arms, hinge = F.tong_core(ctx, ARMS_MESH, HINGE_MESH, PREFIX, TI, TI, TI)
    pad_f = F.pieces(ctx, "Pad")[0]["finish"]
    pad_mat = F.dressed(ctx, pad_f, PREFIX + "Pad", **PAD)
    pads = F.dressed_mesh(PAD_MESH, [F.tong_sleeve(ctx, "Pad", p, rib=RIB) for p in F.pieces(ctx, "Pad")], (pad_mat,))
    metal = F.surface(ctx, F.pieces(ctx, "Shaft")[0]["finish"])[1]
    h_metal = F.surface(ctx, F.pieces(ctx, "Hinge")[0]["finish"])[1]
    p_rough, p_metal = F.surface(ctx, pad_f)
    return [ctx.tag(arms, KIND_TEXTURED, maps=(MAP_COLOR, MAP_ROUGHNESS), uniform={MAP_METALNESS: metal}),
            ctx.tag(hinge, KIND_TEXTURED, uniform={MAP_METALNESS: h_metal, MAP_ROUGHNESS: BLASTED}),
            ctx.tag(pads, KIND_TEXTURED, uniform={MAP_METALNESS: p_metal, MAP_ROUGHNESS: p_rough})]
