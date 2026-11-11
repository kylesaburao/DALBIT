#!/usr/bin/env python3
"""The towers against the venue (studio/context/seoul_towers_venue_checks.py) on a small made-up site: three square
towers under their TOWERS keys, a raft each, and rig envelopes placed to pass or fail each check. The geometry helpers
(depth_into, reach_into, crossings with a crossing through a vertex counted once, heights, tower_of); (a) the raft
exemption (RAFT_HOSTS: a footing in the raft and a column's foot in it pass, also in a raft split into RAFT_PIECE
pieces, a column envelope reaching above the raft's top into another row fails), and a housed member's own tower's
rows (a row of NEEDLE in its housed megacolumn passes, the same row in a NEEDLE envelope no HOUSED rule covers fails),
and a beam's end in the housing of the column it frames into (SKY GATE's beam into its housed column passes in (a) and
(b), a row in its span fails, and the same housing round a column no HOUSED rule covers fails);
(b) the rig rules (RIG_RULES): an EXPOSED column and beam with no row in them pass (SKY GATE's), a row in an exposed column's envelope above
the lobby band fails and one below it doesn't count, an exposed column foot wholly below the band is an INFO line;
NEEDLE's HOUSED megacolumns, read through the kit's face query on a made-up tower spec resolved once for the tower:
deep in the stone passes, crossing the face fails, the range starts at the street, and a NEEDLE envelope no rule
covers fails; GUST's and SKY GATE's HOUSED megacolumns pass deep in their stone; (c) a truss ending outside its tower passes, one reaching in fails (in (c) and for a row in its envelope in (a)),
its centre line's crossings counted; the venue lines come from s3's venue_checks; and s3's run contract
gives SKY GATE two frame edge rings (answer 110: this FAILs on a branch still holding the older seoul_show_runs, until
the seoul merge). Run from the repo root:
    python3 studio/context/tests/seoul_towers_venue_checks_test.py
Prints PASS or FAIL per check, then ALL PASS or the failure count; exits 1 on a failure.
"""
import runpy
import sys
from pathlib import Path

CONTEXT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(CONTEXT))
import seoul_production_rig as PR  # noqa: E402
import seoul_rows as SR  # noqa: E402
import seoul_towers as ST  # noqa: E402
import seoul_towerkit_form as F  # noqa: E402
import seoul_towerkit_spec as SP  # noqa: E402
import seoul_towerkit_values as KV  # noqa: E402
import seoul_towers_rows as TR  # noqa: E402
import seoul_towers_venue_checks as TV  # noqa: E402

HALF = 50.0            # a made-up tower's half side
TOP = 500.0            # its loft's top
RAFT_TOP = -2.0        # the made-up ground slab's bottom: the rafts' top
RAFT_H = 30.0
HOUSED_IDS = TV.RIG_RULES[TV.NEEDLE][0].ids   # NEEDLE's housed megacolumns
SKY_HOUSED, SKY_EXPOSED = (r.ids for r in TV.RIG_RULES[TV.SKY_GATE])   # SKY GATE's housed and exposed members
SKY_GATE_EDGE, SKY_GATE_EDGES = "frame_edge", 2   # answer 110: SKY GATE's two frame edges, both rings
FAILS = []


def check(ok, msg):
    print(("PASS " if ok else "FAIL ") + msg)
    if not ok:
        FAILS.append(msg)


class Ctx:
    """The ctx the checks read: z(m) and the ground slab's bottom (seoul_towers.foundation_top)."""
    constants = {"ground_slab_bottom": RAFT_TOP}

    def z(self, m):
        return m


def keys():
    return {key: (key, fid) for key, _, _, _, _, fid, _, _ in ST.TOWERS}


def square(cx, cy, h):
    return [(cx - h, cy - h), (cx + h, cy - h), (cx + h, cy + h), (cx - h, cy + h)]


CENTRES = {TV.NEEDLE: (0.0, 0.0), TV.GUST: (1000.0, 0.0), TV.SKY_GATE: (0.0, 1000.0)}


def towers():
    return [dict(key=k, rings=[(0.0, square(*c, HALF)), (TOP, square(*c, HALF))]) for k, c in CENTRES.items()]


def env(eid, role, cx, cy, z0, z1, sx, sy=None, yaw=0.0):
    sy = sx if sy is None else sy
    return {"Id": eid, "Role": role, "C": (cx, cy, (z0 + z1) / 2), "S": (sx, sy, z1 - z0), "Yaw": yaw}


def tables(extra_rows=(), pieces=False):
    """The rafts (one per tower, its foundation id's meta; with pieces, each split in two halves along x, the second
    under a RAFT_PIECE id, as a raft slot cuts it) and extra boxes (cx, cy, z0, z1, size)."""
    rows = SR.RowWriter()
    model = rows.model("Site", 0, SR.STREAM_PERSISTENT)
    ids = TR.HouseIds()
    side = 2 * HALF + 40
    for key, (cx, cy) in CENTRES.items():
        m = rows.meta(keys()[key][1], ST.GROUP, ST.FOUNDATION_COMPONENT, key)
        if not pieces:
            rows.box(cx, cy, RAFT_TOP - RAFT_H / 2, side, side, RAFT_H, finish=ST.FIN_CONCRETE, meta=m, model=model)
            continue
        rest = rows.meta(ids.next(ST.RAFT_PIECE), ST.GROUP, ST.FOUNDATION_COMPONENT, key)
        for dx, meta in ((-side / 4, m), (side / 4, rest)):
            rows.box(cx + dx, cy, RAFT_TOP - RAFT_H / 2, side / 2, side, RAFT_H, finish=ST.FIN_CONCRETE, meta=meta,
                     model=model)
    m = rows.meta("house.test.block.001", ST.GROUP, "block", "Test")
    for cx, cy, z0, z1, size in extra_rows:
        rows.box(cx, cy, (z0 + z1) / 2, size, size, z1 - z0, finish=ST.FIN_CONCRETE, meta=m, model=model)
    return rows.tables()


RESOLVED = []   # the tower keys the made-up spec resolver was asked for, in order


def made_up_spec(ctx, key):
    """A made-up tower spec: the made-up tower's square from the street to TOP, plain stone faces."""
    RESOLVED.append(key)
    sq = F.shape(tuple(square(*CENTRES[key], HALF)))
    return SP.TowerSpec(key, F.Form((F.Block(sq, sq, 0.0, TOP),)), (), KV.PATTERN_AJASAL, None, ())


def lines(envelopes, extra_rows=(), pieces=False):
    """rig_lines on the made-up site (pieces: the rafts split, tables), the made-up specs for HOUSED rules."""
    return TV.rig_lines(Ctx(), tables(extra_rows, pieces), towers(), envelopes, made_up_spec)


def by(out, eid, start):
    return [(ok, msg) for ok, msg in out if eid in msg and msg.startswith(start)]


# ---------------------------------------------------------------------------------------------------- geometry
def test_geometry():
    sq = square(0, 0, 10)
    check(abs(TV.depth_into(sq, (0, 0)) - 10) < 1e-9 and abs(TV.depth_into(sq, (13, 0)) + 3) < 1e-9,
          "depth_into: 10 at a square's centre, -3 three outside an edge")
    check(abs(TV.reach_into([(20, 0), (8, 0)], sq) - 2) < 1e-9, "reach_into: the deepest point's depth")
    one = TV.crossings((0, 0), (20, 0), sq)
    two = TV.crossings((-20, 1), (20, 1), sq)
    check(len(one) == 1 and abs(one[0][0] - 10) < 1e-9 and len(two) == 2, "crossings: once out of a square, twice "
                                                                         "through it")
    diamond = [(10, 0), (0, 10), (-10, 0), (0, -10)]
    check(len(TV.crossings((0, 0), (20, 0), diamond)) == 1, "crossings: out through a vertex counts once")
    check(TV.heights(40, 100, [0, 50, 120], 25) == [40, 50, 65, 90, 100], "heights: the ends, rings between, steps")
    check(TV.tower_of((1000, 70), towers())["key"] == TV.GUST, "tower_of: the nearest base ring")


# ---------------------------------------------------------------------------------------------------- (a) rows
def test_rows():
    footing = env("footing.001", PR.ENVELOPE_FOOTING, 30, 0, -30, -5, 20)
    column = env("column.001", PR.ENVELOPE_COLUMN, 1000, 30, -5, 120, 10)
    out = lines([footing, column])
    check(all(ok for ok, _ in by(out, "footing.001", "(a)")), "(a) a footing in the raft passes (RAFT_HOSTS)")
    check(all(ok for ok, _ in by(out, "column.001", "(a)")), "(a) a column's foot in the raft passes (RAFT_HOSTS)")
    out = lines([footing, column], pieces=True)
    check(all(ok for ok, _ in by(out, "footing.001", "(a)") + by(out, "column.001", "(a)")),
          "(a) a raft split into pieces: a footing and a column's foot in its RAFT_PIECE piece pass (RAFT_HOSTS)")
    out = lines([column], extra_rows=[(1000, 30, 60, 70, 4)])
    check([ok for ok, _ in by(out, "column.001", "(a)")] == [False], "(a) a row in a column's envelope fails")
    housed = env(HOUSED_IDS[0], PR.ENVELOPE_COLUMN, 0, 0, -5, 120, 10)
    stray = env("column.009", PR.ENVELOPE_COLUMN, 0, 0, -5, 120, 10)
    out = lines([housed, stray], extra_rows=[(0, 0, 60, 70, 4)])
    check([ok for ok, _ in by(out, HOUSED_IDS[0], "(a)")] == [True],
          "(a) NEEDLE's own row in its housed megacolumn's envelope passes (the stone (b) proves)")
    check([ok for ok, _ in by(out, "column.009", "(a)")] == [False],
          "(a) the same row in a NEEDLE envelope no HOUSED rule covers fails")
    check(TV.uncovered(-5, 120, [(0, 130)]) == [(-5, 0)] and TV.uncovered(0, 10, [(2, 3)]) == [(0, 2), (3, 10)],
          "uncovered: the stretches no range covers")


# ---------------------------------------------------------------------------------------------------- (b) columns
def test_exposed():
    sx, sy = CENTRES[TV.SKY_GATE]
    column = next(i for i in SKY_EXPOSED if TV.RT.Role.MEGACOLUMN in i)    # SKY GATE's exposed column
    beam_id = next(i for i in SKY_EXPOSED if TV.RT.Role.COLLECTOR in i)    # and its exposed collecting beam
    clear = env(column, PR.ENVELOPE_COLUMN, sx + HALF + 8, sy, -5, 120, 10)
    beam = env(beam_id, PR.ENVELOPE_BEAM, sx + HALF + 8, sy, 110, 120, 30, 4, 90.0)
    foot = env(column, PR.ENVELOPE_COLUMN_FOOT, sx + HALF + 8, sy, 0, 5, 14)
    out = lines([clear, beam, foot])
    check([ok for ok, _ in by(out, f"(b) {column} (column,", "(b)")] == [True],
          "(b) SKY GATE: an exposed column with no row in it passes")
    check([ok for ok, _ in by(out, f"(b) {beam_id}", "(b)")] == [True], "(b) SKY GATE: an exposed beam passes")
    check(len(by(out, f"{column} (column_foot", "INFO (b)")) == 1, "(b) an exposed column foot below the band is INFO")
    out = lines([clear], extra_rows=[(sx + HALF + 8, sy, 60, 70, 4), (sx + HALF + 8, sy, 10, 20, 4)])
    check([ok for ok, _ in by(out, f"(b) {column}", "(b)")] == [False], "(b) SKY GATE: a row in an exposed column's "
                                                                       "envelope above the band fails")
    out = lines([clear], extra_rows=[(sx + HALF + 8, sy, 10, 20, 4)])
    check([ok for ok, _ in by(out, f"(b) {column}", "(b)")] == [True], "(b) SKY GATE: a row below the band doesn't "
                                                                      "count")


def test_framed():
    sx, sy = CENTRES[TV.SKY_GATE]
    beam_id = next(i for i in SKY_EXPOSED if TV.RT.Role.COLLECTOR in i)
    beam = env(beam_id, PR.ENVELOPE_BEAM, sx + HALF + 20, sy, 110, 118, 60, 4)
    column = env(SKY_HOUSED[0], PR.ENVELOPE_COLUMN, sx + HALF - 10, sy, -5, 120, 10)
    stray = env("column.009", PR.ENVELOPE_COLUMN, sx + HALF - 10, sy, -5, 120, 10)
    housing = (sx + HALF - 10, sy, 60, 125, 14)
    check([e[TV.ENV_ID] for e in TV.framed_columns(beam, [beam, column, stray], towers())] == [SKY_HOUSED[0]],
          "framed_columns: the beam's housed column, not one no HOUSED rule covers")
    out = lines([beam, column], extra_rows=[housing])
    check([ok for ok, _ in by(out, beam_id, "(a)") + by(out, "(b) " + beam_id, "(b)")] == [True, True],
          "(a), (b): SKY GATE's beam's end in its housed column's housing passes")
    out = lines([beam, column], extra_rows=[housing, (sx + HALF + 30, sy, 112, 116, 4)])
    check([ok for ok, _ in by(out, beam_id, "(a)") + by(out, "(b) " + beam_id, "(b)")] == [False, False],
          "(a), (b): a row in the beam's span still fails")
    out = lines([beam, stray], extra_rows=[housing])
    check([ok for ok, _ in by(out, beam_id, "(a)")] == [False],
          "(a): the same housing round a column no HOUSED rule covers fails against the beam")


def test_gust():
    ids = TV.RIG_RULES[TV.GUST][0].ids
    out = lines([env(i, PR.ENVELOPE_COLUMN, CENTRES[TV.GUST][0], 0, -5, 120, 10) for i in ids])
    check(all([ok for ok, _ in by(out, "(b) " + i, "(b)")] == [True] for i in ids),
          "(b) GUST: its megacolumns housed deep in its stone pass")
    out = lines([env(i, PR.ENVELOPE_COLUMN, *CENTRES[TV.SKY_GATE], -5, 120, 10) for i in SKY_HOUSED])
    check(len(SKY_HOUSED) > 0 and all([ok for ok, _ in by(out, "(b) " + i, "(b)")] == [True] for i in SKY_HOUSED),
          f"(b) SKY GATE: its housed megacolumns {SKY_HOUSED} pass deep in its stone, its rule HOUSED")
    check(not set(SKY_HOUSED) & set(SKY_EXPOSED), "SKY GATE: no member both housed and exposed")


def test_housed():
    deep = env(HOUSED_IDS[0], PR.ENVELOPE_COLUMN, 0, 0, -5, 120, 10)
    cross = env(HOUSED_IDS[1], PR.ENVELOPE_COLUMN, HALF, 0, -5, 120, 10)
    stray = env("column.009", PR.ENVELOPE_COLUMN, 0, 10, -5, 120, 10)
    RESOLVED.clear()
    out = lines([deep, cross, stray])
    got = by(out, "(b) " + HOUSED_IDS[0], "(b)")
    check([ok for ok, _ in got] == [True] and f"z {TV.STREET_Z:.1f} to" in got[0][1],
          "(b) NEEDLE: a housed megacolumn deep in the stone passes, checked from the street")
    check([ok for ok, _ in by(out, "(b) " + HOUSED_IDS[1], "(b)")] == [False],
          "(b) NEEDLE: a housed megacolumn crossing the face fails")
    check([ok for ok, _ in by(out, "(b) column.009", "(b)")] == [False], "(b) NEEDLE: an envelope no rule covers fails")
    check(RESOLVED == [TV.NEEDLE], f"(b) the housed tower's spec is resolved once (asked for {RESOLVED})")
    rules = TV.rules_for(deep, TV.NEEDLE)
    check(len(rules) == 1 and rules[0][1:] == (TV.STREET_Z, 120), f"rules_for: the housed range clipped to the "
                                                                   f"envelope's top {rules}")


# ---------------------------------------------------------------------------------------------------- (c) trusses
def test_trusses():
    gx, gy = CENTRES[TV.GUST]
    shoe = env("truss.001", PR.ENVELOPE_TRUSS, gx - HALF - 52, gy, 110, 130, 100, 4)
    out = lines([shoe])
    check([ok for ok, _ in by(out, "truss.001", "(c)")] == [True], "(c) a truss ending at its shoe outside passes")
    into = env("truss.002", PR.ENVELOPE_TRUSS, gx - HALF - 40, gy, 110, 130, 100, 4)
    out = lines([into], extra_rows=[(gx - HALF - 20, gy, 115, 125, 2)])
    reach = by(out, "truss.002", "(c)")
    check([ok for ok, _ in reach] == [False] and "crosses the outline 1 times" in reach[0][1],
          "(c) a truss reaching in fails, its crossing counted")
    check([ok for ok, _ in by(out, "truss.002", "(a)")] == [False], "(a) a row in a truss's envelope fails")


# ---------------------------------------------------------------------------------------------------- the runs
def test_venue():
    class Bare:
        tables = {}

        def section(self, key):
            return self.tables[key]

    got = TV.venue_lines(Bare())
    check(len(got) > 0 and all(ok for ok, _ in got), f"venue lines from s3's venue_checks: {len(got)}, all passing")
    runs = runpy.run_path(str(TV.SHOW_RUNS), run_name=TV.NOT_MAIN)
    edge = runs["TOWER_RUNS"][TV.SKY_GATE][SKY_GATE_EDGE]
    check(edge == (runs["TOPOLOGY_RING"], SKY_GATE_EDGES),
          f"s3's run contract (answer 110): SKY GATE's {SKY_GATE_EDGE} runs {edge}, {SKY_GATE_EDGES} rings (the "
          f"towers' lines build both; s3's seoul_show_runs from the seoul merge)")


def main():
    test_geometry()
    test_rows()
    test_exposed()
    test_housed()
    test_framed()
    test_gust()
    test_trusses()
    test_venue()
    print("ALL PASS" if not FAILS else f"{len(FAILS)} FAILED")
    return 1 if FAILS else 0


if __name__ == "__main__":
    sys.exit(main())
