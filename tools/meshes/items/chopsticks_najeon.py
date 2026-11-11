"""NAJEON CHOPSTICKS (CHOPSTICKS flair): the house pair in black lacquer with mother-of-pearl inlay (najeonchilgi): a
trailing vine of five-petalled pearl flowers along each grip's top, joined by a fine meandering stem with paired leaves
and end buds, all thin flat shell set into the lacquer a hair proud; a pearl ring at the grip's foot.
One textured mesh, colour map only: the lacquer in a slow deep drift of value with faint brush lines and a lighter
sheen on its edges, the shell in thin layered bands and patches of shimmer (value and saturation of the Nacre finish
only). Lacquer and nacre are both glossy and non-metal, so roughness and metalness are uniform swatches.

Frame and unit come from chopsticks_lacquer (FRAME_FROM): the pair as dumped, grips toward -X, tips toward +X, a stick
at z = +-0.037, flat underside at y = 0, 1 unit = 0.95 studs (house chopsticks X). Sticks are lofted rounded
rectangles (the chopstick kit's knots and rounded ends); the inlay stands a hair proud of the lacquer, mostly sunk in
it."""
import math

import bmesh
import bpy
import mathutils

from lib import geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

from . import _batch3_common as C
from . import _chop_kit as K

TEX_SIZE = 1024  # the user: chopsticks' fine normal detail (stipple, knurl, hammer marks) needs the larger atlas

ITEM_ID = "chopsticks_najeon"
FRAME_FROM = "chopsticks_lacquer"
MESH_NAME = "NajeonChopsticks"
LACQUER_FINISH, NACRE_FINISH = "Lacquer", "Nacre"
LACQUER_SLOT, NACRE_SLOT = 0, 1
GRIP_PIECE, SHANK_PIECE, TIP_PIECE, BAND_PIECE, INLAY_PIECE = "Grip", "Shank", "Tip", "Band", "Inlay"

DETAILS = (
    ("grip top: flowers and vine", (-0.3, 0.03, 0.037), 0.3, 0, 82),
    ("grip, from the side", (-0.3, 0.02, 0.037), 0.32, 28, 38),
    ("ring and shank", (-0.15, 0.015, 0.037), 0.24, 30, 30),
)

STATION = 0.02  # x spacing of the lofted sections
CORNER_FRACTION = 0.25
CORNER_SEGMENTS = 4
RING_CHAMFER = 0.0015  # x run of the ring's chamfered shoulder
# inlay (item units)
FLOWER_PETALS = 5
FLOWER_R = 0.0105  # petal ring radius to the petal centre
PETAL = (0.0065, 0.0042, 0.0013)  # petal half sizes: out along the petal, across it, and up out of the surface
FLOWER_CENTRE = 0.0042  # radius of the flower's heart
INLAY_SINK = -0.0005  # the inlay's centre sits this far above the stick's top (below it: mostly sunk, a hair proud)
LEAF = (0.0062, 0.0024, 0.0011)
LEAF_ANGLE = math.radians(40)  # a leaf's turn off the stem
LEAF_OFFSET = 0.0045  # a leaf's centre off the stem's line
BUD = (0.004, 0.0035, 0.0012)
STEM_R = 0.0011  # the stem's radius
STEM_LIFT = -0.0004  # the stem's centre line relative to the stick's top (mostly sunk)
STEM_SWAY = (0.0055, 0.07)  # the stem's meander across the grip: (amplitude, wavelength) item units
STEM_STEP = 0.003
STEM_SIDES = 6
SHARP = math.radians(35)


def _piece(ctx, name):
    return [p for p in ctx.worn_pieces() if p["name"] == name]


def _ring_spec(ctx):
    b = _piece(ctx, BAND_PIECE)[0]
    return b["cf"]["pos"][0], b["size"][0], b["size"][2], b["size"][1]  # x, length, width, height


def _stations(ctx, knots):
    rx, rlen, rw, rh = _ring_spec(ctx)
    x0, x1 = knots[0][0], knots[-1][0]
    xs = {round(x0 + (x1 - x0) * i / int((x1 - x0) / STATION), 5) for i in range(int((x1 - x0) / STATION) + 1)}
    xs |= {round(x0 + d, 5) for d, _ in K.GRIP_ROUND} | {round(x1 - d, 5) for d, _ in K.TIP_ROUND}
    xs |= {round(x, 5) for x in (rx - rlen / 2, rx - rlen / 2 + RING_CHAMFER, rx + rlen / 2 - RING_CHAMFER, rx + rlen / 2)}
    rows = []
    for x in sorted(xs):
        w, h = K.size_at(knots, x)
        scale = 1.0
        if x - x0 <= K.GRIP_ROUND[-1][0]:
            scale = K.ramp(K.GRIP_ROUND, x - x0)
        if x1 - x <= K.TIP_ROUND[-1][0]:
            scale = K.ramp(K.TIP_ROUND, x1 - x)
        w, h = w * scale, h * scale
        in_ring = rx - rlen / 2 - 1e-6 <= x <= rx + rlen / 2 + 1e-6
        if in_ring:
            inset = min(x - (rx - rlen / 2), rx + rlen / 2 - x)
            t = min(inset / RING_CHAMFER, 1.0)
            w, h = w + (rw - w) * t, h + (rh - h) * t
        rows.append((x, w, h, in_ring))
    return rows


def _profile(w, h):
    r = CORNER_FRACTION * min(w, h)
    pts = []
    for cz, cy, a0 in ((w / 2 - r, r, -90), (w / 2 - r, h - r, 0), (-w / 2 + r, h - r, 90), (-w / 2 + r, r, 180)):
        for k in range(CORNER_SEGMENTS + 1):
            a = math.radians(a0 + 90 * k / CORNER_SEGMENTS)
            pts.append((cz + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def _stick(bm, z, stations):
    rings = [[bm.verts.new((x, y, z + pz)) for pz, y in _profile(w, h)] for x, w, h, _ in stations]
    m = len(rings[0])
    for i in range(len(rings) - 1):
        ring = stations[i][3] and stations[i + 1][3]
        for j in range(m):
            f = bm.faces.new((rings[i][j], rings[i][(j + 1) % m], rings[i + 1][(j + 1) % m], rings[i + 1][j]))
            f.material_index = NACRE_SLOT if ring else LACQUER_SLOT
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])


def _blob(bm, centre, half, yaw, segs=8, rings=5, material=NACRE_SLOT):
    """A squashed sphere (half sizes along its local x, z and y) turned by yaw about Y, at centre."""
    cy, sy = math.cos(yaw), math.sin(yaw)
    grid = []
    for j in range(rings + 1):
        phi = math.pi * j / rings
        row = []
        for i in range(segs if 0 < j < rings else 1):
            th = 2 * math.pi * i / segs
            lx, ly, lz = half[0] * math.sin(phi) * math.cos(th), half[2] * math.cos(phi), half[1] * math.sin(phi) * math.sin(th)
            row.append(bm.verts.new((centre[0] + lx * cy + lz * sy, centre[1] + ly, centre[2] - lx * sy + lz * cy)))
        grid.append(row)
    for j in range(rings):
        a, b = grid[j], grid[j + 1]
        for i in range(max(len(a), len(b))):
            i2 = i + 1
            if len(a) == 1:
                f = bm.faces.new((a[0], b[(i2) % len(b)], b[i % len(b)]))
            elif len(b) == 1:
                f = bm.faces.new((a[i % len(a)], a[i2 % len(a)], b[0]))
            else:
                f = bm.faces.new((a[i], a[i2 % len(a)], b[i2 % len(b)], b[i]))
            f.material_index = material


def _flower(bm, x, y, z):
    for k in range(FLOWER_PETALS):
        a = 2 * math.pi * k / FLOWER_PETALS + math.pi / 2  # one petal points along -x (toward the grip's end)
        centre = (x + FLOWER_R * math.cos(a), y, z + FLOWER_R * math.sin(a))
        _blob(bm, centre, PETAL, -a)
    _blob(bm, (x, y + 0.0002, z), (FLOWER_CENTRE, FLOWER_CENTRE, PETAL[2] * 1.1), 0.0, segs=8, rings=4,
          material=LACQUER_SLOT)


def _sway(x, x0, z):
    return z + STEM_SWAY[0] * math.sin(2 * math.pi * (x - x0) / STEM_SWAY[1])


def _inlay(bm, ctx, z, top, x_ring):
    """A vine along the grip: flowers at the dumped Inlay x's on a fine meandering stem, a pair of leaves either side of
    the stem between flowers and toward the ring, a bud at each end; all in the pearl slot."""
    flowers = sorted({p["cf"]["pos"][0] for p in _piece(ctx, INLAY_PIECE)})
    y = top + INLAY_SINK
    first, last = flowers[0] - 0.036, flowers[-1] + 0.043
    n = int(round((last - first) / STEM_STEP))
    path = [mathutils.Vector((first + (last - first) * k / n, top + STEM_LIFT, 0.0)) for k in range(n + 1)]
    for v in path:
        v.z = _sway(v.x, first, z)
    C.tube_bm(bm, path, [STEM_R * min(1.0, 0.4 + 0.6 * min(k, n - k) / 4) for k in range(n + 1)], sides=STEM_SIDES,
              material=NACRE_SLOT)
    for fx in flowers:
        _flower(bm, fx, y, _sway(fx, first, z))
    leaf_x = [(a + b) / 2 for a, b in zip(flowers, flowers[1:])] + [(flowers[-1] + x_ring) / 2]
    for i, mx in enumerate(leaf_x):
        for side, dx in ((1, -0.008), (-1, 0.008)):
            lx = mx + dx * (1 if i % 2 else -1)
            th = side * LEAF_ANGLE
            cz = _sway(lx, first, z) + side * LEAF_OFFSET
            _blob(bm, (lx + LEAF_OFFSET * 0.4, y, cz), LEAF, -th, segs=8, rings=4)
    for bx in (first, last):
        _blob(bm, (bx, y, _sway(bx, first, z)), BUD, 0.0, segs=8, rings=4)


def build(ctx):
    u = ctx.unit
    knots = K.stick_knots(ctx)
    stations = _stations(ctx, knots)
    rx, *_ = _ring_spec(ctx)
    bm = bmesh.new()
    top = knots[0][2]
    for g in _piece(ctx, GRIP_PIECE):
        z = g["cf"]["pos"][2]
        _stick(bm, z, stations)
        _inlay(bm, ctx, z, top, rx)
    lacquer, nacre = ctx.material(LACQUER_FINISH), ctx.material(NACRE_FINISH)
    mesh = C.to_object(MESH_NAME, bm, [lacquer, nacre], u)
    C.sharpen(mesh, SHARP)
    K.convexity(mesh)
    K.unwrap(mesh)
    geometry.smooth(mesh)
    rough = materials.SURFACE["SmoothPlastic"][0] * (1 - materials.REFLECT_SMOOTHING * ctx.specs["finishes"][LACQUER_FINISH]["reflectance"])
    for m in (lacquer, nacre):
        K.set_surface(m, round(rough, 2), 0.0)
    K.lacquer(lacquer)
    K.nacre(nacre)
    C.render_rim()
    return [ctx.tag(mesh, KIND_TEXTURED, uniform={MAP_METALNESS: 0.0, MAP_ROUGHNESS: round(rough, 2)})]
