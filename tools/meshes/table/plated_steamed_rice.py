"""plated_steamed_rice: a mound of white short-grain rice turned out on the house plate, as a Seoul table serves it,
eaten by spoon over six portions (p6..p1) to a few stuck grains (p0).

Each stage is one mesh in the item atlas: the rice body (a height field showing the packed grains in its colour and
relief) with modelled grains over it; spoon scoops cut the dome stage by stage, and each stage reaches the parts
version's height at that stage. The finished plate keeps a few grains, two small clumps and faint starch smears. The
plate is the shared HousePlate."""
import math
import random

import mathutils

from items import _cup_kit as cup
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from table import _plated as pl
from table import _plated_parts as pp

NAME = "RicePlate"
MENU_KEY = "SteamedRice"  # Kit.Food.Models.Plated's key, for a morsel built in another item
MORSEL_KIND = "cube"  # Kit.Food.Models.Plated.SteamedRice.Kind
ATLAS_UV = "item"
DETAILS = (  # close-ups for the judge: (label, centre [x, y, z] studs, framed width, azimuth, elevation)
    ("mound, three-quarter", (0.0, 0.15, 0.0), 0.75, 30, 25),
    ("grains, close", (0.12, 0.22, 0.0), 0.22, 20, 30),
)
ROUGHNESS = 0.38  # cooked rice: a moist sheen, not a glaze
FULL_GRAINS = 450  # modelled grains on the full mound (the body's colour and relief carry the rest)
POWER = 0.45  # the mound's dome: a bowl's worth turned out, steep-sided
# per stage: the mound's radius (a share of the parts' full reach), its centre offset (studs), and the spoon scoops
# (x, y, height, radius, depth): x, y and radius in studs, height and depth as shares of the uncut mound's height
STAGES = {
    "p6": (0.86, (0.0, 0.0), []),
    "p5": (0.86, (0.0, 0.0), [(0.09, -0.13, 1.02, 0.15, 0.42)]),
    "p4": (0.83, (0.0, 0.0), [(0.11, -0.12, 0.95, 0.17, 0.55), (-0.15, -0.06, 0.85, 0.14, 0.45)]),
    "p3": (0.76, (0.02, 0.03), [(0.02, -0.21, 0.7, 0.24, 0.75), (0.16, 0.04, 0.9, 0.12, 0.4)]),
    "p2": (0.56, (0.05, 0.07), [(0.05, -0.07, 0.75, 0.13, 0.55)]),
    "p1": (0.38, (0.08, 0.1), [(0.08, 0.04, 0.85, 0.08, 0.5)]),
}
LEFT_GRAINS = 26  # stuck grains on the finished plate
LEFT_SPREAD = 0.22  # studs: how far they lie from where the mound stood
CLUMP_GRID = (8, 24)  # a small clump's rings and segments
CLUMPS = [(0.06, 0.09, 0.03), (-0.12, -0.04, 0.022)]  # two small clumps (x, y, radius)
SMEARS = [(0.03, 0.05, 0.12, 31), (-0.1, -0.08, 0.07, 32)]  # starch smears (x, y, radius, seed)
SMEAR_T = 0.0012  # studs
SMEAR_SHADE = -0.12  # a smear's value against the rice: a thin film with the plate showing through


def build(ctx):
    plate, well = pl.house_plate(ctx)
    top = well["top"]
    size = pl.grain_size(ctx)
    look = pl.food_look(ctx)
    mats = pp.rice_materials(NAME, look, ROUGHNESS, size)
    full_r = pl.reach(ctx, "p6")
    grain_patch = pl.patch(0)
    out = [plate]
    for stage, (rs, (cx, cy), scoops) in STAGES.items():
        r = full_r * rs
        heap = pl.Heap(cx, cy, pl.outline(r, 0.04, int(stage[1:]) + 11), pl.dome(cx, cy, r, 1.0, POWER, 0.06, 5),
                       scoops)
        heap.fit_height(pl.stage_top(ctx, stage) - top - size[2] * 0.6)
        n = max(30, int(FULL_GRAINS * rs * rs))
        parts = pp.rice_heap(ctx.mesh_name("Rice", stage), heap, top, pl.CELLS[stage], grain_patch, mats, n,
                             len(stage) * 7 + int(rs * 100), size)
        obj = pl.join_stage(ctx.mesh_name("Rice", stage), parts)
        out.append(ctx.tag(obj, ROLE_SOLID, stages=[stage], maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS]))
    out.append(_finished(ctx, top, size, mats, grain_patch))
    return out


def _finished(ctx, top, size, mats, grain_patch):
    rnd = random.Random(41)
    parts = []
    cell = pl.CELLS["p0"]
    u0, v0, u1, v1 = cell
    um, vm = (u0 + u1) / 2, (v0 + v1) / 2
    smear_mat = mats[0].copy()
    cup.shift(smear_mat, 1.0, value=SMEAR_SHADE)
    for i, (x, y, r, seed) in enumerate(SMEARS):
        b = pl.blob(ctx.mesh_name("Smear", i), x, y, r, top, SMEAR_T, seed, (u0, v0, um, vm), wobble=0.5)
        b.data.materials.append(smear_mat)
        parts.append(b)
    for i, (x, y, r) in enumerate(CLUMPS):
        heap = pl.Heap(x, y, pl.outline(r, 0.2, 50 + i), pl.dome(x, y, r, 1.0, 0.6, 0.25, 9 + i))
        heap.fit_height(r * 0.4)
        rect = (um, v0, u1, vm) if i == 0 else (u0, vm, um, v1)
        parts += pp.rice_heap(ctx.mesh_name("Clump", i), heap, top, rect, grain_patch, mats, 10, 60 + i, size,
                              grid=CLUMP_GRID)
    spots = []
    for _ in range(LEFT_GRAINS):
        a, d = rnd.uniform(0, 2 * math.pi), LEFT_SPREAD * rnd.random() ** 0.6
        spots.append((mathutils.Vector((d * math.cos(a), d * math.sin(a), top + size[2] * 0.35)),
                      mathutils.Vector((0, 0, 1))))
    g = pl.grains(ctx.mesh_name("Grains", "p0"), spots, size, 77, grain_patch)
    g.data.materials.append(mats[1])
    parts.append(g)
    obj = pl.join_stage(ctx.mesh_name("Rice", "p0"), parts)
    return ctx.tag(obj, ROLE_SOLID, stages=["p0"], maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS])


def morsel_piece(ctx, name):
    """A spoonful of the rice (table/_plated.py "morsels"): a clump with its grains, sized to the cube morsel."""
    size = pl.grain_size(ctx)
    mats = pp.rice_materials(NAME, pl.food_look(ctx, MENU_KEY), ROUGHNESS, size)
    box, turn = pl.along(pl.morsel_box(ctx, MORSEL_KIND))
    obj = pp.rice_clump(name, box, mats, size, 5, pl.MORSEL_CELLS[0], pl.MORSEL_CELLS[1])
    return pl.settle(obj, turn)


def morsel_inside(ctx):
    """The cut face of a spoonful: the rice body."""
    return pp.rice_materials(NAME, pl.food_look(ctx, MENU_KEY), ROUGHNESS, pl.grain_size(ctx))[0]
