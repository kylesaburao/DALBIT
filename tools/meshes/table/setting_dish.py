"""setting_dish: the two-well dipping dish (SettingModels.dish, recipe Dish), one stage: sesame oil with coarse salt in
one well (the parts' -x well), a mound of ssamjang topped with sesame seeds in the other.

Meshes:
- Dish: one glazed stoneware piece, two round wells on the parts DishWells joined by a low bridge on the parts
  DishBridge, each well hollowed to a shallow cup with a rolled rim, an unglazed foot ring underneath.
- Oil: the sesame oil filling its well to just under the rim (the parts oil's finish, so it keeps its see-through
  look).
- Sauce: coarse salt, irregular opaque white crystals resting proud of the oil's surface over the parts Salt spots, the ssamjang mound from the
  well's floor up to the parts mound's top, and sesame seeds on it (the parts Sesame and a few more round them).
Surfaces: glazed stoneware (colour), the oil (colour), the paste with its flecks (colour and normal)."""
import math

import bpy
import mathutils

from lib import frames, geometry
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, ROLE_SOLID
from table import _kit as kit
from table import _setting as S

NAME = "DipDish"
CERAMIC = "Palette.Ceramic"
SEG = 64
WALL = 0.1  # the wells' wall, a share of their radius
FLOOR = 0.4  # the wells' inside floor, a share of the dish's height
LIP = 0.006  # studs: the rolled rim's radius
FOOT = (0.8, 0.004)  # the foot ring: its radius as a share of a well's, and its step up (studs)
SPLAY = 0.94  # a well's outside radius at its middle height, a share of the rim's: walls flaring out
BRIDGE_CORNER = 0.02  # studs: the bridge's rounded corners in plan
OIL_BELOW = 0.008  # studs: the oil's surface under the rim
GAP = 0.0015  # studs between contents and the glaze, so they never share a surface
SALT_SPREAD = 1.6  # crystals scatter this many Salt diameters round each spot
SALT_GRAINS = 4  # coarse crystals round each parts Salt spot
SALT_SIZE = (0.35, 0.7)  # a crystal's edge as shares of the parts Salt's diameter
SALT_JAGGED = 0.22  # each corner of a crystal moved up to this share of its edge, so no two are cubes
SALT_PROUD = 0.3  # a crystal's middle stands this share of its edge above the oil: it reads as salt, not glass in oil
SALT_RELIEF = 0.0006  # studs of relief on a crystal's faces
MOUND_BUMPS = 0.18
MOUND_ABOVE = 0.6  # the dollop's peak stands this share of the parts mound's height above the rim: it sits in the well
MOUND_SPREAD = 0.8  # a spooned dollop sits narrower than the parts' lowest disc
EXTRA_SEEDS = 4  # sesame seeds besides the parts ones, scattered over the mound
SEED_ROUND = 8
SEED_TILT = 0.25  # radians a seed tips off lying flat on the paste
PASTE_RELIEF = 0.0015  # studs of relief in the paste's normal map

DETAILS = (
    ("oil and salt", (-0.125, 0.06, 0.0), 0.3, 20, 50),
    ("ssamjang and seeds", (0.125, 0.07, 0.0), 0.28, 20, 40),
    ("underside, foot rings", (0.0, 0.0, 0.0), 0.6, 30, -35),
)


def _boolean(obj, other, op):
    m = obj.modifiers.new(op, "BOOLEAN")
    m.operation = op
    m.object = other
    m.solver = "EXACT"
    geometry.apply_modifiers(obj)
    bpy.data.objects.remove(other)
    return obj


def dish(ctx):
    wells = ctx.find("DishWell")
    bridge = ctx.piece("DishBridge")
    r = wells[0]["size"][1] / 2
    h = wells[0]["size"][0]
    rin = r * (1 - WALL)
    floor = h * FLOOR
    outside = [(0.0, 0.0), (r * FOOT[0], 0.0), (r * FOOT[0], FOOT[1]), (r * FOOT[0] + FOOT[1], FOOT[1] * 2),
               (r * SPLAY, h * 0.5), (r, h - LIP)]
    outside += [(r - LIP + LIP * math.cos(a), h - LIP + LIP * math.sin(a)) for a in (math.pi / 4, math.pi / 2)]
    outside += [(0.0, h)]
    cavity = [(0.0, floor), (rin * 0.7, floor), (rin * 0.92, floor + (h - floor) * 0.2), (rin, h * 0.75),
              (rin + LIP * 0.6, h - LIP * 0.3), (rin + LIP, h + LIP), (0.0, h + LIP)]
    xs = [w["cf"]["pos"][0] for w in wells]
    body = S.lathe_y(ctx.mesh_name("Dish"), outside, SEG, cx=xs[0])
    for x in xs[1:]:
        _boolean(body, S.lathe_y("Well", outside, SEG, cx=x), "UNION")
    bl, _, bw = bridge["size"]
    br = S.rrect("Bridge", bl / 2, bw / 2, BRIDGE_CORNER, S.round_profile(h - 2 * FOOT[1] - LIP / 2, LIP, bottom=False),
                 cap_bottom=True,
                 cap_top=True)
    br.data.transform(mathutils.Matrix.Translation((bridge["cf"]["pos"][0], FOOT[1] * 2, bridge["cf"]["pos"][2])))
    _boolean(body, br, "UNION")
    for x in xs:
        _boolean(body, S.lathe_y("Cavity", cavity, SEG, cx=x), "DIFFERENCE")
    body.data.materials.clear()  # the booleans leave empty material slots, which would bake black
    S.paint(body, 0)
    m, t = S.mat(ctx, CERAMIC, ctx.name + "Glaze")
    S.ceramic(t)
    S.finish(body, [m])
    S.place(body)
    inner = [(rin * 0.7 - GAP, floor + GAP), (rin * 0.92 - GAP, floor + (h - floor) * 0.2), (rin - GAP, h * 0.75)]
    return body, inner, floor, h


def oil(ctx, inner, floor, h):
    piece = ctx.piece("SesameOil")
    level = h - OIL_BELOW
    prof = [(0.0, floor + GAP)] + [(r, y) for r, y in inner if y < level]
    prof += [(kit.radius_at([(r, y) for r, y in inner], level), level), (0.0, level)]
    obj = S.lathe_y(ctx.mesh_name("Oil"), prof, SEG, cx=piece["cf"]["pos"][0], cz=piece["cf"]["pos"][2])
    m, t = S.mat(ctx, piece["finish"], ctx.name + "Oil")
    cloud = t.noise(t.coords(), 30.0, 3.0, 0.5)
    t.colour(t.remap(cloud, 0.3, 0.7, 0.94, 1.05))
    S.finish(obj, [m])
    S.place(obj)
    return ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR], uniform=S.swatch(ctx, piece["finish"]), finish=piece["finish"]), \
        level


def _sauce_mats(ctx):
    salt_m, t = S.mat(ctx, ctx.find("Salt")[0]["finish"], ctx.name + "Salt")
    grit = t.noise(t.coords(), 900.0, 3.0, 0.6)
    chalk = t.noise(t.coords(offset=(2.0, 7.0, 3.0)), 180.0, 2.0, 0.5)
    t.colour(t.mul(t.remap(chalk, 0.3, 0.7, 0.94, 1.08), t.remap(grit, 0.3, 0.7, 0.96, 1.03)), 0.35)
    t.bump(grit, SALT_RELIEF)
    paste_m, t = S.mat(ctx, ctx.find("Ssamjang")[0]["finish"], ctx.name + "Paste")
    lumps = t.noise(t.coords(), 160.0, 6.0, 0.6)
    flecks = t.remap(t.noise(t.coords(offset=(3.0, 1.0, 2.0)), 380.0, 2.0, 0.6), 0.68, 0.74, 1.0, 0.55)
    pale = t.remap(t.noise(t.coords(offset=(8.0, 5.0, 1.0)), 300.0, 2.0, 0.6), 0.72, 0.77, 1.0, 1.6)
    t.colour(t.mul(t.mul(t.remap(lumps, 0.3, 0.7, 0.85, 1.12), flecks), pale), t.remap(lumps, 0.3, 0.7, 1.08, 0.92))
    t.bump(lumps, PASTE_RELIEF)
    seed_m, t = S.mat(ctx, ctx.find("Sesame")[0]["finish"], ctx.name + "Sesame")
    t.colour(t.remap(t.noise(t.coords(), 600.0, 2.0, 0.5), 0.3, 0.7, 0.88, 1.05))
    return salt_m, paste_m, seed_m


def sauce(ctx, floor, level):
    rnd = kit.rng(ctx, "sauce")
    salt_m, paste_m, seed_m = _sauce_mats(ctx)
    parts = []
    salt = ctx.find("Salt")
    for i, s in enumerate(salt):
        d = s["size"][0]
        for j in range(SALT_GRAINS):
            e = d * rnd.uniform(*SALT_SIZE)
            g = geometry.bevelled_box(ctx.mesh_name("Salt", i, j), (e, e * rnd.uniform(0.6, 0.9), e * rnd.uniform(0.7, 1)),
                                      e * 0.15, 1)
            geometry.apply_modifiers(g)
            for v in g.data.vertices:
                v.co += mathutils.Vector([rnd.uniform(-SALT_JAGGED, SALT_JAGGED) * e for _ in range(3)])
            rot = mathutils.Euler([rnd.uniform(0, math.pi) for _ in range(3)]).to_matrix().to_4x4()
            p = s["cf"]["pos"]
            off = (rnd.uniform(-SALT_SPREAD, SALT_SPREAD) * d, 0.0, rnd.uniform(-SALT_SPREAD, SALT_SPREAD) * d)
            g.data.transform(mathutils.Matrix.Translation((p[0] + off[0], level + e * SALT_PROUD, p[2] + off[2])) @ rot)
            g.data.materials.append(salt_m)
            parts.append(g)
    mounds = sorted(ctx.find("Ssamjang"), key=lambda p: -p["size"][1])
    cx, cz = mounds[0]["cf"]["pos"][0], mounds[0]["cf"]["pos"][2]
    top = max(p["cf"]["pos"][1] + p["size"][0] / 2 for p in mounds)
    mr = mounds[0]["size"][1] / 2 * MOUND_SPREAD
    seeds = list(ctx.find("Sesame"))
    rim = ctx.find("DishWell")[0]["size"][0]
    peak = rim + (top - rim) * MOUND_ABOVE - seeds[0]["size"][1]
    mound = kit.mound(ctx.mesh_name("Paste"), mr, peak - floor, seed=3, bumps=MOUND_BUMPS)
    mound.data.transform(frames.P4.inverted())
    mound.data.transform(mathutils.Matrix.Translation((cx, floor + GAP, cz)))
    mound.data.materials.append(paste_m)
    parts.append(mound)
    sl, st, sw = seeds[0]["size"]
    spots = [(p["cf"]["pos"][0], p["cf"]["pos"][2], rnd.uniform(0, 2 * math.pi)) for p in seeds]
    for x, z in kit.scatter(rnd.random(), EXTRA_SEEDS, mr * 0.6, sl * 1.5):
        spots.append((cx + x, cz + z, rnd.uniform(0, 2 * math.pi)))
    for k, (x, z, yaw) in enumerate(spots):
        seed = S.lathe_y(ctx.mesh_name("Seed", k), [(0.0, -sl / 2)] + [
            (sw / 2 * math.sin(math.pi * q / SEED_ROUND) * (1 - 0.35 * q / SEED_ROUND), -sl / 2 + sl * q / SEED_ROUND)
            for q in range(1, SEED_ROUND)] + [(0.0, sl / 2)], 10)
        seed.data.transform(mathutils.Matrix.Diagonal((1.0, 1.0, st / sw, 1.0)))
        y = _mound_top(mound, x, z) + st / 3
        seed.data.transform(mathutils.Matrix.Translation((x, y, z)) @ mathutils.Matrix.Rotation(yaw, 4, "Y")
                            @ mathutils.Matrix.Rotation(math.pi / 2 + SEED_TILT, 4, "X"))
        seed.data.materials.append(seed_m)
        parts.append(seed)
    obj = S.join(ctx.mesh_name("Sauce"), parts)
    S.finish(obj, [])
    S.place(obj)
    return ctx.tag(obj, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform=S.swatch(ctx, mounds[0]["finish"]))


def _mound_top(mound, x, z):
    """The mound's height (Roblox y) at (x, z): its highest vertex near there."""
    best, near = -1.0, None
    for v in mound.data.vertices:
        d = math.hypot(v.co.x - x, v.co.z - z)
        if near is None or d < near - 1e-9 or (abs(d - near) < 1e-9 and v.co.y > best):
            best, near = v.co.y, d
    return best


def build(ctx):
    body, inner, floor, h = dish(ctx)
    out = [ctx.tag(body, ROLE_SOLID, maps=[MAP_COLOR], uniform=S.swatch(ctx, CERAMIC))]
    oil_obj, level = oil(ctx, inner, floor, h)
    out.append(oil_obj)
    out.append(sauce(ctx, floor, level))
    return out
