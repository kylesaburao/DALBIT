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

The piers (the layered palette, brief 60): each pier is STONE courses RECESS deep with a recessed panel joint
(JOINT, JOINT_H up the face, from JOINT_D behind the pier face back to RECESS) between them, so the pier face stays
flush either side of each joint. The joints sit where z crosses a multiple of the caller's joint_pitch (the caller
computes it once per tower with seoul_towerkit_values.joint_pitch; the skin never does), so every face and span shares
the tower's joint lines; a joint that would leave a course under MIN_SIZE at a span end is left out (a band or cap
closes the span there). Each side of a pier that faces a slot is its reveal: a plate REVEAL_W wide the pier's height
and RECESS deep, so the joints cross the pier face between its reveals. The reveals are STONE, or BAND when graded
(the tower's top segment, seoul_towerkit_values.grade_z); graded changes no geometry and nothing else's finish.
Joints run on the piers only: the chamfer face, the heads, sills and cut fills, and a frustum's end-pier wedges have
none.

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
    COMPONENT_REVEAL, COMPONENT_JOINT: the Meta components of the reveal plates and the joint strips (the courses,
        heads, sills and slot parts are component PIECE_SLOT).
    skin(sink, face, z0, z1, *, pattern, joint_pitch, graded=False, cuts=()) -> SkinOut; pattern one of
        seoul_towerkit_values.PATTERNS; joint_pitch the panel joints' pitch in z; graded makes the reveals BAND.
        Raises ValueError on a span outside the face, an unknown face kind or pattern, a face that isn't a symmetric
        planar trapezoid, a slot run too short for its frame, or a joint_pitch that leaves no course between joints.
    joint_count(face, z0, z1, pitch, *, cuts=()) -> int: how many JOINT strips (parts of Meta component
        COMPONENT_JOINT) skin(sink, face, z0, z1, joint_pitch=pitch, cuts=cuts) writes when it builds; pure, it writes
        no parts. It shares the skin's frame, pier layout, joint bands and part split, so the two can't disagree; 0 on
        a chamfer face. Stone cuts stop slots, never piers, so they leave the count as it is; open cuts remove the
        joints of the piers inside them. Raises ValueError as skin does on a span outside the face, an unknown face
        kind, a face that isn't a symmetric planar trapezoid, a pitch that leaves no course or an opening skin
        refuses; a skin that raises for its slots or part limits builds nothing, which the count
        doesn't model.
    Pier(centre, width, normal): a pier's outer-face centre at the skin's top (centre's z = z1), its width along the
        face there, the face's outward normal; brackets hang one over each pier.
    Slot(a, b, z0, z1, normal, lit): one open stretch of a slot (a slot a cut stops is two): its opening on the face
        line at its z0 (a -> b along the face), its heights, the face's outward normal, and whether its screen glows.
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
from typing import Tuple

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


@dataclass(frozen=True)
class _Pier:
    """How the piers are built: the joints' bands up the face (t0, t1) and the reveals' finish."""
    joints: list[tuple[float, float]]
    reveal: str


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


def skin(sink: SK.Sink, face: F.Face, z0: float, z1: float, *, pattern: str, joint_pitch: float,
         graded: bool = False, cuts: Tuple[SP.Cut, ...] = ()) -> SkinOut:
    """The skin of one face between z0 and z1 (module docstring)."""
    if pattern not in V.PATTERNS:
        raise ValueError("seoul_towerkit_skin: unknown pattern %r (expected one of %r)" % (pattern, V.PATTERNS))
    _check_pitch(joint_pitch)
    fr = _frame(face, z0, z1)
    if face.kind == F.FACE_CHAMFER:
        return _chamfer(sink, fr)
    if face.kind == F.FACE_MAIN:
        return _main(sink, face, fr, pattern, cuts, _Pier(_joints(fr, joint_pitch), V.BAND if graded else V.STONE))
    raise _unknown_kind(face)


def joint_count(face: F.Face, z0: float, z1: float, pitch: float, *, cuts: Tuple[SP.Cut, ...] = ()) -> int:
    """The JOINT strips skin(face, z0, z1, joint_pitch=pitch, cuts=cuts) writes (module docstring): every pier carries
    each joint band over each of its ranges (less the openings it stands in), each band split into _pieces parts;
    stone cuts stop slots only, so the count reads only the open ones."""
    _check_pitch(pitch)
    fr = _frame(face, z0, z1)
    if face.kind == F.FACE_CHAMFER:
        return 0
    if face.kind == F.FACE_MAIN:
        joints, spans = _joints(fr, pitch), _slot_spans(fr)
        opens = _openings(fr, spans, _stops_of(face, fr.z0, cuts))
        return sum(_pieces(j1 - j0) for p in _pier_spans(fr, spans) for r0, r1 in _ranges(fr, p, opens)
                   for j0, j1 in _inside(joints, r0, r1))
    raise _unknown_kind(face)


def _check_pitch(pitch: float) -> None:
    if not pitch > V.JOINT_H + V.MIN_SIZE:
        raise ValueError("seoul_towerkit_skin: joint_pitch %r leaves no course between joints %r tall"
                         % (pitch, V.JOINT_H))


def _unknown_kind(face: F.Face) -> ValueError:
    return ValueError("seoul_towerkit_skin: unknown face kind %r (expected one of %r)" % (face.kind, F.FACE_KINDS))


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


def _stone(sink: SK.Sink, fr: _Frame, meta: int, s0: float, s1: float, t0: float, t1: float) -> None:
    _slab(sink, fr, V.PIECE_SLOT, meta, V.STONE, SOLID, (s0, s1), (t0, t1), (0.0, RECESS))


def _tapers(sink: SK.Sink, fr: _Frame, meta: int) -> None:
    """A frustum's widening past the narrower length at each end: a stone triangle RECESS deep."""
    if fr.half_w - fr.half_n < TR.MIN_LEG:
        return
    for side in SIDES:
        sink.triangle(V.PIECE_SLOT, fr.at(side * fr.half_n, fr.t_wide, 0.0), fr.at(side * fr.half_n, fr.t_narrow, 0.0),
                      fr.at(side * fr.half_w, fr.t_wide, 0.0), RECESS, finish=V.STONE, meta=meta, flags=SOLID,
                      inside=fr.at(0.0, fr.t_wide, RECESS))


# ---------------------------------------------------------------------------------------------------- chamfer
def _chamfer(sink: SK.Sink, fr: _Frame) -> SkinOut:
    meta = sink.meta(V.PIECE_SLOT, V.PIECE_SLOT)
    _stone(sink, fr, meta, -fr.half_n, fr.half_n, 0.0, fr.height)
    _tapers(sink, fr, meta)
    return SkinOut([], [], [(fr.at(0.0, 0.0, 0.0), fr.n), (fr.at(0.0, fr.height, 0.0), fr.n)])


# ---------------------------------------------------------------------------------------------------- main
def _main(sink: SK.Sink, face: F.Face, fr: _Frame, pattern: str, cuts: Tuple[SP.Cut, ...], how: _Pier) -> SkinOut:
    spans = _slot_spans(fr)
    stone, lattice = sink.meta(V.PIECE_SLOT, V.PIECE_SLOT), sink.meta(V.PIECE_LATTICE, V.PIECE_LATTICE)
    centred = _stops_of(face, fr.z0, cuts)
    opens = _openings(fr, spans, centred)
    piers = _piers(sink, face, fr, stone, spans, how, opens)
    _linings(sink, fr, stone, how.reveal, opens)
    dark = _dark(sink, face, fr.z0, len(spans))
    stops = [c for c in centred if c[4] == V.CUT_STONE]
    slots = []
    for i, (s0, s1) in enumerate(spans):
        voids = [(fr.z_of(o.t0), fr.z_of(o.t1)) for o in opens if o.holds(s0, s1)]
        runs = _runs(fr, s0, s1, stops + [(s0, s1, v0, v1, V.CUT_OPEN) for v0, v1 in voids])
        _stops(sink, fr, stone, (s0, s1), runs, voids)
        for r0, r1 in runs:
            _slot_run(sink, fr, (stone, lattice), pattern, (s0, s1), (fr.t_of(r0), fr.t_of(r1)), i in dark)
            slots.append(_slot(face, fr, s0, s1, r0, r1, i not in dark))
    return SkinOut(piers, slots)


def _slot_spans(fr: _Frame) -> list[tuple[float, float]]:
    """The slots along the face (s0, s1) from its centre line: the rhythm at the narrower length, centred."""
    return [(s0 - fr.half_n, s1 - fr.half_n) for s0, s1 in RH.slots(2 * fr.half_n)]


def _pier_spans(fr: _Frame, spans: list[tuple[float, float]]) -> list[tuple[float, float]]:
    """The piers (s0, s1) between and beside the slots at the narrower length, a end to b end; a face with no slot
    is one pier."""
    edges = [-fr.half_n] + [s for span in spans for s in span] + [fr.half_n]
    return [(edges[2 * k], edges[2 * k + 1]) for k in range(len(edges) // 2)]


def _piers(sink: SK.Sink, face: F.Face, fr: _Frame, meta: int, spans: list[tuple[float, float]],
           how: _Pier, opens: list[_Open]) -> list[Pier]:
    """The stone between and beside the slots; each Pier as it stands at the span's top."""
    piers = _pier_spans(fr, spans)
    last = len(piers) - 1
    metas = (meta, sink.meta(V.PIECE_SLOT, COMPONENT_REVEAL), sink.meta(V.PIECE_SLOT, COMPONENT_JOINT))
    top_half = fr.half_at(fr.height)
    out = []
    for k, (s0, s1) in enumerate(piers):
        _pier(sink, fr, metas, how, (s0, s1), (k > 0, k < last), _ranges(fr, (s0, s1), opens))
        lo = -top_half if k == 0 else s0
        hi = top_half if k == last else s1
        out.append(Pier(fr.at((lo + hi) * HALF, fr.height, 0.0), hi - lo, face.normal))
    _tapers(sink, fr, meta)
    return out


def _pier(sink: SK.Sink, fr: _Frame, metas: tuple[int, int, int], how: _Pier, s: tuple[float, float],
          reveals: tuple[bool, bool], ranges: list[_Range]) -> None:
    """One pier over each of its t ranges (the span, less any opening it stands in): a reveal plate on each side
    facing a slot, and between them STONE courses with the recessed joints."""
    stone, reveal, joint = metas
    for r0, r1 in ranges:
        s0, s1 = s
        if reveals[0]:
            _slab(sink, fr, V.PIECE_SLOT, reveal, how.reveal, SOLID, (s0, s0 + REVEAL_W), (r0, r1), (0.0, RECESS))
            s0 += REVEAL_W
        if reveals[1]:
            _slab(sink, fr, V.PIECE_SLOT, reveal, how.reveal, SOLID, (s1 - REVEAL_W, s1), (r0, r1), (0.0, RECESS))
            s1 -= REVEAL_W
        t = r0
        for j0, j1 in _inside(how.joints, r0, r1):
            _stone(sink, fr, stone, s0, s1, t, j0)
            _slab(sink, fr, V.PIECE_SLOT, joint, V.JOINT, SOLID, (s0, s1), (j0, j1), (V.JOINT_D, RECESS))
            t = j1
        _stone(sink, fr, stone, s0, s1, t, r1)


def _inside(joints: list[_Range], r0: float, r1: float) -> list[_Range]:
    """The joint bands inside r0..r1 leaving at least MIN_SIZE of course to each end."""
    return [(j0, j1) for j0, j1 in joints if j0 >= r0 + V.MIN_SIZE and r1 - j1 >= V.MIN_SIZE]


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


def _ranges(fr: _Frame, s: tuple[float, float], opens: list[_Open]) -> list[_Range]:
    """A pier's t ranges: the span less the void of each opening it stands in."""
    return _minus((0.0, fr.height), [(o.t0, o.t1) for o in opens if o.holds(s[0], s[1])])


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


def _joints(fr: _Frame, pitch: float) -> list[tuple[float, float]]:
    """The joints' bands up the face (t0, t1): JOINT_H tall, centred where z crosses a multiple of pitch, each leaving
    at least MIN_SIZE of course to the span's ends."""
    out = []
    for j in range(math.floor(fr.z0 / pitch) + 1, math.ceil(fr.z1 / pitch)):
        t = fr.t_of(j * pitch)
        t0, t1 = t - V.JOINT_H * HALF, t + V.JOINT_H * HALF
        if t0 >= V.MIN_SIZE and fr.height - t1 >= V.MIN_SIZE:
            out.append((t0, t1))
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


def _slot_run(sink: SK.Sink, fr: _Frame, metas: tuple[int, int], pattern: str, s: tuple[float, float],
              t: tuple[float, float], dark: bool) -> None:
    """One slot's stretch between z0, z1 or cuts: glass, frame, lattice, glow and back."""
    stone, lattice = metas
    (s0, s1), (t0, t1) = s, t
    f = V.FRAME_W
    if t1 - t0 < 2 * f + V.MIN_SIZE:
        raise ValueError("seoul_towerkit_skin: a slot run %r..%r is too short for its frame" % (t0, t1))
    _slab(sink, fr, V.PIECE_SLOT, stone, V.GLASS, SOLID, s, t, (GLASS_D, GLASS_D + V.GLASS_T))
    frame_d = (FRAME_D, FRAME_D + f)
    for fs, ft in (((s0, s0 + f), t), ((s1 - f, s1), t), ((s0 + f, s1 - f), (t0, t0 + f)),
                   ((s0 + f, s1 - f), (t1 - f, t1))):
        _slab(sink, fr, V.PIECE_SLOT, stone, V.BRONZE, TRIM, fs, ft, frame_d)
    _bars(sink, fr, lattice, pattern, (s0 + f, t0 + f), (s1 - s0 - 2 * f, t1 - t0 - 2 * f))
    if not dark:
        for g in _panels(fr, t0, t1):
            for part in _slab(sink, fr, V.PIECE_SLOT, stone, V.GLOW, LIT, s, g, (GLOW_D, GLOW_D + V.SCREEN_PANEL_T)):
                sink.name(part, V.PANEL)
    _slab(sink, fr, V.PIECE_SLOT, stone, V.DARK_SCREEN, TRIM, s, t, (BACK_D, RECESS))


def _bars(sink: SK.Sink, fr: _Frame, meta: int, pattern: str, origin: tuple[float, float],
          size: tuple[float, float]) -> None:
    d = FRAME_D + V.FRAME_W * HALF
    for (x0, y0), (x1, y1) in LT.bars(pattern, size[0], size[1]):
        sink.member(V.PIECE_LATTICE, fr.at(origin[0] + x0, origin[1] + y0, d), fr.at(origin[0] + x1, origin[1] + y1, d),
                    V.LATTICE_BAR, V.LATTICE_BAR, finish=V.BRONZE, meta=meta, flags=TRIM, up=fr.n)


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
