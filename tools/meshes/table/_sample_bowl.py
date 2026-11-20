"""Throwaway proof item (not a real item): a banchan bowl at three stages from the hand fixture (_fixture.json,
sample_bowl): p6 a heap of kimchi, p3 a smaller heap, p0 a smear. The bowl is one own_maps mesh shown in every stage
(a vessel shared across items keeps one texture set); each stage's food is its own mesh in the item atlas."""
import math

from items._cup_kit import shade
from lib import materials
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from table import _kit as kit

ITEM_ID = "sample_bowl"
NAME = "SampleSideDish"
BOWL = "SampleBowl"  # the shared vessel's upload name
GLAZE_ROUGHNESS = 0.3
FOOD_ROUGHNESS = 0.45
HEAP_SHARE = {"p6": 1.0, "p3": 0.55}  # a stage's heap height over the full heap's
FOOD_FILL = 0.7  # the full heap's radius over the bowl's inside radius at the floor
SMEAR_T = 0.004


def dims(ctx):
    walls = ctx.find("Wall")
    r = max(math.hypot(p["cf"]["pos"][0], p["cf"]["pos"][2]) + p["size"][0] / 2 for p in walls)
    h = max(p["cf"]["pos"][1] + p["size"][1] / 2 for p in walls)
    foot = ctx.piece("Foot")
    floor = ctx.piece("Floor")
    return {"r": r, "h": h, "wall": walls[0]["size"][0], "foot_r": foot["size"][1] / 2, "foot_h": foot["size"][0],
            "floor": floor["cf"]["pos"][1] + floor["size"][0] / 2}


def build(ctx):
    d = dims(ctx)
    bowl, inner = kit.bowl(BOWL, d["r"], d["h"], d["wall"], d["foot_r"], d["foot_h"])
    bowl.data.materials.append(ctx.material("Palette.Ceramic"))
    materials.noise_bump(ctx.material("Palette.Ceramic"), scale=60, strength=0.05)
    shade(bowl)
    out = [ctx.tag(bowl, ROLE_SOLID, maps=[MAP_COLOR], uniform={MAP_ROUGHNESS: GLAZE_ROUGHNESS}, own_maps=True)]
    floor = inner[0][1]
    reach = inner[-1][0] * FOOD_FILL
    for stage, share in HEAP_SHARE.items():
        tops = [p["cf"]["pos"][1] + p["size"][1] / 2 for p in ctx.find("Food", stage)]
        food = kit.mound(ctx.mesh_name("Food", stage), reach * (0.6 + 0.4 * share), (max(tops) - floor) * share,
                         seed=len(stage) + share)
        food.location.z = floor
        food.data.materials.append(ctx.material("Food.Models.Finish.Kimchi"))
        shade(food)
        out.append(ctx.tag(food, ROLE_SOLID, stages=[stage], maps=[MAP_COLOR, MAP_NORMAL],
                           uniform={MAP_ROUGHNESS: FOOD_ROUGHNESS}))
    smear_piece = ctx.piece("Smear", "p0")
    smear = kit.mound(ctx.mesh_name("Smear", "p0"), smear_piece["size"][1] / 2, SMEAR_T, seed=3, bumps=0.6)
    smear.location.z = floor
    smear.data.materials.append(ctx.material("Food.Models.Finish.Smear"))
    out.append(ctx.tag(smear, ROLE_SOLID, stages=["p0"], uniform={MAP_ROUGHNESS: FOOD_ROUGHNESS}))
    materials.noise_bump(ctx.material("Food.Models.Finish.Kimchi"), scale=30, strength=0.4)
    return out
