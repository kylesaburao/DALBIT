"""plated_midnight_naengmyeon: mul-naengmyeon as a Seoul table serves it, on the house plate's well: a twisted nest of
grey-brown buckwheat noodles standing in chilled, pale amber beef broth, topped with half a boiled egg, thin
slices of boiled brisket, julienned cucumber, pickled radish, Asian pear and sesame. Eaten over six portions (p6..p1)
down to the last thin pool of broth with its tide line, a few strands, cucumber bits and seeds (p0).

Each stage is one mesh in the item atlas (ATLAS_UV "item"): the broth pool (a meniscus at the rim, clearing to the
glaze where it runs shallow), the nest (a height field whose colour and
relief show the coiled strands) with modelled strands wound over it and loose ones floating, and that stage's toppings.
The broth falls stage by stage, the nest shrinks and loosens, the toppings go (the egg first). The plate is the shared
HousePlate."""
import math
import random

from items import _cup_kit as cup
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from table import _plated as pl
from table import _plated_parts as pp

NAME = "ColdNoodlePlate"
MENU_KEY = "MidnightNaengmyeon"  # Kit.Food.Models.Plated's key, for a morsel built in another item
MORSEL_STRANDS = 9
ATLAS_UV = "item"
DETAILS = (  # close-ups for the judge: (label, centre [x, y, z] studs, framed width, azimuth, elevation)
    ("nest and toppings", (0.0, 0.14, 0.0), 0.6, 30, 28),
    ("broth and nest edge", (0.28, 0.08, 0.1), 0.3, 50, 35),
)
MAPS = [MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS]

NOODLE_ROUGH = 0.55  # chilled noodles: matte, only damp
FLECKS = 0.25  # buckwheat's dark specks: their value against the noodle
# Kit's Plated look is the parts' near-black block tint; chilled buckwheat noodles are a light grey-brown: the look
# taken NOODLE_PALE toward Ceramic, then NOODLE_WARM toward Walnut, then lightened NOODLE_LIFT (a value shift)
NOODLE_PALE, NOODLE_WARM, NOODLE_LIFT = 0.3, 0.25, 0.3
NOODLE_GAP = -0.15  # the packed nest's gaps: a little darker
STRAND_SIDES, STRAND_TAPER = 5, 0.2  # a modelled strand's round section, and its ends tapering over this share
LOOSE_SIDES = 6  # the loose strands round the nest's edge, seen side on: rounder
COIL_AFLOAT = 0.6  # strand radii a wound strand's axis stays above the broth
COIL_POINTS, LOOSE_POINTS = 34, 14  # points along a wound strand (over a turn and a half: smooth) and a loose one
# (rounded by one Chaikin pass, so twice that)
NEST_GRID = (30, 96)  # the nest's rings and segments: a smooth edge
NEST_FOOT = (1.8, 1.0)  # the nest's rings packed toward its foot by this power (Heap.mesh edge_bias), and its dome's
# power: a rounded foot meeting the broth, never a steep low-poly wall
NEST_RELIEF = 0.4  # the packed nest's strand relief, a share of a strand's radius: soft, so its edge shows no facets
BROTH_ROUGH = 0.03  # a still liquid: a clear sheen
BROTH_RIPPLE = ((9.0, 0.0008), (40.0, 0.0004))  # the surface's ripples: cells per stud, depth (studs)
BROTH_SEE = 0.04  # the plate's throwing rings seen through the broth: their value swing
BROTH_CLEAR = 0.85  # where the broth runs shallow up the rim it shows the glaze: mixed this far toward it at its edge
BROTH_FAT = (120.0, 0.03, 0.2)  # beef broth's tiny fat beads: cells per stud, density, value
BROTH_MENISCUS = 0.08  # cm: the broth climbing the plate at its edge
BROTH_RINGS = 12  # the pool's rings: enough for the meniscus to curve
BROTH_TOWARD = 0.15  # the broth: Kit's Ceramic (the plate seen through it) taken this far toward Brass, a clear beef
# and radish broth's pale amber over a white plate
BROTH_DEEP = -0.05  # the broth's value where it stands deepest, against its edge
TOPPING_ROUGH = {"egg": 0.45, "yolk": 0.6, "beef": 0.55, "cucumber": 0.45, "radish": 0.4, "pear": 0.4,
                 "sesame": 0.6}  # nothing on a cold plate is glossy: moist at most
# looks with no Kit finish of their own, made from the nearest Kit looks: (base, toward, mix, value, saturation)
YOLK = ("Palette.Brass", None, 0.0, 0.25, 0.0)  # a hard-boiled yolk: Brass brightened to a pale yolk yellow (value
# only: a saturation shift on linear colour clamps a warm colour to plastic)
BEEF = ("Palette.BeefRaw", "Palette.Bark", 0.35, 0.0, -0.3)  # boiled brisket: raw beef (paled toward Pork by BEEF_PALE)
# browned and greyed
BEEF_PALE = 0.5

# real sizes (cm), scaled to the plate by pl.cm
EGG = (5.4, 4.0, 1.9)  # half a boiled egg: length, width, depth
YOLK_D = 2.5
BEEF_SLICE = (5.5, 3.0, 0.2)
CUCUMBER = (6.0, 0.35, 0.35)
RADISH = (3.6, 1.6, 0.12)
RADISH_PINK = 0.1  # pickled radish takes a blush from its brine: Tofu taken this far toward Kimchi
PEAR = (4.4, 1.6, 0.25)
SESAME = (0.3, 0.18, 0.1)
NEST_R = 0.62  # the nest's radius as a share of the parts' full reach

# per stage: nest radius share, nest height above the well (studs above the broth's top is what shows), broth level
# above the well top (a share of the way to the lip), strands wound, loose strands, and what toppings remain
STAGES = {
    "p6": dict(r=1.0, egg=True, beef=2, cucumber=12, radish=3, pear=2, sesame=26, level=0.6, coil=22, loose=4),
    "p5": dict(r=0.95, egg=False, beef=2, cucumber=8, radish=2, pear=1, sesame=18, level=0.56, coil=20,
               loose=7),
    "p4": dict(r=0.88, egg=False, beef=1, cucumber=6, radish=2, pear=1, sesame=12, level=0.5, coil=18,
               loose=8),
    "p3": dict(r=0.78, egg=False, beef=1, cucumber=4, radish=1, pear=0, sesame=8, level=0.44, coil=15, loose=8),
    "p2": dict(r=0.62, egg=False, beef=0, cucumber=3, radish=1, pear=0, sesame=6, level=0.36, coil=11, loose=7),
    "p1": dict(r=0.42, egg=False, beef=0, cucumber=2, radish=0, pear=0, sesame=4, level=0.26, coil=7, loose=5),
}
NEST_HEIGHT = {"p6": 0.62, "p5": 0.85, "p4": 0.85, "p3": 0.85, "p2": 0.85, "p1": 0.85}  # the nest's share of the stage's
# reach above the well top: the rest is the toppings riding on it (the egg at p6)
# the finished plate's leftovers: their spread, the last of the broth (its radius as a share of the spread, thickness,
# stretch, the tide line it leaves), a few strands, cucumber bits (a share of a julienne's length) and seeds
FILM = dict(r=0.16, smear=1.0, thick=0.0012, stretch=1.3, ring=-0.2, strands=4, cucumber=3, bit=0.25, sesame=6)


def _look(ctx, spec, pale=None):
    base, toward, t, _, _ = spec
    look = dict(ctx.finishes[base])
    if pale:
        look = pl.mix(look, ctx.finishes[pale[0]], pale[1])
    return pl.mix(look, ctx.finishes[toward], t) if toward else look


def _broth_mat(ctx, well):
    """The broth: pale amber, deeper toward the middle, clearing to the glaze where it runs shallow up the rim, with a
    liquid's sheen, a faint ripple and tiny fat beads. By the plate's own radii (absolute), so every stage's pool, laid
    on the same texels (pp.broth uv_r), bakes the same."""
    glaze = ctx.finishes["Palette.Ceramic"]
    broth = pl.food_material(NAME + "Broth", pl.mix(glaze, ctx.finishes["Palette.Brass"], BROTH_TOWARD), BROTH_ROUGH)
    dist, xy = pp.xy_length(broth)
    cup.shift(broth, cup.remap(broth, dist, well["r"], 0.1, 0.0, 1.0, smooth=True), value=BROTH_DEEP)
    rings = pl.throw_rings(broth, xy)
    cup.shift(broth, rings, value=BROTH_SEE)
    cup.shift(broth, cup.math_op(broth, "SUBTRACT", 1.0, rings), value=-BROTH_SEE)
    cup.speckle(broth, 1.0, BROTH_FAT[0], BROTH_FAT[1], BROTH_FAT[2])
    clear = cup.remap(broth, dist, well["r"] * 0.9, well["rim_r"], 0.0, BROTH_CLEAR, smooth=True)
    pl.tint(broth, clear, glaze)
    for freq, depth in BROTH_RIPPLE:
        cup.bump(broth, cup.noise(broth, 1.0, freq, detail=2.0), 1.0, depth, 1.0)
    return broth


def _mats(ctx, well=None):
    """The dish's materials; the broth's only given the plate's well (a morsel has none)."""
    r = pl.noodle_r(ctx)
    look = pl.mix(pl.mix(pl.food_look(ctx, MENU_KEY), ctx.finishes["Palette.Ceramic"], NOODLE_PALE),
                  ctx.finishes["Palette.Walnut"], NOODLE_WARM)
    body, strand = pp.noodle_materials(NAME + "Noodle", look, NOODLE_ROUGH, r, coil=True, flecks=FLECKS,
                                       gap=NOODLE_GAP, relief=NEST_RELIEF)
    for mat in (body, strand):
        cup.shift(mat, 1.0, value=NOODLE_LIFT)
    m = {"body": body, "strand": strand}
    if well:
        m["broth"] = _broth_mat(ctx, well)
    m["egg"] = pl.food_material(NAME + "Egg", ctx.finishes["Palette.Ceramic"], TOPPING_ROUGH["egg"])
    cup.mottle(m["egg"], 1.0, 20.0, 0.03)
    m["yolk"] = pl.food_material(NAME + "Yolk", _look(ctx, YOLK), TOPPING_ROUGH["yolk"])
    cup.shift(m["yolk"], 1.0, value=YOLK[3], sat=YOLK[4])
    cup.mottle(m["yolk"], 1.0, 40.0, 0.06)
    cup.bump(m["yolk"], cup.noise(m["yolk"], 1.0, 80.0), 1.0, 0.001, 1.0)
    m["beef"] = pl.food_material(NAME + "Beef", _look(ctx, BEEF, ("Palette.Pork", BEEF_PALE)), TOPPING_ROUGH["beef"])
    cup.shift(m["beef"], 1.0, sat=BEEF[4])
    fat = cup.noise(m["beef"], 1.0, 18.0, detail=3.0, stretch=(1.0, 6.0, 1.0))
    cup.shift(m["beef"], cup.remap(m["beef"], fat, 0.55, 0.62, 0.0, 1.0, smooth=True), value=0.35, sat=-0.4)
    cup.bump(m["beef"], cup.noise(m["beef"], 1.0, 140.0, stretch=(1.0, 4.0, 1.0)), 1.0, 0.0008, 1.0)
    m["radish"] = pl.food_material(NAME + "Radish", pl.mix(ctx.finishes["Food.Models.Finish.Tofu"],
                                                           ctx.finishes["Palette.Kimchi"], RADISH_PINK),
                                   TOPPING_ROUGH["radish"])
    cup.mottle(m["radish"], 1.0, 50.0, 0.04)
    m["pear"] = pl.food_material(NAME + "Pear", ctx.finishes["Food.Models.Finish.Sesame"], TOPPING_ROUGH["pear"])
    cup.speckle(m["pear"], 1.0, 120.0, 0.04, -0.1)
    m["sesame"] = pl.food_material(NAME + "Sesame", ctx.finishes["Food.Models.Finish.Sesame"],
                                   TOPPING_ROUGH["sesame"])
    return m


def _cucumber_mat(ctx, rect):
    mat = pl.food_material(NAME + "Cucumber", ctx.finishes["Food.Models.Finish.ZucchiniFlesh"],
                           TOPPING_ROUGH["cucumber"])
    pp.uv_split_material(mat, (rect[1], rect[3]), ctx.finishes["Food.Models.Finish.ZucchiniFlesh"],
                         ctx.finishes["Food.Models.Finish.Zucchini"])
    return mat


PATCH = {"broth": (0.75, 0.75, 1.0, 1.0), "strand": pl.patch(4), "egg": pl.patch(5), "yolk": pl.patch(6),
         "beef": pl.patch(7), "cucumber": pl.patch(8), "radish": pl.patch(9), "pear": pl.patch(10),
         "sesame": pl.patch(11), "film": pl.patch(13)}


def build(ctx):
    plate, well = pl.house_plate(ctx)
    top = well["top"]
    r = pl.noodle_r(ctx)
    m = _mats(ctx, well)
    m["cucumber"] = _cucumber_mat(ctx, PATCH["cucumber"])
    full = pl.reach(ctx, "p6") * NEST_R
    out = [plate]
    for stage, s in STAGES.items():
        parts = pl.fit_stage(ctx, stage, lambda over: _stage(ctx, stage, s, well, top, full, r, m, over))
        obj = pl.join_stage(ctx.mesh_name("Noodles", stage), parts)
        out.append(ctx.tag(obj, ROLE_SOLID, stages=[stage], maps=MAPS))
    out.append(_finished(ctx, well, top, r, m))
    return out


def _stage(ctx, stage, s, well, top, full, r, m, over=0.0):
    seed = int(stage[1:])
    rnd = random.Random(100 + seed)
    level = top + (well["lip"] - top) * s["level"]
    nr = full * s["r"]
    cx, cy = (0.0, 0.0) if seed >= 4 else (0.03 * (5 - seed), 0.02 * (5 - seed))
    heap = pl.Heap(cx, cy, pl.outline(nr, 0.08 + 0.03 * (6 - seed), 20 + seed),
                   pl.dome(cx, cy, nr, 1.0, NEST_FOOT[1], 0.12 + 0.03 * (6 - seed), 3 + seed))
    heap.fit_height((pl.stage_top(ctx, stage) - top) * NEST_HEIGHT[stage] - over)
    parts = []
    b = pp.broth(ctx.mesh_name("Broth", stage), well, level, PATCH["broth"], rings=BROTH_RINGS,
                 meniscus=pl.cm(ctx, BROTH_MENISCUS), uv_r=well["outer_r"])
    parts.append(pl.material_of(b, m["broth"]))
    body = heap.mesh(ctx.mesh_name("Nest", stage), top, pl.CELLS[stage], rings=NEST_GRID[0], segments=NEST_GRID[1],
                     edge_bias=NEST_FOOT[0])
    parts.append(pl.material_of(body, m["body"]))
    # the wound strands stay on the broth where the nest meets it: a strand cut by the broth's surface would show its
    # section there as a flat end
    coils = pp.coil_paths(heap, top, s["coil"], r, 30 + seed, points=COIL_POINTS, floor=level + r * COIL_AFLOAT)
    loose = pp.loose_paths(cx, cy, s["loose"], nr * 0.85, nr + 0.12, level, r, 40 + seed, points=LOOSE_POINTS,
                           dip=0.4)
    parts.append(pl.material_of(pl.strands(ctx.mesh_name("Strands", stage), coils, r, PATCH["strand"],
                                           sides=STRAND_SIDES, taper=STRAND_TAPER), m["strand"]))
    parts.append(pl.material_of(pl.strands(ctx.mesh_name("Loose", stage), loose, r, PATCH["strand"],
                                           sides=LOOSE_SIDES, taper=STRAND_TAPER, smooth=1), m["strand"]))
    peak = (cx, cy, top + heap.h(cx, cy))
    if s["egg"]:
        parts += _egg(ctx, stage, peak, m)
    for i in range(s["beef"]):
        a = 2.2 + i * 2.4
        x, y = cx + nr * 0.38 * math.cos(a), cy + nr * 0.38 * math.sin(a)
        size = (pl.cm(ctx, BEEF_SLICE[0]), pl.cm(ctx, BEEF_SLICE[1]))
        sl = pp.drape(ctx.mesh_name("Beef", stage, i), x, y, size, a + 1.3, pl.cm(ctx, BEEF_SLICE[2]), top,
                      PATCH["beef"], heap=heap, lift=r * 1.4, curl=0.006)
        parts.append(pl.material_of(sl, m["beef"]))
    for i in range(s["radish"]):
        a = 0.6 + i * 2.0
        x, y = cx + nr * 0.5 * math.cos(a), cy + nr * 0.5 * math.sin(a)
        size = (pl.cm(ctx, RADISH[0]), pl.cm(ctx, RADISH[1]))
        sl = pp.drape(ctx.mesh_name("Radish", stage, i), x, y, size, a + 0.4, pl.cm(ctx, RADISH[2]), top,
                      PATCH["radish"], heap=heap, lift=r * 1.2, grid=(6, 4))
        parts.append(pl.material_of(sl, m["radish"]))
    for i in range(s["pear"]):
        a = -0.9 + i * 2.6
        x, y = cx + nr * 0.3 * math.cos(a), cy + nr * 0.3 * math.sin(a)
        size = (pl.cm(ctx, PEAR[0]), pl.cm(ctx, PEAR[1]))
        sl = pp.drape(ctx.mesh_name("Pear", stage, i), x, y, size, a + 1.6, pl.cm(ctx, PEAR[2]), top, PATCH["pear"],
                      heap=heap, lift=r * 1.6, grid=(8, 4), curl=0.004)
        parts.append(pl.material_of(sl, m["pear"]))
    if s["cucumber"]:
        spots = []
        a0 = rnd.uniform(0, 2 * math.pi)
        for i in range(s["cucumber"]):
            x = cx + nr * 0.3 * math.cos(a0) + rnd.uniform(-0.025, 0.025)
            y = cy + nr * 0.3 * math.sin(a0) + rnd.uniform(-0.025, 0.025)
            z = top + heap.h(x, y) + r * 1.5 + pl.cm(ctx, CUCUMBER[1]) * (i % 2)
            spots.append((x, y, z, a0 + 1.4 + rnd.uniform(-0.25, 0.25), rnd.uniform(-0.2, 0.2)))
        st = pp.sticks(ctx.mesh_name("Cucumber", stage), spots, [pl.cm(ctx, v) for v in CUCUMBER], PATCH["cucumber"])
        parts.append(pl.material_of(st, m["cucumber"]))
    parts += _seeds(ctx, stage, heap, top, s["sesame"], nr * 0.7, m, 60 + seed)
    return parts


def _egg(ctx, stage, peak, m):
    """Half a boiled egg, cut face up and tipped a little, its yolk standing proud of the white."""
    length, width, depth = (pl.cm(ctx, v) for v in EGG)
    white = pp.turned(ctx.mesh_name("Egg", stage),
                      [(0.0, 0.0), (0.5, 0.0), (0.5, -0.12), (0.47, -0.42), (0.38, -0.7), (0.22, -0.92),
                       (0.0, -1.0)], PATCH["egg"], segments=28)
    pp.place(white, peak[0], peak[1], peak[2] + depth * 0.55, yaw=0.5, tilt=(0.18, -0.1),
             scale=(length, width, depth))
    yd = pl.cm(ctx, YOLK_D)
    yolk = pp.turned(ctx.mesh_name("Yolk", stage), [(0.0, 0.12), (0.35, 0.1), (0.5, 0.0), (0.5, -0.4), (0.0, -0.5)],
                     PATCH["yolk"], segments=20)
    pp.place(yolk, peak[0], peak[1], peak[2] + depth * 0.55, yaw=0.5, tilt=(0.18, -0.1), scale=(yd, yd, yd * 0.5))
    return [pl.material_of(white, m["egg"]), pl.material_of(yolk, m["yolk"])]


def _seeds(ctx, stage, heap, top, n, reach, m, seed):
    if not n:
        return []
    spots = heap.surface_points(top, n, seed, reach=reach / max(heap.radius(0.0), 1e-6),
                                lift=pl.cm(ctx, SESAME[2]) * 2 + pl.noodle_r(ctx))
    g = pl.grains(ctx.mesh_name("Sesame", stage), spots, [pl.cm(ctx, v) for v in SESAME], seed, PATCH["sesame"],
                  ring_n=4)
    return [pl.material_of(g, m["sesame"])]


def _finished(ctx, well, top, r, m):
    """The finished plate: the last thin pool of broth with the tide line it leaves, a few strands, cucumber bits and
    sesame in it."""
    stage = "p0"
    rnd = random.Random(7)
    parts = []
    parts.append(pl.smear(ctx, ctx.mesh_name("Film", stage), 0.02, -0.03, FILM["r"] * FILM["smear"], top,
                          FILM["thick"], 17, PATCH["film"], m["broth"], stretch=FILM["stretch"], ring=FILM["ring"]))
    paths = pp.loose_paths(0.02, -0.03, FILM["strands"], 0.02, FILM["r"] * 0.8, top + r, r, 90,
                           points=LOOSE_POINTS, dip=0.0, tangle=0.4)
    parts.append(pl.material_of(pl.strands(ctx.mesh_name("Strands", stage), paths, r, PATCH["strand"],
                                           sides=LOOSE_SIDES, taper=STRAND_TAPER, smooth=1), m["strand"]))
    sz = [pl.cm(ctx, CUCUMBER[0] * FILM["bit"])] + [pl.cm(ctx, v) for v in CUCUMBER[1:]]
    st = pp.sticks(ctx.mesh_name("Cucumber", stage), pp.flat_sticks(0.02, -0.03, FILM["cucumber"], FILM["r"] * 0.7,
                                                                     sz, top, 11),
                   sz, PATCH["cucumber"], bevel=0.15, jitter=0.25, seed=11)
    parts.append(pl.material_of(st, m["cucumber"]))
    import mathutils
    seeds = []
    for _ in range(FILM["sesame"]):
        a, d = rnd.uniform(0, 2 * math.pi), FILM["r"] * rnd.random()
        seeds.append((mathutils.Vector((0.02 + d * math.cos(a), -0.03 + d * math.sin(a),
                                        top + FILM["thick"] + pl.cm(ctx, SESAME[2]) / 2)), mathutils.Vector((0, 0, 1))))
    g = pl.grains(ctx.mesh_name("Sesame", stage), seeds, [pl.cm(ctx, v) for v in SESAME], 8, PATCH["sesame"], ring_n=4)
    parts.append(pl.material_of(g, m["sesame"]))
    obj = pl.join_stage(ctx.mesh_name("Noodles", stage), parts)
    return ctx.tag(obj, ROLE_SOLID, stages=[stage], maps=MAPS)


def morsel_piece(ctx, name):
    """A bite lifted from the nest (table/_plated.py "morsels"): a twist of the buckwheat strands with a cucumber
    shred over it, sized to the noodle morsel."""
    m = _mats(ctx)
    box, turn = pl.along(pl.morsel_box(ctx, MENU_KEY))
    r = pl.noodle_r(ctx)
    bundle = pl.material_of(pp.noodle_bundle(name + "Strands", box, r, MORSEL_STRANDS, 3, pl.MORSEL_CELLS[0],
                                             sides=STRAND_SIDES, taper=STRAND_TAPER),
                            m["strand"])
    top = max(v.co.z for v in bundle.data.vertices)
    sz = [min(pl.cm(ctx, CUCUMBER[0]), box[0] * 0.8)] + [pl.cm(ctx, v) for v in CUCUMBER[1:]]
    cuc = pp.sticks(name + "Cucumber", [(0.0, 0.0, top - sz[2] * 0.3, 0.15, 0.0)], sz, pl.MORSEL_CELLS[1])
    cuc_mat = _cucumber_mat(ctx, pl.MORSEL_CELLS[1])
    obj = pl.join_stage(name, [bundle, pl.material_of(cuc, cuc_mat)])
    return pl.settle(obj, turn)


def morsel_inside(ctx):
    """The cut face of a bite: the noodle body."""
    return _mats(ctx)["body"]
