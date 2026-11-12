#!/usr/bin/env python3
"""The oracle for package P11 (brief 62 order item 3; docs/detail-notes/62/rust-roof.md section 9): the Roof's exported
facts (seoul_roof.springs_of, roof_edge, roof_return_of, dry_zone_of), Towers' shoes (seoul_towers_roof_seat.shoe_pairs)
and the housed rig ranges (seoul_roof_fit.housed_ranges), with every input the Rust side needs to recompute them, so
the tests are hermetic: the seats and params in dump_shell.py's shape (the Rust test builds the Shell from them), the
end frames, slot_w, the spine curves, the rig envelopes, the band outlines the envelopes keep off, each tower's kit
form and ring 0, tower_of per column, and Python's roof_envelopes' counts by role. Floats are written by json as repr
(round-trip exact). Everything runs inside seoul_face_cuts.placing(ctx), as the Roof's reads do.

Run (it loads the archive and the seoul modules, a medium run: the Roof's inputs and its envelopes, no rows):
    python3 -I tools/rs/seoul-roof/oracle/dump_p11.py <repo> <out.json>
then SEOUL_ORACLE_P11=<out.json> cargo test -p seoul-roof -p seoul-towers --test p11_oracle -- --nocapture
(without the variable both tests read the committed copy, seoul-roof/tests/fixtures/p11.json). After a new dump,
copy it there and record its inputs: SEOUL_ORACLE_RECORD=1 cargo test -p seoul-roof --test p11_oracle (the dump
carries every input, so the sidecar holds the fingerprint of none and the fixture is never stale).
"""
import json
import os
import runpy
import site
import sys

TOWER_KEYS = ("Needle", "Gust", "SkyGate")


def pt(p):
    return [p[0], p[1]]


def pts(ps):
    return [pt(p) for p in ps]


def p3(p):
    return [p[0], p[1], p[2]]


def shape(s):
    return {"points": pts(s.points), "kinds": list(s.kinds)}


def spring(r, roof):
    return {"tower": r[roof.K_TOWER], "role": r[roof.K_ROLE], "point": p3(r[roof.K_POINT]), "dir": pt(r[roof.K_DIR]),
            "section": list(r[roof.K_SECTION])}


def envelope(e):
    out = {"Id": e["Id"], "Role": e["Role"], "C": p3(e["C"]), "S": p3(e["S"]), "Yaw": e["Yaw"]}
    if "Exposed" in e:
        out["Exposed"] = e["Exposed"]
    return out


def seats_of(ctx, roof, dims, ins):
    sh = ins.shell
    out = []
    for i, s in enumerate(sh.seats):
        truss, (w, h) = ins.trusses[i], ins.spine_section[i]
        band = (s.deck_z - h, s.deck_z + dims.skin_up())
        records = roof.band_members(ins.towers[i], band[0], band[1])
        members = [{"a": pt(m[0]), "b": pt(m[1]), "out": pt(m[2]), "z0": r.z0, "z1": r.z1}
                   for m, r in zip(s.members, records)]
        out.append({
            "key": s.key, "truss": {"angle": truss.angle, "z": truss.z, "w": truss.w, "h": truss.h},
            "spine_angle": s.spine_angle, "spine_section": [w, h], "spring": pt(ins.spine_springs[i]),
            "spring_z": roof.spring_z(ctx, truss, (w, h)), "deck_z": s.deck_z,
            "face": pts(s.face), "edge": pts(s.edge), "members": members,
            "spine_start": None if s.spine_start is None else pt(s.spine_start)})
    return out


def main(repo, out):
    ctxdir = os.path.join(repo, "studio", "context")
    sys.path.insert(0, ctxdir)
    # The seoul modules import numpy (skygarden_plan), which this machine keeps in the user's site folder; -I leaves
    # that folder off the path, so the script adds back that one folder (nothing from the script's or the current one).
    site.addsitedir(site.getusersitepackages())
    plan = runpy.run_path(os.path.join(ctxdir, "seoul_plan.py"), run_name="notmain")
    objects, constants, _ = plan["load_archive"]()
    ctx = plan["Ctx"](objects, constants)
    import seoul_face_cuts as FCX
    import seoul_roof as roof
    import seoul_roof_dims as dims
    import seoul_roof_edges as edges
    import seoul_roof_envelopes as envs_mod
    import seoul_roof_fit as fit
    import seoul_towers as towers_mod
    import seoul_towers_kit as KT
    import seoul_towers_roof_seat as RS
    import seoul_towers_venue_checks as venue

    with FCX.placing(ctx):
        ins = roof.inputs(ctx)
        sh = ins.shell
        params = {f: getattr(sh.params, f) for f in sh.params._fields}
        frames = [{"tower": f.tower, "role": f.role, "face": p3(f.face), "dir": pt(f.dir)}
                  for f in edges.end_frames(sh, dims)]
        springs = roof.springs_of(ins)
        ret = roof.roof_return_of(ins)
        dz = roof.dry_zone_of(ins)
        curves = roof.spine_curves_of(ins)
        z0 = min(s.deck_z for s in sh.seats) - roof.depth_max(ins)
        z1 = sh.params.mouth_crown_z + dims.skin_up()
        rig = roof.rig_envelopes(ctx)
        pairs = RS.shoe_pairs(ctx, roof)
        housed = fit.housed_ranges(ctx, rig)
        records = towers_mod.tower_records(ctx)
        tower_of = {e["Id"]: venue.tower_of(e["C"][:2], records)["key"]
                    for e in rig if e["Role"] == venue.PR.ENVELOPE_COLUMN}
        kit = {}
        for key in TOWER_KEYS:
            spec = KT.spec(ctx, key)
            kit[key] = {"blocks": [{"bottom": shape(b.bottom), "top": shape(b.top), "z0": b.z0, "z1": b.z1}
                                   for b in spec.form.blocks],
                        "ring0": pts(KT.rings(spec)[0][1]), "is_kit": towers_mod.is_kit(RS.design_record(ctx, key))}
        envs = roof.roof_envelopes(ctx)
        counts = {}
        for e in envs:
            counts[e["Role"]] = counts.get(e["Role"], 0) + 1
        dump = {
            "python": sys.version,
            "root": pt(sh.root), "params": params, "seats": seats_of(ctx, roof, dims, ins),
            "slot_w": ins.slot_w, "depth_max": roof.depth_max(ins), "shoe_depth": RS.SHOE_DEPTH,
            "joint_tol": envs_mod.JOINT_TOL,
            "end_frames": frames,
            "springs": [spring(r, roof) for r in springs],
            "edges": [{"tower": s.key, "chain": [p3(q) for q in roof.roof_edge(ctx, s.key)]} for s in sh.seats],
            "return": {"tower": ret[roof.K_TOWER], "points": [p3(q) for q in ret[roof.K_POINTS]],
                       "section": list(ret[roof.K_SECTION])},
            "dry_zone": {"polygons": [[[q[roof.DZ_X], q[roof.DZ_Y]] for q in piece] for piece in dz[roof.DZ_POLYGONS]],
                         "z_min": dz[roof.DZ_ZMIN], "z_max": dz[roof.DZ_ZMAX], "z_top": dz[roof.DZ_ZTOP]},
            "curves": [{"tower": c[roof.K_TOWER], "spring": p3(c[roof.K_SPRING]), "points": [p3(q) for q in c[roof.K_POINTS]],
                        "section": list(c[roof.K_SECTION])} for c in curves],
            "envelope_band": [z0, z1],
            "band_outlines": {t.key: [pts(o) for o in roof.band_outlines(t, z0, z1)] for t in ins.towers},
            "rig_envelopes": [envelope(e) for e in rig],
            "shoe_pairs": [{"shoe": envelope(box), "spring": spring(r, roof)} for box, r in pairs],
            "housed_ranges": [{"column": k, "ranges": [list(r) for r in v]} for k, v in housed.items()],
            "tower_of": tower_of,
            "kit": kit,
            "envelope_counts": counts,
        }
    with open(out, "w", encoding="utf-8") as f:
        json.dump(dump, f, separators=(",", ":"))
        f.write("\n")
    print("dump_p11: wrote %s (%d springs, %d shoes, %d housed columns, %d envelopes)"
          % (out, len(springs), len(pairs), len(housed), len(envs)))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
