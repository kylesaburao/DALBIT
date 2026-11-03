"""The Seoul 2100 stadium's finned drum and concourse hall (brief 42, s2; answers 14, 15, 18, 55 to 57): their rows on
a seoul_rows writer, from the archive's stadium.* objects (read through ctx) and the shared values in
seoul_stadium_dims.

What it owns
- Drum01..DrumNN (SECTORS equal angular sectors from archive 0 degrees, Atomic, parent 0):
  - the glazing line (stadium.perimeter_fascia.*): one bay per facet of the dims.RING_FACETS-gon, dims.SLAB_TOP to
    dims.CONCOURSE_CLEAR: a sill, glass below and above a transom, a head, and a Stainless mullion on each bay line.
    A bay keeps its archive arc's id; a bay in the archive's gaps takes HOUSE_ID % (H_GLAZING, n), n its facet's
    number from 1. Partial bays stop at each opening's glazing edge (opening_spans); a part bay narrower than
    MIN_PANEL_W is one Stainless filler. The arcs the facade omits (seoul_stadium.omitted) are not built.
  - the fins (answer 57): FINS_PER_BAY radial Stainless blades a bay, dims.FIN_R0 to dims.FIN_R1, FIN_T thick, from
    the foot band to the cornice. Over an exit or the arrival a fin starts at the opening's head plus
    dims.OPENING_FRAME; within a gallery's width (dims.GALLERY_WALL_OUTER either side of its axis) at
    dims.GALLERY_ROOF_TOP, standing on s4's gallery roof.
  - the foot band: a BlackStone plinth under the fins, and in front of them a Glow strip behind a stone lip that
    hides it, washing the fins upward; it stops at the exits, the arrival and the galleries' widths.
  - the cornice: a Stainless ring beam over the fin tops up to dims.DRUM_TOP, with a Glow line on its outer face,
    full round.
  - the arch (answer 55): a lit band in the glazing line (Stainless lips round a recessed Glow line), its underside
    springing at dims.ARCH_SPRING_Z at GalleryC's and GalleryB's inner glazing edges and crowning at
    dims.ARCH_CROWN_Z over the arrival: a circular arc in the unrolled elevation, one straight piece per bay meeting
    its neighbours on the bay lines. Under it, over the concourse roof, the glazing line is glazed up to the band;
    wherever the band dips below the concourse's clear height, the concourse glazing is cut round it.
- Concourse01..ConcourseNN (the same sectors): the concourse roof from dims.INNER_FASCIA_R to the glazing's inner
  face, dims.CONCOURSE_CLEAR to dims.CONCOURSE_ROOF_TOP: a Charcoal slab whose underside is the soffit, with a
  recessed Glow cove ring (a kit LIGHT_KIND light every ROOF_LIGHT_EVERY bays); the inner fascia is the slab's
  inner face, continuous all round and clear of trim between dims.CONCOURSE_CLEAR and dims.CONCOURSE_ROOF_TOP (s3's
  wash mounts), with a brass line on the roof just above it. And the surviving stadium.perimeter_column.* at their
  archive centres and section, raised to dims.CONCOURSE_CLEAR: board-formed Concrete lifts with reveals and a brass
  ring at base and capital.

Faces: every ring here is the dims.RING_FACETS-gon on dims.RING_PHASE. At vertex radius (a face mid-facet sits r *
cos(half a facet) from the centre): the glazing's inner and outer faces (dims.GLAZING_R -/+ dims.GLAZING_T / 2), the
plinth's and cornice's inner faces (dims.FIN_R0, the glazing's outer face), the roof's inner fascia
(dims.INNER_FASCIA_R) and outer edge (the glazing's inner face), the cove's edges. At apothem (the face's distance
mid-facet): the plinth's and cornice's outer faces and the strips outside the fins, so nothing crosses a fin, whose
faces are square to its own ray at dims.FIN_R0 and dims.FIN_R1.

API
- opening_spans(ctx) -> list[dict]: every opening in the glazing line (dims.EXITS, dims.GALLERIES, dims.ARRIVAL),
  sorted by angle (a span's region is SPAN_HALF either side of its axis, square to it), each {SPAN_KEY, SPAN_KIND (KIND_EXIT, KIND_GALLERY or KIND_ARRIVAL), SPAN_SOURCE (its archive or
  house id), SPAN_DEG (its axis, archive degrees), SPAN_HALF (clear / 2 + dims.OPENING_FRAME, metres: the glazing's
  stop measured across the axis, as the archive's portal jambs stand), SPAN_HALF_DEG (asin(SPAN_HALF /
  dims.GLAZING_R)), SPAN_A0 and SPAN_A1 (the axis -/+ SPAN_HALF_DEG), SPAN_HEAD (the opening's head, metres),
  SPAN_WIDTH (outside the glazing line, the half width kept clear: dims.GALLERY_WALL_OUTER for a gallery, else
  SPAN_HALF)}. Pure: dims only (ctx is the section's contract). The glazing line inside a span, up to
  dims.CONCOURSE_CLEAR, is the entrances module's.
- build(ctx, w, openings) -> dict: emits every row through the writer `w` and returns {RECORD_KEY: {RECORD_MODELS:
  {model name: Models index}}}. `openings` (the facade's peer_openings) cut nothing here: s5's stair wells go down
  from the concourse floor, under the roof.
- checks(ctx, tables) -> list[(bool, str)]: rebuilds the drum on a fresh writer (ctx.rows()) and reads it through
  the writer (part, corners), so it does not depend on the section tables' row format. Checks every surviving
  fascia and column id in one Meta row and the omitted ones absent, no surviving arc cut by an opening, nothing
  inside an opening's span below its head nor, but the arch band, in the glazing line there below
  dims.CONCOURSE_CLEAR (it lists the spans the band crosses: their transoms stop under it), nothing inside
  a gallery's width below dims.GALLERY_ROOF_TOP outside the glazing line, the inner fascia face clear and whole,
  every part clear of the rig's megacolumns by MEGACOLUMN_MARGIN, every fin built, the arch's crown on the arrival,
  parts per model at most seoul_plan.CHUNK, no coplanar overlap (seoul_stadium_checks.coplanar) and the totals.

Units: sizes are archive metres (named below with their reason or archive id, or from dims) and archive degrees (CCW
from archive +x); plan studs and plan yaws come only through ctx.xy, ctx.z, ctx.studs and ctx.yaw.
"""
from __future__ import annotations

import math
from typing import Any, NamedTuple, Optional, Sequence

import seoul_rows as rows
import seoul_stadium as stadium
import seoul_stadium_checks as sc
import seoul_stadium_dims as dims
import seoul_stadium_geom as geom
import seoul_stadium_parts as parts

Point = geom.Point
HalfPlane = tuple[float, float, float]  # (a, b, c): the side a x + b y + c >= 0
Region = list[HalfPlane]               # a convex region, the intersection of its half-planes
Interval = tuple[float, float]
Span = dict[str, Any]
Check = tuple[bool, str]

# --- archive roles and ids -----------------------------------------------------------------------------------------
GROUP = "stadium"
ROLE_FASCIA = "perimeter_fascia"
ROLE_COLUMN = "perimeter_column"
ROLE_MEGACOLUMN = "portal_column"  # rigging.portal_column.*: s3's six rig megacolumns
GEOM, CENTRE, SIZE, ROTATION, START = "geometry", "center", "size", "rotation_z_deg", "start_deg"
ID = "id"
HOUSE_ID = "house.stadium.%s.%03d"
H_GLAZING, H_FIN, H_FOOT, H_CORNICE = "glazing", "fin", "foot_band", "cornice"
H_ROOF, H_ARCH, H_ARCH_GLAZING = "concourse_roof", "arch", "arch_glazing"

# Meta's ComponentType
C_FASCIA, C_COLUMN, C_FIN = ROLE_FASCIA, ROLE_COLUMN, "fin"
C_PLINTH, C_FOOT_GLOW, C_FOOT_LIP = "plinth", "foot_glow", "foot_lip"
C_CORNICE, C_CORNICE_GLOW = "cornice", "cornice_glow"
C_ROOF, C_SOFFIT, C_COVE, C_BRASS = "roof_slab", "soffit", "cove", "brass_line"
C_ARCH_BAND, C_ARCH_GLOW, C_ARCH_GLAZING = "arch_band", "arch_glow", "arch_glazing"

# --- models and the record -----------------------------------------------------------------------------------------
MODEL_DRUM = "Drum%02d"
MODEL_CONCOURSE = "Concourse%02d"
SECTORS = 6  # 60-degree sectors: about 450 drum and 250 concourse parts each, under the core's chunk
RECORD_KEY = "DrumRecord"
RECORD_MODELS = "models"

# --- opening_spans' record -----------------------------------------------------------------------------------------
SPAN_KEY, SPAN_KIND, SPAN_SOURCE, SPAN_DEG = "key", "kind", "sourceId", "deg"
SPAN_HALF, SPAN_HALF_DEG, SPAN_A0, SPAN_A1 = "half", "halfDeg", "a0", "a1"
SPAN_HEAD, SPAN_WIDTH = "head", "width"
KIND_EXIT, KIND_GALLERY, KIND_ARRIVAL = "exit", "gallery", "arrival"
ARCH_FROM = dims.GALLERIES[2][0]  # GalleryC (210 degrees): the arch springs at its glazing edge toward 270
ARCH_TO = dims.GALLERIES[1][0]    # GalleryB (330 degrees): and lands at its edge toward 270

# --- finishes and flags (answers 20 and 57: frozen Palette swatches) -----------------------------------------------
GLASS = rows.FINISH_PALETTE + "Glass"
STAINLESS = rows.FINISH_PALETTE + "Stainless"  # fins, mullions and glazing members, the cornice, the arch's lips
STONE = rows.FINISH_PALETTE + "BlackStone"     # the foot band's plinth and lip
GLOW = rows.FINISH_PALETTE + "Glow"
CHARCOAL = rows.FINISH_PALETTE + "Charcoal"    # the concourse roof slab and its soffit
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
TRANSOM_Z = dims.EXIT_HEAD  # the transom's underside lines up with the exits' door heads
TRANSOM_H = 0.15      # half a stud
GLASS_T = 0.06        # the glass, centred in the glazing's depth
MIN_PANEL_W = 0.3     # a part bay narrower than this (1 stud) is one Stainless filler, not a pane
MIN_PIECE = 0.002     # a piece thinner than this (under a hundredth of a stud) is rounding, not a part
UPPER_SILL_H = 0.2    # the under-arch glazing's sill on the concourse roof

# --- the fins, the foot band and the cornice -----------------------------------------------------------------------
FINS_PER_BAY = 4      # answer 15's ring of slender fins: one on each bay line and three between, about 1 m apart
FIN_STEP = FACET_DEG / FINS_PER_BAY
FIN_T = 0.12          # a slender blade (0.4 stud)
PLINTH_H = 0.6        # the foot band's plinth (2 studs)
FOOT_GLOW_W = 0.12    # the Glow strip in front of the fins' feet
FOOT_GLOW_H = 0.05    # a thin strip, under the lip's top so the lip hides it from the street
FOOT_LIP_W = 0.15     # the lip in front of the strip
FOOT_LIP_H = 0.15     # half a stud: three times the strip's height
PLINTH_APOTHEM = dims.FIN_R1 + FOOT_GLOW_W + FOOT_LIP_W  # the plinth's outer face
CORNICE_H = 0.9       # the ring beam over the fin tops (3 studs)
CORNICE_GLOW_T = 0.05  # the Glow line proud of the beam's outer face
CORNICE_GLOW_H = 0.15  # half a stud, centred on the beam
FIN_TOP = dims.DRUM_TOP - CORNICE_H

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

# --- the arch ------------------------------------------------------------------------------------------------------
ARCH_LIP_H = 0.35     # the Stainless lips above and below the Glow line
ARCH_GLOW_H = 0.2     # the Glow line
ARCH_GLOW_RECESS = 0.05  # the Glow line's face this far behind the lips'
ARCH_BAND_H = 2 * ARCH_LIP_H + ARCH_GLOW_H
ARCH_LAYERS = ((0.0, ARCH_LIP_H, STAINLESS, C_ARCH_BAND, False),
               (ARCH_LIP_H, ARCH_LIP_H + ARCH_GLOW_H, GLOW, C_ARCH_GLOW, True),
               (ARCH_LIP_H + ARCH_GLOW_H, ARCH_BAND_H, STAINLESS, C_ARCH_BAND, False))

# --- checks --------------------------------------------------------------------------------------------------------
MEGACOLUMN_MARGIN = 1.0  # every drum part at least this clear of a megacolumn's faces (a walkway's width)
DRUM_BUDGET = 5000       # the brief: drum and concourse under about 5,000 of answer 39 item 6's 6,500
LENGTH_EPS = 1e-6        # metres: closer than this is touching
AREA_EPS = 1e-6          # square metres: a smaller overlap is a shared edge
PREFILTER_DEG = 2 * FACET_DEG  # a part whose centroid is further than this outside a span cannot reach it
MAX_LISTED = 5
QUARTER_TURN = 90.0
FULL_TURN = 360.0


# --- plane geometry (archive metres) -------------------------------------------------------------------------------
def _polar(r: float, deg: float) -> Point:
    a = math.radians(deg)
    return (r * math.cos(a), r * math.sin(a))


def _add(a: Point, b: Point, k: float = 1.0) -> Point:
    return (a[0] + k * b[0], a[1] + k * b[1])


def _cross(a: Point, b: Point) -> float:
    return a[0] * b[1] - a[1] * b[0]


def _theta(k: int) -> float:
    """Facet k's first bay line (archive degrees)."""
    return dims.RING_PHASE + k * FACET_DEG


def _facet_of(deg: float) -> int:
    return int(((deg - dims.RING_PHASE) % FULL_TURN) // FACET_DEG)


def _sector_of(deg: float) -> int:
    return int(((deg - dims.RING_PHASE) % FULL_TURN) // (FULL_TURN / SECTORS))


class Frame:
    """Facet k's chord on the n-gon of vertex radius r: origin at its first vertex, t along the chord (CCW), n square
    to it, outward. A point (s, rho) is origin + s t + rho n."""

    def __init__(self, k: int, r: float):
        p0, p1 = _polar(r, _theta(k)), _polar(r, _theta(k + 1))
        self.k = k
        self.o = p0
        self.length = math.dist(p0, p1)
        self.t = ((p1[0] - p0[0]) / self.length, (p1[1] - p0[1]) / self.length)
        self.n = (self.t[1], -self.t[0])

    def at(self, s: float, rho: float) -> Point:
        return _add(_add(self.o, self.t, s), self.n, rho)

    def ray_s(self, rho: float, deg: float) -> float:
        """Where the ray from the centre at deg crosses the line rho."""
        d = _polar(1.0, deg)
        return -_cross(d, self.at(0.0, rho)) / _cross(d, self.t)


def _apothem_frame(k: int, apothem: float) -> Frame:
    return Frame(k, apothem / math.cos(HALF_FACET))


def _clip(poly: Sequence[Point], region: Region) -> list[Point]:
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
    inter = _clip(poly, region)
    return geom.polygon_area(inter) if len(inter) >= geom.MIN_POLYGON_SIDES else 0.0


def _strip(deg: float, half_w: float) -> Region:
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
        poly = _clip(poly, [(-a, -b, -c)])
    return poly


# --- the openings --------------------------------------------------------------------------------------------------
def _span(key: str, kind: str, source: str, deg: float, clear: float, head: float) -> Span:
    half = clear / 2 + dims.OPENING_FRAME
    half_deg = math.degrees(math.asin(half / dims.GLAZING_R))
    width = dims.GALLERY_WALL_OUTER if kind == KIND_GALLERY else half
    return {SPAN_KEY: key, SPAN_KIND: kind, SPAN_SOURCE: source, SPAN_DEG: deg, SPAN_HALF: half,
            SPAN_HALF_DEG: half_deg, SPAN_A0: deg - half_deg, SPAN_A1: deg + half_deg, SPAN_HEAD: head,
            SPAN_WIDTH: width}


def opening_spans(ctx: Any) -> list[Span]:
    out = [_span(key, KIND_EXIT, sid, deg, dims.EXIT_CLEAR, dims.EXIT_HEAD) for key, deg, sid in dims.EXITS]
    out += [_span(key, KIND_GALLERY, sid, deg, dims.GRAND_CLEAR, dims.GALLERY_HEAD)
            for key, deg, sid in dims.GALLERIES]
    key, deg, sid = dims.ARRIVAL
    out.append(_span(key, KIND_ARRIVAL, sid, deg, dims.GRAND_CLEAR, dims.ARRIVAL_HEAD))
    return sorted(out, key=lambda s: s[SPAN_DEG])


def _span_region(span: Span) -> Region:
    """What an opening keeps clear in the glazing line: SPAN_HALF either side of its axis, square to it."""
    return _strip(span[SPAN_DEG], span[SPAN_HALF])


def _outside_region(span: Span) -> Region:
    """What an opening keeps clear outside the glazing line: SPAN_WIDTH either side of its axis."""
    return _strip(span[SPAN_DEG], span[SPAN_WIDTH])


def _fin_base(span: Span) -> float:
    if span[SPAN_KIND] == KIND_GALLERY:
        return dims.GALLERY_ROOF_TOP
    return span[SPAN_HEAD] + dims.OPENING_FRAME


# --- the arch ------------------------------------------------------------------------------------------------------
class Arch:
    """The band's underside in the unrolled glazing line: u = k * chord + s along facet k's inner chord."""

    def __init__(self, spans: Sequence[Span]):
        by_key = {s[SPAN_KEY]: s for s in spans}
        self.chord = Frame(0, R_IN).length
        self.k0, self.u0 = self._spring(by_key[ARCH_FROM], SPAN_A1)
        self.k1, self.u1 = self._spring(by_key[ARCH_TO], SPAN_A0)
        crown = _facet_of(dims.ARRIVAL[1])
        self.crown_u = crown * self.chord + Frame(crown, R_IN).ray_s(0.0, dims.ARRIVAL[1])
        half = (self.u1 - self.u0) / 2
        rise = dims.ARCH_CROWN_Z - dims.ARCH_SPRING_Z
        self.mid = (self.u0 + self.u1) / 2
        self.radius = (half * half + rise * rise) / (2 * rise)

    def _spring(self, span: Span, edge: str) -> tuple[int, float]:
        """(facet, u) of the span's edge on the arch's side, clear of the span through the glazing's whole depth."""
        k = _facet_of(span[edge])
        fr = Frame(k, R_IN)
        cuts = [c for c in (_line_cut(fr, rho, _span_region(span)) for rho in (0.0, T_EFF)) if c is not None]
        s = max(c[1] for c in cuts) if edge == SPAN_A1 else min(c[0] for c in cuts)
        return k, k * self.chord + s

    def z(self, u: float) -> float:
        d = u - self.mid
        return dims.ARCH_CROWN_Z - (self.radius - math.sqrt(self.radius * self.radius - d * d))

    def at(self, deg: float) -> float:
        """The underside where the ray at deg crosses the glazing's inner face."""
        k = _facet_of(deg)
        return self.z(k * self.chord + Frame(k, R_IN).ray_s(0.0, deg))

    def line(self, k: int) -> Optional[tuple[float, float, float, float]]:
        """Facet k's band: (sa, sb, z at sa, z at sb), or None outside the arch."""
        if k < self.k0 or k > self.k1:
            return None
        sa = self.u0 - k * self.chord if k == self.k0 else 0.0
        sb = self.u1 - k * self.chord if k == self.k1 else self.chord
        return sa, sb, self.z(k * self.chord + sa), self.z(k * self.chord + sb)

    def slope(self, k: int) -> float:
        ln = self.line(k)
        return 0.0 if ln is None else abs(ln[3] - ln[2]) / (ln[1] - ln[0])

    def vertex(self, j: int) -> Optional[tuple[float, float]]:
        """The band's (lowest underside, highest top) over the mullion on bay line j, or None off the arch."""
        u = j * self.chord
        if u <= self.u0 or u >= self.u1:
            return None
        reach = max(self.slope(j - 1), self.slope(j)) * MULLION_SETBACK
        return self.z(u) - reach, self.z(u) + ARCH_BAND_H + reach

    def interior(self, j: int) -> bool:
        return self.k0 < j <= self.k1


# --- the plan of the drum ------------------------------------------------------------------------------------------
class Plan:
    """What the builders share: the spans, the regions they keep clear, the bays' ids and the arch."""

    def __init__(self, ctx: Any):
        self.spans = opening_spans(ctx)
        self.omitted = {o[stadium.OMITTED_ID] for o in stadium.omitted()}
        self.arcs: dict[int, str] = {}
        for obj in ctx.role(ROLE_FASCIA):
            self.arcs[_facet_of(obj[GEOM][START])] = obj[ID]
        self.glazing_keep = [_span_region(s) for s in self.spans]
        self.outside_keep = [_outside_region(s) for s in self.spans]
        self.fin_rules = [(_outside_region(s), _fin_base(s)) for s in self.spans]
        self.arch = Arch(self.spans)

    def bay_id(self, k: int) -> str:
        sid = self.arcs.get(k)
        if sid is not None and sid not in self.omitted:
            return sid
        return HOUSE_ID % (H_GLAZING, k + 1)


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
        self.fins: list[int] = []
        self.band: set[int] = set()
        self.glazed: set[int] = set()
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


def _plane_rect(ctx: Any, rec: Record, fr: Frame, c: Point, u: Point, length: float, height: float, rho0: float,
                rho1: float, st: Style) -> int:
    """A box in facet fr's elevation (s, z): centred on c, `length` along the unit direction u, `height` square to
    it, across rho0..rho1."""
    x, y = fr.at(c[0], (rho0 + rho1) / 2)
    px, py = ctx.xy(x, y)
    roll = math.degrees(math.atan2(-u[1], u[0]))  # local Y: u turned a quarter CCW, (-u_z, u_s), as (sin r, cos r)
    i = rec.w.box(px, py, ctx.z(c[1]), ctx.studs(rho1 - rho0), ctx.studs(length), ctx.studs(height),
                  _plane_yaw(ctx, fr), 0.0, roll, **_kw(st))
    rec.add(st.model, [i])
    return i


def _plane_tri(ctx: Any, rec: Record, fr: Frame, c: Point, p: Point, q: Point, rho0: float, rho1: float,
               st: Style) -> int:
    """A wedge in facet fr's elevation: the right triangle with its right angle at c and legs to p and q."""
    e1, e2 = (p[0] - c[0], p[1] - c[1]), (q[0] - c[0], q[1] - c[1])
    y_leg, z_leg = (e1, e2) if _cross(e1, e2) > 0 else (e2, e1)  # the Z leg is the Y leg turned a quarter CCW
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
    px, py = ctx.xy(*_polar((r0 + r1) / 2, deg))
    i = rec.w.box(px, py, ctx.z((z0 + z1) / 2), ctx.studs(r1 - r0), ctx.studs(width), ctx.studs(z1 - z0),
                  ctx.yaw(deg), 0.0, 0.0, **_kw(st))
    rec.add(st.model, [i])
    return i


def _ring_facet(ctx: Any, rec: Record, k: int, r0: float, r1: float, z0: float, z1: float, st: Style) -> list[int]:
    """Facet k of the exact n-gon ring band r0..r1 (vertex radii), z0..z1."""
    cx, cy = ctx.xy(0.0, 0.0)
    segs = parts.ring(rec.w, cx, cy, ctx.studs(r0), ctx.studs(r1), dims.RING_FACETS, ctx.yaw(dims.RING_PHASE),
                      ctx.z(z0), ctx.z(z1), a0_deg=ctx.yaw(_theta(k)), a1_deg=ctx.yaw(_theta(k + 1)), **_kw(st))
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


# --- the glazing line ----------------------------------------------------------------------------------------------
GLASS_RHO = ((T_EFF - GLASS_T) / 2, (T_EFF + GLASS_T) / 2)
FULL_RHO = (0.0, T_EFF)
CONCOURSE_LAYERS = ((dims.SLAB_TOP, SILL_H, STAINLESS, PLAIN, FULL_RHO),
                    (SILL_H, TRANSOM_Z, GLASS, GLASS_FLAGS, GLASS_RHO),
                    (TRANSOM_Z, TRANSOM_Z + TRANSOM_H, STAINLESS, PLAIN, FULL_RHO),
                    (TRANSOM_Z + TRANSOM_H, dims.CONCOURSE_CLEAR - HEAD_H, GLASS, GLASS_FLAGS, GLASS_RHO),
                    (dims.CONCOURSE_CLEAR - HEAD_H, dims.CONCOURSE_CLEAR, STAINLESS, PLAIN, FULL_RHO))
FILLER_LAYERS = ((dims.SLAB_TOP, dims.CONCOURSE_CLEAR, STAINLESS, PLAIN, FULL_RHO),)


def _band_hole(fr: Frame, line: tuple[float, float, float, float], top: float) -> list[Point]:
    """The band's region in facet fr's elevation, from its underside up `top`, run a chord past each end."""
    sa, sb, za, zb = line
    k = (zb - za) / (sb - sa)
    s0, s1 = -fr.length, 2 * fr.length
    z0, z1 = za + k * (s0 - sa), za + k * (s1 - sa)
    return [(s0, z0), (s1, z1), (s1, z1 + top), (s0, z0 + top)]


def _glazing_bay(ctx: Any, rec: Record, plan: Plan, k: int) -> None:
    fr = Frame(k, R_IN)
    lo, hi = MULLION_SETBACK, fr.length - MULLION_SETBACK
    spans = _allowed(fr, 0.0, T_EFF, lo, hi, plan.glazing_keep)
    if spans == [(lo, hi)]:
        rec.full.add(k)
    line = plan.arch.line(k)
    holes = [] if line is None else [_band_hole(fr, line, ARCH_BAND_H)]
    model = rec.model(MODEL_DRUM, _theta(k) + FACET_DEG / 2)
    sid = plan.bay_id(k)
    for s0, s1 in spans:
        rec.glazed.add(k)
        layers = CONCOURSE_LAYERS if s1 - s0 >= MIN_PANEL_W else FILLER_LAYERS
        for z0, z1, finish, flags, rho in layers:
            st = rec.style(finish, flags, sid, C_FASCIA, model)
            _layer(ctx, rec, fr, s0, s1, z0, z1, holes, rho, st)
    if line is not None:
        _arch_bay(ctx, rec, plan, fr, line, model)


def _arch_bay(ctx: Any, rec: Record, plan: Plan, fr: Frame, line: tuple[float, float, float, float],
              model: int) -> None:
    """The band's three layers on facet fr, and the glazing under it over the concourse roof."""
    sid = HOUSE_ID % (H_ARCH, fr.k + 1)
    for o0, o1, finish, component, recessed in ARCH_LAYERS:
        rho = (0.0, T_EFF - ARCH_GLOW_RECESS) if recessed else FULL_RHO
        flags = GLOW_FLAGS if finish == GLOW else LOCKED
        before = len(rec.parts)
        _parallelogram(ctx, rec, fr, line, o0, o1, rho, rec.style(finish, flags, sid, component, model))
        rec.band.update(rec.parts[before:])
    s0, s1 = max(MULLION_SETBACK, line[0]), min(fr.length - MULLION_SETBACK, line[1])
    top = max(line[2], line[3])
    if s1 - s0 < MIN_PANEL_W or top <= dims.CONCOURSE_ROOF_TOP + UPPER_SILL_H:
        return
    holes = [_band_hole(fr, line, dims.DRUM_TOP)]
    gid = HOUSE_ID % (H_ARCH_GLAZING, fr.k + 1)
    sill_top = dims.CONCOURSE_ROOF_TOP + UPPER_SILL_H
    _layer(ctx, rec, fr, s0, s1, dims.CONCOURSE_ROOF_TOP, sill_top, holes, FULL_RHO,
           rec.style(STAINLESS, PLAIN, gid, C_ARCH_GLAZING, model))
    _layer(ctx, rec, fr, s0, s1, sill_top, top, holes, GLASS_RHO,
           rec.style(GLASS, GLASS_FLAGS, gid, C_ARCH_GLAZING, model))


def _mullion_segments(plan: Plan, j: int, concourse: bool) -> tuple[list[Interval], list[Interval]]:
    """The mullion on bay line j: its (concourse, upper) z segments, less the band."""
    low: list[Interval] = [(dims.SLAB_TOP, dims.CONCOURSE_CLEAR)] if concourse else []
    upper: list[Interval] = []
    band = plan.arch.vertex(j)
    if band is None:
        return low, upper
    z_low, z_high = band
    low = [seg for a, b in low for seg in ((a, min(b, z_low)), (max(a, z_high), b)) if seg[1] - seg[0] > MIN_PIECE]
    if plan.arch.interior(j) and z_low - dims.CONCOURSE_ROOF_TOP > UPPER_SILL_H:
        upper = [(dims.CONCOURSE_ROOF_TOP, z_low)]
    return low, upper


def _mullion(ctx: Any, rec: Record, plan: Plan, j: int) -> None:
    deg = _theta(j)
    r0, r1 = R_IN + MULLION_INSET, R_OUT - MULLION_INSET
    footprint = geom.rect(*_polar((r0 + r1) / 2, deg), r1 - r0, MULLION_W, deg)
    clear = all(_overlap(footprint, region) < AREA_EPS for region in plan.glazing_keep)
    k = j % dims.RING_FACETS if j % dims.RING_FACETS in rec.glazed else (j - 1) % dims.RING_FACETS
    low, upper = _mullion_segments(plan, j, clear and k in rec.glazed)
    model = rec.model(MODEL_DRUM, _theta(k) + FACET_DEG / 2)
    for z0, z1 in low:
        _radial_box(ctx, rec, deg, r0, r1, MULLION_W, z0, z1,
                    rec.style(STAINLESS, PLAIN, plan.bay_id(k), C_FASCIA, model))
    for z0, z1 in upper:
        st = rec.style(STAINLESS, PLAIN, HOUSE_ID % (H_ARCH_GLAZING, j + 1), C_ARCH_GLAZING,
                       rec.model(MODEL_DRUM, _theta(j) + FACET_DEG / 2))
        _radial_box(ctx, rec, deg, r0, r1, MULLION_W, z0, z1, st)


# --- the fins, the foot band and the cornice -----------------------------------------------------------------------
def _fins(ctx: Any, rec: Record, plan: Plan) -> None:
    for j in range(dims.RING_FACETS * FINS_PER_BAY):
        deg = dims.RING_PHASE + j * FIN_STEP
        footprint = geom.rect(*_polar((dims.FIN_R0 + dims.FIN_R1) / 2, deg), dims.FIN_R1 - dims.FIN_R0, FIN_T, deg)
        bases = [z for region, z in plan.fin_rules if _overlap(footprint, region) > AREA_EPS]
        z0 = max(bases) if len(bases) > 0 else PLINTH_H
        model = rec.model(MODEL_DRUM, deg)
        st = rec.style(STAINLESS, LOCKED, HOUSE_ID % (H_FIN, j + 1), C_FIN, model)
        rec.fins.append(_radial_box(ctx, rec, deg, dims.FIN_R0, dims.FIN_R1, FIN_T, z0, FIN_TOP, st))


def _foot_facet(ctx: Any, rec: Record, plan: Plan, k: int) -> None:
    r1 = PLINTH_APOTHEM / math.cos(HALF_FACET)
    quad = [_polar(dims.FIN_R0, _theta(k)), _polar(dims.FIN_R0, _theta(k + 1)), _polar(r1, _theta(k + 1)),
            _polar(r1, _theta(k))]
    piece = _cut(quad, plan.outside_keep)
    if piece is None:
        return
    model = rec.model(MODEL_DRUM, _theta(k) + FACET_DEG / 2)
    sid = HOUSE_ID % (H_FOOT, k + 1)
    st = rec.style(STONE, LOCKED, sid, C_PLINTH, model)
    rec.add(model, parts.prism(rec.w, [ctx.xy(*p) for p in piece], ctx.z(dims.SLAB_TOP), ctx.z(PLINTH_H),
                               **_kw(st)))
    _chord_strip(ctx, rec, k, dims.FIN_R1, FOOT_GLOW_W, PLINTH_H, PLINTH_H + FOOT_GLOW_H, plan.outside_keep,
                 rec.style(GLOW, GLOW_FLAGS, sid, C_FOOT_GLOW, model))
    _chord_strip(ctx, rec, k, dims.FIN_R1 + FOOT_GLOW_W, FOOT_LIP_W, PLINTH_H, PLINTH_H + FOOT_LIP_H,
                 plan.outside_keep, rec.style(STONE, PLAIN, sid, C_FOOT_LIP, model))


def _cornice_facet(ctx: Any, rec: Record, k: int) -> None:
    model = rec.model(MODEL_DRUM, _theta(k) + FACET_DEG / 2)
    sid = HOUSE_ID % (H_CORNICE, k + 1)
    _ring_facet(ctx, rec, k, dims.FIN_R0, dims.FIN_R1 / math.cos(HALF_FACET), FIN_TOP, dims.DRUM_TOP,
                rec.style(STAINLESS, LOCKED, sid, C_CORNICE, model))
    mid = (FIN_TOP + dims.DRUM_TOP) / 2
    _chord_strip(ctx, rec, k, dims.FIN_R1, CORNICE_GLOW_T, mid - CORNICE_GLOW_H / 2, mid + CORNICE_GLOW_H / 2, [],
                 rec.style(GLOW, GLOW_FLAGS, sid, C_CORNICE_GLOW, model))


# --- the concourse roof and the columns ----------------------------------------------------------------------------
def _roof_facet(ctx: Any, rec: Record, k: int) -> None:
    model = rec.model(MODEL_CONCOURSE, _theta(k) + FACET_DEG / 2)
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
def _emit(ctx: Any, w: Any) -> tuple[Record, Plan]:
    plan = Plan(ctx)
    rec = Record(w)
    for k in range(dims.RING_FACETS):
        _glazing_bay(ctx, rec, plan, k)
    for j in range(dims.RING_FACETS):
        _mullion(ctx, rec, plan, j)
    _fins(ctx, rec, plan)
    for k in range(dims.RING_FACETS):
        _foot_facet(ctx, rec, plan, k)
        _cornice_facet(ctx, rec, k)
        _roof_facet(ctx, rec, k)
    for obj in ctx.role(ROLE_COLUMN):
        if obj[ID] not in plan.omitted:
            _column(ctx, rec, obj)
    return rec, plan


def build(ctx: Any, w: Any, openings: Any) -> dict[str, Any]:
    rec, _ = _emit(ctx, w)
    return {RECORD_KEY: {RECORD_MODELS: dict(rec.models)}}


# --- checks --------------------------------------------------------------------------------------------------------
class Solid(NamedTuple):
    index: int
    hull: list[Point]  # its plan footprint's convex hull, archive metres
    z0: float
    z1: float


def _hull(points: Sequence[Point]) -> list[Point]:
    pts = sorted(set(points))
    if len(pts) < geom.MIN_POLYGON_SIDES:
        return list(pts)

    def half(seq: Sequence[Point]) -> list[Point]:
        out: list[Point] = []
        for p in seq:
            while len(out) >= 2 and _cross((out[-1][0] - out[-2][0], out[-1][1] - out[-2][1]),
                                           (p[0] - out[-2][0], p[1] - out[-2][1])) <= 0:
                out.pop()
            out.append(p)
        return out

    lower, upper = half(pts), half(pts[::-1])
    return lower[:-1] + upper[:-1]


def _solids(ctx: Any, rec: Record) -> list[Solid]:
    per_m = ctx.studs(1.0)
    ox, oy = ctx.xy(0.0, 0.0)
    out: list[Solid] = []
    for i in rec.parts:
        pts = rec.w.corners(i)
        xy = [((oy - p[1]) / per_m, (p[0] - ox) / per_m) for p in pts]  # ctx.xy inverted
        out.append(Solid(i, _hull(xy), min(p[2] for p in pts) / per_m, max(p[2] for p in pts) / per_m))
    return out


def _facet_proj(p: Point) -> float:
    """p's distance out along its facet's normal (an apothem)."""
    deg = math.degrees(math.atan2(p[1], p[0]))
    n = _polar(1.0, _theta(_facet_of(deg)) + FACET_DEG / 2)
    return p[0] * n[0] + p[1] * n[1]


def _near(solid: Solid, deg: float, half_deg: float) -> bool:
    cx = sum(p[0] for p in solid.hull) / len(solid.hull)
    cy = sum(p[1] for p in solid.hull) / len(solid.hull)
    off = (math.degrees(math.atan2(cy, cx)) - deg + FULL_TURN / 2) % FULL_TURN - FULL_TURN / 2
    return abs(off) <= half_deg + PREFILTER_DEG


def _listed(bad: Sequence[Any]) -> str:
    return "%d%s" % (len(bad), (": " + ", ".join(str(b) for b in bad[:MAX_LISTED])) if len(bad) > 0 else "")


def _check_ids(ctx: Any, rec: Record, plan: Plan) -> list[Check]:
    out: list[Check] = []
    for role in (ROLE_FASCIA, ROLE_COLUMN):
        objs = ctx.role(role)
        wrong = [o[ID] for o in objs if o[ID] not in plan.omitted and len(rec.metas.get(o[ID], ())) != 1]
        present = [o[ID] for o in objs if o[ID] in plan.omitted and o[ID] in rec.metas]
        kept = len([o for o in objs if o[ID] not in plan.omitted])
        out.append((len(wrong) == 0, "every surviving %s id in one Meta row (%d kept; wrong %s)" % (
            role, kept, _listed(wrong))))
        out.append((len(present) == 0, "the omitted %s ids absent (built %s)" % (role, _listed(present))))
    cut = []
    for obj in ctx.role(ROLE_FASCIA):
        if obj[ID] in plan.omitted:
            continue
        a0 = obj[GEOM][START]
        hit = [s[SPAN_KEY] for s in plan.spans if a0 < s[SPAN_A1] and a0 + FACET_DEG > s[SPAN_A0]]
        if len(hit) > 0 or _facet_of(a0) not in rec.full:
            cut.append(obj[ID])
    out.append((len(cut) == 0, "no surviving archive arc cut by an opening, each a full bay (cut %s)" % _listed(cut)))
    return out


def _r_range(poly: Sequence[Point]) -> Interval:
    """The polygon's nearest and furthest distance from the centre (the nearest may lie on an edge)."""
    near = math.inf
    for i, p in enumerate(poly):
        q = poly[(i + 1) % len(poly)]
        d = (q[0] - p[0], q[1] - p[1])
        dd = d[0] * d[0] + d[1] * d[1]
        f = 0.0 if dd == 0 else max(0.0, min(1.0, -(p[0] * d[0] + p[1] * d[1]) / dd))
        near = min(near, math.hypot(p[0] + f * d[0], p[1] + f * d[1]))
    return near, max(math.hypot(*p) for p in poly)


def _check_openings(solids: Sequence[Solid], plan: Plan, rec: Record) -> list[Check]:
    inner = R_IN * math.cos(HALF_FACET)
    head_bad, line_bad = [], []
    crossed: dict[str, float] = {}
    for span in plan.spans:
        region = _span_region(span)
        for s in solids:
            if not _near(s, span[SPAN_DEG], span[SPAN_HALF_DEG]):
                continue
            clipped = _clip(s.hull, region)
            if len(clipped) < geom.MIN_POLYGON_SIDES or geom.polygon_area(clipped) < AREA_EPS:
                continue
            near, far = _r_range(clipped)
            if far <= inner + LENGTH_EPS:
                continue
            if s.z0 < span[SPAN_HEAD] - LENGTH_EPS:
                head_bad.append((span[SPAN_KEY], s.index))
            if near >= R_OUT - LENGTH_EPS or s.z0 >= dims.CONCOURSE_CLEAR - LENGTH_EPS:
                continue
            if s.index in rec.band:
                crossed[span[SPAN_KEY]] = min(plan.arch.at(span[SPAN_A0]), plan.arch.at(span[SPAN_A1]))
            else:
                line_bad.append((span[SPAN_KEY], s.index))
    over = ", ".join("%s from %.2f m" % (key, z) for key, z in sorted(crossed.items())) or "none"
    return [(len(head_bad) == 0, "nothing inside an opening's span below its head (%s)" % _listed(head_bad)),
            (len(line_bad) == 0, "nothing but the arch band in the glazing line inside a span below the concourse's "
             "clear height (%s)" % _listed(line_bad)),
            (True, "the arch band's underside crosses these spans under the concourse's clear height, so their "
             "transoms stop under it: %s" % over)]


def _check_galleries(solids: Sequence[Solid], plan: Plan) -> list[Check]:
    outside = R_OUT * math.cos(HALF_FACET) + LENGTH_EPS
    bad = []
    for span in [s for s in plan.spans if s[SPAN_KIND] == KIND_GALLERY]:
        region = _strip(span[SPAN_DEG], span[SPAN_WIDTH])
        for s in solids:
            if s.z0 >= dims.GALLERY_ROOF_TOP - LENGTH_EPS or not _near(s, span[SPAN_DEG], 2 * span[SPAN_HALF_DEG]):
                continue
            clipped = _clip(s.hull, region)
            if len(clipped) < geom.MIN_POLYGON_SIDES or geom.polygon_area(clipped) < AREA_EPS:
                continue
            if max(_facet_proj(p) for p in clipped) > outside:
                bad.append((span[SPAN_KEY], s.index))
    return [(len(bad) == 0, "nothing inside a gallery's width below its roof outside the glazing line (%s)" %
             _listed(bad))]


def _check_fascia(solids: Sequence[Solid], rec: Record) -> list[Check]:
    face = dims.INNER_FASCIA_R * math.cos(HALF_FACET) - LENGTH_EPS
    lo, hi = dims.CONCOURSE_CLEAR + LENGTH_EPS, dims.CONCOURSE_ROOF_TOP - LENGTH_EPS
    bad = [s.index for s in solids if s.z1 > lo and s.z0 < hi and min(_facet_proj(p) for p in s.hull) < face]
    return [(len(bad) == 0, "the inner fascia's face clear from %.1f to %.1f m (proud: %s)" % (
        dims.CONCOURSE_CLEAR, dims.CONCOURSE_ROOF_TOP, _listed(bad))),
            (rec.roof_facets == dims.RING_FACETS, "the roof and its inner fascia whole: %d of %d bays" % (
                rec.roof_facets, dims.RING_FACETS))]


def _check_megacolumns(ctx: Any, solids: Sequence[Solid], rec: Record) -> list[Check]:
    bad = []
    for obj in ctx.role(ROLE_MEGACOLUMN):
        g = obj[GEOM]
        keep = geom.rect(g[CENTRE][0], g[CENTRE][1], g[SIZE][0] + 2 * MEGACOLUMN_MARGIN,
                         g[SIZE][1] + 2 * MEGACOLUMN_MARGIN, g[ROTATION])
        bad += [(obj[ID], s.index) for s in solids if len(geom.clip_convex(s.hull, keep)) >= geom.MIN_POLYGON_SIDES
                and geom.polygon_area(geom.clip_convex(s.hull, keep)) > AREA_EPS]
    fins = len(rec.fins) == dims.RING_FACETS * FINS_PER_BAY
    return [(len(bad) == 0, "every part (the fins included) %.1f m clear of the rig's megacolumns (%s)" % (
        MEGACOLUMN_MARGIN, _listed(bad))),
            (fins, "every fin built: %d of %d" % (len(rec.fins), dims.RING_FACETS * FINS_PER_BAY))]


def _check_arch(plan: Plan) -> list[Check]:
    arch = plan.arch
    off = abs(arch.mid - arch.crown_u)
    crown = arch.z(arch.crown_u)
    ends = (arch.z(arch.u0), arch.z(arch.u1))
    ok = off < MIN_PIECE and abs(crown - dims.ARCH_CROWN_Z) < MIN_PIECE and all(
        abs(z - dims.ARCH_SPRING_Z) < LENGTH_EPS for z in ends)
    return [(ok, "the arch springs at %.2f and %.2f m and crowns at %.2f m over the arrival (%.4f m off its axis)" % (
        ends[0], ends[1], crown, off))]


def _check_models(rec: Record) -> list[Check]:
    import seoul_plan  # the core's chunk cap, read where it is checked (the facade does the same)

    big = [(n, c) for n, c in sorted(rec.counts.items()) if c > seoul_plan.CHUNK]
    drum_models = {MODEL_DRUM % (i + 1) for i in range(SECTORS)}
    drum = sum(c for n, c in rec.counts.items() if n in drum_models)
    total = sum(rec.counts.values())
    listing = ", ".join("%s %d" % (n, c) for n, c in sorted(rec.counts.items()))
    return [(len(big) == 0, "every drum and concourse model at most %d parts (%s)" % (seoul_plan.CHUNK, listing)),
            (total <= DRUM_BUDGET, "drum %d and concourse %d parts, %d in all (aim under %d); %d lights; %d slivers "
             "under %.3f m left out" % (drum, total - drum, total, DRUM_BUDGET, rec.lights, rec.dropped, MIN_PIECE))]


def _check_coplanar(rec: Record) -> list[Check]:
    found = sc.coplanar([rec.w.part(i) for i in rec.parts], rows.corners)
    pairs = [(rec.parts[i - 1], rec.parts[j - 1]) for i, j, _ in found["offenders"]]
    return [(len(pairs) == 0, "no coplanar overlap among the drum's %d parts (%s)" % (found["checked"],
                                                                                       _listed(pairs)))]


def checks(ctx: Any, tables: dict[str, Any]) -> list[Check]:
    rec, plan = _emit(ctx, ctx.rows())
    solids = _solids(ctx, rec)
    return (_check_ids(ctx, rec, plan) + _check_openings(solids, plan, rec) + _check_galleries(solids, plan)
            + _check_fascia(solids, rec) + _check_megacolumns(ctx, solids, rec) + _check_arch(plan)
            + _check_models(rec) + _check_coplanar(rec))
