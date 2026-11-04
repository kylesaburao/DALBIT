#!/usr/bin/env python3
"""Seoul 2100 (brief 42, answer 63): the stadium venue's run contract, s3's. The one definition of the lit runs' ids,
their architecture domain rows (RoomTypes.ArchDomain) and the towers' agreed run table, with the checks that hold
every section to them. Pure Python 3, stdlib only: load it with runpy (as seoul_production.py does) or import it.

The venue is hanmadang, one show venue (b1's venue contract, v1.3: runs outside the rig model). Its lit runs are:
- the rig's LED strip runs, s3's: RIG_RUN_ID, "house.rigging.led_strip.NNN", group "sector.<n>", topology path,
  radius the run's ring's mid radius over the production ring's (seoul_production.py);
- the towers' Tower white runs, s4's: TOWER_RUN_ID, "house.<TowerKey>.<role>.NNN", group the tower key, radius
  TOWER_RADIUS, the roles, topologies and counts TOWER_RUNS gives.
Every domain row has DOMAIN_FIELDS, origin DOMAIN_ORIGIN and direction DOMAIN_DIRECTION, and sampleCount at least
SAMPLE_MIN. NNN counts from 001 within its (group, role).

API
    TOWER_RUNS                      {tower key: {role: (topology, count)}}: the towers' runs (agreed by s4 and s3
                                    through d2); read-only
    tower_run_ids(expected=TOWER_RUNS) -> [id]   every tower run id that table expects, in its order
    parse(run_id) -> (key, role, number) or None  a run id's parts (key RIG_GROUP for a rig run, else the tower key);
                                    None when the id matches neither format
    validate(runs, domains, expected=None) -> [(passed, message)]
        runs: run ids, each run once (Show.Runs' Run values, or a section's distinct ShowLines run ids);
        domains: ArchDomains rows. Checks every id's format, ids unique across runs and across domains, runs and
        domains one to one by id, every row's fields complete and in range, sampleCount at least SAMPLE_MIN, and,
        when expected is given (TOWER_RUNS' shape), the tower runs exactly that table's ids with its topologies.
    section_runs(table) -> [id]     a section table's run ids: Show.Runs' Run values, else its ShowLines' distinct runs
    venue_checks(ctx) -> [(passed, message)]
        Every section of VENUE_SECTIONS that has run (ctx.tables), validated together: ids unique venue-wide, and the
        towers' set against TOWER_RUNS when the Towers section has run. Call it from a section's checks that runs
        after both (s4's towers checks).

The suite: python3 studio/context/tests/seoul_show_runs_test.py
"""
import re
from types import MappingProxyType

# ---------------------------------------------------------------------------------------------------- run ids
ID_SEP = "."
HOUSE = "house"                # a house-added object's id prefix (rows.md: house.<group>.<role>.<nnn>)
RIG_GROUP = "rigging"          # the archive group the rig's strips belong to
RIG_ROLE = "led_strip"         # their role
NUMBER = "%03d"                # a run's number within its (group, role), from 001
NUMBER_DIGITS = 3              # NUMBER's width, for parsing
NUMBER_MIN = 1
RIG_RUN_ID = ID_SEP.join((HOUSE, RIG_GROUP, RIG_ROLE, NUMBER))   # house.rigging.led_strip.NNN
TOWER_RUN_ID = ID_SEP.join((HOUSE, "%s", "%s", NUMBER))          # house.<TowerKey>.<role>.NNN
# The two formats as messages name them
NUMBER_TEXT = "NNN"
FORMATS_TEXT = ", ".join((ID_SEP.join((HOUSE, RIG_GROUP, RIG_ROLE, NUMBER_TEXT)),
                          ID_SEP.join((HOUSE, "<TowerKey>", "<role>", NUMBER_TEXT))))

# ---------------------------------------------------------------------------------------------------- domain rows
TOPOLOGY_PATH = "path"         # RoomNames.DomainTopology.Path: an open line, u from its first sample to its last
TOPOLOGY_RING = "ring"         # RoomNames.DomainTopology.Ring: a closed loop
TOPOLOGIES = (TOPOLOGY_PATH, TOPOLOGY_RING)
RIG_TOPOLOGY = TOPOLOGY_PATH   # a rig run is one ring's arc within one sector
DOMAIN_FIELDS = ("id", "group", "topology", "sampleCount", "origin", "direction", "radius")
DOMAIN_ORIGIN = 0              # u of sample 1
DOMAIN_DIRECTION = 1           # u rises with the sample number
TOWER_RADIUS = 1               # every tower run's radius share
RADIUS_MAX = 1                 # a radius is a share of the venue's widest run (the production ring's): in (0, 1]
SAMPLE_MIN = 1                 # every run has a sample

# The towers' 17 runs (brief 42 answer 63, s4's v2 frame, confirmed by d2; answer 110: SKY GATE's two frame edges,
# frame_edge.001 the boulevard mouth and .002 the stadium mouth, both rings). Not runs: the foot rings, NEEDLE's glass
# band, the node plates (sampled on a ribbon run), the tip lamp and SKY GATE's warm ribs.
TOWER_RUNS = MappingProxyType({
    "Needle": MappingProxyType({"ribbon": (TOPOLOGY_PATH, 4)}),
    "Gust": MappingProxyType({"corner_line": (TOPOLOGY_PATH, 4), "diagonal_line": (TOPOLOGY_PATH, 4),
                              "outline": (TOPOLOGY_RING, 1)}),
    "SkyGate": MappingProxyType({"frame_edge": (TOPOLOGY_RING, 2), "curve_line": (TOPOLOGY_PATH, 2)}),
})

_RIG_PATTERN = re.compile(r"^%s\.%s\.%s\.(\d{%d})$" % (HOUSE, RIG_GROUP, RIG_ROLE, NUMBER_DIGITS))
_TOWER_PATTERN = re.compile(r"^%s\.(%s)\.([a-z][a-z_]*)\.(\d{%d})$"
                            % (HOUSE, "|".join(map(re.escape, TOWER_RUNS)), NUMBER_DIGITS))

# ---------------------------------------------------------------------------------------------------- the sections
PRODUCTION_KEY = "Production"  # SeoulPlan's section keys (seoul_plan.SECTIONS)
TOWERS_KEY = "Towers"
VENUE_SECTIONS = (PRODUCTION_KEY, TOWERS_KEY)   # the sections whose tables carry the venue's runs
DOMAINS_KEY = "ArchDomains"    # a section's domain rows
SHOW_KEY = "Show"              # a section's Show table, and its Runs ({Model, Run} per run)
SHOW_RUNS_KEY = "Runs"
SHOW_RUN = "Run"
LINES_KEY = "ShowLines"        # a section's {part, run, sample} rows (seoul_towers_frame.LINES_KEY)
LINE_RUN = "run"

SHOWN = 5                      # offenders a message names at most
PREFIX = "show runs: "
VENUE_PREFIX = "venue: "


def tower_run_ids(expected=TOWER_RUNS):
    """Every tower run id expected gives, by tower, role and number, in its order."""
    return [TOWER_RUN_ID % (key, role, n) for key, roles in expected.items() for role, (_, count) in roles.items()
            for n in range(NUMBER_MIN, count + NUMBER_MIN)]


def parse(run_id):
    """(key, role, number) of a run id in either format (key RIG_GROUP for a rig run), or None."""
    if not isinstance(run_id, str):
        return None
    m = _RIG_PATTERN.match(run_id)
    if m is not None:
        key, role, digits = RIG_GROUP, RIG_ROLE, m.group(1)
    else:
        m = _TOWER_PATTERN.match(run_id)
        if m is None:
            return None
        key, role, digits = m.group(1), m.group(2), m.group(3)
    number = int(digits)
    return (key, role, number) if number >= NUMBER_MIN else None


def _named(items):
    items = sorted(str(i) for i in items)
    return "" if len(items) == 0 else ": " + ", ".join(items[:SHOWN]) + (" and %d more" % (len(items) - SHOWN)
                                                                             if len(items) > SHOWN else "")


def _repeated(ids):
    seen, out = set(), set()
    for i in ids:
        (out if i in seen else seen).add(i)
    return out


def _is_count(v):
    return isinstance(v, int) and not isinstance(v, bool)


def _is_number(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool)


def _row_faults(row):
    """What is wrong with one domain row's fields (empty when nothing is)."""
    if not isinstance(row, dict) or set(row) != set(DOMAIN_FIELDS):
        return ["fields %s" % (sorted(row) if isinstance(row, dict) else type(row).__name__)]
    parsed = parse(row["id"])
    out = []
    if not isinstance(row["group"], str) or row["group"] == "":
        out.append("group %r" % (row["group"],))
    elif parsed is not None and parsed[0] != RIG_GROUP and row["group"] != parsed[0]:
        out.append("group %s, not its tower %s" % (row["group"], parsed[0]))
    if row["topology"] not in TOPOLOGIES or (parsed is not None and parsed[0] == RIG_GROUP
                                            and row["topology"] != RIG_TOPOLOGY):
        out.append("topology %r" % (row["topology"],))
    if row["origin"] != DOMAIN_ORIGIN or row["direction"] != DOMAIN_DIRECTION:
        out.append("origin %r direction %r" % (row["origin"], row["direction"]))
    radius = row["radius"]
    if parsed is not None and parsed[0] != RIG_GROUP:
        bad_radius = not _is_number(radius) or radius != TOWER_RADIUS
    else:
        bad_radius = not _is_number(radius) or not 0 < radius <= RADIUS_MAX
    if bad_radius:
        out.append("radius %r" % (radius,))
    return out


def _check_expected(runs, domains, expected):
    want = tower_run_ids(expected)
    have = [r for r in runs if parse(r) is None or parse(r)[0] != RIG_GROUP]   # every run but the rig's
    missing, extra = set(want) - set(have), set(have) - set(want)
    topo = {d.get("id"): d.get("topology") for d in domains if isinstance(d, dict)}
    wrong = [i for i in want if i in topo and topo[i] != expected[parse(i)[0]][parse(i)[1]][0]]
    tally = ", ".join("%s %d" % (key, sum(count for _, count in roles.values())) for key, roles in expected.items())
    return (len(missing) == 0 and len(extra) == 0 and len(wrong) == 0,
            PREFIX + "the tower runs are the agreed %d (%s): %d present, %d missing%s, %d unexpected%s, %d with the "
            "wrong topology%s" % (len(want), tally, len(want) - len(missing), len(missing), _named(missing),
                                  len(extra), _named(extra), len(wrong), _named(wrong)))


def validate(runs, domains, expected=None):
    """The module docstring's validate."""
    runs, domains = list(runs), list(domains)
    ids = [d.get("id") if isinstance(d, dict) else None for d in domains]
    bad_format = {i for i in runs + ids if parse(i) is None}
    repeated = _repeated(runs) | _repeated(ids)
    unmatched = set(runs) ^ set(ids)
    faults = {}
    for d, i in zip(domains, ids):
        found = _row_faults(d)
        if len(found) > 0:
            faults[i] = found
    counts = [d.get("sampleCount") for d in domains if isinstance(d, dict)]
    few = [i for d, i in zip(domains, ids) if not isinstance(d, dict) or not _is_count(d.get("sampleCount"))
           or d["sampleCount"] < SAMPLE_MIN]
    out = [
        (len(bad_format) == 0, PREFIX + "%d run and %d domain ids in the venue's formats (%s)%s"
         % (len(runs), len(ids), FORMATS_TEXT, _named(bad_format))),
        (len(repeated) == 0, PREFIX + "ids unique across the runs and across the domains%s" % _named(repeated)),
        (len(unmatched) == 0, PREFIX + "runs and domains one to one by id (%d runs, %d domains)%s"
         % (len(runs), len(ids), _named(unmatched))),
        (len(faults) == 0, PREFIX + "every domain row has %s, origin %d, direction %d, a known topology, a tower's "
         "group its key and radius %d, the rig's in (0, %d]%s" % ("/".join(DOMAIN_FIELDS), DOMAIN_ORIGIN,
                                                                  DOMAIN_DIRECTION, TOWER_RADIUS, RADIUS_MAX,
                                                                  _named("%s %s" % (i, "; ".join(f))
                                                                         for i, f in faults.items()))),
        (len(few) == 0, PREFIX + "every sampleCount at least %d (%s)%s"
         % (SAMPLE_MIN, "%d to %d" % (min(counts), max(counts)) if all(_is_count(c) for c in counts) and counts
            else "%d rows" % len(counts), _named(few))),
    ]
    if expected is not None:
        out.append(_check_expected(runs, domains, expected))
    return out


def section_runs(table):
    """A section table's run ids: its Show.Runs' Run values when it has them, else its ShowLines' distinct runs in
    order of first appearance."""
    show = table.get(SHOW_KEY)
    if isinstance(show, dict) and SHOW_RUNS_KEY in show:
        return [r[SHOW_RUN] for r in show[SHOW_RUNS_KEY]]
    out, seen = [], set()
    for line in table.get(LINES_KEY, []):
        if line[LINE_RUN] not in seen:
            seen.add(line[LINE_RUN])
            out.append(line[LINE_RUN])
    return out


def venue_checks(ctx):
    """The module docstring's venue_checks."""
    present = [k for k in VENUE_SECTIONS if k in ctx.tables and len(ctx.section(k)) > 0]
    runs, domains, tally = [], [], []
    for key in present:
        table = ctx.section(key)
        mine = section_runs(table)
        runs += mine
        domains += list(table.get(DOMAINS_KEY, []))
        tally.append("%s %d" % (key, len(mine)))
    expected = TOWER_RUNS if TOWERS_KEY in present else None
    out = [(passed, VENUE_PREFIX + message) for passed, message in validate(runs, domains, expected)]
    out.append((True, VENUE_PREFIX + "%d runs over %s%s" % (len(runs), ", ".join(tally) if tally else "no section",
                                                            "" if expected is not None else
                                                            " (the towers' set unchecked: Towers hasn't run)")))
    return out
