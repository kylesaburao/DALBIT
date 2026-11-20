"""The drink vessels of brief 72 item 18 (m8's family): the straight glasses (highball, tall, rocks), the footed vessels
(coupe, stemmed glass, brass bowl, celadon cup) and the pourers (brass kettle, celadon pot). Each builder mirrors its
FoodDrinks constructor (straightGlass, stemmedVessel, pourer) and reads the same Kit.Food.Models values from the dump
(ctx.values["Models"][key]), following the smooth curve the parts' slices step along. Forms are the kit's lathe and
m5's glassware (table/_glassware.py); glass, condensation, films and drops are m5's looks (table/_glass_look.py); brass,
celadon, ice and the drinks' residues are here. Blender axes (z up), studs, origin at the foot centre.

    straight_glass(ctx, key, film, flutes, segments)  the glass, its drink, its ice (cubes or a crescent), a glow stick
                                                      when the dump has one, the stage overlays and the last film
    footed(ctx, key, ware, film, segments)            a foot (and stem) under a curved bowl, its drink per stage, the
                                                      stage overlays, the last film or residue
    pourer(ctx, key, ware, handle, segments)          a closed body with lid, spout and handle, its unseen drink, the
                                                      stage overlays (condensation, a drip at the spout)

Meshes shared by the drink variants of one vessel (highball_glass and highball_glass_blue_hour) are the same uploads:
the body (own_maps), the drink (its look per item in the manifest), the ice and the neutral overlays (one atlas
under the module's NAME). What carries a drink's colour on a glass is its last film, its own upload per item (`film`
names it), as m5's beer_glass does. Single-drink vessels (bowl, cup, kettle, pot) bake their drink's residue into the
atlas.

Stage details (brief 72 item 10): cold glasses bead with condensation up to the level, thinning as the drink warms and
leaving a low band when empty; a sipped glass keeps a lip smudge and drops on the drained wall; a fizzy drink's
bubbles cling inside the glass and film its surface, thinning as it goes flat; ice floats breaking the surface, then
settles and melts smaller stage by stage; opaque brass and celadon never show the level from outside: the brass bowl
is wet only inside (makgeolli's milky coat and rings, the lees on the floor), the brass kettle sweats beads all over
its belly, thinning as it warms; barley tea leaves tide lines, a last pool and a grain or two; a pourer drips at its
spout once poured and keeps a dried trail, and a run down its belly under the spout grows with each pour."""
import math
import random
from collections import namedtuple

import bmesh
import bpy
import mathutils
from mathutils import noise

from items import _cup_kit as ck
from lib import frames, geometry, materials
from lib.table_ctx import (MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS, ROLE_GLOW, ROLE_LIQUID,
                           ROLE_SOLID)
from table import _glass_look as look
from table import _glassware as gw
from table import _kit as kit

UNIT = look.UNIT  # patterns are written in studs
SEGMENTS = 64  # round the axis for a glass or bowl; item modules may pass fewer (or a multiple of 4 x flutes)
FILL_GAP = 0.002  # studs between a drink and its vessel
WET_OFF = 0.0012  # studs an overlay stands off its surface
FILM_T = 0.003  # studs, a last film's depth
GLASS_ROUGH = materials.SURFACE["Glass"][0]
SHELL_RINGS = 12  # rings along an overlay on a curved wall, so it follows the curve instead of cutting its chords

# ware: what a vessel is made of, which picks its body look and its stage details
WARE_GLASS = "glass"
WARE_BRASS = "brass"
WARE_CELADON = "celadon"
WARES = (WARE_GLASS, WARE_BRASS, WARE_CELADON)
CHILLED = {WARE_GLASS: True, WARE_BRASS: True, WARE_CELADON: False}  # cocktails and makgeolli cold, barley tea hot

# ---- the straight glasses
BASE_WALL = 1.4  # the wall at the floor over the wall at the lip
FLUTE_REACH = 0.85  # a fluted base's ribs climb to this share of the base's height
FLUTE_DEPTH = 0.35  # a flute's depth, a share of the wall
COLD_GLASS = 0.45  # condensation density on a full iced glass, thinning with the level; light enough that
# look.condensation draws none of its long runs (judged as streaks over the drink's highlight: the likely cause)
FIZZ = 0.55  # a fizzy drink's bubbles on a full glass, a share of the bubble cells; it goes flat to FLAT of it
FLAT = 0.35
FIZZ_FREQ = (70.0, 150.0)  # bubble cells a stud: a few larger bubbles among many fine ones
FIZZ_R = 0.32  # a bubble's radius, a share of its cell
FIZZ_TOP = 1.4  # the surface's film of bubbles over the wall's density
COLD_STEM = 0.35  # on a chilled stemmed glass (no ice, a thinner chill)
LEFT = 0.15  # the band of condensation left on an empty glass, a share of the drink's height
CLING = 0.12  # density of the drops left on a drained wall
SMUDGE = (0.6, 3.0, 0.35)  # a sipped rim's smudge: its arc's half angle (radians), its band's height in lip
# thicknesses, its opacity
SMUDGE_AT = 0.0  # radians round the axis from Blender +x (the item's front, as m5's labels face)
# ---- ice
ICE_BEVEL = 0.12  # a fresh cube's edge round, a share of its edge
ICE_MELT = 0.3  # how much of a cube's edge has melted by the empty stage
ICE_ROUND = 0.25  # extra edge round a fully melted cube gains, a share of its edge
ICE_TILT = 22.0  # degrees, the most a settled cube leans on the empty stage
ICE_WOBBLE = 0.04  # a melted cube's surface wander, a share of its edge
ICE_ROUGH = 0.12  # wet ice: glossy, a little softer than glass
ICE_GAP = 0.004  # studs kept between ice and the glass's inside
# the top cube in a drink: an opaque drink hides all of it but what breaks the surface, so it floats canted with this
# share of its height out of the drink (as high as the rim allows), canted up to ICE_CANT degrees so it reads as a cube
ICE_PROUD = 0.5
ICE_CANT = 20
CRESCENT_STEPS = 24  # sections along the crescent of ice
CRESCENT_SIDES = 16  # round each section
CRESCENT_SQUARE = 3.0  # a fresh crescent's section: a superellipse this square (2 is an ellipse)
CRESCENT_DIP = 0.3  # the share of the crescent's foot thickness dipped in the drink: the opaque drink hides none of
# its curve (any deeper and only its two horns show)
CRESCENT_YAW = 35.0  # degrees it turns about the axis from the parts' side-on plane, so the front views see its curve
FROST = (0.45, -0.6, 0.55)  # a frosted moon of ice: its colour's value and saturation shifts, its roughness; opaque
# ---- the footed vessels
BOWL_RINGS = 28  # rings up a bowl's curve
BOWL_EASE = 1.6  # rings crowd toward the bowl's foot, where it curves most
BOTTOM_THICK = 1.5  # a stemmed glass's bowl is this much thicker at its foot than at its rim
KNOP = 1.6  # where a stem meets its bowl: the bowl's radius there over the stem's
# a stem from the foot up, as (radius over the stem's, height share of the stem): a domed foot rising into a slim
# stem that thins at its waist and swells into the bowl
STEM_SHAPE = ((3.2, 0.0), (2.0, 0.05), (1.25, 0.16), (1.0, 0.32), (0.88, 0.6), (1.0, 0.86), (1.2, 0.97))
FOOT_KICK = 0.35  # a glass foot's underside rises this share of its thickness at the centre
RECESS = 0.4  # a footed bowl's underside, inside its foot ring, sits this share of the ring's height up
FOOT_IN = 0.78  # a foot ring's inside radius over its outside
FILLET = 0.6  # a bowl's inside floor fillet, a share of its wall
LIQ_RINGS = 10  # rings up a staged drink
LIQ_EASE = 1.4  # crowding toward its bottom, where a round bowl curves most
BEAD_METAL = 1.6  # bead size on the brass over the house size
POOL = 0.006  # studs, the lees or tea left on an empty bowl's floor
COAT = (0.06, 0.0)  # the opacity of the drink's film on a drained wall: makgeolli a faint even tint, barley tea none
LEES = (0.95, 0.1, 0.12)  # settled lees: a film over this share of the floor's radius, barely uneven from this
# opacity to that, so the brass shows through it evenly
TIDE_W = 0.002  # studs, the half height of a tide line where the level stood
# a tide line: its opacity scale, its solid half height and soft fade over TIDE_W: barley tea's on celadon, and
# makgeolli's on brass (faint and soft, so it never reads as a bright ring)
TIDE = (1.0, 0.5, 1.0)
TIDE_ON_BRASS = (0.3, 0.3, 2.5)
GRAINS = 2  # roasted barley grains left in an empty tea cup
GRAIN = (0.007, 0.0035)  # studs, a grain's half length and half width
# ---- the pourers
TUCK = 0.94  # a pourer's belly tucks in to this share of its lowest slice at the foot
CURVE_STEPS = 4  # points of the smooth body between two slices' midpoints
SEAT = 1.5  # the opening's seat under the lid, in walls
LID_FLANGE = 0.92  # the lid's flange (down into the opening) over the opening's radius
SPOUT_RINGS = 20
SPOUT_TAPER = (1.35, 0.8)  # the spout's radius at its root and at its tip, over the parts rod's
SPOUT_WALL = 0.28  # the mouth's wall, a share of the tip radius
SPOUT_DEPTH = 0.15  # how far the hollow mouth reaches back, a share of the spout's length
STRETCH = (0.5, 2.0)  # the bounds a spout's stretch is searched in (its In->Out line's length over the parts')
BISECT = 40  # bisection steps: far finer than a stud's thousandth over that range
TUBE_SIDES = 20
HANDLE_RINGS = 28
STRAP = (0.8, 1.35)  # a pot's strap handle: its thickness and width over the parts rod's radius
EMBED = 0.06  # a loop handle's ends run on this share of its sweep into the body
LUG_SIZE = 1.2  # a bail's lug over the parts lug
DRIP = 0.35  # a drop at the spout's mouth, a share of the tip radius
RUN = 0.55  # a drip's trail runs back along this share of the spout's underside
TRAIL = 0.12  # the trail's radius, a share of the tip radius
COLD_KETTLE = 0.35  # beads on a full chilled kettle's belly, a share of the bead cells; they thin as it warms
DRY_TRAIL = 0.6  # a dried trail's radius over a wet one's
RUN_W = 0.6  # the run down a pourer's belly: its half width at the root, a share of the spout's tip radius
RUN_TAPER = 0.45  # it narrows by this share toward its foot, which swells into a bead RUN_BEAD times its root width
RUN_BEAD = 1.2
RUN_REACH = 0.85  # after the last pour it reaches this share of the way from under the spout's root to the foot
RUN_ALPHA = (0.5, 0.28)  # its opacity: fresh (wet, glossy) and dried (a thin matte film)
RUN_SOFT = 0.55  # its edge fades from this share of its half width out
# a pale drink (makgeolli) on brass: its colour's value and saturation shifts (a warm milky off-white, the drop at the
# spout too), the run's opacity fresh and dried over RUN_ALPHA's, its edge fading from `soft` of its half width out,
# a dried run's width over a fresh one's, the hanging drop's size over DRIP's (so it shows at the tip), and what is
# left dried: no milk, a dull stain in the brass's own colour moved this much in value (the run and the spout's trail)
Pale = namedtuple("Pale", "value sat fresh dried soft dried_w drop stain")
PALE_ON_BRASS = Pale(-0.08, 0.35, 0.6, 0.3, 0.2, 0.6, 1.8, -0.3)
BEAD_FREQ = (55.0, 120.0)  # bead cells a stud on chilled brass (over BEAD_METAL): a few large beads among small ones
BEAD_R = (0.18, 0.42)  # a bead's radius range, a share of its cell
BEAD_CROWD = (0.05, 0.45, 0.8)  # beads low on the belly over those at the shoulder, and the band of the belly's
# height (shares from foot to shoulder) they rise across: the bead mass sits under the shoulder

Footed = namedtuple("Footed", "vessel heel lip foot_top")


# ---------------------------------------------------------------- dump and Kit reads

def models(ctx, key):
    """Kit.Food.Models[key] as the dump carries it."""
    return ctx.values["Models"][key]


def finish_of(ctx, *names):
    """The finish of the first piece (first stage) called one of `names`."""
    for n in names:
        found = ctx.find(n)
        if found:
            return found[0]["finish"]
    raise KeyError("%s: none of %s in the dump" % (ctx.id, ", ".join(names)))


def rgb_of(ctx, finish):
    return ctx.finishes[finish]["rgb"]


def parts_rim(ctx):
    """The parts' outline round the axis as one radius: the mean of the first stage's box half widths along x and z. A
    lip ring of LipN blocks is a polygon whose box meets its flats on one axis and its corners on the other when LipN
    is not a multiple of 4; a turned rim between the two misses each by half their difference."""
    box = ctx.stage(ctx.stages[0])["box"]
    return (box["max"][0] - box["min"][0] + box["max"][2] - box["min"][2]) / 4


def level_token(stage):
    """A stage's token in an upload name: Level and the stage's count ("shots8" -> "Level8"), so no name carries a
    stage prefix such as Shots (rules.md "Asset names": name the vessel, never the drink)."""
    digits = "".join(c for c in stage if c.isdigit())
    assert digits, "stage %r has no count" % stage
    return "Level" + digits


def rng(ctx, *keys):
    """A Random seeded by the module's NAME and keys: the drink variants of one vessel (one NAME) build the same
    shapes, so the uploads they share hash equal (kit.rng seeds by the item id, which differs between them)."""
    return random.Random("/".join([ctx.name] + [str(k) for k in keys]))


def drink_rgb(ctx):
    return ctx.liquid_piece()["resolved"]["rgb"]


def stages(ctx, bottom=None):
    """([(stage, value, level)], the first stage's value): the drink's top at each stage, from the dump; with
    `bottom`, for a drink mesh that starts lower than the parts' Liquid (a round bowl's), up to the same full top."""
    lv = gw.levels(ctx)
    if bottom is not None:
        top = gw.span(ctx)[1]
        lv = [(s, val, bottom + (top - bottom) * val) for s, val, _ in lv]
    return lv, lv[0][1]


# ---------------------------------------------------------------- lines and forms

def smooth_line(points, steps):
    """A Catmull-Rom curve through points [(r, y)], `steps` segments between neighbours, both ends kept."""
    out = []
    n = len(points)
    for i in range(n - 1):
        p0, p1, p2, p3 = points[max(i - 1, 0)], points[i], points[i + 1], points[min(i + 2, n - 1)]
        for k in range(steps):
            t = k / steps
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t +
                                    (3 * b - a - 3 * c + d) * t ** 3) for a, b, c, d in zip(p0, p1, p2, p3)))
    out.append(points[-1])
    return out


def inset(line, wall_of):
    """The ascending line [(r, y)] (a wall's outside) moved in along its normal by wall_of(share along it) studs."""
    out = []
    n = len(line)
    for i, (r, y) in enumerate(line):
        a, b = line[max(i - 1, 0)], line[min(i + 1, n - 1)]
        dr, dy = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(dr, dy) or 1.0
        w = wall_of(i / max(n - 1, 1))
        out.append((r - w * dy / ln, y + w * dr / ln))
    return out


def ascending(line):
    """The line's points whose height climbs, so kit.radius_at reads it."""
    out = [line[0]]
    for p in line[1:]:
        if p[1] > out[-1][1]:
            out.append(p)
    return out


def _to_world(obj, matrix):
    obj.data.transform(matrix)
    obj.data.update()
    return obj


def tube(name, path, rings, side, sides=TUBE_SIDES):
    """A swept tube round path(t) (Blender points, t 0..1), one ring per (t, rn, rb): its half widths in the path's
    plane (rn) and across it (rb, along `side`, the plane's normal). Both ends close with a fan to their ring's centre,
    so a ring list that turns back along the path (a hollow mouth) still makes one closed surface. Surface UVs."""
    side = mathutils.Vector(side).normalized()
    dt = 1e-3
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new(kit.UV_NAME)
    loops = []
    for t, rn, rb in rings:
        c = path(t)
        tan = (path(min(t + dt, 1.0)) - path(max(t - dt, 0.0))).normalized()
        nrm = side.cross(tan).normalized()
        ring = [bm.verts.new(c + nrm * rn * math.cos(2 * math.pi * j / sides) +
                             side * rb * math.sin(2 * math.pi * j / sides)) for j in range(sides)]
        loops.append((c, max(rn, rb), ring))
    circ = 2 * math.pi * max(r for _, r, _ in loops)
    acc = [0.0]
    for (c0, r0, _), (c1, r1, _) in zip(loops, loops[1:]):
        acc.append(acc[-1] + math.hypot((c1 - c0).length, r1 - r0))
    for i in range(len(loops) - 1):
        a, b = loops[i][2], loops[i + 1][2]
        va, vb = acc[i] / circ, acc[i + 1] / circ
        for j in range(sides):
            j1 = (j + 1) % sides
            f = bm.faces.new((a[j], a[j1], b[j1], b[j]))
            for lp, co in zip(f.loops, ((j / sides, va), ((j + 1) / sides, va), ((j + 1) / sides, vb),
                                        (j / sides, vb))):
                lp[uv].uv = co
    for (c, _, ring), v in ((loops[0], 0.0), (loops[-1], acc[-1] / circ)):
        centre = bm.verts.new(c)
        for j in range(sides):
            f = bm.faces.new((centre, ring[(j + 1) % sides], ring[j]))
            for lp, co in zip(f.loops, (((j + 0.5) / sides, v), ((j + 1) / sides, v), (j / sides, v))):
                lp[uv].uv = co
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = geometry._object(name, bm)
    ck.shade(obj, gw.SHARP_DEG)
    return obj


def ball(name, centre, r, segments=24):
    """A sphere of radius r at a Blender point."""
    obj = kit.lathe(name, gw.arc(0.0, 0.0, r, -math.pi / 2, math.pi / 2, segments // 4), segments)
    ck.shade(obj, gw.SHARP_DEG)
    return _to_world(obj, mathutils.Matrix.Translation(centre))


def capsule(name, a, b, r, segments=16):
    """A rod of radius r with round ends from Blender point a to b."""
    axis = mathutils.Vector(b) - mathutils.Vector(a)
    ln = axis.length
    prof = gw.arc(0.0, 0.0, r, -math.pi / 2, 0.0) + gw.arc(0.0, ln, r, 0.0, math.pi / 2)
    obj = kit.lathe(name, prof, segments)
    ck.shade(obj, gw.SHARP_DEG)
    rot = mathutils.Vector((0.0, 0.0, 1.0)).rotation_difference(axis.normalized()).to_matrix().to_4x4()
    return _to_world(obj, mathutils.Matrix.Translation(a) @ rot)


def _piece_axis(piece):
    """An upright dumped cylinder's two ends in Blender points (its X is its length)."""
    m = frames.cf_matrix(piece["cf"])
    half = piece["size"][0] / 2
    a = frames.to_blender(m @ mathutils.Vector((-half, 0.0, 0.0)))
    b = frames.to_blender(m @ mathutils.Vector((half, 0.0, 0.0)))
    return a, b


# ---------------------------------------------------------------- looks

def _mat(name, rgba, rough, alpha=False):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    b = materials.principled(mat)
    b.inputs["Base Color"].default_value = rgba
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = 0.0
    b.inputs["IOR"].default_value = materials.GLASS_IOR
    if alpha:
        mat.surface_render_method = "BLENDED"
        mat.use_backface_culling = look.BACKFACE
    return mat


def _alpha(mat, value):
    """Alpha from a socket or a number."""
    inp = materials.principled(mat).inputs["Alpha"]
    if isinstance(value, (int, float)):
        inp.default_value = value
    else:
        mat.node_tree.links.new(value, inp)
    mat.surface_render_method = "BLENDED"
    mat.use_backface_culling = look.BACKFACE


def _max(mat, a, b):
    return ck.math_op(mat, "MAXIMUM", a, b)


def _band(mat, centre, half, soft):
    """1 within `half` of height `centre`, falling to 0 over `soft` beyond it."""
    up = ck.height(mat, UNIT, centre - half - soft, centre - half)
    down = ck.height(mat, UNIT, centre + half + soft, centre + half)
    return ck.math_op(mat, "MULTIPLY", up, down)


def _cells(mat, freq, seed=0):
    """A Voronoi's distance to the nearest cell centre, `freq` cells a stud (hammer dimples, bubbles)."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    vor = nodes.new("ShaderNodeTexVoronoi")
    vor.feature = "F1"
    vor.inputs["Scale"].default_value = 1.0
    vor.inputs["Randomness"].default_value = 0.9
    add = nodes.new("ShaderNodeVectorMath")
    add.operation = "ADD"
    add.inputs[1].default_value = (seed * 7.31, seed * 3.17, seed * 5.53)
    links.new(ck.coords(mat, UNIT, freq), add.inputs[0])
    links.new(add.outputs["Vector"], vor.inputs["Vector"])
    return vor.outputs["Distance"]


def _facing(mat, angle, half):
    """1 round the axis within `half` radians of `angle` (from Blender +x), fading to 0 at `half`."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    tc = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tc.outputs["Object"], sep.inputs["Vector"])
    xy = nodes.new("ShaderNodeCombineXYZ")
    links.new(sep.outputs["X"], xy.inputs["X"])
    links.new(sep.outputs["Y"], xy.inputs["Y"])
    nrm = nodes.new("ShaderNodeVectorMath")
    nrm.operation = "NORMALIZE"
    links.new(xy.outputs["Vector"], nrm.inputs[0])
    dot = nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    dot.inputs[1].default_value = (math.cos(angle), math.sin(angle), 0.0)
    links.new(nrm.outputs["Vector"], dot.inputs[0])
    return ck.remap(mat, dot.outputs["Value"], math.cos(half), math.cos(half * 0.5), 0.0, 1.0, smooth=True)


def brass(ctx, finish, grooves=(), groove_half=0.0012):
    """Turned and hammered brass (yugi): fine lathe lines round the axis, shallow hammer facets, a warm tarnish mottle
    darker in hollows, and incised rings at the heights in `grooves`."""
    mat = ctx.material(finish).copy()
    mat.name = "Brass_" + finish
    base = ck.roughness_of(mat)
    turn = ck.noise(mat, UNIT, 30.0, detail=6.0, stretch=(0.05, 0.05, 40.0))
    ck.roughness(mat, turn, max(base - 0.1, 0.05), base + 0.1)
    ck.bump(mat, turn, 0.15, 0.0004, UNIT)
    dents = _cells(mat, 45.0, seed=2)
    ck.bump(mat, ck.remap(mat, dents, 0.0, 0.6, 0.0, 1.0, smooth=True), 0.35, 0.0012, UNIT)
    ck.mottle(mat, UNIT, 8.0, 0.08, sat=0.05)
    ck.shift(mat, ck.hollows(mat, UNIT, 0.02), value=-0.3, sat=0.1)
    for y in grooves:
        g = _band(mat, y, groove_half, groove_half)
        ck.bump(mat, ck.math_op(mat, "SUBTRACT", 1.0, g), 0.6, 0.0006, UNIT)
        ck.shift(mat, g, value=-0.35)
    return mat


GLAZE_ROUGH = 0.12  # a celadon glaze is glassy, a little softer than clear glass
BISCUIT_ROUGH = 0.8  # the unglazed foot ring's fired clay
INLAY = (0.55, -0.7, -0.5)  # sanggam inlay: white slip's value and saturation shift, black slip's value shift


def celadon(ctx, finish, foot_top, inlay=None):
    """Korean celadon: a glassy jade glaze with a fine crackle, pooling deeper and greener in hollows and toward the
    foot, iron specks, and the foot ring left unglazed (paler, matte) below foot_top. inlay (y, r, count): a sanggam
    band at height y on a body of radius r: two white slip lines and `count` roundels of a white ring round a black dot.
    Colours move only in value and saturation from the finish."""
    mat = ctx.material(finish).copy()
    mat.name = "Celadon_" + finish
    materials.principled(mat).inputs["Roughness"].default_value = GLAZE_ROUGH
    crack = ck.crackle(mat, UNIT, 45.0, 0.012)
    ck.shift(mat, ck.math_op(mat, "MULTIPLY", crack, 0.7), value=-0.18, sat=0.05)
    ck.shift(mat, ck.math_op(mat, "MULTIPLY", ck.crackle(mat, UNIT, 140.0, 0.01), 0.4), value=-0.1)
    ck.shift(mat, ck.hollows(mat, UNIT, 0.03), value=-0.22, sat=0.18)
    ck.shift(mat, ck.height(mat, UNIT, foot_top * 4.0, foot_top), value=-0.1, sat=0.1)
    ck.speckle(mat, UNIT, 90.0, 0.035, -0.4, sat=0.1)
    ck.mottle(mat, UNIT, 12.0, 0.05)
    ck.bump(mat, ck.noise(mat, UNIT, 120.0, detail=2.0), 0.1, 0.0003, UNIT)
    if inlay is not None:
        y, r, count = inlay
        nodes, links = mat.node_tree.nodes, mat.node_tree.links
        half = r * math.pi / count * 0.45
        lines = _max(mat, _band(mat, y + half * 1.35, 0.0012, 0.0006), _band(mat, y - half * 1.35, 0.0012, 0.0006))
        tc = nodes.new("ShaderNodeTexCoord")
        sep = nodes.new("ShaderNodeSeparateXYZ")
        links.new(tc.outputs["Object"], sep.inputs["Vector"])
        ang = ck.math_op(mat, "ARCTAN2", sep.outputs["Y"], sep.outputs["X"], clamp=False)
        cell = 2 * math.pi / count
        s = ck.math_op(mat, "MULTIPLY", ck.math_op(mat, "SUBTRACT", ck.math_op(mat, "FLOORED_MODULO", ang, cell,
                                                                              clamp=False), cell / 2, clamp=False),
                       r, clamp=False)
        dz = ck.math_op(mat, "SUBTRACT", sep.outputs["Z"], y, clamp=False)
        d = ck.math_op(mat, "SQRT", ck.math_op(mat, "ADD", ck.math_op(mat, "POWER", s, 2.0, clamp=False),
                                               ck.math_op(mat, "POWER", dz, 2.0, clamp=False), clamp=False))
        ring = ck.remap(mat, ck.math_op(mat, "ABSOLUTE", ck.math_op(mat, "SUBTRACT", d, half * 0.8, clamp=False)),
                        half * 0.1, half * 0.16, 1.0, 0.0, smooth=True)
        dot = ck.remap(mat, d, half * 0.25, half * 0.31, 1.0, 0.0, smooth=True)
        white = _max(mat, lines, ring)
        ck.shift(mat, white, value=INLAY[0], sat=INLAY[1])
        ck.shift(mat, dot, value=INLAY[2])
        ck.bump(mat, _max(mat, white, dot), 0.2, 0.0002, UNIT)
    foot = ck.height(mat, UNIT, foot_top + 0.002, foot_top - 0.002)  # 1 below the glaze's edge
    ck.shift(mat, foot, value=0.3, sat=-0.65)
    ck.roughness(mat, foot, GLAZE_ROUGH, BISCUIT_ROUGH)
    return mat


def ice(ctx, finish, seed=1, frost=False):
    """Ice in its finish: clear at its skin, clouded within, with fracture planes, trapped air and a melt-pitted
    surface. See-through by the finish's Transparency (the runtime's). frost: frosted white and matte (FROST), opaque
    (its mesh is tagged without the finish, so the runtime gives it no Transparency)."""
    mat = ctx.material(finish).copy()
    mat.name = "Ice_%s_%d%s" % (finish, seed, "_frost" if frost else "")
    b = materials.principled(mat)
    if frost:
        b.inputs["Alpha"].default_value = 1.0
        mat.surface_render_method = "DITHERED"
        ck.shift(mat, 1.0, value=FROST[0], sat=FROST[1])
        b.inputs["Roughness"].default_value = FROST[2]
    else:
        ck.glassy(mat)
        b.inputs["Roughness"].default_value = ICE_ROUGH
    ck.mottle(mat, UNIT, 18.0, 0.14, sat=-0.1)
    crack = ck.crackle(mat, UNIT, 28.0, 0.02, distortion=0.4)
    ck.shift(mat, ck.math_op(mat, "MULTIPLY", crack, 0.8), value=0.35, sat=-0.3)
    ck.speckle(mat, UNIT, 220.0, 0.08, 0.3, sat=-0.2)
    ck.bump(mat, ck.noise(mat, UNIT, 40.0, detail=3.0), 0.4, 0.0015, UNIT)
    ck.bump(mat, ck.math_op(mat, "MULTIPLY", crack, 0.5), 0.3, 0.0005, UNIT)
    return mat


def smudge(ctx, finish, y0, y1, opacity, half=SMUDGE[0]):
    """A sipped rim's smudge on the item's front (SMUDGE_AT): a greasy matte haze in the glass's colour, lighter,
    broken by fine noise, from y0 up to the rim at y1, `half` radians either side of the front."""
    mat = _mat("Smudge", look.rgba(ctx, finish), 0.55, alpha=True)
    ck.shift(mat, 1.0, value=0.25, sat=-0.4)
    n = ck.noise(mat, UNIT, 260.0, detail=4.0, stretch=(1.0, 1.0, 2.5), distortion=0.6)
    a = ck.math_op(mat, "MULTIPLY", ck.remap(mat, n, 0.42, 0.6, 0.0, 1.0, smooth=True), _facing(mat, SMUDGE_AT, half))
    a = ck.math_op(mat, "MULTIPLY", a, ck.height(mat, UNIT, y0, y0 + (y1 - y0) * 0.5))
    ck.bump(mat, n, 0.2, 0.0002, UNIT)
    _alpha(mat, ck.math_op(mat, "MULTIPLY", a, opacity))
    return mat


def residue(ctx, rgb, lo, hi, tides, coat, tide=TIDE):
    """What a drink leaves on a drained inside wall between heights lo and hi: an even coat of `coat` opacity
    (makgeolli's faint milky film) and a tide line (`tide`, as TIDE) at each height in `tides` where the level
    stood."""
    mat = _mat("Residue", materials.linear_rgba(rgb), 0.4, alpha=True)
    ck.shift(mat, 1.0, value=0.08)
    a = None
    if coat > 0:
        a = ck.math_op(mat, "MULTIPLY", coat,
                       ck.math_op(mat, "MULTIPLY", ck.height(mat, UNIT, lo, lo + 0.004),
                                  ck.height(mat, UNIT, hi + 0.003, hi)))
    for y in tides:
        wob = ck.math_op(mat, "MULTIPLY", ck.math_op(mat, "SUBTRACT", ck.noise(mat, UNIT, 20.0, detail=1.0),
                                                    look.NOISE_MID, clamp=False), TIDE_W, clamp=False)
        line = _band(mat, y, TIDE_W * tide[1], TIDE_W * tide[2])
        line = ck.math_op(mat, "MULTIPLY", line, ck.remap(mat, wob, -TIDE_W, TIDE_W, 0.6 * tide[0], tide[0]))
        a = line if a is None else _max(mat, a, line)
    ck.bump(mat, ck.noise(mat, UNIT, 300.0, detail=2.0), 0.2, 0.0002, UNIT)
    _alpha(mat, 0.0 if a is None else ck.math_op(mat, "MULTIPLY", a, 0.85))
    return mat


def _cell_random(mat, freq, seed):
    """A Voronoi at `freq` cells a stud: (the distance to the nearest cell centre in cells, two randoms 0..1 of that
    cell)."""
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    vor = nodes.new("ShaderNodeTexVoronoi")
    vor.feature = "F1"
    vor.inputs["Scale"].default_value = 1.0
    vor.inputs["Randomness"].default_value = 0.9
    add = nodes.new("ShaderNodeVectorMath")
    add.operation = "ADD"
    add.inputs[1].default_value = (seed * 5.71, seed * 2.39, seed * 4.13)
    links.new(ck.coords(mat, UNIT, freq), add.inputs[0])
    links.new(add.outputs["Vector"], vor.inputs["Vector"])
    sep = nodes.new("ShaderNodeSeparateColor")
    links.new(vor.outputs["Color"], sep.inputs["Color"])
    return vor.outputs["Distance"], sep.outputs["Red"], sep.outputs["Green"]


def fizz(ctx, finish, top, density, seed):
    """A fizzy drink's bubbles in the glass's colour, lightened: round bubbles of two sizes (a share `density` of the
    cells), each a bright rim round a clearer centre, glossy, standing in relief; below height `top` (None: no limit,
    the film on the drink's surface)."""
    mat = _mat("Fizz", look.rgba(ctx, finish), look.FILM_ROUGH, alpha=True)
    ck.shift(mat, 1.0, value=0.35, sat=-0.4)
    a = h = None
    for k, (freq, keep) in enumerate(((FIZZ_FREQ[0], density * 0.5), (FIZZ_FREQ[1], density))):
        d, rnd, _ = _cell_random(mat, freq, seed + k)
        on = ck.remap(mat, rnd, 1.0 - keep, 1.0 - keep + 0.01, 0.0, 1.0)
        disc = ck.math_op(mat, "MULTIPLY", ck.remap(mat, d, FIZZ_R * 0.8, FIZZ_R, 1.0, 0.0, smooth=True), on)
        rim = ck.math_op(mat, "MULTIPLY", disc, ck.remap(mat, d, FIZZ_R * 0.35, FIZZ_R * 0.75, 0.0, 1.0, smooth=True))
        bub = ck.math_op(mat, "ADD", ck.math_op(mat, "MULTIPLY", rim, 0.75), ck.math_op(mat, "MULTIPLY", disc, 0.2))
        a = bub if a is None else _max(mat, a, bub)
        h = disc if h is None else _max(mat, h, disc)
    ck.bump(mat, h, 0.6, 0.001, UNIT)
    if top is not None:
        a = ck.math_op(mat, "MULTIPLY", a, ck.height(mat, UNIT, top, top - WET_OFF * 3))
    _alpha(mat, a)
    return mat


def brass_beads(ctx, finish, lo, hi, density, size, seed):
    """Condensation on chilled brass between heights lo and hi: raised, glossy beads of water, paler than the brass they
    sit on (wet catching the light), of varied sizes (BEAD_R), a share `density` of the cells near hi thinning to
    BEAD_CROWD[0] of it below the BEAD_CROWD band; each a dome in relief, so the light catches a tiny highlight."""
    mat = _mat("Beads", materials.linear_rgba(rgb_of(ctx, finish)), look.FILM_ROUGH, alpha=True)
    ck.shift(mat, 1.0, value=0.25, sat=-0.3)
    rise = ck.height(mat, UNIT, lo + (hi - lo) * BEAD_CROWD[1], lo + (hi - lo) * BEAD_CROWD[2])
    keep = ck.math_op(mat, "MULTIPLY", ck.remap(mat, rise, 0.0, 1.0, BEAD_CROWD[0], 1.0), density)
    cut = ck.math_op(mat, "SUBTRACT", 1.0, keep)
    a = h = None
    for k, freq in enumerate(BEAD_FREQ):
        d, rnd, rnd2 = _cell_random(mat, freq / size, seed + k)
        on = ck.math_op(mat, "GREATER_THAN", rnd, cut)
        rad = ck.math_op(mat, "ADD", BEAD_R[0], ck.math_op(mat, "MULTIPLY", rnd2, BEAD_R[1] - BEAD_R[0]))
        q = ck.math_op(mat, "DIVIDE", d, rad, clamp=False)
        dome = ck.math_op(mat, "MULTIPLY", ck.math_op(mat, "SUBTRACT", 1.0, ck.math_op(mat, "POWER", q, 2.0,
                                                                                        clamp=False)), on)
        disc = ck.math_op(mat, "MULTIPLY", ck.remap(mat, q, 0.85, 1.0, 1.0, 0.0, smooth=True), on)
        a = disc if a is None else _max(mat, a, disc)
        h = dome if h is None else _max(mat, h, dome)
    ck.bump(mat, h, 1.0, 0.002 * size, UNIT)
    _alpha(mat, ck.math_op(mat, "MULTIPLY", a, 0.9))
    return mat


def run_film(ctx, rgb, root, length, half_w, r_mid, fresh, pale=None):
    """A drink's run down a belly on its +x side (under the spout) from height `root`, `length` long: `half_w` wide at
    the root, narrowing (RUN_TAPER) and swelling at its foot into a rounded bead, its edges soft and wandering a little.
    fresh: wet, glossy and translucent, the bead raised; else a thin matte dried film. r_mid: the belly's radius along
    it, to measure across it in studs. pale: PALE_ON_BRASS for a pale drink on brass, whose dried run is a stain (rgb
    then the brass's)."""
    mat = _mat("Run", materials.linear_rgba(rgb), look.FILM_ROUGH if fresh else 0.5, alpha=True)
    if pale:
        ck.shift(mat, 1.0, value=pale.value if fresh else pale.stain, sat=pale.sat if fresh else 0.0)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    tc = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tc.outputs["Object"], sep.inputs["Vector"])
    ang = ck.math_op(mat, "ABSOLUTE", ck.math_op(mat, "ARCTAN2", sep.outputs["Y"], sep.outputs["X"], clamp=False))
    wander = ck.math_op(mat, "MULTIPLY", ck.math_op(mat, "SUBTRACT", ck.noise(mat, UNIT, 60.0, detail=2.0),
                                                   look.NOISE_MID, clamp=False), half_w * 0.5, clamp=False)
    across = ck.math_op(mat, "ABSOLUTE", ck.math_op(mat, "ADD", ck.math_op(mat, "MULTIPLY", ang, r_mid, clamp=False),
                                                    wander, clamp=False))
    foot = root - length
    t = ck.remap(mat, sep.outputs["Z"], root, foot, 0.0, 1.0)  # 0 at the root, 1 at the foot
    width = ck.math_op(mat, "MULTIPLY", ck.math_op(mat, "SUBTRACT", 1.0, ck.math_op(mat, "MULTIPLY", t, RUN_TAPER)),
                       half_w)
    body = ck.remap(mat, ck.math_op(mat, "DIVIDE", across, width, clamp=False), pale.soft if pale else RUN_SOFT, 1.0,
                    1.0, 0.0, smooth=True)
    body = ck.math_op(mat, "MULTIPLY", body, ck.math_op(mat, "MULTIPLY", ck.height(mat, UNIT, root + half_w, root),
                                                        ck.height(mat, UNIT, foot, foot + half_w)))
    rb = half_w * RUN_BEAD
    dz = ck.math_op(mat, "SUBTRACT", sep.outputs["Z"], foot + rb * 0.5, clamp=False)
    dist = ck.math_op(mat, "SQRT", ck.math_op(mat, "ADD", ck.math_op(mat, "POWER", across, 2.0, clamp=False),
                                              ck.math_op(mat, "POWER", dz, 2.0, clamp=False), clamp=False))
    bead = ck.remap(mat, dist, rb * 0.6, rb, 1.0, 0.0, smooth=True)
    mask = _max(mat, body, bead)
    ck.bump(mat, _max(mat, ck.math_op(mat, "MULTIPLY", body, 0.4), bead), 0.8 if fresh else 0.2,
            0.0015 if fresh else 0.0004, UNIT)
    scale = 1 if pale is None else (pale.fresh if fresh else pale.dried)
    _alpha(mat, ck.math_op(mat, "MULTIPLY", mask, (RUN_ALPHA[0] if fresh else RUN_ALPHA[1]) * scale))
    return mat


def lees(ctx, rgb, r):
    """Settled makgeolli lees as a faint film of radius r round the axis: the drink's colour, barely uneven (LEES
    opacities) with a fine grain in relief only, fading out toward its edge, the brass floor showing through it."""
    mat = _mat("Lees", materials.linear_rgba(rgb), 0.35, alpha=True)
    ck.bump(mat, ck.noise(mat, UNIT, 260.0, detail=3.0), 0.3, 0.0004, UNIT)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    tc = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(tc.outputs["Object"], sep.inputs["Vector"])
    d = ck.math_op(mat, "SQRT", ck.math_op(mat, "ADD", ck.math_op(mat, "POWER", sep.outputs["X"], 2.0, clamp=False),
                                           ck.math_op(mat, "POWER", sep.outputs["Y"], 2.0, clamp=False),
                                           clamp=False), clamp=False)
    edge = ck.remap(mat, d, r * 0.7, r, 1.0, 0.0, smooth=True)
    patch = ck.remap(mat, ck.noise(mat, UNIT, 45.0, detail=3.0), 0.35, 0.65, LEES[1], LEES[2], smooth=True)
    _alpha(mat, ck.math_op(mat, "MULTIPLY", edge, patch))
    return mat


def grain(ctx, rgb):
    """A roasted barley grain: the tea's colour, darker and richer, with a crease and a dull husk."""
    mat = _mat("Grain", materials.linear_rgba(rgb), 0.6)
    ck.shift(mat, 1.0, value=-0.45, sat=0.25)
    ck.mottle(mat, UNIT, 900.0, 0.12)
    ck.bump(mat, ck.noise(mat, UNIT, 1500.0, detail=3.0), 0.4, 0.0002, UNIT)
    return mat


def wet(ctx, rgb, opacity, rough=None, pale=None):
    """A drip or a trail of a drink: its colour, glossy (look.FILM_ROUGH) or `rough`, partly see-through; pale:
    PALE_ON_BRASS for a pale drink on brass (its colour shifted to a warm milky off-white)."""
    mat = _mat("Wet", materials.linear_rgba(rgb), look.FILM_ROUGH if rough is None else rough, alpha=True)
    if pale:
        ck.shift(mat, 1.0, value=pale.value, sat=pale.sat)
    ck.bump(mat, ck.noise(mat, UNIT, 400.0, detail=2.0), 0.2, 0.0002, UNIT)
    _alpha(mat, opacity)
    return mat


# ---------------------------------------------------------------- tags

def _tag_body(ctx, body, ware, finish):
    """A vessel or pourer body: glass see-through by its finish, brass metal, celadon glazed."""
    if ware == WARE_GLASS:
        return dict(maps=[MAP_COLOR, MAP_NORMAL], uniform={MAP_ROUGHNESS: GLASS_ROUGH, MAP_METALNESS: 0.0},
                    finish=finish)
    if ware == WARE_BRASS:
        return dict(maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS], uniform={MAP_METALNESS: ck.metallic_of(
            body.data.materials[0])})
    return dict(maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS], uniform={MAP_METALNESS: 0.0})


def _overlay(ctx, name, stages_, parts):
    """Joins a stage's overlay parts into one alpha mesh shown in those stages."""
    mesh = gw.join(name, parts)
    return ctx.tag(mesh, ROLE_SOLID, stages=stages_, maps=[MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS],
                   uniform={MAP_METALNESS: 0.0}, alpha=True)


def _film(ctx, film, inner, floor, depth, segments):
    """The empty vessel's last film in its drink's colour, `depth` deep on its floor: this item's own upload
    (own_maps, named by `film`), so the drink variants sharing every other upload each show their own."""
    last = kit.fill(ctx.mesh_name("Film", film), inner, floor + FILL_GAP + depth, FILL_GAP, segments=segments)
    gw.assign(gw.final_uvs(last), look.film(ctx, drink_rgb(ctx)))
    return ctx.tag(last, ROLE_SOLID, stages=[ctx.stages[-1]], maps=[MAP_COLOR],
                   uniform={MAP_ROUGHNESS: look.FILM_ROUGH, MAP_METALNESS: 0.0}, alpha=True, own_maps=True)


def _staged_drink(ctx, inner, bottom, top, levels, segments):
    """The drink in a curved bowl, one mesh per stage that has some: each runs from `bottom` to the full `top` (so
    setFill's FullH is the same in every stage) shaped so that, shortened to its stage's fill, it follows the bowl's
    inside exactly. The last stage with a drink also stands in the empty stage, where setFill hides it."""
    out = []
    full = [(s, v) for s, v, _ in levels if v > 0]
    empty = [s for s, v, _ in levels if v <= 0]
    for k, (stage, value) in enumerate(full):
        ys = [bottom + (top - bottom) * (i / LIQ_RINGS) ** LIQ_EASE for i in range(LIQ_RINGS + 1)]
        walls = [(max(kit.radius_at(inner, bottom + (y - bottom) * value) - FILL_GAP, kit.POLE * 2), y) for y in ys]
        obj = kit.lathe(ctx.mesh_name("Fill", level_token(stage)), [(0.0, bottom)] + walls + [(0.0, top)], segments)
        ck.shade(obj, gw.SHARP_DEG)
        obj.data.materials.append(ctx.material(ctx.liquid_piece()["finish"]))
        out.append(ctx.tag(obj, ROLE_LIQUID, stages=[stage] + (empty if k == len(full) - 1 else [])))
    return out


# ---------------------------------------------------------------- ice

def _cube(name, edge, melt, seed):
    """An ice cube of edge `edge`, its edges rounded and its faces wandering more as it melts (melt 0..1)."""
    obj = geometry.bevelled_box(name, (edge, edge, edge), edge * (ICE_BEVEL + ICE_ROUND * melt), segments=3)
    geometry.apply_modifiers(obj)
    off = mathutils.Vector((seed * 7.31, seed * 3.17, seed * 1.93))
    wob = edge * ICE_WOBBLE * (0.3 + melt)
    for v in obj.data.vertices:
        v.co += v.co.normalized() * wob * noise.noise(v.co / edge * 2.0 + off)
    return obj


def _room_xy(centre, cube, vessel, z):
    """Moves `centre` (a Blender point, the cube's verts about it) in toward the axis until the cube clears the
    glass's inside at height z."""
    reach = max(math.hypot(v.co.x, v.co.y) for v in cube.data.vertices)
    room = max(kit.radius_at(vessel.inner, z) - ICE_GAP - reach, 0.0)
    d = math.hypot(centre.x, centre.y)
    if d > room:
        s = room / d
        centre.x, centre.y = centre.x * s, centre.y * s


def _float_top(ctx, stage, cube, edge, lo, level, vessel):
    """Cants the top cube of a drink (its verts about its own centre) and returns where its centre floats: ICE_PROUD of
    its height out of the drink at `level`, resting no lower than `lo` (what is under it) and topping out under the
    rim; the cant is the most up to ICE_CANT degrees that fits between the two."""
    rnd = rng(ctx, "float", stage)
    axis = mathutils.Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), 0.0)).normalized()
    cap = max(y for _, y in vessel.inner) - ICE_GAP
    for cant in range(ICE_CANT, -1, -1):
        rot = mathutils.Matrix.Rotation(math.radians(cant), 3, axis)
        zs = [(rot @ v.co).z for v in cube.data.vertices]
        if max(zs) - min(zs) <= cap - lo:
            break
    _to_world(cube, rot.to_4x4())
    z = min(max(level + ICE_PROUD * (max(zs) - min(zs)) - max(zs), lo - min(zs)), cap - max(zs))
    return z, z + min(zs)


def _cubes(ctx, pieces, vessel, levels, first, finish):
    """The cubes per stage: at full where the parts stand them; then smaller and rounder, each settled onto the one
    below it (the lowest on the floor), leaning more as the glass empties. While there is a drink the top cube floats
    canted, breaking its surface (_float_top)."""
    out = []
    order = sorted(pieces, key=lambda p: p["cf"]["pos"][1])
    for i, (stage, value, level) in enumerate(levels):
        melt = (1 - value / first) * ICE_MELT
        parts = []
        rest = vessel.floor + ICE_GAP
        for k, p in enumerate(order):
            rnd = rng(ctx, "ice", stage, k)
            edge = p["size"][0] * (1 - melt)
            cube = _cube("Ice%d" % k, edge, melt / ICE_MELT if ICE_MELT else 0.0, k + 1)
            rot = frames.P @ mathutils.Matrix(p["cf"]["rot"]) @ frames.P_INV
            if i > 0:
                lean = math.radians(ICE_TILT * melt / ICE_MELT) * rnd.uniform(0.3, 1.0)
                axis = mathutils.Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), 0.0)).normalized()
                rot = mathutils.Matrix.Rotation(lean, 3, axis) @ rot
            centre = frames.to_blender(p["cf"]["pos"])
            _to_world(cube, rot.to_4x4())
            if value > 0 and k == len(order) - 1:
                if i == 0:  # the parts' stack: the top cube rests no lower than the one under it
                    rest = max([max(v.co.z for v in c.data.vertices) for c in parts] + [rest])
                centre.z, low = _float_top(ctx, stage, cube, edge, rest, level, vessel)
                _room_xy(centre, cube, vessel, low)
            elif i > 0:
                zs = [v.co.z for v in cube.data.vertices]
                centre.z = rest - min(zs)
                _room_xy(centre, cube, vessel, centre.z)
                rest = centre.z + max(zs)
            _to_world(cube, mathutils.Matrix.Translation(centre))
            parts.append(cube)
        mesh = gw.assign(gw.join(ctx.mesh_name("Ice", level_token(stage)), parts), ice(ctx, finish, i + 1))
        out.append(ctx.tag(mesh, ROLE_SOLID, stages=[stage], maps=[MAP_COLOR, MAP_NORMAL],
                           uniform={MAP_ROUGHNESS: ICE_ROUGH, MAP_METALNESS: 0.0}, finish=finish))
    return out


def _crescent(name, cr, base_y, melt, square):
    """A crescent of ice standing across the glass (Blender x-z plane): its centre line an arc of radius cr["R"] round
    (0, base_y + R) over +-cr["Half"] degrees, cr["T"] thick at its foot tapering to its horns, cr["W"] across, its
    section a superellipse (`square`) that rounds as it melts."""
    t_, w_ = cr["T"] * (1 - melt), cr["W"] * (1 - melt * 0.5)
    ro = cr["R"] + t_ / 2  # the outer edge's radius
    half = math.radians(cr["Half"])
    # the inner edge: a circle shifted up by d, meeting the outer at the horns, t_ apart at the foot
    d = t_ * (2 * ro - t_) / (2 * (ro * (1 - math.cos(half)) - t_))
    ri = ro + d - t_
    c = mathutils.Vector((0.0, 0.0, base_y + cr["R"]))
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new(kit.UV_NAME)
    secs = []
    for k in range(CRESCENT_STEPS + 1):
        a = -half + 2 * half * k / CRESCENT_STEPS
        u = mathutils.Vector((math.sin(a), 0.0, -math.cos(a)))
        s = -d * math.cos(a) + math.sqrt(max(d * d * math.cos(a) ** 2 - d * d + ri * ri, 0.0))
        th = max(ro - s, 0.0) / 2
        mid = c + u * (ro + s) / 2
        width = w_ / 2 * math.sin(math.pi * (k / CRESCENT_STEPS)) ** 0.35
        ring = []
        for j in range(CRESCENT_SIDES):
            q = 2 * math.pi * j / CRESCENT_SIDES
            cq, sq = math.cos(q), math.sin(q)
            e = 2.0 / square
            pr = math.copysign(abs(cq) ** e, cq) * th
            py = math.copysign(abs(sq) ** e, sq) * width
            ring.append(bm.verts.new(mid + u * pr + mathutils.Vector((0.0, py, 0.0))))
        secs.append(ring)
    for k in range(CRESCENT_STEPS):
        for j in range(CRESCENT_SIDES):
            j1 = (j + 1) % CRESCENT_SIDES
            f = bm.faces.new((secs[k][j], secs[k][j1], secs[k + 1][j1], secs[k + 1][j]))
            for lp, co in zip(f.loops, ((j, k), (j + 1, k), (j + 1, k + 1), (j, k + 1))):
                lp[uv].uv = (co[0] / CRESCENT_SIDES, co[1] / CRESCENT_STEPS)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)  # the horns' sections close to points
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = geometry._object(name, bm)
    ck.shade(obj, gw.SHARP_DEG)
    return obj


def _crescents(ctx, cr, vessel, levels, first, finish):
    """The crescent per stage, frosted white (ice frost): riding upright on the drink with only CRESCENT_DIP of its
    foot in it, turned CRESCENT_YAW toward the front, falling with the level and thinner as it melts; on the empty
    stage standing on the floor."""
    out = []
    rise = cr["R"] * (1 - math.cos(math.radians(cr["Half"])))  # its foot to its horns' tips
    for i, (stage, value, level) in enumerate(levels):
        melt = (1 - value / first) * ICE_MELT
        t_ = cr["T"] * (1 - melt)
        floor = vessel.floor + ICE_GAP + t_ / 2  # its centre line's foot when it stands on the floor
        y = max(level + t_ * (0.5 - CRESCENT_DIP), floor) if value > 0 else floor
        # never wider than the glass at its widest height (the parts' arc only just clears the top tier's wall)
        room = kit.radius_at(vessel.inner, y + cr["R"]) - ICE_GAP - t_ / 2
        shape = dict(cr, R=min(cr["R"], room))
        square = CRESCENT_SQUARE - (CRESCENT_SQUARE - 2.0) * (melt / ICE_MELT if ICE_MELT else 0.0)
        crescent = _crescent(ctx.mesh_name("Ice", level_token(stage)), shape, y, melt, square)
        _to_world(crescent, mathutils.Matrix.Rotation(math.radians(CRESCENT_YAW), 4, "Z"))
        mesh = gw.assign(crescent, ice(ctx, finish, i + 1, frost=True))
        out.append(ctx.tag(mesh, ROLE_SOLID, stages=[stage], maps=[MAP_COLOR, MAP_NORMAL],
                           uniform={MAP_ROUGHNESS: FROST[2], MAP_METALNESS: 0.0}))
    return out


# ---------------------------------------------------------------- the glass overlays

def _glass_wet(ctx, vessel, heel, lip, finish, levels, first, cold, size, segments, rings, bubbles=0.0,
               smudge_look=SMUDGE):
    """Per stage, a cold glass's neutral overlay (what any drink in it leaves): condensation from the heel up to the
    level, thinning as it warms; with `bubbles` (a share of the bubble cells on a full glass, as FIZZ), bubbles
    clinging inside the wall up to the level and a film of them on the drink's surface, going flat; once sipped, a
    smudge on the rim and drops on the drained wall; empty, a last low band of condensation and drops down to the
    floor. smudge_look: the rim smudge, as SMUDGE. Returns [(stage, [parts])]."""
    bottom, top = levels[-1][2], levels[0][2]  # the empty and full levels of this item's drink mesh
    clear = rgb_of(ctx, finish)
    out = []
    for i, (stage, value, level) in enumerate(levels):
        parts = []
        cond_top = level if value > 0 else bottom + (top - bottom) * LEFT
        dense = cold * max(value / first, LEFT)
        cond = gw.shell("Cond", vessel.outer, heel, cond_top, WET_OFF, rings=rings, segments=segments)
        parts.append(gw.assign(cond, look.condensation(ctx, finish, cond_top, dense, size, seed=i + 1)))
        if bubbles and value > 0:
            density = bubbles * (FLAT + (1 - FLAT) * value / first)
            wall = gw.shell("Fizz", vessel.inner, bottom, level, -WET_OFF, rings=rings, segments=segments)
            parts.append(gw.assign(wall, fizz(ctx, finish, level, density, seed=i * 3 + 1)))
            film = gw.disc("FizzTop", kit.radius_at(vessel.inner, level) - FILL_GAP, level + WET_OFF, WET_OFF,
                           segments=segments)
            parts.append(gw.assign(film, fizz(ctx, finish, None, min(density * FIZZ_TOP, 1.0), seed=i * 3 + 2)))
        if i > 0:
            band = vessel.outer[-1][1]
            lo = band - lip * smudge_look[1]
            sm = gw.shell("Smudge", vessel.outer, lo, band, WET_OFF * 2, rings=rings, segments=segments)
            parts.append(gw.assign(sm, smudge(ctx, finish, lo, band, smudge_look[2], smudge_look[0])))
            drained_lo = level if value > 0 else vessel.floor + FILM_T
            cling = gw.shell("Cling", vessel.inner, drained_lo, levels[0][2], -WET_OFF, rings=rings,
                             segments=segments, facing="both")
            parts.append(gw.assign(cling, look.droplets(ctx, clear, levels[0][2], CLING, size, seed=i + 7)))
        out.append((stage, parts))
    return out


# ---------------------------------------------------------------- the straight glasses

def straight_glass(ctx, key, film, flutes=0, segments=SEGMENTS, bubbles=0.0, clear=0.0, cold=COLD_GLASS,
                   smudge_look=SMUDGE, bare_base=False):
    """A straight glass of Kit.Food.Models[key] (Highball, Tall, Rocks): FoodDrinks.straightGlass's thick base, tapered
    wall and rolled rim as one turned glass (fluted round its base when `flutes`), its drink, its ice (cubes, or the
    crescent), the glow stick when the dump stands one in it, a neutral overlay per stage (a fizzy drink's bubbles,
    `bubbles` of the cells as FIZZ; condensation as dense as `cold`) and the drink's last film. clear: the wall's
    colour moved this share darker above the floor: the see-through glass lays its colour over the drink behind it,
    and the house glass's pale colour greys a dark drink. smudge_look: the rim smudge (as SMUDGE). bare_base: the
    condensation starts at the inside floor's height, leaving the thick base clear."""
    v = models(ctx, key)
    bottom, top = gw.span(ctx)
    r_top = v["R"] + v["LipR"]  # the rim's outside, as the parts lip ring reaches
    r_bot = r_top * v["Taper"][0]
    base = bottom - FILL_GAP
    wall = [(r_bot, 0.0)]
    flute_top = base * FLUTE_REACH
    if flutes:
        wall.append((r_bot + (r_top - r_bot) * flute_top / v["H"], flute_top))
    wall.append((r_top, v["H"] - v["LipT"] / 2))
    vessel = gw.turned(wall, v["LipT"], v["Wall"] * BASE_WALL, base)
    glass_finish = finish_of(ctx, "Body")
    body = gw.body(ctx.mesh_name("Body"), vessel, segments)
    if flutes:
        assert segments % (4 * flutes) == 0, "%s: %d segments do not carry %d flutes" % (ctx.id, segments, flutes)
        gw.knurl(body, flutes, v["Wall"] * FLUTE_DEPTH, 0.0, flute_top)
    glass = look.glass(ctx, glass_finish, vessel.floor)
    if clear:
        ck.shift(glass, ck.height(glass, UNIT, vessel.floor - v["Wall"], vessel.floor), value=-clear)
    gw.assign(gw.final_uvs(body), glass)
    out = [ctx.tag(body, ROLE_SOLID, own_maps=True, **_tag_body(ctx, body, WARE_GLASS, glass_finish))]

    drink = gw.liquid(ctx.mesh_name("Fill"), vessel, bottom, top, FILL_GAP, segments=segments)
    drink.data.materials.append(ctx.material(ctx.liquid_piece()["finish"]))
    out.append(ctx.tag(drink, ROLE_LIQUID))

    levels, first = stages(ctx)
    if ctx.find("Ice"):
        ice_finish = finish_of(ctx, "Ice")
        if v.get("Crescent"):
            out += _crescents(ctx, v["Crescent"], vessel, levels, first, ice_finish)
        else:
            out += _cubes(ctx, ctx.find("Ice"), vessel, levels, first, ice_finish)
    stick = ctx.find("GlowStick")
    if stick:
        a, b = _piece_axis(stick[0])
        rod = capsule(ctx.mesh_name("Stirrer"), a, b, gw.radius(stick[0]))
        rod.data.materials.append(ctx.material(stick[0]["finish"]))  # the renders' colour; the game's is the finish
        out.append(ctx.tag(rod, ROLE_GLOW, finish=stick[0]["finish"]))

    heel = vessel.floor if bare_base else vessel.outer[0][1]
    for stage, parts in _glass_wet(ctx, vessel, heel, v["LipT"], glass_finish, levels, first, cold, 1.0,
                                   segments, gw.WALL_RINGS, bubbles=bubbles,
                                   smudge_look=smudge_look):
        out.append(_overlay(ctx, ctx.mesh_name("Wet", level_token(stage)), [stage], parts))
    out.append(_film(ctx, film, vessel.inner, vessel.floor, FILM_T, segments))
    return out


# ---------------------------------------------------------------- the footed vessels

def _bowl_curve(v, y0, y1, rim):
    """The bowl's outside from its foot (y0) to the lip's centre height (y1): FoodDrinks.bowlRadius's curve (Bowl.Base
    and Bowl.Curve), sampled smoothly, its rim at radius `rim`."""
    b = v["Bowl"]
    scale = rim / v["R"]
    out = []
    for k in range(BOWL_RINGS + 1):
        t = (k / BOWL_RINGS) ** BOWL_EASE
        share = b["Base"] + (1 - b["Base"]) * (1 - (1 - t) ** b["Curve"]) ** (1 / b["Curve"])
        out.append((v["R"] * scale * share, y0 + (y1 - y0) * t))
    return out


def footed_form(v, rim=None):
    """The turned form of a footed vessel (Kit.Food.Models' Coupe, Stem, Bowl or Cup): with a stem, a domed glass foot
    and a slim stem under a bowl thick at its foot; without, a foot ring under a bowl with a flat inside floor at the
    parts' floor height. rim: the rim's outside radius (default the parts lip ring's, R + LipR). Returns
    Footed(vessel, heel (the bowl's outside foot), lip (its rim's height), foot_top)."""
    foot, stem, b = v["Foot"], v["Stem"], v["Bowl"]
    fr, ft = foot["R"], foot["T"]
    zs = ft + stem["H"] + b["Floor"]
    lip_t = v["LipT"]
    y_lip = zs + b["H"] - lip_t / 2
    r_lip = v["R"] + v["LipR"] if rim is None else rim
    lip = gw.arc(r_lip - lip_t / 2, y_lip, lip_t / 2, 0.0, math.pi)[1:]
    if stem["H"] > 0:
        curve = _bowl_curve(v, zs, y_lip, r_lip)
        sr = stem["R"]
        join_r = sr * KNOP
        under = [(0.0, ft * FOOT_KICK), (fr * 0.7, ft * FOOT_KICK * 0.4), (fr - ft * 0.5, 0.0)]
        under += gw.arc(fr - ft * 0.5, ft * 0.5, ft * 0.5, -math.pi / 2, math.pi / 2)[1:]
        rise = [(sr * k, ft + stem["H"] * s) for k, s in STEM_SHAPE]
        outer = [p for p in curve if p[0] >= join_r]
        inner = inset(curve, lambda t: v["Wall"] * (1 + BOTTOM_THICK * (1 - t) ** 3))
        inner = ascending([(0.0, inner[0][1])] + [p for p in inner[1:] if p[0] > kit.POLE * 10])
        profile = under + rise + outer + lip + list(reversed(inner[:-1]))
        heel = outer[0][1]
        foot_top = ft
    else:
        curve = _bowl_curve(v, ft, y_lip, r_lip)
        under = [(0.0, ft * RECESS), (fr * FOOT_IN, ft * RECESS), (fr * FOOT_IN + ft * 0.4, 0.0),
                 (fr - ft * 0.4, 0.0), (fr, ft * 0.5), (fr * 0.98, ft)]
        fil = v["Wall"] * FILLET
        wall_in = inset(curve, lambda t: v["Wall"])
        wall_in = ascending([p for p in wall_in if p[1] > zs + fil])
        rw = kit.radius_at(wall_in, zs + fil)
        # the flat floor (its first two points level), the fillet, then the wall
        inner = [(0.0, zs), (rw - fil, zs)] + gw.arc(rw - fil, zs + fil, fil, -math.pi / 2, 0.0)[1:] + wall_in
        profile = under + curve + lip + list(reversed(inner[:-1]))
        outer = curve
        heel = ft
        foot_top = ft
    return Footed(gw.Vessel(profile, outer, inner, inner[0][1]), heel, y_lip + lip_t / 2, foot_top)


def footed(ctx, key, ware, film=None, segments=SEGMENTS, inlay=None, grooves=(), rim_from_box=False):
    """A footed vessel of Kit.Food.Models[key] in `ware` (FoodDrinks.stemmedVessel): its body, its drink per stage,
    and per stage what the drink leaves (see the module header). film: the glass's last film token (glass only).
    inlay (height share of the bowl, count): a celadon's sanggam band. grooves: brass rings, height shares.
    rim_from_box: the rim at parts_rim (a lip ring whose box meets its flats on one axis and its corners on the
    other), else at the lip ring's radius."""
    assert ware in WARES, ware
    assert ware != WARE_GLASS or film, "%s: a glass names its last film's token" % ctx.id
    v = models(ctx, key)
    f = footed_form(v, parts_rim(ctx) if rim_from_box else None)
    vessel = f.vessel
    finish = finish_of(ctx, "Bowl")
    body = gw.body(ctx.mesh_name("Body"), vessel, segments)
    lo_y, hi_y = f.heel, f.lip
    if ware == WARE_GLASS:
        mat = look.glass(ctx, finish, vessel.floor)
    elif ware == WARE_BRASS:
        mat = brass(ctx, finish, [lo_y + (hi_y - lo_y) * s for s in grooves])
    else:
        band = None
        if inlay is not None:
            y = lo_y + (hi_y - lo_y) * inlay[0]
            band = (y, kit.radius_at(vessel.outer, y), inlay[1])
        mat = celadon(ctx, finish, f.foot_top, band)
    gw.assign(gw.final_uvs(body), mat)
    out = [ctx.tag(body, ROLE_SOLID, own_maps=True, **_tag_body(ctx, body, ware, finish))]

    spec_bottom, top = gw.span(ctx)
    bottom = vessel.floor + FILL_GAP
    if ware != WARE_GLASS:
        # an opaque bowl or cup hides what is under the drink's surface, so its drink starts where the parts' Liquid
        # does (setFill's FullH as the spec's) unless that is under the floor
        bottom = max(bottom, spec_bottom)
    levels, first = stages(ctx, bottom)
    out += _staged_drink(ctx, vessel.inner, bottom, top, levels, segments)

    if ware == WARE_GLASS:
        cold = COLD_STEM
        for stage, parts in _glass_wet(ctx, vessel, f.heel, v["LipT"], finish, levels, first, cold, 1.0, segments,
                                       SHELL_RINGS):
            out.append(_overlay(ctx, ctx.mesh_name("Wet", level_token(stage)), [stage], parts))
        out.append(_film(ctx, film, vessel.inner, vessel.floor, POOL, segments))
        return out
    out += _ware_stages(ctx, vessel, ware, levels, segments)
    return out


def _ware_stages(ctx, vessel, ware, levels, segments):
    """Per stage, what a drink leaves in an opaque bowl or cup, all of it inside (the opaque wall never shows the
    level from outside): the drained wall keeps the drink's coat and tide lines; empty, the lees (or a last pool of
    tea, with a grain or two) on the floor. A stage with nothing to show gets no overlay."""
    out = []
    rgb = drink_rgb(ctx)
    coat = COAT[0] if CHILLED[ware] else COAT[1]
    full_level = levels[0][2]
    for i, (stage, value, level) in enumerate(levels):
        parts = []
        if i > 0:
            tides = [lv for _, val, lv in levels[:i] if val > 0]
            lo = level if value > 0 else vessel.floor + POOL
            coat_mesh = gw.shell("Coat", vessel.inner, lo, full_level + TIDE_W * 2, -WET_OFF, rings=SHELL_RINGS,
                                 segments=segments, facing="both")
            parts.append(gw.assign(coat_mesh, residue(ctx, rgb, lo, full_level, tides, coat,
                                                      TIDE_ON_BRASS if ware == WARE_BRASS else TIDE)))
        if value <= 0:
            pool = kit.fill("Pool", vessel.inner, vessel.floor + POOL, FILL_GAP, segments=segments)
            if coat > 0:
                parts.append(gw.assign(pool, lees(ctx, rgb, kit.radius_at(vessel.inner, vessel.floor) * LEES[0])))
            else:
                parts.append(gw.assign(pool, look.film(ctx, rgb, opacity=0.85)))
            if not CHILLED[ware]:
                parts += _grains(ctx, vessel, rgb)
        if parts:
            out.append(_overlay(ctx, ctx.mesh_name("Wet", level_token(stage)), [stage], parts))
    return out


def _grains(ctx, vessel, rgb):
    """A couple of roasted barley grains lying in the last pool."""
    out = []
    r_floor = kit.radius_at(vessel.inner, vessel.floor + POOL) * 0.6
    rnd = rng(ctx, "grains")
    for k, (x, y) in enumerate(kit.scatter(rnd.random(), GRAINS, r_floor, GRAIN[0] * 3)):
        prof = [(GRAIN[1] * math.sin(math.pi * s / 8) * (0.85 if s in (3, 4, 5) else 1.0), GRAIN[0] * (s / 4 - 1))
                for s in range(9)]
        g = kit.lathe("Grain%d" % k, prof, 12)
        ck.shade(g, gw.SHARP_DEG)
        turn = mathutils.Matrix.Rotation(math.pi / 2, 4, "X")
        yaw = mathutils.Matrix.Rotation(rnd.uniform(0, 2 * math.pi), 4, "Z")
        at = mathutils.Matrix.Translation((x, y, vessel.floor + POOL * 0.6))
        out.append(gw.assign(_to_world(g, at @ yaw @ turn), grain(ctx, rgb)))
    return out


# ---------------------------------------------------------------- the pourers

HANDLE_BAIL = "bail"  # the kettle's: an arc over the lid between two lugs
HANDLE_LOOP = "loop"  # the pot's: a strap loop on the side away from the spout


def pourer_form(v):
    """A pourer's closed body (FoodDrinks.pourer: Profile's slices smoothed into one belly over BodyH on a foot ring,
    a rolled rim round the opening and a seat under the lid). Returns (profile, line), line the belly's outside."""
    zb = v["FootT"]
    top = zb + v["BodyH"]
    step = v["BodyH"] / len(v["Profile"])
    rim = v["Wall"]
    mids = [(v["R"] * s, zb + (i + 0.5) * step) for i, s in enumerate(v["Profile"])]
    # the belly ends under the rim's roll: its last slice's midpoint moves up to it when the two nearly meet
    if top - rim - mids[-1][1] < step * 0.25:
        mids[-1] = (mids[-1][0], top - rim)
    else:
        mids.append((mids[-1][0], top - rim))
    line = smooth_line([(mids[0][0] * TUCK, zb)] + mids, CURVE_STEPS)
    r_top = line[-1][0]
    fr = v["R"] * v["FootR"]
    under = [(0.0, zb * RECESS), (fr * FOOT_IN, zb * RECESS), (fr * FOOT_IN + zb * 0.4, 0.0), (fr - zb * 0.4, 0.0),
             (fr, zb * 0.5)]
    roll = gw.arc(r_top - rim, top - rim, rim, 0.0, math.pi)[1:]
    seat = [(r_top - 2 * rim, top - rim * SEAT), (0.0, top - rim * SEAT)]
    return under + line + roll + seat, line


def _lid(name, v, top, opening, knob, clear=None):
    """The lid (FoodDrinks.pourer's Lid, LidDome and Knob) as one turned form: a flange down into the opening, the
    lid's disc with a rounded edge, its dome and the knob, a ball of the dump's Knob piece's size where it stands
    (`knob`), sunk into the dome as far as needed to keep its top under height `clear` (a bail over it)."""
    lid = v["Lid"]
    lr, lt, dome = lid["R"], lid["T"], lid["Dome"]
    flange = opening * LID_FLANGE
    yk = top + lt + dome["T"]
    kr = knob["size"][0] / 2
    kc = knob["cf"]["pos"][1] if clear is None else min(knob["cf"]["pos"][1], clear - kr)
    prof = [(0.0, top - v["Wall"] * SEAT * 0.5), (flange, top - v["Wall"] * SEAT * 0.5), (flange, top),
            (lr - lt * 0.5, top)]
    prof += gw.arc(lr - lt * 0.5, top + lt * 0.5, lt * 0.5, -math.pi / 2, math.pi / 2)[1:]
    prof += [(dome["R"] * 1.08, top + lt), (dome["R"], top + lt + dome["T"] * 0.35),
             (dome["R"] * 0.75, top + lt + dome["T"] * 0.85)]
    # the ball from where it meets the dome's top up to its pole
    prof += gw.arc(0.0, kc, kr, math.asin(max(-1.0, min(1.0, (yk - kc) / kr))), math.pi / 2, 6)
    obj = kit.lathe(name, prof)
    ck.shade(obj, gw.SHARP_DEG)
    return obj


def _spout_path(v, bend, stretch=1.0):
    """The spout's centre line, Blender x-z plane: from inside the belly (Spout.In, Z0) toward its tip (Out, Z1), its
    tip `stretch` times as far along that line, bowed up by `bend` of its length (a quadratic curve)."""
    sp = v["Spout"]
    a = mathutils.Vector((sp["In"], 0.0, sp["Z0"]))
    d = (mathutils.Vector((sp["Out"], 0.0, sp["Z1"])) - a) * stretch
    b = a + d
    lift = mathutils.Vector((-d.z, 0.0, d.x)).normalized() * d.length * bend
    c = a + d * 0.6 + lift

    def path(t):
        return a * (1 - t) ** 2 + c * 2 * (1 - t) * t + b * t * t
    return path


def _tip_reach(path, r_tip):
    """How far along +x a spout's open tip reaches: its end point plus its rim's radius across its tangent."""
    tan = (path(1.0) - path(1.0 - 1e-3)).normalized()
    return path(1.0).x + r_tip * math.sqrt(max(1.0 - tan.x ** 2, 0.0))


def _piece_reach(piece):
    """How far along +x a dumped cylinder reaches: its farther end plus its radius across its axis."""
    a, b = _piece_axis(piece)
    u = (b - a).normalized()
    return max(a.x, b.x) + gw.radius(piece) * math.sqrt(max(1.0 - u.x ** 2, 0.0))


def _spout_stretch(v, bend, target):
    """The stretch of _spout_path at which the bowed spout's tip reaches `target` along +x (the parts Spout's reach:
    bowing it shortens its reach), by bisection over STRETCH."""
    r_tip = v["Spout"]["R"] * SPOUT_TAPER[1]
    lo, hi = STRETCH
    for _ in range(BISECT):
        mid = (lo + hi) / 2
        if _tip_reach(_spout_path(v, bend, mid), r_tip) < target:
            lo = mid
        else:
            hi = mid
    return (lo + hi) / 2


def _spout(name, v, bend, stretch):
    """A tapered spout along _spout_path with a hollow mouth: its wall SPOUT_WALL of the tip thick, open SPOUT_DEPTH of
    its length back."""
    path = _spout_path(v, bend, stretch)
    r0, r1 = v["Spout"]["R"] * SPOUT_TAPER[0], v["Spout"]["R"] * SPOUT_TAPER[1]

    def r(t):
        return r0 + (r1 - r0) * t
    w = r1 * SPOUT_WALL
    rings = [(k / SPOUT_RINGS, r(k / SPOUT_RINGS), r(k / SPOUT_RINGS)) for k in range(SPOUT_RINGS + 1)]
    back = 4
    rings += [(1.0 - SPOUT_DEPTH * k / back, r(1.0 - SPOUT_DEPTH * k / back) - w,
               r(1.0 - SPOUT_DEPTH * k / back) - w) for k in range(back + 1)]
    return tube(name, path, rings, (0.0, 1.0, 0.0)), path, r


def _handle(name, v, kind, line, ware_mat):
    """The handle: a bail (an arc over the lid in the Blender y-z plane between two lugs standing proud of the belly)
    or a strap loop on the far side (-x). Returns the parts."""
    h = v["Handle"]
    if kind == HANDLE_BAIL:
        reach = kit.radius_at(line, h["Z"]) + h["Lug"]

        def path(t):
            return mathutils.Vector((0.0, reach * math.cos(math.pi * t), h["Z"] + h["Rise"] * math.sin(math.pi * t)))
        rings = [(k / HANDLE_RINGS, h["Rod"], h["Rod"]) for k in range(HANDLE_RINGS + 1)]
        parts = [tube(name, path, rings, (1.0, 0.0, 0.0), sides=12)]
        for side in (-1, 1):
            parts.append(ball("Lug", (0.0, side * reach, h["Z"]), h["Lug"] * LUG_SIZE, 16))
        return [gw.assign(p, ware_mat) for p in parts]
    mid, half = (h["Z0"] + h["Z1"]) / 2, (h["Z1"] - h["Z0"]) / 2

    def path(t):
        a = math.radians(-90 - 180 * EMBED + 180 * (1 + 2 * EMBED) * t)
        return mathutils.Vector((-(h["In"] + (h["Out"] - h["In"]) * math.cos(a)), 0.0, mid + half * math.sin(a)))
    rings = [(k / HANDLE_RINGS, h["Rod"] * STRAP[0], h["Rod"] * STRAP[1]) for k in range(HANDLE_RINGS + 1)]
    return [gw.assign(tube(name, path, rings, (0.0, 1.0, 0.0), sides=16), ware_mat)]


def _drip(ctx, path, r, wet_mat, drop, drop_size=1.0):
    """A drink's trail along the spout's underside from its mouth, and (`drop`) a drop hanging at the mouth, drop_size
    times DRIP's."""
    side = mathutils.Vector((0.0, 1.0, 0.0))

    def down_at(s):
        tan = (path(min(s + 1e-3, 1.0)) - path(max(s - 1e-3, 0.0))).normalized()
        n = side.cross(tan).normalized()
        return n if n.z < 0 else -n
    rv = r(1.0) * TRAIL * (1.0 if drop else DRY_TRAIL)

    def trail(t):
        s = 1.0 - RUN * t
        return path(s) + down_at(s) * (r(s) - rv * 0.3)
    rings = [(k / 10, rv * (1 - 0.85 * k / 10), rv * 1.6 * (1 - 0.85 * k / 10)) for k in range(11)]
    parts = [gw.assign(tube("Trail", trail, rings, side, sides=10), wet_mat)]
    if drop:
        rd = r(1.0) * DRIP * drop_size
        prof = [(0.0, 0.0), (rd * 0.5, -rd * 0.2), (rd, -rd), (rd * 0.85, -rd * 1.6), (rd * 0.4, -rd * 2.0),
                (0.0, -rd * 2.1)]
        d = kit.lathe("Drop", prof, 16)
        ck.shade(d, gw.SHARP_DEG)
        lip = path(1.0) + down_at(1.0) * r(1.0)
        parts.append(gw.assign(_to_world(d, mathutils.Matrix.Translation(lip)), wet_mat))
    return parts


def _spout_root(path, r, line):
    """The height just under the spout where it leaves the belly: the first point of its centre line outside the
    belly line, less the spout's radius there."""
    steps = SPOUT_RINGS * 4
    for k in range(steps + 1):
        p = path(k / steps)
        if math.hypot(p.x, p.y) >= kit.radius_at(line, p.z):
            return p.z - r(k / steps)
    raise AssertionError("the spout never leaves the belly")


def _run(ctx, line, root, foot, tip_r, share, rgb, fresh, segments, pale=None):
    """The drink's run down the belly under the spout, from `root` a share `share` of RUN_REACH of the way to `foot`:
    one tapered film on a band of the belly (run_film), so a longer run (one more pour) is a new shape."""
    length = (root - foot) * RUN_REACH * share
    half_w = tip_r * RUN_W * (pale.dried_w if pale and not fresh else 1)
    lo = root - length - half_w * RUN_BEAD * 2
    band = gw.shell("Run", line, lo, root + half_w, WET_OFF * 2, rings=SHELL_RINGS, segments=segments)
    r_mid = kit.radius_at(line, root - length / 2)
    return gw.assign(band, run_film(ctx, rgb, root, length, half_w, r_mid, fresh, pale))


def pourer(ctx, key, ware, handle, spout_bend, segments=SEGMENTS, inlay=None, grooves=()):
    """A pourer of Kit.Food.Models[key] (Kettle, Teapot) in `ware`: its body, lid, spout and handle as one mesh, the
    drink inside it (unseen; setFill moves it), and per stage its overlay, none showing the level through the opaque
    wall: on chilled brass, beads of condensation all over the belly, thinning as it warms; once poured, a drink's drop
    at the spout's mouth and its trail under the spout, and one run down the belly under the spout, longer with each
    pour; empty, the trail and the run dried to a thin film (and on brass the last sparse beads)."""
    assert ware in (WARE_BRASS, WARE_CELADON), ware
    v = models(ctx, key)
    profile, line = pourer_form(v)
    zb, top = v["FootT"], v["FootT"] + v["BodyH"]
    finish = finish_of(ctx, "Body")
    # the belly carries the grooves or the inlay band; the lid, spout and handle (crossing those heights) a plain copy
    if ware == WARE_BRASS:
        mat = brass(ctx, finish, [zb + v["BodyH"] * s for s in grooves])
        plain = brass(ctx, finish)
    else:
        band = None
        if inlay is not None:
            y = zb + v["BodyH"] * inlay[0]
            band = (y, kit.radius_at(line, y), inlay[1])
        mat = celadon(ctx, finish, zb, band)
        plain = celadon(ctx, finish, zb)
    body = gw.assign(kit.lathe("Belly", profile, segments), mat)
    ck.shade(body, gw.SHARP_DEG)
    opening = line[-1][0] - 2 * v["Wall"]
    # a bail arcs over the knob: the knob keeps one rod radius clear of the bail's underside (the parts' meet)
    h = v["Handle"]
    clear = h["Z"] + h["Rise"] - 2 * h["Rod"] if handle == HANDLE_BAIL else None
    parts = [body, gw.assign(_lid("Lid", v, top, opening, ctx.piece("Knob"), clear), plain)]
    spout, path, r = _spout("Spout", v, spout_bend, _spout_stretch(v, spout_bend, _piece_reach(ctx.piece("Spout"))))
    parts.append(gw.assign(spout, plain))
    parts += _handle("Handle", v, handle, line, plain)
    whole = gw.join(ctx.mesh_name("Body"), parts)
    out = [ctx.tag(whole, ROLE_SOLID, **_tag_body(ctx, whole, ware, finish))]

    bottom, full_top = gw.span(ctx)
    r_in = min(r_ for r_, _ in line) - v["Wall"] - FILL_GAP
    drink = kit.lathe(ctx.mesh_name("Fill"), [(0.0, bottom), (r_in, bottom), (r_in, full_top), (0.0, full_top)],
                      segments)
    drink.data.materials.append(ctx.material(ctx.liquid_piece()["finish"]))
    out.append(ctx.tag(drink, ROLE_LIQUID))

    levels, first = stages(ctx)
    rgb = drink_rgb(ctx)
    root = _spout_root(path, r, line)
    shoulder = line[-1][1]
    pours = len(levels) - 1
    pale = PALE_ON_BRASS if ware == WARE_BRASS else None
    # every stage's overlay is its own shape (the export refuses two of one shape): the run grows with each pour
    for i, (stage, value, _) in enumerate(levels):
        ps = []
        if CHILLED[ware]:
            beads = gw.shell("Beads", line, zb, shoulder, WET_OFF, rings=SHELL_RINGS, segments=segments)
            ps.append(gw.assign(beads, brass_beads(ctx, finish, zb, shoulder, COLD_KETTLE * max(value / first, LEFT),
                                                   BEAD_METAL, seed=i + 1)))
        if i > 0:
            if value > 0:
                drop = wet(ctx, rgb, 0.85, pale=pale)
            elif pale:  # dried on brass: a dull stain, no milk
                drop = wet(ctx, rgb_of(ctx, finish), 0.6 * pale.dried, rough=0.5)
                ck.shift(drop, 1.0, value=pale.stain)
            else:
                drop = wet(ctx, rgb, 0.6, rough=0.5)
            ps += _drip(ctx, path, r, drop, value > 0, pale.drop if pale else 1.0)
            run_rgb = rgb_of(ctx, finish) if pale and value <= 0 else rgb
            ps.append(_run(ctx, line, root, zb, r(1.0), i / pours, run_rgb, value > 0, segments, pale))
        if ps:  # a celadon pot as it comes to the table has none
            out.append(_overlay(ctx, ctx.mesh_name("Wet", level_token(stage)), [stage], ps))
    return out
