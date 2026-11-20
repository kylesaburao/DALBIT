"""One bite of a plated dish held up (recipe Morsel; the dump's morsel_cloudline_bingsu): a spoonful of milk shaved
ice (bingsu), built by the dish's own modeller (m3) through table/_morsel.py, one mesh per bite stage, bitten
(n - k) / n; gone at b0. m3's ice tints a face without its Skin attribute (a spoon hollow in the dish) grey-blue; a
bitten spoonful shows the same white ice inside, so the bite's cut face takes the ice with Skin read as heaped. The
injeolmi cube pressed into the ice is cut a little deeper than the ice (Cut.inset), so its section does not lie in the
ice's cut face as a faint rectangle."""
import importlib

from . import _morsel

ITEM_ID = "morsel_cloudline_bingsu"
NAME = "ShavedIceBite"
TEX_SIZE = _morsel.TEX_SIZE
HEAPED = 1.0  # the Skin value of the heaped ice's surface
INSET = 0.001  # studs the cube's section sits behind the ice's cut face (about 1.5% of the spoonful's width)
CUT = _morsel.Cut(inset=INSET)


def build(ctx):
    food = ctx.item["variant"]["item"]
    skin = importlib.import_module("table." + _morsel.plated_owner(food).DISHES[food]).SKIN

    def make(name):
        obj, inside = _morsel.plated_piece(ctx, name)
        return obj, _morsel.with_constant(inside, skin, HEAPED)

    return _morsel.held_stages(ctx, make, cut=CUT)
