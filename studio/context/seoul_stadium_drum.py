"""The Seoul 2100 stadium's drum and concourse hall (brief 42, s2; answers 14, 15, 18, 55 to 57, 88, 89, 99 and 106;
brief 56 items 12, 36, 39, 49 and 50): their rows on a seoul_rows writer, from the archive's stadium.* objects (read
through ctx) and the shared values in seoul_stadium_dims.

What it owns
- Drum01..DrumNN (SECTORS equal angular sectors from archive 0 degrees, Atomic, parent 0):
  - the base (brief 56 items 36, 49 and 50): the fluted Charcoal concrete in the glazing line from dims.SLAB_TOP to
    dims.CONCOURSE_ROOF_TOP, between the outer piers, built here by seoul_stadium_wall_base (its docstring). A bay
    keeps its archive arc's id; a bay in the archive's gaps takes HOUSE_ID % (H_BASE, n), n its facet's number from 1.
    The arcs the facade omits (seoul_stadium.omitted) keep no id.
  - the end screens (seoul_stadium_joints.screens): over each terrace end's bays, in the glazing line, from the
    terrace's floor to the wall's ring beam's underside (seoul_stadium_wall_dims.ring_beam_z): a sill, glass and a
    head per bay and a Stainless mullion on each bay line, cut round the outer piers (brief 56 item 39), so no player
    steps between the louvres onto the drum. Where the arch beam's top (Plan.arch_top) rises above the terrace's
    floor, the sill follows it SILL_H deep and the glass and the mullions stand on it (brief 56 item 67).
  - the foot band: a BlackStone plinth outside the glazing, and in front of it a Glow strip behind a stone lip that
    hides it, washing the piers and louvres upward; it stops at the exits, the arrival and the joints, and round each
    grade pier's shoe.
  - FINS_PER_BAY, FIN_STEP and FIN_T: the pitch and blade of the wall's louvres (seoul_stadium_wall) and the towers'
    rings.
  - the arch (answer 55, brief 56 items 9 and 67): its line only (Arch, arch(ctx)); seoul_stadium_wall builds its
    beam. Its underside springs at dims.ARCH_SPRING_Z from the edges of the ARCH_FROM and ARCH_TO joints' openings
    that face the arrival (SPAN_A1 and SPAN_A0, clear of those openings through the glazing's depth), so its span is
    symmetric about the arrival's axis, and crowns at dims.ARCH_CROWN_Z over the arrival: two circular arcs in the
    unrolled elevation, level at the crown, one straight piece per bay meeting its neighbours on the bay lines.
- Concourse01..ConcourseNN (the same sectors): the concourse roof from dims.INNER_FASCIA_R to the glazing's inner
  face, dims.CONCOURSE_CLEAR to dims.CONCOURSE_ROOF_TOP: a Charcoal slab whose underside is the soffit, with a
  recessed Glow cove ring (a kit LIGHT_KIND light every ROOF_LIGHT_EVERY bays); the inner fascia is the slab's
  inner face, continuous all round and clear of trim between dims.CONCOURSE_CLEAR and dims.CONCOURSE_ROOF_TOP (s3's
  wash mounts), with a brass line on the roof just above it. And the surviving stadium.perimeter_column.* at their
  archive centres and section, raised to dims.CONCOURSE_CLEAR: board-formed Concrete lifts with reveals and a brass
  ring at base and capital.

Faces: every ring here is the dims.RING_FACETS-gon on dims.RING_PHASE. At vertex radius (a face mid-facet sits r *
cos(half a facet) from the centre): the glazing's (the base's) inner and outer faces (dims.GLAZING_R -/+
dims.GLAZING_T / 2), the plinth's inner face (dims.FIN_R0, the glazing's outer face), the roof's inner fascia
(dims.INNER_FASCIA_R) and outer edge (the glazing's inner face), the cove's edges. At apothem (the face's distance
mid-facet): the plinth's outer face and the strips in front of it.

API
- opening_spans(ctx) -> list[dict]: every opening in the glazing line (the dims.EXITS outside the joints, the
  joints of dims.GALLERIES, dims.ARRIVAL), sorted by angle, each {SPAN_KEY, SPAN_KIND (KIND_EXIT, KIND_JOINT or
  KIND_ARRIVAL), SPAN_SOURCE (its archive or house id), SPAN_DEG (its axis, archive degrees), SPAN_HALF (metres: for
  an exit or the arrival clear / 2 + dims.OPENING_FRAME, the glazing's stop across the axis, as the archive's portal
  jambs stand; for a joint, its half-width on the glazing line), SPAN_HALF_DEG (asin(SPAN_HALF / dims.GLAZING_R)),
  SPAN_A0 and SPAN_A1 (the axis -/+ SPAN_HALF_DEG), SPAN_HEAD (the opening's head, metres)}. Pure: dims only (ctx is
  the section's contract). A span's region is span_region(span): SPAN_HALF either side of its axis, square to it, or a
  joint's wedge (seoul_stadium_joints.region). The glazing line inside it, up to the span's top, is the entrances
  module's.
- arch(ctx) -> Arch: the arch over the arrival; Arch.underside(deg) -> float or None: the arch beam's underside
  (archive metres) where the ray at archive angle deg crosses the glazing's inner face, None off the arch: the
  entrances' frames and transoms in a span it crosses stop under it. arch_underside(ctx, deg) is
  arch(ctx).underside(deg). Arch.line(k) is facet k's piece of it in Frame(k, R_IN)'s elevation.
- pier_shoe_top(ctx) -> metres: the top of an outer pier's bronze shoe over its foot (brief 56 item 13): a roof node
  plate's thickness (seoul_roof_dims.NODE_T) over the foot band's lip, so the plinth and its strips stop against it.
- build(ctx, w, openings) -> dict: emits every row through the writer `w` (emit) and returns {RECORD_KEY:
  {RECORD_MODELS: {model name: Models index}}}. `openings` (the facade's peer_openings) cut nothing here: s5's stair
  wells go down from the concourse floor, under the roof.
- checks(ctx, tables) -> list[(bool, str)]: the entry the facade calls; seoul_stadium_drum_checks holds them.
- For seoul_stadium_drum_checks: emit(ctx, w) -> (Record, Plan), and the plane helpers polar, theta, facet_of, cross,
  clip, strip and span_region. For seoul_stadium_wall and seoul_stadium_wall_base: Plan (its arch_top(p) is the arch
  beam's top over an archive point, the one rule the louvres and the end screens stand on), Frame, Style, the
  elevation and radial emitters (plane_rect, plane_pieces, parallelogram, radial_box, layer) on any record with `w`,
  `add(model, indices)` and `dropped`; plane_box(ctx, fr, c, u, length, height, rho0, rho1) -> BoxArgs, the writer's
  box arguments plane_rect writes; and the region helpers allowed, overlap and outside_region.
- PLINTH_APOTHEM: the foot band's outer face (dims.outer_apothem()).

Units: sizes are archive metres (named below with their reason or archive id, or from dims) and archive degrees (CCW
from archive +x); plan studs and plan yaws come only through ctx.xy, ctx.z, ctx.studs and ctx.yaw.
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple, Optional, Sequence

import seoul_roof_dims as rdims
import seoul_roof_edges as redges
import seoul_rows as rows
import seoul_stadium as stadium
import seoul_stadium_dims as dims
import seoul_stadium_geom as geom
import seoul_stadium_joints as joints
import seoul_stadium_parts as parts
import seoul_stadium_wall_dims as wdims

Point = geom.Point
HalfPlane = tuple[float, float, float]  # (a, b, c): the side a x + b y + c >= 0
Region = list[HalfPlane]               # a convex region, the intersection of its half-planes
Interval = tuple[float, float]
Span = dict[str, Any]
Check = tuple[bool, str]
BoxArgs = tuple[float, float, float, float, float, float, float, float, float]  # a writer box's position, size, turn

# --- archive roles and ids -----------------------------------------------------------------------------------------
GROUP = "stadium"
ROLE_FASCIA = "perimeter_fascia"
ROLE_COLUMN = "perimeter_column"
GEOM, CENTRE, SIZE, START = "geometry", "center", "size", "start_deg"
ID = "id"
HOUSE_ID = "house.stadium.%s.%03d"
H_BASE, H_BASE_CORE, H_FOOT = "base", "base_core", "foot_band"
H_ROOF, H_SCREEN = "concourse_roof", "end_screen"

# Meta's ComponentType
C_COLUMN, C_BASE, C_BASE_CORE = ROLE_COLUMN, "base", "base_core"
C_PLINTH, C_FOOT_GLOW, C_FOOT_LIP = "plinth", "foot_glow", "foot_lip"
C_ROOF, C_SOFFIT, C_COVE, C_BRASS = "roof_slab", "soffit", "cove", "brass_line"
C_SCREEN = "end_screen"

# --- models and the record -----------------------------------------------------------------------------------------
MODEL_DRUM = "Drum%02d"
MODEL_CONCOURSE = "Concourse%02d"
SECTORS = 6  # 60-degree sectors: a few hundred drum and about 250 concourse parts each, under the core's chunk
RECORD_KEY = "DrumRecord"
RECORD_MODELS = "models"

# --- opening_spans' record -----------------------------------------------------------------------------------------
SPAN_KEY, SPAN_KIND, SPAN_SOURCE, SPAN_DEG = "key", "kind", "sourceId", "deg"
SPAN_HALF, SPAN_HALF_DEG, SPAN_A0, SPAN_A1 = "half", "halfDeg", "a0", "a1"
SPAN_HEAD = "head"
KIND_EXIT, KIND_JOINT, KIND_ARRIVAL = "exit", "joint", "arrival"
ARCH_FROM = dims.GALLERIES[2][0]  # GalleryC (210 degrees): the arch springs from its joint's arrival-facing edge
ARCH_TO = dims.GALLERIES[1][0]    # GalleryB (330 degrees): and lands on its joint's arrival-facing edge

# --- finishes and flags (answers 20 and 57: frozen Palette swatches) -----------------------------------------------
GLASS = rows.FINISH_PALETTE + "Glass"
STAINLESS = rows.FINISH_PALETTE + "Stainless"  # the end screens' members
STONE = rows.FINISH_PALETTE + "BlackStone"     # the foot band's plinth and lip
GLOW = rows.FINISH_PALETTE + "Glow"
CHARCOAL = rows.FINISH_PALETTE + "Charcoal"    # the concourse roof slab and its soffit, the base (brief 56 item 49)
CONCRETE = rows.FINISH_PALETTE + "Concrete"    # the columns' board-formed lifts
BRASS = rows.FINISH_PALETTE + "Brass"
LOCKED = rows.FLAG_STRUCTURAL
PLAIN = ""
GLASS_FLAGS = rows.FLAG_NO_SHADOW
GLOW_FLAGS = rows.FLAG_DECOR + rows.FLAG_NO_SHADOW
TRIM_FLAGS = rows.FLAG_DECOR
LIGHT_KIND = rows.LIGHT_KIT + "Soffit"  # Kit.Light.Soffit: a downward SurfaceLight, the house's soffit kind
LIGHT_FACE = "Bottom"                   # Enum.NormalId: the cove's glow faces the concourse floor

# --- the glazing line ----------------------------------------------------------------------------------------------
FACET_DEG = 360.0 / dims.RING_FACETS
HALF_FACET = math.radians(FACET_DEG / 2)
R_IN = dims.GLAZING_R - dims.GLAZING_T / 2   # the glazing's inner face (vertex radius)
R_OUT = dims.GLAZING_R + dims.GLAZING_T / 2  # its outer face, dims.FIN_R0
T_EFF = dims.GLAZING_T * math.cos(HALF_FACET)  # the glazing's depth square to a facet
MULLION_W = 0.1      # a slim Stainless mullion face (1/3 stud), slimmer than a fin so their faces never share a plane
MULLION_SETBACK = MULLION_W / 2 / math.cos(HALF_FACET)  # a bay's members stop here from its bay line: clear of the
#                                                         mullion, which is square to the bay line's ray
MULLION_INSET = MULLION_W / 2 * math.tan(HALF_FACET)    # the mullion's ends stay this far inside both faces' chords
SILL_H = 0.3          # the sill (1 stud)
HEAD_H = 0.3          # the head under the concourse roof (1 stud)
GLASS_T = 0.06        # the end screens' glass, centred in the glazing's depth
MIN_PIECE = 0.002     # a piece thinner than this (under a hundredth of a stud) is rounding, not a part

# --- the louvres' pitch (brief 56 item 15: the fins' pitch) and the foot band -------------------------------------
FINS_PER_BAY = 4      # answer 15's ring of slender blades: one on each bay line and three between, about 1 m apart
FIN_STEP = FACET_DEG / FINS_PER_BAY
FIN_T = 0.12          # a slender blade (0.4 stud)
PLINTH_H = 0.6        # the foot band's plinth (2 studs)
FOOT_GLOW_W = dims.FOOT_GLOW_W   # the Glow strip in front of the piers' and louvres' feet
FOOT_GLOW_H = 0.05    # a thin strip, under the lip's top so the lip hides it from the street
FOOT_LIP_W = dims.FOOT_LIP_W     # the lip in front of the strip
FOOT_LIP_H = 0.15     # half a stud: three times the strip's height
PLINTH_APOTHEM = dims.outer_apothem()  # the plinth's outer face

# --- the concourse roof and the columns ----------------------------------------------------------------------------
COVE_R = 70.7         # the cove ring's centre, about mid concourse (67.0 to 74.39), clear of the columns (73.05)
COVE_W = 0.4          # the cove's slot
COVE_DEPTH = 0.25     # the soffit layer under the slab: the slot's height
COVE_GLOW_T = 0.05    # the Glow strip at the slot's top, recessed COVE_DEPTH - COVE_GLOW_T above the soffit
ROOF_LIGHT_EVERY = 5  # a real light on every fifth bay's cove: 24 round the concourse
BRASS_W = 0.08        # the brass line on the roof at the fascia's top edge
BRASS_H = 0.05
COLUMN_RING_H = 0.1   # the brass ring at a column's base and capital (README section 3's thin brass rings)
COLUMN_RING_PROUD = 0.02  # the ring stands this far proud of the column's faces
COLUMN_LIFTS = 3      # board-formed concrete in three pours
COLUMN_REVEAL_H = 0.03    # the reveal between two pours
COLUMN_REVEAL_INSET = 0.02  # its depth into the column's faces

# --- tolerances ----------------------------------------------------------------------------------------------------
LENGTH_EPS = 1e-6        # metres: closer than this is touching
AREA_EPS = 1e-6          # square metres: a smaller overlap is a shared edge
QUARTER_TURN = 90.0
FULL_TURN = 360.0


# --- plane geometry (archive metres) -------------------------------------------------------------------------------
def polar(r: float, deg: float) -> Point:
    a = math.radians(deg)
    return (r * math.cos(a), r * math.sin(a))


def _add(a: Point, b: Point, k: float = 1.0) -> Point:
    return (a[0] + k * b[0], a[1] + k * b[1])


def cross(a: Point, b: Point) -> float:
    return a[0] * b[1] - a[1] * b[0]


def theta(k: int) -> float:
    """Facet k's first bay line (archive degrees)."""
    return dims.RING_PHASE + k * FACET_DEG


def facet_of(deg: float) -> int:
    return int(((deg - dims.RING_PHASE) % FULL_TURN) // FACET_DEG)


def _bay_line(deg: float) -> int:
    """The bay line a bearing on the grid stands on."""
    return round((deg - dims.RING_PHASE) / FACET_DEG) % dims.RING_FACETS


def _sector_of(deg: float) -> int:
    return int(((deg - dims.RING_PHASE) % FULL_TURN) // (FULL_TURN / SECTORS))


class Frame:
    """Facet k's chord on the n-gon of vertex radius r: origin at its first vertex, t along the chord (CCW), n square
    to it, outward. A point (s, rho) is origin + s t + rho n."""

    def __init__(self, k: int, r: float):
        p0, p1 = polar(r, theta(k)), polar(r, theta(k + 1))
        self.k = k
        self.o = p0
        self.length = math.dist(p0, p1)
        self.t = ((p1[0] - p0[0]) / self.length, (p1[1] - p0[1]) / self.length)
        self.n = (self.t[1], -self.t[0])

    def at(self, s: float, rho: float) -> Point:
        return _add(_add(self.o, self.t, s), self.n, rho)

    def ray_s(self, rho: float, deg: float) -> float:
        """Where the ray from the centre at deg crosses the line rho."""
        d = polar(1.0, deg)
        return -cross(d, self.at(0.0, rho)) / cross(d, self.t)


def _apothem_frame(k: int, apothem: float) -> Frame:
    return Frame(k, apothem / math.cos(HALF_FACET))


def clip(poly: Sequence[Point], region: Region) -> list[Point]:
    out = list(poly)
    for a, b, c in region:
        cur, out = out, []
        for i, p in enumerate(cur):
            q = cur[(i + 1) % len(cur)]
            fp, fq = a * p[0] + b * p[1] + c, a * q[0] + b * q[1] + c
            if fp >= 0:
                out.append(p)
            if (fp >= 0) != (fq >= 0):
                f = fp / (fp - fq)
                out.append((p[0] + f * (q[0] - p[0]), p[1] + f * (q[1] - p[1])))
        if len(out) == 0:
            break
    return out


def _overlap(poly: Sequence[Point], region: Region) -> float:
    inter = clip(poly, region)
    return geom.polygon_area(inter) if len(inter) >= geom.MIN_POLYGON_SIDES else 0.0


def strip(deg: float, half_w: float) -> Region:
    """The strip half_w either side of the axis at deg, on its forward side."""
    s, c = math.sin(math.radians(deg)), math.cos(math.radians(deg))
    return [(s, -c, half_w), (-s, c, half_w), (c, s, 0.0)]


def _line_cut(fr: Frame, rho: float, region: Region) -> Optional[Interval]:
    """The s interval of the line rho inside the region, or None."""
    lo, hi = -math.inf, math.inf
    p0 = fr.at(0.0, rho)
    for a, b, c in region:
        f0 = a * p0[0] + b * p0[1] + c
        f1 = a * fr.t[0] + b * fr.t[1]
        if abs(f1) < LENGTH_EPS:
            if f0 < 0:
                return None
            continue
        root = -f0 / f1
        if f1 > 0:
            lo = max(lo, root)
        else:
            hi = min(hi, root)
    return (lo, hi) if lo < hi else None


def _allowed(fr: Frame, rho0: float, rho1: float, lo: float, hi: float, regions: Sequence[Region]) -> list[Interval]:
    """lo..hi on the facet less every region's cut over the band rho0..rho1 (cut square to the chord, so a member
    stops short of a slanted region edge rather than entering it)."""
    keep = [(lo, hi)]
    for region in regions:
        cuts = [c for c in (_line_cut(fr, rho0, region), _line_cut(fr, rho1, region)) if c is not None]
        if len(cuts) == 0:
            continue
        c0, c1 = min(c[0] for c in cuts), max(c[1] for c in cuts)
        nxt: list[Interval] = []
        for a, b in keep:
            if c0 > a:
                nxt.append((a, min(b, c0)))
            if c1 < b:
                nxt.append((max(a, c1), b))
        keep = [(a, b) for a, b in nxt if b - a > LENGTH_EPS]
    return keep


def _cut(poly: list[Point], regions: Sequence[Region]) -> Optional[list[Point]]:
    """The convex polygon less the regions, each crossing it along one edge line; None when one covers it."""
    for region in regions:
        area = _overlap(poly, region)
        if area < AREA_EPS:
            continue
        if area > geom.polygon_area(poly) - AREA_EPS:
            return None
        crossing = [h for h in region if min(h[0] * p[0] + h[1] * p[1] + h[2] for p in poly) < -LENGTH_EPS
                    and max(h[0] * p[0] + h[1] * p[1] + h[2] for p in poly) > LENGTH_EPS]
        if len(crossing) != 1:
            raise ValueError("seoul_stadium_drum: a region crosses facet polygon %r along %d lines" % (
                poly, len(crossing)))
        a, b, c = crossing[0]
        poly = clip(poly, [(-a, -b, -c)])
    return poly


# --- the openings --------------------------------------------------------------------------------------------------
def _span(key: str, kind: str, source: str, deg: float, half: float, head: float) -> Span:
    half_deg = math.degrees(math.asin(half / dims.GLAZING_R))
    return {SPAN_KEY: key, SPAN_KIND: kind, SPAN_SOURCE: source, SPAN_DEG: deg, SPAN_HALF: half,
            SPAN_HALF_DEG: half_deg, SPAN_A0: deg - half_deg, SPAN_A1: deg + half_deg, SPAN_HEAD: head}


def opening_spans(ctx: Any) -> list[Span]:
    frame = dims.OPENING_FRAME
    joint_half = dims.GLAZING_R * math.sin(math.radians(dims.JOINT_HALF_DEG))
    out = [_span(key, KIND_EXIT, sid, deg, dims.EXIT_CLEAR / 2 + frame, dims.EXIT_HEAD) for key, deg, sid in dims.EXITS
           if joints.host(deg) is None]
    out += [_span(key, KIND_JOINT, sid, deg, joint_half, dims.JOINT_HEAD) for key, deg, sid in dims.GALLERIES]
    key, deg, sid = dims.ARRIVAL
    out.append(_span(key, KIND_ARRIVAL, sid, deg, dims.GRAND_CLEAR / 2 + frame, dims.ARRIVAL_HEAD))
    return sorted(out, key=lambda s: s[SPAN_DEG])


def span_region(span: Span) -> Region:
    """What an opening keeps clear in the glazing line and outside it: SPAN_HALF either side of its axis, square to
    it, or a joint's wedge."""
    if span[SPAN_KIND] == KIND_JOINT:
        return joints.region(span[SPAN_DEG])
    return strip(span[SPAN_DEG], span[SPAN_HALF])


def _outside_region(span: Span) -> Region:
    """What an opening keeps clear outside the glazing line: its span region, or a joint's arc."""
    if span[SPAN_KIND] == KIND_JOINT:
        return joints.outside_region(span[SPAN_DEG])
    return span_region(span)


# --- the arch ------------------------------------------------------------------------------------------------------
class Arch:
    """The band's underside in the unrolled glazing line: u = k * chord + s along facet k's inner chord. Its springs
    are the ARCH_FROM and ARCH_TO joints' edges that face the arrival, clear of those openings through the glazing's
    whole depth. Two circular arcs, each from its spring at dims.ARCH_SPRING_Z up to dims.ARCH_CROWN_Z over the
    arrival, level there."""

    def __init__(self, spans: Sequence[Span]):
        self.chord = Frame(0, R_IN).length
        ends = {s[SPAN_KEY]: s for s in spans}
        self.u0 = self._span_u(ends[ARCH_FROM], SPAN_A1, True)
        self.u1 = self._span_u(ends[ARCH_TO], SPAN_A0, False)
        self.k0, self.k1 = int(self.u0 // self.chord), int(self.u1 // self.chord)
        self.crown_u = self._u(dims.ARRIVAL[1])
        rise = dims.ARCH_CROWN_Z - dims.ARCH_SPRING_Z
        self.radii = tuple((half * half + rise * rise) / (2 * rise)
                           for half in (self.crown_u - self.u0, self.u1 - self.crown_u))
        self.spring_degs = (self._deg(self.u0), self._deg(self.u1))

    def _u(self, deg: float) -> float:
        k = facet_of(deg)
        return k * self.chord + Frame(k, R_IN).ray_s(0.0, deg)

    def _deg(self, u: float) -> float:
        k = int(u // self.chord)
        x, y = Frame(k, R_IN).at(u - k * self.chord, 0.0)
        return math.degrees(math.atan2(y, x)) % FULL_TURN

    def _span_u(self, span: Span, edge: str, upper: bool) -> float:
        """The u of the span's edge (SPAN_A0 or SPAN_A1), the far side of its region over the glazing's depth: its
        upper (CCW) side or its lower."""
        k = facet_of(span[edge])
        fr = Frame(k, R_IN)
        cuts = [c for c in (_line_cut(fr, rho, span_region(span)) for rho in (0.0, T_EFF)) if c is not None]
        s = max(c[1] for c in cuts) if upper else min(c[0] for c in cuts)
        return k * self.chord + s

    def z(self, u: float) -> float:
        d = u - self.crown_u
        r = self.radii[0] if d < 0 else self.radii[1]
        return dims.ARCH_CROWN_Z - (r - math.sqrt(max(0.0, r * r - d * d)))

    def underside(self, deg: float) -> Optional[float]:
        """The band's underside where the ray at deg crosses the glazing's inner face, or None off the arch."""
        u = self._u(deg)
        return self.z(u) if self.u0 <= u <= self.u1 else None

    def line(self, k: int) -> Optional[tuple[float, float, float, float]]:
        """Facet k's band: (sa, sb, z at sa, z at sb), or None outside the arch."""
        if k < self.k0 or k > self.k1:
            return None
        sa = self.u0 - k * self.chord if k == self.k0 else 0.0
        sb = self.u1 - k * self.chord if k == self.k1 else self.chord
        return sa, sb, self.z(k * self.chord + sa), self.z(k * self.chord + sb)

    def at(self, p: Point) -> Optional[float]:
        """The underside over the archive point p (any radius): facet k's piece of the line at p's place along its
        chord, or None off the arch."""
        k = facet_of(math.degrees(math.atan2(p[1], p[0])))
        ln = self.line(k)
        if ln is None:
            return None
        sa, sb, za, zb = ln
        fr = Frame(k, R_IN)
        s = (p[0] - fr.o[0]) * fr.t[0] + (p[1] - fr.o[1]) * fr.t[1]
        if s < sa - LENGTH_EPS or s > sb + LENGTH_EPS:
            return None
        return za + (zb - za) * (s - sa) / (sb - sa)


def arch(ctx: Any) -> Arch:
    """The arch over the arrival, springing from the arrival-facing edges of the ARCH_FROM and ARCH_TO joints."""
    return Arch(opening_spans(ctx))


def arch_underside(ctx: Any, deg: float) -> Optional[float]:
    """The arch beam's underside (archive metres) at archive angle deg on the glazing's inner face, or None outside
    the arch's span: the entrances' frames and transoms in a span the arch crosses stop under it."""
    return arch(ctx).underside(deg)


# --- the plan of the drum ------------------------------------------------------------------------------------------
def pier_shoe_top(ctx: Any) -> float:
    """An outer pier's bronze shoe's top over its foot (metres): a roof node plate over the foot band's lip."""
    return PLINTH_H + FOOT_LIP_H + rdims.NODE_T / ctx.studs(1.0)


class Plan:
    """What the builders share: the spans, the regions they keep clear, the bays' ids, the arch, the end screens and
    where the wall's outer piers stand (seoul_stadium_wall_grid)."""

    def __init__(self, ctx: Any):
        import seoul_stadium_wall_grid as grid  # it imports this module, so it loads where it is read

        per_m = ctx.studs(1.0)
        self.spans = opening_spans(ctx)
        self.omitted = {o[stadium.OMITTED_ID] for o in stadium.omitted(ctx)}
        self.arcs: dict[int, str] = {}
        for obj in ctx.role(ROLE_FASCIA):
            self.arcs[facet_of(obj[GEOM][START])] = obj[ID]
        self.glazing_keep = [span_region(s) for s in self.spans]
        self.outside_keep = [_outside_region(s) for s in self.spans]
        self.arch = Arch(self.spans)
        self.screens = joints.screens(ctx)
        self.ring_under = wdims.ring_beam_z(ctx)[0] / per_m
        self.arch_h = wdims.ARCH_BEAM_H / per_m
        self.shoe_top = pier_shoe_top(ctx)
        built = [p for p in grid.table(ctx) if p.kind in grid.BUILT_KINDS and p.kind != grid.KIND_ARRIVAL]
        grade = [p for p in built if p.kind in grid.GRADE_KINDS]
        half_w = wdims.PIER_W / 2 / per_m
        shoe_w = half_w + wdims.PIER_SHOE_MARGIN / per_m
        self.pier_keep = [strip(p.bearing, shoe_w) for p in built]     # the end screens stop at the shoes' width
        self.grade_keep = [strip(p.bearing, half_w) for p in grade]
        self.shoe_keep = [strip(p.bearing, shoe_w) for p in grade]
        grade_lines = {_bay_line(p.bearing) for p in grade}
        self.reveal = redges.JOINT_REVEAL / per_m
        self.core_inset = redges.CORE_INSET / per_m
        self.stations = [j for j in range(dims.RING_FACETS) if j not in grade_lines]
        self.station_keep = [strip(theta(j), self.reveal / 2) for j in self.stations]

    def arch_top(self, p: Point) -> Optional[float]:
        """The arch beam's top over the archive point p (metres; the ring beam's underside where it merges into it),
        or None off the arch."""
        under = self.arch.at(p)
        return None if under is None else min(under + self.arch_h, self.ring_under)

    def bay_id(self, k: int) -> str:
        sid = self.arcs.get(k)
        if sid is not None and sid not in self.omitted:
            return sid
        return HOUSE_ID % (H_BASE, k + 1)


class Style(NamedTuple):
    finish: str
    flags: str
    meta: int
    model: int


class Record:
    """What one emission built: its models, parts per model, Meta rows per source id, and the parts checks need."""

    def __init__(self, w: Any):
        self.w = w
        self.models: dict[str, int] = {}
        self.names: dict[int, str] = {}
        self.counts: dict[str, int] = {}
        self.metas: dict[str, set[tuple[str, str]]] = {}
        self.parts: list[int] = []
        self.full: set[int] = set()
        self.roof_facets = 0
        self.lights = 0
        self.dropped = 0
        for prefix in (MODEL_DRUM, MODEL_CONCOURSE):
            for n in range(1, SECTORS + 1):
                index = w.model(prefix % n, stream=rows.STREAM_ATOMIC)
                self.models[prefix % n] = index
                self.names[index] = prefix % n
                self.counts[prefix % n] = 0

    def model(self, prefix: str, deg: float) -> int:
        return self.models[prefix % (_sector_of(deg) + 1)]

    def style(self, finish: str, flags: str, sid: str, component: str, model: int) -> Style:
        name = self.names[model]
        self.metas.setdefault(sid, set()).add((component, name))
        return Style(finish, flags, self.w.meta(sid, GROUP, component, name), model)

    def add(self, model: int, indices: Sequence[int]) -> None:
        self.parts.extend(indices)
        self.counts[self.names[model]] += len(indices)


# --- rows ----------------------------------------------------------------------------------------------------------
def _kw(st: Style) -> dict[str, Any]:
    return {"finish": st.finish, "meta": st.meta, "flags": st.flags, "model": st.model}


def _plane_yaw(ctx: Any, fr: Frame) -> float:
    """The plan yaw that turns a part's local X to the facet's inward normal and its local Z (before roll) along t."""
    return ctx.yaw(math.degrees(math.atan2(fr.t[1], fr.t[0])) + QUARTER_TURN)


def plane_box(ctx: Any, fr: Frame, c: Point, u: Point, length: float, height: float, rho0: float,
              rho1: float) -> BoxArgs:
    """The writer's box arguments for a box in facet fr's elevation (s, z): centred on c, `length` along the unit
    direction u, `height` square to it, across rho0..rho1."""
    x, y = fr.at(c[0], (rho0 + rho1) / 2)
    px, py = ctx.xy(x, y)
    roll = math.degrees(math.atan2(-u[1], u[0]))  # local Y: u turned a quarter CCW, (-u_z, u_s), as (sin r, cos r)
    return (px, py, ctx.z(c[1]), ctx.studs(rho1 - rho0), ctx.studs(length), ctx.studs(height), _plane_yaw(ctx, fr),
            0.0, roll)


def _plane_rect(ctx: Any, rec: Record, fr: Frame, c: Point, u: Point, length: float, height: float, rho0: float,
                rho1: float, st: Style) -> int:
    """A box in facet fr's elevation (plane_box), written."""
    i = rec.w.box(*plane_box(ctx, fr, c, u, length, height, rho0, rho1), **_kw(st))
    rec.add(st.model, [i])
    return i


def _plane_tri(ctx: Any, rec: Record, fr: Frame, c: Point, p: Point, q: Point, rho0: float, rho1: float,
               st: Style) -> int:
    """A wedge in facet fr's elevation: the right triangle with its right angle at c and legs to p and q."""
    e1, e2 = (p[0] - c[0], p[1] - c[1]), (q[0] - c[0], q[1] - c[1])
    y_leg, z_leg = (e1, e2) if cross(e1, e2) > 0 else (e2, e1)  # the Z leg is the Y leg turned a quarter CCW
    ly, lz = math.hypot(*y_leg), math.hypot(*z_leg)
    roll = math.degrees(math.atan2(y_leg[0], y_leg[1]))
    s, z = c[0] + (y_leg[0] + z_leg[0]) / 2, c[1] + (y_leg[1] + z_leg[1]) / 2
    x, y = fr.at(s, (rho0 + rho1) / 2)
    px, py = ctx.xy(x, y)
    i = rec.w.wedge(px, py, ctx.z(z), ctx.studs(rho1 - rho0), ctx.studs(lz), ctx.studs(ly), _plane_yaw(ctx, fr),
                    0.0, roll, **_kw(st))
    rec.add(st.model, [i])
    return i


def _pieces(ctx: Any, rec: Record, fr: Frame, pieces: Sequence[geom.Piece], rho0: float, rho1: float,
            st: Style) -> None:
    """seoul_stadium_geom pieces in facet fr's elevation (x = s, y = z)."""
    for p in pieces:
        if p["kind"] == geom.KIND_BOX:
            w_, h_ = p["x1"] - p["x0"], p["y1"] - p["y0"]
            if min(w_, h_) < MIN_PIECE:
                rec.dropped += 1
                continue
            centre = ((p["x0"] + p["x1"]) / 2, (p["y0"] + p["y1"]) / 2)
            _plane_rect(ctx, rec, fr, centre, (1.0, 0.0), w_, h_, rho0, rho1, st)
            continue
        c, a, b = p["points"]
        if min(math.dist(c, a), math.dist(c, b)) < MIN_PIECE:
            rec.dropped += 1
            continue
        _plane_tri(ctx, rec, fr, c, a, b, rho0, rho1, st)


def _layer(ctx: Any, rec: Record, fr: Frame, s0: float, s1: float, z0: float, z1: float, holes: list[list[Point]],
           rho: Interval, st: Style) -> None:
    """The elevation rectangle s0..s1 by z0..z1 less the holes."""
    if z1 - z0 < MIN_PIECE or s1 - s0 < MIN_PIECE:
        return
    if len(holes) == 0:
        _plane_rect(ctx, rec, fr, ((s0 + s1) / 2, (z0 + z1) / 2), (1.0, 0.0), s1 - s0, z1 - z0, rho[0], rho[1], st)
        return
    outer = [(s0, z0), (s1, z0), (s1, z1), (s0, z1)]
    traps = geom.strip_fill(outer, None, holes)
    _pieces(ctx, rec, fr, [p for t in traps for p in geom.trapezoid_pieces(t)], rho[0], rho[1], st)


def _parallelogram(ctx: Any, rec: Record, fr: Frame, line: tuple[float, float, float, float], o0: float, o1: float,
                   rho: Interval, st: Style) -> None:
    """The band layer o0..o1 above the line (sa, sb, za, zb), vertical at its ends: a box along the slope and a
    right triangle at each end."""
    sa, sb, za, zb = line
    h = o1 - o0
    alpha = math.atan2(zb - za, sb - sa)
    u = (math.cos(alpha), math.sin(alpha))
    across = h * math.cos(alpha)
    length = (sb - sa) / math.cos(alpha) - h * abs(math.sin(alpha))
    a, b, c, d = (sa, za + o0), (sa, za + o1), (sb, zb + o0), (sb, zb + o1)
    centre = ((sa + sb) / 2, (za + zb) / 2 + (o0 + o1) / 2)
    if h * abs(math.sin(alpha)) < MIN_PIECE:
        rec.dropped += 2  # the end triangles: slivers under MIN_PIECE across
        _plane_rect(ctx, rec, fr, centre, u, length, across, rho[0], rho[1], st)
        return
    if length < MIN_PIECE:
        traps = geom.strip_fill([a, c, d, b])
        _pieces(ctx, rec, fr, [p for t in traps for p in geom.trapezoid_pieces(t)], rho[0], rho[1], st)
        return
    perp = (-u[1], u[0])
    if alpha >= 0:
        f, g = _add(b, perp, -across), _add(c, perp, across)
        _plane_tri(ctx, rec, fr, f, a, b, rho[0], rho[1], st)
        _plane_tri(ctx, rec, fr, g, c, d, rho[0], rho[1], st)
    else:
        f, g = _add(a, perp, across), _add(d, perp, -across)
        _plane_tri(ctx, rec, fr, f, a, b, rho[0], rho[1], st)
        _plane_tri(ctx, rec, fr, g, c, d, rho[0], rho[1], st)
    _plane_rect(ctx, rec, fr, centre, u, length, across, rho[0], rho[1], st)


def _radial_box(ctx: Any, rec: Record, deg: float, r0: float, r1: float, width: float, z0: float, z1: float,
                st: Style) -> int:
    """A box along the ray at deg, r0..r1 out, `width` across, z0..z1."""
    px, py = ctx.xy(*polar((r0 + r1) / 2, deg))
    i = rec.w.box(px, py, ctx.z((z0 + z1) / 2), ctx.studs(r1 - r0), ctx.studs(width), ctx.studs(z1 - z0),
                  ctx.yaw(deg), 0.0, 0.0, **_kw(st))
    rec.add(st.model, [i])
    return i


def _ring_facet(ctx: Any, rec: Record, k: int, r0: float, r1: float, z0: float, z1: float, st: Style) -> list[int]:
    """Facet k of the exact n-gon ring band r0..r1 (vertex radii), z0..z1."""
    cx, cy = ctx.xy(0.0, 0.0)
    segs = parts.ring(rec.w, cx, cy, ctx.studs(r0), ctx.studs(r1), dims.RING_FACETS, ctx.yaw(dims.RING_PHASE),
                      ctx.z(z0), ctx.z(z1), a0_deg=ctx.yaw(theta(k)), a1_deg=ctx.yaw(theta(k + 1)), **_kw(st))
    if len(segs) != 1:
        raise ValueError("seoul_stadium_drum: facet %d's ring sweep selected %d segments" % (k, len(segs)))
    rec.add(st.model, segs[0])
    return segs[0]


def _chord_strip(ctx: Any, rec: Record, k: int, apothem: float, depth: float, z0: float, z1: float,
                 regions: Sequence[Region], st: Style) -> list[int]:
    """A straight strip on facet k from the chord at `apothem` out `depth`, z0..z1, less the regions."""
    fr = _apothem_frame(k, apothem)
    out: list[int] = []
    for lo, hi in _allowed(fr, 0.0, depth, 0.0, fr.length, regions):
        if hi - lo >= MIN_PIECE:
            out.append(_plane_rect(ctx, rec, fr, ((lo + hi) / 2, (z0 + z1) / 2), (1.0, 0.0), hi - lo, z1 - z0,
                                   0.0, depth, st))
    return out


# the elevation and radial emitters and the region helpers seoul_stadium_wall and its base build with (module
# docstring)
plane_rect, plane_pieces, parallelogram, radial_box = _plane_rect, _pieces, _parallelogram, _radial_box
layer, allowed, overlap, outside_region = _layer, _allowed, _overlap, _outside_region


# --- the end screens -----------------------------------------------------------------------------------------------
GLASS_RHO = ((T_EFF - GLASS_T) / 2, (T_EFF + GLASS_T) / 2)
FULL_RHO = (0.0, T_EFF)


def _screen_floor(plan: Plan, k: int, s: Interval, z0: float) -> list[tuple[float, float, float, float]]:
    """A screen's floor over facet k's stretch s (Frame(k, R_IN) places): the screen's own floor z0, or the arch beam's
    top where it rises above it (the screen stands on the beam there, as the louvres do), as pieces (sa, sb, za, zb),
    each straight."""
    line = plan.arch.line(k % dims.RING_FACETS)
    if line is None:
        return [(s[0], s[1], z0, z0)]
    sa, sb, za, zb = line

    def floor(x: float) -> float:
        if x < sa - LENGTH_EPS or x > sb + LENGTH_EPS:
            return z0
        return max(z0, min(za + (zb - za) * (x - sa) / (sb - sa) + plan.arch_h, plan.ring_under))

    cuts = [sa, sb]
    if abs(zb - za) > LENGTH_EPS:
        cuts.append(sa + (sb - sa) * (z0 - plan.arch_h - za) / (zb - za))
    places = sorted({s[0], s[1]} | {x for x in cuts if s[0] < x < s[1]})
    out: list[tuple[float, float, float, float]] = []
    for a, b in zip(places, places[1:]):
        if floor((a + b) / 2) > z0:
            out.append((a, b, floor(a), floor(b)))
        elif len(out) > 0 and out[-1][2] == z0 and out[-1][3] == z0:
            out[-1] = (out[-1][0], b, z0, z0)      # level pieces side by side are one
        else:
            out.append((a, b, z0, z0))
    return out


def _screen_bay(ctx: Any, rec: Record, fr: Frame, piece: tuple[float, float, float, float], z1: float,
                layer: int, st: Style) -> None:
    """A screen bay's sill (layer 0, SILL_H deep on the floor) or glass (layer 1, from the sill up to z1) over one
    floor piece (sa, sb, za, zb)."""
    sa, sb, za, zb = piece
    if abs(za - zb) < LENGTH_EPS:
        z = (za, za + SILL_H) if layer == 0 else (za + SILL_H, z1)
        _layer(ctx, rec, fr, sa, sb, z[0], z[1], [], FULL_RHO if layer == 0 else GLASS_RHO, st)
        return
    if layer == 0:
        _parallelogram(ctx, rec, fr, piece, 0.0, SILL_H, FULL_RHO, st)
        return
    pane = [(sa, za + SILL_H), (sb, zb + SILL_H), (sb, z1), (sa, z1)]
    _pieces(ctx, rec, fr, [p for t in geom.strip_fill(pane) for p in geom.trapezoid_pieces(t)], GLASS_RHO[0],
            GLASS_RHO[1], st)


def _screen(ctx: Any, rec: Record, plan: Plan, screen: joints.Screen) -> None:
    """An end screen: per bay a sill, glass and a head between its mullions, and a mullion on each bay line, all cut
    round the outer piers, up to the ring beam's underside; where the arch beam's top rises above the screen's floor
    the sill, the glass and the mullions stand on it."""
    sid = HOUSE_ID % (H_SCREEN, screen.number)
    top = plan.ring_under
    glass_top = top - HEAD_H
    looks = ((STAINLESS, PLAIN), (GLASS, GLASS_FLAGS))
    for k in range(screen.k0, screen.k1 + 1):
        fr = Frame(k % dims.RING_FACETS, R_IN)
        model = rec.model(MODEL_DRUM, theta(k) + FACET_DEG / 2)
        spans = _allowed(fr, 0.0, T_EFF, MULLION_SETBACK, fr.length - MULLION_SETBACK, plan.pier_keep)
        floors = [_screen_floor(plan, k, span, screen.z0) for span in spans]
        for piece in (p for f in floors for p in f):
            if max(piece[2], piece[3]) + SILL_H > glass_top - MIN_PIECE:
                raise ValueError("seoul_stadium_drum: end screen %d's bay %d: the arch beam's top (%.3f m) leaves no "
                                 "glass under its head" % (screen.number, k, max(piece[2], piece[3])))
        for layer, (finish, flags) in enumerate(looks):
            st = rec.style(finish, flags, sid, C_SCREEN, model)
            for piece in (p for f in floors for p in f):
                _screen_bay(ctx, rec, fr, piece, glass_top, layer, st)
        st = rec.style(STAINLESS, PLAIN, sid, C_SCREEN, model)
        for s0, s1 in spans:
            _layer(ctx, rec, fr, s0, s1, glass_top, top, [], FULL_RHO, st)
    for j in range(screen.k0, screen.k1 + 2):
        r0, r1 = R_IN + MULLION_INSET, R_OUT - MULLION_INSET
        foot = geom.rect(*polar((r0 + r1) / 2, theta(j)), r1 - r0, MULLION_W, theta(j))
        if any(_overlap(foot, region) > AREA_EPS for region in plan.pier_keep):
            continue
        tops = [z for z in (plan.arch_top(p) for p in foot) if z is not None]
        z0 = max([screen.z0] + tops)
        model = rec.model(MODEL_DRUM, theta(min(j, screen.k1)) + FACET_DEG / 2)
        _radial_box(ctx, rec, theta(j), r0, r1, MULLION_W, z0, top, rec.style(STAINLESS, PLAIN, sid, C_SCREEN, model))


# --- the foot band -------------------------------------------------------------------------------------------------
def _foot_facet(ctx: Any, rec: Record, plan: Plan, k: int) -> None:
    r1 = PLINTH_APOTHEM / math.cos(HALF_FACET)
    quad = [polar(dims.FIN_R0, theta(k)), polar(dims.FIN_R0, theta(k + 1)), polar(r1, theta(k + 1)),
            polar(r1, theta(k))]
    keep = plan.outside_keep + plan.shoe_keep
    piece = _cut(quad, keep)
    if piece is None:
        return
    model = rec.model(MODEL_DRUM, theta(k) + FACET_DEG / 2)
    sid = HOUSE_ID % (H_FOOT, k + 1)
    st = rec.style(STONE, LOCKED, sid, C_PLINTH, model)
    rec.add(model, parts.prism(rec.w, [ctx.xy(*p) for p in piece], ctx.z(dims.SLAB_TOP), ctx.z(PLINTH_H),
                               **_kw(st)))
    _chord_strip(ctx, rec, k, dims.FIN_R1, FOOT_GLOW_W, PLINTH_H, PLINTH_H + FOOT_GLOW_H, keep,
                 rec.style(GLOW, GLOW_FLAGS, sid, C_FOOT_GLOW, model))
    _chord_strip(ctx, rec, k, dims.FIN_R1 + FOOT_GLOW_W, FOOT_LIP_W, PLINTH_H, PLINTH_H + FOOT_LIP_H, keep,
                 rec.style(STONE, PLAIN, sid, C_FOOT_LIP, model))


# --- the concourse roof and the columns ----------------------------------------------------------------------------
def _roof_facet(ctx: Any, rec: Record, k: int) -> None:
    model = rec.model(MODEL_CONCOURSE, theta(k) + FACET_DEG / 2)
    sid = HOUSE_ID % (H_ROOF, k + 1)
    cove0, cove1 = COVE_R - COVE_W / 2, COVE_R + COVE_W / 2
    slab_z = dims.CONCOURSE_CLEAR + COVE_DEPTH
    _ring_facet(ctx, rec, k, dims.INNER_FASCIA_R, R_IN, slab_z, dims.CONCOURSE_ROOF_TOP,
                rec.style(CHARCOAL, LOCKED, sid, C_ROOF, model))
    soffit = rec.style(CHARCOAL, LOCKED, sid, C_SOFFIT, model)
    _ring_facet(ctx, rec, k, dims.INNER_FASCIA_R, cove0, dims.CONCOURSE_CLEAR, slab_z, soffit)
    _ring_facet(ctx, rec, k, cove1, R_IN, dims.CONCOURSE_CLEAR, slab_z, soffit)
    glow = _chord_strip(ctx, rec, k, cove0 * math.cos(HALF_FACET), COVE_W * math.cos(HALF_FACET),
                        slab_z - COVE_GLOW_T, slab_z, [], rec.style(GLOW, GLOW_FLAGS, sid, C_COVE, model))
    if k % ROOF_LIGHT_EVERY == 0 and len(glow) > 0:
        rec.w.light(glow[0], LIGHT_KIND, LIGHT_FACE, 0, 0, 0, PLAIN)
        rec.lights += 1
    _chord_strip(ctx, rec, k, dims.INNER_FASCIA_R * math.cos(HALF_FACET), BRASS_W, dims.CONCOURSE_ROOF_TOP,
                 dims.CONCOURSE_ROOF_TOP + BRASS_H, [], rec.style(BRASS, TRIM_FLAGS, sid, C_BRASS, model))
    rec.roof_facets += 1


def _column_box(ctx: Any, rec: Record, obj: dict[str, Any], grow: float, z0: float, z1: float, finish: str,
                st: Style) -> None:
    (cx, cy, _), _, yaw = ctx.box(obj)
    sx, sy = obj[GEOM][SIZE][0], obj[GEOM][SIZE][1]
    i = rec.w.box(cx, cy, ctx.z((z0 + z1) / 2), ctx.studs(sx + 2 * grow), ctx.studs(sy + 2 * grow),
                  ctx.studs(z1 - z0), yaw, 0.0, 0.0, **_kw(st._replace(finish=finish)))
    rec.add(st.model, [i])


def _column(ctx: Any, rec: Record, obj: dict[str, Any]) -> None:
    x, y = obj[GEOM][CENTRE][0], obj[GEOM][CENTRE][1]
    model = rec.model(MODEL_CONCOURSE, math.degrees(math.atan2(y, x)))
    st = rec.style(CONCRETE, LOCKED, obj[ID], C_COLUMN, model)
    ring_top = dims.SLAB_TOP + COLUMN_RING_H
    cap = dims.CONCOURSE_CLEAR - COLUMN_RING_H
    _column_box(ctx, rec, obj, COLUMN_RING_PROUD, dims.SLAB_TOP, ring_top, BRASS, st)
    lift = (cap - ring_top - (COLUMN_LIFTS - 1) * COLUMN_REVEAL_H) / COLUMN_LIFTS
    z = ring_top
    for n in range(COLUMN_LIFTS):
        _column_box(ctx, rec, obj, 0.0, z, z + lift, CONCRETE, st)
        z += lift
        if n < COLUMN_LIFTS - 1:
            _column_box(ctx, rec, obj, -COLUMN_REVEAL_INSET, z, z + COLUMN_REVEAL_H, CONCRETE, st)
            z += COLUMN_REVEAL_H
    _column_box(ctx, rec, obj, COLUMN_RING_PROUD, cap, dims.CONCOURSE_CLEAR, BRASS, st)


# --- the build -----------------------------------------------------------------------------------------------------
def emit(ctx: Any, w: Any) -> tuple[Record, Plan]:
    import seoul_stadium_wall_base as base  # it imports this module, so it loads where it is read

    plan = Plan(ctx)
    rec = Record(w)
    base.build(ctx, rec, plan)
    for k in range(dims.RING_FACETS):
        _foot_facet(ctx, rec, plan, k)
        _roof_facet(ctx, rec, k)
    for screen in plan.screens:
        _screen(ctx, rec, plan, screen)
    for obj in ctx.role(ROLE_COLUMN):
        if obj[ID] not in plan.omitted:
            _column(ctx, rec, obj)
    return rec, plan


def build(ctx: Any, w: Any, openings: Any) -> dict[str, Any]:
    rec, _ = emit(ctx, w)
    return {RECORD_KEY: {RECORD_MODELS: dict(rec.models)}}


def checks(ctx: Any, tables: dict[str, Any]) -> list[Check]:
    import seoul_stadium_drum_checks  # the checks import this module, so they load where they run

    return seoul_stadium_drum_checks.checks(ctx, tables)
