"""Forms for the table's glassware family (glasses, bottles and what a drink leaves on them), on the kit's lathe so a
form built twice from the same numbers is the same mesh with the same UVs. Blender axes (z up), studs, origin at the
foot centre. Sizes come from the caller (the dump's pieces and Kit values via ctx), never typed here. Looks are in
table/_glass_look.py. Used by the shot glass, pint glass, bottles and props; the brief 72 item 18 vessels (highball,
tall, rocks, coupe and stemmed glasses, kettle, teapot) reuse turned() with their own walls.

A vessel is a closed turned profile: the outside climbing from the underside to the lip, over the lip, and the inside
back down to the floor. Each form returns a Vessel: the profile, `outer` and `inner` (ascending (r, y) wall lines, for
kit.radius_at) and `floor` (the inside floor's height).

    tumbler(r_bot, r_top, h, wall_bot, wall_top, base, ...)    a flared glass with a thick base and a rolled lip
    turned(outer_wall, wall_top, wall_bot, base, ...)          the same from any outer wall line (a curved glass)
    bottle(r, h, body_top, neck_y, neck_r, neck_top_r, lip_y, lip_r, wall, base, ...)   a bottle with a punt
    body(name, vessel, segments)                 the vessel as a smooth-shaded mesh
    final_uvs(obj, inset)                        a turned mesh's surface UVs fitted into 0..1 (an own_maps mesh: a cup
                                                 flair slot's glass shared by several items, a film with its own set),
                                                 so its bake never wraps
    span(ctx), levels(ctx)                       the Liquid's bottom and full top; each stage's (name, value, level)
    level(stage)                                 a stage mesh's upload token: Level and the stage's count (fill3,
                                                 shots7 -> Level3, Level7), so names follow the vessel, never a serving
    liquid(name, vessel, bottom, top, gap)       the drink from bottom to its full top, capped inside the wall so a
                                                 setFill squash stays inside the glass
    shell(name, wall, y0, y1, off)               an open band following a wall line `off` out (an overlay)
    disc(name, r, y, t)                          a thin lens at height y (a film, dried foam)
    head(name, r, y, h, side, seed, bumps)       a foam head standing on the drink at y
    wrap(name, r, y0, y1, arc, t)                a label sheet `arc` radians round the front (Blender +x)
    knurl(obj, count, depth, z0, z1)             fine ribs round a turned part between two heights
    join(name, objs)                             one mesh from several (each keeps its material)
    assign(obj, mat)                             the object's one material
    lo(piece), hi(piece), radius(piece)          an upright dumped cylinder's bottom, top and radius
"""
import math
from collections import namedtuple

import bmesh
import mathutils
from mathutils import noise

from items import _cup_kit as ck
from lib import geometry
from table import _kit as kit

Vessel = namedtuple("Vessel", "profile outer inner floor")

ARC_STEPS = 4  # points per quarter round (lip, heel, fillet)
WALL_RINGS = 4  # rings along a straight wall, so the relief and smooth shading have vertices to work with
SHARP_DEG = 50.0  # edges sharper than this stay crisp (the underside's contact ring); the rest shade smooth
LIQUID_RINGS = 4
UV_INSET = 0.008  # UV units kept clear inside an own set's edge (wider than the bake margin, lib/bake.MARGIN_PX)
WALL_SHARE = 0.9  # a liquid is never wider than the floor's inside radius plus this share of the wall there


def arc(cx, cy, rad, a0, a1, steps=ARC_STEPS):
    """Points on a circle from angle a0 to a1 (radians), both ends included."""
    return [(cx + rad * math.cos(a0 + (a1 - a0) * k / steps), cy + rad * math.sin(a0 + (a1 - a0) * k / steps))
            for k in range(steps + 1)]


def _resample(line, rings=WALL_RINGS):
    """A wall line [(r, y), ...] with `rings` evenly spaced points per segment."""
    out = [line[0]]
    for (r0, y0), (r1, y1) in zip(line, line[1:]):
        out.extend((r0 + (r1 - r0) * k / rings, y0 + (y1 - y0) * k / rings) for k in range(1, rings + 1))
    return out


def turned(outer_wall, wall_top, wall_bot, base, heel=None, kick=None, fillet=None):
    """A glass from its outer wall line [(r, y), ...] (ascending, from the heel's top to the lip's centre height): a
    rolled lip as thick as wall_top, the inside wall_bot in from the outside at the floor narrowing to wall_top at the
    lip, a flat floor at `base`, a rounded heel (radius `heel`) and an underside rising `kick` at the centre."""
    heel = wall_bot * 0.5 if heel is None else heel
    kick = base * 0.15 if kick is None else kick
    fillet = wall_bot * 0.8 if fillet is None else fillet
    r_heel, y_heel = outer_wall[0]
    r_lip, y_lip = outer_wall[-1]
    under = [(0.0, kick), (r_heel - heel * 2.0, 0.0)] + arc(r_heel - heel, heel, heel, -math.pi / 2, 0.0)[:-1]
    outer = _resample([(r_heel, max(y_heel, heel))] + list(outer_wall[1:]))
    lip = arc(r_lip - wall_top / 2, y_lip, wall_top / 2, 0.0, math.pi)[1:]

    def inside_r(y):
        share = (y - base) / max(y_lip - base, 1e-9)
        return kit.radius_at(outer, y) - (wall_bot + (wall_top - wall_bot) * min(max(share, 0.0), 1.0))

    ys = [base + fillet + (y_lip - base - fillet) * k / WALL_RINGS for k in range(WALL_RINGS + 1)]
    inner_wall = [(inside_r(y), y) for y in ys]
    r_in = inner_wall[0][0]
    fil = arc(r_in - fillet, base + fillet, fillet, 0.0, -math.pi / 2)
    inner = [(r, y) for r, y in reversed(fil)] + inner_wall[1:]
    down = list(reversed(inner_wall[:-1])) + fil[1:] + [(0.0, base)]
    profile = under + outer + lip + down
    return Vessel(profile, outer, inner, base)


def tumbler(r_bot, r_top, h, wall_bot, wall_top, base, heel=None, kick=None, fillet=None):
    """A straight flared glass: outside radius r_bot at the heel to r_top at the lip, h tall to the lip's top."""
    return turned([(r_bot, 0.0), (r_top, h - wall_top / 2)], wall_top, wall_bot, base, heel, kick, fillet)


def _shoulder(r0, y0, r1, y1, steps):
    """An S-curved shoulder from (r0, y0) to (r1, y1): an eased radius over evenly climbing heights."""
    return [(r1 + (r0 - r1) * (1 + math.cos(math.pi * k / steps)) / 2, y0 + (y1 - y0) * k / steps)
            for k in range(steps + 1)]


def bottle(r, h, body_top, neck_y, neck_r, neck_top_r, lip_y, lip_r, wall, base, heel=None, punt=None,
           shoulder_steps=8):
    """A bottle: a body of radius r to body_top, an S shoulder to neck_r at neck_y, a neck narrowing to neck_top_r at
    lip_y, a rolled lip bead of radius lip_r to the top h; walls `wall` thick, a flat inside floor at `base` and a
    punt (the underside rising `punt` at the centre)."""
    heel = wall * 1.5 if heel is None else heel
    punt = base * 0.5 if punt is None else punt
    bead = (h - lip_y) / 2
    under = [(0.0, punt), (r * 0.55, punt * 0.6), (r - heel * 2.0, 0.0)] + arc(r - heel, heel, heel,
                                                                                -math.pi / 2, 0.0)[:-1]
    body = _resample([(r, heel), (r, body_top)])
    sh = _shoulder(r, body_top, neck_r, neck_y, shoulder_steps)
    neck = _resample([(neck_r, neck_y), (neck_top_r, lip_y)], 4)
    lip = [(lip_r - bead * 0.3, lip_y + bead * 0.2)] + arc(lip_r - bead, lip_y + bead, bead, -math.pi / 4,
                                                             math.pi / 2)[1:]
    mouth = neck_top_r - wall
    top = [(mouth + wall * 0.2, h), (mouth, h - wall * 0.5)]
    outer = body + sh[1:] + neck[1:]
    inner_sh = [(max(rr - wall, mouth), y - wall * 0.5) for rr, y in sh]
    fillet = wall
    inner_body = [(r - wall, y) for _, y in _resample([(r, base + fillet), (r, body_top - wall * 0.5)])]
    fil = arc(r - wall - fillet, base + fillet, fillet, 0.0, -math.pi / 2)
    inner = ([(rr, y) for rr, y in reversed(fil)] + inner_body[1:] + inner_sh[1:] +
             [(mouth, neck_y + (h - neck_y) * 0.5), (mouth, h - wall * 0.5)])
    profile = under + outer + lip + top + list(reversed(inner))[1:] + [(0.0, base)]
    return Vessel(profile, outer, inner, base)


def body(name, vessel, segments=kit.SEGMENTS):
    obj = kit.lathe(name, vessel.profile, segments)
    ck.shade(obj, SHARP_DEG)
    return obj


def final_uvs(obj, inset=UV_INSET):
    """Fits a turned mesh's surface UVs (u round the axis 0..1, v the profile's length over the circumference, which
    passes 1 on a glass taller than it is round) into [inset, 1 - inset] both ways, keeping their proportions along
    each axis: the final layout of an own_maps mesh, the same in every item that shows it."""
    data = obj.data.uv_layers.active.data
    us = [d.uv[0] for d in data]
    vs = [d.uv[1] for d in data]
    u0, v0 = min(us), min(vs)
    su = (1 - 2 * inset) / max(max(us) - u0, 1e-9)
    sv = (1 - 2 * inset) / max(max(vs) - v0, 1e-9)
    for d in data:
        d.uv = (inset + (d.uv[0] - u0) * su, inset + (d.uv[1] - v0) * sv)
    return obj


LIQUID_TOKEN = "Liquid"  # the drink mesh's upload token in every vessel (a drink or serving word could be flagged)
LEVEL_TOKEN = "Level"


def level(stage):
    """A vessel's stage mesh token: LEVEL_TOKEN and the count the stage name ends in (fill3 -> Level3, shots7 ->
    Level7)."""
    digits = stage[len(stage.rstrip("0123456789")):]
    assert digits, "stage %r ends in no count" % stage
    return LEVEL_TOKEN + digits


def span(ctx):
    """(bottom, full top) of the item's Liquid in item height, from the dump (its RelCF and FullH; +X its height)."""
    cf, full_h = ctx.liquid_frame()
    c = cf.translation[1]
    return c - full_h / 2, c + full_h / 2


def levels(ctx):
    """[(stage, value, level)] in the dump's stage order: the drink's top at each stage's fill value."""
    bottom, top = span(ctx)
    return [(s, ctx.stage(s)["value"], bottom + (top - bottom) * ctx.stage(s)["value"]) for s in ctx.stages]


def liquid(name, vessel, bottom, top, gap, rings=LIQUID_RINGS, segments=kit.SEGMENTS):
    """The drink from `bottom` to its full `top`, `gap` in from the inside wall but never wider than the wall's inner
    share (WALL_SHARE) at the bottom, so FoodDrinks.setFill's squash (the full shape shortened about its bottom) keeps
    it inside the glass at every level."""
    r_floor_in = kit.radius_at(vessel.inner, bottom)
    r_floor_out = kit.radius_at(vessel.outer, bottom)
    cap = r_floor_in + WALL_SHARE * (r_floor_out - r_floor_in)
    walls = [(min(kit.radius_at(vessel.inner, y) - gap, cap), y)
             for y in (bottom + (top - bottom) * k / rings for k in range(rings + 1))]
    walls[0] = (walls[0][0] - gap, bottom)  # a rounded bottom edge, clear of the floor's fillet
    obj = kit.lathe(name, [(0.0, bottom)] + walls + [(0.0, top)], segments)
    ck.shade(obj, SHARP_DEG)
    return obj


FACING = ("out", "both")  # a shell's faces: away from the axis only, or both ways (a second, flipped layer)


def _face_out(obj):
    """Turns every face of a turned band to face away from the axis."""
    me = obj.data
    for p in me.polygons:
        c = p.center
        if p.normal.x * c.x + p.normal.y * c.y < 0:
            p.flip()
    me.update()


def shell(name, wall, y0, y1, off, rings=WALL_RINGS, segments=kit.SEGMENTS, facing=FACING[0]):
    """An open band from y0 to y1 following the ascending wall line `wall` [(r, y)] at `off` studs out (negative:
    in), for an overlay. Roblox draws a mesh's front faces only: facing "out" for condensation (seen from outside),
    "both" for what sits inside a see-through glass (lace, drops), seen from outside through the near wall and from
    inside on the far wall."""
    assert facing in FACING, facing
    pts = [(kit.radius_at(wall, y) + off, y) for y in (y0 + (y1 - y0) * k / rings for k in range(rings + 1))]
    obj = kit.lathe(name, pts, segments)
    _face_out(obj)
    if facing == FACING[1]:
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        dup = bmesh.ops.duplicate(bm, geom=list(bm.faces))
        bmesh.ops.reverse_faces(bm, faces=[g for g in dup["geom"] if isinstance(g, bmesh.types.BMFace)])
        bm.to_mesh(obj.data)
        bm.free()
    ck.shade(obj, SHARP_DEG)
    return obj


def disc(name, r, y, t, segments=kit.SEGMENTS):
    """A thin lens of radius r lying on height y, t thick at the centre, thinning to its edge."""
    obj = kit.lathe(name, [(0.0, y), (r, y), (r * 0.92, y + t * 0.6), (r * 0.6, y + t), (0.0, y + t)], segments)
    ck.shade(obj, SHARP_DEG)
    return obj


def head(name, r, y, h, side, seed, bumps, segments=kit.SEGMENTS):
    """A foam head on a drink whose top is y: straight sides `side` tall against the glass, then a soft dome to y + h,
    its top pushed up and down by `bumps` of h with noise (seeded)."""
    dome = h - side
    rings = 8
    prof = [(0.0, y), (r, y), (r, y + side * 0.5), (r, y + side)]
    prof += [(r * math.cos(math.pi / 2 * k / rings), y + side + dome * math.sin(math.pi / 2 * k / rings))
             for k in range(1, rings)] + [(0.0, y + h)]
    obj = kit.lathe(name, prof, segments)
    off = mathutils.Vector((seed * 7.31, seed * 3.17, seed * 1.93))
    for v in obj.data.vertices:
        if v.co.z > y + side * 0.5:
            v.co.z += h * bumps * noise.noise(v.co / max(r, 1e-6) * 3.0 + off)
    ck.shade(obj, SHARP_DEG)
    return obj


def wrap(name, r, y0, y1, arc, t, steps_per_rad=24, rings=2):
    """A label sheet t thick whose outside is at radius r, from y0 to y1, `arc` radians round, centred on Blender +x
    (the item's front). Smart UVs (the atlas packs it)."""
    bm = bmesh.new()
    n = max(4, int(arc * steps_per_rad))
    grid = {}
    for side, rr in ((0, r), (1, r - t)):
        for i in range(n + 1):
            a = -arc / 2 + arc * i / n
            for j in range(rings + 1):
                grid[side, i, j] = bm.verts.new((rr * math.cos(a), rr * math.sin(a), y0 + (y1 - y0) * j / rings))

    def quad(*vs):
        bm.faces.new(vs)

    for i in range(n):
        for j in range(rings):
            quad(grid[0, i, j], grid[0, i + 1, j], grid[0, i + 1, j + 1], grid[0, i, j + 1])
            quad(grid[1, i, j + 1], grid[1, i + 1, j + 1], grid[1, i + 1, j], grid[1, i, j])
        quad(grid[0, i, 0], grid[1, i, 0], grid[1, i + 1, 0], grid[0, i + 1, 0])
        quad(grid[0, i + 1, rings], grid[1, i + 1, rings], grid[1, i, rings], grid[0, i, rings])
    for j in range(rings):
        quad(grid[0, 0, j + 1], grid[1, 0, j + 1], grid[1, 0, j], grid[0, 0, j])
        quad(grid[0, n, j], grid[1, n, j], grid[1, n, j + 1], grid[0, n, j + 1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = geometry._object(name, bm)
    ck.shade(obj, SHARP_DEG)
    return obj


def knurl(obj, count, depth, z0, z1):
    """Ribs round a turned part (axis Blender z): vertices between heights z0 and z1 pushed out by up to `depth` with
    the angle, `count` ribs round. Needs a lathe of a multiple of 4 x count segments to show crisp."""
    for v in obj.data.vertices:
        if z0 <= v.co.z <= z1:
            rr = math.hypot(v.co.x, v.co.y)
            if rr <= kit.POLE:
                continue
            a = math.atan2(v.co.y, v.co.x)
            k = 1 + depth * (0.5 + 0.5 * math.cos(count * a)) / rr
            v.co.x *= k
            v.co.y *= k
    obj.data.update()
    return obj


def join(name, objs):
    if len(objs) == 1:
        objs[0].name = objs[0].data.name = name
        return objs[0]
    return geometry.join(name, objs)


def assign(obj, mat):
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return obj


def lo(piece):
    """The bottom height of an upright dumped cylinder (its X is its height axis)."""
    return piece["cf"]["pos"][1] - piece["size"][0] / 2


def hi(piece):
    return piece["cf"]["pos"][1] + piece["size"][0] / 2


def radius(piece):
    return piece["size"][1] / 2
