"""The oracle for seoul-roof's spines (package P9): the Python spine curves and spine rows, inputs and outputs, for the
Rust parity test (tools/rs/seoul-roof/tests/spines_oracle.rs).

It builds the Python inputs once (seoul_roof.inputs(ctx): the archive and the towers, a medium run, no section) and
dumps:
- the Shell's inputs (root, params, the seats with their chains and band members), so the test builds ShellData;
- per tower, the curve's stages: shell.spine(i, n), the eased points, _under_s's output, one more _under_s pass over it
  (how far a fourth pass would still lower a point), the curve cut by the exposed members alone (_near_member at
  dims.FIXTURE_CLEAR: design decision 1 leaves no fin hole, so this is the Rust rule's target), the curve cut by the
  fins alone, and the shipped curve (spine_curves_of: fins or members);
- the spine rows given the shipped curves: seoul_roof_spines.build_curves on a fresh RowWriter (never section(), which
  runs every module and locks every part), its layouts and work points, and the writer's decoded Parts, Meta and
  Models (unrounded floats);
- the Kit.Detail values the layout reads.

Floats are written by json as repr (round-trip exact).

Run: python3 -E tools/rs/seoul-roof/oracle/dump_spines.py <repo> <out.json>
(-E, not -I: the Sky Garden's plan, which seoul_towers loads, imports numpy from the user's site-packages)
Then: SEOUL_ORACLE_SPINES=<out.json> cargo test -p seoul-roof --test spines_oracle -- --nocapture
(without the variable the test reads tests/fixtures/spines.json)

After a new dump, copy it into tests/fixtures/spines.json, then record the inputs it was dumped from:
SEOUL_ORACLE_RECORD=1 cargo test -p seoul-roof --test spines_oracle
(rewrites tests/fixtures/spines.inputs; until then the test prints STALE ORACLE spines and skips whenever the repo
inputs it names have moved since the last record).
"""
import json
import math
import os
import runpy
import sys

NONE, FIN, MEMBER = "none", "fin", "member"   # which rule cut a shipped curve


def pt(p):
    return [float(q) for q in p]


def member(m):
    return {"a": pt(m.a), "b": pt(m.b), "out": pt(m.out), "z0": m.z0, "z1": m.z1}


def main():
    repo, out = sys.argv[1], sys.argv[2]
    ctxdir = os.path.join(repo, "studio", "context")
    sys.path.insert(0, ctxdir)
    plan = runpy.run_path(os.path.join(ctxdir, "seoul_plan.py"), run_name="notmain")
    objects, constants, _ = plan["load_archive"]()
    ctx = plan["Ctx"](objects, constants)
    import seoul_roof as roof
    import seoul_roof_dims as dims
    import seoul_roof_fin_holes as fin_holes
    import seoul_roof_spines as spines
    import seoul_rows as rows

    ins = roof.inputs(ctx)
    sh = ins.shell
    n = roof.SPINE_SAMPLES
    seats = []
    for i, s in enumerate(sh.seats):
        truss, (w, h) = ins.trusses[i], ins.spine_section[i]
        band = (s.deck_z - h, s.deck_z + dims.skin_up())
        seats.append({
            "key": s.key, "truss": {"angle": truss.angle, "z": truss.z, "w": truss.w, "h": truss.h},
            "spine_angle": s.spine_angle, "spine_section": [w, h], "spring": pt(ins.spine_springs[i]),
            "spring_z": roof.spring_z(ctx, truss, (w, h)), "deck_z": s.deck_z,
            "face": [pt(p) for p in s.face], "edge": [pt(p) for p in s.edge],
            "members": [member(m) for m in roof.band_members(ins.towers[i], band[0], band[1])],
            "tower_members": [member(m) for m in ins.towers[i].members]})
    params = {f: getattr(sh.params, f) for f in sh.params._fields}

    holes = fin_holes.of(sh, dims.TOWER_SAMPLES)
    shipped = roof.spine_curves_of(ins, n)
    curves = []
    for i in range(len(ins.towers)):
        w, h = ins.spine_section[i]
        z = sh.seats[i].deck_z - h / 2
        line = sh.spine(i, n)
        off = z - (line[0][2] - h / 2)
        eased = [(p[0], p[1], p[2] - h / 2 + off * max(0.0, 1.0 - math.dist(p[:2], line[0][:2]) / dims.SPINE_EASE))
                 for p in line]
        under = roof._under_s(sh, eased, w, h)
        more = roof._under_s(sh, under, w, h)
        near = roof._near_member(ins.towers[i].members, dims.FIXTURE_CLEAR)
        by_member = roof._cut_end(under, (w, h), near)
        by_fin = roof._cut_end(under, (w, h), holes.blocked)
        got = shipped[i][roof.K_POINTS]
        cut = NONE if len(got) == len(under) and got == under else (MEMBER if got == by_member else FIN)
        curves.append({
            "tower": sh.seats[i].key, "line": [pt(p) for p in line], "eased": [pt(p) for p in eased],
            "under": [pt(p) for p in under], "fourth_pass_drop": max(a[2] - b[2] for a, b in zip(under, more)),
            "by_member": [pt(p) for p in by_member], "by_fin": [pt(p) for p in by_fin], "cut": cut,
            "spring": pt(shipped[i][roof.K_SPRING]), "points": [pt(p) for p in got],
            "section": list(shipped[i][roof.K_SECTION])})

    wr = rows.RowWriter()
    built = spines.build_curves(wr, sh, dims, shipped)
    layouts = []
    for sp in built.spines:
        layouts.append({
            "tower": sp.tower, "o": pt(sp.frame.o), "u": pt(sp.frame.u), "vertices": [pt(v) for v in sp.vertices],
            "t_edge": sp.t_edge, "t_first": sp.t_first, "t_end": sp.t_end, "t_root": sp.t_root,
            "bays": [[b.index, b.ta, b.tb, b.inner_a, b.inner_b] for b in sp.bays],
            "work_points": [pt(p) for p in spines.work_points(sp)]})
    dec = wr.decoded()
    dump = {
        "root": pt(sh.root), "params": params, "seats": seats, "samples": n,
        "kit": {"JOINT_TOL": spines.JOINT_TOL, "COPLANAR_TOL": spines.COPLANAR_TOL,
                "COPLANAR_SET": spines.COPLANAR_SET},
        "curves": curves, "layouts": layouts,
        "parts": dec[rows.KEY_PARTS], "meta": dec[rows.KEY_META],
        "models": [[m[0], m[1], m[2]] for m in dec[rows.KEY_MODELS]],
    }
    with open(out, "w") as f:
        json.dump(dump, f, separators=(",", ":"))


if __name__ == "__main__":
    main()
