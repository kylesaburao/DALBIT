#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_production_locks.py: the flag table (every piece listed, LOCKED for each, an
unknown piece refused), the editable finishes resolved through a Finish table (an absent optional key skipped), the
Writer refusing a part without its lock flags in every shape it writes (box, wedge, cyl, ball, member: the failure it
catches is a writer that forgets the structural flag, which would let Studio's hover select all of DalbitSeoul), its
passing a locked part, a light-finish part and the haze outlet by its role (in the fixtures piece only), and handing
everything else to the row writer; and misflagged on written rows (a locked light, an unlocked part giving no light and
an outlet role without an emitter named; a body-finish part carrying a light, beam end or show sample editable).
Prints FAIL per failed check and one DONE line; exits nonzero on a failure. Run from the repo root:
    python3 studio/context/tests/seoul_production_locks_test.py
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_rows as sr  # noqa: E402
import seoul_production_fixtures as fixtures  # noqa: E402
import seoul_production_locks as locks  # noqa: E402
import seoul_production_rig as rig  # noqa: E402
import seoul_production_strips as strips  # noqa: E402

# a mock Finish table: each editable key and two body keys, every finish distinct
FINISH = {fixtures.FINISH_LENS: "P:LedWhite", strips.FINISH_LED: "P:Glow", rig.FINISH_LIT: "K:Mock.White",
          fixtures.FINISH_METAL: "P:Grate", fixtures.FINISH_BODY: "P:Hood"}
METAL, LENS = FINISH[fixtures.FINISH_METAL], FINISH[fixtures.FINISH_LENS]
OUTLET = fixtures.PART["OUTLET"]
SHAPES = ("box", "wedge", "cyl", "ball")
failures = []


def check(name, ok, detail=""):
    if not ok:
        failures.append(name)
        print("FAIL %s %s" % (name, detail))


def raises(fn):
    try:
        fn()
    except ValueError:
        return True
    return False


def test_table():
    check("every piece listed, LOCKED each", set(locks.PIECE_FLAGS) == set(locks.PIECES)
          and all(f == sr.FLAG_STRUCTURAL for f in locks.PIECE_FLAGS.values()))
    check("an unknown piece refused", raises(lambda: locks.required_flags("roof", METAL, "", ())))
    check("an unknown piece's writer refused", raises(lambda: locks.Writer(sr.RowWriter(), "roof", FINISH)))
    editable = locks.editable_finishes(FINISH)
    check("the editable finishes resolve through Finish", editable == {FINISH[k] for k in locks.EDITABLE_FINISHES})
    check("an absent optional key is skipped",
          locks.editable_finishes({k: v for k, v in FINISH.items() if k != rig.FINISH_LIT})
          == editable - {FINISH[rig.FINISH_LIT]})
    for piece in locks.PIECES:
        check("%s: a body part needs LOCKED" % piece, locks.required_flags(piece, METAL, "", editable) == locks.LOCKED)
        check("%s: a light-finish part needs none" % piece, locks.required_flags(piece, LENS, "", editable) == "")
    check("the outlet role editable in fixtures", locks.required_flags(locks.PIECE_FIXTURES, METAL, OUTLET,
                                                                       editable) == "")
    check("the outlet role locked in the compounds",
          locks.required_flags(locks.PIECE_COMPOUNDS, METAL, OUTLET, editable) == locks.LOCKED)


def writer(piece=locks.PIECE_FIXTURES):
    rs = sr.RowWriter()
    w = locks.Writer(rs, piece, FINISH)
    return rs, w, w.model("Unit")


def test_writer():
    for shape in SHAPES:
        rs, w, m = writer()
        write = getattr(w, shape)
        check("%s: an unlocked body part refused" % shape,
              raises(lambda: write(0, 0, 0, 1, 1, 1, finish=METAL, model=m)))
        check("%s: a decor-only body part refused" % shape,
              raises(lambda: write(0, 0, 0, 1, 1, 1, finish=METAL, flags=sr.FLAG_DECOR, model=m)))
        check("%s: nothing written when refused" % shape, rs.count() == 0)
        write(0, 0, 0, 1, 1, 1, finish=METAL, flags=locks.LOCKED, model=m)
        write(0, 0, 0, 1, 1, 1, finish=LENS, flags=sr.FLAG_DECOR, model=m)
        check("%s: a locked part and a lens written" % shape, rs.count() == 2)
    rs, w, m = writer()
    check("member: an unlocked body part refused",
          raises(lambda: w.member(0, 0, 0, 0, 0, 4, 1, 1, finish=METAL, model=m)))
    w.member(0, 0, 0, 0, 0, 4, 1, 1, finish=METAL, flags=locks.LOCKED, model=m)
    check("member: a locked part written", rs.count() == 1)
    outlet = w.meta("mock.haze.001", "Haze", OUTLET, "Rig")
    w.cyl(0, 0, 0, 1, 1, 1, finish=METAL, meta=outlet, model=m)
    check("the haze outlet passes unlocked by its role", rs.count() == 2)
    body = w.meta("mock.haze.001", "Haze", fixtures.PART["NOZZLE"], "Rig")
    check("its nozzle doesn't", raises(lambda: w.cyl(0, 0, 0, 1, 1, 1, finish=METAL, meta=body, model=m)))
    rs, w, m = writer(locks.PIECE_COMPOUNDS)
    outlet = w.meta("mock.haze.001", "Haze", OUTLET, "Rig")
    check("an outlet role in the compounds is refused unlocked",
          raises(lambda: w.cyl(0, 0, 0, 1, 1, 1, finish=METAL, meta=outlet, model=m)))
    check("the rest is the row writer's", w.count() == rs.count() and w.decoded() == rs.decoded())


def test_misflagged():
    rs = sr.RowWriter()
    m = rs.model("Unit")
    meta = rs.meta("mock.haze.001", "Haze", OUTLET, "Rig")
    good = [rs.box(0, 0, 0, 1, 1, 1, finish=METAL, flags=locks.LOCKED, model=m),
            rs.box(0, 0, 0, 1, 1, 1, finish=LENS, flags=sr.FLAG_DECOR, model=m)]
    lamp = rs.box(0, 0, 0, 1, 1, 1, finish=METAL, model=m)
    rs.light(lamp, sr.LIGHT_KIT + fixtures.LIGHT_HEAD, fixtures.FACE_RIGHT, 0, 0, 0, "", False, False)
    haze = rs.cyl(0, 0, 0, 1, 1, 1, finish=METAL, meta=meta, model=m)
    rs.emitter(haze, sr.EMITTER_HAZE, False)
    strip = rs.box(0, 0, 0, 1, 1, 1, finish=METAL, model=m)
    rs.attr(strip, sr.ATTR_SHOW_SAMPLE, 1)
    ends = [rs.box(0, 0, 0, 1, 1, 1, finish=METAL, model=m) for _ in range(2)]
    rs.beam(ends[0], rs.attach(ends[0], "A", 0, 0, 0), ends[1], rs.attach(ends[1], "B", 0, 0, 0), 1, 1, 0, 1, True,
            False, LENS, 0)
    check("carriers: the light, emitter, show sample and beam ends",
          locks.carriers(rs.decoded()) == {lamp, haze, strip} | set(ends))
    check("the rule's rows pass", locks.misflagged(rs.decoded(), FINISH) == [],
          repr(locks.misflagged(rs.decoded(), FINISH)))
    bad = [rs.box(0, 0, 0, 1, 1, 1, finish=METAL, model=m),
           rs.box(0, 0, 0, 1, 1, 1, finish=LENS, flags=locks.LOCKED, model=m),
           rs.box(0, 0, 0, 1, 1, 1, finish=METAL, meta=meta, model=m)]
    found = [i for i, _ in locks.misflagged(rs.decoded(), FINISH)]
    check("an unlocked body part, a locked lens and an outlet without its emitter named", found == bad, repr(found))
    check("the good rows aren't", not set(good) & set(found))


def main():
    test_table()
    test_writer()
    test_misflagged()
    print("DONE %s seoul_production_locks, %d failed" % ("FAIL" if failures else "PASS", len(failures)))
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
