"""obsidian_chopsticks: a pair of square-section chopsticks of black volcanic glass. Each stick is one lofted bar with a
flat underside, knapped down every long edge: a run of shallow concave flake scars, each scar widest at its middle and
meeting the next in a crisp ridge, tapering to a fine tip. Three meshes:
- ObsidianChopsticks (textured): colour (the black glass in soft flow bands of value, lighter on its thin knapped
  edges) and normal (the ripple rings each conchoidal flake leaves). Glossy and non-metal: uniform roughness and
  metalness.
- ObsidianCollars (textured): turned gold collars with two cut lines, colour only (gold in soft value drift, rubbed
  brighter); their own metalness, so their own mesh.
- ObsidianSeam (glow): the lit seam along each grip, untextured; the game colours it."""
import math
import random

from items import _chop_kit as K
from lib import materials
from lib.ctx import KIND_GLOW, KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS

TEX_SIZE = 1024  # the user: chopsticks' fine normal detail (stipple, knurl, hammer marks) needs the larger atlas

DETAILS = (
    ("grip: seam and collar", (-0.24, 0.015, 0.0), 0.5, 30, 45),
    ("grip end, top", (-0.4, 0.015, 0.0), 0.2, 0, 80),
    ("tips: knapped edges", (0.38, 0.008, 0.0), 0.3, 25, 30),
)

STICKS_MESH, RINGS_MESH, SEAM_MESH = "ObsidianChopsticks", "ObsidianCollars", "ObsidianSeam"
BODY_PIECE, SEAM_PIECE, RING_PIECE = "Grip", "Seam", "Ring"
STATION = 0.008  # item units: every flake scar gets a few rows besides its ridges
CHAMFER = 0.2  # a ridge's facet size as a fraction of the thinner side
SCAR_DEPTH = 0.55  # how much wider a facet is at the middle of its scar (fraction)
SCAR_SCOOP = 0.22  # how far a facet's middle is hollowed in, as a fraction of its width (the concave flake)
SCAR_LENGTH = (0.025, 0.06)  # item units, a scar's length range
SEED = 2100
GLASS_ROUGHNESS = 0.12  # polished volcanic glass, glossier than the lacquer finish's plastic
SHARP_ANGLE = math.radians(30)
COLLAR_CORNER, COLLAR_SEGMENTS = 0.3, 3
COLLAR_LINES = ((0.28, 0.07), (0.72, 0.07))
COLLAR_LINE_DEPTH = 0.05
SEAM_SINK = 0.0005  # the seam's underside sits this far inside the grip's top (item units)
SEAM_UNDER_RING = 0.0008  # the seam's top is this far under the collar's top so they never share a plane
SEAM_ROUND = ((0.0, 0.35), (0.004, 0.8), (0.012, 1.0))
SEAM_STATION = 0.01
# surface (studs)
FLAKE = 1 / 0.03  # flake cells per stud
RIPPLE_PITCH = 0.004
RIPPLE_RELIEF = 0.0003


def _scars(rng, x0, x1):
    """Scar boundaries along one edge: [(start, end)]."""
    out, x = [], x0 - rng.uniform(0, SCAR_LENGTH[1])
    while x < x1:
        n = x + rng.uniform(*SCAR_LENGTH)
        out.append((x, n))
        x = n
    return out


def _scar_at(scars, x):
    """0 at a ridge between scars, 1 at a scar's middle."""
    for a, b in scars:
        if a <= x <= b:
            return math.sin(math.pi * (x - a) / (b - a)) ** 0.7
    return 0.0


def _profile(w, h, x, scars):
    """Square section (z, y), flat underside at y = 0, counter-clockwise; each corner cut by a facet that widens and
    hollows through each flake scar."""
    pts = []
    corners = ((w / 2, 0.0), (w / 2, h), (-w / 2, h), (-w / 2, 0.0))
    for i, (cz, cy) in enumerate(corners):
        s = _scar_at(scars[i], x)
        c = CHAMFER * min(w, h) * (1 + SCAR_DEPTH * s)
        sz, sy = (-1 if cz > 0 else 1), (1 if cy == 0 else -1)
        # the facet's end on the side arriving at the corner, its hollowed middle, its end on the side leaving it
        a, b = (cz + sz * c, cy), (cz, cy + sy * c)
        if i % 2:
            a, b = b, a
        mid = ((a[0] + b[0]) / 2 + sz * c * SCAR_SCOOP * s * 0.5, (a[1] + b[1]) / 2 + sy * c * SCAR_SCOOP * s * 0.5)
        pts += [a, mid, b]
    return pts


def _glass(mat):
    t = K.Tex(mat)
    flow = t.noise(t.coords((22.0, 6.0, 6.0)), 1.0, 5.0, 0.6, distortion=1.5)  # flow bands along the stick
    wear = t.wear(0.04, 0.3)
    value = t.mul(t.remap(flow, 0.3, 0.7, 0.8, 1.1), t.math("MULTIPLY_ADD", wear, 0.18, 1.0))
    t.colour(value, t.remap(flow, 0.3, 0.7, 0.9, 1.12))
    cells = t.voronoi(t.coords(), FLAKE, out="Distance")
    rings = t.math("SINE", t.mul(cells, 2 * math.pi / (RIPPLE_PITCH * FLAKE)))
    t.bump(t.mul(rings, t.remap(cells, 0.0, 0.7, 1.0, 0.2)), RIPPLE_RELIEF)


def _gold(mat):
    t = K.Tex(mat)
    drift = t.noise(t.coords(offset=(0.9, 1.4, 0.2)), 40.0, 4.0, 0.5)
    wear = t.wear()
    t.colour(t.mul(t.remap(drift, 0.3, 0.7, 0.92, 1.05), t.math("MULTIPLY_ADD", wear, 0.12, 1.0)),
             t.remap(drift, 0.3, 0.7, 1.04, 0.96))


def build(ctx):
    knots = K.stick_knots(ctx)
    body = K.pieces(ctx, BODY_PIECE)
    glass = ctx.material(body[0]["finish"])
    rng = random.Random(SEED)
    x0, x1 = knots[0][0], knots[-1][0]
    sticks = []
    for i, g in enumerate(body):
        scars = [_scars(rng, x0, x1) for _ in range(4)]
        ridges = [a for edge in scars for a, _ in edge]
        sticks.append(K.loft(ctx, "Stick%d" % i, K.stick_rows(knots, g["cf"]["pos"][2], STATION, extra=ridges),
                             lambda w, h, x, sc=scars: _profile(w, h, x, sc)))
    stick_mesh = K.finish_mesh(STICKS_MESH, sticks, (glass,), sharp=SHARP_ANGLE)
    metal = materials.SURFACE[ctx.specs["finishes"][body[0]["finish"]]["material"]][1]
    K.set_surface(glass, GLASS_ROUGHNESS, metal)
    _glass(glass)

    ring_p = K.pieces(ctx, RING_PIECE)
    gold = ctx.material(ring_p[0]["finish"])

    def lines(t):
        return 1.0 - sum(COLLAR_LINE_DEPTH * math.exp(-((t - c) / w) ** 2) for c, w in COLLAR_LINES)

    rings = [K.collar(ctx, "Collar", p, knots, COLLAR_CORNER, COLLAR_SEGMENTS, steps=16, crown=lines) for p in ring_p]
    ring_mesh = K.finish_mesh(RINGS_MESH, rings, (gold,))
    foil_rough = materials.SURFACE["Foil"][0]
    gold_metal = materials.SURFACE[ctx.specs["finishes"][ring_p[0]["finish"]]["material"]][1]
    K.set_surface(gold, foil_rough, gold_metal)
    _gold(gold)

    ring_top = max(p["cf"]["pos"][1] + p["size"][1] / 2 for p in ring_p)
    seams = []
    for s in K.pieces(ctx, SEAM_PIECE):
        sx, sy, sz = s["size"]
        cx, cy, cz = s["cf"]["pos"]
        base = cy - sy / 2 - SEAM_SINK
        top = min(cy + sy / 2, ring_top - SEAM_UNDER_RING)
        a, b = cx - sx / 2, cx + sx / 2
        n = int(round(sx / SEAM_STATION))
        xs = {round(a + sx * k / n, 5) for k in range(n + 1)}
        xs |= {round(a + d, 5) for d, _ in SEAM_ROUND} | {round(b - d, 5) for d, _ in SEAM_ROUND}
        srows = []
        for x in sorted(xs):
            sc = 1.0
            if x - a <= SEAM_ROUND[-1][0]:
                sc = K.ramp(SEAM_ROUND, x - a)
            if b - x <= SEAM_ROUND[-1][0]:
                sc = K.ramp(SEAM_ROUND, b - x)
            srows.append((x, cz, sz * sc, (top - base) * sc, base))
        seams.append(K.loft(ctx, "Seam", srows, lambda w, h, x: _seam_profile(w, h)))
    lit = K.pieces(ctx, SEAM_PIECE)[0]["finish"]
    seam_mesh = K.finish_mesh(SEAM_MESH, seams, (ctx.material(lit),))
    return [
        ctx.tag(stick_mesh, KIND_TEXTURED, maps=(MAP_COLOR, MAP_NORMAL),
                uniform={MAP_METALNESS: metal, MAP_ROUGHNESS: GLASS_ROUGHNESS}),
        ctx.tag(ring_mesh, KIND_TEXTURED, uniform={MAP_METALNESS: gold_metal, MAP_ROUGHNESS: foil_rough}),
        ctx.tag(seam_mesh, KIND_GLOW, glow_finish=lit),
    ]


def _seam_profile(w, h):
    """A low rounded bead (z, y) on a flat base, counter-clockwise."""
    n = 6
    return [(w / 2 * math.cos(math.pi * k / n), h * math.sin(math.pi * k / n) ** 0.6) for k in range(n + 1)]
