"""The empty setting's glass tumbler (Props.tumbler: kitchens, bars, shelves and tables before anyone sits): a plain
clear tumbler, slightly flared, with a thick base and a rolled lip. One stage; one mesh, see-through by its finish.
Sizes from the dump's Tumbler piece."""
from lib.table_ctx import MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from table import _glass_look as look
from table import _glassware as gw

NAME = "GlassTumbler"
ITEM_ID = "prop_tumbler"
TAPER = 0.9  # the foot's outside radius over the rim's
WALL = 0.05  # the wall at the lip, a share of the rim radius (a sturdy everyday tumbler)
BASE_WALL = 1.4  # the wall at the floor over the wall at the lip
BASE = 0.12  # the base's thickness, a share of the height
GLASS_ROUGH = 0.05  # polished glass, the Glass surface's (lib/materials.SURFACE)
SEGMENTS = 48  # round the axis: smooth at this size, light enough for a shelf of them
DETAILS = (("lip and base", (0.0, 0.2, 0.0), 0.45, 30, 25),)


def build(ctx):
    p = ctx.piece("Tumbler")
    r, h = gw.radius(p), gw.hi(p)
    wall = r * WALL
    v = gw.tumbler(r * TAPER, r, h, wall * BASE_WALL, wall, h * BASE)
    body = gw.assign(gw.body(ctx.mesh_name("Body"), v, SEGMENTS), look.glass(ctx, p["finish"], v.floor))
    return [ctx.tag(body, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL],
                    uniform={MAP_ROUGHNESS: GLASS_ROUGH, MAP_METALNESS: 0.0}, finish=p["finish"])]
