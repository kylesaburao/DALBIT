#!/usr/bin/env python3
"""The Roof primaries' oracle (brief 62 order item 3, package P8; docs/detail-notes/62/rust-roof.md section 9): the
Python's trusses, band, heights, towers (their exposed members in the band), springs and seats, with the inputs the
Rust test replays them from, dumped as JSON for tests/primaries_oracle.rs. Every float is written by json as its repr,
so it round-trips exactly.

Run (it loads the archive and the seoul modules, a medium run: one seoul_roof.inputs(ctx), no rows; -E rather than -I,
as the tower modules import numpy from the user's site packages, and -B so no bytecode lands in the checkout):
    python3 -E -B tools/rs/seoul-roof/oracle/dump_primaries.py <repo> <out.json>
then SEOUL_ORACLE_PRIMARIES=<out.json> cargo test -p seoul-roof --test primaries_oracle -- --nocapture
(without the variable the test reads tests/fixtures/primaries.json, a copy of this output). After a new dump, copy it
into tests/fixtures/primaries.json, then record the inputs it was dumped from:
SEOUL_ORACLE_RECORD=1 cargo test -p seoul-roof --test primaries_oracle
(rewrites tests/fixtures/primaries.inputs; until then the test prints STALE ORACLE primaries and skips whenever the
repo inputs it names have moved since the last record).

What it dumps, inside seoul_face_cuts.placing(ctx) as seoul_roof.inputs reads the towers:
- the trusses (seoul_roof.trusses, the archive's order), the drum's top, the heights (centre, crown) and the roof band;
- the shell's params (seoul_roof._params);
- per tower in the shell's seat order: its key, English name, joint bearing and opening half-angle, the index of its
  truss in the trusses list, whether it is a kit tower; the exposed envelopes of its design record
  (seoul_towers_facade_recess.exposed) as inputs, each with its heights inside the band and, where it stands there,
  the stone at their middle (seoul_roof_kit_faces.stone_at) and whether the stone houses it; the members the roof
  reads (Tower.members, the roof seat's kit_members over the band);
- per tower the seat's inputs, its seat lines (outline_at, seoul_roof_kit_faces.seat_at over edge_stone_at) at every
  height the seat reads them: the spring's height (face_at), the plate's band (seat_on_face's band_outlines) and the
  seat's band from the deck line less the spine's depth to the skin's top (tower_edge's bridged_outlines);
- per tower the seat's outputs: the spring's height, the face, the face point (ray_point on the truss's bearing), the
  spring (seat_on_face), the deck line, the band's members and the tower edge chain (slot_edge, then unfolded).
"""
import json
import math
import os
import runpy
import sys


def pt(p):
    return [p[0], p[1]]


def outline(points):
    return [pt(p) for p in points]


def member(m):
    return {"a": pt(m.a), "b": pt(m.b), "out": pt(m.out), "z0": m.z0, "z1": m.z1}


def at_heights(outline_at, zs):
    return [{"z": z, "outline": outline(outline_at(z))} for z in zs]


def envelopes(ctx, key, band, stone, seat, RC):
    """The exposed envelopes of the tower's design record, as kit_members reads them."""
    out = []
    for e, _ in RC.exposed(seat.design_record(ctx, key), RC.rig_envelopes(ctx)):
        lo, hi = max(RC.zrange(e)[0], band[0]), min(RC.zrange(e)[1], band[1])
        rec = {"id": e[RC.ENV_ID], "role": e[RC.ENV_ROLE], "c": list(e[RC.ENV_C]), "s": list(e[RC.ENV_S]),
               "yaw": e[RC.ENV_YAW], "exposed": e.get(RC.ENV_EXPOSED), "lo": lo, "hi": hi}
        if lo < hi:
            mid = (lo + hi) / 2
            rec["mid"] = mid
            rec["stone"] = outline(stone(mid))
        out.append(rec)
    return out


def main(repo, out):
    ctxdir = os.path.join(repo, "studio", "context")
    sys.path.insert(0, ctxdir)   # -I drops the script's own folder; the modules insert their own HERE
    plan = runpy.run_path(os.path.join(ctxdir, "seoul_plan.py"), run_name="notmain")
    objects, constants, _ = plan["load_archive"]()
    ctx = plan["Ctx"](objects, constants)
    import seoul_face_cuts as FCX
    import seoul_roof as roof
    import seoul_roof_dims as dims
    import seoul_roof_geom as geom
    import seoul_roof_kit_faces as RK
    import seoul_stadium as stadium
    import seoul_towerkit_face as KF
    import seoul_towers_facade_recess as RC
    import seoul_towers_roof_seat as seat

    root = (ctx.root.x, ctx.root.y)
    with FCX.placing(ctx):
        trusses = roof.trusses(ctx)
        band = roof.roof_band(ctx, trusses)
        ins = roof.inputs(ctx)
        towers = []
        for i, t in enumerate(ins.towers):
            truss, (w, h) = ins.trusses[i], ins.spine_section[i]
            stone = RK.stone_at(KF.tower_spec(ctx, t.key), root)
            z = roof.spring_z(ctx, truss, (w, h))
            a0, a1 = roof._face_rays(ctx, t)
            face = roof.face_at(ctx, t, z)
            deck = z + h / 2
            seat_band = (deck - h, deck + dims.skin_up())
            s = ins.shell.seats[i]
            towers.append({
                "key": t.key, "name": t.name, "bearing": t.bearing,
                "half": t.joint[stadium.J_OPENING][stadium.O_HALF], "kit": roof._is_kit(t.key),
                "truss": trusses.index(truss), "rays": [a0, a1],
                "envelopes": envelopes(ctx, t.key, band, stone, seat, RC),
                "members": [member(m) for m in t.members],
                "spring_z": z, "face_outline": outline(t.outline_at(z)),
                "plate": at_heights(t.outline_at, roof._band_heights(t, z - h / 2, z + h / 2)),
                "seat": at_heights(t.outline_at, roof._band_heights(t, seat_band[0], seat_band[1])),
                "face": outline(face), "face_point": pt(geom.ray_point(root, face, truss.angle)),
                "spring": pt(ins.spine_springs[i]), "deck_z": s.deck_z, "seat_band": list(seat_band),
                "band_members": [member(m) for m in roof.band_members(t, seat_band[0], seat_band[1])],
                "edge": outline(s.edge),
            })
    p = ins.shell.params
    dump = {
        "root": pt(root),
        "trusses": [{"angle": t.angle, "z": t.z, "w": t.w, "h": t.h} for t in trusses],
        "drum_top": roof.drum_top(ctx), "heights": list(roof.heights(ctx)), "band": list(band),
        "params": {f: getattr(p, f) for f in p._fields},
        "towers": towers,
    }
    with open(out, "w", encoding="utf-8") as f:
        json.dump(dump, f, separators=(",", ":"))
        f.write("\n")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
