"""STARLIGHT SHADES (FACE slot): slim round mirrored lenses in gold rims with a lens groove and a ring of milgrain beads
round each rim's front, a gold arched bridge, a diagonal end-piece and a hinge knuckle capped by a slotted screw on each
side, and gold temples with a slight ear bend. Three meshes: the lenses (ShadesLens, dark mirror; its colour map deepens
toward the top like a gradient mirror coat), the gold frame (ShadesFrame; its colour map carries a soft mottle and
darker crevices in the gold's own hue) and the glints (ShadesGlint, a glow mesh: a four-point sparkle and a bead on each
lens). Both textured meshes: colour map, uniform roughness and metalness.

Modelled in item units (the face's frame: x right, y up, front at -Z), converted to Blender studs at the end."""
import math

import bmesh
import mathutils

from lib import frames, geometry
from lib.ctx import KIND_GLOW, KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

from . import _face_kit as K

DETAILS = (
    ("front, right lens", (0.2, 0.08, -0.06), 0.42, 0, 5),
    ("glint and rim", (0.24, 0.12, -0.066), 0.14, 20, 15),
    ("bridge and milgrain", (0.0, 0.09, -0.05), 0.16, 25, 20),
    ("hinge and temple", (0.5, 0.05, 0.0), 0.3, -60, 25),
    ("hinge screw", (0.46, 0.08, -0.03), 0.1, -40, 45),
)

LENS_NAME, FRAME_NAME, GLINT_NAME = "ShadesLens", "ShadesFrame", "ShadesGlint"
SEGMENTS = 64
CHAIKIN_PASSES = 2
LENS_DOME = 0.006  # how far (item units) the lens front bulges past its edge
LENS_DOME_STEPS = 10
RIM_OUTER_R = 0.1495  # the parts ring's blocks end here (its box reaches 0.1514 at the block corners)
GROOVE_DEPTH = 0.0085  # the groove runs this far out from the rim's inner edge, a hair short of the lens edge
GROOVE_HALF = 0.009  # half the groove's width along z (the lens edge is thinner)
BRIDGE_X = 0.03  # the bridge's arch ends this far (x) from the middle, inside the rims
BRIDGE_CENTRE_Y = 0.07  # the arch's centre height: the dumped arc's p
TUBE_SIDES = 12
TUBE_CORNER = 0.35  # rounded-rectangle corner as a fraction of the thinner side
TIP_STEPS = 5  # rings that round off a temple tip
EAR_START = 0.4  # temple z where the ear bend begins (item units)
EAR_DROP = 0.04  # how far the tip bends down
KNUCKLE_R = 0.009
GLINT_ARM, GLINT_WAIST = 0.035, 0.0065  # sparkle half length and its waist (the dumped GlintLine is 0.07 long)
GLINT_DEPTH = 0.007
BEAD_FRACTION = 0.8  # the bead is this fraction of the dumped Glint ball, so it stays in the sparkle's depth
MILGRAIN_R = 0.0048  # the rim's front beads: radius (item units) and spacing (centre to centre over the radius)
MILGRAIN_SPACING = 2.5
SCREW_R, SCREW_H, SCREW_SLOT = 0.0075, 0.004, 0.0016  # the hinge screw head (item units)
GOLD_MOTTLE = (40.0, 0.07)  # noise per stud, value variation
GOLD_CAVITY = (0.015, 0.35)  # AO distance (item units), darkening
LENS_GRADIENT = (1.5, 0.65)  # the mirror's value at the lens bottom and top
GLINT_Z_OFFSET = -0.0625  # the sparkle's centre plane: its back rests on the lens dome, its front stays inside the glint ball's reach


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
    rim_outer_r = RIM_OUTER_R
    rim_inner_r = rim_outer_r - rim_t
    hz = rim_z / 2

    # ---- lens: flat back, domed front (profile (radius, h), h toward the front)
    h_edge, h_back = lens_t / 2 - LENS_DOME / 2 + 0.0, -lens_t / 2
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
    lens = geometry.join(LENS_NAME, lens_objs)
    lens_mat = K.finish_material(ctx, lens_p["finish"], "Shades")
    lens.data.materials.append(lens_mat)
    geometry.smooth(lens, weighted=False)
    lmat = lens_mat.node_tree.nodes["Principled BSDF"]
    lmat.inputs["Metallic"].default_value = 1.0  # a mirror: the finish's own dark colour, fully metallic
    lens_rough = lmat.inputs["Roughness"].default_value
    lens_y = centres[0][1]
    K.gradient_value(lens_mat, "Z", (lens_y - lens_r) * u, (lens_y + lens_r) * u, *LENS_GRADIENT)

    # ---- frame: rims with a lens groove
    gi = GROOVE_HALF
    outline = [(rim_inner_r, hz), (rim_outer_r, hz), (rim_outer_r, -hz), (rim_inner_r, -hz), (rim_inner_r, -gi),
               (rim_inner_r + GROOVE_DEPTH, -gi), (rim_inner_r + GROOVE_DEPTH, gi), (rim_inner_r, gi)]
    smooth_outline = chaikin(outline, 1)
    parts = []
    for c in centres:
        rim = geometry.lathe("Rim", [(r * u, h * u) for r, h in smooth_outline], segments=SEGMENTS, closed=True)
        place_lathe(ctx, rim, c)
        parts.append(rim)
        parts.append(K.bead_ring("Milgrain", to_b(ctx, (c[0], c[1], c[2] - hz)), (rim_inner_r + rim_outer_r) / 2 * u,
                                 MILGRAIN_R * u, MILGRAIN_SPACING))

    parts.append(_bridge(ctx, pieces["Bridge"]))
    parts += _sides(ctx, pieces)
    frame = geometry.join(FRAME_NAME, parts)
    gold_mat = K.finish_material(ctx, rim_p["finish"], "Shades")
    K.tone_variation(gold_mat, (GOLD_MOTTLE[0],) * 3, GOLD_MOTTLE[1])
    K.cavity(gold_mat, GOLD_CAVITY[0] * u, GOLD_CAVITY[1])
    frame.data.materials.append(gold_mat)
    geometry.smooth(frame)
    gold = gold_mat.node_tree.nodes["Principled BSDF"]

    glint = _glint(ctx, pieces)
    glint.data.materials.append(ctx.material(pieces["Glint"][0]["finish"]))
    return [
        ctx.tag(lens, KIND_TEXTURED, uniform={MAP_METALNESS: 1.0, MAP_ROUGHNESS: lens_rough}),
        ctx.tag(frame, KIND_TEXTURED, uniform={MAP_METALNESS: gold.inputs["Metallic"].default_value,
                                               MAP_ROUGHNESS: gold.inputs["Roughness"].default_value}),
        ctx.tag(glint, KIND_GLOW, glow_finish=pieces["Glint"][0]["finish"]),
    ]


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


def _glint(ctx, pieces):
    u = ctx.unit
    objs = []
    for p in pieces["Glint"]:
        cx, cy, _ = p["cf"]["pos"]
        bm = bmesh.new()
        pts = []
        for k in range(8):
            rad = GLINT_ARM if k % 2 == 0 else GLINT_WAIST
            a = math.pi / 2 * (k / 2)
            if k % 2:
                a = math.pi / 2 * ((k - 1) / 2) + math.pi / 4
            pts.append((rad * math.cos(a), rad * math.sin(a)))
        face = bm.faces.new([bm.verts.new((x * u, 0, y * u)) for x, y in pts])
        ext = bmesh.ops.extrude_face_region(bm, geom=[face])
        moved = [v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)]
        bmesh.ops.translate(bm, verts=moved, vec=(0, GLINT_DEPTH * u, 0))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        mesh = geometry.bpy.data.meshes.new("Star")
        bm.to_mesh(mesh)
        bm.free()
        star = geometry.bpy.data.objects.new("Star", mesh)
        geometry.bpy.context.collection.objects.link(star)
        geometry.bevel(star, GLINT_DEPTH * u * 0.25, segments=2)
        bead = geometry.sphere("Bead", p["size"][0] / 2 * BEAD_FRACTION * u, segments=16)
        for o in (star, bead):
            geometry.apply_modifiers(o)
        # back of the star sits on the lens: item z of its back = GLINT_Z_OFFSET + depth/2 (item +z is back)
        star.location = to_b(ctx, (cx, cy, GLINT_Z_OFFSET + GLINT_DEPTH / 2))
        bead.location = to_b(ctx, (cx, cy, GLINT_Z_OFFSET))
        objs += [star, bead]
    glint = geometry.join(GLINT_NAME, objs)
    geometry.smooth(glint, weighted=False)
    return glint
