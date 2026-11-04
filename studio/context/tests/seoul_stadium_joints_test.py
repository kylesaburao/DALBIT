"""Offline test of the Seoul 2100 stadium's joints (seoul_stadium_joints.py) and the towers' joint records it reads
(seoul_stadium.tower_joint), on the real plan core's ctx (seoul_plan.Ctx over the archive).

Run from the repo root: python3 studio/context/tests/seoul_stadium_joints_test.py

It checks the half-angle against its derivation from the exits, the wedge (its edges on the outer exits' frame
edges, the bearing inside, the next exits outside), the six exits the joints hold, the seam (each facet's band from
the glazing's outer face to the slab's edge split exactly into the cut and the kept pieces), the stand-in joint
record's fields and its derived values (edges on the seam, the width, the arch spring the end nearer the arrival,
none for the tower at GalleryA), that which tower stands at which joint follows the records' centres and not their
names (swapped records swap the joints; two towers nearest one joint raise), the arch springs as angles and the end
screens' bays covering each terrace end; then builds the
section and runs the joint checks on its parts, and that a part dropped into a joint's middle lane fails them. The
lobby cut: a fake lobby outline per tower (notched, reaching inside the seam and past the slab's edge) cuts the
concourse slab (lobby_cuts' pieces apart and inside the concourse, covering the outline's part of the kept slab), the
floor built on them passes its own checks with no slab row left over any outline, lobby_checks passes on those rows
and fails, naming the tower and the row, on a slab-deep block dropped inside one outline; with no lobbies it prints
one PROVISIONAL line. tower_lobbies on a fake s4 module (seoul_stadium.LOBBY_PLAN) whose design_lobby(ctx, name)
returns those outlines gives them per tower name; a module without design_lobby, or none, gives None and one
PROVISIONAL line naming design_lobby. Ends `ALL PASS` (exit 0) or lists each FAIL (exit 1).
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
FAKE_LOBBY = ((73.5, -6.0), (77.0, -6.0), (77.0, 6.0), (74.3, 6.0), (74.3, 0.0), (73.5, 0.0))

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
    ok, touched = True, 0
    for k in range(dims.RING_FACETS):
        band = joints._area(joints._band(k, dims.FIN_R0, dims.SLAB_R))
        keep = joints.seam_keep(k)
        cut = joints.seam_cut(k)
        if keep is None:
            ok = ok and len(cut) == 0
            continue
        touched += 1
        ok = ok and abs(joints._area(cut) + sum(joints._area(p) for p in keep) - band) < TOL
    check(ok and touched > 0, "the seam: %d facets' bands split exactly into the cut and the kept pieces" % touched)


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
    ok = True
    screens = joints.screens(ctx)
    for (key, deg, _, record), pair in zip(facade.joints_at(ctx), zip(screens[::2], screens[1::2])):
        ends = record[facade.J_TERRACE][facade.T_ENDS]
        for screen, end in zip(pair, ends):
            for p in end.values():
                a = deg + facade.wrap(facade.archive_angle(ctx, p) - deg)
                ok = ok and dims.RING_PHASE + screen.k0 * dims.BAY_DEG <= a
                ok = ok and a <= dims.RING_PHASE + (screen.k1 + 1) * dims.BAY_DEG
            ok = ok and screen.key == key
    check(ok and len(screens) == 2 * len(dims.GALLERIES), "%d end screens, each over its terrace end's bays" % len(
        screens))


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


def _fake_lobbies(ctx: Any) -> dict[str, facade.Lobby]:
    """A fake Lobby per tower at its joint: FAKE_LOBBY about the bearing, at the slab's z."""
    out = {}
    for j in facade.joints_at(ctx):
        a = math.radians(j.deg)
        radial, across = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
        outline = [ctx.xy(u * radial[0] + v * across[0], u * radial[1] + v * across[1]) for u, v in FAKE_LOBBY]
        out[j.name] = facade.Lobby(outline, ctx.z(dims.SLAB_BOTTOM), ctx.z(dims.SLAB_TOP))
    return out


def _kept_area(ctx: Any, outline: list[tuple[float, float]]) -> float:
    """The outline's area over the slab the floor keeps (every facet's concourse regions)."""
    tris = geom.triangulate(outline)
    return sum(joints._area(geom.clip_convex(t, [ctx.xy(*p) for p in region]))
               for k in range(dims.RING_FACETS) for region in joints.concourse_regions(k) for t in tris)


def test_lobby_cut(ctx: Any) -> None:
    lobbies = _fake_lobbies(ctx)
    pieces = joints.lobby_cuts(ctx, [lobby.outline for lobby in lobbies.values()])
    want = sum(_kept_area(ctx, lobby.outline) for lobby in lobbies.values())
    got = sum(joints._area(p) for p in pieces)
    apart = all(joints._area(geom.clip_convex(a, b)) <= geom.AREA_EPS for i, a in enumerate(pieces)
                for b in pieces[i + 1:])
    check(want > sc.SLIVER_AREA and abs(got - want) < TOL * want and apart and all(
        geom._signed_area(p) > 0 for p in pieces), "lobby cut: %d pieces, %.3f sq studs (the outlines over the kept "
          "slab %.3f), apart and CCW" % (len(pieces), got, want))
    ops = facade.peer_openings(ctx, log=lambda _line: None)
    ops[facade.OPEN_LOBBIES] = pieces
    w = ctx.rows()
    rec = fl.floor(ctx, w, ops)
    for ok, msg in fl.verify(ctx, w, rec):
        check(ok, "lobby cut: " + msg)
    read = rows.reader(w.tables())
    found = joints.lobby_checks(ctx, read, read.decoded(), lobbies)
    check(len(found) == len(dims.GALLERIES) and all(ok for ok, _ in found), "lobby cut: the slab clear of every "
          "outline (%s)" % "; ".join(m for _, m in found))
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
    provisional = joints.lobby_checks(ctx, read, read.decoded(), None)
    check(len(provisional) == 1 and provisional[0][0] and facade.PROVISIONAL in provisional[0][1],
          "lobby cut: no lobbies give one PROVISIONAL line")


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
    for label, mod in (("without design_lobby", _fake_lobby_plan(None)), ("absent", None)):
        got, lines = _lobbies_with(ctx, mod)
        check(got is None and len(lines) == 1 and facade.PROVISIONAL in lines[0] and facade.DESIGN_LOBBY in lines[0],
              "tower_lobbies: s4's module %s gives None and one PROVISIONAL line (%s)" % (label, lines))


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
    test_tower_lobbies(ctx)
    bad = [m for ok, m in results if not ok]
    if len(bad) > 0:
        print("%d FAIL" % len(bad))
        return 1
    print("ALL PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
