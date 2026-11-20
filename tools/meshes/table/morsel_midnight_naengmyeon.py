"""One bite of a plated dish held up (recipe Morsel; the dump's morsel_midnight_naengmyeon): a lift of cold buckwheat
noodles (naengmyeon), built by the dish's own modeller (m2) through table/_morsel.py, one mesh per bite stage, bitten
(n - k) / n; gone at b0. m2's cucumber shred lies straight along the top of the lift, most of its length, like a
plank; here it is shortened, turned off the lift's line and tucked into the strands (_morsel.tuck_bits)."""
import importlib

from . import _morsel

ITEM_ID = "morsel_midnight_naengmyeon"
NAME = "ColdNoodleBite"
TEX_SIZE = _morsel.TEX_SIZE
TOPPING = "Cucumber"  # m2's dish names its cucumber material NAME + this
KEEP = 0.4  # the tucked shred keeps this share of its length
TURN = 0.5  # radians it turns off the lift's line
DEPTH = 0.2  # its middle lies this share of the lift's height below the top
SEED = 3


def build(ctx):
    food = ctx.item["variant"]["item"]
    dish = importlib.import_module("table." + _morsel.plated_owner(food).DISHES[food])

    def make(name):
        obj, inside = _morsel.plated_piece(ctx, name)
        _morsel.tuck_bits(obj, dish.NAME + TOPPING, KEEP, TURN, DEPTH, SEED)
        return obj, inside

    return _morsel.held_stages(ctx, make)
