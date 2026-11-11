"""DJ HEADSET (HEAD): over-ear studio headphones, three meshes.

HeadsetBody (colour map; uniform roughness and metalness, the dumped Hood plastic): the headband, a rounded arch that
thins toward its ends, and the two closed cups, each a rounded drum with a dished outer face. HeadsetCushion (colour
map and a baked leatherette-grain normal map; uniform roughness, the dumped Wool): the padding under the band, a rounded strip with soft ends, and an ear
cushion on each cup, a pillowed ring with a hole for the ear. HeadsetSteel (colour map; uniform metalness and
roughness, the dumped Stainless): the yoke arch over each cup with a pivot screw at each end, the slider joining it to
the band, and the ring on each cup's face.

Modelled in item units (the head's frame: x right, y up, front at -Z), converted to Blender studs at the end."""
import math

from mathutils import Vector as V

from items import _hat_kit as kit
from lib import materials
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS

BODY_NAME, CUSHION_NAME, STEEL_NAME = "HeadsetBody", "HeadsetCushion", "HeadsetSteel"
BAND_STEPS, PAD_STEPS, YOKE_STEPS = 40, 20, 28
BAND_END_THIN = 0.2  # the band is this fraction thinner at its ends
CUP_SEGMENTS, RING_SEGMENTS = 44, 44
YOKE_WIDTH = 0.032  # the yoke arch's radial width
SCREW_R, SCREW_OUT = 0.026, YOKE_WIDTH / 2  # a screw stands to the yoke's outer edge
FERRULE = (0.05, 0.1, 0.06)  # the slider's section: x, (y unused: its length follows the band end and the yoke), z
CUSHION_HOLE = 0.12  # the ear hole's radius in the cushion
PAD_STITCH_R = 0.003
# surfaces: the plastic body a soft value mottle; the cushions a leatherette grain (fine noise, baked to the normal
# map) with a mottle; the steel a brushed streak along the band (stretched noise in the colour map)
BODY_MOTTLE = (6.0, 0.12)
CUSHION_GRAIN = (260.0, 0.35, 0.004)  # scale, bump strength, distance
CUSHION_MOTTLE = (8.0, 0.1)
STEEL_BRUSH = (40.0, 0.07, (0.15, 1.0, 1.0))  # scale, value amount, stretch (studs: x is across the head)
FACE_PLATE = (0.5, 0.035)  # the raised plate on each cup's face: radius over the cup's, rise over the cup's length

DETAILS = (
    ("right cup and yoke", (0.58, -0.5, 0.0), 0.7, 70, 15),
    ("cushion", (0.45, -0.55, 0.0), 0.55, -75, 10),
    ("band and slider", (0.5, -0.33, 0.0), 0.5, 60, 25),
    ("band top and pad", (0.0, 0.0, 0.0), 0.9, 10, 40),
)


def build(ctx):
    pcs = kit.pieces_by_name(ctx)
    band, pad, yoke, cup, cushion, ring = (pcs[n][0] for n in ("Band", "Pad", "Yoke", "Cup", "Cushion", "Ring"))
    hood, wool, steel = ctx.material(band["finish"]), ctx.material(pad["finish"]), ctx.material(yoke["finish"])
    kit.vary_value(hood, *BODY_MOTTLE, detail=2.0)
    g_scale, g_strength, g_dist = CUSHION_GRAIN
    materials.noise_bump(wool, scale=g_scale, strength=g_strength, distance=g_dist)
    kit.vary_value(wool, *CUSHION_MOTTLE, detail=3.0)
    b_scale, b_amount, b_stretch = STEEL_BRUSH
    kit.vary_value(steel, b_scale, b_amount, detail=6.0, stretch=b_stretch)

    # the band's circle: centre and radius from the Band blocks (their centres lie on it, chords just inside)
    arc_c = _arc_centre(ctx)
    cup_x = cup["cf"]["pos"][0]
    cup_c = V((0, cup["cf"]["pos"][1], 0))
    cup_len, cup_r = cup["size"][0], cup["size"][1] / 2
    inner_x = cup_x - cup_len / 2

    body, cush, stl = kit.MB(), kit.MB(), kit.MB()
    # ---- band and padding
    band_r = _mid_radius(pcs["Band"], arc_c)
    a_lo, a_hi = _arc_span(pcs["Band"], arc_c)
    _arc_strip(body, arc_c, band_r, a_lo, a_hi, band["size"][1], band["size"][2], BAND_STEPS, thin=BAND_END_THIN)
    pad_r = _mid_radius(pcs["Pad"], arc_c)
    p_lo, p_hi = _arc_span(pcs["Pad"], arc_c)
    _arc_strip(cush, arc_c, pad_r, p_lo, p_hi, pad["size"][1], pad["size"][2], PAD_STEPS, round_ends=True)

    # ---- the two sides
    for sgn in (1, -1):
        origin = V((sgn * inner_x, cup_c.y, 0))
        axis = V((sgn, 0, 0))
        thetas = kit.even_thetas(CUP_SEGMENTS)
        # cup: a rounded drum from the inner rim (h = 0) to the dished outer face (h = cup length)
        L = cup_len
        pr, rise = FACE_PLATE
        drum = [(0.0, 0.0), (cup_r * 0.92, 0.0), (cup_r, L * 0.1), (cup_r, L * 0.72), (cup_r * 0.97, L * 0.9),
                (cup_r * 0.9, L * 0.98), (cup_r * 0.8, L), (cup_r * 0.72, L * 0.98), (cup_r * 0.7, L * 0.93),
                (cup_r * (pr + 0.04), L * 0.92), (cup_r * pr, L * (0.92 + rise)), (cup_r * pr * 0.9, L * (0.93 + rise)),
                (0.0, L * (0.93 + rise))]
        # the face: dished inside the steel ring, with a raised plate at its centre (chamfered by the smoothing)
        kit.revolve(body, kit.chaikin(drum[:-4], 1) + drum[-4:], thetas, origin=origin, axis=axis, e1=V((0, 1, 0)), mat=0)
        # ear cushion: a pillowed ring on the cup's inner side
        c_len = cushion["size"][0]
        c_out = cushion["size"][1] / 2
        c_origin = V((sgn * (cushion["cf"]["pos"][0] - c_len / 2), cup_c.y, 0))
        loop = [(CUSHION_HOLE, c_len * 0.5), (CUSHION_HOLE + 0.012, c_len * 0.12), (CUSHION_HOLE + 0.04, 0.0),
                (c_out * 0.82, -0.003), (c_out * 0.97, c_len * 0.18), (c_out, c_len * 0.5), (c_out * 0.96, c_len * 0.85),
                (c_out * 0.85, c_len), (CUSHION_HOLE + 0.03, c_len * 0.98), (CUSHION_HOLE + 0.006, c_len * 0.85)]
        kit.revolve(cush, kit.chaikin(loop, 1, closed=True), thetas, origin=c_origin, axis=axis, e1=V((0, 1, 0)),
                    mat=0, closed=True)
        # steel: the ring on the cup face
        ring_x = sgn * ring["cf"]["pos"][0]
        ring_axial, ring_rad = ring["size"][1], ring["size"][0]
        ring_c = _ring_radius(pcs["Ring"], cup_c, sgn) + 0.0
        rp, ru = [], []
        for k in range(RING_SEGMENTS):
            t = 2 * math.pi * k / RING_SEGMENTS
            rp.append(V((ring_x, cup_c.y + ring_c * math.cos(t), ring_c * math.sin(t))))
            ru.append(V((1, 0, 0)))
        kit.sweep(stl, rp, ru, kit.rounded_rect(ring_rad, ring_axial, 0.4, 3), mat=0, closed=True)
        # steel: the yoke arch over the cup, a screw at each end
        yx = sgn * yoke["cf"]["pos"][0]
        yoke_t = yoke["size"][0]
        yoke_r = yoke["size"][2] / 2 - YOKE_WIDTH / 2  # the arch's centre radius: its outer edge is the dumped half length
        yp, yu = [], []
        for k in range(YOKE_STEPS + 1):
            b = math.pi * k / YOKE_STEPS
            yp.append(V((yx, cup_c.y + yoke_r * math.sin(b), yoke_r * -math.cos(b))))
            yu.append(V((1, 0, 0)))
        kit.sweep(stl, yp, yu, kit.rounded_rect(YOKE_WIDTH, yoke_t, 0.4, 3), mat=0)
        for zs in (-1, 1):
            z0 = zs * yoke_r
            sp = [V((yx, cup_c.y, z0 + zs * d)) for d in (-0.016, 0.0, SCREW_OUT * 0.6, SCREW_OUT)]
            kit.sweep(stl, sp, [V((0, 1, 0))] * 4, kit.circle_section(SCREW_R, 14), mat=0, scales=[0.6, 1.0, 1.0, 0.55])
        # steel: the slider from the band's end up to the yoke's top
        a_end = a_lo if sgn > 0 else a_hi
        bx = arc_c.x + band_r * math.cos(a_end)
        by = arc_c.y + band_r * math.sin(a_end)
        top_y = cup_c.y + yoke_r + YOKE_WIDTH / 2
        mid_y = (by - 0.015 + top_y) / 2
        sp = [V((sgn * abs(bx), y, 0)) for y in (by - 0.03, mid_y, cup_c.y + yoke_r - 0.008)]
        fx, fy, fz = FERRULE
        kit.sweep(stl, sp, [V((0, 0, 1))] * 3, kit.rounded_rect(fx, fz, 0.35, 3), mat=0)

    objs = []
    hb, wb, sb = (m.node_tree.nodes["Principled BSDF"] for m in (hood, wool, steel))
    for name, mb_, mat, bsdf in ((BODY_NAME, body, hood, hb), (CUSHION_NAME, cush, wool, wb), (STEEL_NAME, stl, steel, sb)):
        o = kit.to_object(ctx, name, mb_, [mat])
        maps = (MAP_COLOR, MAP_NORMAL) if name == CUSHION_NAME else (MAP_COLOR,)  # only the grain needs relief
        objs.append(ctx.tag(o, KIND_TEXTURED, maps=maps, uniform={MAP_ROUGHNESS: bsdf.inputs["Roughness"].default_value,
                                                       MAP_METALNESS: bsdf.inputs["Metallic"].default_value}))
    return objs


def _arc_centre(ctx):
    """The band's circle centre: the Pad and Band arcs share the Band's p (0, -0.5): the block centres sit on a circle
    about it, found as the point on the x = 0 axis equidistant from the two outermost blocks and the top."""
    blocks = [p for p in ctx.worn_pieces() if p["name"] == "Band"]
    left = max(blocks, key=lambda p: p["cf"]["pos"][0])
    top = max(blocks, key=lambda p: p["cf"]["pos"][1] if abs(p["cf"]["pos"][0]) < 0.3 else -9)
    lx, ly = left["cf"]["pos"][0], left["cf"]["pos"][1]
    ty = top["cf"]["pos"][1]
    # a circle through (lx, ly), (-lx, ly) and (0, ty): centre (0, c) with lx^2 + (ly - c)^2 = (ty - c)^2
    c = (lx * lx + ly * ly - ty * ty) / (2 * (ly - ty))
    return V((0, c, 0))


def _mid_radius(blocks, centre):
    return sum(math.hypot(p["cf"]["pos"][0] - centre.x, p["cf"]["pos"][1] - centre.y) for p in blocks) / len(blocks)


def _arc_span(blocks, centre):
    angs = sorted(math.atan2(p["cf"]["pos"][1] - centre.y, p["cf"]["pos"][0] - centre.x) for p in blocks)
    step = (angs[-1] - angs[0]) / (len(angs) - 1)
    return angs[0] - step / 2, angs[-1] + step / 2


def _ring_radius(blocks, cup_c, sgn):
    return sum(math.hypot(p["cf"]["pos"][1] - cup_c.y, p["cf"]["pos"][2]) for p in blocks) / len(blocks)


def _arc_strip(mb, centre, r, a_lo, a_hi, thick, width, steps, thin=0.0, round_ends=False):
    """A rounded strip along an arc in the XY plane: thick radially, width along z. The ends are cut flat, thinned by
    `thin` toward them, or (round_ends) rounded off."""
    path, ups, scales = [], [], []
    mid = (a_lo + a_hi) / 2
    half = (a_hi - a_lo) / 2
    for k in range(steps + 1):
        a = a_lo + (a_hi - a_lo) * k / steps
        path.append(V((centre.x + r * math.cos(a), centre.y + r * math.sin(a), 0)))
        ups.append(V((0, 0, 1)))
        scales.append(1.0 - thin * (abs(a - mid) / half) ** 2)
    if round_ends:
        es = kit.end_scales(steps + 1, 0, 3)
        scales = [min(a, b) for a, b in zip(scales, es)]
    kit.sweep(mb, path, ups, kit.rounded_rect(thick, width, 0.38, 3), mat=0, scales=scales)
