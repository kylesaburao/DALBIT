"""The stews in their pot (brief 72 items 9 to 11, m4's family): doenjang jjigae, kimchi jjigae and gyeran-jjim, each
served in the same earthenware ttukbaegi (FoodPot.stewPot) and eaten over Kit.Food.Stew.Spoonfuls spoonfuls.

- The pot (`EarthenPot`) is one mesh shared by the three items, with its own texture set (own_maps) and UVs laid here
  in 0..1, so it hashes the same in each item: a glazed dark-brown body with a hand-thrown wobble, a rolled rim, an
  unglazed foot ring and two lug ears, sized by the dump's Foot, BellyLower, Belly, Neck, Lip and Ear pieces.
- Each stage s<k> (k spoonfuls left) is one mesh in the item's atlas. A jjigae's broth falls from the parts' stew
  surface (the Stew piece's top) toward the pot's floor, its solids thin out one spoonful at a time and settle as it
  falls, still bubbles stand on the broth (sculpted: nothing animates the parts' Bubble balls, so they are not kept),
  and a wet film streaks the wall the broth has left. The egg is a dome risen to the rim that the spoon scoops away,
  crater by crater; from s4 it is torn open into patches over a custard film (PATCH_KEEP), down to a trace at s1.
- Every film on the pot's inside faces into the pot (face_inward): a MeshPart draws front faces only.
- s0 is a scraped pot: no broth, a dried tide ring at the full level and fainter rings at each level the broth stood
  at, dried residue in the bottom with spoon-scrape arcs, a few bits stuck to it (item 11). The egg's s0 is a crust of
  cooked egg left on the wall and floor.
- The parts' Stew piece is kept invisible (ctx.keep_part show=False): the steam emitter's handle (Props.steam).
- Every stage mesh's UVs are laid fresh by the pipeline (fresh_uv): a joined stage mixes pieces with and without UVs.

Morsels (one held bite of a stew, for m7's table/_morsel.py, which fits it to the parts box and cuts the bites):
    DISHES                                  {menu key (DoenjangJjigae, KimchiJjigae, GyeranJjim): stew module}
    morsel_piece(ctx, food, name) -> obj    the stew's own solids (its LOOK["bite"], bottom to top) stacked into one
                                            closed piece in the stew's colours: untagged, Blender axes, centred on x
                                            and y, resting on z 0, smart-UV'd in 0..1; the same piece every call
    morsel_inside(ctx, food) -> material    the cut face's material (LOOK["bite_inside"], unstained by the broth; the
                                            egg's is its pale custard, as is the egg bite itself)
    stack(kinds, lk, pot, rnd, name, scale=1) -> obj   solids stacked into one piece (the morsel's and the plates')

A stew module calls build(ctx, look), its look a dict:
    kind       "broth" or "egg"
    broth      (finish, toward finish or None, mix, value scale, saturation scale): the broth's or the egg's colour
    oil        (finish, coverage 0..1): chili-oil droplets on a broth, or None
    flecks     (finish, toward or None, mix, value, saturation, coverage, cells per stud): pepper flakes and sediment
    solids     [(kind, count)]: what floats in a full pot (table/_solids.KINDS)
    leftovers  [kind]: the bits left stuck in the scraped pot
    stain      how far the broth tints the pale solids (0..1)
"""
import importlib
import math
import random

import bmesh
import bpy
import mathutils
from mathutils import noise

from items import _cup_kit as cup
from items._cup_kit import shade
from lib import bake, geometry
from lib.table_ctx import MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS, ROLE_SOLID
from table import _kit as kit
from table import _shade as sh
from table import _solids

POT = "EarthenPot"  # the shared vessel's upload name
POT_FINISH = "Food.Models.Finish.Pot"
STEW_PART = "Stew"  # the parts' stew surface: the steam emitter's handle, kept invisible
STAGE_PREFIX = "s"  # a stage's id: s + spoonfuls left (the dump's s8 .. s0)

# ---- the pot's form (shares of the dump's piece sizes)
POT_SEGMENTS = 56  # round the axis: the pot and a full stage stay well under 20,000 triangles together
SMOOTH_PASSES = 2  # Chaikin passes over the pot's section: the parts' stacked discs become one curve
BASE_RECESS = 0.35  # the base's recess inside the foot ring, a share of the foot's height
FOOT_RING = 0.12  # the foot ring's width, a share of the foot's radius
FLOOR_SHARE = 0.6  # the inside floor's height, a share of BellyLower's top
# the section's control points (Chaikin-smoothed) as shares of the parts' sizes: the foot ring splays out, the belly's
# underside tucks in, the belly turns up from BellyLower into Belly, the shoulder narrows into the neck, the lip swells
# out and in over the rim, and the inside drops from the neck down a rounded wall to a flat floor
SECTION = {"foot_splay": 1.03, "underside": 0.9, "lower_turn": 0.8, "belly_turn": 0.9, "shoulder": 1.02,
           "lip_swell": 0.3, "inside_turn": 0.9, "inside_low": 0.2, "floor_edge": 0.55}
WOBBLE = (0.0016, 3.0)  # the hand-thrown wobble: studs, cycles per stud
EAR_ROUND = 0.42  # an ear's rounding, a share of its height
EAR_ROOT = 2.2  # an ear's width where it leaves the neck, over the parts Ear's width (its tip)
EAR_THIN = 0.3  # an ear thins toward its tip by this share
EAR_SINK = 0.5  # how far an ear sinks into the neck, a share of the neck wall
EAR_UV = ((0.02, 0.62, 0.48, 0.98), (0.52, 0.62, 0.98, 0.98))  # (u0, v0, u1, v1) for each ear; the body is below
BODY_UV_TOP = 0.6  # the body's UVs stay below this v

# ---- the pot's glaze
GLAZE_ROUGH = (0.32, 0.5)  # a satin earthenware glaze
POT_WARM = ("Palette.Walnut", 0.15)  # the glaze's brown cast: the Pot finish toward walnut
CLAY_ROUGH = 0.85
MOTTLE = (7.0, 0.22, 0.1)  # cells per stud, value swing, saturation swing
FLECK_LIGHT = (150.0, 0.07, 0.7, 0.25)  # cells per stud, density, value, saturation: iron flecks the glaze shows
FLECK_DARK = (80.0, 0.05, -0.45)
RAW_FOOT = (0.55, 0.2)  # the unglazed foot ring's value and saturation lift
RIM_THIN = 0.28  # the glaze thinning over the rim's crest: value lift
SOOT = -0.25  # the burner's soot low on the belly
GRIT = (420.0, 0.0012)  # cells per stud, studs: the raw clay's grit
PEEL = (150.0, 0.00025)  # the glaze's orange-peel
THROW = (95.0, 0.0005)  # throwing rings round the body: cycles per stud up it, studs

# ---- the broth and its stages
TUCK = 0.008  # studs a broth or egg surface runs into the pot's wall, so no seam shows
# The broth's level by stage: from full down to LEVEL_LOW (a share of the full depth above the floor) at the last
# spoonful, falling fastest at first (LEVEL_POW) so it leaves the rim at once. LEVEL_LOW keeps the last spoonful's
# broth above the neck, where the three-quarter view still sees it; the egg sinks further (EGG_LEVEL).
LEVEL_LOW = 0.55
LEVEL_POW = 1.5
EGG_LEVEL = (0.2, 1.0)
BROTH_RINGS = 12
BROTH_SEGMENTS = 56
MENISCUS = (0.012, 0.0025)  # the broth's climb at the wall: studs wide, studs high
RIPPLE = (9.0, 0.0012)  # a simmer's swell on the broth: cycles per stud, studs
BROTH_ROUGH = 0.08
OIL_ROUGH = 0.04
OIL_FREQ = 60.0  # chili-oil droplets per stud
OIL_BLEND = 0.45  # a droplet's colour: the oil finish toward the broth by this much (a thin film over it)
BUBBLE_RINGS = 4
BUBBLE_SEGMENTS = 10
BUBBLE_DOME = 0.55  # a bubble's height over its radius: a low shiny blister
BUBBLE_LIGHT = 1.15  # a bubble's skin catches the light: its colour's value over the broth's
BUBBLE_FROTH = 0.4  # the froth's bubbles near the wall, as a share of the smallest bubble
FROTH = 10  # froth bubbles round the wall at a full simmer
SOLID_REACH = 0.8  # solids float within this share of the broth's radius
SOLID_GAP = 0.12  # the scatter's spacing, a share of the broth's radius at full
SINK = 0.45  # a solid floats this share of its height under the broth
TILT = 18.0  # degrees a floating solid leans at most
REST_LIFT = 0.05  # a solid resting on the floor sits this share of its height up (its lean lifts an edge)
LEFT_LAST = 2  # solids still afloat at the last spoonful
FILM_GAP = 0.0012  # studs a wall film or residue sits off the glaze
FILM_ABOVE = 0.004  # studs the tide line stands above the full level
FILM_STEPS = 24  # profile points along a wall film
STREAK = (60.0, 0.12)  # the film's run-down streaks: cycles per stud round, stretch up the wall
STREAK_BAND = (0.5, 0.72)  # the noise band that becomes a streak: a broken film, not stripes
TIDE_BAND = 0.006  # studs, a tide ring's height
RESIDUE = (14.0, 0.45)  # dried residue patches: cells per stud, noise threshold
SCRAPE = (22.0, 0.55)  # spoon-scrape arcs in the residue: rings per stud, threshold
FILM_ROUGH = (0.15, 0.7)  # wet, dried
FILM_STRENGTH = 0.6  # how far a streak or ring covers the glaze
FILM_TONE = 0.8  # the wet film's colour value over the broth's (the dried residue's is 0.55)
# A look's "film" = (strength, streak band, tone, streak stretch up the wall) overrides these four.
# Bits stuck to the wall as the broth fell past them (a look's "wall_bits"): the j-th sticks at the level of stage
# n - 1 - WALL_BIT_EVERY * j, WALL_BIT_ABOVE over it, and stays there to s1; they stand round the pot so every side
# view sees one on the far wall.
WALL_BIT_EVERY = 2
WALL_BIT_ABOVE = 0.008  # studs
WALL_BIT_SCALE = 0.7  # a stuck bit is a small torn piece
WALL_BIT_LEAN = 35.0  # degrees its top leans away from the wall into the pot: its face turns up to the light
SHEET_TILT = 2.0  # a floating sheet (kimchi, pork) leans this many times a solid's tilt: its edges and curl show
SHEETS = ("kimchi", "pork")

# ---- the steamed egg
EGG_FILL = 0.5  # the risen egg meets the wall this share of the way from the parts' stew level up to the rim
DOME_RISE = 0.06  # studs the egg's dome would stand over the wall at its centre, before the cap
DOME_OVER = 0.004  # studs the crown may stand above the parts box's top (the judge's cap: near the parts' height)
DOME_POWER = 1.2  # the dome's shape over (1 - r^2): above 1 a rounder crown that reads as a dome from the side
DOME_SHRINK = (0.012, 4.0)  # the egg pulls back from the hot wall as it sets: studs at the wall, falloff power
DOME_SAMPLES = 48  # grid points across the pot that find the dome's highest point for the cap
PUFF = (5.0, 0.012)  # the egg's cauliflower lumps: cycles per stud, studs
EGG_OFF = (2.2, 5.1, 0.0)  # the lumps' noise offset (any fixed point: the same lumps in every stage)
# The last spoonfuls leave torn patches of the egg over the pot's floor, then a film: the share of the egg's surface
# still there at s1, s2, s3, s4 (from s4 a skin torn open, to a trace), and the stages that show the film under it.
PATCH_KEEP = (0.05, 0.18, 0.45, 0.85)
PATCH_FREQ = 9.0  # the patches' noise, cycles per stud
PATCH_WALL = 0.6  # the egg clings to the wall longest: the patch noise's lift toward the wall
PATCH_EDGE = 0.006  # studs a torn patch's edge drops (its thickness seen from the side)
EGG_FILM_FROM = 3  # the film over the floor shows from this many spoonfuls left down
EGG_FILM = (0.65, 0.35, 0.08)  # the film's patch threshold (about a third of the floor bare), roughness, soft edge
EGG_RINGS = 22
EGG_SEGMENTS = 64
SCOOP_R = 0.09  # studs, a spoon crater's curvature radius
SCOOP_REACH = (0.05, 0.6)  # crater centres, shares of the pot's inside radius
SCOOP_TURN = 137.5  # degrees between craters
SCOOPS_PER = 2  # craters a spoonful leaves (the spoon goes in more than once)
SCOOP_LAST = 2  # the craters of this many latest spoonfuls still show (older ones sink with the egg)
SCOOP_DEPTH = 0.045  # studs a crater dips under the egg it was dug from
CUT_EPS = 0.002  # studs under the dome's skin that count as cut
TORN = 0.008  # studs, a torn surface's roughness: soft spongy lumps
TORN_FREQ = 25.0
CLING = (0.022, 0.72)  # egg left on the wall: studs thick at the wall, from this share of the radius out
CRACK = (12.0, 0.015, 0.25, 0.82)  # the dome's cracks: cells per stud, line width, strength, value in them
PORE = (180.0, 0.35, 0.7, 0.7)  # the scooped inside's air pockets: cells per stud, size, strength, value in them
INSIDE_TOWARD, INSIDE_MIX = "Palette.Ceramic", 0.12  # the inside is paler than the skin
EDGE_BROWN = (0.5, -0.22, 0.25)  # the skin browned where it rose against the hot pot: below this share of the dome
EGG_MOTTLE = (30.0, 0.06)
EGG_ROUGH = 0.45
EGG_RELIEF = 0.0012  # studs
GARNISH = 18  # scallion rings and sesame seeds on the dome
GARNISH_SCALE = 0.6  # the egg's scallion is chopped finer than the stews'
GARNISH_GREEN = 3  # every third garnish is scallion, the rest sesame
SEED_SHAPE = (0.012, 0.006, 0.003)  # studs, a sesame seed
# The s0 crust: pale cooked egg left in torn patches on the wall, thicker at the ring where the egg's top stood, the
# floor scraped nearly clean.
CRUST_PALE = (0.4, 1.0, 0.8)  # the crust: the egg toward Ceramic by this share, then value and saturation scales
CRUST_PATCH = (9.0, 0.5, 0.08)  # patch cells per stud, the noise threshold (about half the wall), its soft edge
CRUST_RING = 0.012  # studs: the ring's height either side of the full level
CRUST_CLEAN = 0.35  # the floor is clean up to this share of the full depth, the patches growing in above it
CRUST_FLOOR_BITS = (1.5, 0.74)  # a few soft scraps left on the floor: the patch noise's scale, its threshold


# ------------------------------------------------------------------------------------------- the pot

def stages(ctx):
    n = ctx.values["Stew"]["Spoonfuls"]
    names = ["%s%d" % (STAGE_PREFIX, k) for k in range(n, -1, -1)]
    assert names == list(ctx.stages), "%s: stages %r, expected %r" % (ctx.id, ctx.stages, names)
    return n


def pot_dims(ctx):
    def disc(name):
        p = ctx.piece(name)
        return p["size"][1] / 2, p["cf"]["pos"][1] - p["size"][0] / 2, p["cf"]["pos"][1] + p["size"][0] / 2

    def ring(name):
        ps = ctx.find(name)
        rad = [math.hypot(p["cf"]["pos"][0], p["cf"]["pos"][2]) for p in ps]
        return (max(r + p["size"][0] / 2 for r, p in zip(rad, ps)), min(r - p["size"][0] / 2 for r, p in zip(rad, ps)),
                min(p["cf"]["pos"][1] - p["size"][1] / 2 for p in ps), max(p["cf"]["pos"][1] + p["size"][1] / 2 for p in ps))

    foot_r, _, foot_h = disc("Foot")
    lower_r, _, lower_top = disc("BellyLower")
    belly_r, _, belly_top = disc("Belly")
    neck_out, neck_in, _, _ = ring("Neck")
    lip_out, lip_in, lip_bottom, top = ring("Lip")
    ears = ctx.find("Ear")
    ear = ears[0]
    stew = ctx.piece(STEW_PART)
    return {"foot_r": foot_r, "foot_h": foot_h, "lower_r": lower_r, "lower_top": lower_top, "belly_r": belly_r,
            "belly_top": belly_top, "neck_out": neck_out, "neck_in": neck_in, "lip_out": lip_out, "lip_in": lip_in,
            "lip_bottom": lip_bottom, "top": top, "floor": lower_top * FLOOR_SHARE,
            "ear_out": max(abs(p["cf"]["pos"][0]) + p["size"][0] / 2 for p in ears), "ear_z": ear["cf"]["pos"][1],
            "ear_h": ear["size"][1], "ear_w": ear["size"][2],
            "full": stew["cf"]["pos"][1] + stew["size"][0] / 2}


def egg_dims(ctx, d):
    """Adds the egg's dome to d: egg_full (where the risen egg meets the wall), dome_k (the dome's scale, so its crown,
    lumps and garnish stay within DOME_OVER of the full stage's parts box) and crown (the crown's height)."""
    d["egg_full"] = d["full"] + (d["top"] - d["full"]) * EGG_FILL
    d["dome_k"] = 1.0
    r = d["neck_in"]
    pts = [(r * (2 * i / DOME_SAMPLES - 1), r * (2 * j / DOME_SAMPLES - 1)) for i in range(DOME_SAMPLES + 1)
           for j in range(DOME_SAMPLES + 1)]
    raw = max(dome_z(d, x, y) for x, y in pts if math.hypot(x, y) <= r)
    garnish = ctx.values["Models"]["Pot"]["ScallionT"] * GARNISH_SCALE  # the scallion rings lying on the crown
    cap = ctx.stage(ctx.stages[0])["box"]["max"][1] + DOME_OVER - garnish
    d["dome_k"] = min(1.0, max(cap - d["egg_full"], 0.0) / max(raw - d["egg_full"], 1e-6))
    d["crown"] = d["egg_full"] + (raw - d["egg_full"]) * d["dome_k"]


def dome_z(d, x, y):
    """The risen egg's top at (x, y): a dome over egg_full, pulled back at the wall, with soft lumps, scaled by dome_k."""
    rr = min(math.hypot(x, y) / d["neck_in"], 1.0)
    z = DOME_RISE * (1 - rr * rr) ** DOME_POWER - DOME_SHRINK[0] * rr ** DOME_SHRINK[1]
    z += PUFF[1] * noise.noise(mathutils.Vector((x, y, 0.0)) * PUFF[0] + mathutils.Vector(EGG_OFF))
    return d["egg_full"] + z * d["dome_k"]


def pot_section(d):
    """(section, inner): the pot's whole turned section from the base's centre out, up, over the rim and down the
    inside to the floor's centre, and the inside alone climbing from the floor (for kit.radius_at)."""
    lip_h = d["top"] - d["lip_bottom"]
    under = [(0.0, d["foot_h"] * BASE_RECESS), (d["foot_r"] * (1 - FOOT_RING), d["foot_h"] * BASE_RECESS)]
    sh_ = SECTION
    ctrl = [(d["foot_r"] * (1 - FOOT_RING / 2), 0.0), (d["foot_r"], 0.0), (d["foot_r"] * sh_["foot_splay"], d["foot_h"]),
            (d["lower_r"] * sh_["underside"], d["foot_h"]), (d["lower_r"], d["lower_top"] * sh_["lower_turn"]),
            (d["belly_r"], d["lower_top"]), (d["belly_r"], d["belly_top"] * sh_["belly_turn"]),
            (d["neck_out"], d["belly_top"] * sh_["shoulder"]), (d["neck_out"], d["lip_bottom"]),
            (d["lip_out"], d["lip_bottom"] + lip_h * sh_["lip_swell"]), (d["lip_out"], d["top"]), (d["lip_in"], d["top"]),
            (d["lip_in"], d["lip_bottom"]), (d["neck_in"], d["lip_bottom"] - lip_h * sh_["lip_swell"]),
            (d["neck_in"], d["belly_top"]),
            (d["neck_in"] * sh_["inside_turn"], d["lower_top"] + (d["belly_top"] - d["lower_top"]) * sh_["inside_low"]),
            (d["neck_in"] * sh_["floor_edge"], d["floor"]), (0.0, d["floor"])]
    smooth = cup.chaikin(ctrl, SMOOTH_PASSES)
    top_i = max(range(len(smooth)), key=lambda i: (smooth[i][1], -smooth[i][0]))
    inside = [p for p in smooth[top_i:] if p[0] <= d["neck_in"] + 1e-6 or p[1] < d["lip_bottom"]]
    inner = sorted(inside, key=lambda p: (p[1], p[0]))
    return under + smooth, inner


def _ear(name, d, side, uv_box):
    """A lug ear on the neck at +x (side 1) or -x (side -1): a flat tab, broad where it leaves the neck and rounded at
    its tip, with its UVs laid into uv_box."""
    wall = d["neck_out"] - d["neck_in"]
    inner_x = d["neck_out"] - wall * EAR_SINK
    length = d["ear_out"] - inner_x
    obj = geometry.bevelled_box(name, (length, d["ear_w"], d["ear_h"]), d["ear_h"] * EAR_ROUND, segments=3,
                                centre=(inner_x + length / 2, 0.0, 0.0))
    geometry.apply_modifiers(obj)
    for v in obj.data.vertices:
        t = min(max((v.co.x - inner_x) / length, 0.0), 1.0)
        v.co.y *= EAR_ROOT + (1 - EAR_ROOT) * t
        v.co.z *= 1 - EAR_THIN * t
    bake.ensure_uv(obj)
    uvs = obj.data.uv_layers.active.data
    us = [p.uv[0] for p in uvs]
    vs = [p.uv[1] for p in uvs]
    u0, v0, u1, v1 = uv_box
    k = min((u1 - u0) / max(max(us) - min(us), 1e-6), (v1 - v0) / max(max(vs) - min(vs), 1e-6))
    for p in uvs:
        p.uv = (u0 + (p.uv[0] - min(us)) * k, v0 + (p.uv[1] - min(vs)) * k)
    obj.rotation_euler = (0.0, 0.0, 0.0 if side > 0 else math.pi)
    obj.location = (0.0, 0.0, d["ear_z"])
    return obj


def _glaze(ctx, d):
    c = sh.blend(sh.rgb(ctx, POT_FINISH), sh.rgb(ctx, POT_WARM[0]), POT_WARM[1])
    mat = sh.new(POT + "Glaze", c, GLAZE_ROUGH[0])
    cup.mottle(mat, sh.UNIT, MOTTLE[0], MOTTLE[1], sat=MOTTLE[2])
    cup.speckle(mat, sh.UNIT, FLECK_LIGHT[0], FLECK_LIGHT[1], FLECK_LIGHT[2], FLECK_LIGHT[3])
    cup.speckle(mat, sh.UNIT, FLECK_DARK[0], FLECK_DARK[1], FLECK_DARK[2])
    raw = cup.height(mat, sh.UNIT, d["foot_h"] * 1.25, d["foot_h"] * 0.9)
    cup.shift(mat, cup.height(mat, sh.UNIT, d["lower_top"], d["foot_h"]), value=SOOT)
    cup.shift(mat, raw, value=RAW_FOOT[0], sat=RAW_FOOT[1])
    cup.shift(mat, cup.height(mat, sh.UNIT, d["top"] - (d["top"] - d["lip_bottom"]) * 0.4, d["top"]), value=RIM_THIN)
    rough = cup.remap(mat, cup.noise(mat, sh.UNIT, MOTTLE[0] * 2, detail=3.0), 0.3, 0.7, *GLAZE_ROUGH)
    rough = cup.math_op(mat, "MAXIMUM", rough, cup.math_op(mat, "MULTIPLY", raw, CLAY_ROUGH))
    mat.node_tree.links.new(rough, cup.principled(mat).inputs["Roughness"])
    grit = cup.math_op(mat, "MULTIPLY", raw, cup.noise(mat, sh.UNIT, GRIT[0], detail=2.0))
    cup.bump(mat, grit, 1.0, GRIT[1], sh.UNIT)
    cup.bump(mat, cup.noise(mat, sh.UNIT, PEEL[0], detail=2.0), 1.0, PEEL[1], sh.UNIT)
    cup.bump(mat, sh.wave(mat, THROW[0], "BANDS", stretch=(0.0, 0.0, 1.0), distortion=1.5), 1.0, THROW[1], sh.UNIT)
    return mat


def make_pot(ctx, d):
    section, inner = pot_section(d)
    body = kit.lathe(POT, section, POT_SEGMENTS)
    vmax = max(p.uv[1] for p in body.data.uv_layers.active.data)
    for p in body.data.uv_layers.active.data:
        p.uv = (p.uv[0], p.uv[1] * BODY_UV_TOP / vmax)
    off = mathutils.Vector((3.1, 7.7, 1.3))
    for v in body.data.vertices:
        r = math.hypot(v.co.x, v.co.y)
        if r > TUCK:
            k = 1 + WOBBLE[0] / r * noise.noise(v.co * WOBBLE[1] + off)
            v.co.x *= k
            v.co.y *= k
    ears = [_ear(POT + "Ear%d" % i, d, s, EAR_UV[i]) for i, s in enumerate((1, -1))]
    pot = geometry.join(POT, [body] + ears)
    pot.data.materials.clear()
    pot.data.materials.append(_glaze(ctx, d))
    shade(pot)
    ctx.tag(pot, ROLE_SOLID, maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS], own_maps=True)
    return pot, inner


# ------------------------------------------------------------------------------------------- shared surfaces

def curve_of(look):
    """A broth look's level curve: (its "level_low" or LEVEL_LOW, LEVEL_POW)."""
    return look.get("level_low", LEVEL_LOW), LEVEL_POW


def level_at(d, n, k, curve=(LEVEL_LOW, LEVEL_POW)):
    """The broth's (or with EGG_LEVEL the egg's rim) height with k of n spoonfuls left: curve is (low, power)."""
    low, power = curve
    share = low + (1 - low) * ((k - 1) / max(n - 1, 1)) ** power
    return d["floor"] + (d["full"] - d["floor"]) * share


def floor_under(inner, r):
    """The inside's height at radius r on the pot's floor and lower wall."""
    for (r0, h0), (r1, h1) in zip(inner, inner[1:]):
        if r0 <= r <= r1 and r1 > r0:
            return h0 + (h1 - h0) * (r - r0) / (r1 - r0)
    return inner[0][1]  # past the curve (in the wall): the floor, and tuck_in brings the vertex in


def polar(name, radius, rings, segments, zf):
    """A disc of `rings` rings round a centre vertex, each vertex at height zf(x, y)."""
    bm = bmesh.new()
    centre = bm.verts.new((0.0, 0.0, zf(0.0, 0.0)))
    prev = None
    for k in range(1, rings + 1):
        rr = radius * k / rings
        ring = []
        for s in range(segments):
            a = 2 * math.pi * s / segments
            x, y = rr * math.cos(a), rr * math.sin(a)
            ring.append(bm.verts.new((x, y, zf(x, y))))
        for s in range(segments):
            s1 = (s + 1) % segments
            if prev is None:
                bm.faces.new((centre, ring[s], ring[s1]))
            else:
                bm.faces.new((prev[s], ring[s], ring[s1], prev[s1]))
        prev = ring
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def tuck_in(obj, inner):
    """Pulls every vertex in to the pot's inside (plus TUCK) at its own height, so a surface never pokes through."""
    for v in obj.data.vertices:
        r = math.hypot(v.co.x, v.co.y)
        lim = kit.radius_at(inner, v.co.z) + TUCK
        if r > lim:
            v.co.x *= lim / r
            v.co.y *= lim / r


def wall_film(name, inner, z0, z1, floor=False):
    """A film on the pot's inside from z0 up to z1 (from the floor's centre when floor), FILM_GAP off the glaze."""
    pts = [(kit.radius_at(inner, z0 + (z1 - z0) * i / FILM_STEPS) - FILM_GAP, z0 + (z1 - z0) * i / FILM_STEPS)
           for i in range(FILM_STEPS + 1)]
    if floor:
        fl = kit.floor_top(inner) + FILM_GAP
        pts = [(0.0, fl)] + [(r, max(z, fl)) for r, z in inner if z < z0] + pts
        pts = [(max(r - FILM_GAP, 0.0) if i else 0.0, z) for i, (r, z) in enumerate(pts)]
    return face_inward(kit.lathe(name, pts, POT_SEGMENTS), z1)


def face_inward(obj, z_top):
    """Turns a film's faces to look into the pot (toward the axis above z_top), as a MeshPart draws only front faces:
    a lathe of an open profile may face the glaze."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.normal_update()
    eye = mathutils.Vector((0.0, 0.0, z_top + 1.0))
    if sum(f.normal.dot(eye - f.calc_center_median()) * f.calc_area() for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def dome(bm, x, y, z, r, h, rings=BUBBLE_RINGS, segments=BUBBLE_SEGMENTS):
    """A domed bump of radius r and height h standing on the plane at (x, y, z), its rim a little under it."""
    rows = []
    for k in range(rings + 1):
        a = math.pi / 2 * k / rings
        if k == rings:
            rows.append([bm.verts.new((x, y, z + h))])
            continue
        rr = r * math.cos(a)
        rows.append([bm.verts.new((x + rr * math.cos(2 * math.pi * s / segments),
                                   y + rr * math.sin(2 * math.pi * s / segments),
                                   z - h * 0.15 + h * 1.15 * math.sin(a))) for s in range(segments)])
    for a_, b_ in zip(rows, rows[1:]):
        for s in range(segments):
            s1 = (s + 1) % segments
            if len(b_) == 1:
                bm.faces.new((a_[s], a_[s1], b_[0]))
            else:
                bm.faces.new((a_[s], a_[s1], b_[s1], b_[s]))


def _object(name, bm):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def _colour(ctx, spec):
    base, toward, share, value, sat = spec[:5]
    c = sh.rgb(ctx, base)
    if toward is not None:
        c = sh.blend(c, sh.rgb(ctx, toward), share)
    return sh.saturate(sh.tone(c, value), sat)


# ------------------------------------------------------------------------------------------- the broth

def broth_material(ctx, look, colour):
    mat = sh.new("Broth", colour, BROTH_ROUGH)
    cup.mottle(mat, sh.UNIT, RIPPLE[0] * 3, 0.08, sat=0.05)
    rough = BROTH_ROUGH
    if look.get("oil"):
        fin, cover = look["oil"]
        oil = cup.remap(mat, sh.cells(mat, OIL_FREQ), 0.0, cover, 1.0, 0.0, smooth=True)
        sh.base(mat, sh.mix(mat, oil, cup._base(mat), sh.blend(sh.rgb(ctx, fin), colour, OIL_BLEND)))
        rough = cup.remap(mat, oil, 0.0, 1.0, BROTH_ROUGH, OIL_ROUGH)
    if look.get("flecks"):
        fin, toward, share, value, sat, cover, freq = look["flecks"]
        fl = cup.remap(mat, sh.cells(mat, freq), 0.0, cover, 1.0, 0.0, smooth=True)
        sh.base(mat, sh.mix(mat, fl, cup._base(mat), _colour(ctx, (fin, toward, share, value, sat))))
    if not isinstance(rough, float):
        mat.node_tree.links.new(rough, cup.principled(mat).inputs["Roughness"])
    cup.bump(mat, cup.noise(mat, sh.UNIT, RIPPLE[0] * 6, detail=2.0), 1.0, RIPPLE[1] * 0.3, sh.UNIT)
    return mat


def film_material(ctx, look, name, colour, d, dried, n):
    """The wall film (dried, the scraped pot's residue): the glaze streaked with broth, a tide ring at the full level,
    and when dried fainter rings at each level the broth stood at and spoon scrapes through the residue. A look's
    "film" (strength, band) sets how much of the glaze its film covers."""
    strength, band, tone, stretch = look.get("film", (FILM_STRENGTH, STREAK_BAND, FILM_TONE, STREAK[1]))
    glaze = sh.rgb(ctx, POT_FINISH)
    mat = sh.new(name, glaze, FILM_ROUGH[1] if dried else FILM_ROUGH[0])
    streak = cup.noise(mat, sh.UNIT, STREAK[0], detail=3.0, stretch=(1.0, 1.0, stretch))
    cover = cup.remap(mat, streak, *band, 0.0, 1.0, smooth=True)
    tides = [d["full"]] + ([level_at(d, n, k, curve_of(look)) for k in range(1, n)] if dried else [])
    for i, z in enumerate(tides):
        band = cup.math_op(mat, "MULTIPLY", cup.height(mat, sh.UNIT, z - TIDE_BAND, z),
                           cup.height(mat, sh.UNIT, z + TIDE_BAND, z))
        cover = cup.math_op(mat, "MAXIMUM", cover, cup.math_op(mat, "MULTIPLY", band, 1.0 if i == 0 else 0.6))
    if dried:
        patch = cup.remap(mat, cup.noise(mat, sh.UNIT, RESIDUE[0], detail=4.0), RESIDUE[1] - 0.1, RESIDUE[1] + 0.1,
                          0.0, 1.0, smooth=True)
        low = cup.height(mat, sh.UNIT, d["floor"] + (d["full"] - d["floor"]) * 0.35, d["floor"])
        patch = cup.math_op(mat, "MULTIPLY", patch, low)
        scrape = cup.remap(mat, sh.wave(mat, SCRAPE[0], "RINGS", stretch=(1.0, 0.3, 0.0), distortion=2.0),
                           SCRAPE[1], SCRAPE[1] + 0.08, 0.0, 1.0)
        patch = cup.math_op(mat, "MULTIPLY", patch, scrape)
        cover = cup.math_op(mat, "MAXIMUM", cover, patch)
    dry = sh.tone(colour, 0.55 if dried else tone)
    sh.base(mat, sh.mix(mat, cup.math_op(mat, "MULTIPLY", cover, strength), cup._base(mat), dry))
    cup.bump(mat, cover, 1.0, 0.0006 if dried else 0.0002, sh.UNIT)
    return mat


def broth_stage(ctx, look, d, inner, n, k, mats, layout, lk):
    """The broth with k spoonfuls left: its surface, still bubbles, the solids still in it, and the wet wall above."""
    pot = ctx.values["Models"]["Pot"]
    bub = ctx.values["Models"]["Bubble"]
    z = level_at(d, n, k, curve_of(look))
    r_lvl = kit.radius_at(inner, z)
    off = mathutils.Vector((k * 1.7, 0.4, 0.0))

    def zf(x, y):
        rr = math.hypot(x, y)
        climb = MENISCUS[1] * max(0.0, 1 - (r_lvl - rr) / MENISCUS[0]) ** 2
        return z + climb + RIPPLE[1] * noise.noise(mathutils.Vector((x, y, 0.0)) * RIPPLE[0] + off)

    surf = polar(ctx.mesh_name("Broth", k), r_lvl + TUCK, BROTH_RINGS, BROTH_SEGMENTS, zf)
    tuck_in(surf, inner)
    surf.data.materials.append(mats["broth"])
    parts = [surf]
    rnd = kit.rng(ctx, "bubbles", k)
    bm = bmesh.new()
    share = (k / n) ** 0.5
    reach = bub["Reach"] * r_lvl
    for i in range(max(round(bub["Count"] * share), 2)):
        a, rr = rnd.uniform(0, 2 * math.pi), reach * math.sqrt(rnd.random())
        r = rnd.uniform(bub["Min"], bub["Max"])
        x, y = rr * math.cos(a), rr * math.sin(a)
        dome(bm, x, y, zf(x, y), r, r * BUBBLE_DOME)
    for i in range(round(FROTH * share)):
        a = rnd.uniform(0, 2 * math.pi)
        r = bub["Min"] * BUBBLE_FROTH * rnd.uniform(1.0, 2.0)
        rr = r_lvl - r * 1.5
        x, y = rr * math.cos(a), rr * math.sin(a)
        dome(bm, x, y, zf(x, y), r, r * BUBBLE_DOME)
    bubbles = _object(ctx.mesh_name("Bubbles", k), bm)
    bubbles.data.materials.append(mats["bubble"])
    parts.append(bubbles)
    keep = max(round(len(layout) * k / n), LEFT_LAST)
    for i, (kind, a, f, yaw, tilt) in enumerate(layout[:keep]):
        rnd_i = random.Random("%s/%d" % (ctx.id, i))
        for o in _solids.make(kind, lk, pot, rnd_i, "%sSolid%d" % (ctx.mesh_name(k), i)):
            parts.append(o)
            _place(o, a, f * r_lvl * SOLID_REACH, z, yaw, tilt * (SHEET_TILT if kind in SHEETS else 1.0), inner)
    parts += wall_bits(ctx, look, d, inner, n, k, lk)
    if k < n:
        film = wall_film(ctx.mesh_name("Film", k), inner, z - FILM_GAP * 4, d["full"] + FILM_ABOVE)
        film.data.materials.append(mats["film"])
        parts.append(film)
    return parts


def wall_bits(ctx, look, d, inner, n, k, lk):
    """The look's wall_bits still stuck to the wall with k spoonfuls left (see WALL_BIT_EVERY): each a sheet stood up
    against the inside, its curl following the wall."""
    pot = ctx.values["Models"]["Pot"]
    bits = look.get("wall_bits", [])
    out = []
    for j, kind in enumerate(bits):
        since = n - 1 - WALL_BIT_EVERY * j
        if not 1 <= k <= since:
            continue
        a = 2 * math.pi * (j + 0.5) / len(bits)
        z = level_at(d, n, since, curve_of(look)) + WALL_BIT_ABOVE
        o = _solids.make(kind, lk, pot, random.Random("%s/wall%d" % (ctx.id, j)), ctx.mesh_name("WallBit", k, j),
                         scale=WALL_BIT_SCALE)[0]
        geometry.apply_modifiers(o)
        # stand the sheet up (its curl toward -y), lean its top toward -y, then turn -y to face the axis at angle a
        stand = mathutils.Matrix.Rotation(math.radians(WALL_BIT_LEAN), 4, "X") @ mathutils.Matrix.Rotation(
            math.pi / 2, 4, "X")
        o.data.transform(mathutils.Matrix.Rotation(a - math.pi / 2, 4, "Z") @ stand)
        out_reach = max(v.co.x * math.cos(a) + v.co.y * math.sin(a) for v in o.data.vertices)
        rr = kit.radius_at(inner, z) - FILM_GAP * 2 - out_reach
        o.location = (rr * math.cos(a), rr * math.sin(a), z)
        out.append(o)
    return out


def _place(o, a, rr, level, yaw, tilt, inner):
    """Sets a solid afloat at polar (a, rr): turned by yaw, leaning by tilt, sunk SINK of its height under level, or
    resting on the floor when the broth is too shallow to float it."""
    lo = min(v.co.z for v in o.data.vertices)
    hi = max(v.co.z for v in o.data.vertices)
    h = hi - lo
    afloat = level - SINK * h - lo
    resting = floor_under(inner, rr) - lo + h * REST_LIFT
    o.location = (rr * math.cos(a), rr * math.sin(a), max(afloat, resting))
    o.rotation_euler = (math.radians(tilt), math.radians(tilt * 0.5), math.radians(yaw))


def layout(ctx, look):
    """The full pot's solids: [(kind, angle, radius share, yaw, tilt)], in the order the spoon takes them (last
    first), seeded by the item so every stage agrees."""
    rnd = kit.rng(ctx, "solids")
    kinds = [kind for kind, count in look["solids"] for _ in range(count)]
    rnd.shuffle(kinds)
    pts = kit.scatter(rnd.random(), len(kinds), 1.0, SOLID_GAP)
    out = []
    for kind, (x, y) in zip(kinds, pts):
        out.append((kind, math.atan2(y, x), math.hypot(x, y), rnd.uniform(0, 360), rnd.uniform(-TILT, TILT)))
    return out


def scraped(ctx, look, d, inner, n, mats, lk):
    """s0: the dried residue over the floor and wall up to the tide ring, and the bits stuck in it."""
    pot = ctx.values["Models"]["Pot"]
    film = wall_film(ctx.mesh_name("Residue", 0), inner, d["floor"], d["full"] + FILM_ABOVE, floor=True)
    film.data.materials.append(mats["residue"])
    parts = [film]
    rnd = kit.rng(ctx, "leftovers")
    for i, kind in enumerate(look["leftovers"]):
        a, f = rnd.uniform(0, 2 * math.pi), rnd.uniform(0.1, 0.55)
        rr = f * kit.radius_at(inner, d["floor"] + TUCK)
        for o in _solids.make(kind, lk, pot, random.Random("%s/left%d" % (ctx.id, i)), ctx.mesh_name("Left", i)):
            parts.append(o)
            _place(o, a, rr, d["floor"], rnd.uniform(0, 360), 0.0, inner)
    return parts


# ------------------------------------------------------------------------------------------- the egg

def egg_material(ctx, look, colour, d):
    """The steamed egg: a golden skin browned toward the wall with fine cracks, the spongy inside where scooped (the
    `cut` attribute), sesame and scallion are their own pieces."""
    skin = colour
    inside = sh.blend(colour, sh.rgb(ctx, INSIDE_TOWARD), INSIDE_MIX)
    mat = sh.new("Egg", skin, EGG_ROUGH)
    cut = mat.node_tree.nodes.new("ShaderNodeAttribute")
    cut.attribute_name = "cut"
    cutf = cut.outputs["Fac"]
    crack = cup.crackle(mat, sh.UNIT, CRACK[0], CRACK[1])
    pore = cup.remap(mat, sh.cells(mat, PORE[0]), 0.0, PORE[1], 1.0, 0.0, smooth=True)
    col = sh.mix(mat, cup.math_op(mat, "MULTIPLY", crack, CRACK[2]), skin, sh.tone(skin, CRACK[3]))
    col = sh.mix(mat, cutf, col, sh.mix(mat, cup.math_op(mat, "MULTIPLY", pore, PORE[2]), inside,
                                         sh.tone(inside, PORE[3])))
    sh.base(mat, col)
    edge = cup.height(mat, sh.UNIT, d["egg_full"] + (d["crown"] - d["egg_full"]) * EDGE_BROWN[0], d["egg_full"])
    cup.shift(mat, cup.math_op(mat, "MULTIPLY", edge, cup.math_op(mat, "SUBTRACT", 1.0, cutf)), value=EDGE_BROWN[1],
              sat=EDGE_BROWN[2])
    cup.mottle(mat, sh.UNIT, EGG_MOTTLE[0], EGG_MOTTLE[1])
    relief = sh.mix(mat, cutf, cup.math_op(mat, "SUBTRACT", 1.0, crack), cup.math_op(mat, "SUBTRACT", 1.0, pore))
    cup.bump(mat, relief, 1.0, EGG_RELIEF, sh.UNIT)
    return mat


def egg_stage(ctx, d, inner, n, k, mats, lk):
    """The egg with k spoonfuls left: the risen dome sunk toward the floor as it is eaten (the egg clinging to the
    wall stays higher), and the spoon's craters from the last spoonfuls, their torn insides paler and spongy."""
    r_in = d["neck_in"]
    off = mathutils.Vector(EGG_OFF)
    rnd = kit.rng(ctx, "scoops")
    craters = []  # (x, y, stage made, radius share)
    for j in range((n - 1) * SCOOPS_PER):
        a = math.radians(SCOOP_TURN * j)
        f = rnd.uniform(*SCOOP_REACH)
        craters.append((f * r_in * math.cos(a), f * r_in * math.sin(a), n - 1 - j // SCOOPS_PER))
    cuts = {}

    def env(x, y, kk):
        rr = math.hypot(x, y)
        share = (level_at(d, n, kk, EGG_LEVEL) - d["floor"]) / (d["full"] - d["floor"])
        cling = CLING[0] * max(0.0, (rr / r_in - CLING[1]) / (1 - CLING[1])) * (1 - share)
        return d["floor"] + (dome_z(d, x, y) - d["floor"]) * share + cling

    def zf(x, y):
        top = dome_z(d, x, y)
        z = env(x, y, k) if k < n else top
        for cx, cy, kk in craters:
            if k <= kk < k + SCOOP_LAST:
                bottom = env(cx, cy, kk) - SCOOP_DEPTH
                z = min(z, bottom + ((x - cx) ** 2 + (y - cy) ** 2) / (2 * SCOOP_R))
        # torn where the spoon has been; the egg left on the wall is the side that cooked against the pot (skin)
        cut = z < top - CUT_EPS and math.hypot(x, y) < r_in * CLING[1]
        if cut:
            z += TORN * noise.noise(mathutils.Vector((x, y, 1.0)) * TORN_FREQ + off)
        cuts[(round(x, 6), round(y, 6))] = 1.0 if cut else 0.0
        return max(z, floor_under(inner, math.hypot(x, y)) + TUCK)

    egg = polar(ctx.mesh_name("Egg", k), r_in + TUCK, EGG_RINGS, EGG_SEGMENTS, zf)
    attr = egg.data.attributes.new("cut", "FLOAT", "POINT")
    for i, v in enumerate(egg.data.vertices):
        attr.data[i].value = cuts.get((round(v.co.x, 6), round(v.co.y, 6)), 0.0)
    tuck_in(egg, inner)
    if k <= len(PATCH_KEEP):
        _tear(egg, r_in, PATCH_KEEP[k - 1], off)
    egg.data.materials.append(mats["egg"])
    parts = [egg]
    if k <= EGG_FILM_FROM:
        film = wall_film(ctx.mesh_name("EggFilm", k), inner, d["floor"], level_at(d, n, k, EGG_LEVEL), floor=True)
        film.data.materials.append(mats["egg_film"])
        parts.append(film)
    rnd = kit.rng(ctx, "garnish")
    pot = ctx.values["Models"]["Pot"]
    for i in range(GARNISH):
        a, f = rnd.uniform(0, 2 * math.pi), math.sqrt(rnd.random()) * 0.8
        x, y = f * r_in * math.cos(a), f * r_in * math.sin(a)
        if zf(x, y) < dome_z(d, x, y) - 1e-4:
            continue  # eaten
        if i % GARNISH_GREEN == 0:
            o = _solids.make("scallion", lk, pot, random.Random("%s/g%d" % (ctx.id, i)), ctx.mesh_name("Green", k, i),
                             scale=GARNISH_SCALE)[0]
        else:
            o = geometry.sphere(ctx.mesh_name("Seed", k, i), 1.0, segments=8)
            geometry.apply_modifiers(o)
            o.data.transform(mathutils.Matrix.Diagonal((*SEED_SHAPE, 1.0)))
            o.data.materials.append(lk["seed"])
        o.location = (x, y, zf(x, y))
        o.rotation_euler = (0.0, 0.0, rnd.uniform(0, math.pi))
        parts.append(o)
    return parts


def _tear(egg, r_in, keep, off):
    """Tears the egg surface open, keeping `keep` of its vertices (by a patch noise lifted toward the wall, so the egg
    clinging to the wall goes last): faces touching a dropped vertex go, and each patch's torn edge drops PATCH_EDGE
    as a skirt, marked cut (the paler spongy inside)."""
    bm = bmesh.new()
    bm.from_mesh(egg.data)
    cut = bm.verts.layers.float.get("cut")
    shift = mathutils.Vector((off.x + 7.0, off.y - 3.0, 2.0))

    def mask(v):
        rr = math.hypot(v.co.x, v.co.y) / r_in
        return noise.noise(mathutils.Vector((v.co.x, v.co.y, 0.0)) * PATCH_FREQ + shift) + PATCH_WALL * rr

    vals = sorted(mask(v) for v in bm.verts)
    thresh = vals[min(int(len(vals) * (1 - keep)), len(vals) - 1)]
    gone = [f for f in bm.faces if any(mask(v) < thresh for v in f.verts)]
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    rim = [e for e in bm.edges if e.is_boundary]
    for v in {v for e in rim for v in e.verts}:
        v[cut] = 1.0
    ext = bmesh.ops.extrude_edge_only(bm, edges=rim)
    for v in [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]:
        v.co.z -= PATCH_EDGE
        v[cut] = 1.0
    bm.normal_update()
    if sum(f.normal.z * f.calc_area() for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(egg.data)
    bm.free()


def egg_film_material(ctx, colour):
    """The custard film the last spoonfuls leave over the floor and low wall: pale and wet, broken where the spoon
    scraped through to the glaze."""
    glaze = sh.blend(sh.rgb(ctx, POT_FINISH), sh.rgb(ctx, POT_WARM[0]), POT_WARM[1])
    film = sh.saturate(sh.tone(sh.blend(colour, sh.rgb(ctx, INSIDE_TOWARD), CRUST_PALE[0]), CRUST_PALE[1]),
                       CRUST_PALE[2])
    mat = sh.new("EggFilm", glaze, GLAZE_ROUGH[0])
    thresh, rough, soft = EGG_FILM
    cover = cup.remap(mat, cup.noise(mat, sh.UNIT, CRUST_PATCH[0], detail=2.0), thresh - soft, thresh + soft, 1.0,
                      0.0, smooth=True)
    sh.base(mat, sh.mix(mat, cover, glaze, film))
    mat.node_tree.links.new(cup.remap(mat, cover, 0.0, 1.0, GLAZE_ROUGH[0], rough),
                            cup.principled(mat).inputs["Roughness"])
    cup.bump(mat, cover, 1.0, EGG_RELIEF * 0.5, sh.UNIT)
    return mat


def crust_material(ctx, colour, d):
    """The egg left cooked onto the pot: pale torn patches up the wall, a ring where the egg's top stood, the floor
    scraped nearly clean; the glaze shows (and keeps its sheen) wherever the crust is gone."""
    glaze = sh.blend(sh.rgb(ctx, POT_FINISH), sh.rgb(ctx, POT_WARM[0]), POT_WARM[1])
    crust = sh.saturate(sh.tone(sh.blend(colour, sh.rgb(ctx, INSIDE_TOWARD), CRUST_PALE[0]), CRUST_PALE[1]),
                        CRUST_PALE[2])
    mat = sh.new("EggCrust", glaze, GLAZE_ROUGH[0])
    freq, thresh, soft = CRUST_PATCH
    patch = cup.remap(mat, cup.noise(mat, sh.UNIT, freq, detail=2.0), thresh - soft, thresh + soft, 0.0, 1.0,
                      smooth=True)
    depth = d["egg_full"] - d["floor"]
    wall = cup.height(mat, sh.UNIT, d["floor"] + depth * CRUST_CLEAN, d["floor"] + depth * (CRUST_CLEAN + 0.2))
    bits = cup.noise(mat, sh.UNIT, freq * CRUST_FLOOR_BITS[0], detail=1.0)
    floor_bits = cup.remap(mat, bits, CRUST_FLOOR_BITS[1] - soft, CRUST_FLOOR_BITS[1] + soft, 0.0, 1.0, smooth=True)
    cover = cup.math_op(mat, "MAXIMUM", cup.math_op(mat, "MULTIPLY", patch, wall),
                        cup.math_op(mat, "MULTIPLY", floor_bits, cup.math_op(mat, "SUBTRACT", 1.0, wall)))
    ring = cup.math_op(mat, "MULTIPLY", cup.height(mat, sh.UNIT, d["egg_full"] - CRUST_RING, d["egg_full"]),
                       cup.height(mat, sh.UNIT, d["egg_full"] + CRUST_RING, d["egg_full"]))
    cover = cup.math_op(mat, "MAXIMUM", cover, ring)
    sh.base(mat, sh.mix(mat, cover, glaze, crust))
    cup.mottle(mat, sh.UNIT, EGG_MOTTLE[0], EGG_MOTTLE[1])
    rough = cup.remap(mat, cover, 0.0, 1.0, GLAZE_ROUGH[0], FILM_ROUGH[1])
    mat.node_tree.links.new(rough, cup.principled(mat).inputs["Roughness"])
    cup.bump(mat, cover, 1.0, EGG_RELIEF, sh.UNIT)
    return mat


def egg_crust(ctx, d, inner, mats):
    """The egg's s0: the crust over the pot's inside, from the floor's centre up past the ring at the full level."""
    film = wall_film(ctx.mesh_name("Crust", 0), inner, d["floor"], d["egg_full"] + CRUST_RING + FILM_ABOVE, floor=True)
    film.data.materials.append(mats["crust"])
    return [film]


# ------------------------------------------------------------------------------------------- the item

def build(ctx, look):
    n = stages(ctx)
    d = pot_dims(ctx)
    if look["kind"] == "egg":
        egg_dims(ctx, d)
    pot, inner = make_pot(ctx, d)
    out = [pot]
    ctx.keep_part(STEW_PART, show=False)
    colour = _colour(ctx, look["broth"])
    lk = _solids.looks(ctx, colour, look.get("stain", 0.0))
    mats = {}
    if look["kind"] == "broth":
        mats["broth"] = broth_material(ctx, look, colour)
        mats["bubble"] = sh.new("Bubble", sh.tone(colour, BUBBLE_LIGHT), OIL_ROUGH)
        mats["film"] = film_material(ctx, look, "WetFilm", colour, d, False, n)
        mats["residue"] = film_material(ctx, look, "Residue", colour, d, True, n)
        lay = layout(ctx, look)
    else:
        mats["egg"] = egg_material(ctx, look, colour, d)
        mats["crust"] = crust_material(ctx, colour, d)
        mats["egg_film"] = egg_film_material(ctx, colour)
    for k in range(n, -1, -1):
        stage = "%s%d" % (STAGE_PREFIX, k)
        if k == 0:
            parts = scraped(ctx, look, d, inner, n, mats, lk) if look["kind"] == "broth" else egg_crust(ctx, d, inner, mats)
        elif look["kind"] == "broth":
            parts = broth_stage(ctx, look, d, inner, n, k, mats, lay, lk)
        else:
            parts = egg_stage(ctx, d, inner, n, k, mats, lk)
        obj = geometry.join(ctx.mesh_name(stage), parts) if len(parts) > 1 else parts[0]
        obj.name = obj.data.name = ctx.mesh_name(stage)
        fresh_uv(obj)
        shade(obj)
        out.append(ctx.tag(obj, ROLE_SOLID, stages=[stage], maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS]))
    return out


# ------------------------------------------------------------------------------------------- morsels

DISHES = {"DoenjangJjigae": "stew_doenjang_jjigae", "KimchiJjigae": "stew_kimchi_jjigae",
          "GyeranJjim": "stew_gyeran_jjim"}
EGG_BITE = "egg"  # a LOOK["bite"] entry: a spoonful of the steamed egg (the others are table/_solids KINDS)
BITE_EGG = (0.6, 0.75)  # a spoonful of egg: radius over the pot's TofuSize, height over that radius
BITE_SINK = 0.35  # a piece laid on the one under it sinks this share of its height into it: one closed solid
BITE_SINK_THIN = 0.15  # a thin slice on top (a scallion ring) sinks less, so it shows
THIN = ("zucchini", "onion", "scallion", "chili_green", "chili_red")
# The custard: a steamed egg's inside, which the plated spoonfuls and a held bite show (the pot shows its browned
# skin): the stew's egg toward Ceramic by this share, value and saturation scales, glossy, its air pockets faint.
CUSTARD = (0.45, 1.05, 0.8, 0.22, -0.04)
BITE_DRAPE = {"kimchi"}  # sheets laid arched over what is under them (a kimchi leaf folded over the pork)
BITE_TURN = 35.0  # degrees a piece on top turns at most against the one under it


def fresh_uv(obj):
    """Drops the UVs a joined mesh carries from some of its parts (the rest would sit at 0, 0), so the pipeline's smart
    UV lays every face."""
    while obj.data.uv_layers:
        obj.data.uv_layers.remove(obj.data.uv_layers[0])
    return obj


def _dish_look(food):
    return importlib.import_module("table." + DISHES[food]).LOOK


def stack(kinds, lk, pot, rnd, name, scale=1.0, thick=1.0):
    """The solids `kinds` (table/_solids KINDS, or EGG_BITE) laid one on another, bottom to top, each turned a little
    and sunk BITE_SINK into the one under it, joined into one closed piece: centred on x and y, resting on z 0. A
    sheet's thickness is scaled by `thick`."""
    parts, top = [], 0.0
    for i, kind in enumerate(kinds):
        part = "%sPart%d" % (name, i)
        if kind == EGG_BITE:
            r = pot["TofuSize"] * BITE_EGG[0] * scale
            o = _solids.scoop(part, r, r * BITE_EGG[1], lk[_solids.EGG], rnd)
        else:
            o = _solids.make(kind, lk, pot, rnd, part, scale=scale, thick=thick)[0]
        geometry.apply_modifiers(o)
        turn = math.radians(rnd.uniform(-BITE_TURN, BITE_TURN)) if parts else 0.0
        o.data.transform(mathutils.Euler((math.pi if kind in BITE_DRAPE else 0.0, 0.0, turn)).to_matrix().to_4x4())
        lo = min(v.co.z for v in o.data.vertices)
        hi = max(v.co.z for v in o.data.vertices)
        sink = BITE_SINK_THIN if kind in THIN else BITE_SINK
        o.data.transform(mathutils.Matrix.Translation((0.0, 0.0, (top - sink * (hi - lo) if parts else 0.0) - lo)))
        top = max(top, max(v.co.z for v in o.data.vertices))
        parts.append(o)
    obj = geometry.join(name, parts) if len(parts) > 1 else parts[0]
    obj.name = obj.data.name = name
    vs = [v.co for v in obj.data.vertices]
    lo = [min(c[i] for c in vs) for i in range(3)]
    hi = [max(c[i] for c in vs) for i in range(3)]
    obj.data.transform(mathutils.Matrix.Translation((-(lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, -lo[2])))
    return obj


def morsel_piece(ctx, food, name):
    """One held bite of the stew serving `food`; see the module header."""
    look = _dish_look(food)
    colour = _colour(ctx, look["broth"])
    lk = _solids.looks(ctx, colour, look.get("bite_stain", look.get("stain", 0.0)))
    if look["kind"] == "egg":
        lk[_solids.EGG] = custard(ctx, look)
    obj = stack(look["bite"], lk, ctx.values["Models"]["Pot"], random.Random("bite/" + food), name,
                thick=look.get("bite_thick", 1.0))
    bake.ensure_uv(fresh_uv(obj))
    return obj


def morsel_inside(ctx, food):
    """The material of a bitten face of that stew's morsel: its inside, which the broth has not stained."""
    look = _dish_look(food)
    key = look["bite_inside"]
    if key == EGG_BITE:
        return custard(ctx, look)
    return _solids.material(ctx, key, None, 0.0)


def custard_colour(ctx, look):
    """The custard's colour (CUSTARD) from a stew look's egg colour."""
    toward, value, sat = CUSTARD[:3]
    return sh.saturate(sh.tone(sh.blend(_colour(ctx, look["broth"]), sh.rgb(ctx, INSIDE_TOWARD), toward), value), sat)


def custard(ctx, look):
    """The custard's material: pale, glossy, faint air pockets."""
    return _solids.material(ctx, _solids.EGG, custard_colour(ctx, look), 0.0, rough=CUSTARD[3], pore=CUSTARD[4])
