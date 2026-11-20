"""The shot glass (recipe SojuGlass; also the water cup, the same glass holding water): a small clear Korean shot glass
narrowing to its foot, with a thick base and a rolled lip. Stages by fill: full, the glass beaded with condensation up
to the drink; empty, a last film on the floor, a few drops clinging inside and the condensation mostly gone.

Meshes: the glass body (see-through by its finish; the cup flair slot's vessel, the mesh a worn Cup flair replaces,
own_maps on final UVs), the drink (liquid; setFill moves it), and one alpha overlay per
stage (WetLevel<n>). Sizes from the dump's pieces and Kit.Food.Models.Shot."""
from lib.table_ctx import MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS, ROLE_LIQUID, ROLE_SOLID
from table import _glass_look as look
from table import _glassware as gw
from table import _kit as kit

NAME = "ShotGlass"
ITEM_ID = "soju_glass"
TAPER = 0.82  # the foot's outside radius over the rim's: a Korean shot glass narrows to its foot
BASE_WALL = 1.5  # the wall's thickness at the floor over its thickness at the lip
FILL_GAP = 0.002  # studs between the drink and the glass
WET_OFF = 0.0012  # studs an overlay stands off the glass
LIFT = (0.12, -0.25)  # the clear shot glass reads whiter than the house glass finish (value, saturation)
COLD = 0.55  # condensation density on a full cold glass
LEFT = 0.18  # what is left of it once the glass is drunk
DROP_SIZE = 0.6  # bead size on this small glass, over the house size
FILM_T = 0.003  # studs, the last film's depth at its centre
CLING = (0.12, 0.6)  # drops left clinging inside: their density, and how far up the drink's height they reach
SEGMENTS = 48  # round the axis: enough for a glass this small, light enough for a table of them
DETAILS = (
    ("lip and condensation", (0.0, 0.11, 0.0), 0.11, 25, 10),
    ("the floor, empty", (0.0, 0.05, 0.0), 0.16, 30, 55),
)


def build(ctx):
    shot = ctx.values["Models"]["Shot"]
    body_piece = ctx.piece("Body")
    r_top = shot["R"] * (1 + shot["FootR"])
    h = shot["H"]
    bottom, top = gw.span(ctx)
    v = gw.tumbler(r_top * TAPER, r_top, h, shot["Wall"] * BASE_WALL, shot["Wall"], bottom - FILL_GAP)
    glass_finish = body_piece["finish"]
    surf = {MAP_ROUGHNESS: look.GLASS_ROUGH, MAP_METALNESS: 0.0}
    body = gw.final_uvs(gw.body(ctx.mesh_name("Body"), v, SEGMENTS))
    gw.assign(body, look.glass(ctx, glass_finish, v.floor, lift=LIFT))
    out = [ctx.tag(body, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform=surf, finish=glass_finish, own_maps=True,
                   vessel=True)]

    drink_rgb = ctx.liquid_piece()["resolved"]["rgb"]
    drink = gw.liquid(ctx.mesh_name(gw.LIQUID_TOKEN), v, bottom, top, FILL_GAP, segments=SEGMENTS)
    drink.data.materials.append(ctx.material(ctx.liquid_piece()["finish"]))
    out.append(ctx.tag(drink, ROLE_LIQUID))

    wet = {MAP_METALNESS: 0.0}
    heel = v.outer[0][1]
    for stage, value, level in gw.levels(ctx):
        parts = []
        if value > 0:
            cond = gw.shell("Cond", v.outer, heel, level + FILL_GAP, WET_OFF, segments=SEGMENTS)
            parts.append(gw.assign(cond, look.condensation(ctx, glass_finish, level, COLD * value, DROP_SIZE)))
        else:
            low = bottom + (top - bottom) * LEFT
            cond = gw.shell("Cond", v.outer, heel, low, WET_OFF, segments=SEGMENTS)
            parts.append(gw.assign(cond, look.condensation(ctx, glass_finish, low, LEFT, DROP_SIZE, seed=2)))
            r_floor = kit.radius_at(v.inner, v.floor + FILL_GAP) - FILL_GAP
            film = gw.disc("Film", r_floor, v.floor + FILL_GAP / 2, FILM_T, SEGMENTS)
            parts.append(gw.assign(film, look.film(ctx, drink_rgb)))
            cling_top = bottom + (top - bottom) * CLING[1]
            cling = gw.shell("Cling", v.inner, v.floor + FILM_T, cling_top, -WET_OFF, segments=SEGMENTS,
                             facing="both")
            parts.append(gw.assign(cling, look.droplets(ctx, drink_rgb, cling_top, CLING[0], DROP_SIZE)))
        detail = gw.join(ctx.mesh_name("Wet", gw.level(stage)), parts)
        out.append(ctx.tag(detail, ROLE_SOLID, stages=[stage], maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS], uniform=wet,
                           alpha=True))
    return out
