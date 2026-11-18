"""The held king oyster slice (recipe Side, grill class Mushroom; FoodModels.mushroom): one slice per bite stage. The
whole slice is the mushroom plate's own slice upload (KingOysterSlice, its own texture set, the same mesh and UVs in
both items); each bitten stage is the slice with (n - k) / n of it bitten from the stem end, in the item atlas. At b0
the slice is gone (no mesh)."""
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID

from . import _held, _mushroom

ITEM_ID = "mushroom_slice"
NAME = "KingOyster"
SLICE = "KingOysterSlice"  # the whole slice's upload, shared with mushroom_plate
MAPS = [MAP_COLOR, MAP_NORMAL]


def build(ctx):
    out = []
    for stage, share in _held.bitten_stages(ctx):
        if share == 0:
            obj = _mushroom.slice_object(ctx, SLICE, stage)
            out.append(ctx.tag(obj, ROLE_SOLID, stages=[stage], maps=MAPS,
                               uniform={MAP_ROUGHNESS: _mushroom.ROUGHNESS}, own_maps=True))
        else:
            obj = _mushroom.slice_object(ctx, ctx.mesh_name("Slice", stage), stage, share=share)
            out.append(ctx.tag(obj, ROLE_SOLID, stages=[stage], maps=MAPS,
                               uniform={MAP_ROUGHNESS: _mushroom.ROUGHNESS}))
    return out
