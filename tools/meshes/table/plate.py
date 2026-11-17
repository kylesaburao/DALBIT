"""plate: the diner's bare place plate (FoodDishes.plate, recipe Plate with no FoodItem), one stage. It is the house
plate alone (table/_plated.py), the same upload every plated dish sits on."""
from table import _plated

NAME = "PlacePlate"  # the item's prefix; its one mesh is the shared HousePlate
ATLAS_UV = "item"


def build(ctx):
    plate, _ = _plated.house_plate(ctx)
    return [plate]
