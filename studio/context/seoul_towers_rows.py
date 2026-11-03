#!/usr/bin/env python3
"""The towers' geometry helpers (brief 42, s4) on top of s1's row writer (seoul_rows.RowWriter, from ctx.rows()).

Every row goes through the writer; this module only works out the centre, size and angles of parts the towers place
between points: members along an edge and triangles as wedge pairs. The transform is the writer's (rows.md "The exact
transform"): Size = (sx, sz, sy); CFrame = world(cx, cy, cz) * Kit.yaw(yaw) * Angles(0, 0, pitch) * Angles(roll, 0,
0); local X along sx, local Y along sz (up before tilt), local Z along sy (plan -y before yaw); a wedge's full-height
face at local +Z, its slope falling to the bottom edge at local -Z. Points are plan (x, y, z), z above the street.

API
    HouseIds(): ids for house-added objects. next(role) -> "house.skyscrapers.<role>.<nnn>", nnn from 001 per role
        (rows.md: house-added objects' sourceId). One per section run, passed to the towers' modules with the writer.
    axes(yaw, pitch, roll) -> (X, Y, Z): a part's local axes as plan unit vectors.
    angles(x_axis, y_axis) -> (yaw, pitch, roll): the angles putting local X along x_axis and local Y along y_axis
        (made square to x_axis first).
    member(rows, p0, p1, w, d, *, finish, meta=0, flags="", model, centre=None, up=None, extend=0) -> Parts index:
        a box on the line p0-p1 (centred on it), extend past each end; sy = w across, sz = d deep. Its depth axis
        (local Y) points away from `centre` (a plan (x, y): radially out from that vertical axis), else along `up` (a
        plan vector), else plan +z, each taken square to the member.
    triangle(rows, a, b, c, thickness, *, finish, meta=0, flags="", model, inside=None) -> [wedge, wedge]: the
        triangle abc as two wedges, split at the foot of the altitude onto its longest side. With `inside` (a plan
        point), the slab lies on that side of the triangle's plane with its other face on the plane; else it is
        centred on the plane. Raises when a half would have a side under MIN_LEG (a near-right or degenerate
        triangle), so a caller's count of two wedges a triangle always holds.
    right_triangle(rows, corner, a, b, thickness, *, finish, meta=0, flags="", model, inside=None) -> wedge: the
        triangle with its right angle at `corner` and legs to a and b, as one wedge (local Y along corner -> a, local
        Z along b -> corner), thickness and `inside` as triangle's. Raises when a leg is under MIN_LEG or the legs
        aren't square within RIGHT_TOL.

The suite: python3 studio/context/tests/seoul_towers_rows_test.py
"""
import math

GROUP = "skyscrapers"            # the archive's parent_group for the towers (Meta.group)
HOUSE_PREFIX = "house"           # rows.md: a house-added object's sourceId is house.<archive group>.<role>.<nnn>
HOUSE_DIGITS = 3                 # <nnn>: three digits, as the archive's own ids
MIN_LEG = 1e-2                   # studs: a wedge side shorter than this is degenerate (the tables keep 3 places)
UNIT_EPS = 1e-3                  # studs: a vector shorter than this has no direction (survives the exported
                                 # tables' 3-place rounding, so the Luau reads the same limit)
UP = (0.0, 0.0, 1.0)             # plan +z, a member's default depth direction
RIGHT_TOL = 1e-6                 # right_triangle: the legs' unit vectors' dot product at most this (square)


class HouseIds:
    """Sequential sourceIds for house-added objects, per role."""

    def __init__(self):
        self._n = {}

    def next(self, role):
        if not isinstance(role, str) or role == "":
            raise ValueError("seoul_towers_rows.HouseIds: role must be a non-empty string, got %r" % (role,))
        n = self._n.get(role, 0) + 1
        self._n[role] = n
        return "%s.%s.%s.%0*d" % (HOUSE_PREFIX, GROUP, role, HOUSE_DIGITS, n)


# ---------------------------------------------------------------------------------------------------- vectors
def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def scale(a, k):
    return (a[0] * k, a[1] * k, a[2] * k)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def length(a):
    return math.sqrt(dot(a, a))


def unit(a, what="unit"):
    n = length(a)
    if n < UNIT_EPS:
        raise ValueError("seoul_towers_rows.%s: a zero-length direction" % what)
    return scale(a, 1 / n)


def _turn(local, yaw, pitch, roll):
    """A local offset (X along sx, Y along sz, Z along sy) turned as the writer's CFrame turns it, as a plan offset:
    roll about local X, then pitch about Z, then yaw about Y (Roblox's right-handed matrices), world (x, y, z) read
    back as plan (x, -z, y) (Kit.world)."""
    x, y, z = local
    c, s = math.cos(math.radians(roll)), math.sin(math.radians(roll))
    y, z = y * c - z * s, y * s + z * c
    c, s = math.cos(math.radians(pitch)), math.sin(math.radians(pitch))
    x, y = x * c - y * s, x * s + y * c
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    x, z = x * c + z * s, -x * s + z * c
    return (x, -z, y)


def axes(yaw, pitch, roll):
    return tuple(_turn(e, yaw, pitch, roll) for e in ((1, 0, 0), (0, 1, 0), (0, 0, 1)))


def angles(x_axis, y_axis):
    x = unit(x_axis, "angles")
    y = unit(sub(y_axis, scale(x, dot(y_axis, x))), "angles")
    yaw = math.degrees(math.atan2(x[1], x[0]))
    pitch = math.degrees(math.asin(max(-1.0, min(1.0, x[2]))))
    _, y0, z0 = axes(yaw, pitch, 0)
    roll = math.degrees(math.atan2(dot(y, z0), dot(y, y0)))
    return yaw, pitch, roll


# ---------------------------------------------------------------------------------------------------- parts
def member(rows, p0, p1, w, d, *, finish, meta=0, flags="", model, centre=None, up=None, extend=0):
    along = sub(p1, p0)
    x = unit(along, "member")
    mid = scale(add(p0, p1), 0.5)
    if centre is not None:
        hint = (mid[0] - centre[0], mid[1] - centre[1], 0.0)
    elif up is not None:
        hint = tuple(up)
    else:
        hint = UP
    if length(sub(hint, scale(x, dot(hint, x)))) < UNIT_EPS:
        raise ValueError("seoul_towers_rows.member: the depth hint runs along the member")
    yaw, pitch, roll = angles(x, hint)
    return rows.box(mid[0], mid[1], mid[2], length(along) + 2 * extend, w, d, yaw, pitch, roll,
                    finish=finish, meta=meta, flags=flags, model=model)


def triangle(rows, a, b, c, thickness, *, finish, meta=0, flags="", model, inside=None):
    pts = [tuple(a), tuple(b), tuple(c)]
    sides = [length(sub(pts[(i + 2) % 3], pts[(i + 1) % 3])) for i in range(3)]
    i = sides.index(max(sides))
    apex, b, c = pts[i], pts[(i + 1) % 3], pts[(i + 2) % 3]
    base = unit(sub(c, b), "triangle")
    foot = add(b, scale(base, dot(sub(apex, b), base)))
    y = sub(apex, foot)
    h = length(y)
    if h < MIN_LEG:
        raise ValueError("seoul_towers_rows.triangle: a degenerate triangle %r" % (pts,))
    y = scale(y, 1 / h)
    normal = unit(cross(base, y), "triangle")
    shift = _shift(foot, normal, thickness, inside)
    halves = []
    for end in (b, c):
        z = sub(foot, end)
        dz = length(z)
        if dz < MIN_LEG:
            raise ValueError("seoul_towers_rows.triangle: a near-right triangle %r (a half under MIN_LEG)" % (pts,))
        halves.append((scale(z, 1 / dz), dz))
    return [_wedge(rows, foot, y, h, z, dz, thickness, shift, finish, meta, flags, model) for z, dz in halves]


def right_triangle(rows, corner, a, b, thickness, *, finish, meta=0, flags="", model, inside=None):
    corner, a, b = tuple(corner), tuple(a), tuple(b)
    y, z = sub(a, corner), sub(corner, b)
    h, dz = length(y), length(z)
    if h < MIN_LEG or dz < MIN_LEG:
        raise ValueError("seoul_towers_rows.right_triangle: a leg under MIN_LEG %r" % ((corner, a, b),))
    y, z = scale(y, 1 / h), scale(z, 1 / dz)
    if abs(dot(y, z)) > RIGHT_TOL:
        raise ValueError("seoul_towers_rows.right_triangle: the legs aren't square %r" % ((corner, a, b),))
    shift = _shift(corner, unit(cross(y, z), "right_triangle"), thickness, inside)
    return _wedge(rows, corner, y, h, z, dz, thickness, shift, finish, meta, flags, model)


def _shift(on_plane, normal, thickness, inside):
    """The offset that puts a slab on the `inside` side of its plane (none without one)."""
    if inside is None:
        return (0.0, 0.0, 0.0)
    side = 1 if dot(sub(inside, on_plane), normal) > 0 else -1
    return scale(normal, side * thickness / 2)


def _wedge(rows, corner, y, h, z, dz, thickness, shift, finish, meta, flags, model):
    """One wedge with its right angle at `corner`: local Y (unit y) up the h leg, local Z (unit z) from the dz leg's
    far end to the corner, local X = Y x Z (a proper rotation; Kit.world's plan mapping keeps handedness)."""
    centre = add(add(add(corner, scale(y, h / 2)), scale(z, -dz / 2)), shift)
    yaw, pitch, roll = angles(cross(y, z), y)
    return rows.wedge(centre[0], centre[1], centre[2], thickness, dz, h, yaw, pitch, roll,
                      finish=finish, meta=meta, flags=flags, model=model)
