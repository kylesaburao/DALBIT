"""Green-leaf lettuce (sangchu) as served with Korean BBQ: the flat leaf off the basket (lettuce_leaf) and the folded
ssam round grilled pork (lettuce_wrap), as sheets (table/_held.py) with painted maps.

The leaf is Kit.Food.Models.Leaf: L the blade, W its width, StemL the stem, RibW the midrib (read from the dump's
values). Its outline is a broad rounded blade with a frilled, lobed margin; within the parts box's height it cups, its
tip curls up, its margin ruffles in broad folds and fine waves and the blade billows between; the midrib is a pale
ridge that stands proud underneath. The paint: yellow-green at the rib deepening to a dark
green frilled margin, pale lateral veins running from the rib toward the tip, a blistered surface between them, the
underside paler with the veins standing out. Colours are the dump's Lettuce and LettuceRib finishes moved by the
shifts below.

The wrap is the leaf rolled round its midrib (Leaf.Wrap: L the roll's length, R its radius, Fill the meat's share of
it): the rib along the top as in the parts version, the two halves of the blade meeting and overlapping underneath, the
base end gathered shut, the tip end open and frilled with the meat at the open end: folded slices of grilled pork belly
(the dump's WrapFill colour), a dab of ssamjang and a sliver of garlic. A bite takes the open end in a crescent, upper
and lower teeth together, through leaf and meat.

    leaf_object(ctx, name, share, seed)       the flat leaf (item frame), bitten by `share` from its tip
    wrap_objects(ctx, name, share, seed)      (leaf, filling) of the wrap (item frame), bitten by `share` from its
                                              open end
"""
import math

import numpy as np

from . import _bite, _held

LETTUCE, RIB, FILL = "Food.Models.Finish.Lettuce", "Food.Models.Finish.LettuceRib", "Food.Models.Finish.WrapFill"
BLADE_T = 0.0035  # studs, the blade's thickness (a real leaf; the parts' T is a block's)
RIB_T = 0.007  # studs, the midrib's extra thickness at its base, mostly underneath
RIB_UNDER = 0.75  # the share of the rib's extra thickness that stands below the blade
RIB_REACH = 0.85  # the midrib runs this share of the blade's length
# the flat leaf's rise above its lowest point, out of the dump stage box's height less the blade and the rib under it:
# FILL_H of it used, shared between the cup (the sides rising), the ruffle (waves along the margin and a billow across
# the blade) and the curl (the tip lifting)
FILL_H = 0.92
CUP_SHARE, RUFFLE_SHARE, CURL_SHARE = 0.42, 0.4, 0.18
CURL_FROM = 0.25  # the tip's curl starts this share of the blade's length past its middle
RUFFLE_DEPTH = 0.045  # studs in from the edge the margin's ruffle dies away
RUFFLE_FREQ = 38.0  # per stud: the margin's fine waves
RUFFLE_BROAD = 13.0  # per stud: its broad folds
BILLOW_FREQ = 7.0  # per stud: the blade's gentle billow between the veins
BILLOW = 0.25  # the billow's share of the ruffle's rise (the margin's waves take the rest)
FRILL = 0.035  # the margin's fine frill, a share of the half-width
FRILL_FREQ = 70.0  # per stud along the margin
LOBES = 4  # broad lobes down each side of the blade
LOBE_DEPTH = 0.07  # a share of the half-width
SHAPE_POWER = 2.4  # the blade's outline as a superellipse: higher is broader and squarer
SHAPE_WARP = 0.8  # widest past the middle, toward the tip
SPACING = 0.009  # studs, interior point spacing
EDGE_STEP = 0.0028  # studs, the outline's point spacing (the frill needs it fine)
VEIN_ANGLE = 52.0  # degrees between a lateral vein and the midrib
VEIN_SPACING = 0.036  # studs between lateral veins along the rib
VEIN_W = 0.0016  # studs, a lateral vein's half-width at the rib
RELIEF = 0.0007  # studs, the normal map's relief
ROUGHNESS = 0.38  # a fresh leaf's waxy sheen
PX = 1024
LEAF_JAW = 0.42  # the bite's jaw radius over the leaf's width: a mouthful, its crescent plain
# colour shifts (0-255) from the dump's Lettuce finish: the leaf's pale heart by the rib, its deep green margin, the
# underside's pallor
HEART = np.array((22, 22, 6))
MARGIN = np.array((-46, -30, -52))
UNDER = np.array((16, 14, 18))
STEM_CUT = np.array((-30, -40, -70))  # the stem's cut end, browned a little
# a fresh green-leaf lettuce is deeper than the parts' Lettuce finish (the basket's greens mixed toward the ceramic)
DEEPEN = np.array((-20, -6, -26))
INSIDE = ((150, 180, 110), (190, 206, 160))  # a bite's torn leaf, 0-255 (between the Lettuce and LettuceRib finishes)


def _finish(ctx, name):
    return np.asarray(ctx.finishes[name]["rgb"], dtype=np.float64)


def _leaf_values(ctx):
    return ctx.values["Models"]["Leaf"]


def leaf_outline(ctx, length, width, stem_l, seed):
    """The flat leaf's plan outline, blade from -length/2 to +length/2 (tip at +x), stem out to -length/2 - stem_l."""
    v = _leaf_values(ctx)
    noise = _held.Noise(seed)
    rib_hw = v["RibW"] / 2
    n = 120
    half = []
    for i in range(n + 1):
        s = i / n
        u = s ** SHAPE_WARP
        shape = max(1 - abs(2 * u - 1) ** SHAPE_POWER, 0) ** (1 / SHAPE_POWER)
        lobe = 1 - LOBE_DEPTH * (0.5 + 0.5 * math.cos(2 * math.pi * LOBES * s))
        half.append((-length / 2 + length * s, width / 2 * shape * lobe))
    out = []
    for sign, k in ((1, 1.3), (-1, 5.1)):
        pts = []
        for x, w in half:
            frill = 1 + FRILL * float(noise.signed(x * FRILL_FREQ, k)) + 0.5 * FRILL * float(
                noise.signed(x * FRILL_FREQ * 2.7, k + 9))
            pts.append((x, sign * max(w * frill, rib_hw)))
        out.append(pts)
    top, bottom = out
    stem = [(-length / 2 - stem_l, rib_hw * 0.8), (-length / 2 - stem_l, -rib_hw * 0.8)]
    loop = [p for p in top if p[1] > rib_hw * 1.01][::-1] + stem + [p for p in bottom if p[1] < -rib_hw * 1.01]
    arr = np.array(loop)
    return arr if _held_ccw(arr) else arr[::-1]


def _held_ccw(loop):
    x, y = loop[:, 0], loop[:, 1]
    return 0.5 * float(np.dot(x, np.roll(y, -1)) - np.dot(np.roll(x, -1), y)) > 0


def rib_half_width(ctx, x, length):
    """The midrib's half-width along x: full RibW/2 at the stem, tapering to a thread at RIB_REACH of the blade."""
    v = _leaf_values(ctx)
    s = np.clip((np.asarray(x) + length / 2) / (length * RIB_REACH), 0, 1)
    return v["RibW"] / 2 * (1 - 0.8 * s)


def leaf_paint(ctx, length, width, stem_l, outline, seed, outer_under=False, bite_edges=()):
    """The leaf's paint: fn(x, y, side) over plan points. outer_under: the TOP side shows the leaf's underside (the
    wrap, whose outside is the back of the leaf)."""
    base = _finish(ctx, LETTUCE) + DEEPEN
    rib = _finish(ctx, RIB)
    noise = _held.Noise(seed + 101)
    edge = _held.EdgeField(outline)
    k = 1 / math.tan(math.radians(VEIN_ANGLE))

    def fn(x, y, side):
        under = (side == _held.BOTTOM) != outer_under
        e = edge(x, y)
        ay = np.abs(y)
        rhw = rib_half_width(ctx, x, length)
        reach = np.clip(ay / (width / 2), 0, 1)
        # blade colour: pale heart to deep margin, a little blotchy
        blot = noise.fbm(x * 25, y * 25, 4)
        col = _held.mix(base + HEART, base + MARGIN, np.clip(reach * 1.1 + 0.25 * (blot - 0.5), 0, 1) ** 1.3)
        col = _held.mix(col, base + MARGIN * 1.25, (1 - _held.smooth01(0.0, 0.012, e)) * 0.5)
        # lateral veins: lines leaving the rib toward the tip and margin, tapering as they go
        t = (x - k * ay) / VEIN_SPACING + 0.35 * noise.signed(x * 18, y * 18) + VEIN_WANDER / 0.5 * (
            noise.fbm((x - k * ay) * 9 + 31, 2.0, 2) - 0.5)
        f = np.abs(((t + 0.5) % 1.0) - 0.5) * VEIN_SPACING
        vw = VEIN_W * (1 - 0.8 * reach) + 0.0003
        vein = np.exp(-(f / vw) ** 2) * (1 - _held.smooth01(0.0, 0.008, e) * 0) * (ay > rhw)
        # the fine network between them
        net = np.abs(noise.signed(x * 160, y * 160) + 0.5 * noise.signed(x * 320, y * 320))
        fine = np.exp(-(net / 0.12) ** 2) * 0.5
        col = _held.mix(col, rib * 0.98, np.clip(vein * 0.75 + fine * 0.25, 0, 1))
        # the midrib and stem
        r = np.exp(-(np.maximum(ay - rhw * 0.6, 0) / (rhw * 0.5 + 1e-4)) ** 2)
        col = _held.mix(col, rib + np.array((10, 12, 8)), r * 0.95)
        if stem_l > 0:
            stem_end = x < -length / 2 - stem_l + 0.004
            col = np.where(stem_end[:, None], _held.mix(col, rib + STEM_CUT, 0.7), col)
        # blistered surface: domes between the veins
        blister = noise.fbm(x * 110, y * 110, 3)
        if under:
            col = col + UNDER
            h = 0.45 + 0.35 * vein + 0.3 * r + 0.1 * (blister - 0.5)
        else:
            h = 0.5 - 0.3 * vein - 0.2 * r + 0.3 * (blister - 0.5) - 0.15 * fine
        col = col * (0.97 + 0.06 * noise(x * 600, y * 600))[:, None]
        return col / 255.0, h

    return fn


def leaf_object(ctx, name, stage, share, seed=1):
    """The flat leaf in the item frame (the dump's Food and FoodRib pieces: blade centred, stem toward -x)."""
    v = _leaf_values(ctx)
    length, width, stem_l = v["L"], v["W"], v["StemL"]
    loop = leaf_outline(ctx, length, width, stem_l, seed)
    bites = [_bite.solve(loop, share, seed + 7, across=0.05, radius=LEAF_JAW * width)] if share > 0 else []
    sh = _held.Sheet(loop, bites, SPACING, edge_step=EDGE_STEP, seed=seed)
    noise = _held.Noise(seed + 3)
    oa, ob = _held.loop_segments(sh.outline)
    box = ctx.stage(stage)["box"]
    rise = (box["max"][1] - box["min"][1] - BLADE_T - RIB_T * RIB_UNDER) * FILL_H
    cup_h, ruffle_h, curl_h = rise * CUP_SHARE, rise * RUFFLE_SHARE, rise * CURL_SHARE

    def mid(x, y):
        e = _held.seg_distance(np.column_stack([x, y]), oa, ob)
        cup = cup_h * np.clip(np.abs(y) / (width / 2), 0, 1) ** 2
        curl = curl_h * _held.smooth01(length * CURL_FROM / 2, length / 2, x) ** 2
        margin = np.exp(-e / (RUFFLE_DEPTH / 3)) * (0.6 * noise.signed(x * RUFFLE_BROAD, y * RUFFLE_BROAD + 5)
                                                    + 0.4 * noise.signed(x * RUFFLE_FREQ, y * RUFFLE_FREQ))
        billow = noise.signed(x * BILLOW_FREQ + 17, y * BILLOW_FREQ)
        return cup + curl + ruffle_h * ((1 - BILLOW) * margin + BILLOW * billow)

    def rib_extra(x, y):
        rhw = rib_half_width(ctx, x, length)
        s = np.clip((np.asarray(x) + length / 2) / (length * RIB_REACH), 0, 1)
        return RIB_T * (1 - s) * np.clip(1 - (np.abs(y) / np.maximum(rhw, 1e-5)) ** 2, 0, 1)

    def thick(x, y, e):
        edge = 0.55 + 0.45 * _held.smooth01(0.0, 0.003, e)
        return BLADE_T * edge + rib_extra(x, y) * (1 - RIB_UNDER) * 2

    def bottom(x, y, e):
        edge = 0.55 + 0.45 * _held.smooth01(0.0, 0.003, e)
        return mid(x, y) - BLADE_T * edge / 2 - rib_extra(x, y) * RIB_UNDER

    box = (tuple(loop.min(axis=0)), tuple(loop.max(axis=0)))
    me = _held.sheet_mesh(name, sh, mid, thick, box=box, bottom=bottom)
    # stand it on the dump's box floor
    floor = ctx.stage(stage)["box"]["min"][1]
    me.v[:, 2] += floor - me.v[:, 2].min()
    skin = _held.paint_material(name + "Skin", leaf_paint(ctx, length, width, stem_l, loop, seed), box, PX, RELIEF,
                                ROUGHNESS)
    cut = _held.flat_material(name + "Inside", INSIDE[0], INSIDE[1], 300.0, ROUGHNESS)
    return _held.to_object(me, [skin, cut])


# ---------------------------------------------------------------- the wrap

OVERLAP = 1.18  # the blade's half-width over half the roll's circumference: the halves overlap underneath
LAYER_GAP = 0.0045  # studs between the overlapping halves
GATHER = 0.2  # the base end's radius pulled in by this share
GATHER_L = 0.04  # studs of the roll the gather spans
FLARE = 0.007  # studs the open end flares out
FLARE_L = 0.03  # studs it spans
WRAP_SPACING = 0.007
WRAP_EDGE = 0.0028
JAW = 1.15  # the bite's jaw radius over the roll's radius
TOOTH = 0.006  # studs, a tooth scallop's depth
TORN = 0.004  # studs, the bitten meat face's raggedness
TORN_IN = 0.2  # the raggedness fades in over this share of the meat's radius from the face's rim
TOOTH_PITCH = 0.022  # studs between teeth along the jaw
MEAT_RINGS = 18
MEAT_SEG = 40
MEAT_LUMP = 0.07  # the meat's cross-section wobble, a share of its radius
MEAT_BACK = 0.02  # studs the meat stops short of the gathered end
MEAT_PROUD = -0.004  # studs the meat's end sits past the leaf's open end (negative: inside it)
FAT = np.array((228, 210, 180))  # pork belly's rendered fat, 0-255: a dump-free choice beside the WrapFill crust
LEAN_LIFT = 1.9  # the cooked lean inside the slices over the WrapFill colour (the dump's colour is the crust)
SLICE_T = 0.36  # a folded slice's thickness as a share of the meat's radius
CRUMPLE = 0.0016  # studs, the rolled leaf's crumple
FOLDS = 3  # creases where the blade was folded over itself as it was rolled, running a little across the roll
FOLD_H = 0.0028  # studs a crease stands out
FOLD_W = 0.005  # studs, a crease's half-width
FOLD_SLANT = 0.35  # a crease's drift round the roll per stud along it
FOLD_REACH = 0.6  # creases lie within this share of the half-turn from the rib: clear of the halves' overlap, so a
# crease on the inner half never meets the outer
VEIN_WANDER = 0.55  # the lateral veins' spacing varies by up to this share of VEIN_SPACING
CRUST = np.array((-24, -16, -12))  # the charred edge, over the WrapFill colour
SSAMJANG = (122, 52, 30)  # the dab of ssamjang, 0-255
GARLIC = (238, 232, 206)  # a raw garlic sliver
MEAT_ROUGHNESS = 0.5  # grilled pork with a sheen of fat


def _wrap_values(ctx):
    v = _leaf_values(ctx)
    return v, v["Wrap"]


def wrap_outline(ctx, seed):
    v, w = _wrap_values(ctx)
    length, half = w["L"], math.pi * w["R"] * OVERLAP
    noise = _held.Noise(seed + 11)
    n = 60
    pts = []
    for i in range(n + 1):  # +y edge, base to tip
        x = -length / 2 + length * i / n
        pts.append((x, half * (1 + 0.04 * float(noise.signed(x * 60, 1.0)))))
    m = 40
    for i in range(1, m):  # the frilled tip end, +y to -y
        yy = half * (1 - 2 * i / m)
        pts.append((length / 2 - 0.006 * (0.5 + 0.5 * float(noise.signed(yy * FRILL_FREQ, 3.0))), yy))
    for i in range(n + 1):  # -y edge, tip to base
        x = length / 2 - length * i / n
        pts.append((x, -half * (1 + 0.04 * float(noise.signed(x * 60, 2.0)))))
    for i in range(1, m):  # the gathered base end, -y to +y
        yy = -half * (1 - 2 * i / m)
        pts.append((-length / 2 + 0.003 * (0.5 + 0.5 * float(noise.signed(yy * 40, 4.0))), yy))
    arr = np.array(pts)
    return arr if _held_ccw(arr) else arr[::-1]


def _radius(ctx, x, y, seed):
    """The roll's radius at plan (x, y): the -y half tucked inside the +y half where they overlap, gathered at the
    base, flared and frilled at the open end."""
    v, w = _wrap_values(ctx)
    r0, length = w["R"] - BLADE_T, w["L"]
    noise = _held.Noise(seed + 23)
    inner = (y < 0) * _held.smooth01(math.pi * r0 * 0.75, math.pi * r0 * 0.95, np.abs(y)) * LAYER_GAP
    gather = 1 - GATHER * (1 - _held.smooth01(-length / 2, -length / 2 + GATHER_L, x))
    flare = FLARE * _held.smooth01(length / 2 - FLARE_L, length / 2, x)
    frill = 0.003 * _held.smooth01(length / 2 - 0.012, length / 2, x) * noise.signed(y * 90, x * 30)
    crumple = CRUMPLE * noise.signed(x * 45 + 11, y * 45)
    rnd = np.random.default_rng(seed + 41)
    folds = np.zeros_like(np.asarray(x, dtype=np.float64))
    ats = rnd.uniform(-FOLD_REACH, FOLD_REACH, FOLDS) * math.pi * r0
    for at, slant in zip(ats, rnd.uniform(-1, 1, FOLDS) * FOLD_SLANT):
        folds += np.exp(-((y - at - slant * x) / FOLD_W) ** 2) * (0.6 + 0.4 * noise(x * 20 + at * 50, 3.0))
    return (r0 - inner) * gather + flare + frill + crumple + FOLD_H * folds


def _roll(ctx, pts, seed):
    """Plan points with a height (x, y, z) onto the roll: y the arc from the rib (top), z out from the axis.
    Returns Blender coordinates (x, -Roblox z, Roblox y) with the axis at Roblox y = R."""
    v, w = _wrap_values(ctx)
    x, y, z = pts[:, 0], pts[:, 1], pts[:, 2]
    r = _radius(ctx, x, y, seed) + z
    th = y / w["R"]
    up = w["R"] + r * np.cos(th)
    return np.column_stack([x, r * np.sin(th), up])  # Blender y = r sin: Roblox z = -r sin


def _jaw_x(ctx, h, cx, seed):
    """The bite's edge along the roll at horizontal offset h (Roblox z) from the axis: a crescent, deepest over the
    top and bottom, with tooth scallops."""
    v, w = _wrap_values(ctx)
    rj = JAW * w["R"]
    arc = np.sqrt(np.maximum(rj ** 2 - np.asarray(h) ** 2, 0))
    rnd = np.random.default_rng(seed)
    phase = rnd.uniform(0, 2 * math.pi)
    teeth = np.maximum(np.cos(2 * math.pi * np.asarray(h) / TOOTH_PITCH + phase), 0) ** 0.6
    return cx - arc + TOOTH * teeth


def _bite_cx(ctx, share, seed):
    """The jaw centre whose crescent leaves (1 - share) of the roll's length, on average round the roll."""
    v, w = _wrap_values(ctx)
    length = w["L"]
    h = w["R"] * np.sin(np.linspace(0, 2 * math.pi, 200))
    target = length / 2 - share * length
    a, b = -length, 2 * length
    for _ in range(40):
        c = (a + b) / 2
        if np.mean(np.minimum(_jaw_x(ctx, h, c, seed), length / 2)) > target:
            b = c
        else:
            a = c
    return (a + b) / 2


def _plan_bite(ctx, cx, seed, half):
    """The bite as a plan polygon over the unrolled leaf: x beyond the jaw's edge at each arc position y."""
    v, w = _wrap_values(ctx)
    ys = np.linspace(-half * 1.1, half * 1.1, 400)
    h = -w["R"] * np.sin(ys / w["R"])  # the roll's horizontal offset (Roblox z) at arc y, as _roll lays it
    xb = _jaw_x(ctx, h, cx, seed)
    far = w["L"]
    return np.array([(far, ys[0])] + list(zip(xb, ys)) + [(far, ys[-1])])[::-1]


def wrap_objects(ctx, name, stage, share, seed=1):
    v, w = _wrap_values(ctx)
    loop = wrap_outline(ctx, seed)
    half = math.pi * w["R"] * OVERLAP
    cx = _bite_cx(ctx, share, seed + 5) if share > 0 else None
    bites = [_plan_bite(ctx, cx, seed + 5, half)] if share > 0 else []
    sh = _held.Sheet(loop, bites, WRAP_SPACING, edge_step=WRAP_EDGE, seed=seed)
    length = w["L"]

    def mid(x, y):
        return np.zeros_like(x)

    def thick(x, y, e):
        rib = RIB_T * 0.5 * np.clip(1 - (np.abs(y) / (v["RibW"] / 2)) ** 2, 0, 1)
        return BLADE_T * (0.55 + 0.45 * _held.smooth01(0.0, 0.003, e)) + rib

    box = (tuple(loop.min(axis=0)), tuple(loop.max(axis=0)))
    me = _held.sheet_mesh(name + "Leaf", sh, mid, thick, box=box)
    me.transform(lambda p: _roll(ctx, p, seed))
    floor = ctx.stage(stage)["box"]["min"][1]
    lift = floor - me.v[:, 2].min()
    me.v[:, 2] += lift
    paint = leaf_paint(ctx, length, 2 * half, 0.0, loop, seed, outer_under=True)
    skin = _held.paint_material(name + "LeafSkin", paint, box, PX, RELIEF, ROUGHNESS)
    cut = _held.flat_material(name + "LeafInside", INSIDE[0], INSIDE[1], 300.0, ROUGHNESS)
    leaf = _held.to_object(me, [skin, cut])
    meat = _meat(ctx, name + "Fill", cx, seed, lift)
    return leaf, meat


def _meat(ctx, name, cx, seed, lift):
    """Folded grilled pork belly filling the roll: a lumpy log from near the gathered end to the open end, its end
    face (and a bite's face) showing the folded slices' fat and lean layers, the grilled crust, the ssamjang and a
    garlic sliver."""
    v, w = _wrap_values(ctx)
    rm = w["R"] * w["Fill"]
    length = w["L"]
    noise = _held.Noise(seed + 31)
    x0 = -length / 2 + MEAT_BACK
    x1 = length / 2 + MEAT_PROUD
    phi = np.linspace(0, 2 * math.pi, MEAT_SEG, endpoint=False)
    lump = rm * (1 + MEAT_LUMP * noise.signed(np.cos(phi) * 2, np.sin(phi) * 2))
    cy, cz = np.cos(phi) * lump, np.sin(phi) * lump  # (horizontal Roblox z, up from the axis)

    def end_x(hz):
        e = np.full_like(np.asarray(hz, dtype=np.float64), x1)
        return e if cx is None else np.minimum(e, _jaw_x(ctx, hz, cx, seed + 5))

    ring_end = end_x(cy)
    rings = []
    for k in range(MEAT_RINGS + 1):
        t = k / MEAT_RINGS
        x = x0 + (ring_end - x0) * t
        squeeze = 1 - 0.25 * (1 - _held.smooth01(0, 0.15, t))
        rings.append(np.column_stack([x, cy * squeeze, cz * squeeze]))
    me = _held.Mesh(name)
    side_box = ((x0, 0.0), (x1, 2 * math.pi))
    face_box = ((-rm * 1.2, -rm * 1.2), (rm * 1.2, rm * 1.2))
    verts = np.concatenate(rings)
    faces, paints = [], []
    n = MEAT_SEG
    for k in range(MEAT_RINGS):
        for j in range(n):
            a, b = k * n + j, k * n + (j + 1) % n
            faces.append([a, b, b + n, a + n])
            u0, u1 = j / n * 2 * math.pi, (j + 1) / n * 2 * math.pi
            q = [(rings[k][j % n, 0], u0), (rings[k][(j + 1) % n, 0], u1), (rings[k + 1][(j + 1) % n, 0], u1),
                 (rings[k + 1][j % n, 0], u0)]
            paints.append([tuple(_held.box_uv(side_box, _held.BOTTOM, *p)) for p in q])
    me.add(verts, faces, paints, _held.SLOT_SKIN)
    # the end faces: the far (open) end follows the jaw; the base end is flat
    for end, ring, flip in ((1, rings[-1], False), (0, rings[0], True)):
        sh = _held.Sheet(np.column_stack([ring[:, 1], ring[:, 2]]), (), rm / 5, seed=seed + end, keep_outline=True)
        xs = end_x(sh.co[:, 0]) if end else np.full(len(sh.co), x0)
        if end:  # torn, but not at its outline: there it is the log's last ring, so the weld closes the log
            torn = (TORN if cx is not None else 0.0015) * _held.smooth01(0.0, rm * TORN_IN, sh.edge_d)
            xs = xs + torn * noise.signed(sh.co[:, 0] * 120, sh.co[:, 1] * 120)
        base = len(me.v)
        me.v = np.concatenate([me.v, np.column_stack([xs, sh.co[:, 0], sh.co[:, 1]])])
        for tr in sh.tris:
            t = tr[::-1] if flip else tr
            me.faces.append([base + i for i in t])
            me.paint.append([tuple(_held.box_uv(face_box, _held.TOP, *sh.co[i])) for i in t])
            me.slot.append(_held.SLOT_SKIN)
    # (x, horizontal, up) to Blender (x, -horizontal, up + axis height)
    me.transform(lambda p: np.column_stack([p[:, 0], -p[:, 1], p[:, 2] + w["R"] + lift]))
    lean = _finish(ctx, FILL)

    def fn(x, y, side):
        if side == _held.TOP:  # the end face: plan (horizontal, up): folded slices in section
            q = (y + 0.18 * rm * np.sin(x / rm * 1.6) + 0.003 * noise.signed(x * 60, y * 60)) / (rm * SLICE_T)
            f = q % 1.0
            inner = np.clip(np.minimum(f, 1 - f) / 0.5, 0, 1)  # 0 at a slice's grilled faces, 1 at its middle
            band = np.sin(f * math.pi * 2 + 0.8 * noise.signed(x * 30, q * 2))
            fat = _held.smooth01(0.45, 0.8, band) * _held.smooth01(0.25, 0.45, inner)
            cooked = np.clip(lean * LEAN_LIFT, 0, 255) * (0.92 + 0.12 * noise.fbm(x * 300, y * 300, 3))[:, None]
            col = _held.mix(cooked, FAT, fat)
            col = _held.mix(col, lean + CRUST, 1 - _held.smooth01(0.06, 0.28, inner))
            col = col * (0.55 + 0.45 * _held.smooth01(0.0, 0.08, inner))[:, None]  # the seam between slices
            r = np.hypot(x, y) / rm
            col = _held.mix(col, lean + CRUST, _held.smooth01(0.85, 1.0, r))
            dab = np.exp(-(((x - 0.1 * rm) / (0.5 * rm)) ** 2 + ((y - 0.5 * rm) / (0.28 * rm)) ** 2))
            col = _held.mix(col, np.asarray(SSAMJANG, dtype=np.float64), np.clip(dab * 1.6, 0, 1) * (
                0.85 + 0.15 * noise(x * 400, y * 400)))
            sliver = np.exp(-(((x + 0.4 * rm) / (0.26 * rm)) ** 2 + ((y + 0.15 * rm) / (0.09 * rm)) ** 2))
            col = _held.mix(col, np.asarray(GARLIC, dtype=np.float64), np.clip(sliver * 2, 0, 1))
            h = 0.35 + 0.15 * fat + 0.35 * _held.smooth01(0.0, 0.2, inner) - 0.1 * r + 0.3 * dab
        else:  # round the log: the grilled outside of the folded slices
            col = lean + CRUST * (0.6 + 0.6 * noise.fbm(x * 90, y * 3, 3))[:, None]
            col = _held.mix(col, FAT * 0.8, _held.smooth01(0.6, 0.8, noise(
                x * 40, y * 2)) * 0.5)
            h = 0.5 + 0.3 * (noise.fbm(x * 200, y * 6, 3) - 0.5)
        col = col * (0.95 + 0.1 * noise(x * 700, y * 700))[:, None]
        return col / 255.0, h

    mat = _held.paint_material(name + "Meat", fn, {_held.TOP: face_box, _held.BOTTOM: side_box}, 512, RELIEF,
                               MEAT_ROUGHNESS)
    return _held.to_object(_held.weld(me), [mat], recalc=True)
