#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_production_locks.py: the flag table (every piece listed, LOCKED for each, an
unknown piece refused), the Writer refusing a part without its lock flags in every shape it writes (box, wedge, cyl,
ball, member), a light finish and the haze outlet's role included (the failure it catches is a writer that forgets the
structural flag, which would let Studio's hover select all of DalbitSeoul), its passing a locked part and a locked
lens, and handing everything else to the row writer; and misflagged on written rows (every unlocked part named, a
light's host and a lens too; every locked part, lights included, passing).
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

METAL, LENS = "P:Grate", "P:LedWhite"   # a body finish and a light finish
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
    check("an unknown piece refused", raises(lambda: locks.required_flags("roof")))
    check("an unknown piece's writer refused", raises(lambda: locks.Writer(sr.RowWriter(), "roof")))
    for piece in locks.PIECES:
        check("%s: every part needs LOCKED" % piece, locks.required_flags(piece) == locks.LOCKED)


def writer(piece=locks.PIECE_FIXTURES):
    rs = sr.RowWriter()
    w = locks.Writer(rs, piece)
    return rs, w, w.model("Unit")


def test_writer():
    for shape in SHAPES:
        rs, w, m = writer()
        write = getattr(w, shape)
        check("%s: an unlocked body part refused" % shape,
              raises(lambda: write(0, 0, 0, 1, 1, 1, finish=METAL, model=m)))
        check("%s: a decor-only body part refused" % shape,
              raises(lambda: write(0, 0, 0, 1, 1, 1, finish=METAL, flags=sr.FLAG_DECOR, model=m)))
        check("%s: a decor-only lens refused" % shape,
              raises(lambda: write(0, 0, 0, 1, 1, 1, finish=LENS, flags=sr.FLAG_DECOR, model=m)))
        check("%s: nothing written when refused" % shape, rs.count() == 0)
        write(0, 0, 0, 1, 1, 1, finish=METAL, flags=locks.LOCKED, model=m)
        write(0, 0, 0, 1, 1, 1, finish=LENS, flags=fixtures.FLAGS_LENS, model=m)
        check("%s: a locked part and a locked lens written" % shape, rs.count() == 2)
    rs, w, m = writer()
    check("member: an unlocked body part refused",
          raises(lambda: w.member(0, 0, 0, 0, 0, 4, 1, 1, finish=METAL, model=m)))
    w.member(0, 0, 0, 0, 0, 4, 1, 1, finish=METAL, flags=locks.LOCKED, model=m)
    check("member: a locked part written", rs.count() == 1)
    outlet = w.meta("mock.haze.001", "Haze", OUTLET, "Rig")
    check("the haze outlet is refused unlocked",
          raises(lambda: w.cyl(0, 0, 0, 1, 1, 1, finish=METAL, meta=outlet, model=m)))
    w.cyl(0, 0, 0, 1, 1, 1, finish=METAL, meta=outlet, flags=locks.LOCKED, model=m)
    check("the haze outlet written locked", rs.count() == 2)
    check("the rest is the row writer's", w.count() == rs.count() and w.decoded() == rs.decoded())


def test_misflagged():
    rs = sr.RowWriter()
    m = rs.model("Unit")
    meta = rs.meta("mock.haze.001", "Haze", OUTLET, "Rig")
    good = [rs.box(0, 0, 0, 1, 1, 1, finish=METAL, flags=locks.LOCKED, model=m),
            rs.box(0, 0, 0, 1, 1, 1, finish=LENS, flags=fixtures.FLAGS_LENS, model=m)]
    haze = rs.cyl(0, 0, 0, 1, 1, 1, finish=METAL, meta=meta, flags=locks.LOCKED, model=m)
    rs.emitter(haze, sr.EMITTER_HAZE, False)
    good.append(haze)
    check("the rule's rows pass", locks.misflagged(rs.decoded()) == [], repr(locks.misflagged(rs.decoded())))
    lamp = rs.box(0, 0, 0, 1, 1, 1, finish=METAL, model=m)
    rs.light(lamp, sr.LIGHT_KIT + fixtures.LIGHT_HEAD, fixtures.FACE_RIGHT, 0, 0, 0, "", False, False)
    bad = [rs.box(0, 0, 0, 1, 1, 1, finish=METAL, model=m), lamp,
           rs.box(0, 0, 0, 1, 1, 1, finish=LENS, flags=sr.FLAG_DECOR, model=m),
           rs.cyl(0, 0, 0, 1, 1, 1, finish=METAL, meta=meta, model=m)]
    found = [i for i, _ in locks.misflagged(rs.decoded())]
    check("an unlocked body part, a light's host, a decor-only lens and an unlocked outlet named", found == sorted(bad),
          repr(found))
    check("the good rows aren't", not set(good) & set(found))


def main():
    test_table()
    test_writer()
    test_misflagged()
    print("DONE %s seoul_production_locks, %d failed" % ("FAIL" if failures else "PASS", len(failures)))
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
