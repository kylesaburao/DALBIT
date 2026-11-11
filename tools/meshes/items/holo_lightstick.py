"""HOLO LIGHTSTICK (HAND slot, held in the left fist): a concert lightstick, black lacquer handle with fine ring
grooves and two steel accent bands, a diamond-knurled brushed-steel grip sleeve, a flared steel collar that seats a
clear crystal shell, a faceted cool-white lit gem inside it, two violet lit halo rings floating round the shell on
crystal pins, a steel butt cap with an eyelet and a braided lacquer wrist loop threaded through it.

Four meshes: LightstickBody (textured: lacquer + steel, colour/roughness/metalness baked because the two materials
differ), LightstickShell (textured crystal, uniform roughness), LightstickCore (glow, finish LitTip: the gem the game
pulses and shimmers) and LightstickHalo (glow, finish VisorEdge: the two rings, their own fx/finish pair).

Modelled in a stick-local frame (Blender: +Z along the stick, s item units from the fist's grip point, in studs at the
end) and placed with the dumped stick direction, so every s and radius comes from the dumped pieces."""
import math

import bmesh
import mathutils

from lib import geometry, materials
from lib.ctx import KIND_GLOW, KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

# Close-up views: (label, centre, framed width, azimuth, elevation), item units. Centres lie on the stick at the given s.
DETAILS = (
    ("head", (0.0, 0.18, -0.71), 0.45, 30, 20),
    ("grip sleeve", (0.0, 0.07, -0.41), 0.35, 25, 25),
    ("butt and loop", (0.0, -0.14, 0.17), 0.4, 35, 25),
)

BODY, SHELL, CORE, HALO = "LightstickBody", "LightstickShell", "LightstickCore", "LightstickHalo"
SEGMENTS = 48
HANDLE_SEGMENTS = 32
FINE_SEGMENTS = 48
# Design values in item units; why each is here.
GROOVE_COUNT, GROOVE_FIRST, GROOVE_STEP = 8, 0.04, 0.03  # fine rings on the lacquer handle, between butt and sleeve
GROOVE_DEPTH, GROOVE_HALF = 0.0045, 0.0045  # depth of a ring groove, half its width
ACCENT_BANDS = ((-0.055, 0.008), (0.275, 0.008))  # (s, width) of the steel accent rings on the handle
ACCENT_LIFT = 0.003  # accent ring radius above the handle's
KNURL_COUNT = 12  # diamonds round the sleeve
KNURL_DEPTH = 0.004  # height of a diamond's peak over the sleeve's base radius
KNURL_MARGIN = 0.012  # plain band at each end of the sleeve
SLEEVE_CHAMFER = 0.005
COLLAR_NECK_R = 0.06  # collar: neck radius, then a stepped shoulder up to the bezel that seats the shell
COLLAR_SHOULDER_R = 0.07
WALL = 0.012  # crystal shell wall
GEM_CLEARANCE = 0.015  # air between the gem's tip and the shell's inner dome
GEM_SIDES = 10  # facets round the lit gem
GEM_BASE_R = 0.07
GEM_RINGS = ((0.06, 0.082), (0.11, 0.085), (0.18, 0.07), (0.24, 0.05), (0.29, 0.028))  # (s above the head base, radius)
GEM_TIP = 0.32  # tip above the head base
HALO_BLOCKS = 10  # blocks per halo ring in the parts version (the Catalogue's ring helper, k = 10); rings follow in order
HALO_SEGMENTS = 40
HALO_TUBE = 0.011  # halo ring tube radius (the parts' halo bar is 0.02 square)
HALO_GAP = 0.009  # clearance between the shell and a halo ring
PIN_COUNT = 3  # crystal pins holding each halo ring to the shell
PIN_R = 0.007
LOOP_RX, LOOP_RS = 0.06, 0.045  # wrist loop: half width (across the stick) and half length (along it)
LOOP_STRANDS = 3
LOOP_TWIST_TURNS = 7
LOOP_ROUND = 0.2  # strand relief as a fraction of the tube radius
LOOP_TUBE = 0.0125
EYELET_R, EYELET_TUBE = 0.021, 0.0065
CAP_BEVEL = 0.008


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


def build(ctx):
    u = ctx.unit
    st = Stick(ctx)
    hs0, hs1 = st.span(ctx, "Handle")
    gs0, gs1 = st.span(ctx, "Grip")
    bs0, bs1 = st.span(ctx, "Butt")
    cs0, cs1 = st.span(ctx, "Collar")
    ls0, ls1 = st.span(ctx, "Glow")
    hr = _piece(ctx, "Handle")[0]["size"][1] / 2
    br = _piece(ctx, "Butt")[0]["size"][1] / 2
    shell_r = _piece(ctx, "Shell")[0]["size"][1] / 2
    mat_lacquer, mat_steel = ctx.material("Lacquer"), ctx.material("Stainless")
    head0 = ls0  # the head's base: the collar's top

    body = []

    def add(obj, mat):
        obj.data.materials.clear()
        obj.data.materials.append(mat_lacquer)
        obj.data.materials.append(mat_steel)
        for poly in obj.data.polygons:
            poly.material_index = 0 if mat is mat_lacquer else 1
        body.append(obj)
        return obj

    # handle (lacquer), from the butt cap to inside the sleeve
    handle = lathe_u("H", handle_profile(bs1 - 0.01, gs0 + 0.04, hr), u, segments=HANDLE_SEGMENTS)
    add(handle, mat_lacquer)
    # steel accent bands on the handle
    for s, w in ACCENT_BANDS:
        band = lathe_u("Band", [(0, s - w / 2), (hr + ACCENT_LIFT - 0.002, s - w / 2), (hr + ACCENT_LIFT, s - w / 2 + 0.002),
                                (hr + ACCENT_LIFT, s + w / 2 - 0.002), (hr + ACCENT_LIFT - 0.002, s + w / 2), (0, s + w / 2)], u)
        add(band, mat_steel)
    # knurled grip sleeve (steel)
    add(sleeve(ctx, st, "Sleeve"), mat_steel)
    # butt cap (steel): a flat, bevelled disc with a rounded end
    cap = lathe_u("Cap", [(0, bs0), (br - 0.012, bs0), (br - 0.004, bs0 + 0.003), (br, bs0 + 0.012), (br, bs1 - 0.01),
                          (br - 0.004, bs1 - 0.003), (br - 0.012, bs1), (0, bs1)], u)
    add(cap, mat_steel)
    # eyelet: a small steel ring (axis across the stick, Y) hanging from the cap's end, the loop passes through it
    ey = geometry.torus("Eyelet", EYELET_R * u, EYELET_TUBE * u, major_segments=32, minor_segments=10)
    ey.rotation_euler = (math.pi / 2, 0, 0)  # torus axis Z -> Y
    ey.location = (0, 0, (bs0 - EYELET_R + 0.004) * u)
    add(ey, mat_steel)
    # braided wrist loop (lacquer)
    add(loop(ctx, st, "Loop"), mat_lacquer)
    # collar: neck, stepped shoulder and a flared bezel the shell sits on (steel)
    bez = shell_r
    collar = lathe_u("Collar", [
        (0, cs0), (COLLAR_NECK_R - 0.006, cs0), (COLLAR_NECK_R, cs0 + 0.004), (COLLAR_NECK_R, cs0 + 0.015),
        (COLLAR_SHOULDER_R - 0.004, cs0 + 0.017), (COLLAR_SHOULDER_R, cs0 + 0.02), (COLLAR_SHOULDER_R, cs0 + 0.026),
        (bez * 0.8, cs0 + 0.032), (bez - 0.004, cs1 - 0.004), (bez - 0.012 * 0.5, cs1), (0, cs1)], u, segments=FINE_SEGMENTS)
    add(collar, mat_steel)
    # fine bright groove line round the bezel base would add little; the collar stays crisp

    body_obj = geometry.join(BODY, body)
    # shading: lathes smooth; the knurl keeps its flat faces (flag set above survives join)
    ctx.tag(body_obj, KIND_TEXTURED, maps=(MAP_COLOR, MAP_ROUGHNESS, MAP_METALNESS))

    # ---- shell: hollow crystal dome on the bezel, plus pins to the halo rings
    wall_top = ls1 - 0.02
    ro, ri = shell_r, shell_r - WALL
    tip_o = head0 + GEM_TIP + GEM_CLEARANCE + WALL
    dome = []
    steps = 10
    h_dome = tip_o - wall_top
    for i in range(1, steps + 1):
        a = (math.pi / 2) * i / steps
        dome.append((ro * math.cos(a), wall_top + h_dome * math.sin(a)))
    dome_in = []
    h_in = h_dome - WALL
    for i in range(steps, 0, -1):
        a = (math.pi / 2) * i / steps
        dome_in.append((ri * math.cos(a), wall_top + h_in * math.sin(a)))
    prof = [(ro, head0 + 0.0)] + [(ro, wall_top)] + dome + dome_in[1:] + [(ri, wall_top), (ri, head0)]
    # dome ends on the axis at its apex; the profile's two apex points merge
    prof = [p if p[0] > 1e-6 else (0.0, p[1]) for p in prof]
    shell = geometry.lathe(SHELL + "Body", [(r * u, s * u) for r, s in prof], segments=FINE_SEGMENTS, closed=True)
    shell.data.materials.append(ctx.material("Crystal"))
    return _finish(ctx, st, body_obj, shell, head0, ro, ri, tip_o)


def halo_positions(ctx, st):
    """s of each halo ring (its blocks' centre along the stick). The parts rings are tilted 40 degrees off square to the
    stick; the mesh rings sit square to it."""
    halos = _piece(ctx, "Halo")
    out = []
    for i in range(0, len(halos), HALO_BLOCKS):
        chunk = halos[i:i + HALO_BLOCKS]
        pos = [sum(p["cf"]["pos"][k] for p in chunk) / len(chunk) for k in range(3)]  # the ring's centre
        out.append(pos[2] * st.dir.z + (pos[1] - st.origin_y) * st.dir.y)
    return out


def _finish(ctx, st, body_obj, shell, head0, ro, ri, tip_o):
    u = ctx.unit
    rings_s = halo_positions(ctx, st)
    halo_r = ro + HALO_GAP + HALO_TUBE
    # pins in the shell mesh
    pins = [shell]
    for s in rings_s:
        for j in range(PIN_COUNT):
            a = 2 * math.pi * (j + 0.5) / PIN_COUNT
            pin = geometry.cylinder("Pin", PIN_R * u, (halo_r + HALO_TUBE * 0.5 - (ro - 0.012)) * u, segments=10, axis="X")
            pin.location = ((ro - 0.012 + (halo_r + HALO_TUBE * 0.5 - (ro - 0.012)) / 2) * u, 0, 0)
            geometry.apply_modifiers(pin)
            geometry.bake_transform(pin)
            pin.rotation_euler = (0, 0, a)
            pin.location = (0, 0, s * u)
            geometry.bake_transform(pin)
            pin.data.materials.append(ctx.material("Crystal"))
            pins.append(pin)
    shell_obj = geometry.join(SHELL, pins)
    _glassy(ctx.material("Crystal"))
    geometry.smooth(shell_obj, weighted=False)
    rough = ctx.material("Crystal").node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value
    ctx.tag(shell_obj, KIND_TEXTURED, uniform={MAP_METALNESS: 0.0, MAP_ROUGHNESS: rough})

    # ---- core: the faceted lit gem (flat shaded), antiprism rings
    bm = bmesh.new()
    rings = [(head0, GEM_BASE_R)] + [(head0 + s, r) for s, r in GEM_RINGS]
    vs = []
    for i, (s, r) in enumerate(rings):
        off = (i % 2) * math.pi / GEM_SIDES
        vs.append([bm.verts.new((r * math.cos(2 * math.pi * j / GEM_SIDES + off) * u,
                                 r * math.sin(2 * math.pi * j / GEM_SIDES + off) * u, s * u)) for j in range(GEM_SIDES)])
    for a, b in zip(vs, vs[1:]):
        # a is ring i, b ring i+1 with half-step offset: triangles between them
        for j in range(GEM_SIDES):
            k = (j + 1) % GEM_SIDES
            if vs.index(a) % 2 == 0:
                bm.faces.new((a[j], a[k], b[j]))
                bm.faces.new((a[k], b[k], b[j]))
            else:
                bm.faces.new((a[j], b[k], b[j]))
                bm.faces.new((a[j], a[k], b[k]))
    tip = bm.verts.new((0, 0, (head0 + GEM_TIP) * u))
    for j in range(GEM_SIDES):
        k = (j + 1) % GEM_SIDES
        if (len(vs) - 1) % 2 == 0:
            bm.faces.new((vs[-1][j], vs[-1][k], tip))
        else:
            bm.faces.new((vs[-1][j], vs[-1][k], tip))
    bm.faces.new(vs[0][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    core = _object(CORE, bm)
    core.data.materials.append(ctx.material("LitTip"))
    for poly in core.data.polygons:
        poly.use_smooth = False
    ctx.tag(core, KIND_GLOW, glow_finish="LitTip")

    # ---- halo rings: glow
    halos = []
    for s in rings_s:
        ring = geometry.torus("HaloRing", halo_r * u, HALO_TUBE * u, major_segments=HALO_SEGMENTS, minor_segments=6)
        ring.location = (0, 0, s * u)
        halos.append(ring)
    halo = geometry.join(HALO, halos)
    halo.data.materials.append(ctx.material("VisorEdge"))
    geometry.smooth(halo, weighted=False)
    ctx.tag(halo, KIND_GLOW, glow_finish="VisorEdge")

    out = [body_obj, shell_obj, core, halo]
    m = st.matrix()
    for o in out:
        o.data.transform(m)
        o.matrix_world = mathutils.Matrix.Identity(4)
    return out


def _glassy(mat):
    b = materials.principled(mat)
    b.inputs["Roughness"].default_value = materials.SURFACE["Glass"][0]
    b.inputs["Specular IOR Level"].default_value = 1.0
    mat.surface_render_method = "BLENDED"
    mat.use_backface_culling = True
