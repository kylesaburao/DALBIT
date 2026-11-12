#!/usr/bin/env python3

After a new dump, copy (or sample) it into tests/fixtures/face_query.json, then record the inputs it was dumped from:
SEOUL_ORACLE_RECORD=1 cargo test -p seoul-towerkit --test oracle
(rewrites tests/fixtures/face_query.inputs; until then the test prints STALE ORACLE face_query and skips whenever the
repo inputs it names have moved since the last record).
"""The seoul-towerkit oracle (brief 62 order item 3, step A3): the Python face query, the roof's stone reads and
KitFins evaluated on each kit tower's spec at heights through the roof band, dumped as JSON for the Rust crate's
oracle test (tests/oracle.rs; SEOUL_ORACLE_FACE_QUERY=<out.json> names this output, and without it the test reads
tests/fixtures/face_query.json, the subset sample_face_query.py keeps of it).

Run: python3 -I tools/rs/seoul-towerkit/oracle/dump_face_query.py <repo> <out.json>
It loads the seoul modules (the archive and the tower modules); nothing is written but <out.json>.

What it dumps, per tower (seoul_towerkit_face.TOWER_MODULES' order), inside seoul_face_cuts.placing(ctx) as the
roof reads the towers:
- the spec as data, so the Rust test builds its TowerStoneSpec from it: the form's blocks (points, kinds, z0, z1),
  its centre and bearing (placed / placement) and collar outlines (meeting_outlines), the bands, the collar, the
  zones, and each proud solid's kind, z0, z1 and law. A NEEDLE fin (seoul_tower_needle_plan._fin_outlines) is the
  needle_fin law with its closure's centre, bearing and k; every other solid is fixed, and the dump refuses one whose
  outlines change between the heights it holds (the Fixed claim checked, not assumed). Each solid's outlines are
  dumped at every height it holds too;
- per height: face_section(spec, z, cuts=False) (outlines, and edges as a, b, normal, kind, depth), stone_at's and
  edge_stone_at's loop (with the index stone_at chose among the section's loops) and KitFins' places, stone,
  footprints, exposed and faces; a ValueError is dumped as {"error": message};
- KitFins.shadows over the roof band's TOWER_SAMPLES heights.

The heights are derived here, never typed: the roof band (seoul_roof.roof_band over seoul_roof.trusses), a grid every
GRID_STEP through it, its TOWER_SAMPLES heights (seoul_roof._band_heights, which reads seoul_roof_dims.TOWER_SAMPLES), and each breakpoint in the band with the
floats either side of it (math.nextafter): every block's z0 and z1, every band's bottom, top and lifted top, every
proud solid's z0 and z1, each collar's eave bottom, top and lifted top, NEEDLE's course boundaries and fin pieces.

Every float is written as a JSON string of its repr, so the Rust side parses it exactly (f64::from_str); the Kit
values the Python read are dumped too, so the test can refuse a dump made from another Kit.
"""
from __future__ import annotations

import dataclasses
import json
import math
import os
import runpy
import sys
from types import SimpleNamespace

GRID_STEP = 0.25                     # studs: the height grid through the roof band
NEEDLE_FIN_LAW = "_fin_outlines."    # the qualname prefix of NEEDLE's fin law (seoul_tower_needle_plan)


def enc(x):
    """x with every float as its repr string, tuples as lists."""
    if isinstance(x, float):
        return repr(x)
    if isinstance(x, (list, tuple)):
        return [enc(v) for v in x]
    if isinstance(x, dict):
        return {k: enc(v) for k, v in x.items()}
    return x


def outline(o):
    return [[float(p[0]), float(p[1])] for p in o]


def shape(s):
    return {"points": outline(s.points), "kinds": list(s.kinds)}


def guarded(fn):
    try:
        return fn()
    except ValueError as e:
        return {"error": str(e)}


def law(p, heights):
    fn = p.outlines
    qual = getattr(fn, "__qualname__", "")
    if qual.startswith(NEEDLE_FIN_LAW) and fn.__closure__ is not None:
        cells = dict(zip(fn.__code__.co_freevars, (c.cell_contents for c in fn.__closure__)))
        return {"needle_fin": {"centre": [float(cells["centre"][0]), float(cells["centre"][1])],
                               "bearing": float(cells["bearing"]), "k": int(cells["k"])}}
    base = [outline(o) for o in fn(p.z0)]
    for z in [z for z in heights if p.holds(z)] + [math.nextafter(p.z1, -math.inf)]:
        if [outline(o) for o in fn(z)] != base:
            raise SystemExit("dump_face_query: a %s solid (%r..%r, %s) changes with z at %r: not a Fixed law"
                             % (p.kind, p.z0, p.z1, qual, z))
    return {"fixed": base}


def breakpoints(spec, V, S, key, needle_key):
    out = []
    for b in spec.form.blocks:
        out += [b.z0, b.z1]
    for top in spec.bands:
        out += [top - V.BAND_H, top, top + V.BAND_LIFT]
    for p in spec.proud:
        out += [p.z0, p.z1]
        if p.kind == V.EDGE_COLLAR:
            out += [p.z1 - V.BAND_H, p.z1 + V.BAND_LIFT]
    if key == needle_key:
        for z0, z1 in S.SPANS:
            out += [z0, z1]
        for k in range(len(S.FIN_TOPS)):
            for piece in S.fin_pieces(k):
                out += [piece.z0, piece.z1]
    return out


def main():
    repo, out_path = sys.argv[1], sys.argv[2]
    ctxdir = os.path.join(repo, "studio", "context")
    sys.path.insert(0, ctxdir)
    plan = runpy.run_path(os.path.join(ctxdir, "seoul_plan.py"), run_name="notmain")
    objects, constants, _ = plan["load_archive"]()
    ctx = plan["Ctx"](objects, constants)
    import seoul_face_cuts as FCX
    import seoul_roof as R
    import seoul_roof_fin_holes as FH
    import seoul_roof_kit_faces as KFA
    import seoul_tower_gust as GUST
    import seoul_tower_needle as NEEDLE
    import seoul_tower_needle_spec as S
    import seoul_tower_skygate as SKYGATE
    import seoul_towerkit_face as KF
    import seoul_towerkit_form as F
    import seoul_towerkit_values as V
    import seoul_towers_values as TV

    placements = {V.TOWER_NEEDLE: NEEDLE.placed, V.TOWER_GUST: GUST.placement, V.TOWER_SKYGATE: SKYGATE.placement}
    root = (ctx.root.x, ctx.root.y)
    towers = []
    with FCX.placing(ctx):
        z0, z1 = R.roof_band(ctx, R.trusses(ctx))
        samples = R._band_heights(SimpleNamespace(edges_at=None), z0, z1)
        grid = [z0 + GRID_STEP * j for j in range(int((z1 - z0) / GRID_STEP) + 1)] + [z1]
        for key in KF.TOWER_MODULES:
            spec = KF.tower_spec(ctx, key)
            centre, bearing = placements[key](ctx)
            marks = [b for b in breakpoints(spec, V, S, key, V.TOWER_NEEDLE) if z0 <= b <= z1]
            near = [m for b in marks for m in (math.nextafter(b, -math.inf), b, math.nextafter(b, math.inf))]
            heights = sorted({z for z in grid + samples + near if z0 <= z <= z1})
            stone = KFA.stone_at(spec, root)
            edge_stone = KFA.edge_stone_at(spec, root)
            fins = FH.KitFins(spec)
            no_fins = dataclasses.replace(spec, proud=tuple(p for p in spec.proud if p.kind != KF.EDGE_FIN))
            queries = []
            for z in heights:
                face = guarded(lambda: KF.face_section(spec, z, cuts=False))
                q = {"z": z}
                if isinstance(face, dict):
                    q["face"] = face
                else:
                    q["face"] = {"outlines": [outline(o) for o in face.outlines],
                                 "edges": [{"a": list(e.a), "b": list(e.b), "normal": list(e.normal),
                                            "kind": e.kind, "depth": float(e.depth)} for e in face.edges]}

                def chosen(src, full):
                    o = src(z)   # raises the section's ValueError first when the section failed
                    loops = [outline(lp) for lp in full.outlines]
                    return {"index": loops.index(outline(o)), "outline": outline(o)}
                q["stone"] = guarded(lambda: chosen(stone, face))
                q["edge_stone"] = guarded(lambda: chosen(edge_stone, KF.face_section(no_fins, z, cuts=False)))
                q["fins"] = guarded(lambda: {
                    "places": fins.places(z),
                    "stone": [outline(o) for o in fins.stone(z)],
                    "footprints": [outline(o) for o in fins.footprints(z)],
                    "exposed": fins.exposed(z),
                    "faces": [[[list(a), list(b)] for a, b in fs] for fs in fins.faces(z)]})
                queries.append(q)
            towers.append({
                "key": key,
                "form": {"centre": [float(centre[0]), float(centre[1])], "bearing_deg": float(bearing),
                         "blocks": [{"bottom": shape(b.bottom), "top": shape(b.top), "z0": float(b.z0),
                                     "z1": float(b.z1)} for b in spec.form.blocks],
                         "collar_outline": [outline(o) for o in F.meeting_outlines(spec.form, F.MEETS_COLLAR)]},
                "bands": [float(b) for b in spec.bands],
                "collar": None if spec.collar is None else [float(spec.collar[0]), float(spec.collar[1])],
                "zones": [{"z0": float(zn.z0), "z1": float(zn.z1), "keep_every": zn.keep_every} for zn in spec.zones],
                "proud": [{"kind": p.kind, "z0": float(p.z0), "z1": float(p.z1), "law": law(p, heights),
                           "samples": [{"z": z, "outlines": [outline(o) for o in p.outlines(z)]}
                                       for z in heights if p.holds(z)]} for p in spec.proud],
                "queries": queries,
                "shadows": {"heights": samples, "hulls": guarded(lambda: [outline(h) for h in fins.shadows(samples)])},
            })
    kit = {"BAND_H": float(V.BAND_H), "BAND_PROUD": float(V.BAND_PROUD), "BAND_LIFT": float(V.BAND_LIFT),
           "BAND_LIFT_RUN": float(V.BAND_LIFT_RUN), "BAND_TIP": float(V.BAND_TIP), "EAVE_SEGS": int(V.EAVE_SEGS),
           "GLASS_SET": float(V.GLASS_SET), "PIER_SLOTS": int(V.PIER_SLOTS), "SLOT_W": float(V.SLOT_W),
           "SET": float(TV.SET)}
    with open(out_path, "w") as f:
        json.dump(enc({"root": list(root), "band": [z0, z1], "kit": kit, "towers": towers}), f)
    print("dump_face_query: %d towers, %d heights, wrote %s"
          % (len(towers), sum(len(t["queries"]) for t in towers), out_path))


if __name__ == "__main__":
    main()
