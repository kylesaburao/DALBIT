"""gold_leaf_plate: a round grill plate gilded in leaf. One turned body (a flat well where food sits, a broad rounded
rim, a small foot) built as a single lathe, with the Foot, Well and Rim pieces' proportions read from the dump. The
gilding is in the maps, not the geometry, so the well stays dead flat:
  colour: sheets of leaf laid in a slightly turned grid (each a shade of Gold toward Brass), overlap seams, tiny pin
          breaks and rubbed edges showing the dark BrassShade ground, the dumped Flakes as torn Brass scraps laid
          round the well and the dumped Line as a broken fine BrassShade ring;
  normal: baked from the same height field (crinkled leaf, a tilt per sheet, lifted seams, sunk breaks). Why a normal
          map: the crinkle has to catch light as glints, which a flat surface cannot do and which geometry at that
          scale (about a hundredth of a stud) cannot carry.
  roughness: the leaf's own with a little crinkle, the breaks, seams and Line the duller ground metal's, the flakes
          the Brass metal's, the rubbed rim and foot burnished smoother. Why: rubbed-through leaf reads by its sheen
          as much as its colour.
The leaf carries on over the rim's edge, the outer wall and the underside (each strip texel painted at its surface
point), rubbed at the rim and the foot. Metalness is one value (the Gold finish's), a uniform swatch.
One mesh, GoldLeafPlate. Modelled in studs from item units at the end of the profile."""
import math

import bpy
import numpy as np

from lib import geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS

MESH_NAME = "GoldLeafPlate"
SEGMENTS = 120
CHAIKIN_PASSES = 2
SIMPLIFY = 0.00012  # item units: flat runs of the profile keep only the points that turn it
FOOT_RUB_H = 0.004  # item units: the strip below this height is the foot ring, rubbed like the rim
BURNISH = 0.06  # roughness taken off where the leaf is rubbed but holds
TEX = 512  # the atlas the export bakes; the working image uses the same layout so render and bake agree
TOP_FRACTION = 0.8  # the top-down tile fills the lower-left TOP_FRACTION of the image
BAND_V = 0.82  # everything that does not face up is unwrapped round the plate in the strip above this v
HALF = 0.6  # studs: the top tile covers x, y in [-HALF, HALF]
SEED = 7

# Control polygon, (radius, height) in item units, from the Foot / Well / Rim pieces: the flat well top at the Well's
# top, the rim crown at the Rim's top, the rim's outer reach, the well's wall, the foot. Collinear points sit only
# near a corner so the corner rounding stays tight and the rest of the flat stays flat.
WELL_TOP = 0.06  # Well: centre 0.04 + half height 0.02
RIM_TOP = 0.0755  # Rim: centre 0.058 + half height 0.035 / 2 (the dumped block)
POLY = [(0, WELL_TOP), (0.3, WELL_TOP), (0.395, WELL_TOP), (0.425, WELL_TOP), (0.437, 0.0705), (0.452, RIM_TOP),
        (0.475, RIM_TOP), (0.497, RIM_TOP - 0.002), (0.508, 0.066), (0.508, 0.054), (0.496, 0.043),
        (0.478, 0.035), (0.473, 0.026), (0.47, 0.02), (0.4, 0.02), (0.31, 0.02), (0.3, 0.016), (0.29, 0.004),
        (0.28, 0), (0.15, 0), (0, 0)]

DETAILS = (
    ("well and flakes", (0.25, 0.06, 0.15), 0.55, 0, 82),
    ("rim, three-quarter", (0.42, 0.06, 0.2), 0.32, 35, 40),
    ("rim edge, low", (0.0, 0.05, -0.5), 0.3, 0, 12),
    ("top, whole", (0.0, 0.06, 0.0), 1.1, 0, 89),
)


# ---------------------------------------------------------------- noise helpers (numpy)

def _lattice(n, rng):
    return rng.random((n, n))


def value_noise(x, y, freq, table, off=(0.0, 0.0)):
    """Smooth value noise in 0..1 at coordinates (studs) x, y with `freq` cells per stud, from a wrapping table."""
    n = table.shape[0]
    fx, fy = x * freq + off[0], y * freq + off[1]
    ix, iy = np.floor(fx).astype(int), np.floor(fy).astype(int)
    tx, ty = fx - ix, fy - iy
    tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
    a = table[ix % n, iy % n]
    b = table[(ix + 1) % n, iy % n]
    c = table[ix % n, (iy + 1) % n]
    d = table[(ix + 1) % n, (iy + 1) % n]
    return (a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty


def smoothstep(e0, e1, v):
    t = np.clip((v - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t[..., None]


# ---------------------------------------------------------------- the gilding

def leaf_maps(ctx, prof):
    """Colour (RGB 0..1, sRGB), height (0..1) and roughness (0..1) arrays over the whole atlas layout: the top tile and
    the strip (the rim's edge, the outer wall and the underside, each strip texel at its surface point, so the leaf
    carries on over the edge). prof: the spun profile in studs."""
    rng = np.random.default_rng(SEED)
    unit = ctx.unit
    fin = ctx.specs["finishes"]
    gold = np.array(fin["Gold"]["rgb"]) / 255.0
    brass = np.array(fin["Brass"]["rgb"]) / 255.0
    shade = np.array(fin["BrassShade"]["rgb"]) / 255.0
    tabs = [_lattice(64, rng) for _ in range(6)]

    rows = np.arange(TEX) + 0.5
    v, u = np.meshgrid(rows / TEX, rows / TEX, indexing="ij")  # v rows (bottom first), u columns
    in_top = (u < TOP_FRACTION) & (v < TOP_FRACTION)
    strip = v >= BAND_V
    pr = np.array(prof)
    arc = np.concatenate([[0.0], np.cumsum(np.hypot(*np.diff(pr, axis=0).T))])
    s_arc = np.clip((v - BAND_V) / (1.0 - BAND_V - 0.01), 0.0, 1.0) * arc[-1]
    r_s, h_s = np.interp(s_arc, arc, pr[:, 0]), np.interp(s_arc, arc, pr[:, 1])
    x = np.where(strip, r_s * np.cos(2 * math.pi * u), (u / TOP_FRACTION) * 2 * HALF - HALF)
    y = np.where(strip, r_s * np.sin(2 * math.pi * u), (v / TOP_FRACTION) * 2 * HALF - HALF)
    r = np.hypot(x, y)
    foot = strip & (h_s < FOOT_RUB_H * unit)  # the foot ring, rubbed on the table

    # sheets of leaf: a grid turned off the plate's axes, rows offset at random (laid like bricks)
    sheet = 0.33  # studs
    ang = math.radians(13.0)
    gx = (x * math.cos(ang) + y * math.sin(ang)) / sheet
    gy = (-x * math.sin(ang) + y * math.cos(ang)) / sheet
    row = np.floor(gy).astype(int)
    gx = gx + rng.random(64)[row % 64] * 1.0
    col = np.floor(gx).astype(int)
    fx, fy = gx - col, gy - row
    cell = (row % 64) * 64 + (col % 64)
    h1, h2, h3, h4 = (rng.random(64 * 64) for _ in range(4))
    tone = h1[cell]
    tilt_x, tilt_y = (h2[cell] - 0.5), (h3[cell] - 0.5)
    lift = h4[cell]
    edge = np.minimum(np.minimum(fx, 1 - fx) * sheet, np.minimum(fy, 1 - fy) * sheet)  # studs to the nearest seam

    low = value_noise(x, y, 3.0, tabs[0])
    mid = value_noise(x, y, 9.0, tabs[1], (5.3, 1.7))
    fine = value_noise(x, y, 34.0, tabs[2], (2.1, 8.4))
    grain = value_noise(x, y, 90.0, tabs[3], (7.7, 3.3))

    # crinkled height: ridged mid-scale folds warped by low noise, fine creases, a tilt and a step per sheet
    warp = value_noise(x, y, 5.0, tabs[4], (3.1, 9.2)) * 0.5
    wrinkle = 1.0 - np.abs(2.0 * value_noise(x + warp, y - warp, 11.0, tabs[1], (1.3, 4.1)) - 1.0)
    crease = 1.0 - np.abs(2.0 * value_noise(x, y, 27.0, tabs[5], (4.4, 2.2)) - 1.0)
    height = (0.50 + 0.22 * (wrinkle - 0.5) + 0.12 * (crease - 0.5) + 0.05 * (grain - 0.5)
              + 0.10 * (tilt_x * (fx - 0.5) + tilt_y * (fy - 0.5)) + 0.05 * (lift - 0.5))
    seam = smoothstep(0.014, 0.0, edge)
    height = height + 0.10 * seam * (lift - 0.5) * 2.0

    # colour: a shade of Gold toward Brass per sheet and per fold, the crests a touch brighter
    t = 0.02 + 0.16 * tone + 0.14 * (low - 0.5) + 0.12 * (0.5 - wrinkle) + 0.06 * (mid - 0.5)
    t = np.clip(t, 0.0, 0.4)
    col_rgb = mix(np.broadcast_to(gold, (TEX, TEX, 3)), np.broadcast_to(brass, (TEX, TEX, 3)), t)

    # seams where one sheet overlaps the next, darker, and sometimes opened into a gap
    gap = smoothstep(0.62, 0.8, value_noise(x, y, 13.0, tabs[2], (9.1, 0.6)))
    seam_w = 0.003 + 0.005 * gap
    seam_mask = smoothstep(seam_w, seam_w * 0.35, edge)
    col_rgb = mix(col_rgb, np.broadcast_to(brass, (TEX, TEX, 3)), seam_mask * 0.4)
    col_rgb = mix(col_rgb, np.broadcast_to(shade, (TEX, TEX, 3)), seam_mask * gap * 0.6)
    height = height - 0.10 * seam_mask * gap

    # tiny breaks: pin holes and scuffs, many more where the rim is rubbed
    rim_rub = np.maximum(smoothstep(0.49, 0.585, r), foot * 0.8)
    pins = smoothstep(0.86 - 0.06 * rim_rub, 0.90 - 0.06 * rim_rub, fine) * smoothstep(0.45, 0.7, low + 0.2 * rim_rub)
    scuff = smoothstep(0.80 - 0.08 * rim_rub, 0.86 - 0.08 * rim_rub, grain) * rim_rub * 0.8
    brk = np.clip(pins + scuff, 0.0, 1.0)
    col_rgb = mix(col_rgb, np.broadcast_to(shade, (TEX, TEX, 3)), brk * 0.8)
    height = height - 0.12 * brk

    # the dumped Flakes: torn Brass scraps at the dumped positions
    flakes = np.zeros_like(r)
    for p in ctx.worn_pieces():
        if p["name"] != "Flake":
            continue
        cx, cy = p["cf"]["pos"][0] * unit, -p["cf"]["pos"][2] * unit
        rad = p["size"][1] / 2 * unit
        dx, dy = x - cx, y - cy
        d = np.hypot(dx, dy)
        torn = value_noise(x, y, 70.0, tabs[3], (cx * 31, cy * 17))
        reach = rad * (0.85 + 0.55 * (torn - 0.5))
        m = smoothstep(reach, reach * 0.8, d) * in_top
        flakes = np.maximum(flakes, m)
        fl_t = np.clip(0.9 + 0.3 * (torn - 0.5), 0.0, 1.0)
        fl = mix(np.broadcast_to(gold, (TEX, TEX, 3)), np.broadcast_to(brass, (TEX, TEX, 3)), fl_t)
        rimline = smoothstep(reach * 0.7, reach, d) * m
        fl = mix(fl, np.broadcast_to(shade, (TEX, TEX, 3)), rimline * 0.7)
        col_rgb = mix(col_rgb, fl, m)
        height = height + 0.10 * m - 0.06 * rimline

    # the dumped Line: a fine BrassShade ring, broken where the noise opens
    for p in ctx.worn_pieces():
        if p["name"] == "Line":
            line_r = math.hypot(p["cf"]["pos"][0], p["cf"]["pos"][2]) * unit
            line_w = p["size"][0] * unit
            break
    broken = smoothstep(0.68, 0.82, value_noise(x, y, 17.0, tabs[4], (6.2, 3.9)))
    lm = smoothstep(line_w / 2, line_w * 0.15, np.abs(r - line_r)) * (1.0 - broken) * in_top
    col_rgb = mix(col_rgb, np.broadcast_to(shade, (TEX, TEX, 3)), lm * 0.8)
    height = height - 0.14 * lm

    # roughness: the leaf's own, a little crinkle, the breaks and the line the ground metal's, the flakes the Brass
    # metal's, the rubbed rim and foot burnished smoother where the leaf holds
    g_rough, ground_rough = _rough(ctx, "Gold"), _rough(ctx, "BrassShade")
    rough = g_rough + 0.04 * (crease - 0.5) + 0.03 * seam_mask
    rough = rough + (ground_rough - rough) * np.clip(brk * 0.8 + lm * 0.8 + seam_mask * gap * 0.6, 0, 1)
    rough = rough + (_rough(ctx, "Brass") - rough) * flakes
    rough = rough - BURNISH * rim_rub * (1.0 - brk)
    return np.clip(col_rgb, 0, 1), np.clip(height, 0, 1), np.clip(rough, 0, 1)


def _rough(ctx, finish):
    return materials.principled(ctx.material(finish)).inputs["Roughness"].default_value


def make_image(name, rgb, colour):
    img = bpy.data.images.new(name, TEX, TEX, alpha=False)
    if colour:
        px = np.concatenate([rgb, np.ones((TEX, TEX, 1))], axis=2)
        img.colorspace_settings.name = "sRGB"
    else:
        px = np.stack([rgb, rgb, rgb, np.ones_like(rgb)], axis=2)
        img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(px.astype(np.float32).ravel())
    img.pack()
    return img


def gilded_material(ctx, colour_img, height_img, rough_img):
    """A copy of the Gold finish's material with the leaf colour, its crinkle bump and its roughness wired in."""
    mat = ctx.material("Gold").copy()
    mat.name = "GoldLeaf"
    nt = mat.node_tree
    b = materials.principled(mat)
    c = nt.nodes.new("ShaderNodeTexImage")
    c.image = colour_img
    c.interpolation = "Linear"
    nt.links.new(c.outputs["Color"], b.inputs["Base Color"])
    h = nt.nodes.new("ShaderNodeTexImage")
    h.image = height_img
    h.interpolation = "Linear"
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = BUMP_STRENGTH
    bump.inputs["Distance"].default_value = BUMP_DISTANCE
    nt.links.new(h.outputs["Color"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], b.inputs["Normal"])
    r = nt.nodes.new("ShaderNodeTexImage")
    r.image = rough_img
    r.interpolation = "Linear"
    nt.links.new(r.outputs["Color"], b.inputs["Roughness"])
    return mat


TOP_NORMAL_Z = 0.05  # faces at least this far up take the top tile (the split sits where the rim turns down)
BUMP_STRENGTH = 0.6
BUMP_DISTANCE = 0.006  # studs of relief for the full height range


# ---------------------------------------------------------------- body and UVs

def profile_points():
    pts = POLY
    for _ in range(CHAIKIN_PASSES):
        out = [pts[0]]
        for a, b in zip(pts, pts[1:]):
            out.append((0.75 * a[0] + 0.25 * b[0], 0.75 * a[1] + 0.25 * b[1]))
            out.append((0.25 * a[0] + 0.75 * b[0], 0.25 * a[1] + 0.75 * b[1]))
        out.append(pts[-1])
        pts = out
    return _simplify(pts, SIMPLIFY)


def _simplify(pts, tol):
    """Drops interior points closer than tol to the chord of their neighbours (flat runs need no rings)."""
    out = [pts[0]]
    for k in range(1, len(pts) - 1):
        a, b, c = out[-1], pts[k], pts[k + 1]
        ln = math.hypot(c[0] - a[0], c[1] - a[1]) or 1.0
        if abs((c[0] - a[0]) * (a[1] - b[1]) - (a[0] - b[0]) * (c[1] - a[1])) / ln > tol:
            out.append(b)
    out.append(pts[-1])
    return out


def assign_uvs(obj, prof):
    """Faces looking up take a top-down planar tile (the well, the rim crown); everything else is unwrapped round the
    plate in a strip, v by arc length along the profile. Per loop, so the two regions never share texels."""
    me = obj.data
    layer = me.uv_layers.new(name="UVMap")
    pr = np.array([(p[0], p[1]) for p in prof])
    arc = np.concatenate([[0.0], np.cumsum(np.hypot(*np.diff(pr, axis=0).T))])
    total = arc[-1]
    co = np.array([v.co[:] for v in me.vertices])
    for poly in me.polygons:
        top = poly.normal.z > TOP_NORMAL_Z
        us, vs = [], []
        for li in poly.loop_indices:
            p = co[me.loops[li].vertex_index]
            if top:
                us.append(TOP_FRACTION * (p[0] + HALF) / (2 * HALF))
                vs.append(TOP_FRACTION * (p[1] + HALF) / (2 * HALF))
            else:
                rr = math.hypot(p[0], p[1])
                k = int(np.argmin((pr[:, 0] - rr) ** 2 + (pr[:, 1] - p[2]) ** 2))
                us.append((math.atan2(p[1], p[0]) / (2 * math.pi)) % 1.0 if rr > 1e-6 else None)
                vs.append(BAND_V + (1.0 - BAND_V - 0.01) * arc[k] / total)
        if not top:
            known = [q for q in us if q is not None]
            if known and max(known) - min(known) > 0.5:
                us = [1.0 if (q is not None and q < 0.5) else q for q in us]
            fill = sum(q for q in us if q is not None) / max(1, len([q for q in us if q is not None]))
            us = [fill if q is None else q for q in us]
        for li, uu, vv in zip(poly.loop_indices, us, vs):
            layer.data[li].uv = (uu, vv)


def build(ctx):
    u = ctx.unit
    prof = [(r * u, h * u) for r, h in profile_points()]
    body = geometry.lathe(MESH_NAME, prof, segments=SEGMENTS)
    body.data.name = MESH_NAME
    colour, height, rough = leaf_maps(ctx, prof)
    cimg = make_image(MESH_NAME + "ColorWork", colour, True)
    himg = make_image(MESH_NAME + "HeightWork", height, False)
    rimg = make_image(MESH_NAME + "RoughWork", rough, False)
    mat = gilded_material(ctx, cimg, himg, rimg)
    body.data.materials.append(mat)
    geometry.smooth(body)
    geometry.apply_modifiers(body)
    assign_uvs(body, prof)
    gold = ctx.material("Gold").node_tree.nodes["Principled BSDF"]
    ctx.tag(body, KIND_TEXTURED, maps=(MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS),
            uniform={MAP_METALNESS: gold.inputs["Metallic"].default_value})
    return [body]
