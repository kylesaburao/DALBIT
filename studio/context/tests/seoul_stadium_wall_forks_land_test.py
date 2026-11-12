"""Offline test of where the tie's end runs land (seoul_stadium_wall_forks_land.py, brief 60): on made-up towers, then
the real plan's crossings (seoul_stadium_wall_forks.layout_on) on the built towers (seoul_stadium_wall_forks_faces
.from_kit: the kit specs, NEEDLE's drum-side fin as trimmed at the stadium, the stone pilasters round rig columns 004,
005 and 006).

Run from the repo root: python3 studio/context/tests/seoul_stadium_wall_forks_land_test.py

Each check names the failure it catches:
- segment_gap: a closest point taken off a segment's ends (an infinite line's distance), or a wrong distance;
- contact on a made-up collared tower: a line coming down on the collar's top read as an upright face (so it would keep
  its line and straddle the top), a line meeting the shaft's face read as level, or a contact off the stone's edge;
- land on the made-up tower: a run meeting the face inside the plate band re-aimed, a run coming down on the top or
  meeting the face above the band kept straight, a re-aimed plate's bottom off SHOE_BAND_Z, or its aim not AIM_OFF
  off the tower's bearing on its own side;
- the real plan on the built towers: an end run re-aimed into the stadium (every one keeps its end chord's line; the
  re-aim brief 60's Corrections list is the Rust tie's, MARGIN's note), a plate off its face (its back's nine points
  off COPLANAR_SET from the outline by MARGIN or more, a gap under MARGIN an INFO line) or inside the built stone,
  NEEDLE's two plates off the drum-side fin's sides, the SKY GATE to NEEDLE run's first off column 004's pilaster, or
  two end runs' axes nearer than the tie's depth.
A plate line roof_accepted lists for this suite (SUITE_FORKS_LAND: NEEDLE's two plates over its fin stub's top) prints
ACCEPTED instead of FAIL and isn't counted; any other figure still fails, and so does a listed line not reported.
Ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)

import roof_accepted  # noqa: E402
import seoul_plan  # noqa: E402
import seoul_stadium_wall_forks as forks  # noqa: E402
import seoul_stadium_wall_forks_faces as faces  # noqa: E402
import seoul_stadium_wall_forks_land as landing  # noqa: E402
import seoul_stadium_wall_forks_tie as tie  # noqa: E402
import seoul_stadium_wall_forks_tie_checks as tie_checks  # noqa: E402
import seoul_tower_needle as needle  # noqa: E402
import seoul_tower_needle_spec as needle_spec  # noqa: E402
import seoul_tower_skygate as skygate  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as tr  # noqa: E402

TOL = 1e-6
fails = 0


def check(ok: bool, label: str) -> None:
    global fails
    print(("PASS " if ok else "FAIL ") + label)
    if not ok:
        fails += 1


# --- made-up towers (test data, not Kit values) -----------------------------------------------------------------------
HALF, COLLAR, TOP = 50.0, 20.0, 67.0          # a square shaft, its collar's proud and top
ROOT = (-400.0, 0.0)                           # the stadium's centre, west of the tower: the drum face is x = -HALF


def made_up_face() -> faces.TowerFace:
    def square(h: float) -> list[tuple[float, float]]:
        return [(-h, -h), (h, -h), (h, h), (-h, h)]

    def outlines_at(z: float) -> list[list[tuple[float, float]]]:
        return [square(HALF + COLLAR)] if z < TOP else [square(HALF)]

    def distance(p: tie.Vec) -> float:
        return tie.outlines_distance(outlines_at(p[2]), (p[0], p[1]))

    return faces.TowerFace("Made", outlines_at, tie.no_trim, distance, lambda z: [square(HALF)])


def test_segment_gap() -> None:
    o = (0.0, 0.0, 0.0)
    check(abs(landing.segment_gap(o, (1.0, 0.0, 0.0), (0.5, -1.0, 2.0), (0.5, 1.0, 2.0)) - 2.0) < TOL,
          "segment_gap: crossing segments a height apart")
    check(abs(landing.segment_gap(o, (1.0, 0.0, 0.0), (3.0, -1.0, 0.0), (3.0, 1.0, 0.0)) - 2.0) < TOL,
          "segment_gap: the nearest point at a segment's end, not on its line")
    check(abs(landing.segment_gap(o, (1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (1.0, 1.0, 0.0)) - 1.0) < TOL,
          "segment_gap: parallel segments")


def test_contact(face: faces.TowerFace) -> None:
    onto_top = tr.unit((1.0, 0.0, -0.3))
    at = (-HALF - COLLAR - 30.0, 0.0, TOP + 10.0)
    c = landing.contact(face.outlines_at, at, onto_top)
    check(c is not None and c.level and abs(c.point[2] - TOP) < tie.FIT_TOL,
          "contact: a line coming down on the collar's top is level, at the top")
    at = (-HALF - 40.0, 0.0, TOP + 12.0)
    c = landing.contact(face.outlines_at, at, tr.unit((1.0, 0.1, -0.05)))
    check(c is not None and not c.level and abs(c.point[0] + HALF) < tie.FIT_TOL,
          "contact: a line meeting the shaft's face is upright, on the face")


def run_from(face: faces.TowerFace, y: float, z: float, d: tie.Vec, label: str) -> tuple[tie.Vec, landing.Landing]:
    at = (-HALF - 40.0, y, z)
    return at, landing.land(face, ROOT, at, tr.unit(d), (0.0, 0.0, 1.0), label)


def test_land(face: faces.TowerFace) -> None:
    band = landing.SHOE_BAND_Z + 2.0
    _, kept = run_from(face, 20.0, band + 2.0, (1.0, -0.1, -0.05), "kept")
    check(not kept.aimed and kept.shoe.face.hit[2] < landing.SHOE_BAND_Z + kept.shoe.plate.sy,
          "land: a run meeting the face inside the plate band keeps its line")
    for y, z, d, why in ((20.0, TOP + 8.0, (1.0, 0.0, -0.3), "coming down on the collar's top"),
                         (-20.0, band + 20.0, (1.0, 0.1, -0.02), "meeting the face above the band")):
        at, got = run_from(face, y, z, d, why)
        bottom = min(p[2] for p in tie.back_corners(got.shoe.plate))
        check(got.aimed and abs(bottom - landing.SHOE_BAND_Z) <= tie.FIT_TOL,
              "land: a run %s is re-aimed, its plate's bottom at SHOE_BAND_Z (%.4f)" % (why, bottom))
        aim_y = got.shoe.face.hit[1] + (got.d[1] / got.d[0]) * (-HALF - got.shoe.face.hit[0])
        check(abs(aim_y - math.copysign(landing.AIM_OFF, at[1])) < tie.FIT_TOL,
              "land: the run %s aims AIM_OFF off the tower's bearing on its own side (%.4f)" % (why, aim_y))


# --- the real plan on the built towers --------------------------------------------------------------------------------
# Brief 60's Corrections item "The bronze tie's end runs on the new towers" lists the runs to re-aim at the drum face
# (GUST's two and the GUST to SKY GATE run's last); that re-aim is the Rust tie's target, not checked here: on the built
# towers every end run keeps its end chord's line.
MARGIN = 0.2   # studs: a plate gap off COPLANAR_SET under this reports INFO, far under what shows (the director's call
               # under docs/ops/rules.md "No invented checks")


def plate_points(shoe: tie.FaceShoe) -> list[tie.Vec]:
    """The plate's back: its corners, edges' middles and centre (the tie checks' nine points)."""
    p = shoe.plate
    back = tr.sub(p.c, tr.scale(p.y, p.sz / 2))
    up = tr.unit(tr.cross(p.x, p.y))
    return [tr.add(back, tr.add(tr.scale(p.x, i * p.sx / 2), tr.scale(up, j * p.sy / 2)))
            for i in (-1.0, 0.0, 1.0) for j in (-1.0, 0.0, 1.0)]


def on_outline(pt: tuple[float, float], outline: F.Outline) -> bool:
    return abs(tie.outlines_distance([outline], pt)) < tie.FIT_TOL


def test_real_plan() -> None:
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    towers = faces.from_kit(ctx)
    by_key = {t.key: t for t in towers}
    lay = forks.layout_on(ctx, towers)
    centre, bearing = needle.placed(ctx)
    n = needle_spec.fin_normal(needle_spec.FIN_DRUM, bearing)
    across = (-n[1], n[0])
    pilaster = skygate.pilaster(ctx, skygate.form(ctx), skygate.HOUSED_IDS[0]).plan.outline
    accepted = roof_accepted.Ledger(roof_accepted.SUITE_FORKS_LAND)
    for t in lay.ties:
        ends = ((t.nodes[0], t.nodes[1], t.pieces[0].lines[1]), (t.nodes[-1], t.nodes[-2], t.pieces[-1].lines[0]))
        for (j, nxt, line), (key, shoe) in zip(ends, t.shoes):
            label = "%s at %s" % (t.key, key)
            chord = tr.unit(tr.sub(lay.crossings[j].centre, lay.crossings[nxt].centre))
            aimed = tr.length(tr.sub(line.out, chord)) > TOL
            check(not aimed, "%s: keeps the end chord's line (no run re-aimed into the stadium)" % label)
            face = by_key[key]
            pts = plate_points(shoe)
            gaps = [tie.outlines_distance(face.outlines_at(p[2]), (p[0], p[1])) for p in pts]
            stone = min(face.distance(p) for p in pts)
            off = max(abs(g - tie.SET) for g in gaps)
            line_ = "%s: the plate whole on one face, COPLANAR_SET off it (gaps %.4f to %.4f, stone %.4f)" % (
                label, min(gaps), max(gaps), stone)
            if off > tie.FIT_TOL and off < MARGIN and stone >= tie.SET - tie.FIT_TOL:
                print("INFO %s, within MARGIN %g" % (line_, MARGIN))
            elif off <= tie.FIT_TOL and stone >= tie.SET - tie.FIT_TOL:
                check(True, line_)
            else:
                accepted.check(False, line_, check)
            fa, fb = shoe.face.facet
            if key == V.TOWER_NEEDLE:
                side = [(p[0] - centre[0]) * across[0] + (p[1] - centre[1]) * across[1] for p in (fa, fb)]
                check(any(all(abs(abs(s) - needle_spec.FIN_THICK / 2) < tie.FIT_TOL and s * k > 0 for s in side)
                          for k in (-1, 1)),
                      "%s: on the drum-side fin's side (the facet %.3f and %.3f across from its middle)" % (
                          label, side[0], side[1]))
            if (t.key, key) == ("SkyGateNeedle", V.TOWER_SKYGATE):
                check(on_outline(fa, pilaster) and on_outline(fb, pilaster), "%s: on column 004's pilaster" % label)
    axes = tie_checks.end_axes(lay)
    least = min(landing.segment_gap(a0, a1, b0, b1) for i, (_, a0, a1) in enumerate(axes) for _, b0, b1 in axes[i + 1:])
    check(least >= tie.TIE_H, "the end runs' axes at least the tie's depth apart (least %.3f)" % least)
    accepted.close(check)


face = made_up_face()
test_segment_gap()
test_contact(face)
test_land(face)
test_real_plan()
print("ALL PASS" if fails == 0 else "%d FAIL" % fails)
sys.exit(1 if fails else 0)
