"""The king oyster mushroom plate (recipe MushroomPlate; FoodSides.mushroomPlate): the grey stone slab (table/_stone.py)
with Kit.Food.Models.Mushroom.Count raw slices, each in its nested model Piece<i> as FoodRecipes.trimTo takes them, one
stage per slice left (n6 .. n0). Three cuts take turns so the plate doesn't read as one slice repeated: the held
slice's own (KingOysterSlice) and two more, a little longer or shorter and thinner or thicker (KingOysterSliceAlt,
KingOysterSliceAlt2), each with its own texture set; each slice lies turned and shifted a little off the grid, as laid
by hand. Where a slice has gone to the grill it leaves a damp print on the stone, so every stage reads; at n0 the plate
is the stone, the six prints, a thin sheen of the mushrooms' oil and moisture with a few flecks of flesh, and a couple
of torn shreds."""
import numpy as np

from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID, roblox_matrix

from . import _held, _mushroom, _stone

ITEM_ID = "mushroom_plate"
NAME = "MushroomStonePlate"
SLICES = ("KingOysterSlice", "KingOysterSliceAlt", "KingOysterSliceAlt2")  # variant 0 is mushroom_slice's whole slice
STRETCH = ((1.0, 1.0), (0.95, 1.07), (1.04, 0.92))  # each cut's (length, thickness) over the dump's slice (variant 0
# stays the held slice's own)
LAY_YAW = 5.0  # degrees a slice lies turned off the grid, at most
LAY_SHIFT = 0.008  # studs a slice lies off its spot, at most
LAY_SEED = 23
PIECE = "Piece"
STONE_PARTS = ("Slab", "Inset")
MAPS = [MAP_COLOR, MAP_NORMAL]
SHREDS = ((0.17, 0.0, 0.02), (-0.2, 0.0, -0.13))  # studs off the plate's middle (Roblox x, -, z): where torn bits lie
SHRED_SIZE = (0.03, 0.009)  # studs, a shred's length and width
SHRED_T = 0.004
SHEEN_SHARE = 0.9  # the sheen's reach over the inset's top, each way
SHEEN_LIFT = 1.5  # the sheen's film above the stone, in damp-film thicknesses (it lies over the prints)
SHEEN_SPACING = 0.04  # studs, its sheet's point spacing
SHEEN_RGB = (70, 62, 48)  # 0-255: oil and mushroom water darkening the grey stone, a little warm
SHEEN_ALPHA = 0.42  # its opacity where it pools
SHEEN_ROUGHNESS = 0.12  # a wet film
FLECK_SHARE = 0.06  # the share of the film that is flecks of flesh
FLECK_FREQ = 260.0  # per stud: the flecks' size
SHEEN_PX = 512


def _present(ctx):
    """{piece model name: [stages it is on the plate]} from the dump's nested paths."""
    out = {}
    for s in ctx.stages:
        for p in ctx.pieces(s):
            if p.get("path"):
                out.setdefault(p["path"][0], set()).add(s)
    return {k: [s for s in ctx.stages if s in v] for k, v in out.items()}


def _shred(ctx, name):
    noise = _held.Noise(91)
    n = 14
    loop = []
    for i in range(n):
        a = 2 * np.pi * i / n
        r = 1 + 0.35 * float(noise.signed(np.cos(a) * 2, np.sin(a) * 2))
        loop.append((np.cos(a) * SHRED_SIZE[0] / 2 * r, np.sin(a) * SHRED_SIZE[1] / 2 * r))
    sh = _held.Sheet(np.array(loop), (), SHRED_SIZE[1] / 4)
    me = _held.sheet_mesh(name, sh, lambda x, y: SHRED_T / 2 + 0.0015 * noise.signed(x * 90, y * 90),
                          lambda x, y, e: SHRED_T * (0.4 + 0.6 * np.clip(e / 0.002, 0, 1)))
    mat = _held.flat_material(name + "Flesh", *_mushroom.INSIDE, 300.0, _mushroom.ROUGHNESS, 0.0004)
    return _held.to_object(me, [mat, mat])


def _sheen(ctx, name, inset):
    """The film the slices leave on the inset: blotches of oil and moisture and a few flecks of flesh (alpha), plan
    centred on the inset."""
    hx, hy = inset["size"][0] / 2 * SHEEN_SHARE, inset["size"][2] / 2 * SHEEN_SHARE
    loop = np.array([(-hx, -hy), (hx, -hy), (hx, hy), (-hx, hy)])
    sh = _held.Sheet(loop, (), SHEEN_SPACING)
    noise = _held.Noise(53)
    wet = _held.srgb(SHEEN_RGB)
    fleck_rgb = _held.srgb(_mushroom.INSIDE[0])
    edge = _held.EdgeField(sh.outline)

    def fn(x, y, side):
        pool = _held.smooth01(0.52, 0.68, noise.fbm(x * 5, y * 9, 4)) * (0.6 + 0.4 * noise(x * 40, y * 40))
        fleck = (noise(x * FLECK_FREQ, y * FLECK_FREQ) > 1 - FLECK_SHARE) * _held.smooth01(0.3, 0.6, pool + 0.3)
        rgb = _held.mix(np.repeat(wet[None, :], len(x), axis=0), np.repeat(fleck_rgb[None, :], len(x), axis=0), fleck)
        a = np.maximum(pool * SHEEN_ALPHA, fleck * 0.9) * _held.smooth01(0.0, 0.03, edge(x, y))
        return rgb, np.zeros_like(x), a

    box = (tuple(sh.lo), tuple(sh.hi))
    t = _mushroom.DAMP_T
    me = _held.sheet_mesh(name, sh, lambda x, y: np.full_like(x, t * SHEEN_LIFT), lambda x, y, e: np.full_like(x, t),
                          box=box)
    mat = _held.paint_material(name + "Film", fn, box, SHEEN_PX, 0.0, SHEEN_ROUGHNESS, alpha=True)
    return _held.to_object(me, [mat, mat])


def _lay(names):
    """{piece model: (yaw degrees, Roblox x shift, Roblox z shift)}: each slice as laid by hand. The first lies
    unturned: it is the held slice's own upload, and the export bakes a placed mesh's turn into its vertices."""
    rng = np.random.default_rng(LAY_SEED)
    out = {m: (float(rng.uniform(-LAY_YAW, LAY_YAW)), float(rng.uniform(-LAY_SHIFT, LAY_SHIFT)),
               float(rng.uniform(-LAY_SHIFT, LAY_SHIFT))) for m in names}
    out[names[0]] = (0.0,) + out[names[0]][1:]
    return out


def build(ctx):
    first = ctx.stages[0]
    stone = [ctx.piece(n, first) for n in STONE_PARTS]
    slab = _stone.stone_plate(ctx, ctx.mesh_name("Slab"), stone)
    out = [ctx.tag(slab, ROLE_SOLID, maps=_stone.MAPS, uniform={MAP_ROUGHNESS: _stone.ROUGHNESS}, own_maps=True)]
    models = ctx.models()
    present = _present(ctx)
    names = sorted(present, key=lambda k: int(k[len(PIECE):]))
    lay = _lay(names)
    spot = {m: (models[m]["pos"][0] + lay[m][1], models[m]["pos"][1], models[m]["pos"][2] + lay[m][2]) for m in names}
    cols = ctx.values["Models"]["Mushroom"]["Cols"]
    made = {}
    for i, model in enumerate(names):
        variant = (i + i // cols) % len(SLICES)  # each row starts one cut on, so no column repeats a cut
        pivot, yaw = spot[model], lay[model][0]
        if variant not in made:
            obj = _mushroom.slice_object(ctx, SLICES[variant], present[model][0], variant=variant, path=[model],
                                         stretch=STRETCH[variant])
            _mushroom.place(obj, pivot, yaw)
            ctx.tag(obj, ROLE_SOLID, stages=present[model], model=model, maps=MAPS,
                    uniform={MAP_ROUGHNESS: _mushroom.ROUGHNESS}, own_maps=True)
            made[variant] = (obj, pivot, yaw)
            out.append(obj)
        else:
            obj, at, at_yaw = made[variant]
            ctx.copy(obj, roblox_matrix(offset=[b - a for a, b in zip(at, pivot)], yaw_deg=yaw - at_yaw, about=at),
                     stages=present[model], model=model)
    # the damp prints: one upload placed at each slice's spot for the stages its slice is gone
    top = max(p["cf"]["pos"][1] + p["size"][1] / 2 for p in stone)
    damp = None
    for model in names:
        gone = [s for s in ctx.stages if s not in present[model]]
        pivot, yaw = spot[model], lay[model][0]
        if damp is None:
            damp = _mushroom.damp_object(ctx, ctx.mesh_name("Damp"), first, stone[0]["resolved"]["rgb"], path=[model])
            _mushroom.place(damp, (pivot[0], top, pivot[2]), yaw)
            ctx.tag(damp, ROLE_SOLID, stages=gone, maps=[MAP_COLOR], uniform={MAP_ROUGHNESS: 0.2}, alpha=True)
            damp_at, damp_yaw = (pivot[0], top, pivot[2]), yaw
            out.append(damp)
        else:
            ctx.copy(damp, roblox_matrix(offset=[pivot[0] - damp_at[0], 0, pivot[2] - damp_at[2]],
                                         yaw_deg=yaw - damp_yaw, about=damp_at), stages=gone)
    last = ctx.stages[-1]
    inset = stone[STONE_PARTS.index("Inset")]
    sheen = _sheen(ctx, ctx.mesh_name("Sheen"), inset)
    _mushroom.place(sheen, (inset["cf"]["pos"][0], top, inset["cf"]["pos"][2]))
    ctx.tag(sheen, ROLE_SOLID, stages=[last], maps=[MAP_COLOR], uniform={MAP_ROUGHNESS: SHEEN_ROUGHNESS}, alpha=True)
    out.append(sheen)
    shred = _shred(ctx, ctx.mesh_name("Shred"))
    _mushroom.place(shred, (SHREDS[0][0], top, SHREDS[0][2]))
    ctx.tag(shred, ROLE_SOLID, stages=[last], maps=[MAP_COLOR], uniform={MAP_ROUGHNESS: _mushroom.ROUGHNESS})
    for off in SHREDS[1:]:
        ctx.copy(shred, roblox_matrix(offset=[off[0] - SHREDS[0][0], 0, off[2] - SHREDS[0][2]], yaw_deg=70,
                                      about=(SHREDS[0][0], top, SHREDS[0][2])), stages=[last])
    out.append(shred)
    return out
