"""Offline test of the stadium wall forks' tie (seoul_stadium_wall_forks_tie.py, brief 59 item 5), on made-up nodes
and towers (the real plan's tie is seoul_stadium_wall_forks_test's).

Run from the repo root: python3 studio/context/tests/seoul_stadium_wall_forks_tie_test.py

Each check names the failure it catches:
- chord_up: a depth axis not square to the chord, or not leaning the crossings' normals' way;
- fit_end at a made-up crossing of two oak branches (an X, the tie between its arms): a piece end reaching into a
  branch, or stopping short of touching one (each half's end, and its square end at the half that stops first), a
  wedge reaching into a branch, a lop-sided X with no half block;
- split_packs: a side pack under the tie left whole (reaching into it), its upper layer not over the tie's top by
  COPLANAR_SET, a lower box touching the tie, a pack the tie doesn't reach split;
- tabs: a node plate not grown past a point beyond its side, a tab not on the plate's side or not past the point;
- face_shoe on a made-up square tower, upright and leaning: a plate inside the outline or off it, a plate not held
  COPLANAR_SET off a proud facade trim row under it (or held off a row clear of the facade's line), its seat's sloping
  face not square to the tie through its end, the seat's footprint off the plate, caps not square, seated or inside;
  a run that misses the tower gets no shoe;
- face_shoe on made-up faces that aren't one convex polygon (a square with two fins standing proud of its face, a
  channel between them; a square with a separate block in front of it, listed second): a hit taken on the convex hull
  (the shoe left standing in the channel's mouth off its back wall) or on the first polygon only (the shoe on the
  square behind the block, inside the block), a back corner in the re-entrant channel read as inside, a plate not
  COPLANAR_SET off the facet the run meets, or a back corner inside any polygon.
Ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)

import seoul_roof_geom as rgeom  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium_wall_forks_ends as ends  # noqa: E402
import seoul_stadium_wall_forks_geom as geom  # noqa: E402
import seoul_stadium_wall_forks_tie as tie  # noqa: E402
import seoul_towers_rows as tr  # noqa: E402

TOL = 1e-6
NUDGE = 10 * tie.FIT_TOL        # a made-up end moved this far in reaches into what it touched
ARM_TILT = 25.0                  # degrees: each made-up branch off the vertical (the mouths' middle crossings)
LOPSIDED = 35.0                  # one branch's tilt in the lop-sided X
ARM_LEN = 20.0                   # the made-up branches' half length
REACH = 10.0                     # the made-up piece's stretch out from the crossing
TOWER_HALF = 20.0                # the made-up tower's half side
TOWER_AT = 60.0                  # its centre, along x from the made-up crossing
RUN_TURN = 20.0                  # degrees: the made-up run off the tower face's normal, in plan
RUN_SLOPE = 8.0                  # degrees: the made-up run's fall
TRIM_PROUD = 0.5                 # the made-up facade trim row stands this far proud of the face
LEAN = 0.02                      # the leaning tower's face moves out this much per stud of height
N: tie.Vec = (0.0, -1.0, 0.0)    # the made-up lattice's normal (the lattice in the x-z plane)
FIN_PROUD = 6.0                  # the made-up fins stand this far proud of the square's face
SPARE = 3.0                      # a made-up channel or fin is the plate's width and this much more each side
BLOCK_GAP = 4.0                  # the made-up separate block stands this far in front of the square

results: list[tuple[bool, str]] = []


def check(passed: bool, msg: str) -> None:
    results.append((bool(passed), msg))
    print("%s %s" % ("PASS" if passed else "FAIL", msg))


def arm(tilt: float) -> geom.Bar:
    """A made-up branch through the origin, tilt degrees off the vertical in the lattice's plane."""
    d = (math.sin(math.radians(tilt)), 0.0, math.cos(math.radians(tilt)))
    return geom.Bar(tr.scale(d, -ARM_LEN), tr.scale(d, ARM_LEN), geom.W, geom.H, N)


def test_chord_up() -> None:
    d = tr.unit((1.0, 0.0, 0.1))
    n1, n2 = tr.unit((0.0, -1.0, -0.4)), tr.unit((0.1, -1.0, -0.5))
    up = tie.chord_up(d, [n1, n2])
    check(abs(tr.dot(up, d)) < TOL and abs(tr.length(up) - 1.0) < TOL and tr.dot(up, n1) > 0 and tr.dot(up, n2) > 0,
          "chord_up: square to the chord, unit, leaning the normals' way")


def fitted(tilts: tuple[float, float]) -> tuple[tie.Line, tie.End, list[object]]:
    solids: list[object] = [arm(tilts[0]), arm(-tilts[1])]
    line = tie.Line((0.0, 0.0, 0.0), (1.0, 0.0, 0.0), N)
    return line, tie.fit_end(line, REACH, solids), solids


def test_fit_end() -> None:
    for tilts, label in (((ARM_TILT, ARM_TILT), "an even X"), ((ARM_TILT, LOPSIDED), "a lop-sided X")):
        line, end, solids = fitted(tilts)
        body = tie.bar(line, max(end.s), REACH)
        check(ends.apart([[body], solids]), "fit_end, %s: the piece from its square end out stays out of the branches"
              % label)
        deeper = [ends.apart([[tie._half(line, k, s - NUDGE, REACH)], solids]) for k, s in zip((-1.0, 1.0), end.s)]
        check(not any(deeper), "fit_end, %s: each half stops touching a branch (%.3f, %.3f): %g further in reaches "
              "into one" % (label, end.s[0], end.s[1], NUDGE))
        check(all(ends.apart([[f], solids]) for f in end.fills), "fit_end, %s: no wedge or half block reaches into a "
              "branch (%d fills)" % (label, len(end.fills)))
        blocks = [f for f in end.fills if isinstance(f, geom.Bar)]
        lop = abs(end.s[0] - end.s[1]) > tie.MIN_LEG
        check(len(blocks) == (1 if lop else 0) and sum(isinstance(f, geom.Tri) for f in end.fills) == 2,
              "fit_end, %s: a half block only where the halves stop apart (%d), a wedge each side" % (label,
                                                                                                    len(blocks)))
        gap = tie.open_corner(line, end, solids)
        check(gap < NUDGE, "fit_end, %s: every corner touches the made-up branches (the widest sliver %.4f)" % (label,
                                                                                                             gap))


def test_split_packs() -> None:
    h = geom.NODE_SIDE / 2
    line = tie.Line((0.0, 0.0, 0.0), (1.0, 0.0, 0.0), N)
    a, across = (0.0, 0.0, 1.0), (1.0, 0.0, 0.0)
    wide = h - geom.W / 2
    reached = geom.Box((geom.W / 2 + wide / 2, -2.0, 0.0), a, N, geom.NODE_SIDE, wide, 3.0)    # its underside 0.5 out
    clear = geom.Box((geom.W / 2 + wide / 2, -3.5, 0.0), a, N, geom.NODE_SIDE, wide, 1.0)      # its underside 3.0 out
    node = tie.Node((0.0, 0.0, 0.0), a, across, N, h, [reached, clear])
    got = tie.split_packs(node, [line], REACH)
    check(clear in got and reached not in got, "split_packs: the pack under the tie split, the one past its top whole")
    top = tie.top_of(node, [line], N, REACH)
    pieces = [b for b in got if b is not clear]
    upper = [b for b in pieces if abs(b.c[1] - (-(top + tie.SET + 3.5) / 2)) < TOL]
    body = tie.bar(line, 0.0, REACH)
    check(len(upper) == 1 and all(ends.apart([[b], [body]]) for b in pieces) and len(pieces) >= 2,
          "split_packs: the upper layer COPLANAR_SET over the tie's top (%.3f), %d lower boxes, none touching the tie"
          % (top, len(pieces) - 1))


def test_tabs() -> None:
    h = geom.NODE_SIDE / 2
    a, across = (0.0, 0.0, 1.0), (1.0, 0.0, 0.0)
    plate = geom.Box((0.0, -3.0, 0.0), a, N, geom.NODE_SIDE, geom.NODE_SIDE, geom.NODE_T)
    node = tie.Node((0.0, 0.0, 0.0), a, across, N, h, [])
    p = (h + 0.4, 0.0, 0.3)
    got = tie.tabs(node, [plate], [p, (0.0, 0.0, 0.0)])
    ok = len(got) == 1
    if ok:
        t = got[0]
        ok = (abs(t.c[0] - (h + (0.4 + tie.SET) / 2)) < TOL and abs(t.sy - (0.4 + tie.SET)) < TOL
              and abs(t.c[1] - plate.c[1]) < TOL and t.sz == plate.sz and t.c[2] - t.sx / 2 < p[2] < t.c[2] + t.sx / 2)
    check(ok, "tabs: one tab on the plate's side, its own thickness, COPLANAR_SET past the point beyond it")
    check(tie.tabs(node, [plate], [(0.0, 0.0, 0.0)]) == [], "tabs: none for points inside the plate")


def square(lean: float):
    def outlines(z: float) -> list[list[tie.Vec2]]:
        r = TOWER_HALF + lean * z
        c = (TOWER_AT, 0.0)
        return [[(c[0] - r, c[1] - r), (c[0] + r, c[1] - r), (c[0] + r, c[1] + r), (c[0] - r, c[1] + r)]]
    return outlines


def run(turn_deg: float) -> tuple[tie.Vec, tie.Vec]:
    """A made-up end run from the origin, turn_deg off the tower face's normal in plan, falling RUN_SLOPE: (d, up)."""
    turn, slope = math.radians(turn_deg), math.radians(RUN_SLOPE)
    d = tr.unit((math.cos(turn) * math.cos(slope), math.sin(turn) * math.cos(slope), -math.sin(slope)))
    return d, tie.chord_up(d, [tr.unit((0.0, 0.3, 1.0))])


def test_face_shoe() -> None:
    turn, slope = math.radians(RUN_TURN), math.radians(RUN_SLOPE)
    d = tr.unit((math.cos(turn) * math.cos(slope), math.sin(turn) * math.cos(slope), -math.sin(slope)))
    up = tie.chord_up(d, [tr.unit((0.0, 0.3, 1.0))])
    at = (0.0, 0.0, 0.0)
    for lean, label in ((0.0, "upright"), (LEAN, "leaning")):
        outline = square(lean)
        shoe = tie.face_shoe(outline, at, d, up)
        if shoe is None:
            check(False, "face_shoe, %s: the run meets the tower" % label)
            continue
        gaps = [tie.outlines_distance(outline(p[2]), (p[0], p[1])) for p in tie.back_corners(shoe.plate)]
        check(abs(min(gaps) - tie.SET) <= tie.FIT_TOL, "face_shoe, %s: the plate's back COPLANAR_SET off the tower's "
              "face, none of it inside (gaps %.4f to %.4f, pushed %.3f)" % (label, min(gaps), max(gaps), shoe.push))
        hyp = tr.unit(tr.sub(shoe.seat.a, shoe.seat.b))
        mid = tr.scale(tr.add(shoe.seat.a, shoe.seat.b), 0.5)
        on_axis = tr.length(tr.cross(tr.sub(shoe.end, at), d))
        check(abs(tr.dot(hyp, d)) < TOL and tr.length(tr.sub(mid, shoe.end)) < TOL and on_axis < TOL,
              "face_shoe, %s: the seat's sloping face square to the run through its end, the end on the run's axis"
              % label)
        w = rows.RowWriter()
        m = w.model("Probe")
        idx = [geom.write(w, s, finish=ends.PROBE_FINISH, meta=0, flags="", model=m) for s in (shoe.plate, shoe.seat)]
        corners = [rows.corners(w.decoded()[rows.KEY_PARTS][i - 1]) for i in idx]
        f = shoe.face.out
        front = tr.dot(shoe.plate.c, f) + shoe.plate.sz / 2
        up_ = tr.unit(tr.cross(shoe.plate.x, shoe.plate.y))
        seat_low = [p for p in corners[1] if abs(tr.dot(p, f) - front) < TOL]
        inside = all(abs(tr.dot(tr.sub(p, shoe.plate.c), shoe.plate.x)) <= shoe.plate.sx / 2 - tie.SHOE_LIP + TOL and
                     abs(tr.dot(tr.sub(p, shoe.plate.c), up_)) <= shoe.plate.sy / 2 - tie.SHOE_LIP + TOL
                     for p in seat_low)
        check(len(seat_low) == 4 and inside, "face_shoe, %s: the seat stands on the plate's front, SHOE_LIP inside its "
              "sides" % label)
        caps_ok = all(abs(tr.dot(c.axis, f) - 1.0) < TOL and abs(tr.dot(c.c, f) - c.h / 2 - front) < TOL and
                      abs(tr.dot(tr.sub(c.c, shoe.plate.c), shoe.plate.x)) + c.d / 2 <= shoe.plate.sx / 2 and
                      abs(tr.dot(tr.sub(c.c, shoe.plate.c), up_)) + c.d / 2 <= shoe.plate.sy / 2 for c in shoe.caps)
        check(len(shoe.caps) == 4 and caps_ok, "face_shoe, %s: four caps square to the plate, seated on its front, "
              "inside it" % label)
    bare = tie.face_shoe(square(0.0), at, d, up)
    if bare is not None:
        back = tie.back_corners(bare.plate)
        x0 = TOWER_AT - TOWER_HALF
        trim = [[(x0 + dx, y, z) for dx in (-TRIM_PROUD, TRIM_PROUD) for y in (min(p[1] for p in back) - 1.0,
                 max(p[1] for p in back) + 1.0) for z in (min(p[2] for p in back), max(p[2] for p in back))]]
        far = [[(x0 - 2 * TOWER_HALF + q[0] - x0, q[1], q[2]) for q in trim[0]]]   # in front, off the facade's line
        shoe = tie.face_shoe(square(0.0), at, d, up, lambda z0, z1: trim + far)
        gap = None if shoe is None else min((x0 - TRIM_PROUD) - p[0] for p in tie.back_corners(shoe.plate))
        check(gap is not None and abs(gap - tie.SET) <= tie.FIT_TOL, "face_shoe: a facade trim row proud of the "
              "face under the plate holds it COPLANAR_SET off (gap %s), a row clear of the facade's line doesn't"
              % gap)
    away = tie.face_shoe(square(0.0), at, tr.scale(d, -1.0), up)
    check(away is None, "face_shoe: a run that misses the tower gets no shoe")


def seated(label: str, outlines: tie.OutlinesAt, d: tie.Vec, up: tie.Vec, facet_x: float) -> None:
    """The shoe on the facet at x = facet_x (square to x): its back COPLANAR_SET off that facet, no back corner inside
    any polygon."""
    shoe = tie.face_shoe(outlines, (0.0, 0.0, 0.0), d, up)
    if shoe is None:
        check(False, "face_shoe, %s: the run meets the face" % label)
        return
    back = tie.back_corners(shoe.plate)
    off = [facet_x - p[0] for p in back]
    gaps = [g for p in back for g in (rgeom.polygon_distance(poly, (p[0], p[1])) for poly in outlines(p[2]))]
    check(abs(shoe.face.facet[0][0] - facet_x) < TOL and all(abs(o - tie.SET) <= tie.FIT_TOL for o in off)
          and min(gaps) >= tie.SET - tie.FIT_TOL,
          "face_shoe, %s: seated on the facet at x %g, its back COPLANAR_SET off it (%.4f to %.4f), no back corner "
          "inside a polygon (the least gap %.4f)" % (label, facet_x, min(off), max(off), min(gaps)))


def test_face_shoe_shapes() -> None:
    d0, up0 = run(0.0)
    plain = tie.face_shoe(square(0.0), (0.0, 0.0, 0.0), d0, up0)
    if plain is None:
        check(False, "face_shoe: the straight run meets the square")
        return
    x0 = TOWER_AT - TOWER_HALF
    ch = plain.plate.sx / 2 + SPARE               # the channel's half width
    fin = plain.plate.sx + 2 * SPARE              # each fin's width
    xf = x0 - FIN_PROUD
    sq = square(0.0)(0.0)[0]
    finned = [sq[0], sq[1], sq[2], sq[3], (x0, ch + fin), (xf, ch + fin), (xf, ch), (x0, ch), (x0, -ch), (xf, -ch),
              (xf, -ch - fin), (x0, -ch - fin)]

    def channel(z: float) -> list[list[tie.Vec2]]:
        return [finned]

    seated("into the channel between two fins (non-convex)", channel, d0, up0, x0)
    d1, up1 = run(math.degrees(math.atan2(ch + fin / 2, xf)))
    seated("onto a fin's face (non-convex)", channel, d1, up1, xf)
    block = [(x0 - BLOCK_GAP - FIN_PROUD, -ch), (x0 - BLOCK_GAP, -ch), (x0 - BLOCK_GAP, ch),
             (x0 - BLOCK_GAP - FIN_PROUD, ch)]

    def two(z: float) -> list[list[tie.Vec2]]:
        return [sq, block]

    seated("two polygons, the nearer listed second", two, d0, up0, x0 - BLOCK_GAP - FIN_PROUD)


def main() -> int:
    test_chord_up()
    test_fit_end()
    test_split_packs()
    test_tabs()
    test_face_shoe()
    test_face_shoe_shapes()
    failed = [m for ok, m in results if not ok]
    if failed:
        print("%d FAIL" % len(failed))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
