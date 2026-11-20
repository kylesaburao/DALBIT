"""The highball holding the BLUE HOUR (recipe HighballGlass, FoodItem BlueHour): the same glass, ice, overlays and
uploads as highball_glass (one NAME, one build); the drink mesh is the same upload with this item's Liquid look, and the
empty glass's last film is this item's own upload in its colour (FILM names it)."""
from table import highball_glass

NAME = highball_glass.NAME
ITEM_ID = "highball_glass_blue_hour"
DETAILS = highball_glass.DETAILS
FILM = "Blue"


def build(ctx):
    return highball_glass.build(ctx, film=FILM)
