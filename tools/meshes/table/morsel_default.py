"""One bite of a plated dish held up (recipe Morsel; the dump's morsel_default): the house's default plated food,
built by the dish's own modeller (m2) through table/_morsel.py, one mesh per bite stage, bitten (n - k) / n; gone at
b0. The bite's cut face is m2's pale inside given the piece's own fried warmth, its fine grain and its dry roughness
(m2's inside is a plain glossy colour that reads as a silver sheet), and its edges shade sharp (_morsel.crisp_cut)."""
import importlib

from items import _cup_kit as cup
from lib import materials

from . import _morsel

ITEM_ID = "morsel_default"
NAME = "DefaultBite"
TEX_SIZE = _morsel.TEX_SIZE
KIND = "cube"  # the Kit piece whose side (Pieces.cube.S) m2 scales the piece's grain by
GRAIN_DETAIL, GRAIN_ROUGH = 6.0, 0.7  # the grain noise's detail and roughness, as m2's piece


def build(ctx):
    food = ctx.item["variant"]["item"]
    dish = importlib.import_module("table." + _morsel.plated_owner(food).DISHES[food])
    side = ctx.values["Models"]["Pieces"][KIND]["S"]

    def make(name):
        obj, inside = _morsel.plated_piece(ctx, name)
        crumb = inside.copy()
        cup.shift(crumb, 1.0, value=dish.GOLDEN[0], sat=dish.GOLDEN[1])
        cup.bump(crumb, cup.noise(crumb, 1.0, dish.GRAIN[0] / side, detail=GRAIN_DETAIL, rough=GRAIN_ROUGH), 1.0,
                 side * dish.GRAIN[1], 1.0)
        materials.principled(crumb).inputs["Roughness"].default_value = dish.PIECE_ROUGH_DRY
        return obj, crumb

    return _morsel.held_stages(ctx, make, finish=lambda obj, inside, stage: _morsel.crisp_cut(obj, inside))
