"""The stadium roof deck's cover and bays (b1's section `Roof`): pure, values passed in, no rows and no ctx.
seoul_roof_deck's docstring is the deck's design ("The cover", "The runs"); its layout (seoul_roof_deck_lay) reads this.
The suite: python3 studio/context/tests/seoul_roof_deck_test.py

API
    cover(shell, dims, spines) -> [Poly]: each lobe's cover outline (plan points, each with the plumb face its edge to
        the next lies on).
    clip(poly, f, label) -> Poly: the polygon cut to f's inside; the new edges along f's line carry label.
    bays(shell, dims, k, firsts, lobe_cover) -> [Bay]: lobe k's runs in order, its first family's bays from the spine's,
        then the strips past the last rib.
"""
from __future__ import annotations

import math
from typing import Any, Optional, Sequence

import seoul_roof_geom as geom
import seoul_roof_lattice as lattice
from seoul_roof_deck_base import (
    HUB_STEP_DEG, JOINT_TOL, MEMBER_DEPTH, MITER_MIN_DEG, P2, PASS_FAN, PASS_STRIP, TOWER_DEPTH, Bay, Face2, Poly,
    _along, _cross2, _dot2, _left,
)


# --------------------------------------------------------------------------------------------- the cover
def _face_on(a: P2, b: P2, depth: float) -> Face2:
    """The inner face `depth` inside the edge a -> b of a CCW outline (inside on its left)."""
    m = _left(geom.unit2((b[0] - a[0], b[1] - a[1])))
    return Face2(m, _along(a, m, depth))


def _meet(f: Face2, g: Face2) -> Optional[P2]:
    """Where two faces' lines meet, or None when they are closer to parallel than MITER_MIN_DEG."""
    den = _cross2(f.m, g.m)
    if abs(den) < math.sin(math.radians(MITER_MIN_DEG)):
        return None
    cf, cg = _dot2(f.m, f.q), _dot2(g.m, g.q)
    return ((cf * g.m[1] - cg * f.m[1]) / den, (f.m[0] * cg - g.m[0] * cf) / den)


def _chord_face(p: P2, q: P2) -> Face2:
    return Face2(_left(geom.unit2((q[0] - p[0], q[1] - p[1]))), p)


def _circle_hits(f: Face2, d: P2, root: P2, r: float) -> Optional[tuple[P2, P2]]:
    """The line of face f (direction d) meets the circle (root, r): its two points in d's order, or None."""
    rel = (f.q[0] - root[0], f.q[1] - root[1])
    b = _dot2(rel, d)
    disc = b * b - (_dot2(rel, rel) - r * r)
    if disc <= 0:
        return None
    k = math.sqrt(disc)
    return _along(f.q, d, -b - k), _along(f.q, d, -b + k)


def _hub(root: P2, last: Face2, d_last: P2, first: Face2, d_first: P2, hub: float) -> list[Face2]:
    """The faces round the crown hub, from the incoming spine face (last) round to the outgoing one (first): chords
    circumscribing the circle of radius `hub`, clockwise about the root (none when a face misses the circle)."""
    step = math.radians(HUB_STEP_DEG)
    rc = hub / math.cos(step / 2)
    a, b = _circle_hits(last, d_last, root, rc), _circle_hits(first, d_first, root, rc)
    if a is None or b is None:
        return []
    pa, pb = a[0], b[1]
    ta = math.atan2(pa[1] - root[1], pa[0] - root[0])
    span = geom.ccw_from(math.atan2(pb[1] - root[1], pb[0] - root[0]), ta)
    n = max(1, math.ceil(span / step))
    pts = [pa] + [(root[0] + rc * math.cos(ta - span * i / n), root[1] + rc * math.sin(ta - span * i / n))
                  for i in range(1, n)] + [pb]
    return [_chord_face(p, q) for p, q in zip(pts, pts[1:])]


def _foot(f: Face2, v: P2) -> P2:
    """The point of f's line nearest v."""
    return _along(v, f.m, _dot2(f.m, (f.q[0] - v[0], f.q[1] - v[1])))


def _faces(shell: geom.Shell, dims: Any, spines: Sequence[tuple[float, float]], k: int, hub: float) -> list[Face2]:
    """Lobe k's inner faces in order round it: the hub's chords, then each boundary edge's face on the edge itself (the
    spines' lines, the edge lines and, TOWER_DEPTH in, the tower edges: every member's top is on S, so the boards run over it and the
    skin never stands off the deck there), a step between two near-parallel faces at different depths, one face for
    two on one line. A tower edge's faces stand TOWER_DEPTH inside it. spines (each seat's (w, h)) is accepted for the contract and not read."""
    bounds = lattice.lobe_bounds(shell, k, dims.EDGE_SAMPLES)
    faces = [_face_on(b.a, b.b, TOWER_DEPTH if b.kind == geom.TOWER_KIND else MEMBER_DEPTH) for b in bounds]
    dirs = [geom.unit2((b.b[0] - b.a[0], b.b[1] - b.a[1])) for b in bounds]
    out = _hub(shell.root, faces[-1], dirs[-1], faces[0], dirs[0], hub)
    for i, f in enumerate(faces):
        prev = out[-1] if len(out) > 0 else None
        if prev is not None and _meet(prev, f) is None and _dot2(prev.m, f.m) > 0:
            a, b = _foot(prev, bounds[i].a), _foot(f, bounds[i].a)
            if math.dist(a, b) <= JOINT_TOL:
                continue
            out.append(_chord_face(a, b))
        out.append(f)
    return out


def _corners(fs: list[Face2]) -> list[P2]:
    out = []
    for i, f in enumerate(fs):
        p = _meet(fs[i - 1], f)
        out.append(_foot(f, fs[i - 1].q) if p is None else p)
    return out


def _outline(fs: list[Face2]) -> Poly:
    """The outline the faces bound in order: each corner where consecutive faces meet, a face whose edge would run
    backward (shorter than its neighbours' offsets allow) left out, one at a time."""
    fs = list(fs)
    for _ in range(len(fs)):
        pts = _corners(fs)
        runs = [_dot2((pts[(i + 1) % len(fs)][0] - pts[i][0], pts[(i + 1) % len(fs)][1] - pts[i][1]),
                      (f.m[1], -f.m[0])) for i, f in enumerate(fs)]
        worst = min(range(len(fs)), key=lambda i: runs[i])
        if runs[worst] >= -geom.EPS:
            return [(p, f) for p, f in zip(pts, fs)]
        fs.pop(worst)
    raise ValueError("seoul_roof_deck: a lobe's cover outline did not settle")


def cover(shell: geom.Shell, dims: Any, spines: Sequence[tuple[float, float]]) -> list[Poly]:
    return [_outline(_faces(shell, dims, spines, k, dims.HUB_CLEAR)) for k in range(len(shell.seats))]


def clip(poly: Poly, f: Face2, label: Optional[Face2]) -> Poly:
    """The polygon cut to f's inside (Sutherland-Hodgman); the new edges along f's line carry `label`."""
    out: Poly = []
    n = len(poly)
    for i in range(n):
        p, lab = poly[i]
        q = poly[(i + 1) % n][0]
        fp = _dot2(f.m, (p[0] - f.q[0], p[1] - f.q[1]))
        fq = _dot2(f.m, (q[0] - f.q[0], q[1] - f.q[1]))
        if fp >= 0:
            out.append((p, lab))
        if (fp >= 0) != (fq >= 0):
            x = (p[0] + (q[0] - p[0]) * fp / (fp - fq), p[1] + (q[1] - p[1]) * fp / (fp - fq))
            out.append((x, label if fp >= 0 else lab))
    return out


# --------------------------------------------------------------------------------------------- the bays
def _side(origin: P2, d: P2, toward: P2) -> Face2:
    """The plumb line through origin along d, its normal toward the direction `toward`."""
    m = _left(d)
    if _dot2(m, toward) < 0:
        m = (-m[0], -m[1])
    return Face2(m, origin)


def _bay_poly(lobe_cover: Poly, sides: tuple[Face2, Face2], margin: float) -> Poly:
    poly = lobe_cover
    for f in sides:
        poly = clip(poly, Face2(f.m, _along(f.q, f.m, -margin)), None)
    return poly


def bays(shell: geom.Shell, dims: Any, k: int, firsts: Sequence[lattice.Line], lobe_cover: Poly) -> list[Bay]:
    """Lobe k's runs in order: its first family's bays from the spine's, then the strips past the last rib."""
    if len(firsts) == 0:
        raise ValueError("seoul_roof_deck: lobe %d has no first family rib to lay its runs by" % k)
    f = lattice.focus(shell, k)
    spine = geom.unit2((shell.root[0] - f[0], shell.root[1] - f[1]))
    dirs = [spine] + [geom.unit2((ln.b[0] - ln.a[0], ln.b[1] - ln.a[1])) for ln in firsts]
    margin = dims.RIB_W
    out = []
    for j in range(len(dirs) - 1):
        d0, d1 = dirs[j], dirs[j + 1]
        axis = geom.unit2((d0[0] + d1[0], d0[1] + d1[1]))
        sides = (_side(f, d0, d1), _side(f, d1, d0))
        taper = max(abs(_cross2(axis, d0)), abs(_cross2(axis, d1)))
        out.append(Bay(k, PASS_FAN, j, f, axis, sides, taper, _bay_poly(lobe_cover, sides, margin)))
    last = dirs[-1]
    beyond = _side(f, last, (-dirs[-2][0], -dirs[-2][1])).m   # away from the rib before it
    reach = max([_dot2(beyond, (p[0] - f[0], p[1] - f[1])) for p, _ in lobe_cover] + [0.0])
    pitch = dims.RIB_PITCH
    for i in range(math.ceil(reach / pitch)):
        near, far = _along(f, beyond, i * pitch), _along(f, beyond, (i + 1) * pitch)
        sides = (Face2(beyond, near), Face2((-beyond[0], -beyond[1]), far))
        poly = _bay_poly(lobe_cover, sides, margin)
        if len(poly) >= 3:
            out.append(Bay(k, PASS_STRIP, i, _along(f, beyond, (i + 0.5) * pitch), last, sides, 0.0, poly))
    return out
