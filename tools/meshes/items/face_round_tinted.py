"""ROUND TINTED GLASSES (FACE slot): round lenses of amber-brown tinted glass, brass rims with a lens groove, a slim
brass arched bridge, a brass end-piece and a hinge knuckle capped by a slotted screw on each side, brass temples with a
slight ear bend, and a clear nose pad on a short brass arm each side. Two meshes, each a colour map with uniform
roughness and metalness: the glass (RoundTintLens: the two tinted lenses, their tint deepening toward the top as a
gradient tint does, and the two clear nose pads, transparent) and the brass frame (RoundTintFrame: a soft mottle and
darker crevices in the brass's own hue).

Modelled in item units (the face's frame: x right, y up, front at -Z), converted to Blender studs at the end.
The tube, rounded-rectangle and arch helpers are the ones starlight_shades.py uses, copied here."""
import math

import bmesh
import mathutils

from lib import frames, geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

from . import _face_kit as K

DETAILS = (
    ("front, right lens", (0.2, 0.08, -0.06), 0.42, 0, 5),
    ("rim and groove", (0.3, 0.06, -0.06), 0.14, 35, 15),
    ("bridge and pad", (0.04, 0.05, -0.04), 0.2, 25, 20),
    ("hinge and temple", (0.5, 0.05, 0.0), 0.3, -60, 25),
    ("hinge screw", (0.46, 0.08, -0.03), 0.1, -40, 45),
)

LENS_NAME, FRAME_NAME = "RoundTintLens", "RoundTintFrame"
SEGMENTS = 64
CHAIKIN_PASSES = 2
LENS_DOME = 0.005  # how far (item units) the lens front bulges past its edge
LENS_DOME_STEPS = 10
GROOVE_WALL = 0.006  # the rim's wall (item units) left in front of and behind the groove
BRIDGE_X = 0.034  # the bridge's arch ends this far (x) from the middle, inside the rims
BRIDGE_CENTRE_Y = 0.068  # the arch's circle centre height: the circle through the dumped bridge blocks
TUBE_SIDES = 12
TUBE_CORNER = 0.35  # rounded-rectangle corner as a fraction of the thinner side
TIP_STEPS = 5  # rings that round off a temple tip
EAR_START = 0.4  # temple z where the ear bend begins (item units)
EAR_DROP = 0.04  # how far the tip bends down
KNUCKLE_R = 0.009
PAD_ARM_R = 0.0045  # the pad arm's wire radius
PAD_SQUASH = 0.55  # a pad's thickness over its width
PAD_FLAT = 0.78  # a pad's height over its width
SCREW_R, SCREW_H, SCREW_SLOT = 0.0075, 0.004, 0.0016  # the hinge screw head (item units)
BRASS_MOTTLE = (40.0, 0.08)  # noise per stud, value variation
BRASS_CAVITY = (0.015, 0.4)  # AO distance (item units), darkening
TINT_GRADIENT = (1.2, 0.7)  # the tint's value at the lens bottom and top


def chaikin(pts, passes, closed=True):
    for _ in range(passes):
        out = []
        n = len(pts)
        for i in range(n if closed else n - 1):
            a, b = pts[i], pts[(i + 1) % n]
            out.append((0.75 * a[0] + 0.25 * b[0], 0.75 * a[1] + 0.25 * b[1]))
            out.append((0.25 * a[0] + 0.75 * b[0], 0.25 * a[1] + 0.75 * b[1]))
        pts = out
    return pts


def to_b(ctx, p):
    """An item-unit point as a Blender point in studs."""
    return frames.to_blender(tuple(c * ctx.unit for c in p))


def place_lathe(ctx, obj, centre):
    """A lathe about Blender Z with its +Z facing the item front (-Z): Blender +Y. Moved to the item `centre`."""
    rot = mathutils.Matrix.Rotation(-math.pi / 2, 4, "X")
    obj.data.transform(rot)
    obj.data.transform(mathutils.Matrix.Translation(to_b(ctx, centre)))
    return obj


def build(ctx):
    u = ctx.unit
    pieces = {}
    for p in ctx.worn_pieces():
        pieces.setdefault(p["name"], []).append(p)
    lens_p, rim_p = pieces["Lens"][0], pieces["Rim"][0]
    lens_r = lens_p["size"][1] / 2
    lens_t = lens_p["size"][0]
    centres = sorted((tuple(p["cf"]["pos"]) for p in pieces["Lens"]), key=lambda c: c[0])
    rim_z = rim_p["size"][1]  # depth along z (size[2] is the block length along the ring)
    rim_t = rim_p["size"][0]  # radial thickness
    # the rim's mid-radius: a block's distance from the nearer lens's centre; the dump's blocks are centred on it
    near = min(centres, key=lambda c: abs(c[0] - rim_p["cf"]["pos"][0]))
    rim_mid = math.hypot(rim_p["cf"]["pos"][0] - near[0], rim_p["cf"]["pos"][1] - near[1])
    rim_outer_r = rim_mid + rim_t / 2
    rim_inner_r = rim_mid - rim_t / 2
    hz = rim_z / 2
    groove_depth = lens_r - rim_inner_r  # the groove runs out to the lens edge
    gi = min(lens_t / 2 + 0.002, hz - GROOVE_WALL)  # half the groove's width along z

    # ---- lens: flat back, domed front (profile (radius, h), h toward the front)
    h_edge, h_back = lens_t / 2 - LENS_DOME / 2, -lens_t / 2
    prof = [(0.0, h_edge + LENS_DOME)]
    for k in range(1, LENS_DOME_STEPS + 1):
        r = lens_r * k / LENS_DOME_STEPS
        prof.append((r, h_edge + LENS_DOME * (1 - (r / lens_r) ** 2)))
    prof += [(lens_r, h_back), (0.0, h_back)]
    lens_objs = []
    for c in centres:
        lens = geometry.lathe(LENS_NAME, [(r * u, h * u) for r, h in prof], segments=SEGMENTS, closed=True)
        place_lathe(ctx, lens, c)
        lens_objs.append(lens)
    pad_p = pieces["NosePad"]
    glass_mats = [K.finish_material(ctx, lens_p["finish"], "Round"), K.finish_material(ctx, pad_p[0]["finish"], "Round")]
    for o in lens_objs:
        o.data.materials.append(glass_mats[0])
    for p in pad_p:
        lens_objs.append(_pad(ctx, p, glass_mats[1]))
    lens = geometry.join(LENS_NAME, lens_objs)
    geometry.smooth(lens, weighted=False)
    for m in glass_mats:
        _glassy(m)
    lens_y = centres[0][1]
    K.gradient_value(glass_mats[0], "Z", (lens_y - lens_r) * u, (lens_y + lens_r) * u, *TINT_GRADIENT)
    lens_rough = glass_mats[0].node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value

    # ---- frame: rims with a lens groove
    outline = [(rim_inner_r, hz), (rim_outer_r, hz), (rim_outer_r, -hz), (rim_inner_r, -hz), (rim_inner_r, -gi),
               (rim_inner_r + groove_depth, -gi), (rim_inner_r + groove_depth, gi), (rim_inner_r, gi)]
    smooth_outline = chaikin(outline, 1)
    parts = []
    for c in centres:
        rim = geometry.lathe("Rim", [(r * u, h * u) for r, h in smooth_outline], segments=SEGMENTS, closed=True)
        place_lathe(ctx, rim, c)
        parts.append(rim)

    parts.append(_bridge(ctx, pieces["Bridge"]))
    parts += _sides(ctx, pieces)
    parts += _pad_arms(ctx, pieces, centres, rim_inner_r, hz)
    frame = geometry.join(FRAME_NAME, parts)
    brass_mat = K.finish_material(ctx, rim_p["finish"], "Round")
    K.tone_variation(brass_mat, (BRASS_MOTTLE[0],) * 3, BRASS_MOTTLE[1])
    K.cavity(brass_mat, BRASS_CAVITY[0] * u, BRASS_CAVITY[1])
    frame.data.materials.append(brass_mat)
    geometry.smooth(frame)
    brass = brass_mat.node_tree.nodes["Principled BSDF"]

    return [
        ctx.tag(lens, KIND_TEXTURED, uniform={MAP_METALNESS: 0.0, MAP_ROUGHNESS: lens_rough}),
        ctx.tag(frame, KIND_TEXTURED, uniform={MAP_METALNESS: brass.inputs["Metallic"].default_value,
                                               MAP_ROUGHNESS: brass.inputs["Roughness"].default_value}),
    ]


def _glassy(mat):
    b = materials.principled(mat)
    b.inputs["Specular IOR Level"].default_value = 1.0
    mat.surface_render_method = "BLENDED"
    mat.use_backface_culling = True


def _pad(ctx, p, mat):
    """A clear nose pad: a flattened oval disc, its face turned to look along the pad's line to the face's middle."""
    u = ctx.unit
    d = p["size"][0] * u
    obj = geometry.sphere("Pad", d / 2, segments=24)
    obj.scale = (1.0, PAD_SQUASH, PAD_FLAT)  # width x, thickness (Blender y = item depth), height z
    geometry.apply_modifiers(obj)
    obj.data.transform(mathutils.Matrix.Rotation(math.radians(-25 if p["cf"]["pos"][0] > 0 else 25), 4, "Z"))
    obj.location = to_b(ctx, p["cf"]["pos"])
    obj.data.materials.append(mat)
    return obj


def _pad_arms(ctx, pieces, centres, rim_inner_r, hz):
    """A short brass wire from each rim's inner nose-side edge to its pad."""
    u = ctx.unit
    out = []
    for p in pieces["NosePad"]:
        c = min(centres, key=lambda c: abs(c[0] - p["cf"]["pos"][0]))
        pad = mathutils.Vector(p["cf"]["pos"])
        away = mathutils.Vector((pad.x - c[0], pad.y - c[1], 0)).normalized()
        root = mathutils.Vector((c[0], c[1], c[2] + hz * 0.5)) + away * (rim_inner_r + 0.002)
        path = [to_b(ctx, tuple(root + (pad - root) * k / 4)) for k in range(5)]
        arm = geometry.sweep("PadArm", geometry.circle_profile(PAD_ARM_R * u, 8), path)
        geometry.smooth(arm)
        out.append(arm)
    return out


def rounded_rect(w, h, corner=TUBE_CORNER, per_corner=3):
    """A rounded-rectangle profile (u across, v up) of width w, height h."""
    r = min(w, h) * corner
    pts = []
    for cx, cy, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for k in range(per_corner + 1):
            a = math.radians(a0 + 90 * k / per_corner)
            pts.append((cx * (w / 2 - r) + r * math.cos(a), cy * (h / 2 - r) + r * math.sin(a)))
    return pts


def tube(ctx, name, path_item, w, h, taper_tip=True, profile=None):
    """A bar swept along an item-unit path with a rounded-rectangle (w across, h tall) section, tip rounded off.
    Side vector = Blender-horizontal across the path; up = the item up (Blender Z) when the path is level."""
    pts = [mathutils.Vector(to_b(ctx, p)) for p in path_item]
    n = len(pts)
    tangents = [((pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)])).normalized() for i in range(n)]
    base = rounded_rect(w * ctx.unit, h * ctx.unit) if profile is None else profile
    bm = bmesh.new()
    rings = []
    for i in range(n):
        t = tangents[i]
        side = t.cross(mathutils.Vector((0, 0, 1)))
        if side.length < 1e-6:
            side = mathutils.Vector((1, 0, 0))
        side.normalize()
        up = side.cross(t).normalized()
        if up.z < 0:
            up = -up
        rings.append([bm.verts.new(pts[i] + side * x + up * y) for x, y in base])
    m = len(base)
    for i in range(n - 1):
        for j in range(m):
            bm.faces.new((rings[i][j], rings[i + 1][j], rings[i + 1][(j + 1) % m], rings[i][(j + 1) % m]))
    bm.faces.new(rings[0][::-1])
    if taper_tip:
        # round off the tip: shrinking rings continuing along the last tangent
        t = tangents[-1]
        side = t.cross(mathutils.Vector((0, 0, 1))).normalized()
        up = side.cross(t).normalized()
        if up.z < 0:
            up = -up
        prev = rings[-1]
        reach = min(w, h) * ctx.unit / 2
        for s in range(1, TIP_STEPS + 1):
            a = math.pi / 2 * s / TIP_STEPS
            k = math.cos(a)
            ring = [bm.verts.new(pts[-1] + t * reach * math.sin(a) + side * x * k + up * y * k) for x, y in base]
            for j in range(m):
                bm.faces.new((prev[j], ring[j], ring[(j + 1) % m], prev[(j + 1) % m]))
            prev = ring
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-9)
    else:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = geometry.bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = geometry.bpy.data.objects.new(name, mesh)
    geometry.bpy.context.collection.objects.link(obj)
    return obj


def _bridge(ctx, bridge_pieces):
    b0 = bridge_pieces[0]
    z = b0["cf"]["pos"][2]
    top = max(p["cf"]["pos"][1] for p in bridge_pieces)
    # the arch's centre and radius from the pieces: the end blocks and the top blocks lie on one circle
    cy = BRIDGE_CENTRE_Y
    rad = top - cy
    path = []
    a0, a1 = math.acos(BRIDGE_X / rad), math.pi - math.acos(BRIDGE_X / rad)
    for k in range(17):
        a = a0 + (a1 - a0) * k / 16
        path.append((rad * math.cos(a), cy + rad * math.sin(a), z))
    w, h = b0["size"][1], b0["size"][2]
    return tube(ctx, "Bridge", path[::-1], w, h, taper_tip=False)


def _sides(ctx, pieces):
    out = []
    u = ctx.unit
    for hinge, temple in zip(pieces["Hinge"], pieces["Temple"]):
        side = 1 if hinge["cf"]["pos"][0] > 0 else -1
        # hinge end-piece: its long axis in item space is the first column of its rotation
        r = hinge["cf"]["rot"]
        axis = mathutils.Vector((r[0][0], r[1][0], r[2][0]))
        centre = mathutils.Vector(hinge["cf"]["pos"])
        half = hinge["size"][0] / 2
        a, b = centre - axis * half, centre + axis * half
        if side * (a.x - b.x) > 0:
            a, b = b, a
        hw, hh = hinge["size"][1], hinge["size"][2]
        arm = [tuple(a + (b - a) * k / 6) for k in range(7)]
        out.append(tube(ctx, "Arm", arm, hw, hh, taper_tip=False))
        # temple: from the arm's end back along z, the slope the dump gives, then the ear bend
        tr = temple["cf"]["rot"]
        tax = mathutils.Vector((tr[0][0], tr[1][0], tr[2][0]))
        tc = mathutils.Vector(temple["cf"]["pos"])
        th = temple["size"][0] / 2
        start = tc - tax * th
        if tax.z < 0:
            start = tc + tax * th
            tax = -tax
        end_z = start.z + temple["size"][0] - min(temple["size"][1], temple["size"][2]) / 2  # the tip adds its radius back
        path = []
        n = 26
        for k in range(n + 1):
            z = start.z + (end_z - start.z) * k / n
            y = start.y + tax.y / abs(tax.z) * (z - start.z)
            if z > EAR_START:
                f = (z - EAR_START) / (end_z - EAR_START)
                y -= EAR_DROP * f * f
            path.append((start.x, y, z))
        tw, tht = temple["size"][1], temple["size"][2]
        out.append(tube(ctx, "Temple", path, tw, tht, taper_tip=True))
        # hinge knuckle: a short barrel at the arm/temple joint
        kn = geometry.cylinder("Knuckle", KNUCKLE_R * u, tht * u * 1.4, segments=20, bevel_width=0.003 * u)
        kn.location = to_b(ctx, (start.x, start.y, start.z))
        out.append(kn)
        top = mathutils.Vector(to_b(ctx, (start.x, start.y + tht * 0.7, start.z)))
        out.append(K.screw_head("Screw", SCREW_R * u, SCREW_H * u, SCREW_SLOT * u, top))
    return out


