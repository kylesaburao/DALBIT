#!/usr/bin/env python3
"""The oracle for seoul-roof's lattice lines (package P12): the Python Shell's seats as inputs, then per lobe what
seoul_roof_lattice gives for them (the bounds, the foci, both rib families, their crossings and the shingle courses'
pencils), each rib's run (Builder.span's s0 and s1, the input to the kept crossings), the kept crossings with their
NODE numbers and the skipped count (Builder.lobe's rule, seoul_roof_ribs_layout.py:904-912), and raised() over a grid
of cells, for the Rust parity test (tools/rs/seoul-roof/tests/lattice_oracle.rs).

It loads the archive and the seoul modules (a medium run: one inputs(ctx), a ribs Builder for the spans; no lattice
build, no rows). Floats are written by json as repr (round-trip exact; the test parses them with float_roundtrip).

Run: python3 -E -B tools/rs/seoul-roof/oracle/dump_lattice.py <repo> <out.json>
(-E, not -I: skygarden_plan.py, which the seoul modules load, imports numpy from the user's site-packages, which -I
leaves out; -B writes no bytecode into the repo)
Then: SEOUL_ORACLE_LATTICE=<out.json> cargo test -p seoul-roof --test lattice_oracle -- --nocapture
(without the variable the test reads tests/fixtures/lattice.json, a copy of this output; it is under 1 MB whole)

After a new dump, copy it into tests/fixtures/lattice.json, then record the inputs it was dumped from:
SEOUL_ORACLE_RECORD=1 cargo test -p seoul-roof --test lattice_oracle
(rewrites tests/fixtures/lattice.inputs; the seats are the dump's, so the test names no repo inputs and the fixture is
never stale.)
"""
import json
import math
import os
import runpy
import sys

RAISED_CELLS = range(-8, 24)   # raised(i, j, ...) for i and j over these, negatives included


def pt(p):
    return {"x": p[0], "y": p[1]}


def ref(b):
    return {"kind": b[0], "key": b[1]}


def line(ln):
    return {"lobe": ln.lobe, "tower": ln.tower, "index": ln.index, "a": pt(ln.a), "b": pt(ln.b),
            "start": ref(ln.start), "end": ref(ln.end)}


def main():
    repo, out = sys.argv[1], sys.argv[2]
    ctxdir = os.path.join(repo, "studio", "context")
    sys.path.insert(0, ctxdir)
    plan = runpy.run_path(os.path.join(ctxdir, "seoul_plan.py"), run_name="notmain")
    objects, constants, _ = plan["load_archive"]()
    ctx = plan["Ctx"](objects, constants)
    import seoul_roof as roof
    import seoul_roof_dims as dims
    import seoul_roof_lattice as lattice
    import seoul_roof_ribs_layout as layout

    ins = roof.inputs(ctx)
    sh = ins.shell
    seats = []
    for i, s in enumerate(sh.seats):
        assert s.spine_start is None, "no seat carries a spine_start"
        truss, (w, h) = ins.trusses[i], ins.spine_section[i]
        assert truss.angle == s.spine_angle, "the spine bearing is the truss's angle"
        band = (s.deck_z - h, s.deck_z + dims.skin_up())
        records = roof.band_members(ins.towers[i], band[0], band[1])
        members = [{"id": "", "a": pt(m[0]), "b": pt(m[1]), "z0": r.z0, "z1": r.z1, "out": pt(m[2])}
                   for m, r in zip(s.members, records)]
        seats.append({
            "key": s.key, "truss": {"angle": truss.angle, "z": truss.z, "w": truss.w, "h": truss.h},
            "spine_section": {"w": w, "h": h}, "spring": pt(ins.spine_springs[i]),
            "spring_z": roof.spring_z(ctx, truss, (w, h)), "deck_z": s.deck_z,
            "face": [pt(p) for p in s.face], "edge": [{"p": pt(p), "source": "Bridge"} for p in s.edge],
            "members": members})
    p = sh.params
    builder = layout.Builder(sh, dims, [(float(w), float(h)) for w, h in ins.spine_section])
    n = len(sh.edges)
    ribs = lattice.ribs(sh, dims.EDGE_SAMPLES)
    courses = lattice.courses(sh, dims.COURSE_DIV, dims.EDGE_SAMPLES)
    lobes = []
    for k, (firsts, seconds) in enumerate(ribs):
        rib_lines = [[builder.rib_line(k, fam, ln) for ln in lines]
                     for fam, lines in ((layout.FIRST, firsts), (layout.SECOND, seconds))]
        spans = [[builder.span(r)[:2] for r in fam] for fam in rib_lines]
        nodes = lattice.crossings(k, firsts, seconds)
        kept, skipped = [], 0
        for node in nodes:
            a, b = rib_lines[layout.FIRST][node.first], rib_lines[layout.SECOND][node.second]
            sa, sb = math.dist(a.line.a, node.xy), math.dist(b.line.a, node.xy)
            (a0, a1), (b0, b1) = spans[layout.FIRST][node.first], spans[layout.SECOND][node.second]
            if a0 < sa < a1 and b0 < sb < b1:
                kept.append({"number": len(kept) + 1, "first": node.first, "second": node.second, "sa": sa, "sb": sb})
            else:
                skipped += 1
        lobes.append({
            "bounds": [{"a": pt(b.a), "b": pt(b.b), "kind": b.kind, "key": b.key}
                       for b in lattice.lobe_bounds(sh, k, dims.EDGE_SAMPLES)],
            "foci": [pt(lattice.focus(sh, k)), pt(lattice.focus(sh, (k + 1) % n))],
            "families": [[line(ln) for ln in firsts], [line(ln) for ln in seconds]],
            "courses": [[line(ln) for ln in fam] for fam in courses[k]],
            "crossings": [{"first": c.first, "second": c.second, "xy": pt(c.xy)} for c in nodes],
            "spans": [[{"s0": s0, "s1": s1} for s0, s1 in fam] for fam in spans],
            "kept": kept, "skipped": skipped})
    tile = (dims.TILE_A, dims.TILE_B, dims.TILE_MOD)
    dump = {
        "root": pt(sh.root), "params": {f: getattr(p, f) for f in p._fields}, "seats": seats,
        "edge_samples": dims.EDGE_SAMPLES, "course_div": dims.COURSE_DIV,
        "rib_step": lattice.rib_step(p), "course_step": lattice.rib_step(p) / dims.COURSE_DIV,
        "kinds": {"spine": lattice.SPINE_KIND, "tower": lattice.TOWER_KIND, "mouth": lattice.MOUTH_KIND,
                  "return": lattice.RETURN_KIND},
        "lobes": lobes,
        "tile": list(tile),
        "raised": [[i, j, lattice.raised(i, j, *tile)] for i in RAISED_CELLS for j in RAISED_CELLS],
    }
    with open(out, "w", encoding="utf-8") as f:
        json.dump(dump, f, separators=(",", ":"))
        f.write("\n")


if __name__ == "__main__":
    main()
