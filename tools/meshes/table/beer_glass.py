"""The pint glass (recipe BeerGlass, item Beer; beer_glass_somaek is the same glass and build, only the drink's look
and its last film differ): a plain flared glass with a thick base and a rolled lip, the drink with a foam head. Stages
by fill (three sips): full, a tall head and the glass beaded with condensation; then the head thins (a lower dome, then
a patchy skin), the condensation falls with the level and fades, and each sip leaves a ring of lace inside where the
head sat; empty, the lace rings down the glass, a last film and dried foam rings on the floor.

Meshes: the glass body (see-through by its finish; own_maps on final UVs, one upload for both items; not a flair slot's
vessel), the drink (liquid), one Foam rider per stage with a drink (shaped to the glass at that stage's level; setFill
drops it there), one alpha overlay per stage (WetLevel<n>), and the empty glass's last film of the drink (Film<token>,
own_maps). The lace is one thin, faint ring per drinking line (each stage's head), set off its line by a seeded
share of the drink's height so the rings are unevenly spaced, each with trails of its own length (lace_rings). Sizes
from the dump's pieces and Kit.Food.Models.BeerGlass.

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
COLD = 0.3  # condensation density on a full cold glass; it fades with the level (light: the amber shows through)
LEFT = 0.15  # the band of condensation left on an empty glass, a share of the drink's height
DROP_SIZE = 1.4  # beads large enough to survive the bake, few enough that the drink keeps its colour
MIST = 0.03  # the finest mist's opacity: little, so the drink keeps its colour through the condensation
HAZE = 0.025  # the fog's opacity over the whole wet band, whatever its density: the drink's gold shows through
BODY_LIFT = (-0.3, 0.0)  # the glass body's colour value and saturation moved from the house Glass: a darker, less
# white veil, so the drink seen through the wall keeps its colour
LACE_W = 0.014  # studs, a lace ring's height (its soft edge included): a band of foam, not a hoop
LACE_MARGIN = 2.5  # the lace shell reaches this many ring heights above the highest ring (within the inside wall): a
# ring that wanders up is not cut flat by the shell
FILM_T = 0.003
FILM = "Amber"  # the film's upload token for this item's drink
FILM_LOOK = (0.3, (0.2, -0.1))  # the last film: (opacity, (value, saturation over the drink's)): thin, mostly see-through, a
# thin film of amber still golden
LACE_JITTER = (-0.07, 0.01)  # a ring's offset from its head top, a share of the drink's height: mostly lower (the
# head sinks before the sip ends), never so high that its own stage shows it (under LACE_W at the drink's height)
LACE_SHARE = (0.6, 1.0)  # a ring's height over LACE_W
LACE_DRIP = (0.5, 1.5)  # its trails' length in LACE_W: short beads of lace at a ring's lower edge, never a streak to the next
DETAILS = (
    ("head and lip", (0.0, 0.43, 0.0), 0.24, 25, 20),
    ("lace and floor, empty", (0.0, 0.2, 0.0), 0.42, 30, 35),
)


def lace_rings(tops, drink_h):
    """[(height, share, drip)] for lacing(): one ring per drinking line, highest first: near each stage's head top
    (tops), moved by a seeded LACE_JITTER share of the drink's height drink_h, each its own height and trail length.
    Seeded by NAME, never the item, so beer_glass_somaek lays the same rings (its Wet meshes are the same uploads)."""
    rnd = random.Random(NAME + "Lace")
    return sorted(((y + rnd.uniform(*LACE_JITTER) * drink_h, rnd.uniform(*LACE_SHARE), rnd.uniform(*LACE_DRIP))
                   for y in tops), reverse=True)


def build(ctx, film=FILM, film_look=FILM_LOOK):
    """Every mesh of the item; `film` names its last film's upload and `film_look` (opacity, (value, saturation))
    its look (beer_glass_somaek passes its own: the film is the one mesh the two drinks do not share)."""
    bg = ctx.values["Models"]["BeerGlass"]
    r_top = bg["R"] + bg["LipR"]  # the rim's outside, as the parts lip ring reaches
    v = gw.tumbler(r_top * bg["Taper"][0], r_top, bg["H"], bg["Wall"], bg["Wall"] * TOP_WALL, bg["BaseT"] - FILL_GAP)
    glass_finish = ctx.piece("Body")["finish"]
    foam_finish = ctx.piece("Foam")["finish"]
    surf = {MAP_ROUGHNESS: look.GLASS_ROUGH, MAP_METALNESS: 0.0}
    body = gw.assign(gw.final_uvs(gw.body(ctx.mesh_name("Body"), v)),
                     look.glass(ctx, glass_finish, v.floor, lift=BODY_LIFT))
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
    every_ring = lace_rings(tops, top - bottom)
    first = stages[0][1]
    for i, (stage, value, level) in enumerate(stages):
        parts = []
        share = value / first
        if value > 0:
            cond_top = tops[i]
            cond = gw.shell("Cond", v.outer, heel, cond_top, WET_OFF)
            parts.append(gw.assign(cond, look.condensation(ctx, glass_finish, cond_top, COLD * share, DROP_SIZE,
                                                           seed=i + 1, haze=HAZE, mist=MIST)))
        else:
            low = bottom + (top - bottom) * LEFT
            cond = gw.shell("Cond", v.outer, heel, low, WET_OFF)
            parts.append(gw.assign(cond, look.condensation(ctx, glass_finish, low, COLD * LEFT, DROP_SIZE, seed=9,
                                                           haze=HAZE, mist=MIST)))
        lace_lo = tops[i] if value > 0 else v.floor + FILM_T
        cut = tops[i] + LACE_W if value > 0 else lace_lo  # a stage shows the rings left above its head
        rings = [r for r in every_ring if r[0] > cut]
        if rings:
            lace_hi = min(rings[0][0] + LACE_W * LACE_MARGIN, v.inner[-1][1])  # never above the inside wall
            lace = gw.shell("Lace", v.inner, lace_lo, lace_hi, -WET_OFF, facing="both")
            parts.append(gw.assign(lace, look.lacing(ctx, foam_finish, rings, LACE_W)))
        if value <= 0:
            r_floor = kit.radius_at(v.inner, v.floor + FILL_GAP) - FILL_GAP
            last = gw.disc(ctx.mesh_name("Film", film), r_floor, v.floor + FILL_GAP / 2, FILM_T)
            gw.assign(gw.final_uvs(last), look.film(ctx, drink_rgb, *film_look))
            out.append(ctx.tag(last, ROLE_SOLID, stages=[stage], maps=[MAP_COLOR],
                               uniform={MAP_ROUGHNESS: look.FILM_ROUGH, MAP_METALNESS: 0.0}, alpha=True, own_maps=True))
            ring = gw.disc("Rings", r_floor, v.floor + FILL_GAP / 2 + FILM_T, FILM_T / 3)
            parts.append(gw.assign(ring, look.floor_rings(ctx, foam_finish, r_floor)))
        detail = gw.join(ctx.mesh_name("Wet", gw.level(stage)), parts)
        out.append(ctx.tag(detail, ROLE_SOLID, stages=[stage], maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS], uniform=wet,
                           alpha=True))
    return out
