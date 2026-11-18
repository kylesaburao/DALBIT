"""Cloudline bingsu (shaved milk ice with injeolmi) on the house plate: a tall drift of feathery milk snow, its crown
dusted with roasted soybean powder, injeolmi rice cake cubes and sliced almonds over it. Each stage is one sculpt of
the whole dish: the drift lower and narrower with spoon hollows taken from the front (their faces frosty, flaked and a
little translucent: SKIN marks the untouched surface), the cubes and almonds fewer, and a milky melt pool spreading
round its foot, browner with powder as it goes. p0 is the melt pool, powder streaks and a
last almond slice."""
import math

import bmesh
import bpy

from lib import geometry
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from table import _kit as kit
from table import _plated
from table import _plated_food as pf

NAME = "ShavedIce"
REACH = 0.7  # the drift's foot radius over the well's flat radius
PEAK = 0.25  # a drift is peaked: its middle rises this share above the mound it starts from
BUMPS = 0.12  # the mound's lumps, a share of its height
SHRINK_R = 0.6  # the foot radius left at the last portion, a share of the full
CUBES = 8
CUBE = 0.034  # studs, an injeolmi cube's side
ALMONDS = 14
SCOOPS_PER = 2  # spoon hollows per portion eaten
POOL_T = 0.003
POOL_R = (0.55, 0.25)  # the melt pool's radius over the drift's foot: at the start, and added by the end
POOL_LAST = 0.32  # the finished melt's radius over the well's flat radius: a small milky puddle, not a sheet
POOL_WOBBLE = (0.2, 0.15)  # its outline's wobble: at the start, and added by the end (a broken edge)
POWDER = (0.1, 0.35, 0.45)  # the melt's powder tint (MASK): at the start, added by the end, the most (stays milky)
DROPS = 4  # drops run off the melt's edge by the end
STREAK = 0.15  # a finished streak's length over the well's flat radius
SKIN = "Skin"  # a point attribute: 1 on the drift as heaped, 0 on a spoon hollow's face (the cutter has none)
ICE_COLD = (226, 236, 244)  # shaved milk ice's cool white (no Kit colour names it)
ICY = 0.35  # the heaped ice's colour: the parts' food colour this far toward ICE_COLD
DUST = (0.42, 0.7, 0.85)  # the powder's cover: noise from, noise to, the most it covers (patchy, not a coat)
SPARKLE = (420.0, 0.05, 0.35)  # ice crystals catching light: cells per stud, density, value lift
CUT_BUMP = (230.0, 0.9, 0.004)  # a spooned face's flaked relief: cells per stud, strength, depth
CUT_ICE = (178, 192, 208)  # a spoon hollow's face: packed ice seen into, grey-blue (no Kit colour names it)
CUT_COVER = 0.8  # how far a hollow's face goes toward CUT_ICE: its base colour, so no light blows it out to white
DUST_FROM = 0.35  # the powder lies on the crown: from this share of the drift's height up
SCOOP_KEEP = 0.75  # a spoon hollow is skipped if it would leave less than this share of the drift's volume
ICE_ROUGH = 0.42
ICE_SSS = 0.15  # light through the ice: enough to soften it, not so much that thin edges glow white
DETAILS = (("whole dish", [0, 0.17, 0], 0.8, 35, 25), ("from above", [0, 0.17, 0], 0.8, 0, 85),
           ("ice and powder", [0.1, 0.25, 0], 0.3, 25, 35))


def _mats(ctx):
    ice = pf.food_material("MilkIce", pf.mix(pf.look(ctx, "Food"), ICE_COLD, ICY), ICE_ROUGH, sss=ICE_SSS)
    flake = pf.cup.noise(ice, 1.0, 160.0, detail=8.0, rough=0.7, distortion=0.6)
    pf.cup.bump(ice, flake, 0.9, 0.003, 1.0)
    pf.cup.speckle(ice, 1.0, 300.0, 0.15, value=0.08, sat=-0.3)
    pf.cup.speckle(ice, 1.0, SPARKLE[0], SPARKLE[1], value=SPARKLE[2], sat=-0.4)
    # pale icy patches where the milk ice shows through
    pf.cup.shift(ice, pf.cup.remap(ice, pf.cup.noise(ice, 1.0, 9.0, detail=3.0), 0.35, 0.5, 1.0, 0.0, smooth=True),
                 value=0.06, sat=-0.25)
    # the spoon hollows: cooler, flaked, a little see-through
    sk = ice.node_tree.nodes.new("ShaderNodeAttribute")
    sk.attribute_name = SKIN
    cut = pf.cup.math_op(ice, "SUBTRACT", 1.0, sk.outputs["Fac"])
    pf.blend(ice, CUT_ICE, pf.cup.math_op(ice, "MULTIPLY", cut, CUT_COVER))
    pf.cup.bump(ice, pf.cup.math_op(ice, "MULTIPLY", cut, pf.cup.noise(ice, 1.0, CUT_BUMP[0], detail=10.0,
                                                                     distortion=0.8)), CUT_BUMP[1], CUT_BUMP[2], 1.0)
    dust = pf.cup.noise(ice, 1.0, 35.0, detail=5.0)
    fac = pf.cup.math_op(ice, "MULTIPLY", pf.mask_socket(ice), pf.cup.remap(ice, dust, DUST[0], DUST[1], 0.0, DUST[2]))
    pf.blend(ice, pf.ACCENT["Injeolmi"], fac)
    cake = pf.food_material("RiceCake", pf.ACCENT["Injeolmi"], 0.8)
    pf.surface(cake, 120.0, 0.12, bump=0.6, depth=0.001)
    almond = pf.food_material("Almond", pf.ACCENT["Almond"], 0.65)
    pf.surface(almond, 90.0, 0.08, stretch=(3.0, 1.0, 1.0))
    pf.by_mask(almond, value=-0.45, sat=0.35)
    pool = pf.food_material("MilkPool", pf.ACCENT["CondensedMilk"], 0.1)
    pf.surface(pool, 30.0, 0.04)
    pf.blend(pool, pf.ACCENT["Injeolmi"], pf.cup.math_op(pool, "MULTIPLY", pf.mask_socket(pool),
                                                          pf.cup.noise(pool, 1.0, 40.0)))
    return {"ice": ice, "cake": cake, "almond": almond, "pool": pool}


def _dims(ctx, well, stage):
    """(foot radius, mound height) at a stage: the radius shrinks by portions eaten; the height follows the stage's
    parts box, so the drift's peak plus a cube on it reach the box's top."""
    n = pf.portions_left(ctx, ctx.stages[0])
    t = (n - pf.portions_left(ctx, stage)) / max(1, n - 1)
    r = well["r"] * REACH * (1 - (1 - SHRINK_R) * t)
    room = pf.stage_top(ctx, stage) - well["top"] - CUBE
    return r, max(room, CUBE) / ((1 + PEAK) * (1 + BUMPS / 2))


def _volume(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    v = bm.calc_volume(signed=True)
    bm.free()
    return v


def _scoop(obj, cutter):
    """Takes a spoon hollow (cutter) out of the drift, unless the cut would gut it (an exact boolean on a lumpy mound
    can go wrong): then the drift is left as it was."""
    before = obj.data.copy()
    vol = _volume(obj)
    pf.subtract(obj, cutter)
    after = _volume(obj)
    if after * vol <= 0 or abs(after) < abs(vol) * SCOOP_KEEP:
        print("%s: a spoon hollow skipped (volume %.6f -> %.6f)" % (obj.name, vol, after))
        cut = obj.data
        obj.data = before
        bpy.data.meshes.remove(cut)
    else:
        bpy.data.meshes.remove(before)


def _drift(name, ctx, stage, well, mats):
    r, h = _dims(ctx, well, stage)
    n = pf.portions_left(ctx, ctx.stages[0])
    left = pf.portions_left(ctx, stage)
    obj = kit.mound(name, r, h, seed=3.0 + left * 0.37, bumps=BUMPS, segments=96)
    for v in obj.data.vertices:
        if v.co.z > 0:
            v.co.z += 0.004 * pf.n3(v.co.x * 90, v.co.y * 90, v.co.z * 90)
    # a drift is peaked, not a dome
    for v in obj.data.vertices:
        rr = math.hypot(v.co.x, v.co.y) / r
        v.co.z *= 1 + PEAK * (1 - rr) ** 2
    pf.place(obj, z=well["top"])
    skin = obj.data.attributes.new(SKIN, "FLOAT", "POINT")
    for d in skin.data:
        d.value = 1.0
    obj.data.materials.append(mats["ice"])
    rnd = kit.rng(ctx, "scoop", stage)
    for k in range(SCOOPS_PER * (n - left)):
        a = rnd.uniform(-1.0, 1.0)
        rad = r * rnd.uniform(0.25, 0.4)
        at = r * rnd.uniform(0.55, 0.95)
        _scoop(obj, pf.ellipsoid((at * math.cos(a), at * math.sin(a), well["top"] + h * rnd.uniform(0.4, 0.85)),
                                      (rad, rad * 0.8, rad * 0.7), segments=18, rings=10))

    def dusted(co):
        z = (co.z - well["top"]) / max(h, 1e-6)
        outer = r * math.sqrt(max(0.0, 1 - min(1.0, z) ** 2)) * 0.8
        if math.hypot(co.x, co.y) < outer - 0.01:
            return 0.0
        return min(1.0, max(0.0, (z - DUST_FROM) / 0.35))
    pf.mask(obj, dusted)
    return obj, r, h


def _surface_z(obj, x, y):
    """The drift's top at (x, y), by the highest vertex nearby."""
    best = None
    for v in obj.data.vertices:
        if abs(v.co.x - x) < 0.02 and abs(v.co.y - y) < 0.02:
            best = v.co.z if best is None else max(best, v.co.z)
    return best


def _toppings(ctx, stage, well, mats, drift, r, h):
    n = pf.portions_left(ctx, ctx.stages[0])
    left = pf.portions_left(ctx, stage)
    rnd = kit.rng(ctx, "top", stage)
    parts = []
    k_cubes = max(0, round(CUBES * left / n))
    for k in range(k_cubes):
        a, at = rnd.uniform(0, pf.TAU), r * rnd.uniform(0.0, 0.55)
        x, y = at * math.cos(a), at * math.sin(a)
        z = _surface_z(drift, x, y)
        if z is None:
            continue
        c = kit.piece("Cube%s%d" % (stage, k), (CUBE * rnd.uniform(0.85, 1.15), CUBE, CUBE * rnd.uniform(0.8, 1.0)),
                      CUBE * 0.22)
        geometry.apply_modifiers(c)
        pf.place(c, x, y, z + CUBE * 0.25, turn=rnd.uniform(0, pf.TAU),
                 tilt=(rnd.uniform(-0.4, 0.4), rnd.uniform(-0.4, 0.4)))
        c.data.materials.append(mats["cake"])
        parts.append(c)
    k_alm = max(0, round(ALMONDS * left / n))
    for k in range(k_alm):
        a, at = rnd.uniform(0, pf.TAU), r * rnd.uniform(0.0, 0.7)
        x, y = at * math.cos(a), at * math.sin(a)
        z = _surface_z(drift, x, y)
        if z is None:
            continue
        parts.append(_almond("Alm%s%d" % (stage, k), x, y, z + 0.002, rnd, mats))
    return parts


def _almond(name, x, y, z, rnd, mats):
    s = geometry.cylinder(name, 0.011, 0.002, segments=16)
    for v in s.data.vertices:
        v.co.x *= 1.9 * (1 + 0.3 * v.co.x / 0.011)
    pf.mask(s, lambda co: 1.0 if math.hypot(co.x / 1.9, co.y) > 0.0095 else 0.0)
    pf.place(s, x, y, z, turn=rnd.uniform(0, pf.TAU), tilt=(rnd.uniform(-0.6, 0.6), rnd.uniform(-0.6, 0.6)))
    s.data.materials.append(mats["almond"])
    return s


def _pool(ctx, stage, well, mats, r):
    e = pf.eaten(ctx, stage)
    rnd = kit.rng(ctx, "pool", stage)
    base = r * (POOL_R[0] + POOL_R[1] * e) if stage != ctx.stages[-1] else well["r"] * POOL_LAST
    pool = pf.blob("Pool%s" % stage, (0.0, 0.0), base, POOL_T * (0.6 + 0.4 * e), seed=0.8,
                   z0=well["top"] - POOL_T * 0.3, wobble=POOL_WOBBLE[0] + POOL_WOBBLE[1] * e)
    tint = min(POWDER[2], POWDER[0] + POWDER[1] * e)
    pf.mask(pool, lambda co: tint)
    pool.data.materials.append(mats["pool"])
    parts = [pool]
    # the melt's broken edge: drops run off it
    for k in range(int(DROPS * e)):
        a = rnd.uniform(0, pf.TAU)
        at = base * rnd.uniform(1.0, 1.25)
        d = pf.blob("Drop%s%d" % (stage, k), (at * math.cos(a), at * math.sin(a)), base * rnd.uniform(0.08, 0.16),
                    POOL_T * 0.5, seed=k * 1.9 + 0.3, z0=well["top"] - POOL_T * 0.2, wobble=0.3)
        pf.mask(d, lambda co: tint)
        d.data.materials.append(mats["pool"])
        parts.append(d)
    if stage == ctx.stages[-1]:
        parts.append(_almond("AlmLast", well["r"] * 0.3, -well["r"] * 0.2, well["top"] + POOL_T * 1.5, rnd, mats))
        for k in range(3):
            a = rnd.uniform(0, pf.TAU)
            st = pf.blob("Streak%d" % k, (well["r"] * 0.3 * math.cos(a), well["r"] * 0.3 * math.sin(a)),
                         well["r"] * STREAK, POOL_T * 0.6, seed=k + 2.2, z0=well["top"] - POOL_T * 0.1, wobble=0.3,
                         squash=(1.0, 0.18), turn=a + 1.4)
            pf.mask(st, lambda co: POWDER[2])
            st.data.materials.append(mats["pool"])
            parts.append(st)
    return parts


def build(ctx):
    plate, well = _plated.house_plate(ctx)
    out = [plate]
    mats = _mats(ctx)
    for s in ctx.stages:
        parts = []
        r = _dims(ctx, well, s)[0]
        if pf.portions_left(ctx, s) > 0:
            drift, r, h = _drift("Drift%s" % s, ctx, s, well, mats)
            parts = [drift] + _toppings(ctx, s, well, mats, drift, r, h)
        parts += _pool(ctx, s, well, mats, r)
        dish = pf.finish(parts, ctx.mesh_name("Dish", s))
        out.append(ctx.tag(dish, ROLE_SOLID, stages=[s], maps=[MAP_COLOR, MAP_NORMAL],
                           uniform={MAP_ROUGHNESS: ICE_ROUGH}))
    return out


def morsel_inside(dish):
    return _mats(dish)["ice"]


def morsel(dish, ctx, name):
    """A spoonful of the shaved ice (pf.morsel_piece): a feathery lump, powder-dusted on top, an injeolmi cube on
    it, on z 0 in its own frame."""
    mats = _mats(dish)
    r = pf.piece_size(ctx, ctx.values["Models"]["Plated"][dish.item["variant"]["item"]]["Kind"])[0]
    lump = kit.mound(name + "Ice", r, r * 1.1, seed=5.5, bumps=0.18, segments=48)
    for v in lump.data.vertices:
        if v.co.z > 0:
            v.co.z += 0.003 * pf.n3(v.co.x * 90, v.co.y * 90, v.co.z * 90)
    pf.mask(lump, lambda co: min(1.0, max(0.0, co.z / (r * 1.1) - 0.3) / 0.4))
    skin = lump.data.attributes.new(SKIN, "FLOAT", "POINT")  # heaped ice: a bite's cut face (no Skin) is the frosty one
    for d in skin.data:
        d.value = 1.0
    lump.data.materials.append(mats["ice"])
    cube = kit.piece(name + "Cube", (CUBE * 0.8, CUBE * 0.8, CUBE * 0.7), CUBE * 0.2)
    geometry.apply_modifiers(cube)
    pf.place(cube, r * 0.15, 0.0, r * 1.0, turn=0.5, tilt=(0.3, 0.2))
    cube.data.materials.append(mats["cake"])
    return pf.finish([lump, cube], name)
