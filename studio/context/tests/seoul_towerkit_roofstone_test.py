#!/usr/bin/env python3
"""The shared tower kit's pagoda roof stone (studio/context/seoul_towerkit_roofstone.py) round NEEDLE's first roof stone
with two fins wrapped, its segments from the real eave law (seoul_towerkit_eave.eave_ring). Run from the repo root:
    python3 studio/context/tests/seoul_towerkit_roofstone_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
sys.path.insert(0, str(CONTEXT / "tests"))
import seoul_rows as SR  # noqa: E402
import seoul_stadium_checks as SC  # noqa: E402
import seoul_towerkit_band_test as BT  # noqa: E402
import seoul_towerkit_eave as E  # noqa: E402
import seoul_towerkit_fin as FN  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_roofstone as RS  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

PREFIX = "RoofTest"
ACCENT = V.accent_metal(V.TOWER_NEEDLE)   # the lifted lip's finish: NEEDLE's accent metal
TOL = 1e-6              # studs: float agreement
Z = 720.0               # the stone's underside (NEEDLE's first roof stone, its top at brief 60 item 7's 750)
# NEEDLE's shaft at 750: 520 across, its chamfer 18.6% (15% at the foot to a regular octagon at 3,000); the fins on two
# main faces, 120 thick, 100 out at the foot and 0 at 2,600 (a straight prism here: the suite reads one height), each
# stopping under the stone and standing again on its top, as NEEDLE's do
SHORT_FIN_PROJ = 70.0   # a fin 49 out at the stone's top: inside the ring's projection, its wrap past it
LOW_FIN_PROJ = 40.0     # a fin 28 out at the stone's top: its wrap stays inside the ring
SHAFT_W, SHAFT_CHAMFER = 520.0, 0.186
FIN_THICK, FIN_PROJ, FIN_TOP = 120.0, 100.0, 2600.0
FIN_FACES = (0, 4)
NARROW_W = 460.0        # NEEDLE's width at 2,250, chamfered so its main face holds the fin but not its wrap
NARROW_CHAMFER = (1.0 - (FIN_THICK + V.ROOF_WRAP_PROJ) / NARROW_W) / 2
SHAPE_COL, FINISH_COL = SR.FIELDS[SR.KEY_PARTS].index("shape"), SR.FIELDS[SR.KEY_PARTS].index("finish")


# parts as SeoulRows.build places them, decoded apart from seoul_rows.corners (the fin suite's luau_corners)
luau_corners = runpy.run_path(str(Path(__file__).resolve().parent / "seoul_towerkit_fin_test.py"),
                              run_name="decode")["luau_corners"]


# ---------------------------------------------------------------------------------------------------- cases
def fresh():
    rows = SR.RowWriter()
    parent = rows.model(PREFIX, stream=SR.STREAM_PERSISTENT)
    return rows, SK.Sink(rows, TR.HouseIds(), parent, PREFIX, SR.STREAM_PERSISTENT)


def needle(width=SHAFT_W, chamfer=SHAFT_CHAMFER, wrapped=FIN_FACES, proj=None, fin_proj=FIN_PROJ, wrap_proj=None):
    """The shaft's outline at Z, its fins (the pieces standing on the stone's top), and the roof stone wrapping them."""
    rows, sink = fresh()
    sh = F.chamfered((0.0, 0.0), width, width, chamfer, 0.0)
    top = Z + V.ROOF_STONE_T
    form = F.Form((F.Block(sh, sh, 0.0, Z), F.Block(sh, sh, top, FIN_TOP)))
    for k in wrapped:
        FN.fin(sink, form.faces(0)[k], 0.0, Z, FIN_THICK, fin_proj, fin_proj * (1.0 - Z / FIN_TOP))
    fins = [FN.fin(sink, form.faces(1)[k], top, FIN_TOP, FIN_THICK, fin_proj * (1.0 - top / FIN_TOP), 0.0)
            for k in wrapped]
    out = RS.roof_stone(sink, sh.points, Z, accent=ACCENT, wraps=[f.footprint(top) for f in fins], proj=proj,
                        wrap_proj=wrap_proj)
    return rows, sink, sh.points, fins, out


def area(points):
    return abs(F.signed_area(tuple((p[0], p[1]) for p in points)))


def hull_area(points):
    pts = sorted(set((round(p[0], 9), round(p[1], 9)) for p in points))
    if len(pts) < 3:
        return 0.0

    def half(seq):
        h = []
        for p in seq:
            while len(h) >= 2 and ((h[-1][0] - h[-2][0]) * (p[1] - h[-2][1])
                                   - (h[-1][1] - h[-2][1]) * (p[0] - h[-2][0])) <= 0:
                h.pop()
            h.append(p)
        return h
    return area(tuple(half(pts)[:-1] + half(pts[::-1])[:-1]))


def stone_rows(rows, out):
    """The stone's parts: its body in BAND and its underside plates in SOFFIT (seoul_towerkit_eave.stone)."""
    return [i for i in out.parts if rows.part(i)[FINISH_COL] in (V.BAND, V.SOFFIT)]


# ---------------------------------------------------------------------------------------------------- checks
def check_mid_side():
    """Catches a mid-side projection other than ROOF_STONE_PROJ (or the proj override) on an unwrapped side."""
    got = []
    for proj, want in ((None, V.ROOF_STONE_PROJ), (V.CROWN_ROOF_PROJ, V.CROWN_ROOF_PROJ)):
        rows, _, outline, _, out = needle(proj=proj)
        side = RS.Side.of(outline, 2)
        near = [c for i in stone_rows(rows, out) for c in rows.corners(i)
                if out.run - TOL <= side.s(c) <= side.length - out.run + TOL and -TOL <= side.d(c)
                and Z - TOL <= c[2] <= Z + V.ROOF_STONE_T + TOL]
        got.append((max(side.d(c) for c in near), want))
    return all(abs(g - w) <= TOL for g, w in got), "projection along a side's flat middle %s (got, want)" % got


def check_corners():
    """Catches a corner whose lift or tip isn't ROOF_LIFT and ROOF_TIP, or parts that miss it or rise past it."""
    rows, _, outline, _, out = needle()
    n, bad = len(outline), []
    corners = [c for i in out.parts for c in rows.corners(i)]
    for k, c in enumerate(out.corners):
        a = RS.Side.of(outline, k - 1)
        b = RS.Side.of(outline, k)
        reach = (a.d(c), b.d(c))
        lift = c[2] - Z - V.ROOF_STONE_T
        hit = any(math.dist(c, p) <= TOL for p in corners)
        if abs(lift - V.ROOF_LIFT) > TOL or any(abs(r - V.ROOF_STONE_PROJ - V.ROOF_TIP) > TOL for r in reach) or not hit:
            bad.append((k, lift, reach, hit))
    reader = SR.reader(rows.tables())
    stone = [c for i in stone_rows(rows, out) for c in luau_corners(reader, i)]
    span = (min(c[2] for c in stone) - Z, max(c[2] for c in stone) - Z - V.ROOF_STONE_T - V.ROOF_LIFT)
    ok = len(bad) == 0 and len(out.corners) == n and span[0] >= -TOL and span[1] <= TOL
    return ok, "%d corners lift %r and reach %r further (bad %s); stone from the underside up to the lift (%.2g, %.2g)" % (
        n, V.ROOF_LIFT, V.ROOF_TIP, bad, span[0], span[1])


def flat_at_z(rows, i):
    """Whether a part stands flat on the underside z (at least three corners there): a level run's or a wrap's, not a
    lifted segment's sloping soffit plate or its face."""
    return sum(1 for c in rows.corners(i) if abs(c[2] - Z) <= TOL) >= 3


def lifted_quads(outline, run):
    """The plan quads (inner edge to outer) of the ring's lifted segments, from the eave law."""
    ring = E.eave_ring(outline, Z, V.ROOF_STONE_T, V.ROOF_STONE_PROJ, V.ROOF_LIFT, run, V.ROOF_TIP, V.EAVE_SEGS)
    return [tuple(p[:2] for p in (s.inner[0], s.bottom[0], s.bottom[1], s.inner[1])) for s in ring if not s.level]


def level_part(rows, i, quads):
    """A part of the level ring or a wrap: flat on z, its plan centre in no lifted segment's quad (a lifted segment's
    soffit plate is flat on z where its end has no lift)."""
    cs = rows.corners(i)
    c = (sum(p[0] for p in cs) / len(cs), sum(p[1] for p in cs) / len(cs))
    return flat_at_z(rows, i) and all(_outside(q, c) > 0 for q in quads)


def _wrap_case(fin_proj=FIN_PROJ, wrap_proj=None):
    """One wrap case: (wrap points missing from the eave line, the plan area of the parts flat on z, the ring and
    wraps' less the shaft's and the lifted segments' (whose soffits slope up from z), overlapping stone parts)."""
    rows, _, outline, fins, out = needle(fin_proj=fin_proj, wrap_proj=wrap_proj)
    top = Z + V.ROOF_STONE_T
    wp = V.ROOF_WRAP_PROJ if wrap_proj is None else wrap_proj
    sides = [RS.Side.of(outline, i) for i in range(len(outline))]
    line = [p for p, _ in out.eave_line]
    bad = []
    for f in fins:
        w = RS.find_wrap(sides, f.footprint(top))
        want = RS._wrap_points(sides[w.side], w, V.ROOF_STONE_PROJ, wp, top)
        if not all(any(math.dist(p, q) <= TOL for q in line) for p in want):
            bad.append(w)
    quads = lifted_quads(outline, out.run)
    body = [i for i in stone_rows(rows, out) if level_part(rows, i, quads)]
    got = sum(hull_area(rows.corners(i)) for i in body)
    parts = rows.decoded()[SR.KEY_PARTS]
    deep = SC.solids([parts[i - 1] for i in body], SR.corners)["offenders"]
    return bad, got, area(line[:-1]) - area(outline) - sum(area(q) for q in quads), deep, len(body)


def check_wraps():
    """Catches a wrap off its fin by other than ROOF_WRAP_PROJ (or the wrap_proj override) past its front and beside
    it, also round a fin inside the ring, the stone not running solid through the fin, a gap or overlap between ring
    and wraps, and a wrap whose front doesn't pass the ring accepted."""
    got = []
    for fin_proj, wrap_proj in ((FIN_PROJ, None), (SHORT_FIN_PROJ, None), (FIN_PROJ, V.ROOF_STONE_PROJ)):
        bad, plan, want, deep, n = _wrap_case(fin_proj, wrap_proj)
        got.append(len(bad) == 0 and abs(plan - want) <= TOL * n * 100 and deep == [])
    try:
        needle(fin_proj=LOW_FIN_PROJ)
        refused = False
    except ValueError:
        refused = True
    return all(got) and refused, ("wraps round each fin, the stone solid through it, ring and wraps meeting (default, "
                                  "a fin inside the ring, the override): %s; a wrap inside the ring refused: %s"
                                  % (got, refused))


def check_joints_and_limits():
    """Catches two faces z-fighting (stone, bronze edge, fins and wraps) by the joints gate's rule (faces buried in
    another part are not visible: the skins' plates lap under their folds, seoul_towerkit_eave.stone), or a part past
    the part limits."""
    rows, sink, _, fins, out = needle()
    flat = BT.zfights([rows.part(i + 1) for i in range(rows.count())])
    sizes = [rows.part(i)[k] for i in out.parts for k in (4, 5, 6)]
    fits = all(V.MIN_SIZE <= s <= V.MAX_SIZE for s in sizes)
    counted = sink.counts().get(V.PIECE_ROOFSTONE) == len(out.parts)
    return flat == [] and fits and counted, "coplanar overlaps %s; %d parts within %r..%r; counted %s" % (
        flat, len(out.parts), V.MIN_SIZE, V.MAX_SIZE, sink.counts())


def check_run():
    """Catches the lift reaching into a wrap (run not shortened) or a wrap wider than its side accepted."""
    _, _, outline, _, out = needle()
    side = RS.Side.of(outline, 0)
    room = (side.length - FIN_THICK) / 2 - V.ROOF_WRAP_PROJ
    _, _, _, _, bare = needle(wrapped=())
    try:
        needle(width=NARROW_W, chamfer=NARROW_CHAMFER, wrapped=(0,))
        refused = False
    except ValueError:
        refused = True
    ok = abs(out.run - room) <= TOL and bare.run == V.ROOF_LIFT_RUN and refused
    return ok, "run %.2f with wraps (room %.2f), %.1f without; a wrap wider than its face refused: %s" % (
        out.run, room, bare.run, refused)


def _outside(poly, c):
    """How far plan point c lies outside the closed polygon poly (0 inside)."""
    n, inside = len(poly), False
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        if (a[1] > c[1]) != (b[1] > c[1]) and a[0] + (c[1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1]) > c[0]:
            inside = not inside
    if inside:
        return 0.0
    best = math.inf
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        dx, dy = b[0] - a[0], b[1] - a[1]
        t = max(0.0, min(1.0, ((c[0] - a[0]) * dx + (c[1] - a[1]) * dy) / (dx * dx + dy * dy)))
        best = min(best, math.hypot(c[0] - a[0] - t * dx, c[1] - a[1] - t * dy))
    return best


def check_inside():
    """Catches stone standing out past the eave line in plan as Roblox builds it (a cap slab leaning out at a corner's
    tip, a wedge's slope facing the wrong way), within the
    thinnest part (MIN_SIZE: the miter caps' skins). The bronze edge's two members cross at each tip, as trim meets."""
    worst = []
    for wrapped in (FIN_FACES, ()):
        rows, _, _, _, out = needle(wrapped=wrapped)
        poly = [p for p, _ in out.eave_line][:-1]
        reader = SR.reader(rows.tables())
        worst.append(max(_outside(poly, c) for i in stone_rows(rows, out) for c in luau_corners(reader, i)))
    return max(worst) <= V.MIN_SIZE, "no stone past the eave line in plan (worst %s, with and without wraps)" % worst


def check_eave_line():
    """Catches an eave line that isn't closed, isn't counter-clockwise, or whose normals don't point out."""
    _, _, outline, _, out = needle()
    pts = [p for p, _ in out.eave_line]
    closed = pts[0] == pts[-1]
    ccw = F.signed_area(tuple((p[0], p[1]) for p in pts[:-1])) > 0
    outward = all((p[0] * m[0] + p[1] * m[1]) > 0 and abs(math.hypot(m[0], m[1]) - 1) <= TOL for p, m in out.eave_line)
    return closed and ccw and outward, "eave line of %d nodes: closed %s, ccw %s, normals out %s" % (
        len(pts), closed, ccw, outward)


def main():
    results = [check_mid_side(), check_corners(), check_wraps(), check_inside(), check_joints_and_limits(),
               check_run(), check_eave_line()]
    bad = 0
    for passed, msg in results:
        bad += 0 if passed else 1
        print(("PASS " if passed else "FAIL ") + msg)
    print("ALL PASS" if bad == 0 else f"{bad} FAILED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
