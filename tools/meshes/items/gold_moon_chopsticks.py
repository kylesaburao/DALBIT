"""gold_moon_chopsticks: a pair of Korean flat metal chopsticks in solid gold. Each stick is one lofted bar (flat
underside, rounded top, tapering to a fine rounded tip) with two raised turned bands and a crescent cut into the
grip's top as real geometry. One textured mesh, colour map only: gold is one metalness and one roughness, so both are
uniform. The bands and the engraving's inside take the BrassShade colour from the dump (a darker brass reads as the
cut)."""
import bmesh
import bpy
import math

from lib import frames, geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

# Close-up views for the turnaround: (label, centre, framed width, azimuth, elevation), item units.
DETAILS = (
    ("grip: crescent and bands", (-0.3, 0.01, 0.0), 0.42, 25, 50),
    ("grip, top", (-0.31, 0.01, 0.0), 0.16, 0, 80),
    ("tips", (0.4, 0.005, 0.0), 0.36, 25, 30),
)

MESH_NAME = "GoldChopsticks"
GOLD_PIECE = "Grip"  # the pieces that give the body's finish and extent
BAND_PIECE = "Band"
ENGRAVING_PIECE = "Engraving"
GOLD_SLOT, BRASS_SLOT = 0, 1  # material slots on the mesh

# Cross-section: a rounded rectangle, flat underside at y = 0. Corner radius as a fraction of the thinner side.
CORNER_FRACTION = 0.25
CORNER_SEGMENTS = 4
# Body taper knots (x, width, height) in item units: the grip, easing to the shank, then the fine tip. The grip
# values are the dumped Grip, the rest ease between the dumped Shank and Tip sizes down to a fine point.
TIP_X = 0.5
END_STATIONS = 0.02  # station spacing along the body
GRIP_ROUND = ((0.0, 0.8), (0.005, 0.92), (0.02, 1.0))  # (distance from the end, scale) for the domed grip end
TIP_ROUND = ((0.0, 0.3), (0.003, 0.6), (0.012, 0.85), (0.025, 1.0))  # (distance from the tip, scale of the tip)
TIP_SCALE = 0.55  # tip cross-section at x = TIP_X as a fraction of the Tip piece
BAND_CHAMFER = 0.0015  # x run of a band's chamfered shoulder (item units)
# Engraving: crescent proportions from the dumped arc pieces (outer radius = half their z span).
INNER_RADIUS = 0.85  # fractions of the outer radius
INNER_OFFSET = 0.3
BACK_FRACTION = 0.84  # outer centre sits this far (of R) in front of the engraving's back edge
ENGRAVE_DEPTH_FRACTION = 0.14  # of the grip height
ENGRAVE_OVERSHOOT = 0.002  # cutter's height above the top (studs)
ROUGHNESS_SURFACE = "Foil"  # gold's dumped Roblox material: its roughness is the mesh's uniform roughness
SHARP_ANGLE = math.radians(35)


def _piece(ctx, name):
    return [p for p in ctx.worn_pieces() if p["name"] == name]


def _knots(ctx):
    grip, shank, tip = (_piece(ctx, n)[0] for n in ("Grip", "Shank", "Tip"))
    gx = grip["cf"]["pos"][0]
    gs = grip["size"]
    sx = shank["cf"]["pos"][0]
    tx = tip["cf"]["pos"][0]
    ts = tip["size"]
    ss = shank["size"]
    return [
        (gx - gs[0] / 2, gs[2], gs[1]),
        (gx + gs[0] / 2 - 0.1, gs[2], gs[1]),
        (sx, ss[2], ss[1]),
        (tx, ts[2], ts[1]),
        (TIP_X, ts[2] * TIP_SCALE, ts[1] * TIP_SCALE),
    ]


def _lerp_size(knots, x):
    for (x0, w0, h0), (x1, w1, h1) in zip(knots, knots[1:]):
        if x <= x1:
            t = (x - x0) / (x1 - x0)
            return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
    return knots[-1][1], knots[-1][2]


def _stations(ctx, knots):
    """(x, width, height, in_band) along the stick, item units."""
    bands = sorted(_piece(ctx, BAND_PIECE), key=lambda p: p["cf"]["pos"][0])
    band_x = {}
    for b in bands:  # both sticks' bands sit at the same x, so one entry per x
        bx, (bw, bh, bd) = b["cf"]["pos"][0], (b["size"][0], b["size"][1], b["size"][2])
        band_x[bx] = (bw, bh, bd)
    xs = {}
    x0, x1 = knots[0][0], knots[-1][0]
    n = int((x1 - x0) / END_STATIONS)
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        xs[round(x, 5)] = False
    # domed ends
    for d, _ in GRIP_ROUND:
        xs[round(x0 + d, 5)] = False
    for d, _ in TIP_ROUND:
        xs[round(x1 - d, 5)] = False
    out = []
    for bx, (bw, bh, bd) in band_x.items():
        for x in (bx - bw / 2, bx - bw / 2 + BAND_CHAMFER, bx + bw / 2 - BAND_CHAMFER, bx + bw / 2):
            xs[round(x, 5)] = False
    rows = []
    for x in sorted(xs):
        w, h = _lerp_size(knots, x)
        scale = 1.0
        dg = x - x0
        if dg <= GRIP_ROUND[-1][0]:
            scale = _ramp(GRIP_ROUND, dg)
        dt = x1 - x
        if dt <= TIP_ROUND[-1][0]:
            scale = _ramp(TIP_ROUND, dt)
        w, h = w * scale, h * scale
        in_band = False
        for bx, (bw, bh, bd) in band_x.items():
            lo, hi = bx - bw / 2, bx + bw / 2
            if lo - 1e-6 <= x <= hi + 1e-6:
                in_band = True
                inset = min(x - lo, hi - x)
                if inset >= BAND_CHAMFER - 1e-6:
                    w, h = bd, bh  # full band section
                else:
                    t = inset / BAND_CHAMFER
                    w, h = w + (bd - w) * t, h + (bh - h) * t
        rows.append((x, w, h, in_band))
    return rows


def _ramp(table, d):
    for (d0, s0), (d1, s1) in zip(table, table[1:]):
        if d <= d1:
            return s0 + (s1 - s0) * (d - d0) / (d1 - d0)
    return table[-1][1]


def _profile(w, h):
    """Rounded rectangle (z, y), flat underside at y = 0, counter-clockwise."""
    r = CORNER_FRACTION * min(w, h)
    pts = []
    corners = ((w / 2 - r, r, -90), (w / 2 - r, h - r, 0), (-w / 2 + r, h - r, 90), (-w / 2 + r, r, 180))
    for cz, cy, a0 in corners:
        for k in range(CORNER_SEGMENTS + 1):
            a = math.radians(a0 + 90 * k / CORNER_SEGMENTS)
            pts.append((cz + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def _stick(ctx, name, z, stations):
    u = ctx.unit
    bm = bmesh.new()
    rings = []
    for x, w, h, _ in stations:
        rings.append([bm.verts.new(tuple(frames.to_blender((x * u, y * u, z * u + pz * u)))) for pz, y in _profile(w, h)])
    m = len(rings[0])
    for i in range(len(rings) - 1):
        in_band = stations[i][3] and stations[i + 1][3]
        for j in range(m):
            f = bm.faces.new((rings[i][j], rings[i][(j + 1) % m], rings[i + 1][(j + 1) % m], rings[i + 1][j]))
            f.material_index = BRASS_SLOT if in_band else GOLD_SLOT
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def _engrave(ctx, stick, z, grip_top, R, back_x):
    u = ctx.unit
    r, d = INNER_RADIUS * R, INNER_OFFSET * R
    depth = ENGRAVE_DEPTH_FRACTION * grip_top * u
    height = depth + ENGRAVE_OVERSHOOT
    cutter = geometry.crescent("Cut", R * u, r * u, d * u, height)
    cx = back_x + BACK_FRACTION * R
    cutter.location = frames.to_blender((cx * u, grip_top * u - depth + height / 2, z * u))
    for s in (GOLD_SLOT, BRASS_SLOT):
        cutter.data.materials.append(stick.data.materials[s])
    for p in cutter.data.polygons:
        p.material_index = BRASS_SLOT
    mod = stick.modifiers.new("Engrave", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.object = cutter
    mod.solver = "EXACT"
    geometry.apply_modifiers(stick)
    bpy.data.objects.remove(cutter)


def _sharpen(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for e in bm.edges:
        if len(e.link_faces) == 2 and e.calc_face_angle(0) > SHARP_ANGLE:
            e.smooth = False
    bm.to_mesh(obj.data)
    bm.free()


def build(ctx):
    knots = _knots(ctx)
    stations = _stations(ctx, knots)
    grips = _piece(ctx, GOLD_PIECE)
    engr = _piece(ctx, ENGRAVING_PIECE)
    gold, brass = ctx.material(grips[0]["finish"]), ctx.material(engr[0]["finish"])
    top = knots[0][2]
    R = (max(p["cf"]["pos"][2] for p in engr) - min(p["cf"]["pos"][2] for p in engr)) / 4  # per stick: half span
    sticks = []
    for g in grips:
        z = g["cf"]["pos"][2]
        near = [p for p in engr if abs(p["cf"]["pos"][2] - z) < g["size"][2]]
        zc = sum(p["cf"]["pos"][2] for p in near) / len(near)
        Rg = (max(p["cf"]["pos"][2] for p in near) - min(p["cf"]["pos"][2] for p in near)) / 2
        back = min(p["cf"]["pos"][0] for p in near)
        stick = _stick(ctx, "Stick%d" % len(sticks), z, stations)
        stick.data.materials.append(gold)
        stick.data.materials.append(brass)
        _engrave(ctx, stick, zc, top, Rg, back)
        sticks.append(stick)
    mesh = geometry.join(MESH_NAME, sticks)
    _sharpen(mesh)
    geometry.smooth(mesh)
    rough = materials.SURFACE[ROUGHNESS_SURFACE][0]
    metal = materials.SURFACE[ctx.specs["finishes"][grips[0]["finish"]]["material"]][1]
    for m in (gold, brass):
        b = materials.principled(m)
        b.inputs["Roughness"].default_value = rough
        b.inputs["Metallic"].default_value = metal
    return [ctx.tag(mesh, KIND_TEXTURED, uniform={MAP_METALNESS: metal, MAP_ROUGHNESS: rough})]
