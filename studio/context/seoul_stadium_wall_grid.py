"""The stadium walls' pier table (brief 56, items 13, 19a, 34, 37 and 43; w1's contract,
docs/detail-notes/56-stadium-walls/contract.md): what stands on each of the PIER_COUNT pier bearings of
seoul_stadium_wall_dims, and where its foot is. Every wall module reads it.

Kinds (KIND_*), in the order they are decided:
- KIND_JOINT: the bearing lies inside a joint's opening (its span's SPAN_A0 to SPAN_A1). It stands on the joint beam
  (item 34), whose top is the tower ring's top; it names the gallery and its tower.
- KIND_ARRIVAL: the two bearings one pitch either side of the arrival's axis (264 and 276). They stand at grade at the
  archive portal jambs' radius and replace those jambs (item 37).
- KIND_ARCH: another bearing under the entrance arch (seoul_stadium_drum.Arch.underside is not None). It stands on the
  arch beam (item 9), whose top is the arch's underside plus ARCH_BEAM_H.
- KIND_NONE: an arch bearing where the arch beam's top comes within seoul_stadium_wall_dims.PIER_MIN_RISE of the ring
  beam's underside: there the arch reads as merged into the ring beam (item 43), so no pier is built under it.
- KIND_EXIT: at grade, within half a pitch of an open-wall exit's axis (an exit span), so it flanks that exit.
- KIND_GRADE: every other bearing, at grade.
A pier within half a pitch of an exit's axis names that exit whatever its kind (the KIND_NONE rows beside Exit09 and
Exit10 do).

API
- piers(spans, arch, studs_per_m, joints) -> list[Pier], one per pier_bearings() bearing in its order. Pure: spans are
  seoul_stadium_drum.opening_spans' records, arch is a seoul_stadium_drum.Arch (or anything with its underside(deg)
  in archive metres), studs_per_m is ctx.studs(1.0), and joints maps each joint span's key to its JointTop.
- table(ctx) -> list[Pier]: piers() on the plan core's ctx (the drum's spans and arch, seoul_stadium.joints_at).
- pier_bearings(): seoul_stadium_wall_dims', re-exported.
- Pier(bearing, kind, exit, gallery, tower, foot): bearing in archive degrees; exit, gallery and tower are names or
  None; foot is the pier's foot in plan studs above the street (for KIND_NONE, where the arch beam's top would be).
- JointTop(tower, top): a joint's tower name (seoul_stadium.TOWER_NAMES') and its ring top, plan studs.
"""
from __future__ import annotations

from typing import Any, Mapping, NamedTuple, Optional, Protocol, Sequence

import seoul_stadium_dims as dims
import seoul_stadium_drum as drum
import seoul_stadium_wall_dims as wdims

pier_bearings = wdims.pier_bearings

KIND_GRADE = "grade"
KIND_EXIT = "exit"
KIND_ARRIVAL = "arrival"
KIND_ARCH = "arch"
KIND_JOINT = "joint"
KIND_NONE = "none"
KINDS = (KIND_GRADE, KIND_EXIT, KIND_ARRIVAL, KIND_ARCH, KIND_JOINT, KIND_NONE)
BUILT_KINDS = (KIND_GRADE, KIND_EXIT, KIND_ARRIVAL, KIND_ARCH, KIND_JOINT)
GRADE_KINDS = (KIND_GRADE, KIND_EXIT)   # the piers on the drum line at grade, on the foot band

FULL_TURN, HALF_TURN = 360.0, 180.0
ANGLE_EPS = 1e-6          # degrees: bearings this close are the same line


class ArchLine(Protocol):
    def underside(self, deg: float) -> Optional[float]: ...


class JointTop(NamedTuple):
    """A joint's tower and its ring top (plan studs above the street): the joint beam's top."""
    tower: str
    top: float


class Pier(NamedTuple):
    """One pier bearing's row (module docstring)."""
    bearing: float
    kind: str
    exit: Optional[str]
    gallery: Optional[str]
    tower: Optional[str]
    foot: float


def _wrap(deg: float) -> float:
    return (deg + HALF_TURN) % FULL_TURN - HALF_TURN


def _inside(deg: float, span: drum.Span) -> bool:
    return abs(_wrap(deg - span[drum.SPAN_DEG])) < span[drum.SPAN_HALF_DEG] - ANGLE_EPS


def _exit_beside(deg: float, spans: Sequence[drum.Span]) -> Optional[str]:
    for span in spans:
        if span[drum.SPAN_KIND] == drum.KIND_EXIT and abs(_wrap(deg - span[drum.SPAN_DEG])) <= (
                wdims.PIER_PITCH_DEG / 2 + ANGLE_EPS):
            return span[drum.SPAN_KEY]
    return None


def _is_arrival_flank(deg: float, spans: Sequence[drum.Span]) -> bool:
    return any(span[drum.SPAN_KIND] == drum.KIND_ARRIVAL
               and abs(abs(_wrap(deg - span[drum.SPAN_DEG])) - wdims.PIER_PITCH_DEG) < ANGLE_EPS for span in spans)


def _pier(deg: float, spans: Sequence[drum.Span], arch: ArchLine, studs_per_m: float,
          joints: Mapping[str, JointTop]) -> Pier:
    grade = dims.SLAB_TOP * studs_per_m
    ex = _exit_beside(deg, spans)
    for span in spans:
        if span[drum.SPAN_KIND] == drum.KIND_JOINT and _inside(deg, span):
            jt = joints[span[drum.SPAN_KEY]]
            return Pier(deg, KIND_JOINT, ex, span[drum.SPAN_KEY], jt.tower, jt.top)
    if _is_arrival_flank(deg, spans):
        return Pier(deg, KIND_ARRIVAL, ex, None, None, grade)
    under = arch.underside(deg)
    if under is not None:
        top = under * studs_per_m + wdims.ARCH_BEAM_H
        ring_under = dims.DRUM_TOP * studs_per_m - wdims.RING_BEAM_H
        return Pier(deg, KIND_NONE if ring_under - top < wdims.PIER_MIN_RISE else KIND_ARCH, ex, None, None, top)
    return Pier(deg, KIND_GRADE if ex is None else KIND_EXIT, ex, None, None, grade)


def piers(spans: Sequence[drum.Span], arch: ArchLine, studs_per_m: float,
          joints: Mapping[str, JointTop]) -> list[Pier]:
    """The pier table (module docstring)."""
    return [_pier(deg, spans, arch, studs_per_m, joints) for deg in pier_bearings()]


def table(ctx: Any) -> list[Pier]:
    """piers() on the plan core's ctx."""
    import seoul_stadium as stadium  # the facade loads the drum's peers; imported where the table is read

    joints = {j.key: JointTop(j.name, j.record[stadium.J_RING][stadium.R_TOP]) for j in stadium.joints_at(ctx)}
    return piers(drum.opening_spans(ctx), drum.arch(ctx), ctx.studs(1.0), joints)
