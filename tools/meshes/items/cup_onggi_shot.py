"""ONGGI SHOT CUP (CUP slot): a squat earthenware cup: a raw unglazed clay foot (OnggiClay) with a wavy glaze line,
a brown glazed body (Onggi) swelling and closing to a rolled rim, two incised lines showing the clay, faint throwing
ridges. One textured mesh OnggiCup (colour and roughness maps, uniform metalness) and the KIND_LIQUID
OnggiCupFill shaped to the bowl. Colour: the glaze mottles, pools darker in the incised lines and along its wavy edge,
runs in faint streaks down the body, thins lighter over the rolled rim and carries dark iron flecks; the raw clay is
grainy with pale grog flecks. Roughness: the matte clay against the glossy, slightly uneven glaze. (No normal map:
grain and orange peel fall below a texel at this cup's size.)

Item units (origin the centre of the base underside, y up); Blender axes: item y is Blender Z."""
import math

from items import _cup_kit as kit
from items._cup_kit import P
from lib import geometry
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_ROUGHNESS

BODY_NAME = "OnggiCup"
FILL_NAME = "OnggiCupFill"
SEGMENTS = 64
CHAIKIN_PASSES = 0  # the profile is already finely pointed; the glaze ring must stay at its height
RING_STEP = 0.04  # item units between rings on the glazed wall (the ridges need about 3 per ridge)
GLAZE_STEP = 0.02  # rings where the glaze edge runs, so its wave is smooth
INNER_STEP = 0.12
GLAZE_ZONE = (0.06, 0.18)
GLAZE_REACH = 0.055  # the wave's influence above and below the glaze ring (item units)
RIDGE_DEPTH = 0.004  # throwing ridges on the glazed wall (item units)
RIDGE_PITCH = 0.13  # item units between ridges
GLAZE_LINE = 0.115  # mean height of the glaze's lower edge on the foot
GLAZE_WAVE = ((0.025, 5, 0.6), (0.015, 9, 2.0))  # (amplitude, lobes round the cup, phase): the uneven edge
LINES = (0.3, 0.5)  # y of the two incised lines
LINE_HALF = 0.012  # half-height of an incised line
LINE_DEPTH = 0.012

GLAZE_TONE = (17.5, 0.12, 0.08)  # (cells per item unit, value swing, saturation swing)
GLAZE_POOL = (0.035, 0.28, 0.12)  # (reach item units, value, saturation): glaze pooled thick in hollows
GLAZE_RUNS = (30.0, 0.08, 0.2)  # (cells per item unit round the cup, vertical stretch, value): streaks down the body
RIM_THIN = (0.76, 0.83, 0.16, 0.12)  # (from y, full at y, value, -saturation): glaze breaking thin over the rim
IRON = (40.0, 0.12, -0.45)  # (flecks per item unit, density, value): iron spots in the glaze
GLAZE_ROUGH = (0.6, 1.4)  # the glaze's roughness runs between these multiples of its finish value
CLAY_TONE = (40.0, 0.1, 0.05)
GROG = (60.0, 0.12, 0.3)  # (flecks per item unit, density, value): pale grog in the raw clay

DETAILS = (
    ("glaze edge, foot", (0.0, 0.12, -0.5), 0.55, 0, -15),
    ("incised lines", (0.0, 0.4, -0.55), 0.55, 0, -15),
    ("rolled rim, top", (0.0, 0.8, 0.0), 0.9, 0, 60),
)

OUTER_R = ((0.16, 0.51), (0.3, 0.555), (0.5, 0.582), (0.62, 0.575), (0.72, 0.555))


def outer_r(y):
    for (y0, r0), (y1, r1) in zip(OUTER_R, OUTER_R[1:]):
        if y0 <= y <= y1:
            return r0 + (r1 - r0) * (y - y0) / (y1 - y0)
    return OUTER_R[0][1] if y < OUTER_R[0][0] else OUTER_R[-1][1]


def profile():
    out = [P(0, 0.02, 0, 0, 1), P(0.25, 0.02, 0, 0, 1), P(0.30, 0.0, 0, 0, 1), P(0.35, 0.0, 0, 0, 1),
           P(0.35, 0.07, 0, 0, 1), P(0.37, 0.085, 0, 0, 1), P(0.47, 0.10, 0, 0, 1), P(0.485, GLAZE_LINE, 0, 0, 1), P(0.51, 0.16, 0, 1, 1)]
    ys = [0.2, 0.25]
    for yc in LINES:
        ys += [yc - 0.04, yc - LINE_HALF - 0.004]
        out_pts = [(yc - LINE_HALF, 0.0), (yc - LINE_HALF / 2, LINE_DEPTH), (yc + LINE_HALF / 2, LINE_DEPTH), (yc + LINE_HALF, 0.0)]
        ys += [("g", p) for p in out_pts]
        ys += [yc + LINE_HALF + 0.004]
    seq = []
    for y in ys:
        if isinstance(y, tuple):
            seq.append(P(outer_r(y[1][0]) - y[1][1], y[1][0], 0, 1, 1))
        else:
            seq.append(P(outer_r(y), y, 0, 1, 1))
    out += seq
    out += [P(outer_r(0.6), 0.6, 0, 1, 1), P(outer_r(0.7), 0.7, 0, 0.5, 1)]
    rim = [P(0.55, 0.77, 0, 0, 1), P(0.566, 0.795, 0, 0, 1), P(0.568, 0.815, 0, 0, 1), P(0.55, 0.832, 0, 0, 1),
           P(0.5, 0.835), P(0.47, 0.82)]
    inner = [P(0, 0.2), P(0.33, 0.2), P(0.37, 0.205), P(0.40, 0.23), P(0.44, 0.33), P(0.465, 0.53), P(0.465, 0.70),
             P(0.47, 0.80)]
    return out + rim + inner[::-1]


def ridges(a, h, r):
    return RIDGE_DEPTH * math.sin(h / RIDGE_PITCH * 2 * math.pi)


def glaze_edge(a):
    return GLAZE_LINE + sum(amp * math.sin(n * a + ph) for amp, n, ph in GLAZE_WAVE)


def warp(a, h, s):
    """The glaze ring's height follows the wavy edge; its neighbours follow less, so the wave fades into the wall."""
    w = max(0.0, 1.0 - abs(h - GLAZE_LINE) / GLAZE_REACH)
    return h + (glaze_edge(a) - GLAZE_LINE) * w if s > 0.5 else h


def glaze_surface(mat, u):
    base = kit.roughness_of(mat)
    tone = kit.noise(mat, u, GLAZE_TONE[0])
    kit.mottle(mat, u, GLAZE_TONE[0], GLAZE_TONE[1], GLAZE_TONE[2])
    runs = kit.noise(mat, u, GLAZE_RUNS[0], detail=3.0, stretch=(1.0, 1.0, GLAZE_RUNS[1]))
    kit.shift(mat, kit.remap(mat, runs, 0.5, kit.NOISE_BAND[1], 0.0, 1.0), value=-GLAZE_RUNS[2])
    kit.shift(mat, kit.hollows(mat, u, GLAZE_POOL[0]), value=-GLAZE_POOL[1], sat=GLAZE_POOL[2])
    kit.shift(mat, kit.height(mat, u, RIM_THIN[0], RIM_THIN[1]), value=RIM_THIN[2], sat=-RIM_THIN[3])
    kit.speckle(mat, u, IRON[0], IRON[1], IRON[2])
    mat.node_tree.links.new(kit.remap(mat, tone, kit.NOISE_BAND[0], kit.NOISE_BAND[1], base * GLAZE_ROUGH[0],
                                      base * GLAZE_ROUGH[1]), kit.principled(mat).inputs["Roughness"])


def clay_surface(mat, u):
    kit.mottle(mat, u, CLAY_TONE[0], CLAY_TONE[1], CLAY_TONE[2])
    kit.speckle(mat, u, GROG[0], GROG[1], GROG[2])


def build(ctx):
    u = ctx.unit
    base = kit.chaikin(profile(), CHAIKIN_PASSES)
    prof = kit.resample(base, lambda a, b: INNER_STEP if min(a[4], b[4]) < 0.5 else
                        GLAZE_STEP if GLAZE_ZONE[0] <= (a[1] + b[1]) / 2 <= GLAZE_ZONE[1] else RING_STEP)

    def mat_fn(pa, pb, ang):
        mid = (pa[1] + pb[1]) / 2
        outer = pa[4] > 0.5 and pb[4] > 0.5
        if not outer:
            return 0
        if mid < GLAZE_LINE:
            return 1
        return 1 if any(abs(mid - yc) < LINE_HALF * 0.8 for yc in LINES) else 0

    body = kit.revolve(BODY_NAME, prof, SEGMENTS, u, disp=ridges, mat_fn=mat_fn, warp=warp)
    glaze, clay = ctx.material("Onggi"), ctx.material("OnggiClay")
    body.data.materials.append(glaze)
    body.data.materials.append(clay)
    glaze_surface(glaze, u)
    clay_surface(clay, u)
    kit.shade(body, 40)
    ctx.tag(body, KIND_TEXTURED, maps=[MAP_COLOR, MAP_ROUGHNESS], uniform={MAP_METALNESS: 0.0})
    fill = kit.fill_mesh(ctx, FILL_NAME, base, SEGMENTS)
    return [body, fill]
