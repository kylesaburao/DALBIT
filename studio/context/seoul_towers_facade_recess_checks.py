#!/usr/bin/env python3
"""The towers' facade recesses' checks (seoul_towers_facade_recess, brief 42, s4; answers 117, 118 and 137).

API
    rule_hits(tower, windows, env, top=None) -> [(k, z)]: the rule's facade (its shell, SLAB_OUT outside the outline
        to the glass's inner face) outside the windows within CLEAR of the envelope, every Z_STEP above the lobby band
    check_recess(towers, tables, envelopes, windows=None, raft_top=None) -> [(passed, message)]: per tower with a
        recess, no part of its fill (its <key>_Recess_<n> chunks) and no rule facet height outside its window within
        CLEAR of an exposed member's envelope (separating axes, TOUCH_TOL); no other part of the section either
        (listed by Meta component) but the intended penetrations (hosted, below); the window on the facade and the
        fill keeping the tower's clear bands (band_misses); an INFO line (pieces by member and facet, depths, the
        fill's parts by component). windows {towerKey: [window]}, the Facade table's when None; raft_top the rafts'
        top (seoul_towers.foundation_top)
    band_misses(view, tower, fill_parts, bands) -> {role: count}: the fill's parts that don't keep the clear bands as
        the rule does, each part at its corners' middle height: glass or a closure in a band but not clear
        (ST.FIN_CLEAR), or out of every band but not the tower's glass; a slab edge or spandrel of a floor line inside
        a band (ST.in_band); a lit panel or person on a floor the rule doesn't light (ST.is_lit with the bands)
    checks(ctx, tables) -> [(passed, message)]: check_recess on the section, s3's envelope role names against the
        module's mirrors, and one line when no rig member stands at a facade

The intended penetrations (hosted), each held by its owner's own check, so the "no other part" line skips them:
- a raft row (Meta component seoul_towers.FOUNDATION_COMPONENT) against a RAFT_HOSTS envelope (answer 90: the raft
  hosts the footings and the columns' feet, no pockets; seoul_towers_venue_checks' (a)): a footing not at all, a
  column only above raft_top (its whole height when raft_top is None);
- a design lobby plate cut round the columns (Meta component in seoul_towers_layout.COLUMN_HOLED) against a column's
  envelope (seoul_towers_lobby_design_checks.COLUMN_ROLES): the column stands in the plate's COLUMN_GAP hole, which
  seoul_towers_lobby_design_checks.check_rig holds.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import seoul_production_rig as RIG  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towers_facade_recess as RC  # noqa: E402
import seoul_towers_facade_recess_geom as G  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
from seoul_towers_layout import COLUMN_HOLED, MCOL, PCOL, View  # noqa: E402
from seoul_towers_lobby_design_checks import COLUMN_ROLES  # noqa: E402
from seoul_towers_venue_checks import RAFT_HOSTS  # noqa: E402


def _guard(env, top=None, bottom=None):
    """The envelope's box grown by CLEAR all round (its top raised to top, its foot cut at bottom, when given): corners
    and axes."""
    z0, z1 = RC.zrange(env)
    z1 = z1 if top is None else top
    rect = RC.plan_rect(env, RC.CLEAR)
    zs = (z0 - RC.CLEAR if bottom is None else max(z0 - RC.CLEAR, bottom), z1 + RC.CLEAR)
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
        if TR.length(ax) < RC.SAT_EPS:
            continue
        ax = TR.unit(ax)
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


def _hosted(component, env, top, raft_top):
    """The guard a part of this Meta component is held to for the "no other part" line: the plain guard, None for an
    intended penetration it isn't tested against at all, or a raft's guard cut at raft_top (module docstring)."""
    role = env[RC.ENV_ROLE]
    if component in COLUMN_HOLED and role in COLUMN_ROLES:
        return None
    if component == ST.FOUNDATION_COMPONENT and role in RAFT_HOSTS:
        if role != RIG.ENVELOPE_COLUMN:
            return None
        return _guard(env, top, raft_top)
    return _guard(env, top)


def _others(view, own, guards, raft_top):
    """(Meta component, envelope id) of every part outside own within CLEAR of a guard, the hosted penetrations
    skipped."""
    comp = SR.FIELDS[SR.KEY_META].index("component")
    out = set()
    for i in range(1, len(view.parts) + 1):
        if i in own:
            continue
        meta = view.col(i, "meta")
        component = view.metas[meta - 1][comp] if meta != 0 else None
        for e, top, g in guards:
            if not _meets(view.parts[i - 1], g):
                continue
            hosted = _hosted(component, e, top, raft_top)
            if hosted is not None and _meets(view.parts[i - 1], hosted):
                out.add((component, e[RC.ENV_ID]))
    return sorted(out, key=str)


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


def check_recess(towers, tables, envelopes, windows=None, raft_top=None):
    """windows {towerKey: [window]} (the Facade table's when None); raft_top the rafts' top."""
    view = View(tables)
    out = []
    for t in towers:
        p = RC.plan(t, envelopes)
        if p is None:
            continue
        mine, bands = _window(tables, t["key"])
        mine = mine if windows is None else windows.get(t["key"], [])
        guards = [(e, top, _guard(e, top)) for e, top in RC.exposed(t, envelopes)]
        fill_parts = _fill_parts(view, t)
        own = {i for i, _ in fill_parts}
        fill_hits = sorted({e[RC.ENV_ID] for i, _ in fill_parts for e, _, g in guards if _meets(view.parts[i - 1], g)})
        rule = {e[RC.ENV_ID]: len(got) for e, top, _ in guards if (got := rule_hits(t, mine, e, top))}
        others = _others(view, own, guards, raft_top)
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
            (True, f"INFO {t['key']} recess: pieces (s0, s1; None at a vertex) by member and facet {bays}, depths "
                   f"{ {m['env'][RC.ENV_ID]: round(m['depth'], 2) for m in p['members']} }, fill {len(fill_parts)} "
                   f"parts {roles}")]
    return out


def checks(ctx, tables):
    envelopes = RC.rig_envelopes(ctx)
    towers = ST.tower_records(ctx)
    for name, mine in RC.RIG_ROLE_NAMES.items():
        theirs = getattr(RIG, name, None)
        if theirs is not None and theirs != mine:
            return [(False, f"seoul_towers_facade_recess: {name} is {theirs!r} in s3's rig, {mine!r} here")]
    got = check_recess(towers, tables, envelopes, raft_top=ST.foundation_top(ctx))
    if not got:
        return [(True, f"no rig member stands at a tower's facade ({len(envelopes)} rig envelopes): no recess")]
    return got
