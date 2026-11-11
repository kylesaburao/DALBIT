"""OXBLOOD SILK SCARF (NECK): the shared SilkScarf mesh with this item's own colour map.

The form is built by items/_silk_scarf.py (one mesh, one upload, for all five silk scarves); this item names its finish
and its colour map (SilkScarfOxbloodColor)."""
from items import _silk_scarf

ITEM_ID = "neck_scarf_oxblood"
FINISH = "SilkOxblood"
COLOUR_MAP = "SilkScarfOxbloodColor"
DETAILS = _silk_scarf.DETAILS


def build(ctx):
    return _silk_scarf.build(ctx, FINISH, COLOUR_MAP)
