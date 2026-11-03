#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_rows.py (docs/detail-notes/seoul/rows.md): Meta de-duplication, index and
value validation, tables()' column order for every key, finish keys, and corners() against hand-worked transforms
(unrotated, yaw 90, pitch 90, roll 90, yaw with pitch, a wedge's tall face), member() (horizontal, plumb and diagonal
members whose end faces land at a and b through the same transform) and parts_in(). Prints PASS or FAIL per check and a final
line, and exits nonzero on a failure. Run from the repo root:
    python3 studio/context/tests/seoul_rows_test.py
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_rows as sr  # noqa: E402

TOL = 1e-9
results = []


def check(label, ok, detail=""):
    results.append(ok)
    print("%s %s%s" % ("PASS" if ok else "FAIL", label, "" if ok else ": " + detail))


def raises(fn):
    try:
        fn()
    except ValueError:
        return True
    return False


def same_points(got, want):
    def key(p):
        return tuple(round(c, 6) for c in p)
    return sorted(map(key, got)) == sorted(map(key, want))


def close(a, b):
    return all(math.isclose(x, y, abs_tol=TOL) for x, y in zip(a, b))


P = sr.FINISH_PALETTE + "Steel"


def test_interface():
    import inspect
    check("Rows is RowWriter", sr.Rows is sr.RowWriter)
    sig = inspect.signature(sr.RowWriter.box).parameters
    check("box finish and model keyword-only and required",
          all(sig[k].kind == inspect.Parameter.KEYWORD_ONLY and sig[k].default is inspect.Parameter.empty
              for k in ("finish", "model")))
    check("box TypeError without model", raises_type(lambda: sr.RowWriter().box(0, 0, 0, 1, 1, 1, finish=P)))
    light = list(inspect.signature(sr.RowWriter.light).parameters)
    check("light parameter order", light == ["self", "part", "cls", "face", "rng", "angle", "brightness", "colour",
                                             "shadows", "enabled"], repr(light))


def raises_type(fn):
    try:
        fn()
    except TypeError:
        return True
    return False


def test_meta():
    r = sr.Rows()
    a = r.meta("house.a.b.001", "g", "c", "p")
    b = r.meta("house.a.b.002", "g", "c", "p")
    c = r.meta("house.a.b.001", "g", "c", "p")
    check("meta de-duplicates", (a, b, c) == (1, 2, 1) and len(r.tables()[sr.KEY_META]) == 2, repr((a, b, c)))


def test_validation():
    r = sr.Rows()
    m = r.model("Chunk")
    p = r.box(0, 0, 0, 1, 1, 1, finish=P, model=m)
    cases = {
        "zero size": lambda: r.box(0, 0, 0, 0, 1, 1, finish=P, model=0),
        "negative size": lambda: r.box(0, 0, 0, 1, -1, 1, finish=P, model=0),
        "infinite size": lambda: r.box(0, 0, 0, 1, 1, math.inf, finish=P, model=0),
        "nan centre": lambda: r.box(math.nan, 0, 0, 1, 1, 1, finish=P, model=0),
        "bad finish": lambda: r.box(0, 0, 0, 1, 1, 1, finish="Steel", model=0),
        "empty finish entry": lambda: r.box(0, 0, 0, 1, 1, 1, finish=sr.FINISH_PALETTE, model=0),
        "kit finish without entry": lambda: r.box(0, 0, 0, 1, 1, 1, finish=sr.FINISH_KIT + "SeoulTowers", model=0),
        "kit finish empty table": lambda: r.box(0, 0, 0, 1, 1, 1, finish=sr.FINISH_KIT + ".TowerWhite", model=0),
        "bad flag": lambda: r.box(0, 0, 0, 1, 1, 1, finish=P, model=0, flags="x"),
        "repeated flag": lambda: r.box(0, 0, 0, 1, 1, 1, finish=P, model=0, flags="dd"),
        "missing model": lambda: r.box(0, 0, 0, 1, 1, 1, finish=P, model=2),
        "missing meta": lambda: r.box(0, 0, 0, 1, 1, 1, finish=P, model=0, meta=1),
        "missing parent": lambda: r.model("X", parent=5),
        "bad stream": lambda: r.model("X", stream="lazy"),
        "short pivot": lambda: r.model("X", pivot_attr="Pivot", pivot=[0, 0, 0]),
        "pivot without attr": lambda: r.model("X", pivot=[0, 0, 0, 0, 0, 0]),
        "name on missing part": lambda: r.name(9, "N"),
        "name on part 0": lambda: r.name(0, "N"),
        "tag on missing part": lambda: r.tag(9, "T"),
        "attr bad value": lambda: r.attr(p, "A", [1]),
        "light bad class": lambda: r.light(p, "torch", "Top", 8, 45, 1, P),
        "light bad colour": lambda: r.light(p, sr.LIGHT_SPOT, "Top", 8, 45, 1, "red"),
        "sign with a middle dot": lambda: r.sign(p, "Front", "A " + sr.MIDDLE_DOT + " B", "Gotham", P),
        "missing model keyword": lambda: r.box(0, 0, 0, 1, 1, 1, finish=P, model=None),
        "beam missing attachment": lambda: r.beam(p, 1, p, 1, 1, 1, 1, 1, False, True, P),
        "gate missing carrier": lambda: r.gate(m, 0, 0, 0, 4, 0, 0, 90, 9, "Flush"),
        "gate missing model": lambda: r.gate(7, 0, 0, 0, 4, 0, 0, 90, p, "Flush"),
        "emitter bad kind": lambda: r.emitter(p, "smoke"),
        "sign bad style": lambda: r.sign(p, "Front", "EXIT", "Gotham", P, style="neon"),
        "interior missing part": lambda: r.interior(9, "Lounge"),
        "tablet place missing part": lambda: r.tablet_place(9, "bar", "k", "BAR"),
        "tablet seat missing list": lambda: r.tablet_seat(1, p, "1"),
    }
    for label, fn in cases.items():
        check("rejects " + label, raises(fn))
    tp = r.tablet_place(p, "bar", "k", "BAR")
    check("rejects tablet seat on a part not flagged S", raises(lambda: r.tablet_seat(tp, p, "1")))
    a = r.attach(p, "A", 0, 0, 0)
    q = r.box(0, 0, 0, 1, 1, 1, finish=P, model=0)
    check("rejects beam attachment on another part", raises(lambda: r.beam(q, a, p, a, 1, 1, 1, 1, False, True, P)))
    check("accepts K: finish", r.box(0, 0, 0, 1, 1, 1, finish=sr.FINISH_KIT + "SeoulTowers.TowerWhite", model=0) == 3)
    check("accepts F: finish", r.box(0, 0, 0, 1, 1, 1, finish=sr.FINISH_CONTEXT + "Glass", model=0) == 4)
    check("count", r.count() == 4, str(r.count()))


def build_all():
    r = sr.Rows()
    m = r.model("Chunk", 0, sr.STREAM_PERSISTENT, {"Kind": "deck"}, ["SeoulDeck"], "Pivot", [1, 2, 3, 90, 0, 0])
    me = r.meta("house.deck.slab.001", "deck", "slab", "deck")
    p = r.box(1, 2, 3, 4, 5, 6, 7, 8, 9, finish=P, meta=me, flags="ds", model=m)
    seat = r.wedge(0, 0, 0, 1, 1, 1, finish=P, model=0, flags=sr.FLAG_SEAT)
    r.cyl(0, 0, 0, 2, 1, 1, finish=P, model=0)
    r.ball(0, 0, 0, 1, 1, 1, finish=P, model=0)
    r.name(p, "Slab")
    r.tag(p, "Deck")
    r.attr(p, "Level", 3)
    r.light(p, sr.LIGHT_SPOT, "Bottom", 12, 60, 2, P, False, True)
    a0 = r.attach(p, "A0", 0, 1, 0)
    a1 = r.attach(seat, "A1", 0, -1, 0)
    r.beam(p, a0, seat, a1, 0.2, 0.4, 1, 8, True, False, P)
    r.gate(m, 1, 2, 0, 4, 3, 2, 90, p, "Flush")
    r.emitter(p, sr.EMITTER_HAZE, False)
    r.sign(p, "Front", "EXIT", "Gotham", P, sr.SIGN_EXIT)
    r.interior(p, "Lounge")
    tp = r.tablet_place(p, "bar", "bar1", "BAR", False)
    r.tablet_seat(tp, seat, "1")
    return r


def test_tables():
    t = build_all().tables()
    want = {
        "Models": [["Chunk", 0, "persistent", {"Kind": "deck"}, ["SeoulDeck"], "Pivot", [1, 2, 3, 90, 0, 0]]],
        "Parts": [["box", 1, 2, 3, 4, 5, 6, 7, 8, 9, "P:Steel", 1, "ds", 1],
                  ["wedge", 0, 0, 0, 1, 1, 1, 0, 0, 0, "P:Steel", 0, "S", 0],
                  ["cyl", 0, 0, 0, 2, 1, 1, 0, 0, 0, "P:Steel", 0, "", 0],
                  ["ball", 0, 0, 0, 1, 1, 1, 0, 0, 0, "P:Steel", 0, "", 0]],
        "Meta": [["house.deck.slab.001", "deck", "slab", "deck"]],
        "PartNames": [[1, "Slab"]],
        "PartTags": [[1, "Deck"]],
        "PartAttrs": [[1, "Level", 3]],
        "Lights": [[1, "spot", "Bottom", 12, 60, 2, "P:Steel", False, True]],
        "Attachments": [[1, "A0", 0, 1, 0], [2, "A1", 0, -1, 0]],
        "Beams": [[1, 1, 2, 2, 0.2, 0.4, 1, 8, True, False, "P:Steel"]],
        "Gates": [[1, 1, 2, 0, 4, 3, 2, 90, 1, "Flush"]],
        "Emitters": [[1, "haze", False]],
        "Signs": [[1, "Front", "EXIT", "Gotham", "P:Steel", "exit"]],
        "Interiors": [[1, "Lounge"]],
        "TabletPlaces": [[1, "bar", "bar1", "BAR", False]],
        "TabletSeats": [[1, 2, "1"]],
    }
    check("tables has every key once", sorted(t) == sorted(want), repr(sorted(t)))
    for k, rows in want.items():
        check("tables column order " + k, t.get(k) == rows, repr(t.get(k)))
        check("COLUMNS width " + k, all(len(row) == len(sr.COLUMNS[k]) for row in rows))
    model = sr.Rows().model("Bare")
    check("Models row defaults", sr.Rows().tables() == {} and model == 1)
    r = sr.Rows()
    r.model("Bare")
    check("Models empty pivot and tags", r.tables() == {"Models": [["Bare", 0, "atomic", {}, [], "", []]]},
          repr(r.tables()))


def test_corners():
    r = sr.Rows()
    # An unrotated box: sx along plan x, sy along plan y, sz up.
    b = r.box(10, 20, 5, 4, 2, 6, finish=P, model=0)
    want = [(x, y, z) for x in (8, 12) for y in (19, 21) for z in (2, 8)]
    check("corners unrotated box", same_points(r.corners(b), want), repr(r.corners(b)))
    # Yaw 90: the sx = 4 length now runs along plan y.
    b = r.box(0, 0, 0, 4, 2, 6, 90, finish=P, model=0)
    want = [(x, y, z) for x in (-1, 1) for y in (-2, 2) for z in (-3, 3)]
    check("corners yaw 90 runs sx along plan +y", same_points(r.corners(b), want), repr(r.corners(b)))
    # Local +X end at yaw 90 is at plan +y: the corner (+sx/2, ...) is checked directly.
    row = r.part(b)
    tip = sr._to_plan(row, (2, 0, 0))
    check("yaw 90 sends local +X to plan +y", close(tip, (0, 2, 0)), repr(tip))
    # Pitch 90: the local +X end lifts to plan +z; sx = 4 becomes the height.
    b = r.box(0, 0, 0, 4, 2, 6, 0, 90, finish=P, model=0)
    tip = sr._to_plan(r.part(b), (2, 0, 0))
    want = [(x, y, z) for x in (-3, 3) for y in (-1, 1) for z in (-2, 2)]
    check("pitch 90 lifts the local +X end", close(tip, (0, 0, 2)), repr(tip))
    check("corners pitch 90", same_points(r.corners(b), want), repr(r.corners(b)))
    # Roll 90: local +Y (up) tips toward local +Z, plan -y; sz = 6 now runs along plan y.
    b = r.box(0, 0, 0, 4, 2, 6, 0, 0, 90, finish=P, model=0)
    tip = sr._to_plan(r.part(b), (0, 3, 0))
    want = [(x, y, z) for x in (-2, 2) for y in (-3, 3) for z in (-1, 1)]
    check("roll 90 tips local +Y toward plan -y", close(tip, (0, -3, 0)), repr(tip))
    check("corners roll 90", same_points(r.corners(b), want), repr(r.corners(b)))
    # Yaw 90 with pitch 90: pitch acts in the yawed frame, so the long side stands up (a wrong order lays it along y).
    b = r.box(5, 5, 0, 2, 1, 1, 90, 90, finish=P, model=0)
    want = [(x, y, z) for x in (4.5, 5.5) for y in (4.5, 5.5) for z in (-1, 1)]
    check("corners yaw 90 then pitch 90 stand the box up", same_points(r.corners(b), want), repr(r.corners(b)))


def test_wedge():
    r = sr.Rows()
    w = r.wedge(0, 0, 0, 2, 4, 6, finish=P, model=0)
    c = r.corners(w)
    tall = [p for p in c if math.isclose(p[1], -2, abs_tol=TOL)]
    low = [p for p in c if math.isclose(p[1], 2, abs_tol=TOL)]
    check("wedge has 6 corners", len(c) == 6, repr(c))
    check("wedge tall face on plan -y (local +Z)", same_points(tall, [(x, -2, z) for x in (-1, 1) for z in (-3, 3)]),
          repr(tall))
    check("wedge bottom edge on plan +y (local -Z)", same_points(low, [(x, 2, -3) for x in (-1, 1)]), repr(low))
    w = r.wedge(0, 0, 0, 2, 4, 6, 180, finish=P, model=0)
    tall = [p for p in r.corners(w) if math.isclose(p[2], 3, abs_tol=TOL)]
    check("wedge yaw 180 tall face on plan +y", all(math.isclose(p[1], 2, abs_tol=TOL) for p in tall), repr(tall))
    cyl = r.cyl(0, 0, 0, 4, 3, 2, 90, finish=P, model=0)
    want = [(x, y, z) for x in (-1, 1) for y in (-2, 2) for z in (-1, 1)]
    check("corners of a cyl are its bounding box's", same_points(r.corners(cyl), want), repr(r.corners(cyl)))
    ball = r.ball(0, 0, 0, 2, 9, 9, finish=P, model=0)
    want = [(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    check("corners of a ball are its bounding cube's", same_points(sr.corners(r.part(ball)), want))


def test_bounds():
    r = sr.Rows()
    r.box(0, 0, 0, 2, 2, 2, finish=P, model=0)
    r.cyl(10, 0, 0, 4, 3, 2, 90, finish=P, model=0)  # length 4 along plan y, diameter min(3, 2) = 2
    r.ball(0, 0, 10, 2, 9, 9, finish=P, model=0)  # diameter sx
    got = r.bounds()
    check("bounds over box, cyl and ball", close(got, (-1, -2, -1, 11, 2, 11)), repr(got))
    check("bounds rejects no parts", raises(lambda: sr.Rows().bounds()))


def member_ends(r, part):
    """The plan points at the middle of a part's local -X and +X end faces, by corners() (the builder's transform)."""
    row = r.part(part)
    half = row[sr.COLUMNS[sr.KEY_PARTS].index("sx")] / 2
    return sr._to_plan(row, (-half, 0, 0)), sr._to_plan(row, (half, 0, 0))


def test_member():
    r = sr.Rows()
    cols = sr.COLUMNS[sr.KEY_PARTS]

    def field(part, name):
        return r.part(part)[cols.index(name)]

    cases = (
        ("horizontal", (1, 2, 3), (4, 6, 3)),
        ("vertical up", (5, -5, 0), (5, -5, 7)),
        ("vertical down", (5, -5, 7), (5, -5, 0)),
        ("diagonal", (-2, 1, 0), (1, -3, 4)),
    )
    for label, a, b in cases:
        m = r.member(*a, *b, 0.5, 0.25, finish=P, model=0)
        ends = member_ends(r, m)
        check("member %s ends land at a and b" % label, close(ends[0], a) and close(ends[1], b), repr(ends))
        check("member %s length |b - a|" % label, math.isclose(field(m, "sx"), math.dist(a, b), abs_tol=TOL))
        check("member %s w across, h up, roll 0" % label,
              (field(m, "sy"), field(m, "sz"), field(m, "roll")) == (0.5, 0.25, 0.0))
        xs = [p[0] for p in r.corners(m)] + [p[1] for p in r.corners(m)]
        check("member %s corners finite" % label, all(math.isfinite(v) for v in xs))
    h = r.member(1, 2, 3, 4, 6, 3, 0.5, 0.25, finish=P, model=0)
    check("horizontal member yaw is the plan angle, pitch 0",
          math.isclose(field(h, "yaw"), math.degrees(math.atan2(4, 3)), abs_tol=TOL) and field(h, "pitch") == 0)
    up = r.member(5, -5, 0, 5, -5, 7, 1, 1, finish=P, model=0)
    down = r.member(5, -5, 7, 5, -5, 0, 1, 1, finish=P, model=0)
    check("plumb member up yaw 0 pitch 90", (field(up, "yaw"), field(up, "pitch")) == (0.0, 90.0))
    check("plumb member down yaw 0 pitch -90", (field(down, "yaw"), field(down, "pitch")) == (0.0, -90.0))
    # A horizontal member's w runs across in plan and h stands up: the corners of a member along plan +y.
    side = r.member(0, 0, 0, 0, 4, 0, 2, 6, finish=P, model=0)
    want = [(x, y, z) for x in (-1, 1) for y in (0, 4) for z in (-3, 3)]
    check("member along plan +y: w across x, h up", same_points(r.corners(side), want), repr(r.corners(side)))
    c = r.member(0, 0, 0, 3, 0, 4, 1, 1, shape=sr.SHAPE_CYL, finish=P, model=0)
    check("member shape cyl", field(c, "shape") == sr.SHAPE_CYL)
    check("member pitch from the rise", math.isclose(field(c, "pitch"), math.degrees(math.atan2(4, 3)), abs_tol=TOL))
    check("member rejects zero length", raises(lambda: r.member(1, 1, 1, 1, 1, 1, 1, 1, finish=P, model=0)))
    check("member rejects an unknown shape",
          raises(lambda: r.member(0, 0, 0, 1, 0, 0, 1, 1, shape="cone", finish=P, model=0)))
    check("member rejects a non-positive section", raises(lambda: r.member(0, 0, 0, 1, 0, 0, 0, 1, finish=P, model=0)))
    check("member rejects a non-finite end",
          raises(lambda: r.member(0, 0, 0, math.inf, 0, 0, 1, 1, finish=P, model=0)))


def test_parts_in():
    r = sr.Rows()
    a = r.model("A")
    b = r.model("B", parent=a)
    for _ in range(3):
        r.box(0, 0, 0, 1, 1, 1, finish=P, model=a)
    r.member(0, 0, 0, 1, 0, 0, 1, 1, finish=P, model=b)
    r.box(0, 0, 0, 1, 1, 1, finish=P, model=0)
    check("parts_in counts a model's own parts", (r.parts_in(a), r.parts_in(b), r.parts_in(0)) == (3, 1, 1))
    check("parts_in of an empty model", r.parts_in(r.model("C")) == 0)
    check("parts_in rejects an unknown model", raises(lambda: r.parts_in(9)))


def main():
    test_interface()
    test_meta()
    test_validation()
    test_tables()
    test_corners()
    test_wedge()
    test_bounds()
    test_member()
    test_parts_in()
    failed = results.count(False)
    print("%s seoul_rows %d checks, %d failed" % ("PASS" if failed == 0 else "FAIL", len(results), failed))
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
