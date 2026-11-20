"""plated_japchae: japchae as a Seoul table serves it, heaped on the house plate: glossy sweet-potato glass noodles
tossed in soy and sesame oil, tangled with julienned carrot, spinach, onion, shiitake, strips of beef, red pepper and
egg-sheet ribbons (jidan, yolk and white), sesame scattered over, a sheen of the seasoning on the plate. Eaten over six
portions (p6..p1) to a thin seasoning smear feathered into the glaze, with a few noodles, a carrot shred, an onion
sliver, a spinach scrap and seeds (p0).

Each stage is one mesh in the item atlas (ATLAS_UV "item"): the seasoning's sheen, the heap (a smooth height field in
the noodles' own material, the mass under them) with round, tapered amber strands tangled over it to its edge, and
that stage's vegetables as thin curved shreds (most among the strands, some on them) and garnish; the heap shrinks and
opens where chopsticks took from it. The plate is the shared HousePlate."""
import math

from items import _cup_kit as cup
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from table import _plated as pl
from table import _plated_parts as pp

NAME = "GlassNoodlePlate"
MENU_KEY = "Japchae"  # Kit.Food.Models.Plated's key, for a morsel built in another item
MORSEL_STRANDS = 10
ATLAS_UV = "item"
DETAILS = (  # close-ups for the judge: (label, centre [x, y, z] studs, framed width, azimuth, elevation)
    ("heap, three-quarter", (0.0, 0.12, 0.0), 0.65, 30, 28),
    ("noodles and vegetables, close", (0.08, 0.16, 0.0), 0.25, 20, 35),
)
MAPS = [MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS]

NOODLE_ROUGH = 0.35  # soy-glazed glass noodles: a sesame-oil sheen, its highlights soft
# soy-glazed glass noodles: Kit's Plated look (a soy brown) taken toward Brass, then toward Kimchi: a deep amber-brown.
# Mixes, not saturation shifts: a shift works on linear colour, where warm colours are near full saturation already, and
# would clamp them to plastic (the same holds for the vegetables' looks below)
NOODLE_AMBER = (("Palette.Brass", 0.35), ("Palette.Kimchi", 0.15))
SOY_STREAK = (14.0, -0.08)  # darker soy runs along the strands: cells per stud across, value
STRAND_SIDES, STRAND_TAPER, STRAND_SMOOTH = 6, 0.12, 1  # a strand's round section, its tapered ends, the passes
# rounding its path
HEAP_GRID = (22, 64)  # the heap body under the strands: its rings and segments (its strands are in its maps)
HEAP_LUMPS = 0.4  # the heap's lumps (a share of its height) and its outline's wobble: a heap of noodles, not a cap
HEAP_WOBBLE = 0.18
MASS = (-0.45, 0.6, (0.35, 0.6))  # the packed noodles painted into the body (pp.noodle_mass): the soy-brown gaps'
# value, the strands' relief (a share of a strand's radius), roughness on the strands and in the gaps
RIM_LOOPS = (0.15, 10, 5)  # loose loops round the heap's foot: their count (a share of the strands), path points, sides
STRAND_REACH = 1.0  # the strands reach the heap's very edge and drape down its sides
OIL_DARK = -0.3  # the seasoning's sheen on the plate: the noodle look darkened, glossy
OIL_ROUGH = 0.08
VEG_ROUGH = 0.8  # stir-fried vegetables: matte, a little oil
VEG_GRAIN = (160.0, 0.0012)  # their surface's grain: cells per stud, relief (studs)
VEG_FIBRE = (40.0, 0.12)  # fibres along a julienne: cells per stud across them, value swing
VEG_VARY = 0.35  # each shred's length varies by up to this share either way (pp.shreds)
SHRED_ROUND = 5  # a shred's radius: its two cut sides summed over this (thinner than their mean: never a sausage)
VEG_FLAT = 0.6  # vegetables and spinach lie only where the heap's surface faces this far up (its normal's z)
# looks with no Kit finish of their own, from the nearest Kit looks: (base, toward, mix, value, saturation)
CARROT = ("Palette.Kimchi", "Palette.Brass", 0.45, 0.25, 0.0)  # carrot orange
PEPPER = ("Palette.Kimchi", None, 0.0, 0.05, 0.0)  # red bell pepper
YOLK_SHEET = ("Palette.Brass", "Palette.Ceramic", 0.25, 0.3, 0.15)  # the yolk sheet of jidan: a pale bright yellow
ONION = ("Food.Models.Finish.Tofu", "Palette.Brass", 0.2, 0.0, 0.0)  # onion slivers softened in the pan
BEEF = ("Palette.BeefRaw", "Palette.Walnut", 0.8, -0.1, 0.0)  # beef stir-fried in soy

# real sizes (cm), scaled to the plate by pl.cm
CARROT_STICK = (2.2, 0.3, 0.12)
PEPPER_STICK = (2.0, 0.35, 0.1)
ONION_STICK = (2.0, 0.25, 0.06)
SHIITAKE = (1.8, 0.4, 0.12)
BEEF_STRIP = (2.2, 0.35, 0.12)
JIDAN = (2.2, 0.3, 0.08)
SPINACH = (2.6, 0.5, 0.04)  # a wilted leaf: a narrow dark ribbon
SPINACH_WILT = (0.12, 0.08)  # cm: how far it rumples along its length, and twists across
SESAME = (0.22, 0.13, 0.05)  # cm: small flat seeds
SESAME_ROUGH = 0.6
SESAME_TAN = 0.35  # roasted: Kit's Sesame look taken this far toward Walnut
HEAP_R = 0.68  # the heap's radius as a share of the parts' full reach
STRAND_POINTS = 12  # points along a modelled strand's path (rounded by STRAND_SMOOTH)
VEG_SINK = 0.7  # the share of a tossed-through vegetable's thickness under the heap's surface (the strands over it)
VEG_ON_TOP = 4  # every fourth vegetable lies on the strands instead
LEFT_BIT = 0.3  # the finished plate's vegetable bits: this share of a julienne's length (broken bits)

# per stage: heap radius share, strands, then counts of each vegetable and garnish, and chopstick gaps (x, y, height,
# radius, depth: x, y, radius in studs; height and depth as shares of the uncut heap's height)
STAGES = {
    "p6": dict(r=1.0, strands=40, carrot=13, pepper=5, onion=8, shiitake=10, beef=5, jidan=6, spinach=6, sesame=16,
               gaps=[]),
    "p5": dict(r=0.96, strands=39, carrot=10, pepper=4, onion=8, shiitake=8, beef=4, jidan=5, spinach=5, sesame=13,
               gaps=[(0.08, -0.1, 1.0, 0.11, 0.5)]),
    "p4": dict(r=0.9, strands=34, carrot=8, pepper=3, onion=6, shiitake=6, beef=3, jidan=4, spinach=4, sesame=10,
               gaps=[(0.1, -0.08, 0.9, 0.13, 0.6), (-0.12, 0.05, 0.9, 0.1, 0.5)]),
    "p3": dict(r=0.8, strands=28, carrot=6, pepper=2, onion=4, shiitake=5, beef=3, jidan=3, spinach=3, sesame=7,
               gaps=[(0.04, -0.14, 0.7, 0.16, 0.7)]),
    "p2": dict(r=0.62, strands=21, carrot=5, pepper=2, onion=3, shiitake=3, beef=2, jidan=2, spinach=2, sesame=4,
               gaps=[(0.04, 0.0, 0.8, 0.09, 0.5)]),
    "p1": dict(r=0.42, strands=12, carrot=3, pepper=1, onion=2, shiitake=2, beef=1, jidan=1, spinach=1, sesame=2,
               gaps=[]),
}
# the finished plate: a thin smear of the seasoning (its radius, thickness, its value against the oil's, stretch along
# the drag), a few strands, broken bits of carrot and onion, a spinach scrap and seeds
LEFT = dict(r=0.1, thick=0.001, lift=0.3, stretch=1.8, drag=0.5, strands=5, carrot=2, onion=1, spinach=1, sesame=4)

PATCH = {"strand": pl.patch(0), "carrot": pl.patch(1), "spinach": pl.patch(2), "onion": pl.patch(3),
         "shiitake": pl.patch(4), "beef": pl.patch(5), "jidan": pl.patch(6), "pepper": pl.patch(8),
         "sesame": pl.patch(9), "oil": pl.patch(10), "smear": pl.patch(11)}  # smear: p0's feathered film (its own
# material, so its own patch)


def _look(ctx, spec):
    base, toward, t, _, _ = spec
    look = dict(ctx.finishes[base])
    return pl.mix(look, ctx.finishes[toward], t) if toward else look


def _strands(name, paths, r):
    """The modelled glass noodles: round, smooth and tapered at their ends."""
    return pl.strands(name, paths, r, PATCH["strand"], sides=STRAND_SIDES, taper=STRAND_TAPER, smooth=STRAND_SMOOTH)


def _veg(ctx, key, spec, rough=VEG_ROUGH):
    mat = pl.food_material(NAME + key.capitalize(), _look(ctx, spec), rough)
    cup.shift(mat, 1.0, value=spec[3], sat=spec[4])
    cup.mottle(mat, 1.0, 60.0, 0.08)
    cup.mottle(mat, 1.0, VEG_FIBRE[0], VEG_FIBRE[1], stretch=(0.15, 1.0, 1.0))
    return mat


def _mats(ctx):
    r = pl.noodle_r(ctx)
    look = pl.food_look(ctx, MENU_KEY)
    for finish, t in NOODLE_AMBER:
        look = pl.mix(look, ctx.finishes[finish], t)
    strand = pl.food_material(NAME + "Noodle", look, NOODLE_ROUGH)
    cup.mottle(strand, 1.0, SOY_STREAK[0], SOY_STREAK[1], stretch=(1.0, 0.25, 1.0))
    body = pl.food_material(NAME + "Mass", look, NOODLE_ROUGH)
    pp.noodle_mass(body, r, MASS[0], MASS[1], MASS[2])
    m = {"body": body, "strand": strand}
    m["oil"] = pl.food_material(NAME + "Oil", look, OIL_ROUGH)
    cup.shift(m["oil"], 1.0, value=OIL_DARK)
    m["carrot"] = _veg(ctx, "carrot", CARROT)
    m["pepper"] = _veg(ctx, "pepper", PEPPER)
    m["onion"] = _veg(ctx, "onion", ONION)
    m["beef"] = _veg(ctx, "beef", BEEF)
    cup.bump(m["beef"], cup.noise(m["beef"], 1.0, 150.0), 1.0, 0.0006, 1.0)
    m["jidan"] = pl.food_material(NAME + "Jidan", _look(ctx, YOLK_SHEET), VEG_ROUGH)
    cup.shift(m["jidan"], 1.0, value=YOLK_SHEET[3], sat=YOLK_SHEET[4])
    pp.uv_split_material(m["jidan"], (PATCH["jidan"][1], PATCH["jidan"][3]), _shifted(ctx, YOLK_SHEET),
                         ctx.finishes["Palette.Ceramic"])
    m["shiitake"] = pl.food_material(NAME + "Shiitake", ctx.finishes["Food.Models.Finish.Mushroom"], VEG_ROUGH)
    pp.uv_split_material(m["shiitake"], (PATCH["shiitake"][1], PATCH["shiitake"][3]),
                         ctx.finishes["Food.Models.Finish.MushroomScore"],
                         ctx.finishes["Food.Models.Finish.MushroomCap"])
    m["spinach"] = pl.food_material(NAME + "Spinach", pl.finish_look(ctx, "Spinach"), VEG_ROUGH)
    cup.mottle(m["spinach"], 1.0, 40.0, 0.08)
    cup.bump(m["spinach"], cup.noise(m["spinach"], 1.0, 60.0, stretch=(4.0, 1.0, 1.0)), 1.0, 0.0005, 1.0)
    m["sesame"] = pl.food_material(NAME + "Sesame", pl.mix(ctx.finishes["Food.Models.Finish.Sesame"],
                                                           ctx.finishes["Palette.Walnut"], SESAME_TAN), SESAME_ROUGH)
    for key in ("carrot", "pepper", "onion", "beef", "jidan", "shiitake", "spinach"):
        cup.bump(m[key], cup.noise(m[key], 1.0, VEG_GRAIN[0], detail=4.0), 1.0, VEG_GRAIN[1], 1.0)
    return m


def _shifted(ctx, spec):
    """A spec's look with its value and saturation shifts applied, as its material shows it (a flat colour)."""
    return pl.shifted(_look(ctx, spec), spec[3], spec[4])


def build(ctx):
    plate, well = pl.house_plate(ctx)
    top = well["top"]
    r = pl.noodle_r(ctx)
    m = _mats(ctx)
    full = pl.reach(ctx, "p6") * HEAP_R
    out = [plate]
    for stage, s in STAGES.items():
        parts = pl.fit_stage(ctx, stage, lambda over: _stage(ctx, stage, s, top, full, r, m, over))
        obj = pl.join_stage(ctx.mesh_name("Noodles", stage), parts)
        out.append(ctx.tag(obj, ROLE_SOLID, stages=[stage], maps=MAPS))
    out.append(_finished(ctx, top, r, m))
    return out


def _stage(ctx, stage, s, top, full, r, m, over=0.0):
    seed = int(stage[1:])
    hr = full * s["r"]
    cx, cy = (0.0, 0.0) if seed >= 4 else (0.02 * (5 - seed), -0.02 * (5 - seed))
    heap = pl.Heap(cx, cy, pl.outline(hr, HEAP_WOBBLE + 0.03 * (6 - seed), 40 + seed, lobes=(2, 3, 5, 7)),
                   pl.dome(cx, cy, hr, 1.0, 0.6, HEAP_LUMPS, 11 + seed), s["gaps"])
    heap.fit_height(pl.stage_top(ctx, stage) - top - r * 4 - over)
    parts = []
    oil = pl.blob(ctx.mesh_name("Oil", stage), cx, cy, hr * 1.06, top, 0.0015, 30 + seed, PATCH["oil"], wobble=0.25)
    parts.append(pl.material_of(oil, m["oil"]))
    parts.append(pl.material_of(heap.mesh(ctx.mesh_name("Heap", stage), top, pl.CELLS[stage], rings=HEAP_GRID[0],
                                          segments=HEAP_GRID[1]), m["body"]))
    paths = pp.tangle_paths(heap, top, s["strands"], r, 50 + seed, hr * 2.0, points=STRAND_POINTS,
                            reach=STRAND_REACH)
    parts.append(pl.material_of(_strands(ctx.mesh_name("Strands", stage), paths, r), m["strand"]))
    loops = pp.loose_paths(cx, cy, max(2, round(s["strands"] * RIM_LOOPS[0])), hr * 0.85, hr * 1.08, top + r, r,
                           80 + seed, points=RIM_LOOPS[1], dip=0.6, tangle=0.8)
    parts.append(pl.material_of(pl.strands(ctx.mesh_name("Loops", stage), loops, r, PATCH["strand"],
                                           sides=RIM_LOOPS[2], taper=STRAND_TAPER, smooth=STRAND_SMOOTH), m["strand"]))
    for key, size in (("carrot", CARROT_STICK), ("pepper", PEPPER_STICK), ("onion", ONION_STICK),
                      ("shiitake", SHIITAKE), ("beef", BEEF_STRIP), ("jidan", JIDAN)):
        if not s[key]:
            continue
        length, rad = pl.cm(ctx, size[0]), pl.cm(ctx, (size[1] + size[2]) / SHRED_ROUND)
        spots = [sp for sp in pp.surface_sticks(heap, top, s[key] * 3, (length, rad * 2, rad * 2),
                                                60 + seed * 7 + len(key), lift=-rad * 2 * VEG_SINK)
                 if heap.normal(sp[0], sp[1]).z >= VEG_FLAT][:s[key]]
        # tossed through: most sit among the strands, every VEG_ON_TOP-th lies on them
        spots = [(x, y, z + (r * 1.2 + rad * 2 * VEG_SINK if i % VEG_ON_TOP == 0 else 0.0), yaw, pitch)
                 for i, (x, y, z, yaw, pitch) in enumerate(spots)]
        if spots:
            parts.append(pl.material_of(pp.shreds(ctx.mesh_name(key, stage), spots, length, rad, PATCH[key],
                                                  seed * 13 + len(key), vary=VEG_VARY), m[key]))
    leaves = [(pos, n) for pos, n in heap.surface_points(top, s["spinach"] * 3, 90 + seed, reach=0.75)
              if n.z >= VEG_FLAT][:s["spinach"]]
    for i, (pos, _) in enumerate(leaves):
        size = (pl.cm(ctx, SPINACH[0]), pl.cm(ctx, SPINACH[1]))
        leaf = pp.drape(ctx.mesh_name("Spinach", stage, i), pos.x, pos.y, size, i * 2.1 + seed,
                        pl.cm(ctx, SPINACH[2]), top, PATCH["spinach"], heap=heap, lift=r * 0.3, grid=(8, 3),
                        disc=pp.torn_outline(*size, 70 + i), wave=pl.cm(ctx, SPINACH_WILT[0]),
                        twist=pl.cm(ctx, SPINACH_WILT[1]) * (1 if i % 2 else -1))
        parts.append(pl.material_of(leaf, m["spinach"]))
    spots = heap.surface_points(top, s["sesame"], 70 + seed, reach=0.85, lift=r * 2.2)
    g = pl.grains(ctx.mesh_name("Sesame", stage), spots, [pl.cm(ctx, v) for v in SESAME], seed, PATCH["sesame"],
                  ring_n=4)
    parts.append(pl.material_of(g, m["sesame"]))
    return parts


def _finished(ctx, top, r, m):
    """The finished plate: a thin smear of the seasoning dragged by the chopsticks, its edge feathered into the glaze,
    a few strands lying in it, small broken bits of carrot and onion, a scrap of spinach and a few seeds."""
    import mathutils
    import random
    stage = "p0"
    rnd = random.Random(9)
    cx, cy = 0.03, -0.02
    lr = LEFT["r"]
    film = m["oil"].copy()
    cup.shift(film, 1.0, value=LEFT["lift"])
    parts = [pl.smear(ctx, ctx.mesh_name("Oil", stage), cx, cy, lr, top, LEFT["thick"], 23, PATCH["smear"], film,
                      stretch=LEFT["stretch"], drag=LEFT["drag"])]
    paths = pp.loose_paths(cx, cy, LEFT["strands"], lr * 0.2, lr * 1.3, top + r, r, 31, points=STRAND_POINTS,
                           dip=0.0, tangle=0.25)
    parts.append(pl.material_of(_strands(ctx.mesh_name("Strands", stage), paths, r), m["strand"]))
    for key, size, n, seed in (("carrot", CARROT_STICK, LEFT["carrot"], 5), ("onion", ONION_STICK, LEFT["onion"], 8)):
        length, rad = pl.cm(ctx, size[0] * LEFT_BIT), pl.cm(ctx, (size[1] + size[2]) / SHRED_ROUND)
        st = pp.shreds(ctx.mesh_name(key, stage), pp.flat_sticks(cx, cy, n, lr * 0.9, (length, rad * 2, rad * 2), top,
                                                                 seed), length, rad, PATCH[key], seed, vary=VEG_VARY)
        parts.append(pl.material_of(st, m[key]))
    for i in range(LEFT["spinach"]):
        a = rnd.uniform(0, 2 * math.pi)
        x, y = cx + lr * 0.6 * math.cos(a), cy + lr * 0.6 * math.sin(a)
        size = (pl.cm(ctx, SPINACH[0]) * LEFT_BIT, pl.cm(ctx, SPINACH[1]) * LEFT_BIT * 1.5)
        leaf = pp.drape(ctx.mesh_name("Spinach", stage, i), x, y, size, a, pl.cm(ctx, SPINACH[2]), top,
                        PATCH["spinach"], lift=LEFT["thick"], grid=(5, 4), disc=pp.torn_outline(*size, 40 + i))
        parts.append(pl.material_of(leaf, m["spinach"]))
    seeds = []
    for _ in range(LEFT["sesame"]):
        a, d = rnd.uniform(0, 2 * math.pi), lr * rnd.random()
        seeds.append((mathutils.Vector((cx + d * math.cos(a), cy + d * math.sin(a), top + pl.cm(ctx, SESAME[2]))),
                      mathutils.Vector((0, 0, 1))))
    g = pl.grains(ctx.mesh_name("Sesame", stage), seeds, [pl.cm(ctx, v) for v in SESAME], 4, PATCH["sesame"],
                  ring_n=4)
    parts.append(pl.material_of(g, m["sesame"]))
    obj = pl.join_stage(ctx.mesh_name("Noodles", stage), parts)
    return ctx.tag(obj, ROLE_SOLID, stages=[stage], maps=MAPS)


def morsel_piece(ctx, name):
    """A bite picked up by chopsticks (table/_plated.py "morsels"): a twist of the glass noodles with a carrot shred
    and an egg ribbon caught in it, sized to the noodle morsel."""
    m = _mats(ctx)
    box, turn = pl.along(pl.morsel_box(ctx, MENU_KEY))
    r = pl.noodle_r(ctx)
    cells = pl.MORSEL_CELLS
    bundle = pl.material_of(pp.noodle_bundle(name + "Strands", box, r, MORSEL_STRANDS, 5, cells[0],
                                                     sides=STRAND_SIDES, taper=STRAND_TAPER), m["strand"])
    top = max(v.co.z for v in bundle.data.vertices)
    parts = [bundle]
    for i, (key, size, cell) in enumerate((("carrot", CARROT_STICK, cells[1]), ("jidan", JIDAN, cells[2]))):
        sz = [min(pl.cm(ctx, size[0]), box[0] * 0.8)] + [pl.cm(ctx, v) for v in size[1:]]
        st = pp.sticks(name + key.capitalize(), [(0.0, (i - 0.5) * box[1] * 0.3, top - sz[2] * 0.6, 0.12 - i * 0.2,
                                                  0.0)], sz, cell)
        mat = m[key].copy()
        if key == "jidan":
            pp.uv_split_material(mat, (cell[1], cell[3]), _shifted(ctx, YOLK_SHEET), ctx.finishes["Palette.Ceramic"])
        parts.append(pl.material_of(st, mat))
    return pl.settle(pl.join_stage(name, parts), turn)


def morsel_inside(ctx):
    """The cut face of a bite: the noodle body."""
    return _mats(ctx)["body"]
