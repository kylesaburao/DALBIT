#!/usr/bin/env python3
"""The design towers' foot ring in the stadium wall's construction (studio/context/seoul_towers_ring_plan.py, brief 56
item 8) on the plan core's real ctx: the pier pitch is two of the drum's bays at its glazing radius and the pier keeps
the drum pier's proportion; per design tower the piers march a pitch apart from the two door piers, which flank the
canopy, each footprint on one facet CORNER_CLEAR from its corners at every depth and clear of the end line; the
louvres stay out of the door and off the piers, evenly spaced between two piers at about the fins' pitch (but where
a corner moves one); the beam's cap covers the whole beam band with its top at the terrace's floor; the lobby's
ceiling and the ring's roof lose exactly the beam's band; an end carried on to the drum's outer line lands on it, over
the joint's opening; the glass cuts lie apart, one per pier; and no two of a pier's solids overlap.
Run from the repo root:
    python3 studio/context/tests/seoul_towers_ring_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_wall_dims as WD  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_joint as TJ  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402
import seoul_towers_ring_plan as RP  # noqa: E402

AREA_TOL = 1e-6        # a share: the areas are sums of the same polygons' pieces (float error only)
FAILS = []


def check(ok, what):
    print(("PASS " if ok else "FAIL ") + what)
    if not ok:
        FAILS.append(what)


def _ctx():
    objects, constants, _ = PLAN["load_archive"]()
    return PLAN["Ctx"](objects, constants)


def _area(polys):
    return sum(abs(LY.area(p)) for p in polys)


def _on_one_facet(plan, pier):
    """Every corner of the pier's footprint, at depth 0 and at its full depth, on the pier's facet of the chain at
    that depth, CORNER_CLEAR or more from the facet's ends."""
    half = RP.PIER_W / 2 + RP.SHOE_MARGIN
    for depth in (0.0, RP.PIER_D + RP.SHOE_MARGIN):
        chain = LY.Chain(LY.dedupe(DL.split(DL.offset(plan["base"], TJ.TERRACE_OUT - depth), plan["end_line"])[0]))
        arcs = [chain.nearest(RP.at(pier, a, depth)) for a in (-half, half)]
        k = chain.point(sum(arcs) / 2)[1]
        lo = chain.cum[k] + (RP.CORNER_CLEAR if k > 0 else -math.inf)
        hi = chain.cum[k + 1] - (RP.CORNER_CLEAR if k + 1 < chain.n else -math.inf)
        if not all(lo - LY.EPS <= s <= hi + LY.EPS for s in arcs):
            return False
    return True


def tower_cases(ctx, tower):
    plan = DP.design_plan(ctx, tower)
    key, pitch = tower["key"], plan["ring"]["pier_pitch"]
    piers = RP.pier_spots(plan)
    chain = RP.outer_chain(plan)
    gaps = [b.s - a.s for a, b in zip(piers, piers[1:])]
    s_mid = chain.nearest(plan["entrance_at"])
    door = DP.canopy_rect(plan)[2] + LY.SET + RP.PIER_W / 2
    left = max(p.s for p in piers if p.s < s_mid)
    right = min(p.s for p in piers if p.s > s_mid)
    check(len(piers) > 0 and all(g >= pitch / 2 - LY.EPS for g in gaps)
          and sum(1 for g in gaps if abs(g - pitch) <= LY.EPS) > len(gaps) / 2,
          f"{key}: {len(piers)} piers, every gap at least half a pitch, most a pitch ({min(gaps):.2f} to "
          f"{max(gaps):.2f})")
    check(s_mid - left >= door - LY.EPS and right - s_mid >= door - LY.EPS,
          f"{key}: the door piers flank the canopy ({s_mid - left:.2f} and {right - s_mid:.2f} from the door's middle, "
          f"{door:.2f} needed)")
    check(all(_on_one_facet(plan, p) for p in piers), f"{key}: every pier's footprint on one facet, clear of corners")
    check(all(RP.clear_of_ends(plan, p) for p in piers), f"{key}: every pier clear of the end line and end runs")
    fins = RP.fin_chain(plan)
    depth = plan["ring"]["lip_w"] + plan["ring"]["glow_w"] + (plan["ring"]["fin_d"] - LY.SET) / 2
    marks = [fins.nearest(RP.at(p, 0.0, depth)) for p in piers]
    louvres = [fins.nearest(p) for p, _, _ in RP.louvre_spots(plan, piers)]
    near = [s for s in louvres if any(abs(s - m) < RP.PIER_W / 2 + LY.SET for m in marks)]
    e0, e1 = plan["entrance"]
    door_mid = fins.nearest(plan["entrance_at"])
    in_door = [s for s in louvres if abs(s - door_mid) < (e1 - e0) / 2]
    spaced = []
    for a, b in zip(marks, marks[1:]):
        inner = sorted(s for s in louvres if a < s < b)
        steps = [y - x for x, y in zip([a] + inner, inner + [b])]
        if a > door_mid or b < door_mid:
            spaced.append(max(steps) - min(steps))
    shift = 2 * plan["ring"]["fin_t"]   # a louvre within FIN_T of a corner stands on the corner instead
    check(len(louvres) > 0 and len(near) == 0 and len(in_door) == 0 and max(spaced) <= shift,
          f"{key}: {len(louvres)} louvres, none on a pier or in the door, evenly spaced between piers (spread "
          f"{max(spaced):.3f}, at most {shift:.3f} where a corner moves one)")
    under, oak_top, top = RP.beam_z(plan)
    b = RP.beam(plan, piers)
    whole = _area(DP.ring_layer(plan, 0.0, RP.BEAM_W)) + _area(RP.extensions(plan, 0.0, RP.BEAM_W))
    caps = _area([q for q, _, _ in b.caps])
    check(abs(caps - whole) <= AREA_TOL * whole and top == plan["z"]["terrace"] and top - under == RP.BEAM_H
          and all(z1 == top for _, _, z1 in b.caps) and len(b.cores) == len(piers) and len(b.lit) > 0,
          f"{key}: the cap covers the beam's band ({caps:.3f} of {whole:.3f}), its top at the terrace's floor {top}, "
          f"{len(b.cores)} cores, {len(b.lit)} lit strips of {len(b.lights)}")
    hall, band = RP.slab_regions(ctx, plan)
    lost = (abs(LY.area(plan["hall"])) - abs(LY.area(hall)), abs(LY.area(plan["band"])) - abs(LY.area(band)))
    ring = _area(DP.ring_layer(plan, 0.0, RP.BEAM_W))
    check(all(abs(x - ring) <= AREA_TOL * abs(LY.area(plan["hall"])) for x in lost),
          f"{key}: the ceiling and the ring's roof lose the beam's band ({lost[0]:.3f}, {lost[1]:.3f} of {ring:.3f})")
    ends = RP.beam_ends(plan)
    drum = LY.ccw(RP.drum_line(plan))
    onto = [e for e in ends if e["line"] == RP.DRUM_LINE]
    flush = all(min(LY.seg_dist(q, drum[k], drum[(k + 1) % len(drum)]) for k in range(len(drum))) <= LY.SET
                for e in onto for q in (e["inner"], e["outer"]))
    over = all(abs(DL.wrap(math.degrees(math.atan2(e["outer"][1] - plan["root"][1], e["outer"][0] - plan["root"][0]))
                           - plan["bearing"])) < plan["half"] for e in onto)
    check(flush and over and len(ends) == 2,
          f"{key}: {len(onto)} of the beam's ends carried to the drum's outer line over the joint's opening, their "
          f"faces on it; {len(ends) - len(onto)} on the end line")
    cuts = RP.glass_cuts(plan, piers)
    check(all(c0 < c1 < d0 for (c0, c1), (d0, _) in zip(cuts, cuts[1:])) and len(cuts) == len(piers),
          f"{key}: {len(cuts)} glass cuts in order, apart")
    solids = RP.pier_parts(plan, piers[0])
    clash = [(a.kind, b.kind) for i, a in enumerate(solids) for b in solids[i + 1:]
             if min(a.z1, b.z1) - max(a.z0, b.z0) > LY.SET and LY.overlap(a.poly, b.poly, LY.SET)]
    check(len(clash) == 0, f"{key}: a pier's {len(solids)} solids meet without overlapping ({clash[:3]})")


def main():
    ctx = _ctx()
    pitch = ctx.studs(dims.GLAZING_R) * math.radians(WD.PIER_PITCH_DEG)
    towers = ST.tower_records(ctx, sources={k: ST.TL.DESIGN for k in ST.TL.SOURCE})
    plans = [DP.design_plan(ctx, t) for t in towers]
    check(all(abs(p["ring"]["pier_pitch"] - pitch) <= LY.EPS for p in plans),
          f"the pier pitch is two of the drum's bays at its glazing radius ({pitch:.3f})")
    check(abs(RP.PIER_D / RP.PIER_W - WD.PIER_D / WD.PIER_W) <= LY.EPS and RP.PIER_W / WD.PIER_W == RP.SCALE,
          f"the pier ({RP.PIER_W} by {RP.PIER_D}) keeps the drum pier's proportion at SCALE {RP.SCALE}")
    for tower in towers:
        tower_cases(ctx, tower)
    print("ALL PASS" if len(FAILS) == 0 else f"{len(FAILS)} FAILED")
    sys.exit(1 if FAILS else 0)


if __name__ == "__main__":
    main()
