#!/usr/bin/env python3
"""Offline test of studio/context/seoul_below_locks.py (the Below's structural locks, docs/ops/gates.md "Structural
lock": everything in DalbitSeoul is locked, lights included), and the real section through it. Checks:
- the flag table: required_flags gives LOCKED for every kind, a light's too, and refuses an unknown kind; every flag
  set the fit-out modules write (LOCKED, DECOR_LOCKED, TRIM_LOCKED, LIT, LIT_DECOR) carries LOCKED (catches a light or
  a trim set left editable);
- the Writer refuses what would stay selectable, at its write: a plain part, planting (Lawn, Bark, Foliage) or a lit
  finish (Glow, ExitGreen) written without LOCKED, in every shape, raises and writes nothing; a locked part, a locked
  lit part and a light or emitter on a locked part all pass;
- the real Below fit-out (seoul_below_fitout.build on the archive's layout, whose Writer refuses an unlocked part),
  read back from its rows alone: every part is locked, a light's host too. Prints the parts, locked and unlocked.
Exits nonzero on a failure. Run from the repo root:
    python3 studio/context/tests/seoul_below_locks_test.py
"""
import contextlib
import io
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_below as below  # noqa: E402
import seoul_below_fitout as fitout  # noqa: E402
import seoul_below_kit as kit  # noqa: E402
import seoul_below_locks as locks  # noqa: E402
import seoul_plan as sp  # noqa: E402
import seoul_rows as sr  # noqa: E402

PLAIN = kit.FIN["steel"]          # a finish that gives no light
PLANTING = tuple(sr.FINISH_PALETTE + e for e in ("Lawn", "Bark", "Foliage"))   # the Palette's planting entries
LIGHTS = (kit.FIN["glow"], kit.FIN["exit"])                                     # lit finishes
SHAPES = ("box", "wedge", "cyl", "ball")
COL = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
FAILS = []


def check(ok, msg, detail=""):
    print(("PASS " if ok else "FAIL ") + msg + ("" if ok else ": " + str(detail)[:600]))
    if not ok:
        FAILS.append(msg)


def raises(fn):
    try:
        fn()
    except ValueError:
        return True
    return False


def writer():
    w = locks.Writer(sr.RowWriter())
    return w, w.model("Test")


# ---------------------------------------------------------------------------------------------------- the flag table
check(all(locks.required_flags(k) == locks.LOCKED for k in locks.KIND_FLAGS) and locks.required_flags() == locks.LOCKED,
      "every kind, a light's too, requires LOCKED", dict(locks.KIND_FLAGS))
check(raises(lambda: locks.required_flags("lamp")), "an unknown kind is refused")
SETS = (locks.LOCKED, locks.DECOR_LOCKED, locks.TRIM_LOCKED, locks.LIT, locks.LIT_DECOR)
check(all(locks.LOCKED in f for f in SETS), "every flag set locks, the lit sets too", SETS)

# ---------------------------------------------------------------------------------------------------- the Writer
for shape in SHAPES:
    w, m = writer()
    write = getattr(w, shape)
    loose = [f for f in (PLAIN,) + PLANTING + LIGHTS
             if not raises(lambda f=f: write(0, 0, 0, 1, 1, 1, finish=f, flags=sr.FLAG_DECOR, model=m))]
    check(len(loose) == 0 and w.count() == 0, "%s: a plain, planting or lit part without LOCKED is refused, nothing "
          "written" % shape, loose)
w, m = writer()
check(raises(lambda: w.member(0, 0, 0, 1, 0, 0, 1, 1, finish=PLAIN, model=m)) and w.count() == 0,
      "member: an unlocked part is refused")
part = w.box(0, 0, 0, 1, 1, 1, finish=PLAIN, flags=locks.LOCKED, model=m)
w.wedge(0, 0, 0, 1, 1, 1, finish=kit.FIN["glow"], flags=locks.LIT, model=m)
host = w.cyl(0, 0, 0, 1, 1, 1, finish=PLAIN, flags=locks.LIT_DECOR, model=m)
w.light(host, sr.LIGHT_POINT, "", 1, 0, 1, kit.FIN["glow"])
w.emitter(part)
check(w.count() == 3 and len(w.tables()[sr.KEY_PARTS]) == 3,
      "locked, locked lit and locked light-host parts pass, a light and an emitter on them too, through the "
      "RowWriter's own API")

# ---------------------------------------------------------------------------------------------------- the real section
objs, consts, _ = sp.load_archive()
ctx = sp.Ctx(objs, consts)
records = below.layout_table(ctx)
error = None
with contextlib.redirect_stdout(io.StringIO()):   # the modules' warnings: their own suites report them
    try:
        fit = fitout.build(ctx, records)
    except ValueError as e:
        error = e
check(error is None, "the real fit-out writes no part its Writer refuses", error)
if error is None:
    rows = sr.reader(fit.w.tables()).decoded()
    parts = rows[sr.KEY_PARTS]
    hosts = {r[0] for k in (sr.KEY_LIGHTS, sr.KEY_EMITTERS) for r in rows[k]}
    loose = [i for i, r in enumerate(parts, 1) if locks.LOCKED not in r[COL["flags"]]]
    check(len(loose) == 0, "every real part is locked, a light's host too",
          [(i, parts[i - 1][COL["finish"]], parts[i - 1][COL["flags"]], fit.module_of(i)) for i in loose[:8]])
    print("parts %d, locked %d, unlocked %d (light hosts %d)" % (len(parts), len(parts) - len(loose), len(loose),
                                                                  len(hosts)))

print("ALL PASS" if not FAILS else "FAILED %d" % len(FAILS))
sys.exit(1 if FAILS else 0)
