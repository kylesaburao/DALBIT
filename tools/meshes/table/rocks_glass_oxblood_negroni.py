"""The rocks glass holding the OXBLOOD NEGRONI (FoodItem OxbloodNegroni): the same glass, cube, overlays and uploads as
rocks_glass; the drink is the same upload with this item's Liquid look, the last film its own upload (FILM)."""
from table import rocks_glass

NAME = rocks_glass.NAME
ITEM_ID = "rocks_glass_oxblood_negroni"
DETAILS = rocks_glass.DETAILS
FILM = "Ruby"


def build(ctx):
    return rocks_glass.build(ctx, film=FILM)
