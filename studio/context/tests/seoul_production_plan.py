#!/usr/bin/env python3
"""Offline test of studio/context/seoul_production.py (brief 42, s3): its section, checks and client run by s1's plan
core, every check passing, the contract's counts and client shape, every real part locked but the lights
(seoul_production_locks.misflagged), the rig's clearance envelopes (rig_envelopes: every footing, column and collecting
beam part inside its member's envelope, no truss while the roof's spines stand for them; Exposed on the exposed members'
envelopes only, their keys s4's), and Spots' entrance kinds read from a mock Stadium (grand records, then joints).
Prints a FAIL line per failure and one DONE line at the end; exits nonzero on a failure. Run from the repo root:
    python3 studio/context/tests/seoul_production_plan.py

Runs s1's plan core (seoul_plan.py's archive, ctx and section protocol, the sections before this one included) and
reads the Production results from it. The archive is read as JSON only, by the core.
"""
import copy
import math
import runpy
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import seoul_production as sp  # noqa: E402
import seoul_production_fixtures as fixtures  # noqa: E402
import seoul_production_locks as locks  # noqa: E402
import seoul_production_rams as rams  # noqa: E402
import seoul_production_rig as rig  # noqa: E402
import seoul_production_rings as rings  # noqa: E402
import seoul_production_spines as spines  # noqa: E402
import seoul_production_strips as strips  # noqa: E402
import seoul_rows as sr  # noqa: E402
from seoul_towers_values import TOWERS  # noqa: E402

GENERATOR = HERE.parent / "seoul_plan.py"
RT = runpy.run_path(str(HERE.parent / "seoul_production_rigtable.py"), run_name="notmain")  # the Rig table's module
KEY = "Production"
QUARTER = 90  # a head's mount yaw is a quarter turn past its azimuth (SeoulManifest's rule)
# A part's corners read back from the rows may sit this far past an envelope's face: the rows hold PRECISION decimals
# (centre, size, yaw and pitch each rounded), the envelopes are exact.
ROW_TOL = 2 * 10 ** -sp.PRECISION


ARCHIVE_BEAMS = 3   # the archive's portal collecting beams (rigging.ndjson)
SPINES = 3          # the roof's main spines, in the place of the archive's three radial trusses (answer 123)
RING_COUNT = len(sp.RING_ROLES) + rings.NEW_RINGS   # the archive's rings and the house rings
RAM_STEP = 0.05     # studs of a ring's fall between the PA rams' samples
FAILS = []


def expect(ok, message):
    if not ok:
        FAILS.append(message)
        print("FAIL " + message)


def test_checks(results):
    mine = [(ok, msg) for key, ok, msg in results if key == KEY]
    expect(len(mine) > 0, "the core prints Production's checks")
    for ok, message in mine:
        expect(ok, "check: " + message)


def has_none(v):
    if v is None:
        return True
    if isinstance(v, dict):
        return any(has_none(x) for x in v.values())
    if isinstance(v, (list, tuple)):
        return any(has_none(x) for x in v)
    return False


def test_sectors():
    for azimuth, sector in ((269, 1), (210, 1), (209, 2), (150, 2), (90, 3), (30, 4), (0, 5), (330, 5), (356, 5),
                            (270, 6), (329, 6), (270 - 1e-9, 6), (360 - 1e-9, 5)):
        expect(sp.sector_of(azimuth) == sector, "sector_of(%g) == %d, got %d" % (azimuth, sector,
                                                                                 sp.sector_of(azimuth)))


def test_locks(prod):
    """On the real rows: every part locked but the lights (seoul_production_locks.misflagged). Catches a part the
    section writes unlocked that gives no light (one unlocked part makes Studio's hover outline all of DalbitSeoul),
    and a light locked."""
    t = sr.reader(prod).decoded()
    bad = locks.misflagged(t, prod[rig.FINISH])
    expect(bad == [], "locks: %d misflagged rows: %s" % (len(bad), bad[:5]))
    flags = sr.FIELDS[sr.KEY_PARTS].index("flags")
    locked = sum(1 for row in t[sr.KEY_PARTS] if locks.LOCKED in row[flags])
    expect(0 < locked < len(t[sr.KEY_PARTS]), "locks: both locked parts and lights (%d of %d locked)"
           % (locked, len(t[sr.KEY_PARTS])))


def test_tables(ctx, prod):
    expect(not has_none(prod), "no None in the Production table")
    expect(len(prod["Compounds"]) == sp.COMPOUND_COUNT, "8 compounds")
    expect([c["Index"] for c in prod["Compounds"]] == list(range(1, sp.COMPOUND_COUNT + 1)), "compounds by index")
    for c in prod["Compounds"]:
        expect(len(c["Fences"]) == 5, "compound %d: 5 fence panels" % c["Index"])
        expect(len(c["Cabinets"]) == 3, "compound %d: 3 cabinets" % c["Index"])
    rig = prod["Rig"]
    for key, n in (("Footings", 6), ("Columns", 6), ("Beams", ARCHIVE_BEAMS - len(RT["DROPPED_BEAMS"])),
                   ("Trusses", 0), ("Hangers", 3 * RING_COUNT), ("Rings", RING_COUNT), ("CrossMembers", 36),
                   ("Pa", 10)):
        expect(len(rig[key]) == n, "Rig.%s: %d (expected %d)" % (key, len(rig[key]), n))
    expect(len(prod["Sensors"]) == 12, "12 sensors")
    expect(len(prod["Monitors"]) == 24, "24 monitors")
    expect(all(set(m) == {"Id", "Position", "Archive", "Moved"} and isinstance(m["Position"], tuple)
               and isinstance(m["Moved"], bool) for m in prod["Monitors"]),
           "monitor rows {Id, Position, Archive, Moved}, Position a tuple, Moved a bool")
    expect(len(prod["Spots"]["Floor"]["Exclusions"]) == 32, "32 floor exclusions (8 compounds, 24 masts)")
    names = [p["Name"] for p in prod["SoundPoints"]]
    expect(names[:2] == ["Pylon01", "Pylon02"] and names[8] == "Pa01" and names[-1] == "Pa10", "sound point names")
    risers = sp.riser_boxes(ctx)
    expect(len(risers) == sp.COMPOUND_COUNT, "riser_boxes gives 8")
    foot = ctx.z(sp.L1_FLOOR_M)
    expect(all(abs(r["C"][2] - r["S"][2] / 2 - foot) < 1e-6 and abs(r["C"][2] + r["S"][2] / 2) < 1e-6 for r in risers),
           "every riser runs from the street down to s5's L1 floor")
    expect(isinstance(prod["SoundPoints"][0]["Position"], tuple), "server-side points stay tuples")
    washes = [f for f in prod["Fixtures"] if f["Family"] == "Wash"]
    expect(washes[0]["Id"] == sp.WASH_ID % 1, "wash ids start at 001")
    test_strips(prod)
    test_ring_sections(ctx, prod)
    test_carrier_breaks(prod)
    test_rams(prod)
    test_house_heads(prod)
    test_locks(prod)


def test_house_heads(prod):
    """Every ring keeps one head place in RING_HEAD_KEEP_EVERY: the house rings' ids and BindingKeys continuing the 72
    places' numbering ring by ring, each hung under its house ring's underside; the pylon heads keep Head001..024, the
    archive ring heads the numbers of their places from Head025."""
    house = [r for r in prod["Rig"]["Rings"] if r["Role"] == rings.NEW_RING_ROLE]
    heads = [f for f in prod["Fixtures"] if f["Family"] == sp.FAMILY["Head"]]
    per = sum(1 for f in heads if f["Mount"] == prod["Rig"]["Rings"][0]["Id"])
    mine = [f for f in heads if f["Mount"] in {r["Id"] for r in house}]
    keep = rings.RING_HEAD_KEEP_EVERY
    numbers = list(range(rings.NEW_HEAD_FIRST, rings.NEW_HEAD_FIRST + keep * per * len(house), keep))
    expect([f["Id"] for f in mine] == [rings.NEW_HEAD_ID % n for n in numbers], "house heads' ids in order")
    expect([f["BindingKey"] for f in mine] == [rings.NEW_HEAD_KEY % n for n in numbers], "house heads' BindingKeys")
    expect([f["Mount"] for f in mine] == [r["Id"] for r in house for _ in range(per)], "%d heads per house ring" % per)
    under = {r["Id"]: r["ZMin"] for r in house}
    expect(all(f["Position"]["z"] < under[f["Mount"]] and f["Tilt"] == -90 for f in mine),
           "house heads hang under their rings, resting straight down")
    rest = [f["BindingKey"] for f in heads if f not in mine]
    pylon = sum(1 for f in heads if f["Group"] == sp.GROUP["Pylon"])
    places = list(range(1, pylon + 1)) + list(range(pylon + 1, pylon + keep * per + 1, keep))
    expect(rest == [sp.BINDING_KEY % (sp.FAMILY["Head"], n) for n in places],
           "the archive heads keep their BindingKeys")
    expect(per == sum(1 for f in heads if f["Mount"] == house[0]["Id"]), "every ring keeps as many heads")


def test_ring_sections(ctx, prod):
    """Every ring's section is THICKEN times the archive's, top kept; the production ring keeps its inner face, the
    other archive rings their outer, the house rings stand on its section and the archive's outermost spacing."""
    by_role = {r["Role"]: r for r in prod["Rig"]["Rings"]}
    archive = {role: ctx.objects[by_role[role]["Id"]]["geometry"] for role in sp.RING_ROLES}

    def within(a, b):
        return abs(a - b) <= ROW_TOL

    for role, g in archive.items():
        r = by_role[role]
        expect(within(r["OuterR"] - r["InnerR"], rings.THICKEN * ctx.studs(g["outer_radius_m"] - g["inner_radius_m"]))
               and within(r["ZMax"] - r["ZMin"], rings.THICKEN * ctx.studs(g["z_max"] - g["z_min"]))
               and within(r["ZMax"], ctx.z(g["z_max"])), "ring section THICKEN times the archive's: " + role)
        kept = ctx.studs(g["inner_radius_m"]) if role == sp.Role.PRODUCTION_RING else ctx.studs(g["outer_radius_m"])
        face = r["InnerR"] if role == sp.Role.PRODUCTION_RING else r["OuterR"]
        expect(within(face, kept), "ring keeps its face: " + role)
    mid = lambda r: (r["InnerR"] + r["OuterR"]) / 2
    arch = lambda g: ctx.studs((g["inner_radius_m"] + g["outer_radius_m"]) / 2)
    step = arch(archive[sp.Role.PRODUCTION_RING]) - arch(archive[sp.Role.SECONDARY_RING])
    production = by_role[sp.Role.PRODUCTION_RING]
    house = [r for r in prod["Rig"]["Rings"] if r["Role"] == rings.NEW_RING_ROLE]
    expect(all(within(mid(r), mid(production) + k * step) and within(r["ZMin"], production["ZMin"])
               and within(r["OuterR"] - r["InnerR"], production["OuterR"] - production["InnerR"])
               for k, r in enumerate(house, 1)), "house rings on the production ring's section, the archive's spacing")


def _ram_rows(t):
    """{(carrier id, component): (Parts index, row)} of the rams' rows."""
    col = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
    out = {}
    for i, row in enumerate(t[sr.KEY_PARTS], 1):
        m = row[col["meta"]]
        if m > 0 and t[sr.KEY_META][m - 1][2] in rig.RAM_COMPONENTS:
            out[(t[sr.KEY_META][m - 1][0], t[sr.KEY_META][m - 1][2])] = (i, row)
    return out


def _bar_covers(hang, ram, d):
    """Whether the fixed pin's place on the carrier's side lies on the bar, slanted at d."""
    carrier = hang[rig.PA_CARRIER]
    a, b = carrier["A"], carrier["B"]
    run, rise = math.hypot(b[0] - a[0], b[1] - a[1]), d
    length = math.hypot(run, rise)
    out, up = (ram.fixed[0] - b[0]) * ram.along[0] + (ram.fixed[1] - b[1]) * ram.along[1], ram.fixed[2] - b[2]
    at = (out * run + up * rise) / length
    off = (-out * rise + up * run) / length
    return -length <= at <= 0 and abs(off) <= carrier["H"] / 2


def _ring_face_gap(ring, ram, corners):
    """How far the ring bracket's inner face stands from the band piece's outer face, at rest."""
    t = math.radians(ram.face_yaw)
    n = ring["Segments"]
    mid = (ring["InnerR"] + ring["OuterR"]) / 2
    face = mid * math.cos(math.pi / n) + (ring["OuterR"] - ring["InnerR"]) / 2
    c = ring["Centre"]
    return min((p[0] - c[0]) * math.cos(t) + (p[1] - c[1]) * math.sin(t) for p in corners) - face


def test_rams(prod):
    """On the real rows: each carrier's four parts as layout says, only in the PA chunk; the rod in its sleeve and short
    of the fixed pin at every drop; the brackets on their seats; every part clear of its neighbours (the least gaps
    printed)."""
    t = sr.reader(prod).decoded()
    col = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
    models = t[sr.KEY_MODELS]
    found = _ram_rows(t)
    pa = prod["Rig"][rig.RIG_PA]
    expect(len(found) == len(rig.RAM_COMPONENTS) * len(pa), "four ram parts per carrier (%d)" % len(found))
    attrs = {}
    for part, name, value in t[sr.KEY_PART_ATTRS]:
        attrs.setdefault(part, {})[name] = value
    travel = rams.kit_travel()
    steps = int(round(travel / RAM_STEP))
    for hang in pa:
        carrier = hang[rig.PA_CARRIER]
        ring = rams.carrier_ring(carrier, prod["Rig"][rig.RIG_RINGS])
        ram = rams.layout(carrier, ring, travel)
        at_rest = rams.parts_at(ram, 0.0)
        for component, corners in at_rest.items():
            i, row = found[(carrier["Id"], component)]
            have = sr.corners(row)
            lo = [min(p[k] for p in have) - min(p[k] for p in corners) for k in range(3)]
            hi = [max(p[k] for p in have) - max(p[k] for p in corners) for k in range(3)]
            expect(max(abs(v) for v in lo + hi) <= 2 * ROW_TOL, "%s's %s row as layout says" % (carrier["Id"], component))
            expect(models[row[col["model"]] - 1][0] == rig.CHUNK_PA, "%s is in the PA chunk" % component)
            expect(sr.FLAG_STRUCTURAL in row[col["flags"]], "%s is steel" % component)
        for component in (rig.RAM_SLEEVE, rig.RAM_ROD):
            mine = attrs[found[(carrier["Id"], component)][0]]
            expect(abs(mine[rig.RAM_ATTR_SPAN] - ram.rest) <= ROW_TOL and mine[rig.RAM_ATTR_RING] == ring["Id"],
                   "%s's %s carries the span and ring" % (carrier["Id"], component))
        ring_part = found[(carrier["Id"], rig.RAM_RING_BRACKET)]
        expect(attrs[ring_part[0]][rig.RAM_ATTR_RING] == ring["Id"], "the ring bracket carries its ring")
        expect(abs(_ring_face_gap(ring, ram, sr.corners(ring_part[1]))) <= rams.SEAT_TOL,
               "%s's ring bracket sits on the band's face" % carrier["Id"])
        for k in range(steps + 1):
            d = travel * k / steps
            inside, stop = rams.fit_at(ram, d)
            expect(inside >= rams.ROD_OVERLAP - ROW_TOL, "%s's rod in its sleeve at d %.2f (%.3f)" % (carrier["Id"], d,
                                                                                                     inside))
            expect(stop >= rams.ROD_STOP - ROW_TOL, "%s's rod short of its pin at d %.2f (%.3f)" % (carrier["Id"], d,
                                                                                                    stop))
            expect(_bar_covers(hang, ram, d), "%s's fixed bracket stays on the bar at d %.2f" % (carrier["Id"], d))
    gaps = rams.sweep(prod, t, RAM_STEP)
    for bad in rams.problems(gaps):
        expect(False, "ram clash: " + bad)
    for (component, label), (gap, cid, d) in sorted(gaps.items()):
        print("  %s against %s: %.4f (%s at d %.2f)" % (component, label, gap, cid, d))
    expect(all((c, rams.NEAR_SEAT) in gaps for c in (rig.RAM_FIXED_BRACKET, rig.RAM_RING_BRACKET)), "both brackets seat")


def test_carrier_breaks(prod):
    """On the real rows: only the secondary's strips break, round its PA carriers; its underside lines don't read the
    carriers, and every ring piece keeps an underside run (a side break leaves no underside gap)."""
    carriers = [rig.carrier_corners(h[rig.PA_CARRIER]) for h in prod["Rig"][rig.RIG_PA]]
    broken = {r["Id"]: [k for k in range(r["Segments"]) if len(strips.strip_runs(r, k, carriers)) > 1]
              for r in prod["Rig"]["Rings"]}
    secondary = next(r for r in prod["Rig"]["Rings"] if r["Role"] == sp.Role.SECONDARY_RING)
    expect(len(broken[secondary["Id"]]) > 0, "the PA carriers break the secondary's strips")
    expect(all(len(v) == 0 for rid, v in broken.items() if rid != secondary["Id"]), "no other ring's strip breaks")
    pieces = rig.ring_pieces(secondary)
    for k in broken[secondary["Id"]]:
        expect(rig.underside_segments(secondary, pieces, k, carriers)[1]
               == rig.underside_segments(secondary, pieces, k, [])[1], "carriers leave piece %d's underside whole" % k)
    t = sr.reader(prod).decoded()
    col = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
    meta = t[sr.KEY_META]
    white = sp.FINISH[rig.FINISH_LIT]
    runs = {}
    for row in t[sr.KEY_PARTS]:
        if row[col["finish"]] == white and row[col["meta"]] > 0:
            runs.setdefault(meta[row[col["meta"]] - 1][0], []).append(row)
    for r in prod["Rig"]["Rings"]:
        step = 360 / r["Segments"]
        have = {math.floor(((math.degrees(math.atan2(q[col["cy"]] - r["Centre"][1], q[col["cx"]] - r["Centre"][0]))
                             - rig.RING_PHASE) % 360) / step) for q in runs.get(r["Id"], [])}
        expect(have == set(range(r["Segments"])), "an underside run under every piece of " + r["Id"])
    # the line passes under each break: a run covers the strip's cut on a broken piece
    for k in broken[secondary["Id"]]:
        parts = strips.strip_runs(secondary, k, carriers)
        (x0, y0, _), (x1, y1, _) = parts[0][0], parts[1][0]
        gap_mid = ((x0 + x1) / 2, (y0 + y1) / 2)
        covered = False
        for q in runs[secondary["Id"]]:
            yaw = math.radians(q[col["yaw"]])
            d = (gap_mid[0] - q[col["cx"]]) * math.cos(yaw) + (gap_mid[1] - q[col["cy"]]) * math.sin(yaw)
            side = (gap_mid[0] - q[col["cx"]]) * -math.sin(yaw) + (gap_mid[1] - q[col["cy"]]) * math.cos(yaw)
            if abs(d) <= q[col["sx"]] / 2 and abs(side) < secondary["OuterR"] - secondary["InnerR"] + strips.STRIP_T:
                covered = True
        expect(covered, "the underside line passes under piece %d's break" % k)


def test_strips(prod):
    """The LED strip runs: ids numbered by ring then sector, their rows in the shared shape, Show.Runs and ArchDomains
    in step, and both strip finishes in the Finish table under the keys the row modules read."""
    rows = [f for f in prod["Fixtures"] if f["Family"] == sp.FAMILY["LedStrip"]]
    count = len(prod["Rig"]["Rings"]) * sp.SECTOR_COUNT
    expect([f["Id"] for f in rows] == [sp.LED_ID % n for n in range(1, count + 1)], "LED strip ids 001..%d" % count)
    expect([f["Sector"] for f in rows] == list(range(1, sp.SECTOR_COUNT + 1)) * len(prod["Rig"]["Rings"]),
           "LED strip runs by ring, then sector 1..6")
    expect([f["Mount"] for f in rows[::sp.SECTOR_COUNT]] == [r["Id"] for r in prod["Rig"]["Rings"]],
           "LED strip runs on each ring in turn, in Rig.Rings' order")
    shape = set(prod["Fixtures"][0])
    expect(all(set(f) == shape for f in rows), "LED strip rows share the Fixtures rows' keys")
    expect([set(r) for r in prod["Show"]["Runs"]] == [{"Model", "Run"}] * count
           and [r["Run"] for r in prod["Show"]["Runs"]] == [f["Id"] for f in rows], "Show.Runs: {Model, Run} per run")
    keys = {"id", "group", "topology", "sampleCount", "origin", "direction", "radius"}
    domains = prod["ArchDomains"]
    expect(all(set(d) == keys for d in domains), "ArchDomains rows share RoomTypes.ArchDomain's keys and group")
    expect([d["id"] for d in domains] == [f["Id"] for f in rows], "an ArchDomain per run")
    expect([d["group"] for d in domains] == ["%s%d" % (sp.ZONE["SectorPrefix"], f["Sector"]) for f in rows],
           "each domain's group its sector zone")
    expect(all(d["topology"] == sp.DOMAIN_PATH and d["origin"] == sp.DOMAIN_ORIGIN
               and d["direction"] == sp.DOMAIN_DIRECTION for d in domains), "domains are paths from 0, direction +1")
    expect(max(d["radius"] for d in domains) == 1 and all(0 < d["radius"] <= 1 for d in domains),
           "domain radii over the widest ring's")
    expect(sp.FINISH.get(rig.FINISH_LIT) == sr.FINISH_KIT + "SeoulTowers.TowerWhite",
           "the Tower white finish under the rig's lit key")
    expect(sp.FINISH.get(strips.FINISH_LED) == sr.FINISH_PALETTE + "LedWhite",
           "the LED white finish under the strips' key")


def test_spines(ctx, prod):
    """spine_lines(ctx): the roof's three spines in the archive trusses' place (answer 123: no truss is built), the
    production ring's hangers keeping the archive primary hangers' ids, and the other rings' hangers house ids."""
    lines = sp.spine_lines(ctx)
    expect(len(lines) == SPINES and all(s[spines.SPINE_SOURCE] == spines.SEAT_ROOF for s in lines),
           "the roof's spines stand for the radial trusses")
    archive = {o["id"] for o in ctx.role(sp.Role.PRIMARY_HANGER)}
    ids = [h["Id"] for h in prod["Rig"]["Hangers"]]
    expect(archive <= set(ids) and len(set(ids)) == len(ids), "the archive primary hangers among the ring hangers")
    expect(all(i in archive or i.startswith(RT["HANGER_ID"].split("%")[0]) for i in ids), "the rest are house ids")


def test_envelopes(ctx, prod):
    """rig_envelopes(ctx): the built Rig table's envelopes, changing nothing in the table; every part built for a
    footing, column, collecting beam or truss member (read back from the rows, seoul_rows.corners) inside one of its
    member's envelopes."""
    before = copy.deepcopy(prod)
    boxes = sp.rig_envelopes(ctx)
    expect(prod == before, "rig_envelopes leaves the Production table as built")
    plain = [{k: v for k, v in e.items() if k != RT["EXPOSED_KEY"]} for e in boxes]
    expect(plain == rig.envelopes(prod["Rig"]), "rig_envelopes(ctx) gives the built Rig table's envelopes")
    marked = {e["Id"]: e[RT["EXPOSED_KEY"]] for e in boxes if RT["EXPOSED_KEY"] in e}
    every = all(e.get(RT["EXPOSED_KEY"]) == RT["EXPOSED"][e["Id"]] for e in boxes if e["Id"] in RT["EXPOSED"])
    expect(marked == RT["EXPOSED"] and every, "Exposed on every envelope of the exposed members, absent elsewhere")
    expect(set(RT["EXPOSED"].values()) <= {row[0] for row in TOWERS},
           "the exposed members' tower keys are s4's (seoul_towers_values.TOWERS)")
    r = prod["Rig"]
    expect(len(boxes) == len(r["Footings"]) + 2 * len(r["Columns"]) + len(r["Beams"]) + len(r["Trusses"]),
           "an envelope per footing, column, column foot, collecting beam and radial truss (%d)" % len(boxes))
    members = rig.member_envelopes(r, boxes)
    t = sr.reader(prod).decoded()
    col = {c: i for i, c in enumerate(sr.FIELDS[sr.KEY_PARTS])}
    meta = t[sr.KEY_META]
    inside, outside = 0, []
    for i, row in enumerate(t[sr.KEY_PARTS], 1):
        m = row[col["meta"]]
        mine = members.get(meta[m - 1][0]) if m > 0 else None
        if mine is None:
            continue
        corners = sr.corners(row)
        if any(all(rig.envelope_contains(e, q, ROW_TOL) for q in corners) for e in mine):
            inside += 1
        else:
            outside.append("%s part %d" % (meta[m - 1][0], i))
    expect(len(outside) == 0 and inside > 0, "every rig part inside its member's envelope (%d inside)%s"
           % (inside, ": outside " + ", ".join(outside[:5]) if outside else ""))
    expect(sp.LED_ID == sp.SHOW_RUNS["RIG_RUN_ID"], "the LED strip ids are the run contract's format")


class MockStadium:
    """A ctx carrying only s2's Stadium table, its entrances the given (key, kind) records."""

    def __init__(self, records):
        rows = [{sp.RECORD["Key"]: key, sp.RECORD["Kind"]: kind} for key, kind in records]
        self.tables = {sp.STADIUM_KEY: {sp.ENTRANCES_KEY: rows}}


def test_entrances():
    """Spots.Entrances reads grand records, then joint records, each in record order; exits apart; the placeholders
    only while the table holds neither kind."""
    kind = sp.ENTRANCE_KIND
    ctx = MockStadium([("JointA", kind["Joint"]), ("Grand1", kind["Grand"]), ("Exit01", kind["Exit"]),
                       ("JointB", kind["Joint"]), ("Grand2", kind["Grand"])])
    got = sp._entrance_keys(ctx, sp.ENTRANCE_KINDS, sp.ENTRANCES_PLACEHOLDER)
    expect(got == ["Grand1", "Grand2", "JointA", "JointB"], "entrances: grand then joint, each in record order, got %r"
           % (got,))
    got = sp._entrance_keys(ctx, sp.EXIT_KINDS, sp.EXITS_PLACEHOLDER)
    expect(got == ["Exit01"], "exits: the exit records only, got %r" % (got,))
    expect(sp.ENTRANCES_KEY not in sp._placeholders_in_use(ctx), "entrances held by grand and joint records")
    joints = MockStadium([("JointA", kind["Joint"])])
    expect(sp._entrance_keys(joints, sp.ENTRANCE_KINDS, sp.ENTRANCES_PLACEHOLDER) == ["JointA"],
           "entrances: joint records alone")
    expect(sp.ENTRANCES_KEY not in sp._placeholders_in_use(joints), "entrances held by joint records alone")
    exits = MockStadium([("Exit01", kind["Exit"])])
    expect(sp._entrance_keys(exits, sp.ENTRANCE_KINDS, sp.ENTRANCES_PLACEHOLDER) == list(sp.ENTRANCES_PLACEHOLDER),
           "entrances: the placeholders while no grand or joint record lands")
    expect(sp.ENTRANCES_KEY in sp._placeholders_in_use(exits), "entrances placeholder in use without grand or joint")


def test_client(data):
    for key in ("Names", "Fixtures", "Zones", "HeadLimits", "HeadRest", "SoundPoints", "Spots", "ArchDomains",
                "LaserBeams", "LaserWall", "Rings"):
        expect(key in data, "client has " + key)
    expect(data.get("LaserBeams") == fixtures.LASER["BEAMS"],
           "client LaserBeams is the laser fan's beam count, got %r" % (data.get("LaserBeams"),))
    row_keys = {"Id", "Family", "Group", "Sector", "Station", "Pylon", "Position", "Yaw", "Tilt", "Azimuth", "Mount",
                "BindingKey", "Zone", "Aim", "Fan", "Rise", "Reach", "AimSpeaker"}
    set_keys = {"Set", "Cluster"}  # a new laser set's row's (RigTypes.StadiumRow), together or not at all
    expect(all(set(r) in (row_keys, row_keys | set_keys) for r in data["Fixtures"]),
           "client fixture rows share the contract's keys, a new set's row with its Set and Cluster")
    expect(all((r["Pylon"] != sp.NO_PYLON) == (r["Group"] == "pylon") for r in data["Fixtures"]),
           "Pylon set on pylon rows only")
    expect(all((r["Station"] != sp.NO_STATION) == (r["Group"] == "platform") for r in data["Fixtures"]),
           "Station set on platform rows only")
    zone_keys = {"Id", "Topology", "Center", "HalfExtents", "FocusHeight", "ParentId"}
    expect(all(set(z) == zone_keys for z in data["Zones"]), "zone rows share one shape")
    expect(not has_none(data), "no None in the client table")
    wall = data["LaserWall"]
    expect(set(wall) == {"R", "Z"} and wall["R"] > 0 and wall["Z"] > 0, "the laser wall has a radius and a height")
    rings = data["Rings"]
    expect(len(rings) > 0 and all(set(r) == {"Id", "Centre", "InnerR", "OuterR", "ZMin", "ZMax"} for r in rings),
           "client ring rows share one shape")
    spots = data["Spots"]
    expect(set(spots["Walk"]) == {"R0", "R1", "Via"}, "the DJs' walk band carries R0, R1 and its side, Via")
    points = [p for c in spots["Sets"] for p in c["Stands"]] + [p for a in spots["Approach"] for p in a["Points"]] + [
        spots["Floor"]["Centre"], spots["Zone"]["Min"], spots["Zone"]["Max"]] + [
        b[k] for b in spots["Floor"]["Exclusions"] for k in ("C", "S")] + [p["Position"] for p in data["SoundPoints"]]
    expect(all(isinstance(p, dict) and set(p) == {"x", "y", "z"} for p in points), "every client point is {x, y, z}")
    keys = [r["BindingKey"] for r in data["Fixtures"]]
    expect(len(keys) == len(set(keys)), "binding keys unique")
    zone_ids = {z["Id"] for z in data["Zones"]}
    expect(len(data["Zones"]) == 1 + sp.SECTOR_COUNT + sp.COMPOUND_COUNT, "zones: floor, 6 sectors, 8 pylons")
    expect(all(r["Zone"] in zone_ids for r in data["Fixtures"]), "every fixture's zone exists")
    for r in data["Fixtures"]:
        if r["Family"] == "Head":
            expect(abs((r["Yaw"] - r["Azimuth"] - QUARTER + 180) % 360 - 180) < 1e-2,
                   "%s: head Yaw = Azimuth + 90" % r["Id"])
            expect(r["Tilt"] == -90, "%s: head hangs straight down" % r["Id"])
    lim = data["HeadLimits"]
    expect(math.isclose(lim["PanMax"], 3 * math.pi) and math.isclose(lim["TiltMax"], math.pi / 6),
           "head limits: pan 1.5 turns, tilt up to pi/6")


def main():
    plan = runpy.run_path(str(GENERATOR), run_name="notmain")
    objects, constants, _ = plan["load_archive"]()
    ctx = plan["Ctx"](objects, constants)
    tables, clients, results = plan["run_sections"](ctx, lambda *_: None)
    test_checks(results)
    test_sectors()
    test_entrances()
    test_tables(ctx, tables[KEY])
    test_envelopes(ctx, tables[KEY])
    test_spines(ctx, tables[KEY])
    test_client(clients[KEY])
    print("DONE seoul_production: %d failed" % len(FAILS))
    return 1 if FAILS else 0


if __name__ == "__main__":
    sys.exit(main())
