"""2100 SHIELD SHADES (FACE slot): a single wraparound shield visor of dark mirrored glass with soft rounded edges and a
shallow nose cut, a stainless brow bar over it with rounded ends, a stainless pivot cap at each end, and two flat dark
temple arms that taper toward a rounded tip with a slight ear bend. Three meshes: ShieldVisor (textured, the dark mirror),
ShieldBrow (textured, stainless: brow bar and pivot caps) and ShieldArms (textured, the Hood finish: the temples).

Modelled in item units (the face's frame: x right, y up, front at -Z), converted to Blender studs at the end. The visor
and the brow follow one smooth curve through the dumped blocks' centres (plan view, x and z)."""
import math

import bmesh
import bpy
import mathutils

from lib import frames, geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

DETAILS = (
    ("front", (0.0, 0.07, -0.06), 0.9, 0, 5),
    ("nose cut and brow", (0.0, 0.05, -0.06), 0.3, 30, 20),
    ("pivot and temple", (0.5, 0.1, 0.2), 0.35, -55, 20),
    ("temple tip", (0.52, 0.1, 0.5), 0.25, -60, 25),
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
        k = 1 - (1 - ARM_TAPER) * f
        side = mathutils.Vector((t.z, 0, -t.x))  # horizontal, across the arm
        side = side.normalized() if side.length > 1e-9 else mathutils.Vector((1, 0, 0))
        prof = rounded_rect(thick, height * k)
        rings.append([(p.x + side.x * a, p.y + b, p.z + side.z * a) for a, b in prof])
    # round off the tip
    t = ts[-1]
    side = mathutils.Vector((t.z, 0, -t.x)).normalized()
    reach = min(thick, height * ARM_TAPER) / 2
    prof = rounded_rect(thick, height * ARM_TAPER)
    for s in range(1, ARM_TIP_STEPS + 1):
        ang = math.pi / 2 * s / ARM_TIP_STEPS
        c = math.cos(ang)
        base = pts[-1] + t * reach * math.sin(ang)
        rings.append([(base.x + side.x * a * c, base.y + b * c, base.z + side.z * a * c) for a, b in prof])
    return object_from_rings(ctx, "Arm", rings)


def pivot_cap(ctx, end_xz, y, outward):
    """A stainless disc on the shield's outer face at its end, its face turned along the outward normal (horizontal)."""
    u = ctx.unit
    obj = geometry.cylinder("Cap", CAP_R * u, CAP_T * u, segments=32, bevel_width=CAP_BEVEL * u)
    geometry.apply_modifiers(obj)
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
    mat_glass = ctx.material(shield[0]["finish"])
    mat_steel = ctx.material(brows[0]["finish"])
    mat_hood = ctx.material(temples[0]["finish"])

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

    arms = [arm(ctx, p, None) for p in temples]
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
