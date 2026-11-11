"""CRYSTAL TUMBLER (CUP slot): a heavy cut-crystal tumbler: a thick round base, a twelve-sided wall, a band of diamond
cuts (pyramid pits across each facet) and a fine rounded rim. One textured transparent mesh CrystalTumbler (the glass:
a colour map, uniform roughness and metalness) and the KIND_LIQUID CrystalTumblerFill, twelve-sided like the inside.
Colour: faint cloudiness, the thick base a shade deeper, the cut band's pits catching a little darker.

Item units (origin the centre of the base underside, y up); Blender axes: item y is Blender Z."""
import math

from items import _cup_kit as kit
from items._cup_kit import P
from lib import geometry
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

BODY_NAME = "CrystalTumbler"
FILL_NAME = "CrystalTumblerFill"
FACETS = 12
COLUMNS = 8  # vertex columns per facet: the grid the diamond cuts sit on
SEGMENTS = FACETS * COLUMNS
WALL_APOTHEM = 0.8  # item units: the parts' wall's outer face
BAND_MID = 0.55  # the cut band's centre height
CELL_HALF = 0.2145  # half the diamond's width: one diamond across each facet (the facet is 4 x 0.107 wide at the wall)
RING_PITCH = CELL_HALF / 4  # rings and columns sample each diamond eight times across
BAND_RINGS = 4  # rings above and below the band's centre
PIT_DEPTH = 0.06  # leaves 0.02 of the 0.08 wall
TAPER_FROM = 3  # the pits fade out over the last ring pitch of the band

TONE = (12.5, 0.04)  # (cells per item unit, value swing)
THICK_BASE = (0.3, 0.15, 0.1)  # (fades by y, full at y, value)
PIT_SHADE = (0.04, 0.12)  # (reach item units, value): the cut pits read a touch deeper

DETAILS = (
    ("diamond cuts, edge on", (0.7, 0.55, -0.6), 0.55, 0, -8),
    ("rim and facets", (0.0, 1.15, -0.8), 0.45, 15, -5),
    ("base, edge on", (0.72, 0.15, -0.6), 0.5, 0, -8),
)


def profile():
    ys = [BAND_MID + k * RING_PITCH for k in range(-BAND_RINGS, BAND_RINGS + 1)]
    outer = [P(0, 0.04), P(0.45, 0.04), P(0.58, 0.0), P(0.70, 0.0), P(0.745, 0.03), P(0.75, 0.2), P(0.76, 0.25, 0.5),
             P(0.79, 0.3, 1, 0, 1)]
    outer += [P(WALL_APOTHEM, y, 1, 1, 1) for y in ys]
    outer += [P(WALL_APOTHEM, 1.0, 1, 0, 1), P(WALL_APOTHEM, 1.15, 1, 0, 1), P(0.81, 1.185, 1, 0, 1)]
    lip = [P(0.81, 1.205, 1), P(0.795, 1.222, 1), P(0.76, 1.226, 1), P(0.735, 1.215, 1)]
    inner = [P(0, 0.25), P(0.55, 0.25), P(0.65, 0.255, 0.3), P(0.69, 0.29, 0.8), P(0.72, 0.34, 1), P(0.72, 1.19, 1)]
    return outer + lip + inner[::-1]


def cuts(a, h, r):
    """Diamond pits: a lattice of square-based pyramids turned 45 degrees, a pit at each centre, edges where
    neighbouring pits meet. x runs along the facet, y up; faded at the band's top and bottom."""
    sector = 2 * math.pi / FACETS
    delta = ((a + sector / 2) % sector) - sector / 2
    x = round(delta / (sector / COLUMNS)) * RING_PITCH  # the column's place across the facet
    y = h - BAND_MID
    d = CELL_HALF
    fu = (x + y) / (2 * d)
    fv = (x - y) / (2 * d)
    fu -= math.floor(fu + 0.5)
    fv -= math.floor(fv + 0.5)
    pit = max(0.0, 1.0 - 2.0 * max(abs(fu), abs(fv)))
    taper = min(1.0, max(0.0, (BAND_RINGS - abs(y) / RING_PITCH)))
    return -PIT_DEPTH * pit * taper


def diagonal(pa, pb, j):
    """Splits each quad along the pyramid edge that crosses it: the diamonds' edges run on the grid's diagonals."""
    row = round((pa[1] - BAND_MID) / RING_PITCH)
    if abs(row) >= BAND_RINGS or abs(pb[1] - pa[1] - RING_PITCH) > 1e-6:
        return 0
    col = j % COLUMNS
    period = 4 * 2  # a diamond's width in columns
    if (col + row + 1) % period == period // 2:
        return 2
    if (col - row) % period == period // 2:
        return 1
    return 0


def build(ctx):
    u = ctx.unit
    base = profile()
    body = kit.revolve(BODY_NAME, base, SEGMENTS, u, facets=FACETS, disp=cuts, diag=diagonal)
    body.data.materials.append(ctx.material("Crystal"))
    kit.shade(body, 8)
    glass = ctx.material("Crystal")
    kit.glassy(glass)
    kit.mottle(glass, u, TONE[0], TONE[1])
    kit.shift(glass, kit.height(glass, u, THICK_BASE[0], THICK_BASE[1]), value=-THICK_BASE[2])
    kit.shift(glass, kit.hollows(glass, u, PIT_SHADE[0]), value=-PIT_SHADE[1])
    ctx.tag(body, KIND_TEXTURED, uniform={MAP_METALNESS: 0.0, MAP_ROUGHNESS: kit.roughness_of(ctx.material("Crystal"))})
    fill = kit.fill_mesh(ctx, FILL_NAME, base, SEGMENTS, facets=FACETS)
    return [body, fill]
