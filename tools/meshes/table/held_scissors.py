"""held_scissors: the table's meat scissors a seated diner holds (brief 74 item 38: HeldTools.scissors' house scissors,
SettingModels.scissors, recipe Kit.Food.SeatTools.Mesh.Scissors), one stage, open as the parts version lies: the two
halves crossed at the pivot, blades along +X. HeldTools turns the pivot for the Tool after the switch dresses them.

The tool tray's scissors (setting_tools.scissors), so the scissors in the hand are the pair from the tray, with the
finger loops fitted to the parts rings' far ends (fit_loops: HeldTools measures the grip from the handle end)
and the steel unwrapped whole (unwrap_steel), so the blades bake as brushed steel.

Meshes:
- Steel (root): two stainless blades, tapering to a point, their cutting edges ground bright and facing each other,
  crossed at the parts pivot under a slotted pivot screw.
- Grips (root): the black moulded handles: a sleeve over each shank and an oval finger loop on the parts ScissorLoop
  ring.
Surfaces: brushed stainless, moulded black plastic."""
from table import setting_tools as T

NAME = "HouseScissors"

DETAILS = (
    ("pivot and grips", (-0.1, 0.02, 0.0), 0.3, 20, 50),
    ("blade tips", (0.3, 0.02, 0.0), 0.18, 25, 40),
)


def build(ctx):
    out = []
    T.scissors(ctx, out, model=None, steel_token="Steel", grips_token="Grips", fit_loops=True,
               unwrap_steel=True)
    return out
