"""obsidian_chopsticks: a pair of square-section chopsticks of black volcanic glass. Each stick is one lofted bar with a
flat underside and a faceted, chamfered section whose facets vary slightly along the length (conchoidal flaking),
tapering to a fine tip. Three meshes: the glass sticks (colour map, glossy uniform roughness, no metal), the gold
collars (their own metalness, so their own mesh), and the lit seam along each grip (a glow mesh the game colours)."""
import bmesh
import bpy
import math

import mathutils

from lib import frames, geometry, materials
from lib.ctx import KIND_GLOW, KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

DETAILS = (
    ("grip: seam and collar", (-0.24, 0.015, 0.0), 0.5, 30, 45),
    ("grip end, top", (-0.4, 0.015, 0.0), 0.2, 0, 80),
    ("tips", (0.42, 0.005, 0.0), 0.3, 25, 30),
)

STICKS_MESH, RINGS_MESH, SEAM_MESH = "ObsidianChopsticks", "ObsidianCollars", "ObsidianSeam"
BODY_PIECE, SEAM_PIECE, RING_PIECE = "Grip", "Seam", "Ring"
TIP_X = 0.5
STATION = 0.01  # spacing along the body (item units)
GRIP_ROUND = ((0.0, 0.8), (0.005, 0.92), (0.02, 1.0))
TIP_ROUND = ((0.0, 0.3), (0.003, 0.6), (0.012, 0.85), (0.025, 1.0))
TIP_SCALE = 0.55
CHAMFER = 0.3  # facet size as a fraction of the thinner side
CHAMFER_SEGMENTS = 2
FLAKE = 0.35  # variation of each facet's size along the stick (fraction), the conchoidal flaking
FLAKE_STEPS = 2  # flake sizes are quantised to this many steps each way, so facets break crisply
FLAKE_PERIOD = (0.13, 0.071, 0.097, 0.053)  # per corner, item units: out of step so facets never line up
GLASS_ROUGHNESS = 0.12  # polished volcanic glass, glossier than the lacquer finish's plastic
SHARP_ANGLE = math.radians(30)
RING_BEVEL = 0.004  # item units
SEAM_SINK = 0.0005  # the seam's underside sits this far inside the grip's top (item units)
SEAM_UNDER_RING = 0.0008  # the seam's top is this far under the collar's top so they never share a plane
SEAM_ROUND = ((0.0, 0.35), (0.004, 0.8), (0.012, 1.0))


def _pieces(ctx, name):
    return [p for p in ctx.worn_pieces() if p["name"] == name]


def _ramp(table, d):
    for (d0, s0), (d1, s1) in zip(table, table[1:]):
        if d <= d1:
            return s0 + (s1 - s0) * (d - d0) / (d1 - d0)
    return table[-1][1]


def _knots(ctx):
    grip, shank, tip = (_pieces(ctx, n)[0] for n in ("Grip", "Shank", "Tip"))
    gx, gs = grip["cf"]["pos"][0], grip["size"]
    return [
        (gx - gs[0] / 2, gs[2], gs[1]),
        (gx + gs[0] / 2 - 0.1, gs[2], gs[1]),
        (shank["cf"]["pos"][0], shank["size"][2], shank["size"][1]),
        (tip["cf"]["pos"][0], tip["size"][2], tip["size"][1]),
        (TIP_X, tip["size"][2] * TIP_SCALE, tip["size"][1] * TIP_SCALE),
    ]


def _size_at(knots, x):
    for (x0, w0, h0), (x1, w1, h1) in zip(knots, knots[1:]):
        if x <= x1:
            t = (x - x0) / (x1 - x0)
            return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
    return knots[-1][1], knots[-1][2]


def _profile(w, h, x, phase):
    """Chamfered rectangle (z, y), flat underside at y = 0, counter-clockwise. Each corner's chamfer size drifts with x
    (its own period), flaking the facets irregularly."""
    pts = []
    corners = ((w / 2, 0, 90), (w / 2, h, 180), (-w / 2, h, 270), (-w / 2, 0, 0))  # corner, direction the facet turns
    for i, (cz, cy, _) in enumerate(corners):
        flake = 1.0 + FLAKE * round(FLAKE_STEPS * math.sin(2 * math.pi * x / FLAKE_PERIOD[i] + phase + i)) / FLAKE_STEPS
        c = CHAMFER * min(w, h) * flake
        sz, sy = (-1 if cz > 0 else 1), (1 if cy == 0 else -1)
        # leave along the side before the corner, then along the side after it (a short arc of CHAMFER_SEGMENTS)
        for k in range(CHAMFER_SEGMENTS + 1):
            a = (math.pi / 2) * k / CHAMFER_SEGMENTS
            pts.append((cz + sz * c * (1 - math.sin(a)), cy + sy * c * (1 - math.cos(a))))
    return pts


def _loft(ctx, name, z, rows, profile_of):
    """rows: (x, w, h, y0) in item units; profile_of(x, w, h) -> [(z, y)] relative to the row's centre and y0."""
    u = ctx.unit
    bm = bmesh.new()
    rings = []
    for x, w, h, y0 in rows:
        rings.append([bm.verts.new(tuple(frames.to_blender(((x) * u, (y0 + py) * u, (z + pz) * u))))
                      for pz, py in profile_of(x, w, h)])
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


def _body_rows(knots):
    x0, x1 = knots[0][0], knots[-1][0]
    n = int(round((x1 - x0) / STATION))
    xs = {round(x0 + (x1 - x0) * i / n, 5) for i in range(n + 1)}
    xs |= {round(x0 + d, 5) for d, _ in GRIP_ROUND} | {round(x1 - d, 5) for d, _ in TIP_ROUND}
    rows = []
    for x in sorted(xs):
        w, h = _size_at(knots, x)
        s = 1.0
        if x - x0 <= GRIP_ROUND[-1][0]:
            s = _ramp(GRIP_ROUND, x - x0)
        if x1 - x <= TIP_ROUND[-1][0]:
            s = _ramp(TIP_ROUND, x1 - x)
        rows.append((x, w * s, h * s, 0.0))
    return rows


def _sharpen(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for e in bm.edges:
        if len(e.link_faces) == 2 and e.calc_face_angle(0) > SHARP_ANGLE:
            e.smooth = False
    bm.to_mesh(obj.data)
    bm.free()


def _seam_profile(w, h):
    """A low rounded bead: half-width w/2, height h, sunk base."""
    pts = []
    n = 6
    for k in range(n + 1):
        a = math.pi * k / n
        pts.append((w / 2 * math.cos(a), h * math.sin(a) ** 0.6))
    pts.append((-w / 2, 0.0))
    pts.append((w / 2, 0.0))
    return pts[:-0] if False else _dedupe_ccw(pts)


def _dedupe_ccw(pts):
    out = []
    for p in pts:
        if not out or abs(p[0] - out[-1][0]) + abs(p[1] - out[-1][1]) > 1e-9:
            out.append(p)
    return out


def build(ctx):
    knots = _knots(ctx)
    rows = _body_rows(knots)
    body = _pieces(ctx, BODY_PIECE)
    glass = ctx.material(body[0]["finish"])
    sticks = []
    for i, g in enumerate(body):
        z = g["cf"]["pos"][2]
        sticks.append(_loft(ctx, "Stick%d" % i, z, rows, lambda x, w, h, i=i: _profile(w, h, x, i * 1.7)))
    stick_mesh = geometry.join(STICKS_MESH, sticks)
    stick_mesh.data.materials.append(glass)
    _sharpen(stick_mesh)
    geometry.smooth(stick_mesh)
    b = materials.principled(glass)
    b.inputs["Roughness"].default_value = GLASS_ROUGHNESS
    metal = materials.SURFACE[ctx.specs["finishes"][body[0]["finish"]]["material"]][1]
    b.inputs["Metallic"].default_value = metal

    # gold collars
    u = ctx.unit
    gold = ctx.material(_pieces(ctx, RING_PIECE)[0]["finish"])
    rings = []
    ring_top = 0.0
    for r in _pieces(ctx, RING_PIECE):
        sx, sy, sz = r["size"]
        ring_top = r["cf"]["pos"][1] + sy / 2
        o = geometry.bevelled_box("Collar", (sx * u, sz * u, sy * u), RING_BEVEL * u, 3)
        geometry.apply_modifiers(o)
        o.data.transform(mathutils.Matrix.Translation(frames.to_blender(tuple(c * u for c in r["cf"]["pos"]))))
        rings.append(o)
    ring_mesh = geometry.join(RINGS_MESH, rings)
    ring_mesh.data.materials.append(gold)
    geometry.smooth(ring_mesh)
    foil_rough = materials.SURFACE["Foil"][0]
    gold_metal = materials.SURFACE[ctx.specs["finishes"][_pieces(ctx, RING_PIECE)[0]["finish"]]["material"]][1]
    bg = materials.principled(gold)
    bg.inputs["Roughness"].default_value = foil_rough
    bg.inputs["Metallic"].default_value = gold_metal

    # seam
    seams = []
    for s in _pieces(ctx, SEAM_PIECE):
        sx, sy, sz = s["size"]
        cx, cy, cz = s["cf"]["pos"]
        base = cy - sy / 2 - SEAM_SINK
        top = min(cy + sy / 2, ring_top - SEAM_UNDER_RING)
        x0, x1 = cx - sx / 2, cx + sx / 2
        n = int(round(sx / STATION))
        xs = {round(x0 + sx * i / n, 5) for i in range(n + 1)}
        xs |= {round(x0 + d, 5) for d, _ in SEAM_ROUND} | {round(x1 - d, 5) for d, _ in SEAM_ROUND}
        srows = []
        for x in sorted(xs):
            sc = 1.0
            if x - x0 <= SEAM_ROUND[-1][0]:
                sc = _ramp(SEAM_ROUND, x - x0)
            if x1 - x <= SEAM_ROUND[-1][0]:
                sc = _ramp(SEAM_ROUND, x1 - x)
            srows.append((x, sz * sc, (top - base) * sc, base))
        seams.append(_loft(ctx, "Seam", cz, srows, lambda x, w, h: _seam_profile(w, h)))
    seam_mesh = geometry.join(SEAM_MESH, seams)
    lit = _pieces(ctx, SEAM_PIECE)[0]["finish"]
    seam_mesh.data.materials.append(ctx.material(lit))
    geometry.smooth(seam_mesh)
    return [
        ctx.tag(stick_mesh, KIND_TEXTURED, uniform={MAP_METALNESS: metal, MAP_ROUGHNESS: GLASS_ROUGHNESS}),
        ctx.tag(ring_mesh, KIND_TEXTURED, uniform={MAP_METALNESS: gold_metal, MAP_ROUGHNESS: foil_rough}),
        ctx.tag(seam_mesh, KIND_GLOW, glow_finish=lit),
    ]
