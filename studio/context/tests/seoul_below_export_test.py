#!/usr/bin/env python3
"""Offline test of studio/context/seoul_below_export.py (brief 42, s5): synthetic Below records with every optional key
present and absent (a spiral with a core and a head, stairs with a well with and without beside, openings, a crown and
a spine and with an arc, a lift with and without top_z, stops with and without a lobby, a staff point and a landing
path, doors with and without kind and height, a riser's vestibule and the dock hall) written by uniform(), and checks:
- every list's records carry the same keys with the same value kinds, at every depth (luau-lsp's list typing);
- records(uniform(t)) == t, with each stop's lobby the Rooms record itself, and uniform never changes its input;
- a record the inverse could not read back is refused (a sentinel given as a real value, an optional list given empty,
  a lobby that is not its Rooms record, a written lobby not in Rooms).
Exits nonzero on a failure. Run from the repo root:
    python3 studio/context/tests/seoul_below_export_test.py
"""
import copy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_below_export as ex  # noqa: E402

FAILS = []


def check(ok, msg):
    print(("PASS " if ok else "FAIL ") + msg)
    if not ok:
        FAILS.append(msg)


def kind(v):
    for name, t in (("boolean", bool), ("number", (int, float)), ("string", str), ("table", (dict, list))):
        if isinstance(v, t):
            return name
    return type(v).__name__


def uneven(path, vals, out):
    """Every place where values luau-lsp types together (a list's elements, one key across them) differ."""
    kinds = {kind(v) for v in vals}
    if len(kinds) > 1:
        out.append(f"{path}: {sorted(kinds)}")
        return
    dicts = [v for v in vals if isinstance(v, dict)]
    if dicts:
        keys = [set(d) for d in dicts]
        if any(k != keys[0] for k in keys):
            out.append(f"{path}: keys {sorted(set().union(*keys) - set.intersection(*keys))} not in every record")
        for key in sorted(set().union(*keys)):
            uneven(f"{path}.{key}", [d[key] for d in dicts if key in d], out)
    items = [x for v in vals if isinstance(v, list) for x in v]
    if items:
        uneven(path + "[]", items, out)


def walk(path, v, out):
    if isinstance(v, dict):
        for key, x in v.items():
            walk(f"{path}.{key}", x, out)
    elif isinstance(v, list):
        uneven(path + "[]", v, out)


def box(**kw):
    return dict(cx=1.0, cy=2.0, yaw=90, w=4.0, d=3.0, **kw)


def room(name, doors):
    return box(name=name, kind="lobby", level="L1", z=-20, h=16, doors=doors, omit=[])


def door(to, **kw):
    return dict(side="v-", s=0, width=5, to=to, **kw)


def flight():
    return dict(a=[0.0, 0.0], b=[9.0, 0.0], width=6, z0=-20, z1=-10, risers=10)


def stair(name, **kw):
    return dict(name=name, kind="straight", level="L1", width=6, flights=[flight()], landings=[], **{"class": "aisle"},
                **kw)


def stop(key, head=False, **kw):
    return dict(key=key, ko="피트", en=key, label="B1", z=-20, head=head, **kw)


def table():
    lobby = room("Lobby A", [door("Gallery A"), door("LiftA", kind="lift")])
    hall = room("Dock hall", [door("Gallery A"), door("GoodsLift", kind="lift")])
    vest = room("Riser vestibule T01", [door("Riser vestibule T01", kind="opening", height=5), door("Branch T01")])
    side = dict(side="u-", z0=-20, z1=0, t=1)
    opening = dict(side="v+", s=0, width=8, z=-20, height=9)
    crown = dict(side="u-", s0=-1, s1=1, z=0)
    spine = dict(v=0.5, s0=-2, s1=1, z=0)
    return dict(
        Rooms=[room("Plain room", [door("Gallery A")]), lobby],
        Stairs=[
            stair("Spiral", core=box(), **{ex.KEY_HEAD: 8.3}),
            stair("Arrival", well=box(z0=-20, z1=0)),
            stair("Concourse", well=box(z0=-20, z1=0), arc=["Arc A chord 1", "Arc A chord 2"]),
            stair("Podium", well=box(z0=-20, z1=0, beside=[side])),
            stair("Service", well=box(z0=-20, z1=0, openings=[opening])),
            stair("Lobby", well=box(z0=-20, z1=-2, **{ex.CROWN: [crown], ex.SPINE: [spine]})),
        ],
        Lifts=[
            dict(id="LiftA", shaft=box(), stops=[stop("PIT", staff=[1.0, 2.0, -20]), stop("STAGE", head=True)]),
            dict(id="LiftB", shaft=box(), top_z=12.5, stops=[stop("SERVICE", lobby=lobby), stop("PODIUM")]),
            dict(id="LiftC", shaft=box(),
                 stops=[stop("SERVICE"), stop("LOBBY", **{ex.LANDING: "Root.Towers.T.Heads"})]),
        ],
        Risers=[dict(compound=1, riser="r1", well=box(z0=-20, z1=0), vestibule=vest, branch=["Branch T01"])],
        Dock=dict(hall=hall, bays=[]),
        Parts=[[1, 2, 3]],
    )


def refused(t, what):
    try:
        ex.records(ex.uniform(t))
    except ValueError:
        check(True, f"refused: {what}")
        return
    check(False, f"refused: {what}")


def main():
    t = table()
    before = copy.deepcopy(t)
    out = ex.uniform(t)
    check(t == before, "uniform leaves its input unchanged")
    problems = []
    walk("Below", out, problems)
    check(not problems, "every list's records carry the same keys and kinds" + "".join("\n  " + p for p in problems))
    walk("Below", t, problems)
    check(bool(problems), "the synthetic records are uneven before uniform (the test exercises every optional key)")
    back = ex.records(out)
    check(back == t, "records(uniform(t)) == t")
    lobby = back["Lifts"][1]["stops"][0]["lobby"]
    check(lobby is back["Rooms"][1], "a stop's lobby reads back as its Rooms record itself")
    check(out["Lifts"][1]["stops"][0]["lobby"] == "Lobby A" and out["Lifts"][0]["stops"][0]["lobby"] == ex.NO_LOBBY,
          "a lobby is written as its Room's name, NO_LOBBY when none")
    check(out["Parts"] is t["Parts"], "the row lists pass through untouched")

    bad = table()
    bad["Rooms"][0]["doors"][0]["kind"] = ex.NO_KIND
    refused(bad, "a door whose kind is NO_KIND")
    bad = table()
    bad["Risers"][0]["vestibule"]["doors"][0]["height"] = ex.NO_HEIGHT
    refused(bad, "a door whose height is NO_HEIGHT")
    bad = table()
    bad["Stairs"][1]["arc"] = []
    refused(bad, "an arc given empty")
    bad = table()
    bad["Stairs"][3]["well"]["beside"] = []
    refused(bad, "a well's beside given empty")
    bad = table()
    bad["Lifts"][0]["stops"][0]["staff"] = []
    refused(bad, "a staff point given empty")
    bad = table()
    bad["Lifts"][1]["stops"][0]["lobby"] = room("Lobby elsewhere", [])
    refused(bad, "a lobby not in Rooms")
    written = ex.uniform(table())
    written["Lifts"][1]["stops"][0]["lobby"] = "No such room"
    try:
        ex.records(written)
        check(False, "refused: a written lobby not in Rooms")
    except ValueError:
        check(True, "refused: a written lobby not in Rooms")
    written = ex.uniform(table())
    written["Stairs"][0]["core"].append(written["Stairs"][0]["core"][0])
    try:
        ex.records(written)
        check(False, "refused: a core list of two")
    except ValueError:
        check(True, "refused: a core list of two")
    print(f"{'FAIL' if FAILS else 'PASS'} seoul_below_export: {len(FAILS)} failures")
    sys.exit(1 if FAILS else 0)


if __name__ == "__main__":
    main()
