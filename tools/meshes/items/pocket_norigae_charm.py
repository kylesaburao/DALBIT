"""NORIGAE CHARM (POCKET): a Korean norigae hung from the breast pocket. Top to bottom: a hanging loop of doubled
Moonstone cord, bound under a small cord wrap; a polished Moonstone bead; a maedeup knot; a SignalRed silk tassel.

The knot is tied as maedeup is, in a doubled cord (two cords side by side all the way round): a woven square at its
heart, where two cords run across and two run down, each passing alternately over and under the others, and four
round ears at its corners, so one closed cord runs across, out into an ear, down, out into the next ear and so on.
The cord from the bead runs straight down behind the woven heart to the tassel. Each cord is a two-ply twist.

The tassel (sul): a fluted silk head, three turns of Moonstone cord wrapped round its neck, and a skirt: a bundle of
silk threads fluting out a little, its hem cut slightly uneven, with loose strands standing off its surface.

One textured mesh, three materials (cord, silk, bead), colour and normal maps: the colour map carries the cords' ply
(lighter on each ply's crest, deeper in the twist) and the silk's sheen and drift, the normal map the silk's fine
threads and the cord's twill, which geometry can't carry at this size. Roughness and metalness are uniform swatches:
both cord and tassel are silk (the bead, a satin-polished stone, takes the same value), and nothing is metal.

Frame and unit come from pocket_umbra_square (FRAME_FROM): the anchor is the breast pocket on UpperTorso, 1 unit = 2
studs, the chest is z = 0 and out from it is -z; the pocket square's welt is at y = 0, z = -0.036. The charm hangs
straight down from the welt's top edge, its centre line at z = CHARM_Z, so every strand stays off the chest."""
import math

import bmesh
import mathutils

from lib import frames, geometry
from lib.ctx import KIND_TEXTURED, MAP_COLOR, MAP_METALNESS, MAP_NORMAL, MAP_ROUGHNESS

from . import _batch3_common as C
from . import _pin_kit as K

ITEM_ID = "pocket_norigae_charm"
FRAME_FROM = "pocket_umbra_square"
MESH_NAME = "NorigaeCharm"
STONE_FINISH, SILK_FINISH = "Moonstone", "SignalRed"
SLOT_CORD, SLOT_SILK, SLOT_BEAD = 0, 1, 2

DETAILS = (
    ("knot", (0, -0.118, -0.075), 0.11, 0, 5),
    ("knot, raking", (0, -0.118, -0.075), 0.11, 35, 25),
    ("loop and bead", (0, -0.03, -0.075), 0.12, 20, 10),
    ("tassel head", (0, -0.2, -0.075), 0.12, 25, 15),
    ("whole charm, side", (0, -0.15, -0.075), 0.4, 90, 5),
)

CHARM_Z = -0.075  # the centre line's distance out from the chest (item units); the welt is at -0.036
TOP_Y = 0.02  # the loop's top, just over the welt's upper edge
CORD_R = 0.0029  # one cord's radius; a doubled cord is two side by side
PAIR_GAP = 0.0003  # between the two cords of a pair
PLY, PLY_PITCH = 0.16, 0.010  # a cord's two-ply twist: radius ripple (fraction), length of one turn
STEP = 0.0031  # between a cord's rings
CORD_SIDES = 8
LOOP_W, LOOP_BOTTOM = 0.016, -0.03  # the hanging loop's half width and bottom
LOOP_WRAP = (-0.034, 0.0072, 2, 0.0022)  # the wrap under the loop: centre y, radius, turns, cord radius
BEAD = (-0.058, 0.0150)  # bead centre y, radius
KNOT_Y = -0.112  # the woven heart's centre
KNOT_G, KNOT_E = 0.0068, 0.0125  # the heart's cords sit +-G from its centre and run out to +-E
KNOT_A = 0.0045  # how far a cord rises over or dips under at a crossing
EAR_L, EAR_PUSH = 0.040, 0.45  # an ear's handle length and its push outward along the diagonal
BEHIND = 2.0  # the through cord sits this many KNOT_A behind the heart
HEAD = (-0.178, 0.0175)  # tassel head centre y, radius
HEAD_FLUTES, HEAD_FLUTE = 18, 0.06
NECK_WRAP = (-0.196, 0.0122, 3, 0.0026, 0.0035)  # centre y, radius, turns, cord radius, pitch per turn
SKIRT_TOP, SKIRT_LEN = -0.199, 0.125
SKIRT_R = (0.0105, 0.0235)  # the skirt's radius at its top and hem
SKIRT_RINGS, SKIRT_SEGS, SKIRT_FLUTES, SKIRT_FLUTE = 12, 60, 15, 0.08
HEM_JAG = 0.006  # the hem's unevenness
STRANDS, STRAND_R = 12, 0.0017
CREST_GAIN = 7.0  # vertex curvature to the mask's crest and trough


def _depth(d):
    """A depth toward the viewer (item units) as an item-frame z."""
    return CHARM_Z - d


def _resample(pts, step):
    """The polyline re-sampled at even arc-length spacing near `step`, keeping its two ends."""
    runs = [0.0]
    for a, b in zip(pts, pts[1:]):
        runs.append(runs[-1] + (b - a).length)
    n = max(int(round(runs[-1] / step)), 1)
    out, j = [], 0
    for k in range(n + 1):
        d = runs[-1] * k / n
        while j < len(runs) - 2 and runs[j + 1] < d:
            j += 1
        seg = runs[j + 1] - runs[j]
        f = (d - runs[j]) / seg if seg > 0 else 0.0
        out.append(pts[j] + (pts[j + 1] - pts[j]) * f)
    return out


def _tube(bm, pts, radius, slot, sides=CORD_SIDES, closed=False, ply=PLY, phase=0.0):
    """A round tube through pts (item frame, item units) with a two-ply twist ripple turning along it. Its frames are
    carried along the path without twisting; round a closed path the frame's drift and the twist's count are evened
    out so the seam closes cleanly."""
    n = len(pts)
    tans, sides_v, prev = [], [], None
    for i in range(n):
        a = pts[(i - 1) % n] if closed else pts[max(i - 1, 0)]
        b = pts[(i + 1) % n] if closed else pts[min(i + 1, n - 1)]
        t = (b - a).normalized()
        ref = mathutils.Vector((0, 0, 1)) if abs(t.z) < 0.9 else mathutils.Vector((1, 0, 0))
        side = (prev - t * prev.dot(t)).normalized() if prev is not None else t.cross(ref).normalized()
        tans.append(t)
        sides_v.append(side)
        prev = side
    runs = [0.0]
    for i in range(1, n):
        runs.append(runs[-1] + (pts[i] - pts[i - 1]).length)
    pitch = PLY_PITCH
    if closed:
        back = (prev - tans[0] * prev.dot(tans[0])).normalized()  # the frame carried once round, against the start
        drift = math.atan2(tans[0].dot(sides_v[0].cross(back)), sides_v[0].dot(back))
        sides_v = [mathutils.Quaternion(tans[i], -drift * i / n) @ sides_v[i] for i in range(n)]
        total = runs[-1] + (pts[0] - pts[-1]).length
        pitch = total / max(round(total / PLY_PITCH), 1)
    rows = []
    for i in range(n):
        side = sides_v[i]
        up = tans[i].cross(side)
        turn = 2 * math.pi * runs[i] / pitch + phase
        rows.append([bm.verts.new(pts[i] + (side * math.cos(2 * math.pi * k / sides) + up * math.sin(2 * math.pi * k / sides))
                                  * radius * (1 - ply / 2 + ply / 2 * math.cos(2 * (2 * math.pi * k / sides - turn))))
                     for k in range(sides)])
    for i in range(n if closed else n - 1):
        r0, r1 = rows[i], rows[(i + 1) % n]
        for k in range(sides):
            k2 = (k + 1) % sides
            bm.faces.new((r0[k], r0[k2], r1[k2], r1[k])).material_index = slot
    if not closed:
        for row in (rows[0][::-1], rows[-1]):
            bm.faces.new(row).material_index = slot


def _doubled(bm, pts, slot, closed=False, sides=CORD_SIDES):
    """Two cords side by side along a centre line (item frame), offset across it in the charm's plane."""
    n = len(pts)
    off = CORD_R + PAIR_GAP / 2
    for sgn, phase in ((1, 0.0), (-1, math.pi / 2)):
        line = []
        for i in range(n):
            a = pts[(i - 1) % n] if closed else pts[max(i - 1, 0)]
            b = pts[(i + 1) % n] if closed else pts[min(i + 1, n - 1)]
            t = (b - a)
            across = mathutils.Vector((-t.y, t.x, 0.0))
            across = across.normalized() if across.length > 1e-9 else mathutils.Vector((1, 0, 0))
            line.append(pts[i] + across * off * sgn)
        _tube(bm, line, CORD_R, slot, sides=sides, closed=closed, phase=phase)


def _bezier(p0, p1, p2, p3, n):
    return [p0 * (1 - u) ** 3 + p1 * 3 * u * (1 - u) ** 2 + p2 * 3 * u * u * (1 - u) + p3 * u ** 3
            for u in (k / n for k in range(n + 1))]


def _knot_path():
    """The knot's closed centre line (item frame): across, ear, down, ear, ... with its over-under depths."""
    g, e, A = KNOT_G, KNOT_E, KNOT_A

    def window(v):
        x = abs(v)
        return 1.0 if x <= g else max(0.0, 1.0 - ((x - g) / (e - g)) ** 2)

    def strand(p0, p1, depth_fn):
        n = max(int((p1 - p0).length / (STEP * 0.5)), 4)
        out = []
        for k in range(n):
            p = p0 + (p1 - p0) * (k / n)
            out.append(mathutils.Vector((p.x, p.y, depth_fn(p))))
        return out

    def ear(p0, d0, p3, d3, diag):
        out = mathutils.Vector(diag).normalized()
        p1 = p0 + d0 * EAR_L + out * EAR_L * EAR_PUSH
        p2 = p3 - d3 * EAR_L + out * EAR_L * EAR_PUSH
        pts = _bezier(p0, p1, p2, p3, 48)
        return [mathutils.Vector((p.x, p.y, 0.0)) for p in pts[:-1]]

    V = mathutils.Vector
    c = math.pi / (2 * g)
    h1 = lambda p: A * math.cos(c * (p.x + g)) * window(p.x)  # noqa: E731 (over V1, under V2)
    h2 = lambda p: -A * math.cos(c * (p.x + g)) * window(p.x)  # noqa: E731
    v1 = lambda p: -A * math.cos(c * (p.y - g)) * window(p.y)  # noqa: E731 (under H1, over H2)
    v2 = lambda p: A * math.cos(c * (p.y - g)) * window(p.y)  # noqa: E731
    path = []
    path += ear(V((-e, g, 0)), V((-1, 0, 0)), V((-g, e, 0)), V((0, -1, 0)), (-1, 1, 0))
    path += strand(V((-g, e, 0)), V((-g, -e, 0)), v1)
    path += ear(V((-g, -e, 0)), V((0, -1, 0)), V((-e, -g, 0)), V((1, 0, 0)), (-1, -1, 0))
    path += strand(V((-e, -g, 0)), V((e, -g, 0)), h2)
    path += ear(V((e, -g, 0)), V((1, 0, 0)), V((g, -e, 0)), V((0, 1, 0)), (1, -1, 0))
    path += strand(V((g, -e, 0)), V((g, e, 0)), v2)
    path += ear(V((g, e, 0)), V((0, 1, 0)), V((e, g, 0)), V((-1, 0, 0)), (1, 1, 0))
    path += strand(V((e, g, 0)), V((-e, g, 0)), h1)
    path = _resample(path + [path[0]], STEP)[:-1]
    return [V((p.x, KNOT_Y + p.y, _depth(p.z))) for p in path]


def _loop(bm):
    """The hanging loop: a doubled cord from the wrap, up over the welt and back down, closed under the wrap."""
    cy, b = (TOP_Y + LOOP_BOTTOM) / 2, (TOP_Y - LOOP_BOTTOM) / 2
    pts = [mathutils.Vector((LOOP_W * math.sin(2 * math.pi * i / 72) * (1 - 0.35 * math.cos(2 * math.pi * i / 72)),
                             cy - b * math.cos(2 * math.pi * i / 72), CHARM_Z)) for i in range(72)]
    _doubled(bm, _resample(pts + [pts[0]], STEP)[:-1], SLOT_CORD, closed=True)
    wy, wr, turns, cr = LOOP_WRAP
    _helix(bm, wy, wr, turns, cr, 0.0028)


def _helix(bm, cy, radius, turns, cord_r, pitch):
    n = int(turns * 22)
    pts = [mathutils.Vector((radius * math.cos(2 * math.pi * turns * k / n), cy + pitch * turns * (0.5 - k / n),
                             CHARM_Z + radius * math.sin(2 * math.pi * turns * k / n))) for k in range(n + 1)]
    _tube(bm, pts, cord_r, SLOT_CORD, sides=6, ply=0.0)


def _through_cord(bm):
    """The doubled cord from the bead down behind the knot's heart to the tassel head."""
    top, bottom = BEAD[0] - BEAD[1] * 0.6, HEAD[0] + HEAD[1] * 0.7
    pts = []
    n = int((top - bottom) / STEP)
    for k in range(n + 1):
        y = top + (bottom - top) * k / n
        behind = math.exp(-((y - KNOT_Y) / (KNOT_E * 1.3)) ** 4)
        pts.append(mathutils.Vector((0.0, y, _depth(-BEHIND * KNOT_A * behind))))
    _doubled(bm, pts, SLOT_CORD, sides=6)


def _ball(bm, centre, radius, slot, squash=(1, 1, 1), segs=24, rings=12, flutes=0, flute=0.0):
    grid = []
    for j in range(rings + 1):
        phi = math.pi * j / rings
        row = []
        for i in range(segs if 0 < j < rings else 1):
            th = 2 * math.pi * i / segs
            r = radius * (1 - flute * abs(math.sin(flutes * th / 2)) * math.sin(phi) ** 2) if flutes else radius
            row.append(bm.verts.new(mathutils.Vector((centre[0] + r * squash[0] * math.sin(phi) * math.cos(th),
                                                       centre[1] + radius * squash[1] * math.cos(phi),
                                                       centre[2] + r * squash[2] * math.sin(phi) * math.sin(th)))))
        grid.append(row)
    for j in range(rings):
        a, b = grid[j], grid[j + 1]
        for i in range(max(len(a), len(b))):
            if len(a) == 1:
                f = bm.faces.new((a[0], b[(i + 1) % len(b)], b[i % len(b)]))
            elif len(b) == 1:
                f = bm.faces.new((a[i % len(a)], a[(i + 1) % len(a)], b[0]))
            else:
                f = bm.faces.new((a[i], a[(i + 1) % len(a)], b[(i + 1) % len(b)], b[i]))
            f.material_index = slot


def _skirt(bm):
    """The tassel's thread bundle: a fluted shell flaring a little to an uneven cut hem, closed by the cut ends."""
    rows = []
    for j in range(SKIRT_RINGS + 1):
        t = j / SKIRT_RINGS
        row = []
        for i in range(SKIRT_SEGS):
            th = 2 * math.pi * i / SKIRT_SEGS
            r = SKIRT_R[0] + (SKIRT_R[1] - SKIRT_R[0]) * t ** 0.8
            r *= 1 - SKIRT_FLUTE * abs(math.sin(SKIRT_FLUTES * (th + 0.25 * t) / 2)) ** 0.7
            y = SKIRT_TOP - SKIRT_LEN * t
            if j == SKIRT_RINGS:
                y += HEM_JAG * (0.5 + 0.5 * math.sin(7 * th) * math.cos(3 * th + 1.1))
            row.append(bm.verts.new((r * math.cos(th), y, CHARM_Z + r * math.sin(th))))
        rows.append(row)
    for r0, r1 in zip(rows, rows[1:]):
        for i in range(SKIRT_SEGS):
            i2 = (i + 1) % SKIRT_SEGS
            bm.faces.new((r0[i], r1[i], r1[i2], r0[i2])).material_index = SLOT_SILK
    hem = bm.verts.new((0.0, SKIRT_TOP - SKIRT_LEN + HEM_JAG, CHARM_Z))
    for i in range(SKIRT_SEGS):
        bm.faces.new((rows[-1][i], hem, rows[-1][(i + 1) % SKIRT_SEGS])).material_index = SLOT_SILK
    top = bm.verts.new((0.0, SKIRT_TOP, CHARM_Z))
    for i in range(SKIRT_SEGS):
        bm.faces.new((rows[0][(i + 1) % SKIRT_SEGS], top, rows[0][i])).material_index = SLOT_SILK
    for s in range(STRANDS):  # loose strands standing off the bundle
        a = 2 * math.pi * (s + 0.5) / STRANDS
        pts = []
        for k in range(9):
            t = k / 8
            r = SKIRT_R[0] + (SKIRT_R[1] - SKIRT_R[0]) * t ** 0.8 + STRAND_R * 0.8
            wob = 0.0015 * math.sin(2 * math.pi * (t * 1.3 + s * 0.37))
            ang = a + 0.25 * t
            pts.append(mathutils.Vector(((r + wob) * math.cos(ang), SKIRT_TOP - 0.004 - (SKIRT_LEN - 0.004) * t * (0.97 + 0.03 * math.sin(s)),
                                         CHARM_Z + (r + wob) * math.sin(ang))))
        _tube(bm, pts, STRAND_R, SLOT_SILK, sides=5, ply=0.0)


def _tassel(bm):
    hy, hr = HEAD
    _ball(bm, (0, hy, CHARM_Z), hr, SLOT_SILK, squash=(1, 1.08, 1), segs=30, rings=12, flutes=HEAD_FLUTES,
          flute=HEAD_FLUTE)
    cy, r, turns, cr, pitch = NECK_WRAP
    _helix(bm, cy, r, turns, cr, pitch)
    _skirt(bm)


def _mask(co, centre, normal, slot, curv):
    crest, trough = min(max(curv * CREST_GAIN, 0.0), 1.0), min(max(-curv * CREST_GAIN, 0.0), 1.0)
    if slot == SLOT_BEAD:
        return 0.0, 0.0, 0.0
    return crest, trough, 0.0


def build(ctx):
    u = ctx.unit
    bm = bmesh.new()
    _loop(bm)
    _ball(bm, (0, BEAD[0], CHARM_Z), BEAD[1], SLOT_BEAD, squash=(1, 0.92, 1), segs=24, rings=12)
    _doubled(bm, _knot_path(), SLOT_CORD, closed=True)
    _through_cord(bm)
    _tassel(bm)
    cord, _ = K.silk_finish(ctx, STONE_FINISH, "NorigaeCord", sheen=0.10, fold_dark=0.30, drift=0.03,
                            weave_scale=260.0, weave_bump=0.12, rough=K.SILK_ROUGH)
    silk, _ = K.silk_finish(ctx, SILK_FINISH, "NorigaeSilk", sheen=0.16, fold_dark=0.40, drift=0.06,
                            weave_bump=0.30, rough=K.SILK_ROUGH, threads=2400.0)
    bead, _ = K.enamel_finish(ctx, STONE_FINISH, "NorigaeBead", depth=0.05, edge_glow=0.0, mottle=0.04,
                              gloss=K.SILK_ROUGH)
    mesh = C.to_object(MESH_NAME, bm, [cord, silk, bead], u)
    K.clean_mesh(mesh)
    C.sharpen(mesh, math.radians(70))
    geometry.smooth(mesh)
    K.write_mask(mesh, _mask, u, frame=frames.P4, per_vertex=K.vertex_curvature(mesh, rings=1))
    C.render_rim()
    return [ctx.tag(mesh, KIND_TEXTURED, maps=(MAP_COLOR, MAP_NORMAL),
                    uniform={MAP_METALNESS: 0.0, MAP_ROUGHNESS: K.SILK_ROUGH})]
