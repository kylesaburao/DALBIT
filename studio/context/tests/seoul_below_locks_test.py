#!/usr/bin/env python3
"""Offline test of studio/context/seoul_below_locks.py (the Below's structural locks, docs/ops/gates.md "Structural
lock"), and the real section through it. Checks:
- the flag table: LIT_ENTRIES are exactly the Neon Kit.Palette entries (KitPalette.luau), so a lit finish can't be
  locked by a stale list nor a plain one left editable; required_flags gives LOCKED for a plain finish (a tone suffix
  included) and for planting (lawn, bark, foliage), and none for a lit finish or a light's host;
- the Writer refuses what would stay selectable: a plain part written without LOCKED and given no light makes close()
  raise; a light or emitter on a locked part raises at once; a locked part, an editable-finish part and a plain part
  that then gets its light all pass;
- the real Below fit-out (seoul_below_fitout.build on the archive's layout, which closes its Writer, so one unlocked
  plain part raises there), read back from its rows alone: every part is locked, in an editable finish, or carries a
  light or emitter. Prints the parts, locked and unlocked, and the unlocked ones by finish.
Exits nonzero on a failure. Run from the repo root:
    python3 studio/context/tests/seoul_below_locks_test.py
"""
import collections
import contextlib
import io
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_below as below  # noqa: E402
import seoul_below_fitout as fitout  # noqa: E402
import seoul_below_kit as kit  # noqa: E402
import seoul_below_locks as locks  # noqa: E402
import seoul_plan as sp  # noqa: E402
import seoul_rows as sr  # noqa: E402

PALETTE = os.path.join(REPO, "studio", "services", "ReplicatedStorage", "DalbitShared", "KitPalette.luau")
ENTRY = re.compile(r"^\s*(\w+)\s*=\s*\{\s*M\.(\w+)", re.M)   # a Palette entry: its name and material
NEON = "Neon"
PLAIN = kit.FIN["steel"]          # a finish that gives no light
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
with open(PALETTE) as fh:
    materials = dict(ENTRY.findall(fh.read()))
neon = sorted(name for name, mat in materials.items() if mat == NEON)
check(sorted(locks.LIT_ENTRIES) == neon, "LIT_ENTRIES are the Neon Palette entries", (locks.LIT_ENTRIES, neon))
PLANTING = ("Lawn", "Bark", "Foliage")   # the Palette's planting entries, which lock as any part does
check(all(e in materials for e in PLANTING), "the planting entries are Palette entries", PLANTING)
check(all(locks.required_flags(sr.FINISH_PALETTE + e) == locks.LOCKED for e in PLANTING),
      "planting (Lawn, Bark, Foliage) requires LOCKED, so it can't stay selectable",
      [e for e in PLANTING if locks.required_flags(sr.FINISH_PALETTE + e) != locks.LOCKED])
check(locks.required_flags(PLAIN) == locks.LOCKED and locks.required_flags(PLAIN + sr.FINISH_TONE_SEP + "2")
      == locks.LOCKED, "a plain finish (toned too) requires LOCKED")
check(locks.required_flags(kit.FIN["glow"]) == "" and locks.required_flags(kit.FIN["exit"]) == "",
      "a lit finish (Glow, ExitGreen) requires nothing")
check(locks.required_flags(PLAIN, carries_light=True) == "", "a light's host requires nothing")
check(all(locks.LOCKED in f for f in (locks.LOCKED, locks.DECOR_LOCKED, locks.TRIM_LOCKED))
      and all(locks.LOCKED not in f for f in (locks.LIT, locks.LIT_DECOR)), "the locked sets lock, the lit sets don't")

# ---------------------------------------------------------------------------------------------------- the Writer
w, m = writer()
w.box(0, 0, 0, 1, 1, 1, finish=PLAIN, model=m)
check(raises(w.close), "a plain part without LOCKED and without a light is refused at close")
w, m = writer()
w.box(0, 0, 0, 1, 1, 1, finish=PLAIN, flags=sr.FLAG_DECOR, model=m)
w.member(0, 0, 0, 1, 0, 0, 1, 1, finish=PLAIN, model=m)
check(len(w.held()) == 2 and raises(w.close), "box and member parts with decor flags only are held and refused")
w, m = writer()
part = w.box(0, 0, 0, 1, 1, 1, finish=PLAIN, flags=locks.LOCKED, model=m)
check(raises(lambda: w.light(part, sr.LIGHT_POINT, "", 1, 0, 1, kit.FIN["glow"])), "a light on a locked part is refused")
check(raises(lambda: w.emitter(part)), "an emitter on a locked part is refused")
w, m = writer()
w.box(0, 0, 0, 1, 1, 1, finish=PLAIN, flags=locks.DECOR_LOCKED, model=m)
w.wedge(0, 0, 0, 1, 1, 1, finish=kit.FIN["glow"], flags=locks.LIT, model=m)
host = w.cyl(0, 0, 0, 1, 1, 1, finish=PLAIN, flags=locks.LIT_DECOR, model=m)
w.light(host, sr.LIGHT_POINT, "", 1, 0, 1, kit.FIN["glow"])
check(not raises(w.close) and len(w.held()) == 0, "locked, lit-finish and light-host parts pass")
check(w.count() == 3 and len(w.tables()[sr.KEY_PARTS]) == 3, "the Writer passes the RowWriter's own API through")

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
check(error is None, "the real fit-out closes its Writer with no part left unlocked", error)
if error is None:
    rows = sr.reader(fit.w.tables()).decoded()
    parts = rows[sr.KEY_PARTS]
    hosts = {r[0] for k in (sr.KEY_LIGHTS, sr.KEY_EMITTERS) for r in rows[k]}
    locked = [i for i, r in enumerate(parts, 1) if locks.LOCKED in r[COL["flags"]]]
    loose = [i for i, r in enumerate(parts, 1) if locks.LOCKED not in r[COL["flags"]]
             and not locks.is_editable(r[COL["finish"]]) and i not in hosts]
    check(len(loose) == 0, "every real part is locked, in an editable finish or a light's host",
          [(i, parts[i - 1][COL["finish"]], parts[i - 1][COL["flags"]], fit.module_of(i)) for i in loose[:8]])
    lit_locked = [i for i in hosts if locks.LOCKED in parts[i - 1][COL["flags"]]]
    check(len(lit_locked) == 0, "no real light's host is locked", lit_locked[:8])
    by = collections.Counter(parts[i - 1][COL["finish"]].split(sr.FINISH_TONE_SEP)[0]
                             for i in range(1, len(parts) + 1) if locks.LOCKED not in parts[i - 1][COL["flags"]])
    print("parts %d, locked %d, unlocked %d (%s)" % (len(parts), len(locked), len(parts) - len(locked),
                                                     ", ".join("%s %d" % kv for kv in sorted(by.items()))))

print("ALL PASS" if not FAILS else "FAILED %d" % len(FAILS))
sys.exit(1 if FAILS else 0)
