"""GAT 2100 (HEAD): the Korean scholar's gat in a sleek 2100 form, two meshes.

GatHat (colour map; uniform roughness and metalness): a short, near-straight crown about the head's width and a very
wide, nearly flat brim, both an open weave you see the head and the light through. The weave is geometry, not alpha:
fine concentric strands with radial ribs laid over them (vertical ribs on the crown wall), each strand a two-layer
sheet (a top face and a bottom face, no side walls, wound explicitly). Solid only where a real gat is bound: the rolled
brim edge, the brim's root ring, the crown's rolled top edge and a small top boss. The chin strings (gatkkeun) are
fine black cords hanging from under the brim's root at each side to about the chin. GatBand (colour map; uniform
metalness and roughness): the thin brass hatband round the crown's foot with two fine grooves, and the brass beads
threaded on the chin strings. Two meshes because brass needs metalness 1 and low roughness while the cloth needs 0
and high.

Frame and unit come from head_black_cap (FRAME_FROM): the origin is the top of the head (anchor [0, 0.5, 0] on Head),
1 unit = 1.2 studs (Head Y). The crown's foot sits at the head's radius (where the cap's band does) and the brim keeps
its size and height."""
import math

from mathutils import Vector as V

from items import _batch3_common as C
from items import _hat_kit as kit
from lib import materials
from lib.ctx import KIND_TEXTURED, MAP_METALNESS, MAP_ROUGHNESS

ITEM_ID = "head_gat_2100"
FRAME_FROM = "head_black_cap"
HAT_NAME = "GatHat"
BAND_NAME = "GatBand"
CLOTH_FINISH, BRASS_FINISH = "BlackCloth", "BrassShade"
CLOTH_ROUGHNESS = materials.SURFACE["Fabric"][0]  # BlackCloth's dumped Roblox material is Fabric

DETAILS = (
    ("brim weave from above", (0.55, -0.22, -0.45), 0.55, 25, 55),
    ("crown wall and band", (0.0, 0.05, -0.5), 0.75, 15, 10),
    ("brim edge, side", (0.9, -0.24, -0.2), 0.4, 70, 12),
    ("chin string and beads", (0.53, -0.62, -0.1), 0.55, 80, 5),
)

# Units are item units (1.2 studs). The head's radius is 0.5 (the cap's band sits inside it at 0.5).
SEG = 72  # segments round a ring
CROWN_Y0, CROWN_Y1 = -0.2, 0.36  # crown foot (the brim's root) and top
CROWN_R0, CROWN_R1 = 0.51, 0.475  # crown strand radius at the foot and the top: nearly straight
BRIM_R0, BRIM_ROOT_R = 0.5, 0.565  # the solid root ring's inner and outer radius
BRIM_RIM_R, BRIM_RIM_TUBE = 0.952, 0.012  # the rolled brim edge: centre radius, tube radius
BRIM_DROP = 0.05  # the brim falls this much from root to edge
BRIM_SQUASH = 0.94  # the brim's front-to-back depth over its width at the edge (a real gat's is a touch oval)
STRAND_HALF = 0.0028  # half the thickness of a concentric strand (its two layers sit this far either side)
RIB_LO, RIB_HI = 0.0036, 0.0085  # a rib's two layers, outward of the strand surface: ribs lie over the strands
BRIM_RINGS, BRIM_RING_FROM, BRIM_RING_TO = 14, 0.585, 0.93  # concentric strands: count, first and last radius
RING_W = 0.008  # concentric strand width (about a third of the pitch: the weave is about half open)
BRIM_RIBS, RIB_W0, RIB_W1 = 144, 0.006, 0.009  # radial ribs: count, width at the root and at the edge
WALL_RINGS, WALL_RING_W = 12, 0.011  # horizontal strands up the crown wall: a real crown is a closer weave than its brim
WALL_RIBS, WALL_RIB_W = 120, 0.009
TOP_RINGS, TOP_RING_FROM = 5, 0.13  # concentric strands on the top, from this radius out to the rim
TOP_RIBS, TOP_RIB_W = 36, 0.008
TOP_BOSS_R = 0.07  # the small solid boss at the top's centre
TOP_RIM_TUBE = 0.013
TUBE_SIDES = 6
TOP_DOME = 0.012  # the top rises this much to its centre
BAND_Y0, BAND_Y1 = -0.19, -0.125  # hatband height range
BAND_OUT = 0.016  # the band stands this far outside the crown strands (clear of the ribs)
BAND_GROOVES = (0.25, 0.75)
BAND_GROOVE_DEPTH = 0.004
BAND_EDGE = 0.007
CORD_R = 0.0055
CORD_PATH = ((0.53, -0.212, 0.0), (0.533, -0.3, -0.02), (0.538, -0.45, -0.06), (0.538, -0.62, -0.11),
             (0.532, -0.8, -0.16), (0.522, -0.93, -0.2), (0.515, -0.985, -0.22))  # right cord; the left mirrors it
BEAD_TS = (0.34, 0.47, 0.59, 0.7, 0.8, 0.89)  # beads along the cord (fraction of its length)
BEAD_R, BEAD_LONG = 0.012, 1.25  # bead radius and its length along the cord over its width
END_BEAD_R = 0.017
COLOUR_SCALE, COLOUR_AMOUNT = 9.0, 0.22  # per-strand value variation (lacquered horsehair catches light unevenly)


def crown_r(y):
    return CROWN_R0 + (CROWN_R1 - CROWN_R0) * (y - CROWN_Y0) / (CROWN_Y1 - CROWN_Y0)


def brim_t(r):
    return max(0.0, min(1.0, (r - BRIM_R0) / (BRIM_RIM_R - BRIM_R0)))


def brim_pt(r, th):
    """A point on the brim's surface at radius r, angle th (from +X toward +Z), and its normal."""
    t = brim_t(r)
    sq = 1 - (1 - BRIM_SQUASH) * t
    y = CROWN_Y0 - BRIM_DROP * t * t
    p = V((r * math.cos(th), y, r * sq * math.sin(th)))
    slope = 2 * BRIM_DROP * t / (BRIM_RIM_R - BRIM_R0)  # dy/dr
    n = V((slope * math.cos(th), 1.0, slope * math.sin(th))).normalized()
    return p, n


def _thetas(n, off=0.0):
    return [2 * math.pi * (k + off) / n for k in range(n)]


def brim(mb):
    ths = _thetas(SEG)
    for k in range(BRIM_RINGS):  # concentric strands
        rc = BRIM_RING_FROM + (BRIM_RING_TO - BRIM_RING_FROM) * k / (BRIM_RINGS - 1)
        rows, nrms = [], []
        for r in (rc - RING_W / 2, rc + RING_W / 2):
            pts = [brim_pt(r, th) for th in ths]
            rows.append([p for p, _ in pts])
            nrms.append([n for _, n in pts])
        kit.sheet(mb, rows, nrms, -STRAND_HALF, STRAND_HALF, wrap=True)
    r_in, r_out = BRIM_ROOT_R - 0.01, BRIM_RIM_R - 0.004
    for th in _thetas(BRIM_RIBS, 0.5):  # radial ribs over them, widening outward
        steps = [r_in + (r_out - r_in) * k / 2 for k in range(3)]  # the brim is nearly flat: two cells follow its fall
        rows, nrms = [], []
        for side in (-1, 1):
            row, nr = [], []
            for r in steps:
                w = RIB_W0 + (RIB_W1 - RIB_W0) * (r - r_in) / (r_out - r_in)
                p, n = brim_pt(r, th + side * w / 2 / r)
                row.append(p)
                nr.append(n)
            rows.append(row)
            nrms.append(nr)
        kit.sheet(mb, rows, nrms, RIB_LO, RIB_HI)
    # the solid root ring (a closed section revolved) and the rolled edge (a closed tube)
    root = [(BRIM_R0, -0.007), (BRIM_ROOT_R - 0.006, -0.006), (BRIM_ROOT_R, -0.001), (BRIM_ROOT_R - 0.006, 0.006),
            (BRIM_R0, 0.007)]
    rows = []
    for r, dy in root:
        rows.append([mb.vert(brim_pt(r, th)[0] + V((0, dy, 0))) for th in ths])
    mb.grid(rows + [rows[0]], wrap_cols=True)
    path, ups = [], []
    for th in ths:
        p, n = brim_pt(BRIM_RIM_R, th)
        path.append(p)
        ups.append(n)
    kit.sweep(mb, path, ups, kit.circle_section(BRIM_RIM_TUBE, TUBE_SIDES), closed=True)


def crown(mb):
    ths = _thetas(SEG)
    lo, hi = BAND_Y1 + 0.022, CROWN_Y1 - 0.03  # above the hatband, below the rolled top edge
    for k in range(WALL_RINGS):  # horizontal strands
        yc = lo + (hi - lo) * k / (WALL_RINGS - 1)
        rows, nrms = [], []
        for y in (yc - WALL_RING_W / 2, yc + WALL_RING_W / 2):
            rows.append([V((crown_r(y) * math.cos(th), y, crown_r(y) * math.sin(th))) for th in ths])
            nrms.append([V((math.cos(th), 0.0, math.sin(th))) for th in ths])
        kit.sheet(mb, rows, nrms, -STRAND_HALF, STRAND_HALF, wrap=True)
    for th in _thetas(WALL_RIBS, 0.5):  # vertical ribs outside them
        rows, nrms = [], []
        for side in (-1, 1):
            row, nr = [], []
            for y in (CROWN_Y0 + 0.004, CROWN_Y1 - 0.01):
                r = crown_r(y)
                a = th + side * WALL_RIB_W / 2 / r
                row.append(V((r * math.cos(a), y, r * math.sin(a))))
                nr.append(V((math.cos(th), 0.0, math.sin(th))))
            rows.append(row)
            nrms.append(nr)
        kit.sheet(mb, rows, nrms, RIB_LO, RIB_HI)
    # the top: concentric strands, radial ribs over them, a small solid boss; a rolled edge round it
    up = V((0, 1, 0))

    def top_y(r):
        return CROWN_Y1 + TOP_DOME * (1 - (r / CROWN_R1) ** 2)
    for k in range(TOP_RINGS):
        rc = TOP_RING_FROM + (CROWN_R1 - 0.04 - TOP_RING_FROM) * k / (TOP_RINGS - 1)
        rows = [[V((r * math.cos(th), top_y(r), r * math.sin(th))) for th in ths]
                for r in (rc - RING_W / 2, rc + RING_W / 2)]
        kit.sheet(mb, rows, [[up] * SEG] * 2, -STRAND_HALF, STRAND_HALF, wrap=True)
    for th in _thetas(TOP_RIBS, 0.5):
        rows = []
        for side in (-1, 1):
            rows.append([V((r * math.cos(th + side * TOP_RIB_W / 2 / r), top_y(r), r * math.sin(th + side * TOP_RIB_W / 2 / r)))
                         for r in (TOP_BOSS_R - 0.01, (TOP_BOSS_R + CROWN_R1) / 2, CROWN_R1 - 0.005)])
        kit.sheet(mb, rows, [[up] * 3] * 2, RIB_LO, RIB_HI)
    boss = [(0.0, top_y(0) + 0.012), (TOP_BOSS_R * 0.6, top_y(0) + 0.01), (TOP_BOSS_R, top_y(TOP_BOSS_R) + 0.002),
            (TOP_BOSS_R, top_y(TOP_BOSS_R) - 0.006), (0.0, top_y(0) - 0.006)]
    kit.revolve(mb, boss, ths)
    r = CROWN_R1  # the rolled top edge (the crown's foot needs none: the hatband binds it)
    kit.sweep(mb, [V((r * math.cos(th), CROWN_Y1, r * math.sin(th))) for th in ths],
              [V((math.cos(th), 0, math.sin(th))) for th in ths], kit.circle_section(TOP_RIM_TUBE, TUBE_SIDES), closed=True)


def _cord_points(sgn, n=28):
    """The cord as a smooth polyline (Chaikin through CORD_PATH), mirrored to the left for sgn = -1."""
    pts = [V((sgn * x, y, z)) for x, y, z in CORD_PATH]
    xy = kit.chaikin([(p.x, p.y) for p in pts], 3)
    zy = kit.chaikin([(p.z, p.y) for p in pts], 3)
    out = [V((a[0], a[1], b[0])) for a, b in zip(xy, zy)]
    step = max(1, len(out) // n)
    return out[::step] + ([out[-1]] if (len(out) - 1) % step else [])


def _along(path, t):
    """The point and tangent a fraction t along a polyline's length."""
    lens = [(path[i + 1] - path[i]).length for i in range(len(path) - 1)]
    goal = t * sum(lens)
    for i, L in enumerate(lens):
        if goal <= L or i == len(lens) - 1:
            f = min(goal / max(L, 1e-9), 1.0)
            return path[i].lerp(path[i + 1], f), (path[i + 1] - path[i]).normalized()
        goal -= L


def cords(mb):
    for sgn in (1, -1):
        path = _cord_points(sgn)
        kit.sweep(mb, path, [V((0, 0, 1))] * len(path), kit.circle_section(CORD_R, 6))


def beads(mb):
    for sgn in (1, -1):
        path = _cord_points(sgn)
        for t in BEAD_TS:
            p, d = _along(path, t)
            _bead(mb, p, d, BEAD_R, BEAD_LONG)
        p, d = _along(path, 1.0)
        _bead(mb, p + d * END_BEAD_R * 0.6, d, END_BEAD_R, 1.4)


def _bead(mb, centre, axis, r, long):
    """A lathed bead (a soft barrel) on the cord's axis."""
    prof = [(0.0, -r * long), (r * 0.45, -r * long * 0.92), (r * 0.85, -r * long * 0.6), (r, 0.0),
            (r * 0.85, r * long * 0.6), (r * 0.45, r * long * 0.92), (0.0, r * long)]
    e1 = V((0, 0, 1)) if abs(axis.z) < 0.9 else V((1, 0, 0))
    kit.revolve(mb, prof, kit.even_thetas(10), origin=centre, axis=axis, e1=e1)


def _band_profile():
    """The hatband's closed loop (radius, y): outer face with two grooves, small bevelled edges, inner face."""
    out = lambda y: crown_r(y) + BAND_OUT
    inn = lambda y: crown_r(y) - 0.004
    h = BAND_Y1 - BAND_Y0
    p = [(inn(BAND_Y0), BAND_Y0), (out(BAND_Y0) - BAND_EDGE, BAND_Y0), (out(BAND_Y0), BAND_Y0 + BAND_EDGE)]
    for g in BAND_GROOVES:
        gy = BAND_Y0 + h * g
        p += [(out(gy), gy - 0.006), (out(gy) - BAND_GROOVE_DEPTH, gy - 0.003),
              (out(gy) - BAND_GROOVE_DEPTH, gy + 0.003), (out(gy), gy + 0.006)]
    p += [(out(BAND_Y1), BAND_Y1 - BAND_EDGE), (out(BAND_Y1) - BAND_EDGE, BAND_Y1), (inn(BAND_Y1), BAND_Y1)]
    return p


def build(ctx):
    cloth, brass = ctx.material(CLOTH_FINISH), ctx.material(BRASS_FINISH)
    C.deep_black(cloth)
    cloth.use_backface_culling = True  # as Roblox draws a MeshPart: an open strand shows only its facing layer
    kit.vary_value(cloth, COLOUR_SCALE, COLOUR_AMOUNT, detail=3.0)
    kit.vary_value(brass, 30.0, 0.08, detail=6.0)
    mb = kit.MB()
    brim(mb)
    crown(mb)
    cords(mb)
    hat = kit.to_object(ctx, HAT_NAME, mb, [cloth], weighted=False)
    C.sharpen(hat)
    bmb = kit.MB()
    kit.revolve(bmb, _band_profile(), kit.even_thetas(SEG), closed=True)
    beads(bmb)
    band = kit.to_object(ctx, BAND_NAME, bmb, [brass], weighted=False)
    C.sharpen(band)
    for o in (hat, band):
        kit.project_uvs(o)
    metal = materials.SURFACE[ctx.specs["finishes"][BRASS_FINISH]["material"]]
    C.render_rim()
    return [ctx.tag(hat, KIND_TEXTURED, uniform={MAP_METALNESS: 0.0, MAP_ROUGHNESS: CLOTH_ROUGHNESS}),
            ctx.tag(band, KIND_TEXTURED, uniform={MAP_METALNESS: metal[1], MAP_ROUGHNESS: metal[0]})]
