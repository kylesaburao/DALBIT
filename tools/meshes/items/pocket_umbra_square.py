"""pocket_umbra_square (POCKET): a teal silk square in a three-point fold peeking from the breast pocket's welt, the
middle point piped in gold. Two textured meshes:
  UmbraSquare (colour; roughness and metalness uniform, the silk's): the lacquer welt bar, the rolled fold band the
      points rise from, and three soft triangular points (a short one each side, behind; the tall middle one in front),
      each a billowed cloth layer with a few soft folds, thickened, its tip lifting forward;
  UmbraPiping (colour; uniform Foil gold): the gold cord along the middle point's two slanted edges.
Placement and sizes come from the dumped Welt, Fold, Point and Piping pieces (the points' corners are recovered from
each dumped triangle's frame). Modelled in the item frame (Roblox axes, studs), turned to Blender axes as built."""
import math

import bmesh
import bpy
import mathutils

from lib import frames, geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

ITEM_ID = "pocket_umbra_square"
SILK_NAME, PIPING_NAME = "UmbraSquare", "UmbraPiping"

ROWS, COLS = 14, 10# a point's grid
CLOTH = 0.012  # studs: the silk's thickness
TIP_FLOOR = 0.07  # the narrowest a point gets (fraction of its base half-width), a soft rounded tip
TIP_SHAPE = 1.0# exponent of the taper
EMERGE = (0.12, 0.5)  # fraction of a point's height over which it comes forward out from behind the fold
EMERGE_FWD = 0.010# studs it comes forward
BILLOW = 0.003# studs a point's middle bows forward
FLICK = 0.006# studs the tip lifts forward
RIDGE = 0.004  # studs: the fold's crease down each point's middle
SOFT_FOLD = 0.0016# studs: soft folds across a point
BAND_STEPS, BAND_SECTION = 36, 12
BAND_EXP = 3.4  # superellipse exponent of the band's section
BAND_END = 5.0  # squareness of the band's rounded ends
BAND_SAG = 0.0015# studs of soft undulation along the band
PIPE_RX, PIPE_RZ = 0.0045, 0.006  # studs: the cord's cross-section, across and out of the cloth
PIPE_STEPS = 28
WELT_BEVEL = 0.009
BEHIND = 0.006  # studs the side points start behind the front one
FRONT = -1.0  # the item's outward direction (-Z)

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
    [-1, 1]."""
    half = (pt["bx1"] - pt["bx0"]) / 2
    xc = (pt["bx0"] + pt["bx1"]) / 2 + (pt["ax"] - (pt["bx0"] + pt["bx1"]) / 2) * t
    w = half * max((1.0 - t) ** TIP_SHAPE, TIP_FLOOR)
    y = pt["y0"] + (pt["ay"] - pt["y0"]) * t
    edge = 1.0 - s * s
    z = pt["z0"] + FRONT * (EMERGE_FWD * _smooth((t - EMERGE[0]) / (EMERGE[1] - EMERGE[0]))
                            + pt["billow"] * edge * math.sin(math.pi * t ** 0.75)
                            + RIDGE * (1.0 - abs(s)) ** 1.6 * math.sin(math.pi * t ** 0.75)
                            + FLICK * t ** 3 * (1.0 - 0.4 * s * s))
    z += FRONT * SOFT_FOLD * math.sin(1.4 * math.pi * s + pt["phase"]) * edge * 4 * t * (1 - t)
    return mathutils.Vector((xc + s * w, y, z))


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
    bev = geometry.bevel(obj, CLOTH * 0.3, 2)
    return obj


def _band(name, centre, half_len, hy, hz, material):
    """The rolled fold band: a superellipse tube along X, rounded ends, a soft undulation, centred at `centre`."""
    bm = bmesh.new()
    rings = []
    for i in range(BAND_STEPS + 1):
        a = i / BAND_STEPS
        x = (a * 2 - 1) * half_len
        end = (1.0 - abs(a * 2 - 1) ** BAND_END) ** 0.5
        scale = max(end, 0.0)
        ring = []
        for k in range(BAND_SECTION):
            th = 2 * math.pi * k / BAND_SECTION
            cy, sy_ = math.cos(th), math.sin(th)
            py = hy * scale * math.copysign(abs(cy) ** (2 / BAND_EXP), cy)
            pz = hz * scale * math.copysign(abs(sy_) ** (2 / BAND_EXP), sy_)
            wave = BAND_SAG * math.sin(5.1 * math.pi * a + 0.7)
            ring.append(bm.verts.new(centre + mathutils.Vector((x, py + wave, FRONT * pz))))
        rings.append(ring)
    for i in range(BAND_STEPS):
        for k in range(BAND_SECTION):
            k2 = (k + 1) % BAND_SECTION
            bm.faces.new((rings[i][k], rings[i + 1][k], rings[i + 1][k2], rings[i][k2]))
    for ring, end in ((rings[0], False), (rings[-1], True)):
        pole = bm.verts.new(centre + mathutils.Vector((-half_len if not end else half_len, 0, 0)))
        for k in range(BAND_SECTION):
            bm.faces.new((ring[k], ring[(k + 1) % BAND_SECTION], pole))
    return _object(name, bm, material)


def _silk_material(ctx):
    """The SilkTeal material with a faint diagonal twill and a slow sheen drift multiplied over its colour."""
    mat = ctx.material("SilkTeal").copy()
    mat.name = "UmbraSilk"
    nt = mat.node_tree
    b = materials.principled(mat)
    base = b.inputs["Base Color"].default_value[:]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.wave_type = "BANDS"
    wave.bands_direction = "DIAGONAL"
    wave.inputs["Scale"].default_value = 150.0
    wave.inputs["Distortion"].default_value = 0.8
    nt.links.new(tc.outputs["Object"], wave.inputs["Vector"])
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 7.0
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeMapRange")
    ramp.inputs["To Min"].default_value, ramp.inputs["To Max"].default_value = 0.9, 1.0
    nt.links.new(wave.outputs["Fac"], ramp.inputs["Value"])
    drift = nt.nodes.new("ShaderNodeMapRange")
    drift.inputs["To Min"].default_value, drift.inputs["To Max"].default_value = 0.88, 1.08
    nt.links.new(noise.outputs["Fac"], drift.inputs["Value"])
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    nt.links.new(ramp.outputs["Result"], mul.inputs[0])
    nt.links.new(drift.outputs["Result"], mul.inputs[1])
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    mix.inputs["A"].default_value = base
    nt.links.new(mul.outputs["Value"], mix.inputs["B"])
    nt.links.new(mix.outputs["Result"], b.inputs["Base Color"])
    return mat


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


def build(ctx):
    u = ctx.unit
    _render_lights()
    welt, fold = _pieces(ctx, "Welt")[0], _pieces(ctx, "Fold")[0]
    silk_mat, lacquer = _silk_material(ctx), ctx.material(welt["finish"])
    objs = []

    # welt bar: a rounded block at the dumped Welt's place
    ws = ctx.studs(welt["size"])
    wp = mathutils.Vector(ctx.studs(welt["cf"]["pos"]))
    bar = geometry.bevelled_box("Welt", (ws[0], ws[2], ws[1]), WELT_BEVEL, 4,
                                centre=tuple(frames.to_blender(wp)))
    bar.data.materials.append(lacquer)
    objs.append(bar)

    # the fold band: from the dumped Fold block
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
    silk = geometry.join(SILK_NAME, objs)
    for p in silk.data.polygons:
        p.use_smooth = True
    w = silk.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
    w.keep_sharp = True

    # the gold cord along the tallest (front) point's two slanted edges
    front = min(point_dicts, key=lambda d: d["z0"])
    gold_mat = ctx.material(_pieces(ctx, "Piping")[0]["finish"])
    cords = []
    for sgn in (-1, 1):
        path = [_point_surface(front, 0.12 + 0.88 * (i / PIPE_STEPS) ** 0.999, sgn * 0.97) for i in range(PIPE_STEPS + 1)]
        path = [p + mathutils.Vector((0, 0, FRONT * (CLOTH / 2 + PIPE_RZ * 0.3))) for p in path]
        cords.append(path)
    prof = [(PIPE_RX * math.cos(2 * math.pi * k / 10), PIPE_RZ * math.sin(2 * math.pi * k / 10)) for k in range(10)]
    pipes = []
    for i, path in enumerate(cords):
        pipes.append(geometry.sweep("Cord%d" % i, prof, [frames.to_blender(p) for p in path], cap=True))
    gold = geometry.join(PIPING_NAME, pipes)
    gold.data.materials.append(gold_mat)
    geometry.smooth(gold)

    silk_surface = materials.principled(silk_mat)
    gold_surface = materials.principled(gold_mat)
    return [
        ctx.tag(silk, KIND_TEXTURED, uniform={MAP_ROUGHNESS: silk_surface.inputs["Roughness"].default_value,
                                              MAP_METALNESS: silk_surface.inputs["Metallic"].default_value}),
        ctx.tag(gold, KIND_TEXTURED, uniform={MAP_ROUGHNESS: gold_surface.inputs["Roughness"].default_value,
                                              MAP_METALNESS: gold_surface.inputs["Metallic"].default_value}),
    ]
