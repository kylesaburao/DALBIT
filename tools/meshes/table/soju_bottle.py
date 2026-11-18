"""The green bottle (recipe SojuBottle): a Korean green glass bottle, a straight body, an S shoulder and a long neck,
a knurled green twist cap, and a paper label round the front (an abstract crescent mark, printed bands and unreadable
lines; no word) that leaves the back clear, so the level shows through the glass. Stages by the shots poured: the drink
falls (setFill), the condensation follows it down and fades, and the empty bottle keeps a last band of it, dregs on
the floor and a few drops inside.

Meshes: the glass (see-through by its finish), the label, the cap, the drink (liquid), one alpha overlay per stage.
Sizes from the dump's pieces and Kit.Food.Models.Soju."""
from lib.table_ctx import MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS, ROLE_LIQUID, ROLE_SOLID
from table import _bottles as bt
from table import _glass_look as look
from table import _glassware as gw

NAME = "GreenBottle"
ITEM_ID = "soju_bottle"
LABEL_ARC = 2.6  # radians of the body the label covers (about 150 degrees): the level shows either side
KNURLS = 24  # a twist cap's fine knurling (the parts' CapRibs stand in for it)
KNURL_DEPTH = 0.0025  # studs
SEGMENTS = 48  # round the axis: smooth at a bottle's size, light enough for a table of them
CAP_SEGMENTS = KNURLS * 4  # a multiple of 4 x the knurls, so each rib is crisp
FILL_GAP = 0.002
GLASS_ROUGH = 0.05  # polished glass, the Glass surface's (lib/materials.SURFACE)
LABEL_ROUGH = 0.55  # coated paper
CAP_ROUGH = 0.35  # painted metal
COLD = 0.6
DROP_SIZE = 1.4  # beads on a bottle run larger than on a small glass
HEEL = 0.06  # studs: the stippled heel ring's height
DETAILS = (
    ("cap and neck", (0.0, 0.86, 0.0), 0.2, 25, 15),
    ("label front", (0.15, 0.32, 0.0), 0.4, 90, 5),
    ("back: the level through the glass", (-0.15, 0.4, 0.0), 0.45, 250, 5),
)


def build(ctx):
    sj = ctx.values["Models"]["Soju"]
    body_p, lip_p, cap_p, label_p = ctx.piece("Body"), ctx.piece("Lip"), ctx.piece("Cap"), ctx.piece("Label")
    shoulders = ctx.find("Shoulder")
    necks = sorted(ctx.find("Neck"), key=gw.lo)
    bottom, top = gw.span(ctx)
    r = gw.radius(body_p)
    v = gw.bottle(r, gw.hi(lip_p), gw.hi(body_p), max(gw.hi(p) for p in shoulders), gw.radius(necks[0]),
                  gw.radius(necks[-1]), gw.lo(lip_p), gw.radius(lip_p), sj["Wall"], bottom - FILL_GAP)
    glass_finish = body_p["finish"]
    body = gw.assign(gw.body(ctx.mesh_name("Body"), v, SEGMENTS),
                     look.bottle_glass(ctx, glass_finish, v.floor, HEEL))
    out = [ctx.tag(body, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform={MAP_ROUGHNESS: GLASS_ROUGH,
                                                                           MAP_METALNESS: 0.0}, finish=glass_finish)]
    lab = bt.front_label(ctx, ctx.mesh_name("Label"), r + sj["LabelProud"], gw.lo(label_p), gw.hi(label_p), LABEL_ARC,
                         label_p["finish"], ctx.piece("LabelName")["finish"], ctx.piece("LabelBandLow")["finish"],
                         "crescent")
    out.append(ctx.tag(lab, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform={MAP_ROUGHNESS: LABEL_ROUGH,
                                                                              MAP_METALNESS: 0.0}))
    rib = ctx.find("CapRib")[0]
    cap_r = rib["cf"]["pos"][0] + rib["size"][0] / 2
    cap = bt.screw_cap(ctx.mesh_name("Cap"), cap_r, gw.lo(cap_p), cap_p["size"][0], KNURLS, KNURL_DEPTH, CAP_SEGMENTS)
    gw.assign(cap, look.paint(ctx, cap_p["finish"]))
    out.append(ctx.tag(cap, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform={MAP_ROUGHNESS: CAP_ROUGH,
                                                                              MAP_METALNESS: 0.0}))
    drink = gw.liquid(ctx.mesh_name("Drink"), v, bottom, top, FILL_GAP, segments=SEGMENTS)
    drink.data.materials.append(ctx.material(ctx.liquid_piece()["finish"]))
    out.append(ctx.tag(drink, ROLE_LIQUID))
    for stage, mesh in bt.wet_stages(ctx, v, glass_finish, COLD, DROP_SIZE, SEGMENTS):
        out.append(ctx.tag(mesh, ROLE_SOLID, stages=[stage], maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS],
                           uniform={MAP_METALNESS: 0.0}, alpha=True))
    return out
