"""The bottles' shared parts on table/_glassware.py's forms: caps (a knurled screw cap, a fluted crown cap, a plain
steel cap), a band round a neck or body, a front label, and the per-stage overlays a cold bottle shows as it is poured
out (condensation down to the level, then a last band of it, dregs on the floor and drops clinging inside). Blender
axes, studs; sizes from the caller.

    screw_cap(name, r, y0, h, knurls, depth, segments)      a twist cap with fine knurling and a tamper ring
    crown_cap(name, r, y0, h, crimps, depth, segments)      a crown cap: a domed top, a fluted skirt
    plain_cap(name, r, y0, h, segments)                     a turned cap with a rounded top
    ring(name, r, y0, y1, segments)                         a band round a part, r its outside radius
    front_label(ctx, name, r, y0, y1, arc, paper, ink, band, mark)   a label sheet and its look
    wet_stages(ctx, vessel, finish, cold, size, segments, see_in, cond)   [(stage, mesh)] one alpha overlay per
                                                 stage
    sealed(ctx, look_of, segments)               a sealed full bottle prop (the empty setting's shelves and tables)
"""
import math

from items import _cup_kit as ck
from table import _glass_look as look
from table import _glassware as gw
from table import _kit as kit

CAP_ROUND = 0.15  # a cap's top edge radius, a share of its height
TAMPER = (0.28, 0.06)  # a screw cap's tamper ring height and the groove above it, shares of its height
GROOVE = 0.06  # the groove's depth, a share of the cap radius
DOME = 0.12  # a crown cap's dome, a share of its height
SKIRT = 0.55  # a crown cap's fluted skirt, a share of its height
LABEL_T = 0.0015  # studs, a label's paper
WET_OFF = 0.0012  # studs an overlay stands off the bottle
LEFT = 0.12  # the band of condensation left on an empty bottle, a share of the drink's height
# an empty bottle with a fixed haze (steel): the fog band gone, only scattered beads left drying up to DRY_REACH of the
# drink's height at DRY_DENSITY of the cold, unlike the last shot's crisp low band
DRY_REACH = 0.55
DRY_DENSITY = 0.3
DREGS = (0.0025, 0.1, 0.35)  # an empty bottle: the dregs' depth (studs), the clinging drops' density and reach
FILL_GAP = 0.002
# a sealed prop bottle's shape over its two dumped pieces (Bottle, BottleNeck): where the shoulder starts and ends as
# shares of the Bottle piece's height, the neck's taper, the cap's height as a share of the neck's length, how full
# it is
PROP_SHOULDER = (0.8, 1.12)
PROP_NECK_TAPER = 0.88
PROP_CAP = 0.17
PROP_FULL = 0.86
PROP_LABEL = (0.2, 0.68)  # the label's foot and top as shares of the Bottle piece's height
PROP_LABEL_ARC = 2.6  # radians round the front
PROP_ROUGH = {"label": 0.55, "cap": 0.35}  # the glass's is look.GLASS_ROUGH


def _cap(name, prof, segments):
    obj = kit.lathe(name, prof, segments)
    return obj


def screw_cap(name, r, y0, h, knurls, depth, segments):
    """A twist cap from y0 to y0 + h, outside radius r over its knurls: a rounded top, knurled sides, a groove and a
    plain tamper ring at its foot. The underside is closed (it sits on the bottle's mouth)."""
    e = h * CAP_ROUND
    t, g = h * TAMPER[0], h * TAMPER[1]
    rc = r - depth
    prof = ([(0.0, y0 + h), (rc - e, y0 + h)] + gw.arc(rc - e, y0 + h - e, e, math.pi / 2, 0.0)[1:] +
            [(rc, y0 + t + g), (rc * (1 - GROOVE), y0 + t + g * 0.6), (rc * (1 - GROOVE), y0 + t + g * 0.4),
             (rc, y0 + t), (rc, y0), (0.0, y0)])
    obj = _cap(name, prof, segments)
    gw.knurl(obj, knurls, depth, y0 + t + g * 1.2, y0 + h - e)
    ck.shade(obj, gw.SHARP_DEG)
    return obj


def crown_cap(name, r, y0, h, crimps, depth, segments):
    """A crown cap from y0 to y0 + h: a slightly domed top and a skirt of `crimps` flutes flaring to radius r."""
    d = h * DOME
    skirt = h * SKIRT
    rc = r - depth
    prof = ([(0.0, y0 + h), (rc * 0.6, y0 + h - d * 0.3), (rc * 0.88, y0 + h - d)] +
            gw.arc(rc * 0.88, y0 + h - d - rc * 0.12, rc * 0.12, math.pi / 2, 0.0)[1:] +
            [(rc, y0 + skirt), (rc * 1.01, y0 + skirt * 0.5), (rc * 1.02, y0), (rc * 0.9, y0), (0.0, y0)])
    obj = _cap(name, prof, segments)
    gw.knurl(obj, crimps, depth, y0 - 1e-6, y0 + skirt)
    ck.shade(obj, gw.SHARP_DEG)
    return obj


def plain_cap(name, r, y0, h, segments):
    """A turned cap from y0 to y0 + h of radius r with a rounded top edge and a fine line round it."""
    e = h * CAP_ROUND
    prof = ([(0.0, y0 + h), (r - e, y0 + h)] + gw.arc(r - e, y0 + h - e, e, math.pi / 2, 0.0)[1:] +
            [(r, y0 + h * 0.35), (r * (1 - GROOVE / 2), y0 + h * 0.3), (r, y0 + h * 0.25), (r, y0), (0.0, y0)])
    obj = _cap(name, prof, segments)
    ck.shade(obj, gw.SHARP_DEG)
    return obj


def ring(name, r, y0, y1, segments, inner=None):
    """A band from y0 to y1, outside radius r with softly rounded edges, closed against the part it wraps (inner its
    inside radius, default a little in)."""
    t = (y1 - y0) * 0.2
    ri = r - (y1 - y0) * 0.4 if inner is None else inner
    obj = kit.lathe(name, [(ri, y0), (r - t, y0), (r, y0 + t), (r, y1 - t), (r - t, y1), (ri, y1), (ri, y0)],
                    segments)
    ck.shade(obj, gw.SHARP_DEG)
    return obj


def front_label(ctx, name, r, y0, y1, arc, paper, ink, band, mark):
    """A label sheet `arc` radians round the front, outside radius r, with its printed look."""
    obj = gw.wrap(name, r, y0, y1, arc, LABEL_T)
    return gw.assign(obj, look.label(ctx, paper, ink, band, r, y0, y1, mark))


def wet_stages(ctx, vessel, finish, cold, size, segments, see_in=True, cond=None):
    """[(stage, mesh)]: per stage, condensation on the outside from the heel up to the drink's level, its density
    `cold` x the fill; on the empty stage a last low band of it and, when the inside shows (see_in), the dregs on the
    floor and a few drops clinging inside. Each mesh's shape differs (its band reaches its own level). cond: keyword
    arguments for look.condensation (opaque steel: a fixed haze, a crisp fade, its tone and fog roughness); with a
    haze the empty stage drops the fog and keeps only scattered drying beads (DRY_REACH, DRY_DENSITY), with no crisp
    line."""
    cond = dict(cond or {})
    dry = cond.get("haze") is not None
    last = dict(cond, haze=0.0)
    last.pop("fade", None)
    bottom, top = gw.span(ctx)
    heel = vessel.outer[0][1]
    first = ctx.stage(ctx.stages[0])["value"]
    drink_rgb = ctx.liquid_piece()["resolved"]["rgb"]
    out = []
    for i, (stage, value, level) in enumerate(gw.levels(ctx)):
        parts = []
        if value > 0:
            band = gw.shell("Cond", vessel.outer, heel, level, WET_OFF, segments=segments)
            parts.append(gw.assign(band, look.condensation(ctx, finish, level, cold * value / first, size,
                                                           seed=i + 1, **cond)))
        else:
            if dry:
                low, dense, kw = bottom + (top - bottom) * DRY_REACH, cold * DRY_DENSITY, last
            else:
                low, dense, kw = bottom + (top - bottom) * LEFT, cold * LEFT, cond
            band = gw.shell("Cond", vessel.outer, heel, low, WET_OFF, segments=segments)
            parts.append(gw.assign(band, look.condensation(ctx, finish, low, dense, size, seed=i + 1, **kw)))
            if see_in:
                r_floor = kit.radius_at(vessel.inner, vessel.floor + FILL_GAP) - FILL_GAP
                dregs = gw.disc("Dregs", r_floor, vessel.floor + FILL_GAP / 2, DREGS[0], segments)
                parts.append(gw.assign(dregs, look.film(ctx, drink_rgb)))
                reach = bottom + (top - bottom) * DREGS[2]
                cling = gw.shell("Cling", vessel.inner, vessel.floor + DREGS[0], reach, -WET_OFF, segments=segments,
                                 facing="both")
                parts.append(gw.assign(cling, look.droplets(ctx, drink_rgb, reach, DREGS[1], size)))
        out.append((stage, gw.join(ctx.mesh_name("Wet", gw.level(stage)), parts)))
    return out


def sealed(ctx, look_of, segments):
    """A sealed full bottle from the prop's Bottle and BottleNeck pieces: the glass (shaded darker or lighter below the
    contents' level, see-through by its finish), a front label and its cap. look_of: {"values": the Kit.Food.Models
    bottle the walls are read from, "cap": "screw"|"crown", "cap_finish", "paper", "ink", "band", "mark",
    "contents": (value, saturation) shift below the level}. Returns the tagged meshes."""
    from lib.table_ctx import MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
    vals = look_of["values"]
    bp, np_ = ctx.piece("Bottle"), ctx.piece("BottleNeck")
    r, h = gw.radius(bp), gw.hi(np_)
    body_h = gw.hi(bp)
    neck_r = gw.radius(np_)
    neck_len = h - body_h * PROP_SHOULDER[1]
    cap_h = neck_len * PROP_CAP
    lip_y = h - cap_h - vals["LipH"]
    v = gw.bottle(r, h - cap_h, body_h * PROP_SHOULDER[0], body_h * PROP_SHOULDER[1], neck_r,
                  neck_r * PROP_NECK_TAPER, lip_y, neck_r * PROP_NECK_TAPER + vals["LipR"], vals["Wall"], vals["BaseT"])
    finish = bp["finish"]
    mat = look.bottle_glass(ctx, finish, v.floor, vals["BaseT"] * 2)
    look.filled(mat, v.floor + (body_h - v.floor) * PROP_FULL, *look_of["contents"])
    body = gw.assign(gw.body(ctx.mesh_name("Body"), v, segments), mat)
    out = [ctx.tag(body, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL],
                   uniform={MAP_ROUGHNESS: look.GLASS_ROUGH, MAP_METALNESS: 0.0}, finish=finish)]
    lab = front_label(ctx, ctx.mesh_name("Label"), r + vals["LabelProud"], body_h * PROP_LABEL[0],
                      body_h * PROP_LABEL[1], PROP_LABEL_ARC, look_of["paper"], look_of["ink"], look_of["band"],
                      look_of["mark"])
    out.append(ctx.tag(lab, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL],
                       uniform={MAP_ROUGHNESS: PROP_ROUGH["label"], MAP_METALNESS: 0.0}))
    cap_r = neck_r * PROP_NECK_TAPER + vals["LipR"] * 1.2
    if look_of["cap"] == "screw":
        knurls = look_of["knurls"]
        cap = screw_cap(ctx.mesh_name("Cap"), cap_r, h - cap_h, cap_h, knurls, look_of["knurl_depth"], knurls * 4)
        metal = 0.0
    else:
        crimps = vals["Crimps"]
        y0 = lip_y + vals["LipH"] * 0.6
        cap = crown_cap(ctx.mesh_name("Cap"), cap_r, y0, h - y0, crimps, vals["CrimpT"] / 2, crimps * 4)
        metal = 1.0
    out.append(ctx.tag(gw.assign(cap, look.paint(ctx, look_of["cap_finish"])), ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL],
                       uniform={MAP_ROUGHNESS: PROP_ROUGH["cap"], MAP_METALNESS: metal}))
    return out
