"""The stadium walls' shared values (brief 56, items 1 to 46; w1's contract,
docs/detail-notes/56-stadium-walls/contract.md): every value more than one wall module reads, each with its brief
item. Pure: it imports only seoul_stadium_dims, seoul_roof_dims, math and seoul_stadium_checks (for Kit.Detail.COPLANAR_SET alone).

Units: every value keeps its source's unit, named beside it.
- Bearings are archive degrees, counter-clockwise from archive +x (seoul_stadium_dims').
- Member sections and the offsets the brief gives in studs (PIER_*, LOUVRE_SETBACK, LOUVRE_T, the beams,
  BRANCH_SECTION, SHOE_HALF_ALONG, SHOE_REACH_ALONG, SHOE_END_REACH_ALONG, BASE_HALF_ALONG) are plan studs, as
  seoul_roof_dims' members are: the wall is built in the roof's vocabulary.
- Radii and heights the drum owns stay archive metres in seoul_stadium_dims.
- The faces that mix the two are the functions below: each takes the plan core's ctx and returns plan studs (radii
  from the stadium's centre, z above the street), so every wall module derives them one way.

Radii: a pier, a louvre or a fork stands on its own bearing, so its radii are along that ray. The rings (the ring
beam, the oak base) are dims.RING_FACETS-gons on dims.RING_PHASE; their faces are given at the apothem (a facet's
distance mid-facet), which at a pier's bearing (a facet vertex) lies at apothem / cos(HALF_FACET).

API
- pier_bearings() -> tuple[float, ...]: the PIER_COUNT pier bearings, PIER_PHASE_DEG + n PIER_PITCH_DEG (item 13).
- pier_r(ctx) -> (r0, r1): the outer pier's inner and outer faces on its bearing (item 19c; survey 3): its outer face
  on the foot band plinth's outer face at the vertex line, PIER_D deep.
- base_r(ctx) -> (r0, r1): the oak base's inner and outer faces, vertex radii (item 36): the glazing line's faces.
- base_proud(ctx) -> float: how far an outer pier stands proud of the oak base on its bearing (item 36, d2's ruling:
  the base stays in the glazing line, so the pier stands about 3.6 proud, derived here, not a set value).
- louvre_r(ctx) -> (r0, r1): the louvres' band along each louvre's ray (items 15 and 35): dims.FIN_R0 to dims.FIN_R1
  moved inward by LOUVRE_SETBACK.
- ring_beam_r(ctx) -> (a0, a1): the ring beam's inner and outer faces, apothems (items 6 and 16): its outer face on
  dims.FIN_R1, RING_BEAM_W deep. ring_beam_centre_r(ctx) -> float: its centre line's apothem, the forks' foot line.
- ring_beam_z(ctx) -> (z0, z1): the ring beam's underside and top (items 6 and 16): its top at dims.DRUM_TOP.
- joint_beam_r(ctx) -> (r0, r1): the joint beam's inner and outer faces, vertex radii (item 34): from the pier's inner
  face to the seam (the glazing's outer face, dims.FIN_R0), so it stays out of the towers' crescent, which s2's joint
  check keeps clear below the ring top; the over-joint piers' outer part stands on the terrace there.
- joint_line_apothem(ctx) -> float: the joint line's apothem in plan studs (brief 60): pier_r(ctx)[1] +
  PIER_SHOE_MARGIN + COPLANAR_SET, so a tower's collar placed on it clears every pier's shoe by COPLANAR_SET.
- joint_line(ctx) -> [(x, y)]: the joint line, plan studs, CCW: a PIER_COUNT-gon with a facet centred on each pier
  bearing (its vertices half a pitch either side) at joint_line_apothem(ctx). The towers' collars are placed SET
  off the drum by it, and the joint block (seoul_stadium_joint_block) closes the crescent from it to the shaft.
"""
from __future__ import annotations

import math
from typing import Any

import seoul_roof_dims as rdims
import seoul_stadium_checks as sc
import seoul_stadium_dims as dims

FULL_TURN = 360.0
HALF_FACET = math.radians(dims.BAY_DEG / 2)   # half a facet of the drum's rings, radians

# --- the pier grid (items 4, 13 and 19a), archive degrees ---------------------------------------------------------
PIER_PITCH_DEG = 2 * dims.BAY_DEG   # item 13: a pier on every even bay line, every two 3-degree bays (26 studs)
PIER_PHASE_DEG = dims.RING_PHASE    # item 13: from archive 0
PIER_COUNT = round(FULL_TURN / PIER_PITCH_DEG)   # item 4: the 60-pier rhythm

# --- the outer pier (items 4, 13 and 19c; survey section 3), plan studs ------------------------------------------
PIER_W = 4.0              # item 4: 4 wide, across its bearing
PIER_D = 10.0             # item 4: 10 deep, along its bearing
# item 13: the bronze shoe stands this far past the pier's faces on the plinth. Survey 3: under 0.86 studs the shoe
# stays off the Site foot course's brass line; half the roof's shoe margin (answer 127's) keeps that.
PIER_SHOE_MARGIN = rdims.SHOE_MARGIN / 2

# item 43 (d2's ruling): a pier on the arch stands only where the arch beam's top is at least a pier's width under
# the ring beam's underside; nearer, the arch reads as merged into the ring beam
PIER_MIN_RISE = PIER_W

# --- the louvres (items 5, 15, 35 and 52), plan studs -------------------------------------------------------------
LOUVRE_SETBACK = 3.0      # item 35: the louvres' band moves this far inward, so an outer pier stands about 4 proud
LOUVRE_T = 1.2            # item 52 (w1's ruling): a deep dark bronze blade's thickness, wide enough for the show line
#                           on its inner edge; the towers' rings' blades read it too

# --- the beams (items 6, 9, 16 and 34), plan studs -----------------------------------------------------------------
RING_BEAM_W, RING_BEAM_H = rdims.EDGE_W, rdims.EDGE_H          # item 6: the roof's edge-beam section, 4 by 12
ARCH_BEAM_W, ARCH_BEAM_H = rdims.EDGE_W, rdims.EDGE_H          # item 9: the roof's mouth edge beams' size
# item 34: the beam across each joint is the roof's tower-edge depth deep and its top is the joint record's ring top
# (seoul_stadium.R_TOP); across it runs joint_beam_r(ctx), under the piers' footprint inside the seam
JOINT_BEAM_H = rdims.TOWER_EDGE_H

# --- the forks (items 14 and 45), plan studs -----------------------------------------------------------------------
BRANCH_SCALE = 1.5        # item 45: a branch is the roof's rib at 1.5 times its size, in its 1:2 ratio
# (w across, h deep): each branch's depth lies along its crossing pair's common normal (w1's ruling on I-B's report)
BRANCH_SECTION = (rdims.RIB_W * BRANCH_SCALE, rdims.RIB_H * BRANCH_SCALE)
# items 14 and 41: the top shoe's least half-length along the mouth edge beam, each way of its landing (w1's ruling).
# Each branch end draws back down its axis onto a bronze seat until the two arriving branches clear each other, and
# the shoe grows past this over both seats. It straddles the beam's light line, which runs on unbroken through it.
SHOE_HALF_ALONG = 9.0
# item 41: how far any top shoe reaches along the beam each way of its landing (SHOE_HALF_ALONG and room for a shoe
# grown over its seats), and how far the first and last shoe on a beam reach (their single branch arrives steeply, so
# its seat draws back further toward the beam's middle). The roof's edge module slides its uplight housings clear of
# each shoe at pier_bearings() by these; seoul_stadium_wall_forks checks every shoe lies within them.
SHOE_REACH_ALONG = 9.5
SHOE_END_REACH_ALONG = 14.0
# items 14 and 68: a fork's bronze bearing plate's half-length along the ring beam's top, each way of its pier's
# bearing: the plate sits wholly on the pier's head, so it is half the pier's width (seoul_stadium_wall_forks builds
# every plate this long and raises if its seats reach further). The ring beam's cap stops round it at each fork.
BASE_HALF_ALONG = PIER_W / 2

# --- the joint line (brief 60) -------------------------------------------------------------------------------------
COPLANAR_SET = sc.kit_detail("COPLANAR_SET")   # Kit.Detail.COPLANAR_SET: two faces this far apart never read as one


def pier_bearings() -> tuple[float, ...]:
    """The pier bearings (archive degrees, in [0, 360)), PIER_PHASE_DEG + n PIER_PITCH_DEG."""
    return tuple((PIER_PHASE_DEG + n * PIER_PITCH_DEG) % FULL_TURN for n in range(PIER_COUNT))


def pier_r(ctx: Any) -> tuple[float, float]:
    """The outer pier's inner and outer faces along its bearing, plan studs."""
    outer = ctx.studs(dims.outer_apothem()) / math.cos(HALF_FACET)
    return outer - PIER_D, outer


def base_r(ctx: Any) -> tuple[float, float]:
    """The oak base's inner and outer faces (vertex radii, plan studs): the glazing line's faces, which it fills."""
    return (ctx.studs(dims.GLAZING_R - dims.GLAZING_T / 2), ctx.studs(dims.GLAZING_R + dims.GLAZING_T / 2))


def base_proud(ctx: Any) -> float:
    """How far an outer pier stands proud of the oak base on its bearing, plan studs."""
    return pier_r(ctx)[1] - base_r(ctx)[1]


def louvre_r(ctx: Any) -> tuple[float, float]:
    """The louvres' band along each louvre's ray, plan studs."""
    return ctx.studs(dims.FIN_R0) - LOUVRE_SETBACK, ctx.studs(dims.FIN_R1) - LOUVRE_SETBACK


def ring_beam_r(ctx: Any) -> tuple[float, float]:
    """The ring beam's inner and outer faces, apothems in plan studs."""
    outer = ctx.studs(dims.FIN_R1)
    return outer - RING_BEAM_W, outer


def ring_beam_centre_r(ctx: Any) -> float:
    """The ring beam's centre line, an apothem in plan studs: the forks' feet stand on it at its top."""
    a0, a1 = ring_beam_r(ctx)
    return (a0 + a1) / 2


def ring_beam_z(ctx: Any) -> tuple[float, float]:
    """The ring beam's underside and top, plan studs above the street."""
    top = ctx.z(dims.DRUM_TOP)
    return top - RING_BEAM_H, top


def joint_beam_r(ctx: Any) -> tuple[float, float]:
    """The joint beam's inner and outer faces, vertex radii in plan studs."""
    return pier_r(ctx)[0], ctx.studs(dims.FIN_R0)


def joint_line_apothem(ctx: Any) -> float:
    """The joint line's apothem, plan studs: a pier's outer face, its shoe's margin and COPLANAR_SET."""
    return pier_r(ctx)[1] + PIER_SHOE_MARGIN + COPLANAR_SET


def joint_line(ctx: Any) -> list[tuple[float, float]]:
    """The joint line (module docstring), plan studs, CCW from the vertex half a pitch past the first pier bearing."""
    half = math.radians(PIER_PITCH_DEG / 2)
    vertex_m = joint_line_apothem(ctx) / ctx.studs(1.0) / math.cos(half)
    out = []
    for k in range(PIER_COUNT):
        a = math.radians(PIER_PHASE_DEG + PIER_PITCH_DEG / 2 + k * PIER_PITCH_DEG)
        out.append(ctx.xy(vertex_m * math.cos(a), vertex_m * math.sin(a)))
    return out
