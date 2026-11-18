"""The coupe holding the GRAMOPHONE (recipe Coupe, FoodItem Gramophone): the same glass, overlays and uploads as coupe;
the drink meshes are the same uploads with this item's Liquid look, the last film its own upload (FILM)."""
from table import coupe

NAME = coupe.NAME
ITEM_ID = "coupe_gramophone"
DETAILS = coupe.DETAILS
FILM = "Cream"


def build(ctx):
    return coupe.build(ctx, film=FILM)
