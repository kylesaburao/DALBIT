#!/usr/bin/env python3
"""The oracle for seoul-roof's rib frames (package P13): the Python Shell's seats as inputs (dump_lattice.py's shape,
so the Rust test builds the same Shell), the Kit and dims values the frames read, the members' stand-in boxes, then
per lobe each rib's span (Builder.span: s0, s1 and the faces its ends stop at), every run Builder.run lays (in call
order: the run, its stations after the settle, each crossing's station, the centred frames and the run past_end moves
it to), and each rib's built plan range (rib_extent), for the Rust parity test
(tools/rs/seoul-roof/tests/ribframes_oracle.rs).

It loads the archive and the seoul modules and lays the three lobes' first and second family runs (a medium run). The
mitres, the diamond cross pieces, the nodes and the resolve pass are left out: the mitres reach only a rib's fill
solids, which a second family end lands on in the Python and which the Rust frames replace by the first family's
planes (design rule B6); the rest come after the runs. Floats are written by json as repr (round-trip exact).

Run: python3 -I tools/rs/seoul-roof/oracle/dump_ribframes.py <repo> <out.json>
(it adds the user's site-packages, which -I leaves out, for the numpy skygarden_plan.py imports, and writes no
bytecode)
Then: SEOUL_ORACLE_RIBFRAMES=<out.json> cargo test -p seoul-roof --test ribframes_oracle -- --nocapture
(without the variable the test reads tests/fixtures/ribframes.json, the sample of this output sample_ribframes.py
writes: the full dump is about 1.9 MB)

After a new dump, sample it into tests/fixtures/ribframes.json, then record the inputs it was dumped from:
SEOUL_ORACLE_RECORD=1 cargo test -p seoul-roof --test ribframes_oracle
(the dump carries the seats and params; the sidecar holds the fingerprint of the three Kit.Detail values the test reads,
JOINT_TOL, COPLANAR_SET and COPLANAR_TOL, so the fixture goes stale when they change.)
"""
import json
import os
import runpy
import site
import sys

sys.dont_write_bytecode = True


def pt(p):
    return {"x": p[0], "y": p[1]}


def v3(p):
    return [p[0], p[1], p[2]]


def face(f):
    """A face's kind, key and near plane, or None (a station shared with the next run)."""
    if f is None:
        return None
    return {"kind": f.kind, "key": f.key, "q": v3(f.near.q), "m": v3(f.near.m)}


def frame(f):
    return v3(f.o) + v3(f.t) + v3(f.up) + [f.length]


def span_of(got):
    s0, s1, f0, f1 = got
    return {"s0": s0, "s1": s1, "start": face(f0), "end": face(f1)}


def box(p):
    return {"c": v3(p.c), "size": [p.sx, p.sy, p.sz], "ex": v3(p.ex), "ey": v3(p.ey)}


def seats_of(roof, dims, ctx, ins):
    """The seats as dump_lattice.py writes them."""
    out = []
    for i, s in enumerate(ins.shell.seats):
        assert s.spine_start is None, "no seat carries a spine_start"
        truss, (w, h) = ins.trusses[i], ins.spine_section[i]
        assert truss.angle == s.spine_angle, "the spine bearing is the truss's angle"
        band = (s.deck_z - h, s.deck_z + dims.skin_up())
        records = roof.band_members(ins.towers[i], band[0], band[1])
        members = [{"id": "", "a": pt(m[0]), "b": pt(m[1]), "z0": r.z0, "z1": r.z1, "out": pt(m[2])}
                   for m, r in zip(s.members, records)]
        out.append({
            "key": s.key, "truss": {"angle": truss.angle, "z": truss.z, "w": truss.w, "h": truss.h},
            "spine_section": {"w": w, "h": h}, "spring": pt(ins.spine_springs[i]),
            "spring_z": roof.spring_z(ctx, truss, (w, h)), "deck_z": s.deck_z,
            "face": [pt(p) for p in s.face], "edge": [{"p": pt(p), "source": "Bridge"} for p in s.edge],
            "members": members})
    return out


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
    import seoul_roof_lattice as lattice
    import seoul_roof_ribs_layout as layout
    import seoul_roof_ribs_stations as stations

    ins = roof.inputs(ctx)
    sh = ins.shell
    spines = [(float(w), float(h)) for w, h in ins.spine_section]
    b = layout.Builder(sh, dims, spines)

    # what the runs leave out (module docstring)
    layout.wedges.mitre = lambda *a, **k: []
    layout.cross.lobe = lambda *a, **k: None
    layout.Builder.node = lambda *a, **k: None

    runs = []
    lay_stations, lay_past_end, lay_run = stations.stations, stations.past_end, layout.Builder.run

    def run(self, r, run_, again=True):
        runs.append({"family": r.family, "index": r.index, "again": again, "a": run_.a, "b": run_.b,
                     "start": face(run_.start.face), "end": face(run_.end.face),
                     "inner": sorted([s, n] for s, n in run_.stations if run_.a < s < run_.b),
                     "moved": None})
        return lay_run(self, r, run_, again)

    def stations_rec(sh_, r, run_, inner, sz):
        ss, at = lay_stations(sh_, r, run_, inner, sz)
        frames = layout._centred([layout._frame(sh_, layout._xy(r, s0), layout._xy(r, s1))
                                  for s0, s1 in zip(ss, ss[1:])], sz.h)
        runs[-1].update({"ss": list(ss), "at": sorted([n, i] for n, i in at.items()),
                         "frames": [frame(f) for f in frames]})
        return ss, at

    def past_end_rec(*args):
        moved = lay_past_end(*args)
        if moved is not None:
            runs[-1]["moved"] = [moved.a, moved.b]
        return moved

    layout.Builder.run = run
    stations.stations = stations_rec
    stations.past_end = past_end_rec

    lobes = []
    for k, (firsts, seconds) in enumerate(lattice.ribs(sh, dims.EDGE_SAMPLES)):
        ribs = [[b.rib_line(k, fam, ln) for ln in lines] for fam, lines in ((layout.FIRST, firsts),
                                                                          (layout.SECOND, seconds))]
        spans = [[span_of(b.span(r)) for r in fam] for fam in ribs]
        lines = [[{"start": face(r.start), "end": face(r.end)} for r in fam] for fam in ribs]
        start = len(runs)
        b.lobe(k, firsts, seconds)
        extents = [[b.rib_extent.get(layout.rib_key(r)) for r in fam] for fam in ribs]
        lobes.append({"lines": lines, "spans": spans, "runs": runs[start:], "extents": extents})

    members = b.members
    dump = {
        "root": pt(sh.root), "params": {f: getattr(sh.params, f) for f in sh.params._fields},
        "seats": seats_of(roof, dims, ctx, ins),
        "values": {"JOINT_TOL": layout.JOINT_TOL, "COPLANAR_SET": layout.COPLANAR_SET, "PEN_TOL": layout.PEN_TOL,
                   "RIB_RISE": layout.RIB_RISE, "RIB_W": dims.RIB_W, "RIB_H": dims.RIB_H, "DECK_T": dims.DECK_T,
                   "HUB_CLEAR": dims.HUB_CLEAR, "EDGE_W": dims.EDGE_W, "EDGE_H": dims.EDGE_H,
                   "TOWER_EDGE_W": dims.TOWER_EDGE_W, "TOWER_EDGE_H": dims.TOWER_EDGE_H,
                   "EDGE_SAMPLES": dims.EDGE_SAMPLES, "sag": b.sz.sag, "slack": b.slack, "reach": members.reach},
        "kinds": {"rib": layout.KIND_RIB, "hub": layout.KIND_HUB},
        "members": {"spine_boxes": [box(p) for p in members.spine_boxes],
                    "chord_boxes": [box(p) for p in members.chord_boxes]},
        "lobes": lobes,
    }
    with open(out, "w", encoding="utf-8") as f:
        json.dump(dump, f, separators=(",", ":"))
        f.write("\n")


if __name__ == "__main__":
    main()
