#!/usr/bin/env python3
"""The white show band round a tower's collar where it meets the drum (brief 56 item 59's RING_BAND on brief 60's
collar; b3's design, README 33.4 "the band stays unbroken"): its strips, the helpers it shares with the drum's band
(the grade piers' front strips, the returns onto them, the strips' sample split and order) and the show line models
the strips go into. Geometry is pure (plan studs through ctx); build() writes the strips.

The band, for a tower given as a seoul_stadium_joint_block.Joint (its shaft convex, its collar any simple polygon:
seoul_stadium_joint_block.oriented):
- its height: the drum's band's (seoul_stadium_wall_strips.band_z: seoul_stadium_wall_lines.BAND_H under the
  concourse roof's top), so the two read as one line;
- the face: LINE_T proud of the collar's outer face, the long way round the tower from end ray to end ray: every
  edge's strip of the collar's offset ring, the drum side's cut where it comes within LINE_T of the end rays (so it
  stops on the cheek strips' outer faces);
- the cheeks: at each end it turns along the joint block's cheek, LINE_T proud of the end ray (the side away from the
  joint), from the collar's corner toward the drum to the plane of the nearest grade pier's front band strip's outer
  face (band_fronts; the drum's band wraps that pier) of those whose plane the cheek meets on its way in (between the
  collar's corner and the drum's centre, along both its long edges: a pier across the joint is never one). Where no
  such pier stands (the arch's side of an arch tower's joint: the arch beam springs from the joint's edge, so no
  grade pier stands there), it stops flush on the arch beam's outer face (arch_face), as the drum's band stops flush
  against the arch beam. Where it stands over the neck's roof (within COPLANAR_SET of its footprint, the roof
  between the passage's head and the block's soffit reaching the band's height) its underside stands COPLANAR_SET
  over the roof's top;
- the returns: on a pier's front plane, LINE_T deep, from the cheek's landing to the front strip's end
  (return_strip), so the collar's band joins the drum's unbroken; a cheek on the arch beam has none (the arch's own
  show line carries the light on).
Samples (one strip each, seoul_stadium_wall_lines' naming contract): every piece split evenly in strips at most a
drum bay (a bay at the drum's glazing radius) long, clockwise about the tower from the band's counter-clockwise end.
The run is RING_BAND number ring (the tower's joint's place, seoul_stadium_wall_lines.ring_number).

API (plan studs; polygons counter-clockwise)
    band_z(ctx) -> (z0, z1); sample_len(ctx) -> the longest strip.
    Front(u, t, face, half); band_fronts(ctx) -> [Front]: the drum's grade piers' front band strips (u the pier's
        bearing's unit direction, t square to it counter-clockwise, face the strip's outer face's distance along u,
        half its half-length along t); front_local(root, front, q) -> (along, out); front_of(root, polys, fronts) ->
        the Front an end's pieces join (the nearest along to their point nearest root, of those beyond it);
        front_box(root, front, a0, a1, r0, r1) -> the polygon from along a0 to a1 and out r0 to r1.
    arch_face(ctx, deg) -> Front: the arch beam's outer face on the drum facet the plan ray at deg crosses (the ring
        beam's outer apothem, seoul_stadium_wall_dims.ring_beam_r: the arch beam stands in the ring beam's depth), its
        half infinite: no front strip ends on it, so no return.
    return_strip(root, front, on) -> (poly, side, far) or None: the return from the front strip's end to the farthest
        landing `on` (alongs on the front's plane), None when every landing lies on the front strip.
    face_box(poly, nrm) -> (centre, tangent, length, depth); normal_of(poly) -> its outward normal along its face.
    split(faces, bay) -> [(centre, tangent, length, z0, z1)]: each (poly, z0, z1) face piece in equal strips at most
        bay long.
    clockwise(centre, root, items, where) -> items in show sample order about centre, from root's direction.
    Piece(poly, z0, z1, front): a band piece; front the Front a cheek lands on (a pier's or arch_face's), else
        None.
    pieces(ctx, joint, neck, fronts) -> [Piece]: the face and cheek pieces; neck the neck roof's footprint (None for
        none). returns(ctx, joint, neck, fronts) -> [Piece] the returns.
    samples(ctx, joint, neck, fronts) -> [(centre, tangent, length, z0, z1)]: every strip in sample order.
    Lines(rows, parent, ring): the show line models of ring `ring` under model `parent`; strip(role, name, c, z0, z1,
        sx, sy, yaw) one strip (a sample) of role's run.
    build(rows, ctx, joint, neck, parent, ring) -> int: the band's strips (RING_BAND) into Lines(rows, parent, ring),
        their count.
    NAME_STRIP: the strips' part name.

The suite: python3 studio/context/tests/seoul_stadium_joint_band_test.py
"""
from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Any, Callable, NamedTuple, Optional, Sequence, TypeVar

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_joint_block as JB  # noqa: E402
import seoul_stadium_wall_dims as WD  # noqa: E402
import seoul_stadium_wall_lines as WL  # noqa: E402
import seoul_stadium_wall_strips as WS  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
from seoul_towers_layout import EPS, area, ccw, clip, hull, vdot, vlen, vsub, vunit  # noqa: E402

Point = tuple[float, float]
Sample = tuple[Point, Point, float, float, float]
T = TypeVar("T")

SET = WD.COPLANAR_SET
LINE_T = WL.LINE_T
NAME_STRIP = "BandStrip"


class Front(NamedTuple):
    """A grade drum pier's front band strip (module docstring's band_fronts)."""
    u: Point
    t: Point
    face: float
    half: float


class Piece(NamedTuple):
    poly: list[Point]
    z0: float
    z1: float
    front: Optional[Front]


# ---------------------------------------------------------------------------------------------------- values
def band_z(ctx: Any) -> tuple[float, float]:
    z0, z1 = WS.band_z(ctx)
    return ctx.z(z0), ctx.z(z1)


def sample_len(ctx: Any) -> float:
    """A drum bay at the drum's glazing radius: the longest strip."""
    return ctx.studs(dims.GLAZING_R) * math.radians(dims.BAY_DEG)


# ---------------------------------------------------------------------------------------------------- the drum's piers
def band_fronts(ctx: Any) -> list[Front]:
    import seoul_stadium_wall_grid as WG   # lazily: the table reads seoul_stadium, which loads the towers' modules

    face = WD.pier_r(ctx)[1] + LINE_T
    out = []
    for pier in WG.table(ctx):
        if pier.kind in WG.GRADE_KINDS:
            a = math.radians(DL.archive_dir(ctx, pier.bearing))
            out.append(Front((math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a)), face, WD.PIER_W / 2 + LINE_T))
    return out


def front_local(root: Point, front: Front, q: Point) -> tuple[float, float]:
    d = vsub(q, root)
    return vdot(front.t, d), vdot(front.u, d)


def front_of(root: Point, polys: Sequence[Sequence[Point]], fronts: Sequence[Front]) -> Front:
    q = min((p for poly in polys for p in poly), key=lambda p: vlen(vsub(p, root)))
    return min((f for f in fronts if front_local(root, f, q)[1] > 0), key=lambda f: abs(front_local(root, f, q)[0]))


def front_box(root: Point, front: Front, a0: float, a1: float, r0: float, r1: float) -> list[Point]:
    return ccw([(root[0] + front.t[0] * a + front.u[0] * r, root[1] + front.t[1] * a + front.u[1] * r)
                for a, r in ((a0, r0), (a1, r0), (a1, r1), (a0, r1))])


def arch_face(ctx: Any, deg: float) -> Front:
    """The module docstring's arch_face."""
    import seoul_stadium as stadium   # lazily, as band_fronts' table: it loads the towers' modules

    a = math.radians(deg)
    on_ray = (ctx.root.x + math.cos(a), ctx.root.y + math.sin(a))
    k = math.floor((stadium.archive_angle(ctx, on_ray) - dims.RING_PHASE) / dims.BAY_DEG)
    mid = math.radians(DL.archive_dir(ctx, dims.RING_PHASE + (k + 0.5) * dims.BAY_DEG))
    return Front((math.cos(mid), math.sin(mid)), (-math.sin(mid), math.cos(mid)), WD.ring_beam_r(ctx)[1], math.inf)


def return_strip(root: Point, front: Front, on: Sequence[float]) -> Optional[tuple[list[Point], float, float]]:
    if len(on) == 0 or (min(on) >= -front.half and max(on) <= front.half):
        return None
    side = 1.0 if sum(on) > 0 else -1.0
    far = max(on) if side > 0 else min(on)
    return front_box(root, front, side * front.half, far, front.face - LINE_T, front.face), side, far


# ---------------------------------------------------------------------------------------------------- strips
def face_box(poly: Sequence[Point], nrm: Point) -> tuple[Point, Point, float, float]:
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


def normal_of(poly: Sequence[Point]) -> Point:
    """The outward normal of a thin piece along its face: square to its longest edge, away from its centroid."""
    n = len(poly)
    a, b = max(((poly[k], poly[(k + 1) % n]) for k in range(n)), key=lambda e: vlen(vsub(e[1], e[0])))
    t = vunit(vsub(b, a))
    c = (sum(p[0] for p in poly) / n, sum(p[1] for p in poly) / n)
    return (t[1], -t[0]) if vdot((t[1], -t[0]), vsub(a, c)) >= 0 else (-t[1], t[0])


def split(faces: Sequence[tuple[Sequence[Point], float, float]], bay: float) -> list[Sample]:
    out = []
    for piece, z0, z1 in faces:
        c, t, length, _ = face_box(piece, normal_of(piece))
        n = max(1, math.ceil(length / bay - EPS))
        for k in range(n):
            u = (k + 0.5 - n / 2) * length / n
            out.append(((c[0] + t[0] * u, c[1] + t[1] * u), t, length / n, z0, z1))
    return out


def clockwise(centre: Point, root: Point, items: Sequence[T], where: Callable[[T], Point]) -> list[T]:
    """items in show sample order: clockwise about centre from the band's counter-clockwise end (the
    seoul_stadium_wall_lines contract), by the bearing of where(item) measured from the drum's direction."""
    ref = math.atan2(root[1] - centre[1], root[0] - centre[0])

    def turn(item: T) -> float:
        p = where(item)
        return (math.atan2(p[1] - centre[1], p[0] - centre[0]) - ref) % (2 * math.pi)

    return sorted(items, key=turn, reverse=True)


# ---------------------------------------------------------------------------------------------------- the band
def _away(joint: JB.Joint) -> list[tuple[float, Point]]:
    """Per end ray (lo, hi): its plan degrees and its unit normal pointing away from the joint's span."""
    lo, hi = JB.end_rays(joint)
    a, b = math.radians(lo), math.radians(hi)
    return [(lo, (math.sin(a), -math.cos(a))), (hi, (-math.sin(b), math.cos(b)))]


def _face_pieces(ctx: Any, joint: JB.Joint) -> list[list[Point]]:
    """The collar's offset ring LINE_T deep, per edge, less the drum side within LINE_T of the end rays."""
    root = (ctx.root.x, ctx.root.y)
    inner, outer = list(joint.collar), DL.offset(list(joint.collar), LINE_T)
    u = vunit(vsub(joint.centre, root))
    rays = _away(joint)
    near = [((-n[0], -n[1]), -(vdot(n, root) + LINE_T)) for _, n in rays] + [((-u[0], -u[1]), -vdot(u, joint.centre))]
    out = []
    n = len(inner)
    for k in range(n):
        quad = ccw([inner[k], inner[(k + 1) % n], outer[(k + 1) % n], outer[k]])
        cone = quad
        for nrm, c in near:
            cone = clip(cone, nrm, c) if len(cone) >= 3 else cone
        if len(cone) < 3 or area(cone) <= sc.SLIVER_AREA:
            out.append(quad)
            continue
        out += [ccw(q) for q in (clip(quad, nrm, vdot(nrm, root) + LINE_T) for _, nrm in rays)
                if len(q) >= 3 and area(q) > sc.SLIVER_AREA]
    return out


def _over_neck(ctx: Any, poly: Sequence[Point], neck: Optional[Sequence[Point]]) -> bool:
    if neck is None:
        return False
    z0, z1 = band_z(ctx)
    under, top = JB.joint_head(ctx), JB.block_z(ctx)[0]
    return under < z1 and top > z0 and DL.clearance(list(poly), ccw(hull(list(neck)))) < SET


def _landing(root: Point, f: Front, o: Point, d: Point) -> float:
    """How far along d from o the line meets f's plane (math.inf when it runs parallel or away from it)."""
    den = vdot(f.u, d)
    return (f.face - vdot(f.u, vsub(o, root))) / den if den > EPS else math.inf


def _cheek(ctx: Any, joint: JB.Joint, deg: float, nrm: Point, neck: Optional[Sequence[Point]],
           fronts: Sequence[Front]) -> Piece:
    """The cheek strip on end ray deg (nrm away from the span): from the collar toward the drum to the plane it
    lands on (module docstring)."""
    root = (ctx.root.x, ctx.root.y)
    side = (root[0] + nrm[0] * LINE_T, root[1] + nrm[1] * LINE_T)
    a = math.radians(deg)
    d = (math.cos(a), math.sin(a))
    starts = [(o, JB.collar_hit(joint.collar, o, deg)[0]) for o in (root, side)]
    reach = [(o[0] + d[0] * r, o[1] + d[1] * r) for o, r in starts]
    met = [f for f in fronts if all(0.0 < _landing(root, f, o, d) < r for o, r in starts)]
    f = front_of(root, [reach], met) if len(met) > 0 else arch_face(ctx, deg)
    lands = []
    for o, r in starts:
        s = _landing(root, f, o, d)
        if not 0.0 < s < r:
            raise ValueError("seoul_stadium_joint_band: the cheek on the ray at %.4f degrees meets no grade pier's "
                             "front and not the arch beam's face between the collar and the drum" % deg)
        lands.append((o[0] + d[0] * s, o[1] + d[1] * s))
    poly = ccw([lands[0], reach[0], reach[1], lands[1]])
    z0, z1 = band_z(ctx)
    if _over_neck(ctx, poly, neck):
        z0 = JB.block_z(ctx)[0] + SET
    return Piece(poly, z0, z1, f)


def pieces(ctx: Any, joint: JB.Joint, neck: Optional[Sequence[Point]], fronts: Sequence[Front]) -> list[Piece]:
    joint = JB.oriented(joint)
    z0, z1 = band_z(ctx)
    out = [Piece(q, z0, z1, None) for q in _face_pieces(ctx, joint)]
    return out + [_cheek(ctx, joint, deg, nrm, neck, fronts) for deg, nrm in _away(joint)]


def returns(ctx: Any, joint: JB.Joint, neck: Optional[Sequence[Point]], fronts: Sequence[Front]) -> list[Piece]:
    root = (ctx.root.x, ctx.root.y)
    out = []
    for p in pieces(ctx, joint, neck, fronts):
        if p.front is None:
            continue
        on = [a for a, r in (front_local(root, p.front, q) for q in p.poly) if abs(r - p.front.face) <= EPS]
        got = return_strip(root, p.front, on)
        if got is not None:
            out.append(Piece(got[0], p.z0, p.z1, p.front))
    return out


def samples(ctx: Any, joint: JB.Joint, neck: Optional[Sequence[Point]], fronts: Sequence[Front]) -> list[Sample]:
    faces = [(p.poly, p.z0, p.z1) for p in pieces(ctx, joint, neck, fronts) + returns(ctx, joint, neck, fronts)]
    return clockwise(joint.centre, (ctx.root.x, ctx.root.y), split(faces, sample_len(ctx)), lambda s: s[0])


# ---------------------------------------------------------------------------------------------------- build
class Lines:
    """A ring's white show line models (seoul_stadium_wall_lines' naming contract): one per role, made on its first
    strip."""

    def __init__(self, rows: Any, parent: int, ring: int) -> None:
        self.rows, self.parent, self.ring = rows, parent, ring
        self.models: dict[str, int] = {}
        self.metas: dict[str, int] = {}

    def strip(self, role: str, name: str, c: Point, z0: float, z1: float, sx: float, sy: float, yaw: float) -> int:
        """One strip (one sample) of role's run: a box centred on plan point c, z0 to z1, sx along yaw, sy across."""
        if role not in self.models:
            model = WL.line_model(role, self.ring)
            self.models[role] = self.rows.model(model, self.parent, WL.STREAM)
            self.metas[role] = self.rows.meta(WL.run_id(role, self.ring), WL.GROUP, WL.STRIP_COMPONENT, model)
        part = self.rows.box(c[0], c[1], (z0 + z1) / 2, sx, sy, z1 - z0, yaw, finish=WL.WHITE,
                             meta=self.metas[role], flags=WL.LIT, model=self.models[role])
        self.rows.name(part, name)
        return part


def build(rows: Any, ctx: Any, joint: JB.Joint, neck: Optional[Sequence[Point]], parent: int, ring: int) -> int:
    lines = Lines(rows, parent, ring)
    found = samples(ctx, joint, neck, band_fronts(ctx))
    for c, t, length, z0, z1 in found:
        lines.strip(WL.RING_BAND, NAME_STRIP, c, z0, z1, length, LINE_T, math.degrees(math.atan2(t[1], t[0])))
    return len(found)
