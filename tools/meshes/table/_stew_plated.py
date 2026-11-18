"""The stews ladled onto the house plate (FoodModels.plated with a stew's FoodItem, brief 72 items 9 and 11): the dump
lays each as the house plate with a pile (Kit.Food.Models.Plated: the jjigae as cube pieces in the stew's finish, the
gyeran-jjim as round ones) eaten in Portions.Dish.Plate portions, p6..p0. So these are plates, modelled as the stew's
solids heaped on the plate in a thin film of its broth (the egg as soft pale spoonfuls in a film of its own whey).

- The plate is m2's HousePlate (table/_plated.house_plate: one own_maps mesh every plated item shares).
- Each stage is one mesh in the item's atlas. Each of the dump's Food pieces still shown at that stage becomes a
  bundle of the stew's solids (_stew.stack: a chunk of tofu or potato with a slice on it, kimchi folded over pork),
  fitted to that cube's plan size and height and set on the cube's own bottom, so the heap stands as tall as the parts
  pile at every stage and empties top first as setLevel hides it. The broth film spreads over the parts' Juice disc
  with a darker edge while the dump shows it, the Smear while it shows that, and at p0 that smear dried with a scrap
  left in it (item 11).
- Its UVs are laid fresh by the pipeline (_stew.fresh_uv), as the pot's stages are.
- The colours and solids are the stew's own look (the stew_* module's LOOK), so the plate matches the pot; the
  plated egg is the custard's pale, glossy inside (the pot shows its browned skin), with scallion and sesame on it.
"""
import math
import random

import mathutils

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

# A bundle per parts cube: a body (a chunk, or a sheet folded over another), with a thin slice on top now and then.
CHUNKS = ("tofu", "tofu_slab", "potato")
SHEETS = ("kimchi", "pork")
TOPPED = 0.4  # the share of chunk bundles with a thin slice (zucchini, onion, chili, scallion) on top
FILL = 0.92  # a bundle fills this share of its cube's height, so the layer above rests on it
STRETCH = (0.7, 2.2)  # the most a bundle is squashed or stretched to its cube's height

# The plated egg: soft spoonfuls of the custard's inside.
EGG_RISE = 0.55  # a spoonful's height over the parts piece's radius: a soft slump
EGG_SPREAD = 1.1  # a spoonful slumps wider than the parts piece
EGG_PALE = (0.45, 1.05, 0.8)  # the inside: the stew's egg toward Ceramic by this share, then value and saturation
EGG_ROUGH = 0.22  # a glossy custard
WHEY = (0.6, 0.4)  # the whey film under the egg: its colour toward Ceramic from the pale egg, its depth over POOL_T
EGG_SCALLION = 0.5  # the share of spoonfuls with a scallion ring on top
GARNISH_SCALE = 0.6  # the egg's scallion is chopped finer (as on the pot's dome)
SESAME = 2  # sesame seeds on a garnished spoonful
SEED_SHAPE = (0.012, 0.006, 0.003)  # studs, a sesame seed (as on the pot's dome)


def _blender(pos):
    return pos[0], -pos[2], pos[1]


def _food(ctx, stage):
    """(x, y, bottom, size, height) of each Food piece at the stage, Blender plan axes."""
    out = []
    for p in ctx.find(FOOD, stage):
        x, y, z = _blender(p["cf"]["pos"])
        size = max(p["size"])
        h = p["size"][0] if p["shape"] == "Cylinder" else p["size"][1]
        out.append((x, y, z - h / 2, size, h))
    return out


def _pool(name, piece, rnd, t):
    x, y, _ = _blender(piece["cf"]["pos"])
    r = piece["size"][1] / 2 * POOL_SHARE * (1 - POOL_LOBE[2])
    blobs = [(x, y, r)]
    for _ in range(POOL_LOBES):
        a = rnd.uniform(0, 2 * math.pi)
        blobs.append((x + r * POOL_LOBE[1] * math.cos(a), y + r * POOL_LOBE[1] * math.sin(a), r * POOL_LOBE[0]))
    return spill.puddle(name, blobs, t, cell=POOL_CELL)


def _smear(name, piece, rnd, t):
    x, y, _ = _blender(piece["cf"]["pos"])
    r = piece["size"][1] / 2
    a = rnd.uniform(0, 2 * math.pi)
    w = r / SMEAR_DRAG[0]
    blobs = [(x + (k / (SMEAR_DISCS - 1) - 0.5) * 2 * r * math.cos(a) * (1 - SMEAR_DRAG[1]),
              y + (k / (SMEAR_DISCS - 1) - 0.5) * 2 * r * math.sin(a) * (1 - SMEAR_DRAG[1]),
              w * (1 - 0.5 * abs(k / (SMEAR_DISCS - 1) - 0.5))) for k in range(SMEAR_DISCS)]
    return spill.puddle(name, blobs, t)


def _liquid_mats(ctx, colour, top, t, rough):
    """The film and the dried smear: the wet one glossy with an oily mottle and a darker edge where it thins, the
    dried one dull and streaked."""
    wet = sh.new("PlatePool", colour, rough)
    cup.mottle(wet, sh.UNIT, MOTTLE[0], MOTTLE[1])
    edge = cup.height(wet, sh.UNIT, top + t * POOL_EDGE[0], top + t * POOL_EDGE[1])
    cup.shift(wet, edge, value=POOL_EDGE[2], sat=POOL_EDGE[3])
    dry = sh.new("PlateDried", sh.tone(colour, DRY_VALUE), DRY_ROUGH)
    cup.mottle(dry, sh.UNIT, MOTTLE[0], MOTTLE[1] * 2, stretch=STREAK_STRETCH)
    cup.bump(dry, cup.noise(dry, sh.UNIT, MOTTLE[0] * 4, stretch=STREAK_STRETCH), 1.0, DRY_RELIEF, sh.UNIT)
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
    """Scales a bundle (centred, resting on z 0) to the cube's plan size and FILL of its height, turns it by yaw and
    sets it on base at (x, y)."""
    vs = [v.co for v in obj.data.vertices]
    span = max(max(c[i] for c in vs) - min(c[i] for c in vs) for i in (0, 1))
    k = size / max(span, 1e-6)
    tall = max(c[2] for c in vs) * k
    kz = k * min(max(h * FILL / max(tall, 1e-6), STRETCH[0]), STRETCH[1])
    obj.data.transform(mathutils.Matrix.Diagonal((k, k, kz, 1.0)))
    obj.data.transform(mathutils.Matrix.Rotation(yaw, 4, "Z"))
    obj.location = (x, y, base + LIFT)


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
    top = well["top"]
    if egg:
        pale = sh.saturate(sh.tone(sh.blend(colour, sh.rgb(ctx, _solids.CERAMIC), EGG_PALE[0]), EGG_PALE[1]),
                           EGG_PALE[2])
        egg_mat = _solids.material(ctx, _solids.EGG, pale, 0.0, rough=EGG_ROUGH)
        pool_t = POOL_T * WHEY[1]
        wet, dry = _liquid_mats(ctx, sh.blend(pale, sh.rgb(ctx, _solids.CERAMIC), WHEY[0]), top, pool_t, EGG_ROUGH)
    else:
        pool_t = POOL_T
        wet, dry = _liquid_mats(ctx, colour, top, pool_t, POOL_ROUGH)
    kinds = [kind for kind, count in look["solids"] for _ in range(count)]
    last_smear = None
    for stage in ctx.stages:
        parts = []
        rnd = kit.rng(ctx, "liquid", stage)
        juice = ctx.find(JUICE, stage)
        smear = ctx.find(SMEAR, stage)
        if juice:
            pool = _pool(ctx.mesh_name("Pool", stage), juice[0], rnd, pool_t)
            pool.location.z = top
            pool.data.materials.append(wet)
            parts.append(pool)
        if smear:
            last_smear = smear[0]
        sm = smear[0] if smear else last_smear
        if sm is not None and (smear or not ctx.find(FOOD, stage)):
            s = _smear(ctx.mesh_name("Smear", stage), sm, rnd, SMEAR_T)
            s.location.z = top + (pool_t if juice else 0.0)
            s.data.materials.append(wet if smear else dry)
            parts.append(s)
        for i, (x, y, bottom, size, h) in enumerate(_food(ctx, stage)):
            r_i = random.Random("%s/%.3f/%.3f" % (ctx.id, x, y))  # the same piece draws the same in every stage
            name = ctx.mesh_name("Piece", stage, i)
            base = max(bottom, top + (pool_t if juice else 0.0))
            if egg:
                o = _egg_spoonful(name, size, lk, egg_mat, pot, r_i)
                o.rotation_euler = (0.0, 0.0, r_i.uniform(0, 2 * math.pi))
                o.location = (x, y, base - min(v.co.z for v in o.data.vertices) + LIFT)
            else:
                o = _stew.stack(_bundle_kinds(kinds, r_i), lk, pot, r_i, name)
                _fit(o, x, y, base, size, h, r_i.uniform(0, 2 * math.pi))
            parts.append(o)
        if not ctx.find(FOOD, stage) and not smear and last_smear is not None and not egg:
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
