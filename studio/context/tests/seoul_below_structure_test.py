#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_below_structure.py (brief 42, s5's structure: the perimeter footing's
segments and lintels, the columns, the dock hall's sumps), built from the real layout: the archive's ctx (seoul_plan),
seoul_below.layout_table's records, the corridor module's rows into the same RowWriter first, then the structure's.
Checks every record built, every finish a basement Palette entry, every flag known and every solid structural, every
part with a Meta (the footing's the archive's id, the others house ids placed on their records), no two solid
structure parts overlapping (kit.overlaps), every part inside its record's envelope (a segment's, column's or sump's
rect; a lintel's annular sector), no structure solid overlapping a corridor solid, nothing of it inside any corridor's
clear inside (its clear width from the floor to its roof's top), a lintel over every corridor crossing the footing,
each sump's Grate cover flush with its floor, every model at most about 1,000 parts; prints the parts per record kind.
Exits nonzero on a failure. Run from the repo root:
    python3 studio/context/tests/seoul_below_structure_test.py
"""
import contextlib
import io
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_below as below  # noqa: E402
import seoul_below_corridor as corridor  # noqa: E402
import seoul_below_kit as kit  # noqa: E402
import seoul_below_structure as st  # noqa: E402
import seoul_plan as sp  # noqa: E402
import seoul_rows as sr  # noqa: E402

TOL = 1e-4  # why: a trapezoid's corners land on its record's edges to float rounding
MODEL_MAX = 1000  # why: the contract's "at most about 1,000 parts" a model
SHOW = 6  # why: offending items a FAIL line lists
STEP = 1.0  # why: a corridor's axis is sampled every stud for its crossings of the footing's ring
COL = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}  # a decoded Parts row's fields by name
results = []


def check(label, ok, detail=""):
    results.append(ok)
    print("%s %s%s" % ("PASS" if ok else "FAIL", label, "" if ok else ": " + str(detail)[:600]))


def span(b):
    return range(b.first, b.last + 1)


def harness():
    """The archive ctx, the real layout's records, and the corridor's then the structure's rows in one writer."""
    objs, consts, _ = sp.load_archive()
    ctx = sp.Ctx(objs, consts)
    T = below.layout_table(ctx)
    w = sr.RowWriter()
    quiet = io.StringIO()   # the corridor's warnings: its own suite reports them
    with contextlib.redirect_stdout(quiet), contextlib.redirect_stderr(quiet):
        corridor.build(ctx, T, w, kit)
    cor = (1, w.count())
    built = st.emit(ctx, T, w, kit)
    return ctx, T, sr.reader(w.tables()), cor, built


# ---------------------------------------------------------------------------------------------------- envelopes
def _local(rec, p):
    c, s = math.cos(math.radians(rec["yaw"])), math.sin(math.radians(rec["yaw"]))
    dx, dy = p[0] - rec["cx"], p[1] - rec["cy"]
    return dx * c + dy * s, -dx * s + dy * c


def in_rect(rec, p):
    u, v = _local(rec, p)
    return (abs(u) <= rec["w"] / 2 + TOL and abs(v) <= rec["d"] / 2 + TOL
            and rec["z0"] - TOL <= p[2] <= rec["z1"] + TOL)


def in_sector(rg, rec, widest, p):
    """Inside the lintel's sector: its angle within the half angle, its radius between the inner chord's bow (no
    chord wider than the widest segment) and the outer circle, its height in z0..z1."""
    mid, half = st.sector(rg, rec)
    dx, dy = p[0] - rg.ox, p[1] - rg.oy
    r = math.hypot(dx, dy)
    off = abs((math.degrees(math.atan2(dy, dx)) - mid + 180.0) % 360.0 - 180.0)
    return (off <= half + math.degrees(TOL / rg.r0) and rg.r0 * math.cos(math.radians(widest)) - TOL <= r
            <= rg.r1 + TOL and rec["z0"] - TOL <= p[2] <= rec["z1"] + TOL)


def outside(r, built, rg, widest):
    bad = []
    for b in built:
        for i in span(b):
            pts = r.corners(i)
            ok = (all(in_sector(rg, b.record, widest, p) for p in pts) if b.kind == st.KIND_LINTEL
                  else all(in_rect(b.record, p) for p in pts))
            if not ok:
                bad.append((b.kind, b.record.get("name"), i))
                break
    return bad


# ---------------------------------------------------------------------------------------------------- per part
def part_checks(r, built, rg):
    rows = {i: r.part(i) for b in built for i in span(b)}
    pre = sr.FINISH_PALETTE
    fins = sorted({row[COL["finish"]] for row in rows.values()})
    bad = [f for f in fins if not (sr.is_finish(f) and f.startswith(pre)
                                   and f.split(sr.FINISH_TONE_SEP)[0][len(pre):] in kit.PALETTE_OK)]
    check("every finish a basement Palette entry (%s)" % ", ".join(fins), not bad, bad[:SHOW])
    flags = [i for i, row in rows.items() if not set(row[COL["flags"]]) <= set(sr.FLAGS)
             or (sr.FLAG_DECOR not in row[COL["flags"]] and sr.FLAG_STRUCTURAL not in row[COL["flags"]])]
    check("every flag known, every solid part structural", not flags, flags[:SHOW])
    roles = {st.KIND_LINTEL: st.ROLE_LINTEL, st.KIND_COLUMN: st.ROLE_COLUMN, st.KIND_SUMP: st.ROLE_SUMP}
    bad = []
    for b in built:
        for i in span(b):
            m = r.part(i)[COL["meta"]]
            meta = r.meta(m) if m > 0 else {}
            src, placement = meta.get("source_id"), meta.get("placement")
            if b.kind == st.KIND_FOOTING:
                ok = src == rg.source_id
            else:
                ok = src is not None and src.startswith(kit.hid(roles[b.kind], 0)[:-3]) \
                    and placement == b.record["name"]
            if not ok:
                bad.append((b.kind, i, src, placement))
    check("every part a Meta: the footing %s, the rest house ids placed on their records" % rg.source_id, not bad,
          bad[:SHOW])
    return rows


def model_checks(r, built):
    per = {}
    for b in built:
        for i in span(b):
            m = r.part(i)[COL["model"]]
            per[m] = per.get(m, 0) + 1
    check("every structure model at most %d parts" % MODEL_MAX, all(n <= MODEL_MAX for n in per.values()), per)


# ---------------------------------------------------------------------------------------------------- the corridors
def corridor_rows(ctx, T):
    """{name: (Chord, clear-inside row)}: each corridor's clear width from its floor to its roof's top, as a box
    row over the u range every layer covers (corridor.clear_box)."""
    d = corridor.dims(ctx, kit)
    tw = sr.RowWriter()
    out = {}
    for name, ch in corridor.chords(T, d).items():
        lo, hi = corridor.clear_box(ch, d)[:2]
        top = corridor.envelope(ch, d).z1
        x, y = ch.pt((lo + hi) / 2, 0.0)
        i = tw.box(x, y, (ch.z + top) / 2, hi - lo, ch.W, top - ch.z, ch.yaw, finish=kit.FIN["wall"], model=0)
        out[name] = (ch, tw.part(i))
    return out


def corridor_checks(ctx, T, r, cor, built, rg):
    mine = [i for b in built for i in span(b)]
    rows = [r.part(i) for i in range(cor[0], cor[1] + 1)] + [r.part(i) for i in mine]
    n_cor = cor[1] - cor[0] + 1
    hits = [(i, mine[j - n_cor - 1], round(dp, 3)) for i, j, dp in kit.overlaps(rows) if i <= n_cor < j]
    check("no structure solid overlaps a corridor solid (%d corridor parts)" % n_cor, not hits, hits[:SHOW])
    clear = corridor_rows(ctx, T)
    bad = []
    for name, (_, box) in clear.items():
        for i in mine:
            row = list(r.part(i))
            row[COL["flags"]] = ""           # decor counts here too: nothing of it in the walking space
            if kit.overlaps([box, row]):
                bad.append((name, i))
    check("nothing of the structure inside a corridor's clear inside (%d corridors)" % len(clear), not bad,
          bad[:SHOW])
    lintels = [b.record for b in built if b.kind == st.KIND_LINTEL]
    footing = T[st.STRUCTURE][st.FOOTING]
    z0, z1 = min(f["z0"] for f in footing), max(f["z1"] for f in footing)
    crossing, missing = set(), []
    for name, (ch, box) in clear.items():
        top = ch.z + box[COL["sz"]]
        if top <= z0 or ch.z >= z1:
            continue
        for k in range(int(ch.L / STEP) + 1):
            x, y = ch.pt(k * STEP, 0.0)
            if rg.r0 <= math.hypot(x - rg.ox, y - rg.oy) <= rg.r1:
                crossing.add(name)
                a = math.degrees(math.atan2(y - rg.oy, x - rg.ox))
                if not any(abs((a - m + 180.0) % 360.0 - 180.0) <= h for m, h in (st.sector(rg, li) for li in lintels)):
                    missing.append((name, round(a, 2)))
    check("a lintel over every corridor crossing the footing (%s)" % ", ".join(sorted(crossing)),
          len(crossing) > 0 and not missing, missing[:SHOW])


# ---------------------------------------------------------------------------------------------------- main
def main():
    ctx, T, r, cor, built = harness()
    rg = st.ring(ctx)
    S = T[st.STRUCTURE]
    by = {k: [b for b in built if b.kind == k] for k in (st.KIND_FOOTING, st.KIND_LINTEL, st.KIND_COLUMN,
                                                         st.KIND_SUMP)}
    sumps = st.dock_sumps(T)
    want = {st.KIND_FOOTING: len(S[st.FOOTING]), st.KIND_LINTEL: len(S[st.LINTELS]),
            st.KIND_COLUMN: len(S[st.COLUMNS]), st.KIND_SUMP: len(sumps)}
    got = {k: len(v) for k, v in by.items()}
    check("every record built, each with parts (%s)" % got,
          got == want and len(sumps) > 0 and all(b.last >= b.first for b in built), (got, want))
    rows = part_checks(r, built, rg)
    ov = kit.overlaps(list(rows.values()))
    keys = list(rows)
    check("no two solid structure parts overlap", not ov, [(keys[i - 1], keys[j - 1], round(d, 3))
                                                           for i, j, d in ov[:SHOW]])
    widest = max(st.segment_half(rg, f) for f in S[st.FOOTING])
    bad = outside(r, built, rg, widest)
    check("every part inside its record's envelope", not bad, bad[:SHOW])
    flush = []
    for b in by[st.KIND_SUMP]:
        tops = [max(p[2] for p in r.corners(i)) for i in span(b) if r.part(i)[COL["finish"]] == kit.FIN["grate"]]
        if len(tops) != 1 or abs(tops[0] - b.record["z1"]) > TOL:
            flush.append((b.record["name"], tops))
    check("each sump's Grate cover flush with its floor", not flush, flush)
    model_checks(r, built)
    corridor_checks(ctx, T, r, cor, built, rg)
    print("%-8s %8s %8s" % ("kind", "records", "parts"))
    total = 0
    for k, bs in by.items():
        n = sum(b.last - b.first + 1 for b in bs)
        total += n
        print("%-8s %8d %8d" % (k, len(bs), n))
    mine = {i for b in built for i in span(b)}
    lights = sum(1 for lt in r.decoded()[sr.KEY_LIGHTS] if lt[0] in mine)
    print("%-8s %8d %8d   lights %d" % ("all", len(built), total, lights))
    failed = results.count(False)
    print("%s: %d checks, %d failed" % ("FAIL" if failed else "PASS", len(results), failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
