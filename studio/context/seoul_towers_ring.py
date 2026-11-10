#!/usr/bin/env python3
"""A design tower's foot ring in the stadium wall's construction (brief 56 items 8, 44 and 49 to 60), its rows:
seoul_towers_lobby_design.build_design_lobby calls build() for each design tower. The plan is
seoul_towers_ring_plan's (its docstring gives the section and the values); rows through s1's writer.

What it builds, in chunk models RingFrame1, RingFrame2, ... (M_FRAME, stream default, at most CHUNK_CAP parts each,
filled in build order) under the tower's Lobby model, one Meta per role (ROLES):
- the piers: per pier outside the glass fluted Charcoal (two halves either side of a groove with its charcoal back) up
  to the band, a Charcoal block through the band and oak above it (two halves either side of the bronze core in the
  reveal); inside, oak; its two bronze shoes and their brass bolt caps, and the pane closing the glass's slot over its
  inside half;
- the louvres: dark bronze blades (FIN_FIN, LOUVRE_T thick) between the piers, running on behind the band;
- the band's Charcoal carrier between the piers;
- the ring beam: its oak lengths, the bronze cores at the stations, the Stainless shingle cap and the warm Glow line
  under it with its Kit.Light.Soffit lights.
The ring's white show lines (items 50, 52 and 59; seoul_stadium_wall_lines' naming contract), each run one model
under the tower's model, named line_model(role, ring), stream STREAM, one strip a sample in clockwise order:
RING_BAND the band's strips, RING_LOUVRE a strip on each louvre's inner edge face, RING_GROOVE a strip in each pier's
groove. seoul_stadium_wall_line_runs publishes them.
The foot band (its plinth fluted Charcoal), the glazing and the slabs round the ring stay seoul_towers_lobby_design's
(which reads the plan's glass_cuts, shoe_half, plinth_flutes and slab_regions).

API
    build(rows, plan, lobby, metas, tower_model, ring, stops) -> {role key: part count}: lobby the Lobby model's
        index; metas(role key) -> the Meta row for ROLES[role key] (one per role, made by the caller); tower_model
        the tower's model (the line models' parent); ring its ring number (seoul_stadium_wall_lines.ring_number);
        stops what the band's ends stop at and join (seoul_towers_ring_plan.band_stops: BandStops)
    M_FRAME, ROLES, NAMES, FIN_CHARCOAL: the chunk models' name prefix, the Meta roles, the parts' names, the
        charcoal's finish
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_roof_edges as RE  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_stadium_wall_lines as WL  # noqa: E402
import seoul_towers_ring_plan as RP  # noqa: E402
from seoul_towers_layout import (  # noqa: E402
    D, DN, FIN_BRASS, FIN_FIN, FIN_GLASS, FIN_GLOW, FIN_OAK, FIN_STAINLESS, S, plate, vsub)

# ---------------------------------------------------------------------------------------------------- names
M_FRAME = "RingFrame"          # + 1, 2, ...: the ring's chunk models under the Lobby
# role keys (none of the lobby's ROLE keys)
PIER, LOUVRE, BEAM, LIGHT, CARRIER = "pier", "louvre", "beam", "beam_light", "band_carrier"
ROLES = {PIER: "lobby_ring_pier", LOUVRE: "lobby_ring_louvre", BEAM: "lobby_ring_beam", LIGHT: "lobby_ring_light",
         CARRIER: "lobby_ring_band"}
NAMES = {RP.KIND_OAK: "PierOak", RP.KIND_CORE: "PierCore", RP.KIND_SHOE: "PierShoe", RP.KIND_BOLT: "BoltCap",
         RP.KIND_PANE: "PierPane", RP.KIND_CHARCOAL: "PierCharcoal", RP.KIND_GROOVE: "PierGroove", LOUVRE: "Louvre",
         BEAM: "BeamOak", "beam_core": "BeamCore", "beam_cap": "BeamCap", LIGHT: "BeamLight", CARRIER: "BandCarrier",
         WL.RING_BAND: "BandStrip", WL.RING_LOUVRE: "LouvreStrip", WL.RING_GROOVE: "GrooveStrip"}
FIN_CHARCOAL = SR.FINISH_PALETTE + "Charcoal"   # item 49: Kit.Palette.Charcoal, the wall's charcoal concrete
FINISH = {RP.KIND_OAK: FIN_OAK, RP.KIND_CORE: FIN_FIN, RP.KIND_SHOE: FIN_FIN, RP.KIND_BOLT: FIN_BRASS,
          RP.KIND_PANE: FIN_GLASS, RP.KIND_CHARCOAL: FIN_CHARCOAL, RP.KIND_GROOVE: FIN_CHARCOAL}
FLAGS = {RP.KIND_OAK: S, RP.KIND_CORE: S, RP.KIND_SHOE: S, RP.KIND_BOLT: D, RP.KIND_PANE: S, RP.KIND_CHARCOAL: S,
         RP.KIND_GROOVE: S}
PLATE_MAX = 9                  # the most parts plate() makes of one convex piece (three bands of a box and two wedges)


class Chunks:
    """The ring's chunk models: a group goes in the current chunk while it has room for its bound."""

    def __init__(self, rows, lobby):
        self.rows, self.lobby = rows, lobby
        self.models, self.count = [], 0

    def take(self, bound):
        if len(self.models) == 0 or self.count + bound > ST.CHUNK_CAP:
            self.models.append(self.rows.model("%s%d" % (M_FRAME, len(self.models) + 1), self.lobby,
                                               SR.STREAM_DEFAULT))
            self.count = 0
        self.count += bound
        return self.models[-1]

    def settle(self, bound, used):
        """The group took `used` of its `bound`."""
        self.count -= bound - used


def _yaw(t):
    return math.degrees(math.atan2(t[1], t[0]))


def _yaw_long(poly):
    n = len(poly)
    a, b = max(((poly[k], poly[(k + 1) % n]) for k in range(n)),
               key=lambda e: math.hypot(*vsub(e[1], e[0])))
    return _yaw(vsub(b, a))


def _plate(rows, chunks, poly, z0, z1, yaw, name, **kw):
    model = chunks.take(PLATE_MAX)
    parts = plate(rows, poly, z0, z1, yaw, model=model, **kw)
    chunks.settle(PLATE_MAX, len(parts))
    for part in parts:
        rows.name(part, name)
    return parts


def _pier(rows, chunks, plan, pier, meta):
    solids = RP.pier_parts(plan, pier)
    model = chunks.take(len(solids))
    for s in solids:
        if s.kind == RP.KIND_BOLT:
            c = RP.centroid(s.poly)
            part = rows.member(c[0], c[1], s.z0, c[0], c[1], s.z1, RP.BOLT_D, RP.BOLT_D, shape=SR.SHAPE_CYL,
                               finish=FINISH[s.kind], meta=meta, flags=FLAGS[s.kind], model=model)
        else:
            part = plate(rows, s.poly, s.z0, s.z1, _yaw(pier.t), finish=FINISH[s.kind], meta=meta,
                         flags=FLAGS[s.kind], model=model)[0]
        rows.name(part, NAMES[s.kind])
    return len(solids)


class Lines:
    """The ring's white show line models (module docstring): one per role, made on its first strip."""

    def __init__(self, rows, parent, ring):
        self.rows, self.parent, self.ring = rows, parent, ring
        self.models, self.metas = {}, {}

    def strip(self, role, c, z0, z1, sx, sy, yaw):
        """One strip (one sample) of role's run: a box centred on plan point c, z0 to z1, sx along yaw, sy across."""
        if role not in self.models:
            name = WL.line_model(role, self.ring)
            self.models[role] = self.rows.model(name, self.parent, WL.STREAM)
            self.metas[role] = self.rows.meta(WL.run_id(role, self.ring), WL.GROUP, WL.STRIP_COMPONENT, name)
        part = self.rows.box(c[0], c[1], (z0 + z1) / 2, sx, sy, z1 - z0, yaw, finish=WL.WHITE,
                             meta=self.metas[role], flags=WL.LIT, model=self.models[role])
        self.rows.name(part, NAMES[role])
        return part


def _louvres(rows, chunks, lines, plan, piers, meta):
    """The louvres and their inner edge strips (clockwise, as RING_LOUVRE's samples): the louvres' count."""
    top = RP.beam_z(plan)[0]
    front, back = RP.louvre_depths(plan)
    spots = RP.clockwise(plan, RP.louvre_spots(plan, piers), lambda s: s[0])
    for p, nrm, z0 in spots:
        part = rows.box(p[0], p[1], (z0 + top) / 2, back - front, RP.LOUVRE_T, top - z0, _yaw(nrm), finish=FIN_FIN,
                        meta=meta, flags=S, model=chunks.take(1))
        rows.name(part, NAMES[LOUVRE])
        c = RP.centroid(RP.louvre_strip(plan, p, nrm))
        lines.strip(WL.RING_LOUVRE, c, z0, top, RP.LINE_T, RP.LOUVRE_LINE_W, _yaw(nrm))
    return len(spots)


def _band(rows, chunks, lines, plan, piers, meta, stops):
    """The band's carriers and its strips (RING_BAND) and each pier's groove strip (RING_GROOVE): the carriers'
    part count."""
    count = 0
    for poly, z0, z1 in RP.band_carriers(plan, piers, stops.obstacles, stops.fronts):
        count += len(_plate(rows, chunks, poly, z0, z1, _yaw_long(poly), NAMES[CARRIER], finish=FIN_CHARCOAL,
                            meta=meta, flags=S))
    for c, t, length, z0, z1 in RP.band_samples(plan, stops.obstacles, stops.fronts):
        lines.strip(WL.RING_BAND, c, z0, z1, length, RP.LINE_T, _yaw(t))
    for pier in RP.clockwise(plan, piers, lambda p: p.at):
        poly, z0, z1 = RP.groove_strip(plan, pier)
        lines.strip(WL.RING_GROOVE, RP.centroid(poly), z0, z1, RP.LINE_W, RP.LINE_T, _yaw(pier.t))
    return count


def build(rows, plan, lobby, metas, tower_model, ring, stops):
    chunks = Chunks(rows, lobby)
    lines = Lines(rows, tower_model, ring)
    piers = RP.pier_spots(plan)
    count = {PIER: 0, LOUVRE: 0, BEAM: 0, LIGHT: 0, CARRIER: 0}
    for pier in piers:
        count[PIER] += _pier(rows, chunks, plan, pier, metas(PIER))
    count[LOUVRE] = _louvres(rows, chunks, lines, plan, piers, metas(LOUVRE))
    count[CARRIER] = _band(rows, chunks, lines, plan, piers, metas(CARRIER), stops)
    b = RP.beam(plan, piers)
    kw = dict(meta=metas(BEAM), flags=S)
    for poly, z0, z1 in b.lengths:
        count[BEAM] += len(_plate(rows, chunks, poly, z0, z1, _yaw_long(poly), NAMES[BEAM], finish=FIN_OAK, **kw))
    cz0, cz1 = RP.core_z(plan)
    for poly in b.cores:
        count[BEAM] += len(_plate(rows, chunks, poly, cz0, cz1, _yaw_long(poly), NAMES["beam_core"], finish=FIN_FIN,
                                  **kw))
    for poly, z0, z1 in b.caps:
        count[BEAM] += len(_plate(rows, chunks, poly, z0, z1, _yaw_long(poly), NAMES["beam_cap"],
                                  finish=FIN_STAINLESS, **kw))
    under = RP.beam_z(plan)[0]
    for n, poly in enumerate(b.lights):
        parts = _plate(rows, chunks, poly, under - RP.LIGHT_T, under, _yaw_long(poly), NAMES[LIGHT], finish=FIN_GLOW,
                       meta=metas(LIGHT), flags=DN)
        if n in b.lit:
            rows.light(parts[0], RE.LINE_LIGHT_KIND, RE.LINE_LIGHT_FACE, 0, 0, 0, RE.NO_COLOUR)
        count[LIGHT] += len(parts)
    return count
