"""Gyeran-jjim spooned onto the house plate (FoodModels.plated, item GyeranJjim), p6..p0 (table/_stew_plated.py): soft
spoonfuls of steamed egg on the bare plate (no broth pool), the pot's own look."""
from table import _stew_plated, stew_gyeran_jjim

NAME = "SteamedEggPlate"


def build(ctx):
    return _stew_plated.build(ctx, stew_gyeran_jjim.LOOK)
