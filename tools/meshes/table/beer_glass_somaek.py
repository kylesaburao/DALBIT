"""The pint glass holding the paler mixed drink (recipe BeerGlass, FoodItem Somaek): the same glass, head, overlays and
uploads as beer_glass (one NAME, one build, one atlas, the body one own_maps upload); the drink mesh is the same upload
with this item's Liquid look in the manifest, and the empty glass's last film is this item's own upload in its paler
colour (FILM names it).

Brief 72 item 20: somaek lays a beer bottle, a soju bottle and these glasses (Kit.Food.Table.DrinkLay.Somaek). The
bottles are brown_bottle and soju_bottle as they are: their selectors name only the recipe, so a somaek lay's bottles
(FoodItem Somaek) select them, and their parts build the same whatever the item."""
from table import beer_glass

NAME = beer_glass.NAME
ITEM_ID = "beer_glass_somaek"
DETAILS = beer_glass.DETAILS
FILM = "Pale"  # the film's upload token for this item's drink, beside beer_glass.FILM
FILM_LOOK = (0.42, (0.3, 0.0))  # a cloudier film than the beer's (opacity), lifted to a pale straw: the one mesh that parts
# this drink's empty glass from the beer's, as the drink's look (the manifest's Liquid finish) parts the full ones


def build(ctx):
    return beer_glass.build(ctx, film=FILM, film_look=FILM_LOOK)
