#!/usr/bin/env python3
"""Where the stadium roof seats on the towers (studio/context/seoul_towers_roof_seat.py) on the plan core's real ctx,
with every tower's design loft (as seoul_towers_loft_test switches it on): face_band's outline, facade depths, floor
lines and drum-side facets for each tower over the roof's band. Run from the repo root:
    python3 studio/context/tests/seoul_towers_roof_seat_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_joint as TJ  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_roof_seat as RS  # noqa: E402

BAND = (100.0, 140.0)    # the roof's band round its springs at about z 120 (answer 123), as b1 reads it
FAILS = []


def report(ok, msg):
    print(("PASS " if ok else "FAIL ") + msg)
    if not ok:
        FAILS.append(msg)


def make_ctx():
    objects, constants, _ = PLAN["load_archive"]()
    return PLAN["Ctx"](objects, constants)


def raises(fn):
    try:
        fn()
    except ValueError:
        return True
    return False


def check_face_band(ctx):
    design = {t["key"]: t for t in ST.tower_records(ctx, sources={k: TL.DESIGN for k in TL.SOURCE})}
    root = (ctx.root.x, ctx.root.y)
    for key in RS.TOWER_KEYS:
        fb = RS.face_band(ctx, key, *BAND)
        t = design[key]
        zs = (BAND[0], (BAND[0] + BAND[1]) / 2, BAND[1])
        same = all(fb[RS.FB_OUTLINE_AT](z) == ST.envelope(t, z) for z in zs)
        report(same and all(TL.area(fb[RS.FB_OUTLINE_AT](z)) > 0 for z in zs) and fb[RS.FB_SIDES] == t["sides"],
               f"{key} face_band: outline_at is the design loft's envelope, CCW, {fb[RS.FB_SIDES]} sides")
        want_rings = [z for z, _ in t["rings"] if BAND[0] < z < BAND[1]]
        report(fb[RS.FB_RINGS] == want_rings, f"{key} face_band: rings in the band {fb[RS.FB_RINGS]}")
        depths = (fb[RS.FB_GLASS_IN], fb[RS.FB_GLASS_T], fb[RS.FB_MULLION_D], fb[RS.FB_FIN_D], fb[RS.FB_SLAB_OUT],
                  fb[RS.FB_SET])
        report(depths == (ST.TIER["glass_in"], ST.KIT_GLASS_T, ST.TIER["fin2_d"], ST.TIER["fin_d"],
                          ST.TIER["slab_out"], ST.SET), f"{key} face_band: the facade's depths {depths}")
        want_slabs = [z for _, z in ST.floor_lines(t) if BAND[0] <= z <= BAND[1]]
        report(fb[RS.FB_SLABS] == want_slabs and len(want_slabs) > 0, f"{key} face_band: floor lines "
                                                                       f"{fb[RS.FB_SLABS]}")
        j = ST.joint(ctx, RS.NAME_EN[key])
        bearing = DL.angle_of(ctx, j[TJ.J_CENTRE])
        poly = fb[RS.FB_OUTLINE_AT](sum(BAND) / 2)
        near = DL.ray_hits(poly, root, bearing)[0]
        hit = (root[0] + near * math.cos(math.radians(bearing)), root[1] + near * math.sin(math.radians(bearing)))
        on = min(range(len(poly)), key=lambda k: _seg_dist(hit, poly[k], poly[(k + 1) % len(poly)]))
        nrm = RS.facet_normals(poly)
        facing = all(nrm[k][0] * (root[0] - poly[k][0]) + nrm[k][1] * (root[1] - poly[k][1]) > 0
                     for k in fb[RS.FB_DRUM_SIDE])
        report(on in fb[RS.FB_DRUM_SIDE] and facing and fb[RS.FB_CENTRE] == j[TJ.J_CENTRE],
               f"{key} face_band: drum side {fb[RS.FB_DRUM_SIDE]} holds the facet on the bearing ({on}), each "
               f"facing the root")
    report(raises(lambda: RS.face_band(ctx, "Tower", *BAND)) and raises(lambda: RS.face_band(ctx, "Needle", 0, 10))
           and raises(lambda: RS.face_band(ctx, "Needle", 140, 100)),
           "face_band raises on an unknown tower, a band in the lobby and a band upside down")
    report(RS.SLOT_W == 2.0, f"SLOT_W {RS.SLOT_W} (b3's value, answer 127)")


def _seg_dist(p, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    t = max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / (dx * dx + dy * dy)))
    return math.hypot(p[0] - a[0] - dx * t, p[1] - a[1] - dy * t)


def main():
    ctx = make_ctx()
    check_face_band(ctx)
    print("ALL PASS" if not FAILS else f"{len(FAILS)} FAILED")
    sys.exit(1 if FAILS else 0)


if __name__ == "__main__":
    main()
