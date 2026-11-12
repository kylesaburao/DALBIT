#!/usr/bin/env python3
"""The towers' facade recesses (brief 42, s4; answers 117, 118 and 137): where s3's rig stands at a tower's facade,
the glass steps in behind it, so the steel stands exposed in front of the glass line. A towers module
(seoul_towers.MODULES): pure Python on ctx and the tower records; the rig's boxes come from s3's
seoul_production.rig_envelopes (ctx and the archive only), read when that function exists (a NOTE when it doesn't);
seoul_production is imported when first read, never at load (it reads the roof seat, which reads this module).
The facade rule (seoul_towers_facade, SeoulTowersFacade.luau) leaves each recess's window to these rows (the rule's
"Windows"), and these rows rebuild it from the rule's own pieces on the stepped outline.

API (plan studs; z above the street; s along a facet from its first vertex, depth inward from the loft's outline)
    rig_envelopes(ctx) -> [envelope]: s3's seoul_production.rig_envelopes, or none (a NOTE) on a line without it
    exposed(tower, envelopes) -> [(envelope, top or None)]: the rig members the glass steps behind on this tower: those
        s3 marks Exposed = the tower's key when any envelope carries Exposed, else every column and collecting beam
        whose steel meets the tower's facade above the lobby band (below); top a column's raised top (COLUMN_HEAD: it
        reaches at least the top of the tower's exposed beams)
    plan_rect(envelope, grow=0) -> 4 plan corners; zrange(envelope) -> (z0, z1); levels(tower, z0, z1, step=None)
    keepout(envelope, top=None) -> {rect, steel, z0, z1}: the envelope grown by REACH all round (steel: its plan
        rectangle as it is; its top raised to top when given)
    plan(tower, envelopes, band=()) -> plan or None: {key, members [{env, rect, near, z0, z1, depth, hits {k: (s0,
        s1)}}], rows [{z0, z1, profile}], held (0-based facets), window {facets (1-based), z0, z1}}, each member's near
        its keep-out's rect and pockets (the plan the roof's band meets it in) and z1 its head over the roof's spring
        band (band: the tower's seoul_towers_roof_seat.roof_bands entry, [(plan rect, z0, z1)]).
        A profile is {k: [(a, b, depth)]}: facet k's pieces in order from vertex k to vertex k + 1 (a or b None at a
        vertex), each piece's outline that depth in from the loft's
    plans(ctx, towers, envelopes=None, roof=None) -> {towerKey: plan}: the towers' plans on s3's rig (envelopes when
        given) with the roof's spring bands (seoul_towers_roof_seat.roof_bands, roof its stand-in when given): every
        caller with a ctx reads the plans here, so the fill, the roof seat and the checks share one soffit; a kit tower
        (seoul_towers.is_kit) has none: it has no curtain wall to recess
    band_meets(near, z0, z1, element) -> bool; pockets(tower, hits, depth, z) -> [plan polygon];
        roof_head(tower, near, z0, z1, band) -> z1 raised over the band
    depth_at(profile, k, s) -> facet k's depth at s
    outline(tower, profile, z) -> (points, edges): the stepped outline at z (CCW), edges[i] = (k, depth, or None for a
        step across the facet) of the edge from points[i] to points[i + 1]
    profile_at(plan, z) -> profile: the plan's row profile at z ({} outside its window, or plan None)
    stepped_edges(tower, plan, z) -> edges: stepped's second value, without building its points
    stepped(tower, plan, z) -> (points, edges): the tower's outline at z, stepped where plan's window holds it (the
        loft's own, edges (k, 0.0), elsewhere); seoul_towers_roof_seat.face_band publishes it
    Lines(tower, profile): a stepped outline's lines, cached: at(z, depth), chord(i, z), point(i, u, z, depth), edges
    fill(rows, tower, plan, seat=None, bands=()) -> writer: writes the plan's fill (below) in chunk models
        <key>_Recess_<n> under the tower's (at most ST.CHUNK_CAP parts each), with the roof seat's cuts when seat {row
        index: {edge of that row's stepped outline: (holes, slot)}} is given (seoul_towers_roof_seat's P_RECESS, each cut
        to its row's heights), the tower's clear bands [{z0, z1}] kept as the rule keeps them; the writer's `models`
        and `left` (mullions, people and seat-cut panels left out, degenerate glass triangles); oak
        (seoul_towers_fill_cuts.Oak) stands the slab edges within its reach flush
    add(ctx, rows, towers, envelopes=None, roof=None, bands=None) -> {FacadeWindows: {towerKey: [window]}} (nothing
        without a recess): each recess (plans) filled with the roof seat's cuts that fall in it
        (seoul_towers_roof_seat.recess_seats, roof its stand-in when given); bands {towerKey: [{z0, z1}]}, the clear
        bands the modules before it gave (seoul_towers.BANDS_PARAM)
    checks(ctx, tables) -> [(passed, message)]: seoul_towers_facade_recess_checks' (its check_recess and rule_hits);
        plan geometry is seoul_towers_facade_recess_geom's

The recess (s4's decisions within answers 117 and 118)
- A member's keep-out is its envelope grown by REACH = CLEAR + SLAB_OUT all round, so the stepped outline stands REACH
  off the steel and the facade's outer line (the slab edges, SLAB_OUT past the outline) CLEAR off it, and a step's
  roof or floor and the square ends of the members meeting it (which pass their end points by up to half their
  section on a leaning facet) stand clear of it too. CLEAR is seoul_towers_frame.FRAME_CLEAR, the house's
  steel-to-facade clearance.
- Facet k is hit where the steel's rectangle, clipped to the facet's strip (0 <= s <= chord, each height of the member's
  range above the lobby band at every ring and Z_STEP), meets depths -REACH to DEEP: within CLEAR of the facade's outer
  line (SLAB_OUT outside the outline) or in the facade, out to the glass's inner face DEEP (steel wholly behind the
  glass stands inside the tower), and, for a member that meets some facet so, every facet where its rectangle in the
  strip comes shallower than its back there (so the glass steps behind its whole length, as a beam passing behind the
  glass between two facets it stands in front of). Its piece runs over the keep-out's clip's s range at the member's
  depth (the deepest the keep-out reaches on any facet it hits, so the step behind it is one plane per facet and one
  mitred line across a vertex); a piece end within the vertex margin of a vertex (the glass and fin a step carries, DEEP
  and the fin's mitred half width) runs on to the vertex. Pieces of several members take the greatest depth. The
  window's rows are cut at every keep-out's z0 and z1; its z0 is the lowest keep-out's (at least the lobby band's top;
  the band below is the lobby's, so a recess from it is open below), its z1 the highest.
- The roof's spring band (b1: SKY GATE's spine shoe on beam 002, the spine rising as it leaves and the lit slot reach
  above its recess head): where a band element (a shoe's box, the slot's band along a run of the roof edge or a roof
  envelope, seoul_towers_roof_seat.roof_bands) overlaps a member's recess in plan (its keep-out's rect, or a pocket:
  its piece on a facet it steps, from SLAB_OUT outside the outline to the recessed glass's inner face) and reaches its
  heights or within RECESS_ROOF_GAP over its head, the member's head
  rises to RECESS_ROOF_GAP over the element's top (REACH: the band is kept out as the steel is), again for each raised
  head, at most the loft's top; so the step's head and the fill above it clear the roof. The plans follow the roof:
  without seoul_roof there is no band.
- The window holds every facet with a recessed piece, and the facet beyond any piece that runs to a vertex.
- The fill, on every held facet within the window, is the rule's on the stepped outline: glass (two triangles a piece
  between rings and row edges, glassT on the solid side of glassIn), a facet edge member at every point between two
  held edges, mullions (on a facet's own line or a step parallel to it, the rule's fractions of the facet moved back
  by the depth; on a step across the facet, the rule's pitch on the step's length), each floor line's slab edge and
  spandrel (an end at a convex corner reaches the corner on its outer line as the rule's; at a concave corner the
  edge into it does and the edge out of it stops at the first's inner face), and each lit floor's panel and people
  (panel_span on the stepped lines; people in the bays of the edge's own members). A part leaving the window is built
  on the plain outline above and, below a window starting at the lobby band, on the facet's own unstepped edges only.
- One filler per facade cell (answers 127 and 142): where the roof seats inside the window, the fill takes the seat's
  cuts on the edges of its stepped outline (seoul_towers_fill_cuts): the glass round each shoe's hole with the lit
  slot let in (recess_slot, SLOT_RECESS behind the glass, lit), the mullions and facet edge members cut at the holes,
  each floor line's slab edge and spandrel and each lit panel cut at the holes and the slot band, and a person left
  out where its foot meets either. Where the roof edge passes in front of a member (SKY GATE's beam 002, where the
  spine's shoe sits on the beam) there is no slot.
  A band across a row edge is split there; a person only stands where its edge runs on to its head. Mullions and
  people meeting a facet edge member's or another edge's glass's plan footprint are left out (counted). Where the
  outline steps between rows, a closure (glass, glassT thick, on the solid side) spans the step, between one row's
  glass line and the other's glass inner face.
- Clear bands (the rule's): the fill's glass is cut at every clear band edge, clear (ST.FIN_CLEAR) in a band and the
  tower's glass elsewhere (a closure by its own height); a floor line inside a band (ST.in_band) gets no slab edge or
  spandrel, and a floor touching a band is not lit (ST.is_lit with the bands), so it gets no panel or people.

Check (checks): no part of the fill, and no part of the rule outside the windows (its shell from SLAB_OUT outside the
outline to DEEP, sampled every Z_STEP), comes within CLEAR of an exposed member's envelope above the lobby band; no
other part of the section does (listed by Meta) but the intended penetrations (seoul_towers_facade_recess_checks); every
window stays on the facade, and the fill keeps the tower's clear bands as the rule does (band_misses); wherever the
roof's spring band meets a recess, the recess still steps in RECESS_ROOF_GAP over the band's top.
"""
import functools
import importlib
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "gates"))
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_frame as FRAME  # noqa: E402
import seoul_towers_facade_recess_geom as G  # noqa: E402
import seoul_towers_fill_cuts as FC  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402

# ---------------------------------------------------------------------------------------------------- names
RECESS_MARK = "_Recess_"           # a tower's recess chunk model: <Key>_Recess_<n>, n from 1
RECESS_KEY = "recess"              # the chunk models' ComponentType
KEY_WINDOWS = ST.FACADE_WINDOWS
ROLE = dict(glass="recess_glass", closure="recess_closure", edge="recess_edge", mullion="recess_mullion",
            slab="recess_slab_edge", spandrel="recess_spandrel", lit="recess_lit_panel", person="recess_person",
            slot="recess_slot")
W_FACETS, W_Z0, W_Z1 = "facets", "z0", "z1"   # a window's fields (the rule's "Windows")
# rig_envelopes' fields and roles: mirrors of seoul_production_rig's (ENVELOPE_COLUMN, ENVELOPE_BEAM, at s3's
# ead077e5) and of the Exposed field s3 adds (b3, seoul-s3-rig); checked against s3's names when they exist
ENV_ID, ENV_ROLE, ENV_C, ENV_S, ENV_YAW, ENV_EXPOSED = "Id", "Role", "C", "S", "Yaw", "Exposed"
ROLE_COLUMN, ROLE_BEAM = "column", "collecting_beam"
RIG_ENVELOPES = "rig_envelopes"    # seoul_production's function name
PRODUCTION_MODULE = "seoul_production"   # s3's section, imported when first read (it reads the roof seat, which reads
                                         # this module)
RIG_ROLE_NAMES = dict(ENVELOPE_COLUMN=ROLE_COLUMN, ENVELOPE_BEAM=ROLE_BEAM)

# ---------------------------------------------------------------------------------------------------- others' values
SET = ST.SET
GLASS_IN, GLASS_T = ST.TIER["glass_in"], ST.KIT_GLASS_T
DEEP = GLASS_IN + GLASS_T                    # the glass's inner face, in from the outline
SLAB_OUT = ST.TIER["slab_out"]               # the slab edges' reach past the outline: the facade's outer line
FIN_W, FIN_D, FIN2_W, FIN2_D = ST.TIER["fin_w"], ST.TIER["fin_d"], ST.TIER["fin2_w"], ST.TIER["fin2_d"]
SPANDREL, PEOPLE = ST.TIER["spandrel"], ST.TIER["people"]
FLOOR_D = ST.DETAIL["floor"]
EDGE, SPANDREL_OUT, LIT_T = FLOOR_D["edge"], FLOOR_D["spandrel_out"], FLOOR_D["lit_t"]
PERSON_D, PERSON_W, PERSON_H = FLOOR_D["person_d"], FLOOR_D["person_w"], FLOOR_D["person_h"]
DEPTHS = ST.depths()                         # the rule's people, panel and margin lines
EDGE_IN = SET + FIN_D / 2                    # the facet edge members' centre line
MULLION_IN = GLASS_IN + SET - FIN2_D / 2     # the mullions' centre line
SLAB_IN, SLAB_DEPTH = (GLASS_IN + SET - SLAB_OUT) / 2, GLASS_IN + SET + SLAB_OUT
FLUSH_IN = (GLASS_IN + SET) / 2              # a slab edge's centre where it stands flush along the roof's oak
SPANDREL_IN, SPANDREL_DEPTH = GLASS_IN + (SET - SPANDREL_OUT) / 2, SET + SPANDREL_OUT
INNER = GLASS_IN + SET                       # the floor parts' inner face, in from the outline
PERSON_DEPTH = PERSON_D - LIT_T + SET
PLACES = 10 ** ST.FACADE_DIGITS
CLEAR = FRAME.FRAME_CLEAR                    # the house's steel-to-facade clearance (the frame's)
REACH = CLEAR + SLAB_OUT                     # a keep-out's plan growth: the outline stands this far off the steel

# ---------------------------------------------------------------------------------------------------- decisions
Z_STEP = 1.0           # the hits' and the check's height step (a stud: finer than any facade part's height)
TOUCH_TOL = SET        # the checks: parts meeting by less than this touch (the coplanar step)
SLOT_RECESS = GLASS_T  # the roof seat's slot glass a glass thickness behind the facade's (seoul_towers_roof_fill's)
COLUMN_HEAD = True     # b3 (s3's head block on the portal columns, seoul-s3-rig): an exposed column reaches at least
                       # its tower's exposed beams' top
RECESS_ROOF_GAP = REACH   # b1 (SKY GATE's spine and slot cut its recess head): a member's head stands this far over
                          # the roof's spring band where the band meets its recess, as it stands over the steel
SAT_EPS = G.SAT_EPS


# ---------------------------------------------------------------------------------------------------- the rig
@functools.lru_cache(maxsize=None)
def _rig_reader():
    """s3's rig_envelopes, or None (with one NOTE) when this line doesn't have it yet."""
    got = getattr(importlib.import_module(PRODUCTION_MODULE), RIG_ENVELOPES, None)
    if got is None:
        print(f"NOTE seoul_towers_facade_recess: seoul_production has no {RIG_ENVELOPES} on this line: no recess")
    return got


def rig_envelopes(ctx):
    reader = _rig_reader()
    return [] if reader is None else reader(ctx)


def plan_rect(env, grow=0.0):
    c, s, yaw = env[ENV_C], env[ENV_S], math.radians(env[ENV_YAW])
    u, v = (math.cos(yaw), math.sin(yaw)), (-math.sin(yaw), math.cos(yaw))
    hx, hy = s[0] / 2 + grow, s[1] / 2 + grow
    return [(c[0] + u[0] * a * hx + v[0] * b * hy, c[1] + u[1] * a * hx + v[1] * b * hy)
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]


def zrange(env):
    return env[ENV_C][2] - env[ENV_S][2] / 2, env[ENV_C][2] + env[ENV_S][2] / 2


def keepout(env, top=None):
    z0, z1 = zrange(env)
    top = z1 if top is None else top
    return dict(rect=plan_rect(env, REACH), steel=plan_rect(env), z0=z0 - REACH, z1=top + REACH)


# ---------------------------------------------------------------------------------------------------- facets
class _Facet:
    """Facet k of the loft at height z: its first vertex o, unit direction d, inward normal n (the loft is CCW)."""

    def __init__(self, tower, k, z, poly=None):
        poly = ST.envelope(tower, z) if poly is None else poly
        a, b = poly[k], poly[(k + 1) % len(poly)]
        self.chord = math.hypot(b[0] - a[0], b[1] - a[1])
        self.o, self.z = a, z
        self.d = ((b[0] - a[0]) / self.chord, (b[1] - a[1]) / self.chord)
        self.n = (-self.d[1], self.d[0])

    def at(self, s, depth):
        return (self.o[0] + self.d[0] * s + self.n[0] * depth, self.o[1] + self.d[1] * s + self.n[1] * depth)

    def s_of(self, p):
        return (p[0] - self.o[0]) * self.d[0] + (p[1] - self.o[1]) * self.d[1]

    def depth_of(self, p):
        return (p[0] - self.o[0]) * self.n[0] + (p[1] - self.o[1]) * self.n[1]


def _clip(poly, f):
    """The part of a convex plan polygon where f(p) >= 0 (f linear)."""
    out = []
    for i, a in enumerate(poly):
        b = poly[(i + 1) % len(poly)]
        fa, fb = f(a), f(b)
        if fa >= 0:
            out.append(a)
        if (fa >= 0) != (fb >= 0):
            t = fa / (fa - fb)
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return out


def _strip(fr, rect):
    """The rectangle's part in the facet's strip (0 <= s <= chord)."""
    got = _clip(rect, fr.s_of)
    return _clip(got, lambda p: fr.chord - fr.s_of(p)) if got else []


def levels(tower, z0, z1, step=None):
    """z0, z1, every ring between and (with step) every step between."""
    zs = {z0, z1} | {z for z, _ in tower["rings"] if z0 < z < z1}
    if step is not None:
        zs |= {z0 + i * step for i in range(1, int((z1 - z0) / step) + 1) if z0 + i * step < z1}
    return sorted(zs)


def _span(tower, ko):
    """The keep-out's heights on the facade: (z0, z1) clipped to the lobby band's top and the loft's top, or None."""
    z0, z1 = max(ko["z0"], ST.LOBBY_TOP), min(ko["z1"], tower["top"])
    return (z0, z1) if z1 > z0 else None


def _in_shell(fr, rect):
    """The steel's rectangle, in the facet's strip, meets depths -REACH to DEEP (within CLEAR of the facade's outer
    line, or in the facade)."""
    cut = _strip(fr, rect)
    cut = _clip(cut, lambda p: fr.depth_of(p) + REACH) if cut else []
    return len(_clip(cut, lambda p: DEEP - fr.depth_of(p))) > 0 if cut else False


def _hits(tower, ko):
    """{k: (s0, s1, deepest)} of the facets the steel stands at: those it meets in the shell (_in_shell) and those its
    rectangle, in their strip, comes shallower than its back there (the deepest it reaches on a facet of the first
    kind: a member at the facade steps the glass behind its whole length); each the keep-out's s range and deepest
    point in the facet's strip."""
    span = _span(tower, ko)
    if span is None:
        return {}
    seen, back = {}, -math.inf
    for z in levels(tower, span[0], span[1], Z_STEP):
        poly = ST.envelope(tower, z)
        for k in range(len(poly)):
            fr = _Facet(tower, k, z, poly)
            steel, cut = _strip(fr, ko["steel"]), _strip(fr, ko["rect"])
            if not steel:
                continue
            if _in_shell(fr, ko["steel"]):
                back = max(back, max(fr.depth_of(p) for p in steel))
            ss, ds = [fr.s_of(p) for p in cut], [fr.depth_of(p) for p in cut]
            lo, hi, deep, near = seen.get(k, (math.inf, -math.inf, -math.inf, math.inf))
            seen[k] = (min(lo, min(ss)), max(hi, max(ss)), max(deep, max(ds)),
                       min(near, min(fr.depth_of(p) for p in steel)))
    return {k: (lo, hi, deep) for k, (lo, hi, deep, near) in seen.items() if near < back}


def _vertex_margin(tower, v, z):
    """How far along a facet from vertex v a step keeps off: the glass and fin it carries (DEEP) and the vertex's
    facet edge member's mitred half width and slant, and SET."""
    poly = ST.envelope(tower, z)
    a, b, c = poly[v - 1], poly[v], poly[(v + 1) % len(poly)]
    u1, u2 = TR.unit((b[0] - a[0], b[1] - a[1], 0.0)), TR.unit((c[0] - b[0], c[1] - b[1], 0.0))
    half = math.acos(max(-1.0, min(1.0, TR.dot(u1, u2)))) / 2
    return DEEP + FIN_W / 2 / math.cos(half) + DEEP * math.tan(half) + SET


# ---------------------------------------------------------------------------------------------------- the plan
def _touches(tower, ko):
    return len(_hits(tower, ko)) > 0


def exposed(tower, envelopes):
    envelopes = [e for e in envelopes if e[ENV_ROLE] in (ROLE_COLUMN, ROLE_BEAM)]
    marked = any(ENV_EXPOSED in e for e in envelopes)
    if marked:
        mine = [e for e in envelopes if e.get(ENV_EXPOSED) == tower["key"]]
    else:
        mine = [e for e in envelopes if _touches(tower, keepout(e))]
    beams = [zrange(e)[1] for e in mine if e[ENV_ROLE] == ROLE_BEAM]
    head = max(beams) if COLUMN_HEAD and beams else None
    return [(e, max(zrange(e)[1], head) if head is not None and e[ENV_ROLE] == ROLE_COLUMN else None) for e in mine]


def _snap(tower, k, lo, hi, zs):
    """A piece's ends, None where it runs on to the facet's vertex."""
    n = tower["sides"]
    start = max(_vertex_margin(tower, k, z) for z in zs)
    end = min(_Facet(tower, k, z).chord - _vertex_margin(tower, (k + 1) % n, z) for z in zs)
    return (None if lo <= start else lo), (None if hi >= end else hi)


def band_meets(near, z0, z1, element):
    """A spring band element (plan rect, z0, z1) meets a member's recess (near: its keep-out's rect and pockets, plan
    polygons; heights z0..z1): its plan overlaps one and it reaches the heights or the head's RECESS_ROOF_GAP."""
    erect, e0, e1 = element
    return e0 < z1 + RECESS_ROOF_GAP and e1 > z0 and any(G.overlap(erect, poly, 0.0) for poly in near)


def pockets(tower, hits, depth, z):
    """The member's recess in plan at z: on each facet it steps, its piece (s0, s1; None at a vertex) from SLAB_OUT
    outside the loft's outline in to the glass's inner face at the member's depth (where the step's soffit lies)."""
    out = []
    for k, (a, b) in sorted(hits.items()):
        fr = _Facet(tower, k, z)
        s0, s1 = 0.0 if a is None else a, fr.chord if b is None else b
        out.append([fr.at(s0, -SLAB_OUT), fr.at(s1, -SLAB_OUT), fr.at(s1, depth + DEEP), fr.at(s0, depth + DEEP)])
    return out


def roof_head(tower, near, z0, z1, band):
    """A member's head over the roof's spring band: z1 raised to RECESS_ROOF_GAP over every band element meeting its
    recess (band_meets, again at each raised head), at most the loft's top."""
    while True:
        tops = [e[2] + RECESS_ROOF_GAP for e in band if band_meets(near, z0, z1, e)]
        head = min(max(tops), tower["top"]) if tops else z1
        if head <= z1:
            return z1
        z1 = head


def _members(tower, envelopes, band=()):
    out = []
    for env, top in exposed(tower, envelopes):
        ko = keepout(env, top)
        hits = _hits(tower, ko)
        if not hits:
            continue
        span = _span(tower, ko)
        depth = max(h[2] for h in hits.values())
        snapped = {k: _snap(tower, k, h[0], h[1], levels(tower, *span)) for k, h in hits.items()}
        near = [ko["rect"]] + pockets(tower, snapped, depth, span[1])
        z1 = roof_head(tower, near, span[0], span[1], band)
        zs = levels(tower, span[0], z1)
        out.append(dict(env=env, rect=ko["rect"], near=near, z0=span[0], z1=z1, depth=depth,
                        hits={k: _snap(tower, k, h[0], h[1], zs) for k, h in hits.items()}))
    return out


def _profile(pieces):
    """Pieces [(a, b, depth)] (None at a vertex) merged over the facet: the deepest at each s, from vertex to vertex."""
    cuts = sorted({x for a, b, _ in pieces for x in (a, b) if x is not None})
    ends = [None] + cuts + [None]
    out = []
    for a, b in zip(ends, ends[1:]):
        mid = (a if a is not None else -math.inf, b if b is not None else math.inf)
        deep = 0.0
        for pa, pb, d in pieces:
            if (pa is None or pa <= (mid[0] if a is not None else -math.inf)) and \
                    (pb is None or pb >= (mid[1] if b is not None else math.inf)):
                deep = max(deep, d)
        if out and abs(out[-1][2] - deep) < SAT_EPS:
            out[-1] = (out[-1][0], b, deep)
        else:
            out.append((a, b, deep))
    return out


def plan(tower, envelopes, band=()):
    members = _members(tower, envelopes, band)
    if not members:
        return None
    n = tower["sides"]
    w0 = math.floor(min(m["z0"] for m in members) * PLACES) / PLACES
    w1 = math.ceil(max(m["z1"] for m in members) * PLACES) / PLACES
    cuts = sorted({w0, w1} | {z for m in members for z in (m["z0"], m["z1"]) if w0 < z < w1})
    rows, held = [], set()
    for z0, z1 in zip(cuts, cuts[1:]):
        if z1 - z0 < TR.MIN_LEG:
            continue
        live = [m for m in members if m["z0"] <= z0 + SAT_EPS and m["z1"] >= z1 - SAT_EPS]
        profile = {}
        for k in range(n):
            pieces = [(m["hits"][k][0], m["hits"][k][1], m["depth"]) for m in live if k in m["hits"]]
            if pieces:
                profile[k] = _profile(pieces)
        for k, ps in profile.items():
            if any(d > 0 for _, _, d in ps):
                held.add(k)
            if ps[0][2] > 0:
                held.add((k - 1) % n)
            if ps[-1][2] > 0:
                held.add((k + 1) % n)
        rows.append(dict(z0=z0, z1=z1, profile=profile))
    window = {W_FACETS: sorted(k + 1 for k in held), W_Z0: w0, W_Z1: w1}
    return dict(key=tower["key"], members=members, rows=rows, held=sorted(held), window=window)


# ---------------------------------------------------------------------------------------------------- the outline
PLAIN = ((None, None, 0.0),)


def _edges(profile, n):
    """The edges of an outline with this profile over n facets, which hold at any height (outline's second value)."""
    edges = []
    for k in range(n):
        pieces = profile.get(k, PLAIN)
        if abs(profile.get((k - 1) % n, PLAIN)[-1][2] - pieces[0][2]) >= SAT_EPS:
            edges.append((k, None))
        edges.append((k, pieces[0][2]))
        for _, _, d1 in pieces[1:]:
            edges.append((k, None))
            edges.append((k, d1))
    return edges


def outline(tower, profile, z):
    poly = ST.envelope(tower, z)
    n = len(poly)
    pts = []
    for k in range(n):
        fr = _Facet(tower, k, z, poly)
        pieces = profile.get(k, PLAIN)
        before, first = profile.get((k - 1) % n, PLAIN)[-1][2], pieces[0][2]
        if abs(before - first) < SAT_EPS:
            pts.append(ST.inset(poly, first)[k] if first > 0 else poly[k])
        else:
            prev = _Facet(tower, (k - 1) % n, z, poly)
            pts.append((poly[k][0] + prev.n[0] * before, poly[k][1] + prev.n[1] * before))
            pts.append(fr.at(0.0, first))
        for (_, b, d0), (_, _, d1) in zip(pieces, pieces[1:]):
            pts.append(fr.at(b, d0))
            pts.append(fr.at(b, d1))
    return pts, _edges(profile, n)


def profile_at(p, z):
    """The plan's profile at z ({} outside the window or without a plan: the loft's own outline)."""
    if p is None or not p["window"][W_Z0] <= z <= p["window"][W_Z1]:
        return {}
    return next((r["profile"] for r in p["rows"] if r["z0"] <= z <= r["z1"]), {})


def stepped(tower, p, z):
    return outline(tower, profile_at(p, z), z)


def stepped_edges(tower, p, z):
    """stepped's edges without its points. Exact: an edge reads only the profile and the facet count, and envelope still
    raises for a z outside the loft."""
    return _edges(profile_at(p, z), len(ST.envelope(tower, z)))


class Lines:
    """A stepped outline's lines over heights (one profile; {} the loft's own): at(z, depth) the closed line depth
    inside it at z, chord(i, z) its edge i's length on the glass line, point(i, u, z, depth), edges [(k, depth or
    None)] (the same at every height), cached."""

    def __init__(self, tower, profile):
        self.tower, self.profile = tower, profile
        self.edges = outline(tower, profile, ST.LOBBY_TOP)[1]
        self._c = {}

    def at(self, z, depth):
        key = (z, depth)
        if key not in self._c:
            self._c[key] = ST.inset(outline(self.tower, self.profile, z)[0], depth)
        return self._c[key]

    def point(self, i, u, z, depth=GLASS_IN):
        line = self.at(z, depth)
        a, b = line[i], line[(i + 1) % len(line)]
        return (a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u, z)

    def chord(self, i, z, depth=GLASS_IN):
        line = self.at(z, depth)
        a, b = line[i], line[(i + 1) % len(line)]
        return math.hypot(b[0] - a[0], b[1] - a[1])


class _Shape:
    """A stepped outline over a height range: its profile, the edges built there (held facets'; front_only: only the
    edges on the loft's own outline)."""

    def __init__(self, tower, profile, held, front_only=False, cuts=None):
        self.tower, self.profile, self.held, self.front_only = tower, profile, held, front_only
        self.cuts = {} if cuts is None else cuts      # {edge: (holes, slot)}: the roof seat's, on this shape's edges

    def at(self, z):
        return outline(self.tower, self.profile, z)

    def built(self, edges, i):
        k, d = edges[i]
        return k in self.held and (not self.front_only or d == 0)

    def depth_at(self, k, s):
        return depth_at(self.profile, k, s)


def depth_at(profile, k, s):
    """Facet k's depth in the profile at s along it (0 where it keeps the loft's outline)."""
    for a, b, d in profile.get(k, PLAIN):
        if (a is None or a <= s) and (b is None or s <= b):
            return d
    return 0.0


# ---------------------------------------------------------------------------------------------------- the writer
class _Writer:
    """One tower's fill: its chunk models, Meta rows by component, and what it left out."""

    def __init__(self, rows, tower):
        self.rows, self.tower = rows, tower
        self.models, self.count, self.metas = [], 0, {}
        self.left = dict(mullions=0, people=0, degenerate=0, seat_panels=0)

    def put(self, role, n):
        if len(self.models) == 0 or self.count + n > ST.CHUNK_CAP:
            name = "%s%s%d" % (self.tower["key"], RECESS_MARK, len(self.models) + 1)
            self.models.append(self.rows.model(name, self.tower["model"], SR.STREAM_PERSISTENT, attrs={
                ST.ATTR_SOURCE: self.tower["sourceId"], ST.ATTR_GROUP: ST.GROUP, ST.ATTR_COMPONENT: RECESS_KEY,
                ST.ATTR_PLACEMENT: self.tower["key"]}))
            self.count = 0
        self.count += n
        if role not in self.metas:
            self.metas[role] = self.rows.meta(self.tower["sourceId"], ST.GROUP, role, self.tower["key"])
        return dict(meta=self.metas[role], model=self.models[-1])

    def triangle(self, role, a, b, c, inside, finish=ST.FIN_GLASS, flags=ST.SR.FLAG_STRUCTURAL):
        try:
            TR.triangle(self.rows, a, b, c, GLASS_T, finish=finish, flags=flags, inside=inside, **self.put(role, 2))
        except ValueError:
            self.left["degenerate"] += 1

    def member(self, role, p0, p1, w, d, up):
        TR.member(self.rows, p0, p1, w, d, finish=ST.FIN_FIN, up=up, **self.put(role, 1))

    def box(self, role, geo, finish, name=None):
        c, size, ang = geo
        part = self.rows.box(*c, *size, *ang, finish=finish, **self.put(role, 1))
        if name is not None:
            self.rows.name(part, name)
        return part


class _At:
    """A shape's outline at one height, with its lines (insets) on demand."""

    def __init__(self, shape, z):
        self.shape, self.z = shape, z
        self.pts, self.edges = shape.at(z)
        self._lines = {}

    def line(self, d):
        if d not in self._lines:
            self._lines[d] = ST.inset(self.pts, d)
        return self._lines[d]

    def built(self, i):
        return self.shape.built(self.edges, i % len(self.edges))

    def inside_vertex(self, v):
        return self.built(v - 1) and self.built(v)

    def convex(self, v):
        n = len(self.pts)
        a, b, c = self.pts[v - 1], self.pts[v], self.pts[(v + 1) % n]
        return (b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0]) > 0

    def fin(self, v):
        """The facet edge member's plan footprint at point v."""
        c = self.line(EDGE_IN)[v]
        b = TR.unit((self.pts[v][0] - c[0], self.pts[v][1] - c[1], 0.0))
        return G.box(c, (-b[1], b[0]), FIN_W, FIN_D, b)

    def glass(self, i):
        n = len(self.pts)
        g, d = self.line(GLASS_IN), self.line(DEEP)
        return [g[i], g[(i + 1) % n], d[(i + 1) % n], d[i]]

    def blocked(self, i, foot):
        """A footprint on edge i meets the members at its ends or the glass of the edges either side."""
        n = len(self.pts)
        others = [self.fin(i), self.fin((i + 1) % n), self.glass((i - 1) % n), self.glass((i + 1) % n)]
        return any(G.overlap(foot, o, TOUCH_TOL) for o in others)


def _segments(regions, z0, z1):
    """z0..z1 split over the regions [(za, zb, shape)]: [(pa, pb, shape)], each at least MIN_LEG tall."""
    out = []
    for za, zb, shape in regions:
        pa, pb = max(z0, za), min(z1, zb)
        if pb - pa >= TR.MIN_LEG:
            out.append((pa, pb, shape))
    return out


def _regions(tower, p, seat=None):
    """[(za, zb, shape)] bottom up; each row carries the seat's cuts on it (seat {row: {edge: (holes, slot)}})."""
    held = set(p["held"])
    w0, w1 = p["window"][W_Z0], p["window"][W_Z1]
    below = _Shape(tower, p["rows"][0]["profile"], held, front_only=True) if w0 <= ST.LOBBY_TOP + SAT_EPS \
        else _Shape(tower, {}, held)
    seat = {} if seat is None else seat
    out = [(-math.inf, w0, below)]
    out += [(r["z0"], r["z1"], _Shape(tower, r["profile"], held, cuts=seat.get(j)))
            for j, r in enumerate(p["rows"])]
    out.append((w1, math.inf, _Shape(tower, {}, held)))
    return out


def _frame_box(lo, hi, i, frac, za, zb, width, depth, z_end=None):
    """The rule's facetBox: an upright box on edge i of the lines lo (at za) and hi (at zb), its bottom centre at
    fraction frac of lo's edge, width along it, depth deep, up the edge's slope to z_end (zb by default)."""
    n = len(lo)
    b = (*G.lerp2(lo[i], lo[(i + 1) % n], frac), za)
    t = (*G.lerp2(hi[i], hi[(i + 1) % n], frac), zb)
    x = (lo[(i + 1) % n][0] - lo[i][0], lo[(i + 1) % n][1] - lo[i][1], 0.0)
    yaw, pitch, roll = TR.angles(x, TR.sub(t, b))
    y = TR.axes(yaw, pitch, roll)[1]
    h = ((zb if z_end is None else z_end) - za) / y[2]
    return TR.add(b, TR.scale(y, h / 2)), (width, depth, h), (yaw, pitch, roll)


def _glass_finish(z, bands):
    """The glass at height z: clear in a clear band, the tower's elsewhere (the rule's Glass)."""
    return ST.FIN_CLEAR if ST.in_band(z, bands) else ST.FIN_GLASS


def _glass_row(w, za, zb, shape, bands):
    """The row piece's glass, cut at the clear bands' edges between za and zb."""
    zs = [za] + ST.glass_cuts(za, zb, bands) + [zb]
    for ga, gb in zip(zs, zs[1:]):
        _panes(w, ga, gb, shape, _glass_finish((ga + gb) / 2, bands))


def _panes(w, za, zb, shape, finish):
    lo, hi = _At(shape, za), _At(shape, zb)
    g0, g1 = lo.line(GLASS_IN), hi.line(GLASS_IN)
    n = len(g0)
    for i in range(n):
        if not lo.built(i):
            continue
        j = (i + 1) % n
        nl = G.left(g0[i], g0[j])
        mid = G.lerp2(g0[i], g0[j], 0.5)
        inside = (mid[0] + nl[0], mid[1] + nl[1], za)
        if i in shape.cuts:
            _cut_glass(w, lo, hi, i, (za, zb), shape.cuts[i], (inside, finish))
            continue
        a, b, c, d = G.p3(g0[i], za), G.p3(g0[j], za), G.p3(g1[j], zb), G.p3(g1[i], zb)
        w.triangle(ROLE["glass"], a, b, c, inside, finish)
        w.triangle(ROLE["glass"], a, c, d, inside, finish)


def _edges_row(w, za, zb, shape):
    """The row piece's facet edge members, one per point between two held edges."""
    lo, hi = _At(shape, za), _At(shape, zb)
    for v in range(len(lo.pts)):
        if lo.inside_vertex(v):
            e0, e1 = lo.line(EDGE_IN)[v], hi.line(EDGE_IN)[v]
            up = (lo.pts[v][0] - e0[0], lo.pts[v][1] - e0[1], 0.0)
            for p0, p1 in _cut_member(G.p3(e0, za), G.p3(e1, zb), _corner_cuts(lo, v), FIN_W, FIN_D):
                w.member(ROLE["edge"], p0, p1, FIN_W, FIN_D, up)


def _cut_glass(w, lo, hi, i, zs, cut, glass):
    """Edge i's glass over zs = (za, zb) round the seat's holes, with its slot let in (seoul_towers_fill_cuts.cells):
    each cell's corners on the straight line between the edge's lines at za and zb; glass (inside, finish), the
    glass's solid side and finish."""
    za, zb = zs
    inside, glass_finish = glass
    n = len(lo.pts)
    chord = min(math.dist(at.line(GLASS_IN)[i], at.line(GLASS_IN)[(i + 1) % n]) for at in (lo, hi))
    for kind, u0, u1, lo0, lo1, hi0, hi1 in FC.cells(chord, za, zb, *cut):
        depth = GLASS_IN if kind == FC.GLASS else GLASS_IN + SLOT_RECESS
        la, lb = lo.line(depth), hi.line(depth)

        def at(u, z, la=la, lb=lb):
            a, b = G.lerp2(la[i], la[(i + 1) % n], u), G.lerp2(lb[i], lb[(i + 1) % n], u)
            return G.p3(G.lerp2(a, b, (z - za) / (zb - za)), z)

        a, b, c, d = at(u0, lo0), at(u1, lo1), at(u1, hi1), at(u0, hi0)
        role, finish, flags = (ROLE["glass"], glass_finish, SR.FLAG_STRUCTURAL) if kind == FC.GLASS else \
            (ROLE["slot"], ST.FIN_GLOW, SR.FLAG_DECOR + SR.FLAG_NO_SHADOW + SR.FLAG_STRUCTURAL)
        if hi1 - lo1 >= TR.MIN_LEG:
            w.triangle(role, a, b, c, inside, finish, flags)
        if hi0 - lo0 >= TR.MIN_LEG:
            w.triangle(role, *((a, c, d) if hi1 - lo1 >= TR.MIN_LEG else (a, b, d)), inside, finish, flags)


def _cut_member(p0, p1, cuts, w, d):
    """The member p0-p1 less the seat's cuts (seoul_towers_fill_cuts.member_spans); whole without a cut."""
    return FC.member_spans(p0, p1, cuts, w, d) if cuts else [(p0, p1)]


def _corner_cuts(at, v):
    """The seat's holes' heights reaching within point v's corner margin on either edge beside it."""
    n = len(at.pts)
    margin = FC.corner_margin(at.pts, v)
    out = []
    for i, near_end in (((v - 1) % n, True), (v, False)):
        holes = at.shape.cuts.get(i, ((), ()))[0]
        chord = math.dist(at.line(GLASS_IN)[i], at.line(GLASS_IN)[(i + 1) % n])
        out += [(h[2], h[3]) for h in holes
                if (near_end and h[1] > 1 - margin / chord) or (not near_end and h[0] < margin / chord)]
    return out


def _section(tower, z):
    for z0, z_hi, _ in ST.facade_sections(tower):
        if z0 <= z <= z_hi:
            return z0, z_hi
    raise ValueError(f"seoul_towers_facade_recess: z {z} is outside {tower['key']}'s facade")


def _mullion_points(tower, at, i, za, zb):
    """Edge i's mullions over za..zb (one section): [(p at za, p at zb, fraction along the edge at za)]: the rule's
    fractions of the facet moved back by the edge's depth, or the rule's pitch on a step."""
    k, depth = at.edges[i]
    n = len(at.pts)
    lo_at = at
    hi_at = _At(at.shape, zb)
    pa, pb = lo_at.pts[i], lo_at.pts[(i + 1) % n]
    if depth is None:
        m = ST.mullions(math.dist(pa, pb))
        la, lb = lo_at.line(MULLION_IN), hi_at.line(MULLION_IN)
        return [(G.lerp2(la[i], la[(i + 1) % n], q / (m + 1)), G.lerp2(lb[i], lb[(i + 1) % n], q / (m + 1)),
                 q / (m + 1)) for q in range(1, m + 1)]
    s0, s1 = _section(tower, za)
    env0, env1 = ST.envelope(tower, s0), ST.envelope(tower, s1)
    k1 = (k + 1) % len(env0)
    m = ST.mullions(math.dist(env0[k], env0[k1]))
    m0, m1 = ST.inset(env0, MULLION_IN), ST.inset(env1, MULLION_IN)
    fa, fb = _Facet(tower, k, za), _Facet(tower, k, zb)
    sa, sb = sorted((fa.s_of(pa), fa.s_of(pb)))
    out = []
    for q in range(1, m + 1):
        t = q / (m + 1)
        r0, r1 = G.lerp2(m0[k], m0[k1], t), G.lerp2(m1[k], m1[k1], t)
        u = [(z - s0) / (s1 - s0) for z in (za, zb)]
        p0, p1 = G.lerp2(r0, r1, u[0]), G.lerp2(r0, r1, u[1])
        p0 = (p0[0] + fa.n[0] * depth, p0[1] + fa.n[1] * depth)
        p1 = (p1[0] + fb.n[0] * depth, p1[1] + fb.n[1] * depth)
        s = fa.s_of(p0)
        if sa < s < sb:
            out.append((p0, p1, (s - fa.s_of(pa)) / (fa.s_of(pb) - fa.s_of(pa))))
    return out


def _mullions_row(w, tower, za, zb, shape):
    """The row piece's mullions; {edge: [fraction]} of those built."""
    lo, hi = _At(shape, za), _At(shape, zb)
    n = len(lo.pts)
    built = {}
    for i in range(n):
        if not lo.built(i):
            continue
        out_n = G.left(lo.pts[(i + 1) % n], lo.pts[i])
        u = TR.unit((lo.pts[(i + 1) % n][0] - lo.pts[i][0], lo.pts[(i + 1) % n][1] - lo.pts[i][1], 0.0))
        for p0, p1, frac in _mullion_points(tower, lo, i, za, zb):
            feet = [G.box(p, u, FIN2_W, FIN2_D, out_n) for p in (p0, p1)]
            if lo.blocked(i, feet[0]) or hi.blocked(i, feet[1]):
                w.left["mullions"] += 1
                continue
            a, b = G.p3(p0, za), G.p3(p1, zb)
            holes = shape.cuts.get(i, ((), ()))[0]
            cuts = FC.hole_cuts(lambda z: _At(shape, z).line(GLASS_IN), i, a, b, FIN2_W / 2 + SET, holes)
            for m0, m1 in _cut_member(a, b, cuts, FIN2_W, FIN2_D):
                w.member(ROLE["mullion"], m0, m1, FIN2_W, FIN2_D, (out_n[0], out_n[1], 0.0))
            built.setdefault(i, []).append(frac)
    return built


def _edge_span(at, i, lo, outer, inner):
    """Edge i's floor part along lo's edge: (start, end) from lo[i], an end at a convex corner on the outer line, the
    start at a concave corner on the inner face."""
    n = len(lo)
    u = TR.unit((lo[(i + 1) % n][0] - lo[i][0], lo[(i + 1) % n][1] - lo[i][1], 0.0))
    first = outer[i] if at.convex(i) else inner[i]
    last = outer[(i + 1) % n]
    return [(p[0] - lo[i][0]) * u[0] + (p[1] - lo[i][1]) * u[1] for p in (first, last)]


def _floor_band(w, zf, band, d_in, depth, outer_d, finish, role, regions, oak=None):
    for pa, pb, shape in _segments(regions, *band):
        ref, lo_at, hi_at = _At(shape, zf), _At(shape, pa), _At(shape, pb)
        lo, hi = lo_at.line(d_in), hi_at.line(d_in)
        outer, inner = ref.line(outer_d), ref.line(INNER)
        for i in range(len(lo)):
            if not lo_at.built(i):
                continue
            s, e = _edge_span(ref, i, lo, outer, inner)
            ln = math.dist(lo[i], lo[(i + 1) % len(lo)])
            pieces = _pieces(ref, lo, i, (s, e), shape.cuts.get(i), (pa, pb))
            j = (i + 1) % len(lo)
            ends = FC.flush_ends(outer[i], outer[j], oak, depth) if FC.oak_meets(oak, pa, pb) else None
            if ends is not None:
                pieces = FC.beyond(pieces, *sorted(FC.along(lo, i, q) for q in ends))
                _flush_band(w, (ref, lo_at, hi_at), i, inner, (ends, oak), shape.cuts.get(i), (pa, pb), finish, role)
            for a, b in pieces:
                w.box(role, _frame_box(lo, hi, i, (a + b) / 2 / ln, pa, pb, b - a, depth), finish)


def _flush_band(w, ats, i, inner, reach, cut, band, finish, role):
    """Edge i's slab edge between ends, flush with the outline along the roof's oak (brief 46 item 15), its back face
    out of the oak's reach."""
    ref, lo_at, hi_at = ats
    ends, oak = reach
    lo, hi, face = lo_at.line(FLUSH_IN), hi_at.line(FLUSH_IN), ref.line(0.0)
    j = (i + 1) % len(lo)
    ln = math.dist(lo[i], lo[j])
    clear = FC.back_clear(face[i], face[j], oak, GLASS_IN + SET)
    if clear is None:
        return
    pieces = FC.within(_pieces(ref, lo, i, _edge_span(ref, i, lo, face, inner), cut, band),
                       *sorted(FC.along(lo, i, q) for q in ends))
    for a, b in FC.within(pieces, *sorted(FC.along(lo, i, q) for q in clear)):
        w.box(role, _frame_box(lo, hi, i, (a + b) / 2 / ln, *band, b - a, GLASS_IN + SET), finish)


def _pieces(ref, lo, i, span, cut, band):
    """span (start, end along lo's edge i) less the seat's holes and slot meeting heights band (their u spans on ref's
    glass line, seoul_towers_fill_cuts.gone): the pieces at least MIN_LEG long."""
    pieces = [span]
    if cut is not None:
        g, n = ref.line(GLASS_IN), len(lo)
        ux = TR.unit((lo[(i + 1) % n][0] - lo[i][0], lo[(i + 1) % n][1] - lo[i][1], 0.0))

        def along(u):
            p = G.lerp2(g[i], g[(i + 1) % n], u)
            return (p[0] - lo[i][0]) * ux[0] + (p[1] - lo[i][1]) * ux[1]

        for u0, u1 in FC.gone(*cut, *band):
            d0 = -math.inf if u0 <= 0 else along(u0) - FC.CUT_CLEAR
            d1 = math.inf if u1 >= 1 else along(u1) + FC.CUT_CLEAR
            pieces = [q for a, b in pieces for q in ((a, min(b, d0)), (max(a, d1), b))]
    return [(a, b) for a, b in pieces if b - a >= TR.MIN_LEG]


def _floors(w, tower, p, regions, bands, oak=None):
    w0, w1 = p["window"][W_Z0], p["window"][W_Z1]
    for _, zf in ST.floor_lines(tower):
        lo, hi = ST.floor_extent(zf)
        if not (lo < w1 and hi > w0) or ST.in_band(zf, bands):
            continue
        _floor_band(w, zf, (zf - EDGE, zf + EDGE), SLAB_IN, SLAB_DEPTH, -SLAB_OUT, ST.FIN_SLAB, ROLE["slab"],
                    regions, oak)
        _floor_band(w, zf, (zf - EDGE - SPANDREL + SET, zf - EDGE + SET), SPANDREL_IN, SPANDREL_DEPTH,
                    GLASS_IN - SPANDREL_OUT, ST.FIN_FIN, ROLE["spandrel"], regions)


def _people(w, tower, j, zb, seg, nxt, grid_of):
    """Floor j's people on the segment holding its band's bottom (pa == zb); nxt the shape above the segment."""
    pa, pb, shape = seg
    lo_at, hi_at = _At(shape, pa), _At(shape, pb)
    plo, phi = lo_at.line(DEPTHS["person"]), hi_at.line(DEPTHS["person"])
    n = len(plo)
    (w0, w1), (h0, h1) = PERSON_W, PERSON_H
    for i in range(n):
        if not lo_at.built(i):
            continue
        grid = sorted({0.0, 1.0} | set(grid_of(i)))
        bays = list(zip(grid, grid[1:]))
        picks = ST.person_bays(bays, PEOPLE)
        chord = math.dist(plo[i], plo[(i + 1) % n])
        u = TR.unit((plo[(i + 1) % n][0] - plo[i][0], plo[(i + 1) % n][1] - plo[i][1], 0.0))
        out_n = G.left(lo_at.pts[(i + 1) % n], lo_at.pts[i])
        for q in range(1, PEOPLE + 1):
            lo, hi = bays[picks[q - 1]]
            mates = [r for r in range(1, PEOPLE + 1) if picks[r - 1] == picks[q - 1]]
            c, at = len(mates), mates.index(q) + 1
            seed_n = 2 * ((j * n + i) * PEOPLE + (q - 1))
            width = min(w0 + (w1 - w0) * ST.mix(tower["seed"], seed_n) / ST.HASH_MOD,
                        (hi - lo) * chord / c - 2 * DEPTHS["margin"])
            height = h0 + (h1 - h0) * ST.mix(tower["seed"], seed_n + 1) / ST.HASH_MOD
            frac = lo + (hi - lo) * (at - 0.5) / c
            foot = G.box(G.lerp2(plo[i], plo[(i + 1) % n], frac), u, width, PERSON_DEPTH, out_n)
            ln = math.dist(plo[i], plo[(i + 1) % n])
            span = (frac * ln - width / 2, frac * ln + width / 2)
            if width < TR.MIN_LEG or lo_at.blocked(i, foot) or not _runs_on(tower, lo_at, i, frac, pa + height, pb,
                                                                               nxt) \
                    or _pieces(lo_at, plo, i, span, shape.cuts.get(i), (pa, pa + height)) != [span]:
                w.left["people"] += 1
                continue
            w.box(ROLE["person"], _frame_box(plo, phi, i, frac, pa, pb, width, PERSON_DEPTH, pa + height),
                  ST.FIN_HOOD, ST.CITY["person"])


def _runs_on(tower, at, i, frac, top, seg_top, nxt):
    """A person on edge i reaching top stands where its edge runs on to that height."""
    if top <= seg_top:
        return True
    k, depth = at.edges[i]
    if depth is None or nxt is None:
        return False
    n = len(at.pts)
    fr = _Facet(tower, k, seg_top)
    s = fr.s_of(G.lerp2(at.pts[i], at.pts[(i + 1) % n], frac))
    return abs(nxt.depth_at(k, s) - depth) < SAT_EPS


def _lit(w, tower, p, regions, grids, bands):
    """Each lit floor's panels across the window, and its people on the segment holding the band's bottom."""
    w0, w1 = p["window"][W_Z0], p["window"][W_Z1]
    for j, zf in ST.floor_lines(tower):
        if not ST.is_lit(tower, j, zf, bands):
            continue
        zb, zt = ST.lit_band(zf)
        if not (zb < w1 and zt > w0):
            continue
        segs = _segments(regions, zb, zt)
        for s_i, (pa, pb, shape) in enumerate(segs):
            lo_at, hi_at = _At(shape, pa), _At(shape, pb)
            lo, hi = lo_at.line(DEPTHS["panel"]), hi_at.line(DEPTHS["panel"])
            for i in range(len(lo)):
                if not lo_at.built(i):
                    continue
                frac, width = ST.panel_span(lo, hi, i)
                if i in shape.cuts:
                    _cut_panel(w, (lo_at, lo, hi), i, (frac, width), shape.cuts[i], (pa, pb))
                elif width >= TR.MIN_LEG:
                    w.box(ROLE["lit"], _frame_box(lo, hi, i, frac, pa, pb, width, DEPTHS["panel_t"]), ST.FIN_GLOW,
                          ST.CITY["panel"])
            if pa == zb:
                nxt = segs[s_i + 1][2] if s_i + 1 < len(segs) else None
                piece = next((g for za, zb2, g in grids if za <= pa < zb2), {})
                _people(w, tower, j, zb, (pa, pb, shape), nxt, lambda i, piece=piece: piece.get(i, []))


def _cut_panel(w, lines, i, span, cut, band):
    """A lit panel on edge i (lines (at, lo, hi): its outline's _At and panel lines at the band's ends; span (frac,
    width) the rule's panel_span) less the seat's holes and slot over band; a panel cut counts in left."""
    at, lo, hi = lines
    frac, width = span
    ln = math.dist(lo[i], lo[(i + 1) % len(lo)])
    whole = (frac * ln - width / 2, frac * ln + width / 2)
    got = _pieces(at, lo, i, whole, cut, band)
    if got != [whole] and width >= TR.MIN_LEG:
        w.left["seat_panels"] += 1
    for a, b in got:
        w.box(ROLE["lit"], _frame_box(lo, hi, i, (a + b) / 2 / ln, band[0], band[1], b - a, DEPTHS["panel_t"]),
              ST.FIN_GLOW, ST.CITY["panel"])


def _closures(w, tower, regions, p, bands):
    w0 = p["window"][W_Z0]
    pairs = list(zip(regions, regions[1:]))
    if w0 <= ST.LOBBY_TOP + SAT_EPS:
        pairs = pairs[1:]       # the band below is the lobby's: a recess from it is open below
    for (_, zc, low), (_, _, high) in pairs:
        lo, hi = _At(low, zc), _At(high, zc)
        finish = _glass_finish(zc, bands)
        for region in G.between(hi.line(DEEP), lo.line(GLASS_IN)):      # soffits: the step's roof
            for a, b, c in G.ears(region):
                w.triangle(ROLE["closure"], G.p3(a, zc), G.p3(b, zc), G.p3(c, zc), (a[0], a[1], zc + 1), finish)
        for region in G.between(lo.line(DEEP), hi.line(GLASS_IN)):      # sills: the step's floor
            for a, b, c in G.ears(region):
                w.triangle(ROLE["closure"], G.p3(a, zc), G.p3(b, zc), G.p3(c, zc), (a[0], a[1], zc - 1), finish)


def fill(rows, tower, p, seat=None, bands=(), oak=None):
    """Writes a plan's fill (module docstring), with the roof seat's cuts when seat {row: {edge: (holes, slot)}} is
    given and bands the tower's clear bands; returns the writer (its models and what it left out)."""
    w = _Writer(rows, tower)
    regions = _regions(tower, p, seat)
    grids = []      # [(za, zb, {edge: [mullion fraction]})] per row piece, for the people's bays
    for r, (_, _, shape) in zip(p["rows"], regions[1:-1]):
        zs = levels(tower, r["z0"], r["z1"])
        for za, zb in zip(zs, zs[1:]):
            _glass_row(w, za, zb, shape, bands)
            _edges_row(w, za, zb, shape)
            grids.append((za, zb, _mullions_row(w, tower, za, zb, shape)))
    _floors(w, tower, p, regions, bands, oak)
    _lit(w, tower, p, regions, grids, bands)
    _closures(w, tower, regions, p, bands)
    return w


def plans(ctx, towers, envelopes=None, roof=None):
    import seoul_towers_roof_seat as RS   # lazily: it imports this module at its top level
    envelopes = rig_envelopes(ctx) if envelopes is None else envelopes
    bands = RS.roof_bands(ctx, roof)
    return {t["key"]: p for t in towers
            if not ST.is_kit(t) and (p := plan(t, envelopes, bands.get(t["key"], ()))) is not None}


def add(ctx, rows, towers, envelopes=None, roof=None, bands=None):
    by_key = plans(ctx, towers, envelopes, roof)
    if not by_key:
        return {}
    import seoul_towers_roof_seat as RS   # lazily: it imports this module at its top level
    seats = RS.recess_seats(ctx, towers, by_key, roof)
    windows = {}
    for tower in towers:
        p = by_key.get(tower["key"])
        if p is None:
            continue
        fill(rows, tower, p, seats.get(tower["key"]), [] if bands is None else bands.get(tower["key"], []),
             RS.roof_oak(ctx, tower["key"], roof))
        windows[tower["key"]] = [p["window"]]
    return {KEY_WINDOWS: windows}


def checks(ctx, tables):
    """seoul_towers_facade_recess_checks.checks (loaded here, as it reads this module)."""
    import seoul_towers_facade_recess_checks as RCC   # lazily: it imports this module at its top level
    return RCC.checks(ctx, tables)
