"""Kimchi jjigae ladled onto the house plate (FoodModels.plated, item KimchiJjigae), p6..p0 (table/_stew_plated.py):
the pot's solids in a pool of its red broth, the stew's own look."""
from table import _stew_plated, stew_kimchi_jjigae

NAME = "KimchiStewPlate"


def build(ctx):
    return _stew_plated.build(ctx, stew_kimchi_jjigae.LOOK)
