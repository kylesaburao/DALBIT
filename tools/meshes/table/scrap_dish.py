"""The scrap dish (FoodSides.scrapDish, recipe ScrapDish): a spun stainless-steel bowl, empty, with a ring foot and a
rolled rim, one stage. The burnt pieces and stems dropped in it are their own entries, landing on its floor at
FoodModels.scrapFloor(), so the inside floor stays at the parts Floor's top.

Sizes from the dump's pieces: the Foot (radius, height), the Floor's top, the Wall ring's outer radius and the Lip ring
(outer radius, height, top). The steel is the Palette.Stainless finish: fine spun brushing and handling smudges in
the roughness, a few long utensil scratches.
"""
import math

from lib.table_ctx import MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from items import _cup_kit as cup
from items._cup_kit import shade
from table import _kit as kit
from table import _shade as sh

NAME = "SteelScrapBowl"
STEEL = "Palette.Stainless"
SHEET = 0.006  # studs, the steel's thickness: a stamped bowl's sheet, thinner than the parts Wall block
CORNER = 0.03  # studs, the radius where the floor turns up into the wall
CORNER_POINTS = 8
WALL_POINTS = 4
WALL_FLARE = 0.008  # studs the wall leans out from the corner to the rim
FOOT_ROUND = 0.4  # the foot ring's bottom edge rounding as a share of the sheet
BEAD_POINTS = 12  # profile points round the rolled rim
BEAD_FROM, BEAD_TO = 225.0, 520.0  # degrees round the bead's section: from under its inner side, out, over, to the top
BEAD_JOIN = 0.7  # the outer wall meets the bead this share of the bead's radius below its centre
FLOOR_FLAT = 0.6  # the inside floor is flat out to this share of the foot's radius
SEGMENTS = 64  # round the axis: smooth at the table, about 6,000 triangles
STEEL_ROUGH = 0.2  # polished stainless
BRUSH = (90.0, 0.3, 0.03)  # the spinning's fine brushing: rings per stud of radius, their wander, roughness swing
SMUDGE_ROUGH = 0.12  # how much rougher a handling smudge is
SMUDGE_FREQ = 6.0
SMUDGE_BAND = (0.55, 0.75)  # the noise band that becomes a smudge: few, soft-edged
SMUDGE_DARK = 0.05  # a smudge's value drop
SCRATCH = (7.0, 0.006, (0.62, 0.7))  # utensil scratches: cells per stud, line width, the noise band that keeps a few
SCRATCH_LOOK = (0.06, 0.12, 0.00008)  # a scratch's value lift, roughness lift, depth (studs)

def dims(ctx):
    walls = ctx.find("Wall")
    lips = ctx.find("Lip")
    foot, floor = ctx.piece("Foot"), ctx.piece("Floor")
    lip_h = lips[0]["size"][1]
    return {
        "r": max(math.hypot(p["cf"]["pos"][0], p["cf"]["pos"][2]) + p["size"][0] / 2 for p in walls),
        "lip_r": max(math.hypot(p["cf"]["pos"][0], p["cf"]["pos"][2]) + p["size"][0] / 2 for p in lips),
        "lip_h": lip_h,
        "h": max(p["cf"]["pos"][1] + p["size"][1] / 2 for p in lips),
        "foot_r": foot["size"][1] / 2,
        "floor": floor["cf"]["pos"][1] + floor["size"][0] / 2,
    }


def _offset(curve, d):
    """A profile curve [(r, z), ...] moved d along its inward normal (toward the axis and up)."""
    out = []
    for i, (r, z) in enumerate(curve):
        a = curve[max(i - 1, 0)]
        b = curve[min(i + 1, len(curve) - 1)]
        tr, tz = b[0] - a[0], b[1] - a[1]
        n = math.hypot(tr, tz) or 1.0
        out.append((r - tz / n * d, z + tr / n * d))
    return out


def profile(d):
    """The bowl's section, from the floor's underside on the axis out under the foot, up the belly, round the rolled
    rim and back down the inside to the floor's centre."""
    ft, fr, w = d["floor"], d["foot_r"], SHEET
    bead = d["lip_h"] / 2
    rim_z = d["h"] - bead
    bead_c = d["lip_r"] - bead
    wall_top = rim_z - bead * BEAD_JOIN
    # a wide flat floor, a rounded corner, then a low wall flaring a little to the rim (the parts' shallow tray)
    corner = CORNER
    cz = ft - w + corner
    cr = d["r"] - corner - WALL_FLARE
    belly = [(fr + w, ft - w)]
    for k in range(CORNER_POINTS + 1):
        a = -math.pi / 2 + math.pi / 2 * k / CORNER_POINTS
        belly.append((cr + corner * math.cos(a), cz + corner * math.sin(a)))
    for k in range(1, WALL_POINTS + 1):
        t = k / WALL_POINTS
        belly.append((cr + corner + WALL_FLARE * t, cz + (wall_top - cz) * t))
    under = [(0.0, ft - w), (fr - w, ft - w), (fr - w, w * FOOT_ROUND), (fr - w * (1 - FOOT_ROUND), 0.0),
             (fr, 0.0), (fr + w * FOOT_ROUND, w * FOOT_ROUND)]
    # the rolled rim: the sheet curls outward over a bead, from under its inner side round to its top
    roll = [(bead_c + bead * math.cos(math.radians(a)), rim_z + bead * math.sin(math.radians(a)))
            for a in (BEAD_FROM + (BEAD_TO - BEAD_FROM) * k / BEAD_POINTS for k in range(BEAD_POINTS + 1))]
    inside = [(min(r, d["r"] - w), z) for r, z in reversed(_offset(belly, w))]
    return under + belly + roll + inside + [(fr * FLOOR_FLAT, ft), (0.0, ft)]


def steel(ctx):
    """Spun stainless: fine circular brushing in the roughness only (no relief, so it never glitters), a few soft
    handling smudges, and a few long utensil scratches."""
    c = sh.rgb(ctx, STEEL)
    mat = sh.new(NAME + "Steel", c, STEEL_ROUGH, metal=1.0)
    brush = sh.wave(mat, BRUSH[0], "RINGS", stretch=(1.0, 1.0, 0.0), distortion=BRUSH[1], detail=1.0)
    smudge = cup.remap(mat, cup.noise(mat, sh.UNIT, SMUDGE_FREQ, detail=4.0), *SMUDGE_BAND, 0.0, 1.0, smooth=True)
    freq, width, band = SCRATCH
    keep = cup.remap(mat, cup.noise(mat, sh.UNIT, freq / 2, detail=1.0), *band, 0.0, 1.0, smooth=True)
    scratch = cup.math_op(mat, "MULTIPLY", cup.crackle(mat, sh.UNIT, freq, width, distortion=0.1), keep)
    cup.shift(mat, smudge, value=-SMUDGE_DARK)
    cup.shift(mat, scratch, value=SCRATCH_LOOK[0])
    r = cup.remap(mat, brush, 0.0, 1.0, STEEL_ROUGH - BRUSH[2] / 2, STEEL_ROUGH + BRUSH[2] / 2)
    r = cup.math_op(mat, "ADD", r, cup.math_op(mat, "MULTIPLY", smudge, SMUDGE_ROUGH))
    r = cup.math_op(mat, "ADD", r, cup.math_op(mat, "MULTIPLY", scratch, SCRATCH_LOOK[1]))
    mat.node_tree.links.new(r, cup.principled(mat).inputs["Roughness"])
    cup.bump(mat, cup.math_op(mat, "SUBTRACT", 1.0, scratch), 1.0, SCRATCH_LOOK[2], sh.UNIT)
    return mat


def build(ctx):
    d = dims(ctx)
    bowl = kit.lathe(NAME, profile(d), SEGMENTS)
    bowl.data.materials.append(steel(ctx))
    shade(bowl)
    return [ctx.tag(bowl, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS], uniform={MAP_METALNESS: 1.0})]
