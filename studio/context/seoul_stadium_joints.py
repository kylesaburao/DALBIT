"""The Seoul 2100 stadium's three joints (brief 42, s2; answers 88 to 91, 96 to 99 and 105 to 107): where each tower
stands against the drum, one opening in the glazing line from the exit before its bearing to the exit after it, its
head at dims.JOINT_HEAD. The drum, the entrances and the floor cut and build from this module's geometry; the towers'
side of each joint comes from seoul_stadium.tower_joint (s4's joint() or its stand-in).

What a joint is, in archive metres and degrees (dims.GALLERIES: key, bearing, route id; the tower standing there
from seoul_stadium.joints_at, by the towers' data):
- its wedge (region): the forward side of the stadium's centre between the outer edges of its two exits' spans (each
  exit at dims.JOINT_EXIT_OFFSET from the bearing, its span dims.EXIT_CLEAR / 2 + dims.OPENING_FRAME either side of
  its axis, square to it), so the joint's edges in the glazing line are exactly where those exits' frames ended; its
  clear (clear_region) is the same between the exits' clear edges (dims.EXIT_CLEAR / 2). Inside the wedge the
  glazing and its members go. Outside the glazing line the joint is its arc (outside_region: the rays at
  dims.JOINT_HALF_DEG either side of the bearing, which bound s4's crescent): there the foot band goes and the
  concourse slab stops at the seam (the glazing's outer face, the
  dims.RING_FACETS-gon at vertex dims.FIN_R0), from which s4's lobby floor runs on at z 0. Beyond the glazing's outer
  face the exits' edge lines lie inside those rays, so the two regions never leave a part in between.
- its lobby's cut (lobby_cuts): the concourse slab also stops at the tower lobby's floor outline (s4's
  design_lobby()["lobby"], through seoul_stadium.tower_lobbies), clipped to what the slab keeps, so the lobby's floor
  is the only floor inside it (answer 113 item 4). Without s4's lobby module the seam alone stops it (seoul_stadium's
  PROVISIONAL line).
- the exits inside it (exits_of, host): their records and signs stay, carried in the joint's head.
- the arch towers' spring points (arch_springs): the arch_spring points of the two towers' records, as archive
  angles. The drum's arch springs from those towers' joint edges (seoul_stadium_drum.Arch), not from these.
- the end screens (screens, answer 106 and Q-T4; brief 60's collar joint): the joint's whole arc between its end rays
  (dims.JOINT_HALF_DEG either side of its bearing), grown out to the bay lines either side (so no louvre slot beside
  it stays open), from the joint record's ring top (R_TOP, the joint beam's top) to the wall's ring beam in the glazing
  line, so every joint bay behind the tower's joint block stays glazed. The drum builds them; the louvres stop at
  their floor.

API
- region(deg), clear_region(deg) and outside_region(deg) -> Region: half-planes (a, b, c), the points with
  a x + b y + c >= 0.
- exits_of(deg) -> list of dims.EXITS rows; host(exit_deg) -> the joint key holding that exit, or None.
- seam_cut(k) -> list[Point] and seam_keep(k) -> list[list[Point]] or None: facet k's band from the seam to
  dims.SLAB_R inside a joint's arc (empty when outside), and the band less every arc (None when no arc reaches it),
  archive points; the floor tiles the kept pieces and records the cuts as openings.
- concourse_span(k) -> Concourse(r1, keep, in_arc): where facet k's concourse slab stops, the one rule the floor and
  concourse_regions both read: inside a joint's arc (in_arc) the band to the seam (r1 dims.FIN_R0) and seam_keep(k)'s
  pieces beyond it (keep); elsewhere the band to dims.SLAB_R and no keep.
- concourse_regions(k) -> list[list[Point]]: facet k's concourse slab as the floor tiles it, archive points, convex
  and apart: concourse_span(k)'s band from dims.CONCOURSE_R0 and its keep.
- lobby_cuts(ctx, outlines) -> list[Polygon]: plan-stud convex CCW pieces of the concourse_regions covered by the lobby
  outlines (plan studs, any simple polygon): each outline triangulated, each triangle clipped to each region (repeated
  vertices dropped), pieces of at most seoul_stadium_checks.SLIVER_AREA left out. Apart from each other and from the
  seam cuts by construction; the floor cuts them as openings.
- lobby_checks(ctx, read, decoded, lobbies) -> list[(bool, str)]: per joint, no part whose z range overlaps its
  tower's lobby floor's (more than seoul_stadium_checks.COPLANAR_TOL; the slab's rows) overlaps the lobby's outline in
  plan by more than SLIVER_AREA (FAIL names the tower and the rows), printing the overlap and the outline's area
  inside the slab's edge. `lobbies` is seoul_stadium.tower_lobbies' {tower name: Lobby}; None (s4's lobby module not
  here) gives no result: nothing is measured, and tower_lobbies prints the PROVISIONAL line.
- arch_springs(ctx) -> dict[key, degrees]: the arch_spring of each joint whose tower record has one (its test reads
  it to hold the towers' records to that field).
- screens(ctx) -> list[Screen]: the end screens, one per joint, numbered from 1 in dims.GALLERIES' order;
  screen_over(key, number, deg, top) -> Screen: one joint's (its bearing deg, its floor top in metres).
- solids(read, decoded) -> list[Solid]: every part of a section as a Solid (its plan hull in studs, z range, source
  id); hits(solids, polys, z0, z1) -> the solids whose footprint overlaps any of polys by more than SLIVER_AREA
  between z0 and z1. The towers' joint block checks read the Stadium section through them.
- checks(ctx, read, decoded) -> list[(bool, str)]: on every part of the section (seoul_rows.reader's): per joint its
  half-angle against s4's and its record's fields, its arc clear from the concourse to the seam between the slab and
  Plan.DOOR_H but for the free-standing jambs and columns, and a LANE_W lane on its bearing from inside the inner wall
  to the tower's face; per exit inside a joint, a LANE_W lane on its axis the same way; per tower off the kit, no
  part but the jambs (which stand in its lobby) in its ring's outline (the base and the foot ring) or its crescent
  (the lobby between the seam and its face) below the ring's top (a kit tower has no foot ring: its joint block
  and passage stand there, seoul_stadium_wall_joints.block_keys, so log takes a KIT_NOTE line instead); and
  lobby_checks on seoul_stadium.tower_lobbies(ctx, log) (log, default print, takes its PROVISIONAL line).

Units: archive metres and degrees here; plan studs only through ctx and the joint records (which are plan studs).
"""
from __future__ import annotations

import math
import os
import sys
from typing import Any, NamedTuple, Optional, Sequence

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import seoul_rows as rows  # noqa: E402
import seoul_stadium as facade  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402

Point = geom.Point
HalfPlane = tuple[float, float, float]
Region = list[HalfPlane]
Check = tuple[bool, str]

FULL_TURN = 360.0
HALF_FACET = math.radians(dims.BAY_DEG / 2)
HALF_ANGLE_TOL = 1e-4     # degrees: s4's half-angle and this one agree within this
ANGLE_EPS = 1e-9          # degrees: an end on a bay line stays on it
AREA_EPS = 1e-6           # square metres: a smaller overlap is a shared edge
MAX_LISTED = 5

# the section's names this module reads
SOURCE_ID = "source_id"                                   # seoul_rows.reader's meta field
PLAN_DOOR_H = "DOOR_H"                                    # Plan.DOOR_H, the house's door height (studs)
KIT_NOTE = ("NOTE seoul_stadium_joints: %s (at %s) is a kit tower (brief 60): its joint block and passage stand "
            "where the foot ring stood, so the ring outline check is skipped")


class Concourse(NamedTuple):
    """Where a facet's concourse slab stops (concourse_span)."""
    r1: float                   # the band's outer vertex radius (metres): dims.FIN_R0 in a joint's arc, else SLAB_R
    keep: list[list[Point]]     # seam_keep's pieces beyond the seam, archive points ([] outside an arc)
    in_arc: bool                # the facet meets a joint's arc


class Screen(NamedTuple):
    """An end screen: its joint, number (from 1), facets k0..k1 (inclusive) and floor (metres)."""
    key: str
    number: int
    k0: int
    k1: int
    z0: float


# --- the wedge ------------------------------------------------------------------------------------------------------
def _exit_sides(deg: float, half: float) -> Region:
    lo, hi = math.radians(deg - dims.JOINT_EXIT_OFFSET), math.radians(deg + dims.JOINT_EXIT_OFFSET)
    a = math.radians(deg)
    return [(math.sin(hi), -math.cos(hi), half), (-math.sin(lo), math.cos(lo), half), (math.cos(a), math.sin(a), 0.0)]


def region(deg: float) -> Region:
    return _exit_sides(deg, dims.EXIT_CLEAR / 2 + dims.OPENING_FRAME)


def clear_region(deg: float) -> Region:
    return _exit_sides(deg, dims.EXIT_CLEAR / 2)


def outside_region(deg: float) -> Region:
    lo, hi = math.radians(deg - dims.JOINT_HALF_DEG), math.radians(deg + dims.JOINT_HALF_DEG)
    a = math.radians(deg)
    return [(math.sin(hi), -math.cos(hi), 0.0), (-math.sin(lo), math.cos(lo), 0.0), (math.cos(a), math.sin(a), 0.0)]


def exits_of(deg: float) -> list[tuple[str, float, str]]:
    return [e for e in dims.EXITS if abs(facade.wrap(e[1] - deg)) <= dims.JOINT_EXIT_OFFSET + ANGLE_EPS]


def host(exit_deg: float) -> Optional[str]:
    for key, deg, _ in dims.GALLERIES:
        if abs(facade.wrap(exit_deg - deg)) <= dims.JOINT_EXIT_OFFSET + ANGLE_EPS:
            return key
    return None


def clip(poly: Sequence[Point], half_planes: Region) -> list[Point]:
    """A polygon clipped to the half-planes (Sutherland-Hodgman)."""
    out = list(poly)
    for a, b, c in half_planes:
        cur, out = out, []
        for i, p in enumerate(cur):
            q = cur[(i + 1) % len(cur)]
            fp, fq = a * p[0] + b * p[1] + c, a * q[0] + b * q[1] + c
            if fp >= 0:
                out.append(p)
            if (fp >= 0) != (fq >= 0):
                f = fp / (fp - fq)
                out.append((p[0] + f * (q[0] - p[0]), p[1] + f * (q[1] - p[1])))
        if len(out) == 0:
            break
    return out


def _area(poly: Sequence[Point]) -> float:
    return geom.polygon_area(poly) if len(poly) >= geom.MIN_POLYGON_SIDES else 0.0


def _polar(r: float, deg: float) -> Point:
    a = math.radians(deg)
    return (r * math.cos(a), r * math.sin(a))


def _bay(k: int) -> float:
    return dims.RING_PHASE + k * dims.BAY_DEG


def _band(k: int, r0: float, r1: float) -> list[Point]:
    """Facet k's band between the n-gons of vertex radii r0 and r1, CCW."""
    return [_polar(r0, _bay(k)), _polar(r0, _bay(k + 1)), _polar(r1, _bay(k + 1)), _polar(r1, _bay(k))]


# --- the seam: the concourse slab inside a joint's arc stops at the glazing's outer face -----------------------------
def seam_cut(k: int) -> list[Point]:
    band = _band(k, dims.FIN_R0, dims.SLAB_R)
    for _, deg, _ in dims.GALLERIES:
        cut = clip(band, outside_region(deg))
        if _area(cut) > AREA_EPS:
            return cut
    return []


def seam_keep(k: int) -> Optional[list[list[Point]]]:
    band = _band(k, dims.FIN_R0, dims.SLAB_R)
    for _, deg, _ in dims.GALLERIES:
        wedge = outside_region(deg)
        if _area(clip(band, wedge)) <= AREA_EPS:
            continue
        pieces = [clip(band, [(-a, -b, -c)]) for a, b, c in wedge[:2]]
        return [p for p in pieces if _area(p) > AREA_EPS]
    return None


def concourse_span(k: int) -> Concourse:
    keep = seam_keep(k)
    if keep is None:
        return Concourse(dims.SLAB_R, [], False)
    return Concourse(dims.FIN_R0, keep, True)


def concourse_regions(k: int) -> list[list[Point]]:
    span = concourse_span(k)
    return [_band(k, dims.CONCOURSE_R0, span.r1)] + span.keep


def _distinct(poly: Sequence[Point]) -> list[Point]:
    """The polygon without a vertex repeating the one before it (as clipping leaves them)."""
    return [p for i, p in enumerate(poly) if math.dist(p, poly[i - 1]) > geom.LENGTH_EPS]


def lobby_cuts(ctx: Any, outlines: Sequence[Sequence[Point]]) -> list[list[Point]]:
    """The concourse slab's pieces under the lobby outlines (module docstring), plan studs."""
    tris = [(t, geom.bbox(t)) for poly in outlines for t in geom.triangulate(poly)]
    if len(tris) == 0:
        return []
    out: list[list[Point]] = []
    for k in range(dims.RING_FACETS):
        for region in concourse_regions(k):
            plan = [ctx.xy(*p) for p in region]
            box = geom.bbox(plan)
            for t, t_box in tris:
                if not geom.bbox_meet(box, t_box):
                    continue
                piece = _distinct(geom.clip_convex(t, plan))
                if _area(piece) > sc.SLIVER_AREA:
                    out.append(piece)
    return out


# --- the arch towers' spring points and the end screens -----------------------------------------------------------------
def arch_springs(ctx: Any) -> dict[str, float]:
    out = {}
    for j in facade.joints_at(ctx):
        spring = j.record[facade.J_ARCH]
        if spring is not None:
            out[j.key] = facade.archive_angle(ctx, spring)
    return out


def screen_over(key: str, number: int, deg: float, top: float) -> Screen:
    """Joint `key`'s end screen (number from 1) on bearing deg: its end rays grown out to the bay lines, its floor the
    ring top `top` (metres)."""
    lo, hi = deg - dims.JOINT_HALF_DEG, deg + dims.JOINT_HALF_DEG
    k0 = math.floor((lo - dims.RING_PHASE) / dims.BAY_DEG + ANGLE_EPS)
    k1 = math.ceil((hi - dims.RING_PHASE) / dims.BAY_DEG - ANGLE_EPS) - 1
    return Screen(key, number, k0, k1, top)


def screens(ctx: Any) -> list[Screen]:
    return [screen_over(key, n, deg, record[facade.J_RING][facade.R_TOP] / ctx.studs(1.0))
            for n, (key, deg, _, record) in enumerate(facade.joints_at(ctx), start=1)]


# --- checks ---------------------------------------------------------------------------------------------------------
class Solid(NamedTuple):
    index: int
    hull: list[Point]   # plan studs
    z0: float
    z1: float
    source: str


def solids(read: Any, d: dict[str, list[Any]]) -> list[Solid]:
    import seoul_stadium_drum_checks as dc  # its hull; loaded here, as it imports the drum, which imports this module

    meta = rows.FIELDS[rows.KEY_PARTS].index("meta")
    out = []
    for i, row in enumerate(d[rows.KEY_PARTS], start=1):
        pts = rows.corners(row)
        source = read.meta(row[meta])[SOURCE_ID] if row[meta] > 0 else ""
        out.append(Solid(i, dc.hull([(p[0], p[1]) for p in pts]), min(p[2] for p in pts), max(p[2] for p in pts),
                         source))
    return out


def hits(solids: Sequence[Solid], polys: Sequence[Sequence[Point]], z0: float, z1: float) -> list[Solid]:
    """The solids whose footprint overlaps any polygon (convex or not) by more than a sliver, between z0 and z1."""
    boxes = [geom.bbox(q) for q in polys]
    out = []
    for s in solids:
        if s.z1 <= z0 or s.z0 >= z1:
            continue
        x0, y0, x1, y1 = geom.bbox(s.hull)
        for q, b in zip(polys, boxes):
            if x1 <= b[0] or x0 >= b[2] or y1 <= b[1] or y0 >= b[3]:
                continue
            if _area(geom.clip_convex(q, s.hull)) > sc.SLIVER_AREA:
                out.append(s)
                break
    return out


def _listed(found: Sequence[Solid]) -> str:
    return "%d%s" % (len(found), "" if len(found) == 0 else ": " + ", ".join(
        "row %d (%s)" % (s.index, s.source) for s in found[:MAX_LISTED]))


def _face_reach(ctx: Any, face: Sequence[Sequence[float]], deg: float) -> Optional[float]:
    """How far the ray at archive angle deg runs to the tower's face (metres), or None when it misses it."""
    d = _polar(1.0, deg)
    pts = [facade.to_archive(ctx, p) for p in face]
    best: Optional[float] = None
    for p, q in zip(pts, pts[1:]):
        e = (q[0] - p[0], q[1] - p[1])
        det = d[0] * -e[1] + d[1] * e[0]
        if abs(det) < AREA_EPS:
            continue
        t = (p[0] * -e[1] + p[1] * e[0]) / det
        u = (d[0] * p[1] - d[1] * p[0]) / det
        if t > 0 and -AREA_EPS <= u <= 1 + AREA_EPS and (best is None or t < best):
            best = t
    return best


class Walk(NamedTuple):
    """The z band a walk checks (studs: above the threshold and inlays, below Plan.DOOR_H) and its lanes' start."""
    z0: float
    z1: float
    lane_w: float      # metres
    r_in: float        # metres: the lanes start inside the inner wall's cut


def _walk(ctx: Any) -> Walk:
    import seoul_plan  # Plan.DOOR_H through the core's Plan scalars
    import seoul_stadium_entrances as ent  # the threshold; loaded here (it imports this module)
    import seoul_stadium_floor as floor  # the lane width and the inlays
    import seoul_stadium_innerwall as iw  # the inner wall; loaded here (it imports the entrances)

    inlay = ctx.z(dims.SLAB_TOP) + max(floor.BAND_LAYER, floor.LINE_LAYER) * floor.STEP
    z0 = max(inlay, ctx.z(dims.SLAB_TOP + ent.THRESHOLD_PROUD)) + sc.COPLANAR_TOL
    return Walk(z0, seoul_plan.CP["P"][PLAN_DOOR_H], floor.LANE_W, iw.wall_radius() - iw.CUT_REACH)


def _arc_pieces(ctx: Any, deg: float) -> list[list[Point]]:
    """The joint's clear between the inner wall's outer line and the seam, per facet, plan studs."""
    import seoul_stadium_innerwall as iw  # the inner wall's line; loaded here (it imports the entrances)

    apothem = iw.wall_radius() * math.cos(HALF_FACET) + iw.WALL_D / 2 + iw.SILL_PROUD
    reach = math.ceil(dims.JOINT_HALF_DEG / dims.BAY_DEG) + 1
    k_mid = math.floor((deg - dims.RING_PHASE) / dims.BAY_DEG)
    out = []
    for k in range(k_mid - reach, k_mid + reach + 1):
        piece = clip(_band(k, apothem / math.cos(HALF_FACET), dims.FIN_R0), clear_region(deg))
        if _area(piece) > AREA_EPS:
            out.append([ctx.xy(*p) for p in piece])
    return out


def _lane(ctx: Any, solids: Sequence[Solid], walk: Walk, joint: dict[str, Any], label: str,
          deg: float) -> Check:
    reach = _face_reach(ctx, joint[facade.J_FACE], deg)
    if reach is None:
        return (False, "%s: the lane on archive %.2f deg misses the tower's face" % (label, deg))
    rect = facade.radial_rect(ctx, deg, walk.r_in, reach, walk.lane_w)
    found = hits(solids, [rect], walk.z0, walk.z1)
    return (len(found) == 0, "%s: a lane %.1f studs wide on archive %.2f deg from inside the inner wall (r %.2f m) "
            "into the lobby to the tower's face (r %.2f m), clear to %.1f studs (in it: %s)" % (
                label, ctx.studs(walk.lane_w), deg, walk.r_in, reach, walk.z1, _listed(found)))


def _check_record(key: str, deg: float, name: str, joint: dict[str, Any]) -> Check:
    missing = [f for f in facade.JOINT_FIELDS if f not in joint]
    if len(missing) > 0:
        return (False, "joint %s (%s): the record lacks %s" % (key, name, missing))
    opening = joint[facade.J_OPENING]
    theirs = opening[facade.O_HALF]
    gaps = ", ".join("%.1f" % g for g in joint[facade.J_GAPS])
    return (abs(theirs - dims.JOINT_HALF_DEG) <= HALF_ANGLE_TOL,
            "joint %s (%s) on archive %g deg: half-angle %.4f deg from its exits, %.4f deg in the tower's record; "
            "opening %.2f studs at the seam; face-to-plinth gaps %s studs" % (
                key, name, deg, dims.JOINT_HALF_DEG, theirs, opening[facade.O_WIDTH], gaps))


def _check_tower(solids: Sequence[Solid], j: facade.Joint, jambs: str) -> Check:
    """No part but the jambs in the tower's ring outline (its base and foot ring) or its crescent below the ring's
    top."""
    fixed = [s for s in solids if not s.source.startswith(jambs)]
    top = j.record[facade.J_RING][facade.R_TOP] - sc.COPLANAR_TOL
    in_ring = hits(fixed, [j.record[facade.J_RING][facade.R_OUTLINE]], -math.inf, top)
    in_crescent = hits(fixed, [j.record[facade.J_CRESCENT]], -math.inf, top)
    return (len(in_ring) == 0 and len(in_crescent) == 0, "%s (at %s): no stadium part but the jambs below its ring's "
            "top (%.1f studs) in its ring outline (%s) or its crescent, the lobby between the seam and its face (%s)"
            % (j.name, j.key, top, _listed(in_ring), _listed(in_crescent)))


def _block_keys(ctx: Any) -> set[str]:
    """The towers' keys whose joint block stands (seoul_stadium_wall_joints.block_keys)."""
    import seoul_stadium_wall_joints as wall_joints  # loaded here: it imports seoul_stadium, which loads this one

    return wall_joints.block_keys(ctx)


def _record_key(record: dict[str, Any]) -> Optional[str]:
    """A joint record's tower key (s4's J_KEY), None on a stand-in record without one."""
    import seoul_towers_joint as tower_joint  # its names; loaded here, as the towers' modules read this one

    return record.get(tower_joint.J_KEY)


def _free_standing() -> tuple[str, str]:
    """The archive id prefixes of what stands free in a joint: the portal jambs (first) and the perimeter columns."""
    import seoul_stadium_drum as drum  # the archive's roles; loaded here, as the drum imports this module
    import seoul_stadium_entrances as ent

    return tuple("%s.%s." % (drum.GROUP, role) for role in (ent.JAMB_ROLE, drum.ROLE_COLUMN))


def _lobby_checks(ctx: Any, solids: Sequence[Solid], lobbies: Optional[dict[str, Any]]) -> list[Check]:
    if lobbies is None:
        return []
    c = ctx.xy(0.0, 0.0)
    edge = geom.regular_polygon(c[0], c[1], ctx.studs(dims.SLAB_R), dims.RING_FACETS, ctx.yaw(dims.RING_PHASE))
    out: list[Check] = []
    for j in facade.joints_at(ctx):
        lobby = lobbies.get(j.name)
        if lobby is None:
            out.append((False, "%s (at %s): no lobby outline from s4's design_lobby (%s)" % (
                j.name, j.key, ", ".join(sorted(lobbies)))))
            continue
        z0, z1 = lobby.z0 + sc.COPLANAR_TOL, lobby.z1 - sc.COPLANAR_TOL
        found = hits(solids, [lobby.outline], z0, z1)
        overlap = sum(_area(geom.clip_convex(lobby.outline, s.hull)) for s in found)
        inside = _area(geom.clip_convex(lobby.outline, edge))
        out.append((len(found) == 0, "%s (at %s): no stadium part at its lobby floor's z (%.2f to %.2f studs) "
                    "overlaps the lobby's outline (s4's design_lobby) by more than %g sq studs: overlap %.4f sq studs, "
                    "rows over it %s; the outline covers %.3f sq studs inside the slab's edge" % (
                        j.name, j.key, lobby.z0, lobby.z1, sc.SLIVER_AREA, overlap, _listed(found), inside)))
    return out


def lobby_checks(ctx: Any, read: Any, d: dict[str, list[Any]], lobbies: Optional[dict[str, Any]]) -> list[Check]:
    return _lobby_checks(ctx, solids(read, d), lobbies)


def checks(ctx: Any, read: Any, d: dict[str, list[Any]], log: Optional[facade.Log] = print) -> list[Check]:
    parts = solids(read, d)
    walk = _walk(ctx)
    free = _free_standing()
    fixed = [s for s in parts if not s.source.startswith(free)]
    blocked = _block_keys(ctx)
    out: list[Check] = []
    for j in facade.joints_at(ctx):
        out.append(_check_record(j.key, j.deg, j.name, j.record))
        if any(f not in j.record for f in facade.JOINT_FIELDS):
            continue
        found = hits(fixed, _arc_pieces(ctx, j.deg), walk.z0, walk.z1)
        out.append((len(found) == 0, "%s: its arc clear from the concourse to the seam up to %.1f studs, but for the "
                    "free-standing jambs and columns (in it: %s)" % (j.key, walk.z1, _listed(found))))
        out.append(_lane(ctx, parts, walk, j.record, "%s's middle" % j.key, j.deg))
        out += [_lane(ctx, parts, walk, j.record, "%s (in %s)" % (e[0], j.key), e[1]) for e in exits_of(j.deg)]
        if _record_key(j.record) in blocked:
            if log is not None:
                log(KIT_NOTE % (j.name, j.key))
        else:
            out.append(_check_tower(parts, j, free[0]))
    return out + _lobby_checks(ctx, parts, facade.tower_lobbies(ctx, log))
