"""CELADON MAKGEOLLI BOWL (CUP slot): a wide celadon bowl on a foot ring with a recessed base, the bowl opening to a
rolled lip, a white sanggam (inlaid) band set flush under the lip and six sanggam clouds inlaid round its side. One
textured mesh CeladonBowl (Celadon glaze and the white Ceramic inlay; a colour map, uniform roughness and metalness) and the KIND_LIQUID CeladonBowlFill shaped to the bowl. Colour: the glaze's jade tone clouds, pools deeper
green where it runs thick (the foot, the inlay's edges, the inside floor and the lower body) and thins paler over the
lip, with a faint crackle; the inlay is a slightly uneven slip white. (No normal map: the crackle's relief falls below
a texel at this bowl's size, so it lives in the colour only.)

Item units (origin the centre of the base underside, y up); Blender axes: item y is Blender Z."""
import math

import bmesh
import mathutils

from items import _cup_kit as kit
from items._cup_kit import P
from lib import geometry
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

BODY_NAME = "CeladonBowl"
FILL_NAME = "CeladonBowlFill"
SEGMENTS = 64
CHAIKIN_PASSES = 1
RING_STEP = 0.06
INNER_STEP = 0.12
BAND = (0.58, 0.62)  # y span of the white inlay band under the lip (the parts Inlay piece)
BAND_SINK = 0.006  # the inlay lies this far below the glaze
BAND_EDGE = 0.005  # height of the band's sloped edge
CLOUDS = 6
CLOUD_AT = (0.0, 0.44)  # (angle of the first cloud, y of every cloud) as the parts' Cloud pieces
CLOUD_SINK = 0.007  # the cloud inlay's depth (item units, radial)
CLOUD_REACH = 0.03  # the cutter reaches this far outside the wall so it cuts clean through
CLOUD_PUFFS = ((-0.04, 0.0, 0.031), (0.0, 0.02, 0.039), (0.04, 0.0, 0.031))  # (x, y, radius) round the cloud's head
CLOUD_FLAT = -0.02  # the cloud's flat base, below its centre
CLOUD_RAYS = 48

GLAZE_TONE = (12.5, 0.06, 0.07)  # (cells per item unit, value swing, saturation swing)
GLAZE_POOL = (0.05, 0.16, 0.18)  # (reach item units, value, saturation): thick glaze pooled in hollows
GLAZE_LOW = (0.45, 0.12, 0.06, 0.08)  # (full at y, fades by y, value, saturation): glaze run thick down the body
LIP_THIN = (0.66, 0.72, 0.1, 0.12)  # (from y, full at y, value, -saturation): thin over the lip
CRACKLE = (80.0, 0.025, 0.07)  # (cells per item unit, line width, value)
INLAY_TONE = (50.0, 0.04, 0.0)

DETAILS = (
    ("inlay cloud and band", (0.43, 0.5, -0.74), 0.5, 30, -60),
    ("rolled lip, inside", (0.0, 0.7, 0.0), 1.1, 0, 55),
    ("foot ring", (0.35, 0.12, -0.55), 0.6, 30, -60),
)


def profile():
    outer = [P(0, 0.03, 0, 0, 1), P(0.30, 0.03, 0, 0, 1), P(0.33, 0.0, 0, 0, 1), P(0.38, 0.0, 0, 0, 1),
             P(0.40, 0.02, 0, 0, 1), P(0.40, 0.085, 0, 0, 1), P(0.46, 0.10, 0, 0, 1), P(0.60, 0.15, 0, 0, 1),
             P(0.66, 0.23, 0, 0, 1), P(0.80, 0.37, 0, 0, 1), P(0.90, 0.52, 0, 0, 1), P(0.945, 0.64, 0, 0, 1),
             P(0.955, 0.70, 0, 0, 1)]
    lip = [P(0.955, 0.708, 0, 0, 1), P(0.94, 0.72, 0, 0, 1), P(0.90, 0.723, 0, 0, 1), P(0.865, 0.716), P(0.85, 0.70)]
    inner = [P(0, 0.22), P(0.56, 0.22), P(0.65, 0.26), P(0.74, 0.38), P(0.81, 0.5), P(0.84, 0.6), P(0.85, 0.69)]
    return outer + lip + inner[::-1]


def with_band(prof):
    """Rings exactly at the inlay band's edges (and just outside them), the band sunk into the glaze."""
    ys = [BAND[0] - BAND_EDGE, BAND[0], BAND[1], BAND[1] + BAND_EDGE]
    out = [prof[0]]
    for a, b in zip(prof, prof[1:]):
        if a[4] > 0.5 and b[4] > 0.5 and b[1] > a[1]:
            for y in ys:
                if a[1] < y < b[1]:
                    out.append(kit._lerp(a, b, (y - a[1]) / (b[1] - a[1])))
        out.append(b)
    res = []
    for p in out:
        if p[4] > 0.5 and BAND[0] - 1e-9 <= p[1] <= BAND[1] + 1e-9 and p[3] == 0:
            p = (p[0] - BAND_SINK, p[1], p[2], p[3], p[4])
        res.append(p)
    return res


def cloud_outline():
    """The cloud's head as a 2D outline (x along the wall, y up): three round puffs on a flat base, star-shaped about
    the centre of the puffs."""
    cx = sum(p[0] for p in CLOUD_PUFFS) / len(CLOUD_PUFFS)
    cy = sum(p[1] for p in CLOUD_PUFFS) / len(CLOUD_PUFFS)

    def inside(x, y):
        return y >= CLOUD_FLAT and any((x - px) ** 2 + (y - py) ** 2 <= pr * pr for px, py, pr in CLOUD_PUFFS)

    pts = []
    for k in range(CLOUD_RAYS):
        t = 2 * math.pi * k / CLOUD_RAYS
        dx, dy = math.cos(t), math.sin(t)
        r, last = 0.0, 0.0
        while r < 0.1:
            r += 0.0005
            if inside(cx + dx * r, cy + dy * r):
                last = r
        pts.append((cx + dx * last, cy + dy * last))
    return pts


def clouds_cutter(outer, mat_slot, unit):
    """One object holding every cloud as a closed volume, wrapped onto the bowl's wall at CLOUD_AT."""
    th0, cy = CLOUD_AT
    outline = cloud_outline()
    bm = bmesh.new()
    thick = CLOUD_REACH + CLOUD_SINK
    for k in range(CLOUDS):
        theta = th0 + 2 * math.pi * k / CLOUDS
        part = bmesh.new()
        face = part.faces.new([part.verts.new((x, y, 0)) for x, y in outline])
        bmesh.ops.triangulate(part, faces=[face])
        ext = bmesh.ops.extrude_face_region(part, geom=list(part.faces))
        moved = [v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)]
        bmesh.ops.translate(part, verts=moved, vec=(0, 0, thick))
        for v in part.verts:
            x, y, z = v.co
            iy = cy + y
            r0 = kit.interp(outer, iy)[0]
            ang = theta + x / r0
            rr = r0 - CLOUD_SINK + z
            v.co = mathutils.Vector((rr * math.cos(ang), rr * math.sin(ang), iy)) * unit
        bmesh.ops.recalc_face_normals(part, faces=part.faces)
        if part.calc_volume(signed=True) < 0:  # wrapping turns the patch inside out
            bmesh.ops.reverse_faces(part, faces=part.faces)
        mesh = geometry.bpy.data.meshes.new("c")
        part.to_mesh(mesh)
        part.free()
        bm.from_mesh(mesh)
        geometry.bpy.data.meshes.remove(mesh)
    for f in bm.faces:
        f.material_index = mat_slot
    mesh = geometry.bpy.data.meshes.new("Clouds")
    bm.to_mesh(mesh)
    bm.free()
    obj = geometry.bpy.data.objects.new("Clouds", mesh)
    geometry.bpy.context.collection.objects.link(obj)
    return obj


def glaze_surface(mat, u):
    kit.mottle(mat, u, GLAZE_TONE[0], GLAZE_TONE[1], GLAZE_TONE[2])
    kit.shift(mat, kit.height(mat, u, GLAZE_LOW[1], GLAZE_LOW[0]), value=-GLAZE_LOW[2], sat=GLAZE_LOW[3])
    kit.shift(mat, kit.hollows(mat, u, GLAZE_POOL[0]), value=-GLAZE_POOL[1], sat=GLAZE_POOL[2])
    kit.shift(mat, kit.height(mat, u, LIP_THIN[0], LIP_THIN[1]), value=LIP_THIN[2], sat=-LIP_THIN[3])
    crack = kit.crackle(mat, u, CRACKLE[0], CRACKLE[1])
    kit.shift(mat, crack, value=-CRACKLE[2])


def inlay_surface(mat, u):
    kit.mottle(mat, u, INLAY_TONE[0], INLAY_TONE[1], INLAY_TONE[2])


def build(ctx):
    u = ctx.unit
    base = kit.chaikin(profile(), CHAIKIN_PASSES)
    prof = kit.resample(base, lambda a, b: RING_STEP if min(a[4], b[4]) > 0.5 else INNER_STEP)
    prof = with_band(prof)

    def mat_fn(pa, pb, ang):
        return 1 if (pa[4] > 0.5 and pb[4] > 0.5 and BAND[0] - 1e-6 <= min(pa[1], pb[1]) and max(pa[1], pb[1]) <= BAND[1] + 1e-6) else 0

    body = kit.revolve(BODY_NAME, prof, SEGMENTS, u, mat_fn=mat_fn)
    body.data.materials.append(ctx.material("Celadon"))
    body.data.materials.append(ctx.material("Ceramic"))
    cutter = clouds_cutter(kit.outer_section(base), 1, u)
    m = body.modifiers.new("Inlay", "BOOLEAN")
    m.operation = "DIFFERENCE"
    m.solver = "MANIFOLD"
    m.object = cutter
    m.material_mode = "INDEX"
    geometry.apply_modifiers(body)
    geometry.bpy.data.objects.remove(cutter)
    kit.drop_empty_slots(body)
    kit.shade(body, 30)
    glaze = ctx.material("Celadon")
    rough = kit.roughness_of(glaze)
    glaze_surface(glaze, u)
    inlay_surface(ctx.material("Ceramic"), u)
    ctx.tag(body, KIND_TEXTURED, maps=[MAP_COLOR], uniform={MAP_METALNESS: 0.0, MAP_ROUGHNESS: rough})
    fill = kit.fill_mesh(ctx, FILL_NAME, base, SEGMENTS)
    return [body, fill]
