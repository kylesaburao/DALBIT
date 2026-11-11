"""plate_black_stoneware: a hand-thrown black stoneware plate. One turned body (a flat well at the parts' height where
food sits, a rim rising to a raised unglazed lip, a foot) with a slight throwing wobble in rim height and outline.
Colour (painted per texel): the matte Stoneware glaze with soft pooling and iron specks, thinning toward StonewareClay
where it breaks on the rim and the glaze line; the dumped Edge (rim lip), the outer wall above a wavering glaze line and
the Foot are bare StonewareClay with a grained tooth. Roughness and metalness are one value each (the glaze's), so both
are uniform swatches. One mesh, StonewarePlate."""
import math

import numpy as np

from items import _plate_kit as kit
from lib import geometry
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

MESH_NAME = "StonewarePlate"
SEGMENTS = 112
CHAIKIN_PASSES = 2
SIMPLIFY = 0.0005
STEP = 0.03  # item units between profile points
WOBBLE_H, WOBBLE_R = 0.0035, 0.004  # studs of throwing wobble (height, radius)
GLAZE_LINE = 0.052  # item units: where the glaze stops on the outer wall
GLAZE_LINE_VARY = 0.012
SEED = 23

WELL_TOP = 0.0655  # Well: centre 0.043 + half height 0.0225
RIM_TOP = 0.075
LIP_TOP = 0.081  # the Edge ring's top
LIP_FROM = 0.457  # item units: where the raw lip starts
FOOT_R = 0.3
POLY = [(0, WELL_TOP), (0.3, WELL_TOP), (0.4, WELL_TOP), (0.425, WELL_TOP), (0.437, 0.071), (0.447, RIM_TOP),
        (0.457, RIM_TOP), (0.462, 0.0795), (0.47, LIP_TOP), (0.49, LIP_TOP), (0.499, 0.0785), (0.5, 0.074),
        (0.5, 0.058), (0.495, 0.047), (0.483, 0.038), (0.472, 0.03), (0.468, 0.0235), (0.46, 0.0205), (0.4, 0.0205),
        (0.31, 0.0205), (0.3, 0.016), (0.298, 0.004), (0.29, 0), (0.15, 0), (0, 0)]

DETAILS = (
    ("rim lip, three-quarter", (0.42, 0.07, 0.2), 0.3, 35, 40),
    ("rim edge, low", (0.0, 0.05, -0.5), 0.3, 0, 12),
    ("foot, underside", (0.25, 0.01, 0.1), 0.5, 0, -60),
    ("top, whole", (0.0, 0.06, 0.0), 1.1, 0, 89),
)


def _colour(ctx, grid, u):
    glaze, clay = kit.rgb01(ctx, "Stoneware"), kit.rgb01(ctx, "StonewareClay")
    x, y, r, h, th = grid["x"], grid["y"], grid["r"] / u, grid["h"] / u, grid["theta"]
    shape = x.shape
    wob = kit.value_noise(np.cos(th) * 1.5 + 5, np.sin(th) * 1.5 + 5, 1.0, SEED)  # round the plate, wraps cleanly
    wob2 = kit.value_noise(np.cos(th) * 4 + 9, np.sin(th) * 4 + 9, 1.0, SEED + 1)
    on_top = h > 0.06
    # bare clay: the rim lip (top, and the wall down to a wavering glaze line) and the foot
    lip_start = LIP_FROM + 0.004 * (wob2 - 0.5)
    line = GLAZE_LINE + GLAZE_LINE_VARY * (wob - 0.5) * 2
    raw_lip = (r > lip_start) & (h > 0.07) | ((r > 0.485) & (h > line))
    raw_foot = (h < 0.0215) & (r < FOOT_R + 0.004 * (wob2 - 0.5)) & (~on_top)
    raw = np.where(raw_lip | raw_foot, 1.0, 0.0)
    # the glaze thins to clay where it breaks: a soft band round the bare areas
    d_lip = np.minimum(np.abs(r - lip_start), np.abs(h - line)) * (r > 0.44)
    soft = kit.smoothstep(0.012, 0.0, np.where(raw > 0, 0.0, d_lip)) * (r > 0.44) * (1 - raw)
    ix, iy = np.floor(x / 0.006), np.floor(y / 0.006)
    white = kit.hash3(ix, iy, np.floor(h / 0.006), SEED)  # per-texel noise for specks and tooth
    pool = kit.value_noise(x, y, 2.2, SEED + 2) - 0.5
    pool2 = kit.value_noise(x, y, 7.0, SEED + 3) - 0.5
    g = np.broadcast_to(glaze, shape + (3,)) * (1.0 + 0.16 * pool + 0.08 * pool2)[..., None]
    g = g * (1.0 - 0.18 * (white > 0.965) + 0.12 * (white < 0.012))[..., None]  # iron specks and bright flecks
    c = np.broadcast_to(clay, shape + (3,)) * (1.0 + 0.18 * (pool2 * 2) + 0.18 * (white - 0.5))[..., None]
    c = c * (1.0 - 0.25 * (white > 0.93))[..., None]  # pores
    col = kit.mix(g, c, np.clip(raw + 0.4 * soft, 0, 1))
    return np.clip(col, 0, 1)


def build(ctx):
    u = ctx.unit
    pts = kit.simplify(kit.chaikin(POLY, CHAIKIN_PASSES), SIMPLIFY)
    pts = kit.densify(pts, lambda r, h: STEP)
    prof = [(r * u, h * u) for r, h in pts]

    def outline(theta, r, h):
        w = float(kit.smoothstep(0.38 * u, 0.46 * u, r))
        upper = 1.0 if h > 0.035 * u else 0.0
        return (WOBBLE_R * w * math.sin(2 * theta + 0.7),
                w * (WOBBLE_H * math.sin(2 * theta + 0.7 + 1.1) + 0.5 * WOBBLE_H * math.sin(5 * theta + 0.3)) * upper)

    plate = kit.Plate(MESH_NAME, prof, SEGMENTS, outline=outline)
    body = plate.obj
    body.data.name = MESH_NAME
    img = kit.make_image(MESH_NAME + "ColorWork", _colour(ctx, plate.pixel_grid(), u))
    body.data.materials.append(kit.painted_material(ctx.material("Stoneware"), "StonewareGlaze", img))
    geometry.apply_modifiers(body)
    plate.assign_uvs()
    rough, metal = kit.finish_surface(ctx, "Stoneware")
    ctx.tag(body, KIND_TEXTURED, uniform={MAP_METALNESS: metal, MAP_ROUGHNESS: rough})
    return [body]
