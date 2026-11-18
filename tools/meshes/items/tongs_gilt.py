"""tongs_gilt: grill tongs in gold leaf: two arms (thinner where they spring from the hinge, a fuller groove down each
shaft, a scalloped gripping edge and pillowed ridges on each head) on a turned hinge barrel with a fluted waist and a
pin on a washer, and two darker-brass collars swelling round each arm.
Surface (procedural, baked): the leaf's fine crinkle as a value shimmer, a slow mottle, the gilding rubbed through to
the darker BrassShade ground on the edges and ridges and a grip band, hollows darker. Meshes: TongArms (colour and
roughness: the rubbed-through brass is rougher than the leaf) and TongHinge (colour; one foil roughness) shared with the
other tongs items, and the collars (colour)."""
from items import _batch4_forms as F
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

DETAILS = (
    ("hinge and collars", (-0.37, 0.02, 0.0), 0.3, 30, 50),
    ("heads, ridges", (0.34, 0.01, 0.0), 0.34, 25, 50),
    ("collars, top", (-0.3, 0.012, 0.0), 0.24, 0, 85),
)

ARMS_MESH, HINGE_MESH, BAND_MESH = "TongArms", "TongHinge", "GiltTongCollars"
PREFIX = "Gilt"
GRIP = (-0.38, -0.12)


def _rubbed(ctx, finish_of_ground):
    """The leaf rubbed through to the ground: the ground finish's colour and roughness."""
    rgb = F.finish_rgb(ctx, finish_of_ground)
    return F.tone(rgb), F.surface(ctx, finish_of_ground)[0]


def leaf(ctx, ground_finish):
    """The gold leaf's dress() options, rubbed through to the ground finish, and the ground's roughness (the gilt
    chopsticks, tong_chopsticks_gilt, wear the same leaf)."""
    ground, ground_rough = _rubbed(ctx, ground_finish)
    return dict(
        streak=dict(scale=(260.0, 260.0, 260.0), amount=0.05),
        mottle=dict(scale=8.0, amount=0.07),
        wear=dict(colour=ground, amount=0.85, rough=ground_rough, breakup=120.0),
        cavity=dict(colour=(0.6, 1.05), amount=0.6, rough=0.35),
    ), ground_rough


def grip(ground_rough):
    """The leaf worn through by handling along the grip band (GRIP)."""
    return dict(x=GRIP, amount=-0.05, rough=ground_rough)


COLLAR = dict(mottle=dict(scale=9.0, amount=0.05), wear=dict(colour=(1.3, 0.95), amount=0.7, rough=0.2))


def build(ctx):
    band_f = F.pieces(ctx, "Band")[0]["finish"]
    leaf_opts, ground_rough = leaf(ctx, band_f)
    arms_opts = dict(leaf_opts, grip=grip(ground_rough))
    arms, hinge = F.tong_core(ctx, ARMS_MESH, HINGE_MESH, PREFIX, arms_opts, leaf_opts, leaf_opts)
    band_mat = F.dressed(ctx, band_f, PREFIX + "Collar", **COLLAR)
    bands = F.dressed_mesh(BAND_MESH, [F.tong_collar(ctx, "Collar", p) for p in F.pieces(ctx, "Band")], (band_mat,))
    metal = F.surface(ctx, F.pieces(ctx, "Shaft")[0]["finish"])[1]
    h_rough, h_metal = F.surface(ctx, F.pieces(ctx, "Hinge")[0]["finish"])
    b_rough, b_metal = F.surface(ctx, band_f)
    return [ctx.tag(arms, KIND_TEXTURED, maps=(MAP_COLOR, MAP_ROUGHNESS), uniform={MAP_METALNESS: metal}),
            ctx.tag(hinge, KIND_TEXTURED, uniform={MAP_METALNESS: h_metal, MAP_ROUGHNESS: h_rough}),
            ctx.tag(bands, KIND_TEXTURED, uniform={MAP_METALNESS: b_metal, MAP_ROUGHNESS: b_rough})]
