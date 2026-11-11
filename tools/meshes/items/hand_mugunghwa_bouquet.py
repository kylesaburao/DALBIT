"""MUGUNGHWA BOUQUET (HAND, left fist): a small hand-tied bouquet of white rose-of-sharon: three open five-petalled
Pearl flowers with a SignalRed eye and a slender stamen column, one bud, and a few Celadon leaves and stems, gathered
in a soft black wrap that is tied with a ribbon. Two textured meshes, colour map only:
  BouquetFlowers  Pearl petals (red eye in the throat), Celadon stems and leaves; roughness and metalness uniform.
  BouquetWrap     the BlackCloth wrap, its ribbon and tails; a matt cloth, so its own uniform roughness.
Two meshes because the cloth is matt and the flowers glossy (one roughness each, no baked roughness map).

Frame and unit come from hand_brass_fan (FRAME_FROM): the origin is the fist (LeftHand anchor [0, 0, 0]), 1 unit = 1.2
studs (LeftUpperLeg Y), up is +Y, the front is -Z. The wrap's neck is the fist's grip at the origin, its tail hangs
below, the flowers stand above. Every shape is built in item units in Roblox axes."""
import math

import bmesh
import mathutils

from lib import geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

from . import _batch3_common as C

ITEM_ID = "hand_mugunghwa_bouquet"
FRAME_FROM = "hand_brass_fan"
FLOWERS_NAME, WRAP_NAME = "BouquetFlowers", "BouquetWrap"
PETAL_FINISH, EYE_FINISH, LEAF_FINISH, CLOTH_FINISH = "Pearl", "SignalRed", "Celadon", "BlackCloth"
PETAL_SLOT, EYE_SLOT, LEAF_SLOT = 0, 1, 2
V = mathutils.Vector

DETAILS = (
    ("flowers from above", (0, 0.25, 0), 0.5, 0, 55),
    ("flower, side", (0, 0.25, 0), 0.4, 60, 15),
    ("wrap and ribbon", (0, -0.03, 0), 0.4, 20, 10),
)

# ---- flowers (item units)
PETALS = 5
PETAL_HALF_WIDTH = 0.4  # of the petal length
PETAL_THICK = 0.0045
PETAL_NU, PETAL_NV = 9, 7
OPEN_FROM, OPEN_TO = 0.5, 1.05  # radians from the flower's axis at the throat and at the petal tip: a funnel that flares
EYE_UP_TO = 0.3  # the top surface is red up to this fraction of the petal's length
PINWHEEL = 0.22  # the petal's centreline shifts across by this fraction of its half width, so petals overlap
CUP = 0.18  # the petal's side edges lift by this fraction of the half width
STAMEN_LEN, STAMEN_R = 0.62, 0.0036  # column length as a fraction of petal length; radius
ANTHER_R = 0.0042
LEAF_THICK = 0.004
# (centre, axis, petal length, roll radians) of the three flowers
FLOWERS = (
    (V((0.0, 0.285, -0.035)), V((0.0, 1.0, -0.45)), 0.115, 0.3),
    (V((-0.125, 0.205, 0.035)), V((-0.75, 1.0, 0.1)), 0.095, 1.1),
    (V((0.12, 0.185, 0.02)), V((0.8, 1.0, -0.05)), 0.09, 2.0),
)
BUD = (V((0.045, 0.3, 0.085)), V((0.25, 1.0, 0.3)), 0.07)  # centre, axis, length
# stems (Celadon) from the wrap's neck up to each flower's throat
STEM_R = 0.0055
# leaves: (base, direction, length, half width, roll)
LEAVES = (
    (V((0.02, 0.1, -0.05)), V((0.25, 0.7, -0.9)), 0.15, 0.052, 0.0),
    (V((-0.05, 0.1, 0.03)), V((-1.0, 0.7, 0.35)), 0.16, 0.055, 0.0),
    (V((0.05, 0.1, 0.045)), V((0.9, 0.65, 0.5)), 0.15, 0.05, 0.0),
    (V((-0.01, 0.1, 0.06)), V((-0.1, 0.75, 1.0)), 0.13, 0.045, 0.0),
    (V((-0.045, 0.1, -0.04)), V((-0.85, 0.7, -0.55)), 0.13, 0.045, 0.0),
)
LEAF_ARCH = 0.2  # the leaf's droop, as a fraction of its length
LEAF_NU, LEAF_NV = 9, 5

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


def _frame(axis, roll):
    a = axis.normalized()
    ref = V((0, 0, 1)) if abs(a.z) < 0.9 else V((1, 0, 0))
    e1 = a.cross(ref).normalized()
    e2 = a.cross(e1)
    c, s = math.cos(roll), math.sin(roll)
    return a, e1 * c + e2 * s, -e1 * s + e2 * c


def _shell(bm, P, nu, nv, thick, slot_top, slot_bottom, top_slot_of_u=None):
    """A thin closed sheet from the parametric surface P(u, v), u in 0..1 and v in -1..1: a top and bottom surface offset
    by +-thick/2 along the surface normal, joined at the rim."""
    eps = 1e-3

    def at(u, v, sign):
        p = P(u, v)
        du = P(min(u + eps, 1.0), v) - P(max(u - eps, 0.0), v)
        dv = P(u, min(v + eps, 1.0)) - P(u, max(v - eps, -1.0))
        n = du.cross(dv)
        n = n.normalized() if n.length > 1e-12 else V((0, 1, 0))
        return p + n * (sign * thick / 2)

    top = [[bm.verts.new(at(i / nu, -1 + 2 * j / nv, 1)) for j in range(nv + 1)] for i in range(nu + 1)]
    bot = [[bm.verts.new(at(i / nu, -1 + 2 * j / nv, -1)) for j in range(nv + 1)] for i in range(nu + 1)]
    for i in range(nu):
        for j in range(nv):
            slot = top_slot_of_u(i / nu) if top_slot_of_u else slot_top
            try:
                bm.faces.new((top[i][j], top[i + 1][j], top[i + 1][j + 1], top[i][j + 1])).material_index = slot
                bm.faces.new((bot[i][j + 1], bot[i + 1][j + 1], bot[i + 1][j], bot[i][j])).material_index = slot_bottom
            except ValueError:
                pass
    for i in range(nu):  # the two long rims
        for j, k in ((0, 0), (nv, nv)):
            try:
                q = (top[i][j], top[i + 1][j], bot[i + 1][j], bot[i][j]) if j == 0 else (top[i + 1][j], top[i][j], bot[i][j], bot[i + 1][j])
                bm.faces.new(q).material_index = slot_bottom
            except ValueError:
                pass
    for j in range(nv):  # the two ends
        for i in (0, nu):
            try:
                q = (top[i][j + 1], top[i][j], bot[i][j], bot[i][j + 1]) if i == 0 else (top[i][j], top[i][j + 1], bot[i][j + 1], bot[i][j])
                bm.faces.new(q).material_index = slot_bottom
            except ValueError:
                pass


def _petal_surface(centre, a, d, length, phase):
    t = a.cross(d).normalized()
    wm = PETAL_HALF_WIDTH * length

    def P(u, v):
        s = 0.07 + 0.93 * u
        theta = OPEN_FROM + (OPEN_TO - OPEN_FROM) * u
        w = wm * math.sin(math.pi * s ** 0.7) if s < 1.0 else 0.0
        shift = PINWHEEL * wm * math.sin(math.pi * u)
        r = length * s * math.sin(theta)
        h = length * s * math.cos(theta)
        lift = CUP * wm * v * v * math.sin(math.pi * u)
        return centre + d * r + a * (h + lift) + t * (v * w + shift)
    return P


def _flower(bm, centre, axis, length, roll):
    a, e1, e2 = _frame(axis, roll)
    for i in range(PETALS):
        phi = 2 * math.pi * i / PETALS
        d = e1 * math.cos(phi) + e2 * math.sin(phi)
        _shell(bm, _petal_surface(centre, a, d, length, phi), PETAL_NU, PETAL_NV, PETAL_THICK, PETAL_SLOT, PETAL_SLOT,
               lambda u: EYE_SLOT if u < EYE_UP_TO else PETAL_SLOT)
    # the stamen column: a slender Pearl tube curving up from the throat, tipped with a few small red anthers
    col = [centre + a * (0.004 + STAMEN_LEN * length * (k / 5)) + d * (0.002 * math.sin(k)) for k in range(6)]
    C.tube_bm(bm, col, [STAMEN_R] * 6, sides=6, material=PETAL_SLOT)
    tip = col[-1]
    for k in range(5):
        ang = 2 * math.pi * k / 5
        off = (e1 * math.cos(ang) + e2 * math.sin(ang)) * 0.011 + a * 0.003
        _ball(bm, tip + off, ANTHER_R, EYE_SLOT)
    _ball(bm, tip + a * 0.006, ANTHER_R * 1.15, EYE_SLOT)
    return centre - a * 0.004  # where the stem joins


def _ball(bm, centre, r, slot, segs=8, rings=5):
    rows = []
    for j in range(rings + 1):
        phi = math.pi * j / rings
        rows.append([bm.verts.new(centre + V((r * math.sin(phi) * math.cos(2 * math.pi * i / segs), r * math.cos(phi),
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


def _bud(bm):
    centre, axis, length = BUD
    a, e1, e2 = _frame(axis, 0.0)
    prof = [(0.0, 0.0), (0.0075, 0.1), (0.0125, 0.35), (0.0125, 0.6), (0.0075, 0.85), (0.0, 1.0)]
    rows = []
    for r, f in prof:
        pos = centre + a * (length * f)
        rows.append([bm.verts.new(pos + (e1 * math.cos(2 * math.pi * i / 10) + e2 * math.sin(2 * math.pi * i / 10)) * r) for i in range(10)
                     if r > 0] or [bm.verts.new(pos)])
    for j in range(len(rows) - 1):
        r0, r1 = rows[j], rows[j + 1]
        for i in range(max(len(r0), len(r1))):
            if len(r0) == 1:
                bm.faces.new((r0[0], r1[(i + 1) % len(r1)], r1[i % len(r1)])).material_index = PETAL_SLOT
            elif len(r1) == 1:
                bm.faces.new((r0[i % len(r0)], r0[(i + 1) % len(r0)], r1[0])).material_index = PETAL_SLOT
            else:
                bm.faces.new((r0[i], r0[(i + 1) % len(r0)], r1[(i + 1) % len(r1)], r1[i])).material_index = PETAL_SLOT
    # a small green calyx under it
    _ball(bm, centre - a * 0.002, 0.0085, LEAF_SLOT)
    return centre


def _leaf(bm, base, direction, length, half_w):
    a = direction.normalized()
    up = V((0, 1, 0))
    side = a.cross(up)
    side = side.normalized() if side.length > 1e-6 else V((1, 0, 0))
    n = side.cross(a).normalized()

    def P(u, v):
        w = half_w * math.sin(math.pi * (0.04 + 0.96 * u) ** 0.8) * (1 - 0.15 * u)
        fold = -0.0055 * abs(v) * (1 - u)  # a midrib crease
        arch = -LEAF_ARCH * length * (u ** 2)
        return base + a * (length * u) + n * (arch + fold) + side * (v * w)
    _shell(bm, P, LEAF_NU, LEAF_NV, LEAF_THICK, LEAF_SLOT, LEAF_SLOT)


def _stems(bm, joins):
    for j in joins:
        start = V((0.0, -0.03, 0.0))
        mid = V((j.x * 0.35, 0.05, j.z * 0.35))
        end = j
        pts = [start, start.lerp(mid, 0.5), mid, mid.lerp(end, 0.5), end]
        C.tube_bm(bm, pts, [STEM_R] * 5, sides=6, material=LEAF_SLOT)


def _flowers_mesh(ctx):
    bm = bmesh.new()
    joins = []
    for centre, axis, length, roll in FLOWERS:
        joins.append(_flower(bm, centre, axis, length, roll))
    joins.append(_bud(bm))
    _stems(bm, joins)
    for base, d, length, hw, roll in LEAVES:
        _leaf(bm, base, d, length, hw)
    mats = [ctx.material(PETAL_FINISH), ctx.material(EYE_FINISH), ctx.material(LEAF_FINISH)]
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
    ring = [V((RIBBON_R * math.cos(2 * math.pi * i / 40), RIBBON_Y, RIBBON_R * math.sin(2 * math.pi * i / 40))) for i in range(40)]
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
    return C.to_object(WRAP_NAME, bm, [ctx.material(CLOTH_FINISH)], ctx.unit)


def _rough(ctx, names):
    fin = ctx.specs["finishes"]
    vals = [materials.SURFACE[fin[n]["material"]][0] * (1 - materials.REFLECT_SMOOTHING * fin[n]["reflectance"]) for n in names]
    return round(sum(vals) / len(vals), 2)


def build(ctx):
    flowers = _flowers_mesh(ctx)
    wrap = _wrap_mesh(ctx)
    C.deep_black(ctx.material(CLOTH_FINISH))
    for o, angle in ((flowers, math.radians(50)), (wrap, math.radians(50))):
        C.sharpen(o, angle)
        geometry.smooth(o)
    C.render_rim()
    return [ctx.tag(flowers, KIND_TEXTURED, uniform={MAP_METALNESS: 0.0, MAP_ROUGHNESS: _rough(ctx, (PETAL_FINISH, EYE_FINISH, LEAF_FINISH))}),
            ctx.tag(wrap, KIND_TEXTURED, uniform={MAP_METALNESS: 0.0, MAP_ROUGHNESS: _rough(ctx, (CLOTH_FINISH,))})]
