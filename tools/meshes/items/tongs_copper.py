"""tongs_copper: grill tongs in copper: two arms (a gently swelling grip flaring into a ridged head) on a turned
darker-brass hinge barrel with a copper pin, and a darker-brass lock bar bridging the arms. Meshes: TongArms and
TongHinge (geometry shared with the other tongs items, colour map per item, uniform metal surface) and the lock bar."""
from items import _batch4_forms as F
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

DETAILS = (
    ("hinge and lock", (-0.38, 0.02, 0.0), 0.34, 30, 50),
    ("heads, ridges", (0.34, 0.01, 0.0), 0.34, 25, 50),
    ("hinge, top", (-0.4, 0.02, 0.0), 0.3, 0, 85),
)

ARMS_MESH, HINGE_MESH, LOCK_MESH = "TongArms", "TongHinge", "CopperTongLock"
LOCK_BEVEL = 0.004


def _surface_uniform(ctx, finish):
    rough, metal = F.surface(ctx, finish)
    return {MAP_METALNESS: metal, MAP_ROUGHNESS: rough}


def build(ctx):
    arm_finish = F.pieces(ctx, "Shaft")[0]["finish"]
    hinge_finish, pin_finish = F.pieces(ctx, "Hinge")[0]["finish"], F.pieces(ctx, "Pin")[0]["finish"]
    lock_finish = F.pieces(ctx, "Lock")[0]["finish"]
    arm_mat, hinge_mat, pin_mat, lock_mat = (ctx.material(f) for f in (arm_finish, hinge_finish, pin_finish, lock_finish))
    arms = F.finish_mesh(ARMS_MESH, F.tong_arm_parts(ctx), (arm_mat,))
    hinge = F.finish_mesh(HINGE_MESH, F.tong_hinge_parts(ctx, hinge_mat, pin_mat), (hinge_mat, pin_mat))
    lock = F.finish_mesh(LOCK_MESH, [F.box(ctx, "Lock", p, LOCK_BEVEL) for p in F.pieces(ctx, "Lock")], (lock_mat,))
    for m, f in ((arm_mat, arm_finish), (hinge_mat, hinge_finish), (pin_mat, pin_finish), (lock_mat, lock_finish)):
        F.set_surface(m, *F.surface(ctx, f))
    # the arms and hinge are shared geometry (one upload each); this item's own maps are named by its map_prefix
    arms["map_prefix"], hinge["map_prefix"] = ARMS_MESH + "Copper", HINGE_MESH + "Copper"
    return [ctx.tag(arms, KIND_TEXTURED, uniform=_surface_uniform(ctx, arm_finish)),
            ctx.tag(hinge, KIND_TEXTURED, uniform=_surface_uniform(ctx, hinge_finish)),
            ctx.tag(lock, KIND_TEXTURED, uniform=_surface_uniform(ctx, lock_finish))]
