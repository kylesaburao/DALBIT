"""MUGUNGHWA BOUQUET (HAND, left fist): a hand-tied bouquet of white rose-of-sharon: three open blooms, each of five
broad, overlapping Pearl petals with a SignalRed eye that runs out along the veins and a long white stamen column with
pollen beads and five stigma knobs at its tip, one bud, Celadon stems and toothed leaves, gathered in a soft black wrap
tied with a ribbon. Two textured meshes:
  BouquetFlowers  colour map only (roughness and metalness uniform). The item lays out its own UVs: every petal shares
                  one flattened-petal region of the atlas and every leaf one flattened-leaf region (overlapping, so the
                  painted detail gets the whole region's resolution), and the plain Pearl and Celadon parts (stamen,
                  bud, stems, calyx) each sample a solid patch. The colour map is painted here (numpy) from the finishes'
                  own colours: the red eye and its vein rays, faint vein lines in the white, the leaf's midrib and veins.
  BouquetWrap     the BlackCloth wrap, its ribbon and tails; colour map (a soft mottle and darker folds) with a matt
                  uniform roughness. Two meshes because the cloth is matt and the flowers glossy.

Frame and unit come from hand_brass_fan (FRAME_FROM): the origin is the fist (LeftHand anchor [0, 0, 0]), 1 unit = 1.2
studs (LeftUpperLeg Y), up is +Y, the front is -Z. The wrap's neck is the fist's grip at the origin, its tail hangs
below, the flowers stand above. Every shape is built in item units in Roblox axes."""
import math

import bmesh
import bpy
import mathutils
import numpy as np

from lib import geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

from . import _batch3_common as C
from . import _face_kit as K

ITEM_ID = "hand_mugunghwa_bouquet"
FRAME_FROM = "hand_brass_fan"
FLOWERS_NAME, WRAP_NAME = "BouquetFlowers", "BouquetWrap"
PETAL_FINISH, EYE_FINISH, LEAF_FINISH, CLOTH_FINISH = "Pearl", "SignalRed", "Celadon", "BlackCloth"
# material slots of BouquetFlowers: each samples the painted image through its own UV region
PETAL_SLOT, LEAF_SLOT, PEARL_SLOT, GREEN_SLOT = 0, 1, 2, 3
V = mathutils.Vector

DETAILS = (
    ("bloom from above", (0.0, 0.36, -0.04), 0.42, 0, 60),
    ("bloom, side", (0.0, 0.33, -0.04), 0.42, 70, 10),
    ("eye and stamen", (0.0, 0.37, -0.06), 0.2, 15, 45),
    ("wrap and ribbon", (0, -0.03, 0), 0.4, 20, 10),
)

# ---- blooms (item units)
PETALS = 5
PETAL_HALF_WIDTH = 0.56  # a petal's widest half width, as a fraction of its length: broad, so neighbours overlap
PETAL_PEAK = 0.66  # where along the petal it is widest; beyond, the rounded tip
PETAL_CLAW = 0.22  # its width at the base, as a fraction of the widest
PETAL_START = 0.05  # the petal starts this fraction of its length out from the axis
PETAL_THICK = 0.0045
PETAL_NU, PETAL_NV = 12, 9
OPEN_FROM, OPEN_TO = 0.42, 1.28  # radians from the flower's axis at the throat and at the tip: a flaring trumpet
OPEN_CURVE = 1.4  # the flare grows as u ** this
CUP = 0.16  # the petal's side edges lift by this fraction of its half width
OVERLAP_TILT = 0.13  # one side edge rises and the other drops by this fraction of the half width: petals overlap in turn
RUFFLE = 0.035  # the margin's wave, as a fraction of the length
RUFFLE_WAVES = 2.5
STAMEN_LEN = 0.72  # the column's length as a fraction of the petal length
STAMEN_R0, STAMEN_R1 = 0.0062, 0.0042
POLLEN_R, POLLEN_COUNT, POLLEN_FROM = 0.0045, 11, 0.55  # beads on the column's upper part (from this fraction)
STIGMA_R, STIGMA_SPREAD = 0.0048, 0.009
# (centre, axis, petal length, roll radians) of the three blooms
FLOWERS = (
    (V((0.0, 0.33, -0.05)), V((0.0, 1.0, -0.55)), 0.175, 0.3),
    (V((-0.175, 0.255, 0.04)), V((-0.9, 1.0, 0.12)), 0.158, 1.1),
    (V((0.17, 0.235, 0.0)), V((0.95, 1.0, -0.12)), 0.152, 2.0),
)
BUD = (V((0.055, 0.345, 0.13)), V((0.25, 1.0, 0.45)), 0.11)  # base centre, axis, length
BUD_LOBES, BUD_TWIST = 5, 1.2  # the bud's furled petals: lobes round it, twist (radians) base to tip
CALYX_R = 0.016
STEM_R = 0.0062
# leaves: (base, direction, length, half width)
LEAVES = (
    (V((0.025, 0.11, -0.06)), V((0.3, 0.65, -0.9)), 0.2, 0.068),
    (V((-0.06, 0.11, 0.03)), V((-1.0, 0.6, 0.35)), 0.21, 0.07),
    (V((0.06, 0.11, 0.05)), V((0.95, 0.55, 0.5)), 0.2, 0.066),
    (V((-0.01, 0.11, 0.07)), V((-0.1, 0.7, 1.0)), 0.18, 0.06),
    (V((-0.055, 0.11, -0.045)), V((-0.85, 0.62, -0.6)), 0.18, 0.06),
)
LEAF_ARCH = 0.22  # the leaf's droop, as a fraction of its length
LEAF_NU, LEAF_NV = 12, 6
LEAF_THICK = 0.004
LEAF_TEETH, LEAF_TOOTH = 9, 0.09  # serrations along each side and their depth (fraction of the width)
LEAF_CREASE = 0.007

# ---- the atlas: UV regions (u0, v0, u1, v1) and the painted image
PAINT_PX = 1024
UV_NAME = "UVMap"  # the layer the bake and export use
PETAL_REGION = (0.0, 0.0, 0.6, 1.0)
LEAF_REGION = (0.62, 0.0, 1.0, 0.72)
PEARL_PATCH = (0.64, 0.76, 0.8, 0.98)
GREEN_PATCH = (0.82, 0.76, 0.98, 0.98)
REGION_PAD = 0.012  # the shape stays this far inside its region
PATCH_FILL = 0.85  # a plain face's UVs spread over this fraction of its solid patch
EYE_REACH = 0.3  # the solid red eye ends this fraction along the petal
RAY_REACH = 0.22  # its rays run on this much further along the veins
VEINS = 7  # vein lines each side of the petal's middle
VEIN_DARK = 0.07  # value drop along a white vein
THROAT_DARK = 0.25  # the eye is deeper red by this much at the very throat
LEAF_MIDRIB_LIGHT, LEAF_VEIN_LIGHT, LEAF_EDGE_DARK = 0.18, 0.1, 0.12
LEAF_VEIN_PAIRS = 6

# ---- wrap (item units)
WRAP_SEGMENTS = 60
WRAP_OUTER = ((0.006, -0.215), (0.018, -0.17), (0.031, -0.115), (0.04, -0.06), (0.044, -0.01), (0.052, 0.04), (0.072, 0.09),
              (0.093, 0.125), (0.098, 0.135))
WRAP_THICK = 0.006
WRAP_INNER_END = (0.02, -0.12)
WRAP_RUFFLE = (6, 0.13, 0.014)  # lobes round the rim, radial amplitude (fraction of radius) and rim height wave (units)
WRAP_FOLDS = (4, 0.045)  # soft vertical folds round the wrap: lobes, radial amplitude as a fraction of the radius
RIBBON_Y, RIBBON_R, RIBBON_W, RIBBON_T = -0.075, 0.0385, 0.022, 0.006  # ring height, radius, width, thickness
TAIL_LEN, TAIL_W = 0.11, 0.014
WRAP_MOTTLE = (14.0, 0.25)  # noise per stud, value variation
WRAP_CAVITY = (0.03, 0.4)  # AO distance (item units), darkening


def _frame(axis, roll):
    a = axis.normalized()
    ref = V((0, 0, 1)) if abs(a.z) < 0.9 else V((1, 0, 0))
    e1 = a.cross(ref).normalized()
    e2 = a.cross(e1)
    c, s = math.cos(roll), math.sin(roll)
    return a, e1 * c + e2 * s, -e1 * s + e2 * c


def _in_region(region, x, y):
    """A point of a shape's flattened (x across -1..1, y along 0..1) inside a UV region."""
    u0, v0, u1, v1 = region
    p = REGION_PAD
    return ((u0 + u1) / 2 + x * ((u1 - u0) / 2 - p), v0 + p + y * (v1 - v0 - 2 * p))


def _sheet(bm, uv, P, nu, nv, thick, slot, flat):
    """A thin closed sheet from the surface P(u, v), u 0..1 and v -1..1: top and bottom offset +-thick/2 along the
    normal, joined at the rim. flat(u, v) gives each vertex's UV (top and bottom share it)."""
    eps = 1e-3

    def at(u, v, sign):
        p = P(u, v)
        du = P(min(u + eps, 1.0), v) - P(max(u - eps, 0.0), v)
        dv = P(u, min(v + eps, 1.0)) - P(u, max(v - eps, -1.0))
        n = du.cross(dv)
        n = n.normalized() if n.length > 1e-12 else V((0, 1, 0))
        return p + n * (sign * thick / 2)

    params = [[(i / nu, -1 + 2 * j / nv) for j in range(nv + 1)] for i in range(nu + 1)]
    top = [[bm.verts.new(at(u, v, 1)) for u, v in row] for row in params]
    bot = [[bm.verts.new(at(u, v, -1)) for u, v in row] for row in params]
    quads = []
    for i in range(nu):
        for j in range(nv):
            quads.append((top[i][j], top[i + 1][j], top[i + 1][j + 1], top[i][j + 1]))
            quads.append((bot[i][j + 1], bot[i + 1][j + 1], bot[i + 1][j], bot[i][j]))
    for i in range(nu):
        quads.append((top[i][0], top[i + 1][0], bot[i + 1][0], bot[i][0]))
        quads.append((top[i + 1][nv], top[i][nv], bot[i][nv], bot[i + 1][nv]))
    for j in range(nv):
        quads.append((top[0][j + 1], top[0][j], bot[0][j], bot[0][j + 1]))
        quads.append((top[nu][j], top[nu][j + 1], bot[nu][j + 1], bot[nu][j]))
    where = {}
    for grid in (top, bot):
        for i in range(nu + 1):
            for j in range(nv + 1):
                where[grid[i][j]] = flat(*params[i][j])
    for q in quads:
        try:
            f = bm.faces.new(q)
        except ValueError:
            continue
        f.material_index = slot
        for loop in f.loops:
            loop[uv].uv = where[loop.vert]


# ---- petals

def _petal_width(s):
    """The petal's half width at fraction s of its length, over its widest: a narrow claw, broad, a round tip."""
    if s <= PETAL_PEAK:
        return PETAL_CLAW + (1 - PETAL_CLAW) * math.sin(math.pi / 2 * s / PETAL_PEAK) ** 1.3
    return math.sqrt(max(0.0, 1 - ((s - PETAL_PEAK) / (1 - PETAL_PEAK)) ** 2))


def _petal_s(u):
    return PETAL_START + (1 - PETAL_START) * u


def _petal_uv(u, v):
    s = _petal_s(u)
    return _in_region(PETAL_REGION, v * _petal_width(s), s)


def _petal_surface(centre, a, d, length):
    t = a.cross(d).normalized()
    wm = PETAL_HALF_WIDTH * length

    def P(u, v):
        s = _petal_s(u)
        theta = OPEN_FROM + (OPEN_TO - OPEN_FROM) * u ** OPEN_CURVE
        w = wm * _petal_width(s)
        r = length * s * math.sin(theta)
        h = length * s * math.cos(theta)
        bell = math.sin(math.pi * min(u * 1.15, 1.0))
        lift = CUP * w * v * v * bell + OVERLAP_TILT * w * v * (0.3 + 0.7 * u)
        ruffle = RUFFLE * length * u ** 2 * math.sin(RUFFLE_WAVES * math.pi * v + 2.0 * u)
        return centre + d * r + a * (h + lift + ruffle) + t * (v * w)
    return P


def _flower(bm, uv, centre, axis, length, roll):
    a, e1, e2 = _frame(axis, roll)
    for i in range(PETALS):
        phi = 2 * math.pi * i / PETALS
        d = e1 * math.cos(phi) + e2 * math.sin(phi)
        _sheet(bm, uv, _petal_surface(centre, a, d, length), PETAL_NU, PETAL_NV, PETAL_THICK, PETAL_SLOT, _petal_uv)
    # the stamen column: a long white tube from the throat, a slight lean, pollen beads up its top part, five stigma
    # knobs at the tip
    n = 8
    lean = e1 * 0.012
    col = [centre + a * (STAMEN_LEN * length * k / (n - 1)) + lean * (k / (n - 1)) ** 2 for k in range(n)]
    C.tube_bm(bm, col, [STAMEN_R0 + (STAMEN_R1 - STAMEN_R0) * k / (n - 1) for k in range(n)], sides=8,
              material=PEARL_SLOT)
    tip = col[-1]
    for k in range(POLLEN_COUNT):
        f = POLLEN_FROM + (1 - POLLEN_FROM) * 0.92 * k / (POLLEN_COUNT - 1)
        ang = 2.39996 * k  # golden angle: an even scatter round the column
        p = col[0].lerp(tip, f) + lean * f * f
        off = (e1 * math.cos(ang) + e2 * math.sin(ang)) * (STAMEN_R1 + POLLEN_R * 0.6)
        _ball(bm, p + off, POLLEN_R, PEARL_SLOT, 6, 3)
    for k in range(5):
        ang = 2 * math.pi * k / 5
        off = (e1 * math.cos(ang) + e2 * math.sin(ang)) * STIGMA_SPREAD + a * 0.006
        tube = [tip, tip + off * 0.6 + a * 0.003, tip + off]
        C.tube_bm(bm, tube, [STAMEN_R1 * 0.5] * 3, sides=5, material=PEARL_SLOT)
        _ball(bm, tip + off, STIGMA_R, PEARL_SLOT, 8, 5)
    _ball(bm, centre - a * 0.006, CALYX_R, GREEN_SLOT, 10, 6, squash=0.7)
    return centre - a * 0.012  # where the stem joins


def _ball(bm, centre, r, slot, segs=8, rings=5, squash=1.0):
    rows = []
    for j in range(rings + 1):
        phi = math.pi * j / rings
        rows.append([bm.verts.new(centre + V((r * math.sin(phi) * math.cos(2 * math.pi * i / segs), r * squash * math.cos(phi),
                                              r * math.sin(phi) * math.sin(2 * math.pi * i / segs))))
                     for i in range(segs if 0 < j < rings else 1)])
    for j in range(rings):
        a, b = rows[j], rows[j + 1]
        for i in range(max(len(a), len(b))):
            if len(a) == 1:
                f = bm.faces.new((a[0], b[(i + 1) % len(b)], b[i % len(b)]))
            elif len(b) == 1:
                f = bm.faces.new((a[i % len(a)], a[(i + 1) % len(a)], b[0]))
            else:
                f = bm.faces.new((a[i], a[(i + 1) % len(a)], b[(i + 1) % len(b)], b[i]))
            f.material_index = slot


def _bud(bm, uv):
    """A furled bud: a swelling spindle whose section has five lobes twisting toward the tip, over a green calyx."""
    centre, axis, length = BUD
    a, e1, e2 = _frame(axis, 0.0)
    prof = [(0.004, 0.0), (0.012, 0.08), (0.021, 0.3), (0.023, 0.5), (0.018, 0.72), (0.009, 0.9), (0.0015, 1.0)]
    segs = 30
    rows = []
    for r, f in prof:
        pos = centre + a * (length * f)
        row = []
        for i in range(segs):
            th = 2 * math.pi * i / segs + BUD_TWIST * f
            rr = r * (1 + 0.12 * math.cos(BUD_LOBES * (2 * math.pi * i / segs)))
            row.append(bm.verts.new(pos + (e1 * math.cos(th) + e2 * math.sin(th)) * rr))
        rows.append(row)
    for j in range(len(rows) - 1):
        for i in range(segs):
            bm.faces.new((rows[j][i], rows[j][(i + 1) % segs], rows[j + 1][(i + 1) % segs], rows[j + 1][i])).material_index = PEARL_SLOT
    bm.faces.new(rows[-1]).material_index = PEARL_SLOT
    bm.faces.new(rows[0][::-1]).material_index = GREEN_SLOT
    # the calyx: five pointed sepals hugging the bud's lower third
    for k in range(5):
        ang = 2 * math.pi * k / 5
        d = e1 * math.cos(ang) + e2 * math.sin(ang)
        t = a.cross(d)
        base = centre + a * 0.002

        def P(u, v, d=d, t=t, base=base):
            w = 0.011 * (1 - u) ** 0.8
            r = 0.012 + 0.012 * math.sin(math.pi * u * 0.9)
            return base + a * (length * 0.42 * u) + d * (r + 0.0025) + t * (v * w)
        _sheet(bm, uv, P, 4, 2, 0.003, GREEN_SLOT, _patch_later)
    _ball(bm, centre - a * 0.004, CALYX_R * 0.8, GREEN_SLOT, 10, 6, squash=0.7)
    return centre - a * 0.008


def _patch_later(u, v):
    return (0.0, 0.0)  # a solid-slot sheet: _solid_uvs gives it its patch UVs afterwards


def _leaf_width(u):
    w = math.sin(math.pi * (0.03 + 0.97 * u) ** 0.75) * (1 - 0.12 * u)
    teeth = 1 - LEAF_TOOTH * (0.5 + 0.5 * math.cos(2 * math.pi * LEAF_TEETH * u)) * min(u * 3, 1.0)
    return w * teeth


def _leaf_uv(u, v):
    return _in_region(LEAF_REGION, v * _leaf_width(u), u)


def _leaf(bm, uv, base, direction, length, half_w):
    a = direction.normalized()
    side = a.cross(V((0, 1, 0)))
    side = side.normalized() if side.length > 1e-6 else V((1, 0, 0))
    n = side.cross(a).normalized()

    def P(u, v):
        w = half_w * _leaf_width(u)
        fold = -LEAF_CREASE * abs(v) * (1 - 0.6 * u)  # the midrib crease
        arch = -LEAF_ARCH * length * (u ** 2)
        wave = 0.004 * math.sin(5 * math.pi * u) * v
        return base + a * (length * u) + n * (arch + fold + wave) + side * (v * w)
    _sheet(bm, uv, P, LEAF_NU, LEAF_NV, LEAF_THICK, LEAF_SLOT, _leaf_uv)


def _stems(bm, joins):
    for j in joins:
        start = V((0.0, -0.03, 0.0))
        mid = V((j.x * 0.3, 0.06, j.z * 0.3))
        pts = [start, start.lerp(mid, 0.5), mid, mid.lerp(j, 0.5), j]
        C.tube_bm(bm, pts, [STEM_R] * 5, sides=7, material=GREEN_SLOT)


def _solid_uvs(bm, uv):
    """Faces of the plain Pearl and Celadon slots sample their solid patch: each face's corners spread round a circle
    inset in the patch, so every face covers most of it (the patch is one colour, so any layout is exact, and no face
    shrinks to a speck that mipmapping would darken)."""
    patches = {PEARL_SLOT: PEARL_PATCH, GREEN_SLOT: GREEN_PATCH}
    for f in bm.faces:
        patch = patches.get(f.material_index)
        if patch is None:
            continue
        u0, v0, u1, v1 = patch
        cu, cv = (u0 + u1) / 2, (v0 + v1) / 2
        ru, rv = (u1 - u0) / 2 * PATCH_FILL, (v1 - v0) / 2 * PATCH_FILL
        n = len(f.loops)
        for k, loop in enumerate(f.loops):
            a = 2 * math.pi * k / n + math.pi / 4
            loop[uv].uv = (cu + ru * math.cos(a), cv + rv * math.sin(a))


# ---- the painted colour map

def _smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def _value(rgb, k):
    """A colour scaled in value only (hue and saturation kept)."""
    return rgb[None, None, :] * k[..., None]


def _paint(ctx):
    """The atlas image (linear RGB) from the finishes' colours: petal, leaf and the two solid patches."""
    pearl = np.array(K.finish_rgb(ctx, PETAL_FINISH)[:3])
    red = np.array(K.finish_rgb(ctx, EYE_FINISH)[:3])
    green = np.array(K.finish_rgb(ctx, LEAF_FINISH)[:3])
    px = PAINT_PX
    U, Vv = np.meshgrid((np.arange(px) + 0.5) / px, (np.arange(px) + 0.5) / px)
    img = np.zeros((px, px, 3), dtype=np.float32)
    rng = np.random.default_rng(7)
    grain = rng.normal(0.0, 1.0, (px // 8, px // 8))
    grain = np.kron(grain, np.ones((8, 8)))  # a soft blotch, 8 px cells
    grain = (grain + np.roll(grain, 4, 0) + np.roll(grain, 4, 1) + np.roll(np.roll(grain, 4, 0), 4, 1)) / 4

    def local(region):
        u0, v0, u1, v1 = region
        x = (U - (u0 + u1) / 2) / ((u1 - u0) / 2 - REGION_PAD)
        y = (Vv - v0 - REGION_PAD) / (v1 - v0 - 2 * REGION_PAD)
        inside = (U >= u0) & (U < u1) & (Vv >= v0) & (Vv < v1)
        return x, np.clip(y, 0.0, 1.0), inside

    # petal: white with faint veins, the red eye and its rays at the base
    x, s, inside = local(PETAL_REGION)
    q = x * (s + 0.12) / (s + 0.02)  # spreads the veins as they run out
    vein = np.abs(((q * VEINS) % 1.0) - 0.5) * 2  # 0 on a vein line, 1 between
    vein_line = 1 - _smooth(0.0, 0.18, vein)
    ray_len = EYE_REACH + RAY_REACH * (1 - _smooth(0.0, 0.35, vein)) * (0.7 + 0.3 * np.cos(q * 3.0))
    eye = 1 - _smooth(ray_len - 0.015, ray_len + 0.015, s)
    eye = np.maximum(eye, 1 - _smooth(EYE_REACH - 0.03, EYE_REACH + 0.01, s))
    white_k = (1 - VEIN_DARK * vein_line * _smooth(0.1, 0.4, s)) * (0.97 + 0.03 * _smooth(0.2, 0.9, s)) + 0.012 * grain
    red_k = 1 - THROAT_DARK * (1 - _smooth(0.0, EYE_REACH * 0.8, s)) + 0.02 * grain
    petal = _value(pearl, white_k) * (1 - eye[..., None]) + _value(red, red_k) * eye[..., None]
    img[inside] = petal[inside]

    # leaf: celadon, a pale midrib, paired side veins, darker toward the margin
    x, t, inside = local(LEAF_REGION)
    ax = np.abs(x)
    midrib = 1 - _smooth(0.02, 0.06, ax)
    side = np.abs((((t - 0.55 * ax) * LEAF_VEIN_PAIRS) % 1.0) - 0.5) * 2
    side_vein = (1 - _smooth(0.0, 0.14, side)) * _smooth(0.04, 0.1, ax) * (1 - _smooth(0.7, 1.0, ax))
    leaf_k = (1 + LEAF_MIDRIB_LIGHT * midrib + LEAF_VEIN_LIGHT * side_vein - LEAF_EDGE_DARK * _smooth(0.5, 1.0, ax)
              + 0.04 * grain)
    leaf = _value(green, leaf_k)
    img[inside] = leaf[inside]

    for patch, rgb in ((PEARL_PATCH, pearl), (GREEN_PATCH, green)):
        _, _, inside = local(patch)
        img[inside] = _value(rgb, 1 + 0.015 * grain)[inside]
    return np.clip(img, 0.0, 1.0)


def _paint_image(ctx):
    rgb = _paint(ctx)
    image = bpy.data.images.new("BouquetPaint", PAINT_PX, PAINT_PX, alpha=False, float_buffer=True)
    rgba = np.ones((PAINT_PX, PAINT_PX, 4), dtype=np.float32)
    rgba[..., :3] = rgb
    image.pixels.foreach_set(rgba.ravel())  # row 0 is UV v = 0
    return image


def _painted(ctx, finish, image, tag):
    """A copy of the finish's material whose base colour is the painted image through the mesh's UVs."""
    mat = K.finish_material(ctx, finish, tag)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = image
    tex.interpolation = "Linear"
    uvn = nodes.new("ShaderNodeUVMap")
    uvn.uv_map = UV_NAME
    links.new(uvn.outputs["UV"], tex.inputs["Vector"])
    links.new(tex.outputs["Color"], materials.principled(mat).inputs["Base Color"])
    return mat


def _flowers_mesh(ctx):
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new(UV_NAME)
    joins = [_flower(bm, uv, centre, axis, length, roll) for centre, axis, length, roll in FLOWERS]
    joins.append(_bud(bm, uv))
    _stems(bm, joins)
    for base, d, length, hw in LEAVES:
        _leaf(bm, uv, base, d, length, hw)
    _solid_uvs(bm, uv)
    image = _paint_image(ctx)
    mats = [_painted(ctx, PETAL_FINISH, image, "Petal"), _painted(ctx, LEAF_FINISH, image, "Leaf"),
            _painted(ctx, PETAL_FINISH, image, "Plain"), _painted(ctx, LEAF_FINISH, image, "Stem")]
    return C.to_object(FLOWERS_NAME, bm, mats, ctx.unit)


def _wrap_point(r, y, th):
    lobes, amp, rim_wave = WRAP_RUFFLE
    flo, famp = WRAP_FOLDS
    top = max(0.0, (y - 0.04) / (WRAP_OUTER[-1][1] - 0.04))
    rr = r * (1 + famp * math.cos(flo * th + 0.4) + amp * top * top * math.cos(lobes * th))
    yy = y + rim_wave * top ** 3 * math.cos(lobes * th)
    return V((rr * math.cos(th), yy, rr * math.sin(th)))


def _wrap_mesh(ctx):
    bm = bmesh.new()
    outer = list(WRAP_OUTER)
    inner = [(r - WRAP_THICK * (1.0 if r > 0.03 else 0.5), y - (0.004 if y > 0.1 else 0.0)) for r, y in reversed(outer[2:])]
    profile = outer + inner + [WRAP_INNER_END]
    rows = []
    for r, y in profile:
        rows.append([bm.verts.new(_wrap_point(r, y, 2 * math.pi * i / WRAP_SEGMENTS)) for i in range(WRAP_SEGMENTS)])
    n = len(rows)
    for k in range(n):
        r0, r1 = rows[k], rows[(k + 1) % n]
        for i in range(WRAP_SEGMENTS):
            j = (i + 1) % WRAP_SEGMENTS
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
    # the ribbon: a flat band tied round the wrap, a small knot, and two tails
    rbm_rows = []
    for dy, dr in ((RIBBON_W / 2, 0.0), (RIBBON_W / 2, RIBBON_T), (-RIBBON_W / 2, RIBBON_T), (-RIBBON_W / 2, 0.0)):
        rbm_rows.append([bm.verts.new(V(((RIBBON_R + dr) * math.cos(2 * math.pi * i / 40), RIBBON_Y + dy, (RIBBON_R + dr) * math.sin(2 * math.pi * i / 40))))
                         for i in range(40)])
    for k in range(4):
        r0, r1 = rbm_rows[k], rbm_rows[(k + 1) % 4]
        for i in range(40):
            bm.faces.new((r0[i], r0[(i + 1) % 40], r1[(i + 1) % 40], r1[i]))
    front = V((0, RIBBON_Y, -(RIBBON_R + RIBBON_T)))
    _ball(bm, front + V((0, 0, -0.004)), 0.011, 0)
    for sgn in (-1, 1):  # two tails falling from the knot, one longer, each with a soft S and a swallow-tail cut
        length = TAIL_LEN * (1.0 if sgn > 0 else 0.78)
        rows2 = []
        for k in range(8):
            t = k / 7
            c = front + V((sgn * (0.012 + 0.016 * t) + 0.004 * math.sin(2.5 * t * math.pi) * sgn, -0.01 - length * t,
                           -0.012 - 0.008 * t + 0.004 * math.sin(3 * t)))
            w = TAIL_W * (0.6 + 0.4 * t)
            rows2.append((bm.verts.new(c + V((-w / 2, 0, 0))), bm.verts.new(c + V((w / 2, 0, 0))),
                          bm.verts.new(c + V((-w / 2, 0, -0.003))), bm.verts.new(c + V((w / 2, 0, -0.003)))))
        for k in range(7):
            a, b = rows2[k], rows2[k + 1]
            bm.faces.new((a[0], a[1], b[1], b[0]))
            bm.faces.new((a[3], a[2], b[2], b[3]))
            bm.faces.new((a[1], a[3], b[3], b[1]))
            bm.faces.new((a[2], a[0], b[0], b[2]))
        bm.faces.new((rows2[0][1], rows2[0][0], rows2[0][2], rows2[0][3]))
        bm.faces.new((rows2[-1][0], rows2[-1][1], rows2[-1][3], rows2[-1][2]))
    mat = K.finish_material(ctx, CLOTH_FINISH, "Wrap")
    K.tone_variation(mat, (WRAP_MOTTLE[0],) * 3, WRAP_MOTTLE[1], detail=6.0)
    K.cavity(mat, WRAP_CAVITY[0] * ctx.unit, WRAP_CAVITY[1])
    C.deep_black(mat)
    return C.to_object(WRAP_NAME, bm, [mat], ctx.unit)


def _rough(ctx, names):
    fin = ctx.specs["finishes"]
    vals = [materials.SURFACE[fin[n]["material"]][0] * (1 - materials.REFLECT_SMOOTHING * fin[n]["reflectance"]) for n in names]
    return round(sum(vals) / len(vals), 2)


def build(ctx):
    flowers = _flowers_mesh(ctx)
    wrap = _wrap_mesh(ctx)
    for o in (flowers, wrap):
        C.sharpen(o, math.radians(50))
        geometry.smooth(o)
    C.render_rim()
    return [ctx.tag(flowers, KIND_TEXTURED, uniform={MAP_METALNESS: 0.0, MAP_ROUGHNESS: _rough(ctx, (PETAL_FINISH, EYE_FINISH, LEAF_FINISH))}),
            ctx.tag(wrap, KIND_TEXTURED, uniform={MAP_METALNESS: 0.0, MAP_ROUGHNESS: _rough(ctx, (CLOTH_FINISH,))})]
