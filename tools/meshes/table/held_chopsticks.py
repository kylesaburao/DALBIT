"""held_chopsticks: the house chopsticks a seated diner holds (brief 74 item 38: HeldTools.chopsticks' house pair,
SettingModels.chopsticks, recipe Kit.Food.SeatTools.Mesh.Chopsticks), one stage. The pair lies flat along +X from the
handle ends at the pivot to the tips, as the switch dresses it; HeldTools then scales it to Kit.Food.Eat.Chopsticks' L
and turns its pivot for the Tool, so the meshes ride along.

The place chopsticks' own form and surface (setting_utensils.chopstick_form and chopstick), so the pair in the hand is
the pair that lay on the rest (brief 74 item 39 (d): the laid pair hides while the hand holds it).

Meshes:
- Steel (root): one flat stainless stick on the parts Grip/Shank/Tip line, tapering to a rounded tip, a fine
  cross-ridged grip over the tip's span and an etched diamond band where the parts Band sits; shown twice (the second
  stick by ctx.copy).
Surfaces: satin brushed stainless (colour and normal maps: the etching and ridges; _setting.etched_steel)."""
from table import setting_utensils as U

NAME = "HouseChopsticks"

DETAILS = (
    ("tips: cross-ridged grip", (0.85, 0.01, 0.0), 0.22, 25, 40),
    ("handle ends, etched bands", (0.08, 0.01, 0.0), 0.22, 15, 55),
)


def build(ctx):
    out = []
    U.chopstick(ctx, out, U.chopstick_form(ctx), model=None, token="Steel")
    return out
