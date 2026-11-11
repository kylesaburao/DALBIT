"""ONGGI SHOT CUP (CUP slot): a squat earthenware cup: a raw unglazed clay foot (OnggiClay) with a wavy glaze line,
a brown glazed body (Onggi) swelling and closing to a rolled rim, two incised lines showing the clay, faint throwing
ridges. One textured mesh OnggiCup (colour and roughness maps: the matte raw clay and the glossy glaze differ) and the
KIND_LIQUID OnggiCupFill shaped to the bowl.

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

DETAILS = (
    ("glaze edge, foot", (0.0, 0.12, -0.5), 0.55, 0, 18),
    ("incised lines", (0.0, 0.4, -0.55), 0.55, 0, 8),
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
    body.data.materials.append(ctx.material("Onggi"))
    body.data.materials.append(ctx.material("OnggiClay"))
    kit.shade(body, 40)
    ctx.tag(body, KIND_TEXTURED, maps=[MAP_COLOR, MAP_ROUGHNESS], uniform={MAP_METALNESS: 0.0})
    fill = kit.fill_mesh(ctx, FILL_NAME, base, SEGMENTS)
    return [body, fill]
