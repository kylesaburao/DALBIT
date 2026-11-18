"""The tall glass holding the LIGHTSTICK SODA (recipe TallGlass, FoodItem LightstickSoda): the same glass, crescent,
overlays and uploads as tall_glass, plus the glow stick standing in it (the dump's GlowStick piece, a glow mesh in its
finish); the drink is the same upload with this item's Liquid look, the last film its own upload (FILM)."""
from table import tall_glass

NAME = tall_glass.NAME
ITEM_ID = "tall_glass_lightstick_soda"
DETAILS = tall_glass.DETAILS + (("the glow stick", (0.03, 0.62, 0.0), 0.3, 20, 15),)
FILM = "Coral"


def build(ctx):
    return tall_glass.build(ctx, film=FILM)
