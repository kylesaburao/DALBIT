#!/usr/bin/env python3
"""The oracle for seoul-roof's rib parts, node groups and diamond cross pieces (package P14): the Python lattice laid
whole (Builder.lobe for the three lobes, then the resolve pass, then the fin holes), with every run's frames, draw-backs
and end stops and the parts it emitted, every node with the frames it read, every cross piece's try, the counts at
three points and the station joints, for the Rust parity test (tools/rs/seoul-roof/tests/ribparts_oracle.rs).

What it writes:
- the Shell's seats and params as dump_ribframes.py writes them (so the Rust test builds the same Shell), the values
  the parts read and the members' stand-in boxes;
- the members' real rows, the `structure` keep-outs the spines and edges reserve: seoul_roof_spines.build_curves on the
  shipped spine curves and seoul_roof_edges.emit under decision 1 (no fin holes, as dump_edges.py makes them), each
  part row with its Meta component and its model's name;
- per run, in Builder.run's call order: the rib, the run's ends and faces, its stations and centred frames (with b), and
  when it was laid (not moved on by past_end) its draw-backs, each end's stop (every _stop call, the fill and its
  draw-back), the pieces after its ends were cut (`full`), the pieces as emitted, and the parts emit appended;
- per node (Builder.node): its number, its two ribs, the crossing, the frames node_depth read, its top depth and parts,
  or that it was left out;
- per cross piece try (seoul_roof_ribs_cross._piece): its lobe, rib, neighbour, point and bearing, the index it took
  and what came of it (built, left out, or no diamond to fill);
- the counts (Builder.counts) and the parts by component, and the station joints (seoul_roof_ribs._stations on the
  parts as they stand), before the resolve pass, after it and after the fin holes; Rust has no fin holes (decision 1),
  so its figure is the one after the resolve pass.

Run (it loads the archive and the seoul modules and lays the whole lattice, a medium run):
    python3 -I tools/rs/seoul-roof/oracle/dump_ribparts.py <repo> <out.json>
(it adds the user's site-packages, which -I leaves out, for the numpy skygarden_plan.py imports, and writes no
bytecode). The tests read the shape sample_ribparts.py writes: tests/fixtures/ribparts.json, its committed sample (the
full dump is about 18 MB), or a whole sample of a dump (sample_ribparts.py <out.json> <whole.json> 1 1) named by
SEOUL_ORACLE_RIBPARTS=<whole.json> cargo test -p seoul-roof --test ribparts_oracle --test ribparts_lattice -- --nocapture
After a new dump, sample it into the fixture, then record the inputs it was dumped from:
SEOUL_ORACLE_RECORD=1 cargo test -p seoul-roof --test ribparts_oracle
Floats are written by json as repr (round-trip exact).
"""
import json
import os
import re
import runpy
import site
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import dump_ribframes as rf  # noqa: E402  (the seats' and faces' shapes, one home)

STATIONS = re.compile(r"\((\d+) stations, worst ([0-9.]+)")


def v3(p):
    return [p[0], p[1], p[2]]


def frame(f):
    return {"o": v3(f.o), "t": v3(f.t), "up": v3(f.up), "b": v3(f.b), "length": f.length}


def piece(pc):
    return None if pc is None else [pc.lo, pc.hi]


def plane(pl):
    return None if pl is None else {"q": v3(pl.q), "m": v3(pl.m)}


def part(p):
    return {"shape": p.shape, "c": v3(p.c), "size": [p.sx, p.sy, p.sz], "ex": v3(p.ex), "ey": v3(p.ey),
            "finish": p.finish, "flags": p.flags, "component": p.component, "sid": p.sid}


def stop(got, landed):
    if got is None:
        return {"stop": None, "landed": landed}
    return {"stop": {"s": got.s, "across": got.across, "far": got.far, "fill": got.fill, "met": plane(got.met)},
            "landed": landed}


def rows_with_models(w):
    """Each part row of a writer with its Meta component and its model's name."""
    d = w.decoded()
    meta, models = d["Meta"], d["Models"]
    out = []
    for row in d["Parts"]:
        m = meta[row[11] - 1] if row[11] != 0 else None
        out.append({"row": row[:10], "component": "" if m is None else m[2],
                    "model": "" if row[13] == 0 else models[row[13] - 1][0]})
    return out


def snapshot(b, ribs, layout, rows_mod, resolve):
    """The counts, the parts by component and the station joints of the Builder's parts as they stand."""
    prs = [layout.part_row(p) for p in b.parts]
    read = resolve._Read(prs, [rows_mod.corners(r) for r in prs], [p.sid for p in b.parts],
                         [p.component for p in b.parts])
    checks, _ = ribs._stations(read, b.sh, b.sz.w * ribs.STATION_REACH_SHARE)
    got = STATIONS.search(checks[0][1])
    by = {}
    for p in b.parts:
        by[p.component] = by.get(p.component, 0) + 1
    return {"counts": dict(b.counts), "components": by, "parts": len(b.parts),
            "stations": int(got.group(1)), "station_worst": float(got.group(2))}


def structure_rows(roof, dims, ins, sh):
    """The spines' and edges' rows (module docstring)."""
    import seoul_roof_edges as edges
    import seoul_roof_fin_holes as fin_holes
    import seoul_roof_spines as spines
    import seoul_rows as rows_mod
    curves = roof.spine_curves_of(ins)
    ws = rows_mod.RowWriter()
    spines.build_curves(ws, sh, dims, curves)
    we = rows_mod.RowWriter()
    keep = (fin_holes.of, fin_holes.cut)
    fin_holes.of, fin_holes.cut = rf_no_holes, rf_keep_all
    try:
        edges.emit(we, sh, dims, curves, edges.wall_shoes())
    finally:
        fin_holes.of, fin_holes.cut = keep
    return {"spines": rows_with_models(ws), "edges": rows_with_models(we)}


class _NoHoles:
    """Decision 1's fin holes: none (dump_edges.py's)."""

    def trim(self, poly, z0, z1):
        return [list(poly)]

    def trim_segment(self, seg, z0, z1):
        return [seg]


def rf_no_holes(shell, samples):
    return _NoHoles()


def rf_keep_all(holes, parts, corners_of):
    return list(parts), []


def main():
    repo, out = sys.argv[1], sys.argv[2]
    user_site = site.getusersitepackages()
    if user_site not in sys.path:
        sys.path.append(user_site)
    ctxdir = os.path.join(repo, "studio", "context")
    sys.path.insert(0, ctxdir)
    plan = runpy.run_path(os.path.join(ctxdir, "seoul_plan.py"), run_name="notmain")
    objects, constants, _ = plan["load_archive"]()
    ctx = plan["Ctx"](objects, constants)
    import seoul_roof as roof
    import seoul_roof_dims as dims
    import seoul_roof_fin_holes as fin_holes
    import seoul_roof_lattice as lattice
    import seoul_roof_ribs as ribs
    import seoul_roof_ribs_cross as cross
    import seoul_roof_ribs_layout as layout
    import seoul_roof_ribs_resolve as resolve
    import seoul_roof_ribs_stations as stations
    import seoul_rows as rows_mod

    ins = roof.inputs(ctx)
    sh = ins.shell
    structure = structure_rows(roof, dims, ins, sh)
    spines = [(float(w), float(h)) for w, h in ins.spine_section]
    b = layout.Builder(sh, dims, spines)

    runs, nodes, tries, stack = [], [], [], []
    lay_run, lay_stations, lay_end_at, lay_emit = (layout.Builder.run, stations.stations, layout.Builder.end_at,
                                                   layout.Builder.emit)
    lay_stop, lay_fill, lay_node, lay_piece = layout._stop, layout.Builder.fill, layout.Builder.node, cross._piece

    def run(self, r, run_, again=True):
        rec = {"lobe": r.lobe, "family": r.family, "index": r.index, "again": again, "a": run_.a, "b": run_.b,
               "start": rf.face(run_.start.face), "end": rf.face(run_.end.face),
               "inner": sorted([s, n] for s, n in run_.stations if run_.a < s < run_.b),
               "ss": None, "at": None, "frames": None, "ends": [], "full": None, "emit": None}
        runs.append(rec)
        stack.append(rec)
        try:
            return lay_run(self, r, run_, again)
        finally:
            stack.pop()

    def stations_rec(sh_, r, run_, inner, sz):
        ss, at = lay_stations(sh_, r, run_, inner, sz)
        frames = layout._centred([layout._frame(sh_, layout._xy(r, s0), layout._xy(r, s1))
                                  for s0, s1 in zip(ss, ss[1:])], sz.h)
        stack[-1].update({"ss": list(ss), "at": sorted([n, i] for n, i in at.items()),
                          "frames": [frame(f) for f in frames]})
        return ss, at

    def end_at(self, pieces, face_, high, r, sid, owner, extras, face_joints):
        rec = {"high": high, "kind": face_.kind, "key": face_.key, "before": [piece(p) for p in pieces],
               "stops": [], "fills": []}
        stack[-1]["ends"].append(rec)
        n = len(extras)
        lay_end_at(self, pieces, face_, high, r, sid, owner, extras, face_joints)
        rec["after"] = [piece(p) for p in pieces]
        rec["extras"] = [part(p) for p in extras[n:]]
        stack[-1]["full"] = rec["after"]
        return None

    def stop_rec(f, sz, face_, near, high, ref):
        got, landed = lay_stop(f, sz, face_, near, high, ref)
        if len(stack) > 0 and len(stack[-1]["ends"]) > 0:
            stack[-1]["ends"][-1]["stops"].append(stop(got, landed))
        return got, landed

    def fill_rec(self, f, stop_, high, sid, owner):
        wedge, back = lay_fill(self, f, stop_, high, sid, owner)
        if len(stack) > 0 and len(stack[-1]["ends"]) > 0 and stack[-1]["ends"][-1].get("after") is None:
            stack[-1]["ends"][-1]["fills"].append({"part": part(wedge), "back": back})
        return wedge, back

    def emit(self, pieces, backs, face_joints, extras, sid, owner):
        start = len(self.parts)
        index = lay_emit(self, pieces, backs, face_joints, extras, sid, owner)
        stack[-1]["emit"] = {"backs": [list(x) for x in backs], "pieces": [piece(p) for p in pieces],
                             "index": sorted([k, i - start] for k, i in index.items()),
                             "parts": [part(p) for p in self.parts[start:]]}
        return index

    def node(self, lobe, number, first, second, xy):
        frames = self.first_frames.get((lobe, number), []) + self.second_frames.get((lobe, number), [])
        start, held = len(self.parts), len(self.nodes)
        lay_node(self, lobe, number, first, second, xy)
        rec = {"lobe": lobe, "number": number, "first": first.index, "second": second.index, "xy": list(xy),
               "first_frames": len(self.first_frames.get((lobe, number), [])), "frames": [frame(f) for f in frames],
               "parts": [part(p) for p in self.parts[start:]],
               "top": self.nodes[-1][2] if len(self.nodes) > held else None}
        nodes.append(rec)

    def piece_rec(b_, k, rib, neighbour, through, x, bearing):
        was = (b_.counts[layout.N_CROSS], b_.counts[layout.N_CROSS_LEFT], len(runs))
        lay_piece(b_, k, rib, neighbour, through, x, bearing)
        now = (b_.counts[layout.N_CROSS], b_.counts[layout.N_CROSS_LEFT])
        what = "built" if now[0] > was[0] else ("left" if now[1] > was[1] else "short")
        tries.append({"lobe": k, "family": rib.family, "rib": rib.index, "neighbour": neighbour.index, "x": list(x),
                      "bearing": list(bearing), "index": b_.cross_index.get(k, 0), "what": what,
                      "run": was[2] if what == "built" else None})

    layout.Builder.run = run
    stations.stations = stations_rec
    layout.Builder.end_at = end_at
    layout._stop = stop_rec
    layout.Builder.fill = fill_rec
    layout.Builder.emit = emit
    layout.Builder.node = node
    cross._piece = piece_rec

    lobes = []
    for k, (firsts, seconds) in enumerate(lattice.ribs(sh, dims.EDGE_SAMPLES)):
        start = len(runs)
        b.lobe(k, firsts, seconds)
        lobes.append({"firsts": [ln.index for ln in firsts], "seconds": [ln.index for ln in seconds],
                      "runs": [start, len(runs)]})
    before = snapshot(b, ribs, layout, rows_mod, resolve)
    resolve.resolve(b)
    after = snapshot(b, ribs, layout, rows_mod, resolve)
    resolve.holed(b, fin_holes.of(sh, dims.TOWER_SAMPLES))
    holed = snapshot(b, ribs, layout, rows_mod, resolve)

    members = b.members
    sz = b.sz
    dump = {
        "root": rf.pt(sh.root), "params": {f: getattr(sh.params, f) for f in sh.params._fields},
        "seats": rf.seats_of(roof, dims, ctx, ins),
        "values": {"JOINT_TOL": layout.JOINT_TOL, "COPLANAR_SET": layout.COPLANAR_SET, "PEN_TOL": layout.PEN_TOL,
                   "RIB_RISE": layout.RIB_RISE, "CAP_ROUNDS": layout.CAP_ROUNDS,
                   "sizes": {k: getattr(sz, k) for k in sz._fields}, "FAMILY_STRIDE": layout.FAMILY_STRIDE,
                   "UNCROSSED_PITCHES": cross.UNCROSSED_PITCHES, "CROSS_REACH_PITCHES": cross.CROSS_REACH_PITCHES,
                   "CROSS_CLEAR_WIDTHS": cross.CROSS_CLEAR_WIDTHS, "RIB_PITCH": dims.RIB_PITCH,
                   "HUB_CLEAR": dims.HUB_CLEAR},
        "members": {"spine_boxes": [rf.box(p) for p in members.spine_boxes],
                    "chord_boxes": [rf.box(p) for p in members.chord_boxes]},
        "structure": structure,
        "lobes": lobes, "runs": runs, "nodes": nodes, "cross": tries,
        "before": before, "after": after, "holed": holed,
    }
    with open(out, "w", encoding="utf-8") as f:
        json.dump(dump, f, separators=(",", ":"))
        f.write("\n")


if __name__ == "__main__":
    main()
