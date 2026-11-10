"""The stadium roof's three main spines (brief 42, answers 123, 127, 139 and 142; b1's section `Roof`), run by
seoul_roof.section in seoul_roof.MODULES' order. The suite: python3 studio/context/tests/seoul_roof_spines_test.py

What it owns (one spine per tower, on seoul_roof.spine_curves' records; the rig's radial trusses become these spines)
- The centre line: the record's spring (on the tower's face, every tower's, brief 43 answer 10), level to the
  record's first point (the roof's edge, slot_w in from the face) and then the record's polyline up the shell to the
  stage's centre (answer 139), cut into bays: every record point is a panel point, and each record interval is split
  into ceil(length / PANEL_PITCH) equal bays. The spine stops HUB_R (plan) short of the stage's centre, on the hub.
- The section is the record's (w, h): w across (plan), h plumb, so the top lies on S (the deck line) and the underside
  on S less h wherever the record follows S. Every bay's pieces are plumb-cut at its panel points, so neighbouring bays
  meet flush on the vertical plane through their shared panel point whatever their pitch. Across the section, with
  c = dims.SPINE_CLAD:
    top flange      dark bronze steel (P:Fin) the full width, its top on the centre line plus h / 2, c deep
    oak cladding    pale oak (P:Oak) on both sides (c thick, between the flange and the soffit) and on the soffit (c
                    deep, the full width), per bay, stopping JOINT_W / 2 short of every inner panel point; the bronze
                    steel shows in that band (answer 123), with BOLTS_PER_SIDE brass bolt caps on each gusset there
                    and one on the bottom chord's underside either side of the point
    the core        a bronze steel truss girder inside the cladding (w - 2c by h - 2c): top and bottom chords (CHORD_H
                    plumb) along the centre line; at every inner panel point a gusset plate either side, from the
                    chords' sides out to the side face (GUSSET_T + c thick, flush with the oak) and filling the joint
                    band (JOINT_W long, plumb-cut like the rest), and a plumb vertical from chord to chord (its top and
                    bottom wedged to the chords' slope); and one web diagonal a bay, alternating (rising in odd bays,
                    falling in even), so the two diagonals at a panel point meet at its vertical, top or bottom
- The web (Kit.Joint.plan's angled T, DECISIONS 5j-2): every diagonal's centre line runs through a work point on each
  end's vertical's centre line (on the end plate's or hub's face at the spine's ends), set in from the vertical's end
  (the chord's face at the spine's ends) far enough that the diagonal's outer face, and so its end, stays clear of
  it: (DIAGONAL_D / 2 + COPLANAR_SET) / cos(pitch) plumb. The two diagonals at a panel point share its work point.
  Each diagonal stops square where its leading corner touches the vertical's side (or the plumb face), and one bronze
  wedge per end fills the rest of the angled cut to that face, so every web joint closes on the vertical.
- The spring end: a square end plate (END_PLATE_T thick, the record's section) whose outer face lies plumb on the
  spring's bearing face, centred on the spring (b3's shoe receives it; roof_springs' section), then, where the roof's
  edge lies further in, a bronze heel of the same section across the lit slot (answer 127), so the oak starts at the
  roof's edge.
- The crown node: a dark bronze hexagonal hub on the stage's centre, apothem HUB_R, three of its faces square to the
  spines' bearings (each spine's plumb end lies on one), its top on S at the crown and its foot HUB_DROP under the
  spines' soffits; under it a bronze boss with a brass medallion and HUB_BOLTS brass bolt caps round the boss: the
  lattice's node detail (answer 121) at the centre.

Where peers meet it
- s3's hangers (answer 139) hang from the soffit: hang_point(curve, s) is the point on the underside's centre line
  (the centre line's z less h / 2) at plan share s from the spring (0) to the stage's centre (1). The soffit is flat
  across the full width w; inside a joint band (JOINT_W about each inner panel point) the bottom chord's underside
  shows SPINE_CLAD higher.
- The ribs' tenons (answer 121) meet the side faces: the vertical planes w / 2 either side of the spine's plan line
  (oak along the bays, the gussets' bronze in each joint band, flush with it).
- b3's shoe receives the end plate: its outer face through the spring point, square to roof_springs' dir.

API
    build(w, shell, dims, curves=None) -> None: writes the spines through w (seoul_rows.RowWriter) from curves,
        seoul_roof.spine_curves' records (seoul_roof.section passes them); called without curves it prints a PENDING
        line and writes nothing.
    build_curves(w, shell, dims, curves) -> Built: writes them and returns the layouts and the rows by piece.
    checks(ctx, tables, shell, dims) -> [(passed, message)]: on the Roof tables' spine rows, or while they hold none on
        a build from seoul_roof.spine_curves(ctx): the centre on the records within Kit.Detail.JOINT_TOL, the end
        plates on the springs, the members flush at every panel point and on the hub, the hub inside dims.HUB_CLEAR,
        no coplanar overlap or interpenetration among the spines' parts or against the roof's other parts, every model
        within the core's CHUNK, and the clearance over the rig's rings, its members and the show's fixtures.
    hang_point(curve, s) -> (x, y, z); layout(curve, root, clad) -> Spine: the pure layout (centre line and bays);
    bay_pieces(sp, bay), piece_solids(sp, piece): a bay's plumb-cut pieces and their boxes and wedges;
    work_points(sp) -> [(t, z)]: the web's work points; vertical_solids(sp, t), diagonal_solids(sp, bay, points): the
        web's parts.
"""
from __future__ import annotations

import importlib
import math
import os
import sys
from typing import Any, NamedTuple, Optional, Sequence

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import seoul_roof as roof  # noqa: E402
import seoul_roof_fit as fit  # noqa: E402
import seoul_roof_geom as geom  # noqa: E402
import seoul_roof_pieces as roof_pieces  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium as stadium  # noqa: E402
import seoul_stadium_checks as house  # noqa: E402
import seoul_stadium_parts as parts  # noqa: E402

Point2 = tuple[float, float]
Point3 = tuple[float, float, float]
TZ = tuple[float, float]        # a point in a spine's (t, z) profile plane
Check = tuple[bool, str]
INFO = True

# --- the house's tolerances (Kit.Detail) ---------------------------------------------------------------------------
JOINT_TOL = house.kit_detail("JOINT_TOL")
COPLANAR_SET = house.kit_detail("COPLANAR_SET")
COPLANAR_TOL = house.COPLANAR_TOL

# --- the spine's members (studs; answers 123 and 127) --------------------------------------------------------------
PANEL_PITCH = 9.0         # a record interval is cut into bays at most this long (plan): the verticals' pitch
MIN_BAY = 2.0             # no bay shorter than this (plan): a record point this close to an end fails the layout
JOINT_W = 1.0             # the bronze band about each inner panel point, between two bays' oak (plan)
END_PLATE_T = 0.5         # the end plate on the spring's bearing face (plan, along the spine)
CHORD_H = 1.6             # each chord's plumb depth
GUSSET_T = 0.25           # the steel between the chords' sides and the oak (a gusset is this plus SPINE_CLAD thick)
VERTICAL_W = 0.8          # a vertical's width along the spine (plan)
DIAGONAL_D = 0.8          # a diagonal's depth square to its own line
BOLTS_PER_SIDE = 3        # brass bolt caps on each gusset in its joint band, in a plumb column
BOLT_SPREAD = 0.6         # the column's outer caps at this share of the core's half-depth from the centre line
SOFFIT_BOLT_AT = 0.25     # each this share of JOINT_W from the panel point
FIT_STEPS = 40            # passes settling the web's work points (each pass only moves them away from the chords)
SPINE_MODEL_BAYS = 16     # bays per model, so each spine's chunks stay within the core's CHUNK

# --- the crown node (answer 121's node detail at the centre) -------------------------------------------------------
HUB_R = 5.0               # the hexagonal hub's apothem: the spines stop this far (plan) from the stage's centre
HUB_FACES = 6
HUB_DROP = 2.0            # the hub's foot under the spines' soffits
HUB_BOSS_D, HUB_BOSS_H = 6.0, 1.2            # the bronze boss under the hub
HUB_MEDALLION_D, HUB_MEDALLION_H = 3.0, 0.3  # the brass medallion under the boss
HUB_BOLTS = 6             # brass bolt caps round the boss on the hub's underside, one under each face
HUB_BOLT_R = 4.0          # their radius about the centre (between the boss and the hub's faces)

# --- names (models, Meta) ------------------------------------------------------------------------------------------
MODEL_SPINE = "RoofSpine%s%02d"   # tower key, chunk number from 1
MODEL_CROWN = "RoofCrown"
GROUP = "roof"
PLACEMENT = "spine"
SPINE_ID = "house.roof.spine.%s.%03d"   # tower key, bay number from 1 (0: the spring end)
CROWN_ID = "house.roof.spine_crown.001"
END_BAY = 0
C_END_PLATE, C_HEEL, C_FLANGE = "spine_end_plate", "spine_heel", "spine_flange"
C_CHORD_TOP, C_CHORD_BOTTOM = "spine_chord_top", "spine_chord_bottom"
C_OAK_SIDE, C_OAK_SOFFIT = "spine_oak_side", "spine_oak_soffit"
C_GUSSET, C_VERTICAL, C_DIAGONAL, C_BOLT = "spine_gusset", "spine_vertical", "spine_diagonal", "spine_bolt_cap"
C_HUB, C_BOSS, C_MEDALLION, C_HUB_BOLT = "spine_hub", "spine_hub_boss", "spine_hub_medallion", "spine_hub_bolt_cap"
CONTINUOUS = (C_FLANGE, C_CHORD_TOP, C_CHORD_BOTTOM)   # the layers that meet flush at every panel point
CLAD = (C_OAK_SIDE, C_OAK_SOFFIT)
ENDS = (C_END_PLATE, C_HEEL)
COMPONENTS = (C_END_PLATE, C_HEEL, C_FLANGE, C_CHORD_TOP, C_CHORD_BOTTOM, C_OAK_SIDE, C_OAK_SOFFIT, C_GUSSET,
              C_VERTICAL, C_DIAGONAL, C_BOLT, C_HUB, C_BOSS, C_MEDALLION, C_HUB_BOLT)

# --- flags ---------------------------------------------------------------------------------------------------------
STEEL_FLAGS = rows.FLAG_STRUCTURAL
OAK_FLAGS = rows.FLAG_STRUCTURAL
TRIM_FLAGS = rows.FLAG_DECOR
EPS = 1e-9
WARN = "WARN"             # the line's head when a piece can't be written
META_SOURCE, META_COMPONENT = "source_id", "component"   # RowReader.meta's keys
META_FIELD = rows.FIELDS[rows.KEY_PARTS].index("meta")     # a decoded Parts row's meta and model columns
MODEL_FIELD = rows.FIELDS[rows.KEY_PARTS].index("model")
CURVE_CHECK_SAMPLES = 4   # points checked against the record inside each bay, besides its ends


def _palette(name: str) -> str:
    return rows.FINISH_PALETTE + name


# --------------------------------------------------------------------------------------------- the layout (pure)
class Frame(NamedTuple):
    """A spine's plan frame: its spring, the unit plan direction to the stage's centre and its left normal."""
    o: Point2
    u: Point2
    p: Point2

    def at(self, t: float, v: float, z: float) -> Point3:
        return (self.o[0] + t * self.u[0] + v * self.p[0], self.o[1] + t * self.u[1] + v * self.p[1], z)

    def along(self, xy: Sequence[float]) -> float:
        return (xy[0] - self.o[0]) * self.u[0] + (xy[1] - self.o[1]) * self.u[1]

    def off(self, xy: Sequence[float]) -> float:
        return (xy[0] - self.o[0]) * self.p[0] + (xy[1] - self.o[1]) * self.p[1]


class Section(NamedTuple):
    """The section's half-sizes: the outer faces (wh, hh), inside the cladding (wt, ht) and the chords' (wc)."""
    w: float
    h: float
    wh: float
    hh: float
    wt: float
    ht: float
    wc: float


class Piece(NamedTuple):
    """One plumb-cut piece: plan t0..t1 along the spine, v0..v1 across, z0..z1 plumb about the centre line."""
    component: str
    finish: str
    flags: str
    t0: float
    t1: float
    v0: float
    v1: float
    z0: float
    z1: float


class Bay(NamedTuple):
    index: int        # from 1 along the spine
    ta: float
    tb: float
    inner_a: bool     # whether its first panel point is an inner one (a joint band), not the spring end
    inner_b: bool     # and its last, not the hub


class Spine(NamedTuple):
    tower: str
    frame: Frame
    section: Section
    spring: Point3
    vertices: list[TZ]     # the centre line's (t, z) vertices: the spring, then the record's points
    t_edge: float          # the record's first point (the roof's edge, or the spring itself)
    t_first: float         # the first bay's start: the end plate's or the heel's inner face
    t_end: float           # the spine's end on the hub's face
    t_root: float
    bays: list[Bay]


def section_of(w: float, h: float, clad: float) -> Section:
    return Section(w, h, w / 2, h / 2, w / 2 - clad, h / 2 - clad, w / 2 - clad - GUSSET_T)


def centre(sp: Spine, t: float) -> float:
    """The centre line's z at plan t: level from the spring to the record's first point, then its polyline."""
    vs = sp.vertices
    if t <= vs[0][0]:
        return vs[0][1]
    for (t0, z0), (t1, z1) in zip(vs, vs[1:]):
        if t <= t1:
            return z0 + (z1 - z0) * (t - t0) / (t1 - t0)
    return vs[-1][1]


def _stations(vertices: list[TZ], t_first: float, t_end: float, tower: str) -> list[float]:
    inner = [t for t, _ in vertices if t_first + EPS < t < t_end - EPS]
    for t in inner:
        if t - t_first < MIN_BAY or t_end - t < MIN_BAY:
            raise ValueError("seoul_roof_spines: %s's record point at t %.3f lies within MIN_BAY of the spine's ends "
                             "(%.3f, %.3f)" % (tower, t, t_first, t_end))
    out = [t_first]
    for t in inner + [t_end]:
        a = out[-1]
        n = max(1, math.ceil((t - a) / PANEL_PITCH - EPS))
        out += [a + (t - a) * j / n for j in range(1, n + 1)]
    return out


def layout(curve: dict[str, Any], root: Sequence[float], clad: float) -> Spine:
    """One spine's pure layout from its seoul_roof.spine_curves record (module docstring)."""
    spring, pts, (w, h) = curve[roof.K_SPRING], curve[roof.K_POINTS], curve[roof.K_SECTION]
    u = geom.unit2((root[0] - spring[0], root[1] - spring[1]))
    frame = Frame((spring[0], spring[1]), u, (-u[1], u[0]))
    for p in pts:
        if abs(frame.off(p)) > JOINT_TOL:
            raise ValueError("seoul_roof_spines: %s's record point %r lies %.4f off the spring's line to the centre"
                             % (curve[roof.K_TOWER], p, frame.off(p)))
    vertices = [(0.0, float(spring[2]))]
    for p in pts:
        t = frame.along(p)
        if t > vertices[-1][0] + EPS:
            vertices.append((t, float(p[2])))
    t_edge, t_root = frame.along(pts[0]), frame.along(root)
    t_first = t_edge if t_edge > END_PLATE_T + EPS else END_PLATE_T
    t_end = t_root - HUB_R
    st = _stations(vertices, t_first, t_end, curve[roof.K_TOWER])
    bays = [Bay(k + 1, a, b, k > 0, k < len(st) - 2) for k, (a, b) in enumerate(zip(st, st[1:]))]
    return Spine(curve[roof.K_TOWER], frame, section_of(w, h, clad), (spring[0], spring[1], spring[2]), vertices,
                 t_edge, t_first, t_end, t_root, bays)


def hang_point(curve: dict[str, Any], s: float) -> Point3:
    """The underside's centre line at plan share s from the spring (0) to the stage's centre (1), the record's last
    point: the centre line's z less h / 2 (module docstring)."""
    root = curve[roof.K_POINTS][-1]
    sp = layout(curve, root, 0.0)
    t = sp.t_root * s
    return sp.frame.at(t, 0.0, centre(sp, t) - sp.section.h / 2)


def end_pieces(sp: Spine, fin: str) -> list[Piece]:
    s = sp.section
    out = [Piece(C_END_PLATE, fin, STEEL_FLAGS, 0.0, END_PLATE_T, -s.wh, s.wh, -s.hh, s.hh)]
    if sp.t_first > END_PLATE_T + EPS:
        out.append(Piece(C_HEEL, fin, STEEL_FLAGS, END_PLATE_T, sp.t_first, -s.wh, s.wh, -s.hh, s.hh))
    return out


def bay_pieces(sp: Spine, bay: Bay, fin: str, oak: str) -> list[Piece]:
    """The bay's plumb-cut layers: the flange and the chords end to end, the oak short of its joint bands, and the
    halves of the gussets at its inner panel points, filling the joint bands between its oak and the next bay's."""
    s = sp.section
    a = bay.ta + (JOINT_W / 2 if bay.inner_a else 0.0)
    b = bay.tb - (JOINT_W / 2 if bay.inner_b else 0.0)
    out = [
        Piece(C_FLANGE, fin, STEEL_FLAGS, bay.ta, bay.tb, -s.wh, s.wh, s.ht, s.hh),
        Piece(C_CHORD_TOP, fin, STEEL_FLAGS, bay.ta, bay.tb, -s.wc, s.wc, s.ht - CHORD_H, s.ht),
        Piece(C_CHORD_BOTTOM, fin, STEEL_FLAGS, bay.ta, bay.tb, -s.wc, s.wc, -s.ht, -s.ht + CHORD_H),
        Piece(C_OAK_SIDE, oak, OAK_FLAGS, a, b, s.wt, s.wh, -s.ht, s.ht),
        Piece(C_OAK_SIDE, oak, OAK_FLAGS, a, b, -s.wh, -s.wt, -s.ht, s.ht),
        Piece(C_OAK_SOFFIT, oak, OAK_FLAGS, a, b, -s.wh, s.wh, -s.hh, -s.ht),
    ]
    for inner, t0, t1 in ((bay.inner_a, bay.ta, a), (bay.inner_b, b, bay.tb)):
        if inner:
            out += [Piece(C_GUSSET, fin, STEEL_FLAGS, t0, t1, v0, v1, -s.ht, s.ht)
                    for v0, v1 in ((s.wc, s.wh), (-s.wh, -s.wc))]
    return out


# --------------------------------------------------------------------------------------------- parts in the frame
class Solid(NamedTuple):
    """A part to write: its shape and its row's (cx, cy, cz, sx, sy, sz, yaw, pitch, roll)."""
    shape: str
    args: tuple[float, ...]


def _sub3(a: Sequence[float], b: Sequence[float]) -> Point3:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _cross3(a: Sequence[float], b: Sequence[float]) -> Point3:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _norm3(a: Sequence[float]) -> float:
    return math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2])


def _unit3(a: Sequence[float]) -> Point3:
    n = _norm3(a)
    return (a[0] / n, a[1] / n, a[2] / n)


def _world(p: Sequence[float]) -> Point3:
    """A plan vector (x, y, z) in Roblox's world axes (x, z, -y), the rows' transform."""
    return (p[0], p[2], -p[1])


def _angles(xw: Point3, yw: Point3) -> tuple[float, float, float]:
    """(yaw, pitch, roll) in degrees of the rows' CFrame yaw * Rz(pitch) * Rx(roll) whose local X and Y are the world
    unit vectors xw and yw."""
    pitch = math.asin(max(-1.0, min(1.0, xw[1])))
    yaw = math.atan2(-xw[2], xw[0])
    cy, sy, cp, sp = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
    a = (yw[0] * cy - yw[2] * sy, yw[1], yw[0] * sy + yw[2] * cy)     # Ry(yaw)^T yw
    b = (a[0] * cp + a[1] * sp, -a[0] * sp + a[1] * cp, a[2])         # Rz(pitch)^T a
    return math.degrees(yaw), math.degrees(pitch), math.degrees(math.atan2(b[2], b[1]))


def box_solid(c: Point3, axis: Point3, up: Point3, sx: float, sy: float, sz: float) -> Solid:
    """A box centred on plan point c, sx along the plan vector axis, sz along up (square to it), sy across."""
    yaw, pitch, roll = _angles(_unit3(_world(axis)), _unit3(_world(up)))
    return Solid(rows.SHAPE_BOX, (c[0], c[1], c[2], sx, sy, sz, yaw, pitch, roll))


def wedge_solid(c: Point3, a: Point3, b: Point3, thick: float) -> Solid:
    """A wedge whose profile is the right triangle c, a, b (right angle at c; plan points mid-thickness), extruded
    thick square to it: its full-height face along c-a, its foot along c-b (seoul_rows' wedge)."""
    ca, cb = _sub3(a, c), _sub3(b, c)
    yw = _unit3(_world(ca))
    zw = _unit3(_world((-cb[0], -cb[1], -cb[2])))
    yaw, pitch, roll = _angles(_cross3(yw, zw), yw)
    mid = (c[0] + (ca[0] + cb[0]) / 2, c[1] + (ca[1] + cb[1]) / 2, c[2] + (ca[2] + cb[2]) / 2)
    return Solid(rows.SHAPE_WEDGE, (mid[0], mid[1], mid[2], thick, _norm3(cb), _norm3(ca), yaw, pitch, roll))


def _tri(sp: Spine, v: float, thick: float, c: TZ, a: TZ, b: TZ) -> Optional[Solid]:
    """A profile triangle (right angle at c) as a wedge, or None when a leg is under COPLANAR_TOL (the piece's end then
    lies within the tolerance of plumb)."""
    if min(math.dist(c, a), math.dist(c, b)) < COPLANAR_TOL:
        return None
    f = sp.frame
    return wedge_solid(f.at(c[0], v, c[1]), f.at(a[0], v, a[1]), f.at(b[0], v, b[1]), thick)


def _pitched(sp: Spine, pc: Piece, bl: TZ, tl: TZ, br: TZ, tr: TZ) -> tuple[Solid, list[tuple[TZ, TZ, TZ]]]:
    """A box along the slope through one corner of each plumb end, and the two right triangles left at the ends."""
    f, run, rise = sp.frame, br[0] - bl[0], br[1] - bl[1]
    th = math.atan2(rise, run)
    d = (pc.z1 - pc.z0) * math.cos(th)
    n = (-math.sin(th) * d, math.cos(th) * d)
    if rise >= 0:
        k0, k1 = (tl[0] - n[0], tl[1] - n[1]), (br[0] + n[0], br[1] + n[1])
        quad, tris = (k0, br, k1, tl), [(k0, tl, bl), (k1, br, tr)]
    else:
        k0, k1 = (bl[0] + n[0], bl[1] + n[1]), (tr[0] - n[0], tr[1] - n[1])
        quad, tris = (bl, k1, tr, k0), [(k0, bl, tl), (k1, tr, br)]
    mid = ((quad[0][0] + quad[2][0]) / 2, (quad[0][1] + quad[2][1]) / 2)
    axis = (f.u[0] * math.cos(th), f.u[1] * math.cos(th), math.sin(th))
    up = (-f.u[0] * math.sin(th), -f.u[1] * math.sin(th), math.cos(th))
    v = (pc.v0 + pc.v1) / 2
    box = box_solid(f.at(mid[0], v, mid[1]), axis, up, math.dist(quad[0], quad[1]), pc.v1 - pc.v0, d)
    return box, tris


def _plumb(sp: Spine, pc: Piece, bl: TZ, tl: TZ, br: TZ, tr: TZ) -> tuple[Solid, list[tuple[TZ, TZ, TZ]]]:
    """A plumb box over the plumb ends' common height, and the two right triangles under and over the slope."""
    f, rise = sp.frame, br[1] - bl[1]
    if rise >= 0:
        lo, hi = br[1], tl[1]
        tris = [((tr[0], tl[1]), tr, tl), ((bl[0], br[1]), bl, br)]
    else:
        lo, hi = bl[1], tr[1]
        tris = [((tl[0], tr[1]), tl, tr), ((br[0], bl[1]), br, bl)]
    v = (pc.v0 + pc.v1) / 2
    box = box_solid(f.at((bl[0] + br[0]) / 2, v, (lo + hi) / 2), (f.u[0], f.u[1], 0.0), (0.0, 0.0, 1.0),
                    br[0] - bl[0], pc.v1 - pc.v0, hi - lo)
    return box, tris


def piece_solids(sp: Spine, pc: Piece) -> list[Solid]:
    """The piece as a box and up to two wedges filling its plumb ends: the box along the slope while the piece is
    longer than its section's shear, else plumb with the wedges under and over the slope."""
    c0, c1 = centre(sp, pc.t0), centre(sp, pc.t1)
    bl, tl, br, tr = (pc.t0, c0 + pc.z0), (pc.t0, c0 + pc.z1), (pc.t1, c1 + pc.z0), (pc.t1, c1 + pc.z1)
    th = math.atan2(br[1] - bl[1], br[0] - bl[0])
    if pc.t1 - pc.t0 > (pc.z1 - pc.z0) * abs(math.sin(th) * math.cos(th)) + EPS:
        box, tris = _pitched(sp, pc, bl, tl, br, tr)
    else:
        box, tris = _plumb(sp, pc, bl, tl, br, tr)
    out = [box]
    for c, a, b in tris:
        got = _tri(sp, (pc.v0 + pc.v1) / 2, pc.v1 - pc.v0, c, a, b)
        if got is not None:
            out.append(got)
    return out


# --------------------------------------------------------------------------------------------- the web
class Node(NamedTuple):
    """A diagonal end's node: t its work point's line (a vertical's centre line, or the plumb face at a spine end),
    hv the vertical's half-width (0 at a spine end), top whether the diagonals meet it under the top chord, edge the
    plumb z it is set in from (the vertical's end, or the chord's face at a spine end)."""
    t: float
    hv: float
    top: bool
    edge: float


def _web_half(sp: Spine) -> float:
    """The web's half-width across: inside the chords' sides by COPLANAR_SET."""
    return sp.section.wc - COPLANAR_SET


def _kinked_line(face: Any, t: float, hv: float, sign: float) -> tuple[float, float]:
    """The z at t - hv and t + hv of a straight line on the near side (sign 1: under, -1: over) of a chord face
    (face(t) -> z) that may turn at t: through the turn at the mean slope when it bends away (so the line touches
    it there), else through the face at both ends."""
    z0, zt, z1 = face(t - hv), face(t), face(t + hv)
    sl, sr = (zt - z0) / hv, (z1 - zt) / hv
    if sign * (sr - sl) >= -EPS:
        s = (sl + sr) / 2
        return zt - s * hv, zt + s * hv
    return z0, z1


def _vertical_ends(sp: Spine, t: float) -> tuple[TZ, TZ, TZ, TZ]:
    """The vertical's profile corners at an inner panel point, (bl, tl, br, tr): its plumb sides VERTICAL_W apart,
    its top and bottom on the chords' faces (straight, on the near side where the centre line turns at t)."""
    hv, chord = VERTICAL_W / 2, sp.section.ht - CHORD_H
    tl, tr = _kinked_line(lambda x: centre(sp, x) + chord, t, hv, 1.0)
    bl, br = _kinked_line(lambda x: centre(sp, x) - chord, t, hv, -1.0)
    return (t - hv, bl), (t - hv, tl), (t + hv, br), (t + hv, tr)


def vertical_solids(sp: Spine, t: float) -> list[Solid]:
    """The plumb vertical at an inner panel point, chord to chord: a plumb box over its sides' common height and a
    wedge to each chord's slope."""
    bl, tl, br, tr = _vertical_ends(sp, t)
    lo, hi = max(bl[1], br[1]), min(tl[1], tr[1])
    f, thick = sp.frame, 2 * _web_half(sp)
    out = [box_solid(f.at(t, 0.0, (lo + hi) / 2), (f.u[0], f.u[1], 0.0), (0.0, 0.0, 1.0), VERTICAL_W, thick, hi - lo)]
    high, low = (tl, tr) if tl[1] > tr[1] else (tr, tl)
    deep, shallow = (bl, br) if bl[1] < br[1] else (br, bl)
    for c, a, b in (((high[0], hi), high, low), ((deep[0], lo), deep, shallow)):
        got = _tri(sp, 0.0, thick, c, a, b)
        if got is not None:
            out.append(got)
    return out


def _nodes(sp: Spine) -> list[Node]:
    """Each panel point's node in order, the spine's ends included: a top node where an odd bay ends (its diagonal
    rises into it), else a bottom one."""
    chord, out = sp.section.ht - CHORD_H, []
    stations = [sp.bays[0].ta] + [b.tb for b in sp.bays]
    for k, t in enumerate(stations):
        top = k % 2 == 1
        if 0 < k < len(stations) - 1:
            bl, tl, br, tr = _vertical_ends(sp, t)
            edge = min(tl[1], tr[1]) if top else max(bl[1], br[1])
            out.append(Node(t, VERTICAL_W / 2, top, edge))
        else:
            out.append(Node(t, 0.0, top, centre(sp, t) + (chord if top else -chord)))
    return out


def _pitch(a: TZ, b: TZ) -> float:
    return math.atan2(b[1] - a[1], b[0] - a[0])


def work_points(sp: Spine) -> list[TZ]:
    """The web's work points, one a node (module docstring): each set in from its node's edge by the plumb depth
    (DIAGONAL_D / 2 + COPLANAR_SET) / cos(pitch) of the steeper diagonal it carries. Starting at the edges and moving
    only away from them, every pass leaves each diagonal shallower, so each point clears both of its diagonals."""
    nodes = _nodes(sp)
    sign = [-1.0 if n.top else 1.0 for n in nodes]
    clear = DIAGONAL_D / 2 + COPLANAR_SET
    zs = [n.edge + sg * clear for n, sg in zip(nodes, sign)]
    for _ in range(FIT_STEPS):
        pts = [(n.t, z) for n, z in zip(nodes, zs)]
        cos_ = [abs(math.cos(_pitch(a, b))) for a, b in zip(pts, pts[1:])]
        steep = [min(cos_[max(k - 1, 0):k + 1]) for k in range(len(nodes))]
        nxt = [n.edge + sg * clear / c for n, sg, c in zip(nodes, sign, steep)]
        moved = [min(z, x) if n.top else max(z, x) for n, z, x in zip(nodes, zs, nxt)]
        if all(abs(x - z) <= EPS for x, z in zip(moved, zs)):
            break
        zs = moved
    return [(n.t, z) for n, z in zip(nodes, zs)]


def _diagonal_end(p: TZ, d: TZ, face: float, hw: float) -> tuple[float, tuple[TZ, TZ, TZ]]:
    """Where a diagonal (centre line p + s d, half-depth hw) stops square on the plumb face at t = face, ahead along d:
    s of its end, and the wedge's profile (its right angle at the end's trailing corner, then the leading corner on the
    face, then the trailing face's point on the face)."""
    n = (-d[1], d[0])
    hits = [((face - p[0] - k * hw * n[0]) / d[0], k) for k in (1.0, -1.0)]
    (s_end, lead), (s_far, _) = min(hits), max(hits)

    def at(s: float, k: float) -> TZ:
        return (p[0] + s * d[0] + k * hw * n[0], p[1] + s * d[1] + k * hw * n[1])

    return s_end, (at(s_end, -lead), at(s_end, lead), at(s_far, -lead))


def diagonal_solids(sp: Spine, bay: Bay, points: list[TZ]) -> list[Solid]:
    """The bay's diagonal through its two work points (points: work_points(sp), one per panel point in order), cut
    square on its ends' plumb faces (the verticals' sides, or the end plate's and hub's faces), with one wedge an end
    filling the cut to the face; [] (with a warning) when the bay is too short for it."""
    a, b = points[bay.index - 1], points[bay.index]
    nodes = _nodes(sp)
    fa, fb = a[0] + nodes[bay.index - 1].hv, b[0] - nodes[bay.index].hv
    th, run = _pitch(a, b), math.dist(a, b)
    d = (math.cos(th), math.sin(th))
    hw = DIAGONAL_D / 2
    back, tri0 = _diagonal_end(b, (-d[0], -d[1]), fa, hw)
    ahead, tri1 = _diagonal_end(a, d, fb, hw)
    s0 = run - back
    length = ahead - s0
    if length <= COPLANAR_TOL:
        print("%s seoul_roof_spines: %s bay %d is too short for its web diagonal (%.3f studs between its cuts); "
              "none written" % (WARN, sp.tower, bay.index, length))
        return []
    f = sp.frame
    mid = (a[0] + d[0] * (s0 + ahead) / 2, a[1] + d[1] * (s0 + ahead) / 2)
    axis = (f.u[0] * d[0], f.u[1] * d[0], d[1])
    up = (-f.u[0] * d[1], -f.u[1] * d[1], d[0])
    out = [box_solid(f.at(mid[0], 0.0, mid[1]), axis, up, length, 2 * _web_half(sp), DIAGONAL_D)]
    for c, x, y in (tri0, tri1):
        got = _tri(sp, 0.0, 2 * _web_half(sp), c, x, y)
        if got is not None:
            out.append(got)
    return out


def bolt_points(sp: Spine, t: float, bays: tuple[Bay, Bay]) -> list[tuple[Point3, Point3]]:
    """The bolt caps at an inner panel point: (base on its face, unit plan direction out of the face): a plumb column
    on each gusset, and one on the bottom chord's underside in each of the two bays (bays: the one before, the one
    after)."""
    f, s = sp.frame, sp.section
    c = centre(sp, t)
    out = []
    for side in (1.0, -1.0):
        for k in range(BOLTS_PER_SIDE):
            q = BOLT_SPREAD * (2 * k / (BOLTS_PER_SIDE - 1) - 1) if BOLTS_PER_SIDE > 1 else 0.0
            out.append((f.at(t, side * s.wh, c + q * s.ht), (side * f.p[0], side * f.p[1], 0.0)))
    for bay, sign in zip(bays, (-1.0, 1.0)):
        tb = t + sign * SOFFIT_BOLT_AT * JOINT_W
        th = math.atan2(centre(sp, bay.tb) - centre(sp, bay.ta), bay.tb - bay.ta)
        down = (f.u[0] * math.sin(th), f.u[1] * math.sin(th), -math.cos(th))
        out.append((f.at(tb, 0.0, centre(sp, tb) - s.ht), down))
    return out


# --------------------------------------------------------------------------------------------- writing
class Built(NamedTuple):
    spines: list[Spine]
    rows_of: dict[tuple[str, int, str], list[int]]   # (tower, bay, component) -> Parts indices
    models: dict[str, int]                           # model name -> Models index
    hub: list[int]


class _Out:
    """The writer and what it has written, by piece and by model."""

    def __init__(self, w: Any):
        self.w = w
        self.rows_of: dict[tuple[str, int, str], list[int]] = {}
        self.models: dict[str, int] = {}

    def model(self, name: str) -> int:
        if name not in self.models:
            self.models[name] = self.w.model(name, stream=rows.STREAM_ATOMIC)
        return self.models[name]

    def solid(self, key: tuple[str, int, str], source: str, sol: Solid, finish: str, flags: str, model: int) -> int:
        meta = self.w.meta(source, GROUP, key[2], PLACEMENT)
        make = self.w.box if sol.shape == rows.SHAPE_BOX else self.w.wedge
        i = make(*sol.args, finish=finish, meta=meta, flags=flags, model=model)
        self.rows_of.setdefault(key, []).append(i)
        return i

    def cap(self, key: tuple[str, int, str], source: str, base: Point3, out: Point3, d: float, h: float, finish: str,
            flags: str, model: int) -> int:
        meta = self.w.meta(source, GROUP, key[2], PLACEMENT)
        tip = (base[0] + out[0] * h, base[1] + out[1] * h, base[2] + out[2] * h)
        i = self.w.member(*base, *tip, d, d, shape=rows.SHAPE_CYL, finish=finish, meta=meta, flags=flags, model=model)
        self.rows_of.setdefault(key, []).append(i)
        return i


def _write_spine(o: _Out, sp: Spine, dims: Any) -> None:
    fin, oak, brass = _palette(dims.BRONZE), _palette(dims.OAK), _palette(dims.BRASS)
    first = o.model(MODEL_SPINE % (sp.tower, 1))
    points = work_points(sp)
    for pc in end_pieces(sp, fin):
        for sol in piece_solids(sp, pc):
            o.solid((sp.tower, END_BAY, pc.component), SPINE_ID % (sp.tower, END_BAY), sol, pc.finish, pc.flags, first)
    for k, bay in enumerate(sp.bays):
        model = o.model(MODEL_SPINE % (sp.tower, k // SPINE_MODEL_BAYS + 1))
        src = SPINE_ID % (sp.tower, bay.index)
        for pc in bay_pieces(sp, bay, fin, oak):
            for sol in piece_solids(sp, pc):
                o.solid((sp.tower, bay.index, pc.component), src, sol, pc.finish, pc.flags, model)
        for sol in diagonal_solids(sp, bay, points):
            o.solid((sp.tower, bay.index, C_DIAGONAL), src, sol, fin, STEEL_FLAGS, model)
        if bay.inner_b:
            for sol in vertical_solids(sp, bay.tb):
                o.solid((sp.tower, bay.index, C_VERTICAL), src, sol, fin, STEEL_FLAGS, model)
            for base, out in bolt_points(sp, bay.tb, (bay, sp.bays[k + 1])):
                o.cap((sp.tower, bay.index, C_BOLT), src, base, out, dims.BOLT_CAP_D, dims.BOLT_CAP_H, brass,
                      TRIM_FLAGS, model)


def hub_corners(root: Sequence[float], bearing: float) -> list[Point2]:
    """The hub's hexagon, CCW: its faces square to bearing + k 60 degrees at HUB_R."""
    r = HUB_R / math.cos(math.pi / HUB_FACES)
    return [(root[0] + r * math.cos(bearing + math.pi / HUB_FACES * (2 * k + 1)),
             root[1] + r * math.sin(bearing + math.pi / HUB_FACES * (2 * k + 1))) for k in range(HUB_FACES)]


def _write_hub(o: _Out, shell: Any, spines: list[Spine], dims: Any) -> list[int]:
    fin, brass = _palette(dims.BRONZE), _palette(dims.BRASS)
    root = shell.root
    sp0 = spines[0]
    bearing = math.atan2(-sp0.frame.u[1], -sp0.frame.u[0])
    z1 = shell.height(root[0], root[1])
    z0 = min(centre(sp, sp.t_end) - sp.section.hh for sp in spines) - HUB_DROP
    model = o.model(MODEL_CROWN)
    meta = o.w.meta(CROWN_ID, GROUP, C_HUB, PLACEMENT)
    hexagon = hub_corners(root, bearing)
    half = HUB_FACES // 2
    out: list[int] = []
    for quad in (hexagon[:half + 1], hexagon[half:] + hexagon[:1]):
        out += parts.prism(o.w, quad, z0, z1, finish=fin, meta=meta, flags=STEEL_FLAGS, model=model)
    o.rows_of[(MODEL_CROWN, END_BAY, C_HUB)] = list(out)
    down = (0.0, 0.0, -1.0)
    key = (MODEL_CROWN, END_BAY, C_BOSS)
    out.append(o.cap(key, CROWN_ID, (root[0], root[1], z0), down, HUB_BOSS_D, HUB_BOSS_H, fin, STEEL_FLAGS, model))
    key = (MODEL_CROWN, END_BAY, C_MEDALLION)
    out.append(o.cap(key, CROWN_ID, (root[0], root[1], z0 - HUB_BOSS_H), down, HUB_MEDALLION_D, HUB_MEDALLION_H, brass,
                     TRIM_FLAGS, model))
    for k in range(HUB_BOLTS):
        a = bearing + 2 * math.pi * k / HUB_BOLTS
        base = (root[0] + HUB_BOLT_R * math.cos(a), root[1] + HUB_BOLT_R * math.sin(a), z0)
        out.append(o.cap((MODEL_CROWN, END_BAY, C_HUB_BOLT), CROWN_ID, base, down, dims.BOLT_CAP_D, dims.BOLT_CAP_H,
                         brass, TRIM_FLAGS, model))
    return out


def layouts(shell: Any, dims: Any, curves: Sequence[dict[str, Any]]) -> list[Spine]:
    return [layout(c, shell.root, dims.SPINE_CLAD) for c in curves]


def build_curves(w: Any, shell: Any, dims: Any, curves: Sequence[dict[str, Any]]) -> Built:
    spines = layouts(shell, dims, curves)
    o = _Out(w)
    for sp in spines:
        _write_spine(o, sp, dims)
    hub = _write_hub(o, shell, spines, dims)
    return Built(spines, o.rows_of, o.models, hub)


def build(w: Any, shell: Any, dims: Any, curves: Optional[Sequence[dict[str, Any]]] = None) -> None:
    if curves is None:
        print("%s seoul_roof_spines: build was called without spine curves; no spine part written"
              % stadium.PENDING)
        return None
    build_curves(w, shell, dims, curves)
    return None


# --------------------------------------------------------------------------------------------- checks
class Rowset(NamedTuple):
    """The parts a check reads: every row, which are the spines', and each spine part's (tower, bay, component)."""
    parts: list[Sequence[Any]]
    mine: list[int]                          # 0-based indices into parts
    key: dict[int, tuple[str, int, str]]
    model_names: dict[int, str]              # Parts row model -> its name


def _source_key(source: str, component: str) -> Optional[tuple[str, int, str]]:
    if source == CROWN_ID:
        return (MODEL_CROWN, END_BAY, component)
    head = SPINE_ID.split("%")[0]
    if not source.startswith(head):
        return None
    tower, num = source[len(head):].rsplit(".", 1)
    return (tower, int(num), component)


def rowset_of(tables: dict[str, Any]) -> Rowset:
    """The Roof tables' parts, the spines' picked out by their Meta (group, placement and component)."""
    if len(tables) == 0 or rows.KEY_PARTS not in tables:
        return Rowset([], [], {}, {})
    rd = rows.reader(tables)
    dec = rd.decoded()
    names = {i + 1: m[0] for i, m in enumerate(dec.get(rows.KEY_MODELS, []))}
    out = Rowset(list(dec[rows.KEY_PARTS]), [], {}, names)
    for i, row in enumerate(out.parts):
        if row[META_FIELD] == 0:
            continue
        m = rd.meta(row[META_FIELD])
        if m["group"] == GROUP and m["placement"] == PLACEMENT and m[META_COMPONENT] in COMPONENTS:
            key = _source_key(m[META_SOURCE], m[META_COMPONENT])
            if key is not None:
                out.mine.append(i)
                out.key[i] = key
    return out


def _by_key(rs: Rowset) -> dict[tuple[str, int, str], list[int]]:
    out: dict[tuple[str, int, str], list[int]] = {}
    for i in rs.mine:
        out.setdefault(rs.key[i], []).append(i)
    return out


def _record_z(curve: dict[str, Any], sp: Spine, t: float) -> Optional[float]:
    """The record polyline's z at plan t along the spine (its points by their own plan distance), None before it."""
    pts = curve[roof.K_POINTS]
    ts = [sp.frame.along(p) for p in pts]
    for (t0, p0), (t1, p1) in zip(zip(ts, pts), zip(ts[1:], pts[1:])):
        if t0 - EPS <= t <= t1 + EPS and t1 > t0:
            return p0[2] + (p1[2] - p0[2]) * (t - t0) / (t1 - t0)
    return None


def _centre_checks(curves: Sequence[dict[str, Any]], spines: list[Spine], rs: Rowset,
                   by: dict[tuple[str, int, str], list[int]]) -> list[Check]:
    """The built flange's top along each bay, less h / 2, against the record (and the spring's z before it)."""
    out = []
    for curve, sp in zip(curves, spines):
        worst = 0.0
        for bay in sp.bays:
            for j in range(CURVE_CHECK_SAMPLES + 2):
                t = bay.ta + (bay.tb - bay.ta) * j / (CURVE_CHECK_SAMPLES + 1)
                want = _record_z(curve, sp, t)
                want = sp.spring[2] if want is None else want
                got = _top_at(rs, by.get((sp.tower, bay.index, C_FLANGE), []), sp, t) - sp.section.hh
                worst = max(worst, abs(got - want))
        out.append((worst <= JOINT_TOL, "roof spine %s: centre on its spine_curves record within %.5f studs over %d "
                    "bays (at most %g)" % (sp.tower, worst, len(sp.bays), JOINT_TOL)))
    return out


def _corners(rs: Rowset, i: int) -> list[Point3]:
    return rows.corners(rs.parts[i])


def _top_at(rs: Rowset, idx: list[int], sp: Spine, t: float) -> float:
    """The highest point of the parts' top at plan t on the centre line: their corners' upper hull, interpolated."""
    best = -math.inf
    for i in idx:
        pts = sorted({(round(sp.frame.along(p), 9), p[2]) for p in _corners(rs, i)})
        lo, hi = pts[0][0], pts[-1][0]
        if not lo - JOINT_TOL <= t <= hi + JOINT_TOL:
            continue
        best = max(best, _upper(pts, t))
    return best


def _upper(pts: list[TZ], t: float) -> float:
    """The convex profile's top at t (its corners as (t, z)); a corner within JOINT_TOL of t counts as at t."""
    best = max((z for c, z in pts if abs(c - t) <= JOINT_TOL), default=-math.inf)
    for a in pts:
        for b in pts:
            if a[0] - EPS <= t <= b[0] + EPS:
                z = a[1] if b[0] - a[0] < EPS else a[1] + (b[1] - a[1]) * (t - a[0]) / (b[0] - a[0])
                best = max(best, z)
    return best


def _end_checks(spines: list[Spine], rs: Rowset, by: dict[tuple[str, int, str], list[int]]) -> list[Check]:
    out = []
    for sp in spines:
        pts = [p for i in by.get((sp.tower, END_BAY, C_END_PLATE), []) for p in _corners(rs, i)]
        face = [p for p in pts if abs(sp.frame.along(p)) <= JOINT_TOL]
        if len(face) == 0:
            out.append((False, "roof spine %s: no end plate face on its spring" % sp.tower))
            continue
        vs, zs = [sp.frame.off(p) for p in face], [p[2] for p in face]
        c = ((max(vs) + min(vs)) / 2, (max(zs) + min(zs)) / 2)
        off = math.hypot(c[0], c[1] - sp.spring[2])
        size = (max(vs) - min(vs), max(zs) - min(zs))
        ok = off <= JOINT_TOL and abs(size[0] - sp.section.w) <= JOINT_TOL and abs(size[1] - sp.section.h) <= JOINT_TOL
        out.append((ok, "roof spine %s: end plate's face on the spring, %.5f studs off it, %.3f x %.3f (the section "
                    "%.3f x %.3f)" % (sp.tower, off, size[0], size[1], sp.section.w, sp.section.h)))
    return out


def _ends_at(rs: Rowset, idx: list[int], sp: Spine, t: float) -> Optional[tuple[float, float, float, float]]:
    """(v0, v1, z0, z1) of the parts' corners on the plumb plane at plan t, or None when none lies there."""
    pts = [p for i in idx for p in _corners(rs, i) if abs(sp.frame.along(p) - t) <= JOINT_TOL]
    if len(pts) == 0:
        return None
    vs, zs = [sp.frame.off(p) for p in pts], [p[2] for p in pts]
    return min(vs), max(vs), min(zs), max(zs)


def _flush_checks(spines: list[Spine], rs: Rowset, by: dict[tuple[str, int, str], list[int]]) -> list[Check]:
    """Each continuous layer's plumb ends meet at every panel point (the end's pieces meet the first bay); each spine's
    end on the hub's face."""
    out = []
    for sp in spines:
        worst, where = 0.0, ""
        joints = [(END_BAY, sp.bays[0].index, sp.t_first)] + [(a.index, b.index, a.tb)
                                                              for a, b in zip(sp.bays, sp.bays[1:])]
        for left, right, t in joints:
            pairs = [(ENDS, CONTINUOUS + CLAD)] if left == END_BAY else [((c,), (c,)) for c in CONTINUOUS]
            for lc, rc in pairs:
                a = _ends_at(rs, [i for c in lc for i in by.get((sp.tower, left, c), [])], sp, t)
                b = _ends_at(rs, [i for c in rc for i in by.get((sp.tower, right, c), [])], sp, t)
                gap = math.inf if a is None or b is None else max(abs(x - y) for x, y in zip(a, b))
                if gap > worst:
                    worst, where = gap, "%s at t %.2f" % ("/".join(rc), t)
        out.append((worst <= JOINT_TOL, "roof spine %s: members flush at its %d panel points, worst %.5f studs%s (at "
                    "most %g)" % (sp.tower, len(joints), worst, "" if where == "" else " (" + where + ")", JOINT_TOL)))
    return out


def _hub_checks(spines: list[Spine], rs: Rowset, by: dict[tuple[str, int, str], list[int]]) -> list[Check]:
    hub = [p for i in by.get((MODEL_CROWN, END_BAY, C_HUB), []) for p in _corners(rs, i)]
    out = []
    for sp in spines:
        last = sp.bays[-1]
        ends = [p for c in CONTINUOUS + CLAD for i in by.get((sp.tower, last.index, c), [])
                for p in _corners(rs, i)]
        reach = max(sp.frame.along(p) for p in ends) if len(ends) > 0 else math.inf
        poke = min(sp.frame.along(p) for p in hub) if len(hub) > 0 else -math.inf
        ok = abs(reach - sp.t_end) <= JOINT_TOL and poke >= sp.t_end - JOINT_TOL
        out.append((ok, "roof spine %s: ends on the crown hub's face, %.5f studs off it; the hub %.5f studs past it "
                    "(at most %g)" % (sp.tower, abs(reach - sp.t_end), max(0.0, sp.t_end - poke), JOINT_TOL)))
    return out


def _hub_clear_check(dims: Any) -> Check:
    """The crown hub (its hexagon's corners and its boss) inside dims.HUB_CLEAR, the ribs' clearance round the root."""
    reach = max(HUB_R / math.cos(math.pi / HUB_FACES), HUB_BOSS_D / 2)
    return (reach <= dims.HUB_CLEAR, "roof spines: the crown hub reaches %.3f studs from the root, inside the ribs' "
            "clearance dims.HUB_CLEAR %g" % (reach, dims.HUB_CLEAR))


def _overlap_checks(rs: Rowset) -> list[Check]:
    mine = set(rs.mine)
    pick = list(rs.mine) + [i for i in range(len(rs.parts)) if i not in mine]
    sub = [rs.parts[i] for i in pick]
    out = []
    for name, fn in (("coplanar overlaps", house.coplanar), ("interpenetrations", house.solids)):
        found = fn(sub, rows.corners)
        bad = [(pick[a - 1], pick[b - 1], v) for a, b, v in found["offenders"]
               if pick[a - 1] in mine or pick[b - 1] in mine]
        listing = "; ".join("%s / %s %.4f" % (_label(rs, i), _label(rs, j), v) for i, j, v in bad[:4])
        out.append((len(bad) == 0, "roof spines: %d %s among %d spine parts and the roof's other %d (%s)" % (
            len(bad), name, len(mine), len(rs.parts) - len(mine), listing if listing != "" else "none")))
    return out


def _label(rs: Rowset, i: int) -> str:
    k = rs.key.get(i)
    return "row %d" % (i + 1) if k is None else "%s %d %s" % k


def _chunk_checks(rs: Rowset) -> list[Check]:
    import seoul_plan  # the core's CHUNK; loaded here so the module's import stays light
    counts: dict[str, int] = {}
    for i in rs.mine:
        name = rs.model_names.get(rs.parts[i][MODEL_FIELD], "")
        counts[name] = counts.get(name, 0) + 1
    big = [(n, c) for n, c in sorted(counts.items()) if c > seoul_plan.CHUNK]
    return [(len(big) == 0, "roof spines: %d models, the largest %d parts (at most %d)" % (
        len(counts), max(counts.values()) if len(counts) > 0 else 0, seoul_plan.CHUNK))]


def _prism(points: Sequence[Point3]) -> tuple[list[Point2], float, float]:
    return house.hull([(p[0], p[1]) for p in points]), min(p[2] for p in points), max(p[2] for p in points)


def _aabb_gap(a: Sequence[float], b: Sequence[float]) -> float:
    d = [max(0.0, a[k] - b[k + 3], b[k] - a[k + 3]) for k in range(3)]
    return math.sqrt(sum(x * x for x in d))


def _aabb(points: Sequence[Point3]) -> tuple[float, ...]:
    return tuple(min(p[k] for p in points) for k in range(3)) + tuple(max(p[k] for p in points) for k in range(3))


def _clear_checks(ctx: Any, rs: Rowset, dims: Any, shell: Any) -> list[Check]:
    """The spines over the rig's rings (dims.RING_CLEAR) and over every other rig member and show fixture
    (dims.FIXTURE_CLEAR), SKY GATE's beam 002 among them (brief 43 answer 10)."""
    mine = [(_corners(rs, i), i) for i in rs.mine]
    boxes = [(_aabb(c), c, i) for c, i in mine]
    production = ctx.tables.get(fit.PRODUCTION, {})
    out = []
    for ring in production.get(fit.RIG, {}).get(fit.RINGS, []):
        low = min((p[2] for c, _ in mine for p in c
                   if ring[fit.RING_IN] <= math.dist(p[:2], shell.root) <= ring[fit.RING_OUT]), default=math.inf)
        out.append((low - ring[fit.RING_TOP] >= dims.RING_CLEAR, "roof spines over ring %s: %.1f studs clear (at "
                    "least %g)" % (ring[fit.RING_ID], low - ring[fit.RING_TOP], dims.RING_CLEAR)))
    truss = importlib.import_module(roof.RIG_MODULE).ENVELOPE_TRUSS
    others = []
    for e in roof.rig_envelopes(ctx):
        if e[fit.E_ROLE] == truss or e[fit.E_ID] in dims.DROPPED_RIG:
            continue
        pts = [(x, y, e[fit.E_C][2] + sz * e[fit.E_S][2] / 2) for x, y in
               roof_pieces.rect_corners(e[fit.E_C][:2], e[fit.E_S][0], e[fit.E_S][1], e[fit.E_YAW]) for sz in (-1, 1)]
        others.append((e[fit.E_ID], pts))
    for f in production.get(fit.FIXTURES, []):
        p, size = f[fit.FX_POS], f[fit.FX_SIZE]
        r = math.sqrt(size[fit.X] ** 2 + size[fit.Y] ** 2 + size[fit.Z] ** 2) / 2
        others.append((f[fit.FX_ID], [(p[fit.X] + sx * r, p[fit.Y] + sy * r, p[fit.Z] + sz * r)
                                      for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]))
    worst = (math.inf, "", "")
    for name, pts in others:
        box, prism = _aabb(pts), _prism(pts)
        for b, c, i in boxes:
            if _aabb_gap(box, b) >= worst[0]:
                continue
            d = geom.prism_distance(prism, _prism(c))
            worst = min(worst, (d, name, _label(rs, i)))
    out.append((worst[0] >= dims.FIXTURE_CLEAR, "roof spines clear of the rig's members and the show's fixtures: least "
                "%s (at least %g)" % ("none" if worst[1] == "" else "%.1f studs, %s to %s" % worst,
                                      dims.FIXTURE_CLEAR)))
    return out


def checks(ctx: Any, tables: dict[str, Any], shell: Any, dims: Any) -> list[Check]:
    curves = roof.spine_curves(ctx)
    rs = rowset_of(tables)
    note: list[Check] = []
    if len(rs.mine) == 0:
        w = rows.RowWriter()
        build_curves(w, shell, dims, curves)
        fresh = rowset_of(w.tables())
        n = len(fresh.parts)
        rs = Rowset(fresh.parts + rs.parts, fresh.mine, fresh.key, fresh.model_names)
        note.append((INFO, "roof spines: the Roof tables hold no spine part (a section built without the spine "
                     "curves); checked on a build from spine_curves(ctx), %d parts" % n))
    spines = layouts(shell, dims, curves)
    by = _by_key(rs)
    return (note + _centre_checks(curves, spines, rs, by) + _end_checks(spines, rs, by)
            + _flush_checks(spines, rs, by) + _hub_checks(spines, rs, by) + [_hub_clear_check(dims)]
            + _chunk_checks(rs) + _overlap_checks(rs)
            + _clear_checks(ctx, rs, dims, shell))
