"""The rocks glass (recipe RocksGlass; UMBRA OLD FASHIONED, and OXBLOOD NEGRONI and WALNUT SMOKE in its variants): a
short wide tumbler on a heavy base cut with flutes round its foot, one big ice cube in the drink, canted so an edge
breaks the surface as high as the rim allows; the wall's colour is darkened and its chill light, so the glass greys
a dark drink as little as it can. Stages by fill (three sips): condensation to the level, thinning; once
sipped a rim smudge and drops on the drained wall; the cube settles to the floor and melts smaller and rounder; empty,
the cube in a last film of the drink.

Meshes: the glass body (own_maps), the drink (liquid), the cube per stage, one neutral overlay per stage, the
last film. Sizes from Kit.Food.Models.Rocks and the dump's Ice piece."""
from table import _vessels as vs

NAME = "LowTumbler"
ITEM_ID = "rocks_glass"
KEY = "Rocks"  # Kit.Food.Models' entry (FoodDrinks.rocksGlass)
FILM = "Amber"  # the last film's upload token for this item's drink
FLUTES = 24  # cut flutes round the heavy base
SEGMENTS = 96  # round the axis: a multiple of 4 x FLUTES, so each flute shows crisp
CLEAR = 0.95  # the wall's colour this much darker, so its veil leaves the dark drinks (OxbloodNegroni, WalnutSmoke)
# their colour instead of greying them
COLD = 0.12  # a light chill: one big cube cools the glass less than a highball's ice, and its mist veils the drink less
# render framing only (centre in studs, width, azimuth, elevation)
DETAILS = (
    ("the fluted base", (0.0, 0.06, 0.0), 0.42, 20, 10),
    ("the cube", (0.0, 0.2, 0.0), 0.42, 30, 35),
)


def build(ctx, film=FILM):
    """Every mesh of the item; `film` names its last film's upload (a drink variant passes its own)."""
    return vs.straight_glass(ctx, KEY, film, flutes=FLUTES, segments=SEGMENTS, clear=CLEAR, cold=COLD)
