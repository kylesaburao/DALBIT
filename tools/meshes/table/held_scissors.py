"""held_scissors: the table's meat scissors a seated diner holds (brief 74 item 38: HeldTools.scissors' house scissors,
SettingModels.scissors, recipe Kit.Food.SeatTools.Mesh.Scissors), one stage, open as the parts version lies: the two
halves crossed at the pivot, blades along +X. HeldTools turns the pivot for the Tool after the switch dresses them.

The tool tray's scissors (setting_tools.scissors: two halves, each a blade, pivot boss, shank and handle with its own
loop, crossed through one pivot screw), so the scissors in the hand are the pair from the tray; their finger loops sit
on the parts rings' far ends, where HeldTools measures the grip from.

Meshes:
- Steel (root): both halves' steel, the pads round the pivot, the domed pivot screw head and its nut.
- Grips (root): each half's black moulded handle and its oval finger loop on the parts ScissorLoop ring.
Surfaces: brushed stainless, moulded black plastic."""
from table import setting_tools as T

NAME = "HouseScissors"

DETAILS = (
    ("pivot and grips", (-0.1, 0.02, 0.0), 0.3, 20, 50),
    ("blade tips", (0.3, 0.02, 0.0), 0.18, 25, 40),
    ("from above: the two blades crossing", (0.03, 0.02, 0.0), 0.75, 0, 88),
    ("the pivot from above", (-0.02, 0.02, 0.0), 0.2, 0, 88),
    ("the pivot from the side: the two blades stacked", (0.0, 0.02, 0.0), 0.12, 0, 4),
)


def build(ctx):
    out = []
    T.scissors(ctx, out, model=None, steel_token="Steel", grips_token="Grips")
    return out
