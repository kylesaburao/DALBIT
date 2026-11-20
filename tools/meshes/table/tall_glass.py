"""The tall glass (recipe TallGlass; MOONWATER, and LIGHTSTICK SODA in tall_glass_lightstick_soda): a slim straight
glass taller than the highball, with a frosted white crescent moon of ice riding upright on the drink, turned to
the front so its whole curve shows.
Stages by fill (four sips): condensation to the level, thinning; the fizz clings inside the glass and films the
surface, going flat; once sipped a rim smudge and drops on the drained wall; the crescent floats down with the level,
thinner and rounder as it melts, and stands on the floor when the glass is empty; empty, a last film of the drink.

Meshes: the glass body (own_maps), the drink (liquid), the crescent per stage, one neutral overlay per stage,
the last film, and the glow stick (glow) when the dump stands one in the glass. Sizes from Kit.Food.Models.Tall."""
from table import _vessels as vs

NAME = "SlimGlass"
ITEM_ID = "tall_glass"
KEY = "Tall"  # Kit.Food.Models' entry (FoodDrinks.tallGlass)
FILM = "Violet"  # the last film's upload token for this item's drink
BUBBLES = 0.25  # a gentle soda's fizz, a share of the bubble cells (the highball's is vs.FIZZ): denser reads as glitter
# render framing only (centre in studs, width, azimuth, elevation)
DETAILS = (
    ("the crescent", (0.0, 0.53, 0.0), 0.26, 0, 10),
    ("the floor, empty", (0.0, 0.1, 0.0), 0.28, 30, 40),
)


def build(ctx, film=FILM, bubbles=BUBBLES, cold=vs.COLD_GLASS, smudge_look=vs.SMUDGE, bare_base=False):
    """Every mesh of the item; `film` names its last film's upload, the rest its overlays (vs.straight_glass's; a drink
    variant passes its own)."""
    return vs.straight_glass(ctx, KEY, film, bubbles=bubbles, cold=cold, smudge_look=smudge_look, bare_base=bare_base)
