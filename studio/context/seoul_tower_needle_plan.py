#!/usr/bin/env python3
"""NEEDLE's plan geometry (brief 60 item 7): its numbers (seoul_tower_needle_spec) turned into the kit's form, faces,
fin outlines, world cuts and proud solids at a centre and bearing. Pure Python 3, stdlib plus the
kit's form and spec types; no rows. seoul_tower_needle composes the pieces and the TowerSpec from it.

Units: plan studs, z above the street. Outlines are counter-clockwise. Cuts are the kit's world rectangles
(seoul_towerkit_spec.Cut: plan points a and b on a main face, z0 <= z < z1).

API
    shaft(centre, bearing, z, below=False) -> Shape: the chamfered square of the course at z (spec.course_at), its
        main faces square to the bearing
    form(centre, bearing) -> Form: one prism per course (spec.SPANS), block i the span i, a roof stone's gap
        between the blocks
    main_face(form, i, normal) -> Face: block i's main face facing `normal`
    fin_outline(centre, bearing, k, z, grow=0, reach=None) -> Outline: fin k's plan rectangle at z, FIN_THICK across,
        from the centre out to its reach past its course's face (so it reaches into the stone, as the face query and
        the wraps want; `reach` in place of the fin's own), grown by `grow` on its three outer sides
    face_run(centre, bearing, k, z, origin) -> run: the middle of fin k's face at z, its plan distance along the fin's
        normal from origin (a seoul_towerkit_fin.Trim's runs)
    face_point(centre, bearing, k, z, below=False) -> Point2: the middle of fin k's face at z (with below, the face of
        the course under a step at z)
    door_cut(centre, bearing, w, h) -> Cut: the east door, w wide and h tall, beside the east fin on DOOR_TOWARD's
        side, clear of the collar's wrap round the fin, its corner pier there and the door's own jamb (the collar's
        PIER_W each)
    fin_footprint(form, bearing, k, z) -> Outline: fin k's footprint at z by the kit's FinOut rule, without building
    wrap_footprint(form, bearing, k, z) -> Outline: the section the roof stone at z wraps: fin k's footprint on the
        stone's top, run out to its outer line at the underside (spec.wrap_reach)
    collar_wraps(form, bearing) -> (Outline, ...): the fins standing at the street, their footprints there
    joint_bearing(ctx) -> degrees: NEEDLE's joint axis (its gallery's bearing) for seoul_stadium_joint_block.Joint
    terrace_door(centre, bearing, w) -> TerraceDoor, terrace_cut(door, bearing, h) -> Cut: the terrace's door onto
        the ledge, on the east face beside the fin away from the street door, and its open skin cut (CUT_OPEN)
    lift_side(ctx, centre) -> +1 or -1: the lift hall's side along plan x (seoul_towers_lift.lift_layout's rule)
    joints_at_base(form, spans) -> int: the skin's joint count at JOINT_PITCH (piers times joint lines per span)
    collar_opening(cut, normal) -> (a, b, z0, z1): a shaft-face cut moved out COLLAR_PROUD: the collar's opening
    fin_cut(centre, bearing, k, z0, z1) -> Cut: fin k's footprint on its face, left as stone behind it
    seal_point(centre, bearing) -> Point3, seal_cut(centre, bearing) -> Cut: the seal's centre on the drum-side face
        at SEAL_Z, and its SEAL_SIZE square left as stone; SEAL_Z is a course step, and the seal stands on the face of
        the course under it, as the massing's does
    face_cuts(form, i, cuts, z0, z1) -> {face index: [Cut]}: the cuts holding part of z0..z1, each on block i's main
        face whose edge at the cut's middle height lies nearest its midpoint (the face query's rule), its heights
        clipped to z0..z1, its kind kept; the skin converts each to a span along its face
    proud(centre, bearing, trim=None) -> [Proud]: the solids standing proud of the form for the face query: the collar
        (round the shaft and the three outer fins, COLLAR_PROUD), each fin (the drum-side fin cut to trim() where trim,
        a function giving a seoul_towerkit_fin.Trim or None, is given: read only when the stone is asked, since it
        reads the roof, which reads this spec), and each roof stone (ROOF_STONE_PROJ round the
        course standing on it, and ROOF_WRAP_PROJ round each fin spec.roof_wraps names, at its line at the underside;
        ROOF_STONE_T tall; the eave's lifted corners aren't read)
    tier_outline(centre, bearing, w) -> Outline: a crown octagon w across
"""
from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Any, Callable, Optional, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_tower_needle_spec as S  # noqa: E402
import seoul_stadium_dims as SDIM  # noqa: E402
import seoul_towerkit_collar as COL  # noqa: E402
import seoul_towerkit_fin as FIN  # noqa: E402
import seoul_towerkit_rhythm as RH  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_terrace_ledge as TLG  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

Node = Tuple[F.Point3, F.Point3]   # seoul_towerkit_show.Node: a show line's point and outward normal
Trimmer = Callable[[], Optional[FIN.Trim]]   # the drum-side fin's trim, read when the stone is asked
_KEY, _GALLERY = 0, 7              # seoul_towers_values.TOWERS columns: the tower key, its gallery (s2's axis)


def _add(p: F.Point2, v: F.Point2, k: float) -> F.Point2:
    return (p[0] + v[0] * k, p[1] + v[1] * k)


def _dot(a: F.Point2, b: F.Point2) -> float:
    return a[0] * b[0] + a[1] * b[1]


def _left(n: F.Point2) -> F.Point2:
    """The face's direction for an outward normal n: n turned a quarter anticlockwise (a CCW outline's a -> b)."""
    return (-n[1], n[0])


def _lerp2(a: F.Point2, b: F.Point2, t: float) -> F.Point2:
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def shaft(centre: F.Point2, bearing: float, z: float, below: bool = False) -> F.Shape:
    w = S.width_at(z, below)
    return F.chamfered(centre, w, w, S.chamfer_at(z, below), bearing)


def form(centre: F.Point2, bearing: float) -> F.Form:
    return F.Form(tuple(F.Block(shaft(centre, bearing, z0), shaft(centre, bearing, z0), z0, z1) for z0, z1 in S.SPANS))


def main_face(fm: F.Form, i: int, normal: F.Point2) -> F.Face:
    mains = [f for f in fm.faces(i) if f.kind == F.FACE_MAIN]
    return max(mains, key=lambda f: _dot(f.normal, normal))


def face_point(centre: F.Point2, bearing: float, k: int, z: float, below: bool = False) -> F.Point2:
    return _add(centre, S.fin_normal(k, bearing), S.width_at(z, below) / 2)


def fin_outline(centre: F.Point2, bearing: float, k: int, z: float, grow: float = 0.0,
                reach: Optional[float] = None) -> F.Outline:
    n = S.fin_normal(k, bearing)
    t, h = _left(n), S.FIN_THICK / 2 + grow
    out = max(0.0, S.fin_reach(k, z)) if reach is None else reach
    tip = _add(centre, n, S.width_at(z) / 2 + out + grow)
    return (_add(centre, t, -h), _add(tip, t, -h), _add(tip, t, h), _add(centre, t, h))


def face_run(centre: F.Point2, bearing: float, k: int, z: float, origin: F.Point2) -> float:
    n = S.fin_normal(k, bearing)
    p = face_point(centre, bearing, k, z)
    return _dot((p[0] - origin[0], p[1] - origin[1]), n)


def door_cut(centre: F.Point2, bearing: float, w: float, h: float) -> SP.Cut:
    n = S.fin_normal(S.DOOR_FIN, bearing)
    t = _left(n)
    side = math.copysign(1.0, _dot(t, S.DOOR_TOWARD))
    mid = face_point(centre, bearing, S.DOOR_FIN, S.COLLAR_Z0)
    a = _add(mid, t, side * (S.FIN_THICK / 2 + KV.COLLAR_PROUD + 2 * COL.PIER_W))
    return SP.Cut(a, _add(a, t, side * w), S.COLLAR_Z0, S.COLLAR_Z0 + h)


def collar_opening(cut: SP.Cut, normal: F.Point2) -> Tuple[F.Point2, F.Point2, float, float]:
    """A cut on the shaft face moved out COLLAR_PROUD along the face's normal: the collar's opening (a, b, z0, z1) on
    its outer face."""
    return (_add(cut.a, normal, KV.COLLAR_PROUD), _add(cut.b, normal, KV.COLLAR_PROUD), cut.z0, cut.z1)


def fin_footprint(fm: F.Form, bearing: float, k: int, z: float) -> F.Outline:
    """Fin k's footprint at z by the kit's own rule (seoul_towerkit_fin.FinOut.footprint), without building it."""
    seg = next(seg for seg in S.fin_pieces(k) if seg.z0 <= z <= seg.z1)
    face = main_face(fm, seg.i, S.fin_normal(k, bearing))
    return FIN.FinOut((), face, seg.z0, seg.z1, S.FIN_THICK, seg.proj0, seg.proj1).footprint(z)


def wrap_footprint(fm: F.Form, bearing: float, k: int, z: float) -> F.Outline:
    """The section of fin k the roof stone at z wraps: its footprint on the stone's top (back on the face of the course
    standing there), its front run out along the fin's normal to the fin's outer line at the underside."""
    top = z + KV.ROOF_STONE_T
    out_l, out_r, back_r, back_l = fin_footprint(fm, bearing, k, top)
    n, grow = S.fin_normal(k, bearing), S.wrap_reach(k, z) - S.fin_reach(k, top)
    return (_add(out_l, n, grow), _add(out_r, n, grow), back_r, back_l)


def collar_wraps(fm: F.Form, bearing: float) -> Tuple[F.Outline, ...]:
    """The fins the collar wraps: those standing at the street, their footprints there."""
    return tuple(fin_footprint(fm, bearing, k, S.COLLAR_Z0) for k in range(len(S.FIN_TOPS))
                 if S.fin_start(k) == S.COLLAR_Z0)


def joint_bearing(ctx: Any) -> float:
    """NEEDLE's joint axis about ctx.root: its gallery's bearing (seoul_stadium_dims.GALLERIES), as
    seoul_towers_joint reads it."""
    gallery = next(row[_GALLERY] for row in TV.TOWERS if row[_KEY] == S.TOWER_KEY)
    return DL.archive_dir(ctx, dict((g[0], g[1]) for g in SDIM.GALLERIES)[gallery])


def terrace_door(centre: F.Point2, bearing: float, w: float) -> TLG.TerraceDoor:
    """The terrace's door onto the ledge: on the east face at TERRACE_Z, beside the east fin past its collar wrap,
    on the side away from the street door (DOOR_TOWARD's opposite), w wide."""
    n = S.fin_normal(S.DOOR_FIN, bearing)
    t = _left(n)
    side = -math.copysign(1.0, _dot(t, S.DOOR_TOWARD))
    mid = face_point(centre, bearing, S.DOOR_FIN, S.TERRACE_Z)
    return TLG.TerraceDoor(_add(mid, t, side * (S.FIN_THICK / 2 + KV.COLLAR_PROUD + w / 2)), w)


def terrace_cut(door: TLG.TerraceDoor, bearing: float, h: float) -> SP.Cut:
    t = _left(S.fin_normal(S.DOOR_FIN, bearing))
    return SP.Cut(_add(door.at, t, -door.width / 2), _add(door.at, t, door.width / 2), S.TERRACE_Z, S.TERRACE_Z + h,
                  kind=KV.CUT_OPEN)


def lift_side(ctx: Any, centre: F.Point2) -> int:
    """The way NEEDLE's lift hall opens along plan x: seoul_towers_lift.lift_layout's rule (toward the street
    entrance's side of the drum's centre), from the core's centre."""
    (dx, _), _ = S.core()
    return 1 if centre[0] + dx >= ctx.root.x else -1


def joints_at_base(fm: F.Form, spans: list[Tuple[float, float]]) -> int:
    """The skin's joint count at JOINT_PITCH (seoul_towerkit_values.joint_pitch's input): per span and main face, its
    piers (the rhythm's slots plus one) times the joint lines strictly inside the span."""
    count = 0
    for i, (z0, z1) in enumerate(spans):
        lines = math.ceil(z1 / KV.JOINT_PITCH) - math.floor(z0 / KV.JOINT_PITCH) - 1
        for face in fm.faces(i):
            if face.kind == F.FACE_MAIN:
                narrow = min(math.dist(*face.edge_at(z0)), math.dist(*face.edge_at(z1)))
                count += (len(RH.slots(narrow)) + 1) * lines
    return count


def fin_cut(centre: F.Point2, bearing: float, k: int, z0: float, z1: float) -> SP.Cut:
    mid = face_point(centre, bearing, k, z0)
    t, h = _left(S.fin_normal(k, bearing)), S.FIN_THICK / 2
    return SP.Cut(_add(mid, t, -h), _add(mid, t, h), z0, z1)


def seal_point(centre: F.Point2, bearing: float) -> F.Point3:
    p = face_point(centre, bearing, S.FIN_DRUM, S.SEAL_Z, below=True)
    return (p[0], p[1], S.SEAL_Z)


def seal_cut(centre: F.Point2, bearing: float) -> SP.Cut:
    half = KV.SEAL_SIZE / 2
    mid = face_point(centre, bearing, S.FIN_DRUM, S.SEAL_Z, below=True)
    t = _left(S.fin_normal(S.FIN_DRUM, bearing))
    return SP.Cut(_add(mid, t, -half), _add(mid, t, half), S.SEAL_Z - half, S.SEAL_Z + half)


def _seg_dist(p: F.Point2, a: F.Point2, b: F.Point2) -> float:
    d = (b[0] - a[0], b[1] - a[1])
    t = min(1.0, max(0.0, _dot((p[0] - a[0], p[1] - a[1]), d) / _dot(d, d)))
    return math.dist(p, _lerp2(a, b, t))


def face_cuts(fm: F.Form, i: int, cuts: Tuple[SP.Cut, ...], z0: float, z1: float) -> dict[int, list[SP.Cut]]:
    mains = [f for f in fm.faces(i) if f.kind == F.FACE_MAIN]
    out: dict[int, list[SP.Cut]] = {}
    for c in cuts:
        lo, hi = max(z0, c.z0), min(z1, c.z1)
        if lo >= hi:
            continue
        zm, mid = (lo + hi) / 2, _lerp2(c.a, c.b, 0.5)
        face = min(mains, key=lambda f: _seg_dist(mid, *f.edge_at(zm)))
        out.setdefault(face.index, []).append(SP.Cut(c.a, c.b, lo, hi, kind=c.kind))
    return out


def _collar_outlines(centre: F.Point2, bearing: float) -> Callable[[float], list[F.Outline]]:
    def at(z: float) -> list[F.Outline]:
        ring = tuple(DL.offset(shaft(centre, bearing, S.COLLAR_Z0).points, KV.COLLAR_PROUD))   # a prism
        fins = [fin_outline(centre, bearing, k, S.COLLAR_Z0, KV.COLLAR_PROUD)
                for k in range(len(S.FIN_TOPS)) if k != S.FIN_DRUM]
        return [ring] + fins
    return at


def _fin_outlines(centre: F.Point2, bearing: float, k: int, trim: Optional[Trimmer] = None
                  ) -> Callable[[float], list[F.Outline]]:
    """Fin k at z: its whole outline, or (with trim giving a Trim) one per stretch the trim keeps, each from the
    centre out to that stretch's end."""
    def at(z: float) -> list[F.Outline]:
        got = None if trim is None else trim()
        if got is None:
            return [fin_outline(centre, bearing, k, z)]
        qb = face_run(centre, bearing, k, z, got.origin)
        return [fin_outline(centre, bearing, k, z, reach=q1 - qb)
                for _, q1 in got.runs(qb, qb + max(0.0, S.fin_reach(k, z)), z)]
    return at


def _roof_outlines(centre: F.Point2, bearing: float, z0: float) -> Callable[[float], list[F.Outline]]:
    """The roof stone at z0 as built: round the course standing on its top, and each wrap round its fin's outer line at
    the underside (fin_outline there reaches spec.wrap_reach past that course's face)."""
    top = z0 + KV.ROOF_STONE_T

    def at(z: float) -> list[F.Outline]:
        ring = tuple(DL.offset(shaft(centre, bearing, top).points, KV.ROOF_STONE_PROJ))
        return [ring] + [fin_outline(centre, bearing, k, z0, KV.ROOF_WRAP_PROJ) for k in S.roof_wraps(z0)]
    return at


def proud(centre: F.Point2, bearing: float, trim: Optional[Trimmer] = None) -> list[SP.Proud]:
    out = [SP.Proud(KV.EDGE_COLLAR, S.COLLAR_Z0, S.COLLAR_TOP, _collar_outlines(centre, bearing))]
    out += [SP.Proud(KV.EDGE_FIN, S.fin_start(k), S.fin_end(k),
                     _fin_outlines(centre, bearing, k, trim if k == S.FIN_DRUM else None))
            for k in range(len(S.FIN_TOPS))]
    out += [SP.Proud(KV.EDGE_BAND, z, z + KV.ROOF_STONE_T, _roof_outlines(centre, bearing, z)) for z in S.ROOF_STONE_Z]
    return out


def tier_outline(centre: F.Point2, bearing: float, w: float) -> F.Outline:
    return F.chamfered(centre, w, w, F.CHAMFER_OCTAGON, bearing).points
