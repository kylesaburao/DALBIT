#!/usr/bin/env python3
"""Where the stadium roof seats on the towers (brief 42, s4; answer 127: "At each tower: dark bronze shoes and a lit
glass slot"). b1's roof (seoul_roof) springs from the three design towers' drum-side faces at about z 120; this
module publishes the towers' side of that seat for the roof to read. Pure Python on ctx and the design lofts.

API (plan studs; z above the street; a tower is its key, "Needle", "Gust" or "SkyGate", as roof_springs' `tower`)
    SLOT_W     the lit glass slot's width: the roof's oak edge stops this far out from the tower's outline (the loft
               ring at that z), measured square to the outline
    face_band(ctx, tower, z0, z1) -> dict: the design tower's facade between z0 and z1 (z0 < z1, inside the loft
        above the lobby), whatever SOURCE builds (as seoul_towers_joint.joint):
        FB_OUTLINE_AT   outline_at(z) -> [(x, y), ...]: the loft ring interpolated at z (seoul_towers.envelope), CCW;
                        vertex k (0-based) keeps its index at every z, facet k runs from vertex k to k + 1 (wrapping)
        FB_SIDES        the facet count
        FB_RINGS        the loft's ring heights strictly between z0 and z1 (the facets bend there)
        FB_GLASS_IN     the glass's outer face, this far inside the outline (TIER glass_in)
        FB_GLASS_T      the glass's thickness (Kit's glass thickness), so its inner face is FB_GLASS_IN + FB_GLASS_T in
        FB_MULLION_D    the mullions' depth, standing from SET inside the glass's outer face outward (TIER fin2_d)
        FB_FIN_D        the facet edges' depth, from SET inside the outline inward (TIER fin_d)
        FB_SLAB_OUT     how far the slab edges stand past the outline (TIER slab_out)
        FB_SET          the house's coplanar step (SET)
        FB_SLABS        the z of every floor line in z0..z1 (slab edge 2 * DETAIL floor edge tall centred on it,
                        spandrel TIER spandrel tall under it); clear bands aren't applied (the sky floors' clear
                        glass stands far above the roof)
        FB_DRUM_SIDE    the facets (0-based, as FB_OUTLINE_AT's) facing the drum anywhere in the band: a facet of
                        outline_at(z) at z0, z1 or a ring between whose chord midpoint lies within the joint's opening
                        half angle (joint O_HALF) of the tower's bearing from the root and whose outward normal faces
                        the root, sorted
        FB_CENTRE       the placed design centre (joint J_CENTRE)
The suite: python3 studio/context/tests/seoul_towers_roof_seat_test.py
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_joint as TJ  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402

# ---------------------------------------------------------------------------------------------------- decisions
SLOT_W = 2.0   # answer 127: "a narrow lit glass slot runs between the roof's oak edge and the tower's glass, so roof
               # and tower read as separate pieces": the gap from the outline to the oak edge (b3's value)

# ---------------------------------------------------------------------------------------------------- names
FB_OUTLINE_AT, FB_SIDES, FB_RINGS, FB_GLASS_IN, FB_GLASS_T = "outline_at", "sides", "rings", "glass_in", "glass_t"
FB_MULLION_D, FB_FIN_D, FB_SLAB_OUT, FB_SET, FB_SLABS = "mullion_d", "fin_d", "slab_out", "set", "slabs"
FB_DRUM_SIDE, FB_CENTRE = "drum_side", "centre"
TOWER_KEYS = tuple(row[0] for row in ST.TOWERS)
NAME_EN = {row[0]: row[3] for row in ST.TOWERS}   # joint() takes the English name


# ---------------------------------------------------------------------------------------------------- the towers
def design_record(ctx, tower):
    """The tower's design record (seoul_towers.tower_records with every tower's DESIGN source)."""
    if tower not in TOWER_KEYS:
        raise ValueError(f"seoul_towers_roof_seat: {tower!r} isn't one of {TOWER_KEYS}")
    for t in ST.tower_records(ctx, sources={k: TL.DESIGN for k in TOWER_KEYS}):
        if t["key"] == tower:
            return t
    raise ValueError(f"seoul_towers_roof_seat: tower_records gave no {tower}")


def facet_normals(poly):
    """Each facet's outward unit plan normal (facet k from vertex k to k + 1; the polygon CCW)."""
    n = len(poly)
    out = []
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        ln = math.hypot(b[0] - a[0], b[1] - a[1])
        out.append(((b[1] - a[1]) / ln, -(b[0] - a[0]) / ln))
    return out


def drum_side(ctx, poly, bearing, half):
    """The facets of poly (0-based) facing the drum: chord midpoint within half of the bearing about the root, outward
    normal facing the root."""
    out = []
    root = (ctx.root.x, ctx.root.y)
    for k, nrm in enumerate(facet_normals(poly)):
        a, b = poly[k], poly[(k + 1) % len(poly)]
        mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        faces = nrm[0] * (root[0] - mid[0]) + nrm[1] * (root[1] - mid[1]) > 0
        if faces and abs(DL.wrap(DL.angle_of(ctx, mid) - bearing)) <= half:
            out.append(k)
    return out


def tower_bearing(ctx, centre):
    """The tower's bearing from the root (degrees): its placed centre's (on its pad's bearing, check_placed)."""
    return DL.angle_of(ctx, centre)


# ---------------------------------------------------------------------------------------------------- face_band
def face_band(ctx, tower, z0, z1):
    t = design_record(ctx, tower)
    if not (ST.LOBBY_TOP <= z0 < z1 <= t["top"]):
        raise ValueError(f"seoul_towers_roof_seat.face_band: {tower}'s band {z0}..{z1} isn't inside its facade "
                         f"({ST.LOBBY_TOP}..{t['top']})")
    j = ST.joint(ctx, NAME_EN[tower])
    bearing, half = tower_bearing(ctx, j[TJ.J_CENTRE]), j[TJ.J_OPENING][TJ.O_HALF]
    rings = [z for z, _ in t["rings"] if z0 < z < z1]
    facing = set()
    for z in [z0] + rings + [z1]:
        facing |= set(drum_side(ctx, ST.envelope(t, z), bearing, half))

    def outline_at(z, t=t):
        return ST.envelope(t, z)

    return {FB_OUTLINE_AT: outline_at, FB_SIDES: t["sides"], FB_RINGS: rings,
            FB_GLASS_IN: ST.TIER["glass_in"], FB_GLASS_T: ST.KIT_GLASS_T, FB_MULLION_D: ST.TIER["fin2_d"],
            FB_FIN_D: ST.TIER["fin_d"], FB_SLAB_OUT: ST.TIER["slab_out"], FB_SET: ST.SET,
            FB_SLABS: [z for _, z in ST.floor_lines(t) if z0 <= z <= z1],
            FB_DRUM_SIDE: sorted(facing), FB_CENTRE: j[TJ.J_CENTRE]}
