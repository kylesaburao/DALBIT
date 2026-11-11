"""Offline test of where the tie's end runs land (seoul_stadium_wall_forks_land.py, brief 60): on made-up towers, then
the real plan's crossings (seoul_stadium_wall_forks.layout_on) on stand-ins for the brief 60 towers (b3's probe: kit
specs with the collar to the drum's top, NEEDLE's drum-side fin, and stone pilasters round rig columns 004, 005 and
006).

Run from the repo root: python3 studio/context/tests/seoul_stadium_wall_forks_land_test.py

Each check names the failure it catches:
- segment_gap: a closest point taken off a segment's ends (an infinite line's distance), or a wrong distance;
- contact on a made-up collared tower: a line coming down on the collar's top read as an upright face (so it would keep
  its line and straddle the top), a line meeting the shaft's face read as level, or a contact off the stone's edge;
- land on the made-up tower: a run meeting the face inside the plate band re-aimed, a run coming down on the top or
  meeting the face above the band kept straight, a re-aimed plate's bottom off SHOE_BAND_Z, or its aim not AIM_OFF
  off the tower's bearing on its own side;
- the real plan on the stand-ins: a run re-aimed or kept straight against brief 60's list (GUST's two and the GUST to
  SKY GATE run's last re-aimed; NEEDLE's two onto the fin's sides and the SKY GATE to NEEDLE run's first onto column
  004's pilaster kept straight), a plate not whole on one face (its back's nine points not all COPLANAR_SET off the
  outline) or inside the built stone, a re-aimed plate's bottom off SHOE_BAND_Z, or two end runs' axes nearer than
  the tie's depth.
Ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)

import seoul_plan  # noqa: E402
import seoul_roof as roof  # noqa: E402
import seoul_stadium_wall_forks as forks  # noqa: E402
import seoul_stadium_wall_forks_faces as faces  # noqa: E402
import seoul_stadium_wall_forks_land as landing  # noqa: E402
import seoul_stadium_wall_forks_tie as tie  # noqa: E402
import seoul_stadium_wall_forks_tie_checks as tie_checks  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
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


# --- the brief 60 stand-ins on the real plan (test data from b3's probe, not Kit values) ------------------------------
SHAFT = {V.TOWER_NEEDLE: ((2255.80, -200.0), 550.0, 550.0), V.TOWER_GUST: ((1459.31, 232.89), 560.0, 430.0),
         V.TOWER_SKYGATE: ((1470.43, -616.362), 565.0, 395.0)}            # centre, w, d
CHAMFER, H, DRUM_TOP = 0.15, 600.0, 67.0
FIN_Y, FIN_P, FIN_H, FIN_IN = (-260.0, -140.0), 140.0, 2600.0, 10.0   # NEEDLE's fin: y span, projection, taper height
COLUMNS = {V.TOWER_SKYGATE: [((1607.65, -460.8), -109.5, 125.75)],
           V.TOWER_GUST: [((1607.65, 60.8), 109.5, 121.67), ((1520.32, 10.38), 130.5, 121.67)]}   # centre, yaw, top
COLUMN_W = 12.07                       # the rig columns' envelope: a pilaster's sides stand on it
AIMED = {("NeedleGust", V.TOWER_GUST), ("GustSkyGate", V.TOWER_GUST), ("GustSkyGate", V.TOWER_SKYGATE)}


def pilaster(centre: tuple[float, float], yaw: float, tower: tuple[float, float]) -> F.Outline:
    """A column's stone pilaster: its sides on the column's envelope, from the column's far face into the shaft."""
    u = (math.cos(math.radians(yaw)), math.sin(math.radians(yaw)))
    axes = [u, (-u[1], u[0]), (-u[0], -u[1]), (u[1], -u[0])]
    to = (tower[0] - centre[0], tower[1] - centre[1])
    a = max(axes, key=lambda e: e[0] * to[0] + e[1] * to[1])
    b = (-a[1], a[0])
    deep, half = a[0] * to[0] + a[1] * to[1], COLUMN_W / 2

    def at(s: float, t: float) -> tuple[float, float]:
        return (centre[0] + a[0] * s + b[0] * t, centre[1] + a[1] * s + b[1] * t)

    return (at(-half, -half), at(deep, -half), at(deep, half), at(-half, half))


def stand_in(key: str, root: tuple[float, float]) -> faces.TowerFace:
    c, w, d = SHAFT[key]
    turn = math.degrees(math.atan2(c[1] - root[1], c[0] - root[0])) - 90.0
    shape = F.chamfered(c, w, d, CHAMFER, turn)
    collar = tuple(DL.offset(list(shape.points), V.COLLAR_PROUD))
    proud = [SP.Proud(V.EDGE_COLLAR, 0.0, DRUM_TOP, lambda z: [collar])]
    for col, yaw, top in COLUMNS.get(key, []):
        outline = pilaster(col, yaw, c)
        proud.append(SP.Proud(V.EDGE_FIN, DRUM_TOP, top, lambda z, o=outline: [o]))
    if key == V.TOWER_NEEDLE:
        face = c[0] - d / 2

        def fin(z: float) -> list[F.Outline]:
            x = face - FIN_P * (1 - z / FIN_H)
            return [((x, FIN_Y[0]), (face + FIN_IN, FIN_Y[0]), (face + FIN_IN, FIN_Y[1]), (x, FIN_Y[1]))]
        proud.append(SP.Proud(V.EDGE_FIN, DRUM_TOP, H, fin))
    spec = SP.TowerSpec(key, F.Form((F.Block(shape, shape, 0.0, H),)), (), V.PATTERN_AJASAL, (0.0, DRUM_TOP),
                        tuple(proud))
    return faces.kit_face(spec)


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
    root = (ctx.root.x, ctx.root.y)
    towers = [stand_in(t.key, root) for t in roof.inputs(ctx).towers]
    by_key = {t.key: t for t in towers}
    lay = forks.layout_on(ctx, towers)
    for t in lay.ties:
        ends = ((t.nodes[0], t.nodes[1], t.pieces[0].lines[1]), (t.nodes[-1], t.nodes[-2], t.pieces[-1].lines[0]))
        for (j, nxt, line), (key, shoe) in zip(ends, t.shoes):
            label = "%s at %s" % (t.key, key)
            chord = tr.unit(tr.sub(lay.crossings[j].centre, lay.crossings[nxt].centre))
            aimed = tr.length(tr.sub(line.out, chord)) > TOL
            check(aimed == ((t.key, key) in AIMED), "%s: %s, as brief 60 lists" % (
                label, "re-aimed at the drum face" if aimed else "keeps the end chord's line"))
            face = by_key[key]
            pts = plate_points(shoe)
            gaps = [tie.outlines_distance(face.outlines_at(p[2]), (p[0], p[1])) for p in pts]
            stone = min(face.distance(p) for p in pts)
            check(max(abs(g - tie.SET) for g in gaps) <= tie.FIT_TOL and stone >= tie.SET - tie.FIT_TOL,
                  "%s: the plate whole on one face, COPLANAR_SET off it (gaps %.4f to %.4f, stone %.4f)"
                  % (label, min(gaps), max(gaps), stone))
            bottom = min(p[2] for p in pts)
            if aimed:
                check(abs(bottom - landing.SHOE_BAND_Z) <= tie.FIT_TOL,
                      "%s: the plate's bottom at SHOE_BAND_Z (%.4f)" % (label, bottom))
            fa, fb = shoe.face.facet
            if key == V.TOWER_NEEDLE:
                check(any(all(abs(p[1] - y) < tie.FIT_TOL for p in (fa, fb)) for y in FIN_Y),
                      "%s: on the fin's side (facet y %.3f)" % (label, fa[1]))
            if (t.key, key) == ("SkyGateNeedle", V.TOWER_SKYGATE):
                col, yaw, _ = COLUMNS[key][0]
                outline = pilaster(col, yaw, SHAFT[key][0])
                check(on_outline(fa, outline) and on_outline(fb, outline), "%s: on column 004's pilaster" % label)
    axes = tie_checks.end_axes(lay)
    least = min(landing.segment_gap(a0, a1, b0, b1) for i, (_, a0, a1) in enumerate(axes) for _, b0, b1 in axes[i + 1:])
    check(least >= tie.TIE_H, "the end runs' axes at least the tie's depth apart (least %.3f)" % least)


face = made_up_face()
test_segment_gap()
test_contact(face)
test_land(face)
test_real_plan()
print("ALL PASS" if fails == 0 else "%d FAIL" % fails)
sys.exit(1 if fails else 0)
