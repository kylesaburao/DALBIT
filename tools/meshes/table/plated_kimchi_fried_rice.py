"""plated_kimchi_fried_rice: kimchi bokkeumbap as a Seoul table serves it, mounded on the house plate: rice fried red
in kimchi and gochugaru oil with chopped kimchi, pork and scallion through it, a sunny-side-up egg on top (crisp lacy
edge, a soft yolk), gim strips and sesame over it. Eaten by spoon over six portions (p6..p1): the yolk breaks and runs,
the egg goes, the mound is scooped down to a red oil smear with a few grains and a scrap of kimchi (p0).

Each stage is one mesh in the item atlas (ATLAS_UV "item"): the rice body (a height field showing the packed grains)
with modelled grains, the mix-ins and garnish, and the egg at the stages it is there. The plate is the shared
HousePlate."""
import math
import random

import mathutils

from items import _cup_kit as cup
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from table import _plated as pl
from table import _plated_parts as pp

NAME = "FriedRicePlate"
MENU_KEY = "KimchiFriedRice"  # Kit.Food.Models.Plated's key, for a morsel built in another item
ATLAS_UV = "item"
DETAILS = (  # close-ups for the judge: (label, centre [x, y, z] studs, framed width, azimuth, elevation)
    ("mound and egg", (0.0, 0.16, 0.0), 0.7, 30, 28),
    ("rice, kimchi, egg edge", (0.1, 0.22, 0.0), 0.25, 20, 35),
)
MAPS = [MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS]

RICE_ROUGH = 0.32  # rice fried in oil
FULL_GRAINS = 320
POWER = 0.6  # the mound: spooned up, softer than a turned-out bowl
MOUND_R = 0.82  # the mound's radius as a share of the parts' full reach
# looks with no Kit finish of their own, from the nearest Kit looks: (base, toward, mix, value, saturation)
PORK = ("Palette.Pork", "Palette.Bark", 0.45, 0.0, -0.1)  # pork belly fried with the rice
GIM = ("Palette.Hood", "Palette.Greens", 0.12, 0.0, 0.0)  # roasted laver: near black with a green cast
YOLK = ("Palette.Brass", "Palette.Kimchi", 0.15, 0.3, 0.75)  # a soft fried yolk: deep orange-yellow
EGG_EDGE = (-0.45, 0.6)  # the white's crisp fried edge: value and saturation against the white (a fried brown)
EGG_ROUGH, YOLK_ROUGH = 0.3, 0.12
KIMCHI_ROUGH = 0.25

# real sizes (cm), scaled to the plate by pl.cm
KIMCHI = (1.2, 1.0, 0.15)
PORK_BIT = (0.9, 0.8, 0.6)
SCALLION = (0.5, 0.5, 0.18)
GIM_STRIP = (4.0, 0.3, 0.03)
SESAME = (0.3, 0.18, 0.1)
EGG_R = 4.4  # the white's radius
EGG_T = 0.35
YOLK_R, YOLK_H = 1.9, 1.1

# per stage: mound radius share, centre offset, spoon scoops (x, y, height, radius, depth: x, y, radius in studs;
# height and depth as shares of the uncut mound's height), the egg (whole, broken, scrap, none), mix-in counts
STAGES = {
    "p6": dict(r=1.0, c=(0.0, 0.0), scoops=[], egg="whole", kimchi=26, pork=12, scallion=18, gim=8, sesame=30),
    "p5": dict(r=1.0, c=(0.0, 0.0), scoops=[(0.15, -0.13, 0.85, 0.14, 0.45)], egg="whole", kimchi=22, pork=10,
               scallion=14, gim=6, sesame=24),
    "p4": dict(r=0.95, c=(0.0, 0.0), scoops=[(0.15, -0.12, 0.8, 0.16, 0.55), (-0.17, -0.05, 0.75, 0.14, 0.5)],
               egg="broken", kimchi=20, pork=9, scallion=12, gim=4, sesame=18),
    "p3": dict(r=0.86, c=(0.02, 0.04), scoops=[(0.02, -0.2, 0.65, 0.22, 0.7)], egg="scrap", kimchi=16, pork=7,
               scallion=10, gim=3, sesame=12),
    "p2": dict(r=0.64, c=(0.05, 0.07), scoops=[(0.05, -0.06, 0.75, 0.12, 0.5)], egg=None, kimchi=11, pork=5,
               scallion=7, gim=1, sesame=8),
    "p1": dict(r=0.42, c=(0.08, 0.1), scoops=[(0.07, 0.05, 0.85, 0.08, 0.5)], egg=None, kimchi=6, pork=3,
               scallion=4, gim=0, sesame=5),
}
LEFT = dict(c=(0.04, 0.05), r=0.17, grains=22, kimchi=2, sesame=6)  # the finished plate's smear and leftovers
SMEAR = (0.6, 0.001, 1.7, 0.3)  # the red oil's smear: its radius (a share of LEFT's), thickness, stretch, drag

PATCH = {"grain": pl.patch(0), "kimchi": pl.patch(1), "pork": pl.patch(2), "scallion": pl.patch(3),
         "gim": pl.patch(4), "sesame": pl.patch(5), "egg": (0.75, 0.0, 1.0, 0.25), "yolk": pl.patch(6),
         "oil": pl.patch(7)}


def _look(ctx, spec):
    base, toward, t, _, _ = spec
    look = dict(ctx.finishes[base])
    return pl.mix(look, ctx.finishes[toward], t) if toward else look


def _mat(ctx, key, spec, rough):
    mat = pl.food_material(NAME + key, _look(ctx, spec), rough)
    cup.shift(mat, 1.0, value=spec[3], sat=spec[4])
    return mat


def _mats(ctx):
    size = pl.grain_size(ctx)
    body, grain = pp.rice_materials(NAME, pl.food_look(ctx, MENU_KEY), RICE_ROUGH, size)
    m = {"body": body, "grain": grain}
    m["kimchi"] = pl.food_material(NAME + "Kimchi", ctx.finishes["Palette.Kimchi"], KIMCHI_ROUGH)
    pp.uv_split_material(m["kimchi"], (PATCH["kimchi"][1], PATCH["kimchi"][3]),
                         ctx.finishes["Food.Models.Finish.LeafStem"], ctx.finishes["Palette.Kimchi"])
    cup.mottle(m["kimchi"], 1.0, 80.0, 0.08)
    m["pork"] = _mat(ctx, "Pork", PORK, 0.35)
    cup.mottle(m["pork"], 1.0, 90.0, 0.1)
    m["scallion"] = pl.food_material(NAME + "Scallion", ctx.finishes["Food.Models.Finish.Scallion"], 0.3)
    pp.uv_split_material(m["scallion"], (PATCH["scallion"][1], PATCH["scallion"][3]),
                         ctx.finishes["Food.Models.Finish.ScallionCore"], ctx.finishes["Food.Models.Finish.Scallion"])
    m["gim"] = _mat(ctx, "Gim", GIM, 0.55)
    cup.bump(m["gim"], cup.noise(m["gim"], 1.0, 200.0), 1.0, 0.0004, 1.0)
    m["sesame"] = pl.food_material(NAME + "Sesame", ctx.finishes["Food.Models.Finish.Sesame"], 0.4)
    m["yolk"] = _mat(ctx, "Yolk", YOLK, YOLK_ROUGH)
    m["oil"] = pl.food_material(NAME + "Oil", pl.finish_look(ctx, "Oil"), 0.08)
    return m


def _egg_white(ctx, cx, cy, er):
    """The fried white of radius er: Kit's Ceramic, browning to a crisp lacy edge with blisters toward its rim (by its
    own radius, so every stage's white bakes the same into the shared egg patch)."""
    mat = pl.food_material(NAME + "EggWhite%d" % int(cx * 1000 + cy * 100), ctx.finishes["Palette.Ceramic"],
                           EGG_ROUGH)
    dist, _ = pp.xy_length(mat, cx, cy)
    edge = cup.remap(mat, dist, er * 0.62, er * 0.95, 0.0, 1.0, smooth=True)
    lace = cup.noise(mat, 1.0, 90.0, detail=6.0, distortion=0.6)
    brown = cup.math_op(mat, "MULTIPLY", edge, cup.remap(mat, lace, 0.35, 0.6, 0.4, 1.0))
    cup.shift(mat, brown, value=EGG_EDGE[0], sat=EGG_EDGE[1])
    cup.bump(mat, cup.math_op(mat, "MULTIPLY", lace, edge), 1.0, 0.002, 1.0)
    cup.mottle(mat, 1.0, 30.0, 0.03)
    return mat


def build(ctx):
    plate, well = pl.house_plate(ctx)
    top = well["top"]
    size = pl.grain_size(ctx)
    m = _mats(ctx)
    full = pl.reach(ctx, "p6") * MOUND_R
    out = [plate]
    for stage, s in STAGES.items():
        parts = pl.fit_stage(ctx, stage, lambda over: _stage(ctx, stage, s, top, full, size, m, over))
        obj = pl.join_stage(ctx.mesh_name("Rice", stage), parts)
        out.append(ctx.tag(obj, ROLE_SOLID, stages=[stage], maps=MAPS))
    out.append(_finished(ctx, top, size, m))
    return out


def _stage(ctx, stage, s, top, full, size, m, over=0.0):
    seed = int(stage[1:])
    cx, cy = s["c"]
    r = full * s["r"]
    heap = pl.Heap(cx, cy, pl.outline(r, 0.06, 70 + seed), pl.dome(cx, cy, r, 1.0, POWER, 0.08, 13), s["scoops"])
    egg_h = pl.cm(ctx, YOLK_H) if s["egg"] == "whole" else 0.0
    heap.fit_height(pl.stage_top(ctx, stage) - top - size[2] - egg_h - over)
    parts = pp.rice_heap(ctx.mesh_name("Rice", stage), heap, top, pl.CELLS[stage], PATCH["grain"],
                         (m["body"], m["grain"]), max(30, int(FULL_GRAINS * s["r"] ** 2)), 20 + seed, size)
    for key, dims, rough_lift in (("kimchi", KIMCHI, 0.3), ("pork", PORK_BIT, 0.1), ("scallion", SCALLION, 0.2)):
        if not s[key]:
            continue
        sz = [pl.cm(ctx, v) for v in dims]
        spots = pp.surface_sticks(heap, top, s[key], sz, 80 + seed * 3 + len(key), reach=0.92, lift=-sz[2] * rough_lift)
        parts.append(pl.material_of(pp.sticks(ctx.mesh_name(key, stage), spots, sz, PATCH[key], bevel=0.25),
                                    m[key]))
    if s["egg"]:
        parts += _egg(ctx, stage, s["egg"], heap, top, m)
    for i in range(s["gim"]):
        a = 0.4 + i * 0.8
        x, y = cx + r * 0.25 * math.cos(a * 2.3), cy + r * 0.25 * math.sin(a * 2.3)
        sz = (pl.cm(ctx, GIM_STRIP[0]), pl.cm(ctx, GIM_STRIP[1]))
        strip = pp.drape(ctx.mesh_name("Gim", stage, i), x, y, sz, a, pl.cm(ctx, GIM_STRIP[2]), top, PATCH["gim"],
                         heap=heap, lift=_egg_lift(ctx, s["egg"], x, y, cx, cy) + size[2] * 0.6, grid=(8, 1),
                         curl=0.004)
        parts.append(pl.material_of(strip, m["gim"]))
    spots = heap.surface_points(top, s["sesame"], 40 + seed, reach=0.8, lift=size[2])
    g = pl.grains(ctx.mesh_name("Sesame", stage), spots, [pl.cm(ctx, v) for v in SESAME], seed, PATCH["sesame"],
                  ring_n=4)
    parts.append(pl.material_of(g, m["sesame"]))
    return parts


def _egg_lift(ctx, egg, x, y, cx, cy):
    """How far the gim lies above the rice where the egg white is under it."""
    if egg in ("whole", "broken") and math.hypot(x - cx, y - cy) < pl.cm(ctx, EGG_R) * 0.9:
        return pl.cm(ctx, EGG_T)
    return 0.0


def _egg(ctx, stage, kind, heap, top, m):
    """The fried egg on the mound's top: whole (the yolk standing), broken (the yolk run out over the white, part of
    the white gone), or a scrap of white."""
    cx, cy = heap.cx, heap.cy
    er = pl.cm(ctx, EGG_R) * {"whole": 1.0, "broken": 0.75, "scrap": 0.35}[kind]
    ex, ey = (cx, cy) if kind != "scrap" else (cx - 0.08, cy + 0.06)
    outline = pl.outline(er, 0.18 if kind == "whole" else 0.4, 11 + len(kind), lobes=(2, 3, 5, 7))
    white = pp.drape(ctx.mesh_name("EggWhite", stage), ex, ey, (er * 2, er * 2), 0.3, pl.cm(ctx, EGG_T), top,
                     PATCH["egg"], heap=heap, lift=pl.grain_size(ctx)[2] * 0.4, grid=(14, 14), disc=outline)
    parts = [pl.material_of(white, _egg_white(ctx, ex, ey, er))]
    if kind == "scrap":
        return parts
    yz = top + heap.h(ex, ey) + pl.cm(ctx, EGG_T)
    if kind == "whole":
        yolk = pp.turned(ctx.mesh_name("Yolk", stage), [(0.0, 1.0), (0.5, 0.85), (0.85, 0.5), (1.0, 0.1), (1.0, 0.0),
                                                         (0.0, 0.0)], PATCH["yolk"], segments=24)
        pp.place(yolk, ex + 0.01, ey - 0.01, yz - pl.cm(ctx, EGG_T) * 0.5,
                 scale=(pl.cm(ctx, YOLK_R), pl.cm(ctx, YOLK_R), pl.cm(ctx, YOLK_H)))
    else:
        yolk = pp.drape(ctx.mesh_name("Yolk", stage), ex + 0.02, ey - 0.02,
                        (pl.cm(ctx, YOLK_R) * 3, pl.cm(ctx, YOLK_R) * 2), 0.8, pl.cm(ctx, EGG_T) * 0.4, top,
                        PATCH["yolk"], heap=heap, lift=pl.cm(ctx, EGG_T) + 0.0008, grid=(10, 8),
                        disc=pl.outline(pl.cm(ctx, YOLK_R) * 1.4, 0.45, 5, lobes=(2, 3, 4, 6)))
    parts.append(pl.material_of(yolk, m["yolk"]))
    return parts


def _finished(ctx, top, size, m):
    """The finished plate: a thin smear of the red oil feathered into the glaze, a few grains and kimchi scraps in and
    around it, and seeds."""
    stage = "p0"
    rnd = random.Random(12)
    cx, cy = LEFT["c"]
    parts = []
    parts.append(pl.smear(ctx, ctx.mesh_name("Oil", stage), cx, cy, LEFT["r"] * SMEAR[0], top, SMEAR[1], 29,
                          PATCH["oil"], m["oil"], stretch=SMEAR[2], drag=SMEAR[3]))
    spots = []
    for _ in range(LEFT["grains"]):
        a, d = rnd.uniform(0, 2 * math.pi), LEFT["r"] * rnd.random() ** 0.7
        spots.append((mathutils.Vector((cx + d * math.cos(a), cy + d * math.sin(a), top + size[2] * 0.4)),
                      mathutils.Vector((0, 0, 1))))
    g = pl.grains(ctx.mesh_name("Grains", stage), spots, size, 3, PATCH["grain"])
    parts.append(pl.material_of(g, m["grain"]))
    sz = [pl.cm(ctx, v) for v in KIMCHI]
    st = pp.sticks(ctx.mesh_name("Kimchi", stage), pp.flat_sticks(cx, cy, LEFT["kimchi"], LEFT["r"] * 0.6, sz, top, 6),
                   sz, PATCH["kimchi"], bevel=0.25)
    parts.append(pl.material_of(st, m["kimchi"]))
    seeds = []
    for _ in range(LEFT["sesame"]):
        a, d = rnd.uniform(0, 2 * math.pi), LEFT["r"] * rnd.random()
        seeds.append((mathutils.Vector((cx + d * math.cos(a), cy + d * math.sin(a), top + pl.cm(ctx, SESAME[2]))),
                      mathutils.Vector((0, 0, 1))))
    g2 = pl.grains(ctx.mesh_name("Sesame", stage), seeds, [pl.cm(ctx, v) for v in SESAME], 4, PATCH["sesame"],
                   ring_n=4)
    parts.append(pl.material_of(g2, m["sesame"]))
    obj = pl.join_stage(ctx.mesh_name("Rice", stage), parts)
    return ctx.tag(obj, ROLE_SOLID, stages=[stage], maps=MAPS)


def morsel_piece(ctx, name):
    """A spoonful (table/_plated.py "morsels"): a clump of the red rice with a scrap of kimchi on it, sized to the
    cube morsel."""
    m = _mats(ctx)
    size = pl.grain_size(ctx)
    box, turn = pl.along(pl.morsel_box(ctx, MENU_KEY))
    cells = pl.MORSEL_CELLS
    clump = pp.rice_clump(name + "Rice", box, (m["body"], m["grain"]), size, 7, cells[0], cells[1])
    top = max(v.co.z for v in clump.data.vertices)
    sz = [pl.cm(ctx, v) for v in KIMCHI]
    kim = m["kimchi"].copy()
    pp.uv_split_material(kim, (cells[2][1], cells[2][3]), ctx.finishes["Food.Models.Finish.LeafStem"],
                         ctx.finishes["Palette.Kimchi"])
    bit = pp.sticks(name + "Kimchi", [(0.0, 0.0, top - sz[2], 0.5, 0.25)], sz, cells[2], bevel=0.25)
    return pl.settle(pl.join_stage(name, [clump, pl.material_of(bit, kim)]), turn)


def morsel_inside(ctx):
    """The cut face of a spoonful: the rice body."""
    return _mats(ctx)["body"]
