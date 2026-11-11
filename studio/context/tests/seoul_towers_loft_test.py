#!/usr/bin/env python3
"""The towers' lofts (studio/context/seoul_towers_loft.py) and seoul_towers' footprints on the plan core's real ctx:
the archive source gives today's rings and rafts exactly; every design spec, switched on in this test only, passes
check_lofts and the lobby's inset; GUST's top turns its spec's twist against its base and stops at its share of the
archive top; each design tower sits on its bearing touching the drum's outer line (answer 88); NEEDLE's width law
(answer 95) and SKY GATE's foot, waist and crown (answer 94); footprints gives the design towers' CCW plan polygons
(no gallery) without section(), ctx.section(), ctx.district() or ctx.plate_openings(), each simple and CCW with no edge
inside the drum's outer line; joint() gives the opening, face, gaps, foot ring and arch spring on the same ctx, the foot
ring holding the base envelope at the street and the terrace (a kit tower's joint names no terrace ends, its terrace
at the collar's top, whose storey is Kit's Lifts.TowerFloors.Terrace.storey); answer 109's pads: GUST north of the arrival axis on tower
C's bearing, SKY GATE south on tower B's, GUST's taller step half and SKY GATE's frame side derived from the axis, and
each framing tower's arch spring on its arrival side; answer 112's slide: each front tower PAD_SLIDE round the drum
from where it stands with the slide off, away from the arrival axis, the two equal and opposite, still against the
drum, its joint's opening still exit to exit on the drum's gallery axis with the tower's face inside it and the end
gaps uneven, NEEDLE unmoved, and SKY GATE's west edge
at least ROAD_ROOM further east; for a kit SKY GATE, whose footprint isn't the one answer 112 measured, the T's room
itself (seoul_site.check_road's: the Bamboo Prism's slot and the footprint, each less the setback, half width and
sidewalk, at least 0). NEEDLE's width law and SKY GATE's foot, waist and crown are checked on towers off the kit.
Run from the repo root:
    python3 studio/context/tests/seoul_towers_loft_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import math
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
PLAN = runpy.run_path(str(CONTEXT / "seoul_plan.py"), run_name="notmain")
import seoul_stadium_dims as SDIM  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_drum_line as DL  # noqa: E402
import seoul_towers_joint as TJ  # noqa: E402
import seoul_towers_kit as KT  # noqa: E402
import seoul_towers_layout as TLY  # noqa: E402
import seoul_towers_lift as TLIFT  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402

SITE = runpy.run_path(str(CONTEXT / "seoul_site.py"), run_name="notmain")

TURN_TOL = 0.5          # degrees: GUST's top against its base after FACADE_DIGITS rounding
FOOTPRINT_PARTS = (ST.FOOTPRINT_TOWER, ST.FOOTPRINT_GALLERY)
INFO = "INFO"
GUST, NEEDLE, SKY_GATE = "Gust", "Needle", "SkyGate"
LAW_TOL = 1e-3          # NEEDLE's ring widths against the law, after FACADE_DIGITS rounding (a share of the foot)
HALF_LAW_TOL = 0.01     # the half height's width read off the linear envelope between two rings (a share of the foot)
WIDTH_TOL = 0.01        # studs: SKY GATE's widths against answer 94's after rounding
OPENING_W = 147.0       # studs: answer 91's opening at the seam, as the brief estimates it
OPENING_TOL = 1.0       # studs: that estimate's rounding
SLOT = (10.0, 15.0)     # answer 91: a flat face leaves a 10 to 15 stud slot to the drum at the exits
HULL_TOL = 1e-5         # studs: a point on a footprint's edge, after the hull's rounding to six places
PROFILE_EPS = 1e-12     # a profile's sample against its control values: float rounding only
ON_LINE_TOL = 1e-6      # studs: a terrace end point on the end line
BEARING_TOL = 1e-3      # degrees: a placed centre on its pad's archive bearing, after FACADE_DIGITS rounding
FRAMING = (GUST, SKY_GATE)   # the two towers that frame the arrival (answer 109 swaps their pads)
ROAD_ROOM = 7.7         # studs, answer 112: the room SKY GATE's west edge left short at Hanmadang-gil's T
NAME_EN = {GUST: "GUST", SKY_GATE: "SKY GATE", NEEDLE: "NEEDLE"}   # footprints' and joint's English names
OFFSET_SIDE = 10.0      # studs: the synthetic square offset() moves
OFFSET_D = 1.5          # studs: how far it moves the square's edges
OFFSET_TURN = 37.0      # degrees: the square turned so its split edges' midpoints are collinear only to rounding
OFFSET_TOL = 1e-9       # studs: offset()'s points against the plain square's, float rounding only


def make_ctx():
    objects, constants, _ = PLAN["load_archive"]()
    return PLAN["Ctx"](objects, constants)


def oracle_records(ctx):
    """The archive's rings and centres exactly as tower_records built them before the loft module (the oracle)."""
    out = {}
    for key, _, _, _, mass, _, _, _ in ST.TOWERS:
        rings = []
        for ring in ctx.objects[mass]["geometry"]["rings_m"]:
            z = round(ctx.z(ring[0][2]), ST.FACADE_DIGITS)
            pts = []
            for x, y, _ in ring:
                px, py = ctx.xy(x, y)
                pts.append((round(px, ST.FACADE_DIGITS), round(py, ST.FACADE_DIGITS)))
            rings.append((z, pts))
        base = rings[0][1]
        centre = (round(sum(p[0] for p in base) / len(base), ST.FACADE_DIGITS),
                  round(sum(p[1] for p in base) / len(base), ST.FACADE_DIGITS))
        out[key] = (rings, centre)
    return out


def oracle_raft(ctx, fid):
    g = ctx.objects[fid]["geometry"]
    x, y = ctx.xy(g["center"][0], g["center"][1])
    return (x, y), tuple(ctx.studs(s) for s in g["size"]), ctx.yaw(g["rotation_z_deg"])


def check_archive(ctx, report):
    oracle = oracle_records(ctx)
    for t, row in zip(ST.tower_records(ctx, sources=dict.fromkeys(TL.SOURCE, TL.ARCHIVE)), ST.TOWERS):
        rings, centre = oracle[t["key"]]
        report(repr(t["rings"]) == repr(rings) and repr(TL.archive_rings(ctx, row[4])) == repr(rings),
               f"{t['key']}: archive rings equal the oracle's byte for byte ({len(rings)} rings)")
        report(t["centre"] == centre and t["source"] == TL.ARCHIVE, f"{t['key']}: centre {t['centre']}, archive")
        got = TL.foundation_box(ctx, t["key"], t["rings"], t["source"])
        report(repr(got) == repr(oracle_raft(ctx, row[5])), f"{t['key']}: the archive raft unchanged {got}")


def check_design(ctx, report):
    towers = ST.tower_records(ctx, sources={k: TL.DESIGN for k in TL.SOURCE})
    for passed, msg in ST.check_lofts(ctx, towers):
        if INFO not in msg:
            report(passed, f"design {msg}")
    for t in (t for t in towers if not ST.is_kit(t)):   # a kit tower's form is seoul_towers_kit_test's
        insets = [TLY.inset(TLY.ccw(pts), TLY.GLASS_IN) for _, pts in t["rings"]]
        report(all(TL.convex_ccw(p) for p in insets), f"{t['key']} design: every ring's glass line (the lobby's "
                                                       f"inset) stays strictly convex")
        report(t["sides"] == TL.DESIGN_SPECS[t["key"]]["sides"], f"{t['key']} design: {t['sides']} sides")
    gust = next(t for t in towers if t["key"] == GUST)
    if ST.is_kit(gust):
        return
    (_, base), (_, top) = gust["rings"][0], gust["rings"][-1]
    cb, ct = TL.vertex_mean(base), TL.vertex_mean(top)
    turn = math.degrees(math.atan2(top[0][1] - ct[1], top[0][0] - ct[0])
                        - math.atan2(base[0][1] - cb[1], base[0][0] - cb[0]))
    turn = (turn + 180) % 360 - 180
    want = TL.DESIGN_SPECS[GUST]["twist"]
    report(abs(turn - want) <= TURN_TOL, f"Gust design: the top ring turns {turn:.2f} degrees against the base "
                                         f"(spec {want})")


def _design_towers(ctx):
    return {t["key"]: t for t in ST.tower_records(ctx, sources={k: TL.DESIGN for k in TL.SOURCE})}


def _width(poly, yaw, centre):
    u0, u1, v0, v1 = TL._extent(poly, yaw, centre)
    return u1 - u0, v1 - v0, (u0, u1)


def check_placed(ctx, report):
    """Each design tower's base clears the drum's outer line by SET and touches it (answer 88), and along its bearing
    stands at least SET past the drum's outer line there (a vertex on the unslid bearing, a facet once slid)."""
    root = (ctx.root.x, ctx.root.y)
    drum = DL.outer_line(ctx)
    for t in (t for t in _design_towers(ctx).values() if not ST.is_kit(t)):   # a kit tower's collar meets the drum
        bearing = DL.angle_of(ctx, t["centre"])
        along = DL.ray_hits(t["rings"][0][1], root, bearing)[0] - DL.ray_hits(drum, root, bearing)[1]
        least = DL.clearance(t["rings"][0][1], drum)
        report(abs(least - ST.SET) <= ST.TOUCH_TOL and along >= ST.SET - ST.TOUCH_TOL,
               f"{t['key']} design: the base clears the drum's outer line by {least:.4f} (SET {ST.SET}), "
               f"{along:.4f} along its bearing")


def check_shapes(ctx, report):
    towers = _design_towers(ctx)
    check_needle_shape(ctx, towers[NEEDLE], report)
    check_sky_gate_shape(ctx, towers[SKY_GATE], report)
    gust = towers[GUST]
    if ST.is_kit(gust):   # GUST's kit form has its own top (seoul_tower_gust)
        return
    archive_top = TL.record_base(ctx, GUST)["rings"][-1][0]
    report(abs(gust["top"] - archive_top * TL.GUST_TOP_SHARE) <= ST.TOP_TOL,
           f"Gust design: top {gust['top']}, {gust['top'] / archive_top:.3f} of the archive's {archive_top}")


def check_needle_shape(ctx, needle, report):
    """NEEDLE's design loft: its width law (answer 95) and its top at z800."""
    if ST.is_kit(needle):   # NEEDLE's kit form has its own taper (seoul_tower_needle; seoul_towers_kit_test)
        return
    spec = TL.DESIGN_SPECS[NEEDLE]
    yaw = TL.design_axes(ctx, TL.record_base(ctx, NEEDLE), spec)
    z800 = ctx.z(TL.NEEDLE_SKY_M)
    foot = _width(needle["rings"][0][1], yaw, needle["centre"])[1]

    def law(z):
        return 1 - TL.NEEDLE_DROP * (z / z800) ** TL.NEEDLE_POWER

    worst = max(abs(_width(pts, yaw, needle["centre"])[1] / foot - law(z)) for z, pts in needle["rings"])
    report(worst <= LAW_TOL and needle["top"] == round(z800, ST.FACADE_DIGITS),
           f"Needle design: every ring's width on the law within {worst:.5f}, top z {needle['top']} (z800)")
    half = _width(ST.envelope(needle, z800 / 2), yaw, needle["centre"])[1] / foot
    report(abs(half - law(z800 / 2)) <= HALF_LAW_TOL and abs(law(0) - 1) < LAW_TOL,
           f"Needle design: width 1.0 at z 0, {half:.3f} at z800 / 2 (the law {law(z800 / 2):.3f}), "
           f"{law(z800):.3f} at z800")


def check_sky_gate_shape(ctx, sky, report):
    """SKY GATE's design loft: its foot, waist and crown widths (answer 94) and the stadium face's recession."""
    if ST.is_kit(sky):   # SKY GATE's kit form has no loft waist ring (seoul_tower_skygate; seoul_towers_kit_test)
        return
    yaw = TL.design_axes(ctx, TL.record_base(ctx, SKY_GATE), TL.DESIGN_SPECS[SKY_GATE])
    rings = dict(sky["rings"])
    z_waist = round(sky["top"] * TL.SKY_GATE_WAIST_H, ST.FACADE_DIGITS)
    got = [_width(rings[z], yaw, sky["centre"]) for z in (0.0, z_waist, sky["top"])]
    want = (TL.SKY_GATE_FOOT, TL.SKY_GATE_WAIST, TL.SKY_GATE_CROWN)
    report(all(abs(g[0] - w) <= WIDTH_TOL and abs(g[1] - w) <= WIDTH_TOL for g, w in zip(got, want)),
           f"SkyGate design: depth and width {[(round(g[0], 2), round(g[1], 2)) for g in got]} at the foot, two "
           f"thirds and crown (answer 94: {want})")
    (u0f, u1f), (u0w, u1w) = got[0][2], got[1][2]
    report(u1f - u1w > u0w - u0f > 0, f"SkyGate design: the stadium face (+u) recedes {u1f - u1w:.1f} to the waist, "
                                      f"the far face {u0w - u0f:.1f}")


def _line_dist(poly, p):
    n = len(poly)
    best = math.inf
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        ex, ey = b[0] - a[0], b[1] - a[1]
        t = max(0.0, min(1.0, ((p[0] - a[0]) * ex + (p[1] - a[1]) * ey) / (ex * ex + ey * ey)))
        best = min(best, math.hypot(p[0] - a[0] - t * ex, p[1] - a[1] - t * ey))
    return best


def check_joint(report):
    ctx = refusing_ctx()
    end_line = DL.offset(DL.outer_line(ctx), TJ.PLANTER_W)
    collar_top = ctx.studs(SDIM.DRUM_TOP)   # the collar's top is the drum's (brief 60's later answers)
    for _, _, _, name, _, _, _, gallery in ST.TOWERS:
        j = ST.joint(ctx, name)
        op = j[TJ.J_OPENING]
        gaps = j[TJ.J_GAPS]
        report(abs(op[TJ.O_WIDTH] - OPENING_W) <= OPENING_TOL and min(gaps) > 0,
               f"{name} joint: opening {op[TJ.O_WIDTH]:.2f} at the seam (half {op[TJ.O_HALF]:.3f} degrees), end gaps "
               f"{gaps[0]:.2f} and {gaps[1]:.2f}")
        report(TL.area(j[TJ.J_CRESCENT]) > 0 and TL.area(j[TJ.J_RING][TJ.R_OUTLINE]) > 0
               and j[TJ.J_CENTRE] == _design_towers(ctx)[j[TJ.J_KEY]]["centre"],
               f"{name} joint: crescent and foot ring CCW, the placed centre {j[TJ.J_CENTRE]}")
        terrace = j[TJ.J_TERRACE]
        if TJ.T_ENDS not in terrace:   # a kit tower: its ledge's ends are the terrace module's
            report(terrace[TJ.T_Z] == KT.spec(ctx, j[TJ.J_KEY]).collar[1] and j[TJ.J_RING][TJ.R_TOP] == TJ.TERRACE_Z,
                   f"{name} joint: no terrace ends (the terrace module's), the terrace at the collar's top z "
                   f"{terrace[TJ.T_Z]}, the ring's top z {j[TJ.J_RING][TJ.R_TOP]}")
        else:
            ends = terrace[TJ.T_ENDS]
            off = max(_line_dist(end_line, e[k]) for e in ends for k in (TJ.E_INNER, TJ.E_OUTER))
            report(len(ends) == 2 and off <= ON_LINE_TOL and j[TJ.J_RING][TJ.R_TOP] == TJ.TERRACE_Z,
                   f"{name} joint: both terrace ends on the end line (within {off:.2e}), top z {TJ.TERRACE_Z}")
        arch = j[TJ.J_ARCH]
        wants_arch = gallery in TJ.ARCH_GALLERIES
        report((arch is not None) == wants_arch, f"{name} joint: arch spring {arch}")
    report(TLIFT.storey(collar_top) == TLIFT.TERRACE_STOREY,
           f"the terrace at the collar's top z {collar_top} is storey {TLIFT.storey(collar_top)} (Kit's "
           f"Lifts.TowerFloors.Terrace.storey {TLIFT.TERRACE_STOREY})")
    gust = ST.joint(ctx, ST.TOWERS[1][3])[TJ.J_GAPS]
    report(SLOT[0] <= min(gust) <= SLOT[1], f"GUST joint: its flat face leaves {min(gust):.2f} at the exits "
                                            f"(answer 91: {SLOT[0]:g} to {SLOT[1]:g})")


def _square(turn_deg):
    c, s = math.cos(math.radians(turn_deg)), math.sin(math.radians(turn_deg))
    return [(x * c - y * s, x * s + y * c) for x, y in ((0.0, 0.0), (OFFSET_SIDE, 0.0), (OFFSET_SIDE, OFFSET_SIDE),
                                                        (0.0, OFFSET_SIDE))]


def _with_midpoints(poly):
    """poly with each edge halved, as seoul_towers_kit.rings splits a ring's edges: every other vertex collinear."""
    n = len(poly)
    return [p for k in range(n) for p in (poly[k], tuple((poly[k][i] + poly[(k + 1) % n][i]) / 2 for i in (0, 1)))]


def check_offset(report):
    """offset() on a ring with collinear vertices (SKY GATE's grade ring, split to its tower's point count): one point
    per vertex, the corners the plain polygon's mitres and each split point moved d along its edge's normal, where the
    mitre's parallel edges divided by zero; a repeated point or a doubled-back edge is a ValueError."""
    for turn in (0.0, OFFSET_TURN):
        plain = _square(turn)
        split = _with_midpoints(plain)
        for d in (OFFSET_D, -OFFSET_D):
            want = _with_midpoints(DL.offset(plain, d))
            got = DL.offset(split, d)
            err = max(math.dist(a, b) for a, b in zip(got, want)) if len(got) == len(want) else math.inf
            report(err <= OFFSET_TOL, f"offset: a square turned {turn} with collinear midpoints, d {d}: "
                                      f"{len(got)} points for {len(split)}, off the mitred square's by {err:.2e}")
    for name, poly in (("a repeated point", [plain[0]] + plain), ("a doubled-back edge", plain[:2] + [plain[0]])):
        try:
            DL.offset(poly, OFFSET_D)
            raised = False
        except ValueError:
            raised = True
        report(raised, f"offset: {name} is a ValueError")


def check_profiles(report):
    hollow = TL.DESIGN_SPECS["SkyGate"]["faces"][TL.PU]
    lo, hi = min(v for _, v in hollow), max(v for _, v in hollow)
    samples = [TL.monotone(hollow, i / 100) for i in range(101)]
    report(all(lo - PROFILE_EPS <= v <= hi + PROFILE_EPS for v in samples),
           f"monotone: SKY GATE's hollow face stays within {lo} to {hi}")
    sides = 12
    regular = [(math.cos(2 * math.pi * k / sides), math.sin(2 * math.pi * k / sides)) for k in range(sides)]
    report(TL.principal_yaw(regular) is None, "principal_yaw: a regular polygon has no long axis")


def refusing_ctx():
    ctx = make_ctx()

    def refuse(*_):
        raise RuntimeError("a section-time ctx method was called")

    ctx.section = ctx.district = ctx.plate_openings = refuse
    return ctx


def check_footprints(report):
    ctx = refusing_ctx()
    got = ST.footprints(ctx)
    names = [t[3] for t in ST.TOWERS]
    report(ST.FOOTPRINT_SOURCE == TL.DESIGN and sorted((f["name"], f["part"]) for f in got)
           == sorted((n, ST.FOOTPRINT_TOWER) for n in names),
           f"footprints: {len(got)} polygons, one design tower part per tower and no gallery, without section()")
    report(all(ST.simple_ccw(f["points"]) for f in got), "footprints: every polygon simple and CCW")
    for passed, msg in ST.check_drum_clear(ctx):
        report(passed, f"footprints: {msg}")
    for t in _design_towers(ctx).values():
        poly = next(f["points"] for f in got if f["name"] == t["nameEn"])
        ring = list(KT.collar_outline(t[ST.KIT])) if ST.is_kit(t) else TJ.foot_ring(ctx, t["rings"][0][1])[0]
        report(all(_covers(poly, p) for p in t["rings"][0][1] + ring),
               f"{t['nameEn']}: the tower polygon holds the base and the foot ring (a kit tower's collar)")
    archive = ST.footprints(ctx, sources={k: TL.ARCHIVE for k in TL.SOURCE})
    report(sorted((f["name"], f["part"]) for f in archive) == sorted((n, p) for n in names for p in FOOTPRINT_PARTS),
           f"footprints (archive sources): {len(archive)} polygons, a tower and a gallery per tower")
    reach = ST.reach(ctx)
    report(sorted(reach) == sorted(names) and all(v > 0 for v in reach.values()), f"reach: {reach}")


def _covers(poly, p):
    """p inside a simple polygon (even-odd) or within HULL_TOL of its boundary."""
    n = len(poly)
    if min(_line_dist([poly[k], poly[(k + 1) % n]], p) for k in range(n)) <= HULL_TOL:
        return True
    odd = False
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        if (a[1] > p[1]) != (b[1] > p[1]) and p[0] < a[0] + (p[1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1]):
            odd = not odd
    return odd


def check_ring_holds_base(report):
    """s2 checks its stadium parts against the ring outline plus the crescent: the outline holds the base envelope at
    the street and at the ring's top (every vertex covered, no edge crossing the outline)."""
    ctx = refusing_ctx()
    for t in _design_towers(ctx).values():
        outline = ST.joint(ctx, t["nameEn"])[TJ.J_RING][TJ.R_OUTLINE]
        n = len(outline)
        for z in (0.0, TJ.TERRACE_Z):
            env = ST.envelope(t, z)
            m = len(env)
            loose = [p for p in env if not _covers(outline, p)]
            crossing = [k for k in range(m) for j in range(n)
                        if ST.segments_cross(env[k], env[(k + 1) % m], outline[j], outline[(j + 1) % n])]
            report(not loose and not crossing, f"{t['nameEn']} joint: the ring outline holds the base envelope at z "
                                               f"{z} ({len(loose)} vertices out, {len(crossing)} edges crossing)")


def check_pads(report):
    """Answer 109: GUST on tower C's bearing north of the arrival axis, SKY GATE on tower B's south of it, NEEDLE on
    its own; the crown sides from the axis; each framing tower's arch spring on its arrival side."""
    ctx = refusing_ctx()
    towers = _design_towers(ctx)
    root = (ctx.root.x, ctx.root.y)
    arrival = DL.archive_dir(ctx, SDIM.ARRIVAL[1])
    letters = {row[0]: row[1] for row in ST.TOWERS}
    for key, t in towers.items():
        if ST.is_kit(t):   # a kit tower's placement (place_on_pad at its collar's radius) is seoul_towers_kit_test's
            continue
        pad = TL.PADS[key]
        off = abs(DL.wrap(DL.angle_of(ctx, t["centre"]) - DL.angle_of(ctx, TL.pad_centre(ctx, key))))
        report(off <= BEARING_TOL and t["sourceId"] == next(r[4] for r in ST.TOWERS if r[0] == key),
               f"{key} design: on {pad}'s (tower {letters[pad]}'s) bearing, slid {TL.pad_slide(ctx, key):.4f} degrees "
               f"(answer 112), within {off:.2e} degrees, its own source {t['sourceId']}")
    side = {key: math.sin(math.radians(DL.angle_of(ctx, towers[key]["centre"]) - arrival)) for key in FRAMING}
    north = DL.angle_of(ctx, (root[0], root[1] + 1)) - arrival
    report(side[GUST] * math.sin(math.radians(north)) > 0 > side[SKY_GATE] * math.sin(math.radians(north))
           and towers[GUST]["centre"][1] > root[1] > towers[SKY_GATE]["centre"][1],
           f"pads: GUST {towers[GUST]['centre']} north of the arrival axis (y {root[1]}), SKY GATE "
           f"{towers[SKY_GATE]['centre']} south")
    spec = TL.DESIGN_SPECS[GUST]
    tall = TL.axis_side(ctx, GUST, spec["step_tall"])
    along = TL.axis_side(ctx, GUST, spec["step_line"])
    gc = towers[GUST]["centre"]
    out = (gc[0] - root[0], gc[1] - root[1])
    report(spec["step_tall"] == TL.AWAY_FROM_AXIS and tall[1] > 0 and tall[0] * out[0] + tall[1] * out[1] > 0
           and abs(tall[0] * along[0] + tall[1] * along[1]) < BEARING_TOL,
           f"Gust: the taller step half lies {tall} from its centre, away from the axis (north)")
    frame = TL.axis_side(ctx, SKY_GATE, TL.DESIGN_SPECS[SKY_GATE]["frame_side"])
    report(TL.DESIGN_SPECS[SKY_GATE]["frame_side"] == TL.TOWARD_AXIS and frame[1] > 0,
           f"SkyGate: the frame opens {frame}, toward the axis (north)")
    try:
        TL.axis_side(ctx, NEEDLE, TL.AWAY_FROM_AXIS)
        report(False, "Needle: on the axis, axis_side should raise")
    except ValueError:
        report(True, "Needle: on the axis, it has no side")
    for key in FRAMING:
        j = ST.joint(ctx, towers[key]["nameEn"])
        terrace = j[TJ.J_TERRACE]
        if TJ.T_ENDS in terrace:
            ends = [e[TJ.E_OUTER] for e in terrace[TJ.T_ENDS]]
        else:   # a kit tower: the arch springs on an end ray, so test against the opening's edges (on the rays)
            ends = [e for e in j[TJ.J_OPENING][TJ.O_EDGES]
                    if abs(DL.wrap(DL.angle_of(ctx, e) - DL.angle_of(ctx, j[TJ.J_ARCH]))) > BEARING_TOL]
            ends.append(j[TJ.J_ARCH])
        far = [e for e in ends if e != j[TJ.J_ARCH]]
        gap = abs(DL.wrap(DL.angle_of(ctx, j[TJ.J_ARCH]) - arrival))
        report(len(far) == 1 and gap < abs(DL.wrap(DL.angle_of(ctx, far[0]) - arrival)),
               f"{key} joint: the arch springs at {j[TJ.J_ARCH]}, the end on the arrival side ({gap:.2f} "
               f"degrees from it)")
        mid = DL.wrap(sum(DL.angle_of(ctx, e) for e in j[TJ.J_OPENING][TJ.O_EDGES]) / 2)
        axis = _gallery_axis(ctx, key)
        report(abs(DL.wrap(mid - axis)) <= BEARING_TOL,
               f"{key} joint: the opening centred on its pad's gallery axis {axis:.3f} ({mid:.3f} degrees)")


def _gallery_axis(ctx, key):
    """The drum's axis (degrees) of the gallery of key's pad (seoul_towers_loft.PADS), where its opening centres."""
    gallery = next(r[7] for r in ST.TOWERS if r[0] == TL.PADS[key])
    return DL.archive_dir(ctx, dict((g[0], g[1]) for g in SDIM.GALLERIES)[gallery])


def _exit_reach(ctx, bearing):
    """Degrees either side of bearing an opening must reach to take in the nearest exit on that side (its clear and
    frame on the glazing radius): (below, above)."""
    clear = math.degrees((SDIM.EXIT_CLEAR / 2 + SDIM.OPENING_FRAME) / SDIM.GLAZING_R)
    offsets = [DL.wrap(DL.archive_dir(ctx, SDIM.exit_deg(n)) - bearing) for n in range(1, len(SDIM.EXITS) + 1)]
    return -max(o for o in offsets if o < 0) + clear, min(o for o in offsets if o > 0) + clear


def _unslid(ctx):
    """The design towers, footprints and joint openings with answer 112's slide off."""
    slide = TL.PAD_SLIDE
    TL.PAD_SLIDE = 0.0
    try:
        towers = _design_towers(ctx)
        prints = {f["name"]: f["points"] for f in ST.footprints(ctx) if f["part"] == ST.FOOTPRINT_TOWER}
    finally:
        TL.PAD_SLIDE = slide
    return towers, prints


def _off_axis(ctx, p, arrival):
    """p's signed distance from the arrival axis through ctx.root (left of the arrival direction positive)."""
    a = math.radians(arrival)
    return math.cos(a) * (p[1] - ctx.root.y) - math.sin(a) * (p[0] - ctx.root.x)


def check_slide(report):
    """Answer 112: GUST and SKY GATE slide PAD_SLIDE round the drum away from the arrival axis, equal and opposite,
    still against the drum; NEEDLE stays; SKY GATE's west edge moves at least ROAD_ROOM east; the openings follow."""
    ctx = refusing_ctx()
    slid, prints = _design_towers(ctx), {f["name"]: f["points"] for f in ST.footprints(ctx)
                                          if f["part"] == ST.FOOTPRINT_TOWER}
    unslid, unslid_prints = _unslid(ctx)
    arrival = DL.archive_dir(ctx, SDIM.ARRIVAL[1])
    root = (ctx.root.x, ctx.root.y)
    arcs = {}
    for key in FRAMING:
        c0, c1 = unslid[key]["centre"], slid[key]["centre"]
        r0 = math.dist(c0, root)
        arcs[key] = r0 * math.radians(DL.wrap(DL.angle_of(ctx, c1) - DL.angle_of(ctx, c0)))
        o0, o1 = _off_axis(ctx, c0, arrival), _off_axis(ctx, c1, arrival)
        report(abs(abs(arcs[key]) - TL.PAD_SLIDE) <= r0 * math.radians(BEARING_TOL) and o0 * o1 > 0
               and abs(o1) > abs(o0), f"{key} slide: {arcs[key]:.4f} studs round the drum on its unslid radius "
                                      f"{r0:.3f} (PAD_SLIDE {TL.PAD_SLIDE}), from {c0} to {c1}, "
                                      f"{abs(o1) - abs(o0):.3f} further from the arrival axis")
        if not ST.is_kit(slid[key]):   # a kit tower's collar meets the drum (seoul_towers_kit_test)
            least = DL.clearance(slid[key]["rings"][0][1], DL.outer_line(ctx))
            report(abs(least - ST.SET) <= ST.TOUCH_TOL, f"{key} slide: still against the drum, clear by {least:.4f} "
                                                        f"(SET {ST.SET})")
        j = ST.joint(ctx, NAME_EN[key])
        half, axis, face = j[TJ.J_OPENING][TJ.O_HALF], _gallery_axis(ctx, key), j[TJ.J_FACE]
        reach = _exit_reach(ctx, axis)
        offs = [DL.wrap(DL.angle_of(ctx, p) - axis) for p in face]
        report(all(abs(half - r) <= BEARING_TOL for r in reach)
               and all(abs(o) <= half + BEARING_TOL for o in offs)
               and abs(offs[0] + half) <= BEARING_TOL and abs(offs[-1] - half) <= BEARING_TOL,
               f"{key} slide: the opening runs exit to exit, {half:.3f} degrees either side of the gallery axis "
               f"{axis:.3f} ({reach[0]:.3f} and {reach[1]:.3f}), the tower's face spanning it inside; end gaps "
               f"{j[TJ.J_GAPS][0]:.2f} and {j[TJ.J_GAPS][1]:.2f}")
    report(arcs[GUST] * arcs[SKY_GATE] < 0 and abs(arcs[GUST] + arcs[SKY_GATE]) <= 2 * ST.TOUCH_TOL,
           f"slide: GUST {arcs[GUST]:.4f} and SKY GATE {arcs[SKY_GATE]:.4f} studs, equal and opposite about the axis")
    report(slid[NEEDLE]["centre"] == unslid[NEEDLE]["centre"] and TL.pad_slide(ctx, NEEDLE) == 0.0,
           f"Needle slide: none, centre {slid[NEEDLE]['centre']}")
    west = {k: min(p[0] for p in v[NAME_EN[SKY_GATE]]) for k, v in (("slid", prints), ("unslid", unslid_prints))}
    if ST.is_kit(slid[SKY_GATE]):   # the kit footprint isn't the one answer 112 measured: the T's room itself
        check_road_room(report)
    else:
        report(west["slid"] - west["unslid"] >= ROAD_ROOM,
               f"SKY GATE's west edge x {west['unslid']:.2f} -> {west['slid']:.2f}, "
               f"{west['slid'] - west['unslid']:.2f} east (answer 112: at least {ROAD_ROOM})")
    gap = {k: min(p[1] for p in v[NAME_EN[GUST]]) - max(p[1] for p in v[NAME_EN[SKY_GATE]])
           for k, v in (("slid", prints), ("unslid", unslid_prints))}
    report(True, f"{INFO} slide: GUST's south edge less SKY GATE's north edge {gap['unslid']:.2f} -> {gap['slid']:.2f}")


def check_road_room(report):
    """Answer 112's room at Hanmadang-gil's T, as the site's own check reads it (seoul_site.check_road): between the
    Bamboo Prism's slot and the south tower's footprint (SKY GATE's, slid), each less the setback, the road's half
    width and its sidewalk (the district's SITE_PROFILE), at least 0."""
    ctx = make_ctx()
    profile = ctx.district()["SITE_PROFILE"]
    reach = profile["setback"] + profile["half"] + profile["sidewalk"]
    prism = SITE["tower_slot"](SITE["BAMBOO_PRISM"])[2]
    south = SITE["footprint_bounds"](ctx, SITE["south_tower"](ctx))[0]
    room = (south - reach) - (prism + reach)
    report(room >= 0, f"SKY GATE (a kit tower): the T's room between the {SITE['BAMBOO_PRISM']} slot (east x "
                      f"{prism:.2f}) and its footprint (west x {south:.2f}), each less the setback, half width and "
                      f"sidewalk ({reach:g}): {room:.2f} (answer 112: at least 0)")


def main():
    fails = []

    def report(passed, msg):
        print(("PASS " if passed else "FAIL ") + msg)
        if not passed:
            fails.append(msg)

    check_offset(report)
    ctx = make_ctx()
    check_archive(ctx, report)
    check_design(ctx, report)
    check_placed(ctx, report)
    check_shapes(ctx, report)
    check_profiles(report)
    check_footprints(report)
    check_joint(report)
    check_ring_holds_base(report)
    check_pads(report)
    check_slide(report)
    print("ALL PASS" if not fails else f"{len(fails)} FAILED")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
