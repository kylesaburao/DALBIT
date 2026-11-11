"""VIP CRESCENT PIN (PIN slot, VIP set; "gold crescent on black enamel"): a lapel pin facing the wearer's front (-Z).
A domed black enamel disc set in a polished gold bezel, a raised gold lune and a small faceted gold star in its hollow.

One mesh, two materials: the gold is metal and the enamel is not, so it asks for colour and a baked metalness map
(1 FBX + 2 PNG) rather than two meshes (2 FBX + 2 colour PNG + swatches). Roughness comes from the material default.

Every size and place comes from the parts reference pieces (the dump), in item units, then ctx.studs. Modelled in a
pin frame (a, b, c): a is the viewer's right, b up, c toward the viewer (-Z of the item), so the item's x is -a. The
pieces are placed with PIN_TO_BLENDER, a proper rotation onto the pipeline's Blender axes (item x, z = Blender x, -y...).
"""
import math

import bmesh
import bpy
import mathutils

from lib import geometry
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS

ITEM_ID = "vip_crescent_pin"
MESH_NAME = "CrescentPin"
FINISH_ENAMEL = "Lacquer"
FINISH_GOLD = "Gold"
PIECE_DISC, PIECE_RIM, PIECE_CRESCENT, PIECE_STAR = "Disc", "Rim", "Crescent", "Star"

# pin frame (a, b, c) -> Blender world: a = -item x, c = -item z; Blender x = item x, y = -item z, z = item y
PIN_TO_BLENDER = mathutils.Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))

SEGMENTS = 64  # round parts
DOME_STEPS = 6  # rings of the enamel's dome and of the bezel's rounded top
CRESCENT_LENGTH_STEPS = 56
CRESCENT_WIDTH_STEPS = 9
ENAMEL_DOME_RISE = 0.0018  # the enamel is a shallow dome: its centre stands this high above its edge (item units)
BEZEL_TOP_ROUND = 0.0035  # height of the bezel's rounded top above its straight sides (item units)
STAR_POINTS = 5
STAR_INNER_RATIO = 0.42  # inner radius / outer radius of the star
STAR_RISE = 0.0040  # the star's centre stands this high above its base (item units)
STAR_BASE_SINK = 0.0008


def _piece(ctx, name):
    return [p for p in ctx.worn_pieces() if p["name"] == name]


def _place(obj, material):
    obj.data.materials.append(material)
    obj.matrix_world = PIN_TO_BLENDER


def _enamel(ctx, disc):
    """The enamel disc: flat back, vertical edge, shallow dome; local c is its thickness axis."""
    radius = disc["size"][1] / 2
    thick = disc["size"][0]
    c_mid = -disc["cf"]["pos"][2]
    back, edge = c_mid - thick / 2, c_mid + thick / 2
    prof = [(0.0, back), (radius, back), (radius, edge)]
    for i in range(1, DOME_STEPS + 1):  # a circular cap from the edge to the centre
        t = i / DOME_STEPS
        prof.append((radius * (1 - t), edge + ENAMEL_DOME_RISE * (1 - (1 - t) ** 2)))
    s = ctx.studs
    obj = geometry.lathe("Enamel", [(s(r), s(h)) for r, h in prof], segments=SEGMENTS)
    return obj, edge + ENAMEL_DOME_RISE


def _bezel(ctx, rims):
    """The gold bezel ring: straight sides, rounded top. Radii and height come from the 16 rim blocks."""
    ring_radius = math.hypot(*rims[0]["cf"]["pos"][:2])
    thick = rims[0]["size"][0]  # radial thickness
    height = rims[0]["size"][1]
    c_mid = -rims[0]["cf"]["pos"][2]
    ri, ro = ring_radius - thick / 2, ring_radius + thick / 2
    back, top = c_mid - height / 2, c_mid + height / 2
    shoulder = top - BEZEL_TOP_ROUND
    prof = [(ri, back), (ro, back), (ro, shoulder)]
    for i in range(1, DOME_STEPS):  # a half-ellipse over the ring's top, outer side to inner side
        ang = math.pi * i / DOME_STEPS
        prof.append((ring_radius + thick / 2 * math.cos(ang), shoulder + BEZEL_TOP_ROUND * math.sin(ang)))
    prof.append((ri, shoulder))
    s = ctx.studs
    return geometry.lathe("Bezel", [(s(r), s(h)) for r, h in prof], segments=SEGMENTS, closed=True), ri


def _lune_fit(blocks):
    """Outer radius, inner-circle (centre, radius) and the tip angle of the lune, fitted from the crescent blocks.
    Each block sits at radius rc with radial width w: the outer edge is rc + w/2 (all equal), the inner edge at the
    middle (widest) block gives the inner circle's nearest point; the tips are half a block step beyond the end blocks."""
    ang = []
    for b in blocks:
        x, y = b["cf"]["pos"][:2]
        ang.append(math.atan2(y, -x))  # in pin frame a = -x; the lune body is on +a with angle taken from +a
    ang.sort()
    outer = max(math.hypot(*b["cf"]["pos"][:2]) + b["size"][1] / 2 for b in blocks)
    widest = max(blocks, key=lambda b: b["size"][1])
    inner_near = outer - widest["size"][1]  # radius of the hollow's nearest point to the disc centre, on the body side
    step = (ang[-1] - ang[0]) / (len(ang) - 1)
    half_span = (ang[-1] - ang[0]) / 2 + step / 2  # tip angle measured from the lune's axis
    return outer, inner_near, half_span


def _lune(ctx, blocks):
    """A true lune: the outer circle's arc against an inner circle through the same two tips, domed across its width
    (an elliptical section), so it tapers to the tips with no steps. Body on +a, hollow opening toward -a."""
    R, inner_near, half_span = _lune_fit(blocks)
    tx, ty = R * math.cos(half_span), R * math.sin(half_span)  # the upper tip
    # inner circle: centre (-m, 0), through (inner_near, 0) and the tip: (tx + m)^2 + ty^2 = (inner_near + m)^2
    m = (tx * tx + ty * ty - inner_near * inner_near) / (2 * (inner_near - tx))
    r_in = inner_near + m
    inner_span = math.atan2(ty, tx + m)  # the tip's angle about the inner centre
    c_mid = -blocks[0]["cf"]["pos"][2]
    height = blocks[0]["size"][2]
    base, top = c_mid - height / 2, c_mid + height / 2
    bm = bmesh.new()
    K, S = CRESCENT_LENGTH_STEPS, CRESCENT_WIDTH_STEPS
    grid = []
    for k in range(K + 1):
        f = k / K * 2 - 1  # -1 .. 1 along the lune
        o = (R * math.cos(f * half_span), R * math.sin(f * half_span))
        i = (-m + r_in * math.cos(f * inner_span), r_in * math.sin(f * inner_span))
        if k in (0, K):  # the tips are single points
            grid.append([bm.verts.new((o[0], o[1], base))] * (S + 1))
            continue
        row = []
        for j in range(S + 1):
            t = j / S
            z = base + (top - base) * math.sqrt(4 * t * (1 - t))
            row.append(bm.verts.new((o[0] + (i[0] - o[0]) * t, o[1] + (i[1] - o[1]) * t, z)))
        grid.append(row)
    for k in range(K):
        for j in range(S):
            quad = list(dict.fromkeys((grid[k][j], grid[k + 1][j], grid[k + 1][j + 1], grid[k][j + 1])))
            bm.faces.new(quad)
    boundary = [grid[k][0] for k in range(K + 1)] + [grid[k][S] for k in range(K - 1, 0, -1)]
    bm.faces.new(boundary)  # the flat base, hidden in the enamel
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    s = ctx.studs
    for v in bm.verts:
        v.co = mathutils.Vector((s(v.co.x), s(v.co.y), s(v.co.z)))
    return geometry._object("Lune", bm)


def _star(ctx, star, enamel_top):
    """A five-point faceted star: a low pyramid on the enamel, point up."""
    pos = star["cf"]["pos"]
    outer = star["size"][0] / 2
    inner = outer * STAR_INNER_RATIO
    ca, cb = -pos[0], pos[1]
    base = enamel_top - STAR_BASE_SINK
    bm = bmesh.new()
    rim = []
    for k in range(STAR_POINTS * 2):
        ang = math.pi / 2 + math.pi * k / STAR_POINTS
        r = outer if k % 2 == 0 else inner
        rim.append(bm.verts.new((ca + r * math.cos(ang), cb + r * math.sin(ang), base)))
    apex = bm.verts.new((ca, cb, base + STAR_RISE + STAR_BASE_SINK))
    n = len(rim)
    for k in range(n):
        bm.faces.new((rim[k], rim[(k + 1) % n], apex))
    bm.faces.new(rim[::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    s = ctx.studs
    for v in bm.verts:
        v.co = mathutils.Vector((s(v.co.x), s(v.co.y), s(v.co.z)))
    obj = geometry._object("Star", bm)
    geometry.bevel(obj, s(outer) * 0.06, segments=1)
    return obj


def build(ctx):
    gold, enamel_mat = ctx.material(FINISH_GOLD), ctx.material(FINISH_ENAMEL)
    disc = _piece(ctx, PIECE_DISC)[0]
    enamel, enamel_top = _enamel(ctx, disc)
    bezel, _ = _bezel(ctx, _piece(ctx, PIECE_RIM))
    lune = _lune(ctx, _piece(ctx, PIECE_CRESCENT))
    star = _star(ctx, _piece(ctx, PIECE_STAR)[0], enamel_top)
    _place(enamel, enamel_mat)
    for o in (bezel, lune, star):
        _place(o, gold)
    mesh = geometry.join(MESH_NAME, [enamel, bezel, lune, star])
    geometry.smooth(mesh)
    return [ctx.tag(mesh, KIND_TEXTURED, maps=(MAP_COLOR, MAP_METALNESS))]
