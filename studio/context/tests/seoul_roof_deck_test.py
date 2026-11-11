#!/usr/bin/env python3
"""Offline test of studio/context/seoul_roof_deck.py (the stadium roof's oak deck boards) on the real archive through
seoul_plan's ctx and the roof's facade (seoul_roof.inputs, with whatever towers the branch has): a board's box and
wedges where its frame puts them (seoul_rows.corners), the slicing of a board's region into pieces that fill it and
stay inside it, consecutive bar boards butting in line as the joints gate reads them, build writing nothing without
the spine curves and the whole deck with them (models under the chunk cap, ids stable, every part off the crown hub,
both kinds of part), and the module's own checks all passing.
Run from the repo root: python3 studio/context/tests/seoul_roof_deck_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import math
import os
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)
import seoul_roof as roof  # noqa: E402
import seoul_roof_deck as deck  # noqa: E402
import seoul_roof_deck_joints as joints  # noqa: E402
import seoul_roof_ribs_corner as corner  # noqa: E402
import seoul_roof_dims as dims  # noqa: E402
import seoul_roof_geom as geom  # noqa: E402
import seoul_roof_ribs as ribs  # noqa: E402
import seoul_rows as rows  # noqa: E402

TOL = 1e-6
JOINT_SECTION = deck.sc.kit_detail("JOINT_SECTION")
INFO_PREFIX = "roof deck"      # the start of the checks' part count line
# a tilted test frame and a five-sided region (board coordinates s, w), the shapes a board's end meets
TILT = (0.3, -0.2)            # the test plane's slope in x and y
REGION = [(0.0, 0.0), (9.0, 0.0), (11.0, 2.5), (8.0, 5.0), (1.5, 5.0)]
CORNER_PIECE = (rows.SHAPE_WEDGE, 2.0, 1.0, 3.0, 1.5, -1, 1)   # a wedge: right angle (2, 1), s leg back, w leg up
FILL_BOX = (4.0, 4.02, -0.01, 0.05, 0.1)   # test_clear's fill: s range, w range (poking in at REGION's w = 0 edge), top

failures = []


def check(ok, what):
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def make_ctx():
    plan = runpy.run_path(os.path.join(CONTEXT, "seoul_plan.py"), run_name="notmain")
    objects, constants, _ = plan["load_archive"]()
    return plan["Ctx"](objects, constants)


def _unit(v):
    n = math.sqrt(sum(c * c for c in v))
    return tuple(c / n for c in v)


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def test_frame():
    n = _unit((-TILT[0], -TILT[1], 1.0))
    t = _unit((1.0, 0.0, TILT[0]))
    t = _unit(tuple(t[i] - n[i] * sum(t[j] * n[j] for j in range(3)) for i in range(3)))
    fr = deck.Frame((5.0, 7.0, 100.0), t, _cross(n, t), n)
    sz = deck.sizes(dims)
    under = 0.05
    owner = (deck.C_BOARD, 0, 0)
    box = deck._part(fr, (rows.SHAPE_BOX, 1.0, -2.0, 4.0, 3.0, 1, 1), under, sz, "", owner)
    got = rows.corners(deck.ribs.part_row(box))
    want = [deck._plan(fr, s, w, h) for s in (1.0, 5.0) for w in (-2.0, 1.0) for h in (under, under + sz.t)]
    worst = max(min(math.dist(p, q) for q in got) for p in want)
    check(worst < TOL, "a board's box spans its window in its frame (worst %.2g)" % worst)
    shape, s, w, ls, lw, ks, kw = CORNER_PIECE
    wedge = deck._part(fr, CORNER_PIECE, under, sz, "", owner)
    got = rows.corners(deck.ribs.part_row(wedge))
    tri = [(s, w), (s + ks * ls, w), (s, w + kw * lw)]
    want = [deck._plan(fr, a, b, h) for a, b in tri for h in (under, under + sz.t)]
    worst = max(min(math.dist(p, q) for q in got) for p in want)
    check(worst < TOL and len(got) == len(want), "a board's wedge is the right triangle its piece names (worst %.2g)"
          % worst)


def test_pieces():
    got, dropped = deck.pieces(REGION)
    area = 0.0
    outside = 0.0
    for shape, s, w, ls, lw, ks, kw in got:
        if shape == rows.SHAPE_BOX:
            area += ls * lw
            pts = [(s, w), (s + ls, w), (s + ls, w + lw), (s, w + lw)]
        else:
            area += ls * lw / 2
            pts = [(s, w), (s + ks * ls, w), (s, w + kw * lw)]
        for p in pts:
            outside = max(outside, geom.polygon_distance(REGION, p))   # negative inside, 0 on its edge
    want = geom.polygon_area(REGION)
    check(abs(area - want) < TOL and dropped == 0, "a board's pieces fill its region (%.4f of %.4f, %d dropped)"
          % (area, want, dropped))
    check(outside < TOL, "a board's pieces stay inside its region (%.2g past it)" % outside)


def test_clear():
    """A board's region clipped clear of a fill poking in at its edge: every fill point COPLANAR_SET outside it, by the
    cut that keeps the most of the board (a thin strip off that edge, not the board's end)."""
    fr = deck.Frame((0.0, 0.0, 0.0), (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0))
    s0, s1, w0, w1, h1 = FILL_BOX
    fill = [(s, w, h) for s in (s0, s1) for w in (w0, w1) for h in (0.0, h1)]
    got = deck._clear(fr, REGION, [fill])
    gap = min(geom.polygon_distance(got, (p[0], p[1])) for p in fill) if len(got) >= 3 else -math.inf
    check(gap >= deck.COPLANAR_SET - TOL, "a board clipped clear of a fill stands COPLANAR_SET off it (%.4f)" % gap)
    kept = geom.polygon_area(got) if len(got) >= 3 else 0.0
    strip = (w1 + deck.COPLANAR_SET) * (max(p[0] for p in REGION) - min(p[0] for p in REGION))
    check(kept >= geom.polygon_area(REGION) - strip - TOL, "the clip takes the thin strip at the fill's edge (%.3f of %.3f)"
          % (kept, geom.polygon_area(REGION)))
    check(deck._clear(fr, REGION, []) == REGION, "a board with no fill to clear keeps its region")


def test_sizes():
    """A board at the share's stray keeps its top SKIN_DIP under the boards' line (the skin's plates dip that far)."""
    sz = deck.sizes(dims)
    check(sz.t > 0 and abs(sz.t + sz.sag + deck.SKIN_DIP - dims.DECK_T) < TOL,
          "a board's thickness leaves the share's stray and SKIN_DIP in the layer (%g)" % sz.t)


def _bar(p):
    """A deck box the joints gate reads as a bar: its axes (length, width, thickness) and half sizes, else None."""
    if p.shape != rows.SHAPE_BOX or p.sx < deck.BAR_ASPECT * p.sy:
        return None
    t, n = _unit(p.ex), _unit(p.ey)
    return p.c, (t, _cross(t, n), n), (p.sx / 2, p.sy / 2, p.sz / 2)


def _dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def _butt(m, n):
    """The joints gate's end measures from bar m's end toward bar n (Kit Joint.audit, parallel members): the open gap,
    and the offsets of n's centre line from m's end across m's thickness (plane) and width (height)."""
    (cm, am, hm), (cn, an, hn) = m, n
    u = am[0] if _dot(am[0], [b - a for a, b in zip(cm, cn)]) > 0 else tuple(-x for x in am[0])
    e = [c + x * hm[0] for c, x in zip(cm, u)]
    reach = sum(abs(_dot(ax, u)) * h for ax, h in zip(an, hn))
    gap = _dot([b - a for a, b in zip(e, cn)], u) - reach
    q = [a - b for a, b in zip(e, cn)]
    q = [x - an[0][i] * _dot(q, an[0]) for i, x in enumerate(q)]
    return gap, abs(_dot(q, am[2])), abs(_dot(q, am[1]))


def _family(m, n):
    """Whether two bars' sections (width, thickness) match within Kit.Detail.JOINT_SECTION: one family, as the gate
    pairs them."""
    return all(abs(a - b) <= JOINT_SECTION * max(a, b) for a, b in zip(m[2][1:], n[2][1:]))


def test_butts(d):
    """Consecutive boards of a run whose boxes are both bars butt as one run: gap, plane and height within JOINT_TOL."""
    by_run = {}
    for b in d.boards:
        by_run.setdefault(b.sid.rsplit(".", 1)[0], []).append(b)
    worst, pairs, where = 0.0, 0, None
    for boards in by_run.values():
        for a, b in zip(boards, boards[1:]):
            if int(b.sid.rsplit(".", 1)[1]) != int(a.sid.rsplit(".", 1)[1]) + 1:
                continue
            for pa in a.parts:
                for pb in b.parts:
                    m, n = _bar(pa), _bar(pb)
                    if (m is None or n is None or not _family(m, n)
                            or math.dist(pa.c, pb.c) > (pa.sx + pb.sx) / 2 + deck.SEAM_W):
                        continue
                    pairs += 1
                    got = max(max(abs(v) for v in _butt(m, n)), max(abs(v) for v in _butt(n, m)))
                    if got > worst:
                        worst, where = got, (a.sid, _butt(m, n), _butt(n, m))
    check(pairs > 0 and worst <= deck.JOINT_TOL, "consecutive bar boards butt in line (%d pairs, worst %.4f at %s)"
          % (pairs, worst, where))


def test_build(ctx):
    ins = roof.inputs(ctx)
    w = ctx.rows()
    deck.build(w, ins.shell, dims)
    check(w.count() == 0, "build without the spine curves writes nothing (%d parts)" % w.count())
    curves = roof.spine_curves_of(ins)
    d = deck.deck(ins.shell, dims, ins.spine_section, curves)
    others = [ribs.part_row(p) for p in ribs.lattice(ins.shell, dims, ins.spine_section).parts]
    others += deck._member_rows(ins.shell, dims, curves)
    check(not deck._add_lifts(d, others, {}), "no board meets a lattice part or a member's row past PEN_TOL: they lift")
    test_butts(d)
    w = ctx.rows()
    deck.build(w, ins.shell, dims, curves)
    check(w.count() == len(d.parts) > 0, "build writes the whole deck (%d of %d)" % (w.count(), len(d.parts)))
    again = deck.deck(ins.shell, dims, ins.spine_section, curves)
    check([p.sid for p in again.parts] == [p.sid for p in d.parts], "the deck's ids come in a stable order")
    models = w.decoded()[rows.KEY_MODELS]
    chunk = deck._chunk()
    check(all(w.parts_in(i + 1) <= chunk for i in range(len(models))), "every Deck model at most %d parts" % chunk)
    check(all(m[0] == deck.MODEL_DECK % (i + 1) for i, m in enumerate(models)), "the models are DeckNN in order")
    kinds = {p.component for p in d.parts}
    check(kinds == {deck.C_BOARD, deck.C_BOARD_CUT}, "both kinds of deck part are built (%s)" % sorted(kinds))
    check(all(p.finish == rows.FINISH_PALETTE + dims.OAK for p in d.parts), "every deck part is pale oak")
    root = ins.shell.root
    near = min(math.dist(c[:2], root) for p in d.parts for c in rows.corners(deck.ribs.part_row(p)))
    check(near >= dims.HUB_CLEAR - deck.JOINT_TOL, "every deck part stays HUB_CLEAR off the root (%.3f)" % near)
    check(len(deck._member_rows(ins.shell, dims, curves)) > 0, "the volume check reads the members' built rows")
    for ok, msg in deck.checks(ctx, {}, ins.shell, dims):
        check(ok, msg)
        if ok and (msg.startswith(INFO_PREFIX) or msg.startswith(deck.WARN)):
            print("INFO " + msg)


LIFTS = {"a": 0.0, "b": 0.05, "d": 0.012}   # test_joints' run: a board, a lifted one, one absent (0), a slight lift
BOARD = (16.0, 3.6, 0.14)                    # test_joints' boards: length, width, thickness
TURNS = (0.001, 0.08)                        # test_joints' turn sines: one the gate snaps, one it reads as a corner
ROLL = 0.15                                  # radians: the boards' roll about their runs (S's cross slope)


def test_joints():
    """seoul_roof_deck_joints: along a run consecutive lifts end within the step, only raised; a turn between two bars
    the gate reads as a corner is found and one it snaps is not."""
    step = deck.LIFT_STEP
    lifts = dict(LIFTS)
    rose = joints.even([["a", "b", "c", "d"]], lifts, step)
    got = [lifts.get(k, 0.0) for k in ("a", "b", "c", "d")]
    check(rose and all(abs(x - y) <= step + 1e-12 for x, y in zip(got, got[1:])),
          "consecutive lifts within the step (%s)" % got)
    check(all(lifts.get(k, 0.0) >= v for k, v in LIFTS.items()), "evening only raises a lift")
    check(not joints.even([["a", "b", "c", "d"]], lifts, step), "evened lifts stay put")
    length, width, t = BOARD
    boxes = []
    for sine in (0.0,) + TURNS:
        run = (math.sqrt(1 - sine * sine), 0.0, -sine)
        up = (sine * math.cos(ROLL), -math.sin(ROLL), run[0] * math.cos(ROLL))   # square to run, rolled about it
        boxes.append(corner.box((0.0, 0.0, 0.0), run, up, length, width, t))
    found = joints.corner_turns(boxes, deck.BAR_ASPECT, deck.JOINT_TOL)
    check(found == [1], "the turn past the gate's snap is found, the slight one is not (%s)" % found)


def main():
    test_joints()
    test_frame()
    test_pieces()
    test_clear()
    test_sizes()
    test_build(make_ctx())
    if failures:
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
