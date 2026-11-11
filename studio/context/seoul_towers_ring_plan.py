#!/usr/bin/env python3
"""A design tower's foot ring in the stadium wall's construction (brief 56 items 8, 16, 18, 19, 34, 44, 49 to 54
and 59): the plan, pure Python on seoul_towers_lobby_design_plan.design_plan's plan, with no rows of its own.
seoul_towers_ring builds from it, seoul_towers_lobby_design places the ring's glazing, foot band and slabs round it, and
seoul_towers_ring_checks checks the rows against it.
The suite: python3 studio/context/tests/seoul_towers_ring_test.py

The ring's section (plan studs; "in" is the depth in from the ring's outer face, the plinth's face, along the outward
normal; z above the street):
- Piers (items 8 and 54): PIER_W across by PIER_D deep, the drum's pier (seoul_stadium_wall_dims PIER_W by PIER_D) at
  SCALE, the tower edge's section against the drum ring beam's (seoul_roof_dims TOWER_EDGE_W over EDGE_W), so the
  ring's pier keeps the drum pier's proportion as its beam keeps the drum beam's. Its outer face is on the ring's outer
  face, flush with the ring beam's, so it runs in through the plinth and the ring's glass into the lobby, as the drum's
  pier straddles its glazing line. Outside the glass it stands on a bronze shoe on the plinth and rises to the ring
  beam's underside: fluted Charcoal up to the band (two halves either side of a FLUTE_W groove whose charcoal back,
  FLUTE_D in, carries the lit groove's strip), a Charcoal block through the band, and above it two oak halves either
  side of a bronze core showing in a JOINT_REVEAL slot on its face (the roof edge's reveal), CORE_INSET back. Inside,
  on a bronze shoe on the lobby floor up to the cove's ledge (as the glass's mullions), it is oak in the same way.
  Each shoe stands PIER_SHOE_MARGIN past the pier's sides and inner face (flush with the plinth's face outside) and
  carries brass bolt caps (seoul_roof_dims BOLT_CAP_D by BOLT_CAP_H) on its margin.
- Pier positions (item 8: the stadium's 26-stud rhythm): pier_pitch is two of the drum's bays (seoul_stadium_wall_dims
  PIER_PITCH_DEG) at the drum's glazing radius, measured along the ring's outer face. The two door piers flank the
  street entrance's canopy and its parked leaves, SET clear of both (door_clear, stepping out SEARCH_STEP at a time);
  from each the piers march outward one pitch apart. A pier whose footprint (shoes included) would cross a facet's
  corner, or come nearer than CORNER_CLEAR to it at any depth, moves along the face by the least amount that clears
  it (never toward the canopy for the door piers, never nearer than half a pitch to the pier before); the march stops
  where a pier would come nearer than CORNER_CLEAR to the end line or the end runs' glazing (clear_of_ends).
- Louvres (items 5, 8 and 52): dark bronze blades LOUVRE_T across, from behind the foot band's lip and glow strip to
  LINE_T and SET short of the glass (louvre_depths), on the fin chain midway, between the piers at the drum fins'
  pitch: each gap between two piers divided evenly in round(gap / pitch) spaces, and from the end piers to the
  chain's ends at the pitch itself; none in the door, none within LOUVRE_CLEAR of a pier, none within END_GAP of the
  end runs' glazing; those over the canopy's width from its top; a louvre within LOUVRE_T of a corner on the corner's
  bisector. They rise from the plinth to the beam's
  underside, behind the band's carrier, each with a white strip on its inner edge face (louvre_strip).
- The show band (items 51 and 59): band_z, BAND_H under the drum's concourse roof line, as the drum's band. A
  Charcoal carrier between the piers from SET in to the lip's depth, and white strips LINE_T proud of the ring's
  outer face over the piers and the carriers, both carried on past the end line at both ends (band_layer) to the
  outer face of the nearest grade drum pier's front band strip (band_fronts), over the neck's roof where they cross
  it, with a return along that face to the front strip's end (band_returns), so the ring's band meets the drum's;
  where they would come nearer than SET to the end runs' glazing they stop SET short of it instead.
- The plinth (items 49 and 50): fluted Charcoal, its ribs FLUTE_W apart at about the louvres' pitch (plinth_flutes).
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
    bands(plan) -> [(poly, z0, z1)]: the beam's footprint pieces (above); extensions(plan, out_from, out_to,
        every=False) -> the band's pieces between the end line and the drum's outer line at the ends over the joint
        (every end when every); drum_line(plan)
    beam(plan, piers) -> Beam: lengths and caps [(poly, z0, z1)], cores [poly] (core_z(plan)), lights [poly], lit
    beam_z(plan) -> (underside, oak top, cap top); pier_top_in(plan) -> the inside half's top
    beam_ends(plan) -> [{inner, outer, z0, z1, line}]: the beam's end faces, the chain's first end then its last
        (line END_LINE or DRUM_LINE), for the joint beam that meets it (item 34)
    slab_regions(ctx, plan) -> (hall, band): the lobby's ceiling and the ring's roof less the beam's band
    outer_chain(plan), fin_chain(plan) -> Chain; at(pier, along, depth), rect(pier, a0, a1, d0, d1); centroid(poly)
    LOUVRE_T, LINE_T, LINE_W, LOUVRE_LINE_W, FLUTE_D, FLUTE_W: the v2 section's values (items 50 to 54)
    louvre_depths(plan) -> (front, back); louvre_strip(plan, p, nrm) -> the inner edge strip's footprint
    band_z(plan) -> (z0, z1); band_runs(plan) -> the end runs' parts in the band's z range; band_obstacles(ctx,
        plan) -> the neck's roof and the drum's piers in that range; band_fronts(ctx, plan) -> [Front] the grade drum
        piers' front band strips; band_stops(ctx, plan) -> BandStops(obstacles, fronts), what the builder takes;
        front_local(plan, front, q) -> (along, out): a plan point in a front's frame
    band_layer(plan, out_from, out_to, stops=(), fronts=()) -> [(poly, z0, z1, front)] the band's layer (above);
        band_pieces(...) -> its polys; band_returns(plan, stops=(), fronts=()) -> [(strip, carrier, z0, z1)];
        band_carriers(plan, piers, stops=(), fronts=()) -> [(poly, z0, z1)]; band_samples(plan, stops=(), fronts=())
        -> [(centre, tangent, length, z0, z1)] the band's strips in sample order;
        face_box(poly, nrm) -> one box on a face
    groove_strip(plan, pier) -> (poly, z0, z1); plinth_flutes(plan, piece) -> the plinth's ribs on a piece
    clockwise(plan, items, where) -> items in show sample order; ring_number(ctx, plan) -> the ring's run number
"""
import math
import sys
from pathlib import Path
from typing import NamedTuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_roof_dims as RD  # noqa: E402
import seoul_roof_edges as RE  # noqa: E402
import seoul_stadium_wall_dims as WD  # noqa: E402
import seoul_stadium_wall_lines as WL  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_joint as TJ  # noqa: E402
import seoul_towers_lobby_design_plan as DP  # noqa: E402
from seoul_towers_layout import (  # noqa: E402
    CANOPY_T, EPS, FIN2_W, GLASS_T, LOBBY_H, SET, ZC, Chain, area, ccw, clip, contains, dedupe, hull, vdot, vlen, vsub,
    vunit)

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
LOUVRE_T = WD.LOUVRE_T                     # item 52 (w1's ruling): a dark bronze blade's thickness, the drum's louvres'
LINE_T, LINE_W = WL.LINE_T, WL.LINE_W      # a white show strip's depth proud of its face and its breadth
LOUVRE_LINE_W = LOUVRE_T - 2 * SET         # item 52 (w1's ruling): the strip on a blade's inner edge, SET inside it
FLUTE_D = CORE_INSET                       # items 50 and 54: a flute's depth into the charcoal, the pier reveal's inset
FLUTE_W = LINE_W + 2 * SET                 # a flute's width: a lit strip with SET clear either side

# ---------------------------------------------------------------------------------------------------- names
KIND_OAK, KIND_CORE, KIND_SHOE, KIND_BOLT, KIND_PANE = "oak", "core", "shoe", "bolt", "pane"   # Solid kinds
KIND_CHARCOAL, KIND_GROOVE = "charcoal", "groove"   # a pier's fluted charcoal below the band, its lit groove's back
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


def louvre_depths(plan):
    """(front, back): a louvre's faces' depths in from the ring's outer face: its front behind the plinth's lip and
    glow strip, its back (the inner edge) LINE_T and SET short of the glass, so the inner edge's strip clears it."""
    rd = plan["ring"]
    return rd["lip_w"] + rd["glow_w"], rd["skin"] - SET - LINE_T


def fin_chain(plan):
    """The louvres' centre line, midway between louvre_depths, from end to end."""
    out = sum(louvre_depths(plan)) / 2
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


def band_z(plan):
    """(z0, z1): the show band's (items 51 and 59): BAND_H under the drum's concourse roof line, as the drum's band."""
    top = plan["z"]["concourse_roof"]
    return top - WL.BAND_H, top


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
    depth = sum(louvre_depths(plan)) / 2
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
    door = (plan["entrance"][1] - plan["entrance"][0]) / 2 + LOUVRE_T
    canopy = DP.canopy_rect(plan)[2] + LOUVRE_T
    keep = PIER_W / 2 + LOUVRE_CLEAR + LOUVRE_T / 2
    over = LOBBY_H + CANOPY_T + SET     # the fins' rule: over the canopy, from its top
    runs = [ccw(part) for run in DP.end_run_parts(plan) for _, part, _, _ in run]
    out = []
    for s in sorted(arcs):
        if abs(s - s_mid) < door or any(abs(s - m) < keep for m in marks):
            continue
        p, seg, t = chain.point(s)
        nrm = (t[1], -t[0])
        for v in (seg, seg + 1):
            if 0 < v < chain.n and abs(s - chain.cum[v]) < LOUVRE_T:
                t0, t1 = chain.edge(v - 1)[2], chain.edge(v)[2]
                p, nrm = chain.poly[v], vunit((t0[1] + t1[1], -t0[0] - t1[0]))
        if all(DL.clears(louvre_poly(plan, p, nrm), run, DP.END_GAP) for run in runs):
            out.append((p, nrm, over if abs(s - s_mid) < canopy else rd["plinth_h"]))
    return out


def louvre_poly(plan, p, nrm):
    """A louvre's plan footprint (CCW): louvre_depths along its normal, LOUVRE_T across."""
    front, back = louvre_depths(plan)
    return _blade(p, nrm, (back - front) / 2, LOUVRE_T / 2)


def louvre_strip(plan, p, nrm):
    """The white strip on a louvre's inner edge face (item 52): its plan footprint (CCW), LINE_T deep behind the
    blade's back, LOUVRE_LINE_W across."""
    front, back = louvre_depths(plan)
    c = (back - front) / 2 + LINE_T / 2
    return _blade((p[0] - nrm[0] * c, p[1] - nrm[1] * c), nrm, LINE_T / 2, LOUVRE_LINE_W / 2)


def _blade(p, nrm, a, w):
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


def _fluted(pier, d1, z0, z1):
    """A pier's outside half below the band (items 50 and 54): two charcoal halves either side of a FLUTE_W groove,
    the groove's charcoal back FLUTE_D in, where its lit strip stands (groove_strip)."""
    w, g = PIER_W / 2, FLUTE_W / 2
    return [Solid(KIND_CHARCOAL, rect(pier, -w, -g, 0.0, d1), z0, z1),
            Solid(KIND_CHARCOAL, rect(pier, g, w, 0.0, d1), z0, z1),
            Solid(KIND_GROOVE, rect(pier, -g, g, FLUTE_D, d1), z0, z1)]


def pier_parts(plan, pier):
    """One pier's solids (module docstring, "Piers"): outside the glass on its shoe on the plinth, fluted charcoal up
    to the band, a charcoal block through it and oak above it up to the beam; inside on its shoe on the floor up to
    the cove's ledge, oak, the glass's slot over that half closed by a pane."""
    rd = plan["ring"]
    skin, floor = rd["skin"], plan["z"]["floor_top"]
    under = beam_z(plan)[0]
    b0, b1 = band_z(plan)
    top_in = pier_top_in(plan)
    w, m = PIER_W / 2, SHOE_MARGIN
    inner = skin + GLASS_T + SET                    # the inside shoe's margin stands clear of the glass beside it
    shoe_out = (rd["plinth_h"], rd["plinth_h"] + SHOE_H)
    shoe_in = (floor, floor + SHOE_H)
    out = _fluted(pier, skin, shoe_out[1], b0) + [Solid(KIND_CHARCOAL, rect(pier, -w, w, 0.0, skin), b0, b1)]
    out += _halves(pier, 0.0, skin, b1, under, CORE_INSET, skin)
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


def groove_strip(plan, pier):
    """A pier's lit groove's white strip (item 50, RING_GROOVE): (plan footprint, z0, z1), LINE_W across on the
    groove's back, from the shoe to the band."""
    z0 = plan["ring"]["plinth_h"] + SHOE_H
    return rect(pier, -LINE_W / 2, LINE_W / 2, FLUTE_D - LINE_T, FLUTE_D), z0, band_z(plan)[0]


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


def extensions(plan, out_from, out_to, every=False):
    """The ring's band between out_from and out_to carried on past the end line to the drum's outer line (w1's call
    on item 34), at the ends where it lands over the joint's opening (its piece's middle within the opening's
    half-angle of its bearing, about the drum's centre), so the beam butts the joint beam there; at every end when
    `every` (the show band, item 59, which bridges the PLANTER_W gap to the drum at Gust's ends too): [convex piece]."""
    root = plan["root"]
    out = []
    for piece in DP.ring_layer(dict(plan, end_line=drum_line(plan)), out_from, out_to):
        q = _inside(piece, plan["end_line"])
        if len(q) < 3 or area(q) <= EPS:
            continue
        c = centroid(q)
        bearing = math.degrees(math.atan2(c[1] - root[1], c[0] - root[0]))
        if every or abs(DL.wrap(bearing - plan["bearing"])) < plan["half"]:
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
    inner face (the base offset TERRACE_OUT - BEAM_W) instead of the ring's outer face. A kit tower has no ring
    (its collar stands there): its hall is the shaft's outline (the base) and it has no ring roof (None)."""
    if plan["kit"]:
        return ccw(plan["base"]), None
    out = TJ.TERRACE_OUT - BEAM_W
    hall = ccw(TJ.foot_ring(ctx, plan["base"], out)[0])
    o_in = DL.split(DL.offset(plan["base"], out), plan["end_line"])[0]
    return hall, DP.band_poly(ctx, o_in, plan["end_line"], plan["facade_split"])


# ---------------------------------------------------------------------------------------------------- the band and base
def band_runs(plan):
    """The end runs' glazing parts standing in the band's z range, as CCW plan polygons."""
    b0, b1 = band_z(plan)
    return [ccw(poly) for run in DP.end_run_parts(plan) for _, poly, z0, z1 in run if z0 < b1 and z1 > b0]


def band_obstacles(ctx, plan):
    """What the band's ends stop at, besides the end runs' glazing: the neck's roof where it reaches the band's z
    range (its hull, as the lobby's checks read it) and every drum pier whose shaft stands through that range
    (seoul_stadium_wall_grid's table: built, its foot under the band's top), its PIER_W by PIER_D footprint on its
    bearing (seoul_stadium_wall_dims.pier_r): [CCW plan polygon]."""
    import seoul_stadium_wall_grid as WG   # lazily: the table reads seoul_stadium, which loads the towers' modules
    b0, b1 = band_z(plan)
    out = [ccw(hull(plan["neck"]))] if plan["z"]["head"] < b1 and plan["z"]["neck_top"] > b0 else []
    r0, r1 = WD.pier_r(ctx)
    root = plan["root"]
    for pier in WG.table(ctx):
        if pier.kind == WG.KIND_NONE or pier.foot >= b1:
            continue
        a = math.radians(DL.archive_dir(ctx, pier.bearing))
        u, v = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
        out.append(ccw([(root[0] + u[0] * r + v[0] * w, root[1] + u[1] * r + v[1] * w)
                        for r, w in ((r0, -WD.PIER_W / 2), (r1, -WD.PIER_W / 2), (r1, WD.PIER_W / 2),
                                     (r0, WD.PIER_W / 2))]))
    return out


class Front(NamedTuple):
    """A grade drum pier's front band strip (the drum's band wrapped round the pier, seoul_stadium_wall_band) as plan
    studs about the drum's centre: u its bearing's unit direction, t square to it (counter-clockwise), face its outer
    face's distance along u (the pier's outer face and LINE_T), half its half-length along t (the pier's half-width and
    LINE_T, so it covers the side strips' ends)."""
    u: tuple
    t: tuple
    face: float
    half: float


class BandStops(NamedTuple):
    """What the band's ends meet: obstacles (band_obstacles) and fronts (band_fronts)."""
    obstacles: list
    fronts: list


def band_fronts(ctx, plan):
    """The front band strips of the drum's grade piers (seoul_stadium_wall_grid.GRADE_KINDS, the piers the drum's band
    wraps), [Front], each on its bearing (seoul_stadium_wall_dims.pier_r, PIER_W)."""
    import seoul_stadium_wall_grid as WG   # lazily: the table reads seoul_stadium, which loads the towers' modules
    face = WD.pier_r(ctx)[1] + LINE_T
    out = []
    for pier in WG.table(ctx):
        if pier.kind in WG.GRADE_KINDS:
            a = math.radians(DL.archive_dir(ctx, pier.bearing))
            out.append(Front((math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a)), face, WD.PIER_W / 2 + LINE_T))
    return out


def band_stops(ctx, plan):
    """The BandStops the ring's builder takes: band_obstacles and band_fronts."""
    return BandStops(band_obstacles(ctx, plan), band_fronts(ctx, plan))


def front_local(plan, front, q):
    """q in a front's frame: (along t, out along u) from the drum's centre."""
    d = vsub(q, plan["root"])
    return vdot(front.t, d), vdot(front.u, d)


def _front_of(plan, pieces, fronts):
    """The front an end's carried pieces join: the nearest along to their point nearest the drum's centre."""
    q = min((p for piece in pieces for p in piece), key=lambda p: vlen(vsub(p, plan["root"])))
    return min((f for f in fronts if front_local(plan, f, q)[1] > 0), key=lambda f: abs(front_local(plan, f, q)[0]))


def _raised(plan, poly):
    """A carried piece's z range: band_z, its underside SET over the neck's roof where it stands over that roof."""
    b0, b1 = band_z(plan)
    z = plan["z"]
    if z["head"] < b1 and z["neck_top"] > b0 and DL.clearance(poly, ccw(hull(plan["neck"]))) < SET:
        return z["neck_top"] + SET, b1
    return b0, b1


def band_layer(plan, out_from, out_to, stops=(), fronts=()):
    """The show band's layer between out_from and out_to (item 59, unbroken): [(poly, z0, z1, front)], front the Front
    an end's carried piece joins (None on the ring). The ring's band whole; where a ring piece would come nearer than
    SET to an obstacle (the end runs' glazing, and stops: band_obstacles) the band stops SET short of it on the tower's
    side and that end carries on no further. Each other end is carried on past the end line (extensions, every):
    - with fronts, to the nearest grade drum pier's front strip's outer face's plane (the join; band_returns closes it
      to that strip), standing over the neck's roof (from SET over its top) where it crosses it, unless the end runs'
      glazing stops it (then SET short of it, as a ring piece);
    - without fronts, to the drum's outer line, cut together on one line across the band SET short of the farthest
      reach from the drum of any obstacle it comes nearer than SET to."""
    runs = band_runs(plan)
    obstacles = runs + list(stops)
    chain = outer_chain(plan)
    b0, b1 = band_z(plan)

    def end_of(poly):
        return chain.nearest(centroid(poly)) > chain.length / 2

    def short_of(piece, hit, pieces):
        nrm, _ = DP.end_cut(plan, piece, 0.0)
        c = max(vdot(nrm, p) for r in hit for p in r) + SET
        return [ccw(q) for q in (clip(q, nrm, c) for q in pieces) if len(q) >= 3]

    out, stopped = [], set()
    for piece in DP.ring_layer(plan, out_from, out_to):
        hit = [r for r in obstacles if DL.clearance(piece, r) < SET]
        if len(hit) > 0:
            stopped.add(end_of(piece))
            out += [(q, b0, b1, None) for q in short_of(piece, hit, [piece])]
        else:
            out.append((piece, b0, b1, None))
    for end in (False, True):
        if end in stopped:
            continue
        mine = [q for q in extensions(plan, out_from, out_to, every=True) if end_of(q) == end]
        if len(fronts) > 0:
            f = _front_of(plan, mine, fronts)
            cut = [ccw(q) for q in (clip(q, f.u, f.face + vdot(f.u, plan["root"])) for q in mine) if len(q) >= 3]
            hit = [r for r in runs if any(DL.clearance(q, r) < SET for q in cut)]
            if len(hit) > 0:
                out += [(q, b0, b1, None) for q in short_of(cut[0], hit, cut)]
            else:
                out += [(q,) + _raised(plan, q) + (f,) for q in cut]
            continue
        hit = [r for r in obstacles if any(DL.clearance(q, r) < SET for q in mine)]
        out += [(q, b0, b1, None) for q in (short_of(mine[0], hit, mine) if len(hit) > 0 else mine)]
    return out


def band_pieces(plan, out_from, out_to, stops=(), fronts=()):
    """band_layer's pieces' footprints: [poly]."""
    return [q for q, _, _, _ in band_layer(plan, out_from, out_to, stops, fronts)]


def _carrier_depths(plan):
    return SET, plan["ring"]["lip_w"]


def band_returns(plan, stops=(), fronts=()):
    """Where a carried end's strip or carrier lands on its front's plane past the front strip's end, the return that
    closes the band to it (item 59): [(strip, carrier, z0, z1)], polys in the front's frame, the strip LINE_T deep on
    the plane (the front strip's own depth) from the farthest landing to the front strip's end face, the carrier behind
    it from SET to the carrier's depth back, reaching SET short of the pier's side strip (the front strip's end); None
    for the carrier where that leaves none."""
    pieces = band_layer(plan, -LINE_T, 0.0, stops, fronts) + band_layer(plan, *_carrier_depths(plan), stops, fronts)
    landed = {}
    for poly, z0, z1, f in pieces:
        if f is None:
            continue
        on = [a for a, r in (front_local(plan, f, q) for q in poly) if abs(r - f.face) <= EPS]
        held = landed.setdefault(id(f), [f, [], z0, z1])
        held[1] += on
        held[2], held[3] = max(held[2], z0), min(held[3], z1)
    out = []
    root = plan["root"]
    d0, d1 = _carrier_depths(plan)
    for f, on, z0, z1 in landed.values():
        if len(on) == 0 or (min(on) >= -f.half and max(on) <= f.half):
            continue
        side = 1.0 if sum(on) > 0 else -1.0
        far = max(on) if side > 0 else min(on)

        def box(a0, a1, r0, r1):
            return ccw([(root[0] + f.t[0] * a + f.u[0] * r, root[1] + f.t[1] * a + f.u[1] * r)
                        for a, r in ((a0, r0), (a1, r0), (a1, r1), (a0, r1))])

        rim = f.face - LINE_T
        back = box(side * (f.half + SET), far, rim - d1, rim - d0) if side * far > f.half + SET + EPS else None
        out.append((box(side * f.half, far, rim, f.face), back, z0, z1))
    return out


def band_carriers(plan, piers, stops=(), fronts=()):
    """The band's charcoal carrier between the piers (items 51 and 59): [(poly, z0, z1)], from SET in from the
    ring's outer face to the foot band's lip's depth, so the louvres run on behind it (a corner louvre, turned on its
    corner's bisector, reaches a little ahead of the others' fronts), its ends as band_layer's with stops and fronts,
    and the returns' carriers (band_returns)."""
    d0, d1 = _carrier_depths(plan)
    out = []
    for piece, z0, z1, _ in band_layer(plan, d0, d1, stops, fronts):
        out += [(q, z0, z1) for q in cut_spans(piece, piers, (d0 + d1) / 2, PIER_W / 2)]
    return out + [(carrier, z0, z1) for _, carrier, z0, z1 in band_returns(plan, stops, fronts) if carrier is not None]


def face_box(poly, nrm):
    """A thin convex piece on a face as one box: (centre, tangent, length, depth), its length the part of the piece's
    extent along the face that both its faces span (so it stays inside the piece at a corner or a slanted cut)."""
    t = (-nrm[1], nrm[0])
    vs = [vdot(nrm, p) for p in poly]
    lo, hi = min(vs), max(vs)
    sides = []
    for v in (lo, hi):
        us = [vdot(t, p) for p, pv in zip(poly, vs) if abs(pv - v) <= EPS]
        sides.append((min(us), max(us)))
    u0, u1 = max(sides[0][0], sides[1][0]), min(sides[0][1], sides[1][1])
    u, v = (u0 + u1) / 2, (lo + hi) / 2
    return (t[0] * u + nrm[0] * v, t[1] * u + nrm[1] * v), t, u1 - u0, hi - lo


def _normal_of(poly):
    """The outward normal of a piece along the ring's face: square to its longest edge, away from the hall."""
    n = len(poly)
    a, b = max(((poly[k], poly[(k + 1) % n]) for k in range(n)), key=lambda e: vlen(vsub(e[1], e[0])))
    t = vunit(vsub(b, a))
    return (t[1], -t[0]) if vdot((t[1], -t[0]), vsub(a, centroid(poly))) >= 0 else (-t[1], t[0])


def band_samples(plan, stops=(), fronts=()):
    """The band's white strips (item 59, RING_BAND): [(centre, tangent, length, z0, z1)], LINE_T proud of the ring's
    outer face over its piers and carriers (band_layer's z), and the returns' strips (band_returns), each face piece
    split evenly in strips at most a drum bay (half a pier pitch) long; clockwise about the tower (clockwise)."""
    bay = plan["ring"]["pier_pitch"] / 2
    faces = [(q, z0, z1) for q, z0, z1, _ in band_layer(plan, -LINE_T, 0.0, stops, fronts)]
    faces += [(strip, z0, z1) for strip, _, z0, z1 in band_returns(plan, stops, fronts)]
    out = []
    for piece, z0, z1 in faces:
        nrm = _normal_of(piece)
        c, t, length, _ = face_box(piece, nrm)
        n = max(1, math.ceil(length / bay - EPS))
        for k in range(n):
            u = (k + 0.5 - n / 2) * length / n
            out.append(((c[0] + t[0] * u, c[1] + t[1] * u), t, length / n, z0, z1))
    return clockwise(plan, out, lambda s: s[0])


def plinth_flutes(plan, piece):
    """The plinth's flutes along one piece of its front layer (FLUTE_D deep): the ribs between them, [poly], the
    piece's face divided evenly in slots about the louvres' pitch, each a rib with half a FLUTE_W flute either side."""
    nrm = _normal_of(piece)
    t = (-nrm[1], nrm[0])
    us = [vdot(t, p) for p in piece]
    u0, u1 = min(us), max(us)
    n = max(1, round((u1 - u0) / plan["ring"]["pitch"]))
    slot = (u1 - u0) / n
    out = []
    for k in range(n):
        a, b = u0 + k * slot + FLUTE_W / 2, u0 + (k + 1) * slot - FLUTE_W / 2
        rib = clip(clip(piece, t, a), (-t[0], -t[1]), -b)
        if len(rib) >= 3 and area(rib) > EPS:
            out.append(ccw(rib))
    return out


def clockwise(plan, items, where):
    """items in show sample order: clockwise about the tower's centre from the ring's counter-clockwise end (the
    seoul_stadium_wall_lines contract), by the bearing of where(item) measured from the drum's direction."""
    c, root = plan["centre"], plan["root"]
    ref = math.atan2(root[1] - c[1], root[0] - c[0])

    def turn(item):
        p = where(item)
        return (math.atan2(p[1] - c[1], p[0] - c[0]) - ref) % (2 * math.pi)

    return sorted(items, key=turn, reverse=True)


def ring_number(ctx, plan):
    """The ring's run number (seoul_stadium_wall_lines.ring_number) of the joint its tower stands at: the gallery
    nearest the joint record's centre, seoul_stadium.towers_by_gallery's rule."""
    import seoul_stadium as SS   # lazily: the stadium's module loads its siblings, which load the towers' modules
    return WL.ring_number(SS.nearest_gallery(ctx, plan["joint"][TJ.J_CENTRE])[0])
