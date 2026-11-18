"""The lettuce leaf off the basket (recipe Leaf; FoodModels.lettuceLeaf): flat green-leaf lettuce, one mesh per bite
stage, each later stage bitten (n - k) / n from its tip; at b0 it is gone (no mesh). table/_lettuce.py builds it."""
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID

from . import _held, _lettuce

ITEM_ID = "lettuce_leaf"
NAME = "LettuceLeaf"


def build(ctx):
    out = []
    for stage, share in _held.bitten_stages(ctx):
        obj = _lettuce.leaf_object(ctx, ctx.mesh_name(stage), stage, share)
        out.append(ctx.tag(obj, ROLE_SOLID, stages=[stage], maps=[MAP_COLOR, MAP_NORMAL],
                           uniform={MAP_ROUGHNESS: _lettuce.ROUGHNESS}))
    return out
