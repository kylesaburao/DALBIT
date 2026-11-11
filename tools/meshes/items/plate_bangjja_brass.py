"""plate_bangjja_brass: a hand-forged bangjja brass plate. One turned body with the gold plate's form (a flat well at the
parts' height where food sits, a broad rounded rim, a small foot), two fine turned grooves in the well, and the rim,
outer wall and underside beaten with hammer facets (Voronoi dimples displaced along the surface; the well stays flat).
Colour (painted per texel, same field as the geometry): Brass, darker BrassShade in each facet's hollow, the dumped
Lines as two turned rings and the dumped Dimples as eight dark hammer marks in the well. Roughness and metalness are one
value each (the Brass finish's), so both are uniform swatches. One mesh, BangjjaPlate."""
import math

import bpy
import numpy as np

from items import _plate_kit as kit
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

MESH_NAME = "BangjjaPlate"
SEGMENTS = 160
CHAIKIN_PASSES = 2
SIMPLIFY = 0.0006  # item units: points closer than this to their neighbours' chord are dropped
FINE_STEP, COARSE_STEP = 0.018, 0.08  # item units between profile points where the plate is hammered / flat
HAMMER_FROM, HAMMER_FULL = 0.40, 0.44  # item units of radius over which the hammering fades in
HAMMER_CELL = 0.06  # studs between hammer marks
HAMMER_DEPTH = 0.0075  # studs
GROOVE_DEPTH, GROOVE_HALF = 0.0022, 0.007  # item units of a turned groove
RIM_WOBBLE = 0.004  # studs: the hand-beaten rim's lift, 3 lobes round
SEED = 11

WELL_TOP = 0.06
RIM_TOP = 0.0755
POLY = [(0, WELL_TOP), (0.3, WELL_TOP), (0.395, WELL_TOP), (0.425, WELL_TOP), (0.437, 0.0705), (0.452, RIM_TOP),
        (0.475, RIM_TOP), (0.497, RIM_TOP - 0.002), (0.508, 0.066), (0.508, 0.054), (0.496, 0.043),
        (0.478, 0.035), (0.473, 0.026), (0.47, 0.02), (0.4, 0.02), (0.31, 0.02), (0.3, 0.016), (0.29, 0.004),
        (0.28, 0), (0.15, 0), (0, 0)]

DETAILS = (
    ("rim facets", (0.42, 0.06, 0.2), 0.3, 35, 40),
    ("rim edge, low", (0.0, 0.05, -0.5), 0.3, 0, 12),
    ("well, turned lines", (0.25, 0.06, 0.15), 0.55, 0, 82),
    ("top, whole", (0.0, 0.06, 0.0), 1.1, 0, 89),
)


def _pieces(ctx, name):
    return [p for p in ctx.worn_pieces() if p["name"] == name]


def _profile(ctx):
    """The dumped Lines' radii cut the turned grooves; the profile is in item units."""
    pts = kit.simplify(kit.chaikin(POLY, CHAIKIN_PASSES), SIMPLIFY)
    radii = sorted({round(math.hypot(p["cf"]["pos"][0], p["cf"]["pos"][2]), 3) for p in _pieces(ctx, "Line")})
    # the Line pieces are polygon blocks, so their centres sit at the apothem; the ring's radius is the outer one's
    ring_r = [radii[0], radii[-1]]
    out = []
    for a, b in zip(pts, pts[1:]):
        out.append(a)
        if abs(a[1] - WELL_TOP) < 1e-9 and abs(b[1] - WELL_TOP) < 1e-9:
            for r0 in ring_r:
                if a[0] < r0 - GROOVE_HALF and b[0] > r0 + GROOVE_HALF:
                    out += [(r0 - GROOVE_HALF, WELL_TOP), (r0, WELL_TOP - GROOVE_DEPTH), (r0 + GROOVE_HALF, WELL_TOP)]
    out.append(pts[-1])

    def step(r, h):
        return FINE_STEP if (r > HAMMER_FROM or (h < 0.03 and r > 0.3)) else COARSE_STEP

    return kit.densify(out, step), ring_r


def _facets(x, y, z, seed=SEED):
    """Hammer depth 0..1 at points (studs), and a per-facet tone 0..1."""
    f1, _, ident = kit.voronoi(x, y, z, HAMMER_CELL, seed)
    bowl = 1.0 - kit.smoothstep(0.12, 0.62, f1)
    return bowl * (0.55 + 0.45 * ident), ident


def _colour(ctx, grid, ring_r, rim_top, u):
    brass, shade = kit.rgb01(ctx, "Brass"), kit.rgb01(ctx, "BrassShade")
    x, y, r, h = grid["x"], grid["y"], grid["r"], grid["h"]
    depth, tone = _facets(x, y, h)
    on_top = h > 0.05 * u
    rim = kit.smoothstep(HAMMER_FROM * u, HAMMER_FULL * u, r)
    shape = (0.25 + 0.75 * rim)  # the well's facets are faint: colour only
    col = np.broadcast_to(brass, x.shape + (3,)).copy()
    col = col * (1.0 + 0.09 * (tone - 0.5))[..., None]
    col = kit.mix(col, np.broadcast_to(shade, col.shape), np.clip(0.5 * depth * shape, 0, 1))
    # the crests of the rim catch wear: a touch lighter
    col = col * (1.0 + 0.07 * (kit.smoothstep(0.44 * u, 0.5 * u, r) * (h > 0.06 * u)))[..., None]
    # turned lines in the well
    for r0 in ring_r:
        w = 0.012 * u
        m = kit.smoothstep(w * 0.9, w * 0.25, np.abs(r - r0 * u)) * on_top
        col = kit.mix(col, np.broadcast_to(shade, col.shape), m * 0.85)
    # the dumped Dimples as hammer marks in the well
    for p in _pieces(ctx, "Dimple"):
        cx, cy = p["cf"]["pos"][0] * u, -p["cf"]["pos"][2] * u
        rad = p["size"][1] / 2 * u
        d = np.hypot(x - cx, y - cy)
        m = kit.smoothstep(rad, rad * 0.55, d) * on_top
        col = kit.mix(col, np.broadcast_to(shade, col.shape), m * 0.8)
    return np.clip(col, 0, 1)


def build(ctx):
    u = ctx.unit
    prof_item, ring_r = _profile(ctx)
    prof = [(r * u, h * u) for r, h in prof_item]

    def bump(x, y, r, h):
        w = float(kit.smoothstep(HAMMER_FROM * u, HAMMER_FULL * u, r))
        if w <= 0.0:
            return 0.0
        d, _ = _facets(np.array([x]), np.array([y]), np.array([h]))
        return -HAMMER_DEPTH * w * float(d[0])

    def outline(theta, r, h):
        w = float(kit.smoothstep(HAMMER_FROM * u, 0.5 * u, r))
        return 0.0, RIM_WOBBLE * w * math.sin(3 * theta + 1.0) * (1.0 if h > 0.035 * u else 0.0)

    plate = kit.Plate(MESH_NAME, prof, SEGMENTS, outline=outline, bump=bump)
    body = plate.obj
    body.data.name = MESH_NAME
    grid = plate.pixel_grid()
    img = kit.make_image(MESH_NAME + "ColorWork", _colour(ctx, grid, ring_r, RIM_TOP, u))
    body.data.materials.append(kit.painted_material(ctx.material("Brass"), "BangjjaBrass", img))
    geometry_apply(body)
    plate.assign_uvs()
    rough, metal = kit.finish_surface(ctx, "Brass")
    ctx.tag(body, KIND_TEXTURED, uniform={MAP_METALNESS: metal, MAP_ROUGHNESS: rough})
    return [body]


def geometry_apply(obj):
    from lib import geometry
    geometry.apply_modifiers(obj)
