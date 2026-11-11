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

Cuts: the world rectangles on this face (seoul_towerkit_spec.Cut: plan points a, b on the face, z0, z1) left as
stone surrounds (collar, junction, truss holes, shoes); the caller passes only the cuts on the face it skins. Each
becomes a span along the face's edge at the span's z0 by seoul_towerkit_form.edge_span, the rule the face query uses,
and snaps outward to whole piers: every slot it overlaps along the face (by more than the face query's EPS) stops over its z range, the stopped stretch filled with stone
RECESS deep (the slot's stone head and sill), so no slot opens inside one and none is left part open. A slot run
left shorter than its frame raises.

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
        a chamfer face. Cuts stop slots, never piers, so they leave the count as it is. Raises ValueError as skin does
        on a span outside the face, an unknown face kind, a face that isn't a symmetric planar trapezoid or a pitch
        that leaves no course; a skin that raises for its slots or part limits builds nothing, which the count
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

_Stop = Tuple[float, float, float, float]     # a cut in the frame: (s0, s1) from the centre line, (z0, z1)

HALF = 0.5
SIDES = (-1, 1)                           # the face's a end and b end, from its centre line
# depths behind the pier face (module docstring)
GLASS_D = V.GLASS_SET
FRAME_D = V.GLASS_SET + V.SCREEN_SET
GLOW_D = FRAME_D + V.FRAME_W
BACK_D = GLOW_D + V.SCREEN_PANEL_T
RECESS = BACK_D + V.SCREEN_PANEL_T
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
    each joint band, each band split into _pieces parts. cuts stop slots only, so the count doesn't read them."""
    _check_pitch(pitch)
    fr = _frame(face, z0, z1)
    if face.kind == F.FACE_CHAMFER:
        return 0
    if face.kind == F.FACE_MAIN:
        per_pier = sum(_pieces(j1 - j0) for j0, j1 in _joints(fr, pitch))
        return len(_pier_spans(fr, _slot_spans(fr))) * per_pier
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
    piers = _piers(sink, face, fr, stone, spans, how)
    dark = _dark(sink, face, fr.z0, len(spans))
    centred = _stops_of(face, fr.z0, cuts)
    slots = []
    for i, (s0, s1) in enumerate(spans):
        runs = _runs(fr, s0, s1, centred)
        _stops(sink, fr, stone, (s0, s1), runs)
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
           how: _Pier) -> list[Pier]:
    """The stone between and beside the slots; each Pier as it stands at the span's top."""
    piers = _pier_spans(fr, spans)
    last = len(piers) - 1
    metas = (meta, sink.meta(V.PIECE_SLOT, COMPONENT_REVEAL), sink.meta(V.PIECE_SLOT, COMPONENT_JOINT))
    top_half = fr.half_at(fr.height)
    out = []
    for k, (s0, s1) in enumerate(piers):
        _pier(sink, fr, metas, how, (s0, s1), (k > 0, k < last))
        lo = -top_half if k == 0 else s0
        hi = top_half if k == last else s1
        out.append(Pier(fr.at((lo + hi) * HALF, fr.height, 0.0), hi - lo, face.normal))
    _tapers(sink, fr, meta)
    return out


def _pier(sink: SK.Sink, fr: _Frame, metas: tuple[int, int, int], how: _Pier, s: tuple[float, float],
          reveals: tuple[bool, bool]) -> None:
    """One pier: a reveal plate on each side facing a slot, and between them STONE courses with the recessed joints."""
    stone, reveal, joint = metas
    s0, s1 = s
    if reveals[0]:
        _slab(sink, fr, V.PIECE_SLOT, reveal, how.reveal, SOLID, (s0, s0 + REVEAL_W), (0.0, fr.height), (0.0, RECESS))
        s0 += REVEAL_W
    if reveals[1]:
        _slab(sink, fr, V.PIECE_SLOT, reveal, how.reveal, SOLID, (s1 - REVEAL_W, s1), (0.0, fr.height), (0.0, RECESS))
        s1 -= REVEAL_W
    t = 0.0
    for j0, j1 in how.joints:
        _stone(sink, fr, stone, s0, s1, t, j0)
        _slab(sink, fr, V.PIECE_SLOT, joint, V.JOINT, SOLID, (s0, s1), (j0, j1), (V.JOINT_D, RECESS))
        t = j1
    _stone(sink, fr, stone, s0, s1, t, fr.height)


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
        out.append((lo - half, hi - half, c.z0, c.z1))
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


def _stops(sink: SK.Sink, fr: _Frame, meta: int, s: tuple[float, float], runs: list[tuple[float, float]]) -> None:
    """Stone over a slot's z where it isn't open: its heads and sills at the span's ends and round the cuts."""
    z = fr.z0
    for r0, r1 in runs + [(fr.z1, fr.z1)]:
        if r0 > z:
            _stone(sink, fr, meta, s[0], s[1], fr.t_of(z), fr.t_of(r0))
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
