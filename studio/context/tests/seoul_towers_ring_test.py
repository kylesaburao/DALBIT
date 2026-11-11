#!/usr/bin/env python3
"""The design towers' foot ring in the stadium wall's construction (studio/context/seoul_towers_ring_plan.py, brief 56
items 8 and 59) on the plan core's real ctx: the pier pitch is two of the drum's bays at its glazing radius and the
pier keeps the drum pier's proportion; per design tower the piers march a pitch apart from the two door piers, which
flank the canopy, each footprint on one facet CORNER_CLEAR from its corners at every depth and clear of the end line;
the louvres stay out of the door and off the piers, evenly spaced between two piers at about the fins' pitch (but
where a corner moves one); the beam's cap covers the whole beam band with its top at the terrace's floor; the lobby's
ceiling and the ring's roof lose exactly the beam's band; an end carried on to the drum's outer line lands on it, over
the joint's opening; the glass cuts lie apart, one per pier; no two of a pier's solids overlap; the show band at the
drum's concourse roof line, carried at each end to a grade drum pier's front strip's face with a return along it to
that strip's end, over the neck's roof where it crosses it, but where it stops SET short of the end runs' glazing; the
band's, louvres' and grooves' strips each clockwise, the louvre strip on
its blade's inner edge short of the glass, the groove strip in its groove, the band's carriers clear of the piers and
louvres, the plinth fluted; and each ring's run number its joint's gallery's. The design towers are
seoul_towers.design_towers': a kit tower's collar meets the drum (brief 60), so it is skipped with that NOTE.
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
import seoul_stadium as SS  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_wall_lines as WL  # noqa: E402
import seoul_stadium_wall_dims as WD  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_joint as TJ  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402
import seoul_towers_ring_plan as RP  # noqa: E402

CHUNK = PLAN["CHUNK"]  # a model's part cap: a line run's strips stay within it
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
    depth = sum(RP.louvre_depths(plan)) / 2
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
    shift = 2 * RP.LOUVRE_T   # a louvre within LOUVRE_T of a corner stands on the corner instead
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
    show_cases(ctx, plan, piers)


def _turns(plan, points):
    """Each point's clockwise place about the tower's centre (RP.clockwise's measure): larger is earlier."""
    c, root = plan["centre"], plan["root"]
    ref = math.atan2(root[1] - c[1], root[0] - c[0])
    return [(math.atan2(p[1] - c[1], p[0] - c[0]) - ref) % (2 * math.pi) for p in points]


def show_cases(ctx, plan, piers):
    """Brief 56 item 59: the band at the drum's concourse roof line, under the beam's light; the band's strips, the
    louvres' and the grooves' each in clockwise order within a run's CHUNK; the louvre strip clear of the glass and
    within its blade; the groove strip in its groove; the carriers clear of the piers and the louvres; the plinth's
    ribs FLUTE_W apart."""
    key = plan["key"]
    b0, b1 = RP.band_z(plan)
    under = RP.beam_z(plan)[0]
    check(b1 == ctx.z(dims.CONCOURSE_ROOF_TOP) and b1 - b0 == WL.BAND_H and b1 < under - RP.LIGHT_T,
          f"{key}: the band {b0} to {b1} at the drum's concourse roof line, under the beam's light "
          f"({under - RP.LIGHT_T})")
    stops, fronts = RP.band_obstacles(ctx, plan), RP.band_fronts(ctx, plan)
    runs = RP.band_runs(plan)
    neck = LY.ccw(LY.hull(plan["neck"]))
    layers = RP.band_layer(plan, -RP.LINE_T, 0.0, stops, fronts) + RP.band_layer(plan, LY.SET, plan["ring"]["lip_w"],
                                                                                 stops, fronts)
    piers_only = [r for r in stops if r != neck]
    near = []
    for poly, z0, _, f in layers:
        over_neck = f is not None and z0 >= plan["z"]["neck_top"] + LY.SET - LY.EPS
        near += [DL.clearance(poly, r) for r in runs + piers_only + ([] if over_neck else [neck])]
    landed, outside = {}, True
    for poly, z0, _, f in layers:
        if f is not None:
            on = any(abs(RP.front_local(plan, f, q)[1] - f.face) <= LY.EPS for q in poly)
            outside = outside and all(RP.front_local(plan, f, q)[1] >= f.face - LY.EPS for q in poly)
            landed[id(f)] = landed.get(id(f), False) or on
    returns = RP.band_returns(plan, stops, fronts)
    closed = all(any(abs(abs(RP.front_local(plan, f, q)[0]) - f.half) <= LY.EPS for q in strip)
                 and all(RP.front_local(plan, f, q)[1] <= f.face + LY.EPS for q in strip)
                 for strip, _, _, _ in returns for f in fronts
                 if any(abs(RP.front_local(plan, f, q)[1] - f.face) <= LY.EPS for q in strip))
    check(min(near) >= LY.SET - LY.EPS and len(landed) > 0 and all(landed.values()) and outside and closed,
          f"{key}: the band's ends: {len(landed)} carried to a grade drum pier's front strip's face (each landing on "
          f"it, none past it), {len(returns)} returns along that face to the front strip's end, the rest SET short "
          f"of the end runs' glazing; every piece at least SET from the glazing, the drum's piers and (but over it) "
          f"the neck's roof ({min(near):.3f})")
    over = [(z0, z1) for poly, z0, z1, f in layers if f is not None and DL.clearance(poly, neck) < LY.SET]
    check(all(z0 == plan["z"]["neck_top"] + LY.SET and z1 == b1 for z0, z1 in over),
          f"{key}: the {len(over)} carried pieces over the neck's roof stand from SET over its top "
          f"({plan['z']['neck_top'] + LY.SET:.3f}) to the band's top")
    band = RP.band_samples(plan, stops, fronts)
    bay = plan["ring"]["pier_pitch"] / 2
    turns = _turns(plan, [c for c, _, _, _, _ in band])
    check(0 < len(band) <= CHUNK and all(a > b for a, b in zip(turns, turns[1:]))
          and all(0 < n <= bay + LY.EPS for _, _, n, _, _ in band),
          f"{key}: {len(band)} band strips clockwise, each at most a bay ({bay:.2f}) long")
    spots = RP.clockwise(plan, RP.louvre_spots(plan, piers), lambda s: s[0])
    turns = _turns(plan, [p for p, _, _ in spots])
    glass = plan["ring"]["skin"]
    back = RP.louvre_depths(plan)[1] + RP.LINE_T
    strips = [RP.louvre_strip(plan, p, nrm) for p, nrm, _ in spots]
    into = [p for st, (p, nrm, _) in zip(strips, spots) if LY.overlap(st, RP.louvre_poly(plan, p, nrm), LY.SET)]
    check(0 < len(spots) <= CHUNK and all(a > b for a, b in zip(turns, turns[1:])) and len(into) == 0
          and abs(glass - back - LY.SET) <= LY.EPS and RP.LOUVRE_LINE_W == RP.LOUVRE_T - 2 * LY.SET,
          f"{key}: {len(spots)} louvre strips clockwise, each {RP.LOUVRE_LINE_W:.2f} across on its blade's "
          f"{RP.LOUVRE_T} inner edge (not into it), its back {back:.3f} in, SET short of the glass at {glass:.3f}")
    grooves = RP.clockwise(plan, piers, lambda p: p.at)
    turns = _turns(plan, [p.at for p in grooves])
    solids = RP.pier_parts(plan, piers[0])
    strip, z0, z1 = RP.groove_strip(plan, piers[0])
    hit = [s.kind for s in solids if min(s.z1, z1) - max(s.z0, z0) > LY.SET and LY.overlap(s.poly, strip, LY.SET)]
    check(all(a > b for a, b in zip(turns, turns[1:])) and len(hit) == 0 and z1 == b0,
          f"{key}: {len(grooves)} groove strips clockwise, in the groove clear of the pier's solids ({hit}), up to "
          f"the band")
    carriers = RP.band_carriers(plan, piers, stops, fronts)
    blades = [RP.louvre_poly(plan, p, nrm) for p, nrm, _ in spots]
    feet = [RP.rect(p, -RP.PIER_W / 2, RP.PIER_W / 2, 0.0, RP.PIER_D) for p in piers]
    clash = sum(1 for c, _, _ in carriers for other in blades + feet if LY.overlap(c, other, LY.SET))
    check(len(carriers) > 0 and clash == 0,
          f"{key}: {len(carriers)} band carriers clear of the piers and the louvres ({clash} overlap)")
    pieces = DP.ring_layer(plan, 0.0, RP.FLUTE_D, z0=0.0, z1=plan["ring"]["plinth_h"])
    ribs = [r for q in pieces for r in RP.plinth_flutes(plan, q)]
    check(len(ribs) >= len(pieces), f"{key}: the plinth's {len(ribs)} ribs on {len(pieces)} pieces, FLUTE_W "
                                    f"{RP.FLUTE_W:.2f} flutes between them")


def main():
    ctx = _ctx()
    pitch = ctx.studs(dims.GLAZING_R) * math.radians(WD.PIER_PITCH_DEG)
    towers = ST.design_towers(ST.tower_records(ctx, sources={k: ST.TL.DESIGN for k in ST.TL.SOURCE}),
                              stem=Path(__file__).stem)   # a kit tower's foot ring is its module's (brief 60)
    plans = [DP.design_plan(ctx, t) for t in towers]
    check(all(abs(p["ring"]["pier_pitch"] - pitch) <= LY.EPS for p in plans),
          f"the pier pitch is two of the drum's bays at its glazing radius ({pitch:.3f})")
    check(abs(RP.PIER_D / RP.PIER_W - WD.PIER_D / WD.PIER_W) <= LY.EPS and RP.PIER_W / WD.PIER_W == RP.SCALE,
          f"the pier ({RP.PIER_W} by {RP.PIER_D}) keeps the drum pier's proportion at SCALE {RP.SCALE}")
    for tower in towers:
        tower_cases(ctx, tower)
    rings = {p["key"]: RP.ring_number(ctx, p) for p in plans}
    want = {j.name: WL.ring_number(j.key) for j in SS.joints_at(ctx)}
    check(sorted(rings.values()) == list(range(1, len(plans) + 1))
          and all(rings[t["key"]] == want[t["nameEn"]] for t in towers),
          f"each ring's run number is its joint's gallery's ({rings})")
    print("ALL PASS" if len(FAILS) == 0 else f"{len(FAILS)} FAILED")
    sys.exit(1 if FAILS else 0)


if __name__ == "__main__":
    main()
