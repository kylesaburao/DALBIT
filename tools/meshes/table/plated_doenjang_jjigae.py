"""Doenjang jjigae ladled onto the house plate (FoodModels.plated, item DoenjangJjigae), p6..p0 (table/_stew_plated.py):
the pot's solids in a pool of its broth, the stew's own look."""
from table import _stew_plated, stew_doenjang_jjigae

NAME = "DoenjangPlate"


def build(ctx):
    return _stew_plated.build(ctx, stew_doenjang_jjigae.LOOK)
