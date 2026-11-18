"""Hotteok (filled sweet pancakes) on the house plate: three griddle-pressed discs, glossy deep golden-brown with
blistered darker spots and crisp edges, each cut in half: the cut shows the chewy dough above and below a pocket of
brown sugar syrup with seeds and nuts, bulging a little out of the cut and seeping onto the plate. One half per
portion, shown until eaten (show_pieces); each later stage has its own leavings: a syrup pool where the halves lay,
growing as the plate empties, with seed bits and crumbs. p0 is the leavings only."""
import math

import bmesh
import mathutils

from lib import geometry

from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from table import _kit as kit
from table import _plated
from table import _plated_food as pf

NAME = "SweetPancake"
PANCAKES = 3  # each cut in half: a half per portion
SPREAD = 0.44  # each pancake's middle from the plate's, over the well's flat radius
REACH = 0.3  # a pancake's radius over the well's flat radius (room for the halves pulled apart)
THICK = 0.22  # a pancake's thickness over the full stage's food height above the well (pressed flat on the griddle)
DOME = 0.07  # the filled middle's rise, a share of the thickness
EDGE_ROUND = 3  # the pressed disc's rounded rim (slab edge_pow)
RINGS = 18  # rings across a half: the top's light falls smoothly
GAP = 0.05  # studs between a pancake's two halves: pulled well apart, so the cut walls show from the side
OPEN = 8.0  # degrees each half's cut edge sags up on its bulging filling: the cut faces up a little, dough and filling
# showing from above
WOBBLE = 0.06
NUDGE = 0.016
NUDGE_TURN = 10.0
CRUST_ROUGH = 0.32  # pan oil keeps the crust glossy
LEAVINGS_ROUGH = 0.2
SYRUP_T = 0.003
OOZE = (0.3, 0.2, 0.5, 0.3)  # syrup seeping from a cut: its length over the pancake's radius at the start and added by
# the end, its thickness over SYRUP_T likewise (a thin film, never a puddle)
DRIP_R = 0.06  # a drip where an eaten half lay, over the well's flat radius
POOL_ROUGH = 0.25  # the syrup on the plate has set a little: satin, not wet glass
MORSEL_SPAN = 1.1  # radians: a morsel is a wedge this wide off a pancake
FRY = 0.6  # the crust's colour: the parts' food colour this far toward caramel (griddle-fried dough browns deep)
DOUGH = 0.9  # the cut dough: the parts' inside colour this far toward cooked batter, a warm pale gold (about sRGB
# 224, 191, 124): clearly yellow, so the cool top light cannot turn it grey
DOUGH_ROUGH = 0.85  # matte under the bright top light
DOUGH_SPEC = 0.0  # a dry, matte cut: no glint at any angle
FILL_REACH = 0.72  # the filling pocket's half width along the cut, over the radius
FILL_H = 0.3  # its half height at the middle, over the thickness
FILL_BULGE = 0.009  # studs it bulges out of the cut
FILL_GRID = (24, 8)  # its steps along and across
BITS_PER = 2  # seed bits where each eaten half lay
DETAILS = (("whole dish", [0, 0.1, 0], 0.8, 35, 30), ("from above", [0, 0.1, 0], 0.8, 0, 85),
           ("cut and syrup", [0.1, 0.1, 0], 0.3, 30, 30))
CRUMB = 0.012


def _mats(ctx):
    crust = pf.food_material("HotteokCrust", pf.mix(pf.look(ctx, "FoodCore"), pf.ACCENT["Caramel"], FRY), CRUST_ROUGH)
    pf.surface(crust, 18.0, 0.14, bump=0.5, depth=0.002, sat=0.25)
    blister = pf.cup.noise(crust, 1.0, 60.0, detail=3.0)
    pf.cup.shift(crust, pf.cup.remap(crust, blister, 0.52, 0.68, 0.0, 1.0, smooth=True), value=-0.45, sat=0.3)
    pf.by_mask(crust, value=-0.35, sat=0.25, lo=0.3, hi=1.0)
    syrup = pf.food_material("HotteokSyrup", pf.ACCENT["Syrup"], 0.12)
    pf.surface(syrup, 50.0, 0.15, bump=0.3, depth=0.002)
    pf.cup.speckle(syrup, 1.0, 110.0, 0.18, value=0.9, sat=-0.3)  # seeds
    pf.cup.speckle(syrup, 1.0, 55.0, 0.12, value=0.45, sat=-0.1)  # chopped nuts
    inside = pf.mix(pf.look(ctx, "FoodCore"), pf.ACCENT["Batter"], DOUGH)
    dough = pf.food_material("HotteokDough", inside, DOUGH_ROUGH, spec=DOUGH_SPEC)
    pf.on_cut(crust, inside, DOUGH_ROUGH)
    pf.surface(dough, 90.0, 0.08, sat=0.1, bump=0.4, depth=0.001)
    pool = pf.food_material("HotteokPool", pf.ACCENT["Syrup"], POOL_ROUGH)
    pf.surface(pool, 25.0, 0.2)
    pf.by_mask(pool, value=0.5, sat=-0.1)
    seeds = pf.food_material("HotteokSeeds", pf.ACCENT["Seeds"], 0.5)
    pf.surface(seeds, 160.0, 0.25)
    return {"crust": crust, "syrup": syrup, "pool": pool, "seeds": seeds, "dough": dough}


def _halves(ctx, well, mats):
    full = ctx.stages[0]
    radius = well["r"] * REACH
    thick = (pf.stage_top(ctx, full) - well["top"]) * THICK
    out, oozes = [], []
    for k in range(PANCAKES):
        rnd = kit.rng(ctx, "pancake", k)
        at = pf.TAU * k / PANCAKES + rnd.uniform(-0.15, 0.15)
        cx, cy = well["r"] * SPREAD * math.cos(at), well["r"] * SPREAD * math.sin(at)
        cut = rnd.uniform(0, math.pi)
        for h in range(2):
            a0 = cut + math.pi * h
            mid = a0 + math.pi / 2
            off = (cx + GAP / 2 * math.cos(mid), cy + GAP / 2 * math.sin(mid))
            name = ctx.mesh_name("Half", 2 * k + h + 1)
            body, _ = pf.slab(name + "Body", radius, thick, a0=a0, a1=a0 + math.pi, rings=RINGS, wobble=WOBBLE,
                              bump=0.002, bump_freq=20.0, seed=k * 3.1, centre=off, z0=well["top"], dome=DOME,
                              edge_pow=EDGE_ROUND)
            pf.mask(body, lambda co, o=off: max(0.0, (math.hypot(co.x - o[0], co.y - o[1]) / radius - 0.78) / 0.22))
            pf.materials_of(body, [mats["crust"], mats["dough"]])
            fill = _filling(name + "Fill", off, a0, radius, thick, well["top"], mats)
            half = _open(pf.finish([body, fill], name), off, a0, well["top"])
            mx, my = off[0] + radius * 0.4 * math.cos(mid), off[1] + radius * 0.4 * math.sin(mid)
            out.append((half, (mx, my)))
        oozes.append((cx, cy, cut, radius))
    return out, oozes


def _open(obj, off, a0, z0):
    """Tips a half back on its round edge, its cut edge lifted OPEN degrees, so the cut (dough and filling) faces up a
    little: the pivot is the line along the cut's direction through the half's farthest point from the cut, on z0."""
    along = mathutils.Vector((math.cos(a0), math.sin(a0), 0.0))
    away = mathutils.Vector((-math.sin(a0), math.cos(a0), 0.0))  # from the cut toward the half's round edge
    base = mathutils.Vector((off[0], off[1], z0))
    far = max((v.co - base).dot(away) for v in obj.data.vertices)
    pivot = base + away * far
    # a turn about `along` by a negative angle lowers `away` and so lifts the cut side (along x away = +z)
    m = (mathutils.Matrix.Translation(pivot) @ mathutils.Matrix.Rotation(-math.radians(OPEN), 4, along) @
         mathutils.Matrix.Translation(-pivot))
    obj.data.transform(m)
    return obj


def _filling(name, off, a0, radius, thick, z0, mats):
    """The syrup-and-nut pocket at a half's cut: a lens on the cut face (along angle a0 through `off`), bulging a little
    out of it, between the dough above and below."""
    along = (math.cos(a0), math.sin(a0))
    out = (math.sin(a0), -math.cos(a0))  # the cut's outward side: away from the half's body (toward a0 - 90 degrees)
    nt, nu = FILL_GRID
    bm = bmesh.new()
    rows = []
    for i in range(nt + 1):
        t = -1 + 2 * i / nt
        half = thick * FILL_H * math.sqrt(max(0.0, 1 - t * t))
        row = []
        for j in range(nu + 1):
            u = -1 + 2 * j / nu
            push = 0.0006 + FILL_BULGE * (1 - t * t) * (1 - u * u)
            x = off[0] + along[0] * t * radius * FILL_REACH + out[0] * push
            y = off[1] + along[1] * t * radius * FILL_REACH + out[1] * push
            row.append(bm.verts.new((x, y, z0 + thick * 0.5 + u * half)))
        rows.append(row)
    for i in range(nt):
        for j in range(nu):
            bm.faces.new((rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-7)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = geometry._object(name, bm)
    obj.data.materials.append(mats["syrup"])
    return obj


def _ooze(name, cx, cy, cut, radius, z0, mats, grow):
    """The syrup seeping from a pancake's cut onto the plate, a thin streak along it."""
    obj = pf.blob(name, (cx, cy), radius * (OOZE[0] + OOZE[1] * grow), SYRUP_T * (OOZE[2] + OOZE[3] * grow),
                  seed=cx * 13 + cy * 7, z0=z0 - SYRUP_T * 0.3, wobble=0.3, squash=(1.0, 0.16 + 0.2 * grow), turn=cut)
    pf.mask(obj, lambda co: 0.0)
    obj.data.materials.append(mats["pool"])
    return obj


def _leavings(ctx, stage, well, mats, halves, oozes):
    """Syrup seeping from every cut (wider as the plate empties), a pool where each eaten half lay, seed bits."""
    rnd = kit.rng(ctx, "leave", stage)
    grow = pf.eaten(ctx, stage)
    parts = [_ooze("Ooze%s%d" % (stage, k), cx, cy, cut, r, well["top"], mats, grow)
             for k, (cx, cy, cut, r) in enumerate(oozes)]
    bits = []
    for i in pf.gone_after(ctx, stage):
        _, (mx, my) = halves[i]
        pool = pf.blob("Pool%s%d" % (stage, i), (mx, my), well["r"] * DRIP_R, SYRUP_T * 0.6, seed=i * 2.3 + 0.7,
                       z0=well["top"] - SYRUP_T * 0.2, wobble=0.5, squash=(1.0, 0.6), turn=rnd.uniform(0, math.pi))
        pf.mask(pool, lambda co: 0.6)
        pool.data.materials.append(mats["pool"])
        parts.append(pool)
        bits += [(mx + rnd.uniform(-1, 1) * well["r"] * 0.15, my + rnd.uniform(-1, 1) * well["r"] * 0.15)
                 for _ in range(BITS_PER)]
    if bits:
        c = pf.crumbs("Bits%s" % stage, bits, CRUMB, seed=len(bits), z0=well["top"])
        c.data.materials.append(mats["seeds"])
        parts.append(c)
    return pf.finish(parts, ctx.mesh_name("Leavings", stage))


def build(ctx):
    plate, well = _plated.house_plate(ctx)
    out = [plate]
    mats = _mats(ctx)
    halves, oozes = _halves(ctx, well, mats)
    out += pf.show_pieces(ctx, halves, NUDGE, NUDGE_TURN, maps=[MAP_COLOR, MAP_NORMAL],
                          uniform={MAP_ROUGHNESS: CRUST_ROUGH})
    for s in ctx.stages:
        leave = _leavings(ctx, s, well, mats, halves, oozes)
        out.append(ctx.tag(leave, ROLE_SOLID, stages=[s], maps=[MAP_COLOR], uniform={MAP_ROUGHNESS: LEAVINGS_ROUGH}))
    return out


def morsel_inside(dish):
    return _mats(dish)["syrup"]


def morsel(dish, ctx, name):
    """A wedge of hotteok (pf.morsel_piece): the glossy crust, its cut faces dark with syrup and seeds, on z 0 in its
    own frame."""
    mats = _mats(dish)
    r = pf.piece_size(ctx, ctx.values["Models"]["Plated"][dish.item["variant"]["item"]]["Kind"])[0]
    step = dish.piece("WellStep")
    well_top = step["cf"]["pos"][1] + step["size"][0] / 2
    thick = (pf.stage_top(dish, dish.stages[0]) - well_top) * THICK
    span = MORSEL_SPAN
    body, _ = pf.slab(name, r * 1.6, thick, a0=-span / 2, a1=span / 2, rings=10, wobble=WOBBLE, bump=0.002,
                      bump_freq=20.0, seed=7.0, centre=(-r * 0.75, 0.0), z0=0.0, dome=DOME, edge_pow=EDGE_ROUND)
    pf.mask(body, lambda co: max(0.0, (math.hypot(co.x + r * 0.75, co.y) / (r * 1.6) - 0.78) / 0.22))
    pf.materials_of(body, [mats["crust"], mats["syrup"]])
    pf.cup.shade(body)
    return body
