"""The stadium roof's edges module (brief 42, answers 119, 125, 126, 127; b1's section `Roof`), run by seoul_roof.section
in seoul_roof.MODULES' order. Plan studs, z above the street; the geometry is the Shell's (seoul_roof_geom), every
shared value seoul_roof_dims'; the values below are this module's own.
The suite: python3 studio/context/tests/seoul_roof_edges_test.py

What it owns
- RoofMouth<A><B> (one model per mouth, from seat k's tower A to the next, B): the mouth's deep edge beam (answer 125)
  on Shell.mouth(k, dims.EDGE_SAMPLES), its outer face on the mouth's edge line and its top on S at every station,
  dims.EDGE_W across and dims.EDGE_H deep (square to each length):
  - oak lengths (P:Oak), one per station gap, each a straight member between the stations' centres (the edge line
    offset EDGE_W / 2 inward, mitred; z S less half the depth over the cosine of the local pitch, so the top meets S);
  - at every station a reveal where the dark bronze steel core shows (P:Fin): each length stops pullback() short of
    the station, so the two never touch on any corner (the bend's half-angle), and a core block CORE_INSET inside the
    oak's faces fills the reveal along the bend's bisector, touching both lengths' end faces at most;
  - at each end, the spring (answer 127): a bronze end plate END_PLATE_T thick, square to the mouth's plan direction
    there (Shell.mouth_dir) with the full section, its end face's outer edge at the edge line's end (the tower edge's
    end, slot_w off the tower), its top on S; behind it the first oak length rises in the plate's own vertical plane,
    the two meeting on the plate's top inner edge, and two bronze wedges (the springer) fill the triangle between
    the plate's inner face and the length's end face exactly. end_frames() publishes these ends;
  - the warm steady light line under every length (answer 125, architecture light: no show tags): a P:Glow strip
    dims.EDGE_LIGHT_W by dims.EDGE_LIGHT_T on the length's underside, with a Kit.Light.Soffit light (LINE_LIGHT_KIND,
    facing down) on the strips nearest LIGHT_PITCH apart along the beam. The line runs unbroken through the stadium
    wall's top shoes (brief 56 item 41): each shoe straddles it, LINE_REVEAL clear (the wall's forks keep that);
  - the uplights on the oak underside (answer 126): a small bronze housing (UPLIGHT_W along, UPLIGHT_D out,
    UPLIGHT_H up) on the beam's inner face UPLIGHT_LIFT over its underside, about dims.UPLIGHT_PITCH apart along the
    beam (not on the two springing lengths), each with a Kit.Light.<dims.UPLIGHT_KIND> facing up; steady. With the
    wall's shoes on the beam there is one housing in each clear window between the shoes' reaches (LINE_REVEAL more
    each way; within the non-springing lengths' extent), at the nearest place on a length to the window's middle
    (brief 56 item 41, b2's answer; seoul_roof_edge_slides.windows and centred): each shoe stands where the radial at
    a pier bearing (WALL_DIMS' pier_bearings(), archive degrees, turned to plan by seoul_plan.PLAN_FROM_ARCHIVE about
    the shell's root) meets the beam's axis and reaches WALL_DIMS' SHOE_REACH_ALONG each way of it (the first and last
    shoe on a beam SHOE_END_REACH_ALONG). Without WALL_DIMS the housings stay at their lengths' middles.
- RoofTowerEdge<T> (one model per tower): the oak edge along the tower (answer 127), on Shell.tower_edge(i) (the roof's
  edge, slot_w off the tower: b3 builds the lit glass slot and the shoes there, not this module), level, its top on S
  (the seat's deck line), dims.TOWER_EDGE_W in from the edge and dims.TOWER_EDGE_H deep: a mitred quad per chord
  of the collinear-merged edge, clipped by the run's cut planes, each extruded as seoul_stadium_geom's exact strip
  fill (a box and its wedges, a sliver wedge under the coplanar tolerance left out), so neighbours share their
  mitre line. It runs from the mouths' end plates (cut on each
  plate's outer face plane) to the spine's oak sides less JOINT_REVEAL (half the curve's section width plus
  JOINT_REVEAL either side of the spine's line; SPINE_GAP without the curves), where the spine passes; uplights along
  its inner face as the mouths'. It stops COPLANAR_SET off a kit tower's fin faces (seoul_roof_fin_holes.Holes.trim:
  NEEDLE's fin, GUST's pilasters), a piece wholly inside left out.
- RoofSpineLights<T> (one model per spine, when the facade passes the spine curves): the uplights along each spine
  (answer 126; the spines module builds none), at (q + 1/2) L / n along its centre curve (seoul_roof.spine_curves),
  n = L / dims.UPLIGHT_PITCH rounded, a housing each side (SPINE_SIDES), its inner face on the spine's oak side (the
  vertical plane half the curve's section width off the spine's line, never crossing it), UPLIGHT_LIFT over the
  spine's underside (the curve less half its depth, square to the chord), facing up at the lattice beside it; a
  station entering a kit tower's fin is left out (a WARN line).

API (seoul_roof's module contract)
    build(w, shell, dims, curves=None) -> None: the rows above through w (the section's seoul_rows.RowWriter);
      curves are seoul_roof.spine_curves_of' records (without them the spines' uplights are left out, a PENDING line).
    checks(ctx, tables, shell, dims) -> [(passed, message)]: the module's lines, seoul_roof_edges_checks.checks'
      (its docstring lists them).
    plan(shell, dims, curves=None, shoes=None) -> Plan: the pure plan the build emits (mouths, tower edges, spine
      lights), shoes the wall's top shoes (seoul_roof_edge_slides.Shoes; None reads them from WALL_DIMS, wall_shoes());
      emit(w, shell, dims, curves=None, shoes=None) -> (Record, Plan); end_frames(shell, dims) -> [EndFrame] per mouth
      end, per tower in the shell's order (edge_l, edge_r: the springs' order); angles(x, y) -> the rows' (yaw, pitch,
      roll) for a part's local X and Y axes; wall_shoes() -> the wall's Shoes, NO_SHOES without WALL_DIMS.
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple, Optional, Sequence

import seoul_roof_edge_slides as slides
import seoul_roof_geom as geom
import seoul_roof_pieces as roof_pieces
from seoul_plan_luau import DIGITS   # the plan's decimal places: the gate reads the rows rounded to them
import seoul_roof_ribs_corner as corner   # the joints gate's corner measure: the light line's bends
import seoul_rows as rows
import seoul_stadium as stadium
import seoul_stadium_checks as schecks
import seoul_stadium_geom as sgeom

Vec = tuple[float, float, float]
Vec2 = tuple[float, float]
Check = tuple[bool, str]

# --- names ------------------------------------------------------------------------------------------------------------
GROUP = "roof"
HOUSE_ID = "house.roof.%s.%03d"
H_MOUTH, H_TOWER, H_SPINE = "mouth_edge", "tower_edge", "spine_light"
C_BEAM, C_CORE, C_END, C_SPRINGER = "edge_beam", "edge_core", "end_plate", "springer"
C_LINE, C_UPLIGHT, C_TOWER_EDGE = "light_line", "uplight", "tower_edge"
C_LINE_FILL = "light_fill"              # the glow wedges and pads at the light line's corner bends
MODEL_MOUTH = "RoofMouth%s%s"           # the two towers' keys
MODEL_TOWER = "RoofTowerEdge%s"
MODEL_SPINE = "RoofSpineLights%s"     # the uplights along a spine
MODEL_RETURN = "RoofReturn%s"           # the arrival mouth's return, by the key of the tower it lands on
H_RETURN = "return_edge"                # the return's house id role (seoul_roof_edges_return)
LINE_LIGHT_KIND = rows.LIGHT_KIT + "Soffit"   # Kit.Light.Soffit: a downward SurfaceLight, the drum's cove kind
LINE_LIGHT_FACE = "Bottom"                    # Enum.NormalId: the line lights the space under the mouth
UPLIGHT_FACE = "Top"                          # Enum.NormalId: the housing's top faces the oak underside
NO_COLOUR = ""                                # a kit light takes Kit.Light's colour
LOCKED = rows.FLAG_STRUCTURAL
GLOW_FLAGS = rows.FLAG_DECOR + rows.FLAG_NO_SHADOW
TRIM_FLAGS = rows.FLAG_DECOR
ROLE_EDGE_L, ROLE_EDGE_R = "edge_l", "edge_r"   # seoul_roof.ROLE_EDGE_L / ROLE_EDGE_R
ROLE_MEET = "meet"                      # a mouth's far end where it runs on into its return: a springer, no plate
K_TOWER, K_ROLE, K_POINT, K_DIR, K_SECTION = "tower", "role", "point", "dir", "section"   # roof_springs' keys
K_POINTS = "points"                     # spine_curves' centre points (with K_TOWER and K_SECTION)
SPINE_SIDES = (1.0, -1.0)               # an uplight each side of a spine, left then right of its run
DETAIL_COPLANAR_SET, DETAIL_JOINT_TOL, DETAIL_SECTION = "COPLANAR_SET", "JOINT_TOL", "JOINT_SECTION"
F_YAW, F_PITCH, F_SX, F_MODEL = "yaw", "pitch", "sx", "model"   # seoul_rows FIELDS of a Parts row
F_CENTRE = ("cx", "cy", "cz")
F_FINISH = "finish"
P_KIND, P_POINTS = "kind", "points"                   # seoul_stadium_geom's piece fields
P_X0, P_Y0, P_X1, P_Y1 = "x0", "y0", "x1", "y1"
LIGHT_PART, LIGHT_CLASS, TAG_PART = 0, 1, 0   # the decoded Lights and PartTags rows' columns
MODEL_NAME = 0                                # a decoded Models row's name column
WALL_DIMS = "seoul_stadium_wall_dims"         # w1's shared wall values (brief 56): the pier bearings and top shoes

# --- this module's values (studs) ---------------------------------------------------------------------------------
JOINT_REVEAL = 0.6        # the least gap between two oak lengths at a station, where the bronze core shows
CORE_INSET = 0.6          # the core block stands this far inside the oak's faces, each side
END_PLATE_T = 0.6         # the bronze end plate at each spring, along the beam
LIGHT_PITCH = 36.0        # a real line light about this often along a mouth (Kit.Light.Soffit's range overlaps it)
UPLIGHT_W, UPLIGHT_D, UPLIGHT_H = 1.2, 0.8, 1.0   # an uplight's bronze housing: along the beam, out from it, up
UPLIGHT_LIFT = 0.4        # the housing's foot over the beam's underside
SPINE_GAP = 3.0           # without the spine curves (end_frames' plan, a build without them) the tower edge stops this
                          # far either side of the spine's line; with them, half the curve's width plus JOINT_REVEAL
SOLVE_STEPS = 12          # fixed-point steps of a springing length's direction (converges far under JOINT_TOL)
CENTRE_STEPS = 4          # passes of the stations' heights over their lengths' pitches
COPLANAR_SET = schecks.kit_detail(DETAIL_COPLANAR_SET)
JOINT_TOL = schecks.kit_detail(DETAIL_JOINT_TOL)
JOINT_SECTION = schecks.kit_detail(DETAIL_SECTION)
LINE_PAD = COPLANAR_SET   # a bend's glow pad (seoul_roof_ribs_corner.pad) is this long and across
LINE_REVEAL = COPLANAR_SET   # the light line's end reveal: its ends stand this far in from the springing lengths'
                             # ends; a wall shoe keeps this off the line and a housing this off a shoe's reach
FIT_TOL = 1e-3            # studs: a position read back from the rows, or matched against a peer's
TOWER_CHORD_MIN = 2.0     # a construction parameter, a tower edge's shortest chord: a rounded corner's slivers join
                          # into chords this long, so no edge member is a sliver the eye reads as a crack
TOWER_CHORD_SHIFT = 0.4   # a construction parameter, the most a joined chord moves the tower edge's plan line off the
                          # chain (the director's limit), so the edge still follows the tower's glass
UP: Vec = (0.0, 0.0, 1.0)


# --------------------------------------------------------------------------------------------- vectors
def _add(a: Vec, b: Vec) -> Vec:
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def _sub(a: Vec, b: Vec) -> Vec:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _mul(a: Vec, k: float) -> Vec:
    return (a[0] * k, a[1] * k, a[2] * k)


def _dot(a: Vec, b: Vec) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _cross(a: Vec, b: Vec) -> Vec:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _unit(a: Vec) -> Vec:
    n = math.sqrt(_dot(a, a))
    return (a[0] / n, a[1] / n, a[2] / n)


def _flat(a: Sequence[float], z: float = 0.0) -> Vec:
    return (a[0], a[1], z)


def _left(d: Vec2) -> Vec2:
    return (-d[1], d[0])


def _up_of(u: Vec) -> Vec:
    """The member's local up (seoul_rows.member, roll 0): square to u in u's vertical plane."""
    rho = math.hypot(u[0], u[1])
    return (-u[2] * u[0] / rho, -u[2] * u[1] / rho, rho)


def _angle(a: Vec, b: Vec) -> float:
    return math.acos(max(-1.0, min(1.0, _dot(a, b))))


def angles(x: Vec, y: Vec) -> tuple[float, float, float]:
    """(yaw, pitch, roll) in degrees of the rows' transform (seoul_rows "The exact transform") whose local X and Y axes
    are the plan unit vectors x and y (square to each other)."""
    xw, yw = (x[0], x[2], -x[1]), (y[0], y[2], -y[1])
    pitch = math.asin(max(-1.0, min(1.0, xw[1])))
    yaw = math.atan2(-xw[2], xw[0])
    c, s = math.cos(yaw), math.sin(yaw)
    v = (c * yw[0] - s * yw[2], yw[1], s * yw[0] + c * yw[2])
    c, s = math.cos(pitch), math.sin(pitch)
    v = (c * v[0] + s * v[1], -s * v[0] + c * v[1], v[2])
    return math.degrees(yaw), math.degrees(pitch), math.degrees(math.atan2(v[2], v[1]))


# --------------------------------------------------------------------------------------------- the plan
class Wedge(NamedTuple):
    """A right-triangle prism: the right angle at r, its legs to u (local +Y) and f (local -Z), thick across."""
    r: Vec
    u: Vec
    f: Vec
    thick: float


class EndFrame(NamedTuple):
    """A beam's end at a spring: the end face's centre and plan direction (into the beam), the inward across, the
    end plate (axis ends), the springer's two wedges (none where the first length is level, a return's) and where the
    first oak length starts (axis). A meeting end (ROLE_MEET, seoul_roof_edges_return) is where a mouth runs on into
    its return: its face the level station there, its plate collapsed onto it (not built), its wedges the springer the
    mouth's last length rises from, short of the station by the station's reveal. An end cut skew to its beam (a
    return's on a member's face, seoul_roof_edges_return) carries the cut: its plate's plan polygon (from the beam's
    outer side along the cut to its inner side, then back along the plate's inner face) and the oak fill's between the
    plate and the length's square end, each over the beam's depth; its dir the cut's normal, its plate the cut's axis
    ends."""
    tower: str
    role: str
    face: Vec
    dir: Vec2
    inward: Vec2
    plate: tuple[Vec, Vec]
    wedges: tuple[Wedge, ...]
    start: Vec
    cut: tuple[tuple[Vec2, ...], tuple[Vec2, ...]] = ((), ())


class Joint(NamedTuple):
    at: Vec
    pull: float
    core: tuple[Vec, Vec]


class Mouth(NamedTuple):
    k: int
    name: str
    ends: tuple[EndFrame, EndFrame]
    lengths: list[tuple[Vec, Vec]]   # the oak lengths' axis ends, from seat k's end
    joints: list[Joint]              # the stations between lengths j and j + 1
    strips: list[tuple[Vec, Vec]]    # the light line under each length
    fills: list[Wedge]               # the glow wedges and pads closing the line's corner bends
    at: list[float]                  # each length's middle along the beam from seat k's end face
    lit: list[int]                   # the lengths whose strip carries a line light
    uplights: list[tuple[Vec, Vec]]  # the housings' axis ends
    length: float                    # along the beam's axis, end face to end face
    shoes: list[float]               # the wall's top shoes' centres along the axis from seat k's end face
                                     # (seoul_roof_edge_slides' measure), where the housings keep clear
    windows: list[tuple[float, float]]   # the clear windows between the shoes' reaches, a housing in each (none
                                         # without shoes)


class EdgeRun(NamedTuple):
    quads: list[list[Vec2]]          # convex plan pieces (mitred quads clipped by the run's cuts), CCW
    inner: list[tuple[Vec2, Vec2]]   # the run's inner face, chord by chord
    uplights: list[tuple[Vec2, float]]   # housing centre (plan) and yaw (degrees)


class TowerEdge(NamedTuple):
    i: int
    name: str
    z0: float
    z1: float
    runs: list[EdgeRun]
    gap: float                       # the run stops this far either side of the spine's line


class SpineLights(NamedTuple):
    i: int
    name: str
    housings: list[tuple[Vec, Vec]]   # the housings' axis ends, a pair (SPINE_SIDES) per station
    stations: int


class Plan(NamedTuple):
    mouths: list[Mouth]
    towers: list[TowerEdge]
    spines: list[SpineLights]         # empty when no spine curves are passed
    returns: list[Any]                # seoul_roof_edges_return.Return, one per mouth with a return


def _outer_r(dims: Any) -> float:
    """The farthest any of a length's parts stands from its axis (the oak's corner, or the strip's under it)."""
    return max(math.hypot(dims.EDGE_W / 2, dims.EDGE_H / 2),
               math.hypot(dims.EDGE_LIGHT_W / 2, dims.EDGE_H / 2 + dims.EDGE_LIGHT_T))


def _core_r(dims: Any) -> float:
    return math.hypot(dims.EDGE_W / 2 - CORE_INSET, dims.EDGE_H / 2 - CORE_INSET)


def pullback(phi: float, dims: Any) -> float:
    """How far a length stops short of a station where the axis bends by phi: past the bisector plane at every
    corner, and half the reveal more."""
    return _outer_r(dims) * math.tan(phi / 2) + JOINT_REVEAL / 2


def _mitre(normals: Sequence[Vec2], j: int) -> Vec2:
    a, b = normals[j - 1], normals[j]
    k = 1.0 + a[0] * b[0] + a[1] * b[1]
    return ((a[0] + b[0]) / k, (a[1] + b[1]) / k)


def _end(tower: str, role: str, p: Vec, d0: Vec2, ref: Vec2, nxt: Vec, dims: Any) -> tuple[EndFrame, Vec]:
    """A mouth's end at edge point p (on S), leaving along d0, toward station nxt; returns the frame and the station
    moved into the end's vertical plane (the springing length stays in it)."""
    w, h = dims.EDGE_W, dims.EDGE_H
    lf = _left(d0)
    inward = lf if lf[0] * ref[0] + lf[1] * ref[1] > 0 else (d0[1], -d0[0])
    face = (p[0] + inward[0] * w / 2, p[1] + inward[1] * w / 2, p[2] - h / 2)
    d3 = _flat(d0)
    s = _dot(_sub(_flat(nxt), _flat(face)), d3)
    station = (face[0] + d0[0] * s, face[1] + d0[1] * s, nxt[2])
    inner = _add(face, _mul(d3, END_PLATE_T))
    top = _add(inner, _mul(UP, h / 2))
    u = _unit(_sub(station, face))
    for _ in range(SOLVE_STEPS):
        u = _unit(_sub(station, _sub(top, _mul(_up_of(u), h / 2))))
    if u[2] <= 0:
        raise ValueError("seoul_roof_edges: %s %s's first length falls from its spring (pitch %.1f degrees)"
                         % (tower, role, math.degrees(math.asin(u[2]))))
    start = _sub(top, _mul(_up_of(u), h / 2))
    a, b = _sub(top, _mul(UP, h)), _sub(top, _mul(_up_of(u), h))
    m = _mul(_add(a, b), 0.5)
    wedges = (Wedge(m, top, a, w), Wedge(m, top, b, w))
    return EndFrame(tower, role, face, d0, inward, (face, inner), wedges, start), station


def _heights(pts: Sequence[Vec], plan_pts: Sequence[Vec2], ends: tuple[Vec, Vec], h: float) -> list[float]:
    """The stations' centre heights: S less half the depth over the cosine of the mean pitch of the two lengths."""
    n = len(pts) - 1
    z = [p[2] - h / 2 for p in pts]
    for _ in range(CENTRE_STEPS):
        axis = [ends[0]] + [_flat(plan_pts[j], z[j]) for j in range(1, n)] + [ends[1]]
        pitch = [math.atan2(b[2] - a[2], math.hypot(b[0] - a[0], b[1] - a[1])) for a, b in zip(axis, axis[1:])]
        for j in range(1, n):
            z[j] = pts[j][2] - h / 2 / math.cos((pitch[j - 1] + pitch[j]) / 2)
    return z


def _nearest(centres: Sequence[float], total: float, pitch: float, allowed: Sequence[int]) -> list[int]:
    """The allowed lengths nearest (q + 1/2) total / n along the beam, n = total / pitch rounded (at least one)."""
    n = max(1, round(total / pitch))
    out: list[int] = []
    for q in range(n):
        target = (q + 0.5) * total / n
        out.append(min((j for j in allowed if j not in out), key=lambda j: abs(centres[j] - target)))
    return sorted(out)


def _offset(shell: geom.Shell, k: int, dims: Any) -> tuple[list[Vec], list[Vec2], list[Vec2]]:
    """Mouth k's stations on S, the edge line's points offset EDGE_W / 2 inward (mitred; the ends left on the line)
    and each chord's inward normal (the stage lies left of the mouth's CCW run)."""
    pts = shell.mouth(k, dims.EDGE_SAMPLES)
    n = len(pts) - 1
    p2 = [(p[0], p[1]) for p in pts]
    normals = [_left(geom.unit2((p2[j + 1][0] - p2[j][0], p2[j + 1][1] - p2[j][1]))) for j in range(n)]
    off = list(p2)
    for j in range(1, n):
        mt = _mitre(normals, j)
        off[j] = (p2[j][0] + mt[0] * dims.EDGE_W / 2, p2[j][1] + mt[1] * dims.EDGE_W / 2)
    return pts, off, normals


def _joints(axis: Sequence[Vec], dims: Any) -> tuple[list[float], list[Joint]]:
    pulls, joints = [0.0] * len(axis), []
    for j in range(1, len(axis) - 1):
        da, db = _unit(_sub(axis[j], axis[j - 1])), _unit(_sub(axis[j + 1], axis[j]))
        phi = _angle(da, db)
        p = pullback(phi, dims)
        pulls[j] = p
        bis = _unit(_add(da, db))
        half = (p - _core_r(dims) * math.sin(phi / 2)) / math.cos(phi / 2)
        joints.append(Joint(axis[j], p, (_sub(axis[j], _mul(bis, half)), _add(axis[j], _mul(bis, half)))))
    return pulls, joints


def _mouth(shell: geom.Shell, k: int, dims: Any, shoes: slides.Shoes) -> Mouth:
    n_seats = len(shell.seats)
    a_key, b_key = shell.seats[k].key, shell.seats[(k + 1) % n_seats].key
    pts, off, normals = _offset(shell, k, dims)
    n = len(pts) - 1
    da, db = shell.mouth_dir(k, geom.LEFT), shell.mouth_dir((k + 1) % n_seats, geom.RIGHT)
    first, _ = _end(a_key, ROLE_EDGE_L, pts[0], da, normals[0], _flat(off[1], pts[1][2]), dims)
    last, _ = _end(b_key, ROLE_EDGE_R, pts[n], db, normals[n - 1], _flat(off[n - 1], pts[n - 1][2]), dims)
    z = _heights(pts, off, (first.face, last.face), dims.EDGE_H)
    first, s1 = _end(a_key, ROLE_EDGE_L, pts[0], da, normals[0], _flat(off[1], z[1]), dims)
    last, s2 = _end(b_key, ROLE_EDGE_R, pts[n], db, normals[n - 1], _flat(off[n - 1], z[n - 1]), dims)
    axis = [first.start, s1] + [_flat(off[j], z[j]) for j in range(2, n - 1)] + [s2, last.start]
    pulls, joints = _joints(axis, dims)
    lengths = []
    for j in range(len(axis) - 1):
        u = _unit(_sub(axis[j + 1], axis[j]))
        a, b = _add(axis[j], _mul(u, pulls[j])), _sub(axis[j + 1], _mul(u, pulls[j + 1]))
        lengths.append((a, b))
    strips, fills = _strips(axis, lengths, dims)
    run = slides.marks(axis)
    total = run[-1] + 2 * END_PLATE_T
    at = [END_PLATE_T + (run[j] + run[j + 1]) / 2 for j in range(len(lengths))]
    lit = _nearest(at, total, LIGHT_PITCH, range(len(lengths)))
    beam = [first.face] + axis + [last.face]   # the axis the wall's shoes sit on (seoul_roof_edge_slides)
    marks = slides.marks(beam)
    shoe_at = slides.crossings(shell.root, beam, marks, shoes.angles)
    gaps = slides.shoe_spans(shoe_at, shoes, LINE_REVEAL)
    name = MODEL_MOUTH % (a_key, b_key)
    ups, wins = _uplights(name, (beam, marks), lengths,
                          _nearest(at, total, dims.UPLIGHT_PITCH, range(1, len(lengths) - 1)), gaps, dims)
    return Mouth(k, name, (first, last), lengths, joints, strips, [wd for _, wd in fills], at, lit, ups, total, shoe_at,
                 wins)


def _uplights(name: str, beam: tuple[Sequence[Vec], Sequence[float]], lengths: Sequence[tuple[Vec, Vec]],
              picks: Sequence[int], gaps: Sequence[slides.Span],
              dims: Any) -> tuple[list[tuple[Vec, Vec]], list[slides.Span]]:
    """The housings and the clear windows: with the shoes' stretches (gaps) on the beam, one housing per window
    between them (seoul_roof_edge_slides.windows and centred, on a length but a springing one); without them, on the
    picked lengths' middles (seoul_roof_edge_slides.place)."""
    axis, marks = beam
    spans = {j: (slides.along(axis, marks, j + 1, lengths[j][0]), slides.along(axis, marks, j + 1, lengths[j][1]))
             for j in range(1, len(lengths) - 1)}
    wins = slides.windows(spans[1][0], spans[len(lengths) - 2][1], gaps) if len(gaps) > 0 else []
    got_all = (slides.centred(wins, spans, gaps, UPLIGHT_W / 2) if len(wins) > 0
               else slides.place(picks, spans, gaps, UPLIGHT_W / 2, LINE_REVEAL))
    out = []
    for n, got in enumerate(got_all):
        if got is None:
            raise ValueError("seoul_roof_edges: %s's uplight %d has no place on the beam clear of the wall's shoes"
                             % (name, n))
        out.append(_housing(lengths[got[0]], dims, got[1]))
    return out, wins


def _half(u: Vec, d: Vec, dims: Any) -> float:
    """A light strip along u: its section's half extent along the direction d (the member's frame, roll 0)."""
    up = _up_of(u)
    return dims.EDGE_LIGHT_W / 2 * abs(_dot(_cross(u, up), d)) + dims.EDGE_LIGHT_T / 2 * abs(_dot(up, d))


def _straight_on(a: Vec, b: Vec, dims: Any) -> bool:
    """Whether the joints gate reads two strips meeting at an angle as one straight run (Kit's joint lines: the
    section's half width in the bend's plane times the bend's sine within JOINT_TOL (1 + its cosine))."""
    nb = _cross(a, b)
    sn = math.sqrt(_dot(nb, nb))
    if sn < geom.EPS:
        return True
    n = _mul(nb, 1 / sn)
    h = max(_half(a, _cross(n, a), dims), _half(b, _cross(n, b), dims))
    return h * sn <= JOINT_TOL * (1 + abs(_dot(a, b)))


def _strip_box(ab: Sequence[Vec], dims: Any) -> corner.Box:
    """A light strip as the joints gate reads it (seoul_rows.member: roll 0, EDGE_LIGHT_W across, EDGE_LIGHT_T up)."""
    a, b = ab
    u = _unit(_sub(b, a))
    return corner.box(_mul(_add(a, b), 0.5), u, _up_of(u), math.dist(a, b), dims.EDGE_LIGHT_W, dims.EDGE_LIGHT_T)


def _strip_read(ab: Sequence[Vec], dims: Any) -> corner.Box:
    """A light strip as the plan holds it (written as _emit_mouth writes it, its numbers rounded), as the gate reads it."""
    a, b = ab
    w = rows.RowWriter()
    i = w.member(a[0], a[1], a[2], b[0], b[1], b[2], dims.EDGE_LIGHT_W, dims.EDGE_LIGHT_T,
                 finish=rows.FINISH_PALETTE + dims.GLOW, model=0)
    return corner.read(w.part(i), rows.corners, DIGITS)


def _as_wedge(shape: corner.Shape) -> Wedge:
    """A corner module wedge (centre, local X, local Y, size along X, Z, Y) as a right-triangle prism."""
    c, ex, ey, size = shape
    ez = _cross(ex, ey)
    r = _add(c, _add(_mul(ey, -size[2] / 2), _mul(ez, size[1] / 2)))
    return Wedge(r, _add(r, _mul(ey, size[2])), _sub(r, _mul(ez, size[1])), size[0])


def _strips(axis: Sequence[Vec], lengths: Sequence[tuple[Vec, Vec]], dims: Any) -> tuple[list[tuple[Vec, Vec]],
                                                                                         list[tuple[int, Wedge]]]:
    """The light line under the lengths, unbroken: at each station the strips' centre lines meet at one vertex, half
    the line's depth under both lengths (the two lengths' downward offsets mitred). Each strip stops where the joints
    gate reads its end met: on a bend it reads as straight on (_straight_on), on the bisector plane through the vertex,
    its nearest corner on the plane; on a corner bend, its end plane through the gate's inner corner
    (seoul_roof_ribs_corner.backs), so the two touch and never overlap, and a glow wedge closes the opening on the
    bend's outer side with glow pads where the gate's corner points stand off the strips (seoul_roof_ribs_corner.closers).
    The line's two ends stay under the end lengths' ends, LINE_REVEAL in. Each fill comes with its station's index."""
    d = (dims.EDGE_H + dims.EDGE_LIGHT_T) / 2
    us = [_unit(_sub(b, a)) for a, b in zip(axis, axis[1:])]
    ups = [_up_of(u) for u in us]
    verts = [_add(_sub(lengths[0][0], _mul(ups[0], d)), _mul(us[0], LINE_REVEAL))]
    for j in range(1, len(axis) - 1):
        verts.append(_sub(axis[j], _mul(_add(ups[j - 1], ups[j]), d / (1 + _dot(ups[j - 1], ups[j])))))
    verts.append(_sub(_sub(lengths[-1][1], _mul(ups[-1], d)), _mul(us[-1], LINE_REVEAL)))
    dirs = [_unit(_sub(b, a)) for a, b in zip(verts, verts[1:])]
    ends = [list(ab) for ab in zip(verts, verts[1:])]
    sec = (dims.EDGE_LIGHT_W, dims.EDGE_LIGHT_T)
    corners = []
    for j in range(1, len(verts) - 1):
        a, b, v = dirs[j - 1], dirs[j], verts[j]
        if _straight_on(a, b, dims):
            nb = _unit(_add(a, b))
            pa, pb = _half(a, nb, dims) / _dot(a, nb), _half(b, nb, dims) / _dot(b, nb)
        else:
            pa, pb = corner.backs(a, (_cross(a, _up_of(a)), _up_of(a)), math.dist(verts[j - 1], v),
                                  b, (_cross(b, _up_of(b)), _up_of(b)), math.dist(v, verts[j + 1]), *sec)
            corners.append(j)
        ends[j - 1][1], ends[j][0] = _sub(v, _mul(a, pa)), _add(v, _mul(b, pb))
    fills: list[tuple[int, Wedge]] = []
    for j in corners:
        fills += [(j, _as_wedge(x)) for x in corner.closers(_strip_box(ends[j - 1], dims), _strip_box(ends[j], dims),
                                                        JOINT_TOL, JOINT_SECTION, LINE_PAD,
                                                        (_strip_read(ends[j - 1], dims), _strip_read(ends[j], dims)))]
    return [(ab[0], ab[1]) for ab in ends], fills


def _housing(length: tuple[Vec, Vec], dims: Any, shift: float = 0.0) -> tuple[Vec, Vec]:
    """An uplight housing's axis on a length's inner face (its left, toward the stage), at the length's middle moved
    shift along it."""
    a, b = length
    u = _unit(_sub(b, a))
    inward = _flat(_left(geom.unit2((u[0], u[1]))))
    c = _mul(_add(a, b), 0.5)
    if shift != 0.0:
        c = _add(c, _mul(u, shift))
    c = _add(_add(c, _mul(inward, dims.EDGE_W / 2 + UPLIGHT_D / 2)),
             _mul(_up_of(u), -dims.EDGE_H / 2 + UPLIGHT_LIFT + UPLIGHT_H / 2))
    return _sub(c, _mul(u, UPLIGHT_W / 2)), _add(c, _mul(u, UPLIGHT_W / 2))


# --------------------------------------------------------------------------------------------- the tower edges
def _merged(chain: Sequence[Vec2]) -> list[Vec2]:
    """The chain without the points that lie on the line of their kept neighbours (within FIT_TOL, the slot
    edge's own tolerance)."""
    out = [chain[0]]
    for j in range(1, len(chain) - 1):
        a, b, c = out[-1], chain[j], chain[j + 1]
        e = geom.unit2((c[0] - a[0], c[1] - a[1]))
        if abs((b[0] - a[0]) * e[1] - (b[1] - a[1]) * e[0]) > FIT_TOL:
            out.append(b)
    out.append(chain[-1])
    return out


def _seg_dist(p: Vec2, a: Vec2, b: Vec2) -> float:
    d = (b[0] - a[0], b[1] - a[1])
    t = max(0.0, min(1.0, ((p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1]) / (d[0] * d[0] + d[1] * d[1])))
    return math.dist(p, (a[0] + d[0] * t, a[1] + d[1] * t))


def _meet(p: Vec2, da: Vec2, q: Vec2, db: Vec2) -> Optional[tuple[float, float]]:
    """Where the line through p along da meets the line through q along db: (how far along da from p, how far along
    db from q), or None for parallel lines."""
    den = da[0] * db[1] - da[1] * db[0]
    if abs(den) < geom.EPS:
        return None
    w = (q[0] - p[0], q[1] - p[1])
    return (w[0] * db[1] - w[1] * db[0]) / den, (w[0] * da[1] - w[1] * da[0]) / den


def _corner(pts: Sequence[Vec2], s: int, e: int) -> list[Vec2]:
    """The vertices replacing pts[s..e] (a run of short chords between the chords ending at pts[s] and starting at
    pts[e]). A run turning right (toward the tower, the stage on the chain's left) keeps both chords' lines: they meet
    at their crossing, outside the rounded corner, when it lies within TOWER_CHORD_SHIFT of the chain, else a chamfer
    TOWER_CHORD_MIN long joins the two lines (each of its ends equally far from the crossing). A run turning left, or
    between parallel lines, is the chord from pts[s] to pts[e] (its dropped points lie toward the tower)."""
    p, q = pts[s], pts[e]
    da, db = geom.unit2((p[0] - pts[s - 1][0], p[1] - pts[s - 1][1])), geom.unit2((pts[e + 1][0] - q[0],
                                                                                  pts[e + 1][1] - q[1]))
    turn = da[0] * db[1] - da[1] * db[0]
    hit = _meet(p, da, q, db)
    if turn >= 0 or hit is None or hit[0] < 0 or hit[1] > 0:
        return [p, q]
    x = (p[0] + da[0] * hit[0], p[1] + da[1] * hit[0])
    if min(_seg_dist(x, a, b) for a, b in zip(pts[s:e], pts[s + 1:e + 1])) <= TOWER_CHORD_SHIFT:
        return [x]
    reach = TOWER_CHORD_MIN / (2 * math.cos(_angle(_flat(da), _flat(db)) / 2))
    return [(x[0] - da[0] * reach, x[1] - da[1] * reach), (x[0] + db[0] * reach, x[1] + db[1] * reach)]


def _shift(old: Sequence[Vec2], new: Sequence[Vec2]) -> float:
    """The most either polyline's vertices lie off the other."""
    def off(pts: Sequence[Vec2], line: Sequence[Vec2]) -> float:
        return max(min(_seg_dist(v, a, b) for a, b in zip(line, line[1:])) for v in pts)
    return max(off(old, new), off(new, old))


def chords(chain: Sequence[Vec2]) -> list[Vec2]:
    """The tower edge's chords: the merged chain (_merged) with each run of short chords (a rounded corner's slivers)
    between two chords at least TOWER_CHORD_MIN long, or the chain's end chords, replaced by _corner's vertices. The
    long chords keep their lines and both ends of the chain stay. Raises if a chord comes out shorter than
    TOWER_CHORD_MIN (an end chord: than it was) or the line moves more than TOWER_CHORD_SHIFT off the chain."""
    pts = _merged(chain)
    n = len(pts) - 1
    anchor = [j == 0 or j == n - 1 or math.dist(pts[j], pts[j + 1]) >= TOWER_CHORD_MIN for j in range(n)]
    out = [pts[0]]
    j = 0
    while j < n:
        if anchor[j]:
            out.append(pts[j + 1])
            j += 1
            continue
        e = j
        while not anchor[e]:
            e += 1
        out[-1:] = _corner(pts, j, e)
        out.append(pts[e + 1])
        j = e + 1
    lengths = [math.dist(a, b) for a, b in zip(out, out[1:])]
    least = [min(TOWER_CHORD_MIN, math.dist(pts[0], pts[1]))] + [TOWER_CHORD_MIN] * (len(lengths) - 2) + [
        min(TOWER_CHORD_MIN, math.dist(pts[-2], pts[-1]))]
    short = [k for k, (a, b) in enumerate(zip(lengths, least)) if a < b - FIT_TOL]
    shift = _shift(pts, out)
    if len(short) > 0 or shift > TOWER_CHORD_SHIFT:
        raise ValueError("seoul_roof_edges: the tower edge's chords at %s come out %s long and move its line %.3f studs "
                         "(at least %g long, at most %g)" % (out[0], ["%.3f" % lengths[k] for k in short], shift,
                                                             TOWER_CHORD_MIN, TOWER_CHORD_SHIFT))
    return out


def _side(p: Vec2, q: Vec2, m: Vec2) -> float:
    return (p[0] - q[0]) * m[0] + (p[1] - q[1]) * m[1]


def _clip(poly: Sequence[Vec2], q: Vec2, m: Vec2) -> list[Vec2]:
    """The convex polygon's part on the side of the plane through q its normal m faces (Sutherland-Hodgman)."""
    out: list[Vec2] = []
    for a, b in zip(poly, list(poly[1:]) + [poly[0]]):
        sa, sb = _side(a, q, m), _side(b, q, m)
        if sa >= 0:
            out.append(a)
        if (sa >= 0) != (sb >= 0):
            t = sa / (sa - sb)
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    clean: list[Vec2] = []
    for v in out:
        if len(clean) == 0 or math.dist(clean[-1], v) > JOINT_TOL:
            clean.append(v)
    if len(clean) > 1 and math.dist(clean[0], clean[-1]) <= JOINT_TOL:
        clean.pop()
    return clean


def _extended(chain: Sequence[Vec2], ends: tuple[EndFrame, EndFrame], w: float) -> list[Vec2]:
    """The chain run on past each end along its end chord, far enough that the band's inner side crosses the end
    plate's plane there (the band is clipped on that plane)."""
    out = list(chain)
    for k, e in ((0, ends[0]), (-1, ends[1])):
        a, b = (chain[1], chain[0]) if k == 0 else (chain[-2], chain[-1])
        c = geom.unit2((b[0] - a[0], b[1] - a[1]))
        cos_g = abs(c[0] * e.dir[0] + c[1] * e.dir[1])
        reach = w + w * math.sqrt(max(0.0, 1.0 - cos_g * cos_g)) / cos_g
        p = (b[0] + c[0] * reach, b[1] + c[1] * reach)
        if k == 0:
            out.insert(0, p)
        else:
            out.append(p)
    return out


def _band(outer: Sequence[Vec2], w: float) -> tuple[list[list[Vec2]], list[tuple[Vec2, Vec2]]]:
    """The band w in from the chain (the stage on its left): per chord the mitred quad (CCW: outer side first) and
    its inner side."""
    n = len(outer) - 1
    normals = [_left(geom.unit2((outer[j + 1][0] - outer[j][0], outer[j + 1][1] - outer[j][1]))) for j in range(n)]
    inner = []
    for j in range(n + 1):
        mt = normals[0] if j == 0 else normals[n - 1] if j == n else _mitre(normals, j)
        inner.append((outer[j][0] + mt[0] * w, outer[j][1] + mt[1] * w))
    quads = [[outer[j], outer[j + 1], inner[j + 1], inner[j]] for j in range(n)]
    for q in quads:
        if not roof_pieces.convex_ccw(q):
            raise ValueError("seoul_roof_edges: the tower edge folds at %s (a chord shorter than its mitres)" % (q[0],))
    return quads, [(inner[j], inner[j + 1]) for j in range(n)]


def _run(quads: Sequence[list[Vec2]], sides: Sequence[tuple[Vec2, Vec2]], cuts: Sequence[tuple[Vec2, Vec2]],
         dims: Any, holes: tuple[Any, float, float]) -> EdgeRun:
    """The band's stretch on the kept side of each cut plane (point, normal): its convex pieces and its inner side,
    each stopped on a kit tower's fin faces (holes: the fins and the edge's z range; seoul_roof_fin_holes.trim)."""
    pieces, inner = [], []
    fins, z0, z1 = holes
    for q, (a, b) in zip(quads, sides):
        poly = list(q)
        seg = [a, b]
        for c in cuts:
            poly = _clip(poly, c[0], c[1]) if len(poly) >= 3 else []
            seg = _clip_segment(seg, c[0], c[1])
        cut = fins.trim(poly, z0, z1) if len(poly) >= 3 else []
        pieces += [q for q in cut if abs(geom.polygon_area(q)) > JOINT_TOL * JOINT_TOL]
        if len(seg) == 2:
            inner += fins.trim_segment((seg[0], seg[1]), z0, z1)
    if len(pieces) == 0:
        raise ValueError("seoul_roof_edges: a tower edge run between its cuts is empty")
    return EdgeRun(pieces, inner, _edge_uplights(inner, dims))


def _clip_segment(seg: Sequence[Vec2], q: Vec2, m: Vec2) -> list[Vec2]:
    if len(seg) < 2:
        return []
    a, b = seg
    sa, sb = _side(a, q, m), _side(b, q, m)
    if sa < 0 and sb < 0:
        return []
    if sa >= 0 and sb >= 0:
        return [a, b]
    t = sa / (sa - sb)
    p = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
    return [a, p] if sa >= 0 else [p, b]


def _edge_uplights(inner: Sequence[tuple[Vec2, Vec2]], dims: Any) -> list[tuple[Vec2, float]]:
    """Housings on the run's inner face, about UPLIGHT_PITCH apart, each held inside one straight stretch."""
    run = [0.0]
    for a, b in inner:
        run.append(run[-1] + math.dist(a, b))
    total = run[-1]
    half = UPLIGHT_W / 2 + COPLANAR_SET
    usable = [j for j in range(len(inner)) if run[j + 1] - run[j] >= 2 * half]
    if len(usable) == 0:
        return []
    n = max(1, round(total / dims.UPLIGHT_PITCH))
    out = []
    for q in range(n):
        target = (q + 0.5) * total / n
        j = min(usable, key=lambda s: max(0.0, run[s] - target, target - run[s + 1]))
        t = max(run[j] + half, min(run[j + 1] - half, target)) - run[j]
        a, b = inner[j]
        d = geom.unit2((b[0] - a[0], b[1] - a[1]))
        nrm = _left(d)
        out.append(((a[0] + d[0] * t + nrm[0] * UPLIGHT_D / 2, a[1] + d[1] * t + nrm[1] * UPLIGHT_D / 2),
                    math.degrees(math.atan2(d[1], d[0]))))
    return out


def _right_cut(shell: geom.Shell, runs: tuple[Sequence[Mouth], Sequence[Any]], i: int, chain: Sequence[Vec2],
               dims: Any) -> tuple[Vec2, Vec2]:
    """The plane (point, normal kept) the tower edge starts on at tower i's right end: the arriving mouth's end
    plate's outer face; where a return lands on the tower, the return's inner side face (the edge leaves J along the
    member it lands on, into the stage's side of the return, and dies into that face)."""
    right = _right_end(shell, runs, i)
    if not any((r.k + 1) % len(shell.seats) == i for r in runs[1]):
        return (right.face[0], right.face[1]), (-right.dir[0], -right.dir[1])
    c = geom.unit2((chain[1][0] - chain[0][0], chain[1][1] - chain[0][1]))
    if c[0] * right.inward[0] + c[1] * right.inward[1] <= 0:
        raise ValueError("seoul_roof_edges: %s's edge leaves the return's landing outside the return" % right.tower)
    half = dims.EDGE_W / 2
    return (right.face[0] + right.inward[0] * half, right.face[1] + right.inward[1] * half), right.inward


def _tower(shell: geom.Shell, i: int, runs: tuple[Sequence[Mouth], Sequence[Any]], dims: Any, gap: float,
           fins: Any) -> TowerEdge:
    """Tower i's edge, its runs stopped on the fins' faces (fins: seoul_roof_fin_holes.Holes)."""
    seat = shell.seats[i]
    right = _right_end(shell, runs, i)           # the beam arriving at this tower's right end
    left = runs[0][i].ends[0]                    # the mouth leaving its left end
    chain = _extended(chords(shell.tower_edge(i)), (right, left), dims.TOWER_EDGE_W)
    quads, sides = _band(chain, dims.TOWER_EDGE_W)
    foot = shell.spine_foot(i)
    ccw = _left(geom.unit2((foot[0] - shell.root[0], foot[1] - shell.root[1])))
    gap_r = (foot[0] - ccw[0] * gap, foot[1] - ccw[1] * gap)
    gap_l = (foot[0] + ccw[0] * gap, foot[1] + ccw[1] * gap)
    plate_l = (left.face[0], left.face[1])
    cut_r = _right_cut(shell, runs, i, shell.tower_edge(i), dims)
    holes = (fins, seat.deck_z - dims.TOWER_EDGE_H, seat.deck_z)
    edge = [_run(quads, sides, [cut_r, (gap_r, (-ccw[0], -ccw[1]))], dims, holes),
            _run(quads, sides, [(gap_l, ccw), (plate_l, (-left.dir[0], -left.dir[1]))], dims, holes)]
    return TowerEdge(i, MODEL_TOWER % seat.key, holes[1], holes[2], edge, gap)


def _spine_lights(i: int, curve: dict[str, Any], dims: Any, holes: Any) -> SpineLights:
    """Uplights along a spine (answer 126): at (q + 1/2) L / n along its centre curve, n = L / UPLIGHT_PITCH rounded,
    a housing each side, its inner face on the spine's oak side (the vertical plane half the spine's width off its
    line), UPLIGHT_LIFT over the spine's underside, along the curve's chord there; its top stays under the ribs' ends
    on the spine's sides (dims.RIB_H and COPLANAR_SET under the spine's top). A station either of whose housings enters
    a kit tower's fin (seoul_roof_fin_holes.cut: NEEDLE's spine springs from its fin's toe) is left out, a WARN line."""
    pts = [tuple(p) for p in curve[K_POINTS]]
    sw, sh = curve[K_SECTION]
    run = [0.0]
    for a, b in zip(pts, pts[1:]):
        run.append(run[-1] + math.dist(a, b))
    n = max(1, round(run[-1] / dims.UPLIGHT_PITCH))
    out = []
    for q in range(n):
        target = (q + 0.5) * run[-1] / n
        j = next(k for k in range(len(pts) - 1) if run[k + 1] >= target)
        u = _unit(_sub(pts[j + 1], pts[j]))
        c = _add(pts[j], _mul(u, target - run[j]))
        across = _flat(_left(geom.unit2((u[0], u[1]))))
        if -sh / 2 + UPLIGHT_LIFT + UPLIGHT_H > sh / 2 - dims.RIB_H - COPLANAR_SET:
            raise ValueError("seoul_roof_edges: %s's spine (%.2f deep) is too shallow for its uplights under the ribs"
                             % (curve[K_TOWER], sh))
        low = _add(c, _mul(_up_of(u), -sh / 2 + UPLIGHT_LIFT + UPLIGHT_H / 2))
        out.append([(_sub(h, _mul(u, UPLIGHT_W / 2)), _add(h, _mul(u, UPLIGHT_W / 2))) for h in
                    (_add(low, _mul(across, side * (sw / 2 + UPLIGHT_D / 2))) for side in SPINE_SIDES)])
    import seoul_roof_fin_holes as fin_holes   # lazily: via the tower kit it reads the drum, which reads this module

    kept, cut = fin_holes.cut(holes, out, lambda st: [p for ab in st for p in _housing_corners(ab)])
    if len(cut) > 0:
        import seoul_roof_ribs_layout as rlay   # lazily: its WARN head (the ribs read this module back)

        print("%s %s" % (rlay.WARN, fin_holes.warn_line(MODEL_SPINE % curve[K_TOWER] + " uplights", cut)))
    return SpineLights(i, MODEL_SPINE % curve[K_TOWER], [ab for st in kept for ab in st], len(kept))


def _housing_corners(ab: tuple[Vec, Vec]) -> list[Vec]:
    """A spine uplight housing's eight corners (UPLIGHT_D across, UPLIGHT_H up, square to its axis)."""
    u = _unit(_sub(ab[1], ab[0]))
    across, up = _flat(_left(geom.unit2((u[0], u[1])))), _up_of(u)
    return [_add(p, _add(_mul(across, a * UPLIGHT_D / 2), _mul(up, b * UPLIGHT_H / 2)))
            for p in ab for a in (1.0, -1.0) for b in (1.0, -1.0)]


def _runs(shell: geom.Shell, dims: Any, shoes: slides.Shoes) -> tuple[list[Mouth], list[Any]]:
    """Every mouth, and the returns (seoul_roof_edges_return.runs)."""
    import seoul_roof_edges_return as arrival   # lazily: it reads this module back

    return arrival.runs(shell, dims, shoes)


def _right_end(shell: geom.Shell, runs: tuple[Sequence[Mouth], Sequence[Any]], i: int) -> EndFrame:
    """The spring at tower i's right end: a return's plate where one lands on it, else the arriving mouth's end."""
    n = len(shell.seats)
    landed = [r.ends[0] for r in runs[1] if (r.k + 1) % n == i]
    return landed[0] if len(landed) > 0 else runs[0][(i - 1) % n].ends[1]


def plan(shell: geom.Shell, dims: Any, curves: Optional[Sequence[dict[str, Any]]] = None,
         shoes: Optional[slides.Shoes] = None) -> Plan:
    runs = _runs(shell, dims, wall_shoes() if shoes is None else shoes)
    import seoul_roof_fin_holes as fin_holes   # lazily: via the tower kit it reads the drum, which reads this module

    holes = fin_holes.of(shell, dims.TOWER_SAMPLES)
    spines = [] if curves is None else [_spine_lights(i, c, dims, holes) for i, c in enumerate(curves)]
    return Plan(runs[0], [_tower(shell, i, runs, dims, _spine_gap(shell, i, curves), holes)
                          for i in range(len(shell.seats))], spines, runs[1])


def _spine_gap(shell: geom.Shell, i: int, curves: Optional[Sequence[dict[str, Any]]]) -> float:
    """How far tower i's edge stops either side of its spine's line: the spine's oak side (half its curve's section
    width) plus JOINT_REVEAL, or SPINE_GAP without the curves."""
    if curves is None:
        return SPINE_GAP
    key = shell.seats[i].key
    curve = next((c for c in curves if c[K_TOWER] == key), None)
    if curve is None:
        raise ValueError("seoul_roof_edges: the spine curves hold no %s spine" % key)
    return curve[K_SECTION][0] / 2 + JOINT_REVEAL


def end_frames(shell: geom.Shell, dims: Any) -> list[EndFrame]:
    """Each spring's end, per tower in the shell's order: its left end (edge_l), then its right end (edge_r: a
    return's plate where one lands on the tower)."""
    runs = _runs(shell, dims, slides.NO_SHOES)
    return [f for i in range(len(shell.seats)) for f in (runs[0][i].ends[0], _right_end(shell, runs, i))]


def wall_shoes() -> slides.Shoes:
    """The wall's top shoes (brief 56 item 41): the radials at WALL_DIMS' pier bearings turned to plan angles, and its
    SHOE_REACH_ALONG and SHOE_END_REACH_ALONG; NO_SHOES while WALL_DIMS is not yet written (build says so)."""
    wall = stadium.sibling(WALL_DIMS, log=None)
    if wall is None:
        return slides.NO_SHOES
    import seoul_plan   # lazily, as seoul_stadium reads its CHUNK: the archive-to-plan turn (PLAN_FROM_ARCHIVE)

    return slides.Shoes(tuple(b + seoul_plan.PLAN_FROM_ARCHIVE for b in wall.pier_bearings()), wall.SHOE_REACH_ALONG,
                        wall.SHOE_END_REACH_ALONG)


# --------------------------------------------------------------------------------------------- the rows
class Record(NamedTuple):
    """What the emission wrote: each model's index, and per model its part indices by component, in plan order."""
    models: dict[str, int]
    parts: dict[str, dict[str, list[int]]]


def _style(w: Any, rec: Record, name: str, sid: str, component: str) -> int:
    rec.parts[name].setdefault(component, [])
    return w.meta(sid, GROUP, component, name)


def _member(w: Any, rec: Record, at: tuple[str, str, str], ab: tuple[Vec, Vec], section: tuple[float, float],
            finish: str, flags: str) -> int:
    name, sid, component = at
    meta = _style(w, rec, name, sid, component)
    a, b = ab
    i = w.member(a[0], a[1], a[2], b[0], b[1], b[2], section[0], section[1], finish=finish, meta=meta, flags=flags,
                 model=rec.models[name])
    rec.parts[name][component].append(i)
    return i


def _wedge_row(w: Any, wd: Wedge, kw: dict[str, Any]) -> int:
    """A wedge row for the right-triangle prism wd (seoul_rows corners: the right angle at local (-Y, +Z))."""
    y, z = _unit(_sub(wd.u, wd.r)), _unit(_sub(wd.r, wd.f))
    yaw, pitch, roll = angles(_cross(y, z), y)
    c = _mul(_add(wd.u, wd.f), 0.5)
    return w.wedge(c[0], c[1], c[2], wd.thick, math.dist(wd.r, wd.f), math.dist(wd.r, wd.u), yaw, pitch, roll, **kw)


def _wedge(w: Any, rec: Record, at: tuple[str, str, str], wd: Wedge, finish: str, flags: str) -> int:
    name, sid, component = at
    kw = {"finish": finish, "meta": _style(w, rec, name, sid, component), "flags": flags, "model": rec.models[name]}
    i = _wedge_row(w, wd, kw)
    rec.parts[name][component].append(i)
    return i


def _emit_beam(w: Any, rec: Record, m: Any, dims: Any, sid: str) -> None:
    """An edge beam's rows: a Mouth's, or a return's (seoul_roof_edges_return.Return, the same fields)."""
    oak, fin, glow = (rows.FINISH_PALETTE + s for s in (dims.OAK, dims.BRONZE, dims.GLOW))
    full, core = (dims.EDGE_W, dims.EDGE_H), (dims.EDGE_W - 2 * CORE_INSET, dims.EDGE_H - 2 * CORE_INSET)
    for e in m.ends:
        if len(e.cut[0]) > 0:
            import seoul_roof_edges_return as arrival   # lazily: it reads this module back

            arrival.cut_rows(w, rec, (m.name, sid), e, (fin, oak), dims.EDGE_H)
            continue
        if e.role != ROLE_MEET:   # a meeting end builds its springer and no plate
            _member(w, rec, (m.name, sid, C_END), e.plate, full, fin, LOCKED)
        for wd in e.wedges:
            _wedge(w, rec, (m.name, sid, C_SPRINGER), wd, fin, LOCKED)
    for ab in m.lengths:
        _member(w, rec, (m.name, sid, C_BEAM), ab, full, oak, LOCKED)
    for j in m.joints:
        _member(w, rec, (m.name, sid, C_CORE), j.core, core, fin, LOCKED)
    for n, ab in enumerate(m.strips):
        i = _member(w, rec, (m.name, sid, C_LINE), ab, (dims.EDGE_LIGHT_W, dims.EDGE_LIGHT_T), glow, GLOW_FLAGS)
        if n in m.lit:
            w.light(i, LINE_LIGHT_KIND, LINE_LIGHT_FACE, 0, 0, 0, NO_COLOUR)
    for wd in m.fills:
        _wedge(w, rec, (m.name, sid, C_LINE_FILL), wd, glow, GLOW_FLAGS)
    for ab in m.uplights:
        i = _member(w, rec, (m.name, sid, C_UPLIGHT), ab, (UPLIGHT_D, UPLIGHT_H), fin, TRIM_FLAGS)
        w.light(i, rows.LIGHT_KIT + dims.UPLIGHT_KIND, UPLIGHT_FACE, 0, 0, 0, NO_COLOUR)


def _piece_rows(w: Any, poly: Sequence[Vec2], z0: float, z1: float, kw: dict[str, Any]) -> list[int]:
    """A convex plan polygon extruded z0..z1 as boxes and wedges: seoul_stadium_geom's exact strip fill in the frame
    of the polygon's first side (so a trapezoid on that side is one box and its two wedges). A wedge with a leg under
    the coplanar tolerance (seoul_stadium_checks.COPLANAR_TOL: a mitre that barely turns) is left out: its faces would
    all but coincide with its neighbours', and the gap it leaves is under that tolerance."""
    o = poly[0]
    d = geom.unit2((poly[1][0] - o[0], poly[1][1] - o[1]))
    n = _left(d)
    yaw = math.degrees(math.atan2(d[1], d[0]))

    def world(p: Sequence[float]) -> Vec:
        return (o[0] + d[0] * p[0] + n[0] * p[1], o[1] + d[1] * p[0] + n[1] * p[1], (z0 + z1) / 2)

    local = [((v[0] - o[0]) * d[0] + (v[1] - o[1]) * d[1], (v[0] - o[0]) * n[0] + (v[1] - o[1]) * n[1]) for v in poly]
    out = []
    for trap in sgeom.strip_fill(local):
        for pc in sgeom.trapezoid_pieces(trap):
            if pc[P_KIND] == sgeom.KIND_BOX:
                c = world(((pc[P_X0] + pc[P_X1]) / 2, (pc[P_Y0] + pc[P_Y1]) / 2))
                out.append(w.box(c[0], c[1], c[2], pc[P_X1] - pc[P_X0], pc[P_Y1] - pc[P_Y0], z1 - z0, yaw, **kw))
            else:
                r, a, b = (world(q) for q in pc[P_POINTS])
                if min(math.dist(r, a), math.dist(r, b)) >= schecks.COPLANAR_TOL:
                    out.append(_wedge_row(w, Wedge(r, a, b, z1 - z0), kw))
    return out


def _emit_tower(w: Any, rec: Record, t: TowerEdge, dims: Any) -> None:
    oak, fin = rows.FINISH_PALETTE + dims.OAK, rows.FINISH_PALETTE + dims.BRONZE
    sid = HOUSE_ID % (H_TOWER, t.i + 1)
    model = rec.models[t.name]
    for run in t.runs:
        for poly in run.quads:
            kw = {"finish": oak, "meta": _style(w, rec, t.name, sid, C_TOWER_EDGE), "flags": LOCKED, "model": model}
            rec.parts[t.name][C_TOWER_EDGE] += _piece_rows(w, poly, t.z0, t.z1, kw)
        for c, yaw in run.uplights:
            meta = _style(w, rec, t.name, sid, C_UPLIGHT)
            i = w.box(c[0], c[1], t.z0 + UPLIGHT_LIFT + UPLIGHT_H / 2, UPLIGHT_W, UPLIGHT_D, UPLIGHT_H, yaw,
                      finish=fin, meta=meta, flags=TRIM_FLAGS, model=model)
            rec.parts[t.name][C_UPLIGHT].append(i)
            w.light(i, rows.LIGHT_KIT + dims.UPLIGHT_KIND, UPLIGHT_FACE, 0, 0, 0, NO_COLOUR)


def _emit_spine(w: Any, rec: Record, sp: SpineLights, dims: Any) -> None:
    sid = HOUSE_ID % (H_SPINE, sp.i + 1)
    for ab in sp.housings:
        i = _member(w, rec, (sp.name, sid, C_UPLIGHT), ab, (UPLIGHT_D, UPLIGHT_H), rows.FINISH_PALETTE + dims.BRONZE,
                    TRIM_FLAGS)
        w.light(i, rows.LIGHT_KIT + dims.UPLIGHT_KIND, UPLIGHT_FACE, 0, 0, 0, NO_COLOUR)


def emit(w: Any, shell: geom.Shell, dims: Any, curves: Optional[Sequence[dict[str, Any]]] = None,
         shoes: Optional[slides.Shoes] = None) -> tuple[Record, Plan]:
    p = plan(shell, dims, curves, shoes)
    rec = Record({}, {})
    names = [m.name for m in p.mouths] + [t.name for t in p.towers] + [sp.name for sp in p.spines]
    for name in names + [r.name for r in p.returns]:
        rec.models[name] = w.model(name, stream=rows.STREAM_ATOMIC)
        rec.parts[name] = {}
    for m in p.mouths:
        _emit_beam(w, rec, m, dims, HOUSE_ID % (H_MOUTH, m.k + 1))
    for r in p.returns:
        _emit_beam(w, rec, r, dims, HOUSE_ID % (H_RETURN, r.k + 1))
    for t in p.towers:
        _emit_tower(w, rec, t, dims)
    for sp in p.spines:
        _emit_spine(w, rec, sp, dims)
    return rec, p


def build(w: Any, shell: Any, dims: Any, curves: Optional[Sequence[dict[str, Any]]] = None) -> None:
    if curves is None:
        print("%s roof edges: build was called without spine curves, so the spines' uplights are not built"
              % stadium.PENDING)
    if stadium.sibling(WALL_DIMS, log=None) is None:
        print("%s roof edges: %s is not yet written, so the mouths' uplights stay at their lengths' middles (brief 56 "
              "item 41)" % (stadium.PENDING, WALL_DIMS))
    emit(w, shell, dims, curves)


# --------------------------------------------------------------------------------------------- checks
def checks(ctx: Any, tables: Any, shell: Any, dims: Any) -> list[Check]:
    import seoul_roof_edges_checks as edges_checks   # lazily: it reads this module back

    return edges_checks.checks(ctx, tables, shell, dims)
