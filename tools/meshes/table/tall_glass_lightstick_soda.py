"""The tall glass holding the LIGHTSTICK SODA (recipe TallGlass, FoodItem LightstickSoda): tall_glass's glass, crescent
and overlays with the glow stick leaning in it (the dump's GlowStick piece, a glow mesh in its finish). Over this pale
drink the fizz and condensation dots show as glitter, so its overlays are lighter (BUBBLES, COLD): with an atlas of
their own they are this item's own uploads under its own NAME, as are the glass and ice it builds alike. The drink is
its Liquid look; the last film its own upload (FILM)."""
from table import tall_glass

NAME = "TallSlimGlass"
ITEM_ID = "tall_glass_lightstick_soda"
DETAILS = tall_glass.DETAILS + (("the glow stick", (0.03, 0.62, 0.0), 0.3, 20, 15),)
FILM = "Coral"
BUBBLES = 0.1  # sparse fizz, a share of the bubble cells (tall_glass's BUBBLES is denser)
COLD = 0.3  # a lighter chill than tall_glass's, so its mist dots stay off the pale drink


def build(ctx):
    return tall_glass.build(ctx, film=FILM, bubbles=BUBBLES, cold=COLD)
