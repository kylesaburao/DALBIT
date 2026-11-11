"""tongs_moonstone: grill tongs in stainless steel with a pale moonstone sleeve over each grip: two arms (a gently
swelling grip flaring into a ridged head) on a turned hinge barrel with a pin, and each sleeve a rounded polished bar
with a slight bead at both ends. Meshes: TongArms and TongHinge (geometry shared with the other tongs items, colour
map per item, uniform metal surface) and the sleeves (uniform polished-stone surface)."""
from items import _batch4_forms as F
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

DETAILS = (
    ("hinge and sleeve ends", (-0.4, 0.02, 0.0), 0.3, 30, 50),
    ("heads, ridges", (0.34, 0.01, 0.0), 0.34, 25, 50),
    ("sleeves, top", (-0.26, 0.012, 0.0), 0.34, 0, 85),
)

ARMS_MESH, HINGE_MESH, SLEEVE_MESH = "TongArms", "TongHinge", "MoonstoneSleeves"
END_BEAD = 0.06


def _uniform(ctx, finish):
    rough, metal = F.surface(ctx, finish)
    return {MAP_METALNESS: metal, MAP_ROUGHNESS: rough}


def build(ctx):
    arm_finish = F.pieces(ctx, "Shaft")[0]["finish"]
    hinge_finish, pin_finish = F.pieces(ctx, "Hinge")[0]["finish"], F.pieces(ctx, "Pin")[0]["finish"]
    sleeve_finish = F.pieces(ctx, "Sleeve")[0]["finish"]
    arm_mat, hinge_mat, pin_mat, sleeve_mat = (ctx.material(f) for f in (arm_finish, hinge_finish, pin_finish, sleeve_finish))
    arms = F.finish_mesh(ARMS_MESH, F.tong_arm_parts(ctx), (arm_mat,))
    hinge = F.finish_mesh(HINGE_MESH, F.tong_hinge_parts(ctx, hinge_mat, pin_mat), (hinge_mat, pin_mat))
    sleeves = F.finish_mesh(SLEEVE_MESH, [F.tong_sleeve(ctx, "Sleeve", p, end_bead=END_BEAD)
                                          for p in F.pieces(ctx, "Sleeve")], (sleeve_mat,))
    for m, f in ((arm_mat, arm_finish), (hinge_mat, hinge_finish), (pin_mat, pin_finish), (sleeve_mat, sleeve_finish)):
        F.set_surface(m, *F.surface(ctx, f))
    # the arms and hinge are shared geometry (one upload each); this item's own maps are named by its map_prefix
    arms["map_prefix"], hinge["map_prefix"] = ARMS_MESH + "Moonstone", HINGE_MESH + "Moonstone"
    return [ctx.tag(arms, KIND_TEXTURED, uniform=_uniform(ctx, arm_finish)),
            ctx.tag(hinge, KIND_TEXTURED, uniform=_uniform(ctx, hinge_finish)),
            ctx.tag(sleeves, KIND_TEXTURED, uniform=_uniform(ctx, sleeve_finish))]
