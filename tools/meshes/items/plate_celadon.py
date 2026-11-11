"""plate_celadon: a lobed celadon plate. One turned body (a flat well at the parts' height where food sits, a rim with
ten raised petal lobes round its edge, each with a shallow radial vein on the crown, a foot) and, from the dumped
Inlay ring and InlayCentre, a white slip ring and button standing a hair proud in the well as rounded beads.
Painted per texel:
  colour: the jade Celadon glaze, a touch deeper where it pools on the rim's slope, round each bead and in the carved
          lines (an incised line tracing each petal lobe, a double line round the well's edge), paler where it thins over
          the lobes' crests, crazed by a fine crackle (dark hairlines along two scales of Voronoi cells, per-cell tone
          drift); the beads in Ceramic with a lighter crackle;
  normal: the carved lines and the glaze's faint orange-peel. Why: the carving is a hair deep under the glaze, so it
          has to catch the light as a line, which the rim's geometry cannot carry at that width.
Roughness and metalness are one value each (the glaze's), so both are uniform swatches. One mesh, CeladonPlate."""
import math

import numpy as np

from items import _plate_kit as kit
from lib import geometry
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS

MESH_NAME = "CeladonPlate"
SEGMENTS = 120
CHAIKIN_PASSES = 2
SIMPLIFY = 0.0005
STEP = 0.03  # item units between profile points
LOBES = 10
LOBE_REACH = 0.03  # item units the petal lobes reach past the rim (the dumped Petals' outer edge less the rim's)
LOBE_RISE = 0.0075  # item units the lobes stand above the rim crown (the dumped Petals' top less the rim's)
LOBE_SHAPE = 1.5  # exponent of the lobe's roundness
VEIN_DEPTH, VEIN_HALF = 0.005, 0.07  # studs deep, radians half-width of the radial vein on a lobe
BEAD_RISE = 0.0035  # item units: the inlay's height over the well (the dumped Inlay's top less the Well's)
CRACKLE = ((0.12, 0.035, 0.85), (0.065, 0.04, 0.3))  # (cell studs, hairline width in cells, strength)
CRACK_TONE = 0.87  # a hairline's brightness against the glaze
SEED = 31
# the incised lotus petal on each lobe: its outline's radius is PETAL_BASE + PETAL_REACH * cos(angle across the lobe)
# ** PETAL_SHAPE (item units); WELL_LINES: a double incised line round the well's edge
PETAL_BASE, PETAL_REACH, PETAL_SHAPE = 0.437, 0.05, 1.4
PETAL_LINE = 0.006  # item units: half-width of a carved line
WELL_LINES = (0.405, 0.413)
GROOVE_HEIGHT = 0.4
POOLED = (0.66, 1.5)  # glaze pooled in a carved line: value, saturation against the Celadon finish
BUMP = (1.0, 0.002)  # bump strength, studs of relief over the height map's full range

WELL_TOP = 0.0655
RIM_TOP = 0.0755
# rim, outside and underside from the well's edge (item units); the well and its inlay are built from the dump
REST = [(0.42, WELL_TOP), (0.432, 0.0705), (0.445, 0.075), (0.47, RIM_TOP), (0.485, 0.0745), (0.49, 0.071),
        (0.49, 0.062), (0.482, 0.05), (0.47, 0.038), (0.46, 0.028), (0.45, 0.0205), (0.4, 0.0205), (0.28, 0.0205),
        (0.275, 0.016), (0.272, 0.004), (0.265, 0), (0.15, 0), (0, 0)]

DETAILS = (
    ("lobes, three-quarter", (0.4, 0.07, 0.2), 0.34, 35, 40),
    ("inlay ring", (0.22, 0.066, 0.2), 0.3, 20, 50),
    ("rim edge, low", (0.0, 0.05, -0.5), 0.3, 0, 12),
    ("top, whole", (0.0, 0.06, 0.0), 1.1, 0, 89),
)


def _inlay(ctx):
    """(ring radius, ring width, centre radius) in item units from the dumped Inlay and InlayCentre pieces."""
    ring = [p for p in ctx.worn_pieces() if p["name"] == "Inlay"]
    centre = next(p for p in ctx.worn_pieces() if p["name"] == "InlayCentre")
    radius = sum(math.hypot(p["cf"]["pos"][0], p["cf"]["pos"][2]) for p in ring) / len(ring)
    return radius, ring[0]["size"][0], centre["size"][1] / 2


def _bead(r0, r1, n=8):
    """A rounded bead rising from the well between radii r0 and r1 (item units)."""
    out = []
    for k in range(n + 1):
        t = k / n
        out.append((r0 + (r1 - r0) * t, WELL_TOP + BEAD_RISE * math.sin(math.pi * t) ** 0.9))
    return out


def _profile(ctx):
    ring_r, ring_w, centre_r = _inlay(ctx)
    button = [(centre_r * k / 6, WELL_TOP + BEAD_RISE * math.sqrt(max(0.0, 1 - (k / 6) ** 4))) for k in range(6)]
    button.append((centre_r, WELL_TOP + 0.0004))
    pts = button + [(centre_r + 0.01, WELL_TOP), (ring_r - ring_w / 2 - 0.03, WELL_TOP)]
    pts += _bead(ring_r - ring_w / 2, ring_r + ring_w / 2)
    pts += [(ring_r + ring_w / 2 + 0.03, WELL_TOP)]
    rest = kit.simplify(kit.chaikin(REST, CHAIKIN_PASSES), SIMPLIFY)
    pts += rest
    return kit.densify(pts, lambda r, h: STEP), (ring_r, ring_w, centre_r)


def _lobe(theta):
    return ((1.0 + np.cos(LOBES * theta)) / 2.0) ** LOBE_SHAPE


def _crackle(x, y, z):
    """(darkness 0..1 of hairlines, per-cell tone drift -0.5..0.5)."""
    dark = np.zeros(x.shape)
    tone = np.zeros(x.shape)
    for k, (cell, width, strength) in enumerate(CRACKLE):
        f1, f2, ident = kit.voronoi(x, y, z, cell, SEED + 10 * k)
        edge = kit.smoothstep(width, width * 0.3, f2 - f1) * (ident > 0.18) * strength
        dark = np.maximum(dark, edge)
        tone = tone + (ident - 0.5) * (0.5 if k == 0 else 0.25)
    return dark, tone


def _petal_groove(r, th):
    """0..1: the incised line tracing each petal lobe (and a double line round the well's edge)."""
    d = ((th * LOBES / (2 * math.pi) + 0.5) % 1.0 - 0.5) * math.pi  # -pi/2..pi/2 across a lobe
    rho = PETAL_BASE + PETAL_REACH * np.cos(d) ** PETAL_SHAPE
    m = kit.smoothstep(PETAL_LINE, PETAL_LINE * 0.3, np.abs(r - rho)) * kit.smoothstep(PETAL_BASE - 0.004, PETAL_BASE + 0.004, r)
    for r0 in WELL_LINES:
        m = np.maximum(m, kit.smoothstep(PETAL_LINE * 0.8, PETAL_LINE * 0.25, np.abs(r - r0)))
    return m


def _maps(ctx, grid, inlay, u):
    celadon, white = kit.rgb01(ctx, "Celadon"), kit.rgb01(ctx, "Ceramic")
    ring_r, ring_w, centre_r = inlay
    x, y, r, h, th = grid["x"], grid["y"], grid["r"] / u, grid["h"] / u, grid["theta"]
    shape = x.shape
    on_well = h > WELL_TOP - 0.002
    dark, tone = _crackle(x, y, grid["h"])
    pool = kit.value_noise(x, y, 2.0, SEED + 2) - 0.5
    d_ring = np.abs(r - ring_r)
    on_bead = on_well & (h > WELL_TOP - 0.001) & (r < 0.4)
    bead = np.maximum(kit.smoothstep(ring_w / 2 + 0.002, ring_w / 2 - 0.002, d_ring),
                      kit.smoothstep(centre_r + 0.002, centre_r - 0.002, r)) * on_bead
    edge_d = np.minimum(np.abs(d_ring - ring_w / 2), np.abs(r - centre_r))
    on_crown = (h > 0.065) & grid["in_top"]
    groove = _petal_groove(r, th) * on_crown
    glaze = np.broadcast_to(celadon, shape + (3,)) * (1.0 + 0.10 * pool + 0.05 * tone)[..., None]
    # the glaze runs deeper on the rim's slope, round the beads, in the veins and the carved lines; thinner on crests
    deep = kit.smoothstep(0.40, 0.44, r) * (h > 0.06) * 0.07
    deep = deep + 0.10 * kit.smoothstep(0.012, 0.0, edge_d) * (r < 0.4)
    vein = np.exp(-(((th * LOBES / (2 * math.pi) + 0.5) % 1.0 - 0.5) * 2 * math.pi / LOBES / VEIN_HALF) ** 2)
    deep = deep + 0.10 * vein * kit.smoothstep(0.43, 0.46, r) * (r < 0.5) * (h > 0.065)
    crest = _lobe(th) * kit.smoothstep(0.47, 0.5, r) * (h > 0.065)
    glaze = glaze * (1.0 - deep + 0.06 * crest)[..., None]
    pooled = np.broadcast_to(celadon, shape + (3,)) * POOLED[0]
    pooled = pooled.mean(axis=-1, keepdims=True) + (pooled - pooled.mean(axis=-1, keepdims=True)) * POOLED[1]
    glaze = kit.mix(glaze, pooled, groove * 0.9)
    slip = np.broadcast_to(white, shape + (3,)) * (0.96 + 0.07 * (kit.value_noise(x, y, 9.0, SEED + 4) - 0.5) + 0.04 * tone)[..., None]
    col = kit.mix(glaze, slip, bead)
    crack = (1.0 - 0.6 * bead) * dark
    col = col * (1.0 - (1.0 - CRACK_TONE) * crack)[..., None]
    peel = kit.value_noise(x, y, 140.0, SEED + 6) - 0.5
    height = 0.5 - GROOVE_HEIGHT * groove + 0.04 * peel
    return np.clip(col, 0, 1), np.clip(height, 0, 1)


def build(ctx):
    u = ctx.unit
    pts, inlay = _profile(ctx)
    prof = [(r * u, h * u) for r, h in pts]

    def outline(theta, r, h):
        w = float(kit.smoothstep(0.40 * u, 0.49 * u, r))
        lobe = float(_lobe(theta))
        return LOBE_REACH * u * lobe * w, (LOBE_RISE * u * lobe * w if h > 0.04 * u else 0.0)

    def bump(x, y, r, h):
        if h < 0.07 * u or r < 0.43 * u:
            return 0.0
        th = math.atan2(y, x)
        d = ((th * LOBES / (2 * math.pi) + 0.5) % 1.0 - 0.5) * 2 * math.pi / LOBES  # angle from the nearest lobe
        w = float(kit.smoothstep(0.43 * u, 0.45 * u, r) * kit.smoothstep(0.50 * u, 0.47 * u, r))
        return -VEIN_DEPTH * w * math.exp(-(d / VEIN_HALF) ** 2)

    plate = kit.Plate(MESH_NAME, prof, SEGMENTS, outline=outline, bump=bump)
    body = plate.obj
    body.data.name = MESH_NAME
    col, height = _maps(ctx, plate.pixel_grid(), inlay, u)
    body.data.materials.append(kit.textured_material(ctx.material("Celadon"), "CeladonGlaze",
                                                     kit.make_image(MESH_NAME + "ColorWork", col),
                                                     kit.make_gray(MESH_NAME + "HeightWork", height), BUMP))
    geometry.apply_modifiers(body)
    plate.assign_uvs()
    rough, metal = kit.finish_surface(ctx, "Celadon")
    ctx.tag(body, KIND_TEXTURED, maps=(MAP_COLOR, MAP_NORMAL), uniform={MAP_METALNESS: metal, MAP_ROUGHNESS: rough})
    return [body]
