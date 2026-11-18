"""plated_default: the generic plated look for a menu item with no look of its own (Kit.Food.Models.Plated.Default,
cube pieces): a neat portion of bite-size golden pieces, pan-glazed, piled on the house plate in a little of their
glaze, with sesame and scallion over them, as a Seoul kitchen plates a small cooked dish. Eaten over six portions
(p6..p1) to a thin smear of glaze feathered into the plate, with two matte crumbs and seeds (p0). The pieces are
hand-cut (each a little different), their edges softened, browned in patches, darker where they touch.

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
ATLAS_UV = "item"
DETAILS = (  # close-ups for the judge: (label, centre [x, y, z] studs, framed width, azimuth, elevation)
    ("portion, three-quarter", (0.0, 0.14, 0.0), 0.65, 30, 28),
    ("pieces, close", (0.08, 0.18, 0.0), 0.22, 20, 35),
)
MAPS = [MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS]

PIECE_ROUGH = 0.22  # pan-glazed
PIECE_ROUGH_DRY = 0.55  # where the glaze runs thin on a piece
PIECE_BEVEL = (0.35, 3)  # a piece's softened edges: their width (a share of its thinnest side) and rounds
PIECE_JITTER = 0.12  # each piece's corners moved by up to this share of its size: hand-cut, no two alike
GRAIN = (12.0, 0.03)  # a piece's fine surface grain: cells per piece side, relief as a share of the side
CREVICE = -0.35  # value where pieces touch and in the bed's tight corners (ambient occlusion within half a piece)
GLAZE_DARK, GLAZE_ROUGH = -0.35, 0.08  # the glaze on the plate: the piece look darkened, glossy
SEAR = (-0.5, 0.6)  # the pieces' pan-browned patches: value and saturation against the look
SEAR_BAND = (0.3, 0.55)  # the browning noise's range over which a patch browns: about half a piece's face
BED_R = 0.7  # the bed's radius as a share of the parts' full reach
BED_SAUCE = (-0.22, 0.45, -0.12, 0.03)  # the bed under the pieces is coated in their sauce: value and saturation
# against the look, the gaps' value, a faint mottle's swing
BED_ROUGH = 0.2  # the sauce's sheen
BED_RELIEF = 0.15  # the packed pieces' relief under the sauce, a share of a piece
BED_GRID = (30, 96)  # the bed's rings and segments: a smooth edge
SESAME = (0.3, 0.18, 0.1)  # cm
SESAME_ROUGH = 0.6
SCALLION = (0.45, 0.45, 0.08)  # cm: a thin-sliced ring
SCALLION_CUT = (0.15, 0.25, 0.6)  # its bevel, its ragged corners (jitter), its roughness (fresh, matte)

# per stage: bed radius share, centre offset, modelled pieces, scallion and sesame counts
STAGES = {
    "p6": dict(r=1.0, c=(0.0, 0.0), pieces=34, scallion=12, sesame=26),
    "p5": dict(r=0.95, c=(0.0, 0.0), pieces=28, scallion=10, sesame=20),
    "p4": dict(r=0.88, c=(0.01, 0.02), pieces=22, scallion=8, sesame=15),
    "p3": dict(r=0.78, c=(0.03, 0.03), pieces=16, scallion=6, sesame=11),
    "p2": dict(r=0.6, c=(0.05, 0.06), pieces=10, scallion=4, sesame=7),
    "p1": dict(r=0.4, c=(0.07, 0.08), pieces=5, scallion=2, sesame=4),
}
# the finished plate: a thin smear of the glaze (centre, radius, thickness, its value against the glaze's, stretch
# along the drag), two matte crumbs and a few seeds
LEFT = dict(c=(0.05, 0.04), r=0.09, thick=0.001, lift=0.25, stretch=1.7, drag=-0.4, crumbs=2, sesame=5)
CRUMB = (0.3, 0.3, 0.6)  # a crumb's size (a share of a piece), the share of the browning it carries, its roughness

PATCH = {"piece": (0.75, 0.75, 1.0, 1.0), "scallion": pl.patch(4), "sesame": pl.patch(5), "glaze": pl.patch(6),
         "smear": pl.patch(7)}  # smear: p0's feathered film (its own material, so its own patch)


def _mats(ctx):
    look = pl.food_look(ctx, MENU_KEY)
    s = ctx.values["Models"]["Pieces"]["cube"]["S"]
    piece = pl.food_material(NAME + "Piece", look, PIECE_ROUGH)
    sear = cup.remap(piece, cup.noise(piece, 1.0, 1.5 / s, detail=4.0), SEAR_BAND[0], SEAR_BAND[1], 0.0, 1.0,
                     smooth=True)
    cup.shift(piece, sear, value=SEAR[0], sat=SEAR[1])
    cup.speckle(piece, 1.0, 3.0 / s, 0.05, -0.25)
    cup.shift(piece, cup.hollows(piece, 1.0, s * 0.5), value=CREVICE)
    cup.roughness(piece, cup.remap(piece, cup.noise(piece, 1.0, 2.5 / s), 0.4, 0.6, 0.0, 1.0), PIECE_ROUGH,
                  PIECE_ROUGH_DRY)
    cup.bump(piece, cup.noise(piece, 1.0, 6.0 / s, detail=3.0), 1.0, s * 0.01, 1.0)
    cup.bump(piece, cup.noise(piece, 1.0, GRAIN[0] / s, detail=6.0, rough=0.7), 1.0, s * GRAIN[1], 1.0)
    body = pl.food_material(NAME + "Bed", look, BED_ROUGH)
    vor = body.node_tree.nodes.new("ShaderNodeTexVoronoi")
    vor.feature = "F1"
    vor.inputs["Scale"].default_value = 1.0  # coords() sets the frequency
    body.node_tree.links.new(cup.coords(body, 1.0, 1.0 / s), vor.inputs["Vector"])
    dome = cup.remap(body, vor.outputs["Distance"], 0.2, 0.6, 1.0, 0.0, smooth=True)  # packed pieces' crowns
    gap = cup.math_op(body, "SUBTRACT", 1.0, dome)
    cup.shift(body, 1.0, value=BED_SAUCE[0], sat=BED_SAUCE[1])  # one even sauce colour over the bed
    cup.shift(body, gap, value=BED_SAUCE[2])
    cup.mottle(body, 1.0, 2.0 / s, BED_SAUCE[3])
    cup.bump(body, dome, 1.0, s * BED_RELIEF, 1.0)
    glaze = pl.food_material(NAME + "Glaze", look, GLAZE_ROUGH)
    cup.shift(glaze, 1.0, value=GLAZE_DARK, sat=SEAR[1])
    sc = pl.food_material(NAME + "Scallion", ctx.finishes["Food.Models.Finish.Scallion"], SCALLION_CUT[2])
    pp.uv_split_material(sc, (PATCH["scallion"][1], PATCH["scallion"][3]),
                         ctx.finishes["Food.Models.Finish.ScallionCore"], ctx.finishes["Food.Models.Finish.Scallion"])
    se = pl.food_material(NAME + "Sesame", ctx.finishes["Food.Models.Finish.Sesame"], SESAME_ROUGH)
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
    parts.append(pl.material_of(heap.mesh(ctx.mesh_name("Bed", stage), top, pl.CELLS[stage], rings=BED_GRID[0],
                                          segments=BED_GRID[1]), m["body"]))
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
                              bevel=PIECE_BEVEL[0], segments=PIECE_BEVEL[1], jitter=PIECE_JITTER,
                              seed=seed * 10 + int(k_band * 10))
            parts.append(pl.material_of(cubes, m["piece"]))
    sz = [pl.cm(ctx, v) for v in SCALLION]
    sc = pp.sticks(ctx.mesh_name("Scallion", stage), pp.surface_sticks(heap, top, s["scallion"], sz, 70 + seed,
                                                                       lift=size * 0.55), sz, PATCH["scallion"],
                   bevel=SCALLION_CUT[0], jitter=SCALLION_CUT[1], seed=70 + seed)
    parts.append(pl.material_of(sc, m["scallion"]))
    spots = heap.surface_points(top, s["sesame"], 80 + seed, reach=0.8, lift=size * 0.6)
    g = pl.grains(ctx.mesh_name("Sesame", stage), spots, [pl.cm(ctx, v) for v in SESAME], seed, PATCH["sesame"],
                  ring_n=4)
    parts.append(pl.material_of(g, m["sesame"]))
    return parts


def _finished(ctx, top, m):
    """The finished plate: a thin smear of the glaze dragged by the chopsticks, its edge feathered into the plate's
    glaze, with two matte crumbs of a piece and a few seeds."""
    stage = "p0"
    rnd = random.Random(3)
    cx, cy = LEFT["c"]
    size = ctx.values["Models"]["Pieces"]["cube"]["S"]
    film = m["glaze"].copy()
    cup.shift(film, 1.0, value=LEFT["lift"])
    parts = [pl.smear(ctx, ctx.mesh_name("Glaze", stage), cx, cy, LEFT["r"], top, LEFT["thick"], 21, PATCH["smear"],
                      film, stretch=LEFT["stretch"], drag=LEFT["drag"])]
    sz = (size * CRUMB[0], size * CRUMB[0] * 0.85, size * CRUMB[0] * 0.7)
    crumb = pl.food_material(NAME + "Crumb", pl.food_look(ctx, MENU_KEY), CRUMB[2])
    cup.shift(crumb, 1.0, value=SEAR[0] * CRUMB[1], sat=SEAR[1] * CRUMB[1])
    cup.bump(crumb, cup.noise(crumb, 1.0, GRAIN[0] / size, detail=6.0, rough=0.7), 1.0, size * GRAIN[1], 1.0)
    crumbs = pp.sticks(ctx.mesh_name("Crumbs", stage), pp.flat_sticks(cx, cy, LEFT["crumbs"], LEFT["r"] * 0.8, sz,
                                                                       top, 4), sz, PATCH["piece"], bevel=0.4,
                       segments=2, jitter=0.3, seed=4)
    parts.append(pl.material_of(crumbs, crumb))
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
    box, turn = pl.along(pl.morsel_box(ctx, MENU_KEY))
    piece = pp.sticks(name, [(0.0, 0.0, box[2] / 2, 0.0, 0.0)], box, pl.MORSEL_CELLS[0], bevel=PIECE_BEVEL[0],
                      segments=PIECE_BEVEL[1], jitter=PIECE_JITTER)
    return pl.settle(pl.material_of(piece, m["piece"]), turn)


def morsel_inside(ctx):
    """The cut face of a piece: its pale inside, the look without the pan's browning."""
    return pl.food_material(NAME + "Inside", pl.food_look(ctx, MENU_KEY), PIECE_ROUGH)
