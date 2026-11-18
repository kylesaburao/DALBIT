"""The pint glass (recipe BeerGlass, item Beer; beer_glass_somaek is the same glass and build, only the drink's look
and its last film differ): a plain flared glass with a thick base and a rolled lip, the drink with a foam head. Stages
by fill (three sips): full, a tall head and the glass beaded with condensation; then the head thins (a lower dome, then
a patchy skin), the condensation falls with the level and fades, and each sip leaves a ring of lace inside where the
head sat; empty, the lace rings down the glass, a last film and dried foam rings on the floor.

Meshes: the glass body (see-through by its finish; own_maps on final UVs, one upload for both items; not a flair slot's
vessel), the drink (liquid), one Foam rider per stage with a drink (shaped to the glass at that stage's level; setFill
drops it there), one alpha overlay per stage (WetLevel<n>), and the empty glass's last film of the drink (Film<token>,
own_maps). The lace is a ring at each stage's head and fainter ones between where smaller sips paused, unevenly spaced
with trails of their own lengths (lace_rings). Sizes from the dump's pieces and Kit.Food.Models.BeerGlass.

Shared by upload with beer_glass_somaek (brief 72 item 20: somaek lays this glass beside a beer and a soju bottle): the
body, the drink mesh (each item's manifest gives it its own look), the foam riders and the overlays, so both items bake
the same atlas; only the film, in each item's drink colour, is an upload of each item's own (its token names it: the
drink's name is a refused upload word)."""
import random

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
FILM_OPACITY = 0.3  # the last film: thin, mostly see-through
FILM_LIFT = (0.3, -0.35)  # its colour's value and saturation over the drink's: a thin film of amber reads pale gold
LACE_JITTER = 0.5  # a head's ring sits up to this many LACE_W above or below its stage's head top
LACE_BETWEEN = (1, 2)  # the fainter rings between two heads (where smaller sips paused), at random in this range
LACE_AT = (0.25, 0.75)  # where each falls between them, a share of the gap
LACE_SHARE = (0.45, 0.8)  # a fainter ring's height over a head's ring
LACE_DRIP = ((2.5, 6.0), (1.0, 3.0))  # trail lengths in LACE_W: a head's ring, a fainter one
LACE_FLOOR = 0.1  # the lowest ring the last sip leaves, a share of the drink's height over its bottom
DETAILS = (
    ("head and lip", (0.0, 0.43, 0.0), 0.24, 25, 20),
    ("lace and floor, empty", (0.0, 0.2, 0.0), 0.42, 30, 35),
)


def lace_rings(tops, low):
    """[(height, share, drip)] for lacing(): every ring the glass collects as it is drunk, highest first: one near each
    stage's head top (tops) and fainter ones between, down to `low` under the last head. Seeded by NAME, never the
    item, so beer_glass_somaek lays the same rings (its Wet meshes are the same uploads)."""
    rnd = random.Random(NAME + "Lace")
    edges = list(tops) + [low]
    out = []
    for k, y in enumerate(tops):
        out.append((y + rnd.uniform(-LACE_JITTER, LACE_JITTER) * LACE_W, 1.0, rnd.uniform(*LACE_DRIP[0])))
        below = edges[k + 1]
        for _ in range(rnd.randint(*LACE_BETWEEN)):
            out.append((below + (y - below) * rnd.uniform(*LACE_AT), rnd.uniform(*LACE_SHARE),
                        rnd.uniform(*LACE_DRIP[1])))
    return sorted(out, reverse=True)


def build(ctx, film=FILM):
    """Every mesh of the item; `film` names its last film's upload (beer_glass_somaek passes its own)."""
    bg = ctx.values["Models"]["BeerGlass"]
    r_top = bg["R"] + bg["LipR"]  # the rim's outside, as the parts lip ring reaches
    v = gw.tumbler(r_top * bg["Taper"][0], r_top, bg["H"], bg["Wall"], bg["Wall"] * TOP_WALL, bg["BaseT"] - FILL_GAP)
    glass_finish = ctx.piece("Body")["finish"]
    foam_finish = ctx.piece("Foam")["finish"]
    surf = {MAP_ROUGHNESS: look.GLASS_ROUGH, MAP_METALNESS: 0.0}
    body = gw.assign(gw.final_uvs(gw.body(ctx.mesh_name("Body"), v)), look.glass(ctx, glass_finish, v.floor))
    out = [ctx.tag(body, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL], uniform=surf, finish=glass_finish, own_maps=True)]

    bottom, top = gw.span(ctx)
    drink_rgb = ctx.liquid_piece()["resolved"]["rgb"]
    drink = gw.liquid(ctx.mesh_name(gw.LIQUID_TOKEN), v, bottom, top, FILL_GAP)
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
            f = gw.head(ctx.mesh_name("Foam", gw.level(stage)), r, top - FOAM_SINK, hh + FOAM_SINK,
                        bg["HeadH"] * HEAD_LEFT[i], i + 1, HEAD_BUMPS)
            f.data.materials.append(look.foam(ctx, foam_finish))
            out.append(ctx.tag(f, ROLE_RIDER, stages=[stage], part="Foam", maps=[MAP_COLOR, MAP_NORMAL],
                               uniform=foam_surf))
        else:
            hh = SKIN
            f = gw.head(ctx.mesh_name("Foam", gw.level(stage)), r, top - FOAM_SINK, hh + FOAM_SINK, hh * SKIN_SIDE,
                        i + 1, 0.0)
            f.data.materials.append(look.foam(ctx, foam_finish, patchy=True))
            out.append(ctx.tag(f, ROLE_RIDER, stages=[stage], part="Foam", maps=[MAP_COLOR, MAP_NORMAL],
                               uniform=foam_surf, alpha=True))
        tops.append(level + hh)

    wet = {MAP_METALNESS: 0.0}
    heel = v.outer[0][1]
    every_ring = lace_rings(tops, bottom + (top - bottom) * LACE_FLOOR)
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
        lace_lo = tops[i] if value > 0 else v.floor + FILM_T
        cut = tops[i] + LACE_W if value > 0 else lace_lo  # a stage shows the rings left above its head
        rings = [r for r in every_ring if r[0] > cut]
        if rings:
            lace = gw.shell("Lace", v.inner, lace_lo, rings[0][0] + LACE_W, -WET_OFF, facing="both")
            parts.append(gw.assign(lace, look.lacing(ctx, foam_finish, rings, LACE_W)))
        if value <= 0:
            r_floor = kit.radius_at(v.inner, v.floor + FILL_GAP) - FILL_GAP
            last = gw.disc(ctx.mesh_name("Film", film), r_floor, v.floor + FILL_GAP / 2, FILM_T)
            gw.assign(gw.final_uvs(last), look.film(ctx, drink_rgb, FILM_OPACITY, FILM_LIFT))
            out.append(ctx.tag(last, ROLE_SOLID, stages=[stage], maps=[MAP_COLOR],
                               uniform={MAP_ROUGHNESS: look.FILM_ROUGH, MAP_METALNESS: 0.0}, alpha=True, own_maps=True))
            ring = gw.disc("Rings", r_floor, v.floor + FILL_GAP / 2 + FILM_T, FILM_T / 3)
            parts.append(gw.assign(ring, look.floor_rings(ctx, foam_finish, r_floor)))
        detail = gw.join(ctx.mesh_name("Wet", gw.level(stage)), parts)
        out.append(ctx.tag(detail, ROLE_SOLID, stages=[stage], maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS], uniform=wet,
                           alpha=True))
    return out
