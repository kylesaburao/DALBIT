"""Black sesame pudding ("black sesame moon") on the house plate: a turned-out pudding, glossy charcoal flecked with
ground sesame, a pale cream crescent laid on top, black and white seeds, in a pool of dark sesame sauce. Each stage is
one sculpt of the whole dish: a spoon takes the pudding from the front a portion at a time, leaving scalloped spoon
faces (matte, the fine grain showing), drag marks in the sauce and a few seeds on the plate. p0 is the sauce smears
and seeds left on the plate."""
import math

from lib import geometry
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from table import _kit as kit
from table import _plated
from table import _plated_food as pf

NAME = "SesamePudding"
REACH = 0.46  # the pudding's foot radius over the well's flat radius
TOP_SHARE = 0.86  # its top radius over its foot's
HIGH = 0.82  # its height over the full stage's food height above the well
EDGE = 0.18  # the rounded top edge, a share of the height
SPOON = (0.8, 1.35, 0.7)  # a spoon scoop's half sizes over (a portion's width, the radius / SPOON_ACROSS, the height)
SPOON_ROWS = ((0.85, 1.0), (0.25, 0.6))  # each row of scoops: its middle's height and its depth, shares of the height
SPOON_ACROSS = 3  # scoops side by side per portion
POOL = 1.5  # the sauce pool's radius over the pudding's foot
SAUCE_T = 0.003
SEEDS = 26
SEED = 0.007
PUDDING_ROUGH = 0.22
INSIDE_ROUGH = 0.55  # a spooned face is matte, the turned-out skin glossy
INSIDE_LIFT = 0.4  # a spooned face's value lift: the grain catches light the skin doesn't
MORSEL_HIGH = 0.75  # a spoonful's height over its radius
CREAM = (246, 240, 226)  # sweet cream: the crescent's colour (no Kit food names it)
DETAILS = (("whole dish", [0, 0.1, 0], 0.7, 35, 30), ("from above", [0, 0.1, 0], 0.7, 0, 85),
           ("spooned face", [0.05, 0.13, 0], 0.3, 40, 30))


def _mats(ctx):
    body = pf.food_material("SesameBody", pf.look(ctx, "Food"), PUDDING_ROUGH, sss=0.05)
    pf.surface(body, 30.0, 0.08)
    pf.cup.speckle(body, 1.0, 260.0, 0.2, value=-0.5)
    pf.cup.speckle(body, 1.0, 180.0, 0.08, value=0.6, sat=-0.2)
    pf.by_mask(body, value=INSIDE_LIFT, sat=-0.05)
    grain = pf.cup.noise(body, 1.0, 300.0, detail=2.0)
    pf.cup.bump(body, pf.cup.math_op(body, "MULTIPLY", grain, pf.mask_socket(body)), 0.6, 0.0015, 1.0)
    sauce = pf.food_material("SesameSauce", pf.look(ctx, "Juice"), 0.15)
    pf.surface(sauce, 25.0, 0.1)
    pf.by_mask(sauce, value=0.5)
    cream = pf.food_material("Cream", CREAM, 0.35, sss=0.2)
    pf.surface(cream, 60.0, 0.04, bump=0.3, depth=0.001)
    inside = pf.food_material("SesameInside", pf.look(ctx, "Food"), INSIDE_ROUGH, sss=0.05)
    pf.surface(inside, 30.0, 0.08)
    pf.cup.speckle(inside, 1.0, 260.0, 0.2, value=-0.5)
    pf.cup.shift(inside, 1.0, value=INSIDE_LIFT, sat=-0.05)
    pf.cup.bump(inside, pf.cup.noise(inside, 1.0, 300.0, detail=2.0), 0.6, 0.0015, 1.0)
    black = pf.food_material("SeedBlack", pf.look(ctx, "Juice"), 0.3)
    white = pf.food_material("SeedWhite", pf.finish_rgb(ctx, "Food.Models.Finish.Sesame"), 0.4)
    return {"body": body, "inside": inside, "sauce": sauce, "cream": cream, "black": black, "white": white}


def _dims(ctx, well):
    r = well["r"] * REACH
    h = (pf.stage_top(ctx, ctx.stages[0]) - well["top"]) * HIGH
    return r, r * TOP_SHARE, h


def _pudding(name, ctx, well, mats, scoops):
    """The pudding less `scoops` spoonfuls taken from +x; None when every portion is gone."""
    n = pf.portions_left(ctx, ctx.stages[0])
    if scoops >= n:
        return None
    r0, r1, h = _dims(ctx, well)
    z0 = well["top"]
    e = h * EDGE
    prof = [(0.0, z0), (r0, z0), (r0 + (r1 - r0) * 0.5, z0 + h * 0.5), (r1, z0 + h - e)]
    prof += [(r1 - e + e * math.cos(a), z0 + h - e + e * math.sin(a)) for a in (0.4, 0.8, 1.2)]
    prof += [(r1 - e, z0 + h), (0.0, z0 + h)]
    obj = kit.lathe(name, prof, 48)
    obj.data.materials.append(mats["body"])
    width = 2 * r0 / n
    rnd = kit.rng(ctx, "scoops")
    for i in range(scoops):
        for row, (lift, deep) in enumerate(SPOON_ROWS):
            for j in range(SPOON_ACROSS):
                sx, sy, sz = width * SPOON[0], r0 * SPOON[1] / SPOON_ACROSS, h * SPOON[2] * deep
                cx = r0 - width * (i + 0.4) + rnd.uniform(-0.12, 0.12) * width
                cy = (j - (SPOON_ACROSS - 1) / 2) * 2 * r0 / SPOON_ACROSS + rnd.uniform(-0.06, 0.06) * r0
                cut = pf.ellipsoid((cx, cy, z0 + h * lift), (sx, sy, sz),
                                   (rnd.uniform(-0.2, 0.2), rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3)))
                pf.subtract(obj, cut)

    def inner(co):
        rr = math.hypot(co.x, co.y)
        t = min(1.0, max(0.0, (co.z - z0) / h))
        skin = r0 + (r1 - r0) * min(1.0, t / (1 - EDGE)) - 0.004
        return 1.0 if (rr < skin and co.z < z0 + h - 0.004 and co.z > z0 + 0.002) else 0.0
    pf.mask(obj, inner)
    return obj


def _keep_x(ctx, well, scoops):
    """Points with x below this are still on the pudding after `scoops` spoonfuls."""
    r0 = _dims(ctx, well)[0]
    n = pf.portions_left(ctx, ctx.stages[0])
    return r0 - 2 * r0 / n * scoops


def _toppings(ctx, stage, well, mats, scoops):
    r0, r1, h = _dims(ctx, well)
    top = well["top"] + h
    keep = _keep_x(ctx, well, scoops) - 0.01
    parts = []
    cx = -r1 * 0.35
    if cx + r1 * 0.2 < keep:
        moon = geometry.crescent("Moon%s" % stage, r1 * 0.42, r1 * 0.36, r1 * 0.16, 0.01, segments=40, bevel_width=0.003)
        geometry.apply_modifiers(moon)
        pf.place(moon, cx, 0.0, top + 0.003, turn=2.4)
        moon.data.materials.append(mats["cream"])
        parts.append(moon)
    rnd = kit.rng(ctx, "seeds")
    on = [p for p in kit.scatter(len(ctx.id), SEEDS, r1 * 0.75, SEED * 1.5)]
    black = [p for k, p in enumerate(on) if k % 3 and p[0] < keep]
    white = [p for k, p in enumerate(on) if not k % 3 and p[0] < keep]
    for pts, mat, key in ((black, mats["black"], "B"), (white, mats["white"], "W")):
        if pts:
            c = pf.crumbs("Seed%s%s" % (key, stage), pts, SEED, seed=rnd.random(), z0=top - SEED * 0.15, flat=0.45,
                          jag=0.15)
            c.data.materials.append(mat)
            parts.append(c)
    return parts


def _sauce(ctx, stage, well, mats, scoops):
    """The sauce pool, dragged by the spoon toward +x as portions go; spilt seeds on the plate."""
    r0 = _dims(ctx, well)[0]
    rnd = kit.rng(ctx, "sauce", stage)
    left = pf.share(ctx, stage)
    parts = []
    pool = pf.blob("Pool%s" % stage, (r0 * 0.2 * (1 - left), 0.0), r0 * POOL * (0.7 + 0.3 * left),
                   SAUCE_T * (0.6 + 0.4 * left), seed=0.4, z0=well["top"] - SAUCE_T * 0.3, wobble=0.2 + 0.25 * (1 - left))
    pf.mask(pool, lambda co: 0.0)
    pool.data.materials.append(mats["sauce"])
    parts.append(pool)
    for k in range(scoops // 2 + (1 if scoops else 0)):
        a = rnd.uniform(-0.6, 0.6)
        x0 = r0 * (0.6 + 0.2 * k / max(1, scoops))
        drag = pf.blob("Drag%s%d" % (stage, k), (x0 + r0 * 0.5 * math.cos(a), r0 * 0.5 * math.sin(a)), r0 * 0.45,
                       SAUCE_T * 0.8, seed=k + 0.9, z0=well["top"] - SAUCE_T * 0.1, wobble=0.12, squash=(1.0, 0.32),
                       turn=a)
        pf.mask(drag, lambda co: 0.4)
        drag.data.materials.append(mats["sauce"])
        parts.append(drag)
    if scoops:
        pts = [(rnd.uniform(0.3, 1.5) * r0, rnd.uniform(-0.8, 0.8) * r0) for _ in range(2 + scoops)]
        c = pf.crumbs("Spilt%s" % stage, pts, SEED, seed=scoops, z0=well["top"], flat=0.45, jag=0.15)
        c.data.materials.append(mats["black"])
        parts.append(c)
    return parts


def build(ctx):
    plate, well = _plated.house_plate(ctx)
    out = [plate]
    mats = _mats(ctx)
    n = pf.portions_left(ctx, ctx.stages[0])
    for s in ctx.stages:
        scoops = n - pf.portions_left(ctx, s)
        parts = [_pudding("Pudding%s" % s, ctx, well, mats, scoops)]
        if parts[0] is not None:
            parts += _toppings(ctx, s, well, mats, scoops)
        parts += _sauce(ctx, s, well, mats, scoops)
        dish = pf.finish(parts, ctx.mesh_name("Dish", s))
        out.append(ctx.tag(dish, ROLE_SOLID, stages=[s], maps=[MAP_COLOR, MAP_NORMAL],
                           uniform={MAP_ROUGHNESS: PUDDING_ROUGH}))
    return out


def morsel_inside(dish):
    return _mats(dish)["inside"]


def morsel(dish, ctx, name):
    """A spoonful of the pudding (pf.morsel_piece): a scalloped mound of the spooned grain with a strip of the glossy
    skin down one side, a sliver of the cream crescent and a few seeds, on z 0 in its own frame."""
    mats = _mats(dish)
    kind = ctx.values["Models"]["Plated"][dish.item["variant"]["item"]]["Kind"]
    r, _ = pf.piece_size(ctx, kind)
    h = r * MORSEL_HIGH
    body = kit.mound(name + "Body", r, h, seed=2.2, bumps=0.1)
    body.data.materials.append(mats["body"])
    pf.mask(body, lambda co: 0.0 if co.x < -r * 0.45 else 1.0)
    sliver = geometry.crescent(name + "Cream", r * 0.45, r * 0.38, r * 0.18, 0.006, segments=24)
    pf.place(sliver, -r * 0.45, 0.0, h * 0.62, turn=0.3, tilt=(0.0, -0.5))
    sliver.data.materials.append(mats["cream"])
    seeds = pf.crumbs(name + "Seed", [(r * 0.1, r * 0.2), (-r * 0.2, -r * 0.3), (r * 0.35, -r * 0.1)], SEED, seed=0.7,
                      z0=h * 0.85, flat=0.45, jag=0.15)
    seeds.data.materials.append(mats["white"])
    return pf.finish([body, sliver, seeds], name)
