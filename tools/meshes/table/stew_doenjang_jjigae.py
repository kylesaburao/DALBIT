"""Doenjang jjigae in its earthenware pot (recipe StewPot, item DoenjangJjigae), s8..s0 (table/_stew.py): a cloudy
golden-brown soybean-paste broth with soybean sediment and a little chili oil, tofu cubes, zucchini half-moons, potato,
onion, green and red chili and scallion afloat."""
from table import _stew

NAME = "DoenjangStew"
LOOK = {
    "kind": "broth",
    # soybean paste: the house bark toward brass, a little richer
    "broth": ("Palette.Bark", "Palette.Brass", 0.55, 1.12, 1.45),
    "oil": ("Food.Models.Finish.OilSpot", 0.1),
    "flecks": ("Palette.Bark", None, 0.0, 0.6, 1.0, 0.14, 70.0),
    "solids": [("tofu", 8), ("zucchini", 7), ("potato", 5), ("onion", 5), ("chili_green", 4), ("chili_red", 3),
               ("scallion", 8)],
    # a held bite (morsel_<food>, table/_stew.morsel_piece): its pieces bottom to top, and its cut face
    "bite": ["tofu", "zucchini", "scallion"],
    "bite_inside": "tofu",
    "leftovers": ["scallion", "chili_red", "onion"],
    "stain": 0.12,
}


def build(ctx):
    return _stew.build(ctx, LOOK)
