"""One bite of a plated dish held up (recipe Morsel; the dump's morsel_japchae): a twist of glass noodles (japchae),
built by the dish's own modeller (m2) through table/_morsel.py, one mesh per bite stage, bitten (n - k) / n; gone at
b0. m2's carrot shred and egg ribbon lie straight along the top of the twist, most of its length, like planks; here
each is shortened, turned off the twist's line and tucked into the strands (_morsel.tuck_bits)."""
import importlib

from . import _morsel

ITEM_ID = "morsel_japchae"
NAME = "GlassNoodleBite"
TEX_SIZE = _morsel.TEX_SIZE
TOPPINGS = ("Carrot", "Jidan")  # m2's dish names its garnish materials NAME + these
KEEP = 0.45  # a tucked shred keeps this share of its length
TURN = 0.6  # radians a shred turns off the twist's line
DEPTH = 0.2  # its middle lies this share of the twist's height below the top
SEED = 5


def build(ctx):
    food = ctx.item["variant"]["item"]
    dish = importlib.import_module("table." + _morsel.plated_owner(food).DISHES[food])

    def make(name):
        obj, inside = _morsel.plated_piece(ctx, name)
        for i, key in enumerate(TOPPINGS):
            _morsel.tuck_bits(obj, dish.NAME + key, KEEP, TURN, DEPTH, SEED + i)
        return obj, inside

    return _morsel.held_stages(ctx, make)
