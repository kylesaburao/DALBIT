"""Pine cloud tea set (pine-needle tea and yakgwa) on the house plate: a small handle-less porcelain cup of pale pine
tea, honey-soaked flower-shaped yakgwa cookies with a pine nut on each, and a sprig of pine needles. The cup and the
sprig are one mesh each in every stage; each yakgwa is its own mesh, shown until eaten; the tea is sculpted per stage
at its level (STAGES); each later stage has its own leavings: honey smears where cookies lay, crumbs, a fallen pine
nut. p0 is the empty cup's last film of tea with a needle in it and the plate's leavings."""
import math

import bmesh

from lib import geometry
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID, roblox_matrix
from table import _kit as kit
from table import _plated
from table import _plated_food as pf

NAME = "PineTeaSet"
# per portions eaten (0 = served .. 6 = finished): (cookies left, the tea's level as a share of the full pour)
STAGES = ((5, 1.0), (4, 0.6), (3, 0.48), (3, 0.36), (2, 0.25), (1, 0.12), (0, 0.0))
CUP_R = 0.36  # the cup's lip radius over the well's flat radius
CUP_H = 0.82  # its height over the full stage's food height above the well
CUP_AT = (-0.42, 0.3)  # its middle on the plate, over the well's flat radius
CUP_WALL = 0.007
FULL_POUR = 0.82  # the full tea's level up the cup's inside
FILM = 0.0025  # studs of tea left at the bottom when drunk
HONEYED = 0.7  # the cookie's colour: the parts' food colour this far toward the syrup it soaks in
LOBES = 8
LOBE = 0.11
# over the well's radius: clear of each other and of the cup at the parts' cookie size (Kit.Food.Models.Pieces)
COOKIE_SPOTS = ((0.30, -0.42), (0.62, -0.08), (0.22, 0.0), (-0.12, -0.40), (0.40, 0.36))
GLAZE_ROUGH = 0.12
COOKIE_ROUGH = 0.25
SPRIG_AT = (-0.75, -0.05)  # over the well's radius, by the cup's foot
SPRIG_TURN = -1.2  # radians: it points round the well, away from the cup
TOP_RINGS = 16  # rings across the tea's surface, so its edge darkening stays a narrow band
MENISCUS = 0.0012  # studs the tea climbs the cup's wall
TEA_ROUGH = 0.3
TEA_SPEC = 0.0  # no specular: at a grazing view a reflecting surface trades its diffuse colour for the reflected
# surroundings (dark in the turnaround, so the tea went olive); diffuse only reads the same green-gold from every side
HONEY_AMBER = 0.6  # the honey trace: the parts' sauce colour this far toward caramel (a thin amber film)
HONEY_R = 0.07  # a honey trace's radius over the well's flat radius: where a cookie lay, not a cookie's size
HONEY_T = 0.0012  # studs
CRUMB_ROUGH = 0.75  # the crumbs are the dry inside, not the glazed crust
CRUMB_SPEC = 0.2
CRUMB = 0.006  # studs across a crumb
CRUMBS_PER = 2  # crumbs where each cookie lay
NUDGE = 0.006  # studs a cookie may be pushed per later stage (half of it each way; the gaps between cookies are wider)
NUDGE_TURN = 12.0  # degrees likewise
NEEDLES = 18
DETAILS = (("whole set", [0, 0.1, 0], 0.8, 35, 30), ("from above", [0, 0.1, 0], 0.8, 0, 85),
           ("cup and cookie", [-0.1, 0.12, -0.05], 0.36, 30, 35))


def _mats(ctx):
    glaze = pf.food_material("CupGlaze", pf.finish_rgb(ctx, "Palette.Ceramic"), GLAZE_ROUGH)
    pf.surface(glaze, 20.0, 0.03)
    pf.cup.speckle(glaze, 1.0, 120.0, 0.03, value=-0.25)
    # satin and low in specular, so the tea reads its own colour from above and from the side alike
    tea = pf.food_material("PineTea", pf.ACCENT["PineTea"], TEA_ROUGH, spec=TEA_SPEC)
    pf.surface(tea, 15.0, 0.04)
    pf.by_mask(tea, value=-0.15, sat=0.15)
    cookie = pf.food_material("Yakgwa", pf.mix(pf.look(ctx, "Food"), pf.ACCENT["Syrup"], HONEYED), COOKIE_ROUGH)
    pf.surface(cookie, 35.0, 0.18, sat=0.3)
    pf.cup.bump(cookie, pf.cup.crackle(cookie, 1.0, 70.0, 0.08), -0.7, 0.002, 1.0)
    pf.by_mask(cookie, value=0.25, sat=-0.1)
    nut = pf.food_material("PineNut", pf.ACCENT["PineNut"], 0.45)
    pf.surface(nut, 200.0, 0.06)
    honey = pf.food_material("Honey", pf.mix(pf.look(ctx, "Juice"), pf.ACCENT["Caramel"], HONEY_AMBER), 0.05)
    pf.surface(honey, 30.0, 0.06)
    crumb = pf.food_material("YakgwaCrumb", pf.look(ctx, "FoodCore"), CRUMB_ROUGH, spec=CRUMB_SPEC)
    pf.surface(crumb, 150.0, 0.12)
    needle = pf.food_material("PineNeedle", pf.ACCENT["PineNeedle"], 0.4)
    pf.surface(needle, 60.0, 0.12, stretch=(1.0, 1.0, 10.0))
    pf.by_mask(needle, value=0.5, sat=-0.2)
    return {"glaze": glaze, "tea": tea, "cookie": cookie, "nut": nut, "honey": honey, "needle": needle,
            "crumb": crumb}


def _cup(ctx, well, mats):
    r = well["r"] * CUP_R
    h = (pf.stage_top(ctx, ctx.stages[0]) - well["top"]) * CUP_H
    cup, inner = kit.bowl(ctx.mesh_name("Cup"), r, h, CUP_WALL, r * 0.55, h * 0.1, segments=56)
    cx, cy = (v * well["r"] for v in CUP_AT)
    pf.place(cup, cx, cy, well["top"])
    cup.data.materials.append(mats["glaze"])
    pf.cup.shade(cup)
    return cup, inner, (cx, cy)


def _fill(name, inner, level, gap):
    """The tea in the cup from its floor to `level`, following the inside `gap` in from it, its surface in TOP_RINGS
    rings climbing MENISCUS at the wall (kit.fill's surface is one fan, which smears the edge band across it)."""
    floor = kit.floor_top(inner) + gap
    walls = [(max(kit.radius_at(inner, y) - gap, gap), y) for y in (floor + (level - floor) * k / 4 for k in range(5))]
    rw = walls[-1][0]
    walls[-1] = (rw, level + MENISCUS)
    top = [(rw * (1 - k / TOP_RINGS), level + MENISCUS * (1 - k / TOP_RINGS) ** 6) for k in range(1, TOP_RINGS)]
    return kit.lathe(name, [(0.0, floor)] + walls + top + [(0.0, level)], 48)


def _tea(ctx, stage, well, mats, inner, at, level):
    """The tea at `level` (a share of the full pour); a film with a dark ring and a needle when drunk."""
    floor = kit.floor_top(inner)
    lip = inner[-1][1]
    top = floor + (lip - floor) * FULL_POUR * level if level > 0 else floor + FILM
    tea = _fill("Tea%s" % stage, inner, top, 0.0015)
    pf.place(tea, at[0], at[1], well["top"])
    edge = kit.radius_at(inner, top) - 0.006
    pf.mask(tea, lambda co: 1.0 if math.hypot(co.x - at[0], co.y - at[1]) > edge else 0.0)
    tea.data.materials.append(mats["tea"])
    parts = [tea]
    if level <= 0:
        parts.append(_needle("Dreg", at[0], at[1], well["top"] + top + 0.001, 0.4, 0.035, mats))
    return pf.finish(parts, ctx.mesh_name("Tea", stage))


def _needle(name, x, y, z, turn, length, mats, rise=0.0):
    path = [(x + math.cos(turn) * length * t, y + math.sin(turn) * length * t, z + rise * t) for t in (0, 0.5, 1)]
    prof = [(0.0016 * math.cos(2 * math.pi * k / 5), 0.0016 * math.sin(2 * math.pi * k / 5)) for k in range(5)]
    obj = geometry.sweep(name, prof, path)
    obj.data.materials.append(mats["needle"])
    return obj


def _sprig(ctx, well, mats):
    x0, y0 = (v * well["r"] for v in SPRIG_AT)
    z = well["top"] + 0.004
    rnd = kit.rng(ctx, "sprig")
    twig = _needle("Twig", x0, y0, z, SPRIG_TURN, well["r"] * 0.32, mats)
    pf.mask(twig, lambda co: 1.0)
    parts = [twig]
    for k in range(NEEDLES):
        t = k / NEEDLES
        bx = x0 + math.cos(SPRIG_TURN) * well["r"] * 0.32 * t
        by = y0 + math.sin(SPRIG_TURN) * well["r"] * 0.32 * t
        side = 1 if k % 2 else -1
        nd = _needle("N%d" % k, bx, by, z + 0.001, SPRIG_TURN + side * rnd.uniform(0.5, 0.9), rnd.uniform(0.05, 0.08),
                     mats,
                     rise=rnd.uniform(0.0, 0.01))
        pf.mask(nd, lambda co: 0.0)
        parts.append(nd)
    return pf.finish(parts, ctx.mesh_name("Sprig"))


def _nut(name, x, y, z, turn, mats):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.006)
    for v in bm.verts:
        v.co.x *= 1.9 * (1 + 0.25 * max(0.0, v.co.x) / 0.006)
        v.co.z *= 0.75
    obj = geometry._object(name, bm)
    pf.place(obj, x, y, z, turn=turn)
    obj.data.materials.append(mats["nut"])
    return obj


def _cookie_size(ctx):
    """A yakgwa's (radius without its lobes, thickness): the parts' round piece at its largest jitter."""
    r, h = pf.piece_size(ctx, ctx.values["Models"]["Plated"][ctx.item["variant"]["item"]]["Kind"])
    return r / (1 + LOBE), h


def _cookie(ctx, i, well, mats):
    rnd = kit.rng(ctx, "cookie", i)
    r, t = _cookie_size(ctx)
    x, y = (v * well["r"] for v in COOKIE_SPOTS[i])
    body, top_at = pf.slab("Body%d" % i, r, t, rings=8, wobble=0.04, bump=0.0025, bump_freq=60.0,
                           seed=i * 1.9, centre=(x, y), z0=well["top"], edge_pow=4, lobes=LOBES, lobe_amp=LOBE,
                           turn=rnd.uniform(0, pf.TAU), dome=0.1)
    pf.mask(body, lambda co: max(0.0, 1 - math.hypot(co.x - x, co.y - y) / (r * 0.45)))
    body.data.materials.append(mats["cookie"])
    nut = _nut("Nut%d" % i, x, y, top_at(0, 0) - 0.002, rnd.uniform(0, pf.TAU), mats)
    return pf.finish([body, nut], ctx.mesh_name("Yakgwa", i + 1)), (x, y)


def _leavings(ctx, stage, well, mats, gone, spots):
    rnd = kit.rng(ctx, "leave", stage)
    parts = []
    crumbs = []
    for i in gone:
        x, y = spots[i]
        sm = pf.blob("Honey%s%d" % (stage, i), (x, y), well["r"] * HONEY_R, HONEY_T, seed=i + 0.4,
                     z0=well["top"] - HONEY_T * 0.4, wobble=0.4, squash=(1.0, 0.5), turn=rnd.uniform(0, 3))
        sm.data.materials.append(mats["honey"])
        parts.append(sm)
        crumbs += [(x + rnd.uniform(-1, 1) * 0.04, y + rnd.uniform(-1, 1) * 0.04) for _ in range(CRUMBS_PER)]
    c = pf.crumbs("Crumb%s" % stage, crumbs, CRUMB, seed=len(gone), z0=well["top"])
    pf.mask(c, lambda co: 0.0)
    c.data.materials.append(mats["crumb"])
    parts.append(c)
    if len(gone) >= 2:
        x, y = spots[gone[1]]
        parts.append(_nut("Fallen%s" % stage, x + 0.04, y - 0.03, well["top"] + 0.004, 1.1, mats))
    return pf.finish(parts, ctx.mesh_name("Leavings", stage))


def build(ctx):
    plate, well = _plated.house_plate(ctx)
    out = [plate]
    mats = _mats(ctx)
    n = pf.portions_left(ctx, ctx.stages[0])
    assert len(STAGES) == n + 1, "%s: STAGES has one row per portions eaten" % ctx.id
    cup, inner, at = _cup(ctx, well, mats)
    out.append(ctx.tag(cup, ROLE_SOLID, maps=[MAP_COLOR], uniform={MAP_ROUGHNESS: GLAZE_ROUGH}))
    out.append(ctx.tag(_sprig(ctx, well, mats), ROLE_SOLID, maps=[MAP_COLOR], uniform={MAP_ROUGHNESS: COOKIE_ROUGH}))
    spots = []
    rnd = kit.rng(ctx, "nudge")
    for i in range(STAGES[0][0]):
        cookie, spot = _cookie(ctx, i, well, mats)
        spots.append(spot)
        shown = [s for s in ctx.stages if STAGES[n - pf.portions_left(ctx, s)][0] > i]
        out.append(ctx.tag(cookie, ROLE_SOLID, stages=shown[:1], maps=[MAP_COLOR, MAP_NORMAL],
                           uniform={MAP_ROUGHNESS: COOKIE_ROUGH}))
        # each later stage pushes it a little, as fingers and chopsticks take its neighbours
        dx = dy = turn = 0.0
        for s in shown[1:]:
            dx += rnd.uniform(-NUDGE, NUDGE) / 2
            dy += rnd.uniform(-NUDGE, NUDGE) / 2
            turn += rnd.uniform(-NUDGE_TURN, NUDGE_TURN) / 2
            # Roblox item frame: Blender (x, y) is Roblox (x, -z)
            ctx.copy(cookie, roblox_matrix(offset=(dx, 0.0, -dy), yaw_deg=turn, about=(spot[0], 0.0, -spot[1])),
                     stages=[s])
    for s in ctx.stages:
        left, level = STAGES[n - pf.portions_left(ctx, s)]
        tea = _tea(ctx, s, well, mats, inner, at, level)
        out.append(ctx.tag(tea, ROLE_SOLID, stages=[s], maps=[MAP_COLOR], uniform={MAP_ROUGHNESS: 0.05}))
        gone = list(range(STAGES[0][0] - 1, left - 1, -1))
        if gone:
            out.append(ctx.tag(_leavings(ctx, s, well, mats, gone, spots), ROLE_SOLID, stages=[s], maps=[MAP_COLOR],
                               uniform={MAP_ROUGHNESS: COOKIE_ROUGH}))
    return out


def morsel_inside(dish):
    inside = pf.food_material("YakgwaInside", pf.look(dish, "FoodCore"), 0.6)
    pf.surface(inside, 120.0, 0.18, bump=1.0, depth=0.0015)
    return inside


def morsel(dish, ctx, name):
    """One small yakgwa with its pine nut (pf.morsel_piece), on z 0 in its own frame."""
    mats = _mats(dish)
    r, t = _cookie_size(dish)
    body, top_at = pf.slab(name + "Body", r, t, rings=8, wobble=0.04, bump=0.0025, bump_freq=60.0,
                           seed=3.3, z0=0.0, edge_pow=4, lobes=LOBES, lobe_amp=LOBE, dome=0.1)
    pf.mask(body, lambda co: max(0.0, 1 - math.hypot(co.x, co.y) / (r * 0.45)))
    body.data.materials.append(mats["cookie"])
    nut = _nut(name + "Nut", 0.0, 0.0, top_at(0, 0) - 0.002, 0.7, mats)
    return pf.finish([body, nut], name)
