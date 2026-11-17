"""The pint glass holding the paler mixed drink (recipe BeerGlass, variant Somaek): the same glass, head, overlays and
uploads as beer_glass (one NAME, one build, one atlas); only the drink's look in the manifest differs, read from this
item's Liquid piece."""
from table import beer_glass

NAME = beer_glass.NAME
ITEM_ID = "beer_glass_somaek"
DETAILS = beer_glass.DETAILS


def build(ctx):
    return beer_glass.build(ctx)
