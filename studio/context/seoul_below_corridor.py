#!/usr/bin/env python3
"""Seoul 2100's technical levels: the corridors and the riser wells (brief 42 answers 23, 43 to 48; s5's fit-out
contract). Pure Python 3, stdlib only; it emits part rows through s1's RowWriter and seoul_below_kit's helpers.

What it builds
- Every Corridor record (layout["Corridors"]: galleries A to D, the branches, the chords of the arcs to the concourse
  stairs). Across a corridor, walking a to b (v to the left): the structural floor slab; BlackStone tiles with joints
  every LOWER_TILE and a paving band every BAND_EVERY_TILES (as the district's walks lay theirs); a grated drainage
  channel along the right wall (kit.drain_channel, in the finish layer); two board-formed Concrete retaining walls
  (kit.wall, bands) with every opening: a kit.door where it leads to a room, a plain opening with its lintel to a
  corridor, a stair, a lift or the pit; the roof slab and a Charcoal ceiling lining; skirting; under the lining a cable
  tray along the right wall, three pipe runs along the left (both on hangers), a row of ceiling services between them
  and a recessed Glow line on the axis with a HwaWalkDown light every LOWER_TILE; fire hose cabinets and extinguishers
  on the left wall; bilingual plates over every opening (a junction open to the services line has only its blade),
  blade signs at every junction (a junction into an arc names the place its chords lead to), exit signs over stair
  openings; the interior zone (LiftHall, answer 48).
- Chords sharing an end point (an arc) meet mitred: each layer of the section (slab, tiles, walls, skirting, lining,
  roof) stops square where its inner edge meets the mitre line, and two right wedges fill the triangle on its outer
  side, so the layers meet flush with no gap and no overlap. The overhead runs (tray, pipes, glow line) stop at the
  same point and leave their small outer triangle open. The walls' board courses are flush (the kit's toned bands),
  so the two chords' courses meet in the mitre fill.
- An end with an "A"/"B" opening at least the clear width is open: the corridor stops at its end point, which lies on
  the face of what it meets (a gallery's wall face carrying a matching side opening, a room's wall). A narrower end
  opening, or an end with no opening and no chord, gets an end wall with the opening centred on the axis.
- Every Riser record (layout["Risers"]): the vestibule Room (kit.room_shell) with a cable cabinet, a junction box and a
  sign naming the compound on its freest wall; the well's concrete walls round its clear w x d from z0 to z1, open at
  its foot toward the vestibule, its floor and interior zone, and the ladder in the slot on the far wall: s3's
  ladder_rows (seoul_production_compounds) from ladder_points.
- Long corridors are split into models of SEGMENT_TILES floor tiles (a few hundred parts each).

API
    build(ctx, layout, w, kit) -> None      every Corridor and Riser record's rows into the writer w
    dims(ctx, kit) -> Dims                  the sizes it builds with (the archive's wall and slab sections, kit.house(),
                                            this module's named values); Dims.wall_zone is the depth off each wall face
                                            where wall fixtures may stand below DOOR_H
    chords(layout, d) -> {name: Chord}      each corridor's frame, ends and mitres (pure)
    envelope(chord, d) -> Envelope; contains(env, (x, y, z)) -> bool   the volume a corridor's parts stay inside
    clear_box(chord, d) -> (u0, u1, v0, v1, z0, z1)   the walking space kept free of solids from the floor to DOOR_H
    riser_envelope(riser, d) -> (u0, u1, v0, v1, z0, z1)   in the well's frame (cx, cy, yaw; z absolute)
    ladder_slot(riser, d) -> dict           the far wall's inner face at its middle: {x, y, yaw (plan, the face's normal
                                            into the well), width, depth, z0, z1}
    ladder_points(ctx, riser, d) -> dict    s3's ladder_rows arguments: {stile_a, stile_b (each (a, b, w, h), a and b
                                            plan points (x, y, z)), rungs [(a, b)]}
    model_record(model_name) -> str         the record a model belongs to (the name before MODEL_SEP)

Frames: every frame here stands at z 0 (Frame(cx, cy, 0, yaw)), so the heights it hands the kit are absolute.

House constants read through kit.house(): DOOR_H, DOOR_OPENING_H, DOOR_W_SINGLE, FINISH_T, LOWER_TILE, JOINT,
COPLANAR_SET, SKIRTING_H, SKIRTING_D, RECESS, FIT_OFF, CASING_W, CASING_D, TRAY_W, HWA_CEILING_CLEAR, SIGN_W, SIGN_LINE,
SIGN_LEADING, SIGN_MARGIN, GLOW_W, DOWNLIGHT_RING. The archive gives the gallery walls' section
(basement.service_tunnel_wall, 0.35 m), the floor slab's (basement.service_tunnel_floor, 0.45 m); the district its
paving band's width (district_plan DETAIL_PLACES band_w).

Meta. Pieces that are archive objects keep their id: a wall collinear with a service_tunnel_wall, a floor slab on a
service_tunnel_floor, a corridor's cable tray along a buried_cable_route, a well on a production_shaft. Everything else
is house.basement.<role>.<nnn>.

Files. This file is the module's facade (the API above, and the corridors: chords and mitres, envelopes, the
layout's names, ids, each corridor's section, signs and fire points) over two siblings, imported one way only (facade
-> risers -> base, and facade -> base): seoul_below_corridor_base (the layout keys, the named values and name tables,
dims, the plan geometry, right_wedge, the wall-slot search) and seoul_below_corridor_risers (the riser wells, their
ladders and vestibules: build_riser, riser_envelope, ladder_slot, ladder_points). The API names from the siblings are
re-exported here.

The suite: python3 studio/context/tests/seoul_below_corridor_test.py
"""
import collections
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from seoul_below_corridor_base import (  # noqa: E402
    BAND_EVERY_TILES, BLADE_JAMB, BLADE_T, CAB_D, CAB_DOOR_T, CAB_FRAME, CAB_H, CAB_SKIN, CAB_W, CAB_Z, COMPOUND_EN,
    COMPOUND_KO, COMPOUND_RE, CORRIDORS, DOCK, DRAIN_W, Dims, END_A, END_B, END_MARGIN, END_MITRE, END_OPEN, END_WALL,
    EXT_BESIDE, EXT_H, EXT_HEAD, EXT_R, EXT_STANDOFF, EXT_Z, EXTINGUISHER, FILL_MIN, FIRE_HOSE, FLAG_DECOR, FLAG_JOINT,
    FLAG_STRUCT, GROUP, HANDLE, HANDLE_L, JOIN_TOL, JUNCTION_KINDS, KEYWORDS, KIND_CORRIDOR, KIND_LIFT, KIND_PIT,
    KIND_ROOM, KIND_STAIR, KIND_UNKNOWN, LIFTS, LIGHT_KIND, MITRE_MAX, MITRE_TOL, MODEL_SEP, OPENING_MARGIN,
    OPENING_SIGN, PIPE_DROP, PIPE_RUNS, REEL_R, REEL_T, RISERS, ROLE_CABLE, ROLE_FLOOR, ROLE_WALL, ROOMS,
    SERVICES_DEPTH, SIDE_L, SIDE_R, SIGN_EN, SIGN_KO, SIGN_OVER, STAIRS, TRAY_DROP, TRAY_INSET, WHO, _add,
    _blocked, _cross, _len, _nearest_free, _rot, _sub, _turn, _warn, dims, right_wedge,
)
from seoul_below_signs import WAYFINDING  # noqa: E402 (the plates' destination words)
from seoul_below_corridor_risers import (  # noqa: E402
    LADDER_PITCH_M, build_riser, ladder_points, ladder_slot, riser_envelope,
)

__all__ = (  # the module's API (the header): its own, and the siblings' names its callers read
    "Dims", "END_MITRE", "GROUP", "JOIN_TOL", "LADDER_PITCH_M", "LIGHT_KIND", "MODEL_SEP", "build", "build_riser",
    "chords", "clear_box", "contains", "dims", "envelope", "ladder_points", "ladder_slot", "model_record",
    "right_wedge", "riser_envelope",
)


# ---------------------------------------------------------------------------------------------------- chords
class Chord:
    """A corridor record in its frame: origin a, u along a->b, v to the left (heights absolute)."""

    def __init__(self, rec):
        self.rec = rec
        self.name = rec["name"]
        self.a = (float(rec["a"][0]), float(rec["a"][1]))
        self.b = (float(rec["b"][0]), float(rec["b"][1]))
        self.L = _len(_sub(self.b, self.a))
        if self.L <= 0:
            raise ValueError("%s: corridor %s has a zero length" % (WHO, self.name))
        self.d = ((self.b[0] - self.a[0]) / self.L, (self.b[1] - self.a[1]) / self.L)
        self.n = (-self.d[1], self.d[0])
        self.yaw = math.degrees(math.atan2(self.d[1], self.d[0]))
        self.W, self.z, self.h = float(rec["width"]), float(rec["z"]), float(rec["h"])
        self.level = rec["level"]
        self.openings = list(rec.get("openings", ()))
        self.theta = {END_A: 0.0, END_B: 0.0}
        self.end = {END_A: END_WALL, END_B: END_WALL}
        self.end_opening = {END_A: None, END_B: None}
        self.joined = {END_A: None, END_B: None}   # the chord mitred at each end (an arc's neighbour), by name

    def pt(self, u, v):
        return _add(_add(self.a, self.d, u), self.n, v)

    def local(self, p):
        q = _sub(p, self.a)
        return (q[0] * self.d[0] + q[1] * self.d[1], q[0] * self.n[0] + q[1] * self.n[1])

    def side_openings(self, side):
        return [o for o in self.openings if o["side"] == side]

    def mitred(self, end):
        return self.end[end] == END_MITRE


def _end_point(ch, end):
    return ch.a if end == END_A else ch.b


def chords(layout, d):
    """Each corridor's Chord with its ends classified (open, wall, mitre) and the turn at each mitre."""
    out = {}
    for rec in layout.get(CORRIDORS, ()):
        if rec["name"] in out:
            raise ValueError("%s: two corridors are named %s" % (WHO, rec["name"]))
        out[rec["name"]] = Chord(rec)
    for ch in out.values():
        for end in (END_A, END_B):
            ops = ch.side_openings(end)
            if len(ops) > 1:
                raise ValueError("%s: %s has %d openings at end %s" % (WHO, ch.name, len(ops), end))
            if len(ops) == 1:
                ch.end_opening[end] = ops[0]
                ch.end[end] = END_OPEN if ops[0]["width"] >= ch.W - JOIN_TOL else END_WALL
    for ch in out.values():
        for other in out.values():
            if other is not ch and other.level == ch.level:
                _mitre(ch, other)
    return out


def _mitre(ch, other):
    """Marks ch's end B and other's end A a mitred joint when they meet with no opening there (an arc's chords)."""
    for e1, e2 in ((END_B, END_A), (END_B, END_B), (END_A, END_A)):
        if _len(_sub(_end_point(ch, e1), _end_point(other, e2))) > JOIN_TOL:
            continue
        if ch.end_opening[e1] is not None or other.end_opening[e2] is not None:
            continue
        if e1 == e2:
            raise ValueError("%s: chords %s and %s meet end %s to end %s; an arc's chords run one way (b to a)"
                             % (WHO, ch.name, other.name, e1, e2))
        theta = _turn(ch.d, other.d)
        if abs(theta) > MITRE_MAX + MITRE_TOL:
            raise ValueError("%s: chords %s and %s turn %.1f deg, more than MITRE_MAX"
                             % (WHO, ch.name, other.name, theta))
        for k in ("width", "h", "z"):
            if abs(float(ch.rec[k]) - float(other.rec[k])) > JOIN_TOL:
                raise ValueError("%s: chords %s and %s differ in %s" % (WHO, ch.name, other.name, k))
        ch.end[END_B], ch.theta[END_B], ch.joined[END_B] = END_MITRE, theta, other.name
        other.end[END_A], other.theta[END_A], other.joined[END_A] = END_MITRE, theta, ch.name


def _tan_half(ch, end):
    return math.tan(math.radians(ch.theta[end]) / 2)


def span(ch, v_lo, v_hi, inner, d):
    """The u range of a layer between v_lo and v_hi: square at its inner edge's mitre point, inside an end wall when
    `inner` (a layer within the clear width), else to the record's ends."""
    lo, hi = 0.0, ch.L
    if ch.mitred(END_A):
        lo = max(v * _tan_half(ch, END_A) for v in (v_lo, v_hi))
    elif inner and ch.end[END_A] == END_WALL:
        lo = d.t
    if ch.mitred(END_B):
        hi = min(ch.L - v * _tan_half(ch, END_B) for v in (v_lo, v_hi))
    elif inner and ch.end[END_B] == END_WALL:
        hi = ch.L - d.t
    return lo, hi


def mitre_fill(w, ch, v_lo, v_hi, z0, z1, *, finish, meta, flags, model):
    """Two right wedges filling the outer triangle a layer leaves at ch's mitred end B."""
    theta = ch.theta[END_B]
    if not ch.mitred(END_B) or abs(math.sin(math.radians(theta) / 2)) * (v_hi - v_lo) < FILL_MIN:
        return []
    v_in, v_out = (v_hi, v_lo) if theta > 0 else (v_lo, v_hi)
    u_in = ch.L - v_in * _tan_half(ch, END_B)
    p_in, p_out1 = ch.pt(u_in, v_in), ch.pt(u_in, v_out)
    p_out2 = _add(p_in, _rot(ch.n, theta), v_out - v_in)
    m = ((p_out1[0] + p_out2[0]) / 2, (p_out1[1] + p_out2[1]) / 2)
    return [right_wedge(w, m, p_in, q, z0, z1, finish=finish, meta=meta, flags=flags, model=model)
            for q in (p_out1, p_out2)]


Envelope = collections.namedtuple("Envelope", "chord v0 v1 z0 z1 back")


def envelope(ch, d):
    """The corridor's volume: across the clear width, both walls and the trim off their back faces (the door casings
    on a room's side), from the slab's underside to the roof's top, between its end lines (the mitre line at a mitred
    end; past an end wall by the same trim)."""
    back = d.casing_d
    half = ch.W / 2 + d.t + back
    return Envelope(ch, -half, half, ch.z - d.finish_t - d.slab_t, ch.z + ch.h + d.lining_t + d.roof_t, back)


def contains(env, p, tol=1e-6):
    """Whether plan point p = (x, y, z) is inside the envelope."""
    ch = env.chord
    u, v = ch.local(p[:2])
    if not (env.v0 - tol <= v <= env.v1 + tol and env.z0 - tol <= p[2] <= env.z1 + tol):
        return False
    lo = v * _tan_half(ch, END_A) if ch.mitred(END_A) else -env.back
    hi = ch.L - v * _tan_half(ch, END_B) if ch.mitred(END_B) else ch.L + env.back
    return lo - tol <= u <= hi + tol


def clear_box(ch, d):
    """(u0, u1, v0, v1, z0, z1): the walking space kept free of solid parts from the floor to DOOR_H, leaving
    wall_zone beside each wall for its fixtures, over the u range every layer covers."""
    lo, hi = span(ch, -ch.W / 2, ch.W / 2, True, d)
    return (lo, hi, -ch.W / 2 + d.wall_zone, ch.W / 2 - d.wall_zone, ch.z, ch.z + d.door_h)


def model_record(model_name):
    return model_name.split(MODEL_SEP)[0]


# ---------------------------------------------------------------------------------------------------- the layout's name
def _words(name):
    parts = re.sub(r"([a-z0-9])([A-Z])", r"\1 \2", name)
    return [p for p in re.split(r"[^a-z0-9]+", parts.lower()) if p != ""]


class Names:
    """The layout's element names: what kind each is and what a sign at an opening to it says. `chs` is chords()'s
    map, whose mitres join an arc's chords into one walk."""

    def __init__(self, layout, chs):
        self.kinds, self.compounds, self.corridors, self.chords = {}, {}, {}, chs
        for rec in layout.get(CORRIDORS, ()):
            self.kinds[rec["name"]] = KIND_CORRIDOR
            self.corridors[rec["name"]] = rec
        for rec in layout.get(ROOMS, ()):
            self.kinds[rec["name"]] = KIND_ROOM
        for r in layout.get(RISERS, ()):
            self.kinds[r["vestibule"]["name"]] = KIND_ROOM
            self.compounds[r["vestibule"]["name"]] = r["compound"]
        dock = layout.get(DOCK)
        if dock is not None:
            self.kinds[dock["hall"]["name"]] = KIND_ROOM
        for rec in layout.get(STAIRS, ()):
            self.kinds[rec["name"]] = KIND_STAIR
        for rec in layout.get(LIFTS, ()):
            self.kinds[rec["id"]] = KIND_LIFT
            for stop in rec.get("stops", ()):
                if stop.get("lobby") is not None:
                    self.kinds[stop["lobby"]["name"]] = KIND_ROOM

    def kind(self, to):
        k = self.kinds.get(to)
        if k is not None:
            return k
        words = _words(to)
        if "stair" in words or "stairs" in words:
            return KIND_STAIR
        if "lift" in words:
            return KIND_LIFT
        if "pit" in words:
            return KIND_PIT
        return KIND_UNKNOWN

    def _direct(self, to):
        if to in self.compounds:
            c = self.compounds[to]
            return (COMPOUND_KO % c, COMPOUND_EN % c)
        words = _words(to)
        for word in words:
            if COMPOUND_RE.match(word):
                c = word.upper()
                return (COMPOUND_KO % c, COMPOUND_EN % c)
        for keys, key in KEYWORDS:
            if all(k in words for k in keys):
                return WAYFINDING[key]
        return None

    def sign_for(self, to, came_from):
        """(ko, en) for a sign at an opening to `to`, following corridors (ends first, then the chords mitred to it,
        then its side openings) to the first named place: an arc's chords lead on to the places at its ends."""
        seen, queue = {came_from}, [to]
        while len(queue) > 0:
            name = queue.pop(0)
            if name in seen:
                continue
            seen.add(name)
            text = self._direct(name)
            if text is not None:
                return text
            rec = self.corridors.get(name)
            if rec is not None:
                ops = rec.get("openings", ())
                queue.extend(o["to"] for o in ops if o["side"] in (END_A, END_B))
                ch = self.chords.get(name)
                if ch is not None:
                    queue.extend(n for n in ch.joined.values() if n is not None)
                queue.extend(o["to"] for o in ops if o["side"] not in (END_A, END_B))
        return None


# ---------------------------------------------------------------------------------------------------- ids
class Ids:
    """Meta rows: archive ids for archive objects, house ids numbered per role."""

    def __init__(self, w, kit):
        self.w, self.kit, self.n = w, kit, collections.Counter()

    def house(self, role, component, placement):
        self.n[role] += 1
        return self.kit.meta(self.w, role, self.n[role], component, placement)

    def either(self, found, role, component, placement):
        if found is not None:
            return self.w.meta(found, GROUP, component, placement)
        return self.house(role, component, placement)


def _collinear(ctx, role, p0, p1, tol):
    """The id of an archive object of `role` (a beam or polyline) lying along the plan line p0-p1 within tol."""
    dv = _sub(p1, p0)
    length = _len(dv)
    for obj in ctx.role(role):
        pts = ctx.outline(obj)
        ends = (pts[0], pts[-1])
        off = [abs(_cross(dv, _sub(q, p0))) / length for q in ends]
        along = sorted((_sub(q, p0)[0] * dv[0] + _sub(q, p0)[1] * dv[1]) / length for q in ends)
        if max(off) <= tol and along[1] > 0 and along[0] < length:
            return obj["id"]
    return None


# ---------------------------------------------------------------------------------------------------- corridors
class Run:
    """One corridor's build: its chord, a z-0 frame at a, a model per segment and the Meta rows it uses."""

    def __init__(self, ctx, w, kit, d, ids, names, ch):
        self.ctx, self.w, self.kit, self.d, self.ids, self.names, self.ch = ctx, w, kit, d, ids, names, ch
        self.f = kit.Frame(ch.a[0], ch.a[1], 0.0, ch.yaw)
        self.cuts = _cuts(ch, d)
        self.models = [w.model("%s%s%d" % (ch.name, MODEL_SEP, k + 1)) for k in range(len(self.cuts) - 1)]
        self.meta = self._metas()

    def _metas(self):
        ch, d, ids, ctx = self.ch, self.d, self.ids, self.ctx
        out = {}
        for side, sgn in ((SIDE_L, 1), (SIDE_R, -1)):
            v = sgn * (ch.W / 2 + d.t / 2)
            out[side] = ids.either(_collinear(ctx, ROLE_WALL, ch.pt(0, v), ch.pt(ch.L, v), d.t), "wall", "wall",
                                   ch.name)
        out["slab"] = ids.either(_collinear(ctx, ROLE_FLOOR, ch.a, ch.b, d.t), "slab", "floor", ch.name)
        out["tray"] = ids.either(_collinear(ctx, ROLE_CABLE, ch.a, ch.b, ch.W / 2), "tray", "cable_tray", ch.name)
        for role in ("tiles", "joint", "drain", "end_wall", "roof", "lining", "skirting", "glow", "services", "pipe",
                     "fire_hose", "extinguisher", "sign", "door", "zone"):
            out[role] = ids.house(role, role, ch.name)
        return out

    def seg(self, u):
        """The model of the segment holding u."""
        for k in range(len(self.models) - 1):
            if u <= self.cuts[k + 1]:
                return self.models[k]
        return self.models[-1]

    def pieces(self, lo, hi):
        """(u0, u1, model) pieces of the range lo..hi, cut at the segment boundaries (the first and last reach past
        the record's ends where a mitre carries a layer beyond them)."""
        out = []
        last = len(self.models) - 1
        for k, m in enumerate(self.models):
            u0 = lo if k == 0 else max(lo, self.cuts[k])
            u1 = hi if k == last else min(hi, self.cuts[k + 1])
            if u1 - u0 > JOIN_TOL:
                out.append((u0, u1, m))
        return out


def _cuts(ch, d):
    """The segment boundaries along u: evenly about segment_len apart, each moved off any opening and clear of the
    ends' mitres."""
    n = max(1, math.ceil(ch.L / d.segment_len))
    blocked = _blocked(ch, SIDE_L, OPENING_MARGIN) + _blocked(ch, SIDE_R, OPENING_MARGIN)
    lo, hi = d.t + END_MARGIN + ch.W, ch.L - d.t - END_MARGIN - ch.W
    cuts = [0.0]
    for k in range(1, n):
        x = _nearest_free(k * ch.L / n, blocked, lo, hi, 0.0)
        if x is None:
            _warn("%s: no free cut near u %.1f; one longer model there" % (ch.name, k * ch.L / n))
            continue
        cuts.append(x)
    cuts = sorted(set(cuts))  # dense openings can move a cut past the next one's target
    cuts = [c for k, c in enumerate(cuts) if k == 0 or c - cuts[k - 1] > JOIN_TOL]
    cuts.append(ch.L)
    return cuts


def _layer(r, v_lo, v_hi, z0, z1, *, finish, meta, flags, inner):
    """A layer of the section: one box per segment over its span, and its mitre fill at end B."""
    ch, w = r.ch, r.w
    lo, hi = span(ch, v_lo, v_hi, inner, r.d)
    for u0, u1, m in r.pieces(lo, hi):
        r.f.box(w, (u0 + u1) / 2, (v_lo + v_hi) / 2, z0, u1 - u0, v_hi - v_lo, z1 - z0, finish=finish, model=m,
                flags=flags, meta=meta)
    mitre_fill(w, ch, v_lo, v_hi, z0, z1, finish=finish, meta=meta, flags=flags, model=r.models[-1])


def _drain_band(ch, d):
    v0 = -ch.W / 2 + d.skirting_d
    return v0, v0 + DRAIN_W


def _floor(r):
    """The slab, the tiles either side of the drain, the drain, the joints and bands, the tiles in each plain
    opening's reveal."""
    ch, d, fin = r.ch, r.d, r.d.fin
    half, zt = ch.W / 2, ch.z - d.finish_t
    _layer(r, -half - d.t, half + d.t, zt - d.slab_t, zt, finish=fin["slab"], meta=r.meta["slab"], flags=FLAG_STRUCT,
           inner=False)
    vd0, vd1 = _drain_band(ch, d)
    for v0, v1 in ((-half, vd0), (vd1, half)):
        _layer(r, v0, v1, zt, ch.z, finish=fin["floor"], meta=r.meta["tiles"], flags=FLAG_STRUCT, inner=True)
    lo, hi = span(ch, vd0, vd1, True, d)
    for u0, u1, m in r.pieces(lo, hi):
        r.kit.drain_channel(r.w, r.f, u0, (vd0 + vd1) / 2, u1, (vd0 + vd1) / 2, ch.z, DRAIN_W, model=m,
                            meta=r.meta["drain"])
    mitre_fill(r.w, ch, vd0, vd1, zt, ch.z, finish=fin["floor"], meta=r.meta["tiles"], flags=FLAG_STRUCT,
               model=r.models[-1])
    _joints(r, vd1, half)
    _reveal_floors(r)


def _joints(r, v0, v1):
    """Cross joints every tile (a paving band every BAND_EVERY_TILES) where the whole field is laid, and a long joint
    on the tile courses' lines, each a COPLANAR_SET proud of the tiles."""
    ch, d = r.ch, r.d
    lo = max(span(ch, v0, v1, True, d)[0], span(ch, -ch.W / 2 - d.t, ch.W / 2 + d.t, True, d)[0])
    hi = min(span(ch, v0, v1, True, d)[1], span(ch, -ch.W / 2 - d.t, ch.W / 2 + d.t, True, d)[1])
    for k in range(math.floor(lo / d.tile) + 1, math.ceil(hi / d.tile)):
        u = k * d.tile
        width = d.band_w if k % BAND_EVERY_TILES == 0 else d.joint
        if u - width / 2 <= lo or u + width / 2 >= hi:
            continue
        r.f.box(r.w, u, (v0 + v1) / 2, ch.z, width, v1 - v0, d.set, finish=d.fin["wall_dark"], model=r.seg(u),
                flags=FLAG_JOINT, meta=r.meta["joint"])
    j = math.ceil(v0 / d.tile)
    while j * d.tile < v1 - d.joint:
        if j * d.tile > v0 + d.joint:
            lo_j, hi_j = span(ch, j * d.tile - d.joint / 2, j * d.tile + d.joint / 2, True, d)
            for u0, u1, m in r.pieces(lo_j, hi_j):
                r.f.box(r.w, (u0 + u1) / 2, j * d.tile, ch.z, u1 - u0, d.joint, d.set, finish=d.fin["wall_dark"],
                        model=m, flags=FLAG_JOINT, meta=r.meta["joint"])
        j += 1


def _reveal_floors(r):
    """Tiles through each plain opening's reveal (a door's own threshold fills its reveal)."""
    ch, d = r.ch, r.d
    for side, sgn in ((SIDE_L, 1), (SIDE_R, -1)):
        for o in ch.side_openings(side):
            if r.names.kind(o["to"]) != KIND_ROOM:
                r.f.box(r.w, o["s"], sgn * (ch.W / 2 + d.t / 2), ch.z - d.finish_t, o["width"], d.t, d.finish_t,
                        finish=d.fin["floor"], model=r.seg(o["s"]), flags=FLAG_STRUCT, meta=r.meta["tiles"])
    for end in (END_A, END_B):
        o = ch.end_opening[end]
        if o is not None and ch.end[end] == END_WALL and r.names.kind(o["to"]) != KIND_ROOM:
            u = d.t / 2 if end == END_A else ch.L - d.t / 2
            r.f.box(r.w, u, 0.0, ch.z - d.finish_t, d.t, o["width"], d.finish_t, finish=d.fin["floor"],
                    model=r.seg(u), flags=FLAG_STRUCT, meta=r.meta["tiles"])


def _opening_h(r, o):
    """An opening's height in the wall: a door's rough opening (its head lining over DOOR_H), else the record's."""
    return r.d.door_open_h if r.names.kind(o["to"]) == KIND_ROOM else o["height"]


def _walls(r):
    """Both side walls (board-formed, with their openings and doors) with their mitre fills, and the end walls."""
    ch, d = r.ch, r.d
    z0, top = ch.z - d.finish_t, ch.z + ch.h + d.lining_t
    face = (d.finish_t, d.finish_t + ch.h)  # the courses' exposed face: floor to lining
    for side, sgn in ((SIDE_L, 1), (SIDE_R, -1)):
        v_lo, v_hi = (ch.W / 2, ch.W / 2 + d.t) if sgn > 0 else (-ch.W / 2 - d.t, -ch.W / 2)
        vc = (v_lo + v_hi) / 2
        lo, hi = span(ch, v_lo, v_hi, False, d)
        for u0, u1, m in r.pieces(lo, hi):
            ops = [(o["s"] - u0, o["width"], _opening_h(r, o) + d.finish_t) for o in ch.side_openings(side)
                   if u0 < o["s"] < u1]
            r.kit.wall(r.w, r.f, u0, vc, u1, vc, z0, top - z0, d.t, finish=d.fin["wall"], model=m, openings=ops,
                       meta=r.meta[side], bands=True, face=face)
        mitre_fill(r.w, ch, v_lo, v_hi, z0, top, finish=d.fin["wall"], meta=r.meta[side], flags=FLAG_STRUCT,
                   model=r.models[-1])
        for o in ch.side_openings(side):
            _door(r, o, o["s"], vc, 0.0)
    for end in (END_A, END_B):
        if ch.end[end] != END_WALL:
            continue
        u = d.t / 2 if end == END_A else ch.L - d.t / 2
        o = ch.end_opening[end]
        ops = [] if o is None else [(ch.W / 2, o["width"], _opening_h(r, o) + d.finish_t)]
        r.kit.wall(r.w, r.f, u, -ch.W / 2, u, ch.W / 2, z0, top - z0, d.t, finish=d.fin["wall"], model=r.seg(u),
                   openings=ops, meta=r.meta["end_wall"], bands=True, face=face)
        if o is not None:
            _door(r, o, u, 0.0, 90.0)


def _door(r, o, u, v, wall_yaw):
    kind = r.names.kind(o["to"])
    if kind == KIND_ROOM:
        r.kit.door(r.w, r.f, u, v, r.ch.z, o["width"], wall_yaw, model=r.seg(u),
                   double=o["width"] > r.d.door_single, wall_t=r.d.t, meta=r.meta["door"])
    elif kind == KIND_UNKNOWN:
        _warn("%s: the opening to %r names nothing in the layout; built as a plain opening" % (r.ch.name, o["to"]))


def _skirting(r):
    """Skirting on both side walls between their openings (clear of door casings), and across each end wall."""
    ch, d = r.ch, r.d
    for side, sgn in ((SIDE_L, 1), (SIDE_R, -1)):
        v_lo, v_hi = (ch.W / 2 - d.skirting_d, ch.W / 2) if sgn > 0 else (-ch.W / 2, -ch.W / 2 + d.skirting_d)
        lo, hi = span(ch, v_lo, v_hi, True, d)
        runs, start = [], lo
        for o in sorted(ch.side_openings(side), key=lambda o: o["s"]):
            gap = o["width"] / 2 + (d.casing_w if r.names.kind(o["to"]) == KIND_ROOM else 0.0)
            runs.append((start, o["s"] - gap))
            start = o["s"] + gap
        runs.append((start, hi))
        for a, b in runs:
            for u0, u1, m in r.pieces(a, b):
                r.f.box(r.w, (u0 + u1) / 2, (v_lo + v_hi) / 2, ch.z, u1 - u0, d.skirting_d, d.skirting_h,
                        finish=d.fin["skirting"], model=m, flags=FLAG_DECOR, meta=r.meta["skirting"])
        mitre_fill(r.w, ch, v_lo, v_hi, ch.z, ch.z + d.skirting_h, finish=d.fin["skirting"],
                   meta=r.meta["skirting"], flags=FLAG_DECOR, model=r.models[-1])
    for end in (END_A, END_B):
        if ch.end[end] == END_WALL:
            _end_skirting(r, end)


def _end_skirting(r, end):
    ch, d = r.ch, r.d
    u = d.t + d.skirting_d / 2 if end == END_A else ch.L - d.t - d.skirting_d / 2
    o = ch.end_opening[end]
    edge = ch.W / 2 - d.skirting_d
    if o is None:
        runs = [(-edge, edge)]
    else:
        gap = o["width"] / 2 + (d.casing_w if r.names.kind(o["to"]) == KIND_ROOM else 0.0)
        runs = [(-edge, -gap), (gap, edge)]
    for a, b in runs:
        if b - a > JOIN_TOL:
            r.f.box(r.w, u, (a + b) / 2, ch.z, d.skirting_d, b - a, d.skirting_h, finish=d.fin["skirting"],
                    model=r.seg(u), flags=FLAG_DECOR, meta=r.meta["skirting"])


def _ceiling(r):
    """The lining and the roof slab; under the lining the glow line with its lights, the ceiling services, the tray
    and the pipes (the runs on hangers to the lining)."""
    ch, d, fin = r.ch, r.d, r.d.fin
    half, zc = ch.W / 2, ch.z + ch.h
    _layer(r, -half, half, zc, zc + d.lining_t, finish=fin["ceiling"], meta=r.meta["lining"], flags=FLAG_STRUCT,
           inner=True)
    _layer(r, -half - d.t, half + d.t, zc + d.lining_t, zc + d.lining_t + d.roof_t, finish=fin["slab"],
           meta=r.meta["roof"], flags=FLAG_STRUCT, inner=False)
    lo, hi = span(ch, -d.glow_half, d.glow_half, True, d)
    for u0, u1, m in r.pieces(lo, hi):
        r.kit.glow_line(r.w, r.f, u0, 0.0, u1, 0.0, zc, model=m, light_kind=LIGHT_KIND, every=d.light_every,
                        meta=r.meta["glow"])
    # the services' row midway between the glow line and the pipes; the kit centres a grid in a rect kept
    # HWA_CEILING_CLEAR in from its edges, so the rect is the row +/- that
    pipe_zone = max(inset + rad for inset, rad, _ in PIPE_RUNS)
    vs = (half - pipe_zone) / 2
    lo, hi = span(ch, vs - d.ceiling_clear, vs + d.ceiling_clear, True, d)
    for u0, u1, m in r.pieces(lo, hi):
        r.kit.ceiling_services(r.w, r.f, u0, vs - d.ceiling_clear, u1, vs + d.ceiling_clear, zc, model=m,
                               spacing=d.light_every, meta=r.meta["services"])
    vt = -half + TRAY_INSET
    lo, hi = span(ch, vt - d.tray_w / 2, vt + d.tray_w / 2, True, d)
    for u0, u1, m in r.pieces(lo, hi):
        r.kit.cable_tray(r.w, r.f, u0, vt, u1, vt, zc - TRAY_DROP, model=m, ceiling=zc, meta=r.meta["tray"])
    for inset, rad, role in PIPE_RUNS:
        vp = half - inset
        lo, hi = span(ch, vp - rad, vp + rad, True, d)
        for u0, u1, m in r.pieces(lo, hi):
            r.kit.pipe_run(r.w, r.f, u0, vp, u1, vp, zc - PIPE_DROP, rad, model=m, finish=fin[role], ceiling=zc,
                           meta=r.meta["pipe"])


def _pair_h(d):
    """A bilingual plate pair's height (two rows)."""
    return 2 * d.sign_ph


def _sign(r, u, v, zc, face_yaw, text, m, style=None):
    """A bilingual sign whose pair is centred at zc (kit.sign centres the Korean-over-English pair on its z),
    standing FIT_OFF off the face at (u, v), clear of the skirting."""
    d = r.d
    kw = {} if style is None else {"style": style}
    r.kit.sign(r.w, r.f, u, v, zc, face_yaw, text[0], text[1], model=m, off=d.fit_off,
               meta=r.meta["sign"], **kw)


def _band(r, o):
    """(z0, z1): over an opening's head (and its casing), under the services: where its plate hangs."""
    ch, d = r.ch, r.d
    top = _opening_h(r, o) + (d.casing_w if r.names.kind(o["to"]) == KIND_ROOM else 0.0)
    return ch.z + top, ch.z + ch.h - SERVICES_DEPTH


def _text(r, o):
    """(ko, en) for the plate at an opening: its record's `sign` when it has text, else the layout's names."""
    sign = o.get(OPENING_SIGN)
    if sign is not None and sign[SIGN_KO] != "" and sign[SIGN_EN] != "":
        return (sign[SIGN_KO], sign[SIGN_EN])
    return r.names.sign_for(o["to"], r.ch.name)


def _signs(r):
    """A plate over every opening (the exit sign over a stair's), a blade beside every junction. A side junction
    whose opening reaches the services line has no wall over it, so its blade is its only sign."""
    ch, d = r.ch, r.d
    for side, sgn in ((SIDE_L, 1), (SIDE_R, -1)):
        for o in ch.side_openings(side):
            text, kind = _text(r, o), r.names.kind(o["to"])
            bladed = kind in JUNCTION_KINDS and text is not None
            z0, z1 = _band(r, o)
            if not (bladed and z1 <= z0):
                _opening_sign(r, o, o["s"], sgn * ch.W / 2, -90.0 * sgn, text, kind)
            if bladed:
                _blade(r, o["s"] - o["width"] / 2 - BLADE_JAMB - BLADE_T / 2, sgn, text)
    for end in (END_A, END_B):
        o = ch.end_opening[end]
        if o is None:
            continue
        text, kind = _text(r, o), r.names.kind(o["to"])
        if ch.end[end] == END_WALL:
            u = d.t if end == END_A else ch.L - d.t
            _opening_sign(r, o, u, 0.0, 0.0 if end == END_A else 180.0, text, kind)
        elif text is not None:  # an open end: a blade on the left wall just short of it, read walking out
            u = BLADE_JAMB + BLADE_T / 2 if end == END_A else ch.L - BLADE_JAMB - BLADE_T / 2
            _blade(r, u, 1, text)
        else:
            _warn("%s: no destination found through end %s (to %r); no sign there" % (ch.name, end, o["to"]))


def _opening_sign(r, o, u, v, face_yaw, text, kind):
    z0, z1 = _band(r, o)
    if z1 - z0 < _pair_h(r.d):
        _warn("%s: no room over the opening to %r for its sign" % (r.ch.name, o["to"]))
        return
    if kind == KIND_STAIR:
        _sign(r, u, v, (z0 + z1) / 2, face_yaw, (r.kit.EXIT_KO, r.kit.EXIT_EN), r.seg(u), style=r.kit.STYLE_EXIT)
        return
    if text is None:
        _warn("%s: no destination for the opening to %r; no sign over it" % (r.ch.name, o["to"]))
        return
    _sign(r, u, v, (z0 + z1) / 2, face_yaw, text, r.seg(u))


def _blade(r, u, sgn, text):
    """A Hood fin projecting from the wall on side sgn (1 left, -1 right) over a door's height, a plate on each
    face, the fin a plate's width and its margins out from the wall's fit-out line."""
    ch, d = r.ch, r.d
    z0, z1 = ch.z + d.door_open_h + d.casing_w, ch.z + ch.h - SERVICES_DEPTH
    proj = d.sign_w + 2 * d.sign_margin
    v_lo, v_hi = (ch.W / 2 - d.fit_off - proj, ch.W / 2) if sgn > 0 else (-ch.W / 2, -ch.W / 2 + d.fit_off + proj)
    lo, hi = span(ch, v_lo, v_hi, True, d)
    if u - BLADE_T / 2 < lo or u + BLADE_T / 2 > hi:
        _warn("%s: a blade sign at u %.1f would stand past the corridor's end; none there" % (ch.name, u))
        return
    height = _pair_h(d) + 2 * d.sign_margin
    if z1 - z0 < height:
        _warn("%s: no room for a blade sign at u %.1f" % (ch.name, u))
        return
    zc = (z0 + z1) / 2
    vc = sgn * (ch.W / 2 - d.fit_off - proj / 2)
    m = r.seg(u)
    r.f.box(r.w, u, vc, zc - height / 2, BLADE_T, proj, height, finish=d.fin["hood"], model=m, flags=FLAG_DECOR,
            meta=r.meta["sign"])
    for du, yaw in ((-BLADE_T / 2, 180.0), (BLADE_T / 2, 0.0)):
        r.kit.sign(r.w, r.f, u + du, vc, zc, yaw, text[0], text[1], model=m, meta=r.meta["sign"])


def _fire(r):
    """Hose cabinets every hose_every on the left wall (from half that from the start), an extinguisher beside each
    and one midway between."""
    ch, d = r.ch, r.d
    lo, hi = span(ch, ch.W / 2 - d.wall_zone, ch.W / 2, True, d)
    lo, hi = lo + END_MARGIN, hi - END_MARGIN
    blocked = _blocked(ch, SIDE_L, OPENING_MARGIN)
    s = d.hose_every / 2
    while s < ch.L:
        x = _nearest_free(s, blocked, lo, hi - CAB_W / 2 - EXT_BESIDE - EXT_R, CAB_W / 2)
        if x is None:
            _warn("%s: no free wall for a hose cabinet near u %.1f" % (ch.name, s))
        else:
            _hose_cabinet(r, x)
            _extinguisher(r, x + CAB_W / 2 + EXT_BESIDE)
            blocked.append((x - CAB_W / 2 - OPENING_MARGIN, x + CAB_W / 2 + EXT_BESIDE + EXT_R + OPENING_MARGIN))
        s += d.hose_every
    s = d.hose_every
    while s < ch.L:
        x = _nearest_free(s, blocked, lo, hi, EXT_R)
        if x is None:
            _warn("%s: no free wall for an extinguisher near u %.1f" % (ch.name, s))
        else:
            _extinguisher(r, x)
            blocked.append((x - EXT_R - OPENING_MARGIN, x + EXT_R + OPENING_MARGIN))
        s += d.hose_every


def _hose_cabinet(r, u):
    """A surface-mounted hose cabinet on the left wall, FIT_OFF off its face: a sheet-steel box open at the front,
    the reel inside, a glazed door in a steel frame, a brass handle, its sign over it."""
    ch, d, fin, w, f = r.ch, r.d, r.d.fin, r.w, r.f
    m, meta = r.seg(u), r.meta["fire_hose"]
    back = ch.W / 2 - d.fit_off          # the box's back, on the wall's fit-out line
    z0, sk = ch.z + CAB_Z, CAB_SKIN
    inner = CAB_D - sk
    f.box(w, u, back - sk / 2, z0, CAB_W, sk, CAB_H, finish=fin["steel"], model=m, meta=meta)
    for k in (-1, 1):
        f.box(w, u + k * (CAB_W - sk) / 2, back - sk - inner / 2, z0, sk, inner, CAB_H, finish=fin["steel"],
              model=m, meta=meta)
    for zb in (z0, z0 + CAB_H - sk):
        f.box(w, u, back - sk - inner / 2, zb, CAB_W - 2 * sk, inner, sk, finish=fin["steel"], model=m, meta=meta)
    reel_v = back - sk - REEL_T / 2
    f.cyl(w, u, reel_v, z0 + CAB_H / 2 - REEL_R, REEL_T, 2 * REEL_R, 2 * REEL_R, finish=fin["hood"], model=m,
          meta=meta, yaw=90.0)
    vd = back - CAB_D - CAB_DOOR_T / 2
    fr = CAB_FRAME
    for du, dz, su, sz in ((0.0, 0.0, CAB_W, fr), (0.0, CAB_H - fr, CAB_W, fr),
                           (-(CAB_W - fr) / 2, fr, fr, CAB_H - 2 * fr), ((CAB_W - fr) / 2, fr, fr, CAB_H - 2 * fr)):
        f.box(w, u + du, vd, z0 + dz, su, CAB_DOOR_T, sz, finish=fin["steel"], model=m, flags=FLAG_DECOR, meta=meta)
    f.box(w, u, vd, z0 + fr, CAB_W - 2 * fr, CAB_DOOR_T, CAB_H - 2 * fr, finish=fin["glass"], model=m,
          flags=FLAG_DECOR + "n", meta=meta)
    f.box(w, u + CAB_W / 2 - fr - HANDLE, vd - CAB_DOOR_T / 2 - HANDLE / 2, z0 + (CAB_H - HANDLE_L) / 2, HANDLE,
          HANDLE, HANDLE_L, finish=fin["trim"], model=m, flags=FLAG_DECOR, meta=meta)
    _sign(r, u, ch.W / 2, z0 + CAB_H + SIGN_OVER, -90.0, FIRE_HOSE, m)


def _extinguisher(r, u):
    """A wall-bracket extinguisher on the left wall: the bracket's plate and arm, the body, the valve head, its
    sign over it."""
    ch, d, fin, w, f = r.ch, r.d, r.d.fin, r.w, r.f
    m, meta = r.seg(u), r.meta["extinguisher"]
    back = ch.W / 2 - d.fit_off
    z0 = ch.z + EXT_Z
    plate = EXT_STANDOFF / 2
    f.box(w, u, back - plate / 2, z0, 2 * EXT_R, plate, EXT_H, finish=fin["steel"], model=m, meta=meta)
    f.box(w, u, back - plate - plate / 2, z0 + EXT_H / 2, HANDLE, plate, HANDLE, finish=fin["steel"], model=m,
          meta=meta)
    vc = back - EXT_STANDOFF - EXT_R
    body = EXT_H - EXT_HEAD
    f.vcyl(w, u, vc, z0, z0 + body, 2 * EXT_R, finish=fin["hood"], model=m, meta=meta)
    f.vcyl(w, u, vc, z0 + body, z0 + EXT_H, EXT_R, finish=fin["steel"], model=m, meta=meta)
    _sign(r, u, ch.W / 2, z0 + EXT_H + SIGN_OVER, -90.0, EXTINGUISHER, m)


def _zones(r):
    ch = r.ch
    lo, hi = span(ch, -ch.W / 2, ch.W / 2, True, r.d)
    for u0, u1, m in r.pieces(lo, hi):
        r.kit.interior_zone(r.w, r.f, u0, -ch.W / 2, u1, ch.W / 2, ch.z, ch.z + ch.h, model=m, meta=r.meta["zone"])


def build_corridor(ctx, w, kit, d, ids, names, ch):
    """One corridor's rows; returns its Run (its models and cuts)."""
    if ch.h - SERVICES_DEPTH - d.door_open_h - d.casing_w < 0:
        raise ValueError("%s: %s is %.2f high, too low for a door and its services" % (WHO, ch.name, ch.h))
    r = Run(ctx, w, kit, d, ids, names, ch)
    _floor(r)
    _walls(r)
    _skirting(r)
    _ceiling(r)
    _signs(r)
    _fire(r)
    _zones(r)
    return r


# ---------------------------------------------------------------------------------------------------- entry
def build(ctx, layout, w, kit):
    """Every Corridor and Riser record's rows into w (module docstring)."""
    d = dims(ctx, kit)
    ids = Ids(w, kit)
    chs = chords(layout, d)
    names = Names(layout, chs)
    for ch in chs.values():
        build_corridor(ctx, w, kit, d, ids, names, ch)
    for riser in layout.get(RISERS, ()):
        build_riser(ctx, w, kit, d, ids, riser)
