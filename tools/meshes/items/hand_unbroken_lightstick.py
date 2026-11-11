"""UNBROKEN LIGHTSTICK (HAND, held in the left fist): a concert lightstick, a slate-graphite handle with fine ring
grooves and two steel accent bands, a diamond-knurled brushed-steel grip sleeve, a steel collar, a steel butt cap with an
eyelet and a braided graphite wrist loop, and a fluted signal-red head with a rounded top that glows on the beat.

Three meshes: UnbrokenHandle (textured: graphite handle and wrist loop, colour; uniform values of Slate), UnbrokenSteel
(textured: sleeve, accent bands, butt cap, eyelet and collar, colour; uniform values of Metal) and UnbrokenHead (glow, finish
SignalGlow: the head, which the game pulses).

Modelled in a stick-local frame (Blender: +Z along the stick, s item units from the fist's grip point, in studs at the
end) and placed with the dumped stick direction, so every s and radius comes from the dumped pieces."""
import math

import bmesh
import mathutils

from lib import geometry, materials
from lib.ctx import KIND_GLOW, KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

# Close-up views: (label, centre, framed width, azimuth, elevation), item units. Centres lie on the stick at the given s.
DETAILS = (
    ("head", (0.0, 0.18, -0.74), 0.45, 30, 20),
    ("grip sleeve", (0.0, 0.07, -0.41), 0.35, 25, 25),
    ("butt and loop", (0.0, -0.14, 0.17), 0.4, 35, 25),
    ("collar", (0.0, 0.115, -0.55), 0.3, 40, 20),
)

HANDLE, STEEL, HEAD = "UnbrokenHandle", "UnbrokenSteel", "UnbrokenHead"
SEGMENTS = 48
HANDLE_SEGMENTS = 32
FINE_SEGMENTS = 48
# Design values in item units; why each is here.
GROOVE_COUNT, GROOVE_FIRST, GROOVE_STEP = 8, 0.04, 0.03  # fine rings on the handle, between butt and sleeve
GROOVE_DEPTH, GROOVE_HALF = 0.0045, 0.0045  # depth of a ring groove, half its width
ACCENT_BANDS = ((-0.055, 0.008), (0.275, 0.008))  # (s, width) of the steel accent rings on the handle
ACCENT_LIFT = 0.003  # accent ring radius above the handle's
KNURL_COUNT = 12  # diamonds round the sleeve
KNURL_DEPTH = 0.004  # height of a diamond's peak over the sleeve's base radius
KNURL_MARGIN = 0.012  # plain band at each end of the sleeve
SLEEVE_CHAMFER = 0.005
HEAD_SEGMENTS = 96  # fine enough that every flute is round
HEAD_FLUTES = 12  # soft flutes round the head
HEAD_FLUTE_DEPTH = 0.0045  # radius change from crest to trough
HEAD_RINGS = 9  # rows of stations across the dome
HEAD_BASE_CHAMFER = 0.012
LOOP_RX, LOOP_RS = 0.055, 0.033  # wrist loop: half width (across the stick) and half length (along it)
LOOP_STRANDS = 3
LOOP_TWIST_TURNS = 4
LOOP_ROUND = 0.1  # strand relief as a fraction of the tube radius
LOOP_TUBE = 0.0125
EYELET_R, EYELET_TUBE = 0.018, 0.0065
COLLAR_SHOULDER = 0.012  # the collar's stepped shoulder above its neck


def _piece(ctx, name):
    return [p for p in ctx.worn_pieces() if p["name"] == name]


class Stick:
    """The stick's frame from the dumped pieces: direction, the grip point and each piece's s range."""

    def __init__(self, ctx):
        butt = _piece(ctx, "Butt")[0]
        rot = butt["cf"]["rot"]
        self.dir = mathutils.Vector((rot[0][0], rot[1][0], rot[2][0]))  # the pieces' X axis, Roblox axes
        self.tilt = math.atan2(self.dir.y, -self.dir.z)
        self.origin_y = None
        self.s_mid = {}
        s_butt = butt["cf"]["pos"][2] / self.dir.z
        self.origin_y = butt["cf"]["pos"][1] - s_butt * self.dir.y
        for p in ctx.worn_pieces():
            if p["shape"] == "Cylinder":
                self.s_mid[p["name"]] = p["cf"]["pos"][2] / self.dir.z
        self.u = ctx.unit

    def span(self, ctx, name):
        p = _piece(ctx, name)[0]
        s = self.s_mid[name]
        half = p["size"][0] / 2
        return s - half, s + half

    def matrix(self):
        """Stick-local (Blender, +Z along the stick, studs) to the item frame in Blender axes."""
        m = mathutils.Matrix.Rotation(self.tilt - math.pi / 2, 4, "X")
        m.translation = mathutils.Vector((0, 0, self.origin_y * self.u))
        return m


def revolve(name, stations, segments, u):
    """A closed solid of revolution from [(s, radius_fn(theta))], flat end caps; coordinates scaled to studs."""
    bm = bmesh.new()
    rings = []
    for s, rf in stations:
        ring = []
        for j in range(segments):
            th = 2 * math.pi * j / segments
            r = rf(th)
            ring.append(bm.verts.new((r * math.cos(th) * u, r * math.sin(th) * u, s * u)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for j in range(segments):
            k = (j + 1) % segments
            bm.faces.new((a[j], a[k], b[k], b[j]))
    for ring, flip in ((rings[0], True), (rings[-1], False)):
        bm.faces.new(ring[::-1] if flip else ring)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _object(name, bm)


def _object(name, bm):
    mesh = geometry.bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = geometry.bpy.data.objects.new(name, mesh)
    geometry.bpy.context.collection.objects.link(obj)
    return obj


def lathe_u(name, profile, u, segments=SEGMENTS):
    """geometry.lathe with a profile of (radius, s) in item units; the profile's first and last points are on the
    axis (r 0) so the solid is capped."""
    return geometry.lathe(name, [(r * u, s * u) for r, s in profile], segments=segments)


def tri(x):
    f = (x / (2 * math.pi)) % 1.0
    return 1.0 - abs(2.0 * f - 1.0)


def handle_profile(s0, s1, r):
    pts = [(0.0, s0), (r - 0.007, s0), (r - 0.002, s0 + 0.003), (r, s0 + 0.008)]
    for i in range(GROOVE_COUNT):
        c = GROOVE_FIRST + i * GROOVE_STEP
        pts += [(r, c - GROOVE_HALF - 0.0025), (r - GROOVE_DEPTH, c - GROOVE_HALF),
                (r - GROOVE_DEPTH, c + GROOVE_HALF), (r, c + GROOVE_HALF + 0.0025)]
    pts += [(r, s1), (0.0, s1)]
    return pts


def sleeve(ctx, st, name):
    u = ctx.unit
    s0, s1 = st.span(ctx, "Grip")
    r0 = _piece(ctx, "Grip")[0]["size"][1] / 2
    period = 2 * math.pi * r0 / KNURL_COUNT
    step = period / 4
    k = KNURL_COUNT / r0
    lo, hi = s0 + KNURL_MARGIN, s1 - KNURL_MARGIN
    n = int((hi - lo) / step)
    ss = [lo + i * step for i in range(n + 1)]

    def row(s, mask, base):
        def rf(th):
            peak = min(tri(KNURL_COUNT * th + k * (s - lo)), tri(KNURL_COUNT * th - k * (s - lo)))
            return base + mask * KNURL_DEPTH * peak
        return rf

    ramp = 2 * step
    stations = [(s0, row(s0, 0, r0 - SLEEVE_CHAMFER)), (s0 + 0.004, row(s0, 0, r0))]
    for i, s in enumerate(ss):
        mask = min(1.0, i * step / ramp, (n - i) * step / ramp)
        stations.append((s, row(s, mask, r0 - KNURL_DEPTH * mask * 0.5)))
    stations += [(s1 - 0.004, row(s1, 0, r0)), (s1, row(s1, 0, r0 - SLEEVE_CHAMFER))]
    obj = revolve(name, stations, SEGMENTS, u)
    # flat-shade the diamonds, smooth the plain bands
    mid_lo, mid_hi = lo * u, hi * u
    obj.data.update()
    for poly in obj.data.polygons:
        z = poly.center.z
        poly.use_smooth = not (mid_lo <= z <= mid_hi)
    return obj


def loop(ctx, st, name):
    """Braided wrist loop: three-lobed strand section, twisted along an ellipse that passes through the eyelet."""
    u = ctx.unit
    butt_lo, _ = st.span(ctx, "Butt")
    eyelet_s = butt_lo - EYELET_R - 0.0  # eyelet centre, hanging from the cap's end face
    top = eyelet_s
    cs = top - LOOP_RS
    n = 56
    # the loop lies in the stick-local YZ plane (the plane of the wearer's swing): across = Y
    path = [mathutils.Vector((0, LOOP_RX * math.sin(2 * math.pi * i / n) * u, (cs + LOOP_RS * math.cos(2 * math.pi * i / n)) * u))
            for i in range(n)]
    prof = []
    m = 18
    for j in range(m):
        a = 2 * math.pi * j / m
        r = LOOP_TUBE * u * (1 + LOOP_ROUND * math.cos(LOOP_STRANDS * a))
        prof.append((r * math.cos(a), r * math.sin(a)))
    obj = geometry.sweep(name, prof, path, closed_path=True, twist=2 * math.pi * LOOP_TWIST_TURNS)
    return obj


def head(ctx, st):
    """The glowing head: a fluted cylinder with a softly domed top, from the collar's top to the Glow piece's far end and
    the GlowTop ball's far side. Flutes fade out toward the apex."""
    u = ctx.unit
    s0, s1 = st.span(ctx, "Glow")
    r = _piece(ctx, "Glow")[0]["size"][1] / 2
    top_r = _piece(ctx, "GlowTop")[0]["size"][1] / 2
    stations = []

    def flute(base, mask):
        return lambda th: base * (1 + 0 * th) - HEAD_FLUTE_DEPTH * mask * (0.5 - 0.5 * math.cos(HEAD_FLUTES * th))

    stations.append((s0, flute(r - HEAD_BASE_CHAMFER, 1.0)))
    stations.append((s0 + 0.004, flute(r, 1.0)))
    stations.append((s1 - 0.003, flute(r, 1.0)))
    # dome: a quarter circle from radius r at s1 to the apex top_r above it
    for k in range(HEAD_RINGS):
        a = (math.pi / 2) * k / HEAD_RINGS
        mask = max(0.0, math.cos(a)) ** 1.5
        stations.append((s1 + top_r * math.sin(a), flute(top_r * math.cos(a) + 1e-5, mask)))
    stations.append((s1 + top_r, lambda th: 1e-5))
    obj = revolve(HEAD, stations, HEAD_SEGMENTS, u)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def build(ctx):
    u = ctx.unit
    st = Stick(ctx)
    hs0, hs1 = st.span(ctx, "Handle")
    gs0, gs1 = st.span(ctx, "Grip")
    bs0, bs1 = st.span(ctx, "Butt")
    cs0, cs1 = st.span(ctx, "Collar")
    hr = _piece(ctx, "Handle")[0]["size"][1] / 2
    br = _piece(ctx, "Butt")[0]["size"][1] / 2
    cr = _piece(ctx, "Collar")[0]["size"][1] / 2
    mat_graphite = ctx.material(_piece(ctx, "Handle")[0]["finish"])
    mat_steel = ctx.material(_piece(ctx, "Grip")[0]["finish"])
    mat_head = ctx.material(_piece(ctx, "Glow")[0]["finish"])

    def tagged(obj, mat):
        obj.data.materials.clear()
        obj.data.materials.append(mat)
        return obj

    graphite = [tagged(lathe_u("H", handle_profile(bs1 - 0.01, gs0 + 0.04, hr), u, segments=HANDLE_SEGMENTS), mat_graphite),
                tagged(loop(ctx, st, "Loop"), mat_graphite)]
    steel = []
    for s, w in ACCENT_BANDS:
        steel.append(tagged(lathe_u("Band", [(0, s - w / 2), (hr + ACCENT_LIFT - 0.002, s - w / 2), (hr + ACCENT_LIFT, s - w / 2 + 0.002),
                                             (hr + ACCENT_LIFT, s + w / 2 - 0.002), (hr + ACCENT_LIFT - 0.002, s + w / 2), (0, s + w / 2)], u),
                            mat_steel))
    steel.append(tagged(sleeve(ctx, st, "Sleeve"), mat_steel))
    steel.append(tagged(lathe_u("Cap", [(0, bs0), (br - 0.012, bs0), (br - 0.004, bs0 + 0.003), (br, bs0 + 0.012), (br, bs1 - 0.01),
                                        (br - 0.004, bs1 - 0.003), (br - 0.012, bs1), (0, bs1)], u), mat_steel))
    ey = geometry.torus("Eyelet", EYELET_R * u, EYELET_TUBE * u, major_segments=32, minor_segments=10)
    ey.rotation_euler = (math.pi / 2, 0, 0)  # torus axis Z -> Y
    ey.location = (0, 0, (bs0 - EYELET_R + 0.004) * u)
    steel.append(tagged(ey, mat_steel))
    # collar: a short stepped ring under the head, flaring to the head's width at the top
    hr_head = _piece(ctx, "Glow")[0]["size"][1] / 2
    neck = cr - COLLAR_SHOULDER
    steel.append(tagged(lathe_u("Collar", [
        (0, cs0), (neck - 0.006, cs0), (neck, cs0 + 0.004), (neck, cs0 + 0.012), (cr - 0.004, cs0 + 0.014), (cr, cs0 + 0.017),
        (cr, cs1 - 0.012), (cr + 0.004, cs1 - 0.008), (hr_head * 0.9, cs1 - 0.004), (hr_head * 0.9, cs1), (0, cs1)],
        u, segments=FINE_SEGMENTS), mat_steel))

    handle_obj = geometry.join(HANDLE, graphite)
    steel_obj = geometry.join(STEEL, steel)  # joined with the knurl's flat-shaded faces kept
    head_obj = head(ctx, st)
    head_obj.data.materials.append(mat_head)
    for o in (handle_obj,):
        geometry.smooth(o, weighted=False)
    rs = materials.SURFACE[_piece(ctx, "Handle")[0]["resolved"]["material"]]
    ms = materials.SURFACE[_piece(ctx, "Grip")[0]["resolved"]["material"]]
    out = [ctx.tag(handle_obj, KIND_TEXTURED, uniform={MAP_ROUGHNESS: rs[0], MAP_METALNESS: rs[1]}),
           ctx.tag(steel_obj, KIND_TEXTURED, uniform={MAP_ROUGHNESS: ms[0], MAP_METALNESS: ms[1]}),
           ctx.tag(head_obj, KIND_GLOW, glow_finish=_piece(ctx, "Glow")[0]["finish"])]
    m = st.matrix()
    for o in out:
        o.data.transform(m)
        o.matrix_world = mathutils.Matrix.Identity(4)
    return out
