"""The stadium wall's forks, where the tie's end runs land on the towers (brief 60, "The bronze tie's end runs on the
new towers": b3's probe, the director's call). Pure: the end crossing, its end chord and its normal, the stadium's
centre and the tower's face (seoul_stadium_wall_forks_faces.TowerFace) are passed in. Plan studs, z above the street.
The suites: python3 studio/context/tests/seoul_stadium_wall_forks_land_test.py (made-up towers, and the real plan's
crossings on stand-ins for the brief 60 towers) and seoul_stadium_wall_forks_test.py (the real plan, today's towers).

The rule, per end run (one rule for every run, no table of runs):
- The straight line: the end chord's own line on from its end crossing (seoul_stadium_wall_forks_tie's tie line).
- Its first contact with the tower's stone (contact): the first point of the line inside the tower's designed stone
  (TowerFace.outlines_at: the outermost stone, cuts off), marched from the crossing in steps of the tie's width (MARCH:
  no stone the tie could land on is thinner) and settled by bisection to FIT_TOL (over FIT_STEPS). The contact is on a
  level face when the stone holds its plan point more than SET in from the stone's edge SET under it and not at all SET
  over it (the line came down onto a top, such as the collar's at the drum's top), else on an upright face.
- The plate band: from SHOE_BAND_Z (brief 60's shoe band, the plates' bottom) up one plate's height (the straight
  shoe's own plate): brief 60's plates at z 74 to 79 (the director's call), about 79.3 with the plate's own height.
- The run keeps its straight line, its shoe where the line meets the face (seoul_stadium_wall_forks_tie.face_shoe),
  when the contact is on an upright face no higher than the plate band's top. Otherwise it is re-aimed (aim): from its
  end crossing at the shaft's drum face (the facet of TowerFace.shaft_at that the line from the shaft's centre toward
  the stadium's centre crosses), AIM_OFF along that facet off the tower's bearing on the run's own side, at the height
  that puts its shoe plate's bottom at SHOE_BAND_Z (settled over FIT_STEPS to FIT_TOL). AIM_OFF is half the tie's depth
  and SET, so two runs re-aimed at one face from either side stand a tie's depth and SET apart there. A re-aimed run
  must meet its own test: its first contact on an upright face, its plate's bottom at SHOE_BAND_Z (ValueError naming
  the run otherwise). The shaft's centre is its outline points' mean (a chamfered shaft's centre).
On brief 60's stand-ins (the land suite): GUST's two runs and the GUST to SKY GATE run's last re-aim (the straight
lines come down on the collar's top), NEEDLE's two runs keep their lines onto the fin's sides, and the SKY GATE to
NEEDLE run's first keeps its line onto rig column 004's pilaster. Today's towers keep every straight line (the forks
suite's rows).

API
    SHOE_BAND_Z, AIM_OFF, MARCH.
    Contact(s, point, level); contact(outlines_at, at, d) -> Contact or None (the line meets no stone).
    Landing(d, up, shoe, aimed); land(tower, root, at, chord, normal, label) -> Landing: an end run from crossing
        centre at, chord its end chord's direction out (unit, toward the tower), normal its crossing's normal (the tie's
        depth axis comes from it, seoul_stadium_wall_forks_tie.chord_up), root the stadium's plan centre; label names
        the run in errors.
    aim(tower, root, at, normal, label) -> Landing: the re-aimed run (above).
    segment_gap(p0, p1, q0, q1) -> the least distance between two segments (the checks' end run axes).
"""
from __future__ import annotations

import math
from typing import NamedTuple, Optional, Sequence

import seoul_stadium_wall_forks_faces as faces
import seoul_stadium_wall_forks_tie as tie
import seoul_towers_rows as tr

Vec = tie.Vec
Vec2 = tie.Vec2

SHOE_BAND_Z = 74.0                       # brief 60: the tie's shoes about 74 to 80, re-aimed plates at z 74 to 79
AIM_OFF = (tie.TIE_H + tie.SET) / 2      # a re-aimed run's aim off the tower's bearing, along the drum face
MARCH = tie.TIE_W                        # the contact march's step along the line


class Contact(NamedTuple):
    s: float           # along the line from the crossing
    point: Vec
    level: bool        # on a level face (a top), not an upright one


class Landing(NamedTuple):
    d: Vec             # the end run's direction out of its crossing
    up: Vec            # its depth axis
    shoe: tie.FaceShoe
    aimed: bool        # re-aimed at the drum face (not the chord's line)


def _gap(outlines_at: tie.OutlinesAt, xy: Vec2, z: float) -> float:
    return tie.outlines_distance(outlines_at(z), xy)


def _inside(outlines_at: tie.OutlinesAt, p: Vec) -> bool:
    return _gap(outlines_at, (p[0], p[1]), p[2]) <= 0


def _reach(outlines_at: tie.OutlinesAt, at: Vec, d: Vec) -> float:
    """How far along d the march looks: past the stone's farthest point at the crossing's height."""
    plan = math.hypot(d[0], d[1])
    far = max((math.dist((at[0], at[1]), p) for poly in outlines_at(at[2]) for p in poly), default=0.0)
    return far / plan if plan > 0 else 0.0


def contact(outlines_at: tie.OutlinesAt, at: Vec, d: Vec) -> Optional[Contact]:
    """The line's first contact with the stone (module docstring), or None when it meets none."""
    reach, s = _reach(outlines_at, at, d), MARCH
    while s <= reach + MARCH and not _inside(outlines_at, tr.add(at, tr.scale(d, s))):
        s += MARCH
    if s > reach + MARCH:
        return None
    lo, hi = s - MARCH, s
    for _ in range(tie.FIT_STEPS):
        if hi - lo <= tie.FIT_TOL:
            break
        mid = (lo + hi) / 2
        lo, hi = (lo, mid) if _inside(outlines_at, tr.add(at, tr.scale(d, mid))) else (mid, hi)
    p = tr.add(at, tr.scale(d, hi))
    xy = (p[0], p[1])
    level = _gap(outlines_at, xy, p[2] - tie.SET) < -tie.SET and _gap(outlines_at, xy, p[2] + tie.SET) > 0
    return Contact(hi, p, level)


def _shoe(tower: faces.TowerFace, at: Vec, d: Vec, normal: Vec, label: str) -> tuple[Vec, tie.FaceShoe]:
    up = tie.chord_up(d, [normal])
    shoe = tie.face_shoe(tower.outlines_at, at, d, up, tower.trim_at)
    if shoe is None:
        raise ValueError("seoul_stadium_wall_forks_land: %s meets no facet of %s" % (label, tower.key))
    return up, shoe


def land(tower: faces.TowerFace, root: Vec2, at: Vec, chord: Vec, normal: Vec, label: str) -> Landing:
    """Where an end run lands (module docstring): its straight line's shoe, or the re-aimed run's."""
    hit = contact(tower.outlines_at, at, chord)
    if hit is not None and not hit.level:
        up, shoe = _shoe(tower, at, chord, normal, label)
        if hit.point[2] <= SHOE_BAND_Z + shoe.plate.sy:
            return Landing(chord, up, shoe, False)
    return aim(tower, root, at, normal, label)


def _centre(polys: Sequence[Sequence[Vec2]]) -> Vec2:
    pts = [p for poly in polys for p in poly]
    return (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))


def _drum_point(tower: faces.TowerFace, root: Vec2, at: Vec, z: float, label: str) -> Vec2:
    """The plan point on the shaft's drum face at height z AIM_OFF off the tower's bearing on at's side."""
    shaft = tower.shaft_at(z)
    c = _centre(shaft)
    toward = (root[0] - c[0], root[1] - c[1])
    face = tie.meet(lambda _: shaft, (c[0], c[1], z), (toward[0], toward[1], 0.0))
    if face is None:
        raise ValueError("seoul_stadium_wall_forks_land: %s finds no drum face on %s's shaft" % (label, tower.key))
    o, (a, b) = (face.hit[0], face.hit[1]), face.facet
    length = math.dist(a, b)
    along = ((b[0] - a[0]) / length, (b[1] - a[1]) / length)
    side = math.copysign(1.0, (at[0] - o[0]) * along[0] + (at[1] - o[1]) * along[1])
    return (o[0] + along[0] * side * AIM_OFF, o[1] + along[1] * side * AIM_OFF)


def aim(tower: faces.TowerFace, root: Vec2, at: Vec, normal: Vec, label: str) -> Landing:
    """The run re-aimed at the shaft's drum face, its plate's bottom at SHOE_BAND_Z (module docstring)."""
    z = SHOE_BAND_Z
    for _ in range(tie.FIT_STEPS):
        xy = _drum_point(tower, root, at, z, label)
        d = tr.unit(tr.sub((xy[0], xy[1], z), at), "aim")
        up, shoe = _shoe(tower, at, d, normal, label)
        miss = SHOE_BAND_Z - min(p[2] for p in tie.back_corners(shoe.plate))
        if abs(miss) <= tie.FIT_TOL:
            break
        z += miss
    else:
        raise ValueError("seoul_stadium_wall_forks_land: %s's plate on %s doesn't settle at SHOE_BAND_Z %g (off %.4f)"
                         % (label, tower.key, SHOE_BAND_Z, miss))
    hit = contact(tower.outlines_at, at, d)
    if hit is None or hit.level:
        raise ValueError("seoul_stadium_wall_forks_land: %s re-aimed at %s's drum face still meets %s first"
                         % (label, tower.key, "no stone" if hit is None else "a level face"))
    return Landing(d, up, shoe, True)


def segment_gap(p0: Vec, p1: Vec, q0: Vec, q1: Vec) -> float:
    """The least distance between segments p0-p1 and q0-q1."""
    u, v, w = tr.sub(p1, p0), tr.sub(q1, q0), tr.sub(p0, q0)
    a, b, c, dd, e = tr.dot(u, u), tr.dot(u, v), tr.dot(v, v), tr.dot(u, w), tr.dot(v, w)
    den = a * c - b * b
    s = 0.0 if den <= 0 else min(1.0, max(0.0, (b * e - c * dd) / den))
    t = (b * s + e) / c if c > 0 else 0.0
    if t < 0.0 or t > 1.0:
        t = min(1.0, max(0.0, t))
        s = min(1.0, max(0.0, (b * t - dd) / a)) if a > 0 else 0.0
    return tr.length(tr.sub(tr.add(p0, tr.scale(u, s)), tr.add(q0, tr.scale(v, t))))
