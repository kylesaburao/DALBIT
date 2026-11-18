"""The steel bottle (recipe WaterBottle, on every table): a turned stainless water bottle, brushed round its axis, a
short S shoulder, a neck under a dark steel cap and two dark grip bands. The steel hides the water, so the level shows
the way it does on a real cold steel bottle: a wet band of glossy droplets on a thin film of water, a little darker and
cooler than the dry steel, with a crisp top edge at the water line; it falls with each cup poured, the beads thinning
as the cold goes; the empty bottle keeps only a few drying beads.

Meshes: the body, the trim (cap and bands, one dark steel mesh), the water (liquid, unseen but moved by setFill), one
alpha overlay per stage. Sizes from the dump's pieces and Kit.Food.Models.WaterBottle."""
from lib.table_ctx import MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS, ROLE_LIQUID, ROLE_SOLID
from table import _bottles as bt
from table import _glass_look as look
from table import _glassware as gw

NAME = "SteelBottle"
ITEM_ID = "water_bottle"
SEGMENTS = 48  # round the axis: smooth at a bottle's size, light enough for a table of them
FILL_GAP = 0.002
CAP_GRIP = 0.3  # how far the bottle's mouth reaches up into the cap, a share of the cap's height
BAND_IN = 0.001  # studs a grip band's inside sits under the steel's surface
COLD = 1.0  # a full bottle beaded all over below the line
DROP_SIZE = 2.0  # beads on steel run large and read as droplets
# the wet band (look.condensation's arguments): a thin water film whatever the beads, so the line stays plain as they
# thin (haze, its opacity); a crisp top edge (fade, studs); darker and less saturated than the dry steel, as wet metal
# reads (tone: value, saturation); glossy, not frosted (fog_rough); no fine mist, which frosts it
WET_BAND = {"haze": 0.3, "fade": 0.004, "tone": (-0.12, -0.15), "fog_rough": 0.15, "mist": 0.0}
DETAILS = (
    ("cap and shoulder", (0.0, 0.76, 0.0), 0.3, 25, 20),
    ("the water line", (0.17, 0.4, 0.0), 0.5, 60, 5),
)


def build(ctx):
    wb = ctx.values["Models"]["WaterBottle"]
    body_p, neck_p, cap_p = ctx.piece("Body"), ctx.piece("Neck"), ctx.piece("Cap")
    bottom, top = gw.span(ctx)
    r = gw.radius(body_p)
    neck_r = gw.radius(neck_p)
    cap_h = cap_p["size"][0]
    mouth_top = gw.lo(cap_p) + cap_h * CAP_GRIP
    v = gw.bottle(r, mouth_top, gw.hi(body_p), max(gw.hi(p) for p in ctx.find("Shoulder")), neck_r, neck_r,
                  gw.lo(cap_p), neck_r, wb["Wall"], bottom - FILL_GAP)
    steel_finish = body_p["finish"]
    body = gw.assign(gw.body(ctx.mesh_name("Body"), v, SEGMENTS), look.steel(ctx, steel_finish))
    out = [ctx.tag(body, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS], uniform={MAP_METALNESS: 1.0})]
    trim_finish = cap_p["finish"]
    parts = [bt.plain_cap("Cap", gw.radius(cap_p), gw.lo(cap_p), cap_h, SEGMENTS)]
    for i, band in enumerate(ctx.find("Band")):
        parts.append(bt.ring("Band%d" % i, gw.radius(band), gw.lo(band), gw.hi(band), SEGMENTS, inner=r - BAND_IN))
    trim = gw.join(ctx.mesh_name("Trim"), [gw.assign(p, look.steel(ctx, trim_finish)) for p in parts])
    out.append(ctx.tag(trim, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS], uniform={MAP_METALNESS: 1.0}))
    drink = gw.liquid(ctx.mesh_name(gw.LIQUID_TOKEN), v, bottom, top, FILL_GAP, segments=SEGMENTS)
    drink.data.materials.append(ctx.material(ctx.liquid_piece()["finish"]))
    out.append(ctx.tag(drink, ROLE_LIQUID))
    for stage, mesh in bt.wet_stages(ctx, v, steel_finish, COLD, DROP_SIZE, SEGMENTS, see_in=False, cond=WET_BAND):
        out.append(ctx.tag(mesh, ROLE_SOLID, stages=[stage], maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS],
                           uniform={MAP_METALNESS: 0.0}, alpha=True))
    return out
