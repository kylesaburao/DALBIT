#!/usr/bin/env python3
"""How a tower's stone collar meets the stadium drum (brief 60, "Corrections and later answers": the collar meets the
drum; b3's design): the joint block, the collar's opening over the drum span and the passage's stone jambs, for any
of the three towers given as a Joint (its collar outline, shaft outline, centre and joint bearing). Geometry is pure
(plan studs through ctx); build() writes the stone through a seoul_towerkit_sink.Sink; checks() holds the block
against the stadium's parts.

The joint, in plan studs about the drum's centre (ctx.root):
- The end rays: from the drum's centre at the joint's bearing plus and minus seoul_stadium_dims.JOINT_HALF_DEG (the
  rays that bound the drum's joint opening and s4's crescent).
- The joint line: seoul_stadium_wall_dims.joint_line, COPLANAR_SET past every pier's shoe; the collar is placed on it.
- The joint block (stone, the collar's finish seoul_towerkit_values.STONE): closes the crescent between the drum and
  the tower from end ray to end ray, from the joint line out to the shaft's face, from the neck's top (the drum
  opening's head, seoul_stadium_dims.JOINT_HEAD, plus the opening's frame, OPENING_FRAME: the neck roof's top) to
  the drum's top (DRUM_TOP, flush with the ring beam's top). It is the passage's lintel. Its two end faces (the
  cheeks) lie on the end rays; outside the collar each runs from the joint line to the collar's corner.
- The collar's drum face: where each end ray first crosses the collar's outline coming from the drum (the outline
  may be non-convex, wrapping fins or pilasters elsewhere); both rays must cross it on one edge.
- The collar's opening: one world rectangle (seoul_towerkit_spec.Cut) on that face from the street to DRUM_TOP,
  corner to corner (where the end rays cross the face), so the collar's X lattice stops at the corners. The tower
  module passes it to the collar's openings.
- The jambs: per end ray, the stone between the ray and the line square to the face through the ray's crossing with
  the shaft's face (a triangle: the collar's corner on the ray, that line's foot on the face, the shaft point), from
  the street to DRUM_TOP, flush with the collar's face, so the passage under the block (z 0 to JOINT_HEAD) has plain
  stone jambs along the rays, widening from the corners to the shaft.

API (plan studs; z above the street; polygons counter-clockwise)
    Joint(collar, shaft, centre, bearing): a tower at its joint. bearing is the joint's axis in plan degrees about
        ctx.root (its gallery's, seoul_towers_joint.joint's bearing), not the tower's slid placement bearing. The
        shaft's outline must be convex at the street (every function below raises ValueError naming it when not);
        the collar's may be any simple polygon (a wrapped collar).
    oriented(joint) -> Joint: its outlines counter-clockwise, ValueError when the shaft's is not convex.
    collar_hit(collar, origin, deg) -> (distance, edge): where the ray from origin at plan deg first crosses a simple
        polygon's boundary, and that edge's index (ValueError when it misses).
    end_rays(joint) -> (lo, hi): the end rays' plan degrees.
    block_z(ctx) -> (z0, z1): the block's soffit (the neck's top) and top (DRUM_TOP); joint_head(ctx) -> the passage's
        head (JOINT_HEAD).
    block_pieces(ctx, joint) -> [poly]: the block's footprint as convex pieces, split on every ray through a vertex of
        the joint line or the shaft inside the span. ValueError when a ray finds the shaft at or inside the joint line.
    cheeks(ctx, joint) -> [Cheek(deg, inner, outer)]: per end ray (lo, hi), the cheek's ends: on the joint line and at
        the collar's corner.
    opening(ctx, joint) -> seoul_towerkit_spec.Cut: the collar's opening, corner to corner (above). ValueError when
        the two end rays cross the collar's face on different edges.
    jambs(ctx, joint) -> [Jamb(deg, poly)]: the jambs' footprints (above), none where a ray is square to the face.
    build(sink, ctx, joint) -> [Parts index]: the block (z block_z) and the jambs (z 0 to DRUM_TOP), PIECE_COLLAR,
        STONE, structural; parts named NAME_BLOCK and NAME_JAMB.
    checks(ctx, joint, solids, label) -> [(passed, message)]: solids are seoul_stadium_joints.Solid rows (the Stadium
        section's parts, seoul_stadium_joints.solids): the block and jambs clip none of them, and every one whose
        height overlaps theirs stands at least COPLANAR_SET off them (within JOINT_TOL), so no face of theirs meets or
        z-fights a stadium face (INFO the nearest rows).
    stadium_checks(ctx, joint, tables, label) -> checks() on a built Stadium section table.

The suite: python3 studio/context/tests/seoul_stadium_joint_block_test.py
"""
from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Any, NamedTuple, Sequence

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402
import seoul_stadium_wall_dims as WD  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
from seoul_towers_layout import area, ccw, plate  # noqa: E402

Point = tuple[float, float]
Check = tuple[bool, str]

SET = WD.COPLANAR_SET                     # Kit.Detail.COPLANAR_SET
JOINT_TOL = sc.kit_detail("JOINT_TOL")    # Kit.Detail.JOINT_TOL
HALF_DEG = dims.JOINT_HALF_DEG            # the end rays' half-angle about the joint's bearing
STREET = 0.0                              # the street: the collar's foot and the passage's floor
FLAGS = SR.FLAG_STRUCTURAL
PARALLEL = 1e-12                          # a ray and an edge whose cross product is under this are parallel
ROLE = "joint_block"                      # the Meta role and component of the block and jambs
NAME_BLOCK, NAME_JAMB = "JointBlock", "JointJamb"
MAX_LISTED = 5
PREFIX = "joint block: "


class Joint(NamedTuple):
    """A tower at its joint (module docstring)."""
    collar: Sequence[Point]
    shaft: Sequence[Point]
    centre: Point
    bearing: float


class Cheek(NamedTuple):
    """A cheek on end ray `deg`: inner on the joint line, outer the collar's corner."""
    deg: float
    inner: Point
    outer: Point


class Jamb(NamedTuple):
    """A jamb on end ray `deg`: its footprint (collar corner, opening side on the face, shaft point)."""
    deg: float
    poly: list[Point]


class _PieceRows:
    """seoul_towers_layout.plate's writer: its boxes and wedges go through the sink as PIECE_COLLAR."""

    def __init__(self, sink: SK.Sink) -> None:
        self.sink = sink

    def box(self, *args: Any, **kw: Any) -> int:
        return self.sink.box(V.PIECE_COLLAR, *args, **kw)

    def wedge(self, *args: Any, **kw: Any) -> int:
        return self.sink.wedge(V.PIECE_COLLAR, *args, **kw)


# ---------------------------------------------------------------------------------------------------- rays
def _root(ctx: Any) -> Point:
    return (ctx.root.x, ctx.root.y)


def _at(root: Point, deg: float, r: float) -> Point:
    a = math.radians(deg)
    return (root[0] + r * math.cos(a), root[1] + r * math.sin(a))


def _hit(poly: Sequence[Point], root: Point, deg: float, side: int, what: str) -> float:
    """The distance along the ray from root at deg to where it enters (side 0) or leaves (side 1) a convex polygon."""
    hits = DL.ray_hits(list(poly), root, deg)
    if hits is None:
        raise ValueError("seoul_stadium_joint_block: the ray at %.4f degrees misses the %s" % (deg, what))
    return hits[side]


def oriented(joint: Joint) -> Joint:
    return joint._replace(collar=ccw(list(joint.collar)), shaft=geom.convex_ccw(joint.shaft, "shaft"))


def collar_hit(collar: Sequence[Point], origin: Point, deg: float) -> tuple[float, int]:
    """The module docstring's collar_hit."""
    a = math.radians(deg)
    d = (math.cos(a), math.sin(a))
    best: tuple[float, int] | None = None
    n = len(collar)
    for k in range(n):
        p, q = collar[k], collar[(k + 1) % n]
        e = (q[0] - p[0], q[1] - p[1])
        den = d[0] * e[1] - d[1] * e[0]
        if abs(den) < PARALLEL:
            continue
        w = (p[0] - origin[0], p[1] - origin[1])
        t = (w[0] * e[1] - w[1] * e[0]) / den
        u = (w[0] * d[1] - w[1] * d[0]) / den
        if t >= 0.0 and 0.0 <= u <= 1.0 and (best is None or t < best[0]):
            best = (t, k)
    if best is None:
        raise ValueError("seoul_stadium_joint_block: the ray at %.4f degrees misses the collar" % deg)
    return best


def end_rays(joint: Joint) -> tuple[float, float]:
    return joint.bearing - HALF_DEG, joint.bearing + HALF_DEG


def joint_head(ctx: Any) -> float:
    return ctx.z(dims.JOINT_HEAD)


def block_z(ctx: Any) -> tuple[float, float]:
    return joint_head(ctx) + ctx.studs(dims.OPENING_FRAME), ctx.z(dims.DRUM_TOP)


def _breaks(ctx: Any, joint: Joint, polys: Sequence[Sequence[Point]]) -> list[float]:
    """The end rays and every ray through a vertex of polys strictly inside the span, in increasing plan degrees."""
    lo, hi = end_rays(joint)
    inside = {joint.bearing + DL.wrap(DL.angle_of(ctx, v) - joint.bearing) for poly in polys for v in poly}
    return [lo] + sorted(a for a in inside if lo < a < hi) + [hi]


def block_pieces(ctx: Any, joint: Joint) -> list[list[Point]]:
    """The module docstring's block_pieces."""
    joint = oriented(joint)
    root = _root(ctx)
    line = WD.joint_line(ctx)
    out = []
    rays = _breaks(ctx, joint, (line, joint.shaft))
    for a0, a1 in zip(rays, rays[1:]):
        ends = []
        for a in (a0, a1):
            r_in, r_out = _hit(line, root, a, 1, "joint line"), _hit(joint.shaft, root, a, 0, "shaft")
            if r_out <= r_in:
                raise ValueError("seoul_stadium_joint_block: at %.4f degrees the shaft (%.4f) stands at or inside the "
                                 "joint line (%.4f)" % (a, r_out, r_in))
            ends.append((_at(root, a, r_in), _at(root, a, r_out)))
        out.append(ccw([ends[0][0], ends[1][0], ends[1][1], ends[0][1]]))
    return out


def cheeks(ctx: Any, joint: Joint) -> list[Cheek]:
    joint = oriented(joint)
    root = _root(ctx)
    line = WD.joint_line(ctx)
    return [Cheek(a, _at(root, a, _hit(line, root, a, 1, "joint line")),
                  _at(root, a, collar_hit(joint.collar, root, a)[0])) for a in end_rays(joint)]


# ---------------------------------------------------------------------------------------------------- the opening
def _along(p: Point, a: Point, b: Point) -> float:
    """p's place along the line a -> b, 0 at a and 1 at b."""
    ex, ey = b[0] - a[0], b[1] - a[1]
    return ((p[0] - a[0]) * ex + (p[1] - a[1]) * ey) / (ex * ex + ey * ey)


def _foot(p: Point, a: Point, b: Point) -> Point:
    """p dropped square onto the line a -> b."""
    t = _along(p, a, b)
    return (a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1]))


def _sides(ctx: Any, joint: Joint) -> list[tuple[float, Point, Point, Point]]:
    """Per end ray (lo, hi): (deg, the collar's corner, the opening's side on the face, the shaft's point)."""
    joint = oriented(joint)
    root = _root(ctx)
    hits = [(a, collar_hit(joint.collar, root, a)) for a in end_rays(joint)]
    corners = [(a, _at(root, a, t)) for a, (t, _) in hits]
    edges = {k for _, (_, k) in hits}
    if len(edges) != 1:
        raise ValueError("seoul_stadium_joint_block: the end rays cross the collar's face on edges %s, not one edge"
                         % sorted(edges))
    k = edges.pop()
    ea, eb = joint.collar[k], joint.collar[(k + 1) % len(joint.collar)]
    out = []
    for a, corner in corners:
        s = _at(root, a, _hit(joint.shaft, root, a, 0, "shaft"))
        out.append((a, corner, _foot(s, ea, eb), s))
    return out


def opening(ctx: Any, joint: Joint) -> SP.Cut:
    sides = _sides(ctx, joint)
    return SP.Cut(sides[0][1], sides[1][1], STREET, block_z(ctx)[1])


def jambs(ctx: Any, joint: Joint) -> list[Jamb]:
    out = []
    for a, corner, side, s in _sides(ctx, joint):
        poly = [corner, side, s]
        if abs(area(poly)) > sc.SLIVER_AREA:
            out.append(Jamb(a, ccw(poly)))
    return out


# ---------------------------------------------------------------------------------------------------- build
def _yaw_long(poly: Sequence[Point]) -> float:
    n = len(poly)
    a, b = max(((poly[k], poly[(k + 1) % n]) for k in range(n)), key=lambda e: math.dist(e[0], e[1]))
    return math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))


def build(sink: SK.Sink, ctx: Any, joint: Joint) -> list[int]:
    """The block and the jambs (module docstring)."""
    meta = sink.meta(ROLE, ROLE)
    writer = _PieceRows(sink)
    z0, z1 = block_z(ctx)
    out: list[int] = []
    for poly, bottom, name in ([(p, z0, NAME_BLOCK) for p in block_pieces(ctx, joint)]
                               + [(j.poly, STREET, NAME_JAMB) for j in jambs(ctx, joint)]):
        for part in plate(writer, poly, bottom, z1, _yaw_long(poly), finish=V.STONE, meta=meta, flags=FLAGS):
            sink.name(part, name)
            out.append(part)
    return out


# ---------------------------------------------------------------------------------------------------- checks
def _listed(items: Sequence[str]) -> str:
    more = " and %d more" % (len(items) - MAX_LISTED) if len(items) > MAX_LISTED else ""
    return ", ".join(items[:MAX_LISTED]) + more


def checks(ctx: Any, joint: Joint, solids: Sequence[Any], label: str) -> list[Check]:
    """The module docstring's checks."""
    import seoul_stadium_joints as SJ   # lazily: the stadium's modules load the towers' modules

    z0, z1 = block_z(ctx)
    pieces = [(p, z0, z1) for p in block_pieces(ctx, joint)] + [(j.poly, STREET, z1) for j in jambs(ctx, joint)]
    clipped = sorted({s.source or str(s.index) for p, a, b in pieces for s in SJ.hits(solids, [p], a, b)})
    near: list[tuple[float, str]] = []
    for s in solids:
        gaps = [DL.clearance(p, list(s.hull)) for p, a, b in pieces
                if min(b, s.z1) - max(a, s.z0) > sc.COPLANAR_TOL]
        if len(gaps) > 0:
            near.append((min(gaps), s.source or str(s.index)))
    near.sort()
    tight = ["%s %.4f" % (src, gap) for gap, src in near if gap < SET - JOINT_TOL]
    least = ", ".join("%s %.3f" % (src, gap) for gap, src in near[:MAX_LISTED]) or "none"
    return [(len(clipped) == 0, PREFIX + "%s's block and jambs clip no stadium part%s"
             % (label, "" if len(clipped) == 0 else " (they clip " + _listed(clipped) + ")")),
            (len(tight) == 0, PREFIX + "%s's block and jambs stand at least COPLANAR_SET %g (within JOINT_TOL %g) off "
             "every stadium part over their height%s; INFO the nearest: %s"
             % (label, SET, JOINT_TOL, "" if len(tight) == 0 else " (nearer: " + _listed(tight) + ")", least))]


def stadium_checks(ctx: Any, joint: Joint, tables: dict[str, Any], label: str) -> list[Check]:
    import seoul_stadium_joints as SJ   # lazily, as checks()

    read = SR.reader(tables)
    return checks(ctx, joint, SJ.solids(read, read.decoded()), label)
