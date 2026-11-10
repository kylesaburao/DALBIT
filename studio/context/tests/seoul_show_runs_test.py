#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_show_runs.py (brief 42, s3; brief 56 item 17's stadium form): the venue's run
contract. The tower id list from TOWER_RUNS and the stadium's from STADIUM_RUNS, parse on the three id formats and on
near misses, validate on a rig, tower and stadium set that keeps the contract and on one fault at a time (each failing
its own check and only that one), section_runs from Show.Runs and from ShowLines, venue_checks on a stub ctx
(Production alone, with good towers, with towers in the old <Key>.Line.<label> ids, with a run id shared across
sections, with a Stadium table with and without its Show, a stadium run left out and a stadium id shared with the rig)
and client_domains (the rig's rows, then the stadium's, then the towers' ring lines); the wall lines' roles (item 63):
the stadium set's size and order, stadium_role, stadium_expected and stadium_domain; venue_checks with only the forks
built (the lines' roles PENDING), with the ring lines in the Towers table's Show and WallLineDomains, and with one of
their domains missing. Prints a FAIL line per failed check and one DONE line, and
exits nonzero on a failure.
Run from the repo root: python3 studio/context/tests/seoul_show_runs_test.py
"""
import copy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_show_runs as runs_mod  # noqa: E402

failures = []

# validate's checks, in the order it returns them
FORMAT, UNIQUE, ONE_TO_ONE, FIELDS, SAMPLES, EXPECTED = range(6)
RIG_RUNS = 18          # the production rig's runs: three rings in six sectors
SECTORS = 6
RIG_RADII = (1, 0.7, 0.55)   # a ring's mid radius over the production ring's: in (0, 1]
SAMPLES_PER_RUN = 8
TOWER_COUNT = 17       # the agreed tower runs (d2's confirmation; answer 110's second SKY GATE frame edge)
FORK_COUNT = 6         # the wall's fork runs: three mouth edge beams, two branch families each (brief 56 item 17)
LINE_COUNT = 40        # the wall's lines (item 63): five drum roles in six sectors, the arch, three ring roles by three
STADIUM_COUNT = FORK_COUNT + LINE_COUNT
RING_ROLES = (runs_mod.RING_BAND_ROLE, runs_mod.RING_LOUVRE_ROLE, runs_mod.RING_GROOVE_ROLE)   # the Towers table's


def check(label, ok, detail=""):
    if not ok:
        failures.append(label)
        print("FAIL %s%s" % (label, ": " + detail if detail else ""))


def rig_domains():
    return [dict(id=runs_mod.RIG_RUN_ID % n, group="sector.%d" % ((n - 1) % SECTORS + 1),
                 topology=runs_mod.TOPOLOGY_PATH, sampleCount=SAMPLES_PER_RUN, origin=runs_mod.DOMAIN_ORIGIN,
                 direction=runs_mod.DOMAIN_DIRECTION, radius=RIG_RADII[(n - 1) // SECTORS])
            for n in range(1, RIG_RUNS + 1)]


def tower_domains():
    out = []
    for i in runs_mod.tower_run_ids():
        key, role, _ = runs_mod.parse(i)
        out.append(dict(id=i, group=key, topology=runs_mod.TOWER_RUNS[key][role][0], sampleCount=SAMPLES_PER_RUN,
                        origin=runs_mod.DOMAIN_ORIGIN, direction=runs_mod.DOMAIN_DIRECTION,
                        radius=runs_mod.TOWER_RADIUS))
    return out


def stadium_domains():
    out = []
    for i in runs_mod.stadium_run_ids():
        key, role, _ = runs_mod.parse(i)
        out.append(dict(id=i, group=key, topology=runs_mod.STADIUM_RUNS[key][role][0], sampleCount=SAMPLES_PER_RUN,
                        origin=runs_mod.DOMAIN_ORIGIN, direction=runs_mod.DOMAIN_DIRECTION,
                        radius=runs_mod.STADIUM_RADIUS))
    return out


def ids(domains):
    return [d["id"] for d in domains]


def failing(results):
    return [k for k, (ok, _) in enumerate(results) if not ok]


def check_ids():
    want = runs_mod.tower_run_ids()
    check("17 tower runs", len(want) == TOWER_COUNT, str(len(want)))
    check("tower ids unique", len(set(want)) == len(want))
    check("first and last tower ids",
          want[0] == "house.Needle.ribbon.001" and want[-1] == "house.SkyGate.curve_line.002",
          "%s .. %s" % (want[0], want[-1]))
    check("the rig's id format", runs_mod.RIG_RUN_ID % 7 == "house.rigging.led_strip.007")
    check("parse a rig id", runs_mod.parse("house.rigging.led_strip.018") == ("rigging", "led_strip", 18))
    check("parse a tower id", runs_mod.parse("house.Gust.diagonal_line.004") == ("Gust", "diagonal_line", 4))
    for bad in ("Needle.Line.R03", "house.rigging.led_strip.000", "house.Tower.ribbon.001", "house.Needle.ribbon.01",
                "house.Needle.Ribbon.001", "house.rigging.led_strip.001.x", None, 7):
        check("parse rejects %r" % (bad,), runs_mod.parse(bad) is None)
    wall = runs_mod.stadium_run_ids()
    check("46 stadium runs", len(wall) == STADIUM_COUNT, str(len(wall)))
    check("first and last stadium ids",
          wall[0] == "house.stadium.fork_line.001" and wall[FORK_COUNT - 1] == "house.stadium.fork_line.006"
          and wall[FORK_COUNT] == "house.stadium.base_groove.001" and wall[-1] == "house.stadium.tower_ring_groove.003",
          "%s .. %s" % (wall[0], wall[-1]))
    check("the wall lines' runs total 40", sum(c for _, c in runs_mod.WALL_LINE_RUNS.values()) == LINE_COUNT)
    check("stadium_role", runs_mod.stadium_role("house.stadium.band.002") == runs_mod.BAND_ROLE
          and runs_mod.stadium_role("house.Gust.outline.001") is None and runs_mod.stadium_role(None) is None)
    narrow = runs_mod.stadium_expected((runs_mod.ARCH_LINE_ROLE, runs_mod.FORK_ROLE))
    check("stadium_expected narrows in STADIUM_RUNS' order",
          list(narrow[runs_mod.STADIUM_GROUP]) == [runs_mod.FORK_ROLE, runs_mod.ARCH_LINE_ROLE]
          and runs_mod.stadium_run_ids(narrow) == ["house.stadium.fork_line.%03d" % n for n in range(1, 7)]
          + ["house.stadium.arch_line.001"], repr(narrow))
    row = runs_mod.stadium_domain("house.stadium.arch_line.001", 9)
    check("stadium_domain keeps the contract",
          all(ok for ok, _ in runs_mod.validate([row["id"]], [row])) and row["sampleCount"] == 9, repr(row))
    check("the stadium's id format", runs_mod.STADIUM_RUN_ID % (runs_mod.FORK_ROLE, 3) == "house.stadium.fork_line.003")
    check("parse a stadium id", runs_mod.parse("house.stadium.fork_line.006") == ("stadium", "fork_line", 6))
    for bad in ("house.Stadium.fork_line.001", "house.stadium.fork_line.000", "house.stadium.Fork_line.001",
                "house.stadium.fork_line.01", "house.stadiums.fork_line.001", "stadium.fork_line.001"):
        check("parse rejects %r" % (bad,), runs_mod.parse(bad) is None)


def check_validate():
    rig, towers = rig_domains(), tower_domains()
    good = runs_mod.validate(ids(rig), rig)
    check("the rig's runs keep the contract", failing(good) == [] and len(good) == EXPECTED, repr(good))
    both = rig + towers
    good = runs_mod.validate(ids(both), both, runs_mod.TOWER_RUNS)
    check("the rig and tower runs keep the contract", failing(good) == [] and len(good) == EXPECTED + 1, repr(good))

    def one_fault(label, run_ids, domains, want):
        got = failing(runs_mod.validate(run_ids, domains, runs_mod.TOWER_RUNS))
        check(label + " fails only its check", got == want, "failed %s, expected %s" % (got, want))

    def edited(index, **change):
        out = copy.deepcopy(both)
        out[index].update(change)
        return out

    first_tower = len(rig)
    one_fault("a duplicated run", ids(both) + [ids(both)[0]], both, [UNIQUE])
    one_fault("a run without a domain", ids(both)[:-1], both, [ONE_TO_ONE, EXPECTED])
    one_fault("an origin off 0", ids(both), edited(0, origin=1), [FIELDS])
    one_fault("a direction off 1", ids(both), edited(0, direction=-1), [FIELDS])
    one_fault("a rig radius over 1", ids(both), edited(0, radius=1.2), [FIELDS])
    one_fault("a rig ring topology", ids(both), edited(0, topology=runs_mod.TOPOLOGY_RING), [FIELDS])
    one_fault("an unknown topology", ids(both), edited(first_tower, topology="loop"), [FIELDS, EXPECTED])
    one_fault("a tower radius off 1", ids(both), edited(first_tower, radius=0.5), [FIELDS])
    one_fault("a tower group not its key", ids(both), edited(first_tower, group="Gust"), [FIELDS])
    one_fault("an empty group", ids(both), edited(0, group=""), [FIELDS])
    one_fault("a sampleCount of 0", ids(both), edited(0, sampleCount=0), [SAMPLES])
    one_fault("a boolean sampleCount", ids(both), edited(0, sampleCount=True), [SAMPLES])
    lacking = copy.deepcopy(both)
    del lacking[0]["radius"]
    one_fault("a row missing a field", ids(both), lacking, [FIELDS])
    ring = runs_mod.TOWER_RUNS["Gust"]["outline"][0]
    path = next(i for i, d in enumerate(both) if d["topology"] == runs_mod.TOPOLOGY_PATH and i >= first_tower)
    one_fault("a tower run with another known topology", ids(both), edited(path, topology=ring), [EXPECTED])
    short = both[:-1]
    one_fault("a tower run left out", ids(short), short, [EXPECTED])
    extra = both + [dict(both[first_tower], id="house.Needle.ribbon.005")]
    one_fault("a tower run past the agreed count", ids(extra), extra, [EXPECTED])
    old = [dict(d, id="Needle.Line.R%02d" % k) for k, d in enumerate(towers, 1)]
    got = failing(runs_mod.validate(ids(rig + old), rig + old, runs_mod.TOWER_RUNS))
    check("the old <Key>.Line.<label> ids fail the format and the agreed set", FORMAT in got and EXPECTED in got,
          repr(got))
    check_validate_stadium(rig, towers)


def check_validate_stadium(rig, towers):
    wall = stadium_domains()
    every = rig + towers + wall
    for label, expected in (("the towers'", runs_mod.TOWER_RUNS), ("the stadium's", runs_mod.STADIUM_RUNS)):
        good = runs_mod.validate(ids(every), every, expected)
        check("the rig, tower and stadium runs keep the contract against %s set" % label,
              failing(good) == [] and len(good) == EXPECTED + 1, repr(good))

    def one_fault(label, run_ids, domains, want, expected=runs_mod.STADIUM_RUNS):
        got = failing(runs_mod.validate(run_ids, domains, expected))
        check(label + " fails only its check", got == want, "failed %s, expected %s" % (got, want))

    def edited(index, **change):
        out = copy.deepcopy(every)
        out[index].update(change)
        return out

    first_wall = len(rig) + len(towers)
    one_fault("a stadium radius off 1", ids(every), edited(first_wall, radius=0.5), [FIELDS])
    one_fault("a stadium group not its key", ids(every), edited(first_wall, group="Gust"), [FIELDS])
    one_fault("a stadium ring topology", ids(every), edited(first_wall, topology=runs_mod.TOPOLOGY_RING), [EXPECTED])
    short = every[:-1]
    one_fault("a stadium run left out", ids(short), short, [EXPECTED])
    one_fault("a stadium run left out, against the towers' set", ids(short), short, [], runs_mod.TOWER_RUNS)
    extra = every + [dict(every[first_wall], id=runs_mod.STADIUM_RUN_ID % (runs_mod.FORK_ROLE, STADIUM_COUNT + 1))]
    one_fault("a stadium run past the agreed count", ids(extra), extra, [EXPECTED])


class Ctx:
    """The core's ctx, as far as venue_checks reads it."""

    def __init__(self, tables):
        self.tables = tables

    def section(self, key):
        return self.tables[key]


def tower_table(domains):
    lines = [dict(part=k, run=d["id"], sample=s) for k, (d, s) in enumerate(
        ((d, s) for d in domains for s in range(1, d["sampleCount"] + 1)), 1)]
    return {runs_mod.DOMAINS_KEY: domains, runs_mod.LINES_KEY: lines}


def check_sections():
    rig, towers = rig_domains(), tower_domains()
    production = {runs_mod.DOMAINS_KEY: rig, runs_mod.SHOW_KEY: dict(Runs=[dict(Model=k, Run=i)
                                                                         for k, i in enumerate(ids(rig), 1)])}
    check("section_runs from Show.Runs", runs_mod.section_runs(production) == ids(rig))
    check("section_runs from ShowLines, each run once", runs_mod.section_runs(tower_table(towers)) == ids(towers))
    alone = runs_mod.venue_checks(Ctx({"Production": production, "Towers": {}}))
    check("venue_checks: Production alone passes, the towers' set unchecked",
          all(ok for ok, _ in alone) and len(alone) == EXPECTED + 1, repr(alone))
    full = runs_mod.venue_checks(Ctx({"Production": production, "Towers": tower_table(towers)}))
    check("venue_checks: the rig and good towers pass", all(ok for ok, _ in full) and len(full) == EXPECTED + 2,
          repr(full))
    check("venue_checks: messages carry the venue prefix", all(m.startswith(runs_mod.VENUE_PREFIX) for _, m in full))
    old = [dict(d, id="SkyGate.Line.G%02d" % k) for k, d in enumerate(towers, 1)]
    stale = failing(runs_mod.venue_checks(Ctx({"Production": production, "Towers": tower_table(old)})))
    check("venue_checks: the old tower ids fail the format and the agreed set", stale == [FORMAT, EXPECTED],
          repr(stale))
    shared = copy.deepcopy(towers)
    shared[0]["id"] = rig[0]["id"]
    clash = failing(runs_mod.venue_checks(Ctx({"Production": production, "Towers": tower_table(shared)})))
    check("venue_checks: a run id in two sections fails uniqueness", UNIQUE in clash, repr(clash))
    check_stadium_sections(production, towers)


def stadium_table(domains):
    """A Stadium table carrying the wall's runs as seoul_stadium_wall_fork_runs publishes them."""
    return {runs_mod.DOMAINS_KEY: domains, runs_mod.SHOW_KEY: dict(Venue="hanmadang", Runs=[
        dict(Model=k, Run=i) for k, i in enumerate(ids(domains), 1)])}


def towers_with_rings(towers, rings):
    """A Towers table as the real plan's: the tower runs in Show.Runs and ArchDomains, the ring lines' runs after them
    in Show.Runs and their domains in WALL_DOMAINS_KEY (seoul_stadium_wall_line_runs.add)."""
    every = ids(towers) + ids(rings)
    return {runs_mod.DOMAINS_KEY: towers, runs_mod.WALL_DOMAINS_KEY: rings, runs_mod.SHOW_KEY: dict(
        Venue="hanmadang", Runs=[dict(Model=k, Run=i) for k, i in enumerate(every, 1)])}


def check_stadium_sections(production, towers):
    wall = stadium_domains()
    base = {"Production": production, "Towers": tower_table(towers)}
    full = runs_mod.venue_checks(Ctx(dict(base, Stadium=stadium_table(wall))))
    check("venue_checks: the rig, good towers and the stadium's runs pass, the stadium's set checked",
          all(ok for ok, _ in full) and len(full) == EXPECTED + 3 and "PENDING" not in full[-1][1], repr(full))
    plain = runs_mod.venue_checks(Ctx(dict(base, Stadium={"Parts": [[0]]})))
    check("venue_checks: a Stadium table with no Show passes, the stadium's set unchecked",
          all(ok for ok, _ in plain) and len(plain) == EXPECTED + 2 and "stadium's set unchecked" in plain[-1][1],
          repr(plain))
    short = failing(runs_mod.venue_checks(Ctx(dict(base, Stadium=stadium_table(wall[:-1])))))
    check("venue_checks: a stadium run left out fails the stadium's set only", short == [EXPECTED + 1], repr(short))
    forks = wall[:FORK_COUNT]
    pending = runs_mod.venue_checks(Ctx(dict(base, Stadium=stadium_table(forks))))
    check("venue_checks: the forks alone pass, the lines' roles named PENDING",
          all(ok for ok, _ in pending) and "PENDING" in pending[-1][1] and runs_mod.BAND_ROLE in pending[-1][1],
          repr(pending[-1]))
    rings = [d for d in wall if runs_mod.stadium_role(d["id"]) in RING_ROLES]
    split = dict(base, Stadium=stadium_table([d for d in wall if d not in rings]),
                 Towers=towers_with_rings(towers, rings))
    across = runs_mod.venue_checks(Ctx(split))
    check("venue_checks: the ring lines in the Towers table's Show and wall domains pass with the Stadium's",
          all(ok for ok, _ in across) and "PENDING" not in across[-1][1], repr([m for ok, m in across if not ok]))
    lost = dict(split, Towers=dict(towers_with_rings(towers, rings), **{runs_mod.WALL_DOMAINS_KEY: rings[:-1]}))
    check("venue_checks: a ring run without its domain fails", ONE_TO_ONE in failing(runs_mod.venue_checks(Ctx(lost))))
    shared = copy.deepcopy(wall)
    shared[0]["id"] = production[runs_mod.DOMAINS_KEY][0]["id"]
    clash = failing(runs_mod.venue_checks(Ctx(dict(base, Stadium=stadium_table(shared)))))
    check("venue_checks: a stadium run id in the rig's fails uniqueness", UNIQUE in clash, repr(clash))
    rig = production[runs_mod.DOMAINS_KEY]
    stadium = split["Stadium"][runs_mod.DOMAINS_KEY]
    check("client_domains: the rig's rows, then the stadium's",
          runs_mod.client_domains(production, stadium_table(wall)) == rig + wall)
    check("client_domains: the rig's, the Stadium's, then the Towers table's ring lines (not its tower runs)",
          runs_mod.client_domains(production, split["Stadium"], split["Towers"]) == rig + stadium + rings
          and runs_mod.client_domains(production, None, split["Towers"]) == rig + rings)
    check("client_domains: the rig's rows alone without a Stadium table or its domains",
          runs_mod.client_domains(production, None) == rig and runs_mod.client_domains(production, {}, {}) == rig)
    check("client_domains: a new list, the tables' own unchanged",
          runs_mod.client_domains(production, None) is not rig and len(rig) == RIG_RUNS)


def main():
    check_ids()
    check_validate()
    check_sections()
    print("DONE seoul_show_runs: %d failed; %d tower runs and %d stadium runs agreed"
          % (len(failures), len(runs_mod.tower_run_ids()), len(runs_mod.stadium_run_ids())))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
