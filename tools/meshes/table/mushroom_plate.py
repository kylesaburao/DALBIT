"""The king oyster mushroom plate (recipe MushroomPlate; FoodSides.mushroomPlate): the grey stone slab (table/_stone.py)
with Kit.Food.Models.Mushroom.Count raw slices, each in its nested model Piece<i> as FoodRecipes.trimTo takes them, one
stage per slice left (n6 .. n0). Two slice uploads alternate so the row doesn't read as one slice repeated: the held
slice's own (KingOysterSlice) and a second cut (KingOysterSliceAlt), each with its own texture set. Where a slice has
gone to the grill it leaves a damp print on the stone, so every stage reads; at n0 the plate is the stone, the six
prints and a couple of torn shreds of mushroom."""
import numpy as np

from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID, roblox_matrix

from . import _held, _mushroom, _stone

ITEM_ID = "mushroom_plate"
NAME = "MushroomStonePlate"
SLICES = ("KingOysterSlice", "KingOysterSliceAlt")  # variant 0 is mushroom_slice's whole slice upload
PIECE = "Piece"
STONE_PARTS = ("Slab", "Inset")
MAPS = [MAP_COLOR, MAP_NORMAL]
SHREDS = ((0.17, 0.0, 0.02), (-0.2, 0.0, -0.13))  # studs off the plate's middle (Roblox x, -, z): where torn bits lie
SHRED_SIZE = (0.03, 0.009)  # studs, a shred's length and width
SHRED_T = 0.004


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


def build(ctx):
    first = ctx.stages[0]
    stone = [ctx.piece(n, first) for n in STONE_PARTS]
    slab = _stone.stone_plate(ctx, ctx.mesh_name("Slab"), stone)
    out = [ctx.tag(slab, ROLE_SOLID, maps=_stone.MAPS, uniform={MAP_ROUGHNESS: _stone.ROUGHNESS}, own_maps=True)]
    models = ctx.models()
    present = _present(ctx)
    names = sorted(present, key=lambda k: int(k[len(PIECE):]))
    made = {}
    for i, model in enumerate(names):
        variant = i % len(SLICES)
        pivot = models[model]["pos"]
        if variant not in made:
            obj = _mushroom.slice_object(ctx, SLICES[variant], present[model][0], variant=variant, path=[model])
            _mushroom.place(obj, pivot)
            ctx.tag(obj, ROLE_SOLID, stages=present[model], model=model, maps=MAPS,
                    uniform={MAP_ROUGHNESS: _mushroom.ROUGHNESS}, own_maps=True)
            made[variant] = (obj, pivot)
            out.append(obj)
        else:
            obj, at = made[variant]
            ctx.copy(obj, roblox_matrix(offset=[b - a for a, b in zip(at, pivot)]), stages=present[model], model=model)
    # the damp prints: one upload placed at each slice's spot for the stages its slice is gone
    top = max(p["cf"]["pos"][1] + p["size"][1] / 2 for p in stone)
    damp = None
    for model in names:
        gone = [s for s in ctx.stages if s not in present[model]]
        pivot = models[model]["pos"]
        if damp is None:
            damp = _mushroom.damp_object(ctx, ctx.mesh_name("Damp"), first, stone[0]["resolved"]["rgb"], path=[model])
            _mushroom.place(damp, (pivot[0], top, pivot[2]))
            ctx.tag(damp, ROLE_SOLID, stages=gone, maps=[MAP_COLOR], uniform={MAP_ROUGHNESS: 0.2}, alpha=True)
            damp_at = pivot
            out.append(damp)
        else:
            ctx.copy(damp, roblox_matrix(offset=[pivot[0] - damp_at[0], 0, pivot[2] - damp_at[2]]), stages=gone)
    last = ctx.stages[-1]
    shred = _shred(ctx, ctx.mesh_name("Shred"))
    _mushroom.place(shred, (SHREDS[0][0], top, SHREDS[0][2]))
    ctx.tag(shred, ROLE_SOLID, stages=[last], maps=[MAP_COLOR], uniform={MAP_ROUGHNESS: _mushroom.ROUGHNESS})
    for off in SHREDS[1:]:
        ctx.copy(shred, roblox_matrix(offset=[off[0] - SHREDS[0][0], 0, off[2] - SHREDS[0][2]], yaw_deg=70,
                                      about=(SHREDS[0][0], top, SHREDS[0][2])), stages=[last])
    out.append(shred)
    return out
