#!/usr/bin/env python3
"""Seoul 2100 (brief 43, answers 13 to 18): the overhead LED rings' sections and the house rings, s3's. Pure Python 3,
stdlib only, unit-free: every length is in whatever unit the caller passes (archive metres or plan studs), every
angle in degrees. seoul_production_rigtable.py builds the Rig table's Rings and trims the cross members with it;
seoul_production.py places the house rings' heads with it.

The rule
- Every ring's section is THICKEN times the archive's (BRIEF43_THICKEN by answer 15, THIN by brief 46 item 67). Its
  width grows from one face, which stays where it is: outward from the inner face for a ring the PA hangs inside
  (answer 19: the production ring), inward from the outer face otherwise (the secondary keeps the PA carriers' seat on
  its outer side; answer 20). Its depth grows down from its top, which stays at the archive's height (answer 8):
  whatever hangs under a ring hangs lower by the depth it gains.
- NEW_RINGS house rings stand past the production ring (answers 16 and 19), concentric with it, keeping the archive's
  outermost spacing from the thickened production ring: its mid + k (archive production mid - archive secondary mid),
  k = 1..NEW_RINGS. Each takes the production ring's thickened section, centred on its mid radius, and its heights.
- Each house ring carries as many heads as the production ring, at the same angles (answer 18: 48 places at 7.5
  degrees from the production ring's first), on the production heads' radial offset from their ring's mid.
- Every ring keeps one place in RING_HEAD_KEEP_EVERY by azimuth (brief 46 answer 1), the same places on each ring, so
  each stays evenly spaced. A kept head keeps its place's number.

API
    BRIEF43_THICKEN, THIN, THICKEN, NEW_RINGS   the factor (their product) and the house ring count
    NEW_RING_ROLE, NEW_RING_ID             the house rings' role and id format, numbered from 1 outward
    NEW_HEAD_ID, NEW_HEAD_KEY, NEW_HEAD_FIRST   the house heads' id and BindingKey formats and the first number (b2's
                                           contract: they continue the 72 heads' numbering)
    thickened(inner, outer, z_min, z_max, keep_inner) -> (inner, outer, z_min, z_max)   a ring's thickened section, its
                                           inner face kept when keep_inner, else its outer face
    new_mids(step, production_mid) -> [mid]   the house rings' mid radii, inner first: production_mid (the thickened
                                           production ring's) plus k steps (the archive's outermost spacing)
    new_section(mid, width, depth, z_max) -> (inner, outer, z_min, z_max)   a house ring's section from the production
                                           ring's archive width, depth and top
    head_angles(first, count) -> [angle]   count angles a full turn apart / count, from first, counter-clockwise
    head_numbers(ring_index, count) -> [n]   the house heads' numbers on house ring ring_index (1-based)
    RING_HEAD_KEEP_EVERY, keeps_head(k) -> bool   whether place k (0-based, by azimuth) on a ring keeps its head
    trimmed(a, b, centre, bands) -> (a, b)   a radial member's ends moved along it to the faces of the bands (inner,
                                           outer) its ends stand in: its inner end to that band's outer face, its outer
                                           end to that band's inner face; an end in no band stays
    least_gap(parts, others, centre, within) -> (distance, id)   the nearest of others [(id, corners)] to any of parts
                                           [corners] (each a part's corner points), as upright prisms round their
                                           corners (seoul_roof_geom.prism_distance, a bound from below), looking only
                                           within `within` of the parts' radial and height span about centre;
                                           (inf, "") when none is that near
The suite: python3 studio/context/tests/seoul_production_rings_test.py
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seoul_landscape_geom as plan_geom  # noqa: E402  (convex_hull)
import seoul_roof_geom as roof_geom  # noqa: E402  (prism_distance)

BRIEF43_THICKEN = 3   # brief 43 answer 15's factor on the archive's section
THIN = 0.6            # brief 46 item 67's factor on that section
THICKEN = BRIEF43_THICKEN * THIN   # every ring's section width and depth, times the archive's
NEW_RINGS = 2     # house rings past the production ring (answer 16)
NEW_RING_ROLE = "outer_annulus"
NEW_RING_ID = "house.rigging.outer_annulus.%03d"
NEW_HEAD_ID = "production.moving_head.%03d"
NEW_HEAD_KEY = "Head%03d"
NEW_HEAD_FIRST = 73   # the stadium's 72 heads (24 pylon, 48 ring) hold 001..072
RING_HEAD_KEEP_EVERY = 3   # a ring keeps every third head by azimuth (brief 46 answer 1)
FULL_TURN = 360.0


def thickened(inner, outer, z_min, z_max, keep_inner):
    """The module docstring's thickened: one face and the top kept."""
    width = THICKEN * (outer - inner)
    if keep_inner:
        inner, outer = inner, inner + width
    else:
        inner, outer = outer - width, outer
    return inner, outer, z_max - THICKEN * (z_max - z_min), z_max


def new_mids(step, production_mid):
    """The module docstring's new_mids."""
    return [production_mid + k * step for k in range(1, NEW_RINGS + 1)]


def new_section(mid, width, depth, z_max):
    """The module docstring's new_section: THICKEN times the width about mid, THICKEN times the depth under z_max."""
    half = THICKEN * width / 2
    return mid - half, mid + half, z_max - THICKEN * depth, z_max


def head_angles(first, count):
    """The module docstring's head_angles."""
    return [first + k * FULL_TURN / count for k in range(count)]


def head_numbers(ring_index, count):
    """The module docstring's head_numbers."""
    start = NEW_HEAD_FIRST + (ring_index - 1) * count
    return list(range(start, start + count))


def keeps_head(k):
    """The module docstring's keeps_head."""
    return k % RING_HEAD_KEEP_EVERY == 0


def _radius(p, centre):
    return math.hypot(p[0] - centre[0], p[1] - centre[1])


def _at(a, b, ra, rb, r):
    """The point at radius r on the radial member a-b (radii ra at a, rb at b)."""
    t = (r - ra) / (rb - ra)
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(len(a)))


def _band_of(r, bands):
    return next((band for band in bands if band[0] <= r <= band[1]), None)


def trimmed(a, b, centre, bands):
    """The module docstring's trimmed."""
    ra, rb = _radius(a, centre), _radius(b, centre)
    if ra > rb:
        b2, a2 = trimmed(b, a, centre, bands)
        return a2, b2
    inner, outer = _band_of(ra, bands), _band_of(rb, bands)
    na = a if inner is None else _at(a, b, ra, rb, inner[1])
    nb = b if outer is None else _at(a, b, ra, rb, outer[0])
    return na, nb


def _prism(corners):
    return (plan_geom.convex_hull([(p[0], p[1]) for p in corners]), min(p[2] for p in corners),
            max(p[2] for p in corners))


def _span(parts, centre):
    """(least radius, greatest radius, least z, greatest z) of the parts' corners about centre."""
    rs = [_radius(p, centre) for c in parts for p in c]
    zs = [p[2] for c in parts for p in c]
    return min(rs), max(rs), min(zs), max(zs)


def _box(corners):
    return [min(p[k] for p in corners) for k in range(3)] + [max(p[k] for p in corners) for k in range(3)]


def _box_gap(a, b):
    return math.sqrt(sum(max(a[k] - b[k + 3], b[k] - a[k + 3], 0.0) ** 2 for k in range(3)))


def least_gap(parts, others, centre, within):
    """The module docstring's least_gap."""
    r0, r1, z0, z1 = _span(parts, centre)
    near = []
    for oid, corners in others:
        o = _span([corners], centre)
        if o[0] <= r1 + within and o[1] >= r0 - within and o[2] <= z1 + within and o[3] >= z0 - within:
            near.append((oid, corners, _box(corners)))
    best = (math.inf, "")
    if len(near) == 0:
        return best
    boxes = [_box(c) for c in parts]
    prisms = {}
    for oid, corners, box in near:
        prism = None
        for i, b in enumerate(boxes):
            if _box_gap(box, b) >= min(best[0], within):
                continue
            prism = _prism(corners) if prism is None else prism
            if i not in prisms:
                prisms[i] = _prism(parts[i])
            d = roof_geom.prism_distance(prism, prisms[i])
            if d < best[0]:
                best = (d, oid)
    return best
