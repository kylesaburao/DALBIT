"""Row helpers for the Seoul 2100 stadium's sections: extrude seoul_stadium_geom's plan pieces (axis-aligned boxes
and right triangles) into box and wedge rows on a rows writer `w`, for flat slabs, n-gon ring bands and trapezoidal
prisms.

Units: plan studs, plan degrees (CCW from plan +x), z in studs above the street. Stdlib only plus
seoul_stadium_geom; the only side effect is the rows each helper adds through `w`.

The writer's contract (seoul_rows.RowWriter, rows schema v3): w.box / w.wedge(cx, cy, cz, sx, sy, sz, yaw, pitch, roll, *,
finish, meta, flags, model) -> row index, composed as Size = (sx, sz, sy) and CFrame = at (cx, cy, cz) * yaw about
up * Angles(0, 0, pitch) * Angles(roll, 0, 0). A wedge with pitch WEDGE_PITCH_DEG and yaw t stands its local +X up
(so sx is the thickness z1 - z0), its local Y along plan -u and its local Z along plan -v, u = (cos t, sin t) and
v = (-sin t, cos t): its triangle lies in the plan with the right-angle corner at centre + (sz / 2) u - (sy / 2) v,
its sz leg running along -u and its sy leg along +v.

API (each returns the row indices it added, in order):
- slab(w, pieces, z0, z1, *, finish, meta=0, flags="", model) -> list[int]: one box row per box piece and one wedge
  row per triangle piece (pieces in plan studs, as seoul_stadium_geom.trapezoid_pieces returns them; a triangle's
  legs may point any way), each extruded z0..z1.
- ring(w, cx, cy, r_in, r_out, n, phase_deg, z0, z1, *, finish, meta=0, flags="", model, a0_deg=None,
  a1_deg=None) -> list[list[int]]: the n-gon annular band of seoul_stadium_geom.ring_trapezoids (vertex angles
  phase_deg + k * 360 / n, both radii on the same angles; with a0_deg and a1_deg only the segments whose mid-angle
  lies in that CCW sweep) extruded z0..z1, one list per segment: its box row and its two wedge rows.
- prism(w, quad, z0, z1, *, finish, meta=0, flags="", model) -> list[int]: a convex plan quadrilateral with at
  least one pair of parallel sides extruded z0..z1, as seoul_stadium_geom.trapezoid_pieces' boxes and wedges in the
  frame of its parallel sides. Raises ValueError when the quad is not 4 points or has no parallel pair.
"""
from __future__ import annotations

import math
from typing import Any, Optional, Sequence

import seoul_stadium_geom as geom

Point = geom.Point
Piece = geom.Piece

WEDGE_PITCH_DEG = 90.0  # stands a wedge's local +X up, so its triangle lies in the plan
PARALLEL_EPS = 1e-9  # sides whose unit directions' cross product is under this are parallel
QUAD_SIDES = 4  # a quadrilateral's vertex count


def _sub(a: Point, b: Point) -> Point:
    return (a[0] - b[0], a[1] - b[1])


def _unit(a: Point) -> Point:
    length = math.hypot(a[0], a[1])
    return (a[0] / length, a[1] / length)


def _to_plan(origin: Point, yaw_deg: float, p: Point) -> Point:
    a = math.radians(yaw_deg)
    c, s = math.cos(a), math.sin(a)
    return (origin[0] + p[0] * c - p[1] * s, origin[1] + p[0] * s + p[1] * c)


def _wedge(w: Any, corner: Point, a_end: Point, b_end: Point, z0: float, z1: float, rest: dict[str, Any]) -> int:
    """A wedge row whose plan triangle has the right-angle corner `corner` and legs to a_end and b_end."""
    u_leg, v_leg = a_end, b_end
    u = _unit(_sub(corner, u_leg))
    v = _unit(_sub(v_leg, corner))
    if u[0] * v[1] - u[1] * v[0] < 0:
        u_leg, v_leg = b_end, a_end
        u = _unit(_sub(corner, u_leg))
        v = _unit(_sub(v_leg, corner))
    sz = math.dist(corner, u_leg)
    sy = math.dist(corner, v_leg)
    cx = corner[0] - sz / 2 * u[0] + sy / 2 * v[0]
    cy = corner[1] - sz / 2 * u[1] + sy / 2 * v[1]
    yaw = math.degrees(math.atan2(u[1], u[0]))
    return w.wedge(cx, cy, (z0 + z1) / 2, z1 - z0, sy, sz, yaw, WEDGE_PITCH_DEG, 0.0, **rest)


def _framed_rows(w: Any, pieces: Sequence[Piece], origin: Point, yaw_deg: float, z0: float, z1: float,
                 rest: dict[str, Any]) -> list[int]:
    """Rows for pieces given in a local frame (local +x along yaw_deg, local +y a quarter turn CCW of it)."""
    rows: list[int] = []
    for p in pieces:
        if p["kind"] == geom.KIND_BOX:
            centre = _to_plan(origin, yaw_deg, ((p["x0"] + p["x1"]) / 2, (p["y0"] + p["y1"]) / 2))
            rows.append(w.box(centre[0], centre[1], (z0 + z1) / 2, p["x1"] - p["x0"], p["y1"] - p["y0"], z1 - z0,
                              yaw_deg, 0.0, 0.0, **rest))
        else:
            corner, a_end, b_end = (_to_plan(origin, yaw_deg, q) for q in p["points"])
            rows.append(_wedge(w, corner, a_end, b_end, z0, z1, rest))
    return rows


def _rest(finish: str, meta: int, flags: str, model: int) -> dict[str, Any]:
    return {"finish": finish, "meta": meta, "flags": flags, "model": model}


def slab(w: Any, pieces: Sequence[Piece], z0: float, z1: float, *, finish: str, meta: int = 0, flags: str = "",
         model: int) -> list[int]:
    return _framed_rows(w, pieces, (0.0, 0.0), 0.0, z0, z1, _rest(finish, meta, flags, model))


def ring(w: Any, cx: float, cy: float, r_in: float, r_out: float, n: int, phase_deg: float, z0: float, z1: float,
         *, finish: str, meta: int = 0, flags: str = "", model: int, a0_deg: Optional[float] = None,
         a1_deg: Optional[float] = None) -> list[list[int]]:
    rest = _rest(finish, meta, flags, model)
    out: list[list[int]] = []
    for seg in geom.ring_trapezoids(cx, cy, r_in, r_out, n, phase_deg, a0_deg, a1_deg):
        pieces = geom.trapezoid_pieces(seg["trap"])
        out.append(_framed_rows(w, pieces, seg["centre"], seg["yaw"], z0, z1, rest))
    return out


def _parallel(a: Point, b: Point, c: Point, d: Point) -> bool:
    """Side a->b is parallel to side c->d."""
    u, v = _unit(_sub(b, a)), _unit(_sub(d, c))
    return abs(u[0] * v[1] - u[1] * v[0]) < PARALLEL_EPS


def _quad_trapezoid(q: list[Point], start: int) -> tuple[Point, float, geom.Trapezoid]:
    """The quad in the frame of its side q[start] -> q[start + 1] (origin q[start], local +x along it): (origin, yaw,
    trapezoid)."""
    p0, p1, p2, p3 = (q[(start + k) % QUAD_SIDES] for k in range(QUAD_SIDES))
    u = _unit(_sub(p1, p0))
    yaw = math.degrees(math.atan2(u[1], u[0]))

    def local(p: Point) -> Point:
        d = _sub(p, p0)
        return (d[0] * u[0] + d[1] * u[1], -d[0] * u[1] + d[1] * u[0])

    l1, l2, l3 = local(p1), local(p2), local(p3)
    return p0, yaw, (0.0, (l2[1] + l3[1]) / 2, 0.0, l1[0], l3[0], l2[0])


def prism(w: Any, quad: Sequence[Point], z0: float, z1: float, *, finish: str, meta: int = 0, flags: str = "",
          model: int) -> list[int]:
    if len(quad) != QUAD_SIDES:
        raise ValueError("seoul_stadium_parts: prism takes 4 points, got %d" % len(quad))
    q = geom._ccw(quad)
    starts = [s for s in (0, 1) if _parallel(q[s], q[s + 1], q[s + 3 if s == 0 else 0], q[s + 2])]
    if len(starts) == 0:
        raise ValueError("seoul_stadium_parts: prism quad %r has no parallel sides" % (quad,))
    rest = _rest(finish, meta, flags, model)
    origin, yaw, trap = _quad_trapezoid(q, starts[0])
    return _framed_rows(w, geom.trapezoid_pieces(trap), origin, yaw, z0, z1, rest)
