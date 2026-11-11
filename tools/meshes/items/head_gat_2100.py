"""GAT 2100 (HEAD): the Korean scholar's black brimmed hat in a sleek modern form, two meshes.

GatHat (colour; roughness and metalness are uniform swatches): a tall, slightly tapering crown with a softly rounded
top, and a very wide round brim that droops a little toward its rolled edge. The brim's fine horsehair weave is
modelled as fine concentric ribs on its top surface. GatBand (colour; uniform metalness and roughness): the thin brass
band round the crown's foot, with two fine grooves. Two meshes because brass needs metalness 1 and low roughness
while the cloth needs 0 and high.

Frame and unit come from head_black_cap (FRAME_FROM): the origin is the top of the head (anchor [0, 0.5, 0] on Head),
1 unit = 1.2 studs (Head Y). The crown sits on the head where the cap does; every shape is a surface of revolution
round the item's Y axis."""
import math

import bmesh

from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS
from lib import materials

from . import _batch3_common as C

ITEM_ID = "head_gat_2100"
FRAME_FROM = "head_black_cap"
HAT_NAME = "GatHat"
BAND_NAME = "GatBand"
CLOTH_FINISH, BRASS_FINISH = "BlackCloth", "BrassShade"
CLOTH_ROUGHNESS = materials.SURFACE["Fabric"][0]  # BlackCloth's dumped Roblox material is Fabric

DETAILS = (
    ("brim edge and weave", (0.5, -0.3, -0.7), 0.7, 20, 35),
    ("band and crown top", (0, 0.25, -0.4), 1.0, 0, 20),
)

# Units are item units (1.2 studs). Shapes measured against the cap: its band sits y -0.275..-0.115, crown radius 0.525.
SEGMENTS = 88
CROWN_BASE_Y = -0.2  # where the crown's wall meets the brim's top
CROWN_TOP_Y = 0.64
CROWN_R_BASE, CROWN_R_TOP = 0.5, 0.4  # outer radius at the foot and under the top corner: a slight taper
CROWN_TOP_ROUND = 0.06  # radius of the rounded top corner
CROWN_DOME = 0.018  # the top face rises this much to its centre
WALL = 0.028  # cloth thickness
BRIM_R = 0.96  # brim outer radius (about twice the head's half width)
BRIM_DROP = 0.14  # how far the brim's edge sits below its root
BRIM_DROP_POWER = 1.5
BRIM_T = 0.026  # brim thickness at the edge
BRIM_RIB_FROM, BRIM_RIB_PITCH, BRIM_RIB_DEPTH = 0.60, 0.0125, 0.0035  # fine weave ribs: start radius, spacing, height
BRIM_RIM_STEPS = 4  # rolled-edge segments
BRIM_SQUASH = (1.0, 0.94)  # brim slightly narrower front to back than side to side, as a real gat's is
BAND_Y0, BAND_Y1 = -0.125, -0.045  # band height range
BAND_OUT = 0.009  # band stands this far off the crown wall
BAND_GROOVES = (0.22, 0.78)  # fractions of the band height; two fine grooves
BAND_GROOVE_DEPTH = 0.004
BAND_EDGE = 0.008  # bevel size of the band's edges


def _crown_r(y):
    t = (y - CROWN_BASE_Y) / (CROWN_TOP_Y - CROWN_BASE_Y)
    return CROWN_R_BASE + (CROWN_R_TOP - CROWN_R_BASE) * t


def _brim_y(r):
    t = (r - CROWN_R_BASE) / (BRIM_R - CROWN_R_BASE)
    return CROWN_BASE_Y - BRIM_DROP * max(t, 0.0) ** BRIM_DROP_POWER


def _hat_profile():
    """Outer profile from the top centre, out over the brim, round its rolled edge and back along its underside and up
    the crown's inside wall to the underside of the top: a closed loop of (radius, y)."""
    p = []
    top_flat = CROWN_R_TOP - CROWN_TOP_ROUND
    p.append((0.0, CROWN_TOP_Y + CROWN_DOME))
    for k in range(1, 4):  # the dome
        r = top_flat * k / 4
        p.append((r, CROWN_TOP_Y + CROWN_DOME * (1 - (r / top_flat) ** 2)))
    for k in range(7):  # the rounded top corner
        a = math.radians(90 * k / 6)
        p.append((top_flat + CROWN_TOP_ROUND * math.sin(a), CROWN_TOP_Y - CROWN_TOP_ROUND * (1 - math.cos(a))))
    y = CROWN_TOP_Y - CROWN_TOP_ROUND
    while y > CROWN_BASE_Y + 0.06:  # the wall
        y -= 0.1
        p.append((_crown_r(max(y, CROWN_BASE_Y)), max(y, CROWN_BASE_Y)))
    p = [q for i, q in enumerate(p) if i == 0 or abs(q[0] - p[i - 1][0]) + abs(q[1] - p[i - 1][1]) > 1e-6]
    # the brim's top: a small fillet where wall meets brim, then the ribbed surface
    p.append((CROWN_R_BASE + 0.012, _brim_y(CROWN_R_BASE + 0.012) + 0.004))
    r = CROWN_R_BASE + 0.03
    ridge = 0
    while r < BRIM_R - 0.03:
        y = _brim_y(r)
        if r >= BRIM_RIB_FROM:
            y += BRIM_RIB_DEPTH * (1 if ridge % 2 == 0 else 0)
            ridge += 1
        p.append((r, y))
        r += BRIM_RIB_PITCH if r >= BRIM_RIB_FROM else 0.04
    # the rolled edge: a half circle from the top surface, round the tip, to the underside
    ey = _brim_y(BRIM_R - 0.03)
    for k in range(BRIM_RIM_STEPS + 1):
        a = math.radians(90 - 180 * k / BRIM_RIM_STEPS)
        p.append((BRIM_R - 0.03 + 0.03 * math.cos(a), ey - BRIM_T / 2 + BRIM_T / 2 * math.sin(a)))
    # underside, back toward the crown
    r = BRIM_R - 0.03
    while r > CROWN_R_BASE - WALL:
        r -= 0.12
        r = max(r, CROWN_R_BASE - WALL)
        p.append((r, _brim_y(max(r, CROWN_R_BASE)) - BRIM_T * (0.7 if r > CROWN_R_BASE else 0.0) - 0.004))
    # the inside wall up to the underside of the top
    y = CROWN_BASE_Y
    inner_top = CROWN_TOP_Y - WALL
    steps = 5
    for k in range(1, steps + 1):
        y = CROWN_BASE_Y + (inner_top - CROWN_BASE_Y) * k / steps
        p.append((_crown_r(y) - WALL, y))
    p.append((0.0, inner_top + CROWN_DOME * 0.5))
    return p


def _band_profile():
    """A band's closed loop (radius, y): outer face with two grooves, small bevelled edges, inner face."""
    out = lambda y: _crown_r(y) + BAND_OUT
    inn = lambda y: _crown_r(y) - 0.002
    h = BAND_Y1 - BAND_Y0
    p = [(inn(BAND_Y0), BAND_Y0), (out(BAND_Y0) - BAND_EDGE, BAND_Y0), (out(BAND_Y0), BAND_Y0 + BAND_EDGE)]
    for g in BAND_GROOVES:
        gy = BAND_Y0 + h * g
        p += [(out(gy), gy - 0.006), (out(gy) - BAND_GROOVE_DEPTH, gy - 0.003), (out(gy) - BAND_GROOVE_DEPTH, gy + 0.003),
              (out(gy), gy + 0.006)]
    p += [(out(BAND_Y1), BAND_Y1 - BAND_EDGE), (out(BAND_Y1) - BAND_EDGE, BAND_Y1), (inn(BAND_Y1), BAND_Y1)]
    return p


def build(ctx):
    u = ctx.unit
    cloth, brass = ctx.material(CLOTH_FINISH), ctx.material(BRASS_FINISH)
    C.deep_black(cloth)
    bm = bmesh.new()
    C.revolve(bm, _hat_profile(), SEGMENTS, closed=True, squash=BRIM_SQUASH)
    hat = C.to_object(HAT_NAME, bm, [cloth], u)
    C.sharpen(hat)
    from lib import geometry
    geometry.smooth(hat)
    bm = bmesh.new()
    C.revolve(bm, _band_profile(), SEGMENTS, closed=True, squash=(1.0, 1.0))
    band = C.to_object(BAND_NAME, bm, [brass], u)
    C.sharpen(band)
    geometry.smooth(band)
    metal = materials.SURFACE[ctx.specs["finishes"][BRASS_FINISH]["material"]]
    C.render_rim()
    return [ctx.tag(hat, KIND_TEXTURED, uniform={MAP_METALNESS: 0.0, MAP_ROUGHNESS: CLOTH_ROUGHNESS}),
            ctx.tag(band, KIND_TEXTURED, uniform={MAP_METALNESS: metal[1], MAP_ROUGHNESS: metal[0]})]
