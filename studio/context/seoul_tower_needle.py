#!/usr/bin/env python3
"""바늘 NEEDLE, the stone obelisk with buttress fins (brief 60 item 7): the order of the kit's calls that builds it,
and its TowerSpec for the face query. Its numbers are seoul_tower_needle_spec's (the compass of its fins is stated
there), its plan geometry seoul_tower_needle_plan's; every piece's look is the kit's (seoul_towerkit_*). Pure Python 3:
writes only through a seoul_towerkit_sink.Sink.

Units: plan studs, z above the street.

The composition (docs/detail-notes/60-towers/kit.md "Composition"):
1. the form (one prism per course of the massing, seoul_tower_needle_spec.SPANS) placed on NEEDLE's pad against the
   drum, the collar meeting it (seoul_towerkit_form.place_on_pad, MEETS_COLLAR);
2. per course, the skin (ajasal) on each face from its foot (the lowest from the collar's top: below it the solid
   collar is the wall, the street door and the joint passage its openings; a course over a roof stone stands on the
   stone's top) to its top, so no skin runs past a ledge, at one joint pitch for the tower
   (seoul_towerkit_values.joint_pitch of the joint count at JOINT_PITCH) and graded from GRADE_Z up, given the world
   cuts on that face (the terrace door, open; the fins' footprints, the seal, the tie plates and the roof's shoes,
   stone); the bracket row under each roof stone, one over each pier of the course under it;
3. the ledges: at each course step (spec.LEDGE_Z; between the blocks a roof stone fills the gap instead), the kit's
   cap (STONE) on the lower course's top round the upper course: the massing's setback, which has no ledge parts and
   never projects past the lower face;
4. the fins, one piece per course (spec.fin_pieces), each from its course's face out to the fin's outer line; the
   drum-side fin cut to its trim (fin_trim: brief 60, "NEEDLE through the stadium roof": it stops at the stadium's
   outer envelope, standing on the roof's top skin on a sloped foot, with a stub under the roof housing the portal
   columns);
5. the roof stones in the course gaps (spec.ROOF_STONE_Z), each round the Shape of the course standing on it (the
   massing's stone projects ROOF_STONE_PROJ past item 7's straight taper at the stone's top, which that course's face
   is nearer than the face under the stone, and the stone's inner side closes against it) and wrapping the fins whose
   wrap passes it (spec.roof_wraps; each fin's section at the underside, seoul_tower_needle_plan.wrap_footprint, the
   kit's ROOF_WRAP_PROJ past it), with NEEDLE's accent metal;
6. the crown: the three octagonal tiers (each from the one below's z1, rising through its roof stone), a cap at each
   step (the top where the upper piece steps in, the soffit where it overhangs: both are asked at every step, the kit
   builds what each leaves) and the bronze finial, with NEEDLE's accent metal;
7. the collar from the street to the drum's top round the shaft, wrapping the three outer fins (their footprints at
   the street), with the street door (a plain rect) and the joint's opening (seoul_stadium_joint_block.opening's
   Quad) through it, in NEEDLE's accent metal;
8. the seal on the drum-side face, facing the arrival;
9. the show lines (item 14) are returned, not built: the chamfer line the skin gives up each chamfer face per course
   (the massing's chamfer steps at every course, so no line runs past a ledge) and
   the eave lines of the roof stones, the tiers and the collar; the Towers core (seoul_towers_kit) publishes them.

The TowerSpec (seoul_towerkit_spec): the placed form; no `bands` (NEEDLE's bands are its roof stones, whose
projection isn't a band's BAND_PROUD: they are proud solids instead); the ajasal pattern; the collar's heights; the
proud solids (seoul_tower_needle_plan.proud: the collar, the four fins, the three roof stones); the same world cuts
the skin is given.

API
    Inputs(ties=(), shoes=()): seoul_towerkit_spec.Cuts on the shaft's faces: the tie plates
        (seoul_stadium_wall_forks.face_cuts(ctx)[TOWER_KEY]) and the roof's spring shoes (skin cuts).
    DoorSize(w, h, terrace_h): the street and terrace doors' width, the street door's height (with its head) and the
        terrace door's; door_size() reads the lobby's entrance (seoul_towers_layout ENTRANCE_W, DOOR_H, FIN2_W).
    build_form(bearing) -> Form: NEEDLE's form about the origin, turned for bearing (place_on_pad's builder)
    placed(ctx) -> (centre, bearing): place_on_pad's answer for NEEDLE
    joint_quad(ctx, form, centre, bearing) -> Quad: the collar's opening over the drum span
    site(ctx, inputs=Inputs(), door=None) -> Site(centre, bearing, form, door, terrace, joint, cuts, trim):
        NEEDLE placed
        with every world cut the skin and the spec read, and trim() the drum-side fin's trim (fin_trim, worked out
        once, on its first call; None to a call made while it is being worked out, TRIM_BUSY on ctx: the trim reads the
        roof's inputs, which read this spec, so a read of the fin from inside them sees it whole), so placements and
        builds read one fin; add() and spec() share it
    fin_trim(ctx, form, bearing) -> seoul_towerkit_fin.Trim or None: what the drum-side fin keeps at the stadium
        (seoul_towers_stadium, the keep-out): its foot (seoul_towers_stadium.foot over the fin's width and runs, to
        Kit.Detail.COPLANAR_SET) on the roof's top skin, and its stub from the face to the drum's outer line
        (strip_reach) up to the top of the portal columns it houses (seoul_towers_venue_checks.RIG_RULES' HOUSED ids for
        NEEDLE, their rig envelopes) plus the kit's PILASTER_COVER; None when the roof's plan doesn't reach the fin.
        It reads the roof's inputs, so the spec's proud stone reads it only when asked
    spec_of(site) -> TowerSpec
    base_spec(ctx) -> TowerSpec: NEEDLE's own (form, placement, proud stone, its own cuts); never calls an exporter,
        since the exporters read it (seoul_towerkit_face.tower_spec(..., cuts=False))
    exported_inputs(ctx) -> Inputs: the exporters' cuts on NEEDLE (EXPORTERS' face_cuts: the tie's plates, the roof
        seat's shoes); an exporter without face_cuts here gives none, with a NOTE
    spec(ctx) -> TowerSpec: base_spec plus the exported cuts (SPEC_FN: the face query's entry)
    terrace_site(ctx) -> TerraceSite: the terrace's door (seoul_tower_needle_plan.terrace_door) and the lift's side
        (seoul_towers_terrace_plan's SITE_FN)
    build(ctx, sink, *, inputs=None, door=None) -> NeedleOut: the composition through sink (inputs: exported_inputs)
    NeedleOut(centre, bearing, form, collar, fins, door, chamfer_lines, eave_lines): what other sections read
    add(ctx, rows, ids, parent_model, stream) -> AddOut(counts, eave_lines, chamfer_lines): the Towers core's entry
        (seoul_towers_kit's contract): build on a Sink of rows under parent_model
    RUN_COUNTS {role: lines}: the show lines add() returns per role
    scratch(ctx, writer): the shared scratch-build harness's entry ("seoul_tower_needle:scratch"):
        seoul_tower_needle_scratch.run (a Sink round writer, the kit's stubs skipped while SKIP_STUBS).
"""
from __future__ import annotations

import functools
import importlib
import math
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Optional, Tuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_tower_needle_plan as P  # noqa: E402
import seoul_tower_needle_spec as S  # noqa: E402
import seoul_towerkit_bracket as BR  # noqa: E402
import seoul_towerkit_cap as CAP  # noqa: E402
import seoul_towerkit_collar as COL  # noqa: E402
import seoul_towerkit_crown as CR  # noqa: E402
import seoul_towerkit_fin as FIN  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_roofstone as RS  # noqa: E402
import seoul_towerkit_seal as SEAL  # noqa: E402
import seoul_towerkit_sink as SK  # noqa: E402
import seoul_towerkit_skin as SKN  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_terrace_ledge as TLG  # noqa: E402
import seoul_towers_values as TV  # noqa: E402

ORIGIN = (0.0, 0.0)            # build_form's centre: place_on_pad translates the form from there
Cuts = Tuple[SP.Cut, ...]
FACE_CUTS_FN = "face_cuts"     # an exporter's {tower key: [cut]} of what it cuts into the towers' faces
EXPORTERS = (("seoul_stadium_wall_forks", "ties"), ("seoul_towers_roof_seat", "shoes"))   # (module, Inputs field)
NOTE_NO_EXPORT = "NOTE seoul_tower_needle: %s has no %s here, so it cuts nothing into NEEDLE"
TRIM_BUSY = "_needle_fin_trim_busy"   # the ctx attribute set while the drum-side fin's trim is worked out


@dataclass(frozen=True)
class Inputs:
    ties: Cuts = ()
    shoes: Cuts = ()


@dataclass(frozen=True)
class DoorSize:
    w: float
    h: float
    terrace_h: float


@dataclass(frozen=True)
class Site:
    """NEEDLE placed, with everything cut into its faces: what add() and spec() share."""

    centre: F.Point2
    bearing: float
    form: F.Form
    door: SP.Cut
    terrace: TLG.TerraceDoor
    joint: Any                  # seoul_stadium_joint_block.Quad
    cuts: Cuts
    trim: P.Trimmer = lambda: None   # the drum-side fin's trim (fin_trim; site()'s docstring line)


@dataclass(frozen=True)
class AddOut:
    """add()'s answer to the Towers core (seoul_towers_kit): parts per piece and the show lines by role."""

    counts: dict[str, int]
    eave_lines: list[list[P.Node]]
    chamfer_lines: list[list[P.Node]]


@dataclass(frozen=True)
class FinPiece:
    k: int
    z0: float
    z1: float
    face: F.Face
    out: FIN.FinOut


@dataclass(frozen=True)
class NeedleOut:
    centre: F.Point2
    bearing: float
    form: F.Form
    collar: COL.CollarOut
    fins: Tuple[FinPiece, ...]
    door: SP.Cut
    chamfer_lines: list[list[P.Node]]
    eave_lines: list[list[P.Node]]


def door_size() -> DoorSize:
    import seoul_towers_layout as LAY   # loaded here: the layout loads the towers' section

    return DoorSize(LAY.ENTRANCE_W, LAY.DOOR_H + LAY.FIN2_W, LAY.DOOR_H)


def build_form(bearing: float) -> F.Form:
    return P.form(ORIGIN, bearing)


def placed(ctx: Any) -> Tuple[F.Point2, float]:
    return F.place_on_pad(ctx, S.TOWER_KEY, build_form, F.MEETS_COLLAR)


def joint_quad(ctx: Any, fm: F.Form, centre: F.Point2, bearing: float) -> Any:
    """The collar's opening over the drum span (seoul_stadium_joint_block.opening) on NEEDLE's drum side."""
    import seoul_stadium_joint_block as JB   # loaded here: it loads the towers' layout

    shaft = fm.outlines_at(S.COLLAR_Z0)[0]
    collar = COL.outer_outline(shaft, P.collar_wraps(fm, bearing))
    return JB.opening(ctx, JB.Joint(collar, shaft, centre, P.joint_bearing(ctx)))


def site(ctx: Any, inputs: Inputs = Inputs(), door: Optional[DoorSize] = None) -> Site:
    centre, bearing = placed(ctx)
    size = door_size() if door is None else door
    fm = P.form(centre, bearing)
    street = P.door_cut(centre, bearing, size.w, size.h)
    terrace = P.terrace_door(centre, bearing, size.w)
    quad = joint_quad(ctx, fm, centre, bearing)
    fins = tuple(P.fin_cut(centre, bearing, k, p.z0, p.z1) for k in range(len(S.FIN_TOPS)) for p in S.fin_pieces(k))
    own = (P.terrace_cut(terrace, bearing, size.terrace_h), P.seal_cut(centre, bearing))
    found = functools.lru_cache(maxsize=1)(lambda: fin_trim(ctx, fm, bearing))

    def trim() -> Optional[FIN.Trim]:
        if getattr(ctx, TRIM_BUSY, False):   # read from inside its own working-out (site()'s docstring line)
            return None
        setattr(ctx, TRIM_BUSY, True)
        try:
            return found()
        finally:
            setattr(ctx, TRIM_BUSY, False)
    return Site(centre, bearing, fm, street, terrace, quad, fins + own + inputs.ties + inputs.shoes, trim)


def _housed_tops(ctx: Any) -> list[float]:
    """The tops of the rig columns NEEDLE houses (seoul_towers_venue_checks.RIG_RULES' HOUSED ids), from their rig
    envelopes."""
    import seoul_production as SPD   # lazily: the rig reads the roof, which reads this spec
    import seoul_towers_venue_checks as VC   # lazily: it loads the towers' section

    ids = {i for rule in VC.RIG_RULES[S.TOWER_KEY] if rule.mode == VC.HOUSED for i in rule.ids or ()}
    return [VC.envelope_block(e)[2] for e in SPD.rig_envelopes(ctx)
            if e[VC.ENV_ROLE] == VC.PR.ENVELOPE_COLUMN and e[VC.ENV_ID] in ids]


def fin_trim(ctx: Any, fm: F.Form, bearing: float) -> Optional[FIN.Trim]:
    """The module docstring's fin_trim."""
    import seoul_towers_stadium as STAD   # lazily: it reads the roof, which reads this spec

    st = STAD.of(ctx)
    n = S.fin_normal(S.FIN_DRUM, bearing)
    across, half = (-n[1], n[0]), S.FIN_THICK / 2

    def run(face: F.Face, z: float) -> float:
        a, b = FIN.face_line(face, z)
        return ((a[0] + b[0]) / 2 - origin[0]) * n[0] + ((a[1] + b[1]) / 2 - origin[1]) * n[1]

    pieces = [(p, P.main_face(fm, p.i, n)) for p in S.fin_pieces(S.FIN_DRUM)]
    a, b = FIN.face_line(pieces[0][1], pieces[0][0].z0)
    origin = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    backs = [(run(face, z), proj) for p, face in pieces for z, proj in ((p.z0, p.proj0), (p.z1, p.proj1))]
    foot = STAD.foot(st, origin, n, across, half, min(q for q, _ in backs), max(q + proj for q, proj in backs), TV.SET)
    if len(foot) == 0:
        return None
    reach = STAD.strip_reach(st.drum, origin, n, across, half)
    return FIN.Trim(origin, foot, math.inf if reach is None else reach, max(_housed_tops(ctx)) + KV.PILASTER_COVER)


def spec_of(st: Site) -> SP.TowerSpec:
    return SP.TowerSpec(S.TOWER_KEY, st.form, (), S.PATTERN, (S.COLLAR_Z0, S.COLLAR_TOP),
                        tuple(P.proud(st.centre, st.bearing, st.trim)), st.cuts)


def base_spec(ctx: Any) -> SP.TowerSpec:
    """NEEDLE's own TowerSpec: its form, placement, proud stone and own cuts, with no exporter's cuts (the exporters
    read it, so it never calls one)."""
    return spec_of(site(ctx))


def _exporter(stem: str) -> Any:
    """An exporter module's face_cuts function, or None where the module has none."""
    return getattr(importlib.import_module(stem), FACE_CUTS_FN, None)


def exported_inputs(ctx: Any) -> Inputs:
    """The cuts other sections export into NEEDLE's faces: the tie's plates and the roof seat's shoes."""
    got: dict[str, Cuts] = {}
    for stem, field in EXPORTERS:
        fn = _exporter(stem)
        if fn is None:
            print(NOTE_NO_EXPORT % (stem, FACE_CUTS_FN))
            got[field] = ()
            continue
        got[field] = tuple(c if isinstance(c, SP.Cut) else SP.Cut(*c) for c in fn(ctx).get(S.TOWER_KEY, ()))
    return Inputs(**got)


def spec(ctx: Any) -> SP.TowerSpec:
    """base_spec plus the exported cuts (exported_inputs)."""
    return spec_of(site(ctx, exported_inputs(ctx)))


def terrace_site(ctx: Any) -> TLG.TerraceSite:
    """The terrace's inputs (seoul_towers_terrace_plan's SITE_FN): its door on the east face and the lift's side."""
    st = site(ctx)
    return TLG.TerraceSite((st.terrace,), P.lift_side(ctx, st.centre))


def _skins(sink: SK.Sink, fm: F.Form, all_cuts: Cuts) -> Tuple[list[list[SKN.Pier]], list[list[P.Node]]]:
    """Step 2's skin, per course, at one joint pitch for the tower and graded from GRADE_Z up; returns each course's
    piers and every chamfer face's line."""
    spans = S.skin_spans()
    pitch = KV.joint_pitch(P.joints_at_base(fm, spans))
    piers, chamfers = [], []
    for i, (z0, z1) in enumerate(spans):
        on_face = P.face_cuts(fm, i, all_cuts, z0, z1)
        row: list[SKN.Pier] = []
        for face in fm.faces(i):
            out = SKN.skin(sink, face, z0, z1, pattern=S.PATTERN, joint_pitch=pitch, graded=z0 >= S.GRADE_Z,
                           cuts=tuple(on_face.get(face.index, ())))
            row += out.piers
            if len(out.chamfer_line) > 0:
                chamfers.append(out.chamfer_line)
        piers.append(row)
    return piers, chamfers


def _ledges(sink: SK.Sink, fm: F.Form) -> None:
    """Step 3: the cap on each course step but those under a roof stone, round the course above."""
    for z in S.LEDGE_Z:
        i = S.course_at(z, below=True)
        CAP.cap(sink, fm.blocks[i].top.points, fm.blocks[i + 1].bottom.points, z, finish=KV.STONE)


def _fins(sink: SK.Sink, fm: F.Form, bearing: float, trim: Optional[FIN.Trim]) -> Tuple[FinPiece, ...]:
    out = []
    for k in range(len(S.FIN_TOPS)):
        for p in S.fin_pieces(k):
            face = P.main_face(fm, p.i, S.fin_normal(k, bearing))
            built = FIN.fin(sink, face, p.z0, p.z1, S.FIN_THICK, p.proj0, p.proj1,
                            trim if k == S.FIN_DRUM else None)
            out.append(FinPiece(k, p.z0, p.z1, face, built))
    return tuple(out)


def _roof_stones(sink: SK.Sink, fm: F.Form, bearing: float) -> list[list[P.Node]]:
    """Each roof stone round the chamfered Shape of the course standing on it, wrapping each fin's section at the
    underside set on that course's face."""
    eaves = []
    for z in S.ROOF_STONE_Z:
        top = z + KV.ROOF_STONE_T
        wraps = tuple(P.wrap_footprint(fm, bearing, k, z) for k in S.roof_wraps(z))
        eaves.append(RS.roof_stone(sink, fm.shapes_at(top)[0], z, accent=S.ACCENT, wraps=wraps).eave_line)
    return eaves


def _crown(sink: SK.Sink, fm: F.Form, centre: F.Point2, bearing: float) -> list[list[P.Node]]:
    eaves = [CR.tier(sink, centre, w, z0, z1, accent=S.ACCENT, turn_deg=bearing).eave_line for w, z0, z1 in S.TIERS]
    pieces = ([fm.outlines_at(S.TOP_Z)[0]] + [P.tier_outline(centre, bearing, w) for w, _, _ in S.TIERS]
              + [P.tier_outline(centre, bearing, S.FINIAL_D)])
    steps = [S.TOP_Z] + [z1 for _, _, z1 in S.TIERS]
    for lower, upper, z in zip(pieces, pieces[1:], steps):
        CAP.cap(sink, lower, upper, z, finish=KV.STONE)
        CAP.cap(sink, upper, lower, z, soffit=True, finish=KV.SOFFIT)
    CR.finial(sink, centre, S.FINIAL_D, S.FINIAL_Z0, S.FINIAL_TOP, S.FINIAL_RING_D, accent=S.ACCENT, turn_deg=bearing)
    return eaves


def _collar(sink: SK.Sink, st: Site) -> COL.CollarOut:
    """The collar round the shaft and the outer fins, the street door and the joint through it."""
    street = P.collar_opening(st.door, S.fin_normal(S.DOOR_FIN, st.bearing))
    return COL.collar(sink, st.form.outlines_at(S.COLLAR_Z0)[0], S.COLLAR_Z0, S.COLLAR_TOP, accent=S.ACCENT,
                      openings=(street, st.joint), wraps=P.collar_wraps(st.form, st.bearing))


def build(ctx: Any, sink: SK.Sink, *, inputs: Optional[Inputs] = None, door: Optional[DoorSize] = None) -> NeedleOut:
    """The composition (module docstring) through sink; inputs the exported cuts (exported_inputs when None)."""
    st = site(ctx, exported_inputs(ctx) if inputs is None else inputs, door)
    fm, centre, brg = st.form, st.centre, st.bearing
    piers, chamfers = _skins(sink, fm, st.cuts)
    for z in S.ROOF_STONE_Z:
        BR.brackets(sink, piers[S.course_at(z, below=True)], z)
    _ledges(sink, fm)
    fins = _fins(sink, fm, brg, st.trim())
    eaves = _roof_stones(sink, fm, brg)
    eaves += _crown(sink, fm, centre, brg)
    collar = _collar(sink, st)
    SEAL.seal(sink, P.seal_point(centre, brg), S.fin_normal(S.FIN_DRUM, brg), S.NAME_KEY, accent=S.ACCENT)
    eaves += collar.eave_lines
    return NeedleOut(centre, brg, fm, collar, fins, st.door, chamfers, eaves)


def add(ctx: Any, rows: Any, ids: Any, parent_model: int, stream: str) -> AddOut:
    """The Towers core's entry (seoul_towers_kit): build on a Sink of the core's writer under parent_model."""
    sink = SK.Sink(rows, ids, parent_model, S.TOWER_KEY, stream)
    out = build(ctx, sink)
    return AddOut(sink.counts(), out.eave_lines, out.chamfer_lines)


# the show lines add() returns per role (seoul_towers_kit's RUN_COUNTS): an eave line per roof stone and per tier, and
# the collar's (one path round the one opening that reaches its top, the joint: seoul_towerkit_collar's rule); a
# chamfer line per chamfer face per course
COLLAR_EAVE_LINES = 1
RUN_COUNTS = {
    KV.SHOW_EAVE: len(S.ROOF_STONE_Z) + len(S.TIERS) + COLLAR_EAVE_LINES,
    KV.SHOW_CHAMFER: sum(1 for kind in P.shaft(ORIGIN, 0.0, S.COLLAR_Z0).kinds if kind == F.FACE_CHAMFER)
    * len(S.SPANS),
}


def scratch(ctx: Any, writer: Any) -> None:
    import seoul_tower_needle_scratch as SC   # loaded here: it reads this module's add

    SC.run(ctx, writer, build)
