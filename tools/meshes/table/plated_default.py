"""plated_default: the generic plated look for a menu item with no look of its own (Kit.Food.Models.Plated.Default,
cube pieces): a neat portion of bite-size golden pieces, pan-glazed, piled on the house plate in a little of their
glaze, with sesame and scallion over them, as a Seoul kitchen plates a small cooked dish. Eaten over six portions
(p6..p1) to a smear of glaze with a crumb and seeds (p0).

Each stage is one mesh in the item atlas (ATLAS_UV "item"): the glaze, a low bed of the pieces (a height field showing
them packed, in its colour and relief) and the modelled pieces stacked over it, and the garnish. The plate is the shared
HousePlate."""
import math
import random

import mathutils

from items import _cup_kit as cup
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from table import _plated as pl
from table import _plated_parts as pp

NAME = "SidePortionPlate"
MENU_KEY = "Default"  # Kit.Food.Models.Plated's key, for a morsel built in another item
MORSEL_KIND = "cube"
ATLAS_UV = "item"
DETAILS = (  # close-ups for the judge: (label, centre [x, y, z] studs, framed width, azimuth, elevation)
    ("portion, three-quarter", (0.0, 0.14, 0.0), 0.65, 30, 28),
    ("pieces, close", (0.08, 0.18, 0.0), 0.22, 20, 35),
)
MAPS = [MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS]

PIECE_ROUGH = 0.22  # pan-glazed
GLAZE_DARK, GLAZE_ROUGH = -0.35, 0.08  # the glaze on the plate: the piece look darkened, glossy
SEAR = (-0.42, 0.55)  # the pieces' pan-browned faces: value and saturation against the look
BED_R = 0.7  # the bed's radius as a share of the parts' full reach
SESAME = (0.3, 0.18, 0.1)  # cm
SCALLION = (0.5, 0.5, 0.18)  # cm

# per stage: bed radius share, centre offset, modelled pieces, scallion and sesame counts
STAGES = {
    "p6": dict(r=1.0, c=(0.0, 0.0), pieces=34, scallion=12, sesame=26),
    "p5": dict(r=0.95, c=(0.0, 0.0), pieces=28, scallion=10, sesame=20),
    "p4": dict(r=0.88, c=(0.01, 0.02), pieces=22, scallion=8, sesame=15),
    "p3": dict(r=0.78, c=(0.03, 0.03), pieces=16, scallion=6, sesame=11),
    "p2": dict(r=0.6, c=(0.05, 0.06), pieces=10, scallion=4, sesame=7),
    "p1": dict(r=0.4, c=(0.07, 0.08), pieces=5, scallion=2, sesame=4),
}
LEFT = dict(c=(0.05, 0.04), r=0.14, crumbs=2, sesame=6)

PATCH = {"piece": (0.75, 0.75, 1.0, 1.0), "scallion": pl.patch(4), "sesame": pl.patch(5), "glaze": pl.patch(6)}


def _mats(ctx):
    look = pl.food_look(ctx, MENU_KEY)
    s = ctx.values["Models"]["Pieces"]["cube"]["S"]
    piece = pl.food_material(NAME + "Piece", look, PIECE_ROUGH)
    sear = cup.noise(piece, 1.0, 1.5 / s, detail=4.0)
    cup.shift(piece, cup.remap(piece, sear, 0.36, 0.6, 0.0, 1.0, smooth=True), value=SEAR[0], sat=SEAR[1])
    cup.speckle(piece, 1.0, 3.0 / s, 0.05, -0.25)
    cup.bump(piece, cup.noise(piece, 1.0, 6.0 / s, detail=3.0), 1.0, s * 0.01, 1.0)
    body = pl.food_material(NAME + "Bed", look, PIECE_ROUGH)
    vor = body.node_tree.nodes.new("ShaderNodeTexVoronoi")
    vor.feature = "F1"
    vor.inputs["Scale"].default_value = 1.0  # coords() sets the frequency
    body.node_tree.links.new(cup.coords(body, 1.0, 1.0 / s), vor.inputs["Vector"])
    dome = cup.remap(body, vor.outputs["Distance"], 0.2, 0.6, 1.0, 0.0, smooth=True)  # packed pieces' crowns
    gap = cup.math_op(body, "SUBTRACT", 1.0, dome)
    cup.shift(body, gap, value=SEAR[0] * 0.8)
    cup.shift(body, cup.remap(body, cup.noise(body, 1.0, 1.5 / s), 0.36, 0.6, 0.0, 1.0), value=SEAR[0],
              sat=SEAR[1])
    cup.bump(body, dome, 1.0, s * 0.3, 1.0)
    glaze = pl.food_material(NAME + "Glaze", look, GLAZE_ROUGH)
    cup.shift(glaze, 1.0, value=GLAZE_DARK, sat=SEAR[1])
    sc = pl.food_material(NAME + "Scallion", ctx.finishes["Food.Models.Finish.Scallion"], 0.3)
    pp.uv_split_material(sc, (PATCH["scallion"][1], PATCH["scallion"][3]),
                         ctx.finishes["Food.Models.Finish.ScallionCore"], ctx.finishes["Food.Models.Finish.Scallion"])
    se = pl.food_material(NAME + "Sesame", ctx.finishes["Food.Models.Finish.Sesame"], 0.4)
    return {"piece": piece, "body": body, "glaze": glaze, "scallion": sc, "sesame": se}


def build(ctx):
    plate, well = pl.house_plate(ctx)
    top = well["top"]
    m = _mats(ctx)
    full = pl.reach(ctx, "p6") * BED_R
    out = [plate]
    for stage, s in STAGES.items():
        parts = pl.fit_stage(ctx, stage, lambda over: _stage(ctx, stage, s, top, full, m, over))
        obj = pl.join_stage(ctx.mesh_name("Portion", stage), parts)
        out.append(ctx.tag(obj, ROLE_SOLID, stages=[stage], maps=MAPS))
    out.append(_finished(ctx, top, m))
    return out


def _stage(ctx, stage, s, top, full, m, over=0.0):
    seed = int(stage[1:])
    cx, cy = s["c"]
    r = full * s["r"]
    size = ctx.values["Models"]["Pieces"]["cube"]["S"]
    heap = pl.Heap(cx, cy, pl.outline(r, 0.08, 90 + seed), pl.dome(cx, cy, r, 1.0, 0.8, 0.15, 17 + seed))
    heap.fit_height(max(pl.stage_top(ctx, stage) - top - size * 1.1 - over, size * 0.4))
    parts = []
    glaze = pl.blob(ctx.mesh_name("Glaze", stage), cx, cy, r * 1.12, top, 0.0015, 30 + seed, PATCH["glaze"],
                    wobble=0.3)
    parts.append(pl.material_of(glaze, m["glaze"]))
    parts.append(pl.material_of(heap.mesh(ctx.mesh_name("Bed", stage), top, pl.CELLS[stage]), m["body"]))
    rnd = random.Random(50 + seed)
    spots = []
    for x, y, z, yaw, pitch in pp.surface_sticks(heap, top, s["pieces"], (size,) * 3, 60 + seed, reach=0.85,
                                                 lift=-size * 0.15):
        k = rnd.uniform(0.85, 1.12)
        spots.append(((x, y, z, yaw, pitch + rnd.uniform(-0.3, 0.3)), k))
    for k_band in (0.92, 1.05):  # two sizes, so the pieces are not all one cube
        band = [sp for sp, k in spots if (k < 1.0) == (k_band < 1.0)]
        if band:
            sz = (size * k_band, size * k_band * 0.95, size * k_band * 0.85)
            cubes = pp.sticks(ctx.mesh_name("Pieces", stage, int(k_band * 100)), band, sz, PATCH["piece"],
                              bevel=0.22)
            parts.append(pl.material_of(cubes, m["piece"]))
    sz = [pl.cm(ctx, v) for v in SCALLION]
    sc = pp.sticks(ctx.mesh_name("Scallion", stage), pp.surface_sticks(heap, top, s["scallion"], sz, 70 + seed,
                                                                       lift=size * 0.55), sz, PATCH["scallion"])
    parts.append(pl.material_of(sc, m["scallion"]))
    spots = heap.surface_points(top, s["sesame"], 80 + seed, reach=0.8, lift=size * 0.6)
    g = pl.grains(ctx.mesh_name("Sesame", stage), spots, [pl.cm(ctx, v) for v in SESAME], seed, PATCH["sesame"],
                  ring_n=4)
    parts.append(pl.material_of(g, m["sesame"]))
    return parts


def _finished(ctx, top, m):
    """The finished plate: a smear of the glaze with a crumb of a piece and seeds left in it."""
    stage = "p0"
    rnd = random.Random(3)
    cx, cy = LEFT["c"]
    size = ctx.values["Models"]["Pieces"]["cube"]["S"]
    parts = [pl.material_of(pl.blob(ctx.mesh_name("Glaze", stage), cx, cy, LEFT["r"], top, 0.0012, 21,
                                    PATCH["glaze"], wobble=0.55), m["glaze"])]
    sz = (size * 0.35, size * 0.3, size * 0.25)
    crumbs = pp.sticks(ctx.mesh_name("Crumbs", stage), pp.flat_sticks(cx, cy, LEFT["crumbs"], LEFT["r"] * 0.6, sz,
                                                                       top, 4), sz, PATCH["piece"], bevel=0.3)
    parts.append(pl.material_of(crumbs, m["piece"]))
    seeds = []
    for _ in range(LEFT["sesame"]):
        a, d = rnd.uniform(0, 2 * math.pi), LEFT["r"] * rnd.random()
        seeds.append((mathutils.Vector((cx + d * math.cos(a), cy + d * math.sin(a), top + pl.cm(ctx, SESAME[2]))),
                      mathutils.Vector((0, 0, 1))))
    g = pl.grains(ctx.mesh_name("Sesame", stage), seeds, [pl.cm(ctx, v) for v in SESAME], 4, PATCH["sesame"],
                  ring_n=4)
    parts.append(pl.material_of(g, m["sesame"]))
    obj = pl.join_stage(ctx.mesh_name("Portion", stage), parts)
    return ctx.tag(obj, ROLE_SOLID, stages=[stage], maps=MAPS)


def morsel_piece(ctx, name):
    """One of the pieces (table/_plated.py "morsels"), sized to the cube morsel."""
    m = _mats(ctx)
    box, turn = pl.along(pl.morsel_box(ctx, MORSEL_KIND))
    piece = pp.sticks(name, [(0.0, 0.0, box[2] / 2, 0.0, 0.0)], box, pl.MORSEL_CELLS[0], bevel=0.22)
    return pl.settle(pl.material_of(piece, m["piece"]), turn)


def morsel_inside(ctx):
    """The cut face of a piece: its pale inside, the look without the pan's browning."""
    return pl.food_material(NAME + "Inside", pl.food_look(ctx, MENU_KEY), PIECE_ROUGH)
