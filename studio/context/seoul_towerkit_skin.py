#!/usr/bin/env python3
"""The shared tower kit's skin (brief 60 items 9, 11 and 14; docs/detail-notes/60-towers/kit.md "Pieces" 9): one span
of a block face between two heights, as stone piers and deep lit slots (a main face) or solid stone with the
cool-white chamfer line (a chamfer face). Writes through a seoul_towerkit_sink.Sink (pieces PIECE_SLOT and
PIECE_LATTICE). Pure Python 3, stdlib plus the kit's modules.

Units: plan studs; z is above the street.

The face: a prism's face is a rectangle; a frustum's (its top edge shorter or longer than its bottom) must be a
symmetric trapezoid in one plane, its top and bottom edges parallel (ValueError otherwise).

The rhythm (the face query's frustum rule, seoul_towerkit_face.slots_at): the slots are seoul_towerkit_rhythm.slots(L),
L the face's length at the span's narrower end, the run centred on the face's centre line. The skin's arguments carry
no TowerSpec, so it reads the rhythm directly; its suite checks it against slots_at on real faces. Slots and inner piers keep their widths over the
span and lie in the face's plane, tilted with it; on a frustum only the two end piers widen toward the wider end (a
stone triangle each, two wedges, which seoul_towers_rows.triangle refuses as near-right when the widening is under
about sqrt(MIN_LEG x the span's height)), so the slot count is fixed per span. A main face too short for one slot is one pier.

A slot, from the pier face inward, between its stone head and sill unless a cut stops it:
- the glass (GLASS), its outer face GLASS_SET back, GLASS_T thick;
- the bronze screen frame (BRONZE), FRAME_W square, its front SCREEN_SET behind the glass line, round the screen;
- the lattice (seoul_towerkit_lattice.bars of the tower's pattern, BRONZE, LATTICE_BAR square), centred in the frame;
- right behind the frame, the glow panels (GLOW), split where z crosses a multiple of NIGHT_PANEL_H so every face's
  panels share the city's floor lines, each named PANEL so CityLights switches them; a dark slot has none;
- behind them the slot's back (DARK_SCREEN), so an unlit panel (CityLights makes it transparent) shows dark.
The piers run RECESS deep (the back's back face), so they close every slot's reveals. The glow panels and the back
are SCREEN_PANEL_T thick. The slot owns its pocket: at each end of the span a stone head (at z1) and sill (at z0),
SILL_H up the face, fill the slot's width RECESS deep, so the pocket is closed whatever stands above or below it (a
band, a cap). A cut that reaches a span end closes the pocket there itself.

The piers (the layered palette, brief 60): each pier is pier_finish (STONE unless the caller passes another) courses
RECESS deep with a recessed panel joint
(JOINT, JOINT_H up the face, from JOINT_D behind the pier face back to RECESS) between them, so the pier face stays
flush either side of each joint. The joints sit where z crosses a multiple of the caller's joint_pitch (the caller
computes it once per tower with seoul_towerkit_values.joint_pitch; the skin never does), so every face and span shares
the tower's joint lines; a joint that would leave a course under MIN_SIZE at a span end is left out (a band or cap
closes the span there). Each side of a pier that faces a slot is its reveal: a plate REVEAL_W wide the pier's height
and RECESS deep, so the joints cross the pier face between its reveals. The reveals are pier_finish, or BAND when
graded (the tower's top segment, seoul_towerkit_values.grade_z); graded changes no geometry and nothing else's finish.
A frustum's end-pier wedges are pier_finish too; the chamfer face, the heads, sills and cut fills stay STONE. Joints
run on the piers only: the chamfer face, the heads, sills and cut fills, and a frustum's end-pier wedges have none.

Screen zones (ScreenZone, brief 60's GUST junction): between a zone's z0 and z1 the slots take the zone's screen in
place of the default one: its pattern (None: the frame alone, no lattice) and its role (the frame's and lattice's
finish, BRONZE by default), and its glass_set (the glass's outer face behind the pier face; the frame, glow and back
move forward with it and the back thickens to RECESS, so the pocket stays closed). The piers and slots run on
unbroken across a zone line: no head or sill there, only the slot's layers (its screen panel) split. Where the glass
depth changes at a zone line, a step plate (pier_finish, SILL_H up the face, on the deeper side) closes the pocket from
the shallower glass's face back to the deeper glass's. A zone's keep_every keeps the piers kept_piers names and leaves
the others out over its opening (z0 to z1 unless it names a narrower one): each left-out pier stands as stubs below and
above the opening, courses, joints and reveals as any pier, their ends closing the pocket, and the slots either side
of it merge over the opening into one, its glass, screen, glow and back the whole width. A cut may not overlap a zone
in z (ValueError).

The night rule: NIGHT_DARK_SHARE of a span's slots (rounded to whole slots) are dark, drawn by a random generator
seeded from the sink's prefix (it starts with the tower key), the face's bottom edge and z0, so every build of a
tower darkens the same slots.

Cuts: the world rectangles on this face (seoul_towerkit_spec.Cut: plan points a, b on the face, z0, z1, kind); the
caller passes only the cuts on the face it skins. Each becomes a span along the face's edge at the span's z0 by
seoul_towerkit_form.edge_span, the rule the face query uses.
- A CUT_STONE cut is a stone surround (collar, junction, truss holes, shoes) and snaps outward to whole piers: every
  slot it overlaps along the face (by more than the face query's EPS) stops over its z range, the stopped stretch
  filled with stone RECESS deep (the slot's stone head and sill), so no slot opens inside one and none is left part
  open. A slot run left shorter than its frame raises.
- A CUT_OPEN cut is an opening (a door, a passage). It snaps outward to whole slots and piers (seoul_towerkit_face.
  open_span, the face query's rule) and, clipped to the span, builds nothing inside: no glass, screen, slot, pier,
  course or joint. Its stone lines it, RECESS deep from the pier face: a reveal plate REVEAL_W wide on each jamb
  (COMPONENT_REVEAL, the reveals' finish), a head SILL_H up the face over it, and a sill SILL_H under it unless its
  foot is the span's foot. A head or sill that would leave under MIN_SIZE to the span's end takes the span's end
  (a head inside the opening's top there, no sill at its foot). Slots and piers outside it stand as they are; a slot
  run left shorter than its frame raises, and so does an opening shorter than MIN_SIZE between its head and sill or
  one taking a frustum's widening end pier.

A chamfer face: solid stone RECESS deep, and the chamfer line up its centre as show nodes (seoul_towerkit_show.Node:
each point on the chamfer's stone face, with the face's outward normal), for show_line with
seoul_towerkit_values.SHOW_CHAMFER, which builds the strip ACCENT_LINE_T proud. The skin builds no line part.

API
    RECESS: a slot's depth behind the pier face. SILL_H: a slot's stone head and sill, up the face. REVEAL_W: a
        pier's reveal plate, across the face.
    COMPONENT_REVEAL, COMPONENT_JOINT, COMPONENT_STEP: the Meta components of the reveal plates, the joint strips
        and the step plates (the courses, heads, sills and slot parts are component PIECE_SLOT).
    ScreenZone(z0, z1, pattern, role, glass_set=None, keep_every=1, opening=None): a screen zone (above); pattern
        one of seoul_towerkit_values.PATTERNS or None, role one of its FINISHES, glass_set in (0, GLASS_SET] or None
        (GLASS_SET), keep_every at least 1, opening (o0, o1) inside z0..z1 or None (z0..z1).
    kept_piers(count, keep_every) -> tuple[bool, ...]: which of a face's count piers (a end to b end) stand through
        a zone: pier k when min(k, count - 1 - k) is a multiple of keep_every, so the end piers always stand and the
        run is symmetric on the face. Pure; ValueError when keep_every is under 1.
    skin(sink, face, z0, z1, *, pattern, joint_pitch, graded=False, cuts=(), screens=(), pier_finish=STONE) ->
        SkinOut; pattern one of seoul_towerkit_values.PATTERNS; joint_pitch the panel joints' pitch in z; graded makes
        the reveals BAND; screens the ScreenZones (they may reach past the span; only their part in it counts);
        pier_finish the piers' courses, ungraded reveals and wedges. Raises ValueError on a span outside the face, an
        unknown face kind or pattern, a face that isn't a symmetric planar trapezoid, a slot run too short for its
        frame, a joint_pitch that leaves no course between joints, a bad or overlapping zone, or a cut overlapping a
        zone.
    joint_count(face, z0, z1, pitch, *, cuts=(), screens=()) -> int: how many JOINT strips (parts of Meta component
        COMPONENT_JOINT) skin(sink, face, z0, z1, joint_pitch=pitch, cuts=cuts, screens=screens) writes when it
        builds; pure, it writes no parts. It shares the skin's frame, pier layout and stubs, joint bands and part
        split, so the two can't disagree; 0 on a chamfer face. Stone cuts stop slots, never piers, so they leave the
        count as it is; open cuts remove the joints of the piers inside them. Raises ValueError as skin does on a
        span outside the face, an unknown face kind, a face that isn't a symmetric planar trapezoid, a pitch that
        leaves no course, an opening skin refuses or a bad zone; a skin that raises for its slots or part limits
        builds nothing, which the count doesn't model.
    Pier(centre, width, normal): a pier's outer-face centre at the skin's top (centre's z = z1), its width along the
        face there, the face's outward normal; brackets hang one over each pier that reaches the top.
    Slot(a, b, z0, z1, normal, lit): one built stretch of a slot (a slot a cut stops, or a zone line or opening
        crosses, is two or more; slots merged over an opening are one): its opening on the face line at its z0 (a -> b
        along the face), its heights, the face's outward normal, and whether its screen glows (a merged one glows
        when any of its slots would).
    SkinOut(piers, slots, chamfer_line): chamfer_line the chamfer face's show nodes, bottom up; empty on a main face.

The suite: python3 studio/context/tests/seoul_towerkit_skin_test.py
"""
from __future__ import annotations

import math
import random
import sys
import zlib
from dataclasses import dataclass, field
from pathlib import Path
from typing import NamedTuple, Optional, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_face as FQ  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_lattice as LT  # noqa: E402
import seoul_towerkit_rhythm as RH  # noqa: E402
import seoul_towerkit_show as SH  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as V  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

_Stop = Tuple[float, float, float, float, str]   # a cut in the frame: (s0, s1) from the centre line, (z0, z1), kind
_Range = Tuple[float, float]

HALF = 0.5
SIDES = (-1, 1)                           # the face's a end and b end, from its centre line
# depths behind the pier face (module docstring)
GLASS_D = V.GLASS_SET
FRAME_D = V.GLASS_SET + V.SCREEN_SET
GLOW_D = FRAME_D + V.FRAME_W
BACK_D = GLOW_D + V.SCREEN_PANEL_T
RECESS = V.SLOT_RECESS        # the back's back face: BACK_D + SCREEN_PANEL_T
SILL_H = V.FRAME_W          # the stone head and sill: the screen frame's width, so they read as the pocket's lip
REVEAL_W = SILL_H           # a pier's reveal plate: the pocket's lip at its sides, as wide as its sill is tall

COMPONENT_REVEAL = "slot_reveal"
COMPONENT_JOINT = "slot_joint"
COMPONENT_STEP = "slot_step"

SOLID = SR.FLAG_STRUCTURAL
TRIM = SR.FLAG_DECOR
LIT = SR.FLAG_DECOR + SR.FLAG_NO_SHADOW


@dataclass(frozen=True)
class Pier:
    centre: F.Point3
    width: float
    normal: F.Point2


@dataclass(frozen=True)
class Slot:
    a: F.Point2
    b: F.Point2
    z0: float
    z1: float
    normal: F.Point2
    lit: bool


@dataclass(frozen=True)
class SkinOut:
    piers: list[Pier]
    slots: list[Slot]
    chamfer_line: list[SH.Node] = field(default_factory=list)


class ScreenZone(NamedTuple):
    z0: float
    z1: float
    pattern: Optional[str]                         # the zone's lattice; None: the frame alone
    role: str                                      # its frame's and lattice's finish
    glass_set: Optional[float] = None              # its glass's outer face behind the pier face; None: GLASS_SET
    keep_every: int = 1                            # kept_piers' step: the piers that stand through the opening
    opening: Optional[tuple[float, float]] = None  # where the other piers are left out; None: z0..z1


@dataclass(frozen=True)
class _Pier:
    """How the piers are built: the joints' pitch, the courses' finish and the reveals'."""
    pitch: float
    course: str
    reveal: str


@dataclass(frozen=True)
class _Screen:
    """A slot stretch's screen: its lattice (None: none), the frame's and lattice's finish, the glass's set."""
    pattern: Optional[str]
    role: str
    glass_set: float


@dataclass(frozen=True)
class _Open:
    """An open cut in the frame: s0..s1 along the face, its void t0..t1 up it (sill bottom, or the span's foot, to
    head top), and whether it has a sill."""
    s0: float
    s1: float
    t0: float
    t1: float
    sill: bool

    def holds(self, s0: float, s1: float) -> bool:
        """Whether the stretch s0..s1 (a slot or a pier) lies inside the opening."""
        return self.s0 - FQ.EPS <= s0 and s1 <= self.s1 + FQ.EPS


@dataclass(frozen=True)
class _Zone:
    """A zone in the span's t: its screen, its opening (t0, t1) and which piers stand through it."""
    t0: float
    t1: float
    screen: _Screen
    opening: tuple[float, float]
    kept: tuple[bool, ...]


def kept_piers(count: int, keep_every: int) -> tuple[bool, ...]:
    """Which of count piers stand through a zone (module docstring)."""
    if keep_every < 1:
        raise ValueError("seoul_towerkit_skin.kept_piers: keep_every %r is under 1" % keep_every)
    return tuple(min(k, count - 1 - k) % keep_every == 0 for k in range(count))


def skin(sink: SK.Sink, face: F.Face, z0: float, z1: float, *, pattern: str, joint_pitch: float,
         graded: bool = False, cuts: Tuple[SP.Cut, ...] = (), screens: Tuple[ScreenZone, ...] = (),
         pier_finish: str = V.STONE) -> SkinOut:
    """The skin of one face between z0 and z1 (module docstring)."""
    if pattern not in V.PATTERNS:
        raise ValueError("seoul_towerkit_skin: unknown pattern %r (expected one of %r)" % (pattern, V.PATTERNS))
    _check_pitch(joint_pitch)
    fr = _frame(face, z0, z1)
    if face.kind == F.FACE_CHAMFER:
        return _chamfer(sink, fr)
    if face.kind == F.FACE_MAIN:
        spans = _slot_spans(fr)
        zones = _zones(fr, screens, len(spans) + 1)
        _check_cuts(cuts, zones, fr)
        how = _Pier(joint_pitch, pier_finish, V.BAND if graded else pier_finish)
        return _main(sink, face, fr, _Screen(pattern, V.BRONZE, V.GLASS_SET), cuts, how, zones)
    raise _unknown_kind(face)


def joint_count(face: F.Face, z0: float, z1: float, pitch: float, *, cuts: Tuple[SP.Cut, ...] = (),
                screens: Tuple[ScreenZone, ...] = ()) -> int:
    """The JOINT strips skin(face, z0, z1, joint_pitch=pitch, cuts=cuts, screens=screens) writes (module docstring):
    each pier piece carries the joint bands inside it, each band split into _pieces parts. cuts stop slots only, so
    the count doesn't read them."""
    _check_pitch(pitch)
    fr = _frame(face, z0, z1)
    if face.kind == F.FACE_CHAMFER:
        return 0
    if face.kind == F.FACE_MAIN:
        spans = _slot_spans(fr)
        piers = _pier_spans(fr, spans)
        zones = _zones(fr, screens, len(piers))
        opens = _openings(fr, spans, _stops_of(face, fr.z0, cuts))
        return sum(_pieces(j1 - j0) for k, p in enumerate(piers) for t0, t1 in _ranges(fr, zones, opens, k, p)
                   for j0, j1 in _joints(fr, pitch, t0, t1))
    raise _unknown_kind(face)


def _check_pitch(pitch: float) -> None:
    if not pitch > V.JOINT_H + V.MIN_SIZE:
        raise ValueError("seoul_towerkit_skin: joint_pitch %r leaves no course between joints %r tall"
                         % (pitch, V.JOINT_H))


def _unknown_kind(face: F.Face) -> ValueError:
    return ValueError("seoul_towerkit_skin: unknown face kind %r (expected one of %r)" % (face.kind, F.FACE_KINDS))


# ---------------------------------------------------------------------------------------------------- zones
def _zone_error(zone: ScreenZone, why: str) -> ValueError:
    return ValueError("seoul_towerkit_skin: screen zone %r: %s" % (zone, why))


def _check_zone(zone: ScreenZone) -> None:
    if not zone.z0 < zone.z1:
        raise _zone_error(zone, "z0 isn't under z1")
    if zone.pattern is not None and zone.pattern not in V.PATTERNS:
        raise _zone_error(zone, "unknown pattern (expected None or one of %r)" % (V.PATTERNS,))
    if zone.role not in V.FINISHES:
        raise _zone_error(zone, "role isn't one of seoul_towerkit_values.FINISHES")
    if zone.glass_set is not None and not 0 < zone.glass_set <= V.GLASS_SET:
        raise _zone_error(zone, "glass_set outside (0, GLASS_SET %r]" % V.GLASS_SET)
    if zone.keep_every < 1:
        raise _zone_error(zone, "keep_every under 1")
    if zone.opening is not None and not zone.z0 <= zone.opening[0] < zone.opening[1] <= zone.z1:
        raise _zone_error(zone, "the opening isn't inside z0..z1")


def _zones(fr: _Frame, screens: Tuple[ScreenZone, ...], piers: int) -> list[_Zone]:
    """The zones that reach into the span, in t, bottom up; checked, and refused when two overlap."""
    for zone in screens:
        _check_zone(zone)
    ordered = sorted(screens, key=lambda zone: zone.z0)
    for lo, hi in zip(ordered, ordered[1:]):
        if hi.z0 < lo.z1:
            raise _zone_error(hi, "overlaps %r" % (lo,))
    out = []
    for zone in ordered:
        if zone.z1 <= fr.z0 or zone.z0 >= fr.z1:
            continue
        o0, o1 = zone.opening if zone.opening is not None else (zone.z0, zone.z1)
        glass = zone.glass_set if zone.glass_set is not None else V.GLASS_SET
        opening = (max(fr.t_of(o0), SILL_H), min(fr.t_of(o1), fr.height - SILL_H))   # stubs keep the span-end lips
        out.append(_Zone(fr.t_of(max(zone.z0, fr.z0)), fr.t_of(min(zone.z1, fr.z1)),
                         _Screen(zone.pattern, zone.role, glass), opening, kept_piers(piers, zone.keep_every)))
    return out


def _check_cuts(cuts: Tuple[SP.Cut, ...], zones: list[_Zone], fr: _Frame) -> None:
    for c in cuts:
        for zone in zones:
            if fr.t_of(c.z0) < zone.t1 and fr.t_of(c.z1) > zone.t0:
                raise ValueError("seoul_towerkit_skin: the cut %r overlaps a screen zone's z" % (c,))


def _absent(zones: list[_Zone], k: int, t: float) -> bool:
    """Whether pier k is left out at t (inside an opening of a zone that doesn't keep it)."""
    return any(not zone.kept[k] and zone.opening[0] < t < zone.opening[1] for zone in zones)


def _pier_pieces(fr: _Frame, zones: list[_Zone], k: int) -> list[tuple[float, float]]:
    """Pier k's pieces up the span (t0, t1): the whole span, less the openings of the zones that leave it out."""
    out, t = [], 0.0
    for zone in zones:
        if zone.kept[k]:
            continue
        o0, o1 = zone.opening
        if o0 > t:
            out.append((t, o0))
        t = max(t, o1)
    if t < fr.height:
        out.append((t, fr.height))
    return out


def _screen_at(zones: list[_Zone], default: _Screen, t: float) -> _Screen:
    return next((zone.screen for zone in zones if zone.t0 < t < zone.t1), default)


def _lines(zones: list[_Zone]) -> list[float]:
    """Where a slot's layers split: every zone's ends and opening ends, in t."""
    return sorted({t for zone in zones for t in (zone.t0, zone.t1, zone.opening[0], zone.opening[1])})


# ---------------------------------------------------------------------------------------------------- the frame
@dataclass(frozen=True)
class _Frame:
    """A span's frame: s along the face from its centre line, t up its plane from z0 (slant), d in from its plane."""
    c0: F.Point3            # the centre line at z0
    u: F.Point3             # along the face, a to b (level)
    w: F.Point3             # up the face's plane
    n: F.Point3             # outward, square to u and w
    height: float           # the span's slant length
    z0: float
    z1: float
    half_n: float           # half the face's length at the narrower end
    half_w: float           # at the wider end
    t_narrow: float         # t of the narrower end
    t_wide: float           # t of the wider end
    turn: tuple[float, float, float]   # yaw, pitch, roll putting a part's X along u and Y along w

    def at(self, s: float, t: float, d: float) -> F.Point3:
        return TR.add(TR.add(self.c0, TR.scale(self.u, s)), TR.add(TR.scale(self.w, t), TR.scale(self.n, -d)))

    def t_of(self, z: float) -> float:
        return (z - self.z0) / (self.z1 - self.z0) * self.height

    def z_of(self, t: float) -> float:
        return self.z0 + t / self.height * (self.z1 - self.z0)

    def half_at(self, t: float) -> float:
        """Half the face's length at t."""
        k = abs(t - self.t_narrow) / self.height
        return self.half_n + (self.half_w - self.half_n) * k


def _edge(face: F.Face, z: float) -> tuple[F.Point3, F.Point3]:
    """The face's edge points a, b at height z (Face.edge_at), with their z."""
    a, b = face.edge_at(z)
    return (a[0], a[1], z), (b[0], b[1], z)


def _frame(face: F.Face, z0: float, z1: float) -> _Frame:
    if not (face.z0 - TR.UNIT_EPS <= z0 < z1 <= face.z1 + TR.UNIT_EPS):
        raise ValueError("seoul_towerkit_skin: the span %r..%r is outside the face's %r..%r"
                         % (z0, z1, face.z0, face.z1))
    a0, b0 = _edge(face, z0)
    a1, b1 = _edge(face, z1)
    u = TR.unit(TR.sub(b0, a0), "skin")
    if TR.dot(TR.unit(TR.sub(b1, a1), "skin"), u) < 1 - TR.RIGHT_TOL:
        raise ValueError("seoul_towerkit_skin: face %d's top and bottom edges aren't parallel" % face.index)
    c0, c1 = TR.scale(TR.add(a0, b0), HALF), TR.scale(TR.add(a1, b1), HALF)
    rise = TR.sub(c1, c0)
    height = TR.length(rise)
    w = TR.scale(rise, 1 / height)
    if abs(TR.dot(w, u)) > TR.RIGHT_TOL:
        raise ValueError("seoul_towerkit_skin: face %d isn't a symmetric trapezoid (its centre line leans along it)"
                         % face.index)
    n = TR.unit(TR.cross(u, w), "skin")
    if n[0] * face.normal[0] + n[1] * face.normal[1] < 0:
        n = TR.scale(n, -1)
    if abs(TR.dot(TR.sub(a1, c0), n)) > TR.UNIT_EPS:
        raise ValueError("seoul_towerkit_skin: face %d isn't planar" % face.index)
    h0, h1 = TR.length(TR.sub(b0, a0)) * HALF, TR.length(TR.sub(b1, a1)) * HALF
    narrow_top = h1 < h0
    return _Frame(c0, u, w, n, height, z0, z1, min(h0, h1), max(h0, h1), height if narrow_top else 0.0,
                  0.0 if narrow_top else height, TR.angles(u, w))


# ---------------------------------------------------------------------------------------------------- parts
def _pieces(tall: float) -> int:
    """How many parts _slab splits a box tall along t into: none longer than MAX_SIZE."""
    return math.ceil(tall / V.MAX_SIZE)


def _slab(sink: SK.Sink, fr: _Frame, piece: str, meta: int, finish: str, flags: str,
          s: tuple[float, float], t: tuple[float, float], d: tuple[float, float]) -> list[int]:
    """A box in the face frame over s, t and d, split along t into pieces no longer than MAX_SIZE."""
    across, deep, tall = s[1] - s[0], d[1] - d[0], t[1] - t[0]
    if min(across, deep, tall) < V.MIN_SIZE or max(across, deep) > V.MAX_SIZE:
        raise ValueError("seoul_towerkit_skin: a part %r x %r x %r outside the part limits" % (across, deep, tall))
    pieces = _pieces(tall)
    step = tall / pieces
    yaw, pitch, roll = fr.turn
    out = []
    for i in range(pieces):
        c = fr.at((s[0] + s[1]) * HALF, t[0] + (i + HALF) * step, (d[0] + d[1]) * HALF)
        out.append(sink.box(piece, c[0], c[1], c[2], across, deep, step, yaw, pitch, roll, finish=finish, meta=meta,
                            flags=flags))
    return out


def _stone(sink: SK.Sink, fr: _Frame, meta: int, s0: float, s1: float, t0: float, t1: float,
           finish: str = V.STONE) -> None:
    _slab(sink, fr, V.PIECE_SLOT, meta, finish, SOLID, (s0, s1), (t0, t1), (0.0, RECESS))


def _tapers(sink: SK.Sink, fr: _Frame, meta: int, finish: str = V.STONE) -> None:
    """A frustum's widening past the narrower length at each end: a stone triangle RECESS deep."""
    if fr.half_w - fr.half_n < TR.MIN_LEG:
        return
    for side in SIDES:
        sink.triangle(V.PIECE_SLOT, fr.at(side * fr.half_n, fr.t_wide, 0.0), fr.at(side * fr.half_n, fr.t_narrow, 0.0),
                      fr.at(side * fr.half_w, fr.t_wide, 0.0), RECESS, finish=finish, meta=meta, flags=SOLID,
                      inside=fr.at(0.0, fr.t_wide, RECESS))


# ---------------------------------------------------------------------------------------------------- chamfer
def _chamfer(sink: SK.Sink, fr: _Frame) -> SkinOut:
    meta = sink.meta(V.PIECE_SLOT, V.PIECE_SLOT)
    _stone(sink, fr, meta, -fr.half_n, fr.half_n, 0.0, fr.height)
    _tapers(sink, fr, meta)
    return SkinOut([], [], [(fr.at(0.0, 0.0, 0.0), fr.n), (fr.at(0.0, fr.height, 0.0), fr.n)])


# ---------------------------------------------------------------------------------------------------- main
def _main(sink: SK.Sink, face: F.Face, fr: _Frame, default: _Screen, cuts: Tuple[SP.Cut, ...], how: _Pier,
          zones: list[_Zone]) -> SkinOut:
    spans = _slot_spans(fr)
    stone, lattice = sink.meta(V.PIECE_SLOT, V.PIECE_SLOT), sink.meta(V.PIECE_LATTICE, V.PIECE_LATTICE)
    centred = _stops_of(face, fr.z0, cuts)
    opens = _openings(fr, spans, centred)
    piers = _piers(sink, face, fr, stone, spans, how, (zones, opens))
    _linings(sink, fr, stone, how.reveal, opens)
    dark = _dark(sink, face, fr.z0, len(spans))
    stops = [c for c in centred if c[4] == V.CUT_STONE]
    lines = [fr.z_of(t) for t in _lines(zones)]
    step = sink.meta(V.PIECE_SLOT, COMPONENT_STEP)
    slots = []
    for i, (s0, s1) in enumerate(spans):
        voids = [(fr.z_of(o.t0), fr.z_of(o.t1)) for o in opens if o.holds(s0, s1)]
        runs = _runs(fr, s0, s1, stops + [(s0, s1, v0, v1, V.CUT_OPEN) for v0, v1 in voids])
        _stops(sink, fr, stone, (s0, s1), runs, voids)
        for r0, r1 in runs:
            pieces = _split(r0, r1, lines)
            for z0, z1 in pieces:
                t0, t1 = fr.t_of(z0), fr.t_of(z1)
                mid = (t0 + t1) * HALF
                if _absent(zones, i, mid):
                    continue                     # merged into the slot on its left
                j = i
                while j + 1 < len(spans) and _absent(zones, j + 1, mid):
                    j += 1
                lit = any(k not in dark for k in range(i, j + 1))
                screen = _screen_at(zones, default, mid)
                _slot_run(sink, fr, (stone, lattice), screen, (s0, spans[j][1]), (t0, t1), not lit)
                slots.append(_slot(face, fr, s0, spans[j][1], z0, z1, lit))
            _steps(sink, fr, step, how.course, (s0, s1), pieces, default, zones)
    return SkinOut(piers, slots)


def _split(z0: float, z1: float, lines: list[float]) -> list[tuple[float, float]]:
    """z0..z1 split at every line strictly inside it."""
    edges = [z0] + [z for z in lines if z0 < z < z1] + [z1]
    return list(zip(edges, edges[1:]))


def _steps(sink: SK.Sink, fr: _Frame, meta: int, finish: str, s: tuple[float, float],
           pieces: list[tuple[float, float]], default: _Screen, zones: list[_Zone]) -> None:
    """A step plate at each line between two of a slot's stretches (z0, z1) whose glass sets differ: on the deeper
    side, SILL_H up the face, from the shallower glass's face back to the deeper's."""
    sets = [_screen_at(zones, default, (fr.t_of(z0) + fr.t_of(z1)) * HALF).glass_set for z0, z1 in pieces]
    for k in range(len(pieces) - 1):
        lo, hi = sets[k], sets[k + 1]
        if lo == hi:
            continue
        line = fr.t_of(pieces[k][1])
        t = (line - SILL_H, line) if lo > hi else (line, line + SILL_H)
        _slab(sink, fr, V.PIECE_SLOT, meta, finish, SOLID, s, t, (min(lo, hi), max(lo, hi)))


def _slot_spans(fr: _Frame) -> list[tuple[float, float]]:
    """The slots along the face (s0, s1) from its centre line: the rhythm at the narrower length, centred."""
    return [(s0 - fr.half_n, s1 - fr.half_n) for s0, s1 in RH.slots(2 * fr.half_n)]


def _pier_spans(fr: _Frame, spans: list[tuple[float, float]]) -> list[tuple[float, float]]:
    """The piers (s0, s1) between and beside the slots at the narrower length, a end to b end; a face with no slot
    is one pier."""
    edges = [-fr.half_n] + [s for span in spans for s in span] + [fr.half_n]
    return [(edges[2 * k], edges[2 * k + 1]) for k in range(len(edges) // 2)]


def _piers(sink: SK.Sink, face: F.Face, fr: _Frame, meta: int, spans: list[tuple[float, float]],
           how: _Pier, gaps: tuple[list[_Zone], list[_Open]]) -> list[Pier]:
    """The stone between and beside the slots, each pier over its ranges (less the zones' openings that leave it out
    and the open cuts it stands in); each Pier that a zone doesn't stop short of the span's top, as it stands there."""
    zones, opens = gaps
    piers = _pier_spans(fr, spans)
    last = len(piers) - 1
    metas = (meta, sink.meta(V.PIECE_SLOT, COMPONENT_REVEAL), sink.meta(V.PIECE_SLOT, COMPONENT_JOINT))
    top_half = fr.half_at(fr.height)
    out = []
    for k, (s0, s1) in enumerate(piers):
        for t in _ranges(fr, zones, opens, k, (s0, s1)):
            _pier(sink, fr, metas, how, (s0, s1), (k > 0, k < last), t)
        pieces = _pier_pieces(fr, zones, k)
        if len(pieces) == 0 or pieces[-1][1] < fr.height:
            continue
        lo = -top_half if k == 0 else s0
        hi = top_half if k == last else s1
        out.append(Pier(fr.at((lo + hi) * HALF, fr.height, 0.0), hi - lo, face.normal))
    _tapers(sink, fr, meta, how.course)
    return out


def _pier(sink: SK.Sink, fr: _Frame, metas: tuple[int, int, int], how: _Pier, s: tuple[float, float],
          reveals: tuple[bool, bool], t: tuple[float, float]) -> None:
    """One pier piece over t: a reveal plate on each side facing a slot, and between them courses with the recessed
    joints."""
    stone, reveal, joint = metas
    s0, s1 = s
    t0, t1 = t
    if reveals[0]:
        _slab(sink, fr, V.PIECE_SLOT, reveal, how.reveal, SOLID, (s0, s0 + REVEAL_W), t, (0.0, RECESS))
        s0 += REVEAL_W
    if reveals[1]:
        _slab(sink, fr, V.PIECE_SLOT, reveal, how.reveal, SOLID, (s1 - REVEAL_W, s1), t, (0.0, RECESS))
        s1 -= REVEAL_W
    for j0, j1 in _joints(fr, how.pitch, t0, t1):
        _stone(sink, fr, stone, s0, s1, t0, j0, how.course)
        _slab(sink, fr, V.PIECE_SLOT, joint, V.JOINT, SOLID, (s0, s1), (j0, j1), (V.JOINT_D, RECESS))
        t0 = j1
    _stone(sink, fr, stone, s0, s1, t0, t1, how.course)


def _minus(r: _Range, voids: list[_Range]) -> list[_Range]:
    """r less the voids, ascending; pieces no longer than the face query's EPS left out."""
    out, at = [], r[0]
    for v0, v1 in sorted(voids):
        hi = min(v0, r[1])
        if hi - at > FQ.EPS:
            out.append((at, hi))
        at = max(at, v1)
    if r[1] - at > FQ.EPS:
        out.append((at, r[1]))
    return out


def _ranges(fr: _Frame, zones: list[_Zone], opens: list[_Open], k: int, s: tuple[float, float]) -> list[_Range]:
    """Pier k's t ranges: its pieces (_pier_pieces) less the void of each opening it stands in."""
    voids = [(o.t0, o.t1) for o in opens if o.holds(s[0], s[1])]
    return [r for piece in _pier_pieces(fr, zones, k) for r in _minus(piece, voids)]


def _openings(fr: _Frame, spans: list[tuple[float, float]], cuts: list[_Stop]) -> list[_Open]:
    """The open cuts holding part of the span, snapped out to whole slots and piers, clipped to the span, with their
    head and sill placed (module docstring)."""
    edges = [-fr.half_n] + [e for span in spans for e in span] + [fr.half_n]
    out = []
    for c0, c1, z0, z1, kind in cuts:
        if kind != V.CUT_OPEN or z1 <= fr.z0 or z0 >= fr.z1:
            continue
        lo, hi = FQ.open_span(c0, c1, edges)
        if (lo < edges[1] or hi > edges[-2]) and fr.half_w - fr.half_n >= TR.MIN_LEG:
            raise ValueError("seoul_towerkit_skin: an open cut %r..%r takes a frustum's widening end pier" % (c0, c1))
        t0, t1 = fr.t_of(max(z0, fr.z0)), fr.t_of(min(z1, fr.z1))
        sill = t0 - SILL_H >= V.MIN_SIZE
        t0 = t0 - SILL_H if sill else 0.0
        t1 = t1 + SILL_H if fr.height - t1 - SILL_H >= V.MIN_SIZE else fr.height
        if t1 - t0 - SILL_H * (2 if sill else 1) < V.MIN_SIZE:
            raise ValueError("seoul_towerkit_skin: an open cut %r..%r leaves no opening between its head and sill"
                             % (z0, z1))
        out.append(_Open(lo, hi, t0, t1, sill))
    return out


def _linings(sink: SK.Sink, fr: _Frame, stone: int, finish: str, opens: list[_Open]) -> None:
    """Each opening's stone: its head, its sill, and a reveal plate on each jamb between them, RECESS deep."""
    if len(opens) == 0:
        return
    reveal = sink.meta(V.PIECE_SLOT, COMPONENT_REVEAL)
    for o in opens:
        foot = o.t0 + SILL_H if o.sill else o.t0
        top = o.t1 - SILL_H
        _stone(sink, fr, stone, o.s0, o.s1, top, o.t1)
        if o.sill:
            _stone(sink, fr, stone, o.s0, o.s1, o.t0, foot)
        for j in ((o.s0, o.s0 + REVEAL_W), (o.s1 - REVEAL_W, o.s1)):
            _slab(sink, fr, V.PIECE_SLOT, reveal, finish, SOLID, j, (foot, top), (0.0, RECESS))


def _joints(fr: _Frame, pitch: float, t0: float, t1: float) -> list[tuple[float, float]]:
    """The joints' bands up a pier piece t0..t1: JOINT_H tall, centred where z crosses a multiple of pitch, each
    leaving at least MIN_SIZE of course to the piece's ends."""
    out = []
    for j in range(math.floor(fr.z0 / pitch) + 1, math.ceil(fr.z1 / pitch)):
        t = fr.t_of(j * pitch)
        j0, j1 = t - V.JOINT_H * HALF, t + V.JOINT_H * HALF
        if j0 - t0 >= V.MIN_SIZE and t1 - j1 >= V.MIN_SIZE:
            out.append((j0, j1))
    return out


def _dark(sink: SK.Sink, face: F.Face, z0: float, n: int) -> set[int]:
    seed = zlib.crc32(repr((sink.prefix, face.a0, face.b0, z0)).encode())
    return set(random.Random(seed).sample(range(n), math.floor(V.NIGHT_DARK_SHARE * n + HALF)))


def _stops_of(face: F.Face, z: float, cuts: Tuple[SP.Cut, ...]) -> list[_Stop]:
    """The cuts as spans along the face's edge at z (form.edge_span), from its centre line."""
    ea, eb = face.edge_at(z)
    half = math.dist(ea, eb) * HALF
    out = []
    for c in cuts:
        lo, hi = F.edge_span(ea, eb, c.a, c.b)
        out.append((lo - half, hi - half, c.z0, c.z1, c.kind))
    return out


def _runs(fr: _Frame, s0: float, s1: float, cuts: list[_Stop]) -> list[tuple[float, float]]:
    """The slot's z stretches left open by the cuts that overlap it in s (each snapped out to whole piers) and by its
    stone head and sill at the span's ends."""
    stops = sorted((max(c[2], fr.z0), min(c[3], fr.z1)) for c in cuts
                   if c[0] < s1 - FQ.EPS and c[1] > s0 + FQ.EPS and c[2] < fr.z1 and c[3] > fr.z0)
    runs, z = [], fr.z0
    for c0, c1 in stops:
        if c0 > z:
            runs.append((z, c0))
        z = max(z, c1)
    if z < fr.z1:
        runs.append((z, fr.z1))
    lip = SILL_H * (fr.z1 - fr.z0) / fr.height       # SILL_H up the face, as a height
    if len(runs) > 0 and runs[0][0] == fr.z0:
        runs[0] = (fr.z0 + lip, runs[0][1])
    if len(runs) > 0 and runs[-1][1] == fr.z1:
        runs[-1] = (runs[-1][0], fr.z1 - lip)
    return runs


def _stops(sink: SK.Sink, fr: _Frame, meta: int, s: tuple[float, float], runs: list[tuple[float, float]],
           voids: list[_Range]) -> None:
    """Stone over a slot's z where it isn't a run or an opening's void: its heads and sills at the span's ends and
    round the stone cuts."""
    z = fr.z0
    for r0, r1 in runs + [(fr.z1, fr.z1)]:
        for f0, f1 in _minus((z, r0), voids):
            _stone(sink, fr, meta, s[0], s[1], fr.t_of(f0), fr.t_of(f1))
        z = r1


def _slot(face: F.Face, fr: _Frame, s0: float, s1: float, z0: float, z1: float, lit: bool) -> Slot:
    t = fr.t_of(z0)
    a, b = fr.at(s0, t, 0.0), fr.at(s1, t, 0.0)
    return Slot((a[0], a[1]), (b[0], b[1]), z0, z1, face.normal, lit)


def _slot_run(sink: SK.Sink, fr: _Frame, metas: tuple[int, int], screen: _Screen, s: tuple[float, float],
              t: tuple[float, float], dark: bool) -> None:
    """One slot's stretch between z0, z1, cuts or zone lines: glass, frame, lattice, glow and back, the layers moved
    forward with the screen's glass set and the back reaching RECESS."""
    stone, lattice = metas
    (s0, s1), (t0, t1) = s, t
    f = V.FRAME_W
    if t1 - t0 < 2 * f + V.MIN_SIZE:
        raise ValueError("seoul_towerkit_skin: a slot run %r..%r is too short for its frame" % (t0, t1))
    shift = V.GLASS_SET - screen.glass_set
    glass_d, frame_d, glow_d, back_d = GLASS_D - shift, FRAME_D - shift, GLOW_D - shift, BACK_D - shift
    _slab(sink, fr, V.PIECE_SLOT, stone, V.GLASS, SOLID, s, t, (glass_d, glass_d + V.GLASS_T))
    for fs, ft in (((s0, s0 + f), t), ((s1 - f, s1), t), ((s0 + f, s1 - f), (t0, t0 + f)),
                   ((s0 + f, s1 - f), (t1 - f, t1))):
        _slab(sink, fr, V.PIECE_SLOT, stone, screen.role, TRIM, fs, ft, (frame_d, frame_d + f))
    if screen.pattern is not None:
        _bars(sink, fr, lattice, (screen.pattern, screen.role), (s0 + f, t0 + f), (s1 - s0 - 2 * f, t1 - t0 - 2 * f),
              frame_d + f * HALF)
    if not dark:
        for g in _panels(fr, t0, t1):
            for part in _slab(sink, fr, V.PIECE_SLOT, stone, V.GLOW, LIT, s, g, (glow_d, glow_d + V.SCREEN_PANEL_T)):
                sink.name(part, V.PANEL)
    _slab(sink, fr, V.PIECE_SLOT, stone, V.DARK_SCREEN, TRIM, s, t, (back_d, RECESS))


def _bars(sink: SK.Sink, fr: _Frame, meta: int, look: tuple[str, str], origin: tuple[float, float],
          size: tuple[float, float], d: float) -> None:
    """The lattice (pattern, finish) in a frame's opening at origin, size wide and tall, its bars' centres d deep."""
    pattern, finish = look
    for (x0, y0), (x1, y1) in LT.bars(pattern, size[0], size[1]):
        sink.member(V.PIECE_LATTICE, fr.at(origin[0] + x0, origin[1] + y0, d), fr.at(origin[0] + x1, origin[1] + y1, d),
                    V.LATTICE_BAR, V.LATTICE_BAR, finish=finish, meta=meta, flags=TRIM, up=fr.n)


def _panels(fr: _Frame, t0: float, t1: float) -> list[tuple[float, float]]:
    """t0..t1 split where z crosses a multiple of NIGHT_PANEL_H; a piece under MIN_SIZE joins its neighbour."""
    k = (fr.z1 - fr.z0) / fr.height
    z0, z1 = fr.z0 + t0 * k, fr.z0 + t1 * k
    first, last = math.floor(z0 / V.NIGHT_PANEL_H) + 1, math.ceil(z1 / V.NIGHT_PANEL_H)
    edges = [t0] + [fr.t_of(j * V.NIGHT_PANEL_H) for j in range(first, last)] + [t1]
    kept = [edges[0]]
    for e in edges[1:-1]:
        if e - kept[-1] >= V.MIN_SIZE and t1 - e >= V.MIN_SIZE:
            kept.append(e)
    kept.append(t1)
    return list(zip(kept, kept[1:]))
