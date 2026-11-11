"""BRASS FAN (HAND): a Korean folding fan (buchae) in hand-worked brass, held by its pivot. One mesh, BrassFan (colour and
normal maps; uniform metalness and roughness, every piece is metal): the two tapered brass guard sticks with rounded ends, the darker
BrassShade ribs under the open lower fan and backing each fold of the leaf, the pivot rivet with a domed head and washers,
and the pleated brass leaf, one sheet folded in zigzag pleats that converge on the pivot, with a softly scalloped top edge
and two fine beaded lines (one along the top edge, one across the leaf) as relief. The colour map carries a soft
mottle and darker crevices in each brass's own hue; the normal map the leaf's hammer marks, too fine for geometry.

The fan lies in the YZ plane about the pivot (the dumped Rivet, axis X). A spoke at angle `a` points along
(0, -cos a, -sin a): 0 degrees hangs straight down, 90 degrees points to the front (-Z). The spoke angles, radii and
widths come from the dumped Guard, Stick and Leaf pieces (their cf gives each one's angle and centre, their size its
length, width and thickness); the fan's pleat count is the number of dumped Leaf blades. All shapes are built in the
item frame (Roblox axes, studs) and turned to Blender axes at the end."""
import math

import bmesh
import bpy
import mathutils

from lib import frames, geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS

from . import _face_kit as K

ITEM_ID = "hand_brass_fan"
FRAME_NAME = "BrassFanFrame"
LEAF_NAME = "BrassFanLeaf"
FAN_NAME = "BrassFan"

# Close-up views for the turnaround: (label, centre, framed width, azimuth, elevation), item units.
DETAILS = (
    ("pivot, front", (0.0, -0.1, -0.05), 0.4, 60, 25),
    ("leaf pleats", (0.0, -0.45, -0.3), 0.5, 55, 30),
    ("ribs, back", (0.0, -0.2, -0.2), 0.45, -70, 30),
    ("leaf edge beads", (0.0, -0.62, -0.1), 0.35, 40, 30),
)

LEAF_SEGMENTS_PER_PLEAT = 4  # samples across one pleat
LEAF_ROWS = 9  # samples along the radius
PLEAT_SHARPNESS = 0.55  # exponent of the folded wave: below 1 gives crisper folds and flatter facets
PLEAT_DEPTH_AT_TIP = 0.0105  # item units each fold stands off the leaf's mid-plane at the leaf's outer radius
SCALLOP = 0.012  # item units the leaf's top edge dips between folds
LEAF_EDGE_TUCK = 1.5  # degrees the leaf runs under each guard
GUARD_WIDTH_PIVOT = 0.8  # the guard's width at the pivot end, as a fraction of its dumped width
GUARD_WIDTH_TIP = 1.12  # and at the free end
STICK_TIP_WIDTH = 1.25  # a lower rib's width at its outer end, as a fraction of its dumped width
RIB_BACK_WIDTH = 0.34  # a leaf-back rib's width, as a fraction of a lower rib's width
RIB_END_ROUND = 5  # segments of a slat's rounded end
BEAD_RADIUS = 0.0042  # item units, the beaded relief lines on the leaf
BEAD_SIDES = 8
BEAD_ACROSS_AT = 0.45  # the across-the-leaf bead's radius, as a fraction of the way from the leaf's inner to outer edge
BEAD_EDGE_IN = 0.006  # the edge bead sits this far inside the scalloped edge
RIVET_DOME = 0.28  # the rivet head's height, as a fraction of its radius
WASHER_THICK = 0.18  # washer thickness over the rivet's radius; the washer takes the dumped rivet's radius
MOTTLE = (14.0, 0.09)  # noise per stud, value variation
CAVITY = (0.02, 0.4)  # AO distance (item units), darkening
HAMMER = (26.0, 0.45, 0.004)  # the leaf's hammer marks: dimples per stud, bump strength, depth (studs)


def _spoke(a):
    """The unit direction of angle a (degrees) in the fan plane, and its tangent (growing angle)."""
    r = math.radians(a)
    return mathutils.Vector((0, -math.cos(r), -math.sin(r))), mathutils.Vector((0, math.sin(r), -math.cos(r)))


X = mathutils.Vector((1, 0, 0))


def _to_object(name, bm, material_list):
    for v in bm.verts:
        v.co = frames.to_blender(v.co)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for m in material_list:
        obj.data.materials.append(m)
    return obj


def _outline(r0, r1, w0, w1, round0, round1):
    """A slat's outline in (radial, tangential) studs: a taper from half-width w0/2 at r0 to w1/2 at r1, each end
    rounded or square."""
    def cap(r, hw, sign, rounded):
        if not rounded:
            return [(r, -hw), (r, hw)] if sign > 0 else [(r, hw), (r, -hw)]
        pts = []
        centre = r - sign * hw  # the round end lies inside [r0, r1]: r0 and r1 are the slat's extremes
        for k in range(RIB_END_ROUND + 1):
            ang = math.pi * k / RIB_END_ROUND
            pts.append((centre + sign * hw * math.sin(ang), -hw * math.cos(ang) * (1 if sign > 0 else -1)))
        return pts
    return cap(r1, w1 / 2, 1, round1)[::-1] + cap(r0, w0 / 2, -1, round0)[::-1]


def _slat(bm, a, pivot, r0, r1, w0, w1, thick, x=0.0, round0=False, round1=True, bevel_edge=0.0):
    """A slat at angle a: its outline extruded along X (thick, centred at x). Returns the new faces."""
    rad, tan = _spoke(a)
    outline = _outline(r0, r1, w0, w1, round0, round1)
    base = pivot + X * (x - thick / 2)
    lo = [bm.verts.new(base + rad * r + tan * t) for r, t in outline]
    hi = [bm.verts.new(v.co + X * thick) for v in lo]
    n = len(lo)
    faces = [bm.faces.new(lo[::-1]), bm.faces.new(hi)]
    for i in range(n):
        faces.append(bm.faces.new((lo[i], lo[(i + 1) % n], hi[(i + 1) % n], hi[i])))
    return faces


def _smooth_round(obj, bevel_width):
    geometry.bevel(obj, bevel_width, segments=2)
    geometry.smooth(obj)
    return obj


def _rivet(bm_obj_list, pivot, radius, length, mat):
    """The pivot rivet along X: a shank, a domed head on each side, a washer under each head."""
    half = length / 2 - radius * RIVET_DOME  # the dome's top reaches the dumped rivet's end
    thick = radius * WASHER_THICK
    prof = []  # (radius, height) along +X, mirrored for the other side
    side = [(0.0, half + radius * RIVET_DOME), (radius * 0.5, half + radius * RIVET_DOME * 0.85),
            (radius * 0.78, half + radius * RIVET_DOME * 0.35), (radius * 0.84, half), (radius * 0.84, half - thick * 0.1),
            (radius, half - thick * 0.1), (radius, half - thick * 1.1), (radius * 0.62, half - thick * 1.1)]
    mirror = [(r, -h) for r, h in reversed(side)]
    prof = side + mirror
    obj = geometry.lathe("Rivet", prof, segments=40, axis="X", closed=True)
    obj.location = frames.to_blender(pivot)
    obj.data.materials.append(mat)
    geometry.bevel(obj, radius * 0.04, 2)
    geometry.smooth(obj)
    return obj


def _frame_mesh(ctx, pieces):
    u = ctx.unit
    guards, sticks, leafs = pieces["Guard"], pieces["Stick"], pieces["Leaf"]
    rivet = pieces["Rivet"][0]
    pivot = mathutils.Vector(ctx.studs(rivet["cf"]["pos"]))
    hood = _worked(ctx, guards[0]["finish"], "Guard")
    shade = _worked(ctx, sticks[0]["finish"], "Rib")
    steel = _worked(ctx, rivet["finish"], "Rivet")

    def angle_of(p):
        c = mathutils.Vector(ctx.studs(p["cf"]["pos"])) - pivot
        return math.degrees(math.atan2(-c.z, -c.y))  # 0 = down, 90 = front

    def direction_extent(p):
        sx = p["size"][0] * u
        return sx

    g_len, g_w, g_t = [p["size"][i] * u for i, p in ((0, guards[0]), (1, guards[0]), (2, guards[0]))]
    s_len, s_w, s_t = [sticks[0]["size"][i] * u for i in range(3)]
    leaf_len = leafs[0]["size"][1] * u
    stick_r0 = (mathutils.Vector(ctx.studs(sticks[0]["cf"]["pos"])) - pivot).length - s_len / 2
    stick_r1 = stick_r0 + s_len
    leaf_r0 = (mathutils.Vector(ctx.studs(leafs[0]["cf"]["pos"])) - pivot).length - leafs[0]["size"][0] * u / 2
    leaf_r1 = leaf_r0 + leafs[0]["size"][0] * u
    # a Block piece's local X is its length; the leaf pieces' cf columns place their centres on the radius
    ang_g = sorted(angle_of(p) for p in guards)
    ang_s = sorted(angle_of(p) for p in sticks)
    ang_l = sorted(angle_of(p) for p in leafs)

    objs = []
    # ---- guards: tapered, rounded at the free end, with a rounded pivot end
    for a in ang_g:
        bm = bmesh.new()
        _slat(bm, a, pivot, 0.0, g_len, g_w * GUARD_WIDTH_PIVOT, g_w * GUARD_WIDTH_TIP, g_t, round0=True, round1=True)
        o = _to_object("Guard", bm, [hood])
        objs.append(_smooth_round(o, g_t * 0.3))
    # ---- lower ribs: slender, widening toward the outer end
    for i, a in enumerate(ang_s):
        bm = bmesh.new()
        _slat(bm, a, pivot, stick_r0, stick_r1, s_w, s_w * STICK_TIP_WIDTH, s_t, x=0.0, round0=True, round1=True)
        o = _to_object("Rib", bm, [shade])
        objs.append(_smooth_round(o, s_t * 0.28))
    # ---- thin ribs backing every fold of the leaf, on the side the fold stands out to
    fold_n = len(leafs)
    a_lo, a_hi = ang_l[0] - 0.0, ang_l[-1]
    pleat_a0, pleat_a1 = a_lo - LEAF_EDGE_TUCK, a_hi + LEAF_EDGE_TUCK
    leaf_t = leafs[0]["size"][2] * u
    rb_w = s_w * RIB_BACK_WIDTH
    rb_t = s_t * 0.6
    for j in range(fold_n + 1):
        a = pleat_a0 + (pleat_a1 - pleat_a0) * j / fold_n
        side = 1 if j % 2 == 0 else -1  # a mountain fold stands out to +X, a valley fold to -X
        depth = PLEAT_DEPTH_AT_TIP * u
        bm = bmesh.new()
        _slat(bm, a, pivot, leaf_r0 + (stick_r1 - leaf_r0) * 0.25, leaf_r1 - SCALLOP * u, rb_w * 0.8, rb_w, rb_t,
              x=side * (depth * 0.4 + leaf_t / 2 + rb_t * 0.4), round0=False, round1=True)
        o = _to_object("LeafRib", bm, [shade])
        objs.append(_smooth_round(o, rb_t * 0.25))
    # ---- pivot rivet
    rivet_r = rivet["size"][1] * u / 2
    rivet_len = rivet["size"][0] * u
    objs.append(_rivet(objs, pivot, rivet_r, rivet_len, steel))
    frame = geometry.join(FRAME_NAME, objs)
    for p in frame.data.polygons:
        p.use_smooth = True
    w = frame.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
    w.keep_sharp = True
    return frame, dict(pivot=pivot, leaf_r0=leaf_r0, leaf_r1=leaf_r1, a0=pleat_a0, a1=pleat_a1, folds=fold_n,
                       thickness=leaf_t)


def _worked(ctx, finish, tag):
    """A copy of a brass finish with its mottle and crevice shading."""
    mat = K.finish_material(ctx, finish, tag)
    K.tone_variation(mat, (MOTTLE[0],) * 3, MOTTLE[1])
    K.cavity(mat, CAVITY[0] * ctx.unit, CAVITY[1])
    return mat


def _leaf_mesh(ctx, g):
    leaf_mat = _worked(ctx, [p for p in ctx.worn_pieces() if p["name"] == "Leaf"][0]["finish"], "Leaf")
    K.hammered(leaf_mat, HAMMER[0], HAMMER[1], HAMMER[2])
    pivot, folds = g["pivot"], g["folds"]
    cols = folds * LEAF_SEGMENTS_PER_PLEAT + 1
    r0, r1 = g["leaf_r0"], g["leaf_r1"]
    u = ctx.unit
    bm = bmesh.new()
    rows = []
    for k in range(cols):
        f = k / (cols - 1) * folds  # fold coordinate: whole numbers are folds
        a = g["a0"] + (g["a1"] - g["a0"]) * f / folds
        rad, tan = _spoke(a)
        c = math.cos(math.pi * f)
        wave = math.copysign(abs(c) ** PLEAT_SHARPNESS, c)
        # a scallop between folds on the top edge
        top = r1 - SCALLOP * u * (0.5 - 0.5 * abs(c)) * 1.0
        row = []
        for i in range(LEAF_ROWS):
            r = r0 + (top - r0) * i / (LEAF_ROWS - 1)
            depth = PLEAT_DEPTH_AT_TIP * u * (r / r1)
            row.append(bm.verts.new(pivot + rad * r + X * (wave * depth)))
        rows.append(row)
    for k in range(cols - 1):
        for i in range(LEAF_ROWS - 1):
            bm.faces.new((rows[k][i], rows[k + 1][i], rows[k + 1][i + 1], rows[k][i + 1]))
    obj = _to_object(LEAF_NAME, bm, [leaf_mat])
    sol = obj.modifiers.new("Solidify", "SOLIDIFY")
    sol.thickness = g["thickness"]
    sol.offset = 0.0
    sol.use_rim = True
    obj = geometry.apply_modifiers(obj)
    geometry.bevel(obj, g["thickness"] * 0.2, 1)
    geometry.smooth(obj)
    return obj


def _beads(ctx, g, material):
    """Two beaded lines on the leaf, standing a little proud of the pleated surface: one along the scalloped top
    edge, one across the leaf. Each follows the pleat wave, so it rides the folds."""
    u = ctx.unit
    pivot, folds = g["pivot"], g["folds"]
    r0, r1 = g["leaf_r0"], g["leaf_r1"]
    cols = folds * LEAF_SEGMENTS_PER_PLEAT * 2 + 1
    prof = geometry.circle_profile(BEAD_RADIUS * u, BEAD_SIDES)
    out = []
    for name, radius_of in (("EdgeBead", lambda c: r1 - SCALLOP * u * (0.5 - 0.5 * abs(c)) - BEAD_EDGE_IN * u),
                            ("AcrossBead", lambda c: r0 + (r1 - r0) * BEAD_ACROSS_AT)):
        path = []
        for k in range(cols):
            f = k / (cols - 1) * folds
            a = g["a0"] + (g["a1"] - g["a0"]) * f / folds
            rad, _ = _spoke(a)
            c = math.cos(math.pi * f)
            wave = math.copysign(abs(c) ** PLEAT_SHARPNESS, c)
            r = radius_of(c)
            depth = PLEAT_DEPTH_AT_TIP * u * (r / r1)
            path.append(frames.to_blender(pivot + rad * r + X * (wave * depth + math.copysign(g["thickness"] / 2, 1.0))))
        o = geometry.sweep(name, prof, path)
        o.data.materials.append(material)
        geometry.smooth(o)
        out.append(o)
    return out


def build(ctx):
    pieces = {}
    for p in ctx.worn_pieces():
        pieces.setdefault(p["name"], []).append(p)
    frame, g = _frame_mesh(ctx, pieces)
    leaf = _leaf_mesh(ctx, g)
    beads = _beads(ctx, g, _worked(ctx, pieces["Leaf"][0]["finish"], "Bead"))
    fan = geometry.join(FAN_NAME, [frame, leaf] + beads)
    for p in fan.data.polygons:
        p.use_smooth = True
    w = fan.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
    w.keep_sharp = True
    surf = materials.SURFACE[pieces["Guard"][0]["resolved"]["material"]]
    return [ctx.tag(fan, KIND_TEXTURED, maps=(MAP_COLOR, MAP_NORMAL), uniform={MAP_ROUGHNESS: surf[0], MAP_METALNESS: surf[1]})]
