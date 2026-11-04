#!/usr/bin/env python3
"""The terrace door's facade checks (brief 42, s4): seoul_towers_terrace_face.checks runs `checks` here on the section's
tables. Pure Python.

    checks(ctx, tables) -> [(passed, message)]:
    - per design tower: the Facade row's clear bands hold the terrace storey's (clear_band)
    - with the terrace's doors (door_source; else one INFO line says (a) isn't checked), per tower check_door
    check_door(tower, door, facade_row, view) -> [(passed, message)]:
    - the door on its facet: the row's facet the one facet_of finds, its point on that facet's glass line (within the
      glass's thickness)
    - the window: the Facade row's windows hold the door's (window)
    - the frame on its facet: its outer faces clear of both facet corners by the rule's corner margin (corner_margin on
      the mullion line, at z0 and the window's top)
    - the opening clear: no Towers row and no part of the facade rule (rule_rows: facets k - 1 to k + 1 rebuilt as
      SeoulTowersFacade builds them, the Facade row's windows and clear bands applied) overlaps the opening by more
      than SC.PENETRATION_TOL: the door's width, z0 to z1, through the facade's depth (the slab edge's outer face to the
      glass's inner face), as a box in the door's own frame (door_space: along the facet, out from it, z; the door's
      middle line between its sill and the head's top)
    - flush: each jamb meets the pane beside it face to face: no pane overlaps it by more than SC.PENETRATION_TOL,
      and at least FLUSH_CORNERS pane corners lie on its outer side face (within FLUSH_TOL)
    - no coplanar overlapping faces between the module's rows and any part near them (theirs, other Towers rows,
      rule_rows) (SC.coplanar), but for the joints the rule's own glass makes the same way (RULE_JOINTS: two glass
      wedges, where a twisted facet's quad leaves a sliver along its diagonal, and a glass wedge's end against a
      facet edge's end at a section's start; the INFO line counts them)
    - INFO: the module's parts by role
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import seoul_rows as SR  # noqa: E402
import seoul_stadium_checks as SC  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_layout as LY  # noqa: E402
import seoul_towers_loft as TL  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_terrace_face as TF  # noqa: E402

D = TF.D
INFO = "INFO "
NAME = "terrace face"
FLUSH_TOL = SC.COPLANAR_TOL       # a pane corner this close to a jamb's side face lies on it
FLUSH_CORNERS = 4                 # a pane's end face: its four corners at least
GLASS, EDGE, MULLION, SLAB, SPANDREL = "glass", "edge", "mullion", "slab", "spandrel"   # rule_rows' kinds
RULE_JOINTS = ((TF.ROLE[TF.PANE], TF.ROLE[TF.PANE]), (TF.ROLE[TF.PANE], GLASS), (TF.ROLE[TF.PANE], EDGE))
LIST_MAX = 4                      # offenders listed in a FAIL line, at most


# ---------------------------------------------------------------------------------------------------- the rule
class _Tagged:
    """A scratch writer and each part's kind, in Parts order."""

    def __init__(self):
        self.rows = SR.RowWriter()
        self.kinds = []

    def tag(self, kind):
        self.kinds += [kind] * (self.rows.count() - len(self.kinds))


def _glass_triangles(w, m, tower, k, za, zb, finish):
    n = tower["sides"]
    lo, hi = TF._line(tower, za, D["glassIn"]), TF._line(tower, zb, D["glassIn"])
    inside = (sum(p[0] for p in lo) / n, sum(p[1] for p in lo) / n, za)
    k1 = (k + 1) % n
    for tri in ((lo[k], lo[k1], hi[k1]), (lo[k], hi[k1], hi[k])):
        TR.triangle(w.rows, *tri, D["glassT"], finish=finish, inside=inside, model=m)
    w.tag(GLASS)


def _members(w, m, tower, windows, facets, s0, s1, zr):
    n = tower["sides"]
    raw_lo, raw_hi = ST.envelope(tower, s0), ST.envelope(tower, s1)
    edge_in = D["set"] + D["finD"] / 2
    elo, ehi = ST.inset(raw_lo, edge_in), ST.inset(raw_hi, edge_in)
    for v in sorted({v for k in facets for v in (k, (k + 1) % n)}):
        inner = [x for x in ST.window_holds(windows, v) if x in ST.window_holds(windows, v - 1)]
        hint = (raw_lo[v][0] - elo[v][0], raw_lo[v][1] - elo[v][1], 0.0)
        _spans(w.rows, (*elo[v], s0), (*ehi[v], s1), (D["finW"], D["finD"]), hint, inner, zr, m)
    w.tag(EDGE)
    mlo, mhi = ST.inset(raw_lo, TF.mullion_in()), ST.inset(raw_hi, TF.mullion_in())
    for k in facets:
        k1 = (k + 1) % n
        nrm = TF._facet(raw_lo, k)[2]
        cnt = ST.mullions(TF._facet(raw_lo, k)[3])
        for q in range(1, cnt + 1):
            g = q / (cnt + 1)
            _spans(w.rows, (*TF._lerp(mlo[k], mlo[k1], g), s0), (*TF._lerp(mhi[k], mhi[k1], g), s1),
                   (D["fin2W"], D["fin2D"]), (*nrm, 0.0), ST.window_holds(windows, k), zr, m)
    w.tag(MULLION)


def _spans(rows, p0, p1, section, up, windows, zr, m):
    for za, zb in ST.window_spans(p0[2], p1[2], windows):
        if za < zr[1] and zb > zr[0]:
            TR.member(rows, TF._on(p0, p1, za), TF._on(p0, p1, zb), *section, finish=D["edgeFinish"], up=up, model=m)


def _floor_line(w, m, tower, windows, facets, z):
    e = D["edge"]
    slab_in = (D["glassIn"] + D["set"] - D["slabOut"]) / 2
    lo, hi = TF._line(tower, z - e, slab_in), TF._line(tower, z + e, slab_in)
    outer = ST.inset(ST.envelope(tower, z), -D["slabOut"])
    zb, zt = z - e - D["spandrel"] + D["set"], z - e + D["set"]
    sp_in = D["glassIn"] + (D["set"] - D["spandrelOut"]) / 2
    slo, shi = TF._line(tower, zb, sp_in), TF._line(tower, zt, sp_in)
    face = ST.inset(ST.envelope(tower, z), D["glassIn"] - D["spandrelOut"])
    f_lo, f_hi = ST.floor_extent(z)
    for k in facets:
        if any(f_lo < x[TF.W_Z1] and f_hi > x[TF.W_Z0] for x in ST.window_holds(windows, k)):
            continue
        hw, hs = TF._facet(outer, k)[3] / 2, TF._facet(face, k)[3] / 2
        TF.facet_box(w.rows, lo, hi, k, -hw, hw, z + e, D["glassIn"] + D["set"] + D["slabOut"],
                     finish=D["slabFinish"], model=m)
        w.tag(SLAB)
        TF.facet_box(w.rows, slo, shi, k, -hs, hs, zt, D["set"] + D["spandrelOut"], finish=D["spandrelFinish"],
                     model=m)
        w.tag(SPANDREL)


def rule_rows(tower, bands, windows, facets, z_lo, z_hi):
    """The facade rule's glass, facet edges, mullions, slab edges and spandrels on facets (0-based) reaching z_lo to
    z_hi, windows and clear bands applied: (decoded Parts rows of a scratch writer, each part's kind). No lit floor
    touches a clear band, and the module's rows stand inside one, so no panel or person is rebuilt."""
    w = _Tagged()
    m = w.rows.model(tower["key"])
    for s0, s1, _ in ST.facade_sections(tower):
        if s1 <= z_lo or s0 >= z_hi:
            continue
        for k in facets:
            held = ST.window_holds(windows, k)
            edges = {e for x in held for e in (x[TF.W_Z0], x[TF.W_Z1]) if s0 < e < s1}
            cuts = set(ST.glass_cuts(s0, s1, bands)) | edges
            zs = [s0] + sorted(cuts) + [s1]
            for za, zb in zip(zs, zs[1:]):
                if zb <= z_lo or za >= z_hi or any(x[TF.W_Z0] <= za and zb <= x[TF.W_Z1] for x in held):
                    continue
                clear = any(b[TF.B_Z0] <= za and zb <= b[TF.B_Z1] for b in bands)
                _glass_triangles(w, m, tower, k, za, zb, D["clearFinish"] if clear else D["glassFinish"])
        _members(w, m, tower, windows, facets, s0, s1, (z_lo, z_hi))
    for _, z in ST.floor_lines(tower):
        f_lo, f_hi = ST.floor_extent(z)
        if f_lo < z_hi and f_hi > z_lo and not any(b[TF.B_Z0] < z < b[TF.B_Z1] for b in bands):
            _floor_line(w, m, tower, windows, facets, z)
    return w.rows.decoded()[SR.KEY_PARTS], w.kinds


# ---------------------------------------------------------------------------------------------------- the door's frame
def door_space(fr):
    """The map from plan points to the door's frame (along, out, z): the door's middle line on the frame's line from
    z0 to the window's top, the facet's tangent and outward normal at z0. Affine, so a part's faces stay faces."""
    c0 = fr["point"](fr["z0"], 0.0, TF.frame_in())
    c1 = fr["point"](fr["top"], 0.0, TF.frame_in())
    t, n = fr["tangent"](fr["z0"]), fr["normal"](fr["z0"])
    span = fr["top"] - fr["z0"]

    def to_door(p):
        g = (p[2] - fr["z0"]) / span
        dx, dy = p[0] - (c0[0] + (c1[0] - c0[0]) * g), p[1] - (c0[1] + (c1[1] - c0[1]) * g)
        return (dx * t[0] + dy * t[1], dx * n[0] + dy * n[1], p[2])

    def to_plan(q):
        g = (q[2] - fr["z0"]) / span
        return (c0[0] + (c1[0] - c0[0]) * g + t[0] * q[0] + n[0] * q[1],
                c0[1] + (c1[1] - c0[1]) * g + t[1] * q[0] + n[1] * q[1], q[2])

    return to_door, to_plan


def opening_row(fr):
    """The opening as a box row in door space: the door's width, z0 to z1, out from the glass's inner face to the
    slab edge's outer face."""
    inner = -(D["glassIn"] + D["glassT"] - TF.frame_in())
    outer = TF.frame_in() + D["slabOut"]
    rows = SR.RowWriter()
    rows.box(0.0, (inner + outer) / 2, (fr["z0"] + fr["z1"]) / 2, 2 * fr["half"], outer - inner, fr["z1"] - fr["z0"],
             finish=D["glassFinish"], model=rows.model(NAME))
    return rows.decoded()[SR.KEY_PARTS][0]


def _box3(points):
    return ([min(p[i] for p in points) for i in range(3)], [max(p[i] for p in points) for i in range(3)])


def _near(box, points, pad):
    lo, hi = _box3(points)
    return all(lo[i] <= box[1][i] + pad and hi[i] >= box[0][i] - pad for i in range(3))


def opening_reach(fr):
    """The opening's plan bounds ([x0, y0, z0], [x1, y1, z1])."""
    to_plan = door_space(fr)[1]
    return _box3([to_plan(p) for p in SR.corners(opening_row(fr))])


def opening_hits(fr, parts):
    """The parts (Parts rows) overlapping the opening by more than SC.PENETRATION_TOL, as their indices in parts."""
    to_door = door_space(fr)[0]
    hole = opening_row(fr)
    reach = opening_reach(fr)
    near = [i for i, r in enumerate(parts) if _near(reach, SR.corners(r), SC.PENETRATION_TOL)]
    rows = [hole] + [parts[i] for i in near]

    def corners(row):
        return SR.corners(row) if row is hole else [to_door(p) for p in SR.corners(row)]

    found = SC.solids(rows, corners)["offenders"]
    return [near[j - 2] for i, j, _ in found if i == 1]


def flush(jamb, panes):
    """(overlaps, on_face): the panes overlapping the jamb by more than SC.PENETRATION_TOL, and how many pane corners
    lie on one of its side faces (within FLUSH_TOL)."""
    c = (jamb[LY.PCOL["cx"]], jamb[LY.PCOL["cy"]], jamb[LY.PCOL["cz"]])
    side = TR.axes(jamb[LY.PCOL["yaw"]], jamb[LY.PCOL["pitch"]], jamb[LY.PCOL["roll"]])[2]
    half = jamb[LY.PCOL["sy"]] / 2
    overlaps = len(SC.solids([jamb] + panes, SR.corners)["offenders"])
    on_face = sum(1 for r in panes for p in SR.corners(r) if abs(abs(TR.dot(TR.sub(p, c), side)) - half) <= FLUSH_TOL)
    return overlaps, on_face


# ---------------------------------------------------------------------------------------------------- the checks
def _role(view, i):
    m = view.col(i, "meta")
    return view.metas[m - 1][2] if m != 0 else ""


def _mine(view, model):
    out = {}
    for i in range(1, len(view.parts) + 1):
        if view.col(i, "model") == model:
            out.setdefault(_role(view, i), []).append(i)
    return out


def _view_near(view, box, pad):
    """The view's part indices whose bounds meet box ([x0, y0, z0], [x1, y1, z1]) within pad."""
    out = []
    for i in range(1, len(view.parts) + 1):
        a = view.aabb(i)
        if all(a[c] <= box[1][c] + pad and a[c + 3] >= box[0][c] - pad for c in range(3)):
            out.append(i)
    return out


def check_door(tower, door, row, view):
    key = tower["key"]
    fr = TF.frame(tower, door)
    k, out = fr["k"], []
    windows, bands = row.get("windows", []), row["clearBands"]
    gk, gt, gn, _ = TF._facet(ST.inset(ST.envelope(tower, fr["z0"]), D["glassIn"]), k)
    off = abs((door[TF.D_X] - gk[0]) * gn[0] + (door[TF.D_Y] - gk[1]) * gn[1])
    out.append((door[TF.D_FACET] == k and off <= D["glassT"],
                f"{NAME}: {key}: the door's facet {door[TF.D_FACET]} is the facade's facet {k} at its point, "
                f"{off:.3f} off the glass line (at most the glass, {D['glassT']})"))
    out.append((TF.window(tower, door) in windows, f"{NAME}: {key}: the Facade row's windows {windows} hold the "
                                                   f"door's {TF.window(tower, door)}"))
    out.append(_fits(tower, fr))
    model = view.model_named(TF.M_FACE, row["model"])
    mine = _mine(view, model) if model != 0 else {}
    idx = sorted(i for v in mine.values() for i in v)
    if not idx:
        return out + [(False, f"{NAME}: {key}: no {TF.M_FACE} model with parts under the tower's model")]
    zs = [p[2] for i in idx for p in view.corners(i)]
    rule, kinds = rule_rows(tower, bands, windows, [(k - 1) % tower["sides"], k, (k + 1) % tower["sides"]],
                            min(zs), max(zs))
    near = _view_near(view, opening_reach(fr), SC.PENETRATION_TOL)
    hits = [near[i] for i in opening_hits(fr, [view.parts[i - 1] for i in near])]
    rule_hits = opening_hits(fr, rule)
    out.append((not hits and not rule_hits,
                f"{NAME}: {key}: the opening ({2 * fr['half']} wide, z {fr['z0']} to {fr['z1']}) clear of every "
                f"Towers row ({len(hits)} reach in: {_ids(view, hits)}) and of the facade rule's facets {k - 1} to "
                f"{k + 1} ({len(rule)} parts rebuilt; {len(rule_hits)} reach in)"))
    out += _flush(key, view, mine)
    out += _coplanar(key, view, idx, rule, kinds)
    out.append((True, INFO + f"{NAME}: {key}: facet {k}, " + ", ".join(f"{r} {len(v)}" for r, v in sorted(mine.items()))
                + f" ({len(idx)} parts)"))
    return out


def _fits(tower, fr):
    k, n = fr["k"], tower["sides"]
    worst = []
    for z in (fr["z0"], fr["top"]):
        line = ST.inset(ST.envelope(tower, z), TF.frame_in())
        a0 = TF._along(fr, (*line[k], z))
        a1 = TF._along(fr, (*line[(k + 1) % n], z))
        worst += [-a0 - TF.frame_out(fr) - ST.corner_margin(line, k),
                  a1 - TF.frame_out(fr) - ST.corner_margin(line, (k + 1) % n)]
    return (min(worst) >= 0, f"{NAME}: {tower['key']}: the frame's outer faces clear of the facet's corners by the "
                             f"rule's corner margin (least spare {min(worst):.3f})")


def _flush(key, view, mine):
    panes = [view.parts[i - 1] for i in mine.get(TF.ROLE[TF.PANE], [])]
    out = []
    for j in mine.get(TF.ROLE[TF.JAMB], []):
        overlaps, on_face = flush(view.parts[j - 1], panes)
        out.append((overlaps == 0 and on_face >= FLUSH_CORNERS,
                    f"{NAME}: {key}: jamb {j} meets its pane face to face: {overlaps} pane parts overlap it, {on_face} "
                    f"pane corners on its side faces (at least {FLUSH_CORNERS}, within {FLUSH_TOL})"))
    return out


def _coplanar(key, view, idx, rule, kinds):
    mine = set(idx)
    box = _box3([p for i in idx for p in view.corners(i)])
    others = [i for i in _view_near(view, box, SC.COPLANAR_TOL) if i not in mine]
    order = idx + others
    found = SC.coplanar([view.parts[i - 1] for i in order] + rule, SR.corners)["offenders"]
    n = len(idx)

    def name(i):
        if i > len(order):
            return kinds[i - len(order) - 1]
        return _role(view, order[i - 1]) or f"row {order[i - 1]}"

    pairs = [(name(i), name(j), a) for i, j, a in found if i <= n or j <= n]
    joints = [p for p in pairs if (p[0], p[1]) in RULE_JOINTS or (p[1], p[0]) in RULE_JOINTS]
    bad = [p for p in pairs if p not in joints]
    return [(not bad, f"{NAME}: {key}: no face of its {n} parts coplanar with and overlapping another's ({len(others)} "
                      f"Towers rows and {len(rule)} rule parts near; {len(bad)} pairs: {bad[:LIST_MAX]})"),
            (True, INFO + f"{NAME}: {key}: {len(joints)} coplanar joints the rule's own glass makes the same way "
                          f"(RULE_JOINTS; largest {max((p[2] for p in joints), default=0):.4f})")]


def _ids(view, parts):
    found = sorted({view.metas[view.col(i, "meta") - 1][0] if view.col(i, "meta") != 0 else str(i) for i in parts})
    return found[:LIST_MAX] + (["..."] if len(found) > LIST_MAX else [])


def check_doors(tables, view, towers, doors):
    rows = {f["key"]: f for f in tables["Facade"]["towers"]}
    out = []
    for t in towers:
        out += check_door(t, doors[t["key"]], rows[t["key"]], view)
    return out


def checks(ctx, tables):
    design = [t for t in ST.tower_records(ctx) if t["source"] == TL.DESIGN]
    rows = {f["key"]: f for f in tables["Facade"]["towers"]}
    band = TF.clear_band()
    out = [(band in rows[t["key"]]["clearBands"], f"{NAME}: {t['key']}: the Facade row's clear bands "
                                                   f"{rows[t['key']]['clearBands']} hold the terrace storey's {band}")
           for t in design]
    doors, why = TF.doors_of(ctx, design)
    if doors is None:
        return out + [(True, INFO + f"{NAME}: (a) the door's opening not checked: terrace door not available ({why})")]
    return out + check_doors(tables, LY.View(tables), design, doors)
