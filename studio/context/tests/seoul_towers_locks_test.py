#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_towers_locks.py, the Towers section's structural lock (docs/ops/gates.md
"Structural lock": everything in DalbitSeoul is locked, lights included). Each check names the failure it catches:
- the table: every kind, a named one, one the table doesn't list and a bare part, requires FLAG_STRUCTURAL (catches a
  kind, a light or planting, left editable by the table);
- the Writer refuses a part without FLAG_STRUCTURAL in every shape it writes (box, wedge, cyl, ball, member), a light
  finish and decor-only flags included, and writes nothing then (catches a writer that forgets the flag, which would
  let Studio's hover select all of DalbitSeoul), naming the writer, the part's kind, its finish and the missing flag;
- a locked part passes in every shape, a light on it passes, and every other attribute is the row writer's (catches a
  wrapper that changes what the towers' modules write);
- a view from for_writer names its own writer and shares the kinds the section's meta calls recorded.
The real section (every row it writes locked) is seoul_towers_test.py's. Run from the repo root:
    python3 studio/context/tests/seoul_towers_locks_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_rows as sr  # noqa: E402
import seoul_towers_locks as locks  # noqa: E402

PLAIN = sr.FINISH_PALETTE + "Fin"     # a finish that gives no light
LIGHT = sr.FINISH_PALETTE + "Glow"    # a finish that gives light
KIND = "terrace_tree"                 # a kind a towers module writes
STEM = "seoul_towers_terrace"         # a writer's stem
SHAPES = ("box", "wedge", "cyl", "ball")
FAILS = []


def check(ok, msg, detail=""):
    print(("PASS " if ok else "FAIL ") + msg + ("" if ok else ": " + str(detail)[:400]))
    if not ok:
        FAILS.append(msg)


def refusal(fn):
    """The ValueError's message fn raises, else None."""
    try:
        fn()
    except ValueError as e:
        return str(e)
    return None


def writer():
    rows = sr.RowWriter()
    w = locks.Writer(rows)
    return rows, w, w.model("Test")


def write(w, shape, model, **kw):
    if shape == "member":
        return w.member(0, 0, 0, 0, 0, 4, 1, 1, model=model, **kw)
    return getattr(w, shape)(0, 0, 0, 1, 1, 1, model=model, **kw)


# ---------------------------------------------------------------------------------------------------- the table
kinds = (KIND, "lobby_cove", "slot", locks.KIND_BARE)
check(all(locks.required_flags(k) == sr.FLAG_STRUCTURAL for k in kinds), "every kind requires FLAG_STRUCTURAL",
      [(k, locks.required_flags(k)) for k in kinds])

# ---------------------------------------------------------------------------------------------------- the Writer
for shape in SHAPES + ("member",):
    rows, w, m = writer()
    meta = w.meta("house.skyscrapers.tree.001", "skyscrapers", KIND, "Needle")
    bad = [refusal(lambda f=f, flags=flags: write(w, shape, m, finish=f, meta=meta, flags=flags))
           for f, flags in ((PLAIN, ""), (PLAIN, sr.FLAG_DECOR), (LIGHT, sr.FLAG_DECOR + sr.FLAG_NO_SHADOW))]
    check(all(e is not None for e in bad) and rows.count() == 0,
          "%s: an unlocked part, a decor-only one and a light are refused, nothing written" % shape, bad)
    named = (locks.WRITER_SECTION, KIND, LIGHT, repr(sr.FLAG_STRUCTURAL))
    check(bad[2] is not None and all(s in bad[2] for s in named),
          "%s: the refusal names the writer, the kind, the finish and the missing flag" % shape, bad[2])
    part = write(w, shape, m, finish=LIGHT, meta=meta, flags=sr.FLAG_DECOR + sr.FLAG_STRUCTURAL)
    w.light(part, sr.LIGHT_POINT, "", 1, 0, 1, LIGHT)
    check(rows.count() == 1 and len(rows.decoded()[sr.KEY_LIGHTS]) == 1,
          "%s: a locked light part and its light are written" % shape)
rows, w, m = writer()
bare = refusal(lambda: w.box(0, 0, 0, 1, 1, 1, finish=PLAIN, model=m))
check(bare is not None and locks.KIND_BARE in bare, "a part without Meta is refused as a bare kind", bare)
w.box(0, 0, 0, 1, 1, 1, finish=PLAIN, flags=sr.FLAG_STRUCTURAL, model=m)
check(w.count() == rows.count() == 1 and w.decoded() == rows.decoded(), "the rest is the row writer's")

# ---------------------------------------------------------------------------------------------------- views
rows, w, m = writer()
meta = w.meta("house.skyscrapers.tree.001", "skyscrapers", KIND, "Needle")
view = w.for_writer(STEM)
named = refusal(lambda: view.box(0, 0, 0, 1, 1, 1, finish=PLAIN, meta=meta, model=m))
check(named is not None and STEM in named and KIND in named, "a view names its writer and the section's kinds", named)
view.box(0, 0, 0, 1, 1, 1, finish=PLAIN, meta=meta, flags=sr.FLAG_STRUCTURAL, model=m)
check(rows.count() == 1, "a view writes into the section's rows")

print("ALL PASS" if not FAILS else "%d FAILED" % len(FAILS))
sys.exit(1 if FAILS else 0)
