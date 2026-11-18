"""Shared geometry for the batch 4 chopstick and tongs items (not an item itself): a lofted bar with a flat underside
and a rounded or chamfered section, the stick body built from the dumped Grip/Shank/Tip, a slanted tong sleeve, boxes
placed from dumped pieces, material and surface helpers; for the tongs, the shared arms and hinge, per-vertex Wear and
Cavity attributes and dress(), a procedural finish (brushed streaks, mottling, planished facets, veins, rubbed edges,
darker hollows) in each finish's own hue that the renders show and the bake carries. Every size and place comes from
the dump; every colour from a finish."""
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
TONG_STATION = 0.018  # item units between rings along a shaft
HEAD_STATION = 0.008  # finer over the head, for the scalloped inner edge
TONG_CORNER = 0.38
TONG_SEGMENTS = 3
TONG_SWELL = 0.1
TONG_FLARE = 0.05
END_ROUND = ((0.0, 0.55), (0.004, 0.85), (0.012, 1.0))
# Thickness along an arm, as a fraction of the dumped thickness: thinner where the arm springs from the hinge (full-thin
# until SPRING[0] from the hinge end, back to full at SPRING[1]), full over the grip and head, chamfered at the tip.
SPRING = (0.03, 0.12, 0.78)
TIP_THIN = (0.035, 0.72)  # (run from the tip, fraction at the very tip)
FULLER_DEPTH = 0.14  # the groove down the top of the shaft: depth as a fraction of the thickness
FULLER_WIDTH = 0.36  # its width as a fraction of the arm's
FULLER_FADE = 0.04  # x run over which it fades in and out
FULLER_POINTS = 5
SCALLOP_AMP = 0.003  # item units bitten out of a head's inner (gripping) edge
SCALLOP_PERIOD = 0.032
SCALLOP_FROM = 0.04  # x past the head's start before the scallops begin
RIDGE_BEVEL = 0.0026  # a pillowed rib
RIDGE_SINK = 0.003  # ridges reach this far down into the head, so no seam floats
HINGE_BEAD = 0.0032
HINGE_SEGMENTS = 90
PIN_SEGMENTS = 40
KNURL_FLUTES = 30  # vertical flutes round the barrel's waist
KNURL_DEPTH = 0.0011
KNURL_BAND = (1.6, 2.2)  # flutes run between HINGE_BEAD * these from each rim (fade, full)
WASHER = (1.35, 0.0016)  # the pin's washer on the barrel: radius as a multiple of the pin's, thickness


def _smooth01(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


def arm_profile(w, h, groove):
    """The arm's section (z, y), flat underside, rounded corners, with a fuller groove down the top `groove` deep (a
    fraction of h; 0 keeps it flat). The point count never changes, so rows loft together."""
    r = TONG_CORNER * min(w, h)
    gw = FULLER_WIDTH * w
    pts = []
    corners = ((w / 2 - r, r, -90), (w / 2 - r, h - r, 0), (-w / 2 + r, h - r, 90), (-w / 2 + r, r, 180))
    for i, (cz, cy, a0) in enumerate(corners):
        for k in range(TONG_SEGMENTS + 1):
            a = math.radians(a0 + 90 * k / TONG_SEGMENTS)
            pts.append((cz + r * math.cos(a), cy + r * math.sin(a)))
        if i == 1:  # the top edge, from the outer corner across to the other
            for k in range(FULLER_POINTS):
                t = (k + 1) / (FULLER_POINTS + 1)
                pts.append((gw / 2 - gw * t, h - groove * h * math.sin(math.pi * t) ** 2))
    return pts


def tong_arm(ctx, name, shaft, head):
    """One arm: a gently swelling grip flaring into a broader head; thinner where it springs from the hinge, a fuller
    groove down the top of the shaft, a scalloped gripping edge on the head and a chamfered tip; rounded section,
    flat underside (it lies on the tray)."""
    (sx0, sz0), (sx1, sz1) = span(shaft)
    (hx0, hz0), (hx1, hz1) = span(head)
    ws, hs, t = shaft["size"][2], head["size"][2], shaft["size"][1]
    x0, x1 = sx0, hx1
    side = 1.0 if sz0 + sz1 > 0 else -1.0  # the arm's side of the centre line; its inner edge faces the other way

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

    def thick(x):
        d0, d1 = x - x0, x1 - x
        f = SPRING[2] + (1 - SPRING[2]) * _smooth01((d0 - SPRING[0]) / (SPRING[1] - SPRING[0]))
        if d1 < TIP_THIN[0]:
            f *= TIP_THIN[1] + (1 - TIP_THIN[1]) * _smooth01(d1 / TIP_THIN[0])
        return f

    g0, g1 = x0 + SPRING[1], sx1 - TONG_FLARE

    def groove(x):
        if x <= g0 or x >= g1:
            return 0.0
        return FULLER_DEPTH * _smooth01((x - g0) / FULLER_FADE) * _smooth01((g1 - x) / FULLER_FADE)

    xs0 = hx0 + SCALLOP_FROM

    def scallop(x):
        if x <= xs0 or x >= x1 - END_ROUND[-1][0]:
            return 0.0
        return SCALLOP_AMP * (0.5 - 0.5 * math.cos(2 * math.pi * (x - xs0) / SCALLOP_PERIOD))

    xs = set()
    n = int(round((sx1 - x0) / TONG_STATION))
    xs |= {round(x0 + (sx1 - x0) * i / n, 5) for i in range(n + 1)}
    n = int(round((x1 - sx1) / HEAD_STATION))
    xs |= {round(sx1 + (x1 - sx1) * i / n, 5) for i in range(n + 1)}
    xs |= {round(x0 + d, 5) for d, _ in END_ROUND} | {round(x1 - d, 5) for d, _ in END_ROUND}
    xs |= {round(sx1 - TONG_FLARE, 5), round(g0, 5), round(g0 + FULLER_FADE, 5), round(g1 - FULLER_FADE, 5)}
    xs |= {round(x1 - TIP_THIN[0], 5)}
    rows, grooves = [], {}
    for x in sorted(xs):
        sc = 1.0
        if x - x0 <= END_ROUND[-1][0]:
            sc = ramp(END_ROUND, x - x0)
        if x1 - x <= END_ROUND[-1][0]:
            sc = ramp(END_ROUND, x1 - x)
        bite = scallop(x)
        rows.append((x, centre_z(x) + side * bite / 2, width(x) * sc - bite, t * sc * thick(x), 0.0))
        grooves[x] = groove(x)
    return loft(ctx, name, rows, lambda w, h, x: arm_profile(w, h, grooves[x]))


def tong_ridge(ctx, piece):
    """A raised rib across a head: a pillowed bar whose foot sinks into the head."""
    p = dict(piece, size=[piece["size"][0], piece["size"][1] + RIDGE_SINK, piece["size"][2]],
             cf=dict(piece["cf"], pos=[piece["cf"]["pos"][0], piece["cf"]["pos"][1] - RIDGE_SINK / 2,
                                       piece["cf"]["pos"][2]]))
    return box(ctx, "Ridge", p, RIDGE_BEVEL, 4)


def tong_arm_parts(ctx):
    """The arms and the raised ridges across the heads: the shared 'TongArms' geometry of every tongs item, with its
    fixed UVs."""
    shafts, heads = pieces(ctx, "Shaft"), pieces(ctx, "Head")
    parts = []
    for i, s in enumerate(shafts):
        h = min(heads, key=lambda p: abs(p["cf"]["pos"][2] - s["cf"]["pos"][2]))
        parts.append(arm_uvs(tong_arm(ctx, "Arm%d" % i, s, h), len(arm_profile(1.0, 1.0, 0.0)), ARM_STRIPS[i],
                             ARM_CAPS[i]))
    ridges = pieces(ctx, "Ridge")
    u0, v0, u1, v1 = RIDGE_BAND
    for k, r in enumerate(ridges):
        w = (u1 - u0) / len(ridges)
        parts.append(box_uvs(tong_ridge(ctx, r), (u0 + w * k, v0, u0 + w * (k + 1), v1)))
    return parts


def _turned(ctx, piece, name, prof_of, segments=HINGE_SEGMENTS):
    u = ctx.unit
    h, d = piece["size"][0], piece["size"][1]
    o = geometry.lathe(name, prof_of(d / 2 * u, h * u), segments)
    o.data.transform(mathutils.Matrix.Translation(frames.to_blender(tuple(c * u for c in piece["cf"]["pos"]))))
    return o


def tong_barrel(ctx, piece):
    """The hinge barrel: a turned drum with a bead round each rim and a fluted (knurled) waist for the thumb."""
    b = HINGE_BEAD * ctx.unit
    fade, full = (k * b for k in KNURL_BAND)

    def prof(R, H):
        return [(0.0, -H / 2), (R - b, -H / 2), (R - b * 0.3, -H / 2 + b * 0.35), (R, -H / 2 + b),
                (R, -H / 2 + fade), (R, -H / 2 + full), (R, H / 2 - full), (R, H / 2 - fade), (R, H / 2 - b),
                (R - b * 0.3, H / 2 - b * 0.35), (R - b, H / 2), (0.0, H / 2)]

    o = _turned(ctx, piece, "Barrel", prof)
    u = ctx.unit
    R, H = piece["size"][1] / 2 * u, piece["size"][0] * u
    cx, cy = frames.to_blender(tuple(c * u for c in piece["cf"]["pos"]))[:2]
    cz = frames.to_blender(tuple(c * u for c in piece["cf"]["pos"]))[2]
    for v in o.data.vertices:
        dx, dy, dz = v.co.x - cx, v.co.y - cy, v.co.z - cz
        rr = math.hypot(dx, dy)
        if abs(rr - R) > 1e-6 or abs(dz) > H / 2 - full + 1e-6:
            continue
        th = math.atan2(dy, dx)
        dr = KNURL_DEPTH * u * (0.5 + 0.5 * math.cos(KNURL_FLUTES * th))
        v.co.x, v.co.y = cx + dx * (rr - dr) / rr, cy + dy * (rr - dr) / rr
    return o


def tong_pin(ctx, piece):
    """The pin: a domed head over a thin washer that sits on the barrel's top."""
    u = ctx.unit
    hinge = pieces(ctx, "Hinge")[0]
    seat = (hinge["cf"]["pos"][1] + hinge["size"][0] / 2 - piece["cf"]["pos"][1]) * u  # the barrel top, pin-relative

    def prof(R, H):
        k = 0.3 * R
        wr, wt = WASHER[0] * R, WASHER[1] * u
        return [(0.0, -H / 2), (R, -H / 2), (R, seat), (wr, seat), (wr, seat + wt * 0.7), (wr * 0.96, seat + wt),
                (R, seat + wt), (R, H / 2 - k), (R * 0.8, H / 2 - k * 0.2), (R * 0.45, H / 2), (0.0, H / 2 + k * 0.1)]
    return _turned(ctx, piece, "Pin", prof, PIN_SEGMENTS)


def _centre(ctx, piece):
    """A turned piece's axis in the Blender plane (studs)."""
    return tuple(frames.to_blender(tuple(c * ctx.unit for c in piece["cf"]["pos"]))[:2])


def tong_hinge_parts(ctx, barrel_mat, pin_mat):
    """The hinge barrel and the pin as one shared 'TongHinge' geometry with its fixed UVs; the barrel takes slot 0, the
    pin slot 1."""
    parts = []
    for p in pieces(ctx, "Hinge"):
        o = turned_uvs(tong_barrel(ctx, p), _centre(ctx, p), BARREL_RECTS)
        o.data.materials.append(barrel_mat)
        o.data.materials.append(pin_mat)
        parts.append(paint(o, 0))
    for p in pieces(ctx, "Pin"):
        o = turned_uvs(tong_pin(ctx, p), _centre(ctx, p), PIN_RECTS)
        o.data.materials.append(barrel_mat)
        o.data.materials.append(pin_mat)
        parts.append(paint(o, 1))
    return parts


SLEEVE_BEAD_RUN = 0.03  # item units from each end over which a sleeve's end bead swells


def tong_sleeve(ctx, name, piece, corner=0.45, segments=4, rib=None, end_bead=0.0, station=0.006):
    """A sleeve or pad over a tong shaft: a rounded bar along the piece's slanted axis. rib: (period, depth fraction)
    for fine grip ribs; end_bead: a slight swelling at both ends (fraction); station: item units between rings."""
    (x0, z0), (x1, z1) = span(piece)
    w, t = piece["size"][2], piece["size"][1]
    cy = piece["cf"]["pos"][1]
    xs = set()
    n = int(round((x1 - x0) / station))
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
        if end_bead and d < SLEEVE_BEAD_RUN:
            sw = 1.0 + end_bead * (1 - d / SLEEVE_BEAD_RUN) ** 2
        if rib:
            sw *= 1.0 - rib[1] * (0.5 + 0.5 * math.cos(2 * math.pi * (x - x0) / rib[0]))
        z = z0 + (z1 - z0) * (x - x0) / (x1 - x0)
        h = t * s * sw
        rows.append((x, z, w * s * sw, h, cy - t / 2 + (t - h) / 2))
    return loft(ctx, name, rows, lambda ww, hh, x: rounded_profile(ww, hh, corner, segments))



LOCK_ARCH = 0.15  # the lock bridge's rise at its middle, as a fraction of its thickness
LOCK_CORNER = 0.45
LOCK_STATION = 0.006
COLLAR_BEAD = 0.14  # a collar's swelling at its middle over its edges (fraction)
COLLAR_ROWS = 7


def tong_lock(ctx, name, piece):
    """The lock bar bridging the arms: a gently arched bar of rounded section with rounded ends, its top at the piece's
    top and its ends resting on the arms."""
    L, w, t = piece["size"][2], piece["size"][0], piece["size"][1]
    h = t / (1 + LOCK_ARCH)
    n = int(round(L / LOCK_STATION))
    xs = sorted({round(-L / 2 + L * i / n, 5) for i in range(n + 1)}
                | {round(s * (L / 2 - d), 5) for d, _ in END_ROUND for s in (-1, 1)})
    rows = []
    for x in xs:
        sc = ramp(END_ROUND, L / 2 - abs(x))
        rise = t - h - (t - h) * (2 * x / L) ** 2
        rows.append((x, 0.0, w * sc, h * sc, -t / 2 + rise + h * (1 - sc) / 2))
    o = loft(ctx, name, rows, lambda ww, hh, x: rounded_profile(ww, hh, LOCK_CORNER, TONG_SEGMENTS + 1))
    # modelled along X: turn it onto the piece's Z, then place it
    o.data.transform(mathutils.Matrix.Rotation(math.pi / 2, 4, "Z"))
    o.data.transform(mathutils.Matrix.Translation(frames.to_blender(tuple(c * ctx.unit for c in piece["cf"]["pos"]))))
    return o


def tong_collar(ctx, name, piece):
    """A collar round a shaft: a short ring of rounded section that swells at its middle like a turned band."""
    (x0, z0), (x1, z1) = span(piece)
    w, t = piece["size"][2], piece["size"][1]
    cy = piece["cf"]["pos"][1]
    rows = []
    for i in range(COLLAR_ROWS):
        f = i / (COLLAR_ROWS - 1)
        x, z = x0 + (x1 - x0) * f, z0 + (z1 - z0) * f
        s = 1.0 - COLLAR_BEAD + COLLAR_BEAD * math.sin(math.pi * f) ** 0.6
        rows.append((x, z, w * s, t * s, cy - t * s / 2))
    return loft(ctx, name, rows, lambda ww, hh, x: rounded_profile(ww, hh, 0.5, TONG_SEGMENTS + 1))


# ---- UVs of the shared tongs meshes. TongArms and TongHinge are one upload each that every tongs item's own maps are
# baked onto, so their UVs must be one fixed function of the surface point: a smart unwrap packs islands in face order,
# which differs between items' builds. Each part is unwrapped on its own into a fixed rect of the atlas, (u0, v0, u1, v1).
UV_NAME = "UVMap"
UV_PAD = 0.006  # kept clear inside every rect, so the bake's margin never bleeds into a neighbour
ARM_STRIPS = (((0.0, 0.0, 1.0, 0.2), (0.0, 0.2, 1.0, 0.4)), ((0.0, 0.4, 1.0, 0.6), (0.0, 0.6, 1.0, 0.8)))
ARM_CAPS = (((0.0, 0.8, 0.07, 0.9), (0.08, 0.8, 0.15, 0.9)), ((0.0, 0.9, 0.07, 1.0), (0.08, 0.9, 0.15, 1.0)))
RIDGE_BAND = (0.16, 0.8, 1.0, 1.0)  # the ridges share this band, one rect each
BARREL_RECTS = dict(wall=(0.0, 0.0, 1.0, 0.2), top=(0.0, 0.22, 0.38, 0.6), bottom=(0.4, 0.22, 0.78, 0.6))
PIN_RECTS = dict(wall=(0.0, 0.62, 1.0, 0.75), top=(0.0, 0.77, 0.22, 0.99), bottom=(0.25, 0.77, 0.47, 0.99))
DISK_NORMAL_Z = 0.5  # a turned part's face this far up (or down) takes its top (or bottom) disk
BOX_CELLS = ((0, 0), (1, 0), (2, 0), (0, 1), (1, 1), (2, 1))  # a box's six faces in a 3 x 2 grid: +Z -Z +X -X +Y -Y


def _in_rect(rect, a, b):
    u0, v0, u1, v1 = rect
    return (u0 + UV_PAD + (u1 - u0 - 2 * UV_PAD) * a, v0 + UV_PAD + (v1 - v0 - 2 * UV_PAD) * b)


def _write_uvs(obj, face_uvs):
    """face_uvs(bmesh face) -> [(u, v)] per loop."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.normal_update()
    layer = bm.loops.layers.uv.get(UV_NAME) or bm.loops.layers.uv.new(UV_NAME)
    for f in bm.faces:
        for lp, uv in zip(f.loops, face_uvs(f)):
            lp[layer].uv = uv
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def drop_uvs(obj):
    """Removes a mesh's UVs, so the export's smart unwrap lays out a mesh that is not shared."""
    while obj.data.uv_layers:
        obj.data.uv_layers.remove(obj.data.uv_layers[0])
    return obj


def _wrap(us):
    """Turn fractions of one face that straddle the 0/1 seam onto the same side."""
    if max(us) - min(us) > 0.5:
        return [x + 1.0 if x < 0.5 else x for x in us]
    return us


def arm_uvs(obj, ring_size, strips, caps):
    """A lofted arm: its sides unrolled (u along X, v round the section) into two strips split at the middle of its
    length, each end cap planar into its own rect. Lofted verts are ring-major, so a vertex's ring and profile point
    are its index // and % ring_size."""
    me = obj.data
    co = [v.co.copy() for v in me.vertices]
    rings = len(co) // ring_size
    xs = [co[i * ring_size].x for i in range(rings)]
    frac = []
    for i in range(rings):
        pts = co[i * ring_size:(i + 1) * ring_size]
        d = [0.0]
        for a, b in zip(pts, pts[1:] + pts[:1]):
            d.append(d[-1] + (b - a).length)
        frac.append([x / d[-1] for x in d])  # ring_size + 1 values: the last closes the loop at 1
    x0, x1 = xs[0], xs[-1]
    xm = (x0 + x1) / 2

    def face_uvs(f):
        idx = [v.index for v in f.verts]
        if len(idx) == ring_size:  # an end cap: planar in its own section
            i = idx[0] // ring_size
            pts = [co[k] for k in idx]
            ys, zs = [p.y for p in pts], [p.z for p in pts]
            ext = max(max(ys) - min(ys), max(zs) - min(zs)) or 1.0
            rect = caps[0 if i == 0 else 1]
            return [_in_rect(rect, (p.y - min(ys)) / ext, (p.z - min(zs)) / ext) for p in pts]
        ring = [k // ring_size for k in idx]
        js = [k % ring_size for k in idx]
        top_j = max(js)
        mid = sum(xs[r] for r in ring) / len(ring)
        lo, hi, rect = (x0, xm, strips[0]) if mid <= xm else (xm, x1, strips[1])
        out = []
        for r, j in zip(ring, js):
            jj = ring_size if (j == 0 and top_j == ring_size - 1) else j  # the closing seam
            out.append(_in_rect(rect, (xs[r] - lo) / (hi - lo), frac[r][jj]))
        return out

    return _write_uvs(obj, face_uvs)


def box_uvs(obj, rect):
    """A bevelled box: each face planar by its dominant axis into one cell of a 3 x 2 grid of the rect."""
    co = [v.co.copy() for v in obj.data.vertices]
    lo = [min(c[k] for c in co) for k in range(3)]
    ext = [max(c[k] for c in co) - lo[k] or 1.0 for k in range(3)]
    plane = {0: (1, 2), 1: (0, 2), 2: (0, 1)}  # dominant axis -> the two it is projected on
    u0, v0, u1, v1 = rect

    def face_uvs(f):
        n = f.normal
        k = max(range(3), key=lambda a: abs(n[a]))
        cell = BOX_CELLS[{2: 0, 0: 2, 1: 4}[k] + (0 if n[k] > 0 else 1)]
        a, b = plane[k]
        sub = (u0 + (u1 - u0) * cell[0] / 3, v0 + (v1 - v0) * cell[1] / 2,
               u0 + (u1 - u0) * (cell[0] + 1) / 3, v0 + (v1 - v0) * (cell[1] + 1) / 2)
        return [_in_rect(sub, (v.co[a] - lo[a]) / ext[a], (v.co[b] - lo[b]) / ext[b]) for v in f.verts]

    return _write_uvs(obj, face_uvs)


def turned_uvs(obj, centre, rects):
    """A turned part (spun round Blender Z through centre (x, y)): faces facing up or down planar into their disk rects,
    the rest unrolled (u round, v up) into the wall rect."""
    co = [v.co.copy() for v in obj.data.vertices]
    cx, cy = centre
    rmax = max(math.hypot(c.x - cx, c.y - cy) for c in co) or 1.0
    zlo, zhi = min(c.z for c in co), max(c.z for c in co)

    def face_uvs(f):
        nz = f.normal.z
        if abs(nz) > DISK_NORMAL_Z:
            rect = rects["top"] if nz > 0 else rects["bottom"]
            return [_in_rect(rect, 0.5 + (v.co.x - cx) / (2 * rmax), 0.5 + (v.co.y - cy) / (2 * rmax)) for v in f.verts]
        us = [(math.atan2(v.co.y - cy, v.co.x - cx) / (2 * math.pi)) % 1.0 for v in f.verts]
        us = _wrap(us)
        return [_in_rect(rects["wall"], u_ / 1.0, (v.co.z - zlo) / (zhi - zlo)) for u_, v in zip(us, f.verts)]

    return _write_uvs(obj, face_uvs)

# ---- surface: per-vertex wear and a procedural finish the renders show and the bake carries
WEAR, CAVITY = "Wear", "Cavity"  # float point attributes (not exported: the FBX writes colour attributes only)
WEAR_RANGE = (0.025, 0.11)  # mean edge lean along the normal: flat 0, a rounded corner about 0.13
CAVITY_RANGE = (-0.01, -0.06)
WEAR_SMOOTH_PASSES = 1


def wear_attributes(obj):
    """Writes Wear (convex edges, 0..1) and Cavity (hollows, 0..1) per vertex from the mesh's own curvature: the mean
    lean of a vertex's edges along its normal."""
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.normal_update()
    bm.verts.ensure_lookup_table()
    lean = []
    for v in bm.verts:
        acc, c = 0.0, 0
        for e in v.link_edges:
            d = v.co - e.other_vert(v).co
            if d.length > 1e-9:
                acc += d.normalized().dot(v.normal)
                c += 1
        lean.append(acc / max(c, 1))
    for _ in range(WEAR_SMOOTH_PASSES):
        lean = [0.5 * lean[v.index] + 0.5 * sum(lean[e.other_vert(v).index] for e in v.link_edges) / max(
            len(v.link_edges), 1) for v in bm.verts]
    bm.free()
    for name, (lo, hi) in ((WEAR, WEAR_RANGE), (CAVITY, CAVITY_RANGE)):
        a = me.attributes.get(name) or me.attributes.new(name, "FLOAT", "POINT")
        a.data.foreach_set("value", [_smooth01((x - lo) / (hi - lo)) for x in lean])
    return obj


def tone(rgb, value=1.0, sat=1.0):
    """A finish's sRGB 0-255 colour as linear RGBA, its value scaled and its saturation pushed (the hue kept)."""
    c = [materials.srgb_to_linear(x) for x in rgb]
    lum = 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
    return tuple(max(lum + (x - lum) * sat, 0.0) * value for x in c) + (1.0,)


class _Graph:
    """Small helpers over a material's node tree."""

    def __init__(self, mat):
        self.nt = mat.node_tree
        self.b = materials.principled(mat)

    def node(self, kind, **props):
        n = self.nt.nodes.new(kind)
        for k, v in props.items():
            setattr(n, k, v)
        return n

    def link(self, out, socket):
        self.nt.links.new(out, socket)

    def put(self, socket, v):
        if isinstance(v, bpy.types.NodeSocket):
            self.link(v, socket)
        else:
            socket.default_value = v

    def math(self, op, a, b=0.0, clamp=False):
        n = self.node("ShaderNodeMath", operation=op, use_clamp=clamp)
        self.put(n.inputs[0], a)
        self.put(n.inputs[1], b)
        return n.outputs[0]

    def coords(self, scale):
        tc = self.node("ShaderNodeTexCoord")
        mp = self.node("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = scale
        self.link(tc.outputs["Object"], mp.inputs["Vector"])
        return mp.outputs["Vector"]

    def noise(self, scale_xyz, detail=4.0, rough=0.55, distortion=0.0, offset=0.0):
        n = self.node("ShaderNodeTexNoise")
        n.noise_dimensions = "4D"
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        n.inputs["Distortion"].default_value = distortion
        n.inputs["W"].default_value = offset
        self.link(self.coords(scale_xyz), n.inputs["Vector"])
        return n.outputs["Fac"]

    def voronoi(self, scale):
        n = self.node("ShaderNodeTexVoronoi")
        n.inputs["Scale"].default_value = scale
        self.link(self.coords((1.0, 1.0, 1.0)), n.inputs["Vector"])
        return n

    def attr(self, name):
        return self.node("ShaderNodeAttribute", attribute_name=name, attribute_type="GEOMETRY").outputs["Fac"]

    def ramp(self, fac, lo, hi):
        """smoothstep(lo, hi, fac) (lo > hi inverts)."""
        n = self.node("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP")
        self.put(n.inputs["Value"], fac)
        n.inputs["From Min"].default_value = lo
        n.inputs["From Max"].default_value = hi
        return n.outputs["Result"]

    def mix_rgb(self, a, b, fac):
        n = self.node("ShaderNodeMix", data_type="RGBA")
        self.put(n.inputs["Factor"], fac)
        self.put(n.inputs["A"], a)
        self.put(n.inputs["B"], b)
        return n.outputs["Result"]

    def scale_rgb(self, col, s):
        n = self.node("ShaderNodeVectorMath", operation="SCALE")
        self.put(n.inputs[0], col if isinstance(col, bpy.types.NodeSocket) else col[:3])
        self.put(n.inputs["Scale"], s)
        return n.outputs["Vector"]

    def lerp(self, a, b, t):
        return self.math("ADD", a, self.math("MULTIPLY", self.math("SUBTRACT", b, a), t))

    def bump(self, height, strength, distance):
        n = self.node("ShaderNodeBump")
        n.inputs["Strength"].default_value = strength
        n.inputs["Distance"].default_value = distance
        self.link(height, n.inputs["Height"])
        if self.b.inputs["Normal"].is_linked:
            self.link(self.b.inputs["Normal"].links[0].from_socket, n.inputs["Normal"])
        self.link(n.outputs["Normal"], self.b.inputs["Normal"])


def dress(mat, base, rough, metal, *, streak=None, mottle=None, wear=None, cavity=None, hammer=None, veins=None,
          grip=None, bump_streak=0.0):
    """Wires a procedural finish into a material, in the finish's own hue (value and saturation only). base: linear
    RGBA (tone()). Each option is a dict or None:
      streak  {scale: (x, y, z) cells per stud, amount, rough}: brushed lines along the object's X (value and roughness)
      mottle  {scale, amount}: a slow cloudy value drift
      wear    {colour, amount, rough, breakup}: convex edges (the Wear attribute) rubbed toward `colour`, smoother
      cavity  {colour, amount, rough}: hollows (the Cavity attribute) darker
      hammer  {scale, amount, depth}: planished facets (Voronoi): a value shift per facet and a bump
      veins   {scale, colour, amount, width, distortion}: thin dark veins and clouds (stone)
      grip    {x: (from, to) studs, amount, rough}: a band along X polished by handling
    Returns nothing; the material's Base Color, Roughness and Normal are driven."""
    g = _Graph(mat)
    g.b.inputs["Metallic"].default_value = metal
    value = 1.0
    r = rough
    height = None
    if mottle:
        n = g.noise((mottle["scale"],) * 3, detail=3.0, offset=1.7)
        value = g.math("ADD", value, g.math("MULTIPLY", g.math("SUBTRACT", n, 0.5), 2 * mottle["amount"]))
    if streak:
        n = g.noise(streak["scale"], detail=6.0, rough=0.6, offset=4.1)
        c = g.math("SUBTRACT", n, 0.5)
        value = g.math("ADD", value, g.math("MULTIPLY", c, 2 * streak["amount"]))
        r = g.math("ADD", r, g.math("MULTIPLY", c, 2 * streak.get("rough", 0.0)))
        if bump_streak:
            height = n
    if hammer:
        vor = g.voronoi(hammer["scale"])
        cell = g.node("ShaderNodeSeparateColor")
        g.link(vor.outputs["Color"], cell.inputs["Color"])
        value = g.math("ADD", value, g.math("MULTIPLY", g.math("SUBTRACT", cell.outputs["Red"], 0.5),
                                            2 * hammer["amount"]))
        dish = g.math("POWER", g.math("MINIMUM", g.math("MULTIPLY", vor.outputs["Distance"], 1.6), 1.0), 2.0)
        height = dish
    col = g.scale_rgb(base, value)
    if veins:
        n = g.noise((veins["scale"],) * 3, detail=5.0, rough=0.6, distortion=veins["distortion"], offset=7.3)
        line = g.ramp(g.math("ABSOLUTE", g.math("SUBTRACT", n, 0.5)), veins["width"], 0.0)
        col = g.mix_rgb(col, veins["colour"], g.math("MULTIPLY", line, veins["amount"]))
        cloud = g.noise((veins["scale"] * 0.6,) * 3, detail=2.0, offset=2.9)
        col = g.mix_rgb(col, veins.get("cloud", veins["colour"]),
                        g.math("MULTIPLY", g.ramp(cloud, 0.45, 0.75), veins.get("cloud_amount", 0.0)))
    if grip:
        sep = g.node("ShaderNodeSeparateXYZ")
        g.link(g.coords((1.0, 1.0, 1.0)), sep.inputs["Vector"])
        x0, x1 = grip["x"]
        band = g.math("MULTIPLY", g.ramp(sep.outputs["X"], x0, x0 + 0.06), g.ramp(sep.outputs["X"], x1, x1 - 0.06))
        col = g.scale_rgb(col, g.math("ADD", 1.0, g.math("MULTIPLY", band, grip["amount"])))
        r = g.lerp(r, grip["rough"], g.math("MULTIPLY", band, 0.6))
    if wear:
        brk = g.noise((wear.get("breakup", 160.0),) * 3, detail=3.0, offset=5.5)
        m = g.math("MULTIPLY", g.attr(WEAR), g.ramp(brk, 0.3, 0.6), clamp=True)
        col = g.mix_rgb(col, wear["colour"], g.math("MULTIPLY", m, wear["amount"]))
        r = g.lerp(r, wear["rough"], m)
    if cavity:
        m = g.attr(CAVITY)
        col = g.mix_rgb(col, cavity["colour"], g.math("MULTIPLY", m, cavity["amount"]))
        r = g.lerp(r, cavity["rough"], m)
    g.link(col, g.b.inputs["Base Color"])
    g.put(g.b.inputs["Roughness"], r if isinstance(r, bpy.types.NodeSocket) else float(r))
    if height is not None:
        depth = hammer["depth"] if hammer else bump_streak
        g.bump(height, 1.0, depth)


def finish_rgb(ctx, finish):
    return ctx.specs["finishes"][finish]["rgb"]


def dressed(ctx, finish, name, rough=None, value=1.0, sat=1.0, **opts):
    """A copy of a finish's material, named `name`, with dress() wired in at the finish's own roughness (or `rough`)
    and metalness. opts: dress()'s options; a colour given as (value, saturation) is that tone of the finish. value and
    sat shift the whole finish (its base and every such tone) in value and saturation, its hue kept."""
    f_rough, metal = surface(ctx, finish)
    mat = ctx.material(finish).copy()
    mat.name = name
    rgb = finish_rgb(ctx, finish)
    opts = {k: (dict(v) if isinstance(v, dict) else v) for k, v in opts.items()}
    for o in opts.values():
        if isinstance(o, dict):
            for k in ("colour", "cloud"):
                if isinstance(o.get(k), tuple) and len(o[k]) == 2:
                    o[k] = tone(rgb, o[k][0] * value, o[k][1] * sat)
    dress(mat, tone(rgb, value, sat), f_rough if rough is None else rough, metal, **opts)
    return mat


def dressed_mesh(name, objs, mats, sharp=SHARP_ANGLE):
    """finish_mesh() plus the Wear and Cavity attributes the dressed materials read."""
    return wear_attributes(finish_mesh(name, objs, mats, sharp))


def tong_core(ctx, arms_name, hinge_name, prefix, arm_opts, barrel_opts, pin_opts):
    """The shared TongArms and TongHinge meshes of a tongs item, dressed with this item's finishes; each item's maps
    are named by its map_prefix (arms_name/hinge_name + prefix). Returns (arms, hinge)."""
    arm_f = pieces(ctx, "Shaft")[0]["finish"]
    hinge_f, pin_f = pieces(ctx, "Hinge")[0]["finish"], pieces(ctx, "Pin")[0]["finish"]
    arm_mat = dressed(ctx, arm_f, prefix + "Arms", **arm_opts)
    barrel_mat = dressed(ctx, hinge_f, prefix + "Barrel", **barrel_opts)
    pin_mat = dressed(ctx, pin_f, prefix + "Pin", **pin_opts)
    arms = dressed_mesh(arms_name, tong_arm_parts(ctx), (arm_mat,))
    hinge = dressed_mesh(hinge_name, tong_hinge_parts(ctx, barrel_mat, pin_mat), (barrel_mat, pin_mat))
    arms["map_prefix"], hinge["map_prefix"] = arms_name + prefix, hinge_name + prefix
    return arms, hinge
