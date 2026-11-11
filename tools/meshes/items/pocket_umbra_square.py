"""pocket_umbra_square (POCKET): a teal silk square in a three-point fold peeking from the breast pocket's welt, the
middle point piped in gold. Two textured meshes:
  UmbraSquare (colour, roughness; metalness uniform 0): the lacquer welt bar, the rolled fold band the points
      rise from (soft compression creases along it), and three soft triangular points (a short one each side, behind;
      the tall middle one in front), each a pillowed silk layer whose slanted edges roll back into folded hems, with a
      few soft diagonal ripples and its tip lifting forward. The colour map carries the silk's sheen (lighter on each
      fold's crest, deeper in its hollow, a slow drift); the roughness map silk's broad satin sheen (with a faint
      twill in it) against the welt's glossy lacquer. A silk twill is too fine for a normal map at this size, so it
      has none.
  UmbraPiping (colour; uniform Foil gold): one twisted gold cord running up the middle point's left edge, over its
      tip and down its right edge, its ply grooves shaded in the colour map.
Placement and sizes come from the dumped Welt, Fold, Point and Piping pieces (the points' corners are recovered from
each dumped triangle's frame). Modelled in the item frame (Roblox axes, studs), turned to Blender axes as built."""
import math

import bmesh
import bpy
import mathutils

from lib import frames, geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

from . import _pin_kit as K

ITEM_ID = "pocket_umbra_square"
SILK_NAME, PIPING_NAME = "UmbraSquare", "UmbraPiping"

ROWS, COLS = 20, 12  # a point's grid
CLOTH = 0.010  # studs: the silk's thickness
TIP_FLOOR = 0.07  # the narrowest a point gets (fraction of its base half-width), a soft rounded tip
TIP_SHAPE = 1.0  # exponent of the taper
TIP_ROUND = 1.2  # the tip's top edge rounds down by this many tip half-widths at its corners
EMERGE = (0.12, 0.5)  # fraction of a point's height over which it comes forward out from behind the fold
EMERGE_FWD = 0.010  # studs it comes forward
BILLOW = 0.0035  # studs a point's middle pillows forward
FLICK = 0.006  # studs the tip lifts forward
RIDGE = 0.0012  # studs: a soft crease down each point's middle
HEM = (0.78, 0.005)  # a slanted edge rolls back into its folded hem from this |s|, by this many studs at the edge
RIPPLE = 0.0018  # studs: soft diagonal ripples across a point
BAND_STEPS, BAND_SECTION = 56, 14
BAND_EXP = 3.0  # superellipse exponent of the band's section
BAND_END = 5.0  # squareness of the band's rounded ends
BAND_FLAT = 0.75  # the band's depth (out from the chest) as a fraction of the dumped Fold's
CREASES = (7, 0.18)  # compression creases along the band: count, depth as a fraction of its depth
PIPE_R, PIPE_PLY, PIPE_TWIST = 0.0050, 0.22, 0.010  # studs: the cord's radius, ply relief (fraction), ply pitch
PIPE_SIDES, PIPE_STEP = 8, 0.0019  # the cord's sides; studs between its rings
WELT_BEVEL = 0.009
BEHIND = 0.006  # studs the side points start behind the front one
FRONT = -1.0  # the item's outward direction (-Z)
CREST_GAIN = 9.0  # vertex curvature to the mask's crest and trough

DETAILS = (
    ("front, close", (0.0, 0.05, -0.05), 0.22, 0, 6),
    ("three-quarter", (0.0, 0.05, -0.05), 0.22, 35, 25),
    ("side", (0.0, 0.05, -0.05), 0.22, 90, 6),
    ("top", (0.0, 0.04, -0.05), 0.22, 0, 80),
)

# render-only rim light (strength, elevation deg, azimuth deg): never returned, so never exported
RENDER_LIGHTS = ((2.0, 50, 200),)


def _render_lights():
    for i, (strength, elev, az) in enumerate(RENDER_LIGHTS):
        data = bpy.data.lights.new("UmbraRim%d" % i, "SUN")
        data.energy = strength
        data.angle = math.radians(30)
        light = bpy.data.objects.new("UmbraRim%d" % i, data)
        bpy.context.collection.objects.link(light)
        light.rotation_euler = mathutils.Euler((math.radians(90 - elev), 0, math.radians(az)))


def _smooth(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


def _object(name, bm, material):
    """A Blender-axes object from a bmesh built in Roblox axes."""
    for v in bm.verts:
        v.co = frames.to_blender(v.co)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    return obj


def _point_surface(pt, t, s):
    """Item-frame position (studs) of a point's centre-line surface at height fraction t (0 base, 1 tip), across s in
    [-1, 1]: pillowed forward in the middle, rolled back into a hem at each slanted edge, a soft crease down the
    middle, diagonal ripples, the tip lifting forward."""
    half = (pt["bx1"] - pt["bx0"]) / 2
    xc = (pt["bx0"] + pt["bx1"]) / 2 + (pt["ax"] - (pt["bx0"] + pt["bx1"]) / 2) * t
    w = half * max((1.0 - t) ** TIP_SHAPE, TIP_FLOOR)
    y = pt["y0"] + (pt["ay"] - pt["y0"]) * t - TIP_ROUND * half * TIP_FLOOR * s * s * t ** 8
    edge = 1.0 - s * s
    rise = math.sin(math.pi * t ** 0.75)
    hem = max(abs(s) - HEM[0], 0.0) / (1.0 - HEM[0])
    out = (EMERGE_FWD * _smooth((t - EMERGE[0]) / (EMERGE[1] - EMERGE[0]))
           + pt["billow"] * edge ** 0.6 * rise
           + RIDGE * (1.0 - abs(s)) ** 2 * rise
           + FLICK * t ** 3 * (1.0 - 0.4 * s * s)
           - HEM[1] * hem * hem * (0.4 + 0.6 * rise)
           + RIPPLE * math.sin(2 * math.pi * (1.1 * s + 0.9 * t) + pt["phase"]) * edge * 4 * t * (1 - t))
    return mathutils.Vector((xc + s * w, y, pt["z0"] + FRONT * out))


def _point_mesh(name, pt, material):
    bm = bmesh.new()
    rows = []
    for i in range(ROWS + 1):
        t = i / ROWS
        rows.append([bm.verts.new(_point_surface(pt, t, -1 + 2 * j / COLS)) for j in range(COLS + 1)])
    for i in range(ROWS):
        for j in range(COLS):
            bm.faces.new((rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]))
    obj = _object(name, bm, material)
    sol = obj.modifiers.new("Solidify", "SOLIDIFY")
    sol.thickness = CLOTH
    sol.offset = 0.0
    sol.use_rim = True
    geometry.bevel(obj, CLOTH * 0.3, 2)
    return obj


def _band(name, centre, half_len, hy, hz, material):
    """The rolled fold band: a superellipse tube along X with rounded ends, flattened against the pocket, with soft
    compression creases along it, centred at `centre`."""
    bm = bmesh.new()
    rings = []
    hz = hz * BAND_FLAT
    for i in range(BAND_STEPS + 1):
        a = i / BAND_STEPS
        x = (a * 2 - 1) * half_len
        scale = max((1.0 - abs(a * 2 - 1) ** BAND_END) ** 0.5, 0.0)
        crease = 1.0 - CREASES[1] * (0.5 + 0.5 * math.cos(2 * math.pi * CREASES[0] * a + 0.6)) ** 3
        ring = []
        for k in range(BAND_SECTION):
            th = 2 * math.pi * k / BAND_SECTION
            cy, sy_ = math.cos(th), math.sin(th)
            py = hy * scale * math.copysign(abs(cy) ** (2 / BAND_EXP), cy)
            pz = hz * scale * crease * math.copysign(abs(sy_) ** (2 / BAND_EXP), sy_)
            ring.append(bm.verts.new(centre + mathutils.Vector((x, py, FRONT * pz))))
        rings.append(ring)
    for i in range(BAND_STEPS):
        for k in range(BAND_SECTION):
            k2 = (k + 1) % BAND_SECTION
            bm.faces.new((rings[i][k], rings[i + 1][k], rings[i + 1][k2], rings[i][k2]))
    # the end rings have collapsed to points, so the tube is closed: weld them
    bmesh.ops.remove_doubles(bm, verts=rings[0] + rings[-1], dist=1e-9)
    return _object(name, bm, material)


def _pieces(ctx, name):
    return [p for p in ctx.worn_pieces() if p["name"] == name]


def _triangles(ctx):
    """The three dumped triangles as dicts (base x range, base and apex heights, apex x, z; studs, item frame). Each
    triangle is dumped as two right-triangle wedges sharing the altitude, so its corners are the wedges' vertices
    (local y, z legs, thin axis x) less the altitude's foot, which lies on the base edge."""
    u = ctx.unit
    wedges = _pieces(ctx, "Point")
    out = []
    for k in range(0, len(wedges), 2):
        pts = []
        for p in wedges[k:k + 2]:
            R = mathutils.Matrix(p["cf"]["rot"])
            c = mathutils.Vector(p["cf"]["pos"])
            hy, hz = p["size"][1] / 2, p["size"][2] / 2
            for y, z in ((-hy, -hz), (-hy, hz), (hy, hz)):
                q = (c + R @ mathutils.Vector((0, y, z))) * u
                if not any((q - e).length < 1e-6 * u + 1e-9 for e in pts):
                    pts.append(q)
        # the foot of the altitude is the vertex on the segment between two others
        def on_edge(q):
            others = [e for e in pts if e is not q]
            return any(abs((a - q).length + (q - b).length - (a - b).length) < 1e-5 * u
                       for i, a in enumerate(others) for b in others[i + 1:])
        corners = [q for q in pts if not on_edge(q)]
        assert len(corners) == 3, len(corners)
        corners.sort(key=lambda q: q.y)
        base = sorted(corners[:2], key=lambda q: q.x)
        apex = corners[2]
        out.append(dict(bx0=base[0].x, bx1=base[1].x, y0=(base[0].y + base[1].y) / 2, ay=apex.y, ax=apex.x,
                        z=wedges[k]["cf"]["pos"][2] * u))
    return out


def _cord(path, material):
    """A twisted two-ply cord swept along path (item frame, studs), resampled evenly, its ply as a radius ripple that
    turns along it."""
    pts = [path[0]]
    for p in path[1:]:
        seg = p - pts[-1]
        n = max(int(seg.length / PIPE_STEP), 1)
        pts += [pts[-1] + seg * (k / n) for k in range(1, n + 1)] if n > 1 else [p]
    bm = bmesh.new()
    rows, prev, run = [], None, 0.0
    for i, p in enumerate(pts):
        a, b = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
        if i:
            run += (p - pts[i - 1]).length
        tan = (b - a).normalized()
        ref = mathutils.Vector((0, 0, 1)) if abs(tan.z) < 0.9 else mathutils.Vector((1, 0, 0))
        side = (prev - tan * prev.dot(tan)).normalized() if prev is not None else tan.cross(ref).normalized()
        prev = side
        up = tan.cross(side)
        turn = 2 * math.pi * run / PIPE_TWIST
        row = []
        for k in range(PIPE_SIDES):
            ph = 2 * math.pi * k / PIPE_SIDES
            r = PIPE_R * (1 - PIPE_PLY / 2 + PIPE_PLY / 2 * math.cos(2 * (ph - turn)))
            row.append(bm.verts.new(p + (side * math.cos(ph) + up * math.sin(ph)) * r))
        rows.append(row)
    for r0, r1 in zip(rows, rows[1:]):
        for k in range(PIPE_SIDES):
            k2 = (k + 1) % PIPE_SIDES
            bm.faces.new((r0[k], r0[k2], r1[k2], r1[k]))
    for row in (rows[0][::-1], rows[-1]):
        bm.faces.new(row)
    return _object(PIPING_NAME, bm, material)


def _silk_mask(welt_y):
    def fn(co, centre, normal, slot, curv):
        if slot == 1:  # the lacquer welt: its rounded edges catch light
            return (0.8 if abs(normal.y) > 0.3 else 0.0), 0.0, 0.0
        return min(max(curv * CREST_GAIN, 0.0), 1.0), min(max(-curv * CREST_GAIN, 0.0), 1.0), 0.0
    return fn


def build(ctx):
    u = ctx.unit
    _render_lights()
    welt, fold = _pieces(ctx, "Welt")[0], _pieces(ctx, "Fold")[0]
    silk_mat, _ = K.silk_finish(ctx, "SilkTeal", "UmbraSilk", sheen=0.18, fold_dark=0.40, drift=0.07,
                                weave_scale=170.0, weave_bump=0.0, rough=K.SILK_ROUGH)
    lacquer, _ = K.enamel_finish(ctx, welt["finish"], "UmbraLacquer", depth=0.0, edge_glow=0.0, mottle=0.03,
                                 gloss=0.12, polish_bright=1.6)
    objs = []

    # the fold band and the points first, so the silk is material slot 0 and the lacquer slot 1
    fs = ctx.studs(fold["size"])
    fp = mathutils.Vector(ctx.studs(fold["cf"]["pos"]))
    objs.append(_band("Fold", fp, fs[0] / 2, fs[1] / 2, fs[2] / 2, silk_mat))

    # the points: the front one (the tall middle one) starts at the band's centre depth, the others a little behind
    tris = sorted(_triangles(ctx), key=lambda d: d["z"])
    point_dicts = []
    for k, tri in enumerate(tris):
        tri["z0"] = fp.z + (0.0 if k == 0 else BEHIND)
        tri["phase"] = 0.9 * k + 0.4
        tri["billow"] = BILLOW * (1.0 - 0.25 * k)
        point_dicts.append(tri)
    for k, pd in enumerate(point_dicts):
        objs.append(_point_mesh("Point%d" % k, pd, silk_mat))

    # welt bar: a rounded block at the dumped Welt's place
    ws = ctx.studs(welt["size"])
    wp = mathutils.Vector(ctx.studs(welt["cf"]["pos"]))
    bar = geometry.bevelled_box("Welt", (ws[0], ws[2], ws[1]), WELT_BEVEL, 4, centre=tuple(frames.to_blender(wp)))
    bar.data.materials.append(lacquer)
    objs.append(bar)

    silk = geometry.join(SILK_NAME, objs)
    for p in silk.data.polygons:
        p.use_smooth = True
    w = silk.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
    w.keep_sharp = True
    K.clean_mesh(silk)
    K.write_mask(silk, _silk_mask(wp.y), u, frame=frames.P4, per_vertex=K.vertex_curvature(silk))

    # one gold cord up the front point's left edge, over its tip and down its right edge, riding on the hem
    front = min(point_dicts, key=lambda d: d["z0"])
    piping = _pieces(ctx, "Piping")[0]
    out = mathutils.Vector((0, 0, FRONT * (CLOTH / 2 + PIPE_R * 0.4)))
    left = [_point_surface(front, 0.12 + 0.88 * i / 40, -0.95) + out for i in range(41)]
    right = [_point_surface(front, 0.12 + 0.88 * i / 40, 0.95) + out for i in range(40, -1, -1)]
    tip = _point_surface(front, 1.0, 0.0) + out + mathutils.Vector((0, PIPE_R * 0.6, 0))
    path = left + [tip] + right
    gold_surface = materials.principled(ctx.material(piping["finish"]))
    gold_rough = gold_surface.inputs["Roughness"].default_value  # the exported swatch's: the render matches it
    gold_mat, _ = K.metal_finish(ctx, piping["finish"], "UmbraGold", polish_rough=gold_rough, cavity_rough=gold_rough,
                                 cavity_dark=0.6, polish_bright=1.12, mottle=0.04)
    gold = _cord(path, gold_mat)
    geometry.smooth(gold)
    K.write_mask(gold, lambda co, ce, n, sl, cv: (min(max(cv * 6, 0), 1), min(max(-cv * 6, 0), 1), 0.0), 1.0,
                 per_vertex=K.vertex_curvature(gold, rings=0))

    return [
        ctx.tag(silk, KIND_TEXTURED, maps=(MAP_COLOR, MAP_ROUGHNESS), uniform={MAP_METALNESS: 0.0}),
        ctx.tag(gold, KIND_TEXTURED, maps=(MAP_COLOR,),
                uniform={MAP_ROUGHNESS: gold_rough,
                         MAP_METALNESS: gold_surface.inputs["Metallic"].default_value}),
    ]
