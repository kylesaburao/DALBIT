#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_rows_compact.py (brief 43's part compaction) and seoul_rows_finish.py (the
finish keys' material and transparency): a join chain, gaps and seams kept apart, tones kept apart, a rotated join,
protected rows (named, a Seat, a gate's leaf), a flush inlay of another finish kept and one of the same finish
removed, glass never a container, a colliding row kept inside decor, a thin filler wedge kept, duplicates and
flags-only near duplicates, every reference remapped to the same row, range boundaries and their rows after, a zero
size row passed through, the input left unchanged, and the finish reader against Kit's and Context's sources. Prints
PASS or FAIL per check and a final line, and exits nonzero on a failure. Run from the repo root:
    python3 studio/context/tests/seoul_rows_compact_test.py
"""
import copy
import os
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)
import seoul_rows as SR  # noqa: E402
import seoul_rows_compact as C  # noqa: E402
import seoul_rows_finish as F  # noqa: E402

LUAU = runpy.run_path(os.path.join(CONTEXT, "seoul_plan_luau.py"), run_name="notmain")
FIN = F.Finishes()
CONCRETE = SR.FINISH_PALETTE + "Concrete"
BRASS = SR.FINISH_PALETTE + "Brass"
GLASS = SR.FINISH_PALETTE + "Glass"
TONE_A, TONE_B = CONCRETE + SR.FINISH_TONE_SEP + "1", CONCRETE + SR.FINISH_TONE_SEP + "2"
NAME = "Leaf"
results = []


def check(label, ok, detail=""):
    results.append(ok)
    print("%s %s%s" % ("PASS" if ok else "FAIL", label, "" if ok else ": " + str(detail)))


def spec(**kw):
    return C.Spec(normalise=LUAU["normalise"], digits=LUAU["DIGITS"], opaque=FIN.opaque, **kw)


def run(w, **kw):
    tables = w.tables()
    before = copy.deepcopy(tables)
    result = C.compact(tables, spec(**kw))
    check("input unchanged (%s)" % (kw or "default"), tables == before)
    return result, SR.reader(result.tables)


def writer():
    w = SR.RowWriter()
    return w, w.meta("house.test.a.001", "test", "a", "test"), w.meta("house.test.b.001", "test", "b", "test")


def test_join_chain():
    w, ma, mb = writer()
    for i, m in enumerate((ma, mb, mb)):
        w.box(i * 2.0, 0, 0, 2, 1, 1, finish=CONCRETE, meta=m, model=0)
    r, rd = run(w)
    p = rd.part(1) if rd.count() == 1 else None
    check("join chain: three touching boxes are one", rd.count() == 1 and r.stats.joined == 2, rd.count())
    check("join chain: spans all three, at the first's centre line, with its Meta",
          p is not None and p[C.SX] == 6 and p[C.CX] == 2 and p[C.META] == ma, p)


def test_gaps_and_seams():
    for label, gap in (("gap 0.02", 0.02), ("board seam 0.1", 0.1), ("overlap 0.02", -0.02)):
        w, ma, _ = writer()
        w.box(0, 0, 0, 2, 1, 1, finish=CONCRETE, meta=ma, model=0)
        w.box(2 + gap, 0, 0, 2, 1, 1, finish=CONCRETE, meta=ma, model=0)
        _, rd = run(w)
        check("%s: not joined" % label, rd.count() == 2, rd.count())
    w, ma, _ = writer()
    w.box(0, 0, 0, 2, 1, 1, finish=CONCRETE, meta=ma, model=0)
    w.box(2.009, 0, 0, 2, 1, 1, finish=CONCRETE, meta=ma, model=0)
    _, rd = run(w)
    check("gap 0.009: joined", rd.count() == 1, rd.count())
    w, ma, _ = writer()
    w.box(0, 0, 0, 2, 1, 1, finish=CONCRETE, meta=ma, model=0)
    w.box(2, 0, 0, 2, 1.5, 1, finish=CONCRETE, meta=ma, model=0)
    _, rd = run(w)
    check("different cross-section: not joined", rd.count() == 2, rd.count())


def test_tones_and_angles():
    w, ma, _ = writer()
    w.box(0, 0, 0, 2, 1, 1, finish=TONE_A, meta=ma, model=0)
    w.box(2, 0, 0, 2, 1, 1, finish=TONE_B, meta=ma, model=0)
    _, rd = run(w)
    check("different tone: not joined", rd.count() == 2, rd.count())
    w, ma, _ = writer()
    a = w.member(0, 0, 0, 3, 1.7320508, 0, 1, 1, finish=CONCRETE, meta=ma, model=0)
    w.member(3, 1.7320508, 0, 6, 3.4641016, 0, 1, 1, finish=CONCRETE, meta=ma, model=0)
    _, rd = run(w)
    p = rd.part(1)
    check("rotated (yaw 30) touching members: joined", rd.count() == 1 and abs(p[C.SX] - 6.928) < 0.002, p)
    check("rotated join keeps the first row's yaw", p[C.YAW] == w.part(a)[C.YAW], p)


def test_protected():
    w, ma, _ = writer()
    named = w.box(0, 0, 0, 2, 1, 1, finish=CONCRETE, meta=ma, model=0)
    w.box(2, 0, 0, 2, 1, 1, finish=CONCRETE, meta=ma, model=0)
    w.box(0, 0, 0, 1, 0.5, 0.5, finish=CONCRETE, meta=ma, model=0)  # hidden in the named row: the named row hides it
    inner = w.box(0, 10, 0, 1, 0.5, 0.5, finish=CONCRETE, meta=ma, model=0)
    w.box(0, 10, 0, 2, 1, 1, finish=CONCRETE, meta=ma, model=0)
    w.name(named, NAME)
    w.name(inner, NAME)
    r, rd = run(w)
    check("a named row is never joined or a container", rd.count() == 5 and r.stats.joined == 0, rd.count())
    check("a named row is never removed", r.stats.hidden == 0, r.stats)
    w, ma, _ = writer()
    w.box(0, 0, 0, 2, 1, 1, finish=CONCRETE, meta=ma, flags=SR.FLAG_SEAT, model=0)
    w.box(2, 0, 0, 2, 1, 1, finish=CONCRETE, meta=ma, flags=SR.FLAG_SEAT, model=0)
    r, rd = run(w)
    check("Seats are never joined", rd.count() == 2 and r.stats.protected.get(C.PROTECT_SEAT) == 2, r.stats)
    w, ma, _ = writer()
    gate = w.model("Gate")
    leaf = w.model("Leaf", parent=gate)
    carrier = w.box(9, 0, 0, 1, 1, 1, finish=CONCRETE, meta=ma, model=gate)
    w.box(0, 0, 0, 2, 1, 1, finish=CONCRETE, meta=ma, model=leaf)
    w.box(2, 0, 0, 2, 1, 1, finish=CONCRETE, meta=ma, model=leaf)
    w.gate(gate, 0, 0, 0, 4, 2, 0, 90, carrier, "Flush")
    r, rd = run(w)
    check("a gate's leaf (a sub-model) is never joined", rd.count() == 3 and r.stats.protected[C.PROTECT_MOVING] == 2,
          r.stats)
    w, ma, mb = writer()
    rig = w.model("Rig")
    w.box(0, 0, 0, 2, 1, 1, finish=CONCRETE, meta=ma, model=rig)
    w.box(2, 0, 0, 2, 1, 1, finish=CONCRETE, meta=ma, model=rig)
    w.box(0, 5, 0, 2, 1, 1, finish=CONCRETE, meta=mb, model=0)
    w.box(2, 5, 0, 2, 1, 1, finish=CONCRETE, meta=mb, model=0)
    r, rd = run(w, moving=(rig,), keep_components=frozenset(("b",)))
    check("moving models and kept components are never joined", rd.count() == 4, rd.count())


def test_hidden():
    w, ma, mb = writer()
    w.box(0, 0, 0, 10, 10, 2, finish=CONCRETE, meta=ma, model=0)
    w.box(2, 0, 0.95, 4, 0.2, 0.1, finish=BRASS, meta=mb, model=0)        # flush with the top, another finish
    w.box(-2, 0, 0.95, 4, 0.2, 0.1, finish=CONCRETE, meta=mb, model=0)    # flush with the top, the same finish
    w.box(0, 3, 0, 1, 1, 1, finish=BRASS, meta=mb, model=0)               # wholly inside
    r, rd = run(w)
    finishes = sorted(rd.part(i)[C.FINISH] for i in range(1, rd.count() + 1))
    check("flush inlay of another finish kept; flush same finish and buried rows removed",
          rd.count() == 2 and finishes == sorted((CONCRETE, BRASS)) and r.stats.hidden == 2, (rd.count(), finishes))
    w, ma, mb = writer()
    w.box(0, 0, 0, 10, 10, 2, finish=GLASS, meta=ma, model=0)
    w.box(0, 0, 0, 1, 1, 1, finish=CONCRETE, meta=mb, model=0)
    _, rd = run(w)
    check("glass is never a container", rd.count() == 2, rd.count())
    w, ma, mb = writer()
    w.box(0, 0, 0, 10, 10, 2, finish=CONCRETE, meta=ma, flags=SR.FLAG_DECOR, model=0)
    w.box(0, 0, 0, 1, 1, 1, finish=CONCRETE, meta=mb, model=0)
    _, rd = run(w)
    check("a colliding row inside a decor container is kept", rd.count() == 2, rd.count())
    w, ma, mb = writer()
    w.box(0, 0, 0, 10, 10, 2, finish=CONCRETE, meta=ma, model=0)
    w.box(0, 0, 0, 1, 1, 1, finish=BRASS, meta=mb, flags=SR.FLAG_DECOR, model=0)
    w.wedge(4.999, 0, 0, 1, 1, 0.008, 0, 90, 0, finish=BRASS, meta=mb, model=0)   # a mitre's filler at the face
    r, rd = run(w)
    check("decor inside a colliding container is removed; a thin filler wedge is kept",
          rd.count() == 2 and r.stats.hidden == 1, (rd.count(), r.stats.hidden))


def test_duplicates():
    w, ma, mb = writer()
    w.box(0, 0, 0, 1, 1, 1, finish=CONCRETE, meta=ma, model=0)
    w.box(0, 0, 0, 1, 1, 1, finish=CONCRETE, meta=mb, model=0)
    w.box(5, 0, 0, 1, 1, 1, finish=CONCRETE, meta=ma, model=0)
    w.box(5, 0, 0, 1, 1, 1, finish=CONCRETE, meta=ma, flags=SR.FLAG_DECOR, model=0)
    r, rd = run(w)
    check("an exact duplicate (Meta apart) is removed, the first kept",
          r.stats.duplicates == 1 and rd.part(1)[C.META] == ma, r.stats)
    check("a flags-only duplicate is left and counted", rd.count() == 3 and r.stats.near_duplicates == 1, r.stats)


def test_remap():
    w, ma, mb = writer()
    w.box(0, 0, 0, 1, 1, 1, finish=CONCRETE, meta=ma, model=0)
    w.box(0, 0, 0, 1, 1, 1, finish=CONCRETE, meta=ma, model=0)    # a duplicate: removed
    w.box(1, 0, 0, 1, 1, 1, finish=CONCRETE, meta=ma, model=0)    # joins row 1
    lit = w.box(9, 0, 0, 1, 1, 1, finish=BRASS, meta=mb, model=0)
    att = w.attach(lit, "A", 0, 0, 0)
    w.beam(lit, att, lit, att, 1, 1, 0, 1, False, True, BRASS, 0.5)
    w.name(lit, NAME)
    shown = w.box(20, 0, 0, 1, 1, 1, finish=BRASS, meta=mb, model=0)
    r, rd = run(w, extra_refs=(shown,))
    names = rd.decoded()[SR.KEY_PART_NAMES]
    beams = rd.decoded()[SR.KEY_BEAMS]
    moved = r.new_index[lit]
    check("references follow their row (PartNames, Attachments, Beams)",
          moved == 2 and names[0][0] == 2 and beams[0][0] == 2 and beams[0][2] == 2
          and rd.decoded()[SR.KEY_ATTACHMENTS][0][0] == 2, (moved, names, beams))
    check("the named row is unchanged", r.tables[SR.KEY_PARTS][moved - 1] == w.tables()[SR.KEY_PARTS][lit - 1])
    check("an extra reference survives and maps", r.new_index[shown] == 3, r.new_index)
    check("removed and joined rows map to 0", r.new_index[2] == 0 and r.new_index[3] == 0, r.new_index)


def test_ranges():
    w, ma, _ = writer()
    w.box(0, 0, 0, 2, 1, 1, finish=CONCRETE, meta=ma, model=0)
    w.box(2, 0, 0, 2, 1, 1, finish=CONCRETE, meta=ma, model=0)
    w.box(4, 0, 0, 2, 1, 1, finish=CONCRETE, meta=ma, model=0)
    w.box(6, 0, 0, 2, 1, 1, finish=CONCRETE, meta=ma, model=0)
    r, rd = run(w, ranges=((1, 2), (3, 4), (5, 4)))
    check("joins stop at a range boundary", rd.count() == 2, rd.count())
    check("ranges after, the empty one empty", r.ranges == [(1, 1), (2, 2), (3, 2)], r.ranges)


def test_zero_size():
    w, ma, _ = writer()
    w.box(0, 0, 0, 2, 1, 1, finish=CONCRETE, meta=ma, model=0)
    w.box(2, 0, 0, 2, 1, 1, finish=CONCRETE, meta=ma, model=0)
    tables = w.tables()
    tables[SR.KEY_PARTS].append(list(tables[SR.KEY_PARTS][0]))
    tables[SR.KEY_PARTS][-1][C.SX] = 0
    r = C.compact(tables, spec())
    check("a zero size row is passed through as it is",
          len(r.tables[SR.KEY_PARTS]) == 2 and r.tables[SR.KEY_PARTS][-1] == tables[SR.KEY_PARTS][-1]
          and r.stats.protected.get(C.PROTECT_SIZE) == 1, r.tables[SR.KEY_PARTS])


def test_finishes():
    check("finish: Concrete (toned) is opaque", FIN.opaque(TONE_A))
    check("finish: Glass is not", not FIN.opaque(GLASS))
    for key in ("P:Glow", "P:Invisible", "P:Water", "F:TowerGlass", "K:SeoulTowers.TowerWhite"):
        check("finish: %s is not opaque" % key, not FIN.opaque(key), FIN.swatch(key))
    for key in ("F:SlabEdge", "K:SeoulTowers.LiftDoor", BRASS):
        check("finish: %s is opaque" % key, FIN.opaque(key), FIN.swatch(key))
    try:
        FIN.swatch("P:NoSuchFinish")
        check("finish: an unknown entry raises", False)
    except ValueError:
        check("finish: an unknown entry raises", True)


for test in (test_join_chain, test_gaps_and_seams, test_tones_and_angles, test_protected, test_hidden,
             test_duplicates, test_remap, test_ranges, test_zero_size, test_finishes):
    test()
failed = results.count(False)
print("%s: %d checks, %d failed" % ("ALL PASS" if failed == 0 else "FAILED", len(results), failed))
sys.exit(1 if failed else 0)
