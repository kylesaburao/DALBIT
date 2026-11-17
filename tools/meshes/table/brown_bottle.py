"""The brown bottle (recipe BrownBottle): an amber long-neck bottle with a fluted gold crown cap, a brass foil round the
neck and a paper label round the front (an abstract moon-ring mark, brass printed bands and unreadable lines; no word)
that leaves the back clear, so the level shows through the glass. Stages by the shots poured: the drink falls
(setFill), the condensation follows it down and fades, and the empty bottle keeps a last band of it, dregs on the floor
and a few drops inside.

Meshes: the glass (see-through by its finish), the label, the neck foil, the cap, the drink (liquid), one alpha overlay
per stage. Sizes from the dump's pieces and Kit.Food.Models.BrownBottle."""
from lib.table_ctx import MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS, ROLE_LIQUID, ROLE_SOLID
from table import _bottles as bt
from table import _glass_look as look
from table import _glassware as gw

NAME = "BrownBottle"
ITEM_ID = "brown_bottle"
LABEL_ARC = 2.6  # radians of the body the label covers (about 150 degrees): the level shows either side
SEGMENTS = 48  # round the axis: smooth at a bottle's size, light enough for a table of them
FILL_GAP = 0.002
CAP_OVER = 0.4  # how far down the lip bead the crown's skirt reaches, a share of the bead
GLASS_ROUGH = 0.05  # polished glass, the Glass surface's (lib/materials.SURFACE)
LABEL_ROUGH = 0.55  # coated paper
METAL_ROUGH = 0.3  # the crown and the foil, plated and smooth
COLD = 0.6
DROP_SIZE = 1.4  # beads on a bottle run larger than on a small glass
HEEL = 0.06  # studs: the stippled heel ring's height
DETAILS = (
    ("crown cap and foil", (0.0, 0.93, 0.0), 0.24, 25, 20),
    ("label front", (0.16, 0.3, 0.0), 0.42, 90, 5),
    ("back: the level through the glass", (-0.16, 0.4, 0.0), 0.5, 250, 5),
)


def build(ctx):
    bb = ctx.values["Models"]["BrownBottle"]
    body_p, lip_p, cap_p, label_p = ctx.piece("Body"), ctx.piece("Lip"), ctx.piece("Cap"), ctx.piece("Label")
    necks = sorted(ctx.find("Neck"), key=gw.lo)
    bottom, top = gw.span(ctx)
    r = gw.radius(body_p)
    v = gw.bottle(r, gw.hi(lip_p), gw.hi(body_p), max(gw.hi(p) for p in ctx.find("Shoulder")), gw.radius(necks[0]),
                  gw.radius(necks[-1]), gw.lo(lip_p), gw.radius(lip_p), bb["Wall"], bottom - FILL_GAP)
    glass_finish = body_p["finish"]
    body = gw.assign(gw.body(ctx.mesh_name("Body"), v, SEGMENTS), look.bottle_glass(ctx, glass_finish, v.floor, HEEL))
    out = [ctx.tag(body, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform={MAP_ROUGHNESS: GLASS_ROUGH,
                                                                           MAP_METALNESS: 0.0}, finish=glass_finish)]
    lab = bt.front_label(ctx, ctx.mesh_name("Label"), r + bb["LabelProud"], gw.lo(label_p), gw.hi(label_p), LABEL_ARC,
                         label_p["finish"], ctx.piece("LabelName")["finish"], ctx.piece("LabelBandLow")["finish"],
                         "ring")
    out.append(ctx.tag(lab, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform={MAP_ROUGHNESS: LABEL_ROUGH,
                                                                              MAP_METALNESS: 0.0}))
    metal = {MAP_ROUGHNESS: METAL_ROUGH, MAP_METALNESS: 1.0}
    foil_p = ctx.piece("NeckFoil")
    foil_in = gw.radius(foil_p) - bb["NeckProud"] * 2
    foil = bt.ring(ctx.mesh_name("Foil"), gw.radius(foil_p), gw.lo(foil_p), gw.hi(foil_p), SEGMENTS, inner=foil_in)
    out.append(ctx.tag(gw.assign(foil, look.paint(ctx, foil_p["finish"])), ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL],
                       uniform=metal))
    crimp = ctx.find("Crimp")[0]
    cap_r = crimp["cf"]["pos"][0] + crimp["size"][0] / 2
    cap_y0 = gw.lo(lip_p) + (gw.hi(lip_p) - gw.lo(lip_p)) * (1 - CAP_OVER)
    cap = bt.crown_cap(ctx.mesh_name("Cap"), cap_r, cap_y0, gw.hi(cap_p) - cap_y0, bb["Crimps"], bb["CrimpT"] / 2,
                       bb["Crimps"] * 4)
    out.append(ctx.tag(gw.assign(cap, look.paint(ctx, cap_p["finish"])), ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL],
                       uniform=metal))
    drink = gw.liquid(ctx.mesh_name("Drink"), v, bottom, top, FILL_GAP, segments=SEGMENTS)
    drink.data.materials.append(ctx.material(ctx.liquid_piece()["finish"]))
    out.append(ctx.tag(drink, ROLE_LIQUID))
    for stage, mesh in bt.wet_stages(ctx, v, glass_finish, COLD, DROP_SIZE, SEGMENTS):
        out.append(ctx.tag(mesh, ROLE_SOLID, stages=[stage], maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS],
                           uniform={MAP_METALNESS: 0.0}, alpha=True))
    return out
