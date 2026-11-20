"""Black sesame pudding ("black sesame moon") on the house plate: a turned-out pudding, glossy charcoal flecked with
ground sesame, a pale cream crescent laid on top, black and white seeds, in a pool of dark sesame sauce. Each stage is
one sculpt of the whole dish: a spoon takes the pudding from the front a portion at a time, leaving one smooth, gently
hollowed spoon face (matte, the fine grain showing) that leans back toward the top; once less than half is left the
spoon has taken its top down too. The sauce pool is dragged out into one smear toward the side the spoon works from,
with a few seeds on the plate. p0 is the smeared sauce and seeds left on the plate."""
import math

from lib import geometry
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from table import _kit as kit
from table import _plated
from table import _plated_food as pf

NAME = "SesamePudding"
REACH = 0.46  # the pudding's foot radius over the well's flat radius
TOP_SHARE = 0.84  # its top radius over its foot's
HIGH = 0.82  # its height over the full stage's food height above the well
EDGE = 0.3  # the soft shoulder, a share of the height
BELLY = 0.06  # the sides bow out by this share of the foot radius (a turned-out pudding slumps a little)
SIDE_ROWS = 14  # profile points up the side: the spoon face is drawn from the side's vertices, so they set its detail
TOP_ROWS = 10  # rings across the top, likewise for a top the spoon takes down
SEGMENTS = 96
FACE_LEAN = 0.35  # the spoon face leans back toward the top: the top edge sits this share of the height further in
FACE_HOLLOW = 0.45  # the face's hollow (the spoon's bowl) at its middle, a share of a portion's width
FACE_RIDGE = 0.004  # studs: the faint ridges between spoon passes across the face
FACE_RIDGES = 3  # passes across the face
FACE_RAG = 0.0015  # studs of grain in the face
LOW_SHARE = 0.5  # with less than this share left the spoon has taken the top down to the stage's parts height
POOL = 1.5  # the sauce pool's radius over the pudding's foot
SMEAR = 0.8  # the spoon's smear: how far it is drawn past the pool at the finish, over the pudding's foot radius
# (kept inside the well); it is about a third as wide as long
SAUCE_T = 0.003
POOL_RINGS = 7  # the pool's rounded edge catches the light: more rings than a small smear
SAUCE_ROUGH = 0.06  # the sesame sauce is glossy: the dish bakes a roughness map, not one swatch
SAUCE_GRAIN = (0.5, 0.0008)  # the sauce's grain relief: strength, depth (studs)
SAUCE_RIPPLE = 0.0005  # studs of slow ripple in the pool's surface: its rounded body keeps catching light to the end
SEEDS = 26
SEED = 0.007
SPILT = 3  # seeds dropped on the plate, at most
PUDDING_ROUGH = 0.32  # satin: the skin's highlights stay small, so the base does not mirror the plate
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
    sauce = pf.food_material("SesameSauce", pf.look(ctx, "Juice"), SAUCE_ROUGH)
    # ground sesame in the sauce: a fine grain in tone and relief, so the gloss breaks up as it does on the pudding
    pf.surface(sauce, 25.0, 0.06, bump=SAUCE_GRAIN[0], depth=SAUCE_GRAIN[1])
    pf.cup.speckle(sauce, 1.0, 260.0, 0.12, value=0.5, sat=-0.2)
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


def _profile(ctx, well):
    """The turned-out pudding's section [(r, z)] from the bottom centre round the side and over the top: a slumped bell,
    sides bowing out a little, a soft shoulder, a flat top in TOP_ROWS rings."""
    r0, r1, h = _dims(ctx, well)
    z0 = well["top"]
    e = h * EDGE
    prof = [(0.0, z0), (r0 * 0.5, z0)]
    for k in range(SIDE_ROWS + 1):
        t = k / SIDE_ROWS
        rr = r0 + (r1 - r0) * t * t + r0 * BELLY * math.sin(math.pi * t)
        prof.append((rr, z0 + (h - e) * t))
    for k in range(1, 6):
        a = math.pi / 2 * k / 5
        prof.append((r1 - e + e * math.cos(a), z0 + h - e + e * math.sin(a)))
    top_r = r1 - e
    prof += [(top_r * (1 - k / TOP_ROWS), z0 + h) for k in range(1, TOP_ROWS)] + [(0.0, z0 + h)]
    return prof


def _face_x(ctx, well, scoops, y, z):
    """Where the spoon face stands (x) at (y, z): leaning back toward the top, hollowed like a spoon's bowl, a faint
    ridge between passes."""
    r0, _, h = _dims(ctx, well)
    n = pf.portions_left(ctx, ctx.stages[0])
    width = 2 * r0 / n
    zr = min(1.0, max(0.0, (z - well["top"]) / h))
    across = min(1.0, abs(y) / r0)
    keep = r0 - width * scoops
    lean = h * FACE_LEAN * (zr - 0.5)
    hollow = width * FACE_HOLLOW * (1 - across * across) * 4 * zr * (1 - zr)
    ridge = FACE_RIDGE * math.cos(math.pi * FACE_RIDGES * y / r0)
    return keep - lean - hollow + ridge + FACE_RAG * pf.n3(y * 120, z * 120, scoops)


def _pudding(name, ctx, well, mats, scoops, stage):
    """The pudding less `scoops` spoonfuls taken from +x; None when every portion is gone. The spoon face and a
    taken-down top are drawn by moving the side's and top's vertices onto them (no boolean cuts, so no slivers or
    spikes); those vertices take MASK 1, the matte spooned grain."""
    n = pf.portions_left(ctx, ctx.stages[0])
    if scoops >= n:
        return None
    _, _, h = _dims(ctx, well)
    z0 = well["top"]
    low = pf.share(ctx, stage) < LOW_SHARE
    top = z0 + min(h, pf.stage_top(ctx, stage) - z0) if low else z0 + h
    obj = kit.lathe(name, _profile(ctx, well), SEGMENTS)
    obj.data.materials.append(mats["body"])
    spooned = []
    for v in obj.data.vertices:
        moved = False
        if scoops:
            fx = _face_x(ctx, well, scoops, v.co.y, v.co.z)
            if v.co.x > fx:
                v.co.x = fx
                moved = True
        if v.co.z > top:
            v.co.z = top + FACE_RAG * pf.n3(v.co.x * 120, v.co.y * 120, 0.5)
            moved = True
        spooned.append(1.0 if moved else 0.0)
    att = obj.data.attributes.new(pf.MASK, "FLOAT", "POINT")
    for d, m in zip(att.data, spooned):
        d.value = m
    return obj, top


def _keep_x(ctx, well, scoops):
    """Points with x below this are still on the pudding after `scoops` spoonfuls."""
    r0 = _dims(ctx, well)[0]
    n = pf.portions_left(ctx, ctx.stages[0])
    return r0 - 2 * r0 / n * scoops


def _toppings(ctx, stage, well, mats, scoops, top):
    """The cream crescent and seeds on the top, those the spoon has not taken; none once the top is taken down."""
    r0, r1, h = _dims(ctx, well)
    if top < well["top"] + h:
        return []
    keep = _keep_x(ctx, well, scoops) - 0.01 - h * FACE_LEAN / 2
    parts = []
    cx = -r1 * 0.28  # the crescent lies inside the flat top, clear of the shoulder
    if cx + r1 * 0.2 < keep:
        moon = geometry.crescent("Moon%s" % stage, r1 * 0.4, r1 * 0.34, r1 * 0.15, 0.01, segments=40, bevel_width=0.003)
        geometry.apply_modifiers(moon)
        pf.place(moon, cx, 0.0, top + 0.003, turn=2.4)
        moon.data.materials.append(mats["cream"])
        parts.append(moon)
    rnd = kit.rng(ctx, "seeds")
    on = [p for p in kit.scatter(len(ctx.id), SEEDS, (r1 - h * EDGE) * 0.9, SEED * 1.5)]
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
    """The sauce pool round the pudding, drawn out by the spoon into one smear toward +x as portions go; a few seeds
    dropped on the plate along it."""
    r0 = _dims(ctx, well)[0]
    rnd = kit.rng(ctx, "sauce", stage)
    left = pf.share(ctx, stage)
    parts = []
    pool = pf.blob("Pool%s" % stage, (r0 * 0.2 * (1 - left), 0.0), r0 * POOL * (0.75 + 0.25 * left),
                   SAUCE_T, seed=0.4, z0=well["top"] - SAUCE_T * 0.3, wobble=0.12, rings=POOL_RINGS, bump=SAUCE_RIPPLE,
                   bump_freq=40.0)
    pool.data.materials.append(mats["sauce"])
    parts.append(pool)
    if scoops:
        # the smear starts inside the pool and runs out past its edge: one pool drawn out, not a separate shape
        reach = r0 * SMEAR * (1 - left)
        cx = r0 * POOL * 0.7 + reach * 0.3
        smear = pf.blob("Smear%s" % stage, (cx, r0 * 0.15), reach * 0.5 + r0 * 0.25, SAUCE_T * 0.7, seed=1.7,
                        z0=well["top"] - SAUCE_T * 0.25, wobble=0.15, squash=(1.0, 0.36), turn=0.12)
        smear.data.materials.append(mats["sauce"])
        parts.append(smear)
        k = min(SPILT, scoops)
        pts = [(cx + rnd.uniform(-0.4, 0.6) * reach, r0 * 0.15 + rnd.uniform(-0.15, 0.15) * reach) for _ in range(k)]
        c = pf.crumbs("Spilt%s" % stage, pts, SEED, seed=scoops, z0=well["top"], flat=0.45, jag=0.15)
        c.data.materials.append(mats["black"])
        parts.append(c)
    pf.mask(pool, lambda co: 0.0)
    return parts


def build(ctx):
    plate, well = _plated.house_plate(ctx)
    out = [plate]
    mats = _mats(ctx)
    n = pf.portions_left(ctx, ctx.stages[0])
    for s in ctx.stages:
        scoops = n - pf.portions_left(ctx, s)
        parts = []
        made = _pudding("Pudding%s" % s, ctx, well, mats, scoops, s)
        if made is not None:
            pudding, top = made
            parts = [pudding] + _toppings(ctx, s, well, mats, scoops, top)
        parts += _sauce(ctx, s, well, mats, scoops)
        dish = pf.finish(parts, ctx.mesh_name("Dish", s))
        out.append(ctx.tag(dish, ROLE_SOLID, stages=[s], maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS]))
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
