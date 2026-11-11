#!/usr/bin/env python3
"""The terrace on the collar's top, its plan (brief 60's later answers: "Rebuild on the collar top"; answers 96 to 98,
105 to 107 and 117 kept): pure Python on the ledge (seoul_towers_terrace_ledge.Ledge), the tower's TerraceSite and the
lift layout, with no rows, plus the glue that makes a tower's ledge from ctx (ledge_of) and finds its site (site_of).
seoul_towers_terrace builds from it and seoul_towers_terrace_checks checks against it.

The ledge is COLLAR_PROUD wide at the collar's top (the joint's terrace z), from the shaft's face out to the collar's
edge, round the tower from one end ray to the other the far way from the drum (the ledge module has the ends' rule:
the roof's headroom). Answer 105's bands, from the face out: GLASS_CLEAR, the bays (BAYS_W: shrub beds, trees,
benches, bollards), the walk (WALK_W: what the ledge leaves after the other bands), the planter strip (PLANTER_BAND)
and the guard (GUARD_W). The walk's clear width is WALK_W and a route cell's diagonal more: the bays' pieces stop
WALK_KERB short of it and the planter strip's body stands PLANTER_SET into its band. At each end the guard returns
along the end's ray to the face, with an end planter inside it across the ledge; the bands' pieces stop TRIM (the
return and the end planter) from the ray. Every piece keeps RIG_GAP off s3's rig envelopes that reach the terrace's
storey (answer 117): the guard and the planter strip break round one, the rest step aside.

The glass doors onto the ledge (answer 97) stand in the shaft's face where the tower's TerraceSite puts them; the
tower's skin takes their cuts (the Terraces row's doors). The hall inside, at the ledge's z, is
seoul_towers_terrace_hall's.

API (plan studs; led a Ledge)
    bands() -> {name: (o0, o1)}: answer 105's bands, studs out from the face
    walk_clear() -> (o0, o1): the walk's clear width; walk_mid() -> o: its middle; planter_span() -> (o0, o1): the
        planter strip's body
    end_cuts(led, depth=TRIM) -> [(nrm, c)]: per end the half-plane nrm . q >= c that keeps what stands depth or more
        into the ledge from the end's ray
    trim(led, poly, depth=TRIM) -> poly or []: poly cut by the half-plane of each end whose zone (Ledge.near) holds its
        middle
    terrace_chain(led, o, depth=TRIM) -> [points]: the face moved o out, between the ends, depth in from each ray
    chain_runs(led, o, keep_out, half, depth=TRIM) -> [[points]]: terrace_chain broken where it passes within half +
        RIG_GAP of a keep-out polygon
    rail_runs(led, keep_out) -> [[points]]: the guard's centre line (Ledge.rail: along end 0's ray from the face, round
        the collar's edge, back along end 1's ray to the face) broken round the keep-outs
    end_planters(led) -> [quad]: per end the end planter's plan, across the ledge inside the return
    keep_outs(led, site) -> [polygon]: s3's rig envelopes reaching the terrace's storey (z to terrace_top), each moved
        RIG_GAP out
    terrace_top(led) -> z: the terrace's storey's top, one FLOOR up; hall_zc(z), hall_top(z): the hall's ceiling and
        its slab's top one storey over a floor at z (the lobby's rule: ZC and TOP_GLASS under LOBBY_TOP)
    door_spot(led, door) -> {at, t, n, facet, width, z0, z1, lane}: a TerraceDoor on the face: facet its face edge
        (0-based, the face's order), t along it, n out, lane its CLEAR_PRIMARY wide path across the bays to the walk
    door_row(spot) -> the Terraces row's door {x, y, tx, ty, nx, ny, width, z0, z1, facet, cut}: cut the skin's world
        rect {ax, ay, bx, by, z0, z1}: the opening and its frame (the jambs FIN2_W each side, the head HEAD_H over)
    fins(ctx, tower, led) -> [polygon]: a kit tower's fins and pilasters at the ledge's z (its base spec's EDGE_FIN
        proud solids, seoul_towerkit_face.tower_spec); [] off the kit. The walk and the seats end at them: walls
    reach_span(chain, at, walls) -> (s0, s1): the arc span of an open chain reachable from its point nearest at, each
        way to the last sample a half CLEAR_PRIMARY and a route cell clear of every wall (the chain's end when none
        blocks that way)
    features(led, spots, keep, walls=()) -> {trees, benches, bollards, beds}: trees [(p, t)] at one even spacing along
        the bays' middle with the first door midway between two, the first of TREE_STEP and then SET further each way
        within TREE_MIN..TREE_MAX that puts no tree inside the row on a facet corner, in a door's lane or in a keep-out
        (only an end tree, within END_CLEAR of an end cut, drops; ValueError when none does); benches [(p, t, n)] in
        BENCHES_MAX gaps at most, BENCHES_MIN at least, only in the gaps a door reaches (reach_span on walls), each
        CLEAR_AISLE or more off the skin's glass (glass_line) and FLOAT_GAP off the face; bollards [p] in the other
        gaps; beds [quad] filling each facet's bays round them
    glass_line(led) -> polygon: the skin's glass, the face moved the kit's GLASS_SET in
    footprints(fe) -> [(kind, polygon)]
    ledge_of(ctx, tower, plan) -> Ledge: the tower's ledge: z the joint's terrace z (seoul_towers_joint's T_Z), the
        face the tower's base ring (plan's base), the collar's edge the kit's (collar_outline), the bearing and the
        joint's half angle the lobby plan's, the roof's underside roof_underside's
    roof_underside(ctx) -> underside(p): seoul_roof's shell height at p less depth_max, None outside its plan
    site_of(ctx, tower, led, lay) -> TerraceSite: the tower module's terrace_site(ctx) (SITE_MODULES, SITE_FN) when it
        has one, else seoul_towers_terrace_ledge.default_site from the lift hall's mouth (a NOTE line says so)

The suite: python3 studio/context/tests/seoul_towers_terrace_test.py
"""
import importlib
import importlib.util
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_joint as TJ  # noqa: E402
import seoul_towers_lobby as L  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402
import seoul_towers_sky as SKY  # noqa: E402
import seoul_towers_terrace_ledge as LG  # noqa: E402
from seoul_towers_layout import (  # noqa: E402
    CLEAR_AISLE, CLEAR_PRIMARY, DOOR_H, ENTRANCE_W, FIN2_W, FLOOR, LOBBY_TOP, SET, TOP_GLASS, WAINSCOT_H, ZC,
    Chain, ccw, clip, inside, seg_dist, vdot, vlen, vsub, vunit)

SG = SKY.SG                    # the Sky Garden's plan values (skygarden_plan.py), as the sky floors read them

# ---------------------------------------------------------------------------------------------------- answer 105
GLASS_CLEAR = 1.0              # 1 stud clear of the tower's face
BAYS_W = 6.0                   # planting bays and benches
PLANTER_BAND = TJ.PLANTER_W    # the planter strip: a planter's width (answers 105 and 106)
GUARD_W = SG["GUARD"]          # the guard: the Sky Garden's stone shoe, a riser wide (answer 105's 1 stud)
LEDGE_W = KV.COLLAR_PROUD      # the ledge: the collar's proud (brief 60's later answers: a 25-wide ledge)
WALK_W = LEDGE_W - (GLASS_CLEAR + BAYS_W + PLANTER_BAND + GUARD_W)   # the walk: what the ledge leaves

# ---------------------------------------------------------------------------------------------------- house values
SHOE_H = SG["DECK_RISE"]                 # the Sky Garden's guard (answer 98: waist-high glass like the house's)
GUARD_GLASS, GUARD_RAIL, GUARD_RAIL_H, GUARD_H = SG["GUARD_GLASS"], SG["GUARD_RAIL"], SG["GUARD_RAIL_H"], SG["GUARD_H"]
BENCH, BOLLARD = SG["BENCH"], SG["BOLLARD"]
PLANTER_H = WAINSCOT_H                   # the lobby's planters' height
PLANTER_RIM = L.PLANTER_RIM
TREE_POT = L.PLANTER                     # a planter tree's pot
FLOAT_GAP = SKY.FLOAT_GAP                # floor round a floating piece where no one needs to pass

# ---------------------------------------------------------------------------------------------------- decisions
TRIM = GUARD_W + PLANTER_BAND            # the bands' pieces stop this far from an end's ray: the return and the end
                                         # planter inside it
RIG_GAP = GUARD_W                        # answer 117: clear round a rig envelope, too narrow for a player to pass
NEAR_MARGIN = 1e-6                       # chain_runs measures a sample within half and this of a keep-out's box
SHRUB_H = GUARD_H - PLANTER_H            # the planting's foliage over its planter: level with the guard's rail
TREE_STEP = 35.0                         # answer 107: a small tree every 30 to 40 studs (the middle, tried first)
TREE_MIN, TREE_MAX = 30.0, 40.0          # answer 107's range: the spacings the trees try, and the checks
BENCHES_MIN, BENCHES_MAX = 4, 6          # answer 107
WALK_KERB = (BAYS_W - TREE_POT) / 2     # the bays' standing pieces stop this short of the walk: a tree's pot centred
                                         # in the bays, the benches' fronts and the bollards' faces on its line
PLANTER_SET = DP.DESIGN_ROUTE_CELL       # the planter strip's walk face this far into its band: a paved margin
BOLLARD_STRIP = 2 * BOLLARD["set"]       # the beds stop this short of the walk; the bollards stand in it
BED_MIN = TREE_POT                       # no bed shorter than a planter tree's pot
END_CLEAR = CLEAR_AISLE                  # trees, benches and bollards keep this off the terrace's end cuts
HALL_H = FLOOR - (LOBBY_TOP - ZC)        # the hall's ceiling over its floor: the lobby's, one storey up
HALL_SLAB_TOP = FLOOR - (LOBBY_TOP - TOP_GLASS)   # and its slab's top
DOOR_LEAVES = 2                          # the door's leaves, parked inside the glass beside it (the street door's)
SITE_FN = "terrace_site"                 # a tower module's TerraceSite provider: terrace_site(ctx) -> TerraceSite
SITE_MODULES = {KV.TOWER_GUST: "seoul_tower_gust", KV.TOWER_NEEDLE: "seoul_tower_needle",
                KV.TOWER_SKYGATE: "seoul_tower_skygate"}   # kit.md's tower modules

# ---------------------------------------------------------------------------------------------------- names
BAND_BAYS, BAND_WALK, BAND_PLANTER, BAND_GUARD = "bays", "walk", "planter", "guard"
TREES, BENCHES, BOLLARDS, BEDS = "trees", "benches", "bollards", "beds"

if WALK_W < CLEAR_PRIMARY:
    raise ValueError("seoul_towers_terrace_plan: answer 105's bands leave the ledge no primary walk")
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
    """(o0, o1): the walk's clear width, studs out from the face: from the bays' pieces' line (WALK_KERB inside the
    bays) to the planter strip's walk face (PLANTER_SET into its band)."""
    return bands()[BAND_BAYS][1] - WALK_KERB, bands()[BAND_PLANTER][0] + PLANTER_SET


def walk_mid():
    """The walk's clear width's middle, studs out from the face: where a route along the walk runs."""
    return sum(walk_clear()) / 2


def planter_span():
    """(o0, o1): the planter strip's body, studs out from the face."""
    return bands()[BAND_PLANTER][0] + PLANTER_SET, bands()[BAND_PLANTER][1]


def terrace_top(led):
    return led.z + FLOOR


def hall_zc(z):
    return z + HALL_H


def hall_top(z):
    return z + HALL_SLAB_TOP


# ---------------------------------------------------------------------------------------------------- the ends
def end_cuts(led, depth=TRIM):
    return [led.cut(k, depth) for k in range(len(led.ends))]


def _mid(poly):
    return (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly))


def trim(led, poly, depth=TRIM):
    for k in range(len(led.ends)):
        if not led.near(k, _mid(poly)):
            continue
        nrm, c = led.cut(k, depth)
        if any(vdot(nrm, p) < c for p in poly):
            poly = clip(ccw(poly), nrm, c)
            if len(poly) < 3:
                return []
    return poly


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


def terrace_chain(led, o, depth=TRIM):
    """The open chain o out from the face between the ends, depth in from each end's ray."""
    cuts = end_cuts(led, depth)
    far = _cut_chain(led.chain(o), *cuts[0], True)
    return _cut_chain(far, *cuts[1], False)


def _broken(chain, keep_out, half):
    """An open chain broken where it passes within half of a keep-out polygon: [[points]]."""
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


def chain_runs(led, o, keep_out, half, depth=TRIM):
    return _broken(Chain(terrace_chain(led, o, depth)), keep_out, half)


def rail_runs(led, keep_out):
    return _broken(Chain(led.rail(GUARD_W / 2)), keep_out, GUARD_W / 2)


def end_planters(led):
    """Per end, the end planter across the ledge: from GLASS_CLEAR out to the guard's band, between the return's
    inner face (GUARD_W in from the ray) and TRIM in."""
    o0, o1 = GLASS_CLEAR, bands()[BAND_GUARD][0]
    return [ccw([led.across(k, GUARD_W, o0), led.across(k, GUARD_W, o1), led.across(k, TRIM, o1),
                 led.across(k, TRIM, o0)]) for k in range(len(led.ends))]


def _samples(chain):
    n = max(2, int(chain.length / SET) + 1)
    return [chain.length * i / (n - 1) for i in range(n)]


def _dist_poly(p, poly):
    if inside(poly, p):
        return 0.0
    return min(seg_dist(p, poly[k], poly[(k + 1) % len(poly)]) for k in range(len(poly)))


def keep_outs(led, site):
    out = []
    for e in site[DP.RIG]:
        if e["z1"] > led.z and e["z0"] < terrace_top(led):
            out.append(ccw(DL.offset(ccw(e["poly"]), RIG_GAP)))
    return out


def clear_of(poly, keep):
    return all(DL.clearance(ccw(poly), k) > 0 for k in keep)


# ---------------------------------------------------------------------------------------------------- the doors
def door_spot(led, door):
    """A TerraceDoor's spot on the face (module docstring)."""
    face = led.face
    k, _ = LG.nearest_edge(face, door.at)
    a, b = face[k], face[(k + 1) % len(face)]
    if vlen(vsub(b, a)) < door.width + DOOR_LEAVES * door.width / 2:
        raise ValueError(f"seoul_towers_terrace_plan: {led.key}'s door facet is too short for the door")
    t = vunit(vsub(b, a))
    out_n = (t[1], -t[0])
    at = door.at
    reach = bands()[BAND_WALK][0]
    lane = ccw([(at[0] + t[0] * s * CLEAR_PRIMARY / 2 + out_n[0] * r, at[1] + t[1] * s * CLEAR_PRIMARY / 2
                 + out_n[1] * r) for s, r in ((-1, 0.0), (1, 0.0), (1, reach), (-1, reach))])
    return dict(at=at, t=t, n=out_n, facet=k, width=door.width, z0=led.z, z1=led.z + DOOR_H, lane=lane)


def door_row(spot):
    """A door_spot as the Terraces row's door, with the skin's cut (module docstring)."""
    at, t = spot["at"], spot["t"]
    half = spot["width"] / 2 + FIN2_W
    a = (at[0] - t[0] * half, at[1] - t[1] * half)
    b = (at[0] + t[0] * half, at[1] + t[1] * half)
    return dict(x=at[0], y=at[1], tx=t[0], ty=t[1], nx=spot["n"][0], ny=spot["n"][1], width=spot["width"],
                z0=spot["z0"], z1=spot["z1"], facet=spot["facet"],
                cut=dict(ax=a[0], ay=a[1], bx=b[0], by=b[1], z0=spot["z0"], z1=spot["z1"] + L.HEAD_H))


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


def _fits(led, poly, blocks):
    """poly lies in the bays (between their two offsets of the face), END_CLEAR past the end cuts, clear of blocks."""
    b0, b1 = bands()[BAND_BAYS]
    lo, hi = DL.offset(list(led.face), b0), DL.offset(list(led.face), b1)
    in_bays = all(inside(ccw(hi), p) and not DL.inside(ccw(lo), p) for p in poly)
    return in_bays and all(led.kept(p, TRIM + END_CLEAR) for p in poly) and clear_of(poly, blocks)


def _tree_steps():
    """The even spacings a tree row tries: TREE_STEP, then SET further each way within TREE_MIN..TREE_MAX."""
    out = [TREE_STEP]
    for i in range(1, int(max(TREE_MAX - TREE_STEP, TREE_STEP - TREE_MIN) / SET + 0.5) + 1):
        out += [s for s in (TREE_STEP + i * SET, TREE_STEP - i * SET) if TREE_MIN - SET / 2 <= s <= TREE_MAX + SET / 2]
    return [min(max(s, TREE_MIN), TREE_MAX) for s in out]


def _tree_row(led, mid, s_door, step, blocks):
    """The trees step apart along the bays' middle mid with door 1 (at s_door) midway between two: [(s, p, t)], or None
    when a tree inside the row can't stand (a facet corner, a door's lane, a rig keep-out) or either tree beside door 1
    can't. Only an end tree drops: one within END_CLEAR of an end cut."""
    trees = []
    k = -math.floor(s_door / step + 0.5)
    while s_door + (k + 0.5) * step <= mid.length:
        s = s_door + (k + 0.5) * step
        p, _, t = mid.point(s)
        foot = _rect(p, t, (-t[1], t[0]), -TREE_POT / 2, TREE_POT / 2, -TREE_POT / 2, TREE_POT / 2)
        if _fits(led, foot, blocks):
            trees.append((s, p, t))
        elif k in (-1, 0) or all(led.kept(q, TRIM + END_CLEAR) for q in foot):
            return None
        k += 1
    return trees


def _trees(led, mid, s_door, blocks):
    """Answer 107's trees: the first even spacing of _tree_steps whose row (_tree_row) stands."""
    for step in _tree_steps():
        row = _tree_row(led, mid, s_door, step, blocks)
        if row is not None:
            return row
    raise ValueError(f"seoul_towers_terrace_plan: {led.key}'s terrace has no even tree spacing in {TREE_MIN} to "
                     f"{TREE_MAX} with door 1 midway between two trees and no tree inside the row dropped")


def fins(ctx, tower, led):
    import seoul_towerkit_face as FQ   # lazily: the face query loads the tower modules, which read this module
    import seoul_towers as ST

    if not ST.is_kit(tower):
        return []
    spec = FQ.tower_spec(ctx, tower["key"], cuts=False)
    return [ccw(list(o)) for p in spec.proud if p.kind == KV.EDGE_FIN and p.holds(led.z) for o in p.outlines(led.z)]


def reach_span(chain, at, walls):
    clear, step = CLEAR_PRIMARY / 2 + DP.DESIGN_ROUTE_CELL, DP.DESIGN_ROUTE_CELL
    s = chain.nearest(at)
    samples = [chain.length * i / max(1, int(chain.length / step)) for i in range(int(chain.length / step) + 1)]

    def last_clear(way):
        prev = s
        for x in way:
            if any(_dist_poly(chain.point(x)[0], w) <= clear for w in walls):
                return prev
            prev = x
        return prev

    return last_clear([x for x in reversed(samples) if x <= s]), last_clear([x for x in samples if x >= s])


def features(led, spots, keep, walls=()):
    b0, b1 = bands()[BAND_BAYS]
    mid = Chain(terrace_chain(led, (b0 + b1) / 2))
    blocks = keep + [s["lane"] for s in spots]
    trees = _trees(led, mid, mid.nearest(spots[0]["at"]), blocks)
    doors = [mid.nearest(s["at"]) for s in spots]
    gaps = [(a[0], b[0]) for a, b in zip(trees, trees[1:]) if not any(a[0] < d < b[0] for d in doors)]
    spans = [reach_span(mid, s["at"], walls) for s in spots]
    near = [g for g in gaps if any(s0 <= g[0] and g[1] <= s1 for s0, s1 in spans)]
    benches = _benches(led, mid, near, blocks)
    taken = {near[g] for g, _ in benches}
    bollards = []
    for a, b in gaps:
        if (a, b) in taken:
            continue
        p, _, t = mid.point((a + b) / 2)
        n = _outward(led, p, t)
        out = walk_clear()[0] - BOLLARD["w"] / 2 - (b0 + b1) / 2
        q = (p[0] + n[0] * out, p[1] + n[1] * out)
        foot = _rect(q, (1.0, 0.0), (0.0, 1.0), -BOLLARD["w"] / 2, BOLLARD["w"] / 2, -BOLLARD["w"] / 2,
                     BOLLARD["w"] / 2)
        if _fits(led, foot, blocks):
            bollards.append(q)
    fe = {TREES: [(p, t) for _, p, t in trees], BENCHES: [b for _, b in benches], BOLLARDS: bollards}
    fe[BEDS] = beds(led, fe, blocks)
    return fe


def _outward(led, p, t):
    n = (t[1], -t[0])
    return n if vdot(n, vsub(p, led.centre)) > 0 else (-n[0], -n[1])


def glass_line(led):
    return ccw(DL.offset(list(led.face), -KV.GLASS_SET))


def _benches(led, mid, gaps, blocks):
    """BENCHES_MAX benches at most, evenly over the gaps between trees: each at its gap's middle, slid within the gap
    to sit on one facet of the bays' middle, set back from the glass (answer 107: CLEAR_AISLE or more off the skin's
    glass behind it, FLOAT_GAP off the face); [(gap index, (front middle, tangent, outward normal))]."""
    edge = walk_clear()[0]
    b_mid = sum(bands()[BAND_BAYS]) / 2
    want = min(BENCHES_MAX, len(gaps))
    picks = sorted({min(len(gaps) - 1, int((j + 0.5) * len(gaps) / want)) for j in range(want)})
    out = []
    reach = BENCH["len"] / 2 + TREE_POT / 2 + FLOAT_GAP
    face, glass = ccw(list(led.face)), glass_line(led)
    for g in picks:
        a, b = gaps[g]
        for s in _slides(mid, a + reach, b - reach):
            p, _, t = mid.point(s)
            n = _outward(led, p, t)
            front = (p[0] + n[0] * (edge - b_mid), p[1] + n[1] * (edge - b_mid))
            foot = _rect(front, t, n, -BENCH["len"] / 2, BENCH["len"] / 2, -BENCH["d"], 0.0)
            if (_fits(led, foot, blocks) and DL.clearance(foot, glass) >= CLEAR_AISLE
                    and DL.clearance(foot, face) >= FLOAT_GAP):
                out.append((g, (front, t, n)))
                break
    if len(out) < BENCHES_MIN:
        raise ValueError(f"seoul_towers_terrace_plan: {led.key}'s terrace takes {len(out)} benches, under "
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


def _mitred(led, k, quad):
    """quad (over face facet k's bays) cut on the mitre lines at the facet's two ends (each through the face's vertex
    and the bays' outer offset's), so the beds of two facets meeting at a corner don't overlap."""
    face = list(led.face)
    n = len(face)
    off = DL.offset(face, bands()[BAND_BAYS][1])
    inner = _mid([face[k], face[(k + 1) % n]])
    for v in (k, (k + 1) % n):
        e = vsub(off[v], face[v])
        nrm = vunit((-e[1], e[0]))
        if vdot(nrm, vsub(inner, face[v])) < 0:
            nrm = (-nrm[0], -nrm[1])
        quad = clip(ccw(quad), nrm, vdot(nrm, face[v]))
        if len(quad) < 3:
            return []
    return quad


def _plantable(piece):
    """A bed piece holds its planting: its outline moved PLANTER_RIM in stays inside it (no sliver the end cut left)."""
    inner = DL.offset(ccw(piece), -PLANTER_RIM)
    return len(inner) >= 3 and all(inside(ccw(piece), p) for p in inner)


def _busy(a, t, nrm, length, feet):
    """The spans along a facet (from a along t, length long) the feet over its bays take, FLOAT_GAP grown."""
    b0, b1 = bands()[BAND_BAYS]
    out = []
    for poly in feet:
        us = [vdot(vsub(p, a), t) for p in poly]
        os = [vdot(vsub(p, a), nrm) for p in poly]
        if max(os) > b0 and min(os) < b1 and max(us) > -FLOAT_GAP and min(us) < length + FLOAT_GAP:
            out.append((min(us) - FLOAT_GAP, max(us) + FLOAT_GAP))
    return out


def beds(led, fe, blocks):
    """Shrub beds over each face facet's bays (b0 to b1 less BOLLARD_STRIP), between its square ends cut on the facet's
    mitres, round the features (FLOAT_GAP clear, the whole depth behind a bench) and the blocks; none on the dropped
    drum side, shorter than BED_MIN or too thin for its rim (_plantable)."""
    b0, b1 = bands()[BAND_BAYS]
    face = list(led.face)
    feet = [poly for _, poly in footprints(fe)] + blocks
    out = []
    for k in range(len(face)):
        a, b = face[k], face[(k + 1) % len(face)]
        t = vunit(vsub(b, a))
        nrm = _outward(led, _mid([a, b]), t)
        length = vlen(vsub(b, a))
        u = 0.0
        for c0, c1 in sorted(_busy(a, t, nrm, length, feet)) + [(length, length)]:
            if c0 - u >= BED_MIN:
                quad = _mitred(led, k, _rect(a, t, nrm, u, min(c0, length), b0, b1 - BOLLARD_STRIP))
                piece = trim(led, quad, TRIM + END_CLEAR) if len(quad) >= 3 and not all(
                    led.dropped(p) for p in quad) else []
                if len(piece) >= 3 and clear_of(piece, blocks) and _plantable(piece):
                    out.append(ccw(piece))
            u = max(u, c1)
    return out


# ---------------------------------------------------------------------------------------------------- the glue
def roof_underside(ctx):
    """seoul_roof's shell height at a plan point less its deepest member, None outside its plan (the roof's fit reads
    its terraces' headroom the same way)."""
    import seoul_roof as R   # lazily: the roof reads the towers' joints and seats

    ins = R.inputs(ctx)
    shell, depth = ins.shell, R.depth_max(ins)

    def underside(p):
        return shell.height(p[0], p[1]) - depth if shell.inside(p[0], p[1]) else None

    return underside


def ledge_of(ctx, tower, plan):
    face = ccw(plan["base"])
    j = plan["joint"]
    return LG.ledge(tower["key"], j[TJ.J_TERRACE][TJ.T_Z], plan["root"], plan["bearing"], plan["half"],
                    plan["centre"], face, LG.collar_outline(face), roof_underside(ctx))


def site_of(ctx, tower, led, lay):
    stem = SITE_MODULES.get(tower["key"])
    if stem is not None and importlib.util.find_spec(stem) is not None:
        fn = getattr(importlib.import_module(stem), SITE_FN, None)
        if fn is not None:
            return fn(ctx)
    print(f"NOTE seoul_towers_terrace_plan: {tower['key']} supplies no {SITE_FN} ({stem}); its terrace door stands "
          f"where the lift hall's line meets the face")
    mouth = (lay["x"](lay["um"]), lay["cy"] + (lay["v0"] + lay["v1"]) / 2)
    return LG.default_site(led.face, mouth, lay["s"], ENTRANCE_W)
