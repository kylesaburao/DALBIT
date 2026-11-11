"""Shared geometry for the batch 4 chopstick and tongs items (not an item itself): a lofted bar with a flat underside
and a rounded or chamfered section, the stick body built from the dumped Grip/Shank/Tip, a slanted tong sleeve, boxes
placed from dumped pieces, material and surface helpers. Every size and place comes from the dump."""
import bmesh
import bpy
import math

import mathutils

from lib import frames, geometry, materials

SHARP_ANGLE = math.radians(40)
TIP_X = 0.5  # the stick's far end in item units (the dumped Tip piece ends here)
TIP_SCALE = 0.55  # section at the very tip as a fraction of the Tip piece
GRIP_ROUND = ((0.0, 0.8), (0.005, 0.92), (0.02, 1.0))  # (distance from the grip end, section scale)
TIP_ROUND = ((0.0, 0.3), (0.003, 0.6), (0.012, 0.85), (0.025, 1.0))


def pieces(ctx, name):
    return [p for p in ctx.worn_pieces() if p["name"] == name]


def ramp(table, d):
    for (d0, s0), (d1, s1) in zip(table, table[1:]):
        if d <= d1:
            return s0 + (s1 - s0) * (d - d0) / (d1 - d0)
    return table[-1][1]


def surface(ctx, finish_name):
    """(roughness, metalness) the finish's Roblox material gives, as the renders use it."""
    f = ctx.specs["finishes"][finish_name]
    rough, metal = materials.SURFACE.get(f["material"], materials.DEFAULT_SURFACE)
    return rough * (1.0 - materials.REFLECT_SMOOTHING * f.get("reflectance", 0.0)), metal


def set_surface(mat, rough, metal):
    b = materials.principled(mat)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal


def sharpen(obj, angle=SHARP_ANGLE):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for e in bm.edges:
        if len(e.link_faces) == 2 and e.calc_face_angle(0) > angle:
            e.smooth = False
    bm.to_mesh(obj.data)
    bm.free()


def finish_mesh(name, objs, mats, sharp=SHARP_ANGLE):
    """Joins the parts, gives the material slots, sharpens hard edges, smooths with weighted normals."""
    m = geometry.join(name, objs)
    for mat in mats:
        if mat.name not in [s.material.name for s in m.material_slots if s.material]:
            m.data.materials.append(mat)
    sharpen(m, sharp)
    geometry.smooth(m)
    return m


def rounded_profile(w, h, corner, segments):
    """A rounded rectangle (z, y), flat underside at y = 0, counter-clockwise. corner: radius as a fraction of the
    thinner side; segments 1 is a chamfer."""
    r = corner * min(w, h)
    pts = []
    corners = ((w / 2 - r, r, -90), (w / 2 - r, h - r, 0), (-w / 2 + r, h - r, 90), (-w / 2 + r, r, 180))
    for cz, cy, a0 in corners:
        for k in range(segments + 1):
            a = math.radians(a0 + 90 * k / segments)
            pts.append((cz + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def loft(ctx, name, rows, profile_of, cap_start=True, material_of=None):
    """rows: (x, z_centre, w, h, y0) in item units; profile_of(w, h, x) -> [(z, y)]. material_of(row index) -> slot."""
    u = ctx.unit
    bm = bmesh.new()
    rings = []
    for x, z, w, h, y0 in rows:
        rings.append([bm.verts.new(tuple(frames.to_blender((x * u, (y0 + py) * u, (z + pz) * u))))
                      for pz, py in profile_of(w, h, x)])
    m = len(rings[0])
    for i, (a, b) in enumerate(zip(rings, rings[1:])):
        for j in range(m):
            f = bm.faces.new((a[j], a[(j + 1) % m], b[(j + 1) % m], b[j]))
            if material_of:
                f.material_index = material_of(i)
    if cap_start:
        bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def stick_knots(ctx):
    """(x, width, height) knots along a stick from the dumped Grip, Shank and Tip."""
    grip, shank, tip = (pieces(ctx, n)[0] for n in ("Grip", "Shank", "Tip"))
    gx, gs = grip["cf"]["pos"][0], grip["size"]
    return [
        (gx - gs[0] / 2, gs[2], gs[1]),
        (gx + gs[0] / 2 - 0.1, gs[2], gs[1]),
        (shank["cf"]["pos"][0], shank["size"][2], shank["size"][1]),
        (tip["cf"]["pos"][0], tip["size"][2], tip["size"][1]),
        (TIP_X, tip["size"][2] * TIP_SCALE, tip["size"][1] * TIP_SCALE),
    ]


def size_at(knots, x):
    for (x0, w0, h0), (x1, w1, h1) in zip(knots, knots[1:]):
        if x <= x1:
            t = (x - x0) / (x1 - x0)
            return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
    return knots[-1][1], knots[-1][2]


def stick_rows(knots, z, station, x_end=None):
    """Rows for one stick from the grip end to x_end (default the tip, rounded to a fine point; a stick cut short at
    x_end ends flat)."""
    x0 = knots[0][0]
    x1 = x_end if x_end is not None else knots[-1][0]
    n = int(round((x1 - x0) / station))
    xs = {round(x0 + (x1 - x0) * i / n, 5) for i in range(n + 1)}
    xs |= {round(x0 + d, 5) for d, _ in GRIP_ROUND}
    if x_end is None:
        xs |= {round(x1 - d, 5) for d, _ in TIP_ROUND}
    rows = []
    for x in sorted(xs):
        w, h = size_at(knots, x)
        s = 1.0
        if x - x0 <= GRIP_ROUND[-1][0]:
            s = ramp(GRIP_ROUND, x - x0)
        if x_end is None and x1 - x <= TIP_ROUND[-1][0]:
            s = ramp(TIP_ROUND, x1 - x)
        rows.append((x, z, w * s, h * s, 0.0))
    return rows


def place(ctx, obj, piece):
    """Moves a centred object, modelled in Roblox-local axes, to a dumped piece's place."""
    obj.data.transform(ctx.piece_matrix(piece))
    return obj


def box(ctx, name, piece, bevel, segments=3):
    u = ctx.unit
    sx, sy, sz = piece["size"]
    o = geometry.bevelled_box(name, (sx * u, sy * u, sz * u), bevel * u, segments)
    geometry.apply_modifiers(o)
    return place(ctx, o, piece)


def span(p):
    """A bar piece's two ends along its length (item units, x, z)."""
    r = p["cf"]["rot"]
    dx, dz = r[0][0], r[2][0]
    n = math.hypot(dx, dz)
    dx, dz = dx / n, dz / n
    L = p["size"][0] / 2
    c = p["cf"]["pos"]
    return (c[0] - dx * L, c[2] - dz * L), (c[0] + dx * L, c[2] + dz * L)


def paint(obj, slot):
    for p in obj.data.polygons:
        p.material_index = slot
    return obj


# ---- tongs: the form every tongs item shares
TONG_STATION = 0.012
TONG_CORNER = 0.38
TONG_SEGMENTS = 4
TONG_SWELL = 0.1
TONG_FLARE = 0.05
END_ROUND = ((0.0, 0.55), (0.004, 0.85), (0.012, 1.0))
RIDGE_BEVEL = 0.0016
HINGE_BEAD = 0.0032
HINGE_SEGMENTS = 48


def tong_arm(ctx, name, shaft, head):
    """One arm: a gently swelling grip flaring into a broader head, rounded section, flat underside."""
    (sx0, sz0), (sx1, sz1) = span(shaft)
    (hx0, hz0), (hx1, hz1) = span(head)
    ws, hs, t = shaft["size"][2], head["size"][2], shaft["size"][1]
    x0, x1 = sx0, hx1

    def centre_z(x):
        if x <= sx1:
            return sz0 + (sz1 - sz0) * (x - sx0) / (sx1 - sx0)
        return hz0 + (hz1 - hz0) * (x - hx0) / (hx1 - hx0)

    def width(x):
        if x <= sx1 - TONG_FLARE:
            return ws * (1 + TONG_SWELL * math.sin(math.pi * (x - sx0) / (sx1 - sx0)))
        if x >= sx1:
            return hs
        s = (x - (sx1 - TONG_FLARE)) / TONG_FLARE
        return ws + (hs - ws) * s * s * (3 - 2 * s)

    n = int(round((x1 - x0) / TONG_STATION))
    xs = {round(x0 + (x1 - x0) * i / n, 5) for i in range(n + 1)}
    xs |= {round(x0 + d, 5) for d, _ in END_ROUND} | {round(x1 - d, 5) for d, _ in END_ROUND}
    xs |= {round(sx1 - TONG_FLARE, 5), round(sx1, 5)}
    rows = []
    for x in sorted(xs):
        sc = 1.0
        if x - x0 <= END_ROUND[-1][0]:
            sc = ramp(END_ROUND, x - x0)
        if x1 - x <= END_ROUND[-1][0]:
            sc = ramp(END_ROUND, x1 - x)
        rows.append((x, centre_z(x), width(x) * sc, t * sc, 0.0))
    return loft(ctx, name, rows, lambda w, h, x: rounded_profile(w, h, TONG_CORNER, TONG_SEGMENTS))


def tong_arm_parts(ctx):
    """The arms and the raised ridges across the heads: the shared 'TongArms' geometry of every tongs item."""
    shafts, heads = pieces(ctx, "Shaft"), pieces(ctx, "Head")
    parts = []
    for i, s in enumerate(shafts):
        h = min(heads, key=lambda p: abs(p["cf"]["pos"][2] - s["cf"]["pos"][2]))
        parts.append(tong_arm(ctx, "Arm%d" % i, s, h))
    for r in pieces(ctx, "Ridge"):
        parts.append(box(ctx, "Ridge", r, RIDGE_BEVEL))
    return parts


def _turned(ctx, piece, name, prof_of):
    u = ctx.unit
    h, d = piece["size"][0], piece["size"][1]
    o = geometry.lathe(name, prof_of(d / 2 * u, h * u), HINGE_SEGMENTS)
    o.data.transform(mathutils.Matrix.Translation(frames.to_blender(tuple(c * u for c in piece["cf"]["pos"]))))
    return o


def tong_barrel(ctx, piece):
    b = HINGE_BEAD * ctx.unit
    return _turned(ctx, piece, "Barrel", lambda R, H: [
        (0.0, -H / 2), (R - b, -H / 2), (R - b * 0.3, -H / 2 + b * 0.35), (R, -H / 2 + b), (R, H / 2 - b),
        (R - b * 0.3, H / 2 - b * 0.35), (R - b, H / 2), (0.0, H / 2)])


def tong_pin(ctx, piece):
    def prof(R, H):
        k = 0.3 * R
        return [(0.0, -H / 2), (R, -H / 2), (R, H / 2 - k), (R * 0.8, H / 2 - k * 0.2), (R * 0.45, H / 2),
                (0.0, H / 2 + k * 0.1)]
    return _turned(ctx, piece, "Pin", prof)


def tong_hinge_parts(ctx, barrel_mat, pin_mat):
    """The hinge barrel and the pin as one shared 'TongHinge' geometry; the barrel takes slot 0, the pin slot 1."""
    parts = []
    for p in pieces(ctx, "Hinge"):
        o = tong_barrel(ctx, p)
        o.data.materials.append(barrel_mat)
        o.data.materials.append(pin_mat)
        parts.append(paint(o, 0))
    for p in pieces(ctx, "Pin"):
        o = tong_pin(ctx, p)
        o.data.materials.append(barrel_mat)
        o.data.materials.append(pin_mat)
        parts.append(paint(o, 1))
    return parts


def tong_sleeve(ctx, name, piece, corner=0.45, segments=4, rib=None, end_bead=0.0):
    """A sleeve or pad over a tong shaft: a rounded bar along the piece's slanted axis. rib: (period, depth fraction)
    for fine grip ribs; end_bead: a slight swelling at both ends (fraction)."""
    (x0, z0), (x1, z1) = span(piece)
    w, t = piece["size"][2], piece["size"][1]
    cy = piece["cf"]["pos"][1]
    xs = set()
    n = int(round((x1 - x0) / 0.006))
    for i in range(n + 1):
        xs.add(round(x0 + (x1 - x0) * i / n, 5))
    for d in (0.0, 0.002, 0.005, 0.009):
        xs |= {round(x0 + d, 5), round(x1 - d, 5)}
    rows = []
    for x in sorted(xs):
        s = 1.0
        d = min(x - x0, x1 - x)
        if d < 0.009:
            s = ramp(((0.0, 0.7), (0.002, 0.9), (0.005, 0.98), (0.009, 1.0)), d)
        sw = 1.0
        if end_bead and d < 0.03:
            sw = 1.0 + end_bead * (1 - d / 0.03) ** 2
        if rib:
            sw *= 1.0 - rib[1] * (0.5 + 0.5 * math.cos(2 * math.pi * (x - x0) / rib[0]))
        z = z0 + (z1 - z0) * (x - x0) / (x1 - x0)
        h = t * s * sw
        rows.append((x, z, w * s * sw, h, cy - t / 2 + (t - h) / 2))
    return loft(ctx, name, rows, lambda ww, hh, x: rounded_profile(ww, hh, corner, segments))
