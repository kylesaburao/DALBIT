"""NAJEON CHOPSTICKS (CHOPSTICKS flair): the house pair in black lacquer with mother-of-pearl inlay (najeonchilgi): a
trailing vine of five-petalled pearl flowers and small leaves along each grip's top, a pearl ring at the grip's foot.
One textured mesh, colour map only (lacquer and nacre are both glossy and non-metal, so
roughness and metalness are uniform swatches).

Frame and unit come from chopsticks_lacquer (FRAME_FROM): the pair as dumped, grips toward -X, tips toward +X, a stick
at z = +-0.037, flat underside at y = 0, 1 unit = 0.95 studs (house chopsticks X). Sticks are lofted rounded
rectangles like gold_moon_chopsticks's; the inlay stands a hair proud of the lacquer, half sunk in it."""
import math

import bmesh
import bpy
import mathutils

from lib import geometry, materials
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

from . import _batch3_common as C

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

TIP_X = 0.5  # the pair's end, as dumped (houseSize/2 of the unit)
STATION = 0.02  # x spacing of the lofted sections
CORNER_FRACTION = 0.25
CORNER_SEGMENTS = 4
GRIP_ROUND = ((0.0, 0.8), (0.005, 0.92), (0.02, 1.0))
TIP_ROUND = ((0.0, 0.3), (0.003, 0.6), (0.012, 0.85), (0.025, 1.0))
TIP_SCALE = 0.55
RING_CHAMFER = 0.0015  # x run of the ring's chamfered shoulder
# inlay (item units)
FLOWER_PETALS = 5
FLOWER_R = 0.0105  # petal ring radius to the petal centre
PETAL = (0.0065, 0.0042, 0.0038)  # petal half sizes: out along the petal, across it, and up out of the surface
FLOWER_CENTRE = 0.0042  # radius of the flower's heart
INLAY_SINK = 0.0016  # how far the inlay's centre sits above the stick's top: half sunk, a hair proud
LEAF = (0.0085, 0.0030, 0.0026)
VINE_DOT = 0.0026
SHARP = math.radians(35)


def _piece(ctx, name):
    return [p for p in ctx.worn_pieces() if p["name"] == name]


def _knots(ctx):
    grip, shank, tip = (_piece(ctx, n)[0] for n in (GRIP_PIECE, SHANK_PIECE, TIP_PIECE))
    gx, sx, tx = (p["cf"]["pos"][0] for p in (grip, shank, tip))
    gs, ss, ts = grip["size"], shank["size"], tip["size"]
    return [(gx - gs[0] / 2, gs[2], gs[1]), (gx + gs[0] / 2 - 0.1, gs[2], gs[1]), (sx, ss[2], ss[1]), (tx, ts[2], ts[1]),
            (TIP_X, ts[2] * TIP_SCALE, ts[1] * TIP_SCALE)]


def _lerp(knots, x):
    for (x0, w0, h0), (x1, w1, h1) in zip(knots, knots[1:]):
        if x <= x1:
            t = (x - x0) / (x1 - x0)
            return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
    return knots[-1][1], knots[-1][2]


def _ramp(table, d):
    for (d0, s0), (d1, s1) in zip(table, table[1:]):
        if d <= d1:
            return s0 + (s1 - s0) * (d - d0) / (d1 - d0)
    return table[-1][1]


def _ring_spec(ctx):
    b = _piece(ctx, BAND_PIECE)[0]
    return b["cf"]["pos"][0], b["size"][0], b["size"][2], b["size"][1]  # x, length, width, height


def _stations(ctx, knots):
    rx, rlen, rw, rh = _ring_spec(ctx)
    x0, x1 = knots[0][0], knots[-1][0]
    xs = {round(x0 + (x1 - x0) * i / int((x1 - x0) / STATION), 5) for i in range(int((x1 - x0) / STATION) + 1)}
    xs |= {round(x0 + d, 5) for d, _ in GRIP_ROUND} | {round(x1 - d, 5) for d, _ in TIP_ROUND}
    xs |= {round(x, 5) for x in (rx - rlen / 2, rx - rlen / 2 + RING_CHAMFER, rx + rlen / 2 - RING_CHAMFER, rx + rlen / 2)}
    rows = []
    for x in sorted(xs):
        w, h = _lerp(knots, x)
        scale = 1.0
        if x - x0 <= GRIP_ROUND[-1][0]:
            scale = _ramp(GRIP_ROUND, x - x0)
        if x1 - x <= TIP_ROUND[-1][0]:
            scale = _ramp(TIP_ROUND, x1 - x)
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
    _blob(bm, (x, y + 0.0005, z), (FLOWER_CENTRE, FLOWER_CENTRE, PETAL[2] * 1.1), 0.0, segs=8, rings=4, material=LACQUER_SLOT)


def _inlay(bm, ctx, z, top, x_ring):
    """A vine along the grip: flowers at the dumped Inlay x's with leaves and dots between, all in the pearl slot."""
    flowers = sorted({p["cf"]["pos"][0] for p in _piece(ctx, INLAY_PIECE)})
    y = top + INLAY_SINK
    for fx in flowers:
        _flower(bm, fx, y, z)
    for a, b in zip(flowers, flowers[1:]):
        mid = (a + b) / 2
        _blob(bm, (mid, y, z), LEAF, 0.0)  # a leaf lying along the vine
        for d in (-1, 1):
            _blob(bm, (mid + d * 0.02, y, z), (VINE_DOT,) * 3, 0.0, segs=6, rings=4)
    # the vine also trails out past the last flower toward the ring and ends in a bud
    last = flowers[-1]
    _blob(bm, ((last + x_ring) / 2, y, z), LEAF, 0.0)
    _blob(bm, (last + 0.043, y, z), (0.004, 0.0035, 0.003), 0.0, segs=6, rings=4)
    # and before the first flower, a bud toward the end cap
    _blob(bm, (flowers[0] - 0.036, y, z), (0.004, 0.0035, 0.003), 0.0, segs=6, rings=4)


def build(ctx):
    u = ctx.unit
    knots = _knots(ctx)
    stations = _stations(ctx, knots)
    rx, *_ = _ring_spec(ctx)
    bm = bmesh.new()
    top = knots[0][2]
    for g in _piece(ctx, GRIP_PIECE):
        z = g["cf"]["pos"][2]
        _stick(bm, z, stations)
        _inlay(bm, ctx, z, top, rx)
    mesh = C.to_object(MESH_NAME, bm, [ctx.material(LACQUER_FINISH), ctx.material(NACRE_FINISH)], u)
    C.sharpen(mesh, SHARP)
    geometry.smooth(mesh)
    rough = materials.SURFACE["SmoothPlastic"][0] * (1 - materials.REFLECT_SMOOTHING * ctx.specs["finishes"][LACQUER_FINISH]["reflectance"])
    C.render_rim()
    return [ctx.tag(mesh, KIND_TEXTURED, uniform={MAP_METALNESS: 0.0, MAP_ROUGHNESS: round(rough, 2)})]
