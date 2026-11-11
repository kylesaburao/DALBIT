"""The Seoul 2100 stadium's outer wall (brief 56, items 4 to 6, 9, 12, 13, 15, 16, 19, 34 to 37, 39, 43, 44, 49 to 56
and 60; w1's contract, docs/detail-notes/56-stadium-walls/contract.md): the wall that carries the roof, in the roof's
own vocabulary, as rows on the section's seoul_rows writer. The drum (seoul_stadium_drum) keeps the base
(seoul_stadium_wall_base), the end screens, the foot band and its warm wash, and the concourse; the forks over the
ring beam are seoul_stadium_wall_forks'.

What it owns (models Wall01..WallNN: seoul_stadium_drum.SECTORS equal sectors from archive 0 degrees, Atomic, parent 0;
and the white show lines' models, seoul_stadium_wall_strips)
- the outer piers (seoul_stadium_wall_piers): one per built bearing of seoul_stadium_wall_grid's table, PIER_W across
  and PIER_D deep on wdims.pier_r(ctx), from a bronze shoe with brass bolt caps (at grade on the foot band, on the
  joint beam over a joint, on the arch beam on the arch) to the ring beam's underside: fluted Charcoal concrete below
  the concourse roof's top, part of the base, and oak in lifts above it (item 54), each round a core showing as a
  reveal; its head running on either side of the ring beam to its top. The arrival's two piers stand at the archive
  portal jambs' radius in their place, rising to the ring beam's top, tied to the ring beam at its height. Where a
  fork stands with no pier under it and the arch beam's top stays under the ring beam, a bronze fork saddle fills
  between them under the fork's plate (item 67).
- the ring beam (seoul_stadium_wall_beams): full round, wdims.ring_beam_r(ctx) by wdims.ring_beam_z(ctx), oak lengths
  per facet jointed at every bay line by a reveal where a bronze core shows, capped in Stainless shingle courses (bare
  over each fork's bearing plate, stopping COPLANAR_SET off any tower's stone on the wall top), a white RING_LINE
  show line under it (item 55) and a warm Kit.Light.Soffit on its underside about every seoul_roof_edges.LIGHT_PITCH
  (item 60).
- the joint beams (seoul_stadium_wall_beams): one oak beam across each joint, wdims.joint_beam_r(ctx), its top at the
  tower ring's top, down to the concourse roof's top it sits on (at least JOINT_BEAM_H deep), from the flanking grade
  pier's face (or the joint's edge where the flank is on the arch) to the other, jointed as the ring beam.
- the arch beam (seoul_stadium_wall_beams): on the arch line (seoul_stadium_drum.Arch) in the ring beam's radial
  band, ARCH_BEAM_H deep, its top stopping at the ring beam's underside where it would pass it (item 43), jointed at
  the bay lines, with a broad white ARCH_LINE show line under it (item 56).
- the louvres (seoul_stadium_wall_louvres): dark bronze blades wdims.LOUVRE_T thick at the fins' pitch
  (seoul_stadium_drum.FIN_STEP) on wdims.louvre_r(ctx), from the concourse roof's top (the joint beam's top over a
  joint) to the ring beam's underside, less the arch beam (they stop under it and stand on it) and stopping under the
  terraces' end screens, each with a white LOUVRE_EDGE show line on its inner edge (item 52).
- the band and the lit grooves (seoul_stadium_wall_band): the broad white BAND round the drum at the concourse roof
  line, on the base and round each grade pier (item 51), and the BASE_GROOVE lines in the base's lit grooves (item 50).
Every show line is Tower white (item 53), one strip a sample, written by seoul_stadium_wall_strips.

API
- build(ctx, w, openings) -> {RECORD_KEY: {RECORD_MODELS: {name: index}}} (the Wall sector models): every row through
  the writer w, then the kit towers' joint blocks and collar bands (seoul_stadium_wall_joints, nothing while the face
  seam is off).
- emit(ctx, w) -> (Record, Plan): the same, returning what the checks read.
- checks(ctx, tables) -> list[(bool, str)]: seoul_stadium_wall_checks' (item 26) and seoul_stadium_wall_joints'.
- Plan(ctx): every value the builders share (metres unless named), Record(w): the models, Meta rows, part lists and the
  strips gathered (rec.strips), ray_args (a box on a bearing's frame, as the writer's arguments), ray_box (one written)
  and facet_quad (a plan quad on a facet), the shared emitters.

Units: archive metres and degrees, as the drum's; stud values from seoul_stadium_wall_dims and seoul_roof_dims are
turned into metres through ctx (Plan.m); plan studs only through ctx.
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple, Optional, Sequence

import seoul_roof_dims as rdims
import seoul_roof_edges as redges
import seoul_roof_skin as rskin
import seoul_rows as rows
import seoul_stadium as stadium
import seoul_stadium_dims as dims
import seoul_stadium_drum as drum
import seoul_stadium_entrances as ent
import seoul_stadium_joints as joints
import seoul_stadium_parts as parts
import seoul_stadium_wall_dims as wdims
import seoul_stadium_wall_grid as grid
import seoul_stadium_wall_strips as strips

Point = drum.Point
Check = tuple[bool, str]
Line = tuple[float, float, float]   # (nx, ny, d): the archive points p with n . p = d

# --- names --------------------------------------------------------------------------------------------------------
GROUP = drum.GROUP
HOUSE_ID = drum.HOUSE_ID
H_PIER, H_RING, H_JOINT, H_ARCH, H_LOUVRE = "outer_pier", "ring_beam", "joint_beam", "arch_beam", "louvre"
H_FORK_SADDLE = "fork_saddle"
C_PIER, C_PIER_CORE, C_PIER_BAND, C_SHOE, C_BOLT = "pier_oak", "pier_core", "pier_band", "pier_shoe", "bolt_cap"
C_SADDLE, C_TIE, C_FORK_SADDLE = "pier_saddle", "pier_tie", "fork_saddle"
C_PIER_BASE, C_PIER_BASE_CORE = "pier_base", "pier_base_core"
C_BEAM, C_CORE, C_SHINGLE, C_RAISED = "beam_oak", "beam_core", "shingle", "raised_tile"
C_LOUVRE = "louvre"
MODEL_WALL = "Wall%02d"
SECTORS = drum.SECTORS
RECORD_KEY = "WallRecord"
RECORD_MODELS = "models"

# --- finishes and flags (the roof's swatches, seoul_roof_dims) ------------------------------------------------------
OAK = rows.FINISH_PALETTE + rdims.OAK
BRONZE = rows.FINISH_PALETTE + rdims.BRONZE
BRASS = rows.FINISH_PALETTE + rdims.BRASS
SKIN = rows.FINISH_PALETTE + rdims.SKIN
CHARCOAL = drum.CHARCOAL                # item 54: the piers below the concourse roof's top, part of the base
LOCKED = rows.FLAG_STRUCTURAL
TRIM = rows.FLAG_DECOR
LINE_LIGHT = redges.LINE_LIGHT_KIND     # Kit.Light.Soffit, as under the roof's edge beams: the ring beam's warm wash
LINE_FACE = redges.LINE_LIGHT_FACE
NO_COLOUR = redges.NO_COLOUR

# --- this module's values ---------------------------------------------------------------------------------------------
PIER_LIFTS = 3            # item 44: an outer pier at grade stands in three oak lifts above the concourse roof's top
#                           (survey 5's detail recipe); a raised pier takes as many lifts of that height as fit
SHINGLE_MAX = rdims.RIB_PITCH * rskin.PIECE_MAX_OF_PITCH   # item 44: a cap shingle at most as long as the roof's
SHINGLE_COURSES = 2       # item 6: two courses across the ring beam's top, each a shingle thicker than the one outside
#                           it, stepping up inward as the roof's courses rise to its centre
QUARTER_TURN = 90.0
FULL_TURN = 360.0
EPS = drum.LENGTH_EPS


class Joint(NamedTuple):
    """A joint beam: its gallery key and number, its top and underside (metres) and its two end lines (archive)."""
    key: str
    number: int
    z0: float
    z1: float
    deg0: float          # the CW end's bearing (degrees), for the facets it spans
    deg1: float
    end0: Line
    end1: Line


# --- plane helpers (archive metres) ---------------------------------------------------------------------------------
def unit(deg: float) -> Point:
    a = math.radians(deg)
    return (math.cos(a), math.sin(a))


def at(deg: float, t: float, r: float) -> Point:
    """The point r out along bearing deg and t across it (CCW positive)."""
    d = unit(deg)
    return (r * d[0] - t * d[1], r * d[1] + t * d[0])


def offset_line(deg: float, t: float) -> Line:
    """The line parallel to the ray at deg, t across it (CCW positive)."""
    d = unit(deg)
    n = (-d[1], d[0])
    return (n[0], n[1], t)


def chord_line(k: int, apothem: float) -> Line:
    """Facet k's chord line at this apothem."""
    n = unit(drum.theta(k) + drum.FACET_DEG / 2)
    return (n[0], n[1], apothem)


def meet(p: Line, q: Line) -> Point:
    det = p[0] * q[1] - p[1] * q[0]
    return ((p[2] * q[1] - p[1] * q[2]) / det, (p[0] * q[2] - p[2] * q[0]) / det)


def along(k: int, p: Point) -> float:
    """p's place along facet k's chord, from its first bay line's ray (metres, any apothem)."""
    t = unit(drum.theta(k) + drum.FACET_DEG / 2 + QUARTER_TURN)
    return p[0] * t[0] + p[1] * t[1]


def perp_line(k: int, s: float) -> Line:
    """The line square to facet k's chord at its place s (along())."""
    t = unit(drum.theta(k) + drum.FACET_DEG / 2 + QUARTER_TURN)
    return (t[0], t[1], s)


# --- the plan -------------------------------------------------------------------------------------------------------
class Plan:
    """What the wall's builders share (metres and degrees)."""

    def __init__(self, ctx: Any):
        self.ctx = ctx
        self.per_m = ctx.studs(1.0)
        self.table = grid.table(ctx)
        self.piers = [p for p in self.table if p.kind in grid.BUILT_KINDS]
        self.spans = drum.opening_spans(ctx)
        self.arch = drum.arch(ctx)
        self.screens = joints.screens(ctx)
        self.w = self.m(wdims.PIER_W)
        self.margin = self.m(wdims.PIER_SHOE_MARGIN)
        self.pier_r = (self.m(wdims.pier_r(ctx)[0]), self.m(wdims.pier_r(ctx)[1]))
        across, out, _ = ent.jamb_offsets(ctx)
        mid = math.hypot(across, out)
        self.arrival_r = (mid - self.m(wdims.PIER_D) / 2, mid + self.m(wdims.PIER_D) / 2)
        self.ring_a = (self.m(wdims.ring_beam_r(ctx)[0]), self.m(wdims.ring_beam_r(ctx)[1]))
        self.ring_z = (self.m(wdims.ring_beam_z(ctx)[0]), self.m(wdims.ring_beam_z(ctx)[1]))
        self.louvre_r = (self.m(wdims.louvre_r(ctx)[0]), self.m(wdims.louvre_r(ctx)[1]))
        self.joint_r = (self.m(wdims.joint_beam_r(ctx)[0]), self.m(wdims.joint_beam_r(ctx)[1]))
        self.arch_h = self.m(wdims.ARCH_BEAM_H)
        self.reveal = self.m(redges.JOINT_REVEAL)
        self.inset = self.m(redges.CORE_INSET)
        self.shoe_h = drum.pier_shoe_top(ctx) - dims.SLAB_TOP
        self.lift_h = (self.ring_z[0] - dims.CONCOURSE_ROOF_TOP) / PIER_LIFTS
        self.joints = self._joints(stadium.joints_at(ctx))
        self.drum = drum.Plan(ctx)
        self.band_z = strips.band_z(ctx)
        self.line_t, self.line_w = strips.line_t(ctx), strips.line_w(ctx)

    def m(self, studs: float) -> float:
        """Plan studs to archive metres."""
        return studs / self.per_m

    def pier_at(self, deg: float) -> Optional[grid.Pier]:
        for p in self.piers:
            if abs((p.bearing - deg + FULL_TURN / 2) % FULL_TURN - FULL_TURN / 2) < grid.ANGLE_EPS:
                return p
        return None

    def arch_top(self, p: Point) -> Optional[float]:
        """The arch beam's top over p (the ring beam's underside where it merges), or None off the arch: the drum
        plan's, which its end screens stand on too."""
        return self.drum.arch_top(p)

    def _joints(self, found: Sequence[stadium.Joint]) -> list[Joint]:
        out: list[Joint] = []
        for n, j in enumerate(found, start=1):
            top = self.m(j.record[stadium.J_RING][stadium.R_TOP])
            ends = []
            for side in (-1.0, 1.0):
                edge = j.deg + side * dims.JOINT_HALF_DEG
                flank = self.pier_at(j.deg + side * wdims.PIER_PITCH_DEG * math.ceil(
                    dims.JOINT_HALF_DEG / wdims.PIER_PITCH_DEG))
                if flank is not None and flank.kind in grid.GRADE_KINDS:
                    ends.append((flank.bearing, offset_line(flank.bearing, -side * self.w / 2)))
                else:
                    ends.append((edge, offset_line(edge, 0.0)))
            # the beam sits on the concourse roof's top and the oak base's lintel (both run under it to 30), so it
            # stands JOINT_BEAM_H deep or more, down to them
            z0 = min(top - self.m(wdims.JOINT_BEAM_H), dims.CONCOURSE_ROOF_TOP)
            out.append(Joint(j.key, n, z0, top, ends[0][0], ends[1][0], ends[0][1], ends[1][1]))
        return out


# --- the record -----------------------------------------------------------------------------------------------------
class Record:
    """What one emission built: models, parts per model, Meta rows per source id, and what the checks read."""

    def __init__(self, w: Any):
        self.w = w
        self.models: dict[str, int] = {}
        self.names: dict[int, str] = {}
        self.counts: dict[str, int] = {}
        self.metas: dict[str, set[tuple[str, str]]] = {}
        self.parts: list[int] = []
        self.kinds: dict[int, str] = {}      # part -> its component
        self.piers: dict[float, str] = {}    # bearing -> the pier's kind, as built
        self.saddles: dict[float, list[int]] = {}   # fork bearing -> its fork saddle's parts, as built
        self.louvres: list[int] = []
        self.strips = strips.Strips()
        self.written: dict[str, int] = {}    # role -> strips written
        self.lights = 0
        self.dropped = 0
        for n in range(1, SECTORS + 1):
            index = w.model(MODEL_WALL % n, stream=rows.STREAM_ATOMIC)
            self.models[MODEL_WALL % n] = index
            self.names[index] = MODEL_WALL % n
            self.counts[MODEL_WALL % n] = 0

    def model(self, deg: float) -> int:
        sector = int(((deg - dims.RING_PHASE) % FULL_TURN) // (FULL_TURN / SECTORS))
        return self.models[MODEL_WALL % (sector + 1)]

    def style(self, finish: str, flags: str, sid: str, component: str, model: int) -> drum.Style:
        name = self.names[model]
        self.metas.setdefault(sid, set()).add((component, name))
        return drum.Style(finish, flags, self.w.meta(sid, GROUP, component, name), model)

    def add(self, model: int, indices: Sequence[int]) -> None:
        self.parts.extend(indices)
        self.counts[self.names[model]] += len(indices)


def _kw(st: drum.Style) -> dict[str, Any]:
    return {"finish": st.finish, "meta": st.meta, "flags": st.flags, "model": st.model}


def ray_args(ctx: Any, deg: float, t: tuple[float, float], r: tuple[float, float],
             z: tuple[float, float]) -> drum.BoxArgs:
    """The writer's box arguments for a box on bearing deg's frame: t across (CCW positive), r out along it, z up
    (metres)."""
    px, py = ctx.xy(*at(deg, (t[0] + t[1]) / 2, (r[0] + r[1]) / 2))
    return (px, py, ctx.z((z[0] + z[1]) / 2), ctx.studs(r[1] - r[0]), ctx.studs(t[1] - t[0]), ctx.studs(z[1] - z[0]),
            ctx.yaw(deg), 0.0, 0.0)


def ray_box(ctx: Any, rec: Record, deg: float, t: tuple[float, float], r: tuple[float, float],
            z: tuple[float, float], st: drum.Style, component: str) -> Optional[int]:
    """A box on bearing deg's frame (ray_args), written; None when a side is under seoul_stadium_drum.MIN_PIECE."""
    if min(t[1] - t[0], r[1] - r[0], z[1] - z[0]) < drum.MIN_PIECE:
        rec.dropped += 1
        return None
    i = rec.w.box(*ray_args(ctx, deg, t, r, z), **_kw(st))
    rec.add(st.model, [i])
    rec.kinds[i] = component
    return i


def facet_quad(ctx: Any, rec: Record, quad: Sequence[Point], z: tuple[float, float], st: drum.Style,
               component: str) -> list[int]:
    """A plan quad (archive metres, a parallel pair) extruded z0..z1 as box and wedge rows."""
    out = parts.prism(rec.w, [ctx.xy(*p) for p in quad], ctx.z(z[0]), ctx.z(z[1]), **_kw(st))
    rec.add(st.model, out)
    for i in out:
        rec.kinds[i] = component
    return out


def note(rec: Record, before: int, component: str) -> None:
    """Records the component of every part added since `before` (emitters that do not take one)."""
    for i in rec.parts[before:]:
        rec.kinds.setdefault(i, component)


# --- the build ------------------------------------------------------------------------------------------------------
def emit(ctx: Any, w: Any) -> tuple[Record, Plan]:
    import seoul_stadium_wall_band as band  # the builders import this module, so they load where they run
    import seoul_stadium_wall_beams as beams
    import seoul_stadium_wall_louvres as louvres
    import seoul_stadium_wall_piers as piers

    plan = Plan(ctx)
    rec = Record(w)
    beams.build(ctx, rec, plan)
    piers.build(ctx, rec, plan)
    louvres.build(ctx, rec, plan)
    band.build(ctx, rec, plan)
    rec.written = rec.strips.write(rec)
    return rec, plan


def build(ctx: Any, w: Any, openings: Any) -> dict[str, Any]:
    import seoul_stadium_wall_joints as wall_joints  # it reads the towers through the face seam

    rec, _ = emit(ctx, w)
    wall_joints.build(ctx, w)
    return {RECORD_KEY: {RECORD_MODELS: dict(rec.models)}}


def checks(ctx: Any, tables: dict[str, Any]) -> list[Check]:
    import seoul_stadium_wall_checks  # the checks import this module, so they load where they run
    import seoul_stadium_wall_joints as wall_joints

    return seoul_stadium_wall_checks.checks(ctx, tables) + wall_joints.checks(ctx, tables)
