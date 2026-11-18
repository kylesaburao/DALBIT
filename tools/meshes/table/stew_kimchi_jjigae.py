"""Kimchi jjigae in its earthenware pot (recipe StewPot, item KimchiJjigae), s8..s0 (table/_stew.py): a deep red
broth under chili-oil droplets and pepper flakes, with kimchi, pork belly slices, tofu slabs, onion and scallion."""
from table import _stew

NAME = "KimchiStew"
LOOK = {
    "kind": "broth",
    "broth": ("Palette.Kimchi", None, 0.0, 0.88, 1.2),
    "oil": ("Food.Models.Finish.OilSpot", 0.22),
    "flecks": ("Palette.Kimchi", "Palette.Bark", 0.4, 0.7, 1.3, 0.1, 90.0),
    "solids": [("kimchi", 13), ("pork", 7), ("tofu_slab", 5), ("onion", 4), ("scallion", 7)],
    # a held bite (morsel_<food>, table/_stew.morsel_piece): its pieces bottom to top, and its cut face
    "bite": ["tofu", "kimchi", "kimchi"],
    "bite_inside": "tofu",
    "bite_stain": 0.1,  # a held bite shows the tofu's pale cream (in the pot it soaks up more)
    "bite_thick": 1.8,  # the bite's kimchi folds are thick enough to read as leaves at a held bite's size
    # plated, the pile is a heap of kimchi leaves (table/_stew_plated.py), bundles of the solids on it
    "plate_heap": ("kimchi_leaf", "kimchi_rib"),
    "leftovers": ["kimchi", "pork", "scallion"],
    "stain": 0.4,
    # a red broth on dark clay: its level stops higher (the side views see it to s1), its film is a pale tint on the
    # wall, and small curled bits of kimchi and pork stick to the wall as it falls
    "level_low": 0.68,
    "film": (0.5, (0.3, 0.75), 1.35, 0.6),  # a soft pale red-orange tint, not dark bars
    "wall_bits": ["kimchi", "pork", "kimchi"],
}


def build(ctx):
    return _stew.build(ctx, LOOK)
