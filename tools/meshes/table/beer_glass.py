"""The pint glass (recipe BeerGlass, item Beer; beer_glass_somaek is the same glass and build, only the drink's look
and its last film differ): a plain flared glass with a thick base and a rolled lip, the drink with a foam head. Stages
by fill (three sips): full, a tall head and the glass beaded with condensation; then the head thins (a lower dome, then
a patchy skin), the condensation falls with the level and fades, and each sip leaves a ring of lace inside where the
head sat; empty, the lace rings down the glass, a last film and dried foam rings on the floor.

Meshes: the glass body (see-through by its finish; the cup flair slot's vessel, own_maps on final UVs), the drink
(liquid), one Foam rider per stage with a drink (shaped to the glass at that stage's level; setFill drops it there), one
alpha overlay per stage (Wet<stage>), and the empty glass's last film of the drink (Film<token>, own_maps). Sizes from
the dump's pieces and Kit.Food.Models.BeerGlass.

Shared by upload with beer_glass_somaek (brief 72 item 20: somaek lays this glass beside a beer and a soju bottle): the
body, the drink mesh (each item's manifest gives it its own look), the foam riders and the overlays, so both items bake
the same atlas; only the film, in each item's drink colour, is an upload of each item's own (its token names it: the
drink's name is a refused upload word)."""
from lib.table_ctx import (MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS, ROLE_LIQUID, ROLE_RIDER,
                           ROLE_SOLID)
from table import _glass_look as look
from table import _glassware as gw
from table import _kit as kit

NAME = "PintGlass"
ITEM_ID = "beer_glass"
TOP_WALL = 0.75  # the lip's thickness over the wall's at the floor: the glass thins toward its rim
FILL_GAP = 0.002  # studs between the drink and the glass
WET_OFF = 0.0012  # studs an overlay stands off the glass
GLASS_ROUGH = 0.05  # polished glass, the Glass surface's (lib/materials.SURFACE)
FOAM_ROUGH = 0.7
FOAM_SINK = 0.004  # studs the head reaches down into the drink, so no seam shows at its foot
HEAD_LEFT = (1.0, 0.55)  # the head's height share at the first two stages; after that a patchy skin
SKIN = 0.008  # studs, the last skin of foam
SKIN_SIDE = 0.6  # its straight side over its height
HEAD_BUMPS = 0.12
COLD = 0.6  # condensation density on a full cold glass; it fades with the level
LEFT = 0.15  # the band of condensation left on an empty glass, a share of the drink's height
DROP_SIZE = 1.0
LACE_W = 0.016  # studs, a lace ring's height
FILM_T = 0.003
FILM = "Amber"  # the film's upload token for this item's drink
FILM_ROUGH = 0.04  # a wet film, glossier than the glass (its look, look.film)
DETAILS = (
    ("head and lip", (0.0, 0.43, 0.0), 0.24, 25, 20),
    ("lace and floor, empty", (0.0, 0.2, 0.0), 0.42, 30, 35),
)


def build(ctx, film=FILM):
    """Every mesh of the item; `film` names its last film's upload (beer_glass_somaek passes its own)."""
    bg = ctx.values["Models"]["BeerGlass"]
    r_top = bg["R"] + bg["LipR"]  # the rim's outside, as the parts lip ring reaches
    v = gw.tumbler(r_top * bg["Taper"][0], r_top, bg["H"], bg["Wall"], bg["Wall"] * TOP_WALL, bg["BaseT"] - FILL_GAP)
    glass_finish = ctx.piece("Body")["finish"]
    foam_finish = ctx.piece("Foam")["finish"]
    surf = {MAP_ROUGHNESS: GLASS_ROUGH, MAP_METALNESS: 0.0}
    body = gw.assign(gw.final_uvs(gw.body(ctx.mesh_name("Body"), v)), look.glass(ctx, glass_finish, v.floor))
    out = [ctx.tag(body, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform=surf, finish=glass_finish, own_maps=True,
                   vessel=True)]

    bottom, top = gw.span(ctx)
    drink_rgb = ctx.liquid_piece()["resolved"]["rgb"]
    drink = gw.liquid(ctx.mesh_name("Drink"), v, bottom, top, FILL_GAP)
    drink.data.materials.append(ctx.material(ctx.liquid_piece()["finish"]))
    out.append(ctx.tag(drink, ROLE_LIQUID))

    head_h = bg["HeadH"] + bg["CrownH"]
    stages = gw.levels(ctx)
    tops = []  # where each stage's head reached: the lace rings the later stages show
    foam_surf = {MAP_ROUGHNESS: FOAM_ROUGH, MAP_METALNESS: 0.0}
    for i, (stage, value, level) in enumerate(stages):
        if value <= 0:
            continue
        r = kit.radius_at(v.inner, level) - FILL_GAP
        if i < len(HEAD_LEFT):
            hh = head_h * HEAD_LEFT[i]
            f = gw.head(ctx.mesh_name("Foam", stage), r, top - FOAM_SINK, hh + FOAM_SINK, bg["HeadH"] * HEAD_LEFT[i],
                        i + 1, HEAD_BUMPS)
            f.data.materials.append(look.foam(ctx, foam_finish))
            out.append(ctx.tag(f, ROLE_RIDER, stages=[stage], part="Foam", maps=[MAP_COLOR, MAP_NORMAL],
                               uniform=foam_surf))
        else:
            hh = SKIN
            f = gw.head(ctx.mesh_name("Foam", stage), r, top - FOAM_SINK, hh + FOAM_SINK, hh * SKIN_SIDE, i + 1, 0.0)
            f.data.materials.append(look.foam(ctx, foam_finish, patchy=True))
            out.append(ctx.tag(f, ROLE_RIDER, stages=[stage], part="Foam", maps=[MAP_COLOR, MAP_NORMAL],
                               uniform=foam_surf, alpha=True))
        tops.append(level + hh)

    wet = {MAP_METALNESS: 0.0}
    heel = v.outer[0][1]
    first = stages[0][1]
    for i, (stage, value, level) in enumerate(stages):
        parts = []
        share = value / first
        if value > 0:
            cond_top = tops[i]
            cond = gw.shell("Cond", v.outer, heel, cond_top, WET_OFF)
            parts.append(gw.assign(cond, look.condensation(ctx, glass_finish, cond_top, COLD * share, DROP_SIZE,
                                                           seed=i + 1)))
        else:
            low = bottom + (top - bottom) * LEFT
            cond = gw.shell("Cond", v.outer, heel, low, WET_OFF)
            parts.append(gw.assign(cond, look.condensation(ctx, glass_finish, low, COLD * LEFT, DROP_SIZE, seed=9)))
        rings = tops[:i]
        if rings:
            lace_lo = tops[i] if value > 0 else v.floor + FILM_T
            lace = gw.shell("Lace", v.inner, lace_lo, max(rings) + LACE_W, -WET_OFF, facing="both")
            parts.append(gw.assign(lace, look.lacing(ctx, foam_finish, rings, LACE_W)))
        if value <= 0:
            r_floor = kit.radius_at(v.inner, v.floor + FILL_GAP) - FILL_GAP
            last = gw.disc(ctx.mesh_name("Film", film), r_floor, v.floor + FILL_GAP / 2, FILM_T)
            gw.assign(gw.final_uvs(last), look.film(ctx, drink_rgb))
            out.append(ctx.tag(last, ROLE_SOLID, stages=[stage], maps=[MAP_COLOR],
                               uniform={MAP_ROUGHNESS: FILM_ROUGH, MAP_METALNESS: 0.0}, alpha=True, own_maps=True))
            ring = gw.disc("Rings", r_floor, v.floor + FILL_GAP / 2 + FILM_T, FILM_T / 3)
            parts.append(gw.assign(ring, look.floor_rings(ctx, foam_finish, r_floor)))
        detail = gw.join(ctx.mesh_name("Wet", stage), parts)
        out.append(ctx.tag(detail, ROLE_SOLID, stages=[stage], maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS], uniform=wet,
                           alpha=True))
    return out
