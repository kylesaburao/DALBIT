"""plate_black_stoneware: a hand-thrown black stoneware plate. One turned body (a flat well at the parts' height where
food sits, a rim rising to a raised unglazed lip, an outer wall carrying the thrower's fine ridges, a trimmed foot ring
round a shallow recessed base) with a slight throwing wobble in rim height and outline.
Painted per texel:
  colour: the Stoneware glaze, darker where it pools thick in the well and paler where it thins over the rim, with
          clustered paler oil-spot specks and dark iron specks; it breaks to StonewareClay softly where it thins at the
          rim and rolls into a darker bead at the glaze line; the dumped Edge (rim lip), the outer wall above that
          wavering line and the foot are bare StonewareClay with grog specks and a darker flashing by the glaze;
  normal: the throwing rings across the well (the well stays geometrically flat, so they live only here), the glaze's
          orange-peel, the raised glaze bead and the clay's grit. Why: the glaze's sheen has to break over the rings and
          the grit has to read as tooth, which geometry at that scale cannot carry;
  roughness: pooled glaze satin, thin glaze matte, bare clay rough. Why: glaze against raw clay reads by sheen first.
Metalness is one value (the glaze's), a uniform swatch. One mesh, StonewarePlate."""
import math

import numpy as np

from items import _plate_kit as kit
from lib import geometry
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS

MESH_NAME = "StonewarePlate"
SEGMENTS = 112
CHAIKIN_PASSES = 2
SIMPLIFY = 0.0005
STEP = 0.03  # item units between profile points
WALL_STEP = 0.0035  # finer over the outer wall, for the throwing ridges
WALL = (0.46, 0.022, 0.06)  # the outer wall: radius beyond, heights between (item units)
RIDGE_PERIOD, RIDGE_AMP = 0.009, 0.0011  # item units of height between ridges; studs of their relief
WOBBLE_H, WOBBLE_R = 0.0035, 0.004  # studs of throwing wobble (height, radius)
GLAZE_LINE = 0.052  # item units: where the glaze stops on the outer wall
GLAZE_LINE_VARY = 0.012
SEED = 23
BUMP = (1.0, 0.0025)  # bump strength, studs of relief over the height map's full range

WELL_TOP = 0.0655  # Well: centre 0.043 + half height 0.0225
RIM_TOP = 0.075
LIP_TOP = 0.081  # the Edge ring's top
LIP_FROM = 0.457  # item units: where the raw lip starts
FOOT_R = 0.3
POLY = [(0, WELL_TOP), (0.3, WELL_TOP), (0.4, WELL_TOP), (0.425, WELL_TOP), (0.437, 0.071), (0.447, RIM_TOP),
        (0.457, RIM_TOP), (0.462, 0.0795), (0.47, LIP_TOP), (0.49, LIP_TOP), (0.499, 0.0785), (0.5, 0.074),
        (0.5, 0.058), (0.495, 0.047), (0.483, 0.038), (0.472, 0.03), (0.468, 0.0235), (0.46, 0.0205), (0.4, 0.0205),
        (0.31, 0.0205), (0.3, 0.016), (0.298, 0.004), (0.29, 0), (0.27, 0), (0.262, 0.0035), (0.255, 0.0055),
        (0.15, 0.006), (0, 0.0065)]

DETAILS = (
    ("rim lip, three-quarter", (0.42, 0.07, 0.2), 0.3, 35, 40),
    ("rim edge, low", (0.0, 0.05, -0.5), 0.3, 0, 12),
    ("foot, underside", (0.25, 0.01, 0.1), 0.5, 0, -60),
    ("top, whole", (0.0, 0.06, 0.0), 1.1, 0, 89),
)


def _maps(ctx, grid, u):
    glaze, clay = kit.rgb01(ctx, "Stoneware"), kit.rgb01(ctx, "StonewareClay")
    g_rough, c_rough = kit.finish_surface(ctx, "Stoneware")[0], kit.finish_surface(ctx, "StonewareClay")[0]
    x, y, r, h, th = grid["x"], grid["y"], grid["r"] / u, grid["h"] / u, grid["theta"]
    shape = x.shape
    wob = kit.value_noise(np.cos(th) * 1.5 + 5, np.sin(th) * 1.5 + 5, 1.0, SEED)  # round the plate, wraps cleanly
    wob2 = kit.value_noise(np.cos(th) * 4 + 9, np.sin(th) * 4 + 9, 1.0, SEED + 1)
    on_top = h > 0.06
    # bare clay: the rim lip (top, and the wall down to a wavering glaze line) and the foot ring and base
    lip_start = LIP_FROM + 0.004 * (wob2 - 0.5)
    line = GLAZE_LINE + GLAZE_LINE_VARY * (wob - 0.5) * 2
    raw_lip = (r > lip_start) & (h > 0.07) | ((r > 0.485) & (h > line))
    raw_foot = (h < 0.0215) & (r < FOOT_R + 0.004 * (wob2 - 0.5)) & (~on_top)
    raw = np.where(raw_lip | raw_foot, 1.0, 0.0)
    # distance (item units) to the glaze's edge, on the glazed side
    d_lip = np.minimum(np.abs(r - lip_start), np.abs(h - line)) * (r > 0.44)
    soft = kit.smoothstep(0.012, 0.0, np.where(raw > 0, 0.0, d_lip)) * (r > 0.44) * (1 - raw)
    bead = kit.smoothstep(0.004, 0.0, np.abs(h - line) - 0.001) * (r > 0.485) * (1 - raw)  # the glaze rolls at its edge
    flash = kit.smoothstep(0.014, 0.0, np.abs(h - line)) * (r > 0.485) * raw  # the clay toasted by the glaze edge
    ix, iy = np.floor(x / 0.006), np.floor(y / 0.006)
    white = kit.hash3(ix, iy, np.floor(h * u / 0.006), SEED)  # per-texel noise for specks and tooth
    grit = kit.hash3(np.floor(x / 0.003), np.floor(y / 0.003), np.floor(h * u / 0.003), SEED + 7)
    pool = kit.value_noise(x, y, 2.2, SEED + 2) - 0.5
    pool2 = kit.value_noise(x, y, 7.0, SEED + 3) - 0.5
    thick = np.clip(kit.smoothstep(0.42, 0.2, r) * on_top * 0.8 + 0.25 * pool, 0, 1)  # glaze pooled in the well
    thin = kit.smoothstep(0.425, 0.455, r) * (h > 0.068)  # glaze thinning over the rim's rise
    spots = kit.smoothstep(0.55, 0.75, kit.value_noise(x, y, 5.0, SEED + 8)) * (white < 0.06) * on_top  # oil-spot clusters, in the well
    g = np.broadcast_to(glaze, shape + (3,)) * (1.0 + 0.16 * pool + 0.08 * pool2 - 0.12 * thick + 0.14 * thin)[..., None]
    g = g * (1.0 - 0.18 * (white > 0.965) + 0.12 * (white < 0.012) + 0.3 * spots)[..., None]
    g = g * (1.0 - 0.18 * bead)[..., None]
    c = np.broadcast_to(clay, shape + (3,)) * (1.0 + 0.18 * (pool2 * 2) + 0.18 * (white - 0.5))[..., None]
    c = c * (1.0 - 0.25 * (white > 0.93) + 0.2 * (grit > 0.97) - 0.18 * flash)[..., None]  # pores, grog, flashing
    col = kit.mix(g, c, np.clip(raw + 0.4 * soft, 0, 1))
    # height: throwing rings across the well, orange-peel in the glaze, grit in the clay, the glaze bead
    rings = kit.turning_rings(r, THROW_PERIOD, SEED + 9, 0.6) * on_top * kit.smoothstep(0.43, 0.38, r)
    peel = kit.value_noise(x, y, 160.0, SEED + 10) - 0.5
    height = (0.5 + 0.12 * rings + 0.05 * peel * (1 - raw) + 0.12 * bead + 0.14 * (grit - 0.5) * raw
              - 0.06 * (white > 0.93) * raw)
    rough = g_rough - 0.22 * thick + 0.05 * thin
    rough = rough + (c_rough - rough) * np.clip(raw + 0.4 * soft, 0, 1)
    return np.clip(col, 0, 1), np.clip(height, 0, 1), np.clip(rough, 0, 1)


THROW_PERIOD = 0.035  # item units between the throwing rings across the well


def _profile():
    pts = kit.simplify(kit.chaikin(POLY, CHAIKIN_PASSES), SIMPLIFY)

    def step(r, h):
        return WALL_STEP if (r > WALL[0] and WALL[1] < h < WALL[2]) else STEP

    return kit.densify(pts, step)


def build(ctx):
    u = ctx.unit
    prof = [(r * u, h * u) for r, h in _profile()]

    def outline(theta, r, h):
        w = float(kit.smoothstep(0.38 * u, 0.46 * u, r))
        upper = 1.0 if h > 0.035 * u else 0.0
        ridge = 0.0
        if r > WALL[0] * u and WALL[1] * u < h < WALL[2] * u:
            fade = float(kit.smoothstep(WALL[1] * u, WALL[1] * u + 0.008 * u, h)
                         * kit.smoothstep(WALL[2] * u, WALL[2] * u - 0.008 * u, h))
            ridge = RIDGE_AMP * fade * math.sin(2 * math.pi * h / (RIDGE_PERIOD * u) + 0.4 * math.sin(3 * theta))
        return (WOBBLE_R * w * math.sin(2 * theta + 0.7) + ridge,
                w * (WOBBLE_H * math.sin(2 * theta + 0.7 + 1.1) + 0.5 * WOBBLE_H * math.sin(5 * theta + 0.3)) * upper)

    plate = kit.Plate(MESH_NAME, prof, SEGMENTS, outline=outline)
    body = plate.obj
    body.data.name = MESH_NAME
    col, height, rough = _maps(ctx, plate.pixel_grid(), u)
    mat = kit.textured_material(ctx.material("Stoneware"), "StonewareGlaze", kit.make_image(MESH_NAME + "ColorWork", col),
                                kit.make_gray(MESH_NAME + "HeightWork", height), BUMP,
                                kit.make_gray(MESH_NAME + "RoughWork", rough))
    body.data.materials.append(mat)
    geometry.apply_modifiers(body)
    plate.assign_uvs()
    metal = kit.finish_surface(ctx, "Stoneware")[1]
    ctx.tag(body, KIND_TEXTURED, maps=(MAP_COLOR, MAP_NORMAL, MAP_ROUGHNESS), uniform={MAP_METALNESS: metal})
    return [body]
