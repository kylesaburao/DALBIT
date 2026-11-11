#!/usr/bin/env python3
"""Each design tower's joint with the stadium drum (brief 42, s4; answers 88, 89, 91, 96, 99, 105 and 106), for s2's
drum opening and s3's rig: the seam, the opening between the exits beside the tower, the tower's drum-side face, the
foot ring's horseshoe and its terrace, and where the entrance arch springs. Pure Python on Ctx(objects, constants)
alone: it never runs section(), ctx.section(), ctx.district() or ctx.plate_openings(). seoul_towers re-exports it.
The suite: python3 studio/context/tests/seoul_towers_loft_test.py.

API (plan studs; "CCW" about ctx.root for chains, counter-clockwise for polygons)
    joint(ctx, name) -> dict: name a tower's English name (NEEDLE, GUST, SKY GATE, as footprints'), its design loft
        placed against the drum (seoul_towers_loft.loft, DESIGN), whatever SOURCE builds; for a kit tower (brief 60:
        its module exists, seoul_towers_kit) its spec's form, the "base" below being its collar's outline at grade
        (seoul_towers_kit.collar_outline, the line that meets the drum):
        J_CENTRE   the placed design centre (x, y) (a kit tower's: seoul_towers_kit.centre)
        J_FACE     the tower's drum-side face: the base ring's points facing the drum between the opening's two end
                   rays (the rays' crossings and the vertices between), CCW
        J_OPENING  {O_HALF: the half-angle (degrees): from the bearing (s2's axis for the tower's pad, the gallery of
                   seoul_towers_loft.PADS[key] in dims.GALLERIES, answer 109) to the nearer exit either side
                   (exit_deg) plus (EXIT_CLEAR / 2 + OPENING_FRAME) / GLAZING_R: the opening runs exit to exit on the
                   drum's axis (answer 91), while the tower, slid round the drum by seoul_towers_loft.pad_slide
                   (answer 112), stands off its middle; O_EDGES: its two edge points on the seam, CCW; O_WIDTH: their
                   distance}
        J_SEAM     s2's seam: the glazing's outer face, the RING_FACETS-gon at vertex radius GLAZING_R + GLAZING_T / 2
        J_CRESCENT the polygon between the seam and the face over the opening's span
        J_GAPS     the face-to-plinth gap along each end ray (the base ring's crossing less the drum's outer line's),
                   uneven on a slid tower
        J_RING     {R_OUTLINE: the foot ring's outline, the horseshoe (the base ring offset out TERRACE_OUT, but not on
                   the drum side, ending PLANTER_W short of the drum's outer line) with the base's drum face between its
                   ends; R_TOP: TERRACE_Z}; a kit tower's: the collar's outline, R_TOP TERRACE_Z (the joint beam under
                   it carries the joint piers)
        J_TERRACE  {T_Z: TERRACE_Z, T_ENDS: per end, CCW, {E_INNER: where the base line meets the end line, E_OUTER:
                   where the horseshoe's outer edge does}}; the end line is the drum's outer line offset PLANTER_W; a
                   kit tower's: T_Z its collar's top, T_ENDS kit_ends'
        J_ARCH     the outer end point at the end nearer the arrival axis (answer 99), for the towers whose pads'
                   galleries s2's arch runs between (seoul_stadium_drum ARCH_FROM, ARCH_TO; the arch springs from those
                   joints' edges), a kit tower's where the arrival side's end ray meets its collar; else None
    kit_ends(ctx, spec, bearing, half) -> [{E_INNER, E_OUTER}]: a kit tower's terrace ends (STUB: on the joint's end
        rays, bearing -half, then +half: the shaft at the collar's top, and the collar, where each ray first meets them.
        The director's answer puts them where the roof's underside over the collar's top first reaches
        seoul_roof_dims.TERRACE_HEADROOM, about 28.4 degrees either side of the bearing; that needs the roof's shell,
        which reads every joint (seoul_stadium.joints_at), so it can't be computed inside joint())
    foot_ring(ctx, base, out=TERRACE_OUT) -> (outline, ends): J_RING's outline and J_TERRACE's ends for a base ring
        (out: the outer face's offset from the base line)
    TERRACE_OUT, PLANTER_W, TERRACE_Z: the foot ring's values, which the lobby step builds from
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_drum as SD  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
from seoul_towers_values import LOBBY_TOP, TOWERS  # noqa: E402

# ---------------------------------------------------------------------------------------------------- the foot ring
TERRACE_OUT = 24.0       # answer 105: the terrace stands 24 studs out from the tower's base line
PLANTER_W = 4.0          # answer 106: it stops a planter's width short of the drum
TERRACE_Z = LOBBY_TOP    # the terrace floor on the ring's roof: the house lobby's double height, storey 3 by
                         # answer 67's 4 m rule (seoul_towers_lift.storey), as answer 104's 3층 TERRACE stop reads

# ---------------------------------------------------------------------------------------------------- names
J_KEY, J_NAME, J_CENTRE, J_FACE, J_OPENING, J_SEAM, J_CRESCENT, J_GAPS = (
    "key", "name", "centre", "face", "opening", "seam", "crescent", "gaps")
J_RING, J_TERRACE, J_ARCH = "ring", "terrace", "arch_spring"
O_HALF, O_EDGES, O_WIDTH = "halfDeg", "edges", "width"
R_OUTLINE, R_TOP = "outline", "topZ"
T_Z, T_ENDS, E_INNER, E_OUTER = "z", "ends", "inner", "outer"
ARCH_GALLERIES = (SD.ARCH_FROM, SD.ARCH_TO)   # s2's arch ran between these galleries' towers (GalleryC, GalleryB)

SYMMETRY_TOL = 1e-6      # degrees: the exits either side of a gallery's axis sit at the same offset (a 30-degree grid)


def _area(poly):
    n = len(poly)
    return sum(poly[k][0] * poly[(k + 1) % n][1] - poly[(k + 1) % n][0] * poly[k][1] for k in range(n)) / 2


def _ccw(poly):
    return list(poly) if _area(poly) > 0 else list(reversed(poly))


def _row(name):
    for row in TOWERS:
        if row[3] == name:
            return row
    raise ValueError(f"seoul_towers_joint: {name} isn't one of {[r[3] for r in TOWERS]}")


def _point(ctx, deg, dist):
    r = math.radians(deg)
    return (ctx.root.x + dist * math.cos(r), ctx.root.y + dist * math.sin(r))


def half_angle(ctx, bearing):
    """Answer 91: from the bearing to the nearer exit on each side, plus the exit's half clear and frame on the glazing
    radius (degrees); the two sides must agree."""
    offsets = [DL.wrap(DL.archive_dir(ctx, dims.exit_deg(n)) - bearing) for n in range(1, len(dims.EXITS) + 1)]
    below, above = -max(o for o in offsets if o < 0), min(o for o in offsets if o > 0)
    if abs(below - above) > SYMMETRY_TOL:
        raise ValueError(f"seoul_towers_joint: the exits sit {below:.3f} and {above:.3f} degrees either side of "
                         f"bearing {bearing:.3f}, not symmetric")
    return above + math.degrees((dims.EXIT_CLEAR / 2 + dims.OPENING_FRAME) / dims.GLAZING_R)


def _near_chain(ctx, base, bearing, half):
    """The base ring's drum-facing points between the end rays: the rays' near crossings and the vertices between."""
    out = []
    for v in base:
        off = DL.wrap(DL.angle_of(ctx, v) - bearing)
        if abs(off) < half:
            near = DL.ray_hits(base, (ctx.root.x, ctx.root.y), DL.angle_of(ctx, v))[0]
            if math.isclose(near, math.hypot(v[0] - ctx.root.x, v[1] - ctx.root.y), abs_tol=TL.PLACE_TOL * 10):
                out.append((off, v))
    ends = [(s * half, _point(ctx, bearing + s * half, DL.ray_hits(base, (ctx.root.x, ctx.root.y),
                                                                    bearing + s * half)[0])) for s in (-1, 1)]
    return [v for _, v in sorted(out + ends)]


def foot_ring(ctx, base, out=TERRACE_OUT):
    """The foot ring's horseshoe outline (CCW) and its two ends [{E_INNER, E_OUTER}] CCW about the root; out: how far
    its outer face stands from the base line (a smaller out gives the outline of a line in from the ring's face)."""
    end_line = DL.offset(DL.outer_line(ctx), PLANTER_W)
    outer = DL.offset(base, out)
    o_out, _ = DL.split(outer, end_line)
    _, b_in = DL.split(base, end_line)
    o_leave, o_enter = o_out[0], o_out[-1]
    b_enter, b_leave = b_in[0], b_in[-1]
    outline = (o_out + DL.between(ctx, end_line, o_enter, b_enter) + b_in
               + DL.between(ctx, end_line, b_leave, o_leave))
    mid = DL.angle_of(ctx, b_in[len(b_in) // 2])
    ends = sorted([{E_INNER: b_enter, E_OUTER: o_enter}, {E_INNER: b_leave, E_OUTER: o_leave}],
                  key=lambda e: DL.wrap(DL.angle_of(ctx, e[E_OUTER]) - mid))
    return _ccw(outline), ends


def _pad_gallery(key):
    """The gallery key (s2's axis) of the archive tower whose bearing key stands on (seoul_towers_loft.PADS)."""
    for row in TOWERS:
        if row[0] == TL.PADS[key]:
            return row[7]
    raise ValueError(f"seoul_towers_joint: {key}'s pad {TL.PADS[key]} isn't one of {[r[0] for r in TOWERS]}")


def _ray_point(ctx, poly, deg):
    """Where the ray from the root at deg first meets poly (its near crossing)."""
    return _point(ctx, deg, DL.ray_hits(poly, (ctx.root.x, ctx.root.y), deg)[0])


def kit_ends(ctx, ts, bearing, half):
    """A kit tower's terrace ends (STUB, module docstring) on the joint's end rays (bearing -half, then +half: CCW
    about the root): E_INNER the shaft's outline at the ledge's floor (the collar's top) on the ray, E_OUTER the
    collar's outline on it."""
    import seoul_towers_kit as KT   # lazily: the kit's values import modules that import this one
    shaft = ts.form.outlines_at(ts.collar[1])
    if len(shaft) != 1:
        raise ValueError(f"seoul_towers_joint: {ts.key} has {len(shaft)} outlines at its collar's top, not one")
    collar = KT.collar_outline(ts)
    return [{E_INNER: _ray_point(ctx, shaft[0], bearing + s * half), E_OUTER: _ray_point(ctx, collar, bearing + s * half)}
            for s in (-1, 1)]


def _kit_joint(ctx, ts, collar, bearing, half):
    """A kit tower's (J_RING, J_TERRACE, arch point): the ring the collar's outline with R_TOP TERRACE_Z, the terrace
    on the collar's top at kit_ends, and the arch's point where the arrival side's end ray meets the collar."""
    if ts.collar is None:
        raise ValueError(f"seoul_towers_joint: {ts.key}'s spec has no collar to meet the drum")
    arrival = DL.archive_dir(ctx, dims.ARRIVAL[1])
    side = min((-1, 1), key=lambda s: abs(DL.wrap(bearing + s * half - arrival)))
    return ({R_OUTLINE: list(collar), R_TOP: TERRACE_Z}, {T_Z: ts.collar[1], T_ENDS: kit_ends(ctx, ts, bearing, half)},
            _ray_point(ctx, collar, bearing + side * half))


def joint(ctx, name):
    import seoul_towers_kit as KT   # lazily: the kit's values import modules that import this one
    key = _row(name)[0]
    gallery = _pad_gallery(key)
    ts = KT.spec(ctx, key)
    if ts is None:
        centre, rings = TL.loft(ctx, key, TL.DESIGN)
        base = rings[0][1]
    else:
        centre, base = KT.centre(ts), list(KT.collar_outline(ts))
    root = (ctx.root.x, ctx.root.y)
    bearing = DL.archive_dir(ctx, dict((g[0], g[1]) for g in dims.GALLERIES)[gallery])
    half = half_angle(ctx, bearing)
    seam, plinth = DL.seam_line(ctx), DL.outer_line(ctx)
    edges = [_point(ctx, bearing + s * half, DL.ray_hits(seam, root, bearing + s * half)[1]) for s in (-1, 1)]
    face = _near_chain(ctx, base, bearing, half)
    gaps = [DL.ray_hits(base, root, bearing + s * half)[0] - DL.ray_hits(plinth, root, bearing + s * half)[1]
            for s in (-1, 1)]
    crescent = _ccw(edges[:1] + DL.between(ctx, seam, edges[0], edges[1]) + edges[1:] + list(reversed(face)))
    if ts is not None:
        ring, terrace, arch = _kit_joint(ctx, ts, base, bearing, half)
        arch = arch if gallery in ARCH_GALLERIES else None
    else:
        outline, ends = foot_ring(ctx, base)
        ring, terrace = {R_OUTLINE: outline, R_TOP: TERRACE_Z}, {T_Z: TERRACE_Z, T_ENDS: ends}
        arch = None
        if gallery in ARCH_GALLERIES:
            arrival = DL.archive_dir(ctx, dims.ARRIVAL[1])
            arch = min((e[E_OUTER] for e in ends), key=lambda p: abs(DL.wrap(DL.angle_of(ctx, p) - arrival)))
    return {J_KEY: key, J_NAME: name, J_CENTRE: centre, J_FACE: face,
            J_OPENING: {O_HALF: half, O_EDGES: edges, O_WIDTH: math.dist(*edges)},
            J_SEAM: seam, J_CRESCENT: crescent, J_GAPS: gaps, J_RING: ring, J_TERRACE: terrace, J_ARCH: arch}
