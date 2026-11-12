#!/usr/bin/env python3
"""The oracle for seoul-towers' form and joint nodes and seoul-stadium's joints.all (brief 62 order item 3; the port
spec's sections 3a A1 and 3b): the Python's values, dumped as JSON with floats as repr (round-trip exact).

Run: python3 -I tools/rs/seoul-towers/oracle/dump_form_joints.py <repo> <out.json>
Then: SEOUL_ORACLE_FORM_JOINTS=<out.json> cargo test -p seoul-towers -p seoul-stadium --test oracle
(without the variable both tests read the committed copy, seoul-towers/tests/fixtures/form_joints.json)

Everything runs inside seoul_face_cuts.placing(ctx), as Roof's reads do (the exporters' face cuts are empty there).
The forms come from each tower module's own placement and form functions (no base_spec, which reads Production);
the joints from seoul_towers_joint.joint and seoul_stadium.joints_at, which build each tower's spec. Intermediates
(the joint line, each pad, the values read from Kit and context_plan) localise a mismatch.

After a new dump, copy (or sample) it into tests/fixtures/form_joints.json, then record the inputs it was dumped from:
SEOUL_ORACLE_RECORD=1 cargo test -p seoul-towers --test oracle
(rewrites tests/fixtures/form_joints.inputs; until then the test prints STALE ORACLE form_joints and skips whenever
the repo inputs it names have moved since the last record).
"""
import json
import os
import runpy
import sys

repo, out = sys.argv[1], sys.argv[2]
ctxdir = os.path.join(repo, "studio", "context")
sys.path.insert(0, ctxdir)
plan = runpy.run_path(os.path.join(ctxdir, "seoul_plan.py"), run_name="notmain")
objects, constants, _ = plan["load_archive"]()
ctx = plan["Ctx"](objects, constants)

import seoul_face_cuts as FCX  # noqa: E402
import seoul_stadium as ST  # noqa: E402
import seoul_stadium_dims as SDIMS  # noqa: E402
import seoul_stadium_wall_dims as WD  # noqa: E402
import seoul_tower_gust as GUST  # noqa: E402
import seoul_tower_needle as NEEDLE  # noqa: E402
import seoul_tower_needle_plan as NP  # noqa: E402
import seoul_tower_needle_spec as NS  # noqa: E402
import seoul_tower_skygate as SKY  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_joint as J  # noqa: E402
import seoul_towers_kit as KT  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

TOWER_KEYS = ("Needle", "Gust", "SkyGate")
NAMES = {"Needle": "NEEDLE", "Gust": "GUST", "SkyGate": "SKY GATE"}


def pt(p):
    return [p[0], p[1]]


def pts(ps):
    return [pt(p) for p in ps]


def shape(s):
    return {"points": pts(s.points), "kinds": list(s.kinds)}


def form_of(fm):
    return {"blocks": [{"bottom": shape(b.bottom), "top": shape(b.top), "z0": b.z0, "z1": b.z1}
                       for b in fm.blocks]}


def placed(key):
    """(centre, bearing, form, collar) from the tower module's own functions."""
    if key == "Needle":
        centre, bearing = NEEDLE.placed(ctx)
        return centre, bearing, NP.form(centre, bearing), (NS.COLLAR_Z0, NS.COLLAR_TOP)
    if key == "Gust":
        centre, bearing = GUST.placement(ctx)
        return centre, bearing, GUST.form_at(centre, bearing), (GUST.STREET, GUST.SPEC.collar_top)
    fr = SKY.frame(ctx)
    return fr.centre, fr.bearing, SKY.form(ctx), SKY._collar_heights(ctx)


def record(r):
    o, ring, terrace = r[J.J_OPENING], r[J.J_RING], r[J.J_TERRACE]
    return {"key": r[J.J_KEY], "name": r[J.J_NAME], "centre": pt(r[J.J_CENTRE]), "face": pts(r[J.J_FACE]),
            "opening": {"half_deg": o[J.O_HALF], "edges": pts(o[J.O_EDGES]), "width": o[J.O_WIDTH]},
            "seam": pts(r[J.J_SEAM]), "crescent": pts(r[J.J_CRESCENT]), "gaps": list(r[J.J_GAPS]),
            "ring": {"outline": pts(ring[J.R_OUTLINE]), "top_z": ring[J.R_TOP]},
            "terrace": {"z": terrace[J.T_Z], "keys": sorted(terrace)},
            "arch": None if r[J.J_ARCH] is None else pt(r[J.J_ARCH])}


dump = {"python": sys.version, "values": {}, "towers": {}, "joints": {}, "joints_at": []}
with FCX.placing(ctx):
    dump["values"] = {"root": [ctx.root.x, ctx.root.y], "m_per_stud": TV.CP["M_PER_STUD"],
                      "ground_z": TV.CP["GROUND_Z"], "collar_proud": V.COLLAR_PROUD, "set": TV.SET,
                      "coplanar_set": WD.COPLANAR_SET, "lobby_top": TV.LOBBY_TOP,
                      "joint_line": pts(WD.joint_line(ctx)), "seam": pts(DL.seam_line(ctx)),
                      "outer_line": pts(DL.outer_line(ctx)), "arrival_dir": DL.archive_dir(ctx, SDIMS.ARRIVAL[1])}
    for key in TOWER_KEYS:
        pad = TL.archive_pad(ctx, key)
        centre, bearing, fm, collar = placed(key)
        collars = F.meeting_outlines(fm, F.MEETS_COLLAR)
        spec = KT.spec(ctx, key)
        dump["towers"][key] = {
            "pad": pt(pad), "pad_bearing": DL.angle_of(ctx, pad), "centre": pt(centre), "bearing": bearing,
            "form": form_of(fm), "collar": list(collar), "collar_outline": [pts(o) for o in collars],
            "spec_form_equal": spec.form == fm,
            "spec_collar_equal": tuple(spec.collar) == tuple(collar),
            "kit_centre": pt(KT.centre(spec))}
        dump["joints"][key] = record(J.joint(ctx, NAMES[key]))
    for joint in ST.joints_at(ctx):
        dump["joints_at"].append({"gallery": joint.key, "deg": joint.deg, "tower_name": joint.name,
                                  "record": record(joint.record)})

with open(out, "w") as f:
    json.dump(dump, f, indent=1)
print("dump_form_joints: wrote %s (%d towers, %d joints)" % (out, len(dump["towers"]), len(dump["joints_at"])))
