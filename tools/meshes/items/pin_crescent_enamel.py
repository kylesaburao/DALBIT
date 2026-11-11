"""CRESCENT ENAMEL (PIN slot; "an ivory enamel crescent, its outline in brass, two brass stars in its hollow").

One mesh, two materials: the brass is metal and the ivory enamel is not, so it asks for the colour map and a baked
metalness map (1 FBX + 2 PNG). Roughness comes from the material default.

An ivory enamel lune domed like a cabochon, set into a wider brass lune that frames it with a low rounded lip, and two
faceted brass stars (a raised five-point star each) floating in the hollow as in the parts version.

Modelled in a pin frame (a, b, c): a is the viewer's right, b up, c toward the viewer (-Z of the item), so the item's
x is -a. Every size and place comes from the parts reference pieces (the dump), in item units, then ctx.studs.
"""
import math

import bmesh
import mathutils

from lib import geometry
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS

# Close-up views for the turnaround: (label, centre, framed width, azimuth, elevation), item units.
DETAILS = (
    ("crescent and stars", (-0.005, 0.0, -0.05), 0.15, 0, 0),
    ("crescent, raking", (-0.03, 0.02, -0.05), 0.09, 35, 35),
    ("stars", (0.02, 0.01, -0.05), 0.06, 25, 30),
)

ITEM_ID = "pin_crescent_enamel"
MESH_NAME = "CrescentEnamelPin"
FINISH_ENAMEL, FINISH_BRASS = "Enamel", "Brass"
PIECE_ENAMEL, PIECE_OUTLINE, PIECE_STAR = "Crescent", "Outline", "Star"

# pin frame (a, b, c) -> Blender world: a = -item x, c = -item z
PIN_TO_BLENDER = mathutils.Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))

LENGTH_STEPS = 64  # along a lune
WIDTH_STEPS = 12  # across a lune, spaced closer toward its edges
ENAMEL_POWER = 2.0  # cross-section exponent: 2 is an ellipse (a cabochon)
BRASS_POWER = 3.2  # squarer: a low rounded lip with steeper sides
STAR_POINTS = 5
STAR_INNER_RATIO = 0.44  # inner radius / outer radius of a star
STAR_WALL = 0.0025  # the straight back part of a star below its facets (item units)
STAR_RISE = 0.0040  # the facets' height above the wall, at the centre
BEVEL = 0.0004  # star edge softening (item units)


def _piece(ctx, name):
    return [p for p in ctx.worn_pieces() if p["name"] == name]


def _lune_fit(blocks):
    """Outer radius, the hollow's nearest radius on the body side, and half the angular span of the lune, fitted from
    its blocks (each sits at radius rc with radial width w; the tips are half a block step beyond the end blocks)."""
    ang = sorted(math.atan2(b["cf"]["pos"][1], -b["cf"]["pos"][0]) for b in blocks)
    outer = max(math.hypot(*b["cf"]["pos"][:2]) + b["size"][1] / 2 for b in blocks)
    widest = max(blocks, key=lambda b: b["size"][1])
    inner_near = outer - widest["size"][1]
    step = (ang[-1] - ang[0]) / (len(ang) - 1)
    return outer, inner_near, (ang[-1] - ang[0]) / 2 + step / 2


def _lune(ctx, name, blocks, base, power):
    """A true lune (outer circle's arc against an inner circle through the same tips), flat base at c = base, its
    top at the blocks' top, domed across its width with a superellipse section. Body on +a."""
    R, inner_near, half_span = _lune_fit(blocks)
    tx, ty = R * math.cos(half_span), R * math.sin(half_span)
    m = (tx * tx + ty * ty - inner_near * inner_near) / (2 * (inner_near - tx))
    r_in = inner_near + m
    inner_span = math.atan2(ty, tx + m)
    top = -blocks[0]["cf"]["pos"][2] + blocks[0]["size"][2] / 2
    bm = bmesh.new()
    K, S = LENGTH_STEPS, WIDTH_STEPS
    grid = []
    for k in range(K + 1):
        f = k / K * 2 - 1
        o = (R * math.cos(f * half_span), R * math.sin(f * half_span))
        i = (-m + r_in * math.cos(f * inner_span), r_in * math.sin(f * inner_span))
        if k in (0, K):
            grid.append([bm.verts.new((o[0], o[1], base))] * (S + 1))
            continue
        row = []
        for j in range(S + 1):
            t = (1 - math.cos(math.pi * j / S)) / 2
            z = base + (top - base) * (1 - abs(2 * t - 1) ** power) ** (1 / power)
            row.append(bm.verts.new((o[0] + (i[0] - o[0]) * t, o[1] + (i[1] - o[1]) * t, z)))
        grid.append(row)
    for k in range(K):
        for j in range(S):
            bm.faces.new(list(dict.fromkeys((grid[k][j], grid[k + 1][j], grid[k + 1][j + 1], grid[k][j + 1]))))
    bm.faces.new([grid[k][0] for k in range(K + 1)] + [grid[k][S] for k in range(K - 1, 0, -1)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    s = ctx.studs
    for v in bm.verts:
        v.co = mathutils.Vector((s(v.co.x), s(v.co.y), s(v.co.z)))
    return geometry._object(name, bm)


def _star(ctx, star):
    """A five-point faceted star: a straight back wall, then a low pyramid (each arm a ridge) toward the viewer. The
    ball's diameter is the star's width and its centre height is the star's middle."""
    pos = star["cf"]["pos"]
    outer = star["size"][0] / 2
    inner = outer * STAR_INNER_RATIO
    ca, cb, cc = -pos[0], pos[1], -pos[2]
    back = cc - (STAR_WALL + STAR_RISE) / 2
    wall_top = back + STAR_WALL
    front = wall_top + STAR_RISE
    bm = bmesh.new()
    low, high = [], []
    for k in range(STAR_POINTS * 2):
        ang = math.pi / 2 + math.pi * k / STAR_POINTS
        r = outer if k % 2 == 0 else inner
        xy = (ca + r * math.cos(ang), cb + r * math.sin(ang))
        low.append(bm.verts.new((*xy, back)))
        high.append(bm.verts.new((*xy, wall_top)))
    apex = bm.verts.new((ca, cb, front))
    n = len(low)
    for k in range(n):
        k2 = (k + 1) % n
        bm.faces.new((low[k], low[k2], high[k2], high[k]))
        bm.faces.new((high[k], high[k2], apex))
    bm.faces.new(low[::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    s = ctx.studs
    for v in bm.verts:
        v.co = mathutils.Vector((s(v.co.x), s(v.co.y), s(v.co.z)))
    obj = geometry._object("Star", bm)
    geometry.bevel(obj, s(BEVEL), segments=2)
    return obj


def build(ctx):
    enamel_mat, brass = ctx.material(FINISH_ENAMEL), ctx.material(FINISH_BRASS)
    enamel_blocks, outline_blocks = _piece(ctx, PIECE_ENAMEL), _piece(ctx, PIECE_OUTLINE)
    enamel_base = -enamel_blocks[0]["cf"]["pos"][2] - enamel_blocks[0]["size"][2] / 2
    outline_base = -outline_blocks[0]["cf"]["pos"][2] - outline_blocks[0]["size"][2] / 2
    enamel = _lune(ctx, "Enamel", enamel_blocks, enamel_base, ENAMEL_POWER)
    outline = _lune(ctx, "Outline", outline_blocks, outline_base, BRASS_POWER)
    stars = [_star(ctx, st) for st in _piece(ctx, PIECE_STAR)]
    enamel.data.materials.append(enamel_mat)
    for o in [outline] + stars:
        o.data.materials.append(brass)
    parts = [enamel, outline] + stars
    for o in parts:
        o.matrix_world = PIN_TO_BLENDER
    smooth_faces = sum(len(o.data.polygons) for o in (enamel, outline))
    mesh = geometry.join(MESH_NAME, parts)
    geometry.smooth(mesh)
    for poly in mesh.data.polygons[smooth_faces:]:  # the stars stay faceted: flat faces, crisp ridges
        poly.use_smooth = False
    return [ctx.tag(mesh, KIND_TEXTURED, maps=(MAP_COLOR, MAP_METALNESS))]
