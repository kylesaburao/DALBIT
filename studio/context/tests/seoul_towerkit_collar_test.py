#!/usr/bin/env python3
"""The shared tower kit's base collar (studio/context/seoul_towerkit_collar.py), measured from the rows it writes
(seoul_rows' own transform): the outer outline, the drum's rhythm, the walkable top, nothing floating, holes left open.
Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_collar_test.py
Prints PASS or FAIL per check, the part counts of the representative collar, then ALL PASS or the failure count;
exits 1 on a failure.
"""
import math
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
sys.path.insert(0, str(CONTEXT / "tests"))
import seoul_plan as P  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_stadium_dims as SD  # noqa: E402
import seoul_towerkit_band_test as BT  # noqa: E402
import seoul_towerkit_collar as C  # noqa: E402
import seoul_towerkit_eave as E  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_lobby_design_plan as LDP  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

PREFIX = "Test"
TOL = 1e-6           # studs: float agreement
TOUCH = 1e-4         # studs: two parts this near count as touching (the tables keep 3 places; this is in memory)
CLEAR = 1e-3         # studs: a hole's open box shrunk by this before parts are tested against it
# The representative collar (the brief): a 560 x 430 base chamfered 0.15, from the street to the drum's top.
SIZE_W, SIZE_D, CHAMFER = 560.0, 430.0, 0.15
Z0 = 0.0
ACCENT = V.accent_metal(V.TOWER_NEEDLE)   # the eave lip's accent metal (any tower's)
STONES = (V.PLINTH, V.STONE, V.SOFFIT)    # the collar's stone roles


class Ctx:
    """The plan's stud conversion, as a section's ctx gives it."""

    def studs(self, m):
        return m / P.M_PER_STUD


Z1 = Ctx().studs(SD.DRUM_TOP)
F_FIELD = {name: k for k, name in enumerate(SR.FIELDS[SR.KEY_PARTS])}
COMPONENT_COL = SR.FIELDS[SR.KEY_META].index("component")


def build(holes=(), openings=(), wraps=(), deck_holes=()):
    rows = SR.RowWriter()
    parent = rows.model(PREFIX, stream=SR.STREAM_PERSISTENT)
    sink = SK.Sink(rows, TR.HouseIds(), parent, PREFIX, SR.STREAM_PERSISTENT)
    shape = F.chamfered((0.0, 0.0), SIZE_W, SIZE_D, CHAMFER, 0.0)
    return rows, sink, shape.points, C.collar(sink, shape.points, Z0, Z1, accent=ACCENT, holes=holes,
                                              openings=openings, wraps=wraps, deck_holes=deck_holes)


def fin_wrap(shaft, edge=0):
    """A fin's footprint on the shaft's edge `edge` (its middle): three drum pitches wide, standing two collars out of
    the face and reaching a collar into the shaft."""
    a, b = shaft[edge], shaft[(edge + 1) % len(shaft)]
    u = TR.unit((b[0] - a[0], b[1] - a[1], 0.0))
    nrm = F.edge_normal(a, b)
    mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    half = 3 * C.PIER_PITCH / 2

    def at(s, d):
        return (mid[0] + u[0] * s + nrm[0] * d, mid[1] + u[1] * s + nrm[1] * d)
    return (at(-half, 2 * V.COLLAR_PROUD), at(-half, -V.COLLAR_PROUD), at(half, -V.COLLAR_PROUD),
            at(half, 2 * V.COLLAR_PROUD))[::-1]


ROWS, SINK, SHAFT, OUT = build()


# ---------------------------------------------------------------------------------------------------- solids
class Solid:
    """A part's oriented bounding box (a wedge by its box) and its finish and component."""

    def __init__(self, rows, index):
        row = rows.part(index)
        self.index = index
        self.finish = row[F_FIELD["finish"]]
        self.shape = row[F_FIELD["shape"]]
        self.component = rows.decoded()[SR.KEY_META][row[F_FIELD["meta"]] - 1][COMPONENT_COL]
        self.centre = (row[F_FIELD["cx"]], row[F_FIELD["cy"]], row[F_FIELD["cz"]])
        self.axes = TR.axes(row[F_FIELD["yaw"]], row[F_FIELD["pitch"]], row[F_FIELD["roll"]])
        self.half = (row[F_FIELD["sx"]] / 2, row[F_FIELD["sz"]] / 2, row[F_FIELD["sy"]] / 2)
        self.corners = rows.corners(index)
        self.lo = tuple(min(p[k] for p in self.corners) for k in range(3))
        self.hi = tuple(max(p[k] for p in self.corners) for k in range(3))


def box_solid(centre, axes, half):
    s = Solid.__new__(Solid)
    s.centre, s.axes, s.half, s.finish, s.component = centre, axes, half, "", ""
    s.corners = [TR.add(centre, TR.add(TR.add(TR.scale(axes[0], i * half[0]), TR.scale(axes[1], j * half[1])),
                                       TR.scale(axes[2], k * half[2])))
                 for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)]
    s.lo = tuple(min(p[k] for p in s.corners) for k in range(3))
    s.hi = tuple(max(p[k] for p in s.corners) for k in range(3))
    return s


def gap(a, b):
    """The largest separation of two boxes along the separating axes (negative when they interpenetrate)."""
    axes = list(a.axes) + list(b.axes)
    axes += [TR.cross(p, q) for p in a.axes for q in b.axes]
    worst = -math.inf
    for ax in axes:
        if TR.length(ax) < TR.UNIT_EPS:   # parallel axes: no direction (seoul_towers_rows.unit refuses)
            continue
        ax = TR.unit(ax)
        ra = sum(h * abs(TR.dot(ax, v)) for h, v in zip(a.half, a.axes))
        rb = sum(h * abs(TR.dot(ax, v)) for h, v in zip(b.half, b.axes))
        worst = max(worst, abs(TR.dot(TR.sub(b.centre, a.centre), ax)) - ra - rb)
    return worst


def near(a, b, tol):
    return all(a.lo[k] <= b.hi[k] + tol and b.lo[k] <= a.hi[k] + tol for k in range(3))


SOLIDS = [Solid(ROWS, i) for i in OUT.parts]
WRAP = fin_wrap(SHAFT)
W_ROWS, _, _, W_OUT = build(wraps=(WRAP,))
W_SOLIDS = [Solid(W_ROWS, i) for i in W_OUT.parts]
WRAPS2 = (WRAP, fin_wrap(SHAFT, 4))       # two fins, on opposite faces
W2_ROWS, _, _, W2_OUT = build(wraps=WRAPS2)


# ---------------------------------------------------------------------------------------------------- checks
def check_rhythm():
    """Catches the collar's pier rhythm drifting from the drum's (its owner's derivation, seoul_towers_lobby_design_plan
    ring_dims' pier_pitch)."""
    want = LDP.ring_dims(Ctx())["pier_pitch"]
    return abs(C.PIER_PITCH - want) < TOL, f"pier pitch {C.PIER_PITCH:.4f} is the drum's {want:.4f}"


def check_outline():
    """Catches an outer outline that isn't the shaft offset by COLLAR_PROUD (each edge parallel at that distance)."""
    worst = 0.0
    n = len(SHAFT)
    for i in range(n):
        a, b = SHAFT[i], SHAFT[(i + 1) % n]
        nrm = F.edge_normal(a, b)
        for p in (OUT.outline[i], OUT.outline[(i + 1) % n]):
            worst = max(worst, abs((p[0] - a[0]) * nrm[0] + (p[1] - a[1]) * nrm[1] - V.COLLAR_PROUD))
    return worst < TOL, f"outer edges parallel to the shaft's at COLLAR_PROUD {V.COLLAR_PROUD} (off {worst:.2e})"


def outward(p, i):
    """How far plan point p lies outside outer edge i."""
    a, b = OUT.outline[i], OUT.outline[(i + 1) % len(OUT.outline)]
    nrm = F.edge_normal(a, b)
    return (p[0] - a[0]) * nrm[0] + (p[1] - a[1]) * nrm[1]


def check_faces():
    """Catches stone under the head standing proud of the outer outline, or piers short of it (measured from rows)."""
    piers = [s for s in SOLIDS if s.component == C.COMPONENT_PIER]
    n = len(OUT.outline)
    proud = max(outward(p, i) for s in piers for p in s.corners for i in range(n) if 0 <= i)
    on_face = [max(outward(p, i) for s in piers for p in s.corners) for i in range(n)]
    ok = proud < TOL and all(abs(x) < TOL for x in on_face)
    return ok, f"piers reach the outer face on every edge and nowhere past it (proud {proud:.2e})"


def seg_dist(p, a, b):
    d = (b[0] - a[0], b[1] - a[1])
    t = max(0.0, min(1.0, ((p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1]) / (d[0] ** 2 + d[1] ** 2)))
    return math.dist(p, (a[0] + d[0] * t, a[1] + d[1] * t))


def inside(p, poly, tol):
    """Whether p lies inside poly (any simple polygon) or within tol of its boundary."""
    n = len(poly)
    if min(seg_dist(p, poly[i], poly[(i + 1) % n]) for i in range(n)) <= tol:
        return True
    hit = False
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        if (a[1] > p[1]) != (b[1] > p[1]) and p[0] < a[0] + (p[1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1]):
            hit = not hit
    return hit


def check_wrap_outline():
    """Catches a wrapped collar's outer line that isn't the union of the shaft's and the fin's offsets: every edge
    COLLAR_PROUD from the nearer of the two at its middle, no point nearer than that, and the fin's two inside
    corners kept."""
    sources = (SHAFT, WRAP)
    out = W_OUT.outline
    n = len(out)

    def dist(p):
        return min(0.0 if inside(p, src, 0) else min(seg_dist(p, src[i], src[(i + 1) % len(src)])
                                                      for i in range(len(src))) for src in sources)
    mids = [dist(((out[i][0] + out[(i + 1) % n][0]) / 2, (out[i][1] + out[(i + 1) % n][1]) / 2)) for i in range(n)]
    near_pts = min(dist(p) for p in out)
    reflex = sum(1 for i in range(n) if F.signed_area((out[i - 1], out[i], out[(i + 1) % n])) < 0)
    ok = all(abs(m - V.COLLAR_PROUD) < TOL for m in mids) and near_pts >= V.COLLAR_PROUD - TOL and reflex == 2
    return ok, f"wrapped outline: {n} edges at COLLAR_PROUD from the shaft or fin, {reflex} inside corners"


def check_ring(solids, sources, outer, label):
    """Catches collar stone (piers, deck, corner columns) outside the outer line or inside the shaft or a wrap."""
    stray = 0
    for s in solids:
        if s.component not in (C.COMPONENT_PIER, C.COMPONENT_DECK):
            continue
        for p in s.corners:
            q = (p[0], p[1])
            deep = any(inside(q, src, 0) and min(seg_dist(q, src[i], src[(i + 1) % len(src)])
                                                 for i in range(len(src))) > TOUCH for src in sources)
            if deep or not inside(q, outer, TOUCH):
                stray += 1
    return stray == 0, f"{label}: piers and deck within the collar's ring ({stray} corners stray)"


def check_top(solids, outline, label):
    """Catches a deck that isn't flat at z1, or anything standing on the walkable top where the eave doesn't lift
    (the terrace's COLLAR_PROUD), sampled at the middle of each edge with a level run (longer than two BAND_LIFT_RUN)
    from just inside the outer face to the stone behind."""
    deck = [s for s in solids if s.component == C.COMPONENT_DECK]
    tops = {round(s.hi[2], 6) for s in deck}
    head = Z1 - V.BAND_H
    bottoms = {round(s.lo[2], 6) for s in deck}
    n = len(outline)
    blocked = 0
    for i in range(n):
        a, b = outline[i], outline[(i + 1) % n]
        if math.dist(a, b) <= 2 * V.BAND_LIFT_RUN:
            continue
        nrm = F.edge_normal(a, b)
        mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        for k in range(0, 10):
            d = CLEAR + (V.COLLAR_PROUD - 2 * CLEAR) * k / 9
            col = box_solid((mid[0] - nrm[0] * d, mid[1] - nrm[1] * d, Z1 + V.BAND_H / 2 + TOUCH),
                            ((1, 0, 0), (0, 1, 0), (0, 0, 1)), (TOUCH, TOUCH, V.BAND_H / 2))
            blocked += sum(1 for s in solids if near(s, col, 0) and gap(s, col) < -TOL)
    ok = tops == {round(Z1, 6)} and bottoms == {round(head, 6)} and blocked == 0
    return ok, (f"{label}: deck flat at z1 {Z1:.3f} from {head:.3f}; walkable width {V.COLLAR_PROUD} clear "
                f"({blocked} blocked)")


def check_floating(solids):
    """Catches a part touching no stone, or stone not tied to the street through other stone (oriented boxes)."""
    stone = [s for s in solids if s.finish in STONES]
    grounded = {s.index for s in stone if s.lo[2] <= Z0 + TOUCH}
    todo = [s for s in stone if s.index in grounded]
    while todo:
        cur = todo.pop()
        for s in stone:
            if s.index not in grounded and near(cur, s, TOUCH) and gap(cur, s) <= TOUCH:
                grounded.add(s.index)
                todo.append(s)
    tied = [s for s in stone if s.index in grounded]
    loose = [s.index for s in solids if s.finish not in STONES
             and not any(near(s, t, TOUCH) and gap(s, t) <= TOUCH for t in tied)]
    ok = len(grounded) == len(stone) and loose == []
    return ok, (f"stone tied to the street ({len(grounded)} of {len(stone)}), every other part on it "
                f"({len(loose)} loose)")


def check_zfight(rows, label):
    """Catches two collar faces z-fighting by the joints gate's rule (seoul_towerkit_band_test.zfights: the same
    outward normal in one plane, overlapping, not buried), the eave's skin and its laps included; and anything under
    the street."""
    parts = [rows.part(i + 1) for i in range(rows.count())]
    found = BT.zfights(parts)
    under = sum(1 for i in range(rows.count()) if min(c[2] for c in rows.corners(i + 1)) < Z0 - TOL)
    return len(found) == 0 and under == 0, f"{label}: {len(found)} z-fights {found[:3]}, {under} under the street"


def check_x_planes():
    """Catches an X's two diagonals in one plane (their crossing faces would z-fight)."""
    xs = [s for s in SOLIDS if s.component == C.COMPONENT_X]
    pairs = [(xs[k], xs[k + 1]) for k in range(0, len(xs), 2)]
    worst = math.inf
    for a, b in pairs:
        n = a.axes[1]   # the depth axis (local Y along the face's normal)
        worst = min(worst, abs(TR.dot(TR.sub(b.centre, a.centre), n)))
    return len(xs) % 2 == 0 and worst >= C.SET - TOL, f"each X's diagonals {worst:.3f} apart in depth ({len(xs)} bars)"


def hole_box(shaft_edge, s_mid, w, z0, z1):
    """A hole's open box through the collar on outer edge i, shrunk by CLEAR."""
    a, b = OUT.outline[shaft_edge], OUT.outline[(shaft_edge + 1) % len(OUT.outline)]
    u = TR.unit((b[0] - a[0], b[1] - a[1], 0.0))
    nrm = F.edge_normal(a, b)
    centre = (a[0] + u[0] * s_mid - nrm[0] * V.COLLAR_PROUD / 2, a[1] + u[1] * s_mid - nrm[1] * V.COLLAR_PROUD / 2,
              (z0 + z1) / 2)
    axes = (u, (-nrm[0], -nrm[1], 0.0), (0.0, 0.0, 1.0))
    return box_solid(centre, axes, (w / 2 - CLEAR, V.COLLAR_PROUD / 2 - CLEAR, (z1 - z0) / 2 - CLEAR))


def holes():
    """Two holes: one on the street on edge 0, one over a sill on edge 2, each a drum pitch wide."""
    out = []
    head = Z1 - V.BAND_H
    for i, z0, z1 in ((0, Z0, (Z0 + head) / 2), (2, Z0 + 2 * V.FRAME_W, head - 2 * V.FRAME_W)):
        a, b = OUT.outline[i], OUT.outline[(i + 1) % len(OUT.outline)]
        mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        out.append((i, math.dist(a, b) / 2, C.Hole((mid[0], mid[1], (z0 + z1) / 2), F.edge_normal(a, b),
                                                    C.PIER_PITCH, z1 - z0)))
    return out


def check_holes():
    """Catches a part left inside a hole's open box, a hole without its bronze surround, or what the hole displaces
    left floating."""
    spec = holes()
    rows, _, _, out = build(tuple(h for _, _, h in spec))
    solids = [Solid(rows, i) for i in out.parts]
    inside = 0
    for i, s_mid, h in spec:
        box = hole_box(i, s_mid, h.w, h.at[2] - h.h / 2, h.at[2] + h.h / 2)
        inside += sum(1 for s in solids if near(s, box, 0) and gap(s, box) < -TOL)
    surround = sum(1 for s in solids if s.component == C.COMPONENT_SURROUND)
    floating_ok, floating = check_floating(solids)
    want = 2 * (2 + 1) + 1   # each hole: two jambs and a head; the raised hole adds its sill
    ok = inside == 0 and surround == want and floating_ok
    return ok, f"holes open ({inside} parts inside), {surround} surround bars, {floating}"


def check_openings():
    """Catches an opening left with parts inside, given a bronze surround (it is a plain gap), or leaving what it
    displaces floating: a door on edge 4 standing on the street, and one high on the wrapped fin's face."""
    head = Z1 - V.BAND_H
    a, b = OUT.outline[4], OUT.outline[5]
    u = TR.unit((b[0] - a[0], b[1] - a[1], 0.0))
    s_mid = math.dist(a, b) / 2
    w = C.PIER_PITCH

    def on(s):
        return (a[0] + u[0] * s, a[1] + u[1] * s)
    door = (on(s_mid + w / 2), on(s_mid - w / 2), Z0, head / 2)
    rows, _, _, out = build(openings=(door,))
    solids = [Solid(rows, i) for i in out.parts]
    box = hole_box(4, s_mid, w, Z0, head / 2)
    inside_n = sum(1 for s in solids if near(s, box, 0) and gap(s, box) < -TOL)
    surround = sum(1 for s in solids if s.component == C.COMPONENT_SURROUND)
    floating_ok, floating = check_floating(solids)
    ok = inside_n == 0 and surround == 0 and floating_ok
    return ok, f"a door open ({inside_n} parts inside), {surround} surround bars, {floating}"


def check_bad_holes():
    """Catches a hole into the head or across a corner pier accepted instead of refused with its reason."""
    a, b = OUT.outline[0], OUT.outline[1]
    nrm = F.edge_normal(a, b)
    refused = 0
    head = Z1 - V.BAND_H
    for at, w in ((((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, head), C.PIER_PITCH), ((a[0], a[1], head / 2), C.PIER_W)):
        try:
            build((C.Hole((at[0], at[1], at[2]), nrm, w, C.PIER_W),))
        except ValueError:
            refused += 1
    return refused == 2, f"a hole into the head and one over a corner refused ({refused} of 2)"


def check_eave_line():
    """Catches a whole collar's eave line that isn't one closed ring of unit outward normals for the show."""
    lines = OUT.eave_lines
    pts = lines[0] if len(lines) == 1 else []
    ok = len(lines) == 1 and len(pts) > 2 and pts[0] == pts[-1]
    ok = ok and all(abs(TR.length(nrm) - 1) < TOL and nrm[2] == 0 for _, nrm in pts)
    return ok, f"eave line closed with unit normals ({len(pts)} nodes)"


def probe_free(solids, points):
    """The points (x, y, z) that lie inside any part (oriented boxes, a wedge by its box shrunk to its slope)."""
    return [p for p in points if any(near(s, box_solid(p, ((1, 0, 0), (0, 1, 0), (0, 0, 1)), (TOUCH,) * 3), 0)
                                     and gap(s, box_solid(p, ((1, 0, 0), (0, 1, 0), (0, 0, 1)), (TOUCH,) * 3)) < -TOL
                                     for s in solids)]


def quad_points(quad, z0, z1):
    """Sample points inside a plan quad (shrunk by CLEAR) over z0 to z1."""
    out = []
    for wa in (0.1, 0.5, 0.9):
        for wb in (0.1, 0.5, 0.9):
            a = BT.lerp(quad[0], quad[1], wa)
            b = BT.lerp(quad[3], quad[2], wa)
            p = BT.lerp(a, b, wb)
            for wz in (0.02, 0.5, 0.98):
                out.append((p[0], p[1], z0 + (z1 - z0) * wz))
    return out


def joint_quad(edge, s0, s1, slant):
    """A drum-side joint opening on outer edge `edge` from s0 to s1 along its face, its sides leaning `slant` studs
    along the face over the collar's depth (b3's end rays), from the street to the collar's top."""
    a, b = OUT.outline[edge], OUT.outline[(edge + 1) % len(OUT.outline)]
    u = TR.unit((b[0] - a[0], b[1] - a[1], 0.0))
    nrm = F.edge_normal(a, b)

    def at(s, d):
        return (a[0] + u[0] * s - nrm[0] * d, a[1] + u[1] * s - nrm[1] * d)
    return C.OpeningQuad(at(s0, 0.0), at(s1, 0.0), at(s0 + slant, V.COLLAR_PROUD), at(s1 - slant, V.COLLAR_PROUD),
                         Z0, Z1)


def check_joint():
    """Catches a drum-side joint opening (reaching the collar's top, corner to corner on edge 0 with its rays leaning,
    and a slanted one inside edge 2's face) with stone, glass or the eave left inside its quad, a pier left standing
    in it, a surround, jambs or a lintel added, the eave not broken at its ends (two open runs), a break end left
    open, or a z-fight."""
    edge_len = math.dist(OUT.outline[0], OUT.outline[1])
    # corner to corner, its rays leaning in past the corners' mitres (the shaft points inside the shaft edge's ends)
    lean = 1.5 * C.PROUD * math.tan(math.pi / 8)     # the 0.15 chamfer turns each corner by an eighth of a turn
    whole = joint_quad(0, 0.0, edge_len, lean)
    e2 = math.dist(OUT.outline[2], OUT.outline[3])
    part = joint_quad(2, e2 * 0.3, e2 * 0.6, V.COLLAR_PROUD * 0.4)
    rows, _, _, out = build(openings=(whole, part))
    solids = [Solid(rows, i) for i in out.parts]
    inside = []
    for q in (whole, part):
        poly = (q.face_a, q.face_b, q.shaft_b, q.shaft_a)
        centre = (sum(p[0] for p in poly) / 4, sum(p[1] for p in poly) / 4)
        shrunk = [(p[0] + (centre[0] - p[0]) * CLEAR * 10, p[1] + (centre[1] - p[1]) * CLEAR * 10) for p in poly]
        inside += probe_free(solids, quad_points(shrunk, Z0 + CLEAR, Z1 + V.BAND_LIFT))
    surround = sum(1 for s in solids if s.component == C.COMPONENT_SURROUND)
    floating_ok, floating = check_floating(solids)
    z_ok, z_msg = check_zfight(rows, "joint")
    runs = out.eave_lines
    ok = len(inside) == 0 and surround == 0 and floating_ok and z_ok and len(runs) == 2
    ok = ok and all(r[0] != r[-1] for r in runs)
    return ok, (f"joint openings clear ({len(inside)} points in a part, first {inside[:2]}), {surround} surround bars, "
                f"{len(runs)} eave runs, {floating}; {z_msg}")


def check_back():
    """Catches the eave's lifted lip left open behind, above the deck (a probe just inside its inner face finds no
    stone), or standing in over the deck (a probe just inside the outer outline finds a part)."""
    ring = E.eave_ring(OUT.outline, Z1 - V.BAND_H, V.BAND_H, V.BAND_PROUD, V.BAND_LIFT, V.BAND_LIFT_RUN, V.BAND_TIP,
                       V.EAVE_SEGS)
    open_, over, seen = [], [], 0
    for k, seg in enumerate(ring):
        tops = [seg.top_inner[e][2] for e in (0, 1)]
        if min(tops) - Z1 < 4 * C.SKIN:
            continue
        seen += 1
        mid = BT.lerp(seg.inner[0], seg.inner[1], 0.5)
        z = Z1 + (sum(tops) / 2 - Z1) / 2
        n = seg.normal
        if not probe_free(SOLIDS, [(mid[0] + n[0] * C.SKIN / 2, mid[1] + n[1] * C.SKIN / 2, z)]):
            open_.append(k)
        if probe_free(SOLIDS, [(mid[0] - n[0] * C.SKIN / 2, mid[1] - n[1] * C.SKIN / 2, z)]):
            over.append(k)
    ok = seen > 0 and len(open_) == 0 and len(over) == 0
    return ok, f"the lip's back closed over the deck on {seen} segments ({len(open_)} open, {len(over)} standing in)"


def check_cut_opening():
    """Catches a spec.Cut not taken as an opening (it must clear the same door as the plain rectangle)."""
    head = Z1 - V.BAND_H
    a, b = OUT.outline[4], OUT.outline[5]
    u = TR.unit((b[0] - a[0], b[1] - a[1], 0.0))
    s_mid = math.dist(a, b) / 2
    w = C.PIER_PITCH
    lo = (a[0] + u[0] * (s_mid - w / 2), a[1] + u[1] * (s_mid - w / 2))
    hi = (a[0] + u[0] * (s_mid + w / 2), a[1] + u[1] * (s_mid + w / 2))
    rows_a, _, _, out_a = build(openings=(SP.Cut(lo, hi, Z0, head / 2),))
    rows_b, _, _, out_b = build(openings=((lo, hi, Z0, head / 2),))
    same = sorted(rows_a.part(i) for i in out_a.parts) == sorted(rows_b.part(i) for i in out_b.parts)
    return same, f"a Cut and a plain rectangle build the same door ({len(out_a.parts)} parts)"


def check_deck_hole():
    """Catches a deck hole left covered (a probe in it at the deck finds stone), its bronze ring missing or not on
    the deck, or a z-fight among the ring's laps."""
    a, b = OUT.outline[2], OUT.outline[3]
    nrm = F.edge_normal(a, b)
    u = TR.unit((b[0] - a[0], b[1] - a[1], 0.0))
    mid = ((a[0] + b[0]) / 2 - nrm[0] * V.COLLAR_PROUD / 2, (a[1] + b[1]) / 2 - nrm[1] * V.COLLAR_PROUD / 2)
    half = V.COLLAR_PROUD / 4
    hole = tuple((mid[0] + u[0] * sx * half - nrm[0] * sy * half, mid[1] + u[1] * sx * half - nrm[1] * sy * half)
                 for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)))
    if F.signed_area(hole) < 0:
        hole = hole[::-1]
    rows, _, _, out = build(deck_holes=(hole,))
    solids = [Solid(rows, i) for i in out.parts]
    centre = (mid[0], mid[1])
    covered = probe_free(solids, [(centre[0], centre[1], Z1 - V.BAND_H / 2), (centre[0], centre[1], Z1 - CLEAR)])
    ring = [s for s in solids if s.component == C.COMPONENT_RING]
    on_deck = all(s.lo[2] <= Z1 + TOL for s in ring)
    floating_ok, floating = check_floating(solids)
    z_ok, z_msg = check_zfight(rows, "deck hole")
    ok = len(covered) == 0 and len(ring) == len(hole) and on_deck and floating_ok and z_ok
    return ok, (f"deck hole open ({len(covered)} probes in stone), {len(ring)} ring bars on the deck, {floating}; "
                f"{z_msg}")


def counts(solids):
    comps = {}
    for s in solids:
        comps[s.component] = comps.get(s.component, 0) + 1
    return ", ".join(f"{k} {v}" for k, v in sorted(comps.items()))


def main():
    results = [check_rhythm(), check_outline(), check_faces(), check_top(SOLIDS, OUT.outline, "plain"),
               check_floating(SOLIDS), check_zfight(ROWS, "plain"), check_zfight(W2_ROWS, "two fins"),
               check_x_planes(), check_holes(), check_openings(), check_bad_holes(),
               check_eave_line(), check_wrap_outline(),
               check_ring(SOLIDS, (SHAFT,), OUT.outline, "plain"),
               check_ring(W_SOLIDS, (SHAFT, WRAP), W_OUT.outline, "wrapped"),
               check_top(W_SOLIDS, W_OUT.outline, "wrapped"), check_floating(W_SOLIDS),
               check_joint(), check_back(), check_cut_opening(), check_deck_hole()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    w2 = [Solid(W2_ROWS, i) for i in W2_OUT.parts]
    print(f"parts: {len(OUT.parts)} for a {SIZE_W:g} x {SIZE_D:g} base chamfered {CHAMFER:g}, {Z0:g} to {Z1:g}: "
          + counts(SOLIDS))
    print(f"parts: {len(W2_OUT.parts)} with two fins wrapped: " + counts(w2))
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
