"""2100 SHIELD SHADES (FACE slot): a single wraparound shield visor of dark mirrored glass with soft rounded edges and a
shallow nose cut, a brushed stainless brow bar over it with rounded ends, a stainless pivot cap with a turned ring and
a centre boss at each end, two flat dark temple arms that taper toward a rounded, thickened ear sock with a slight ear
bend, and two soft nose pads behind the nose cut. Three
textured meshes, metalness uniform:
  ShieldVisor  the dark mirror; colour map deepening toward the top like a gradient mirror coat; uniform roughness.
  ShieldBrow   stainless brow bar and pivot caps; colour map with a brushed grain (streaks along the bar in value);
               uniform roughness.
  ShieldArms   the Hood finish (the temples with a thicker ear sock, and two nose pads on short stems behind the visor);
               colour map with a soft mottle; uniform roughness.

Modelled in item units (the face's frame: x right, y up, front at -Z), converted to Blender studs at the end. The visor
and the brow follow one smooth curve through the dumped blocks' centres (plan view, x and z)."""
import math

import bmesh
import bpy
import mathutils

from lib import frames, geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

from . import _face_kit as K

DETAILS = (
    ("front", (0.0, 0.07, -0.06), 0.9, 0, 5),
    ("nose cut and brow", (0.0, 0.05, -0.06), 0.3, 30, 20),
    ("pivot and temple", (0.5, 0.1, 0.2), 0.35, -55, 20),
    ("temple tip", (0.52, 0.1, 0.5), 0.25, -60, 25),
    ("nose pads, behind", (0.0, 0.0, -0.03), 0.22, 160, 20),
)

VISOR_NAME, BROW_NAME, ARMS_NAME = "ShieldVisor", "ShieldBrow", "ShieldArms"
CHAIKIN_PASSES = 2
PATH_SPLIT = 2  # each smoothed segment is split into this many
CORNER = 0.4  # rounded-rectangle corner as a fraction of the thinner side
PER_CORNER = 3
NOSE_CUT = 0.055  # how far the visor's lower edge lifts at the middle (item units)
NOSE_HALF_WIDTH = 0.085  # half the width of the nose cut
BROW_END_STEPS = 4  # rings that round off the brow's ends
BROW_END_REACH = 0.8  # the rounding's length as a fraction of the bar's half thickness
ARM_TAPER = 0.72  # the arm's height at its tip over its height at the shield
ARM_EAR_START = 0.55  # fraction of the arm's length where the ear bend begins
ARM_EAR_DROP = 0.035  # how far the tip bends down
ARM_TIP_STEPS = 5
ARM_SAMPLES = 24
CAP_R = 0.03  # pivot cap radius (item units)
CAP_T = 0.012  # its thickness
CAP_BEVEL = 0.003
ARM_SOCK, ARM_SOCK_FROM = 0.3, 0.72  # the ear sock: extra height at the tip, and where along the arm it starts
PAD_X = 0.045  # the nose pads: distance from the middle (item units)
PAD_SIZE = (0.012, 0.018, 0.006)  # a pad's half width, half height and half thickness
PAD_INWARD, PAD_BACK = 0.004, 0.016  # how far a pad sits toward the nose and behind the visor's inner face
PAD_TOE_DEG = 25  # pads turn to face the nose
PAD_STEM_R = 0.0035
CAP_RING = (0.42, 0.55, 0.35)  # the cap's turned ring: inner and outer radius (fractions of CAP_R), depth (of CAP_T)
VISOR_GRADIENT = (1.5, 0.7)  # the mirror's value at the visor's bottom and top
BRUSH = (80.0, 25.0, 0.12)  # brushed steel: noise per stud across the grain, stretch along it, value spread
HOOD_MOTTLE = (12.0, 0.12)  # noise per stud, value variation


def to_b(ctx, p):
    return frames.to_blender(tuple(c * ctx.unit for c in p))


def chaikin_open(pts, passes):
    """Corner cutting on an open polyline of (x, z); the end points stay."""
    for _ in range(passes):
        out = [pts[0]]
        for a, b in zip(pts, pts[1:]):
            out.append((0.75 * a[0] + 0.25 * b[0], 0.75 * a[1] + 0.25 * b[1]))
            out.append((0.25 * a[0] + 0.75 * b[0], 0.25 * a[1] + 0.75 * b[1]))
        out.append(pts[-1])
        pts = out
    return pts


def rounded_rect(w, h, corner=CORNER, per_corner=PER_CORNER):
    """A rounded-rectangle profile (a across, b up) of width w, height h, counter-clockwise."""
    r = min(w, h) * corner
    pts = []
    for cx, cy, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for k in range(per_corner + 1):
            ang = math.radians(a0 + 90 * k / per_corner)
            pts.append((cx * (w / 2 - r) + r * math.cos(ang), cy * (h / 2 - r) + r * math.sin(ang)))
    return pts


def horizontal_normal(t):
    """The unit horizontal vector (item x, z) at right angles to a path direction t, pointing to the front (-z) when
    the path runs to +x."""
    n = mathutils.Vector((t.z, 0.0, -t.x))
    return n.normalized() if n.length > 1e-9 else mathutils.Vector((0, 0, -1))


def tangents(pts):
    n = len(pts)
    return [(pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized() for i in range(n)]


def object_from_rings(ctx, name, rings, caps=True):
    """A closed mesh from rings of item-unit points: quads between consecutive rings, flat caps at both ends."""
    bm = bmesh.new()
    vr = [[bm.verts.new(to_b(ctx, tuple(p))) for p in ring] for ring in rings]
    m = len(vr[0])
    for r0, r1 in zip(vr, vr[1:]):
        for j in range(m):
            bm.faces.new((r0[j], r0[(j + 1) % m], r1[(j + 1) % m], r1[j]))
    if caps:
        bm.faces.new(vr[0][::-1])
        bm.faces.new(vr[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-9)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def block_chain(blocks):
    """The plan-view (x, z) path along a chain of dumped blocks: their centres, in x order, with each end extended
    half a block along its own direction (the block's local X is its first rotation column)."""
    blocks = sorted(blocks, key=lambda p: p["cf"]["pos"][0])
    pts = [(p["cf"]["pos"][0], p["cf"]["pos"][2]) for p in blocks]
    first, last = blocks[0], blocks[-1]
    d0 = mathutils.Vector((first["cf"]["rot"][0][0], first["cf"]["rot"][2][0])).normalized()
    d1 = mathutils.Vector((last["cf"]["rot"][0][0], last["cf"]["rot"][2][0])).normalized()
    # the end blocks run outward: point each direction away from the middle
    if d0.x > 0:
        d0 = -d0
    if d1.x < 0:
        d1 = -d1
    half0, half1 = first["size"][0] / 2, last["size"][0] / 2
    pts = [(pts[0][0] + d0.x * half0, pts[0][1] + d0.y * half0)] + pts + \
          [(pts[-1][0] + d1.x * half1, pts[-1][1] + d1.y * half1)]
    pts = chaikin_open(pts, CHAIKIN_PASSES)
    out = [pts[0]]
    for a, b in zip(pts, pts[1:]):  # more stations, so the nose cut's curve is round
        out += [(a[0] + (b[0] - a[0]) * k / PATH_SPLIT, a[1] + (b[1] - a[1]) * k / PATH_SPLIT) for k in range(1, PATH_SPLIT + 1)]
    return out


def visor(ctx, blocks):
    p0 = blocks[0]
    thick, height = p0["size"][1], p0["size"][2]
    y_mid = p0["cf"]["pos"][1]
    bottom, top = y_mid - height / 2, y_mid + height / 2
    chain = block_chain(blocks)
    pts = [mathutils.Vector((x, 0.0, z)) for x, z in chain]
    ts = tangents(pts)
    prof = rounded_rect(thick, height)
    rings = []
    for p, t in zip(pts, ts):
        n = horizontal_normal(t)
        x = abs(p.x)
        # a smooth cosine notch lifts the lower edge over the nose
        notch = NOSE_CUT * 0.5 * (1 + math.cos(math.pi * min(x / NOSE_HALF_WIDTH, 1.0))) if x < NOSE_HALF_WIDTH else 0.0
        lo = bottom + notch
        ring = []
        for a, b in prof:
            s = (b + height / 2) / height
            ring.append((p.x + n.x * a, lo + s * (top - lo), p.z + n.z * a))
        rings.append(ring)
    return object_from_rings(ctx, VISOR_NAME, rings)


def brow(ctx, blocks):
    p0 = blocks[0]
    w, h = p0["size"][1], p0["size"][2]
    y = p0["cf"]["pos"][1]
    chain = block_chain(blocks)
    pts = [mathutils.Vector((x, y, z)) for x, z in chain]
    ts = tangents(pts)
    prof = rounded_rect(w, h)

    def ring_at(p, n, k=1.0, shift=0.0, t=None):
        base = p + (t * shift if t is not None else mathutils.Vector())
        return [(base.x + n.x * a * k, base.y + b * k, base.z + n.z * a * k) for a, b in prof]

    rings = []
    reach = min(w, h) / 2 * BROW_END_REACH
    start = []
    for s in range(BROW_END_STEPS, 0, -1):
        ang = math.pi / 2 * s / BROW_END_STEPS
        start.append(ring_at(pts[0], horizontal_normal(ts[0]), math.cos(ang), -reach * math.sin(ang), ts[0]))
    end = []
    for s in range(1, BROW_END_STEPS + 1):
        ang = math.pi / 2 * s / BROW_END_STEPS
        end.append(ring_at(pts[-1], horizontal_normal(ts[-1]), math.cos(ang), reach * math.sin(ang), ts[-1]))
    mid = [ring_at(p, horizontal_normal(t)) for p, t in zip(pts, ts)]
    return object_from_rings(ctx, BROW_NAME + "Bar", start + mid + end)


def arm(ctx, piece, shield_end):
    """A flat temple: from the shield's end back along the dumped temple's direction, tapering to a rounded tip with a
    slight ear bend. `piece` is the dumped Temple block: length size[0], thickness size[1] (across x), height size[2]."""
    length, thick, height = piece["size"]
    r = piece["cf"]["rot"]
    axis = mathutils.Vector((r[0][0], r[1][0], r[2][0]))
    if axis.z < 0:
        axis = -axis
    centre = mathutils.Vector(piece["cf"]["pos"])
    start = centre - axis * length / 2
    n = ARM_SAMPLES
    pts = []
    for k in range(n + 1):
        f = k / n
        p = start + axis * length * f
        if f > ARM_EAR_START:
            g = (f - ARM_EAR_START) / (1 - ARM_EAR_START)
            p = p - mathutils.Vector((0, ARM_EAR_DROP * g * g, 0))
        pts.append(p)
    ts = tangents(pts)
    rings = []
    for f_i, (p, t) in enumerate(zip(pts, ts)):
        f = f_i / n
        k = (1 - (1 - ARM_TAPER) * f) * _sock(f)
        side = mathutils.Vector((t.z, 0, -t.x))  # horizontal, across the arm
        side = side.normalized() if side.length > 1e-9 else mathutils.Vector((1, 0, 0))
        prof = rounded_rect(thick, height * k)
        rings.append([(p.x + side.x * a, p.y + b, p.z + side.z * a) for a, b in prof])
    # round off the tip
    t = ts[-1]
    side = mathutils.Vector((t.z, 0, -t.x)).normalized()
    reach = min(thick, height * ARM_TAPER * _sock(1.0)) / 2
    prof = rounded_rect(thick, height * ARM_TAPER * _sock(1.0))
    for s in range(1, ARM_TIP_STEPS + 1):
        ang = math.pi / 2 * s / ARM_TIP_STEPS
        c = math.cos(ang)
        base = pts[-1] + t * reach * math.sin(ang)
        rings.append([(base.x + side.x * a * c, base.y + b * c, base.z + side.z * a * c) for a, b in prof])
    return object_from_rings(ctx, "Arm", rings)


def _sock(f):
    """The ear sock: the arm's height grows by up to ARM_SOCK over its last part (f is the fraction along the arm)."""
    t = min(max((f - ARM_SOCK_FROM) / (1 - ARM_SOCK_FROM), 0.0), 1.0)
    return 1 + ARM_SOCK * t * t * (3 - 2 * t)


def nose_pads(ctx, shield):
    """Two soft pads behind the visor at the nose cut, each on a short stem from the visor's inner face."""
    u = ctx.unit
    p0 = shield[0]
    thick, height = p0["size"][1], p0["size"][2]
    bottom = p0["cf"]["pos"][1] - height / 2
    chain = block_chain(shield)
    out = []
    for sx in (-1, 1):
        x = sx * PAD_X
        a, b = min(zip(chain, chain[1:]), key=lambda ab: abs((ab[0][0] + ab[1][0]) / 2 - x))
        z = a[1] + (b[1] - a[1]) * ((x - a[0]) / (b[0] - a[0]) if b[0] != a[0] else 0.0)
        notch = NOSE_CUT * 0.5 * (1 + math.cos(math.pi * min(abs(x) / NOSE_HALF_WIDTH, 1.0)))
        root = mathutils.Vector((x, bottom + notch + PAD_SIZE[1], z + thick / 2))
        pad_c = root + mathutils.Vector((-sx * PAD_INWARD, -PAD_SIZE[1] * 0.4, PAD_BACK))
        pad = geometry.sphere("Pad", 1.0, segments=20)
        pad.data.transform(mathutils.Matrix.Diagonal((PAD_SIZE[0] * u, PAD_SIZE[2] * u, PAD_SIZE[1] * u, 1.0)))
        pad.data.transform(mathutils.Matrix.Rotation(math.radians(sx * PAD_TOE_DEG), 4, "Z"))
        pad.data.transform(mathutils.Matrix.Translation(to_b(ctx, tuple(pad_c))))
        stem = geometry.sweep("PadStem", geometry.circle_profile(PAD_STEM_R * u, 8),
                              [to_b(ctx, tuple(root.lerp(pad_c, k / 4))) for k in range(5)])
        out += [pad, stem]
    return out


def pivot_cap(ctx, end_xz, y, outward):
    """A stainless cap on the shield's outer face at its end, its face turned along the outward normal (horizontal): a
    disc with a rounded edge, a turned ring cut into its face and a domed boss in the middle."""
    u = ctx.unit
    r, t = CAP_R * u, CAP_T * u
    ri, ro, dep = CAP_RING[0] * r, CAP_RING[1] * r, CAP_RING[2] * t
    b = CAP_BEVEL * u
    prof = [(0.0, t / 2 + b), (ri * 0.6, t / 2 + b * 0.8), (ri, t / 2), (ri, t / 2 - dep), (ro, t / 2 - dep), (ro, t / 2),
            (r - b, t / 2), (r - b * 0.3, t / 2 - b * 0.4), (r, t / 2 - b), (r, -t / 2), (0.0, -t / 2)]
    obj = geometry.lathe("Cap", prof, segments=36, closed=True)
    # a cylinder's axis is Blender Z; turn it to the horizontal outward normal (item x, z -> Blender x, -z)
    nb = mathutils.Vector((outward.x, -outward.z, 0.0)).normalized()
    obj.data.transform(mathutils.Vector((0, 0, 1)).rotation_difference(nb).to_matrix().to_4x4())
    obj.data.transform(mathutils.Matrix.Translation(to_b(ctx, (end_xz[0], y, end_xz[1]))))
    return obj


def build(ctx):
    pieces = {}
    for p in ctx.worn_pieces():
        pieces.setdefault(p["name"], []).append(p)
    shield, brows, temples = pieces["Shield"], pieces["Brow"], pieces["Temple"]
    u = ctx.unit
    mat_glass = K.finish_material(ctx, shield[0]["finish"], "Shield")
    mat_steel = K.finish_material(ctx, brows[0]["finish"], "Shield")
    mat_hood = K.finish_material(ctx, temples[0]["finish"], "Shield")
    y0 = shield[0]["cf"]["pos"][1]
    half = shield[0]["size"][2] / 2
    K.gradient_value(mat_glass, "Z", (y0 - half) * u, (y0 + half) * u, *VISOR_GRADIENT)
    across, stretch, v_spread = BRUSH
    grain = (across / stretch, across, across)  # long along Blender X, the bar's run
    K.tone_variation(mat_steel, grain, v_spread, detail=2.0)
    K.tone_variation(mat_hood, (HOOD_MOTTLE[0],) * 3, HOOD_MOTTLE[1])

    v = visor(ctx, shield)
    v.data.materials.append(mat_glass)
    geometry.smooth(v, weighted=False)

    bar = brow(ctx, brows)
    bar.data.materials.append(mat_steel)
    parts = [bar]
    chain = block_chain(shield)
    for end_i, end_pt, prev_pt in ((0, chain[0], chain[1]), (1, chain[-1], chain[-2])):
        d = mathutils.Vector((end_pt[0] - prev_pt[0], 0.0, end_pt[1] - prev_pt[1]))
        out = horizontal_normal(d if end_i else -d)  # the outer (front-and-out) face normal at this end
        if out.x * (1 if end_i else -1) < 0:
            out = -out
        # the cap sits on the outer face a little inside the end, at the visor's mid height
        inset = mathutils.Vector((end_pt[0] - d.normalized().x * CAP_R * 1.3, end_pt[1] - d.normalized().z * CAP_R * 1.3))
        cap = pivot_cap(ctx, (inset.x + out.x * (shield[0]["size"][1] / 2 + CAP_T / 2 * 0.9),
                              inset.y + out.z * (shield[0]["size"][1] / 2 + CAP_T / 2 * 0.9)),
                        shield[0]["cf"]["pos"][1], out)
        cap.data.materials.append(mat_steel)
        parts.append(cap)
    frame = geometry.join(BROW_NAME, parts)
    geometry.smooth(frame)

    arms = [arm(ctx, p, None) for p in temples] + nose_pads(ctx, shield)
    for a in arms:
        a.data.materials.append(mat_hood)
    arm_mesh = geometry.join(ARMS_NAME, arms)
    geometry.smooth(arm_mesh)

    def surf(piece):
        return materials.SURFACE[piece["resolved"]["material"]]
    gl = materials.principled(mat_glass)
    return [
        ctx.tag(v, KIND_TEXTURED, uniform={MAP_METALNESS: 1.0, MAP_ROUGHNESS: gl.inputs["Roughness"].default_value}),
        ctx.tag(frame, KIND_TEXTURED, uniform={MAP_ROUGHNESS: surf(brows[0])[0], MAP_METALNESS: surf(brows[0])[1]}),
        ctx.tag(arm_mesh, KIND_TEXTURED, uniform={MAP_ROUGHNESS: surf(temples[0])[0], MAP_METALNESS: surf(temples[0])[1]}),
    ]
