"""A plate of raw thick Beef cut (FoodDishes.meatPlate): the stone slab and meat_thick_beef's meshes at each
Piece<i>, a stage per piece left (n<k>). See _meat.plate."""
from . import _meat, meat_thick_beef as strip

NAME = "MeatPlate" + strip.NAME[len("Meat"):]
STONE = "StonePlateThick"  # the stone slab, shared by the plates of one cut (one upload, its own texture set)
TEX_SIZE = strip.TEX_SIZE
ATLAS_UV = strip.ATLAS_UV


def build(ctx):
    return _meat.plate(ctx, strip, STONE)
