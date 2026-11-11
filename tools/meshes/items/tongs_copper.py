"""tongs_copper: grill tongs in hand-planished copper: two arms (thinner where they spring from the hinge, a fuller
groove down each shaft, a scalloped gripping edge and pillowed ridges on each head) on a turned darker-brass hinge
barrel with a fluted waist and a copper pin on a washer, and a darker-brass lock bar arched across the arms.
Surface (procedural, baked): copper planished into small facets (a value shift per facet and a dished bump), a slow
mottle, a grip band polished by handling, edges rubbed bright and smooth, hollows darker. Meshes: TongArms (colour,
roughness, normal: the facets need relief and the rubbed edges and grip a smoother surface than the hollows) and
TongHinge (colour; one metal roughness) shared with the other tongs items, and the lock bar (colour)."""
from items import _batch4_forms as F
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS

DETAILS = (
    ("hinge and lock", (-0.38, 0.02, 0.0), 0.34, 30, 50),
    ("heads, ridges", (0.34, 0.01, 0.0), 0.34, 25, 50),
    ("hinge, top", (-0.4, 0.02, 0.0), 0.3, 0, 85),
)

ARMS_MESH, HINGE_MESH, LOCK_MESH = "TongArms", "TongHinge", "CopperTongLock"
PREFIX = "Copper"
GRIP = (-0.38, -0.12)  # studs along X handled by the fingers
ARMS = dict(
    hammer=dict(scale=75.0, amount=0.045, depth=0.00035),
    mottle=dict(scale=7.0, amount=0.06),
    grip=dict(x=GRIP, amount=0.06, rough=0.22),
    wear=dict(colour=(1.35, 0.92), amount=0.75, rough=0.16, breakup=140.0),
    cavity=dict(colour=(0.6, 1.08), amount=0.7, rough=0.5),
)
BRASS = dict(mottle=dict(scale=9.0, amount=0.05), wear=dict(colour=(1.3, 0.95), amount=0.7, rough=0.2),
             cavity=dict(colour=(0.55, 1.05), amount=0.8, rough=0.45))
PIN = dict(mottle=dict(scale=9.0, amount=0.05), wear=dict(colour=(1.35, 0.92), amount=0.7, rough=0.16))


def build(ctx):
    arms, hinge = F.tong_core(ctx, ARMS_MESH, HINGE_MESH, PREFIX, ARMS, BRASS, PIN)
    lock_f = F.pieces(ctx, "Lock")[0]["finish"]
    lock_mat = F.dressed(ctx, lock_f, PREFIX + "Lock", **BRASS)
    lock = F.dressed_mesh(LOCK_MESH, [F.tong_lock(ctx, "Lock", p) for p in F.pieces(ctx, "Lock")], (lock_mat,))
    metal = F.surface(ctx, F.pieces(ctx, "Shaft")[0]["finish"])[1]
    h_rough, h_metal = F.surface(ctx, F.pieces(ctx, "Hinge")[0]["finish"])
    l_rough, l_metal = F.surface(ctx, lock_f)
    return [ctx.tag(arms, KIND_TEXTURED, maps=(MAP_COLOR, MAP_ROUGHNESS, MAP_NORMAL), uniform={MAP_METALNESS: metal}),
            ctx.tag(hinge, KIND_TEXTURED, uniform={MAP_METALNESS: h_metal, MAP_ROUGHNESS: h_rough}),
            ctx.tag(lock, KIND_TEXTURED, uniform={MAP_METALNESS: l_metal, MAP_ROUGHNESS: l_rough})]
