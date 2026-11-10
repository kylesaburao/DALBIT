"""The stadium roof's edges module's checks (brief 42, answers 119, 125, 126, 127; b1's section `Roof`): the checks
of seoul_roof_edges, split from it whole; seoul_roof_edges.checks delegates here. It reads the edges module's plan,
names and vector helpers.
The suite: python3 studio/context/tests/seoul_roof_edges_test.py

API
    checks(ctx, tables, shell, dims) -> [(passed, message)]: the module's lines:
      rows       the section's tables hold this module's models with the parts the plan emits (the plan built with
                 the spine curves; the spines' uplight models compared once the section holds them, else PENDING)
      joints     per mouth, every station (the arrival mouth's with its return's, the station at E between the
                 springer's level end and the return): both
                 lengths' axes meet at the station within Kit.Detail.JOINT_TOL, the core block on it, the reveal at
                 least JOINT_REVEAL; per tower edge, the trapezoids' footprints tile the
                 edge's band exactly (their area against the band's, within JOINT_TOL along its outline)
      ends       each end plate (a return's at J too; a meeting end has none) against roof_springs' edge spring:
                 the end face's centre at the spring's point plus slot_w along its dir, the same dir and section; a
                 skew-cut end on a member (the return's, answer 142) at the point itself, its section the cut's width
      lights     per mouth and return the line lights' count and spacing along the beam, the uplights' count per
                 beam (one per clear window between the wall's shoes, else about UPLIGHT_PITCH apart), tower edge and
                 spine; no tag on any part (steady architecture light)
      windows    per mouth with the wall's shoes, each uplight housing whole inside its own clear window, at the
                 nearest place on a length (not a springing one) to the window's middle, within FIT_TOL
      towers     every corner of every part at least slot_w outside each tower's outline at its height
      under ribs every uplight housing's top at least dims.RIB_H and COPLANAR_SET under S over it (clear of the
                 ribs' ends on the members' faces)
      overlaps   no coplanar face overlap and no interpenetration (seoul_stadium_checks.coplanar / solids) between
                 this module's parts or with any other part of the section
      spines     each tower edge's gap either side of its spine's line covers the spine's half-width (seoul_roof's
                 spine sections) by JOINT_REVEAL
"""
from __future__ import annotations

import math
from typing import Any, Sequence

import seoul_roof_edge_slides as slides
import seoul_roof_edges_return as arrival
import seoul_roof_geom as geom
import seoul_rows as rows
import seoul_stadium as stadium
import seoul_stadium_checks as schecks
from seoul_roof_edges import (COPLANAR_SET, C_BEAM, C_CORE, C_LINE, C_TOWER_EDGE, C_UPLIGHT, Check, END_PLATE_T,
                               FIT_TOL, F_CENTRE,
                               F_FINISH, F_MODEL, F_PITCH, F_SX, F_YAW, JOINT_REVEAL, JOINT_TOL, K_DIR, K_POINT,
                               K_ROLE, K_SECTION, K_TOWER, LIGHT_CLASS, LIGHT_PART, LIGHT_PITCH, LINE_LIGHT_KIND,
                               MODEL_NAME, ROLE_MEET, Mouth, Plan, Record, SPINE_SIDES, TAG_PART, TowerEdge, UPLIGHT_W,
                               EndFrame, Vec, _add, _cross, _dot, _mul, _sub, _unit, emit)


def _field(row: Sequence[Any], name: str) -> Any:
    return row[rows.FIELDS[rows.KEY_PARTS].index(name)]


def _axis(row: Sequence[Any]) -> tuple[Vec, Vec, float]:
    """A member row's centre, unit axis and length (roll 0: yaw then pitch)."""
    yaw, pitch = math.radians(_field(row, F_YAW)), math.radians(_field(row, F_PITCH))
    c = (_field(row, F_CENTRE[0]), _field(row, F_CENTRE[1]), _field(row, F_CENTRE[2]))
    u = (math.cos(yaw) * math.cos(pitch), math.sin(yaw) * math.cos(pitch), math.sin(pitch))
    return c, u, _field(row, F_SX)


def _line_gap(c1: Vec, u1: Vec, c2: Vec, u2: Vec) -> tuple[float, Vec]:
    """The least distance between two lines and the midpoint of its segment."""
    n = _cross(u1, u2)
    d = _sub(c2, c1)
    nn = _dot(n, n)
    if nn < geom.EPS:
        return math.sqrt(_dot(_cross(d, u1), _cross(d, u1))), _mul(_add(c1, c2), 0.5)
    p1 = _add(c1, _mul(u1, _dot(_cross(d, u2), n) / nn))
    p2 = _add(c2, _mul(u2, _dot(_cross(d, u1), n) / nn))
    return math.dist(p1, p2), _mul(_add(p1, p2), 0.5)


def _mouth_joints(parts: Sequence[Any], rec: Record, m: Mouth, p: Plan) -> Check:
    """The mouth's stations, and its return's (the station at E) where it has one."""
    # The arrival mouth pairs its springer's level end with the return's length at the station at E, so a level end
    # standing off the return's axis or the station's core fails here as any station's misfit does.
    rets = [r for r in p.returns if r.k == m.k]
    names = [m.name] + [r.name for r in rets]
    beams = [i for name in names for i in rec.parts[name][C_BEAM]]
    cores = [i for name in names for i in rec.parts[name][C_CORE]]
    runs = [[_axis(parts[i - 1]) for i in rec.parts[m.name][C_BEAM]]]
    runs += [[_level_end(m.ends[1])] + [_axis(parts[i - 1]) for i in rec.parts[r.name][C_BEAM]] for r in rets]
    pairs = [ab for run in runs for ab in zip(run, run[1:])]
    worst_gap, worst_core, least_reveal = 0.0, 0.0, math.inf
    for j, ((ca, ua, la), (cb, ub, lb)) in enumerate(pairs):
        gap, meet = _line_gap(ca, ua, cb, ub)
        cc, _, _ = _axis(parts[cores[j] - 1])
        worst_gap, worst_core = max(worst_gap, gap), max(worst_core, math.dist(cc, meet))
        least_reveal = min(least_reveal, math.dist(_add(ca, _mul(ua, la / 2)), _sub(cb, _mul(ub, lb / 2))))
    ok = worst_gap <= JOINT_TOL and worst_core <= JOINT_TOL and least_reveal >= JOINT_REVEAL - JOINT_TOL
    return (ok, "roof edges %s: %d oak lengths meet on their stations (axes %.5f apart at worst, the core %.5f off; "
            "tol %g), reveals at least %.3f (%g)" % (" and ".join(names), len(beams), worst_gap, worst_core, JOINT_TOL,
                                                     least_reveal, JOINT_REVEAL))


def _level_end(e: EndFrame) -> tuple[Vec, Vec, float]:
    """A meeting end's side of its station as an axis (centre, unit, length): its springer's level end (the wedges'
    upright face, its centre half way up it) along the meeting end's dir toward the station, ending on that face, as
    long as the end plate it stands in for (END_PLATE_T)."""
    top, foot = e.wedges[0].u, e.wedges[0].f
    face = _mul(_add(top, foot), 0.5)
    u = (-e.dir[0], -e.dir[1], 0.0)
    return _sub(face, _mul(u, END_PLATE_T / 2)), u, END_PLATE_T


def _tower_tiles(parts: Sequence[Any], rec: Record, t: TowerEdge) -> Check:
    idx = rec.parts[t.name][C_TOWER_EDGE]
    area = sum(geom.polygon_area(schecks.hull([(q[0], q[1]) for q in rows.corners(parts[i - 1])])) for i in idx)
    band = sum(abs(geom.polygon_area(q)) for run in t.runs for q in run.quads)
    rim = sum(math.dist(a, b) for run in t.runs for q in run.quads for a, b in zip(q, q[1:] + q[:1]))
    return (abs(area - band) <= JOINT_TOL * rim, "roof edges %s: %d parts in %d runs tile the edge's band (%.4f "
            "against %.4f square studs)" % (t.name, len(idx), len(t.runs), area, band))


def _end_checks(p: Plan, springs: Sequence[dict[str, Any]], slot: float, dims: Any) -> list[Check]:
    by = {(r[K_TOWER], r[K_ROLE]): r for r in springs}
    out = []
    for e in [e for m in list(p.mouths) + list(p.returns) for e in m.ends if e.role != ROLE_MEET]:
        r = by.get((e.tower, e.role))
        if r is None:
            out.append((False, "roof edges %s %s: roof_springs has no such spring" % (e.tower, e.role)))
            continue
        pt, d = r[K_POINT], r[K_DIR]
        cut = len(e.cut[0]) > 0          # a skew cut on a member (answer 142): the spring stands on its plate
        gap = 0.0 if cut else slot
        want = (pt[0] + d[0] * gap, pt[1] + d[1] * gap, pt[2])
        off = math.dist(want, e.face)
        turn = math.degrees(math.acos(max(-1.0, min(1.0, d[0] * e.dir[0] + d[1] * e.dir[1]))))
        section = (arrival.cut_width(e) if cut else dims.EDGE_W, dims.EDGE_H)
        same = all(abs(a - b) <= FIT_TOL for a, b in zip(r[K_SECTION], section))
        out.append((off <= FIT_TOL and turn <= math.degrees(FIT_TOL) and same,
                    "roof edges %s %s end: face centre (%.2f, %.2f, %.2f), %.3f studs off the spring plus %g "
                    "(%.2f, %.2f, %.2f), dir %.4f degrees off, section %s" % (
                        e.tower, e.role, e.face[0], e.face[1], e.face[2], off, gap, want[0], want[1], want[2], turn,
                        "the same" if same else "%s against %s" % (r[K_SECTION], section))))
    return out


def _light_checks(dec: dict[str, Any], rec: Record, p: Plan, dims: Any) -> list[Check]:
    mine = {i for comps in rec.parts.values() for idx in comps.values() for i in idx}
    lights: dict[int, list[str]] = {}
    for row in dec.get(rows.KEY_LIGHTS, []):
        lights.setdefault(row[LIGHT_PART], []).append(row[LIGHT_CLASS])
    up_kind = rows.LIGHT_KIT + dims.UPLIGHT_KIND
    out = []
    for m in list(p.mouths) + list(p.returns):
        strips = rec.parts[m.name][C_LINE]
        at = [m.at[n] for n, i in enumerate(strips) if lights.get(i) == [LINE_LIGHT_KIND]]
        n_line = max(1, round(m.length / LIGHT_PITCH))
        step = max((b - a for a, b in zip(m.at, m.at[1:])), default=m.length)
        gaps = [b - a for a, b in zip(at, at[1:])]
        ok = len(at) == n_line and all(abs(g - m.length / n_line) <= step for g in gaps)
        out.append((ok, "roof edges %s line: %d Soffit lights (%d planned), gaps %s (about %.1f, within a length's "
                    "step %.1f)" % (m.name, len(at), n_line, "/".join("%.1f" % g for g in gaps), m.length / n_line,
                                    step)))
        ups = rec.parts[m.name][C_UPLIGHT]
        wins = m.windows if isinstance(m, Mouth) else []   # a return carries no wall shoes
        n_up = len(wins) if len(wins) > 0 else max(1, round(m.length / dims.UPLIGHT_PITCH))
        ok = len(ups) == n_up and all(lights.get(i) == [up_kind] for i in ups)
        out.append((ok, "roof edges %s: %d uplights (%s, %d planned: one per clear window between the wall's shoes, "
                    "else about %g apart)" % (m.name, len(ups), dims.UPLIGHT_KIND, n_up, dims.UPLIGHT_PITCH)))
    for t in p.towers:
        ups = rec.parts[t.name].get(C_UPLIGHT, [])
        want = sum(len(r.uplights) for r in t.runs)
        ok = want > 0 and len(ups) == want and all(lights.get(i) == [up_kind] for i in ups)
        out.append((ok, "roof edges %s: %d uplights over %d runs (%s)" % (t.name, len(ups), len(t.runs),
                                                                         dims.UPLIGHT_KIND)))
    for sp in p.spines:
        ups = rec.parts[sp.name].get(C_UPLIGHT, [])
        want = sp.stations * len(SPINE_SIDES)
        ok = sp.stations > 0 and len(ups) == want and all(lights.get(i) == [up_kind] for i in ups)
        out.append((ok, "roof edges %s: %d uplights, %d stations about %g apart along the spine, one each side (%s)"
                    % (sp.name, len(ups), sp.stations, dims.UPLIGHT_PITCH, dims.UPLIGHT_KIND)))
    tagged = [r for r in dec.get(rows.KEY_PART_TAGS, []) if r[TAG_PART] in mine]
    out.append((len(tagged) == 0, "roof edges: %d tags on the module's parts (steady architecture light, no show "
                "tags)" % len(tagged)))
    return out


def _window_check(m: Mouth) -> Check:
    """Each housing whole inside its own clear window, at the nearest place on a length (not a springing one) to the
    window's middle (seoul_roof_edge_slides.slide with nothing blocked), within FIT_TOL; the least spacing reported."""
    beam = [m.ends[0].face, m.lengths[0][0]] + [jt.at for jt in m.joints] + [m.lengths[-1][1], m.ends[1].face]
    marks = slides.marks(beam)
    stretches = [(slides.along(beam, marks, j + 1, a), slides.along(beam, marks, j + 1, b))
                 for j, (a, b) in enumerate(m.lengths) if 0 < j < len(m.lengths) - 1]
    at = []
    for ab in m.uplights:
        u = _unit(_sub(ab[1], ab[0]))
        j = max(range(len(m.lengths)), key=lambda k: _dot(u, _unit(_sub(m.lengths[k][1], m.lengths[k][0]))))
        at.append(slides.along(beam, marks, j + 1, _mul(_add(ab[0], ab[1]), 0.5)))
    half, worst, moved = UPLIGHT_W / 2, 0.0, 0
    for x, (a, b) in zip(at, m.windows):
        want = slides.slide((a + b) / 2, half, stretches, [])
        inside = a + half - FIT_TOL <= x <= b - half + FIT_TOL
        worst = max(worst, math.inf if want is None or not inside else abs(x - want))
        moved += 1 if want is not None and abs(want - (a + b) / 2) > FIT_TOL else 0
    least = min((q - p for p, q in zip(at, at[1:])), default=math.inf)
    return (len(at) == len(m.windows) and worst <= FIT_TOL,
            "roof edges %s: one uplight housing in each of the %d clear windows between the wall's shoes, at the "
            "nearest place on a length to its middle (%d off the middle, clear of a station), %.4f off at worst "
            "(within %g); least spacing %.2f" % (m.name, len(m.windows), moved, worst, FIT_TOL, least))


def _tower_checks(parts: Sequence[Any], rec: Record, ins: Any) -> Check:
    worst = (math.inf, "", (0.0, 0.0, 0.0))
    for name, comps in rec.parts.items():
        for i in [i for idx in comps.values() for i in idx]:
            for c in rows.corners(parts[i - 1]):
                for t in ins.towers:
                    d = geom.polygon_distance(t.outline_at(c[2]), (c[0], c[1]))
                    if d < worst[0]:
                        worst = (d, "%s part %d to %s" % (name, i, t.key), c)
    return (worst[0] >= ins.slot_w - FIT_TOL, "roof edges clear of the towers: least %.3f studs (%s at (%.1f, %.1f, "
            "%.1f); slot %g)" % (worst[0], worst[1], worst[2][0], worst[2][1], worst[2][2], ins.slot_w))


def _under_ribs(parts: Sequence[Any], rec: Record, shell: geom.Shell, dims: Any) -> Check:
    """Every uplight housing's top at least dims.RIB_H and COPLANAR_SET under S over each of its corners."""
    worst = (-math.inf, "")
    for name, comps in rec.parts.items():
        for i in comps.get(C_UPLIGHT, []):
            for c in rows.corners(parts[i - 1]):
                over = c[2] - shell.height(c[0], c[1]) + dims.RIB_H + COPLANAR_SET
                worst = max(worst, (over, "%s part %d" % (name, i)))
    return (worst[0] <= FIT_TOL, "roof edges: the uplight housings stay under the ribs' ends, at most %.3f over S less "
            "RIB_H and COPLANAR_SET (%s)" % (worst[0], worst[1]))


def _overlap_checks(all_parts: Sequence[Any], n_mine: int, shell: geom.Shell, dims: Any) -> list[Check]:
    """all_parts holds this module's parts first (1 to n_mine), then the section's others. Skin plates reaching into an
    edge pass up to dims.ACCEPT_EDGES_SKIN (brief 46 item 26)."""
    co = [o for o in schecks.coplanar(all_parts, rows.corners)["offenders"] if o[0] <= n_mine]
    so = [o for o in schecks.solids(all_parts, rows.corners)["offenders"] if o[0] <= n_mine]
    finish = rows.FINISH_PALETTE + dims.SKIN
    fig = dims.ACCEPT_EDGES_SKIN
    at_skin = [o for o in so if _field(all_parts[o[1] - 1], F_FINISH) == finish]
    rest = [o for o in so if o not in at_skin]

    def place(i: int) -> float:
        return shell.spring_distance((_field(all_parts[i - 1], F_CENTRE[0]), _field(all_parts[i - 1], F_CENTRE[1])))

    return [(len(co) == 0, "roof edges: %d coplanar face overlaps%s" % (
                len(co), "" if len(co) == 0 else " (first %s)" % (co[:3],))),
            (len(rest) == 0 and dims.accepted([max(place(i), place(j)) for i, j, _ in at_skin], fig),
             "roof edges: %d interpenetrations over %g, %d of them skin plates (at most %d, within %g of a mouth spring: "
             "brief 46 item 26)%s" % (len(so), schecks.PENETRATION_TOL, len(at_skin), fig.limit, fig.reach,
                                      "" if len(so) == 0 else " (first %s)" % (so[:3],)))]


def _by_model(d: dict[str, Any]) -> dict[str, list[Any]]:
    names = {n + 1: row[MODEL_NAME] for n, row in enumerate(d.get(rows.KEY_MODELS, []))}
    out: dict[str, list[Any]] = {}
    for row in d.get(rows.KEY_PARTS, []):
        out.setdefault(names.get(_field(row, F_MODEL), ""), []).append(row)
    return out


def _rows_check(got: dict[str, list[Any]], want: dict[str, list[Any]], rec: Record, p: Plan) -> list[Check]:
    """The section's tables hold this module's models, each with the plan's parts at the plan's centres; the spines'
    uplight models only once the facade passes the spine curves (else a PENDING line)."""
    spines = [sp.name for sp in p.spines]
    held = [name for name in spines if name in got]
    pending = [] if len(held) > 0 else [(True, "%s roof edges: the section was built without the spine curves, so "
                                         "its spines' uplights (%s) are not in it yet" % (stadium.PENDING,
                                                                                          ", ".join(spines)))]
    bad = []
    for name in [name for name in rec.models if name not in spines or len(held) > 0]:
        g, h = got.get(name, []), want.get(name, [])
        if len(g) != len(h) or any(abs(_field(a, c) - _field(b, c)) > FIT_TOL for a, b in zip(g, h) for c in F_CENTRE):
            bad.append("%s %d of %d" % (name, len(g), len(h)))
    total = sum(len(want.get(name, [])) for name in rec.models)
    return [(len(bad) == 0, "roof edges: the section holds the module's %d models and %d parts%s" % (
        len(rec.models), total, "" if len(bad) == 0 else " (differs: %s)" % ", ".join(bad)))] + pending


def _spine_check(ins: Any, p: Plan) -> Check:
    """Each tower edge's gap covers its spine's half-width (seoul_roof's spine sections) by JOINT_REVEAL."""
    least = min((t.gap - ins.spine_section[t.i][0] / 2, t.name) for t in p.towers)
    return (least[0] >= JOINT_REVEAL - FIT_TOL, "roof edges: the tower edges stop at least %.3f studs off each spine's "
            "oak side (%s; at least the reveal %g)" % (least[0], least[1], JOINT_REVEAL))


def checks(ctx: Any, tables: Any, shell: Any, dims: Any) -> list[Check]:
    import seoul_roof as roof   # the facade imports this module, so it loads where the checks run

    ins = roof.inputs(ctx)
    scratch = rows.RowWriter()
    rec, p = emit(scratch, shell, dims, roof.spine_curves_of(ins))
    sdec = scratch.decoded()
    parts = sdec[rows.KEY_PARTS]
    dec = rows.reader(tables).decoded() if len(tables) > 0 else {}
    got = _by_model(dec)
    others = [row for name, rs in got.items() if name not in rec.models for row in rs]
    out = _rows_check(got, _by_model(sdec), rec, p)
    out += [_mouth_joints(parts, rec, m, p) for m in p.mouths] + [_tower_tiles(parts, rec, t) for t in p.towers]
    out += _end_checks(p, roof.springs_of(ins), ins.slot_w, dims)
    out += _light_checks(sdec, rec, p, dims)
    out += [_window_check(m) for m in p.mouths if len(m.windows) > 0]
    out.append(_tower_checks(parts, rec, ins))
    out.append(_under_ribs(parts, rec, shell, dims))
    out += _overlap_checks(list(parts) + others, len(parts), shell, dims)
    out.append(_spine_check(ins, p))
    return out
