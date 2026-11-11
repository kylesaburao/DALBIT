"""tongs_titanium: grill tongs in titanium with a black ribbed hood pad over each grip: two arms (a gently swelling
grip flaring into a ridged head) on a turned hinge barrel with a pin, and each pad a rounded bar with fine grip ribs
modelled as geometry. Meshes: TongArms and TongHinge (geometry shared with the other tongs items, colour map per
item, uniform metal surface) and the pads (uniform plastic surface)."""
from items import _batch4_forms as F
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

DETAILS = (
    ("hinge and pad ends", (-0.4, 0.02, 0.0), 0.3, 30, 50),
    ("heads, ridges", (0.34, 0.01, 0.0), 0.34, 25, 50),
    ("pads, top", (-0.27, 0.012, 0.0), 0.3, 0, 85),
)

ARMS_MESH, HINGE_MESH, PAD_MESH = "TongArms", "TongHinge", "TitaniumTongPads"
RIB = (0.016, 0.07)  # rib period (item units), depth as a fraction of the pad's section


def _uniform(ctx, finish):
    rough, metal = F.surface(ctx, finish)
    return {MAP_METALNESS: metal, MAP_ROUGHNESS: rough}


def build(ctx):
    arm_finish = F.pieces(ctx, "Shaft")[0]["finish"]
    hinge_finish, pin_finish = F.pieces(ctx, "Hinge")[0]["finish"], F.pieces(ctx, "Pin")[0]["finish"]
    pad_finish = F.pieces(ctx, "Pad")[0]["finish"]
    arm_mat, hinge_mat, pin_mat, pad_mat = (ctx.material(f) for f in (arm_finish, hinge_finish, pin_finish, pad_finish))
    arms = F.finish_mesh(ARMS_MESH, F.tong_arm_parts(ctx), (arm_mat,))
    hinge = F.finish_mesh(HINGE_MESH, F.tong_hinge_parts(ctx, hinge_mat, pin_mat), (hinge_mat, pin_mat))
    pads = F.finish_mesh(PAD_MESH, [F.tong_sleeve(ctx, "Pad", p, rib=RIB) for p in F.pieces(ctx, "Pad")], (pad_mat,))
    for m, f in ((arm_mat, arm_finish), (hinge_mat, hinge_finish), (pin_mat, pin_finish), (pad_mat, pad_finish)):
        F.set_surface(m, *F.surface(ctx, f))
    # the arms and hinge are shared geometry (one upload each); this item's own maps are named by its map_prefix
    arms["map_prefix"], hinge["map_prefix"] = ARMS_MESH + "Titanium", HINGE_MESH + "Titanium"
    return [ctx.tag(arms, KIND_TEXTURED, uniform=_uniform(ctx, arm_finish)),
            ctx.tag(hinge, KIND_TEXTURED, uniform=_uniform(ctx, hinge_finish)),
            ctx.tag(pads, KIND_TEXTURED, uniform=_uniform(ctx, pad_finish))]
