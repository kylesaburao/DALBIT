#!/usr/bin/env python3
"""The foot ring's terrace, its hall and the lobby's open stair, their plan (brief 42, s4; answers 96 to 98, 104 to
107 and 117): pure Python on ctx, the tower record and the lobby's plan (seoul_towers_lobby_design_plan.design_plan),
with no rows. seoul_towers_terrace builds from it and seoul_towers_terrace_checks checks against it.

The terrace is the ring's roof at TERRACE_Z, a horseshoe TERRACE_OUT out from the tower's base line that skips the drum
side and ends at the end line (the drum's outer line moved PLANTER_W out, answer 106). Answer 105's bands, from the
base line out: GLASS_CLEAR, the bays (BAYS_W: shrub beds, trees, benches, bollards), the walk (WALK_W), the planter
strip (PLANTER_BAND) and the guard (GUARD_W). Both ends stop TRIM short of the end line: s2's end screen stands in
SCREEN_SLOT there, and nothing of the terrace does. Every piece keeps RIG_GAP off s3's rig envelopes that reach the
terrace (answer 117): the guard and the planter strip break round one, the rest step aside.

The terrace hall is the tower's storey at TERRACE_Z inside the facade's glass (the sky floor's FLOOR_IN in from the
envelope there): the lift bank's third landing (answer 104), the stair's head and the glass door onto the terrace
(answer 97), on the facade facet the lift hall faces (its plan x side). The lobby's open stair (answer 97) climbs from
the lobby floor to the hall in two flights of the Sky Garden's risers and treads side by side about a spine wall, with
a landing between, through a well in the lobby's ceiling and the hall's floor.

API (plan studs; frames are the lobby's TowerFrame: u along the axis away from the drum, v across)
    bands() -> {name: (o0, o1)}: answer 105's bands, studs out from the base line
    band_poly(plan, o0, o1) -> [quad]: the band o0..o1 out from the base as a convex quad per base facet, those across
        the terrace's ends trimmed (trim), those past them left out
    end_cuts(plan) -> [(nrm, c)]: per terrace end (Terraces' ends' order) the half-plane nrm . q >= c the terrace
        keeps, TRIM toward the tower from the end line's segment there
    trim(plan, poly, depth=TRIM) -> poly or []: poly cut by the nearer end's half-plane (moved depth from the end line)
    chain_runs(plan, o, keep_out, half) -> [[points]]: the open chain o out from the base, trimmed at both ends and
        broken where it passes within half + RIG_GAP of a keep-out polygon; each run a list of plan points
    keep_outs(plan, site) -> [polygon]: s3's rig envelopes reaching the terrace's storey (TERRACE_Z to TERRACE_TOP), each
        moved RIG_GAP out
    door(ctx, tower, plan, lay) -> {at, t, n, facet, width, z0, z1, lane}: the glass door onto the terrace, centred on
        the facade facet (the glass line at TERRACE_Z) the lift hall's mouth faces; lane its CLEAR_PRIMARY wide path
        across the bays to the walk
    features(plan, door, keep) -> {trees, benches, bollards, beds}: trees [(p, t)] every TREE_STEP along the bays' middle
        with the door midway between two; benches [(p, t, n)] (their front's middle, tangent and the way sitters face) in
        BENCHES_MAX gaps at most, BENCHES_MIN at least; bollards [p] in the other gaps; beds [quad] filling each facet's
        bays round them
    hall_poly(tower) -> polygon: the hall's floor outline (the envelope at TERRACE_Z, FLOOR_IN in)
    hall_rings(tower, plan, lay, site, well) -> [polygon]: the hall's floor read even-odd: its outline (notched round a
        megacolumn's envelope across it), the shafts, the well and the envelopes inside it
    notch(outline, hole) -> polygon: a simple polygon less a convex hole across its boundary
    stair(plan, lay, zone, site, spots, hall) -> dict: the stair placed by a search like arrival_zone's (keys below)
    STAIR_KEYS: frame u0..uF along, its v span, flights' treads, landing, spine, guards' chains, the well and its guard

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
    AVATAR_H, CLEAR_AISLE, CLEAR_PRIMARY, DOOR_H, ENTRANCE_W, EPS, FLOOR, GLASS_IN, SET, TOP_GLASS, WAINSCOT_H, ZC,
    Chain, ccw, clip, contains, inside, offset_chain, seg_dist, vdot, vlen, vsub, vunit)
from seoul_towers_lift import local_rect  # noqa: E402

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
SHRUB_H = GUARD_H - PLANTER_H            # the planting's foliage over its planter: level with the guard's rail
TREE_STEP = 35.0                         # answer 107: a small tree every 30 to 40 studs (the middle)
TREE_MIN, TREE_MAX = 30.0, 40.0          # answer 107's range, for the checks
BENCHES_MIN, BENCHES_MAX = 4, 6          # answer 107
BENCH_SET = SET                          # a bench's front this far inside the bays' outer edge (the walk's)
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
DOOR_LEAVES = 2                          # the door's leaves, parked inside the glass beside it (the lobby's street door)

# ---------------------------------------------------------------------------------------------------- names
BAND_BAYS, BAND_WALK, BAND_PLANTER, BAND_GUARD = "bays", "walk", "planter", "guard"
TREES, BENCHES, BOLLARDS, BEDS = "trees", "benches", "bollards", "beds"

if abs(GLASS_CLEAR + BAYS_W + WALK_W + PLANTER_BAND + GUARD_W - TJ.TERRACE_OUT) > EPS or WALK_W < CLEAR_PRIMARY:
    raise ValueError("seoul_towers_terrace_plan: answer 105's bands don't make TERRACE_OUT with a primary walk")


def bands():
    o = GLASS_CLEAR
    out = {}
    for name, w in ((BAND_BAYS, BAYS_W), (BAND_WALK, WALK_W), (BAND_PLANTER, PLANTER_BAND), (BAND_GUARD, GUARD_W)):
        out[name] = (o, o + w)
        o += w
    return out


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
    blocked = []
    for poly in keep_out:
        hit = [s for s in _samples(chain) if _dist_poly(chain.point(s)[0], poly) < half]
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
def glass_line(tower):
    """The facade's glass line at TERRACE_Z: the envelope there GLASS_IN in."""
    return ccw(DL.offset(ccw(ST.envelope(tower, TERRACE_Z)), -GLASS_IN))


def door(ctx, tower, plan, lay):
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
    reach = GLASS_IN + bands()[BAND_WALK][0]
    lane = ccw([(at[0] + t[0] * s * CLEAR_PRIMARY / 2 + out_n[0] * r, at[1] + t[1] * s * CLEAR_PRIMARY / 2
                 + out_n[1] * r) for s, r in ((-1, 0.0), (1, 0.0), (1, reach), (-1, reach))])
    return dict(at=at, t=t, n=out_n, facet=k, width=ENTRANCE_W, z0=TERRACE_Z, z1=TERRACE_Z + DOOR_H, lane=lane)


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


def features(plan, door_spot, keep):
    b0, b1 = bands()[BAND_BAYS]
    mid = Chain(_terrace_chain(plan, (b0 + b1) / 2))
    s_door = mid.nearest(door_spot["at"])
    blocks = keep + [door_spot["lane"]]
    trees = []
    k = -math.floor(s_door / TREE_STEP + 0.5)
    while s_door + (k + 0.5) * TREE_STEP <= mid.length:
        p, _, t = mid.point(s_door + (k + 0.5) * TREE_STEP)
        foot = _rect(p, t, (-t[1], t[0]), -TREE_POT / 2, TREE_POT / 2, -TREE_POT / 2, TREE_POT / 2)
        if _fits(plan, foot, blocks):
            trees.append((s_door + (k + 0.5) * TREE_STEP, p, t))
        k += 1
    gaps = [(a[0], b[0]) for a, b in zip(trees, trees[1:]) if not a[0] < s_door < b[0]]
    benches = _benches(plan, mid, gaps, blocks)
    taken = {g for g, _ in benches}
    bollards = []
    for i, (a, b) in enumerate(gaps):
        if i in taken:
            continue
        p, _, t = mid.point((a + b) / 2)
        n = _outward(plan, p, t)
        out = b1 - BOLLARD["set"] - (b0 + b1) / 2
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


def _benches(plan, mid, gaps, blocks):
    """BENCHES_MAX benches at most, evenly over the gaps between trees: each at its gap's middle, slid within the gap
    to sit on one facet of the bays' middle; [(gap index, (front middle, tangent, outward normal))]."""
    _, b1 = bands()[BAND_BAYS]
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
            front = (p[0] + n[0] * (b1 - BENCH_SET - b_mid), p[1] + n[1] * (b1 - BENCH_SET - b_mid))
            foot = _rect(front, t, n, -BENCH["len"] / 2, BENCH["len"] / 2, -BENCH["d"], 0.0)
            if _fits(plan, foot, blocks):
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


def beds(plan, fe, blocks):
    """Shrub beds over each base facet's bays (b0 to b1 less BOLLARD_STRIP), between its square ends, round the
    features (FLOAT_GAP clear, the whole depth behind a bench) and the blocks; none shorter than BED_MIN."""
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
                quad = _rect(a, t, nrm, u, min(c0, length), b0, b1 - BOLLARD_STRIP)
                piece = trim(plan, quad, TRIM + END_CLEAR) if not all(DL.inside(plan["end_line"], p)
                                                                       for p in quad) else []
                if len(piece) >= 3 and clear_of(piece, blocks):
                    out.append(ccw(piece))
            u = max(u, c1)
    return out


# ---------------------------------------------------------------------------------------------------- the hall
def hall_poly(tower):
    return ccw(DL.offset(ccw(ST.envelope(tower, TERRACE_Z)), -FLOOR_IN))


def hall_rings(tower, plan, lay, site, well):
    """The hall's floor as rings read even-odd: its outline (hall_poly, notched round each megacolumn's envelope that
    crosses it), the shafts, the well and the envelopes inside it."""
    outline = hall_poly(tower)
    core = DP.rect_poly(local_rect(lay, lay["ub"], lay["uf"], lay["vb0"], lay["vb1"]))
    holes = [core, well]
    for c in site[DP.COLUMNS]:
        if c["z1"] <= TOP_GLASS or c["z0"] >= TERRACE_Z:
            continue
        env = ccw(DL.offset(c["env"], SET))
        n_in = sum(1 for q in env if contains([outline], q))
        if n_in == len(env):
            holes.append(env)
        elif n_in > 0:
            outline = notch(outline, env)
    return [outline] + holes


def notch(outline, hole):
    """A simple polygon less a convex CCW hole across one of its edges (no vertex of it in the hole): that edge runs to
    where it enters the hole, round the hole's boundary inside the polygon, and on from where it leaves."""
    n = len(outline)
    if any(inside(hole, q) for q in outline):
        raise ValueError("seoul_towers_terrace_plan: a megacolumn's envelope holds a corner of the hall's outline")
    k0 = next(k for k in range(len(hole)) if not contains([outline], hole[k]))
    inner = [q for q in hole[k0:] + hole[:k0] if contains([outline], q)]
    out = []
    for k in range(n):
        a, b = outline[k], outline[(k + 1) % n]
        out.append(a)
        span = DL.segment_inside(a, b, hole)
        if span is None:
            continue
        p0 = (a[0] + (b[0] - a[0]) * span[0], a[1] + (b[1] - a[1]) * span[0])
        p1 = (a[0] + (b[0] - a[0]) * span[1], a[1] + (b[1] - a[1]) * span[1])
        path = inner if vlen(vsub(inner[0], p0)) <= vlen(vsub(inner[-1], p0)) else inner[::-1]
        out += [p0] + path + [p1]
    return out


# ---------------------------------------------------------------------------------------------------- the stair
def _flight_risers(plan):
    rise = TERRACE_Z - plan["z"]["floor_top"]
    risers = round(rise / RISER)
    if abs(risers * RISER - rise) > EPS or risers % 2 != 0:
        raise ValueError(f"seoul_towers_terrace_plan: {rise} studs isn't two flights of {RISER}-stud risers")
    return risers // 2


def stair_size(plan):
    """(length along u, width across v) of the stair's footprint, guards included."""
    per = _flight_risers(plan)
    return (per - 1) * TREAD + LANDING, 2 * GUARD_T + 2 * STAIR_W + SPINE_W


def _furniture(plan, spots):
    """The lobby's fit-out as plan squares: the desk, the seating groups, the planters and the pylon."""
    f = plan["frame"]
    out = []
    half = max(L.DESK_L, L.DESK_D) / 2
    for along, across in [spots["desk"]] + [spots["pylon"]]:
        out.append(_square(f, along, across, half))
    out += [_square(f, a, c, DP.GROUP_HALF) for a, c in spots["groups"]]
    out += [_square(f, a, c, DP.PLANTER / 2) for a, c in spots["planters"]]
    return out


def _square(f, along, across, half):
    return ccw([f.plan(along + a, across + c) for a, c in ((-half, -half), (half, -half), (half, half),
                                                           (-half, half))])


def _frame_rect(f, u0, u1, v0, v1):
    return ccw([f.plan(u0, v0), f.plan(u1, v0), f.plan(u1, v1), f.plan(u0, v1)])


def stair_spot(plan, lay, zone, site, spots, hall):
    """(uF, v_in, side): the stair's foot at u = uF, its inner edge |v| = v_in off the axis on side (+1 / -1): the
    first spot, side away from s5's zone first, outermost then frontmost, whose footprint and CLEAR_PRIMARY approach
    stand CLEAR_AISLE inside the hall at TERRACE_Z and CLEAR_PRIMARY off the core, the columns, the jambs, the zone
    and the fit-out."""
    f = plan["frame"]
    length, width = stair_size(plan)
    room = ccw(DL.offset(hall, -CLEAR_AISLE))
    keep = ([DP.core_poly(lay)] + [poly for poly, _, _ in DP.blocks(site)] + [DP.rect_poly(zone)]
            + _furniture(plan, spots))
    us = [f.uv(p)[0] for p in room]
    vs = [abs(f.uv(p)[1]) for p in room]
    zone_side = 1 if f.uv(((zone[0] + zone[2]) / 2, (zone[1] + zone[3]) / 2))[1] > 0 else -1
    for side in (-zone_side, zone_side):
        v_in = max(vs) - width
        while v_in >= CLEAR_PRIMARY:
            u_f = max(us) - CLEAR_PRIMARY
            while u_f - length >= min(us):
                lo, hi = side * v_in, side * (v_in + width)
                rect = _frame_rect(f, u_f - length, u_f + CLEAR_PRIMARY, min(lo, hi), max(lo, hi))
                if all(inside(room, p) for p in rect) and all(DL.clearance(rect, k) >= CLEAR_PRIMARY for k in keep):
                    return u_f, v_in, side
                u_f -= STAIR_STEP
            v_in -= STAIR_STEP
    raise ValueError(f"seoul_towers_terrace_plan: no room for {plan['key']}'s stair")


def stair(plan, lay, zone, site, spots, hall):
    """The stair's geometry in plan: treads [(poly, z0, z1)] (flight 1's, then flight 2's) and the landing (poly, z0,
    z1), both between the guards' strips (the guards stand beside them, their glass over the nosing line),
    spine (poly, z0, z_box, z_top at uF, the wedge's (corner, a, b) on its centre plane), guards {G_IN, G_END, G_OUT}
    (G_IN and G_OUT: (u, z) nosing chains in their vertical planes at v; G_END: the landing end's plan chain), well
    (poly), well_guard (plan points), foot and head (plan points CLEAR_PRIMARY / 2 out from the foot and the top), and
    the frame values (uF, uL0, side, v_in, risers per flight)."""
    f = plan["frame"]
    u_f, v_in, side = stair_spot(plan, lay, zone, site, spots, hall)
    per = _flight_risers(plan)
    z0 = plan["z"]["floor_top"]
    z_land = z0 + per * RISER
    u_l0 = u_f - (per - 1) * TREAD

    def v(a):
        return side * a

    def rect(ua, ub, va, vb):
        return _frame_rect(f, ua, ub, min(v(va), v(vb)), max(v(va), v(vb)))

    lane1 = (v_in, v_in + GUARD_T + STAIR_W)
    spine = (lane1[1], lane1[1] + SPINE_W)
    lane2 = (spine[1], spine[1] + STAIR_W + GUARD_T)
    walk1, walk2 = (lane1[0] + GUARD_T, lane1[1]), (lane2[0], lane2[1] - GUARD_T)   # the guards stand beside
    treads = [(rect(u_f - i * TREAD, u_f - (i - 1) * TREAD, *walk1), z0 + i * RISER - TREAD_T, z0 + i * RISER)
              for i in range(1, per)]
    treads += [(rect(u_l0 + (j - 1) * TREAD, u_l0 + j * TREAD, *walk2), z_land + j * RISER - TREAD_T,
                z_land + j * RISER) for j in range(1, per)]
    landing = (rect(u_l0 - LANDING + GUARD_T, u_l0, walk1[0], walk2[1]), z_land - TREAD_T, z_land)
    box_top = z_land + RISER + GUARD_H
    spine_poly = rect(u_l0, u_f, *spine)
    sv = v(sum(spine) / 2)
    wedge = (f.plan(u_f, sv) + (box_top,), f.plan(u_l0, sv) + (box_top,), f.plan(u_f, sv) + (TERRACE_Z + GUARD_H,))
    u_g2 = u_l0 - LANDING + GUARD_T / 2
    g_in = [(u_f, z0 + RISER), (u_l0, z_land), (u_g2, z_land)]
    g_out = [(u_g2, z_land), (u_l0 - TREAD, z_land), (u_f, TERRACE_Z)]
    v_g1, v_g3 = v(v_in + GUARD_T / 2), v(lane2[1] - GUARD_T / 2)
    u_ws = _well_start(plan, u_l0, z_land)
    well = rect(u_ws, u_f, lane1[1] - SET, lane2[1] + SET)
    wg_in, wg_out = v(lane1[1] - SET - GUARD_W / 2), v(lane2[1] + SET + GUARD_W / 2)
    u_wg = u_ws - GUARD_W / 2
    well_guard = [f.plan(u_f, wg_in), f.plan(u_wg, wg_in), f.plan(u_wg, wg_out), f.plan(u_f, wg_out)]
    return dict(frame=f, side=side, v_in=v_in, u_f=u_f, u_l0=u_l0, per=per, z0=z0, z_land=z_land, treads=treads,
                landing=landing, spine=(spine_poly, z0, box_top, wedge), g_in=(g_in, v_g1), g_out=(g_out, v_g3),
                g_end=([f.plan(u_g2, v_g1), f.plan(u_g2, v_g3)], z_land), well=well, well_guard=well_guard,
                foot=f.plan(u_f + CLEAR_PRIMARY / 2, v(sum(lane1) / 2)),
                head=f.plan(u_f + CLEAR_PRIMARY / 2, v(sum(lane2) / 2)),
                footprint=rect(u_l0 - LANDING, u_f, lane1[0], lane2[1]))


def _well_start(plan, u_l0, z_land):
    """Where the well over flight 2 starts: the first of its treads whose climber's head, the spine's top or the guard's
    top would reach the lobby's ceiling (ZC), back a tread for the climber stepping onto it."""
    per = _flight_risers(plan)
    pitch = math.atan2(RISER, TREAD)
    for j in range(1, per):
        z = z_land + j * RISER
        if z + max(AVATAR_H, GUARD_H / math.cos(pitch)) > ZC:
            return u_l0 + (j - 2) * TREAD
    return u_l0 + (per - 2) * TREAD


def guard_line(chain, d):
    """A (u, z) nosing chain moved d up off it, square to each piece (offset_chain to whichever side is up)."""
    out = offset_chain(chain, d)
    return out if out[0][1] > chain[0][1] else offset_chain(chain, -d)
