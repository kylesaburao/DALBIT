"""Gyeran-jjim in its earthenware pot (recipe StewPot, item GyeranJjim), s8..s0 (table/_stew.py): a puffed steamed
egg risen over the rim, golden and cracked on top with scallion and sesame, scooped away spoon by spoon to the egg
clinging to the wall, and at s0 the torn crust left in the pot."""
from table import _stew

NAME = "SteamedEgg"
LOOK = {
    "kind": "egg",
    # the egg: Kit's GyeranJjim look (brass toward ceramic), richer, as a puffed egg's yolk-yellow
    "broth": ("Palette.Brass", "Palette.Ceramic", 0.25, 1.12, 1.4),
    "solids": [],
    # a held bite (morsel_<food>, table/_stew.morsel_piece): its pieces bottom to top, and its cut face
    "bite": ["egg", "scallion"],
    "bite_inside": "egg",
    "leftovers": [],
}


def build(ctx):
    return _stew.build(ctx, LOOK)
