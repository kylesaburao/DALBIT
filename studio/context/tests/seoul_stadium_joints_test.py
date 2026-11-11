"""Offline test of the Seoul 2100 stadium's joints (seoul_stadium_joints.py) and the towers' joint records it reads
(seoul_stadium.tower_joint), on the real plan core's ctx (seoul_plan.Ctx over the archive).

Run from the repo root: python3 studio/context/tests/seoul_stadium_joints_test.py

It checks the half-angle against its derivation from the exits, the wedge (its edges on the outer exits' frame
edges, the bearing inside, the next exits outside), the six exits the joints hold, the seam (each facet's band from
the glazing's outer face to the slab's edge split exactly into the cut and the kept pieces), the stand-in joint
record's fields and its derived values (edges on the seam, the width, the arch spring the end nearer the arrival,
none for the tower at GalleryA), that which tower stands at which joint follows the records' centres and not their
names (swapped records swap the joints; two towers nearest one joint raise), the arch springs as angles and the end
screens (one per joint, its bays covering the joint's arc end ray to end ray, its floor the ring top and not the
terrace's floor); then builds the
section and runs the joint checks on its parts, and that a part dropped into a joint's middle lane fails them. The
seam's facets' concourse regions cover the band from the concourse's edge to the slab's edge less the seam cut. The
lobby cut: a fake lobby outline per tower (notched, reaching inside the seam and past the slab's edge, its radii from
dims) cuts the concourse slab (lobby_cuts' pieces apart, CCW, their area the outline's inside the slab's edge less
inside the concourse's edge and the seam cuts, clipped whole rather than per triangle and region), the floor built on
them passes its own checks with no slab row left over any outline, lobby_checks passes on those rows and fails,
naming the tower and the row, on a slab-deep block dropped inside one outline; with no lobbies it gives no result.
The arc cut: an outline per tower following an arc inside the seam (ARC_POINTS points over half the joint's arc, so
its edges run nearly along the floor's strips in each facet) and closed past the slab's edge: the same area, the
floor's checks all pass, some strips are left open and each of them is thinner than the floor's STRIP_MIN, and
lobby_checks passes. tower_lobbies on a fake s4 module (seoul_stadium.LOBBY_PLAN) whose design_lobby(ctx, name)
returns those outlines gives them per tower name; a module here without design_lobby raises ImportError; none gives
None and the one LOBBY_PROVISIONAL line. Ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
"""
from __future__ import annotations

import importlib.machinery
import math
import os
import sys
import types
from typing import Any, Optional

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))

import seoul_plan  # noqa: E402
import seoul_rows as rows  # noqa: E402
import seoul_stadium as facade  # noqa: E402
import seoul_stadium_checks as sc  # noqa: E402
import seoul_stadium_dims as dims  # noqa: E402
import seoul_stadium_floor as fl  # noqa: E402
import seoul_stadium_geom as geom  # noqa: E402
import seoul_stadium_joints as joints  # noqa: E402

TOL = 1e-6            # metres or studs: two values this close are equal
NUDGE = 0.01          # metres: a point this far past an edge is on that side of it
EXITS_PER_JOINT = 2   # answer 91
BLOCK = 2.0           # studs: the dropped block's side and height
BLOCK_FINISH = rows.FINISH_PALETTE + "Concrete"   # any finish: the checks read geometry only
BLOCK_ID, BLOCK_GROUP = "house.test.block.001", "test"   # the dropped block's meta

# A fake lobby outline about each joint's bearing, (radial, across) archive metres in the bearing's frame: notched,
# from inside the seam (dims.FIN_R0) out past the slab's edge (dims.SLAB_R), so it cuts kept slab, not only the seam's.
KEPT_DEPTH = dims.FIN_R0 - dims.CONCOURSE_R0               # the kept concourse inside the seam, radially
FAKE_IN = dims.FIN_R0 - KEPT_DEPTH / 6                     # the outline's inner edge
FAKE_NOTCH = dims.FIN_R0 - KEPT_DEPTH / 15                 # its notch's edge, nearer the seam
FAKE_OUT = dims.SLAB_R + (dims.SLAB_R - dims.CONCOURSE_R0) / 4   # its outer edge, past the slab's
FAKE_ACROSS = dims.FIN_R0 * math.sin(math.radians(dims.JOINT_HALF_DEG)) / 4   # half its width, inside the arc
FAKE_LOBBY = ((FAKE_IN, -FAKE_ACROSS), (FAKE_OUT, -FAKE_ACROSS), (FAKE_OUT, FAKE_ACROSS), (FAKE_NOTCH, FAKE_ACROSS),
              (FAKE_NOTCH, 0.0), (FAKE_IN, 0.0))
# An arc-following outline per joint: ARC_POINTS points on the arc at ARC_R over half the joint's arc either side of
# the bearing (off the bay lines, so its edges run nearly, not exactly, along each facet's chord), closed past the
# slab's edge; s4's lobby outlines follow arcs the same way.
ARC_POINTS = 33
ARC_R = dims.FIN_R0 - KEPT_DEPTH / 4
ARC_HALF_DEG = dims.JOINT_HALF_DEG / 2

results: list[tuple[bool, str]] = []


def check(passed: bool, msg: str) -> None:
    results.append((bool(passed), msg))
    print("%s %s" % ("PASS" if passed else "FAIL", msg))


def _ctx() -> Any:
    objects, constants, _ = seoul_plan.load_archive()
    return seoul_plan.Ctx(objects, constants)


def _inside(region: joints.Region, p: tuple[float, float]) -> bool:
    return all(a * p[0] + b * p[1] + c >= 0 for a, b, c in region)


def _polar(r: float, deg: float) -> tuple[float, float]:
    return (r * math.cos(math.radians(deg)), r * math.sin(math.radians(deg)))


def test_wedge() -> None:
    half = (dims.EXIT_CLEAR / 2 + dims.OPENING_FRAME) / dims.GLAZING_R
    check(abs(dims.JOINT_HALF_DEG - dims.JOINT_EXIT_OFFSET - math.degrees(half)) < TOL,
          "the half-angle %.4f deg: the exits' offset %.1f plus the far frame's arc on the glazing" % (
              dims.JOINT_HALF_DEG, dims.JOINT_EXIT_OFFSET))
    ok = True
    for _, deg, _ in dims.GALLERIES:
        region = joints.region(deg)
        hi = math.radians(deg + dims.JOINT_EXIT_OFFSET)
        u, n = (math.cos(hi), math.sin(hi)), (-math.sin(hi), math.cos(hi))
        edge = dims.EXIT_CLEAR / 2 + dims.OPENING_FRAME
        on = (dims.GLAZING_R * u[0] + edge * n[0], dims.GLAZING_R * u[1] + edge * n[1])
        ok = ok and _inside(region, _polar(dims.GLAZING_R, deg))
        ok = ok and _inside(region, (on[0] - NUDGE * n[0], on[1] - NUDGE * n[1]))
        ok = ok and not _inside(region, (on[0] + NUDGE * n[0], on[1] + NUDGE * n[1]))
        ok = ok and not _inside(region, _polar(dims.GLAZING_R, deg + 2 * dims.JOINT_EXIT_OFFSET + dims.BAY_DEG))
        ok = ok and len(joints.exits_of(deg)) == EXITS_PER_JOINT
    held = [e[0] for e in dims.EXITS if joints.host(e[1]) is not None]
    check(ok and len(held) == EXITS_PER_JOINT * len(dims.GALLERIES), "each wedge ends on its outer exits' frame edges "
          "and holds two exits: %s" % ", ".join(held))


def test_seam() -> None:
    ok, touched, regions_ok = True, 0, True
    for k in range(dims.RING_FACETS):
        band = joints._area(joints._band(k, dims.FIN_R0, dims.SLAB_R))
        keep = joints.seam_keep(k)
        cut = joints.seam_cut(k)
        whole = joints._area(joints._band(k, dims.CONCOURSE_R0, dims.SLAB_R))
        regions = sum(joints._area(p) for p in joints.concourse_regions(k))
        regions_ok = regions_ok and abs(regions - (whole - joints._area(cut))) < TOL
        if keep is None:
            ok = ok and len(cut) == 0
            continue
        touched += 1
        ok = ok and abs(joints._area(cut) + sum(joints._area(p) for p in keep) - band) < TOL
    check(ok and touched > 0, "the seam: %d facets' bands split exactly into the cut and the kept pieces" % touched)
    check(regions_ok, "the concourse regions: each facet's band from the concourse's edge to the slab's less its seam "
          "cut")


def test_records(ctx: Any) -> None:
    for key, deg, name, _ in facade.joints_at(ctx):
        j = facade._provisional_joint(ctx, name)
        missing = [f for f in facade.JOINT_FIELDS if f not in j]
        edges = j[facade.J_OPENING][facade.O_EDGES]
        on_seam = all(abs(math.dist(ctx.xy(0.0, 0.0), p) - ctx.studs(facade.ngon_reach(dims.FIN_R0, a))) < TOL
                      for p, a in zip(edges, (deg - dims.JOINT_HALF_DEG, deg + dims.JOINT_HALF_DEG)))
        width = abs(j[facade.J_OPENING][facade.O_WIDTH] - math.dist(*edges)) < TOL
        spring = j[facade.J_ARCH]
        ends = [e[facade.E_OUTER] for e in j[facade.J_TERRACE][facade.T_ENDS]]
        near = min(ends, key=lambda p: abs(facade.wrap(facade.archive_angle(ctx, p) - dims.ARRIVAL[1])))
        arch_ok = spring == near if key in facade_arch_keys() else spring is None
        check(len(missing) == 0 and on_seam and width and arch_ok, "%s's stand-in: fields %s, edges on the seam, width "
              "%.2f studs, arch spring %s" % (name, "complete" if len(missing) == 0 else missing,
                                              j[facade.J_OPENING][facade.O_WIDTH], spring))


def test_mapping(ctx: Any) -> None:
    records = {name: facade._provisional_joint(ctx, name) for name in facade.TOWER_NAMES}
    at = facade.towers_by_gallery(ctx, records)
    by_centre = {facade.nearest_gallery(ctx, r[facade.J_CENTRE])[0]: name for name, r in records.items()}
    check(at == by_centre, "each tower at the joint nearest its centre: %s" % at)
    a, b = facade.TOWER_NAMES[1], facade.TOWER_NAMES[2]
    swapped = dict(records)
    swapped[a], swapped[b] = records[b], records[a]
    flipped = facade.towers_by_gallery(ctx, swapped)
    want = {k: (b if n == a else a if n == b else n) for k, n in at.items()}
    check(flipped == want, "swapping %s's and %s's records swaps their joints: %s" % (a, b, flipped))
    crowded = dict(records)
    crowded[b] = records[a]
    try:
        facade.towers_by_gallery(ctx, crowded)
        raised = False
    except ValueError:
        raised = True
    check(raised, "two towers nearest one joint raise")


def facade_arch_keys() -> tuple[str, str]:
    import seoul_stadium_drum as drum

    return (drum.ARCH_FROM, drum.ARCH_TO)


def test_springs_and_screens(ctx: Any) -> None:
    springs = joints.arch_springs(ctx)
    check(sorted(springs) == sorted(facade_arch_keys()), "arch springs for %s at %s deg" % (
        ", ".join(sorted(springs)), ", ".join("%.2f" % springs[k] for k in sorted(springs))))
    # one screen per joint over its whole arc: catches a screen left per terrace end (the joint's middle bays behind
    # the joint block would stay unglazed) or a span short of an end ray
    screens = joints.screens(ctx)
    ok = len(screens) == len(dims.GALLERIES)
    for (key, deg, _, record), screen in zip(facade.joints_at(ctx), screens):
        lo, hi = dims.RING_PHASE + screen.k0 * dims.BAY_DEG, dims.RING_PHASE + (screen.k1 + 1) * dims.BAY_DEG
        a0, a1 = deg - dims.JOINT_HALF_DEG, deg + dims.JOINT_HALF_DEG
        ok = ok and screen.key == key and lo <= a0 < lo + dims.BAY_DEG and hi - dims.BAY_DEG < a1 <= hi
        ok = ok and abs(screen.z0 - record[facade.J_RING][facade.R_TOP] / ctx.studs(1.0)) < 1e-9
    check(ok, "%d end screens, one per joint, each over its end rays' bays grown to bay lines, from its ring top: %s"
          % (len(screens), ", ".join("%s bays %d to %d from %.2f m" % (s.key, s.k0, s.k1, s.z0) for s in screens)))
    # the floor is the ring top even where the terrace's floor differs: catches a screen still standing on T_Z
    real = facade.joints_at
    lifted = []
    for j in real(ctx):
        record = dict(j.record)
        record[facade.J_TERRACE] = dict(record[facade.J_TERRACE])
        record[facade.J_TERRACE][facade.T_Z] = record[facade.J_RING][facade.R_TOP] + ctx.z(dims.DRUM_TOP)
        lifted.append(j._replace(record=record))
    facade.joints_at = lambda c, log=None: lifted
    try:
        moved = joints.screens(ctx)
    finally:
        facade.joints_at = real
    check([s.z0 for s in moved] == [s.z0 for s in screens], "the screens' floors stay on the ring top with the "
          "terrace's floor raised (%s m)" % ", ".join("%.2f" % s.z0 for s in moved))


def test_section(ctx: Any) -> None:
    tables = facade.section(ctx)
    read = rows.reader(tables)
    found = joints.checks(ctx, read, read.decoded())
    for ok, msg in found:
        check(ok, "joints: " + msg)
    key, deg, _ = dims.GALLERIES[0]
    w = ctx.rows()
    model = w.model(key)
    meta = w.meta(BLOCK_ID, BLOCK_GROUP, key, key)
    x, y = ctx.xy(*_polar(dims.GLAZING_R, deg))
    w.box(x, y, ctx.z(dims.SLAB_TOP) + BLOCK / 2, BLOCK, BLOCK, BLOCK, ctx.yaw(deg), finish=BLOCK_FINISH, meta=meta,
          flags=rows.FLAG_STRUCTURAL, model=model)
    blocked = rows.reader(w.tables())
    failed = [m for ok, m in joints.checks(ctx, blocked, blocked.decoded()) if not ok]
    check(any(key in m and "middle" in m for m in failed), "a block dropped in %s's middle lane fails it" % key)


def _lobbies_from(ctx: Any, shape: Any) -> dict[str, facade.Lobby]:
    """A fake Lobby per tower at its joint, at the slab's z: shape(deg) is its outline's (radial, across) archive
    metres in the bearing's frame."""
    out = {}
    for j in facade.joints_at(ctx):
        a = math.radians(j.deg)
        radial, across = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
        outline = [ctx.xy(u * radial[0] + v * across[0], u * radial[1] + v * across[1]) for u, v in shape(j.deg)]
        out[j.name] = facade.Lobby(outline, ctx.z(dims.SLAB_BOTTOM), ctx.z(dims.SLAB_TOP))
    return out


def _fake_lobbies(ctx: Any) -> dict[str, facade.Lobby]:
    return _lobbies_from(ctx, lambda _deg: FAKE_LOBBY)


def _arc_shape(_deg: float) -> list[tuple[float, float]]:
    """The arc outline in the bearing's frame, CCW: out past the slab's edge at one end, along the far edge, back in
    at the other, then the arc at ARC_R."""
    ends = [math.radians(-ARC_HALF_DEG), math.radians(ARC_HALF_DEG)]
    out = [(FAKE_OUT * math.cos(a), FAKE_OUT * math.sin(a)) for a in ends]
    for i in range(ARC_POINTS):
        a = ends[1] - (ends[1] - ends[0]) * i / (ARC_POINTS - 1)
        out.append((ARC_R * math.cos(a), ARC_R * math.sin(a)))
    return out


def _arc_lobbies(ctx: Any) -> dict[str, facade.Lobby]:
    return _lobbies_from(ctx, _arc_shape)


def _slab_share(ctx: Any, outline: list[tuple[float, float]]) -> float:
    """The outline's area the floor keeps, clipped whole: inside the slab's edge less inside the concourse's edge
    and the seam cuts (Sutherland-Hodgman holds for a non-convex subject on a convex clip)."""
    c = ctx.xy(0.0, 0.0)
    rings = [geom.regular_polygon(c[0], c[1], ctx.studs(r), dims.RING_FACETS, ctx.yaw(dims.RING_PHASE))
             for r in (dims.SLAB_R, dims.CONCOURSE_R0)]
    seams = [[ctx.xy(*p) for p in joints.seam_cut(k)] for k in range(dims.RING_FACETS)]
    inside = joints._area(geom.clip_convex(outline, rings[0])) - joints._area(geom.clip_convex(outline, rings[1]))
    return inside - sum(joints._area(geom.clip_convex(outline, s)) for s in seams if len(s) > 0)


def _cut_floor(ctx: Any, label: str, lobbies: dict[str, facade.Lobby]) -> tuple[Any, Any]:
    """Cut the lobbies, check the pieces' area, build the floor on them and run its checks; (writer, record)."""
    outlines = [lobby.outline for lobby in lobbies.values()]
    pieces = joints.lobby_cuts(ctx, outlines)
    want = sum(_slab_share(ctx, o) for o in outlines)
    got = sum(joints._area(p) for p in pieces)
    left_out = sc.SLIVER_AREA * sum(len(geom.triangulate(o)) for o in outlines)   # lobby_cuts' slivers, at most
    apart = all(joints._area(geom.clip_convex(a, b)) <= geom.AREA_EPS for i, a in enumerate(pieces)
                for b in pieces[i + 1:])
    check(want > sc.SLIVER_AREA and abs(got - want) <= TOL * want + left_out and apart and all(
        geom._signed_area(p) > 0 for p in pieces), "%s: %d pieces, %.3f sq studs (the outlines' share of the kept "
          "slab %.3f), apart and CCW" % (label, len(pieces), got, want))
    ops = facade.peer_openings(ctx, log=lambda _line: None)
    ops[facade.OPEN_LOBBIES] = pieces
    w = ctx.rows()
    rec = fl.floor(ctx, w, ops)
    for ok, msg in fl.verify(ctx, w, rec):
        check(ok, "%s: %s" % (label, msg))
    read = rows.reader(w.tables())
    found = joints.lobby_checks(ctx, read, read.decoded(), lobbies)
    check(len(found) == len(dims.GALLERIES) and all(ok for ok, _ in found), "%s: the slab clear of every outline (%s)"
          % (label, "; ".join(m for _, m in found)))
    return w, rec


def test_arc_cut(ctx: Any) -> None:
    lobbies = _arc_lobbies(ctx)
    sizes = [len(lobby.outline) for lobby in lobbies.values()]
    _, rec = _cut_floor(ctx, "arc cut", lobbies)
    thin = all(geom.polygon_area(p) <= fl.STRIP_MIN * max(math.dist(p[i - 1], p[i]) for i in range(len(p)))
               for p in rec.dropped)
    check(min(sizes) >= ARC_POINTS and len(rec.dropped) > 0 and thin, "arc cut: outlines of %s points; %d strips "
          "left open, each thinner than %g studs (%.4f sq studs in all)" % (
              sizes, len(rec.dropped), fl.STRIP_MIN, sum(geom.polygon_area(p) for p in rec.dropped)))


def test_lobby_cut(ctx: Any) -> None:
    lobbies = _fake_lobbies(ctx)
    w, _ = _cut_floor(ctx, "lobby cut", lobbies)
    j = facade.joints_at(ctx)[0]
    meta = w.meta(BLOCK_ID, BLOCK_GROUP, j.key, j.key)
    x, y = _plan_centroid(lobbies[j.name].outline)
    z0, z1 = ctx.z(dims.SLAB_BOTTOM), ctx.z(dims.SLAB_TOP)
    row = w.box(x, y, (z0 + z1) / 2, BLOCK, BLOCK, z1 - z0, ctx.yaw(j.deg), finish=BLOCK_FINISH, meta=meta,
                flags=rows.FLAG_STRUCTURAL, model=w.model(j.key))
    read = rows.reader(w.tables())
    failed = [m for ok, m in joints.lobby_checks(ctx, read, read.decoded(), lobbies) if not ok]
    check(len(failed) == 1 and j.name in failed[0] and ("row %d " % row) in failed[0],
          "lobby cut: a slab-deep block inside %s's outline fails it, naming the row (%s)" % (j.name, failed))
    check(joints.lobby_checks(ctx, read, read.decoded(), None) == [], "lobby cut: no lobbies give no result")


def _fake_lobby_plan(lobbies: Optional[dict[str, facade.Lobby]]) -> types.ModuleType:
    """A stand-in for s4's lobby module: design_lobby(ctx, name) returning `lobbies` in its record shape (none with
    `lobbies` None). A spec, so sibling's find_spec finds it in sys.modules."""
    mod = types.ModuleType(facade.LOBBY_PLAN)
    mod.__spec__ = importlib.machinery.ModuleSpec(facade.LOBBY_PLAN, None)
    if lobbies is not None:
        def design_lobby(_ctx: Any, name: str) -> dict[str, Any]:
            if name not in lobbies:
                raise ValueError("fake design_lobby: %r" % name)
            lobby = lobbies[name]
            return {facade.P_LOBBY: list(lobby.outline),
                    facade.P_Z: {facade.Z_FLOOR_BOTTOM: lobby.z0, facade.Z_FLOOR_TOP: lobby.z1}}
        setattr(mod, facade.DESIGN_LOBBY, design_lobby)
    return mod


def _lobbies_with(ctx: Any, mod: Optional[types.ModuleType]) -> tuple[Any, list[str]]:
    """tower_lobbies(ctx) with `mod` as s4's lobby module, and the lines it logged. None stages it absent, whether or
    not its file is on this branch: a None entry in sys.modules makes find_spec return None."""
    lines: list[str] = []
    present = facade.LOBBY_PLAN in sys.modules
    saved = sys.modules.get(facade.LOBBY_PLAN)
    sys.modules[facade.LOBBY_PLAN] = mod  # type: ignore[assignment]
    try:
        return facade.tower_lobbies(ctx, lines.append), lines
    finally:
        if present:
            sys.modules[facade.LOBBY_PLAN] = saved  # type: ignore[assignment]
        else:
            del sys.modules[facade.LOBBY_PLAN]


def test_tower_lobbies(ctx: Any) -> None:
    want = _fake_lobbies(ctx)
    got, lines = _lobbies_with(ctx, _fake_lobby_plan(want))
    check(got == want and len(lines) == 0, "tower_lobbies: design_lobby's outline and floor z per tower name (%s)"
          % ", ".join(sorted(got or {})))
    try:
        _lobbies_with(ctx, _fake_lobby_plan(None))
        raised = False
    except ImportError:
        raised = True
    check(raised, "tower_lobbies: s4's module here without %s raises ImportError" % facade.DESIGN_LOBBY)
    got, lines = _lobbies_with(ctx, None)
    check(got is None and lines == [facade.LOBBY_PROVISIONAL], "tower_lobbies: s4's module absent gives None and one "
          "PROVISIONAL line (%s)" % lines)


def _plan_centroid(poly: list[tuple[float, float]]) -> tuple[float, float]:
    """The centroid of the outline's first triangle: inside it, wherever its notch is."""
    t = geom.triangulate(poly)[0]
    return (sum(p[0] for p in t) / 3, sum(p[1] for p in t) / 3)


def main() -> int:
    ctx = _ctx()
    test_wedge()
    test_seam()
    test_records(ctx)
    test_mapping(ctx)
    test_springs_and_screens(ctx)
    test_section(ctx)
    test_lobby_cut(ctx)
    test_arc_cut(ctx)
    test_tower_lobbies(ctx)
    bad = [m for ok, m in results if not ok]
    if len(bad) > 0:
        print("%d FAIL" % len(bad))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
