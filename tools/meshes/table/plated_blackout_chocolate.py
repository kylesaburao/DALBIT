"""Blackout chocolate (a melting chocolate dome with hot caramel) on the house plate: a thin glossy dark chocolate
shell over a round of chocolate cake and a scoop of vanilla ice cream, the caramel poured over it having melted a
ragged hole in the crown, glazing the melted rim and pooling round the foot. Each stage is one sculpt of the whole
dish, by portions eaten (STAGES): the shell broken further away, its pieces lying flat in the dark chocolate pool, the
cake cut down by the spoon, the ice cream melting into a milky swirl. p0 is flat smears and crumbs."""
import math

import bmesh

from lib import geometry
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from table import _kit as kit
from table import _plated
from table import _plated_food as pf

NAME = "ChocolateDome"
HIGH = 0.95  # the dome's radius over the full stage's food height above the well
WALL = 0.007  # studs, the shell's thickness
CAKE_R = 0.82  # the cake's radius over the dome's
CAKE_H = 0.3  # the cake's height over the dome's radius
ICE_R = 0.45  # the ice cream's radius over the dome's
POOL_R = 1.45  # the caramel pool's radius over the dome's
POOL_T = 0.0035
POOL_DARK = 0.5  # the pool is melted dark chocolate: the cake's colour this far toward the parts' near-black sauce
POOL_MOTTLE = 0.04  # its tone's swing: a sauce is nearly even
POOL_ROUGH = 0.12  # glossy; the dish bakes a roughness map (the cake stays matte)
POOL_RINGS = 6
MELT_CREAM = 0.45  # the melted ice cream stirred into the pool: this far toward cream, a milky brown, never plate white
SHELL_ROUGH = 0.2
GLAZE_CARAMEL = 0.3  # the melted rim's glaze: the cake's colour this far toward caramel
GLAZE_COVER = 0.7  # how far the glaze covers the shell's own colour at the rim
# per portions eaten (0 = served .. 6 = finished): (the hole's rim from the crown, a share of a quarter turn; the share
# of the shell's round left), the cake's share left, the ice cream's size left, shards in the caramel
STAGES = (
    ((0.38, 1.0), 1.0, 1.0, 0),
    ((0.52, 1.0), 0.84, 0.8, 2),
    ((0.58, 0.62), 0.67, 0.6, 4),
    ((0.62, 0.42), 0.5, 0.38, 5),
    ((0.68, 0.24), 0.34, 0.0, 4),
    ((0.74, 0.12), 0.16, 0.0, 3),
    (None, 0.0, 0.0, 0),
)
SHARD = (0.95, 0.5, (0.12, 0.18))  # a fallen piece of shell: its radius over the dome's, its rim (as _shell), and the
# share of the round it spans: big enough to read as broken shell
SHARD_SMALL = 0.6  # a piece's size while the shell is still whole (a chip from the hole's rim)
SHARD_TILT = (1.3, 1.5)  # radians a piece is tipped about Y: its outside (facing +x as built) turns up, so it lies
# flat in the pool, curved side up
SHARD_AT = (0.55, 1.05)  # a fallen shard's distance from the middle, over the dome's radius: in the pool where the
# shell has broken away
SHARD_RING = (1.05, 1.18)  # likewise while the shell's round is whole: in the pool's ring round its foot
SHARD_SIDE = 1.1  # radians either side of +x (the broken side, away from the cake left) a shard falls within
DETAILS = (("whole dish", [0, 0.12, 0], 0.8, 35, 30), ("from above", [0, 0.12, 0], 0.8, 0, 85),
           ("melted rim", [0, 0.17, 0], 0.32, 25, 45))


def _mats(ctx):
    choc = pf.food_material("DarkChocolate", pf.look(ctx, "Food"), SHELL_ROUGH)
    pf.surface(choc, 25.0, 0.1, bump=0.15, depth=0.001)
    # the melted rim: glazed with the caramel, but the chocolate shows through it: dark, never copper
    pf.blend(choc, pf.mix(pf.ACCENT["Cake"], pf.ACCENT["Caramel"], GLAZE_CARAMEL),
             pf.cup.remap(choc, pf.mask_socket(choc), 0.0, 1.0, 0.0, GLAZE_COVER))
    cake = pf.food_material("ChocolateCake", pf.ACCENT["Cake"], 0.75)
    pf.surface(cake, 140.0, 0.2, bump=1.0, depth=0.002)
    pf.cup.speckle(cake, 1.0, 200.0, 0.1, value=-0.4)
    ice = pf.food_material("VanillaIce", pf.ACCENT["IceCream"], 0.45, sss=0.3)
    pf.surface(ice, 80.0, 0.05, bump=0.5, depth=0.002)
    pf.cup.speckle(ice, 1.0, 260.0, 0.04, value=-0.6)  # vanilla seeds
    caramel = pf.food_material("ChocolatePool", pf.mix(pf.ACCENT["Cake"], pf.look(ctx, "Juice"), POOL_DARK),
                               POOL_ROUGH)
    pf.surface(caramel, 12.0, POOL_MOTTLE, sat=-0.05)
    pf.blend(caramel, pf.ACCENT["IceCream"], pf.cup.remap(caramel, pf.mask_socket(caramel), 0.0, 1.0, 0.0,
                                                           MELT_CREAM))
    pf.blend(caramel, pf.look(ctx, "Juice"), pf.cup.remap(caramel, pf.mask_socket(caramel), 1.0, 2.0, 0.0, 1.0))
    return {"choc": choc, "cake": cake, "ice": ice, "caramel": caramel}


def _shell(name, R, wall, rim, keep, z0, seed):
    """The dome's shell from the ragged rim (polar angle `rim` share of a quarter turn from the crown) to the foot,
    over `keep` of the round (a broken edge either side when short of whole), the melted rim drooping (MASK 1 there,
    the caramel glaze)."""
    full = keep >= 1.0
    span = pf.TAU * keep
    a0 = -span / 2
    na = max(12, int(72 * keep))
    nj = 16
    bm = bmesh.new()
    angles = [a0 + span * i / na for i in range(na if full else na + 1)]

    def rim_at(a):
        return rim * math.pi / 2 * (1 + 0.12 * pf.n3(math.cos(a) * 2.2, math.sin(a) * 2.2, seed))

    def point(a, j, rr):
        p0 = rim_at(a)
        phi = p0 + (math.pi / 2 - p0) * (j / nj)
        droop = (1 - j / nj) ** 3
        rad = rr - 0.25 * R * droop * rim
        return (rad * math.sin(phi) * math.cos(a), rad * math.sin(phi) * math.sin(a),
                z0 + rad * math.cos(phi) - 0.12 * R * droop * rim)

    outer = [[bm.verts.new(point(a, j, R)) for a in angles] for j in range(nj + 1)]
    inner = [[bm.verts.new(point(a, j, R - wall)) for a in angles] for j in range(nj + 1)]
    n = len(angles)
    steps = range(n) if full else range(n - 1)
    for j in range(nj):
        for i in steps:
            i1 = (i + 1) % n
            bm.faces.new((outer[j][i], outer[j][i1], outer[j + 1][i1], outer[j + 1][i]))
            bm.faces.new((inner[j][i], inner[j + 1][i], inner[j + 1][i1], inner[j][i1]))
    for row in (0, nj):
        for i in steps:
            i1 = (i + 1) % n
            bm.faces.new((outer[row][i], inner[row][i], inner[row][i1], outer[row][i1]))
    if not full:
        for i in (0, n - 1):
            for j in range(nj):
                bm.faces.new((outer[j][i], outer[j + 1][i], inner[j + 1][i], inner[j][i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = geometry._object(name, bm)
    top = z0 + R * math.cos(rim * math.pi / 2)
    pf.mask(obj, lambda co: max(0.0, min(1.0, (co.z - (top - R * 0.2)) / (R * 0.15))))
    return obj


def _shards(ctx, stage, count, R, well, mats, whole):
    rnd = kit.rng(ctx, "shards", stage)
    out = []
    size, rim, span = SHARD
    for k in range(count):
        s = _shell("Shard%s%d" % (stage, k), R * size * (SHARD_SMALL if whole else 1.0), WALL, rim,
                   rnd.uniform(*span), 0.0, k + 0.5)
        pf.place(s, turn=rnd.uniform(0, pf.TAU), tilt=(rnd.uniform(-0.15, 0.15), -rnd.uniform(*SHARD_TILT)))
        a = rnd.uniform(-SHARD_SIDE, SHARD_SIDE)
        at = R * rnd.uniform(*(SHARD_RING if whole else SHARD_AT))
        # centred on its spot, resting on the pool's surface
        vs = [v.co for v in s.data.vertices]
        lo = [min(c[i] for c in vs) for i in range(3)]
        hi = [max(c[i] for c in vs) for i in range(3)]
        pf.place(s, at * math.cos(a) - (lo[0] + hi[0]) / 2, at * math.sin(a) - (lo[1] + hi[1]) / 2,
                 well["top"] + POOL_T * 0.5 - lo[2])
        s.data.materials.append(mats["choc"])
        out.append(s)
    return out


def _dish(ctx, stage, well, mats):
    R = (pf.stage_top(ctx, ctx.stages[0]) - well["top"]) * HIGH
    n = pf.portions_left(ctx, ctx.stages[0])
    (shell, cake_left, ice_left, shards) = STAGES[n - pf.portions_left(ctx, stage)]
    z0 = well["top"]
    rnd = kit.rng(ctx, "dish", stage)
    parts = []
    if shell is not None:
        sh = _shell("Shell%s" % stage, R, WALL, shell[0], shell[1], z0, 1.3)
        pf.place(sh, turn=math.pi)  # the broken side toward +x, the side the spoon came from
        sh.data.materials.append(mats["choc"])
        parts.append(sh)
    if cake_left > 0:
        a = pf.TAU * cake_left
        body, _ = pf.slab("Cake%s" % stage, R * CAKE_R, R * CAKE_H, a0=math.pi - a / 2, a1=math.pi + a / 2,
                          rings=6, wobble=0.02, bump=0.002, seed=2.0, z0=z0, edge_pow=12)
        pf.materials_of(body, [mats["cake"], mats["cake"]])
        parts.append(body)
    if ice_left > 0:
        r = R * ICE_R * (0.6 + 0.4 * ice_left)
        ice = kit.mound("Ice%s" % stage, r, r * (0.6 + 0.4 * ice_left), seed=4.0 + ice_left, bumps=0.15)
        pf.place(ice, -r * 0.2, 0.0, z0 + R * CAKE_H - 0.004)
        ice.data.materials.append(mats["ice"])
        parts.append(ice)
    e = pf.eaten(ctx, stage)
    pool = pf.blob("Pool%s" % stage, (R * 0.15 * e, 0.0), R * POOL_R * (1 + 0.15 * e), POOL_T, seed=0.6,
                   z0=z0 - POOL_T * 0.3, wobble=0.14 + 0.06 * e, rings=POOL_RINGS)
    pf.mask(pool, lambda co: 0.0)
    pool.data.materials.append(mats["caramel"])
    parts.append(pool)
    if ice_left < 1.0:
        swirl = pf.blob("Melt%s" % stage, (-R * 0.3, R * 0.2), R * (0.35 + 0.4 * (1 - ice_left)), POOL_T * 0.9,
                        seed=1.4, z0=z0 - POOL_T * 0.1, wobble=0.35, squash=(1.0, 0.45), turn=rnd.uniform(0, 3))
        pf.mask(swirl, lambda co: 1.0)
        swirl.data.materials.append(mats["caramel"])
        parts.append(swirl)
    if shell is None:
        for k in range(3):
            a = rnd.uniform(0, pf.TAU)
            sm = pf.blob("Smear%d" % k, (R * 0.9 * math.cos(a), R * 0.9 * math.sin(a)), R * 0.6, POOL_T * 0.8,
                         seed=k + 3.3, z0=z0 - POOL_T * 0.05, wobble=0.3, squash=(1.0, 0.2), turn=a + 1.3)
            pf.mask(sm, lambda co: 1.5)
            sm.data.materials.append(mats["caramel"])
            parts.append(sm)
        pts = [(rnd.uniform(-0.8, 0.8) * R, rnd.uniform(-0.8, 0.8) * R) for _ in range(6)]
        c = pf.crumbs("Crumbs", pts, 0.014, seed=1.0, z0=z0)
        c.data.materials.append(mats["cake"])
        parts.append(c)
    parts += _shards(ctx, stage, shards, R, well, mats, shell is not None and shell[1] >= 1.0)
    return pf.finish(parts, ctx.mesh_name("Dish", stage))


def build(ctx):
    plate, well = _plated.house_plate(ctx)
    out = [plate]
    mats = _mats(ctx)
    for s in ctx.stages:
        out.append(ctx.tag(_dish(ctx, s, well, mats), ROLE_SOLID, stages=[s],
                           maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS]))
    return out


def morsel_inside(dish):
    return _mats(dish)["cake"]


def morsel(dish, ctx, name):
    """A spoonful of the dome (pf.morsel_piece): a block of cake with a shard of the shell on it, a dab of ice cream
    and a caramel glaze, on z 0 in its own frame."""
    mats = _mats(dish)
    r = pf.piece_size(ctx, ctx.values["Models"]["Plated"][dish.item["variant"]["item"]]["Kind"])[0]
    cake, _ = pf.slab(name + "Cake", r, r * 0.45, rings=6, wobble=0.15, bump=0.002, seed=3.0, z0=0.0, edge_pow=10)
    cake.data.materials.append(mats["cake"])
    shard = _shell(name + "Shard", r * 1.2, WALL, 0.55, 0.12, 0.0, 2.0)
    pf.place(shard, tilt=(1.45, 0.0), turn=0.4, scale=0.75)
    lo = [min(v.co[i] for v in shard.data.vertices) for i in range(3)]
    hi = [max(v.co[i] for v in shard.data.vertices) for i in range(3)]
    pf.place(shard, r * 0.1 - (lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, r * 0.4 - lo[2])
    shard.data.materials.append(mats["choc"])
    ice = kit.mound(name + "Ice", r * 0.45, r * 0.3, seed=1.0, bumps=0.15, segments=32)
    pf.place(ice, -r * 0.35, r * 0.2, r * 0.5)
    ice.data.materials.append(mats["ice"])
    return pf.finish([cake, shard, ice], name)
