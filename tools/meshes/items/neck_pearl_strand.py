"""PEARL STRAND (NECK): a single strand of round pearls with a brass barrel clasp and a drop pearl, two meshes.

PearlStrand (colour; uniform roughness and metalness): the 66 pearls where the spec's Pearl balls lie, pulled in so the
strand just clears the neck form, and the larger Drop pearl at the front V. Real pearls are never identical: each is a
touch larger or smaller and a touch out of round (seeded, fixed), sized so neighbours touch. Each pearl is a smooth
pole-free sphere (a cube projected round) in its own tile of an item-made UV grid. The colour map carries the lustre
within the Pearl finish's own hue: each pearl its own tone (value) and warmth (a little less or more saturation), and
a soft nacre mottling over each.
PearlClasp (colour; uniform roughness and metalness): the brass barrel clasp at the back: a turned barrel with a
raised collar at each end, two fine grooves round its middle and a tapered cone where the strand enters; its colour map
is rubbed brass (darker in the grooves by baked self-occlusion, brighter on the raised collars). Two meshes because a
pearl is non-metal and brass is metal.
The NECK stand stays parts. Shapes are modelled in the item frame (Roblox axes, studs) and turned to Blender axes at
the end."""
import math
import random

import bmesh
import mathutils

from items import _neck_kit as kit
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

ITEM_ID = "neck_pearl_strand"
PEARL_NAME = "PearlStrand"
CLASP_NAME = "PearlClasp"
DETAILS = (
    ("front pearls and drop", (0.0, -0.12, -0.3), 0.35, 0, 15),
    ("clasp", (0.0, 0.03, 0.31), 0.12, 180, 15),
    ("pearls close", (0.0, -0.17, -0.27), 0.12, 0, 10),
)
PEARL_ROUGHNESS = 0.14  # uniform: a pearl's lustre (glossier than the finish's SmoothPlastic default)
CLASP_ROUGHNESS = 0.3
NECK_GAP = 0.012  # studs between the neck form and the strand's inside
PULL_FULL_Y, PULL_NONE_Y = 0.0, -0.2  # studs: at/above full pull toward the neck, below it none
TOUCH = 1.02  # a pearl's mean diameter as a fraction of the typical spacing to the nearest neighbour
SIZE_SPREAD = 0.05  # +- fraction a pearl's size varies
ROUND_SPREAD = 0.025  # +- fraction a pearl's axes differ (out of round)
SEED = 66
CUBE_DIV = 4  # subdivisions per cube face of a strand pearl
DROP_DIV = 7
DROP_STRETCH = 1.12  # the drop pearl's height over its width
TILES = 9  # UV grid side (67 pearls fit in 9 x 9)
TONE = (0.93, 1.03)  # a pearl's value low .. high
TONE_SAT = (0.85, 1.1)  # a pearl's saturation low .. high (cooler, whiter pearls and warmer, creamier ones)
NACRE = (260.0, 0.97, 1.03)  # nacre mottling: (noise scale per stud, value low, value high)
CLASP_SEGMENTS = 32
# the clasp's turned profile along its length (fraction of the dumped length from its centre, radius fraction of the
# dumped half-height): cone where the strand enters, collar, barrel with two grooves, collar, cone
CLASP_PROFILE = ((-0.5, 0.0), (-0.5, 0.32), (-0.44, 0.62), (-0.4, 0.98), (-0.3, 0.98), (-0.29, 0.86), (-0.12, 0.88),
                 (-0.1, 0.8), (-0.08, 0.88), (0.08, 0.88), (0.1, 0.8), (0.12, 0.88), (0.29, 0.86), (0.3, 0.98),
                 (0.4, 0.98), (0.44, 0.62), (0.5, 0.32), (0.5, 0.0))
COLLAR_MIN = 0.95  # profile radii at or above this are the raised collars, rubbed bright
BRASS_RUB = (0.92, 1.12)  # brass value: in the body .. on the collars
BRASS_AO = (0.015, 0.72)


def _cube_sphere(bm, centre, radii, div, tile, tones):
    """A pole-free sphere: each cube face's grid projected round. UVs: the six faces in a 3 x 2 net inside the tile."""
    u0, v0, size = kit.tile_origin(tile, TILES)
    cell = size / 3
    faces_uv = []
    axes = ((0, 1, 2), (0, 2, 1), (1, 2, 0))
    k = 0
    for ax in axes:
        for sign in (1, -1):
            grid = []
            for i in range(div + 1):
                row = []
                for j in range(div + 1):
                    p = [0.0, 0.0, 0.0]
                    p[ax[0]] = -1 + 2 * i / div
                    p[ax[1]] = (-1 + 2 * j / div) * sign
                    p[ax[2]] = sign
                    d = mathutils.Vector(p).normalized()
                    v = bm.verts.new(centre + mathutils.Vector((d.x * radii[0], d.y * radii[1], d.z * radii[2])))
                    for layer, value in tones:
                        v[layer] = value
                    row.append(v)
                grid.append(row)
            cu, cv = u0 + cell * (k % 3), v0 + cell * 1.5 * (k // 3)
            for i in range(div):
                for j in range(div):
                    f = bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
                    faces_uv.append((f, [(cu + cell * a / div, cv + cell * 1.5 * b / div)
                                         for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]))
            k += 1
    kit.tile_uv(bm, faces_uv)


def _pearl_colour(mat):
    sh = kit.Shade(mat)
    tone = sh.attribute("tone")
    nacre = sh.span(sh.noise((NACRE[0],) * 3, detail=3.0, distortion=0.8), NACRE[1], NACRE[2])
    value = sh.op("MULTIPLY", sh.span(tone, TONE[0], TONE[1]), nacre)
    sh.apply(value, saturation=sh.span(sh.attribute("warmth"), TONE_SAT[0], TONE_SAT[1]))


def _brass_colour(mat):
    sh = kit.Shade(mat)
    rub = sh.span(sh.attribute("wear"), BRASS_RUB[0], BRASS_RUB[1])
    ao = sh.span(sh.ao(BRASS_AO[0]), BRASS_AO[1], 1.0)
    sh.apply(sh.op("MULTIPLY", rub, ao))


def build(ctx):
    u = ctx.unit
    groups = kit.pieces_by_name(ctx)
    pearls, drop, clasp = groups["Pearl"], groups["Drop"][0], groups["Clasp"][0]
    spec_r = pearls[0]["size"][0] * u / 2
    rest_r = kit.neck_radius(ctx) + NECK_GAP + spec_r
    pulled = kit.snug([mathutils.Vector(ctx.studs(p["cf"]["pos"])) for p in pearls], rest_r, PULL_FULL_Y,
                      PULL_NONE_Y)
    nearest = sorted(min((a - b).length for j, b in enumerate(pulled) if j != i) for i, a in enumerate(pulled))
    spacing = nearest[len(nearest) // 2]  # the median: a few tighter pairs overlap by a hair, never a gap
    radius = min(spec_r, TOUCH * spacing / 2)

    rng = random.Random(SEED)
    pearl_mat = ctx.material(pearls[0]["finish"])
    _pearl_colour(pearl_mat)
    bm = bmesh.new()
    tone, warmth = kit.float_layer(bm, "tone"), kit.float_layer(bm, "warmth")
    for i, c in enumerate(pulled):
        r = radius * (1 + rng.uniform(-SIZE_SPREAD, SIZE_SPREAD))
        radii = tuple(r * (1 + rng.uniform(-ROUND_SPREAD, ROUND_SPREAD)) for _ in range(3))
        _cube_sphere(bm, c, radii, CUBE_DIV, i, ((tone, rng.random()), (warmth, rng.random())))
    dc = mathutils.Vector(ctx.studs(drop["cf"]["pos"]))
    dr = drop["size"][0] * u / 2
    _cube_sphere(bm, dc, (dr, dr * DROP_STRETCH, dr), DROP_DIV, len(pulled), ((tone, 0.75), (warmth, 0.5)))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)  # weld each sphere's six cube faces
    pearl = kit.shade_smooth(kit.to_object(PEARL_NAME, bm, pearl_mat))

    # the clasp: a turned barrel at the back, centred on the strand, its axis along the strand's tangent there
    cc = mathutils.Vector(ctx.studs(clasp["cf"]["pos"]))
    cr = math.hypot(cc.x, cc.z)
    cc = mathutils.Vector((cc.x * rest_r / cr, cc.y, cc.z * rest_r / cr))
    radial = mathutils.Vector((cc.x, 0, cc.z)).normalized()
    tangent = mathutils.Vector((-radial.z, 0, radial.x))
    up = mathutils.Vector((0, 1, 0))
    sx, sy, sz = ctx.studs(clasp["size"])
    half = min(sy, sz) / 2
    bm = bmesh.new()
    wear = kit.float_layer(bm, "wear")
    rows = []
    for x, rf in CLASP_PROFILE:
        row = []
        for k in range(CLASP_SEGMENTS):
            a = 2 * math.pi * k / CLASP_SEGMENTS
            v = bm.verts.new(cc + tangent * (x * sx) + (up * math.cos(a) + radial * math.sin(a)) * (rf * half))
            v[wear] = 1.0 if rf >= COLLAR_MIN else 0.0
            row.append(v)
        rows.append(row)
    for i in range(len(rows) - 1):
        for k in range(CLASP_SEGMENTS):
            k2 = (k + 1) % CLASP_SEGMENTS
            bm.faces.new((rows[i][k], rows[i + 1][k], rows[i + 1][k2], rows[i][k2]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-7)  # the profile's ends close to a point on the axis
    clasp_mat = ctx.material(clasp["finish"])
    _brass_colour(clasp_mat)
    cl = kit.to_object(CLASP_NAME, bm, clasp_mat)
    kit.shade_smooth(cl)

    return [
        ctx.tag(pearl, KIND_TEXTURED, maps=(MAP_COLOR,), uniform={MAP_ROUGHNESS: PEARL_ROUGHNESS, MAP_METALNESS: 0.0}),
        ctx.tag(cl, KIND_TEXTURED, maps=(MAP_COLOR,), uniform={MAP_ROUGHNESS: CLASP_ROUGHNESS, MAP_METALNESS: 1.0}),
    ]
