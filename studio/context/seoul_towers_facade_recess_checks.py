#!/usr/bin/env python3
"""The towers' facade recesses' checks (seoul_towers_facade_recess, brief 42, s4; answers 117, 118 and 137).

API
    rule_hits(tower, windows, env, top=None) -> [(k, z)]: the rule's facade (its shell, SLAB_OUT outside the outline
        to the glass's inner face) outside the windows within CLEAR of the envelope, every Z_STEP above the lobby band
    check_recess(towers, tables, envelopes, windows=None, springs=None) -> [(passed, message)]: per tower with a
        recess (its plan on the roof's spring bands, springs {towerKey: band}: seoul_towers_roof_seat.roof_bands), no
        part of its fill (its <key>_Recess_<n> chunks) and no rule facet height outside its window within CLEAR of an
        exposed member's envelope (separating axes, TOUCH_TOL); no other part of the section either (listed by Meta
        component; the guard from the lobby band's top, LOBBY_TOP, up; a SEATED part, the roof seat's shoes, only off
        the steel itself, as it seats on a member, answer 142; a COLUMN_HOLED part not against a column, below); the
        window on the facade and the fill keeping the tower's clear bands (band_misses); check_roof_head; an INFO line
        (pieces by member and facet, depths, the fill's parts by component). windows {towerKey: [window]}, the Facade
        table's when None. A kit tower (seoul_towers.is_kit) has no curtain wall, so no recess, window, rule facade or
        clear bands to read: its one line is no part of the section within CLEAR of an exposed member (the same guards),
        but the tower's face rows (FACE: the skin's slots, pier stone, reveals, joints and steps) keep only SET off the
        steel (no intersection, no z-fight), and a row whose plan centre stands in one of the member's housings
        (housings {towerKey: [Housing]}, none when None; a column's by its plan centre, a beam's by either end) is its
        stone
    Housing(poly, z0, z1): a housing's plan polygon and heights; housings(spec) -> [Housing]: a kit tower spec's
        EDGE_FIN proud solids (a pilaster or fin), each its outline at its foot with its back corners pushed back the
        skin's RECESS (the stone the skin leaves behind its stone cut houses the part behind the face)
    band_misses(view, tower, fill_parts, bands) -> {role: count}: the fill's parts that don't keep the clear bands as
        the rule does, each part at its corners' middle height: glass or a closure in a band but not clear
        (ST.FIN_CLEAR), or out of every band but not the tower's glass; a slab edge or spandrel of a floor line inside
        a band (ST.in_band); a lit panel or person on a floor the rule doesn't light (ST.is_lit with the bands)
    check_roof_head(tower, plan, band) -> [(passed, message)]: wherever an element of the roof's spring band meets one
        of the plan's members (seoul_towers_facade_recess.band_meets), the plan's rows still step in at the member's
        depth on each facet it steps (at its piece's middle) RECESS_ROOF_GAP over the element's top: the recess's
        soffit clears the shoes and the slot band; the soffits by facet (0-based) in its message
    check_fills(towers, tables) -> [(passed, message)]: per tower with a fill, no recess fill part overlapping a roof
        seat part by more than CORNER_TOL (one filler per facade cell) and no part of either fill reaching into the
        rule's facade cell on a facet no window holds (its shell short of each corner's margin, where two facets meet;
        the part's plan sections at SLICES heights) by more than TOUCH_TOL; two fills' parts meeting at a corner of the
        loft (_at_corner) are the corner's, as the rule's own facets' are; a kit tower has no rule facade and no recess
        fill, so none of its lines
    checks(ctx, tables) -> [(passed, message)]: check_recess (on the roof's spring bands and the kit towers'
        housings, seoul_towerkit_face.tower_spec's) and check_fills on the
        section, s3's envelope role names
        against the module's mirrors, and one line when no rig member stands at a facade

The intended penetrations, each held by its owner's own check: below the lobby band's top the raft (which hosts the
footings and the columns' feet, answer 90; seoul_towers_venue_checks' RAFT_HOSTS) and the lobby's plates (which
seoul_towers_lobby_design_checks.check_rig holds COLUMN_GAP off the columns) are the lobby's and the venue checks', so
the guard starts at LOBBY_TOP; above it, a plate cut round the columns (Meta component in
seoul_towers_layout.COLUMN_HOLED) is held off every envelope but a column's (COLUMN_ROLES), which it stands round in a
COLUMN_GAP hole.
"""
import math
import sys
from dataclasses import dataclass
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import seoul_production_rig as RIG  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_towerkit_face as FQ  # noqa: E402
import seoul_towerkit_skin as KSK  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_facade_recess as RC  # noqa: E402
import seoul_towers_facade_recess_geom as G  # noqa: E402
import seoul_towers_fill_cuts as FC  # noqa: E402
import seoul_towers_roof_seat as RS  # noqa: E402
import seoul_towers_roof_seat_checks as RSC  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from seoul_towers_layout import COLUMN_HOLED, MCOL, PCOL, View  # noqa: E402
from seoul_towers_lobby_design_checks import COLUMN_ROLES  # noqa: E402

SEATED = (RS.SHOE_ROLE,)   # the Meta components that seat on a rig member (answer 142: the roof's shoes)
CORNER_TOL = RC.GLASS_T / 2   # two fills' parts overlapping by less than this meet at a corner (two facets' glass
                              # wedges cross at the mitre, as the rule's own do); one cell filled twice overlaps by
                              # a whole glass thickness
SLICES = 3                    # check_fills: sections through each part, at the middles of this many equal bands
FACE = (KV.PIECE_SLOT, KSK.COMPONENT_REVEAL, KSK.COMPONENT_JOINT, KSK.COMPONENT_STEP)   # a kit tower's face rows
HALF = 0.5


@dataclass(frozen=True)
class Housing:
    poly: list
    z0: float
    z1: float


def housings(spec):
    """A kit tower spec's EDGE_FIN proud solids as housings (module docstring): each outline's two front corners, then
    its two back corners on the face's line (seoul_towerkit_fin's order), the back ones pushed back RECESS."""
    out = []
    for p in spec.proud:
        if p.kind != KV.EDGE_FIN:
            continue
        for o in p.outlines(p.z0):
            n = TR.sub((*o[0], 0.0), (*o[3], 0.0))
            ln = TR.length(n)
            back = [(q[0] - n[0] / ln * KSK.RECESS, q[1] - n[1] / ln * KSK.RECESS) for q in o[2:]]
            out.append(Housing([o[0], o[1], *back], p.z0, p.z1))
    return out


def _homes_of(env, top, homes):
    """The housings env stands in (over its heights): a column's by its plan centre, a beam's by either end."""
    z0, z1 = RC.zrange(env)
    z1 = z1 if top is None else top
    mine = [h for h in homes if h.z0 < z1 and z0 < h.z1]
    c = env[RC.ENV_C]
    if env[RC.ENV_ROLE] != RC.ROLE_BEAM:
        return [h for h in mine if G.inside(c[:2], h.poly)]
    yaw, half = math.radians(env[RC.ENV_YAW]), env[RC.ENV_S][0] * HALF
    ends = [(c[0] + k * math.cos(yaw) * half, c[1] + k * math.sin(yaw) * half) for k in (-1, 1)]
    return [h for h in mine if any(G.inside(p, h.poly) for p in ends)]


def _centre(row):
    cs = SR.corners(row)
    return (sum(p[0] for p in cs) / len(cs), sum(p[1] for p in cs) / len(cs))


def _guard(env, top=None, grow=RC.CLEAR):
    """The envelope's box grown by grow all round (its top raised to top when given) from the lobby band's top up:
    corners and axes."""
    z0, z1 = RC.zrange(env)
    z1 = z1 if top is None else top
    rect = RC.plan_rect(env, grow)
    zs = (max(z0 - grow, ST.LOBBY_TOP), z1 + grow)
    yaw = math.radians(env[RC.ENV_YAW])
    axes = [(math.cos(yaw), math.sin(yaw), 0.0), (-math.sin(yaw), math.cos(yaw), 0.0), (0.0, 0.0, 1.0)]
    return [(p[0], p[1], z) for p in rect for z in zs], axes


def _part_dirs(row, corners):
    """A part's face normals and edge directions from its corners (seoul_rows.corners' order)."""
    if row[PCOL["shape"]] == SR.SHAPE_WEDGE:
        x, y, z = TR.sub(corners[2], corners[0]), TR.sub(corners[1], corners[0]), TR.sub(corners[0], corners[4])
        slope = TR.sub(corners[1], corners[4])
        return [x, y, z, TR.cross(x, slope)], [x, y, z, slope]
    x, y, z = TR.sub(corners[4], corners[0]), TR.sub(corners[2], corners[0]), TR.sub(corners[1], corners[0])
    return [x, y, z], [x, y, z]


def _meets(row, guard, tol=RC.TOUCH_TOL):
    """A Parts row (box or wedge) and a guard box overlap by more than tol (separating axes)."""
    pc = SR.corners(row)
    gc, gaxes = guard
    for i in range(3):
        if min(p[i] for p in pc) >= max(p[i] for p in gc) - tol or min(p[i] for p in gc) >= max(p[i] for p in pc) - tol:
            return False
    faces, edges = _part_dirs(row, pc)
    for ax in faces + gaxes + [TR.cross(a, b) for a in edges for b in gaxes]:
        ln = TR.length(ax)
        if ln < RC.SAT_EPS:
            continue
        ax = TR.scale(ax, 1 / ln)   # short edges' crosses stay axes (TR.unit refuses under UNIT_EPS)
        pa, pb = [TR.dot(p, ax) for p in pc], [TR.dot(p, ax) for p in gc]
        if min(pa) >= max(pb) - tol or min(pb) >= max(pa) - tol:
            return False
    return True


def _shell(tower, k, z):
    """The rule's facade on facet k at z: SLAB_OUT outside the outline to DEEP, between the mitres."""
    poly = ST.envelope(tower, z)
    out, inn = ST.inset(poly, -RC.SLAB_OUT), ST.inset(poly, RC.DEEP)
    k1 = (k + 1) % len(poly)
    return [out[k], out[k1], inn[k1], inn[k]]


def rule_hits(tower, windows, env, top=None):
    """[(k, z)]: the rule's facade outside the windows within CLEAR of the envelope, every Z_STEP above the lobby
    band."""
    z0, z1 = RC.zrange(env)
    z0, z1 = max(z0 - RC.CLEAR, ST.LOBBY_TOP), min((z1 if top is None else top) + RC.CLEAR, tower["top"])
    if z1 <= z0:
        return []
    rect, out = RC.plan_rect(env, RC.CLEAR), []
    for z in RC.levels(tower, z0, z1, RC.Z_STEP):
        for k in range(tower["sides"]):
            if any(w[RC.W_Z0] <= z <= w[RC.W_Z1] for w in ST.window_holds(windows, k)):
                continue
            if G.overlap(_shell(tower, k, z), rect, RC.TOUCH_TOL):
                out.append((k, z))
    return out


def _fill_parts(view, tower):
    """The decoded rows of the tower's recess chunks, with their Meta components."""
    comp = SR.FIELDS[SR.KEY_META].index("component")
    out = []
    for m, row in enumerate(view.models, start=1):
        if row[MCOL["name"]].startswith(tower["key"] + RC.RECESS_MARK):
            out += [(i, view.metas[view.col(i, "meta") - 1][comp]) for i in view.under(m)]
    return out


def _floor_of(tower, z, below):
    """(j, z) of the floor line nearest z, or (below) of the highest at or under z; None under the first."""
    lines = ST.floor_lines(tower)
    if below:
        under = [(j, zf) for j, zf in lines if zf <= z]
        return under[-1] if under else None
    return min(lines, key=lambda line: abs(line[1] - z))


def band_misses(view, tower, fill_parts, bands):
    """{role: count} of the fill's parts that don't keep the clear bands (the module docstring's band_misses), each
    part at its corners' middle height."""
    glass = (RC.ROLE["glass"], RC.ROLE["closure"])
    floors = (RC.ROLE["slab"], RC.ROLE["spandrel"])
    lit = (RC.ROLE["lit"], RC.ROLE["person"])
    out = {}
    for i, role in fill_parts:
        zs = [c[2] for c in SR.corners(view.parts[i - 1])]
        z = (min(zs) + max(zs)) / 2
        if role in glass:
            want = ST.FIN_CLEAR if ST.in_band(z, bands) else ST.FIN_GLASS
            missed = view.col(i, "finish") != want
        elif role in floors:
            missed = ST.in_band(_floor_of(tower, z, False)[1], bands)
        elif role in lit:
            at = _floor_of(tower, z, True)
            missed = at is None or not ST.is_lit(tower, at[0], at[1], bands)
        else:
            continue
        if missed:
            out[role] = out.get(role, 0) + 1
    return out


def _window(tables, key):
    for f in tables.get("Facade", {}).get("towers", []):
        if f["key"] == key:
            return f.get("windows", []), f["clearBands"]
    return [], []


def _guards_for(view, i, comp, guards, steel):
    """The guards row i is held off: a roof seat shoe (SEATED: it seats on a member, answer 142) only off the steel
    itself (touching allowed), a COLUMN_HOLED plate off every member but a column (it stands round one in its hole),
    every other row CLEAR off it."""
    component = view.metas[view.col(i, "meta") - 1][comp] if view.col(i, "meta") != 0 else None
    if component in SEATED:
        return steel
    if component in COLUMN_HOLED:
        return [(e, g) for e, _, g in guards if e[RC.ENV_ROLE] not in COLUMN_ROLES]
    return [(e, g) for e, _, g in guards]


def _middle(tower, k, piece, z):
    """A piece's middle along facet k at z (its ends None at the facet's vertices)."""
    poly = ST.envelope(tower, z)
    a, b = piece
    return ((0.0 if a is None else a) + (math.dist(poly[k], poly[(k + 1) % len(poly)]) if b is None else b)) / 2


def check_roof_head(tower, p, band):
    gap = RC.RECESS_ROOF_GAP
    short, met, tops = [], set(), []
    for m in p["members"]:
        for e in band:
            if not RC.band_meets(m["near"], m["z0"], m["z1"], e):
                continue
            z = e[2] + gap
            tops.append(e[2])
            met |= set(m["hits"])
            short += [(m["env"][RC.ENV_ID], k, round(z, 3)) for k, piece in sorted(m["hits"].items())
                      if RC.depth_at(RC.profile_at(p, z), k, _middle(tower, k, piece, z)) < m["depth"] - RC.SAT_EPS]
    if not tops:
        return [(True, f"{tower['key']}: the roof's spring band ({len(band)} elements) meets no recess member")]
    soffits = {k: round(max(r["z1"] for r in p["rows"] if any(d > 0 for _, _, d in r["profile"].get(k, ()))), 3)
               for k in sorted(met)}
    return [(not short, f"{tower['key']}: the recess's soffit stands RECESS_ROOF_GAP {gap} over the roof's spring "
                        f"band wherever the band meets it (band top {max(tops):.3f}; soffit z by facet {soffits}): "
                        f"{len(short)} short {short[:6]}")]


def _others(view, comp, guards, steel, own):
    """{(component, member id)} of the section's parts not in own within their guards (_guards_for) of a member."""
    return sorted({(view.metas[view.col(i, "meta") - 1][comp], e[RC.ENV_ID])
                   for i in range(1, len(view.parts) + 1) if i not in own
                   for e, g in _guards_for(view, i, comp, guards, steel) if _meets(view.parts[i - 1], g)})


def _kit_lines(view, comp, tower, envelopes, homes):
    """A kit tower's line (module docstring): no part of the section within CLEAR of an exposed member, its face rows
    within SET only, a row in one of the member's housings excepted (none when none stands at it)."""
    members = RC.exposed(tower, envelopes)
    if not members:
        return []
    guards = [(e, top, _guard(e, top)) for e, top in members]
    steel = [(e, _guard(e, top, 0.0)) for e, top in members]
    near = {e[RC.ENV_ID]: _guard(e, top, ST.SET) for e, top in members}
    held = {e[RC.ENV_ID]: _homes_of(e, top, homes) for e, top in members}
    others = set()
    for i in range(1, len(view.parts) + 1):
        row = view.parts[i - 1]
        component = view.metas[view.col(i, "meta") - 1][comp] if view.col(i, "meta") != 0 else None
        for e, g in _guards_for(view, i, comp, guards, steel):
            key = e[RC.ENV_ID]
            hit = _meets(row, near[key], 0.0) if component in FACE else _meets(row, g)
            if hit and not any(G.inside(_centre(row), h.poly) for h in held[key]):
                others.add((component, key))
    return [(not others, f"{tower['key']}: no part of the section within CLEAR {RC.CLEAR} of its {len(members)} "
                         f"exposed rig members, the face within SET {ST.SET} (a kit tower: no recess; housed in "
                         f"{ {k: len(v) for k, v in held.items() if v} } housings): {sorted(others)}")]


def check_recess(towers, tables, envelopes, windows=None, springs=None, housings=None):
    """windows {towerKey: [window]} (the Facade table's when None); springs {towerKey: band} (none when None);
    housings {towerKey: [Housing]} (none when None)."""
    view = View(tables)
    out = []
    comp = SR.FIELDS[SR.KEY_META].index("component")
    springs = {} if springs is None else springs
    homes = {} if housings is None else housings
    for t in towers:
        if ST.is_kit(t):
            out += _kit_lines(view, comp, t, envelopes, homes.get(t["key"], []))
            continue
        p = RC.plan(t, envelopes, springs.get(t["key"], ()))
        if p is None:
            continue
        mine, bands = _window(tables, t["key"])
        mine = mine if windows is None else windows.get(t["key"], [])
        guards = [(e, top, _guard(e, top)) for e, top in RC.exposed(t, envelopes)]
        steel = [(e, _guard(e, top, 0.0)) for e, top in RC.exposed(t, envelopes)]
        fill_parts = _fill_parts(view, t)
        own = {i for i, _ in fill_parts}
        fill_hits = sorted({e[RC.ENV_ID] for i, _ in fill_parts for e, _, g in guards if _meets(view.parts[i - 1], g)})
        rule = {e[RC.ENV_ID]: len(got) for e, top, _ in guards if (got := rule_hits(t, mine, e, top))}
        others = _others(view, comp, guards, steel, own)
        missed = band_misses(view, t, fill_parts, bands)
        onto = all(ST.LOBBY_TOP <= w[RC.W_Z0] and w[RC.W_Z1] <= t["top"] for w in mine)
        roles = {}
        for _, role in fill_parts:
            roles[role] = roles.get(role, 0) + 1
        bays = {m["env"][RC.ENV_ID]: {k: m["hits"][k] for k in sorted(m["hits"])} for m in p["members"]}
        out += [
            (p["window"] in mine and not fill_hits and not rule,
             f"{t['key']}: the glass steps behind {len(guards)} rig members; no fill part ({fill_hits}) and no rule "
             f"facet height outside the window ({rule}) within CLEAR {RC.CLEAR} of one"),
            (not others, f"{t['key']}: no other part of the section within CLEAR of an exposed member: {others}"),
            (onto and not missed,
             f"{t['key']}: window {p['window']} on the facade, the fill keeping the clear bands {bands} as the rule "
             f"(misses by role {missed})"),
            *check_roof_head(t, p, springs.get(t["key"], ())),
            (True, f"INFO {t['key']} recess: pieces (s0, s1; None at a vertex) by member and facet {bays}, depths "
                   f"{ {m['env'][RC.ENV_ID]: round(m['depth'], 2) for m in p['members']} }, fill {len(fill_parts)} "
                   f"parts {roles}")]
    return out


def _hull(points):
    """The convex hull of plan points, CCW (monotone chain)."""
    pts = sorted(set(points))
    if len(pts) < 3:
        return pts

    def turn(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and turn(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and turn(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def _seat_parts(view, tower):
    """The Parts indices under the tower's roof seat model (seoul_towers_roof_seat.M_SEAT)."""
    model = view.model_named(RS.M_SEAT, view.model_named(tower["key"], 0))
    return list(view.under(model)) if model else []


def _slice(corners, z):
    """A convex solid's plan section at height z (the hull of where the segments between its corners cross z)."""
    pts = []
    for i, a in enumerate(corners):
        for b in corners[i + 1:]:
            if (a[2] - z) * (b[2] - z) < 0:
                t = (z - a[2]) / (b[2] - a[2])
                pts.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return _hull(pts)


def _cell(tower, k, z):
    """Facet k's facade cell at z: its shell (SLAB_OUT outside the outline to DEEP) short of each corner by the
    corner's margin (seoul_towers_fill_cuts.corner_margin: where the facet edge member and the facets' ends meet)."""
    poly = ST.envelope(tower, z)
    n = len(poly)
    a, b = poly[k], poly[(k + 1) % n]
    ln = math.dist(a, b)
    d = ((b[0] - a[0]) / ln, (b[1] - a[1]) / ln)
    nin = (-d[1], d[0])
    s0, s1 = FC.corner_margin(poly, k), ln - FC.corner_margin(poly, (k + 1) % n)
    return [(a[0] + d[0] * s + nin[0] * dp, a[1] + d[1] * s + nin[1] * dp)
            for s, dp in ((s0, -RC.SLAB_OUT), (s1, -RC.SLAB_OUT), (s1, RC.DEEP), (s0, RC.DEEP))]


def _rule_spill(view, tower, i, windows):
    """[(k, z)]: the rule's facets no window holds whose cell (_cell) part i's section meets by more than TOUCH_TOL,
    at SLICES heights through it on the facade."""
    corners = view.corners(i)
    lo, hi = max(min(c[2] for c in corners), ST.LOBBY_TOP), min(max(c[2] for c in corners), tower["top"])
    if hi <= lo:
        return []
    free = [k for k in range(tower["sides"]) if not ST.window_holds(windows, k)]
    out = []
    for j in range(SLICES):
        z = lo + (hi - lo) * (j + 0.5) / SLICES
        cut = _slice(corners, z)
        if len(cut) >= 3:
            out += [(k, z) for k in free if G.overlap(_cell(tower, k, z), cut, RC.TOUCH_TOL)]
    return out


def _at_corner(tower, a, b):
    """Two parts' boxes (aabb) overlap at a corner of the loft: the middle of their overlap within a corner's margin
    and the slab edges' reach (SLAB_OUT) of a vertex, where two facets' parts meet as the rule's own do."""
    lo, hi = [max(a[0][i], b[0][i]) for i in range(3)], [min(a[1][i], b[1][i]) for i in range(3)]
    mid = ((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2)
    z = min(max((lo[2] + hi[2]) / 2, ST.LOBBY_TOP), tower["top"])
    poly = ST.envelope(tower, z)
    return any(math.dist(mid, v) <= FC.corner_margin(poly, k) + RC.SLAB_OUT for k, v in enumerate(poly))


def check_fills(towers, tables):
    """Per tower with a fill: no part of the recess fill meets a part of the roof seat's (one filler per facade cell)
    by more than TOUCH_TOL, and no part of either fill reaches into the rule's facade on a facet no window holds."""
    view = View(tables)
    out = []
    for t in towers:
        if ST.is_kit(t):   # no rule facade and no recess fill (the module docstring)
            continue
        windows, _ = _window(tables, t["key"])
        recess = [i for i, _ in _fill_parts(view, t)]
        seat = _seat_parts(view, t)
        if not recess and not seat:
            continue
        boxes = {i: view.corners(i) for i in recess + seat}
        bounds = {i: RSC.aabb(c) for i, c in boxes.items()}
        both = sorted((a, b) for a in recess for b in seat if RSC.aabbs_meet(bounds[a], bounds[b], CORNER_TOL)
                      and RSC.overlap(boxes[a], boxes[b], CORNER_TOL) and not _at_corner(t, bounds[a], bounds[b]))
        spill = sorted({i for i in recess + seat if _rule_spill(view, t, i, windows)})
        out += [(not both, f"{t['key']}: the recess fill ({len(recess)} parts) and the roof seat's ({len(seat)}) "
                           f"never fill one cell: {len(both)} overlapping pairs {both[:4]}"),
                (not spill, f"{t['key']}: no fill part reaches the rule's facade on a facet no window holds: "
                            f"{len(spill)} do {spill[:6]}")]
    return out


def checks(ctx, tables):
    envelopes = RC.rig_envelopes(ctx)
    towers = ST.tower_records(ctx)
    for name, mine in RC.RIG_ROLE_NAMES.items():
        theirs = getattr(RIG, name, None)
        if theirs is not None and theirs != mine:
            return [(False, f"seoul_towers_facade_recess: {name} is {theirs!r} in s3's rig, {mine!r} here")]
    homes = {t["key"]: housings(FQ.tower_spec(ctx, t["key"])) for t in towers
             if ST.is_kit(t) and RC.exposed(t, envelopes)}
    got = (check_recess(towers, tables, envelopes, springs=RS.roof_bands(ctx), housings=homes)
           + check_fills(towers, tables))
    if not got:
        return [(True, f"no rig member stands at a tower's facade ({len(envelopes)} rig envelopes): no recess")]
    return got
