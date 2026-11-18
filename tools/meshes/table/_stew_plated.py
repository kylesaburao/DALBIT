"""The stews ladled onto the house plate (FoodModels.plated with a stew's FoodItem, brief 72 items 9 and 11): the dump
lays each as the house plate with a pile (Kit.Food.Models.Plated: the jjigae as cube pieces in the stew's finish, the
gyeran-jjim as round ones) eaten in Portions.Dish.Plate portions, p6..p0. So these are plates, modelled as the stew's
solids heaped on the plate in a thin film of its broth (the egg as soft pale spoonfuls in a film of its own whey).

- The plate is m2's HousePlate (table/_plated.house_plate: one own_maps mesh every plated item shares).
- Each stage is one mesh in the item's atlas. Each of the dump's Food pieces still shown at that stage becomes a
  bundle of the stew's solids (_stew.stack: a chunk of tofu or potato with a slice on it, kimchi folded over pork),
  fitted to that cube's plan size and height and set on the cube's own bottom, so the pile empties top first as
  setLevel hides it. A stew of sheets (LOOK "plate_heap": kimchi) is instead a heap of its leaves shaped over the
  cubes' tops, with bundles on its surface. Each stage's pile is then scaled to the parts box's height, each stage a
  visible step (PILE_STEP) below the one before. The broth film spreads over the parts' Juice disc with a darker edge
  while the dump shows it, the Smear while it shows that, and at p0 that smear dried with a scrap left in it (item 11).
- Its UVs are laid fresh by the pipeline (_stew.fresh_uv), as the pot's stages are.
- The colours and solids are the stew's own look (the stew_* module's LOOK), so the plate matches the pot; the
  plated egg is the custard's pale, glossy inside (the pot shows its browned skin), with scallion and sesame on it.
"""
import math
import random

import mathutils
from mathutils import noise

from items import _cup_kit as cup
from items._cup_kit import shade
from lib import geometry
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from table import _kit as kit
from table import _plated, _solids, _stew
from table import _shade as sh
from table import spill

FOOD = "Food"
JUICE = "Juice"
SMEAR = "Smear"
POOL_T = 0.005  # studs, the broth film's depth on the plate
POOL_SHARE = 0.92  # the film's radius over the parts Juice disc's: it spreads nearly as far, short of the rim
POOL_CELL = 0.015  # studs, the film's height-field grid (a flat film needs few triangles)
SMEAR_T = 0.0015  # studs, a smear's film
POOL_LOBES = 4  # extra discs round the pool's edge: a ladled pool is never round
POOL_LOBE = (0.35, 0.75, 0.25)  # a lobe's radius share, its centre's reach share, the pool's shrink to fit them
POOL_EDGE = (0.7, 0.15, -0.22, 0.2)  # the film's edge: from this share of its depth down to this, value, saturation
SMEAR_DRAG = (2.2, 0.35)  # a smear dragged by the spoon: length over width, discs along it share of its radius
SMEAR_DISCS = 5
POOL_ROUGH = 0.06
DRY_ROUGH = 0.55
DRY_VALUE = 0.6  # a dried smear's colour value over the broth's
MOTTLE = (40.0, 0.1)  # cells per stud, value swing
STREAK_STRETCH = (1.0, 0.25, 1.0)  # a dried smear's streaks run one way (the spoon's drag)
DRY_RELIEF = 0.0003  # studs
SCRAP = "scallion"  # the bit left in the dried smear
LIFT = 0.002  # studs a bundle sits above the cube bottom it rests on
PILE_STEP = 0.012  # studs each stage's pile stands at least below the one before (the parts repeat some heights)

# A heap (LOOK "plate_heap": its leaf and rib solids): a height field over the cubes' tops in the leaf's material
# streaked with rib, with bundles on it.
HEAP_SPREAD = 0.75  # a cube's mound reaches at least this many times its size out from its centre
HEAP_SLOPE = 1.0  # and at least this many times its height: a heap of leaves slumps (about 45 degrees), no spires
HEAP_BLEND = 0.015  # studs: the mounds merge with a little smoothing, each still its own lump
HEAP_REACH = 0.6  # the heap's disc reaches this many times a cube's size past the farthest mound
HEAP_RINGS, HEAP_SEGMENTS = 24, 56
HEAP_TUCK = 0.003  # studs the heap's skirt sits under the plate's well top, so no seam shows
HEAP_LUMPS = (7.0, 0.018)  # cycles per stud, studs: lumps that break up the heap's outline
HEAP_FOLDS = (20.0, 0.012)  # leaf folds over the heap (ridged noise): cycles per stud, studs
FILM_LIFT = 0.0005  # studs a film on the plate stands off the well top, so its thin edge never meets the glaze
HEAP_SURFACE = 0.6  # a cube whose top is within this share of its size of the heap's surface gets a bundle
HEAP_PIECE = 1.7  # a surface bundle's plan size over its cube's (leaves lie spread)
HEAP_WELL = 0.7  # the heap stays within this share of the plate's flat well from its centre: a ring of the broth
# film shows round it, and a cube farther out lies in the film as a loose piece
HEAP_MIN = 0.3  # a mound narrower than this share of its cube's size is dropped (its cube lies in the film)
HEAP_RIB = (25.0, (0.66, 0.72), (1.0, 0.12, 1.0))  # thin rib streaks over the heap: cells per stud, noise band, stretch
HEAP_RIB_WARM = ("Palette.Brass", 0.3, 0.25)  # the rib's colour: toward this by this share, then toward the leaf by
# this share (a napa rib in chili paste is pale yellow-white flushed red, never grey)
HEAP_SHEEN = (10.0, (0.4, 0.7))  # an uneven, mostly satin sheen: cells per stud, roughness range
PLATE_TOFU = ("Palette.Brass", 0.25)  # plated tofu warms toward this by this share (the pot's tofu, under the stew)
HEAP_RELIEF = (40.0, 0.0015)  # fine leaf creases: cells per stud, studs
HEAP_SINK = 0.4  # a surface bundle sinks this share of its height into the heap

# A bundle per parts cube: a body (a chunk, or a sheet folded over another), with a thin slice on top now and then.
CHUNKS = ("tofu", "tofu_slab", "potato")
SHEETS = ("kimchi", "pork")
TOPPED = 0.4  # the share of chunk bundles with a thin slice (zucchini, onion, chili, scallion) on top
FILL = 0.92  # a bundle fills this share of its cube's height, so the layer above rests on it
STRETCH = (0.7, 2.2)  # the most a bundle is squashed or stretched to its cube's height

# The plated egg: soft spoonfuls of the custard's inside.
EGG_RISE = 0.55  # a spoonful's height over the parts piece's radius: a soft slump
EGG_SPREAD = 1.1  # a spoonful slumps wider than the parts piece
WHEY = (0.6, 0.4, 0.4)  # the whey film under the egg: its colour toward Ceramic from the custard, its depth over
# POOL_T, its roughness (not mirror-bright: a near-white mirror shows the sky's blue)
EGG_DRY = (0.95, 0.5)  # the dried egg smear at p0: the custard's value scale, roughness
EGG_SMEAR_EDGE = 0.03  # studs over which an egg smear or whey film thins to nothing: a soft edge, faded into the plate
EGG_SCALLION = 0.5  # the share of spoonfuls with a scallion ring on top
GARNISH_SCALE = 0.6  # the egg's scallion is chopped finer (as on the pot's dome)
SESAME = 2  # sesame seeds on a garnished spoonful
SEED_SHAPE = (0.012, 0.006, 0.003)  # studs, a sesame seed (as on the pot's dome)


def _blender(pos):
    return pos[0], -pos[2], pos[1]


def _food(ctx, stage):
    """(x, y, bottom, size, height, top) of each Food piece at the stage, Blender plan axes; top is the piece's
    highest point as it lies (tilted)."""
    out = []
    for p in ctx.find(FOOD, stage):
        x, y, z = _blender(p["cf"]["pos"])
        size = max(p["size"])
        h = p["size"][0] if p["shape"] == "Cylinder" else p["size"][1]
        reach = sum(abs(p["cf"]["rot"][1][j]) * p["size"][j] / 2 for j in range(3))
        out.append((x, y, z - h / 2, size, h, z + reach))
    return out


def _targets(ctx, top):
    """Each stage's pile height: the parts box's top, at least PILE_STEP under the stage before (a stage with no Food
    gets None)."""
    out, last = {}, None
    for stage in ctx.stages:
        if not ctx.find(FOOD, stage):
            out[stage] = None
            continue
        t = ctx.stage(stage)["box"]["max"][1]
        if last is not None:
            t = min(t, last - PILE_STEP)
        out[stage] = max(t, top + PILE_STEP)
        last = out[stage]
    return out


def _fit_height(objs, top, target):
    """Scales the pile's objects (each moved only in z or turned about z) about the well top so its highest point is
    the stage's target."""
    hi = max(o.location.z + max(v.co.z for v in o.data.vertices) for o in objs)
    f = (target - top) / max(hi - top, 1e-6)
    for o in objs:
        o.data.transform(mathutils.Matrix.Diagonal((1.0, 1.0, f, 1.0)))
        o.location.z = top + (o.location.z - top) * f


def _smax(a, b, k):
    """A smooth maximum of a and b, blending over k."""
    h = max(k - abs(a - b), 0.0) / k
    return max(a, b) + h * h * k / 4


def _heap_material(ctx, keys, broth, stain):
    """The heap's surface: the leaf's material (keys[0]) with pale rib streaks (keys[1]'s colour), an uneven sheen and
    fine creases, so it reads as leaves heaped in sauce."""
    leaf, rib = keys
    mat = _solids.material(ctx, leaf, broth, stain)
    freq, band, stretch = HEAP_RIB
    streak = cup.remap(mat, cup.noise(mat, sh.UNIT, freq, detail=2.0, stretch=stretch), *band, 0.0, 1.0, smooth=True)
    rib_c = sh.blend(_solids.colour(ctx, rib, broth, stain), sh.rgb(ctx, HEAP_RIB_WARM[0]), HEAP_RIB_WARM[1])
    rib_c = sh.blend(rib_c, _solids.colour(ctx, leaf, broth, stain), HEAP_RIB_WARM[2])
    sh.base(mat, sh.mix(mat, streak, cup._base(mat), rib_c))
    sheen = cup.remap(mat, cup.noise(mat, sh.UNIT, HEAP_SHEEN[0], detail=2.0), 0.3, 0.7, *HEAP_SHEEN[1])
    mat.node_tree.links.new(sheen, cup.principled(mat).inputs["Roughness"])
    cup.bump(mat, cup.noise(mat, sh.UNIT, HEAP_RELIEF[0], detail=3.0), 1.0, HEAP_RELIEF[1], sh.UNIT)
    return mat


def _heap(name, food, top, limit, mat):
    """The heap over the cubes: (object, height(x, y)). Each cube raises a rounded mound to its top, as wide as a
    slumped heap that tall but within `limit` of the plate's centre; the mounds merge smoothly, with soft lumps and
    leaf folds, and the skirt tucks under the well top (and is pulled in to the limit)."""
    mounds = []
    for fx, fy, _, size, _, ftop in food:
        r = min(max(size * HEAP_SPREAD, (ftop - top) * HEAP_SLOPE), limit - math.hypot(fx, fy))
        if r >= size * HEAP_MIN:
            mounds.append((fx, fy, r, ftop))
    if not mounds:
        return None, lambda x, y: top
    cx = sum(m[0] for m in mounds) / len(mounds)
    cy = sum(m[1] for m in mounds) / len(mounds)
    reach = max(math.hypot(m[0] - cx, m[1] - cy) + m[2] for m in mounds)
    lump = mathutils.Vector((3.3, 1.7, 0.6))
    fold = mathutils.Vector((-2.1, 4.4, 1.9))

    def height(x, y):
        z = 0.0
        for fx, fy, r, ftop in mounds:
            t = math.hypot(x - fx, y - fy) / r
            if t < 1.0:
                z = _smax(z, (ftop - top) * math.sqrt(1 - t * t), HEAP_BLEND)
        if z <= 0.0:
            return top - HEAP_TUCK
        p = mathutils.Vector((x, y, 0.0))
        rise = min(z / HEAP_BLEND, 1.0)  # the lumps and folds fade out toward the heap's foot
        z += rise * HEAP_LUMPS[1] * noise.noise(p * HEAP_LUMPS[0] + lump)
        z += rise * HEAP_FOLDS[1] * (1 - abs(noise.noise(p * HEAP_FOLDS[0] + fold)))
        return top + z

    obj = _stew.polar(name, reach, HEAP_RINGS, HEAP_SEGMENTS, lambda x, y: height(x + cx, y + cy))
    for v in obj.data.vertices:  # the skirt stays inside the well
        rr = math.hypot(v.co.x + cx, v.co.y + cy)
        if rr > limit:
            k = limit / rr
            v.co.x, v.co.y = (v.co.x + cx) * k - cx, (v.co.y + cy) * k - cy
    obj.location = (cx, cy, 0.0)
    obj.data.materials.append(mat)
    return obj, height


def _pool(name, piece, rnd, t, meniscus=spill.MENISCUS):
    x, y, _ = _blender(piece["cf"]["pos"])
    r = piece["size"][1] / 2 * POOL_SHARE * (1 - POOL_LOBE[2])
    blobs = [(x, y, r)]
    for _ in range(POOL_LOBES):
        a = rnd.uniform(0, 2 * math.pi)
        blobs.append((x + r * POOL_LOBE[1] * math.cos(a), y + r * POOL_LOBE[1] * math.sin(a), r * POOL_LOBE[0]))
    return spill.puddle(name, blobs, t, cell=POOL_CELL, meniscus=meniscus)


def _smear(name, piece, rnd, t, meniscus=spill.MENISCUS):
    x, y, _ = _blender(piece["cf"]["pos"])
    r = piece["size"][1] / 2
    a = rnd.uniform(0, 2 * math.pi)
    w = r / SMEAR_DRAG[0]
    blobs = [(x + (k / (SMEAR_DISCS - 1) - 0.5) * 2 * r * math.cos(a) * (1 - SMEAR_DRAG[1]),
              y + (k / (SMEAR_DISCS - 1) - 0.5) * 2 * r * math.sin(a) * (1 - SMEAR_DRAG[1]),
              w * (1 - 0.5 * abs(k / (SMEAR_DISCS - 1) - 0.5))) for k in range(SMEAR_DISCS)]
    return spill.puddle(name, blobs, t, meniscus=meniscus)


def _film(name, colour, rough, top, t, fade=None):
    """A film's material: an oily mottle, and at its edge (where it thins, top + t down to top) either a darker, more
    saturated rim (a sauce) or a soft fade into `fade` (the plate's colour: a soft-edged smear)."""
    mat = sh.new(name, colour, rough)
    edge = cup.height(mat, sh.UNIT, top + t * POOL_EDGE[0], top + t * POOL_EDGE[1])
    if fade is None:
        cup.mottle(mat, sh.UNIT, MOTTLE[0], MOTTLE[1])
        cup.shift(mat, edge, value=POOL_EDGE[2], sat=POOL_EDGE[3])
    else:
        sh.base(mat, sh.mix(mat, edge, colour, fade))
        cup.mottle(mat, sh.UNIT, MOTTLE[0], MOTTLE[1] / 2)
    return mat


def _liquid_mats(ctx, colour, top, t):
    """The broth film (glossy, a darker edge) and the dried smear (dull and streaked)."""
    wet = _film("PlatePool", colour, POOL_ROUGH, top, t)
    dry = sh.new("PlateDried", sh.tone(colour, DRY_VALUE), DRY_ROUGH)
    cup.mottle(dry, sh.UNIT, MOTTLE[0], MOTTLE[1] * 2, stretch=STREAK_STRETCH)
    cup.bump(dry, cup.noise(dry, sh.UNIT, MOTTLE[0] * 4, stretch=STREAK_STRETCH), 1.0, DRY_RELIEF, sh.UNIT)
    return wet, dry


def _egg_mats(ctx, custard, top, t):
    """The whey film under the egg and the dried egg smear: pale cream, each fading softly into the plate."""
    plate = sh.rgb(ctx, _solids.CERAMIC)
    wet = _film("PlateWhey", sh.blend(custard, plate, WHEY[0]), WHEY[2], top, t, fade=plate)
    dry = _film("PlateEggDried", sh.tone(custard, EGG_DRY[0]), EGG_DRY[1], top, SMEAR_T, fade=plate)
    return wet, dry


def _bundle_kinds(kinds, rnd):
    """A bundle's solids bottom to top, drawn from the stew's solids (weighted by their counts)."""
    kind = kinds[rnd.randrange(len(kinds))]
    chunks = [k for k in kinds if k in CHUNKS]
    sheets = [k for k in kinds if k in SHEETS]
    thins = [k for k in kinds if k not in CHUNKS and k not in SHEETS]
    if kind in SHEETS:
        return [kind, sheets[rnd.randrange(len(sheets))]]
    if kind in CHUNKS:
        return [kind] + ([thins[rnd.randrange(len(thins))]] if thins and rnd.random() < TOPPED else [])
    bodies = chunks or sheets
    return [bodies[rnd.randrange(len(bodies))], kind]


def _fit(obj, x, y, base, size, h, yaw):
    """Scales a bundle (centred, resting on z 0) to the cube's plan size and FILL of its height h (None: its own
    proportions), turns it by yaw and sets it on base at (x, y)."""
    vs = [v.co for v in obj.data.vertices]
    span = max(max(c[i] for c in vs) - min(c[i] for c in vs) for i in (0, 1))
    k = size / max(span, 1e-6)
    tall = max(c[2] for c in vs) * k
    kz = k if h is None else k * min(max(h * FILL / max(tall, 1e-6), STRETCH[0]), STRETCH[1])
    obj.data.transform(mathutils.Matrix.Diagonal((k, k, kz, 1.0)))
    obj.data.transform(mathutils.Matrix.Rotation(yaw, 4, "Z"))
    obj.location = (x, y, base + LIFT)


def _inside(obj, r):
    """Moves obj (placed by its location, turned only about z) in toward the plate's centre until all of it lies
    within r: food stays inside the well."""
    m = obj.location
    reach = max(math.hypot(v.co.x + m.x, v.co.y + m.y) for v in obj.data.vertices)
    d = math.hypot(m.x, m.y)
    if reach > r and d > 0:
        k = max(d - (reach - r), 0.0) / d
        obj.location.x, obj.location.y = m.x * k, m.y * k


def _egg_spoonful(name, size, lk, mat, pot, rnd):
    """A soft spoonful of custard, now and then with a fine scallion ring and sesame seeds on it."""
    r = size / 2 * EGG_SPREAD
    o = _solids.scoop(name, r, r * EGG_RISE, mat, rnd)
    if rnd.random() >= EGG_SCALLION:
        return o
    top = max(v.co.z for v in o.data.vertices)
    bits = [o]
    g = _solids.make("scallion", lk, pot, rnd, name + "Green", scale=GARNISH_SCALE)[0]
    g.location = (rnd.uniform(-0.3, 0.3) * r, rnd.uniform(-0.3, 0.3) * r, top * 0.95)
    bits.append(g)
    for i in range(SESAME):
        s = geometry.sphere("%sSeed%d" % (name, i), 1.0, segments=8)
        geometry.apply_modifiers(s)
        s.data.transform(mathutils.Matrix.Diagonal((*SEED_SHAPE, 1.0)))
        s.data.materials.append(lk["seed"])
        a = rnd.uniform(0, 2 * math.pi)
        s.location = (0.45 * r * math.cos(a), 0.45 * r * math.sin(a), top * 0.85)
        s.rotation_euler = (0.0, 0.0, rnd.uniform(0, math.pi))
        bits.append(s)
    return geometry.join(name, bits)


def build(ctx, look):
    plate, well = _plated.house_plate(ctx)
    out = [plate]
    pot = ctx.values["Models"]["Pot"]
    colour = _stew._colour(ctx, look["broth"])
    lk = _solids.looks(ctx, colour, look.get("stain", 0.0))
    egg = look["kind"] == "egg"
    heap_key = look.get("plate_heap")
    heap_mat = _heap_material(ctx, heap_key, colour, look.get("stain", 0.0)) if heap_key else None
    if heap_key:  # the tofu on the heap: warmed toward the pot's look
        tofu = sh.blend(_solids.colour(ctx, "tofu", colour, look.get("stain", 0.0)), sh.rgb(ctx, PLATE_TOFU[0]),
                        PLATE_TOFU[1])
        lk["tofu"] = _solids.material_rgb(ctx, "tofu", tofu)
    top = well["top"]
    if egg:
        egg_mat = _stew.custard(ctx, look)
        pool_t = POOL_T * WHEY[1]
        wet, dry = _egg_mats(ctx, _stew.custard_colour(ctx, look), top + FILM_LIFT, pool_t)
    else:
        pool_t = POOL_T
        wet, dry = _liquid_mats(ctx, colour, top + FILM_LIFT, pool_t)
    kinds = [kind for kind, count in look["solids"] for _ in range(count)]
    targets = _targets(ctx, top)
    last_smear = None
    for stage in ctx.stages:
        parts, pile = [], []
        rnd = kit.rng(ctx, "liquid", stage)
        juice = ctx.find(JUICE, stage)
        smear = ctx.find(SMEAR, stage)
        floor = top + FILM_LIFT + (pool_t if juice else 0.0)
        if juice:
            pool = _pool(ctx.mesh_name("Pool", stage), juice[0], rnd, pool_t,
                         EGG_SMEAR_EDGE / pool_t if egg else spill.MENISCUS)
            pool.location.z = top + FILM_LIFT
            pool.data.materials.append(wet)
            parts.append(pool)
        if smear:
            last_smear = smear[0]
        sm = smear[0] if smear else last_smear
        if sm is not None and (smear or not ctx.find(FOOD, stage)):
            s = _smear(ctx.mesh_name("Smear", stage), sm, rnd, SMEAR_T,
                       EGG_SMEAR_EDGE / SMEAR_T if egg else spill.MENISCUS)
            s.location.z = floor if smear else top + FILM_LIFT
            s.data.materials.append(wet if smear else dry)
            parts.append(s)
        food = _food(ctx, stage)
        height = None
        if food and heap_key:
            heap, height = _heap(ctx.mesh_name("Heap", stage), food, top, well["r"] * HEAP_WELL, heap_mat)
            if heap is not None:
                pile.append(heap)
        for i, (x, y, bottom, size, h, ftop) in enumerate(food):
            r_i = random.Random("%s/%.3f/%.3f" % (ctx.id, x, y))  # the same piece draws the same in every stage
            name = ctx.mesh_name("Piece", stage, i)
            if egg:
                o = _egg_spoonful(name, size, lk, egg_mat, pot, r_i)
                o.rotation_euler = (0.0, 0.0, r_i.uniform(0, 2 * math.pi))
                o.location = (x, y, max(bottom, floor) - min(v.co.z for v in o.data.vertices) + LIFT)
            elif height is not None:
                surface = height(x, y)
                if ftop < surface - size * HEAP_SURFACE:
                    continue  # buried in the heap
                o = _stew.stack(_bundle_kinds(kinds, r_i), lk, pot, r_i, name)
                _fit(o, x, y, 0.0, size * HEAP_PIECE, None, r_i.uniform(0, 2 * math.pi))
                o.location.z = max(surface - HEAP_SINK * max(v.co.z for v in o.data.vertices), floor)
                _inside(o, well["r"])
            else:
                o = _stew.stack(_bundle_kinds(kinds, r_i), lk, pot, r_i, name)
                _fit(o, x, y, max(bottom, floor), size, h, r_i.uniform(0, 2 * math.pi))
            pile.append(o)
        if pile:
            _fit_height(pile, top, targets[stage])
        parts += pile
        if not food and not smear and last_smear is not None and not egg:
            x, y, _ = _blender(last_smear["cf"]["pos"])
            o = _solids.make(SCRAP, lk, pot, random.Random(ctx.id + "/scrap"), ctx.mesh_name("Scrap", stage))[0]
            o.location = (x, y, top + SMEAR_T - min(v.co.z for v in o.data.vertices))
            parts.append(o)
        if not parts:
            continue
        obj = geometry.join(ctx.mesh_name(stage), parts) if len(parts) > 1 else parts[0]
        obj.name = obj.data.name = ctx.mesh_name(stage)
        _stew.fresh_uv(obj)
        shade(obj)
        out.append(ctx.tag(obj, ROLE_SOLID, stages=[stage], maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS]))
    return out
