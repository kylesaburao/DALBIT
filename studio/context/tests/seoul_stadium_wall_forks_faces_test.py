"""Offline test of the forks' tower faces from the tower kit (seoul_stadium_wall_forks_faces.kit_face and proud_rows,
brief 60), on a made-up square tower spec with a collar, one fin and one cut (no tower module needed).

Run from the repo root: python3 studio/context/tests/seoul_stadium_wall_forks_faces_test.py

Each check names the failure it catches:
- outlines_at at a collar height reaching COLLAR_PROUD past the shaft, and above it back on the shaft: placement
  reading the bare form (a shoe placed inside the collar) or one height for every z;
- outlines_at above the collar reaching the fin's projection: the proud solids left out of placement;
- distance negative at the core and just inside a pier, positive outside: the sign turned over;
- distance in the pocket of a slot a cut covers negative, while the designed section (cuts off) reads it outside:
  the checks reading the designed stone instead of the stone as built (the cut flag swapped);
- trim_at on the kit's section empty: the band, fin or collar edges read as trim on top of the outline that already
  holds them;
- proud_rows on a made-up section: a row from a stone or recess edge, a row without its points on the pier plane
  (seoul_stadium_wall_forks_tie._proud skips a row wholly in front of the facet), a row pushed behind the plane, or
  a row not spanning z0..z1;
- face_shoe through kit_face: kit outlines in a form the shoe can't read, or a plate's back corner nearer the built
  stone than COPLANAR_SET.
Ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)

import seoul_stadium_wall_forks_faces as faces  # noqa: E402
import seoul_stadium_wall_forks_tie as tie  # noqa: E402
import seoul_towerkit_face as kitface  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_rhythm as R  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as tr  # noqa: E402

# Test data (a made-up tower, not Kit values): a square shaft, a collar at its foot, a fin on its east face, a cut
# over one slot of its south face above the collar.
HALF, H = 100.0, 600.0
COLLAR_TOP = 150.0
FIN_T, FIN_IN, FIN_PROJ = 12.0, 4.0, 10.0       # the fin's thickness, how far it reaches into the stone, its projection
CUT_Z0, CUT_Z1 = 300.0, 400.0
LOW, HIGH = COLLAR_TOP / 2, (CUT_Z0 + CUT_Z1) / 2   # a collar height and a height above it, inside the cut
TRIM_PROUD = 3.0
RUN, RUN_REACH = (0.5, 1.0, -0.1), 200.0   # an oblique run onto the south face (not square to it), and its reach
TOL = 1e-6

fails = 0


def check(ok: bool, label: str) -> None:
    global fails
    print(("PASS " if ok else "FAIL ") + label)
    if not ok:
        fails += 1


def square(half: float) -> F.Outline:
    return ((-half, -half), (half, -half), (half, half), (-half, half))


SOUTH_LEN = 2 * HALF
SLOT = R.slots(SOUTH_LEN)[0]            # the south face's first slot, from its west end
CUT = SP.Cut((-HALF + SLOT[0], -HALF), (-HALF + SLOT[1], -HALF), CUT_Z0, CUT_Z1)
COLLAR = SP.Proud(V.EDGE_COLLAR, 0.0, COLLAR_TOP, lambda z: [square(HALF + V.COLLAR_PROUD)])
FIN = SP.Proud(V.EDGE_FIN, 0.0, H, lambda z: [((HALF - FIN_IN, -FIN_T / 2), (HALF + FIN_PROJ, -FIN_T / 2),
                                                (HALF + FIN_PROJ, FIN_T / 2), (HALF - FIN_IN, FIN_T / 2))])
SPEC = SP.TowerSpec(V.TOWER_NEEDLE, F.Form((F.Block(F.shape(square(HALF)), F.shape(square(HALF)), 0.0, H),)), (),
                    V.PATTERN_AJASAL, (0.0, COLLAR_TOP), (COLLAR, FIN), (CUT,))


def xs(outlines) -> list[float]:
    return [p[0] for o in outlines for p in o]


def test_outlines(face: faces.TowerFace) -> None:
    low, high = face.outlines_at(LOW), face.outlines_at(HIGH)
    check(abs(min(xs(low)) + HALF + V.COLLAR_PROUD) < TOL, "outlines_at at a collar height reaches the collar")
    check(abs(min(xs(high)) + HALF) < TOL, "outlines_at above the collar is back on the shaft")
    check(abs(max(xs(high)) - HALF - FIN_PROJ) < TOL, "outlines_at above the collar reaches the fin's projection")


def test_distance(face: faces.TowerFace) -> None:
    check(face.distance((0.0, 0.0, HIGH)) < 0, "distance is negative at the core")
    check(face.distance((-HALF + 1.0, 0.0, HIGH)) < 0, "distance is negative just inside the west face's pier")
    check(face.distance((0.0, -HALF - 5.0, HIGH)) > 0, "distance is positive outside the south face")
    pocket = (-HALF + (SLOT[0] + SLOT[1]) / 2, -HALF + V.GLASS_SET / 2)
    designed = kitface.section_distance(kitface.face_section(SPEC, HIGH, cuts=False), pocket)
    check(designed > 0, "the designed section reads the cut slot's pocket as outside (the probe is in a slot)")
    check(face.distance((pocket[0], pocket[1], HIGH)) < 0, "distance reads the cut slot's pocket as stone (cuts on)")


def test_trim(face: faces.TowerFace) -> None:
    check(face.trim_at(LOW - 10.0, HIGH) == [], "trim_at on the kit's section is empty (its proud stone is outline)")
    z0, z1 = 50.0, 70.0
    a, b, n = (0.0, -HALF), (20.0, -HALF), (0.0, -1.0)
    section = kitface.FaceSection((), (
        kitface.FaceEdge((-20.0, -HALF), a, n, V.EDGE_STONE, 0.0),
        kitface.FaceEdge(a, b, n, V.EDGE_BAND, -TRIM_PROUD),
        kitface.FaceEdge(b, (40.0, -HALF), n, V.EDGE_RECESS, V.GLASS_SET),
    ))
    out = faces.proud_rows(section, z0, z1)
    check(len(out) == 1, "proud_rows keeps the negative-depth edge only")
    row = out[0] if out else []
    want = {(x, y, z) for z in (z0, z1) for x, y in (a, b, (a[0], a[1] - TRIM_PROUD), (b[0], b[1] - TRIM_PROUD))}
    check(len(row) == len(want) and all(any(math.dist(p, q) < TOL for q in row) for p in want),
          "proud_rows spans the pier plane to -depth in front, z0 to z1")


def test_shoe(face: faces.TowerFace) -> None:
    d = tr.unit(RUN)
    at = (-RUN[0] * RUN_REACH, -HALF - RUN[1] * RUN_REACH, HIGH - RUN[2] * RUN_REACH)   # the run meets the face at HIGH
    shoe = tie.face_shoe(face.outlines_at, at, d, tie.chord_up(d, [tie.UP]), face.trim_at)
    check(shoe is not None, "face_shoe lands on the kit's south face")
    if shoe is not None:
        near = min(face.distance(c) for c in tie.back_corners(shoe.plate))
        check(near >= tie.SET - tie.FIT_TOL - TOL, "the shoe plate's back corners stand COPLANAR_SET off the stone")


face = faces.kit_face(SPEC)
check(face.key == SPEC.key, "kit_face keeps the spec's key")
test_outlines(face)
test_distance(face)
test_trim(face)
test_shoe(face)
print("ALL PASS" if fails == 0 else "%d FAIL" % fails)
sys.exit(1 if fails else 0)
