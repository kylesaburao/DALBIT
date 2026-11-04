#!/usr/bin/env python3
"""Kit.Joint.plan in Python (brief 42, s4; answer 98: the terrace's guard "built through the Kit joint helper"): the
house's joint planner (studio/build/Kit.luau, Joint.plan, phase 5j) ported line for line for the towers' rows, which
the Seoul builder turns into parts from s1's writer and so can't call Kit.run. A run of linear members of one section
through its points: each member sized from point to point, every corner resolved by Kit's one rule, so members meet
flush and studio/gates/joints.luau reads them as Kit.run's. Pure Python: no rows until emit().

API (plan studs, plan z up)
    plan(points, section, closed=False, start=None, finish=None, corner=BUTT, through=IN) -> [Piece]: Joint.plan.
        section: {ACROSS: thickness in plan, Z0, Z1: the height band} for a level run (points (x, y)), or {ACROSS:
        width in the run's plane, DEPTH: size along its normal, NORMAL: the plane's normal (optional when the run
        turns)} for a run in any plane (points (x, y, z) on the centre line). start / finish: None or FREE (stop on
        the point), {EXTEND: d} (run past it by d) or {ABUT: width, ALONG: direction} (stop on the near face of a
        through member that wide, centred on the point and running along that direction; at an angle a wedge fills
        the far side; {ABUT: 0, ALONG: UP} is a plumb cut). corner: BUTT, BLOCK or MITRE at right angles (every
        other turn is mitred); through: IN or OUT, which member runs through a butt corner.
    Piece: {SHAPE: BLOCK_SHAPE | WEDGE_SHAPE, ROLE: MEMBER | CORNER, INDEX, CENTRE, X, Y, Z (unit axes, Roblox's
        part axes in plan space), SIZE (X, Y, Z)}; a wedge's right angle at its local bottom back (-Y / 2, +Z / 2)
    emit(rows, pieces, **kw) -> [row index]: the pieces as s1's writer's boxes and wedges (finish, meta, flags, model
        in kw)
    JOINT_TOL: Kit.Detail.JOINT_TOL, read from Kit's source

The suite: python3 studio/context/tests/seoul_towers_terrace_test.py
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_stadium_checks as SC  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

JOINT_TOL = SC.kit_detail("JOINT_TOL")
UP = (0.0, 0.0, 1.0)            # Kit.Joint.UP: plan up

# ---------------------------------------------------------------------------------------------------- names
ACROSS, DEPTH, NORMAL, Z0, Z1 = "across", "depth", "normal", "z0", "z1"       # a section's fields
FREE, EXTEND, ABUT, ALONG = "free", "extend", "abut", "along"                 # an end's spec
BUTT, BLOCK, MITRE, IN, OUT = "butt", "block", "mitre", "in", "out"           # corner rules
SHAPE, ROLE, INDEX, CENTRE, X, Y, Z, SIZE = "shape", "role", "index", "centre", "x", "y", "z", "size"
BLOCK_SHAPE, WEDGE_SHAPE, MEMBER, CORNER = "Block", "Wedge", "member", "corner"


def _add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def _sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _mul(a, s):
    return (a[0] * s, a[1] * s, a[2] * s)


def _dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _len(a):
    return math.sqrt(_dot(a, a))


def _unit(a):
    n = _len(a)
    if n < JOINT_TOL * JOINT_TOL:
        raise ValueError("seoul_towers_terrace_joint: a zero-length direction")
    return _mul(a, 1 / n)


def _across(a, u):
    """The unit direction of a across u (a less its component along the unit u)."""
    return _unit(_sub(a, _mul(u, _dot(a, u))))


def _piece(shape, role, index, centre, x, y, size):
    return {SHAPE: shape, ROLE: role, INDEX: index, CENTRE: centre, X: x, Y: y, Z: _cross(x, y), SIZE: size}


def _end_offset(spec, pt, u, hw, normal, depth, where, add_wedge):
    """An open run's end offset along its outward direction u from its point pt (positive runs past the point); an
    angled abutment also adds its wedge through add_wedge(centre, x, y, size)."""
    if spec is None or spec == FREE:
        return 0.0
    if EXTEND in spec:
        return spec[EXTEND]
    if ABUT not in spec:
        raise ValueError(f"seoul_towers_terrace_joint: unknown end at the {where}")
    acr = _unit(spec[ALONG])
    if abs(_dot(acr, normal)) * spec[ABUT] > JOINT_TOL:
        raise ValueError(f"seoul_towers_terrace_joint: the member abutted at the {where} is not in the run's plane")
    cos_a, sin_a = abs(_dot(u, acr)), _len(_cross(u, acr))
    if sin_a * hw <= JOINT_TOL:
        raise ValueError(f"seoul_towers_terrace_joint: the {where} end runs along the member it abuts")
    offset = -(spec[ABUT] / 2 + hw * cos_a) / sin_a
    nu = _across(_mul(u, -1), acr)
    m = _cross(normal, u)
    side = _dot(m, nu)
    if abs(side) * 2 * hw > JOINT_TOL:
        m_far = _mul(m, 1 if side > 0 else -1)
        length = 2 * hw * cos_a / sin_a
        e = _add(pt, _mul(u, offset))
        y = _mul(m_far, -1)
        z = _mul(u, -1)
        add_wedge(_add(e, _mul(u, length / 2)), _cross(y, z), y, (depth, 2 * hw, length))
    return offset


def _normal_of(segs, closed, hw, normal):
    if normal is not None:
        return _unit(normal)
    best, out = 0.0, None
    ns = len(segs)
    for i in range(ns if closed else ns - 1):
        c = _cross(segs[i]["dir"], segs[(i + 1) % ns]["dir"])
        if _len(c) > best:
            best, out = _len(c), c
    if out is not None and best * hw > JOINT_TOL:
        out = _unit(out)
        for c in (_dot(out, UP), out[0], out[1]):   # one sign whichever way the run is drawn: up, +x, +y
            if abs(c) > JOINT_TOL:
                return _mul(out, -1) if c < 0 else out
        return out
    if abs(_dot(segs[0]["dir"], UP)) * segs[0]["len"] > JOINT_TOL:
        raise ValueError("seoul_towers_terrace_joint: a straight run off the level needs section NORMAL")
    return UP


def _segments(pts, closed):
    n = len(pts)
    segs = []
    for i in range(n if closed else n - 1):
        a, b = pts[i], pts[(i + 1) % n]
        d = _sub(b, a)
        length = _len(d)
        if length <= JOINT_TOL:
            raise ValueError(f"seoul_towers_terrace_joint: points {i + 1} and {(i + 1) % n + 1} coincide")
        segs.append(dict(frm=a, to=b, dir=_mul(d, 1 / length), len=length, s0=0.0, s1=0.0))
    return segs


def _corners(pts, segs, closed, hw, w, depth, normal, corner, through):
    out = []

    def mitre(v, p, sin, sout, e):
        a, b = sin["dir"], sout["dir"]
        sin["s1"], sout["s0"] = -e, -e
        i_in, i_out = _across(b, a), _across(_mul(a, -1), b)
        out.append(_piece(WEDGE_SHAPE, CORNER, v, p, _cross(i_in, _mul(a, -1)), i_in, (depth, w, 2 * e)))
        out.append(_piece(WEDGE_SHAPE, CORNER, v, p, _cross(i_out, b), i_out, (depth, w, 2 * e)))

    n, ns = len(pts), len(segs)
    for v in range(0 if closed else 1, n if closed else n - 1):
        sin, sout, p = segs[(v - 1) % ns], segs[v], pts[v]
        a, b = sin["dir"], sout["dir"]
        c, s = _dot(a, b), _len(_cross(a, b))
        if hw * s <= JOINT_TOL * (1 + c):
            continue                                   # straight on: both ends square on the point
        if abs(c) * w <= JOINT_TOL * s:                # a right angle
            if corner == BUTT:
                sin["s1"], sout["s0"] = (hw, -hw) if through == IN else (-hw, hw)
            elif corner == BLOCK:
                sin["s1"], sout["s0"] = -hw, -hw
                out.append(_piece(BLOCK_SHAPE, CORNER, v, p, a, normal, (w, depth, w)))
            elif corner == MITRE:
                mitre(v, p, sin, sout, hw)
            else:
                raise ValueError(f"seoul_towers_terrace_joint: unknown corner rule {corner}")
            continue
        if 1 + c <= JOINT_TOL:
            raise ValueError(f"seoul_towers_terrace_joint: the run turns back on itself at point {v + 1}")
        mitre(v, p, sin, sout, hw * s / (1 + c))       # the mitre's reach past the inner corner: hw tan(turn / 2)
    return out


def plan(points, section, closed=False, start=None, finish=None, corner=BUTT, through=IN):
    if Z0 in section:
        zc = (section[Z0] + section[Z1]) / 2
        pts = [(p[0], p[1], zc) for p in points]
        depth, normal = section[Z1] - section[Z0], UP
    else:
        pts = [tuple(p) for p in points]
        depth, normal = section.get(DEPTH), section.get(NORMAL)
    w = section.get(ACROSS)
    if w is None or w <= 0 or depth is None or depth <= 0:
        raise ValueError("seoul_towers_terrace_joint: the section needs across and depth (or z0 < z1)")
    hw = w / 2
    if len(pts) < (3 if closed else 2):
        raise ValueError("seoul_towers_terrace_joint: too few points")
    segs = _segments(pts, closed)
    normal = _normal_of(segs, closed, hw, normal)
    for i, g in enumerate(segs):
        if abs(_dot(g["dir"], normal)) * g["len"] > JOINT_TOL:
            raise ValueError(f"seoul_towers_terrace_joint: segment {i + 1} leaves the run's plane")
    corners = _corners(pts, segs, closed, hw, w, depth, normal, corner, through)
    if closed:
        if start is not None or finish is not None:
            raise ValueError("seoul_towers_terrace_joint: a closed run has no ends")
    else:
        def wedge_at(index):
            return lambda centre, x, y, size: corners.append(_piece(WEDGE_SHAPE, CORNER, index, centre, x, y, size))

        segs[0]["s0"] = _end_offset(start, pts[0], _mul(segs[0]["dir"], -1), hw, normal, depth, "start",
                                    wedge_at(0))
        segs[-1]["s1"] = _end_offset(finish, pts[-1], segs[-1]["dir"], hw, normal, depth, "finish",
                                     wedge_at(len(pts) - 1))
    pieces = []
    for i, g in enumerate(segs):
        length = g["len"] + g["s0"] + g["s1"]
        if length <= JOINT_TOL:
            raise ValueError(f"seoul_towers_terrace_joint: member {i + 1} is shorter than its corner trims")
        centre = _add(_mul(_add(g["frm"], g["to"]), 0.5), _mul(g["dir"], (g["s1"] - g["s0"]) / 2))
        pieces.append(_piece(BLOCK_SHAPE, MEMBER, i, centre, g["dir"], normal, (length, depth, w)))
    return pieces + corners


def emit(rows, pieces, **kw):
    """The pieces as boxes and wedges through s1's writer: Roblox's X, Y, Z sizes as its sx, sz, sy."""
    out = []
    for p in pieces:
        yaw, pitch, roll = TR.angles(p[X], p[Y])
        c, s = p[CENTRE], p[SIZE]
        make = rows.wedge if p[SHAPE] == WEDGE_SHAPE else rows.box
        out.append(make(c[0], c[1], c[2], s[0], s[2], s[1], yaw, pitch, roll, **kw))
    return out
