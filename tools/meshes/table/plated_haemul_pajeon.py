"""Haemul pajeon (seafood scallion pancake) on the house plate: one round pancake cut into a wedge per portion, golden
and crisp at the edge, scallion lengths, squid rings, shrimp and red chili pressed into the top. Each wedge is its own
mesh, shown until its portion is eaten; the wedges left are nudged where chopsticks pulled their neighbours, and each
stage after the first has its own leavings (oil sheen, crisp crumbs, a stray scallion) that grow as the plate empties.
p0 is the cleared plate's leavings only."""
import math

from lib import geometry
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from table import _kit as kit
from table import _plated
from table import _plated_food as pf

NAME = "SeafoodPancake"
REACH = 0.8  # the pancake's radius over the well's flat radius
THICK = 0.3  # the pancake's thickness over the full stage's food height above the well
GAP = 0.006  # studs each wedge sits out from the centre (the knife's cut)
WOBBLE = 0.05  # the pancake outline's wobble, a share of its radius
LUMPS = 0.004  # studs of batter relief on the top
NUDGE = 0.018  # studs a wedge may be pulled by a neighbour's taking
NUDGE_TURN = 9.0  # degrees likewise
SCALLIONS = 5  # per wedge
SQUID = 2
SHRIMP = 1
CHILI = 3
OIL_T = 0.0025  # studs, the oil sheen's thickness
CRUMB = 0.014  # studs across a crumb
CRUST_ROUGH = (0.32, 0.6)  # the render's range; the export gives the mean as one swatch
CRUST_UNIFORM = 0.45
LEAVINGS_ROUGH = 0.3
OIL_ROUGH = 0.08
OIL_TINT = 0.12  # the oil sheen's colour: the plate's glaze this far toward the parts' sauce colour
FRY = 0.3  # the crust's colour: the parts' food colour this far toward caramel (pan-fried batter browns)
BROWNED = (6.0, 0.42, 0.7, -0.22, 0.25)  # pan-browned patches: cells per stud, noise from, to, value, saturation
GOLDEN = 0.08  # the paler golden batter between them: value lift
SPOTS = (55.0, 0.64, 0.78, -0.3, 0.2)  # small crisp dark spots: cells per stud, noise from, to, value, saturation
FRAY = (0.045, 22.0)  # the lacy crisp edge: its raggedness (a share of the radius) and waves per radian
FRAY_STEPS = 4  # edge steps per fray wave, so the lace is drawn, not aliased
EDGE_THIN = 5  # the edge's roundness (slab edge_pow): lower thins the rim toward a lacy crisp
CUT_GOLD = 0.5  # the cut face: the parts' inside colour this far toward cooked batter (cream-gold)
CUT_SHADE = 0.85  # and a little darker: a pale face square to the key light must not wash out to white
CUT_ROUGH = 0.85
CUT_SPEC = 0.0  # a dry crumb face: no sheen, so a face seen edge-on keeps its cream colour
CRUMBS_PER = 2  # crumbs where each wedge lay, plus one per four wedges gone
DETAILS = (("whole dish", [0, 0.09, 0], 0.8, 35, 35), ("from above", [0, 0.09, 0], 0.8, 0, 85),
           ("edge and toppings", [0.2, 0.1, 0], 0.32, 20, 30))
SEAFOOD_ROUGH = 0.35


def _mats(ctx):
    crust = pf.food_material("PajeonCrust", pf.mix(pf.look(ctx, "Food"), pf.ACCENT["Caramel"], FRY), 0.45)
    pf.surface(crust, 22.0, 0.1, rough=CRUST_ROUGH, bump=0.6, depth=0.003, sat=0.1)
    browned = pf.cup.noise(crust, 1.0, BROWNED[0], detail=3.0)
    k = pf.cup.remap(crust, browned, BROWNED[1], BROWNED[2], 0.0, 1.0, smooth=True)
    pf.cup.shift(crust, k, value=BROWNED[3], sat=BROWNED[4])
    pf.cup.shift(crust, pf.cup.math_op(crust, "SUBTRACT", 1.0, k), value=GOLDEN)
    spots = pf.cup.noise(crust, 1.0, SPOTS[0], detail=6.0)
    pf.cup.shift(crust, pf.cup.remap(crust, spots, SPOTS[1], SPOTS[2], 0.0, 1.0, smooth=True), value=SPOTS[3],
                 sat=SPOTS[4])
    pf.by_mask(crust, value=-0.4, sat=0.3, lo=0.2, hi=1.0)
    inside = pf.scale_rgb(pf.mix(pf.look(ctx, "FoodCore"), pf.ACCENT["Batter"], CUT_GOLD), CUT_SHADE)
    cut = pf.food_material("PajeonCut", inside, CUT_ROUGH, spec=CUT_SPEC)
    pf.on_cut(crust, inside)
    pf.surface(cut, 70.0, 0.12, sat=0.15, bump=0.5, depth=0.0012)
    pf.cup.bump(cut, pf.cup.noise(cut, 1.0, 220.0, detail=4.0), 0.4, 0.0008, 1.0)  # the crumb
    pf.cup.speckle(cut, 1.0, 140.0, 0.1, value=-0.3, sat=0.3)
    pf.cup.speckle(cut, 1.0, 90.0, 0.04, value=-0.2, sat=0.5)  # scallion bits in the batter
    scal = pf.food_material("Scallion", pf.finish_rgb(ctx, "Food.Models.Finish.Scallion"), 0.3, sss=0.1)
    pf.surface(scal, 40.0, 0.12, stretch=(1.0, 8.0, 1.0))
    pf.by_mask(scal, value=0.55, sat=-0.5)
    pf.cup.shift(scal, 1.0, value=-0.15, sat=0.2)
    squid = pf.food_material("Squid", pf.ACCENT["Squid"], SEAFOOD_ROUGH, sss=0.2)
    pf.surface(squid, 90.0, 0.08)
    pf.by_mask(squid, value=-0.25, sat=0.4)
    shrimp = pf.food_material("Shrimp", pf.ACCENT["Shrimp"], SEAFOOD_ROUGH, sss=0.2)
    pf.surface(shrimp, 120.0, 0.18, stretch=(6.0, 1.0, 1.0))
    pf.by_mask(shrimp, value=0.5, sat=-0.5)
    chili = pf.food_material("Chili", pf.finish_rgb(ctx, "Palette.Kimchi"), 0.25)
    oil = pf.food_material("PajeonOil", pf.mix(pf.finish_rgb(ctx, "Palette.Ceramic"), pf.look(ctx, "Juice"), OIL_TINT),
                           OIL_ROUGH)
    pf.surface(oil, 30.0, 0.12)
    return {"crust": crust, "cut": cut, "scallion": scal, "squid": squid, "shrimp": shrimp, "chili": chili,
            "oil": oil}


def _sector_points(rnd, n, r_in, r_out, a0, a1, margin):
    pts = []
    for _ in range(n):
        a = rnd.uniform(a0 + margin, a1 - margin)
        r = math.sqrt(rnd.uniform(r_in ** 2, r_out ** 2))
        pts.append((r * math.cos(a), r * math.sin(a), a))
    return pts


def _scallion(name, x, y, a, z, length, rnd, mat):
    bend = rnd.uniform(-0.25, 0.25)
    path = []
    for k in range(7):
        t = k / 6 - 0.5
        px = x + math.cos(a) * t * length - math.sin(a) * bend * length * (t * t - 0.25)
        py = y + math.sin(a) * t * length + math.cos(a) * bend * length * (t * t - 0.25)
        path.append((px, py, z))
    w, h = rnd.uniform(0.008, 0.012), 0.0024
    prof = [(w * math.cos(2 * math.pi * k / 8), h * math.sin(2 * math.pi * k / 8)) for k in range(8)]
    obj = geometry.sweep(name, prof, path)
    pale = rnd.random() < 0.3
    pf.mask(obj, lambda co: 0.8 if pale else 0.0)
    obj.data.materials.append(mat)
    return obj


def _squid(name, x, y, z, rnd, mat):
    obj = geometry.torus(name, rnd.uniform(0.014, 0.02), 0.0045, 16, 6)
    pf.place(obj, x, y, z, turn=rnd.uniform(0, math.pi), tilt=(rnd.uniform(-0.2, 0.2), 0.0), scale=1.0)
    for v in obj.data.vertices:
        v.co.z = z + (v.co.z - z) * 0.55
    pf.mask(obj, lambda co: 1.0 if co.z > z + 0.002 else 0.0)
    obj.data.materials.append(mat)
    return obj


def _shrimp(name, x, y, a, z, rnd, mat):
    rad = rnd.uniform(0.014, 0.018)
    path = [(x + rad * math.cos(a + t), y + rad * math.sin(a + t), z) for t in (math.pi * 1.25 * k / 9 for k in range(10))]
    prof = [(0.0065 * math.cos(2 * math.pi * k / 8), 0.0045 * math.sin(2 * math.pi * k / 8)) for k in range(8)]
    obj = geometry.sweep(name, prof, path)
    pf.mask(obj, lambda co: 0.5 + 0.5 * math.sin(math.atan2(co.y - y, co.x - x) * 9))
    obj.data.materials.append(mat)
    return obj


def _chili(name, x, y, z, rnd, mat):
    obj = geometry.cylinder(name, rnd.uniform(0.006, 0.009), 0.002, segments=10)
    pf.place(obj, x, y, z + 0.0005)
    obj.data.materials.append(mat)
    return obj


def _wedge(ctx, i, n, well, mats, radius, thick):
    """Wedge i of n: its slab and toppings, as one mesh."""
    rnd = kit.rng(ctx, "wedge", i)
    span = pf.TAU / n
    a0, a1 = i * span, (i + 1) * span
    mid = (a0 + a1) / 2
    off = (GAP * math.cos(mid), GAP * math.sin(mid))
    body, top_at = pf.slab(ctx.mesh_name("Wedge", i + 1), radius, thick, a0=a0, a1=a1, rings=9, wobble=WOBBLE,
                           bump=LUMPS, bump_freq=26.0, seed=1.0, centre=off, z0=well["top"], dome=0.08,
                           edge_pow=EDGE_THIN, fray=FRAY[0], fray_freq=FRAY[1], segs=int(span * FRAY[1] * FRAY_STEPS))
    pf.mask(body, lambda co: max(0.0, (math.hypot(co.x - off[0], co.y - off[1]) / radius - 0.82) / 0.18))
    pf.materials_of(body, [mats["crust"], mats["cut"]])
    parts = [body]
    name = "W%dT" % i
    for k, (x, y, a) in enumerate(_sector_points(rnd, SCALLIONS, radius * 0.25, radius * 0.85, a0, a1, 0.12)):
        parts.append(_scallion(name + "s%d" % k, x + off[0], y + off[1], a + rnd.uniform(-0.6, 0.6),
                               top_at(x, y) - 0.0012, rnd.uniform(0.07, 0.13) * radius / 0.3, rnd, mats["scallion"]))
    for k, (x, y, _) in enumerate(_sector_points(rnd, SQUID, radius * 0.3, radius * 0.8, a0, a1, 0.2)):
        parts.append(_squid(name + "q%d" % k, x + off[0], y + off[1], top_at(x, y), rnd, mats["squid"]))
    for k, (x, y, a) in enumerate(_sector_points(rnd, SHRIMP, radius * 0.35, radius * 0.7, a0, a1, 0.25)):
        parts.append(_shrimp(name + "p%d" % k, x + off[0], y + off[1], rnd.uniform(0, pf.TAU), top_at(x, y),
                             rnd, mats["shrimp"]))
    for k, (x, y, _) in enumerate(_sector_points(rnd, CHILI, radius * 0.2, radius * 0.85, a0, a1, 0.1)):
        parts.append(_chili(name + "c%d" % k, x + off[0], y + off[1], top_at(x, y), rnd, mats["chili"]))
    return pf.finish(parts, ctx.mesh_name("Wedge", i + 1)), (radius * 0.55 * math.cos(mid), radius * 0.55 * math.sin(mid))


def _leavings(ctx, stage, gone, n, well, mats, radius):
    """What the eaten wedges leave on the plate at a stage: an oil sheen where each lay, crumbs, a stray scallion."""
    rnd = kit.rng(ctx, "leave", stage)
    span = pf.TAU / n
    parts = []
    crumbs = []
    for i in gone:
        mid = (i + 0.5) * span
        cx, cy = radius * 0.5 * math.cos(mid), radius * 0.5 * math.sin(mid)
        parts.append(pf.blob("Oil%s%d" % (stage, i), (cx, cy), radius * 0.16, OIL_T * 0.6, seed=i * 1.7 + 0.3,
                             z0=well["top"] - OIL_T * 0.4, wobble=0.22, squash=(1.0, 0.7), turn=mid))
        parts[-1].data.materials.append(mats["oil"])
        for _ in range(CRUMBS_PER + len(gone) // 4):
            a = mid + rnd.uniform(-span / 2, span / 2)
            r = rnd.uniform(0.15, 0.95) * radius
            crumbs.append((r * math.cos(a), r * math.sin(a)))
    c = pf.crumbs("Crumb%s" % stage, crumbs, CRUMB, seed=len(gone), z0=well["top"])
    pf.mask(c, lambda co: 0.6)
    c.data.materials.append(mats["crust"])
    parts.append(c)
    if len(gone) >= 2:
        i = gone[-1]
        mid = (i + 0.5) * span
        x, y = radius * 0.7 * math.cos(mid), radius * 0.7 * math.sin(mid)
        parts.append(_scallion("Stray%s" % stage, x, y, mid + 1.2, well["top"] + 0.003, 0.07, rnd, mats["scallion"]))
    return pf.finish(parts, ctx.mesh_name("Leavings", stage))


def build(ctx):
    plate, well = _plated.house_plate(ctx)
    out = [plate]
    mats = _mats(ctx)
    full = ctx.stages[0]
    n = pf.portions_left(ctx, full)
    radius = well["r"] * REACH
    thick = (pf.stage_top(ctx, full) - well["top"]) * THICK
    wedges = [_wedge(ctx, i, n, well, mats, radius, thick) for i in range(n)]
    out += pf.show_pieces(ctx, wedges, NUDGE, NUDGE_TURN, maps=[MAP_COLOR, MAP_NORMAL],
                          uniform={MAP_ROUGHNESS: CRUST_UNIFORM})
    for s in ctx.stages[1:]:
        leave = _leavings(ctx, s, pf.gone_after(ctx, s), n, well, mats, radius)
        out.append(ctx.tag(leave, ROLE_SOLID, stages=[s], maps=[MAP_COLOR], uniform={MAP_ROUGHNESS: LEAVINGS_ROUGH}))
    return out


def _kind_r(dish, ctx):
    return pf.piece_size(ctx, ctx.values["Models"]["Plated"][dish.item["variant"]["item"]]["Kind"])[0]


def morsel_inside(dish):
    return _mats(dish)["cut"]


def morsel(dish, ctx, name):
    """A chopstick-torn piece of the pancake (pf.morsel_piece): crisp-edged, a scallion length and a squid ring
    pressed in, on z 0 in its own frame."""
    mats = _mats(dish)
    r = _kind_r(dish, ctx)
    thick = (pf.stage_top(dish, dish.stages[0]) - _plated_well_top(dish)) * THICK
    body, top_at = pf.slab(name + "Body", r, thick, rings=7, wobble=0.18, bump=LUMPS, bump_freq=26.0, seed=4.0,
                           z0=0.0, dome=0.08)
    pf.mask(body, lambda co: max(0.0, (math.hypot(co.x, co.y) / r - 0.75) / 0.25))
    pf.materials_of(body, [mats["crust"], mats["cut"]])
    rnd = kit.rng(dish, "morsel")
    parts = [body, _scallion(name + "S", 0.0, r * 0.15, 0.4, top_at(0.0, r * 0.15) - 0.0012, r * 1.3, rnd,
                             mats["scallion"]),
             _squid(name + "Q", -r * 0.3, -r * 0.25, top_at(-r * 0.3, -r * 0.25), rnd, mats["squid"])]
    return pf.finish(parts, name)


def _plated_well_top(dish):
    """The well top the dish's food stands on (the WellStep's top in the dump)."""
    step = dish.piece("WellStep")
    return step["cf"]["pos"][1] + step["size"][0] / 2
