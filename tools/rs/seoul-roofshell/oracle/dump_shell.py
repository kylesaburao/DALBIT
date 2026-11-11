#!/usr/bin/env python3

After a new dump, copy (or sample) it into tests/fixtures/shell.json, then record the inputs it was dumped from:
SEOUL_ORACLE_RECORD=1 cargo test -p seoul-roofshell --test oracle
(rewrites tests/fixtures/shell.inputs; until then the test prints STALE ORACLE shell and skips whenever the repo
inputs it names have moved since the last record).
"""The Shell oracle for seoul-roofshell (brief 62 order item 3, package P5; roof-interfaces spec section 3e): builds the
Python Shell from its own seats (seoul_roof.inputs) and dumps the seats and their chains as inputs, then what the Rust
evaluator must reproduce given them: the sorted seat order, the tower edges after the return's cut, the return, eases,
bridges, r_in and the K table; the sectors, R and Z at 720 bearings; S on a 64 x 64 grid over each lobe's box (the
points with their heights, so the Rust test replays them); spine(i, 32), mouth(k, 48), spine_foot(i), the outline, the
mouth springs and return_cut(k, EDGE_W). Floats are written by json as repr (round-trip exact).

Run (it loads the archive and the seoul modules, a medium run: one inputs(ctx), no rows):
    python3 -I tools/rs/seoul-roofshell/oracle/dump_shell.py <repo> <out.json>
then SEOUL_ORACLE_SHELL=<out.json> cargo test -p seoul-roofshell --test oracle -- --nocapture
(without the variable the test reads tests/fixtures/shell.json, the subset sample_shell.py keeps of this output)
"""
import json
import math
import os
import runpy
import sys

BEARINGS = 720       # edge_radius, edge_height and sector at 2 pi j / BEARINGS
GRID = 64            # S on a GRID x GRID lattice over each lobe's box
SPINE_N = 32         # spine(i, SPINE_N)
MOUTH_N = 48         # mouth(k, MOUTH_N)


def pt(p):
    return [p[0], p[1]]


def bridge(b):
    return {"start": b.start, "width": b.width, "r0": b.r0, "r1": b.r1, "d0": b.d0, "d1": b.d1}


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

    ins = roof.inputs(ctx)
    sh = ins.shell
    seats = []
    for i, s in enumerate(sh.seats):
        truss, (w, h) = ins.trusses[i], ins.spine_section[i]
        band = (s.deck_z - h, s.deck_z + dims.skin_up())
        records = roof.band_members(ins.towers[i], band[0], band[1])
        members = [{"a": pt(m[0]), "b": pt(m[1]), "out": pt(m[2]), "z0": r.z0, "z1": r.z1}
                   for m, r in zip(s.members, records)]
        seats.append({
            "key": s.key, "truss": {"angle": truss.angle, "z": truss.z, "w": truss.w, "h": truss.h},
            "spine_angle": s.spine_angle, "spine_section": [w, h], "spring": pt(ins.spine_springs[i]),
            "spring_z": roof.spring_z(ctx, truss, (w, h)), "deck_z": s.deck_z,
            "face": [pt(p) for p in s.face], "edge": [pt(p) for p in s.edge], "members": members,
            "spine_start": None if s.spine_start is None else pt(s.spine_start)})
    p = sh.params
    params = {f: getattr(p, f) for f in p._fields}
    n = len(sh.seats)
    returns = []
    for k, r in sh._returns.items():
        face = sh.return_face(k)
        returns.append({"mouth": k, "e": pt(r.e), "j": pt(r.j), "ray": r.ray, "width": r.width,
                        "face": None if face is None else [pt(face[0]), pt(face[1])],
                        "cut": [pt(q) for q in sh.return_cut(k, dims.EDGE_W)]})
    bearings = []
    for j in range(BEARINGS):
        t = 2 * math.pi * j / BEARINGS
        kind, idx, share = sh.sector(t)
        bearings.append({"t": t, "kind": kind, "index": idx, "share": share, "r": sh.edge_radius(t),
                         "z": sh.edge_height(t)})
    lobes = []
    for k in range(n):
        corners = [b.a for b in lattice.lobe_bounds(sh, k, dims.EDGE_SAMPLES)]
        x0, x1 = min(q[0] for q in corners), max(q[0] for q in corners)
        y0, y1 = min(q[1] for q in corners), max(q[1] for q in corners)
        grid = []
        for a in range(GRID):
            for b in range(GRID):
                x, y = x0 + (x1 - x0) * a / (GRID - 1), y0 + (y1 - y0) * b / (GRID - 1)
                grid.append([x, y, sh.height(x, y)])
        lobes.append(grid)
    dump = {
        "root": pt(sh.root), "params": params, "seats": seats, "edge_w": dims.EDGE_W,
        "edge_samples": dims.EDGE_SAMPLES,
        "order": [s.key for s in sh.seats],
        "edges": [{"chain": [pt(q) for q in e.chain], "a0": e.a0, "span": e.span} for e in sh.edges],
        "returns": returns,
        "eases": [[k, v] for k, v in sh._eases.items()],
        "bridges": [bridge(b) for b in sh._bridges.values()] + [bridge(b) for b in sh._e_bridges.values()]
        + [bridge(b) for b in sh._tower_bridges],
        "r_in": sh.r_in,
        "table": {"step": sh._step, "cum": sh._cum, "cum2": sh._cum2},
        "bearings": bearings,
        "lobes": lobes,
        "spines": [[list(q) for q in sh.spine(i, SPINE_N)] for i in range(n)],
        "spine_feet": [pt(sh.spine_foot(i)) for i in range(n)],
        "mouths": [[list(q) for q in sh.mouth(k, MOUTH_N)] for k in range(n)],
        "outline": [pt(q) for q in sh.outline(dims.EDGE_SAMPLES)],
        "mouth_springs": [pt(q) for q in sh.mouth_springs()],
    }
    with open(out, "w") as f:
        json.dump(dump, f)


if __name__ == "__main__":
    main()
