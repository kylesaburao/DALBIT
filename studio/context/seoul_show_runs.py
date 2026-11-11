#!/usr/bin/env python3
"""Seoul 2100 (brief 42, answer 63): the stadium venue's run contract, s3's. The one definition of the lit runs' ids,
their architecture domain rows (RoomTypes.ArchDomain) and the towers' agreed run table, with the checks that hold
every section to them. Pure Python 3, stdlib only: load it with runpy (as seoul_production.py does) or import it.

The venue is hanmadang, one show venue (b1's venue contract, v1.3: runs outside the rig model). Its lit runs are:
- the rig's LED strip runs, s3's: RIG_RUN_ID, "house.rigging.led_strip.NNN", group "sector.<n>", topology path,
  radius the run's ring's mid radius over the widest ring's (seoul_production.py);
- the towers' Tower white runs, s4's: TOWER_RUN_ID, "house.<TowerKey>.<role>.NNN", group the tower key, radius
  TOWER_RADIUS, the roles, topologies and counts TOWER_RUNS gives;
- the stadium wall's Tower white runs (brief 56 items 10, 17 and 63, the forks' and the wall's show lines):
  STADIUM_RUN_ID, "house.stadium.<role>.NNN", group STADIUM_GROUP, radius STADIUM_RADIUS, the roles, topologies and
  counts STADIUM_RUNS gives.
Every domain row has DOMAIN_FIELDS, origin DOMAIN_ORIGIN and direction DOMAIN_DIRECTION, and sampleCount at least
SAMPLE_MIN. NNN counts from 001 within its (group, role).

API
    TOWER_RUNS                      {tower key: {role: (topology, count)}}: the towers' iteration 2 runs (agreed by
                                    s4 and s3 through d2); read-only. A kit tower (brief 60, its tower module built:
                                    seoul_towers_kit) runs the kit's show roles instead, eave_line rings and
                                    chamfer_line paths (seoul_towerkit_values.SHOW_ROLES), counted by its module's
                                    RUN_COUNTS: seoul_towers_kit.tower_runs(TOWER_RUNS) is the towers' table then,
                                    which seoul_towers' venue checks pass to venue_checks
    STADIUM_RUNS                    {STADIUM_GROUP: {role: (topology, count)}}: the stadium wall's runs; read-only
    WALL_LINE_RUNS                  {role: (topology, count)}: the wall's white show lines' runs (the *_ROLE names),
                                    in their export order; read-only
    tower_run_ids(expected=TOWER_RUNS) -> [id]   every tower run id that table expects, in its order
    stadium_run_ids(expected=STADIUM_RUNS) -> [id]   every stadium run id that table expects, in its order
    parse(run_id) -> (key, role, number) or None  a run id's parts (key RIG_GROUP for a rig run, STADIUM_GROUP for a
                                    stadium run, else the tower key); None when the id matches none of the formats
    validate(runs, domains, expected=None) -> [(passed, message)]
        runs: run ids, each run once (Show.Runs' Run values, or a section's distinct ShowLines run ids);
        domains: ArchDomains rows. Checks every id's format, ids unique across runs and across domains, runs and
        domains one to one by id, every row's fields complete and in range, sampleCount at least SAMPLE_MIN, and,
        when expected is given (TOWER_RUNS' or STADIUM_RUNS' shape), the runs of its keys exactly that table's ids
        with its topologies.
    section_runs(table) -> [id]     a section table's run ids: Show.Runs' Run values, else its ShowLines' distinct runs
    venue_checks(ctx, towers_expected=TOWER_RUNS) -> [(passed, message)]
        Every section of VENUE_SECTIONS that has run (ctx.tables), validated together (each section's ArchDomains and
        WALL_DOMAINS_KEY rows): ids unique venue-wide, the towers' set against towers_expected (TOWER_RUNS' shape) when
        the Towers section has run, and, when the Stadium table carries a Show (its runs were published), the stadium's against STADIUM_RUNS
        for every role with a run anywhere; the roles with none are named PENDING in the INFO line. Call it from a
        section's checks that runs after them all (s4's towers checks).
    stadium_expected(roles) -> table   STADIUM_RUNS narrowed to roles (expected's shape)
    stadium_role(run_id) -> role or None   a stadium run id's role
    stadium_domain(run_id, sample_count) -> row   a stadium run's domain row
    client_domains(production, stadium, towers=None) -> [row]   SeoulShowPlan.Production.ArchDomains: the Production
        table's rows (the rig's runs), then the Stadium table's ArchDomains (the forks', then the wall's lines'), then
        the Towers table's WALL_DOMAINS_KEY rows (the towers' base rings' lines; none when a table is None or has
        none), so the venue's room (SeoulRoom) drives every stadium run as it drives the rig's. SeoulRoom orders its
        domains by group: the rig's (a sector's group) first, then the towers' (Towers.ArchDomains), then these
        (STADIUM_GROUP, never a sector's) in this order, so the rig's, the towers' and the forks' indices stay as they
        are.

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
TOWER_RUN_ID = ID_SEP.join((HOUSE, "%s", "%s", NUMBER))          # house.<TowerKey>.<role>.NNN (any house key)
STADIUM_GROUP = "stadium"      # the archive group the stadium wall's runs belong to (seoul_stadium_wall_forks.GROUP)
STADIUM_RUN_ID = ID_SEP.join((HOUSE, STADIUM_GROUP, "%s", NUMBER))   # house.stadium.<role>.NNN
# The three formats as messages name them
NUMBER_TEXT = "NNN"
FORMATS_TEXT = ", ".join((ID_SEP.join((HOUSE, RIG_GROUP, RIG_ROLE, NUMBER_TEXT)),
                          ID_SEP.join((HOUSE, "<TowerKey>", "<role>", NUMBER_TEXT)),
                          ID_SEP.join((HOUSE, STADIUM_GROUP, "<role>", NUMBER_TEXT))))

# ---------------------------------------------------------------------------------------------------- domain rows
TOPOLOGY_PATH = "path"         # RoomNames.DomainTopology.Path: an open line, u from its first sample to its last
TOPOLOGY_RING = "ring"         # RoomNames.DomainTopology.Ring: a closed loop
TOPOLOGIES = (TOPOLOGY_PATH, TOPOLOGY_RING)
RIG_TOPOLOGY = TOPOLOGY_PATH   # a rig run is one ring's arc within one sector
DOMAIN_FIELDS = ("id", "group", "topology", "sampleCount", "origin", "direction", "radius")
DOMAIN_ORIGIN = 0              # u of sample 1
DOMAIN_DIRECTION = 1           # u rises with the sample number
RADIUS_MAX = 1                 # a radius is a share of the venue's widest run (the outermost ring's): in (0, 1]
TOWER_RADIUS = RADIUS_MAX      # every tower run's radius share
STADIUM_RADIUS = RADIUS_MAX    # every stadium wall run's: the wall stands outside the rig's widest ring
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

# The stadium wall's runs (brief 56 item 17, w1's): the forks' Tower white show lines, one path per mouth edge beam
# (seoul_roof_edges.plan's three mouths) per branch family (the through branches rising counter-clockwise, the stopped
# ones), each the family's strips in bearing order, each branch foot to top (seoul_stadium_wall_fork_runs).
FORK_ROLE = "fork_line"
FORK_RUNS = 6                              # three mouth edge beams, two branch families each

# The stadium wall's white show lines (brief 56 items 50 to 59 and 63, w1's): the roles, and each role's runs in the
# order their domains export (after the forks'). seoul_stadium_wall_lines is their naming contract (models, strips,
# grouping) and re-exports these names; its suite holds the counts to its grouping (a drum sector is a run of each
# drum role, a tower ring a run of each ring role).
BASE_GROOVE_ROLE = "base_groove"           # item 50: the lit flutes in the outer base
BAND_ROLE = "band"                         # item 51: the chasing band at the concourse roof line
LOUVRE_EDGE_ROLE = "louvre_edge"           # item 52: each louvre's inner edge
RING_LINE_ROLE = "ring_beam_line"          # item 55: the ring beam's underside
ARCH_LINE_ROLE = "arch_line"               # item 56: the arch's broad line
INNER_PIER_ROLE = "inner_pier_line"        # item 58: up the inner piers, facing the crowd
RING_BAND_ROLE = "tower_ring_band"         # item 59: the towers' base rings' band, louvre edges and lit flutes
RING_LOUVRE_ROLE = "tower_ring_louvre"
RING_GROOVE_ROLE = "tower_ring_groove"
WALL_SECTORS = 6                           # a drum role's runs: one per drum sector (the rig's sectors)
WALL_ARCHES = 1                            # the arrival arch's line: one run
WALL_TOWERS = 3                            # a ring role's runs: one per tower's base ring
WALL_LINE_RUNS = MappingProxyType({
    BASE_GROOVE_ROLE: (TOPOLOGY_PATH, WALL_SECTORS),
    BAND_ROLE: (TOPOLOGY_PATH, WALL_SECTORS),
    LOUVRE_EDGE_ROLE: (TOPOLOGY_PATH, WALL_SECTORS),
    RING_LINE_ROLE: (TOPOLOGY_PATH, WALL_SECTORS),
    ARCH_LINE_ROLE: (TOPOLOGY_PATH, WALL_ARCHES),
    INNER_PIER_ROLE: (TOPOLOGY_PATH, WALL_SECTORS),
    RING_BAND_ROLE: (TOPOLOGY_PATH, WALL_TOWERS),
    RING_LOUVRE_ROLE: (TOPOLOGY_PATH, WALL_TOWERS),
    RING_GROOVE_ROLE: (TOPOLOGY_PATH, WALL_TOWERS),
})
# Every stadium run: the forks', then the wall's lines in their order
STADIUM_RUNS = MappingProxyType({
    STADIUM_GROUP: MappingProxyType({FORK_ROLE: (TOPOLOGY_PATH, FORK_RUNS), **WALL_LINE_RUNS}),
})

_RIG_PATTERN = re.compile(r"^%s\.%s\.%s\.(\d{%d})$" % (HOUSE, RIG_GROUP, RIG_ROLE, NUMBER_DIGITS))
_HOUSE_ROLE = r"([a-z][a-z_]*)"
_TOWER_PATTERN = re.compile(r"^%s\.(%s)\.%s\.(\d{%d})$"
                            % (HOUSE, "|".join(map(re.escape, TOWER_RUNS)), _HOUSE_ROLE, NUMBER_DIGITS))
_STADIUM_PATTERN = re.compile(r"^%s\.(%s)\.%s\.(\d{%d})$"
                              % (HOUSE, re.escape(STADIUM_GROUP), _HOUSE_ROLE, NUMBER_DIGITS))
# each house form's radius share, by its key's family
_HOUSE_RADIUS = {**{key: TOWER_RADIUS for key in TOWER_RUNS}, STADIUM_GROUP: STADIUM_RADIUS}

# ---------------------------------------------------------------------------------------------------- the sections
PRODUCTION_KEY = "Production"  # SeoulPlan's section keys (seoul_plan.SECTIONS)
TOWERS_KEY = "Towers"
STADIUM_KEY = "Stadium"
VENUE_SECTIONS = (PRODUCTION_KEY, TOWERS_KEY, STADIUM_KEY)   # the sections whose tables carry the venue's runs
DOMAINS_KEY = "ArchDomains"    # a section's domain rows
WALL_DOMAINS_KEY = "WallLineDomains"   # the Towers table's domain rows of the wall's ring lines (stadium runs, kept
                                       # out of its ArchDomains so they export after the forks')
SHOW_KEY = "Show"              # a section's Show table ({Venue, Runs}), and its Runs ({Model, Run} per run)
SHOW_VENUE = "Venue"
SHOW_RUNS_KEY = "Runs"
SHOW_MODEL = "Model"
SHOW_RUN = "Run"
LINES_KEY = "ShowLines"        # a section's {part, run, sample} rows (seoul_towers_frame.LINES_KEY)
LINE_RUN = "run"

SHOWN = 5                      # offenders a message names at most
PREFIX = "show runs: "
VENUE_PREFIX = "venue: "


def _house_ids(expected):
    """Every house run id expected gives, by key, role and number, in its order."""
    return [TOWER_RUN_ID % (key, role, n) for key, roles in expected.items() for role, (_, count) in roles.items()
            for n in range(NUMBER_MIN, count + NUMBER_MIN)]


def tower_run_ids(expected=TOWER_RUNS):
    """Every tower run id expected gives, by tower, role and number, in its order."""
    return _house_ids(expected)


def stadium_run_ids(expected=STADIUM_RUNS):
    """Every stadium run id expected gives, by role and number, in its order."""
    return _house_ids(expected)


def stadium_expected(roles):
    """STADIUM_RUNS narrowed to roles (each a stadium role), in STADIUM_RUNS' order."""
    return MappingProxyType({STADIUM_GROUP: MappingProxyType({role: spec for role, spec in
                                                              STADIUM_RUNS[STADIUM_GROUP].items() if role in roles})})


def stadium_role(run_id):
    """A stadium run id's role, or None for any other id."""
    parsed = parse(run_id)
    return parsed[1] if parsed is not None and parsed[0] == STADIUM_GROUP else None


def stadium_domain(run_id, sample_count):
    """A stadium run's domain row: its id, STADIUM_GROUP, a path of sample_count samples, radius STADIUM_RADIUS."""
    return dict(id=run_id, group=STADIUM_GROUP, topology=TOPOLOGY_PATH, sampleCount=sample_count,
                origin=DOMAIN_ORIGIN, direction=DOMAIN_DIRECTION, radius=STADIUM_RADIUS)


def parse(run_id):
    """(key, role, number) of a run id in one of the formats (key RIG_GROUP for a rig run, STADIUM_GROUP for a
    stadium run, else the tower key), or None."""
    if not isinstance(run_id, str):
        return None
    m = _RIG_PATTERN.match(run_id)
    if m is not None:
        key, role, digits = RIG_GROUP, RIG_ROLE, m.group(1)
    else:
        m = _TOWER_PATTERN.match(run_id) or _STADIUM_PATTERN.match(run_id)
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
        out.append("group %s, not its key %s" % (row["group"], parsed[0]))
    if row["topology"] not in TOPOLOGIES or (parsed is not None and parsed[0] == RIG_GROUP
                                            and row["topology"] != RIG_TOPOLOGY):
        out.append("topology %r" % (row["topology"],))
    if row["origin"] != DOMAIN_ORIGIN or row["direction"] != DOMAIN_DIRECTION:
        out.append("origin %r direction %r" % (row["origin"], row["direction"]))
    radius = row["radius"]
    if parsed is not None and parsed[0] != RIG_GROUP:
        bad_radius = not _is_number(radius) or radius != _HOUSE_RADIUS[parsed[0]]
    else:
        bad_radius = not _is_number(radius) or not 0 < radius <= RADIUS_MAX
    if bad_radius:
        out.append("radius %r" % (radius,))
    return out


def _expected_family(expected):
    """Which runs expected covers, as messages name them: the stadium's or the towers'."""
    return "stadium" if set(expected) <= set(STADIUM_RUNS) else "tower"


def _check_expected(runs, domains, expected):
    want = _house_ids(expected)
    # every run of expected's keys, and every run in no format (so a stale id counts against the set)
    have = [r for r in runs if parse(r) is None or parse(r)[0] in expected]
    missing, extra = set(want) - set(have), set(have) - set(want)
    topo = {d.get("id"): d.get("topology") for d in domains if isinstance(d, dict)}
    wrong = [i for i in want if i in topo and topo[i] != expected[parse(i)[0]][parse(i)[1]][0]]
    tally = ", ".join("%s %d" % (key, sum(count for _, count in roles.values())) for key, roles in expected.items())
    return (len(missing) == 0 and len(extra) == 0 and len(wrong) == 0,
            PREFIX + "the %s runs are the agreed %d (%s): %d present, %d missing%s, %d unexpected%s, %d with the "
            "wrong topology%s" % (_expected_family(expected), len(want), tally, len(want) - len(missing),
                                  len(missing), _named(missing), len(extra), _named(extra), len(wrong),
                                  _named(wrong)))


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
         "or the stadium's group its key and radius %d (the stadium's %d), the rig's in (0, %d]%s"
         % ("/".join(DOMAIN_FIELDS), DOMAIN_ORIGIN, DOMAIN_DIRECTION, TOWER_RADIUS, STADIUM_RADIUS, RADIUS_MAX,
            _named("%s %s" % (i, "; ".join(f)) for i, f in faults.items()))),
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


def venue_checks(ctx, towers_expected=TOWER_RUNS):
    """The module docstring's venue_checks."""
    present = [k for k in VENUE_SECTIONS if k in ctx.tables and len(ctx.section(k)) > 0]
    runs, domains, tally = [], [], []
    for key in present:
        table = ctx.section(key)
        mine = section_runs(table)
        runs += mine
        domains += list(table.get(DOMAINS_KEY, [])) + list(table.get(WALL_DOMAINS_KEY, []))
        tally.append("%s %d" % (key, len(mine)))
    towers = towers_expected if TOWERS_KEY in present else None
    stadium = None
    if STADIUM_KEY in present and SHOW_KEY in ctx.section(STADIUM_KEY):
        built = {stadium_role(r) for r in runs}
        stadium = stadium_expected([role for role in STADIUM_RUNS[STADIUM_GROUP] if role in built])
    out = [(passed, VENUE_PREFIX + message) for passed, message in validate(runs, domains, towers)]
    if stadium is not None:
        passed, message = _check_expected(runs, domains, stadium)
        out.append((passed, VENUE_PREFIX + message))
    pending = [role for role in STADIUM_RUNS[STADIUM_GROUP]
               if stadium is not None and role not in stadium[STADIUM_GROUP]]
    unchecked = [why for why, missing in (("the towers' set unchecked: Towers hasn't run", towers is None),
                                          ("the stadium's set unchecked: the Stadium table has no %s" % SHOW_KEY,
                                           stadium is None),
                                          ("PENDING the stadium roles with no run yet: %s" % ", ".join(pending),
                                           len(pending) > 0)) if missing]
    out.append((True, VENUE_PREFIX + "%d runs over %s%s" % (len(runs), ", ".join(tally) if tally else "no section",
                                                            " (%s)" % "; ".join(unchecked) if unchecked else "")))
    return out


def client_domains(production, stadium, towers=None):
    """The module docstring's client_domains."""
    out = list(production.get(DOMAINS_KEY, []))
    if stadium is not None:
        out += list(stadium.get(DOMAINS_KEY, []))
    if towers is not None:
        out += list(towers.get(WALL_DOMAINS_KEY, []))
    return out
