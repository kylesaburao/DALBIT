#!/usr/bin/env python3
"""The stadium wall's side of the towers' collar joints (studio/context/seoul_stadium_wall_joints.py, brief 60), on the
real plan core's ctx: with the face seam off (patched off) nothing is built or checked and the roles stay where they
are; with it on the band moves to the Stadium's roles; the
block and band of seoul_stadium_joint_block_test's made-up NEEDLE build on a writer, publish as the band's run and pass
the checks, which fail a stadium part dropped into the block. Run from the repo root:
    python3 studio/context/tests/seoul_stadium_wall_joints_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
from __future__ import annotations

import sys
from pathlib import Path
from typing import Any

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
sys.path.insert(0, str(CONTEXT / "tests"))
import seoul_plan  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_stadium_joint_band_test as BandT  # noqa: E402
import seoul_stadium_joint_block as JB  # noqa: E402
import seoul_stadium_joint_block_test as BT  # noqa: E402
import seoul_stadium_wall_forks_faces as faces  # noqa: E402
import seoul_stadium_wall_joints as WJ  # noqa: E402
import seoul_stadium_wall_line_runs as LR  # noqa: E402
import seoul_stadium_wall_lines as WL  # noqa: E402

RING = 1                  # NEEDLE's joint is GalleryA's, the first ring
STRAY = "house.stadium.stray.001"
FAR = 1000.0              # studs: an outline this far beyond the collar, which the bearing ray meets later

failures: list[str] = []


def check(ok: bool, msg: str) -> None:
    print("%s %s" % ("PASS" if ok else "FAIL", msg))
    if not ok:
        failures.append(msg)


def check_seam_off(ctx: Any) -> None:
    """Catches anything built, checked or moved while the face seam is off (patched off here: the train runs it on),
    the Stadium as it was."""
    on = faces.FACES_FROM_KIT
    faces.FACES_FROM_KIT = False
    try:
        w = SR.RowWriter()
        built = WJ.build(ctx, w)
        quiet = (WJ.towers(ctx) == [] and WJ.block_keys(ctx) == set() and built == 0
                 and len(w.decoded()[SR.KEY_PARTS]) == 0 and WJ.checks(ctx, w.tables()) == [])
        roles = LR.stadium_roles() == WL.STADIUM_ROLES and LR.tower_roles() == WL.TOWER_ROLES
    finally:
        faces.FACES_FROM_KIT = on
    check(quiet, "the seam off: no tower, no block key, no row, no check")
    check(roles, "the seam off: the collar band stays the Towers section's role")


def check_seam_on() -> None:
    """Catches the collar band published twice or by neither section once the seam is on."""
    on = faces.FACES_FROM_KIT
    faces.FACES_FROM_KIT = True
    try:
        stadium, towers = LR.stadium_roles(), LR.tower_roles()
    finally:
        faces.FACES_FROM_KIT = on
    check(stadium == WL.STADIUM_ROLES + WL.TOWER_ROLES and towers == (),
          "the seam on: the collar band is the Stadium's role and the Towers' none")


def check_collar_pick(ctx: Any, j: JB.Joint) -> None:
    """Catches the collar taken from another outline at the street (one the bearing ray meets later)."""
    far = [(x + FAR, y) for x, y in j.collar]
    got = WJ._collar(ctx, [far, list(j.collar)], j.bearing, "Needle")
    check(got == list(j.collar), "the collar is the outline the bearing ray meets first")


def check_build_and_checks(ctx: Any, j: JB.Joint) -> None:
    """Catches the block or band missing from the writer, the band's run unpublished, the checks failing the tower's
    own rows, or passing a stadium part in the block."""
    tower = WJ.JointTower("Needle", j, BandT.neck_of(ctx, j), RING)
    w = SR.RowWriter()
    count = WJ.build_towers(ctx, w, [tower])
    domains, show = LR.publish(w, WL.TOWER_ROLES)
    parts = w.decoded()[SR.KEY_PARTS]
    check(count == len(parts) > 0 and [d["id"] for d in domains] == [WL.run_id(WL.RING_BAND, RING)] and len(show) == 1,
          "%d rows for NEEDLE's block and band, the band published as %s" % (count, WL.run_id(WL.RING_BAND, RING)))
    own = WJ.checks_towers(ctx, w.tables(), [tower])
    check(len(own) == 2 and all(ok for ok, _ in own), "the checks pass on the tower's own rows: "
          + "; ".join(m for _, m in own))
    piece = JB.block_pieces(ctx, j)[0]
    cx, cy = sum(p[0] for p in piece) / len(piece), sum(p[1] for p in piece) / len(piece)
    z0, z1 = JB.block_z(ctx)
    meta = w.meta(STRAY, "stadium", "stray", "Stray")
    w.box(cx, cy, (z0 + z1) / 2, 1.0, 1.0, 1.0, finish=SR.FINISH_PALETTE + "Oak", meta=meta, model=WJ.SECTION_MODEL)
    hit = WJ.checks_towers(ctx, w.tables(), [tower])
    check(not hit[0][0] and STRAY in hit[0][1], "a stadium part in the block fails: " + hit[0][1])


def main() -> int:
    objects, constants, _ = seoul_plan.load_archive()
    ctx = seoul_plan.Ctx(objects, constants)
    j = BT.needle(ctx)
    check_seam_off(ctx)
    check_seam_on()
    check_collar_pick(ctx, j)
    check_build_and_checks(ctx, j)
    if failures:
        print("%d FAILED" % len(failures))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
