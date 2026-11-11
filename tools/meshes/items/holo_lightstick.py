"""HOLO LIGHTSTICK (HAND slot, held in the left fist): a concert lightstick, black lacquer handle with fine ring
grooves and two steel accent bands, a diamond-knurled brushed-steel grip sleeve, a flared steel collar that seats a
clear crystal shell, a faceted cool-white lit gem inside it, two violet lit halo rings floating round the shell on
crystal pins, a steel butt cap with an eyelet and a braided lacquer wrist loop threaded through it.

Four meshes: LightstickBody (textured: lacquer + steel; colour, roughness and metalness baked because the two materials
differ: a deep uneven lacquer coat polished where handled and darker in its grooves, steel brushed along the stick with
a soft patina, knurl peaks and edges rubbed bright and smooth), LightstickShell (textured crystal, uniform roughness),
LightstickCore (glow, finish LitTip: the gem the game pulses and shimmers) and LightstickHalo (glow, finish VisorEdge:
the two rings, their own fx/finish pair).

The shared lightstick body comes from items/_hand_kit.py, built stick-local from the dumped pieces and placed with the
dumped stick direction, so the handle sits in the fist where the parts' does."""
import math

import bmesh
import mathutils

from items import _hand_kit as kit
from lib import geometry, materials
from lib.ctx import KIND_GLOW, KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

# Close-up views: (label, centre, framed width, azimuth, elevation), item units. Centres lie on the stick at the given s.
DETAILS = (
    ("head", (0.0, 0.18, -0.71), 0.4, 30, 20),
    ("grip sleeve", (0.0, 0.07, -0.41), 0.3, 25, 25),
    ("butt and loop", (0.0, -0.14, 0.15), 0.3, 35, 25),
    ("collar and pins", (0.0, 0.13, -0.6), 0.25, 60, 15),
)

BODY, SHELL, CORE, HALO = "LightstickBody", "LightstickShell", "LightstickCore", "LightstickHalo"
FINE_SEGMENTS = 48
COLLAR_NECK_R = 0.06  # collar: neck radius, then a stepped shoulder up to the bezel that seats the shell
COLLAR_SHOULDER_R = 0.07
WALL = 0.012  # crystal shell wall
DOME_STEPS = 10
GEM_CLEARANCE = 0.015  # air between the gem's tip and the shell's inner dome
GEM_SIDES = 10  # facets round the lit gem
GEM_BASE_R = 0.07
GEM_RINGS = ((0.06, 0.082), (0.11, 0.085), (0.18, 0.07), (0.24, 0.05), (0.29, 0.028))  # (s above the head base, radius)
GEM_TIP = 0.32  # tip above the head base
HALO_BLOCKS = 10  # blocks per halo ring in the parts version (the Catalogue's ring helper, k = 10); rings follow in order
HALO_SEGMENTS = 40
HALO_TUBE = 0.009  # halo ring tube radius: its outer edge stays inside the parts rings' reach
HALO_GAP = 0.006  # clearance between the shell and a halo ring
PIN_COUNT = 3  # crystal pins holding each halo ring to the shell
PIN_R = 0.007
PIN_ROOT = 0.012  # how far a pin's root sinks into the shell wall


def _collar(ctx, st, mat, bezel_r):
    """Neck, stepped shoulder and a flared bezel the shell sits on; the shoulder's rim rubbed, the step recessed."""
    u = ctx.unit
    cs0, cs1 = st.span(ctx, "Collar")
    obj = kit.lathe_u("Collar", [
        (0, cs0), (COLLAR_NECK_R - 0.006, cs0), (COLLAR_NECK_R, cs0 + 0.004), (COLLAR_NECK_R, cs0 + 0.015),
        (COLLAR_SHOULDER_R - 0.004, cs0 + 0.017), (COLLAR_SHOULDER_R, cs0 + 0.02), (COLLAR_SHOULDER_R, cs0 + 0.026),
        (bezel_r * 0.8, cs0 + 0.032), (bezel_r - 0.004, cs1 - 0.004), (bezel_r - 0.006, cs1), (0, cs1)], u, FINE_SEGMENTS)
    obj.data.materials.append(mat)

    def m(c):
        r = math.hypot(c.x, c.y) / u
        if abs(c.z / u - (cs0 + 0.016)) < 0.002 and r < COLLAR_SHOULDER_R - 0.002:
            return -0.9
        return 0.7 if r > bezel_r - 0.005 or abs(r - COLLAR_SHOULDER_R) < 0.001 else 0.0
    kit.write_attrs(obj, mask=m)
    return obj


def _shell(ctx, head0, top, ro, tip_o):
    """The hollow crystal dome on the bezel."""
    u = ctx.unit
    ri = ro - WALL
    wall_top = top - 0.02
    h_dome = tip_o - wall_top
    dome = [(ro * math.cos(a), wall_top + h_dome * math.sin(a))
            for a in ((math.pi / 2) * i / DOME_STEPS for i in range(1, DOME_STEPS + 1))]
    dome_in = [(ri * math.cos(a), wall_top + (h_dome - WALL) * math.sin(a))
               for a in ((math.pi / 2) * i / DOME_STEPS for i in range(DOME_STEPS, 0, -1))]
    prof = [(ro, head0), (ro, wall_top)] + dome + dome_in[1:] + [(ri, wall_top), (ri, head0)]
    prof = [p if p[0] > 1e-6 else (0.0, p[1]) for p in prof]
    return geometry.lathe(SHELL + "Body", [(r * u, s * u) for r, s in prof], segments=FINE_SEGMENTS, closed=True)


def _pins(ctx, rings_s, ro, halo_r, mat):
    """Crystal pins from inside the shell wall out to each halo ring's centre line."""
    u = ctx.unit
    r0, r1 = ro - PIN_ROOT, halo_r
    out = []
    for s in rings_s:
        for j in range(PIN_COUNT):
            a = 2 * math.pi * (j + 0.5) / PIN_COUNT
            pin = geometry.cylinder("Pin", PIN_R * u, (r1 - r0) * u, segments=10, axis="X")
            m = (mathutils.Matrix.Translation((0, 0, s * u)) @ mathutils.Matrix.Rotation(a, 4, "Z")
                 @ mathutils.Matrix.Translation(((r0 + r1) / 2 * u, 0, 0)))
            kit.transform(pin, m)
            pin.data.materials.append(mat)
            out.append(pin)
    return out


def halo_positions(ctx, st):
    """s of each halo ring (its blocks' centre along the stick). The parts rings are tilted off square to the stick;
    the mesh rings sit square to it."""
    halos = kit._piece(ctx, "Halo")
    out = []
    for i in range(0, len(halos), HALO_BLOCKS):
        chunk = halos[i:i + HALO_BLOCKS]
        out.append(st.s_of([sum(p["cf"]["pos"][k] for p in chunk) / len(chunk) for k in range(3)]))
    return out


def _gem(ctx, head0):
    """The faceted lit gem (flat shaded): antiprism rings closing to a tip."""
    u = ctx.unit
    bm = bmesh.new()
    rings = [(head0, GEM_BASE_R)] + [(head0 + s, r) for s, r in GEM_RINGS]
    vs = []
    for i, (s, r) in enumerate(rings):
        off = (i % 2) * math.pi / GEM_SIDES
        vs.append([bm.verts.new((r * math.cos(2 * math.pi * j / GEM_SIDES + off) * u,
                                 r * math.sin(2 * math.pi * j / GEM_SIDES + off) * u, s * u)) for j in range(GEM_SIDES)])
    for i, (a, b) in enumerate(zip(vs, vs[1:])):
        for j in range(GEM_SIDES):
            k = (j + 1) % GEM_SIDES
            if i % 2 == 0:
                bm.faces.new((a[j], a[k], b[j]))
                bm.faces.new((a[k], b[k], b[j]))
            else:
                bm.faces.new((a[j], b[k], b[j]))
                bm.faces.new((a[j], a[k], b[k]))
    tip = bm.verts.new((0, 0, (head0 + GEM_TIP) * u))
    for j in range(GEM_SIDES):
        bm.faces.new((vs[-1][j], vs[-1][(j + 1) % GEM_SIDES], tip))
    bm.faces.new(vs[0][::-1])
    core = kit.obj_from_bm(CORE, bm, [ctx.material("LitTip")])
    for poly in core.data.polygons:
        poly.use_smooth = False
    return core


def _glassy(mat):
    b = materials.principled(mat)
    b.inputs["Roughness"].default_value = materials.SURFACE["Glass"][0]
    b.inputs["Specular IOR Level"].default_value = 1.0
    mat.surface_render_method = "BLENDED"
    mat.use_backface_culling = True


def build(ctx):
    u = ctx.unit
    st = kit.Stick(ctx)
    ls0, ls1 = st.span(ctx, "Glow")
    shell_r = st.radius(ctx, "Shell")
    mat_lacquer, mat_steel, mat_crystal = ctx.material("Lacquer"), ctx.material("Stainless"), ctx.material("Crystal")
    kit.lacquer(mat_lacquer)
    kit.metal(mat_steel)

    parts = [kit.stick_handle(ctx, st, mat_lacquer), kit.stick_loop(ctx, st, mat_lacquer),
             *kit.stick_bands(ctx, st, mat_steel), kit.stick_sleeve(ctx, st, mat_steel), kit.stick_cap(ctx, st, mat_steel),
             kit.stick_eyelet(ctx, st, mat_steel), _collar(ctx, st, mat_steel, shell_r)]
    # one material list for the joined body: lacquer first, steel second
    for o in parts:
        is_steel = o.data.materials[0] is mat_steel
        o.data.materials.clear()
        o.data.materials.append(mat_lacquer)
        o.data.materials.append(mat_steel)
        for poly in o.data.polygons:
            poly.material_index = 1 if is_steel else 0
    body = kit.finish_mesh(BODY, parts, weighted=False)
    ctx.tag(body, KIND_TEXTURED, maps=(MAP_COLOR, MAP_ROUGHNESS, MAP_METALNESS))

    head0 = ls0  # the head's base: the collar's top
    tip_o = head0 + GEM_TIP + GEM_CLEARANCE + WALL
    rings_s = halo_positions(ctx, st)
    halo_r = shell_r + HALO_GAP + HALO_TUBE
    shell = _shell(ctx, head0, ls1, shell_r, tip_o)
    shell.data.materials.append(mat_crystal)
    shell = geometry.join(SHELL, [shell, *_pins(ctx, rings_s, shell_r, halo_r, mat_crystal)])
    _glassy(mat_crystal)
    geometry.smooth(shell, weighted=False)
    rough = materials.principled(mat_crystal).inputs["Roughness"].default_value
    ctx.tag(shell, KIND_TEXTURED, uniform={MAP_METALNESS: 0.0, MAP_ROUGHNESS: rough})

    core = ctx.tag(_gem(ctx, head0), KIND_GLOW, glow_finish="LitTip")

    rings = []
    for s in rings_s:
        ring = geometry.torus("HaloRing", halo_r * u, HALO_TUBE * u, major_segments=HALO_SEGMENTS, minor_segments=6)
        kit.transform(ring, mathutils.Matrix.Translation((0, 0, s * u)))
        rings.append(ring)
    halo = geometry.join(HALO, rings)
    halo.data.materials.append(ctx.material("VisorEdge"))
    geometry.smooth(halo, weighted=False)
    ctx.tag(halo, KIND_GLOW, glow_finish="VisorEdge")
    return st.place([body, shell, core, halo])
