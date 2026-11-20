"""The ssam (recipe Wrap; FoodModels.lettuceLeaf with wrap): a lettuce leaf rolled round folded grilled pork belly with
ssamjang and garlic, the meat showing at the open end, one stage per bite left (Kit.Food.Eat.Bites.Wrap): each bite
takes a crescent off the open end through leaf and meat; at b0 it is gone (no mesh). Per stage two meshes, the leaf
and the filling. table/_lettuce.py builds them."""
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID

from . import _held, _lettuce

ITEM_ID = "lettuce_wrap"
NAME = "LettuceWrap"


def build(ctx):
    out = []
    for stage, share in _held.bitten_stages(ctx):
        leaf, meat = _lettuce.wrap_objects(ctx, ctx.mesh_name(stage), stage, share)
        out.append(ctx.tag(leaf, ROLE_SOLID, stages=[stage], maps=[MAP_COLOR, MAP_NORMAL],
                           uniform={MAP_ROUGHNESS: _lettuce.ROUGHNESS}))
        out.append(ctx.tag(meat, ROLE_SOLID, stages=[stage], maps=[MAP_COLOR, MAP_NORMAL],
                           uniform={MAP_ROUGHNESS: _lettuce.MEAT_ROUGHNESS}))
    return out
