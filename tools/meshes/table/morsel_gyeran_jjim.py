"""One bite of a stew held up (recipe Morsel; the dump's morsel_gyeran_jjim): a spoonful of steamed egg (gyeran
jjim), built by the dish's own modeller (m4) through table/_morsel.py plated_stages, one mesh per bite stage,
bitten (n - k) / n; gone at b0. The scallion ring on its spoonful is broken into a few small bits scattered over the
egg (_morsel.break_bits), as scallion sits on a spoonful of gyeran jjim."""
from . import _morsel

ITEM_ID = "morsel_gyeran_jjim"
NAME = "SteamedEggBite"
TEX_SIZE = _morsel.TEX_SIZE
CUT = _morsel.SOFT_RIM  # the judge passed this bite cut with its rim smoothed; it keeps that cut
SCALLION = "Solid_scallion"  # m4's scallion materials' names start so (table/_solids.py names each "Solid_<key>")
BITS = 4  # scallion bits
BIT_ARC = 50.0  # degrees of the ring each bit keeps
BIT_SEED = 3


def build(ctx):
    def make(name):
        obj, inside = _morsel.plated_piece(ctx, name)
        _morsel.break_bits(obj, SCALLION, BITS, BIT_ARC, BIT_SEED)
        return obj, inside

    return _morsel.held_stages(ctx, make, cut=CUT)
