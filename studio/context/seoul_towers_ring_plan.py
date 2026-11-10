#!/usr/bin/env python3
"""A design tower's foot ring in the stadium wall's construction (brief 56 items 8, 16, 18, 19, 34 and 44): the plan,
pure Python on seoul_towers_lobby_design_plan.design_plan's plan, with no rows of its own. seoul_towers_ring builds
from it, seoul_towers_lobby_design places the ring's glazing, foot band and slabs round it, and
seoul_towers_ring_checks checks the rows against it.
The suite: python3 studio/context/tests/seoul_towers_ring_test.py

The ring's section (plan studs; "in" is the depth in from the ring's outer face, the plinth's face, along the outward
normal; z above the street):
- Piers (item 8): oak, PIER_W across by PIER_D deep, the drum's pier (seoul_stadium_wall_dims PIER_W by PIER_D) at
  SCALE, the tower edge's section against the drum ring beam's (seoul_roof_dims TOWER_EDGE_W over EDGE_W), so the
  ring's pier keeps the drum pier's proportion as its beam keeps the drum beam's. Its outer face is on the ring's outer
  face, flush with the ring beam's, so it runs in through the plinth and the ring's glass into the lobby, as the drum's
  pier straddles its glazing line. Outside the glass it stands on a bronze shoe on the plinth and rises to the ring
  beam's underside; inside, on a bronze shoe on the lobby floor up to the cove's ledge (as the glass's mullions). Each
  half is two oak halves either side of a bronze core showing in a JOINT_REVEAL slot on its face (the roof edge's
  reveal), CORE_INSET back. Each shoe stands PIER_SHOE_MARGIN past the pier's sides and inner face (flush with the
  plinth's face outside) and carries brass bolt caps (seoul_roof_dims BOLT_CAP_D by BOLT_CAP_H) on its margin.
- Pier positions (item 8: the stadium's 26-stud rhythm): pier_pitch is two of the drum's bays (seoul_stadium_wall_dims
  PIER_PITCH_DEG) at the drum's glazing radius, measured along the ring's outer face. The two door piers flank the
  street entrance's canopy and its parked leaves, SET clear of both (door_clear, stepping out SEARCH_STEP at a time);
  from each the piers march outward one pitch apart. A pier whose footprint (shoes included) would cross a facet's
  corner, or come nearer than CORNER_CLEAR to it at any depth, moves along the face by the least amount that clears
  it (never toward the canopy for the door piers, never nearer than half a pitch to the pier before); the march stops
  where a pier would come nearer than CORNER_CLEAR to the end line or the end runs' glazing (clear_of_ends).
- Louvres (items 5 and 8): oak, the drum fins' section (FIN_T across, FIN_R0 to FIN_R1 deep) on the band the ring's
  fins stood on (the fin chain), between the piers at the drum fins' pitch: each gap between two piers divided evenly
  in round(gap / pitch) spaces, and from the end piers to the chain's ends at the pitch itself; none in the door, none
  within LOUVRE_CLEAR of a pier, none within END_GAP of the end runs' glazing; those over the canopy's width from its
  top; a louvre within FIN_T of a corner on the corner's bisector. They rise from the plinth to the beam's underside.
- The ring beam (items 8 and 16): oak, the roof's tower edge section (TOWER_EDGE_W by TOWER_EDGE_H) along the ring's
  outer face, its top at the terrace's floor (TERRACE_Z, so nothing the terrace stands on moves), capped in the
  roof's Stainless shingles flush with that floor (the oak SHINGLE_T under it). It runs the whole horseshoe to the end
  line (bands: ring_layer's pieces; where the end runs' glazing reaches into a piece, the piece under the runs' top,
  ZC, is cut clear of them and the whole piece stands over it). Where the ring's end lands over the joint's opening
  (Needle's and SkyGate's ends; Gust's stop on the end line, as its terrace does) the beam carries on across the
  PLANTER_W gap to the drum's outer line (extensions; w1's call on item 34), its end face in that line's plane, so it
  butts the joint beam (seoul_stadium_wall's) end to end at z under to TERRACE_Z. Over each pier a station: the oak
  lengths stop JOINT_REVEAL / 2 short of the pier's centre line either side and a bronze core CORE_INSET inside the
  oak's faces fills the reveal. The shingle cap's head joints fall on the stations. Under it a warm steady Glow line
  (the roof edge's EDGE_LIGHT_W by EDGE_LIGHT_T) along its outer edge, broken SET clear of each pier, with a
  Kit.Light.Soffit facing down about every LIGHT_PITCH (the roof edge's).
- The lobby's ceiling and the ring's roof (the terrace's floor) stop on the beam's inner face (slab_regions).

API (plan studs)
    SCALE, PIER_W, PIER_D, SHOE_MARGIN (seoul_towers_lobby_design_plan's RING_*), SHOE_H, BEAM_W, BEAM_H, CAP_T,
        REVEAL, CORE_INSET, LIGHT_W, LIGHT_T, LIGHT_PITCH, CORNER_CLEAR: the values below
    pier_spots(plan) -> [Pier]: the piers in order along the outer chain (from its first point)
    door_clear(plan, pier), clear_of_ends(plan, pier) -> bool: a door pier clear of the canopy and the leaves; a pier
        clear of the end line and the end runs
    louvre_spots(plan, piers) -> [(centre, outward normal, z0)]: the louvres on the fin chain; louvre_poly(plan, p,
        nrm) a louvre's footprint
    pier_parts(plan, pier) -> [Solid]: one pier's oak, cores, shoes, bolt caps and the pane over its inside half
    shoe_half() -> half the outside shoe's width; cut_spans(poly, piers, depth, half) -> a piece less the piers' spans
    glass_cuts(plan, piers) -> [(s0, s1)]: the arcs on the ring's glass (plan["glass"]) each pier fills
    bands(plan) -> [(poly, z0, z1)]: the beam's footprint pieces (above); extensions(plan, out_from, out_to) -> the
        band's pieces between the end line and the drum's outer line at the ends over the joint; drum_line(plan)
    beam(plan, piers) -> Beam: lengths and caps [(poly, z0, z1)], cores [poly] (core_z(plan)), lights [poly], lit
    beam_z(plan) -> (underside, oak top, cap top); pier_top_in(plan) -> the inside half's top
    beam_ends(plan) -> [{inner, outer, z0, z1, line}]: the beam's end faces, the chain's first end then its last
        (line END_LINE or DRUM_LINE), for the joint beam that meets it (item 34)
    slab_regions(ctx, plan) -> (hall, band): the lobby's ceiling and the ring's roof less the beam's band
    outer_chain(plan), fin_chain(plan) -> Chain; at(pier, along, depth), rect(pier, a0, a1, d0, d1); centroid(poly)
"""
import math
import sys
from pathlib import Path
from typing import NamedTuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_roof_dims as RD  # noqa: E402
import seoul_roof_edges as RE  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_joint as TJ  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402
from seoul_towers_layout import (  # noqa: E402
    CANOPY_T, EPS, FIN2_W, GLASS_T, LOBBY_H, SET, ZC, Chain, area, ccw, clip, contains, dedupe, vdot, vlen, vsub, vunit)

# ---------------------------------------------------------------------------------------------------- values
SCALE = DP.RING_SCALE                      # the ring's members against the drum's: its beam's width against theirs
PIER_W, PIER_D = DP.RING_PIER_W, DP.RING_PIER_D   # the drum pier at SCALE
SHOE_MARGIN = DP.RING_SHOE_MARGIN          # the drum pier's shoe margin past its faces
SHOE_H = 2 * RD.NODE_T                     # a shoe's height: twice the roof node plate's thickness
BOLT_D, BOLT_H = RD.BOLT_CAP_D, RD.BOLT_CAP_H
BOLTS_PER_SIDE = 2                         # brass caps on each side margin of a shoe
BEAM_W, BEAM_H = RD.TOWER_EDGE_W, RD.TOWER_EDGE_H   # item 16: the roof's tower edge section
CAP_T = RD.SHINGLE_T                       # the shingle cap's thickness
REVEAL, CORE_INSET = RE.JOINT_REVEAL, RE.CORE_INSET   # the roof edge's station reveal and core inset
LIGHT_W, LIGHT_T = RD.EDGE_LIGHT_W, RD.EDGE_LIGHT_T   # the warm line under the beam
LIGHT_PITCH = RE.LIGHT_PITCH               # a real line light about this often along the beam
CORNER_CLEAR = ST.MIN_BAY + FIN2_W / 2     # a pier's least gap to a facet's corner: the corner mullion's half and a bay
LOUVRE_CLEAR = SET                         # a louvre's least gap to a pier's face
SEARCH_STEP = SHOE_MARGIN / 5              # the door piers' step outward while they reach the canopy or the leaves

# ---------------------------------------------------------------------------------------------------- names
KIND_OAK, KIND_CORE, KIND_SHOE, KIND_BOLT, KIND_PANE = "oak", "core", "shoe", "bolt", "pane"   # Solid kinds
END_LINE, DRUM_LINE = "endLine", "drumLine"   # beam_ends' line: where a beam end stops


class Pier(NamedTuple):
    """A pier: s its centre's arc on the outer chain, at its centre on the outer face, t the face's tangent (the
    chain's direction), n its outward normal, k the chain's segment."""
    s: float
    at: tuple
    t: tuple
    n: tuple
    k: int


class Solid(NamedTuple):
    """A built solid: kind (KIND_*), its plan polygon (CCW) and z range; shape 'cyl' for a bolt cap."""
    kind: str
    poly: list
    z0: float
    z1: float


class Beam(NamedTuple):
    """The ring beam's pieces: lengths (oak polygons), cores (bronze polygons), caps (shingle polygons) and lights
    (Glow strip polygons, with the indices of the lit ones)."""
    lengths: list
    cores: list
    caps: list
    lights: list
    lit: list


# ---------------------------------------------------------------------------------------------------- frames
def outer_chain(plan):
    """The ring's outer face from its first end to its last (CCW about the tower): plan["outer"]."""
    return Chain(dedupe(plan["outer"]))


def fin_chain(plan):
    """The louvres' centre line: the fins' band (the plinth's lip and glow strip in front of it), from end to end."""
    rd = plan["ring"]
    out = rd["lip_w"] + rd["glow_w"] + (rd["fin_d"] - SET) / 2
    return Chain(dedupe(DL.split(DL.offset(plan["base"], TJ.TERRACE_OUT - out), plan["end_line"])[0]))


def at(pier, along, depth):
    """The plan point `along` the pier's face from its centre and `depth` in from the ring's outer face."""
    return (pier.at[0] + pier.t[0] * along - pier.n[0] * depth, pier.at[1] + pier.t[1] * along - pier.n[1] * depth)


def rect(pier, a0, a1, d0, d1):
    """The plan rectangle from along a0 to a1 and depth d0 to d1 in the pier's frame, CCW."""
    return ccw([at(pier, a0, d0), at(pier, a1, d0), at(pier, a1, d1), at(pier, a0, d1)])


def _pier(chain, s):
    p, k, t = chain.point(s)
    return Pier(s, p, t, (t[1], -t[0]), k)


def beam_z(plan):
    """(underside, oak top, cap top): the beam's top is the terrace's floor, its oak a shingle under it."""
    top = plan["z"]["terrace"]
    return top - BEAM_H, top - CAP_T, top


def pier_top_in(plan):
    """The inside half's top: under the cove's ledge, as the glass's mullions stop."""
    return ZC - ST.COVE_DROP - SET


# ---------------------------------------------------------------------------------------------------- the piers
def _turn(chain, v):
    """Half the turn at the chain's inner vertex v (radians), 0 at its ends."""
    if v <= 0 or v >= chain.n:
        return 0.0
    t0, t1 = chain.edge(v - 1)[2], chain.edge(v)[2]
    return math.atan2(t0[0] * t1[1] - t0[1] * t1[0], vdot(t0, t1)) / 2


def _span(chain, k, depth):
    """Facet k's along range (from its first vertex) at `depth` in: shorter by depth tan(half turn) at each inner
    corner of the convex chain; open past the chain's ends (the end test bounds those)."""
    lo = depth * math.tan(_turn(chain, k)) if k > 0 else -math.inf
    hi = (chain.cum[k + 1] - chain.cum[k]) - depth * math.tan(_turn(chain, k + 1)) if k + 1 < chain.n else math.inf
    return lo, hi


def _fits(chain, s, half, depth):
    """The arcs near s where a footprint `half` either way and `depth` deep fits on one facet: the nearest per facet
    (k - 1, k and k + 1 of s's), as [(arc, facet)]."""
    _, k, _ = chain.point(s)
    out = []
    for f in (k - 1, k, k + 1):
        if 0 <= f < chain.n:
            lo, hi = _span(chain, f, depth)
            if hi - lo >= 2 * half:
                u = min(max(s - chain.cum[f], lo + half), hi - half)
                out.append((chain.cum[f] + u, f))
    return out


def clear_of_ends(plan, pier):
    """The pier's footprint (shoes included) CORNER_CLEAR or more from the end line and the end runs' glazing."""
    half = PIER_W / 2 + SHOE_MARGIN
    poly = rect(pier, -half, half, 0.0, PIER_D + SHOE_MARGIN)
    if any(DL.inside(plan["end_line"], p) for p in poly):
        return False
    runs = [ccw(part) for run in DP.end_run_parts(plan) for _, part, _, _ in run]
    return all(DL.clears(poly, other, CORNER_CLEAR) for other in [ccw(plan["end_line"])] + runs)


def door_clear(plan, pier):
    """A door pier clear of the canopy (its outside half, which stands through the canopy's height, SET from the
    canopy's plan box) and of the parked leaves (its shoes' arc on the glass SET from theirs)."""
    canopy = ccw(DP.entrance_poly(plan, *DP.canopy_rect(plan)))
    if not DL.clears(rect(pier, -PIER_W / 2, PIER_W / 2, 0.0, plan["ring"]["skin"]), canopy, SET):
        return False
    e0, e1 = plan["entrance"]
    leaves = (e0 - DP.ENTRANCE_W / 2 - SET, e1 + DP.ENTRANCE_W / 2 + SET)
    sg = plan["glass"].nearest(at(pier, 0.0, plan["ring"]["skin"] + GLASS_T / 2))
    half = PIER_W / 2 + SHOE_MARGIN
    return sg + half < leaves[0] or sg - half > leaves[1]


def pier_spots(plan):
    """The piers along the outer chain (module docstring, "Pier positions"), in arc order."""
    chain = outer_chain(plan)
    pitch = plan["ring"]["pier_pitch"]
    s_mid = chain.nearest(plan["entrance_at"])
    half = PIER_W / 2 + SHOE_MARGIN + CORNER_CLEAR
    depth = PIER_D + SHOE_MARGIN
    first = DP.canopy_rect(plan)[2] + SET + PIER_W / 2
    out = []
    for sgn in (-1.0, 1.0):
        s, prev = s_mid + sgn * first, None
        while 0.0 <= s <= chain.length:
            if prev is None:
                ok = [(a, f) for a, f in _fits(chain, s, half, depth) if sgn * (a - s) >= -EPS]
                if len(ok) > 0 and not door_clear(plan, _pier(chain, min(ok, key=lambda c: abs(c[0] - s))[0])):
                    s += sgn * SEARCH_STEP
                    continue
            else:
                ok = [(a, f) for a, f in _fits(chain, s, half, depth) if sgn * (a - prev) >= pitch / 2]
            if len(ok) == 0:
                break
            a = min(ok, key=lambda c: abs(c[0] - s))[0]
            pier = _pier(chain, a)
            if not clear_of_ends(plan, pier):
                break
            out.append(pier)
            prev, s = a, a + sgn * pitch
    return sorted(out, key=lambda p: p.s)


# ---------------------------------------------------------------------------------------------------- the louvres
def louvre_spots(plan, piers):
    """[(centre, outward normal, z0)] on the fin chain (module docstring, "Louvres")."""
    rd = plan["ring"]
    chain = fin_chain(plan)
    depth = rd["lip_w"] + rd["glow_w"] + (rd["fin_d"] - SET) / 2
    marks = [chain.nearest(at(p, 0.0, depth)) for p in piers]
    s_mid = chain.nearest(plan["entrance_at"])
    end_clear = rd["fin_d"] + GLASS_T
    arcs = []
    for a, b in zip(marks, marks[1:]):
        n = max(1, round((b - a) / rd["pitch"]))
        arcs += [a + j * (b - a) / n for j in range(1, n)]
    if len(marks) > 0:
        arcs += [marks[0] - j * rd["pitch"] for j in range(1, int((marks[0] - end_clear) // rd["pitch"]) + 1)]
        arcs += [marks[-1] + j * rd["pitch"]
                 for j in range(1, int((chain.length - end_clear - marks[-1]) // rd["pitch"]) + 1)]
    door = (plan["entrance"][1] - plan["entrance"][0]) / 2 + rd["fin_t"]
    canopy = DP.canopy_rect(plan)[2] + rd["fin_t"]
    keep = PIER_W / 2 + LOUVRE_CLEAR + rd["fin_t"] / 2
    over = LOBBY_H + CANOPY_T + SET     # the fins' rule: over the canopy, from its top
    runs = [ccw(part) for run in DP.end_run_parts(plan) for _, part, _, _ in run]
    out = []
    for s in sorted(arcs):
        if abs(s - s_mid) < door or any(abs(s - m) < keep for m in marks):
            continue
        p, seg, t = chain.point(s)
        nrm = (t[1], -t[0])
        for v in (seg, seg + 1):
            if 0 < v < chain.n and abs(s - chain.cum[v]) < rd["fin_t"]:
                t0, t1 = chain.edge(v - 1)[2], chain.edge(v)[2]
                p, nrm = chain.poly[v], vunit((t0[1] + t1[1], -t0[0] - t1[0]))
        if all(DL.clears(louvre_poly(plan, p, nrm), run, DP.END_GAP) for run in runs):
            out.append((p, nrm, over if abs(s - s_mid) < canopy else rd["plinth_h"]))
    return out


def louvre_poly(plan, p, nrm):
    """A louvre's plan footprint (CCW): the fins' depth along its normal, FIN_T across."""
    rd = plan["ring"]
    a, w = (rd["fin_d"] - SET) / 2, rd["fin_t"] / 2
    t = (-nrm[1], nrm[0])
    return ccw([(p[0] + nrm[0] * da + t[0] * dw, p[1] + nrm[1] * da + t[1] * dw)
                for da, dw in ((a, w), (a, -w), (-a, -w), (-a, w))])


# ---------------------------------------------------------------------------------------------------- one pier
def _bolts(pier, alongs, depths, z):
    return [Solid(KIND_BOLT, rect(pier, a - BOLT_D / 2, a + BOLT_D / 2, d - BOLT_D / 2, d + BOLT_D / 2), z, z + BOLT_H)
            for a in alongs for d in depths]


def _halves(pier, d0, d1, z0, z1, core_d0, core_d1):
    """A pier half from depth d0 to d1: two oak halves either side of the reveal, the core in it."""
    w, r = PIER_W / 2, REVEAL / 2
    return [Solid(KIND_OAK, rect(pier, -w, -r, d0, d1), z0, z1), Solid(KIND_OAK, rect(pier, r, w, d0, d1), z0, z1),
            Solid(KIND_CORE, rect(pier, -r, r, core_d0, core_d1), z0, z1)]


def pier_parts(plan, pier):
    """One pier's solids (module docstring, "Piers"): outside the glass on its shoe on the plinth up to the beam,
    inside on its shoe on the floor up to the cove's ledge, the glass's slot over that half closed by a pane."""
    rd = plan["ring"]
    skin, floor = rd["skin"], plan["z"]["floor_top"]
    under = beam_z(plan)[0]
    top_in = pier_top_in(plan)
    w, m = PIER_W / 2, SHOE_MARGIN
    inner = skin + GLASS_T + SET                    # the inside shoe's margin stands clear of the glass beside it
    shoe_out = (rd["plinth_h"], rd["plinth_h"] + SHOE_H)
    shoe_in = (floor, floor + SHOE_H)
    out = _halves(pier, 0.0, skin, shoe_out[1], under, CORE_INSET, skin)
    out += _halves(pier, skin, PIER_D, shoe_in[1], top_in, skin, PIER_D - CORE_INSET)
    out += [Solid(KIND_SHOE, rect(pier, -w - m, w + m, 0.0, skin - SET), *shoe_out),
            Solid(KIND_SHOE, rect(pier, -w - m, w + m, inner, PIER_D + m), *shoe_in),
            Solid(KIND_SHOE, rect(pier, -w, w, skin, inner), *shoe_in),
            Solid(KIND_PANE, rect(pier, -w, w, skin, skin + GLASS_T), top_in, ZC)]
    side = (-w - m / 2, w + m / 2)
    out += _bolts(pier, side, [skin * (j + 1) / (BOLTS_PER_SIDE + 1) for j in range(BOLTS_PER_SIDE)], shoe_out[1])
    reach = PIER_D - inner
    out += _bolts(pier, side, [inner + reach * (j + 1) / (BOLTS_PER_SIDE + 1) for j in range(BOLTS_PER_SIDE)],
                  shoe_in[1])
    return out


def shoe_half():
    """Half the outside shoe's width along the face: what the foot band's lip and glow stop SET short of."""
    return PIER_W / 2 + SHOE_MARGIN


def glass_cuts(plan, piers):
    """[(s0, s1)]: the arcs on the ring's glass each pier fills (its sides square to the facet, clear of corners)."""
    glass, skin = plan["glass"], plan["ring"]["skin"]
    out = []
    for p in piers:
        s = glass.nearest(at(p, 0.0, skin + GLASS_T / 2))
        out.append((s - PIER_W / 2, s + PIER_W / 2))
    return out


# ---------------------------------------------------------------------------------------------------- the beam
def centroid(poly):
    return (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly))


def cut_spans(poly, piers, depth, half):
    """A convex piece less each pier's span (half either way of its centre line, the pier's at `depth` inside the
    piece), as convex pieces in order along the face."""
    pieces = [poly]
    for p in piers:
        c = at(p, 0.0, depth)
        if not contains([poly], c):
            continue
        u = vdot(p.t, c)
        nxt = []
        for q in pieces:
            for piece in (clip(q, (-p.t[0], -p.t[1]), -(u - half)), clip(q, p.t, u + half)):
                if len(piece) >= 3:
                    nxt.append(ccw(piece))
        pieces = nxt
    return pieces


def bands(plan):
    """The beam's footprint pieces as [(poly, z0, z1)] up to the oak's top: whole where the end runs' glazing stays
    clear of it, else the piece cut clear of the runs (ring_layer's END_GAP cut) up to the runs' top (the lobby's
    ceiling, ZC) under the whole piece over it, so the terrace's floor keeps its edge at the end line."""
    under, oak_top, _ = beam_z(plan)
    out = []
    cut = DP.ring_layer(plan, 0.0, BEAM_W, z0=under, z1=ZC)
    for piece in DP.ring_layer(plan, 0.0, BEAM_W):
        c = centroid(piece)
        near = min(cut, key=lambda q: vlen(vsub(centroid(q), c)), default=None)
        same = near is not None and abs(area(near) - area(piece)) <= EPS and vlen(vsub(centroid(near), c)) <= EPS
        if same:
            out.append((piece, under, oak_top))
            continue
        if near is not None and contains([piece], centroid(near)):
            out.append((near, under, ZC))
        out.append((piece, ZC, oak_top))
    return out + [(q, under, oak_top) for q in extensions(plan, 0.0, BEAM_W)]


def drum_line(plan):
    """The drum's outer line (its plinth's face): the end line PLANTER_W back toward the drum."""
    return DL.offset(plan["end_line"], -TJ.PLANTER_W)


def _inside(poly, convex):
    """The part of a convex polygon inside a convex CCW polygon (each of its edges' half-planes), [] when none."""
    n = len(convex)
    for k in range(n):
        a, b = convex[k], convex[(k + 1) % n]
        t = vunit(vsub(b, a))
        nrm = (-t[1], t[0])
        poly = clip(poly, nrm, vdot(nrm, a))
        if len(poly) == 0:
            return []
    return ccw(poly)


def extensions(plan, out_from, out_to):
    """The ring's band between out_from and out_to carried on past the end line to the drum's outer line (w1's call
    on item 34), at the ends where it lands over the joint's opening (its piece's middle within the opening's
    half-angle of its bearing, about the drum's centre), so the beam butts the joint beam there: [convex piece]."""
    root = plan["root"]
    out = []
    for piece in DP.ring_layer(dict(plan, end_line=drum_line(plan)), out_from, out_to):
        q = _inside(piece, plan["end_line"])
        if len(q) < 3 or area(q) <= EPS:
            continue
        c = centroid(q)
        if abs(DL.wrap(math.degrees(math.atan2(c[1] - root[1], c[0] - root[0])) - plan["bearing"])) < plan["half"]:
            out.append(q)
    return out


def beam(plan, piers):
    """The ring beam (module docstring, "The ring beam"): lengths and caps as [(poly, z0, z1)]."""
    _, oak_top, top = beam_z(plan)
    lengths, cores, caps = [], [], []
    for piece, z0, z1 in bands(plan):
        lengths += [(q, z0, z1) for q in cut_spans(piece, piers, BEAM_W / 2, REVEAL / 2)]
        if z1 == oak_top:
            caps += [(q, oak_top, top) for q in cut_spans(piece, piers, BEAM_W / 2, 0.0)]
            cores += [rect(p, -REVEAL / 2, REVEAL / 2, CORE_INSET, BEAM_W - CORE_INSET) for p in piers
                      if contains([piece], at(p, 0.0, BEAM_W / 2))]
    under = beam_z(plan)[0]
    chain = outer_chain(plan)
    lights = []
    for piece in DP.ring_layer(plan, SET, SET + LIGHT_W, z0=under - LIGHT_T, z1=under):
        lights += cut_spans(piece, piers, SET + LIGHT_W / 2, PIER_W / 2 + SET)
    lights += extensions(plan, SET, SET + LIGHT_W)
    lights.sort(key=lambda q: chain.nearest(centroid(q)))
    lit, mark = [], 0.0
    for n, q in enumerate(lights):
        if chain.nearest(centroid(q)) >= mark:
            lit.append(n)
            mark = chain.nearest(centroid(q)) + LIGHT_PITCH
    return Beam(lengths, cores, caps, lights, lit)


def core_z(plan):
    """A beam core's z range: CORE_INSET inside the oak's underside and top."""
    under, oak_top, _ = beam_z(plan)
    return under + CORE_INSET, oak_top - CORE_INSET


def beam_ends(plan):
    """The beam's two end faces: [{inner, outer, z0, z1, line}], the chain's first end then its last, each face from
    its outer point (on the ring's outer face) to its inner (BEAM_W in), z the beam's underside and top; line
    END_LINE where it ends on the end line, DRUM_LINE where it carries on to the drum's outer line (extensions)."""
    under, _, top = beam_z(plan)
    out = []
    ext = extensions(plan, 0.0, BEAM_W)
    for k in (0, -1):
        line, ln = END_LINE, plan["end_line"]
        o = DL.split(DL.offset(plan["base"], TJ.TERRACE_OUT), ln)[0]
        if any(contains([q], v) or min(vlen(vsub(v, w)) for w in q) <= EPS for q in ext for v in (o[k],)):
            line, ln = DRUM_LINE, drum_line(plan)
        o_out = DL.split(DL.offset(plan["base"], TJ.TERRACE_OUT), ln)[0]
        o_in = DL.split(DL.offset(plan["base"], TJ.TERRACE_OUT - BEAM_W), ln)[0]
        out.append(dict(outer=o_out[k], inner=o_in[k], z0=under, z1=top, line=line))
    return out


def slab_regions(ctx, plan):
    """(hall, band): the lobby's ceiling and the ring's roof as the lobby builds them, their outer edge on the beam's
    inner face (the base offset TERRACE_OUT - BEAM_W) instead of the ring's outer face."""
    out = TJ.TERRACE_OUT - BEAM_W
    hall = ccw(TJ.foot_ring(ctx, plan["base"], out)[0])
    o_in = DL.split(DL.offset(plan["base"], out), plan["end_line"])[0]
    return hall, DP.band_poly(ctx, o_in, plan["end_line"], plan["facade_split"])
