"""tongs_gilt: grill tongs in gold leaf: two arms (a gently swelling grip flaring into a ridged head) on a turned
hinge barrel with a pin, and two darker-brass collars on each arm. Meshes: TongArms and TongHinge (geometry shared
with the other tongs items, colour map per item, uniform foil surface) and the collars."""
from items import _batch4_forms as F
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

DETAILS = (
    ("hinge and collars", (-0.37, 0.02, 0.0), 0.3, 30, 50),
    ("heads, ridges", (0.34, 0.01, 0.0), 0.34, 25, 50),
    ("collars, top", (-0.3, 0.012, 0.0), 0.24, 0, 85),
)

ARMS_MESH, HINGE_MESH, BAND_MESH = "TongArms", "TongHinge", "GiltTongCollars"
BAND_BEVEL = 0.0035


def _uniform(ctx, finish):
    rough, metal = F.surface(ctx, finish)
    return {MAP_METALNESS: metal, MAP_ROUGHNESS: rough}


def build(ctx):
    arm_finish = F.pieces(ctx, "Shaft")[0]["finish"]
    hinge_finish, pin_finish = F.pieces(ctx, "Hinge")[0]["finish"], F.pieces(ctx, "Pin")[0]["finish"]
    band_finish = F.pieces(ctx, "Band")[0]["finish"]
    arm_mat, hinge_mat, pin_mat, band_mat = (ctx.material(f) for f in (arm_finish, hinge_finish, pin_finish, band_finish))
    arms = F.finish_mesh(ARMS_MESH, F.tong_arm_parts(ctx), (arm_mat,))
    hinge = F.finish_mesh(HINGE_MESH, F.tong_hinge_parts(ctx, hinge_mat, pin_mat), (hinge_mat, pin_mat))
    bands = F.finish_mesh(BAND_MESH, [F.box(ctx, "Collar", p, BAND_BEVEL) for p in F.pieces(ctx, "Band")], (band_mat,))
    for m, f in ((arm_mat, arm_finish), (hinge_mat, hinge_finish), (pin_mat, pin_finish), (band_mat, band_finish)):
        F.set_surface(m, *F.surface(ctx, f))
    # the arms and hinge are shared geometry (one upload each); this item's own maps are named by its map_prefix
    arms["map_prefix"], hinge["map_prefix"] = ARMS_MESH + "Gilt", HINGE_MESH + "Gilt"
    return [ctx.tag(arms, KIND_TEXTURED, uniform=_uniform(ctx, arm_finish)),
            ctx.tag(hinge, KIND_TEXTURED, uniform=_uniform(ctx, hinge_finish)),
            ctx.tag(bands, KIND_TEXTURED, uniform=_uniform(ctx, band_finish))]
