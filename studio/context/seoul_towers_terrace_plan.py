#!/usr/bin/env python3
"""The foot ring's terrace and its door, their plan (brief 42, s4; answers 96 to 98, 104 to
107 and 117): pure Python on ctx, the tower record and the lobby's plan (seoul_towers_lobby_design_plan.design_plan),
with no rows. seoul_towers_terrace builds from it and seoul_towers_terrace_checks checks against it.

The terrace is the ring's roof at TERRACE_Z, a horseshoe TERRACE_OUT out from the tower's base line that skips the drum
side and ends at the end line (the drum's outer line moved PLANTER_W out, answer 106). Answer 105's bands, from the
base line out: GLASS_CLEAR, the bays (BAYS_W: shrub beds, trees, benches, bollards), the walk (WALK_W), the planter
strip (PLANTER_BAND) and the guard (GUARD_W). The walk's clear width is WALK_W and a route cell's diagonal more: the
bays' pieces stop WALK_KERB short of it and the planter strip's body stands PLANTER_SET into its band. Both ends stop
TRIM short of the end line: s2's end screen stands in SCREEN_SLOT there, and nothing of the terrace does. Every piece
keeps RIG_GAP off s3's rig envelopes that reach the terrace (answer 117): the guard and the planter strip break round
one, the rest step aside.

The glass door onto the terrace (answer 97) stands in the facade facet the lift hall faces (its plan x side), in the
terrace hall (seoul_towers_terrace_stair).

API (plan studs; frames are the lobby's TowerFrame: u along the axis away from the drum, v across)
    bands() -> {name: (o0, o1)}: answer 105's bands, studs out from the base line
    walk_clear() -> (o0, o1): the walk's clear width (the bays' pieces stop WALK_KERB short of the walk, the planter
        strip's body PLANTER_SET into its band), so the route grid follows a CLEAR_PRIMARY walk round any facet
    walk_mid() -> o: its middle; planter_span() -> (o0, o1): the planter strip's body
    band_poly(plan, o0, o1) -> [quad]: the band o0..o1 out from the base as a convex quad per base facet, those across
        the terrace's ends trimmed (trim), those past them left out
    end_cuts(plan) -> [(nrm, c)]: per terrace end (Terraces' ends' order) the half-plane nrm . q >= c the terrace
        keeps, TRIM toward the tower from the end line's segment there
    trim(plan, poly, depth=TRIM) -> poly or []: poly cut by the nearer end's half-plane (moved depth from the end line)
    chain_runs(plan, o, keep_out, half) -> [[points]]: the open chain o out from the base, trimmed at both ends and
        broken where it passes within half + RIG_GAP of a keep-out polygon; each run a list of plan points
    keep_outs(plan, site) -> [polygon]: s3's rig envelopes reaching the terrace's storey (TERRACE_Z to TERRACE_TOP),
        each moved RIG_GAP out
    door(ctx, tower) -> {x, y, tx, ty, nx, ny, width, z0, z1, facet}: the Terraces row's door (door_row of door_spot),
        for the facade's cut, from ctx and the tower record alone
    door_spot(tower, plan, lay) -> {at, t, n, facet, width, z0, z1, lane}: the glass door onto the terrace, centred on
        the facade facet (the glass line at TERRACE_Z) the lift hall's mouth faces, facet its 0-based index in
        seoul_towers.envelope's order (envelope_facet); lane its CLEAR_PRIMARY wide path across the bays to the walk
    door_lean(tower, spot, z, reach) -> studs: how far in from the door's line the facade's glass line stands at z,
        the most at the door's middle and reach either side along it (0 where the glass stands at or out of it: a facet
        leaning in over the door)
    glass_line(tower, z=TERRACE_Z), envelope_facet(tower, k): the facade's glass line at z (CCW) and its facet k's
        index in the envelope's own order
    door_row(spot) -> the Terraces row's door of a door_spot
    features(plan, spot, keep, glass) -> {trees, benches, bollards, beds}: trees [(p, t)] every TREE_STEP along the
        bays' middle with the door (spot: door_spot's) midway between two; benches [(p, t, n)] (their front's middle,
        tangent and the way sitters face) in BENCHES_MAX gaps at most, BENCHES_MIN at least, each CLEAR_AISLE or more
        off glass (glass_line's); bollards [p] in the other gaps; beds [quad] filling each facet's
        bays round them
    the hall and the stair: seoul_towers_terrace_stair's

The suite: python3 studio/context/tests/seoul_towers_terrace_test.py
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_joint as TJ  # noqa: E402
import seoul_towers_lobby as L  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402
import seoul_towers_sky as SKY  # noqa: E402
from seoul_towers_layout import (  # noqa: E402
    CLEAR_AISLE, CLEAR_PRIMARY, DOOR_H, ENTRANCE_W, EPS, FLOOR, GLASS_IN, SET, TOP_GLASS, WAINSCOT_H, ZC,
    Chain, area, ccw, clip, inside, seg_dist, vdot, vlen, vsub, vunit)
from seoul_towers_lift import lift_layout  # noqa: E402

SG = SKY.SG                    # the Sky Garden's plan values (skygarden_plan.py), as the sky floors read them

# ---------------------------------------------------------------------------------------------------- answer 105
GLASS_CLEAR = 1.0              # 1 stud clear of the tower's glass
BAYS_W = 6.0                   # planting bays and benches
WALK_W = 12.0                  # the walk
PLANTER_BAND = TJ.PLANTER_W    # the planter strip: a planter's width (answers 105 and 106)
GUARD_W = SG["GUARD"]          # the guard: the Sky Garden's stone shoe, a riser wide (answer 105's 1 stud)
TERRACE_Z = TJ.TERRACE_Z
TERRACE_TOP = TERRACE_Z + FLOOR          # the terrace's storey: up to the next floor line

# ---------------------------------------------------------------------------------------------------- house values
SHOE_H = SG["DECK_RISE"]                 # the Sky Garden's guard (answer 98: waist-high glass like the house's)
GUARD_GLASS, GUARD_RAIL, GUARD_RAIL_H, GUARD_H = SG["GUARD_GLASS"], SG["GUARD_RAIL"], SG["GUARD_RAIL_H"], SG["GUARD_H"]
RISER, TREAD, STAIR_W = SG["RISER"], SG["TREAD"], SG["STAIR_W"]   # the Sky Garden's stairs
BENCH, BOLLARD = SG["BENCH"], SG["BOLLARD"]
PLANTER_H = WAINSCOT_H                   # the lobby's planters' height
PLANTER_RIM = L.PLANTER_RIM
TREE_POT = L.PLANTER                     # a planter tree's pot
FLOOR_IN = SKY.FLOOR_IN                  # a floor inside the facade's glass: the sky floors'
FLOAT_GAP = SKY.FLOAT_GAP                # floor round a floating piece where no one needs to pass

# ---------------------------------------------------------------------------------------------------- decisions
SCREEN_SLOT = DP.end_glazing()           # s2's end screen (answer 106): as deep as the end runs' glazing under it
TRIM = SCREEN_SLOT + DP.END_GAP          # the terrace's pieces stop this far from the end line
RIG_GAP = GUARD_W                        # answer 117: clear round a rig envelope, too narrow for a player to pass
NEAR_MARGIN = 1e-6                       # chain_runs measures a sample within half and this of a keep-out's box
SHRUB_H = GUARD_H - PLANTER_H            # the planting's foliage over its planter: level with the guard's rail
TREE_STEP = 35.0                         # answer 107: a small tree every 30 to 40 studs (the middle)
TREE_MIN, TREE_MAX = 30.0, 40.0          # answer 107's range, for the checks
BENCHES_MIN, BENCHES_MAX = 4, 6          # answer 107
WALK_KERB = (BAYS_W - TREE_POT) / 2     # the bays' standing pieces stop this short of the walk: a tree's pot centred
                                         # in the bays, the benches' fronts and the bollards' faces on its line
PLANTER_SET = DP.DESIGN_ROUTE_CELL       # the planter strip's walk face this far into its band: a paved margin
BOLLARD_STRIP = 2 * BOLLARD["set"]       # the beds stop this short of the walk; the bollards stand in it
BED_MIN = TREE_POT                       # no bed shorter than a planter tree's pot
END_CLEAR = CLEAR_AISLE                  # trees, benches and bollards keep this off the terrace's ends
TREAD_T = RISER / 2                      # an open stair: each tread half a riser thick, open between
SPINE_W = GUARD_W                        # the stair's spine wall between its flights
GUARD_T = GUARD_RAIL                     # a stair guard's strip: its rail's width, the glass centred under it
LANDING = STAIR_W                        # the stair's landing: a flight wide deep
STAIR_STEP = TREAD                       # the stair's placement search step
HALL_ZC = ZC + FLOOR                     # the hall's ceiling: the lobby's rule one storey up
HALL_TOP = TOP_GLASS + FLOOR
DOOR_LEAVES = 2                          # the door's leaves, parked inside the glass beside it (the street door's)

# ---------------------------------------------------------------------------------------------------- names
BAND_BAYS, BAND_WALK, BAND_PLANTER, BAND_GUARD = "bays", "walk", "planter", "guard"
TREES, BENCHES, BOLLARDS, BEDS = "trees", "benches", "bollards", "beds"

if abs(GLASS_CLEAR + BAYS_W + WALK_W + PLANTER_BAND + GUARD_W - TJ.TERRACE_OUT) > EPS or WALK_W < CLEAR_PRIMARY:
    raise ValueError("seoul_towers_terrace_plan: answer 105's bands don't make TERRACE_OUT with a primary walk")
# The walk's clear width runs WALK_KERB + PLANTER_SET over WALK_W: at least a route cell's diagonal, so the route grid
# (DESIGN_ROUTE_CELL, 4-connected) follows a CLEAR_PRIMARY walk round a facet at any bearing.
if WALK_KERB + PLANTER_SET < DP.DESIGN_ROUTE_CELL * math.sqrt(2) + 2 * SET or WALK_KERB < 0:
    raise ValueError("seoul_towers_terrace_plan: the walk's clear width leaves the route grid no diagonal")


def bands():
    o = GLASS_CLEAR
    out = {}
    for name, w in ((BAND_BAYS, BAYS_W), (BAND_WALK, WALK_W), (BAND_PLANTER, PLANTER_BAND), (BAND_GUARD, GUARD_W)):
        out[name] = (o, o + w)
        o += w
    return out


def walk_clear():
    """(o0, o1): the walk's clear width, studs out from the base line: from the bays' pieces' line (WALK_KERB inside
    the bays) to the planter strip's walk face (PLANTER_SET into its band)."""
    return bands()[BAND_BAYS][1] - WALK_KERB, bands()[BAND_PLANTER][0] + PLANTER_SET


def walk_mid():
    """The walk's clear width's middle, studs out from the base line: where a route along the walk runs."""
    return sum(walk_clear()) / 2


def planter_span():
    """(o0, o1): the planter strip's body, studs out from the base line."""
    return bands()[BAND_PLANTER][0] + PLANTER_SET, bands()[BAND_PLANTER][1]


# ---------------------------------------------------------------------------------------------------- the ends
def end_cuts(plan):
    ends = plan["joint"][TJ.J_TERRACE][TJ.T_ENDS]
    return [DP.end_cut(plan, [e[TJ.E_INNER], e[TJ.E_OUTER], _mid([e[TJ.E_INNER], e[TJ.E_OUTER]])], TRIM)
            for e in ends]


def _mid(poly):
    return (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly))


def _nearer_end(plan, p):
    ends = plan["joint"][TJ.J_TERRACE][TJ.T_ENDS]
    return min(range(len(ends)), key=lambda k: vlen(vsub(_mid([ends[k][TJ.E_INNER], ends[k][TJ.E_OUTER]]), p)))


def trim(plan, poly, depth=TRIM):
    nrm, c = end_cuts(plan)[_nearer_end(plan, _mid(poly))]
    c += depth - TRIM
    if all(vdot(nrm, p) >= c for p in poly):
        return poly
    return clip(ccw(poly), nrm, c)


def band_poly(plan, o0, o1):
    base = plan["base"]
    a, b = DL.offset(base, o0), DL.offset(base, o1)
    n = len(base)
    out = []
    for k in range(n):
        quad = ccw([a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]])
        if all(DL.inside(plan["end_line"], p) for p in quad):
            continue
        piece = trim(plan, quad)
        if len(piece) >= 3:
            out.append(ccw(piece))
    return out


def _cut_chain(chain, nrm, c, at_start):
    """An open chain's part on the kept side of nrm . q >= c, from its start (at_start) or its end."""
    pts = chain if at_start else chain[::-1]
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        da, db = vdot(nrm, a) - c, vdot(nrm, b) - c
        if da < 0 <= db:
            f = da / (da - db)
            out = [(a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f)] + pts[i + 1:]
            return out if at_start else out[::-1]
        if da >= 0:
            return pts if at_start else pts[::-1]
    raise ValueError("seoul_towers_terrace_plan: a terrace chain lies past its end")


def _terrace_chain(plan, o):
    """The open chain o out from the base on the terrace's side of the end line, trimmed at both ends."""
    far = DL.split(DL.offset(plan["base"], o), plan["end_line"])[0]
    cuts = end_cuts(plan)
    first, last = _nearer_end(plan, far[0]), _nearer_end(plan, far[-1])
    far = _cut_chain(far, *cuts[first], True)
    return _cut_chain(far, *cuts[last], False)


def chain_runs(plan, o, keep_out, half):
    """The trimmed chain o out, broken round the keep-outs: [[points]], each run clear of every keep-out by half."""
    chain = Chain(_terrace_chain(plan, o))
    samples = _samples(chain)
    points = [chain.point(s)[0] for s in samples]
    blocked = []
    reach = half + NEAR_MARGIN
    for poly in keep_out:
        x0, y0 = min(q[0] for q in poly) - reach, min(q[1] for q in poly) - reach
        x1, y1 = max(q[0] for q in poly) + reach, max(q[1] for q in poly) + reach
        hit = [s for s, p in zip(samples, points)
               if x0 <= p[0] <= x1 and y0 <= p[1] <= y1 and _dist_poly(p, poly) < half]
        if hit:
            blocked.append((min(hit), max(hit)))
    runs, s = [], 0.0
    for b0, b1 in sorted(blocked):
        if b0 - s > TREE_POT:
            runs.append(chain.part(s, b0))
        s = max(s, b1)
    if chain.length - s > TREE_POT:
        runs.append(chain.part(s, chain.length))
    return runs


def _samples(chain):
    n = max(2, int(chain.length / SET) + 1)
    return [chain.length * i / (n - 1) for i in range(n)]


def _dist_poly(p, poly):
    if inside(poly, p):
        return 0.0
    return min(seg_dist(p, poly[k], poly[(k + 1) % len(poly)]) for k in range(len(poly)))


def keep_outs(plan, site):
    out = []
    for e in site[DP.RIG]:
        if e["z1"] > TERRACE_Z and e["z0"] < TERRACE_TOP:
            out.append(ccw(DL.offset(ccw(e["poly"]), RIG_GAP)))
    return out


def clear_of(poly, keep):
    return all(DL.clearance(ccw(poly), k) > 0 for k in keep)


# ---------------------------------------------------------------------------------------------------- the door
def glass_line(tower, z=TERRACE_Z):
    """The facade's glass line at z: the envelope there GLASS_IN in (CCW; envelope_facet maps its facets at
    TERRACE_Z)."""
    return ccw(DL.offset(ccw(ST.envelope(tower, z)), -GLASS_IN))


def door_lean(tower, spot, z, reach):
    """How far in from the door's line (spot's at, along t) the glass line stands at z: the most over the middle and
    reach either side, 0 where the glass stands at or out of it."""
    line = glass_line(tower, z)
    n = len(line)
    at, t = spot["at"], spot["t"]
    out = 0.0
    for a in (-reach, 0.0, reach):
        p = (at[0] + t[0] * a, at[1] + t[1] * a)
        if not DL.inside(line, p):
            out = max(out, min(seg_dist(p, line[k], line[(k + 1) % n]) for k in range(n)))
    return out


def envelope_facet(tower, k):
    """glass_line's facet k as the 0-based facet of seoul_towers.envelope at TERRACE_Z in its own order (the
    facade's): the same when the envelope runs CCW, else its reversed order's."""
    env = ST.envelope(tower, TERRACE_Z)
    return k if area(env) > 0 else (len(env) - 2 - k) % len(env)


def door(ctx, tower):
    """The Terraces row's door for the facade's cut, from ctx and the tower record alone (door_row of door_spot)."""
    return door_row(door_spot(tower, DP.design_plan(ctx, tower), lift_layout(ctx, tower)))


def door_row(spot):
    """A door_spot as the Terraces row's door: its middle on the glass line, along and out, width, z range, the facet
    of the glass line at TERRACE_Z."""
    return dict(x=spot["at"][0], y=spot["at"][1], tx=spot["t"][0], ty=spot["t"][1], nx=spot["n"][0],
                ny=spot["n"][1], width=spot["width"], z0=spot["z0"], z1=spot["z1"], facet=spot["facet"])


def _base_offset(plan, p):
    """p's signed distance out from the base line (negative inside it)."""
    base = ccw(plan["base"])
    d = min(seg_dist(p, base[k], base[(k + 1) % len(base)]) for k in range(len(base)))
    return -d if inside(base, p) else d


def door_spot(tower, plan, lay):
    glass = glass_line(tower)
    origin = (lay["x"](lay["um"]), lay["cy"] + (lay["v0"] + lay["v1"]) / 2)
    hit = DL.ray_hits(glass, origin, 0.0 if lay["s"] > 0 else 180.0)
    if hit is None:
        raise ValueError(f"seoul_towers_terrace_plan: {plan['key']}'s lift hall faces no glass")
    p = (origin[0] + lay["s"] * hit[1], origin[1])
    n = len(glass)
    k = min(range(n), key=lambda i: seg_dist(p, glass[i], glass[(i + 1) % n]))
    a, b = glass[k], glass[(k + 1) % n]
    t = vunit(vsub(b, a))
    if vlen(vsub(b, a)) < ENTRANCE_W + DOOR_LEAVES * ENTRANCE_W / 2:
        raise ValueError(f"seoul_towers_terrace_plan: {plan['key']}'s door facet is too short for the door")
    at = _mid([a, b])
    out_n = (t[1], -t[0])
    reach = bands()[BAND_WALK][0] - _base_offset(plan, at)       # to the walk, whatever the glass's depth there
    lane = ccw([(at[0] + t[0] * s * CLEAR_PRIMARY / 2 + out_n[0] * r, at[1] + t[1] * s * CLEAR_PRIMARY / 2
                 + out_n[1] * r) for s, r in ((-1, 0.0), (1, 0.0), (1, reach), (-1, reach))])
    return dict(at=at, t=t, n=out_n, facet=envelope_facet(tower, k), width=ENTRANCE_W, z0=TERRACE_Z, z1=TERRACE_Z + DOOR_H, lane=lane)


# ---------------------------------------------------------------------------------------------------- the bays
def _rect(p, t, n, a0, a1, b0, b1):
    """The rectangle a0..a1 along t and b0..b1 along n from p, CCW."""
    return ccw([(p[0] + t[0] * a + n[0] * b, p[1] + t[1] * a + n[1] * b)
                for a, b in ((a0, b0), (a1, b0), (a1, b1), (a0, b1))])


def footprints(fe):
    """The features' plan footprints: [(kind, polygon)]."""
    out = [(TREES, _rect(p, t, (-t[1], t[0]), -TREE_POT / 2, TREE_POT / 2, -TREE_POT / 2, TREE_POT / 2))
           for p, t in fe[TREES]]
    out += [(BENCHES, _rect(p, t, n, -BENCH["len"] / 2, BENCH["len"] / 2, -BENCH["d"], 0.0))
            for p, t, n in fe[BENCHES]]
    out += [(BOLLARDS, _rect(p, (1.0, 0.0), (0.0, 1.0), -BOLLARD["w"] / 2, BOLLARD["w"] / 2, -BOLLARD["w"] / 2,
                             BOLLARD["w"] / 2)) for p in fe[BOLLARDS]]
    return out


def _fits(plan, poly, blocks):
    """poly lies in the bays (between their two offsets of the base), past the ends by END_CLEAR, clear of blocks."""
    b0, b1 = bands()[BAND_BAYS]
    lo, hi = DL.offset(plan["base"], b0), DL.offset(plan["base"], b1)
    in_bays = all(inside(ccw(hi), p) and not DL.inside(ccw(lo), p) for p in poly)
    nrm, c = end_cuts(plan)[_nearer_end(plan, _mid(poly))]
    return in_bays and all(vdot(nrm, p) >= c + END_CLEAR for p in poly) and clear_of(poly, blocks)


def features(plan, spot, keep, glass):
    b0, b1 = bands()[BAND_BAYS]
    mid = Chain(_terrace_chain(plan, (b0 + b1) / 2))
    s_door = mid.nearest(spot["at"])
    blocks = keep + [spot["lane"]]
    trees = []
    k = -math.floor(s_door / TREE_STEP + 0.5)
    while s_door + (k + 0.5) * TREE_STEP <= mid.length:
        p, _, t = mid.point(s_door + (k + 0.5) * TREE_STEP)
        foot = _rect(p, t, (-t[1], t[0]), -TREE_POT / 2, TREE_POT / 2, -TREE_POT / 2, TREE_POT / 2)
        if _fits(plan, foot, blocks):
            trees.append((s_door + (k + 0.5) * TREE_STEP, p, t))
        k += 1
    gaps = [(a[0], b[0]) for a, b in zip(trees, trees[1:]) if not a[0] < s_door < b[0]]
    benches = _benches(plan, mid, gaps, blocks, glass)
    taken = {g for g, _ in benches}
    bollards = []
    for i, (a, b) in enumerate(gaps):
        if i in taken:
            continue
        p, _, t = mid.point((a + b) / 2)
        n = _outward(plan, p, t)
        out = walk_clear()[0] - BOLLARD["w"] / 2 - (b0 + b1) / 2
        q = (p[0] + n[0] * out, p[1] + n[1] * out)
        foot = _rect(q, (1.0, 0.0), (0.0, 1.0), -BOLLARD["w"] / 2, BOLLARD["w"] / 2, -BOLLARD["w"] / 2,
                     BOLLARD["w"] / 2)
        if _fits(plan, foot, blocks):
            bollards.append(q)
    fe = {TREES: [(p, t) for _, p, t in trees], BENCHES: [b for _, b in benches], BOLLARDS: bollards}
    fe[BEDS] = beds(plan, fe, blocks)
    return fe


def _outward(plan, p, t):
    n = (t[1], -t[0])
    return n if vdot(n, vsub(p, plan["centre"])) > 0 else (-n[0], -n[1])


def _benches(plan, mid, gaps, blocks, glass):
    """BENCHES_MAX benches at most, evenly over the gaps between trees: each at its gap's middle, slid within the gap
    to sit on one facet of the bays' middle; [(gap index, (front middle, tangent, outward normal))]."""
    edge = walk_clear()[0]
    b_mid = sum(bands()[BAND_BAYS]) / 2
    want = min(BENCHES_MAX, len(gaps))
    picks = sorted({min(len(gaps) - 1, int((j + 0.5) * len(gaps) / want)) for j in range(want)})
    out = []
    reach = BENCH["len"] / 2 + TREE_POT / 2 + FLOAT_GAP
    for g in picks:
        a, b = gaps[g]
        for s in _slides(mid, a + reach, b - reach):
            p, _, t = mid.point(s)
            n = _outward(plan, p, t)
            front = (p[0] + n[0] * (edge - b_mid), p[1] + n[1] * (edge - b_mid))
            foot = _rect(front, t, n, -BENCH["len"] / 2, BENCH["len"] / 2, -BENCH["d"], 0.0)
            if _fits(plan, foot, blocks) and DL.clearance(foot, glass) >= CLEAR_AISLE:
                out.append((g, (front, t, n)))
                break
    if len(out) < BENCHES_MIN:
        raise ValueError(f"seoul_towers_terrace_plan: {plan['key']}'s terrace takes {len(out)} benches, under "
                         f"BENCHES_MIN {BENCHES_MIN}")
    return out


def _slides(mid, lo, hi):
    """Arc positions from the middle of lo..hi outward, each a bench's half length inside one segment."""
    if hi < lo:
        return []
    c = (lo + hi) / 2
    steps = [c + sgn * d * SET for d in range(int((hi - lo) / 2 / SET) + 1) for sgn in (1, -1)]
    half = BENCH["len"] / 2
    return [s for s in steps if lo <= s <= hi and _one_segment(mid, s - half, s + half)]


def _one_segment(chain, s0, s1):
    return all(not s0 < c < s1 for c in chain.cum)


def _mitred(plan, k, quad):
    """quad (over base facet k's bays) cut on the mitre lines at the facet's two ends (each through the base's vertex
    and the bays' outer offset's), so the beds of two facets meeting at an inside corner don't overlap."""
    base = plan["base"]
    n = len(base)
    off = DL.offset(base, bands()[BAND_BAYS][1])
    inner = _mid([base[k], base[(k + 1) % n]])
    for v in (k, (k + 1) % n):
        e = vsub(off[v], base[v])
        nrm = vunit((-e[1], e[0]))
        if vdot(nrm, vsub(inner, base[v])) < 0:
            nrm = (-nrm[0], -nrm[1])
        quad = clip(ccw(quad), nrm, vdot(nrm, base[v]))
        if len(quad) < 3:
            return []
    return quad


def _plantable(piece):
    """A bed piece holds its planting: its outline moved PLANTER_RIM in stays inside it (no sliver the end cut left)."""
    inner = DL.offset(ccw(piece), -PLANTER_RIM)
    return len(inner) >= 3 and all(inside(ccw(piece), p) for p in inner)


def beds(plan, fe, blocks):
    """Shrub beds over each base facet's bays (b0 to b1 less BOLLARD_STRIP), between its square ends cut on the facet's
    mitres, round the features (FLOAT_GAP clear, the whole depth behind a bench) and the blocks; none shorter than
    BED_MIN or too thin for its rim (_plantable)."""
    b0, b1 = bands()[BAND_BAYS]
    base = plan["base"]
    n = len(base)
    feet = [poly for _, poly in footprints(fe)]
    out = []
    for k in range(n):
        a, b = base[k], base[(k + 1) % n]
        t = vunit(vsub(b, a))
        nrm = _outward(plan, _mid([a, b]), t)
        length = vlen(vsub(b, a))
        busy = []
        for poly in feet + blocks:
            us = [vdot(vsub(p, a), t) for p in poly]
            os = [vdot(vsub(p, a), nrm) for p in poly]
            if max(os) > b0 and min(os) < b1 and max(us) > -FLOAT_GAP and min(us) < length + FLOAT_GAP:
                busy.append((min(us) - FLOAT_GAP, max(us) + FLOAT_GAP))
        u = 0.0
        for c0, c1 in sorted(busy) + [(length, length)]:
            if c0 - u >= BED_MIN:
                quad = _mitred(plan, k, _rect(a, t, nrm, u, min(c0, length), b0, b1 - BOLLARD_STRIP))
                piece = trim(plan, quad, TRIM + END_CLEAR) if len(quad) >= 3 and not all(
                    DL.inside(plan["end_line"], p) for p in quad) else []
                if len(piece) >= 3 and clear_of(piece, blocks) and _plantable(piece):
                    out.append(ccw(piece))
            u = max(u, c1)
    return out
