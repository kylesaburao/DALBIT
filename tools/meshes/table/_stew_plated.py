"""The stews ladled onto the house plate (FoodModels.plated with a stew's FoodItem, brief 72 items 9 and 11): the dump
lays each as the house plate with a pile (Kit.Food.Models.Plated: the jjigae as cube pieces in the stew's finish, the
gyeran-jjim as round ones) eaten in Portions.Dish.Plate portions, p6..p0. So these are plates, modelled as the stew's
solids served onto the plate in a shallow pool of its broth (the egg as soft spoonfuls on the bare plate: a steamed
egg sheds no broth).

- The plate is m2's HousePlate (table/_plated.house_plate: one own_maps mesh every plated item shares).
- Each stage is one mesh in the item's atlas: a solid at each of the dump's Food pieces still shown at that stage,
  set on the cube's bottom so the pile rests as the parts pile does (and empties top first, as setLevel hides it), the
  broth pool under the pile while the dump shows its Juice, the Smear while it shows that, and at p0 that smear dried
  with a scrap left in it (item 11).
- Its UVs are laid fresh by the pipeline (_stew.fresh_uv), as the pot's stages are.
- The colours and solids are the stew's own look (the stew_* module's LOOK), so the plate matches the pot.
"""
import math
import random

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
POOL_T = 0.004  # studs, the broth pool's depth on the plate
POOL_SHARE = 0.7  # the pool's radius over the parts Juice disc's: the broth gathers under the pile, short of the rim
SMEAR_T = 0.0015  # studs, a smear's film
POOL_LOBES = 4  # extra discs round the pool's edge: a ladled pool is never round
POOL_LOBE = (0.35, 0.75, 0.25)  # a lobe's radius share, its centre's reach share, the pool's shrink to fit them
SMEAR_DRAG = (2.2, 0.35)  # a smear dragged by the spoon: length over width, discs along it share of its radius
SMEAR_DISCS = 5
POOL_ROUGH = 0.06
DRY_ROUGH = 0.55
DRY_VALUE = 0.6  # a dried smear's colour value over the broth's
MOTTLE = (40.0, 0.1)  # cells per stud, value swing
STREAK_STRETCH = (1.0, 0.25, 1.0)  # a dried smear's streaks run one way (the spoon's drag)
DRY_RELIEF = 0.0003  # studs
SCRAP = "scallion"  # the bit left in the dried smear
EGG_RISE = 0.7  # a spoonful of egg's height over the parts piece's radius
EGG_SPREAD = 1.15  # a spoonful of egg slumps wider than the parts piece
LIFT = 0.002  # studs a solid sits above what it rests on
OVERLAP = 0.75  # two pieces closer than this share of their footprints' sum stack, one on the other
NESTLE = 0.3  # a stacked piece settles this share of the pile's height under it into the gaps


def _blender(pos):
    return pos[0], -pos[2], pos[1]


def _food(ctx, stage):
    """(x, y, bottom, size) of each Food piece at the stage, Blender plan axes."""
    out = []
    for p in ctx.find(FOOD, stage):
        x, y, z = _blender(p["cf"]["pos"])
        size = max(p["size"])
        h = p["size"][0] if p["shape"] == "Cylinder" else p["size"][1]
        out.append((x, y, z - h / 2, size))
    return out


def _pool(name, piece, rnd, t):
    x, y, _ = _blender(piece["cf"]["pos"])
    r = piece["size"][1] / 2 * POOL_SHARE * (1 - POOL_LOBE[2])
    blobs = [(x, y, r)]
    for _ in range(POOL_LOBES):
        a = rnd.uniform(0, 2 * math.pi)
        blobs.append((x + r * POOL_LOBE[1] * math.cos(a), y + r * POOL_LOBE[1] * math.sin(a), r * POOL_LOBE[0]))
    return spill.puddle(name, blobs, t)


def _smear(name, piece, rnd, t):
    x, y, _ = _blender(piece["cf"]["pos"])
    r = piece["size"][1] / 2
    a = rnd.uniform(0, 2 * math.pi)
    w = r / SMEAR_DRAG[0]
    blobs = [(x + (k / (SMEAR_DISCS - 1) - 0.5) * 2 * r * math.cos(a) * (1 - SMEAR_DRAG[1]),
              y + (k / (SMEAR_DISCS - 1) - 0.5) * 2 * r * math.sin(a) * (1 - SMEAR_DRAG[1]),
              w * (1 - 0.5 * abs(k / (SMEAR_DISCS - 1) - 0.5))) for k in range(SMEAR_DISCS)]
    return spill.puddle(name, blobs, t)


def _liquid_mats(ctx, colour):
    """The broth pool and the dried smear: the wet one glossy with an oily mottle, the dried one dull and streaked."""
    wet = sh.new("PlatePool", colour, POOL_ROUGH)
    cup.mottle(wet, sh.UNIT, MOTTLE[0], MOTTLE[1])
    dry = sh.new("PlateDried", sh.tone(colour, DRY_VALUE), DRY_ROUGH)
    cup.mottle(dry, sh.UNIT, MOTTLE[0], MOTTLE[1] * 2, stretch=STREAK_STRETCH)
    cup.bump(dry, cup.noise(dry, sh.UNIT, MOTTLE[0] * 4, stretch=STREAK_STRETCH), 1.0, DRY_RELIEF, sh.UNIT)
    return wet, dry


def build(ctx, look):
    plate, well = _plated.house_plate(ctx)
    out = [plate]
    pot = ctx.values["Models"]["Pot"]
    colour = _stew._colour(ctx, look["broth"])
    lk = _solids.looks(ctx, colour, look.get("stain", 0.0))
    wet, dry = _liquid_mats(ctx, colour)
    egg = look["kind"] == "egg"
    kinds = [kind for kind, count in look["solids"] for _ in range(count)]
    top = well["top"]
    last_smear = None
    for stage in ctx.stages:
        parts = []
        rnd = kit.rng(ctx, "liquid", stage)
        juice = ctx.find(JUICE, stage)
        smear = ctx.find(SMEAR, stage)
        if juice and not egg:
            pool = _pool(ctx.mesh_name("Pool", stage), juice[0], rnd, POOL_T)
            pool.location.z = top
            pool.data.materials.append(wet)
            parts.append(pool)
        if smear:
            last_smear = smear[0]
        sm = smear[0] if smear else last_smear
        if sm is not None and (smear or not ctx.find(FOOD, stage)):
            s = _smear(ctx.mesh_name("Smear", stage), sm, rnd, SMEAR_T)
            s.location.z = top + (POOL_T if juice else 0.0)
            s.data.materials.append(wet if smear else dry)
            parts.append(s)
        placed = []  # (x, y, footprint radius, top) of what is already on the plate: the pile settles on it
        for x, y, bottom, size in sorted(_food(ctx, stage), key=lambda f: f[2]):
            r_i = random.Random("%s/%.3f/%.3f" % (ctx.id, x, y))  # the same piece draws the same in every stage
            name = ctx.mesh_name("Piece", stage, len(placed))
            if egg:
                o = _solids.scoop(name, size / 2 * EGG_SPREAD, size / 2 * EGG_RISE, lk["egg_skin"], r_i)
            else:
                o = _solids.make(kinds[r_i.randrange(len(kinds))], lk, pot, r_i, name, scale=size / pot["TofuSize"])[0]
            lo = min(v.co.z for v in o.data.vertices)
            hi = max(v.co.z for v in o.data.vertices)
            foot = max(math.hypot(v.co.x, v.co.y) for v in o.data.vertices)
            base = top
            for px, py, pr, ptop in placed:
                if math.hypot(x - px, y - py) < (pr + foot) * OVERLAP:
                    base = max(base, ptop - (ptop - top) * NESTLE)
            o.location = (x, y, base - lo + LIFT)
            o.rotation_euler = (0.0, 0.0, r_i.uniform(0, 2 * math.pi))
            placed.append((x, y, foot, base + hi - lo))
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
