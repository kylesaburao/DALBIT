"""jade_tongs: grill tongs with carved jade arms and a gold hinge barrel and collars. Each arm is one lofted piece, a
shaft with a gently swelling grip that flares into a broader head, rounded in section with a flat underside (it lies on
the tray), with raised rounded ridges across the head. The pin is jade; the hinge barrel is turned gold with a bead
and the collars are gold bands. Two textured meshes (colour map only; each is one finish, so metalness and roughness
are uniform): the jade, and the gold."""
import bmesh
import bpy
import math

import mathutils

from lib import frames, geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

DETAILS = (
    ("hinge and collars", (-0.37, 0.02, 0.0), 0.3, 30, 50),
    ("heads, ridges", (0.34, 0.01, 0.0), 0.34, 25, 50),
    ("heads, top", (0.35, 0.01, 0.0), 0.34, 0, 85),
)

JADE_MESH, GOLD_MESH = "JadeTongs", "GoldTongs"
SHAFT, HEAD, RIDGE, HINGE, PIN, BAND = "Shaft", "Head", "Ridge", "Hinge", "Pin", "Band"
STATION = 0.012  # item units along an arm
CORNER = 0.42  # section corner radius as a fraction of the thinner side: pebble-smooth jade
CORNER_SEGMENTS = 4
SWELL = 0.1  # the grip's extra width at the middle of the shaft (fraction)
FLARE = 0.05  # x run over which the shaft widens into the head
END_ROUND = ((0.0, 0.55), (0.004, 0.85), (0.012, 1.0))  # (distance from an arm's end, section scale)
JADE_ROUGHNESS = 0.32  # waxy: softer than the finish's plastic gloss
RIDGE_BEVEL = 0.0016
BAND_BEVEL = 0.004
HINGE_BEAD = 0.0032  # item units
HINGE_SEGMENTS = 48
SHARP_ANGLE = math.radians(40)


def _pieces(ctx, name):
    return [p for p in ctx.worn_pieces() if p["name"] == name]


def _ramp(table, d):
    for (d0, s0), (d1, s1) in zip(table, table[1:]):
        if d <= d1:
            return s0 + (s1 - s0) * (d - d0) / (d1 - d0)
    return table[-1][1]


def _span(p):
    """A bar piece's two ends along its length (item units, x, z) and its direction."""
    r = p["cf"]["rot"]
    dx, dz = r[0][0], r[2][0]  # the local X axis in item axes (row-major, columns are axes)
    n = math.hypot(dx, dz)
    dx, dz = dx / n, dz / n
    L = p["size"][0] / 2
    c = p["cf"]["pos"]
    return (c[0] - dx * L, c[2] - dz * L), (c[0] + dx * L, c[2] + dz * L)


def _profile(w, h):
    r = CORNER * min(w, h)
    pts = []
    corners = ((w / 2 - r, r, -90), (w / 2 - r, h - r, 0), (-w / 2 + r, h - r, 90), (-w / 2 + r, r, 180))
    for cz, cy, a0 in corners:
        for k in range(CORNER_SEGMENTS + 1):
            a = math.radians(a0 + 90 * k / CORNER_SEGMENTS)
            pts.append((cz + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def _arm(ctx, name, shaft, head):
    u = ctx.unit
    (sx0, sz0), (sx1, sz1) = _span(shaft)
    (hx0, hz0), (hx1, hz1) = _span(head)
    ws, hs, t = shaft["size"][2], head["size"][2], shaft["size"][1]
    x0, x1 = sx0, hx1

    def centre_z(x):
        if x <= sx1:
            return sz0 + (sz1 - sz0) * (x - sx0) / (sx1 - sx0)
        return hz0 + (hz1 - hz0) * (x - hx0) / (hx1 - hx0)

    def width(x):
        if x <= sx1 - FLARE:
            mid = (x - sx0) / (sx1 - sx0)
            return ws * (1 + SWELL * math.sin(math.pi * mid))
        if x >= sx1:
            return hs
        s = (x - (sx1 - FLARE)) / FLARE
        s = s * s * (3 - 2 * s)
        return ws + (hs - ws) * s

    n = int(round((x1 - x0) / STATION))
    xs = {round(x0 + (x1 - x0) * i / n, 5) for i in range(n + 1)}
    xs |= {round(x0 + d, 5) for d, _ in END_ROUND} | {round(x1 - d, 5) for d, _ in END_ROUND}
    xs |= {round(sx1 - FLARE, 5), round(sx1, 5)}
    bm = bmesh.new()
    rings = []
    for x in sorted(xs):
        sc = 1.0
        if x - x0 <= END_ROUND[-1][0]:
            sc = _ramp(END_ROUND, x - x0)
        if x1 - x <= END_ROUND[-1][0]:
            sc = _ramp(END_ROUND, x1 - x)
        w, h, cz = width(x) * sc, t * sc, centre_z(x)
        rings.append([bm.verts.new(tuple(frames.to_blender((x * u, py * u, (cz + pz) * u)))) for pz, py in _profile(w, h)])
    m = len(rings[0])
    for a, b in zip(rings, rings[1:]):
        for j in range(m):
            bm.faces.new((a[j], a[(j + 1) % m], b[(j + 1) % m], b[j]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def _place(ctx, obj, piece):
    """Moves a centred object, modelled in Roblox-local axes, to a dumped piece's place (item units to studs)."""
    m = ctx.piece_matrix(piece)
    obj.data.transform(m)
    return obj


def _box(ctx, name, piece, bevel):
    u = ctx.unit
    sx, sy, sz = piece["size"]
    o = geometry.bevelled_box(name, (sx * u, sy * u, sz * u), bevel * u, 3)
    geometry.apply_modifiers(o)
    return _place(ctx, o, piece)


def _barrel(ctx, piece):
    """The hinge barrel: a turned drum with a bead round the rim, spun about the vertical axis."""
    u = ctx.unit
    h, d = piece["size"][0], piece["size"][1]  # axis (local X) length, then diameter
    R, H, b = d / 2 * u, h * u, HINGE_BEAD * u
    prof = [(0.0, -H / 2), (R - b, -H / 2), (R - b * 0.3, -H / 2 + b * 0.35), (R, -H / 2 + b), (R, H / 2 - b),
            (R - b * 0.3, H / 2 - b * 0.35), (R - b, H / 2), (0.0, H / 2)]
    o = geometry.lathe("Barrel", prof, HINGE_SEGMENTS)
    o.data.transform(mathutils.Matrix.Translation(frames.to_blender(tuple(c * u for c in piece["cf"]["pos"]))))
    return o


def _pin(ctx, piece):
    u = ctx.unit
    h, d = piece["size"][0], piece["size"][1]
    R, H = d / 2 * u, h * u
    k = 0.3 * R  # a low dome on the top
    prof = [(0.0, -H / 2), (R, -H / 2), (R, H / 2 - k), (R * 0.8, H / 2 - k * 0.2), (R * 0.45, H / 2),(0.0, H / 2 + k * 0.1)]
    o = geometry.lathe("Pin", prof, HINGE_SEGMENTS)
    o.data.transform(mathutils.Matrix.Translation(frames.to_blender(tuple(c * u for c in piece["cf"]["pos"]))))
    return o


def _sharpen(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for e in bm.edges:
        if len(e.link_faces) == 2 and e.calc_face_angle(0) > SHARP_ANGLE:
            e.smooth = False
    bm.to_mesh(obj.data)
    bm.free()


def build(ctx):
    shafts, heads = _pieces(ctx, SHAFT), _pieces(ctx, HEAD)
    jade_parts = []
    for i, s in enumerate(shafts):
        h = min(heads, key=lambda p: abs(p["cf"]["pos"][2] - s["cf"]["pos"][2]))
        jade_parts.append(_arm(ctx, "Arm%d" % i, s, h))
    for r in _pieces(ctx, RIDGE):
        jade_parts.append(_box(ctx, "Ridge", r, RIDGE_BEVEL))
    for p in _pieces(ctx, PIN):
        jade_parts.append(_pin(ctx, p))
    jade = ctx.material(shafts[0]["finish"])
    jade_mesh = geometry.join(JADE_MESH, jade_parts)
    jade_mesh.data.materials.append(jade)
    _sharpen(jade_mesh)
    geometry.smooth(jade_mesh)
    jb = materials.principled(jade)
    jb.inputs["Roughness"].default_value = JADE_ROUGHNESS
    jade_metal = materials.SURFACE[ctx.specs["finishes"][shafts[0]["finish"]]["material"]][1]
    jb.inputs["Metallic"].default_value = jade_metal

    gold_parts = [_barrel(ctx, p) for p in _pieces(ctx, HINGE)]
    for b in _pieces(ctx, BAND):
        gold_parts.append(_box(ctx, "Collar", b, BAND_BEVEL))
    gold_finish = _pieces(ctx, HINGE)[0]["finish"]
    gold = ctx.material(gold_finish)
    gold_mesh = geometry.join(GOLD_MESH, gold_parts)
    gold_mesh.data.materials.append(gold)
    _sharpen(gold_mesh)
    geometry.smooth(gold_mesh)
    surface = ctx.specs["finishes"][gold_finish]["material"]
    g_rough, g_metal = materials.SURFACE[surface]
    gb = materials.principled(gold)
    gb.inputs["Roughness"].default_value = g_rough
    gb.inputs["Metallic"].default_value = g_metal
    return [
        ctx.tag(jade_mesh, KIND_TEXTURED, uniform={MAP_METALNESS: jade_metal, MAP_ROUGHNESS: JADE_ROUGHNESS}),
        ctx.tag(gold_mesh, KIND_TEXTURED, uniform={MAP_METALNESS: g_metal, MAP_ROUGHNESS: g_rough}),
    ]
