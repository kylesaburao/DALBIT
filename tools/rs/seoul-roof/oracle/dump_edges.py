"""The oracle for seoul-roof's edges (package P10; docs/detail-notes/62/rust-roof.md sections 2, 6 and 9): the Python
edges' inputs and plan, for the Rust parity test (tools/rs/seoul-roof/tests/edges_oracle.rs).

It builds the Python Shell from the archive (seoul_roof.inputs), then dumps what the Rust edges read (the seats and
the Shell's params, so the Rust side builds the same ShellData; the spine curves, seoul_roof.spine_curves_of; the
wall's top shoes, seoul_roof_edges.wall_shoes; the Kit.Detail values the edges read) and what they must reproduce
given them: seoul_roof_edges.plan (mouths, returns, tower edges, spine lights), end_frames, each return's line_band
and the rows seoul_roof_edges.emit writes (decoded Parts, Meta, Models and Lights).

The plan is dumped under the Rust rules, which change two things against the shipped Python:
- Decision 1 (no fin holes): no fin trims a tower edge and no spine light station is left out at a fin, so
  seoul_roof_fin_holes.of and .cut are replaced by pass-throughs while the plan is made.
- Rule A8 (the springing length's direction in closed form): seoul_roof_edges.SOLVE_STEPS is raised to
  CONVERGED_STEPS, so the Python's fixed point runs to convergence, which is the closed form's value.
The shipped plan (SOLVE_STEPS and the fin holes as committed) is dumped beside it as "shipped": each model's rows and
the counts the fin holes changed, for the diff the report gives (ruling 10's sub-FIT_TOL moves).

Every float is written as a string holding its repr, so the reader parses the exact double.

Run (it loads the archive and the seoul modules, a medium run: one inputs(ctx), the edges' plan three times):
    python3 -I tools/rs/seoul-roof/oracle/dump_edges.py <repo> <out.json>
then SEOUL_ORACLE_EDGES=<out.json> cargo test -p seoul-roof --test edges_oracle -- --nocapture
(without the variable the test reads tests/fixtures/edges.json).

After a new dump, copy it into tests/fixtures/edges.json, then record the inputs it was dumped from:
SEOUL_ORACLE_RECORD=1 cargo test -p seoul-roof --test edges_oracle
(rewrites tests/fixtures/edges.inputs; until then the test prints STALE ORACLE edges and skips whenever the repo
inputs it names have moved since the last record).
"""
import json
import os
import runpy
import sys

CONVERGED_STEPS = 400   # SOLVE_STEPS for the converged plan: the fixed point's steps until it no longer moves
ROW_KEYS = ("Parts", "Meta", "Models", "Lights")


def f(x):
    return repr(float(x))


def out(v):
    """A value as JSON: floats as their repr strings, named tuples as objects, tuples as lists."""
    if isinstance(v, bool) or v is None or isinstance(v, str):
        return v
    if isinstance(v, int):
        return v
    if isinstance(v, float):
        return f(v)
    if hasattr(v, "_asdict"):
        return {k: out(x) for k, x in v._asdict().items()}
    if isinstance(v, dict):
        return {str(k): out(x) for k, x in v.items()}
    if isinstance(v, (list, tuple)):
        return [out(x) for x in v]
    raise TypeError("dump_edges: no JSON form for %r" % (v,))


def pt(p):
    return [f(p[0]), f(p[1])]


class _NoHoles:
    """Decision 1's fin holes: none, so nothing is trimmed."""

    def trim(self, poly, z0, z1):
        return [list(poly)]

    def trim_segment(self, seg, z0, z1):
        return [seg]


def _no_holes(shell, samples):
    return _NoHoles()


def _keep_all(holes, parts, corners_of):
    return list(parts), []


def seats_of(ins, roof, dims, ctx):
    out_seats = []
    sh = ins.shell
    for i, s in enumerate(sh.seats):
        truss, (w, h) = ins.trusses[i], ins.spine_section[i]
        band = (s.deck_z - h, s.deck_z + dims.skin_up())
        records = roof.band_members(ins.towers[i], band[0], band[1])
        members = [{"a": pt(m[0]), "b": pt(m[1]), "out": pt(m[2]), "z0": f(r.z0), "z1": f(r.z1)}
                   for m, r in zip(s.members, records)]
        out_seats.append({
            "key": s.key, "truss": {"angle": f(truss.angle), "z": f(truss.z), "w": f(truss.w), "h": f(truss.h)},
            "spine_angle": f(s.spine_angle), "spine_section": [f(w), f(h)], "spring": pt(ins.spine_springs[i]),
            "spring_z": f(roof.spring_z(ctx, truss, (w, h))), "deck_z": f(s.deck_z),
            "face": [pt(p) for p in s.face], "edge": [pt(p) for p in s.edge], "members": members,
            "spine_start": None if s.spine_start is None else pt(s.spine_start)})
    return out_seats


def rows_of(w):
    d = w.decoded()
    return {k: out(d[k]) for k in ROW_KEYS}


def by_model(w):
    """Each model's rows as (shape, centre, size, angles), for the shipped diff."""
    d = w.decoded()
    names = {n + 1: row[0] for n, row in enumerate(d["Models"])}
    got = {}
    for row in d["Parts"]:
        got.setdefault(names[row[13]], []).append(out(row[:10]))
    return got


def main():
    repo, path = sys.argv[1], sys.argv[2]
    ctxdir = os.path.join(repo, "studio", "context")
    sys.path.insert(0, ctxdir)
    plan_mod = runpy.run_path(os.path.join(ctxdir, "seoul_plan.py"), run_name="notmain")
    objects, constants, _ = plan_mod["load_archive"]()
    ctx = plan_mod["Ctx"](objects, constants)
    import seoul_roof as roof
    import seoul_roof_dims as dims
    import seoul_roof_edges as edges
    import seoul_roof_edges_return as arrival
    import seoul_roof_fin_holes as fin_holes
    import seoul_rows as rows
    import seoul_stadium_checks as schecks

    ins = roof.inputs(ctx)
    sh = ins.shell
    curves = roof.spine_curves_of(ins)
    shoes = edges.wall_shoes()

    shipped_w = rows.RowWriter()
    _, shipped = edges.emit(shipped_w, sh, dims, curves, shoes)

    fin_holes.of, fin_holes.cut = _no_holes, _keep_all
    edges.SOLVE_STEPS = CONVERGED_STEPS
    w = rows.RowWriter()
    _, p = edges.emit(w, sh, dims, curves, shoes)
    frames = edges.end_frames(sh, dims)

    params = sh.params
    dump = {
        "converged_steps": CONVERGED_STEPS,
        "kit": {"JOINT_TOL": f(edges.JOINT_TOL), "COPLANAR_SET": f(edges.COPLANAR_SET),
                "JOINT_SECTION": f(edges.JOINT_SECTION), "COPLANAR_TOL": f(schecks.COPLANAR_TOL)},
        "root": pt(sh.root),
        "params": {k: out(getattr(params, k)) for k in params._fields},
        "seats": seats_of(ins, roof, dims, ctx),
        "order": [s.key for s in sh.seats],
        "curves": [{"tower": c[roof.K_TOWER], "points": out(c[roof.K_POINTS]), "section": out(c[roof.K_SECTION])}
                   for c in curves],
        "shoes": {"angles": out(shoes.angles), "reach": f(shoes.reach), "end_reach": f(shoes.end_reach)},
        "plan": out(p._asdict()),
        "end_frames": out(frames),
        "line_bands": [out(arrival.line_band(r, dims)) for r in p.returns],
        "rows": rows_of(w),
        "shipped": {
            "rows": by_model(shipped_w),
            "tower_pieces": [sum(len(r.quads) for r in t.runs) for t in shipped.towers],
            "tower_inner": [sum(len(r.inner) for r in t.runs) for t in shipped.towers],
            "spine_stations": [sp.stations for sp in shipped.spines],
        },
    }
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(dump, fh, separators=(",", ":"))
        fh.write("\n")


if __name__ == "__main__":
    main()
