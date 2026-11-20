"""One bite of a plated dish held up (recipe Morsel; the dump's morsel_hotteok): a wedge of sweet filled pancake
(hotteok), built by the dish's own modeller (m3) through table/_morsel.py, one mesh per bite stage, bitten (n - k) / n;
gone at b0. A held pinch of hotteok is a wedge torn off it (b2 is the whole wedge). Its two cut sides (the faces m3's
slab marks CUT) and the bite's cut face show the pancake in section: chewy dough above and below, the brown-sugar
syrup filling between (_morsel.layered_inside)."""
import importlib

import numpy as np

from . import _morsel, _plated_food

ITEM_ID = "morsel_hotteok"
NAME = "SweetPancakeBite"
TEX_SIZE = _morsel.TEX_SIZE
DOUGH_PART, SYRUP_PART = "FoodCore", "Juice"  # the dump parts whose colours the dough and the filling start from
DOUGH_LIFT = (36, 34, 30)  # 0-255: the crumb inside is paler than the parts' core colour (the crust's)
FILLING = (0.38, 0.62)  # the filling's band, shares of the piece's height
ROUGH = (0.75, 0.3)  # (dough, syrup): a dry crumb, a glossy syrup


def _rgb(ctx, item_id, part):
    item = ctx.specs["items"][item_id]
    for stage in item["stages"]:
        for p in stage["pieces"]:
            if p["name"] == part:
                return np.asarray(p["resolved"]["rgb"], dtype=np.float64)
    raise KeyError("%s has no %s" % (item_id, part))


def build(ctx):
    food = ctx.item["variant"]["item"]
    dish = importlib.import_module("table." + _morsel.plated_owner(food).DISHES[food])
    dough = np.clip(_rgb(ctx, ITEM_ID, DOUGH_PART) + DOUGH_LIFT, 0, 255)
    syrup = _rgb(ctx, getattr(dish, "ITEM_ID", dish.__name__.split(".")[-1]), SYRUP_PART)

    def make(name):
        obj, _ = _morsel.plated_piece(ctx, name)
        section = _morsel.layered_inside(name + "Section", list(dough), list(syrup), FILLING, ROUGH)
        cut = obj.data.attributes[_plated_food.CUT]  # the wedge's cut sides
        obj.data.materials.append(section)
        slot = len(obj.data.materials) - 1
        for p, c in zip(obj.data.polygons, cut.data):
            if c.value > 0.5:
                p.material_index = slot
        return obj, section

    return _morsel.held_stages(ctx, make)
