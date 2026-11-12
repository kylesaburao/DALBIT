#!/usr/bin/env python3
"""Offline test of studio/context/seoul_roof.py (the stadium roof's facade) on the real archive through seoul_plan's
ctx, with s4's towers (seoul_towers_roof_seat.face_band): the published functions' shapes
(roof_springs, roof_edge, roof_return, roof_envelopes, spine_curves, dry_zone and client), the arrival mouth mirrored
about the entry axis and its level return to J (no crease past the worst the roof had at its springs; the outline
window eased across E's corner and bridged across J's beak, open everywhere inside the outline), the return's
root spring at J, the springs' stable order, the springs
and spines read without s3's rig functions, the section's built tables (parts and their Lowest), and the roof's checks
(seoul_roof_fit's and every module's) all passing on them with the Production section's tables.
Run from the repo root: python3 studio/context/tests/seoul_roof_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last; a check failure roof_accepted lists for
this suite prints ACCEPTED instead and isn't counted.
"""
from __future__ import annotations

import math
import os
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)
import seoul_roof as roof  # noqa: E402
import seoul_roof_dims as dims  # noqa: E402
import seoul_roof_edges as edges  # noqa: E402
import seoul_roof_envelopes as envelopes  # noqa: E402
import seoul_roof_fit as fit  # noqa: E402
import seoul_roof_geom as geom  # noqa: E402
import seoul_roof_pieces as roof_pieces  # noqa: E402
import seoul_roof_window as window  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium as stadium  # noqa: E402
import roof_accepted  # noqa: E402

TOWER_KEYS = ("Needle", "Gust", "SkyGate")   # s4's keys, in the shell's order (spine bearings 0, 120, 240 in plan)
ROLES = (roof.ROLE_SPINE, roof.ROLE_EDGE_L, roof.ROLE_EDGE_R)
SPRING_KEYS = {roof.K_TOWER, roof.K_ROLE, roof.K_POINT, roof.K_DIR, roof.K_SECTION}
ENVELOPE_KEYS = {roof.E_ID, roof.E_ROLE, roof.E_C, roof.E_S, roof.E_YAW}
ENVELOPE_ROLES = {roof.ENV_SPINE, roof.ENV_MOUTH, roof.ENV_TOWER_EDGE, roof.ENV_SHELL}
TOL = 1e-6
PRODUCTION, ROOF = "Production", "Roof"   # seoul_plan.SECTIONS' keys
RETURN_KEYS = {roof.K_TOWER, roof.K_POINTS, roof.K_SECTION}
SYM_SAMPLES = 24          # bearings either side of the entry axis the mirror is checked on
CREASE_SHARES = (0.25, 0.5, 0.75, 1.0, 1.5, 2.0)   # shares of dims.OUTLINE_BAND in from the outline a crease is read at
CREASE_DELTA = 0.5        # studs of arc either side of a ray a crease is measured over
STEP_RAYS = 24            # rays across the tower edge's step J lands on, end to end, its crease is read on
EASE_SHARE = 0.01         # across E's ray the eased window's slope turns by at most this share of R's slope turn
                          # (across J's ray a band in, where the bridge has taken over from R)
OPEN_STEPS = 16           # bearings across J's bridge and depths over the outline band the window is read open at

failures = []


def check(ok, what):
    if not ok:
        failures.append(what)
        print("FAIL " + what)


def make_ctx():
    plan = runpy.run_path(os.path.join(CONTEXT, "seoul_plan.py"), run_name="notmain")
    objects, constants, _ = plan["load_archive"]()
    return plan["Ctx"](objects, constants)


def test_springs(ctx):
    springs = roof.roof_springs(ctx)
    check(len(springs) == 3 * len(TOWER_KEYS), "nine springs (%d)" % len(springs))
    order = [(r[roof.K_TOWER], r[roof.K_ROLE]) for r in springs]
    check(order == [(t, role) for t in TOWER_KEYS for role in ROLES], "the springs' stable order: %s" % order)
    for r in springs:
        check(set(r) == SPRING_KEYS, "a spring's keys: %s" % sorted(r))
        check(len(r[roof.K_POINT]) == 3 and len(r[roof.K_DIR]) == 2 and len(r[roof.K_SECTION]) == 2,
              "a spring's point, dir and section sizes")
        check(abs(math.hypot(*r[roof.K_DIR]) - 1.0) < TOL, "a spring's dir is a unit vector")
        check(min(r[roof.K_SECTION]) > 0, "a spring's section is positive")
        out = (r[roof.K_POINT][0] - ctx.root.x, r[roof.K_POINT][1] - ctx.root.y)
        if r[roof.K_ROLE] == roof.ROLE_SPINE:
            check(r[roof.K_DIR][0] * out[0] + r[roof.K_DIR][1] * out[1] < 0, "a spine's dir points at the stage")
    ins = roof.inputs(ctx)
    faces = {(f.tower, f.role): f for f in edges.end_frames(ins.shell, dims)}
    root = roof.return_spring(ins)
    for r in springs:
        if r[roof.K_ROLE] == roof.ROLE_SPINE:
            continue
        f = faces.get((r[roof.K_TOWER], r[roof.K_ROLE]))
        check(f is not None, "%s %s has an edge beam end" % (r[roof.K_TOWER], r[roof.K_ROLE]))
        if f is None:
            continue
        p, d = r[roof.K_POINT], r[roof.K_DIR]
        on_member = (r[roof.K_TOWER], r[roof.K_ROLE]) == (root[roof.K_TOWER], root[roof.K_ROLE])
        slot = 0.0 if on_member else ins.slot_w   # a spring landing on a member stands on its end plate (answer 142)
        end = (p[0] + d[0] * slot, p[1] + d[1] * slot, p[2])
        check(math.dist(end, f.face) < TOL and math.dist(d, f.dir) < TOL,
              "%s %s's spring plus %g along dir is its edge beam's end face" % (r[roof.K_TOWER], r[roof.K_ROLE], slot))
    test_face_springs(ctx, ins, springs)


def test_face_springs(ctx, ins, springs):
    """Every spine spring, SKY GATE's too (brief 43 answer 10), at spring_z on its tower's face: its end plate on the
    outlines over its height (plate_gap within FIT_TOL)."""
    for i, r in enumerate(s for s in springs if s[roof.K_ROLE] == roof.ROLE_SPINE):
        p, (w, h) = r[roof.K_POINT], r[roof.K_SECTION]
        want = roof.spring_z(ctx, ins.trusses[i], ins.spine_section[i])
        check(abs(p[2] - want) < TOL, "%s's spine spring at spring_z (%.4f, want %.4f)" % (r[roof.K_TOWER], p[2], want))
        gap = roof.plate_gap(roof.band_outlines(ins.towers[i], p[2] - h / 2, p[2] + h / 2), p[:2], r[roof.K_DIR], w)
        check(abs(gap) <= dims.FIT_TOL, "%s's spine end plate on its face (%.5f off)" % (r[roof.K_TOWER], gap))


def _crease(s, a, share):
    """S's slope change across the ray at bearing a, CREASE_DELTA of arc either side, share of the band in."""
    r = s.edge_radius(a) - dims.OUTLINE_BAND * share
    t = CREASE_DELTA / r
    z = [s.height(s.root[0] + r * math.cos(a + k * t), s.root[1] + r * math.sin(a + k * t)) for k in (-1, 0, 1)]
    return abs(z[0] - 2 * z[1] + z[2]) / CREASE_DELTA


def _arrival_mouth(s):
    return next(k for k in range(len(s.seats)) if s.return_edge(k) is not None)


def test_arrival(ctx):
    """Brief 59 item 4: the arrival mouth mirrored about the entry axis; its level return from E (its clockwise end's
    radius) to J (the middle of the tower edge's stretch BEAM_GAP off the exposed member face facing E most: SKY
    GATE's portal column); roof_edge starting at J."""
    s = roof.shell(ctx)
    k = _arrival_mouth(s)
    nxt = (k + 1) % len(s.seats)
    axis = geom.wrap(math.radians(ctx.yaw(roof.ARRIVAL_DEG)))
    crown = s.mouth_crown(k)
    check(abs(stadium.wrap(stadium.archive_angle(ctx, crown) - roof.ARRIVAL_DEG)) < TOL,
          "the arrival mouth's crown is on the entry axis (archive %.4f)" % stadium.archive_angle(ctx, crown))
    e, j = s.return_edge(k)
    half = geom.ccw_from(axis, s.bearing(e))
    check(all(abs(s.edge_radius(axis + half * q / SYM_SAMPLES) - s.edge_radius(axis - half * q / SYM_SAMPLES)) < TOL
              and abs(s.edge_height(axis + half * q / SYM_SAMPLES) - s.edge_height(axis - half * q / SYM_SAMPLES)) < TOL
              for q in range(SYM_SAMPLES + 1)), "the arrival mouth is symmetric about the entry axis in R and Z")
    check(abs(math.dist(s.root, e) - math.dist(s.root, s.tower_edge(k)[-1])) < TOL,
          "E stands at the mouth's clockwise end's radius (%.2f)" % math.dist(s.root, e))
    full = list(s.seats[nxt].edge)
    check(abs(s.bearing(e) - s.bearing(full[0])) < TOL, "E is on the tower edge's start ray")
    gap = min(geom._point_segment(j, m[0], m[1]) for m in s.seats[nxt].members)
    at, _, member = geom.landing(full, s.seats[nxt].members, e, dims.BEAM_GAP)
    corner, normal = geom.arrival_face(member, e)
    # Catches a J off the cut plane, a shoe hanging past the face's outer end, or a tower edge not starting at J.
    off = (j[0] - corner[0]) * normal[0] + (j[1] - corner[1]) * normal[1]
    back = (-member[2][0], -member[2][1])
    reach = (j[0] - corner[0]) * back[0] + (j[1] - corner[1]) * back[1]
    want = math.dist(*s.return_cut(k, dims.EDGE_W)) + roof.shoe_margin()
    check(abs(off - roof.shoe_depth()) < TOL and abs(reach - want) < TOL
          and s.tower_edge(nxt) == [j] + full[at:] and s.return_face(k) == (corner, normal),
          "J on the cut SHOE_DEPTH off the member's arrival face, the cut's width and SHOE_MARGIN in from the face's "
          "outer end, so the shoe seats wholly on it (archive %.2f, r %.2f, %.4f off, %.4f in against %.4f), the "
          "edge starting there" % (stadium.archive_angle(ctx, j), math.dist(s.root, j), off, reach, want))
    check(gap >= dims.BEAM_GAP - TOL, "J stands at least BEAM_GAP off the members' faces (%.4f)" % gap)
    ret = roof.roof_return(ctx)
    check(set(ret) == RETURN_KEYS, "roof_return's keys: %s" % sorted(ret))
    deck = s.seats[nxt].deck_z
    pts = ret[roof.K_POINTS]
    check(ret[roof.K_TOWER] == s.seats[nxt].key and len(pts) == 2 and all(p[2] == deck for p in pts),
          "roof_return lands on %s, level at its deck line" % s.seats[nxt].key)
    check(math.dist(pts[0][:2], e) < TOL and math.dist(pts[1][:2], j) < TOL, "roof_return runs from E to J")
    check(tuple(ret[roof.K_SECTION]) == (dims.EDGE_W, dims.EDGE_H), "the return is in the mouth edge's section")
    edge = roof.roof_edge(ctx, ret[roof.K_TOWER])
    check(math.dist(edge[0][:2], j) < TOL, "%s's roof edge starts at J" % ret[roof.K_TOWER])
    run = [(e[0] + (j[0] - e[0]) * q / SYM_SAMPLES, e[1] + (j[1] - e[1]) * q / SYM_SAMPLES)
           for q in range(SYM_SAMPLES + 1)]
    check(all(abs(s.height(*p) - deck) < TOL for p in run), "S along the return is level at the deck line")
    test_return_spring(ctx, e, j)
    test_return_smooth(s, e, j)
    dz = roof.dry_zone(ctx)
    corners = [(p[roof.DZ_X], p[roof.DZ_Y]) for poly in dz[roof.DZ_POLYGONS] for p in poly]
    check(all(any(math.dist(c, q) < TOL for c in corners) for q in (e, j)), "the dry zone follows the return (E and J)")


def test_return_spring(ctx, e, j):
    """The return's root lands on the member it arrives at (answer 142): dir the arrival face's outward normal (square
    to it), the point SHOE_DEPTH out from it at the cut's middle, the cut from J across the beam's width (EDGE_W
    square to the return), toward E and the stage."""
    ins = roof.inputs(ctx)
    r = roof.return_spring(ins)
    d, p = r[roof.K_DIR], r[roof.K_POINT]
    corner, normal = ins.shell.return_face(_arrival_mouth(ins.shell))
    check(r[roof.K_ROLE] == roof.ROLE_EDGE_R and math.dist(d, normal) < TOL, "the return's root is square to the "
          "member's arrival face")
    off = (p[0] - corner[0]) * normal[0] + (p[1] - corner[1]) * normal[1]
    check(abs(off - roof.shoe_depth()) < TOL, "the return's root stands SHOE_DEPTH out from the face (%.4f)" % off)
    run = geom.unit2((e[0] - j[0], e[1] - j[1]))
    across = abs(geom._cross(run, (p[0] - j[0], p[1] - j[1])))
    check(abs(across - dims.EDGE_W / 2) < TOL and math.dist(p[:2], ins.shell.root) < math.dist(j, ins.shell.root),
          "the root's point is the cut's middle, EDGE_W / 2 across the return from J on the stage's side (%.4f)" % across)
    width = dims.EDGE_W / abs(run[0] * normal[0] + run[1] * normal[1])
    check(abs(r[roof.K_SECTION][0] - width) < TOL and r[roof.K_SECTION][1] == dims.EDGE_H,
          "the root's section is the cut's width by EDGE_H (%.4f)" % r[roof.K_SECTION][0])
    check(abs(r[roof.K_POINT][2] - (ins.shell.seats[_arrival_tower(ins.shell)].deck_z - dims.EDGE_H / 2)) < TOL,
          "the return's root sits half EDGE_H under the deck line")


def _arrival_tower(s):
    return (_arrival_mouth(s) + 1) % len(s.seats)


def test_return_smooth(s, e, j):
    """No crease across E's ray beyond the worst the roof had at its springs without the return; none across J's
    beyond the one the roof had without the return across the tower edge's step J lands on (the chord along the
    member's side, landing's: its rays from end to end), J being a point of that step."""
    plain = geom.Shell(s.root, s.seats, s.params._replace(arrival_axis=None, landing_gap=None, landing_depth=None))
    rays = [a for edge in plain.edges for a in (edge.a0, edge.a0 + edge.span)]
    worst = max(_crease(plain, a, share) for a in rays for share in CREASE_SHARES)
    got = max(_crease(s, s.bearing(e), share) for share in CREASE_SHARES)
    check(got <= worst, "S's crease across E's ray stays within the springs' worst without the return (%.4f, %.4f)"
          % (got, worst))
    ray, h = s.bearing(e), geom.TANGENT_STEP
    beak = _arrival_mouth(s) in s._e_bridges   # E's corner points away from the root: bridged, read a band in as J's
    r = s.edge_radius(ray) - dims.OUTLINE_BAND * (1.0 if beak else CREASE_SHARES[0])

    def turn(window):
        return abs(window(ray + h) - 2.0 * window(ray) + window(ray - h)) / h

    eased, raw = turn(lambda t: s._window(t, r)), turn(lambda t: s._window_in(s.edge_radius(t), r))
    check(eased <= EASE_SHARE * raw, "the outline window turns smoothly across E's corner, which points %s the root%s "
          "(%.2e, %.2e following R)" % ("away from" if beak else "at", ", a band in" if beak else "", eased, raw))
    test_return_bridge(s, j)
    nxt = _arrival_tower(s)
    full = list(s.seats[nxt].edge)
    at = geom.landing(full, s.seats[nxt].members, e, dims.BEAM_GAP)[0]
    a0, a1 = plain.bearing(full[at - 1]), plain.bearing(full[at])
    step = max(_crease(plain, a0 + geom.ccw_from(a0, a1) * q / STEP_RAYS, share)
               for q in range(STEP_RAYS + 1) for share in CREASE_SHARES)
    got = max(_crease(s, s.bearing(j), share) for share in CREASE_SHARES)
    check(got <= step, "S's crease across J's ray stays within the tower edge step's without the return (%.4f, %.4f)"
          % (got, step))


def test_return_bridge(s, j):
    """The outline window bridged across J's beak (J's corner points away from the root): a band in, it turns across
    J's ray by at most EASE_SHARE of R's turn; and it stays open everywhere inside the outline over the bridge, so the
    blend never closes it short of the outline."""
    k = _arrival_mouth(s)
    b = s._bridges.get(k)
    check(b is not None, "J's corner points away from the root, so the window is bridged across it")
    if b is None:
        return
    ray, h = s.bearing(j), geom.TANGENT_STEP
    r = s.edge_radius(ray) - dims.OUTLINE_BAND

    def turn(window):
        return abs(window(ray + h) - 2.0 * window(ray) + window(ray - h)) / h

    eased, raw = turn(lambda t: s._window(t, r)), turn(lambda t: s._window_in(s.edge_radius(t), r))
    check(eased <= EASE_SHARE * raw, "a band in, the outline window turns smoothly across J's beak (%.2e, %.2e "
          "following R)" % (eased, raw))
    shut = [(a, d) for a in (b.start + b.width * q / OPEN_STEPS for q in range(OPEN_STEPS + 1))
            for d in (dims.OUTLINE_BAND * q / OPEN_STEPS for q in range(1, OPEN_STEPS + 1))
            if s._window(a, s.edge_radius(a) - d) <= 0.0]
    # Catches a blend that takes back more than the depth in, shutting the window short of the outline.
    check(len(shut) == 0, "the outline window stays open inside the outline over J's bridge (%d shut of %d)"
          % (len(shut), (OPEN_STEPS + 1) * OPEN_STEPS))


def test_heights(ctx):
    """Answer 7: every edge point's underside rises over the drum's top by EDGE_RISE_SHARE of its design rise; the
    centre drops by the crowns' amount; the shell carries both."""
    top = roof.drum_top(ctx)
    centre, crown = roof.heights(ctx)
    rise = (crown - dims.EDGE_H - top) / (dims.DESIGN_CROWN_Z - dims.EDGE_H - top)
    check(abs(rise - dims.EDGE_RISE_SHARE) < TOL, "the crowns' underside rise is EDGE_RISE_SHARE of the design's (%.6f)"
          % rise)
    check(abs((dims.DESIGN_CENTRE_Z - centre) - (dims.DESIGN_CROWN_Z - crown)) < TOL, "the centre drops as the crowns")
    s = roof.shell(ctx)
    check(abs(s.params.centre_z - centre) < TOL and abs(s.params.mouth_crown_z - crown) < TOL,
          "the shell's params carry the lowered centre and crown")
    check(all(abs(c[2] - crown) < TOL for c in (s.mouth_crown(k) for k in range(len(s.edges)))),
          "every mouth's crown at the lowered crown")
    check(abs(roof.lowered(top, top + dims.EDGE_H) - (top + dims.EDGE_H)) < TOL,
          "an edge whose underside sits on the drum's top stays there")


def test_edges(ctx):
    for key in TOWER_KEYS:
        edge = roof.roof_edge(ctx, key)
        check(len(edge) >= 2 and all(len(p) == 3 for p in edge), "%s's roof edge is a polyline of points" % key)
        check(len({p[2] for p in edge}) == 1, "%s's roof edge is level at the deck line" % key)
        a = [geom.wrap(math.atan2(p[1] - ctx.root.y, p[0] - ctx.root.x)) for p in edge]
        check(all(geom.ccw_from(a[0], b) <= geom.ccw_from(a[0], c) for b, c in zip(a, a[1:])),
              "%s's roof edge runs CCW about the stage" % key)


def test_envelopes(ctx):
    envs = roof.roof_envelopes(ctx)
    check(len(envs) > 0, "roof envelopes exist")
    check(all(set(e) == ENVELOPE_KEYS for e in envs), "every envelope has rig_envelopes' keys")
    check(len({e[roof.E_ID] for e in envs}) == len(envs), "envelope ids are unique")
    check({e[roof.E_ROLE] for e in envs} == ENVELOPE_ROLES, "every envelope role is used")
    check(all(len(e[roof.E_C]) == 3 and len(e[roof.E_S]) == 3 and min(e[roof.E_S]) > 0 for e in envs),
          "every envelope has a centre and a positive size")
    ins = roof.inputs(ctx)
    seats = [envelopes.Box(*box) for name, box, _ in fit.seat_boxes(ctx, ins, roof.springs_of(ins))
             if not name.endswith(fit.END_SUFFIX)]
    boxes = [envelopes.Box(e[roof.E_C], e[roof.E_S], e[roof.E_YAW]) for e in envs]
    inside = [e[roof.E_ID] for e, b in zip(envs, boxes) if any(envelopes.meets(b, s, envelopes.JOINT_TOL)
                                                              for s in seats)]
    check(len(inside) == 0, "no roof envelope reaches into a shoe by more than JOINT_TOL: %s" % inside[:5])
    for c in roof.spine_curves_of(ins):
        spring, (_, h) = c[roof.K_SPRING], c[roof.K_SECTION]
        first = min((b for e, b in zip(envs, boxes) if e[roof.E_ROLE] == roof.ENV_SPINE),
                    key=lambda b: math.dist(b.c[:2], spring[:2]))
        check(first.s[2] <= h + dims.skin_up() + dims.RUN_RISE + TOL,
              "%s's spine box at its spring is its section and skin within dims.RUN_RISE (%.3f tall)"
              % (c[roof.K_TOWER], first.s[2]))


def test_spines_and_dry(ctx):
    spines = roof.spine_curves(ctx)
    check([s[roof.K_TOWER] for s in spines] == list(TOWER_KEYS), "a spine per tower in order")
    for s in spines:
        pts, (_, h) = s[roof.K_POINTS], s[roof.K_SECTION]
        check(2 <= len(pts) <= roof.SPINE_SAMPLES + 1, "%s's spine: %d samples (at most %d, cut per spine_curves_of)"
              % (s[roof.K_TOWER], len(pts), roof.SPINE_SAMPLES + 1))
        check(all(b[2] > a[2] for a, b in zip(pts, pts[1:])), "%s's spine rises to the crown" % s[roof.K_TOWER])
        check(abs(pts[-1][2] - (roof.heights(ctx)[0] - h / 2)) < TOL, "%s's spine ends at the crown" % s[roof.K_TOWER])
    dz = roof.dry_zone(ctx)
    check(set(dz) == {roof.DZ_POLYGONS, roof.DZ_ZMIN, roof.DZ_ZMAX, roof.DZ_ZTOP}, "the dry zone's keys")
    check(dz[roof.DZ_ZMAX] < dz[roof.DZ_ZTOP], "the roof's top of underside stands over its lowest")
    check(dz[roof.DZ_ZMIN] < dz[roof.DZ_ZMAX], "the dry zone's z range")
    for poly in dz[roof.DZ_POLYGONS]:
        pts = [(p[roof.DZ_X], p[roof.DZ_Y]) for p in poly]
        check(len(pts) >= 3 and geom.polygon_area(pts) > 0, "a dry piece has area")
        check(all(math.dist(a, b) > 0 for a, b in zip(pts, pts[1:] + pts[:1])), "no repeated point in a piece")
        check(roof_pieces.convex_ccw(pts), "a dry piece is convex")
    check(roof.client(ctx, {}) == {roof.DRY_ZONE: dz}, "client carries the dry zone")


def test_no_rig_calls(ctx):
    """s3's rig reads roof_springs and spine_curves (seoul_production_spines' roof read, behind spine_lines), so neither
    may reach spine_lines or read itself back through the rig (no loop). The towers' housed columns read rig_envelopes,
    which reads no roof function while the roof's spine curves are here."""
    import seoul_production as prod
    held = (prod.spine_lines, roof.roof_springs, roof.spine_curves)
    depth = [0]

    def refuse(*_):
        raise RuntimeError("reached s3's spine_lines")

    def once(fn):
        def run(*args, **kw):
            if depth[0] > 0:
                raise RuntimeError("the roof read back through s3's rig")
            depth[0] += 1
            try:
                return fn(*args, **kw)
            finally:
                depth[0] -= 1
        return run

    prod.spine_lines, roof.roof_springs, roof.spine_curves = refuse, once(held[1]), once(held[2])
    held_memo = vars(ctx).pop(roof.INPUTS_MEMO, None)   # build the inputs afresh under the guards
    why = ""
    try:
        roof.roof_springs(ctx)
        roof.spine_curves(ctx)
    except RuntimeError as e:
        why = str(e)
    finally:
        prod.spine_lines, roof.roof_springs, roof.spine_curves = held
        if held_memo is not None:
            setattr(ctx, roof.INPUTS_MEMO, held_memo)
    check(why == "", "roof_springs and spine_curves never reach s3's spine_lines or read the roof back (%s)"
          % (why or "none"))


def test_section_and_checks(ctx):
    ctx.tables[PRODUCTION] = runpy.run_path(os.path.join(CONTEXT, "seoul_production.py"),
                                              run_name="notmain")["section"](ctx)
    tables = roof.section(ctx)
    check(len(tables.get(rows.KEY_PARTS, [])) > 0, "the section writes parts")
    check(roof.LOWEST_KEY in tables, "the section's tables carry their Lowest")
    ctx.tables[ROOF] = tables
    accepted = roof_accepted.Ledger(roof_accepted.SUITE_ROOF)
    for ok, msg in roof.checks(ctx, tables):
        accepted.check(ok, msg, check)
    accepted.close(check)


def test_unfolded():
    """A chain bulging toward the tower by less than a member's mitres loses that vertex; the edge moves only toward
    the stage and its ends stay."""
    w = dims.TOWER_EDGE_W
    bump = (dims.FIT_TOL * 20, 5.05)        # right of the chain's +y heading: the tower's side
    chain = [(0.0, 0.0), (0.0, 5.0), bump, (0.0, 5.1), (0.0, 10.0)]
    check(roof._band_fold(chain, w) is not None, "unfolded: the toy chain's band folds at the bump")
    got = roof.unfolded(chain, w)
    check(roof._band_fold(got, w) is None and bump not in got and got[0] == chain[0] and got[-1] == chain[-1],
          "unfolded: the bump left out, the band convex, the ends kept (%s)" % got)
    plain = [(0.0, 0.0), (0.0, 5.0), (-1.0, 10.0)]
    check(roof.unfolded(plain, w) == plain, "unfolded: a chain that doesn't fold is kept")


def test_bridged():
    """A recess pocket (a step in, a recessed edge, a step out) in a square's facet closes on the straight line between
    its mouth's corners; an outline with no steps is kept (answer 11)."""
    pts = [(0.0, 0.0), (4.0, 0.0), (4.0, 1.0), (6.0, 1.0), (6.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0)]
    edges = [(0, 0.0), (0, None), (0, 1.0), (0, None), (0, 0.0), (1, 0.0), (2, 0.0), (3, 0.0)]
    t = roof.Tower("T", "T", 0.0, {}, lambda z: list(pts), lambda z: list(edges))
    got = roof.bridged(t, 0.0)
    check(got == [(0.0, 0.0), (4.0, 0.0), (6.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0)],
          "bridged: the pocket's two inner corners left out (%s)" % got)
    plain = roof.Tower("T", "T", 0.0, {}, lambda z: list(pts))
    check(roof.bridged(plain, 0.0) == pts, "bridged: an outline with no edges_at is kept")


def test_frames_into():
    """A collecting beam frames into a column when an end of its envelope stands in the column's plan box."""
    column = {fit.E_C: (10.0, 0.0, 50.0), fit.E_S: (4.0, 4.0, 100.0), fit.E_YAW: 0.0}
    beam = {fit.E_C: (0.0, 0.0, 90.0), fit.E_S: (20.0, 2.0, 3.0), fit.E_YAW: 0.0}
    check(fit.frames_into(beam, column), "a beam whose end stands in a column's plan box frames into it")
    check(not fit.frames_into({**beam, fit.E_YAW: 90.0}, column), "a beam turned off the column doesn't")
    check(not fit.frames_into({**beam, fit.E_S: (12.0, 2.0, 3.0)}, column), "a beam ending short of it doesn't")


def main():
    test_unfolded()
    test_bridged()
    test_frames_into()
    ctx = make_ctx()
    test_heights(ctx)
    test_arrival(ctx)
    test_springs(ctx)
    test_edges(ctx)
    test_envelopes(ctx)
    test_spines_and_dry(ctx)
    test_no_rig_calls(ctx)
    test_section_and_checks(ctx)
    if failures:
        print("%d FAILED" % len(failures))
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
