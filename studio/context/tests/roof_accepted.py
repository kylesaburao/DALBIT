#!/usr/bin/env python3
"""The stadium roof's accepted check failures: the user's rulings in brief 60's Corrections, "Ship now, all warn" and
"Wait for Rust roof" (docs/prompts/60-tower-redesign.md; docs/detail-notes/60-towers/deploy.md's second-pass list).
The list ends when b4's Rust roof replaces the Python roof and these checks; this file goes with them.

Each entry is one check's FAIL message exactly as the check returns it (seoul_plan prints it after "FAIL Roof: "),
split into its key, the message's fixed opening that names the check (built from the check's own constants where
they exist), and the rest, verbatim, with every figure the check prints: counts, worst values, coordinates and row
ids. Where a check prints only the first few offenders or the worst pair, the entry holds what it prints.
The checks keep their thresholds, tolerances and logic, and seoul_plan still prints these lines as FAIL. Only the
suites below consult the list, each at its checks loop: a FAIL whose whole message equals one of that suite's
entries prints ACCEPTED and isn't counted. Anything else still fails: an unlisted FAIL, a listed check reporting a
worse, better or different figure (its message no longer equals the entry), and a listed entry the suite didn't
report as a FAIL. So every change to these figures updates this list on purpose.

Two entries are consulted by no suite: the clearance lines from the Towers rows print only in seoul_plan's run, where
ctx.tables holds the Towers section (seoul_roof_test's ctx holds Production and Roof alone).

API
    SUITE_ROOF, SUITE_RIBS, SUITE_SKIN   the suites that consult the list (their file names, less ".py")
    Accepted(key, rest, suites)          an entry; .message is key + rest, the whole message
    ENTRIES                              the list
    Ledger(suite, entries=ENTRIES)       one suite's judge over its checks loop:
        .check(ok, msg, fail)            a passing line does nothing; a FAIL equal to one of the suite's entries,
                                         reported for the first time, prints "ACCEPTED <msg>"; any other FAIL calls
                                         fail(False, msg), the suite's own check
        .close(fail)                     calls fail(False, ...) once per suite entry not reported, naming its key and
                                         the whole message it expected
The offline test is studio/context/tests/roof_accepted_test.py.
"""
from __future__ import annotations

import os
import sys
from typing import Callable, NamedTuple, Sequence

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = os.path.dirname(HERE)
sys.path.insert(0, CONTEXT)
import seoul_roof_tower_rules as tr  # noqa: E402
import seoul_towers_values as tv  # noqa: E402

Fail = Callable[[bool, str], None]   # a suite's check(ok, what): prints FAIL and counts it when ok is False

SUITE_ROOF, SUITE_RIBS, SUITE_SKIN = "seoul_roof_test", "seoul_roof_ribs_test", "seoul_roof_skin_test"
ACCEPTED_WORD = "ACCEPTED"
NOT_REPORTED = "roof_accepted: a listed failure wasn't reported as FAIL (fixed or changed: update the list): %s; " \
               "expected: %s"
REPORTED_AGAIN = "roof_accepted: a listed failure was reported again: %s"

_, GUST, SKY_GATE = (row[0] for row in tv.TOWERS)   # the towers' keys, in TOWERS' order
CLEAR_OF = "roof clear of %s: "                     # seoul_roof_checks' clearance line, per label
OUTSIDE = "roof outside %s: "                       # seoul_roof_checks.tower_lines' line, per tower

# the keys: each check's message opening
K_LATTICE = "no lattice part inside a spine's, edge beam's or tower edge's volume "   # seoul_roof_ribs
K_SKIN_COVER = "roof skin closes the outline: "                                       # seoul_roof_skin_checks
K_SKIN_JOINTS = "roof skin head joints: "
K_SKIN_IN_SKIN = "roof skin: no part in another past "
K_EDGES_SKIN = "roof edges: "                                                         # seoul_roof_edges_checks
K_SLOT = CLEAR_OF % tr.LBL_TOWER                                                      # seoul_roof_checks
K_SEATS = CLEAR_OF % tr.LBL_TOWER_SEAT
K_OUTSIDE_GUST = OUTSIDE % GUST
K_OUTSIDE_SKY_GATE = OUTSIDE % SKY_GATE
K_INTERPENETRATION = "roof interpenetration: "


class Accepted(NamedTuple):
    key: str
    rest: str
    suites: tuple[str, ...]

    @property
    def message(self) -> str:
        return self.key + self.rest


LATTICE_SUITES = (SUITE_ROOF, SUITE_RIBS)
SKIN_SUITES = (SUITE_ROOF, SUITE_SKIN)
PLAN_ONLY: tuple[str, ...] = ()

ENTRIES: tuple[Accepted, ...] = (
    Accepted(K_LATTICE,
             "(17 inside: [(8482, 333, 0.12325811366690687), (8482, 334, 0.07309264836112561), (8482, 335, "
             "0.07336278438151567), (8482, 336, 0.046520678461035914), (8483, 336, 0.07373819813551563), (8483, 337, "
             "0.07422369266419082)])",
             LATTICE_SUITES),
    Accepted(K_SKIN_COVER,
             "4 of 251509 samples 1 apart uncovered (more than 0.5 inside the outline, 0.05 from a part): (1526.5, "
             "-416.0), (1530.5, -411.0), (1531.5, -410.0), (1531.5, -409.0); 17438 left open round a kit tower's fin "
             "(seoul_roof_fin_holes)",
             SKIN_SUITES),
    Accepted(K_SKIN_JOINTS,
             "the widest opens 0.608 studs (at most 0.1; 28 wider, at most 0.508 within 58 of a mouth spring: brief "
             "46 item 26; the farthest 37.5)",
             SKIN_SUITES),
    Accepted(K_SKIN_IN_SKIN,
             "0.01 studs (67 pairs, at most 65 within 62.6 of a mouth spring: brief 46 item 26; the deepest 0.200, "
             "the first [(4141, 4183, 0.14666399076418202), (4181, 4183, 0.13344276811324107), (4221, 4265, "
             "0.046907239969982584), (4266, 4310, 0.032057558407359465), (4535, 4579, 0.09390142974984883)]; 0.7, "
             "8.2 and 28.6 studs from the nearest mouth spring, at least 249.4 from the root)",
             SKIN_SUITES),
    Accepted(K_EDGES_SKIN,
             "3 interpenetrations over 0.01, 3 of them skin plates (at most 2, within 51.5 of a mouth spring: brief "
             "46 item 26) (first [(508, 39622, 0.20000000000004547), (509, 39622, 0.0479443477249788), (511, 39622, "
             "0.07709175376339772)])",
             (SUITE_ROOF,)),
    Accepted(K_SLOT,
             "least 1.977 studs (seoul_roof_skin row 34229 to Towers row 37300; at least 2), 9 pairs closer",
             PLAN_ONLY),
    Accepted(K_SEATS,
             "102 touching pairs, deepest overlap 0.0738 studs (seoul_roof_skin row 38967 to Towers row 85725; at "
             "most 0.01), 2 past it",
             PLAN_ONLY),
    Accepted(K_OUTSIDE_GUST,
             "least 0.001 studs outside its outline (seoul_roof_spines row 719; at most 0.01 in), off the seats "
             "least 1.957 studs (seoul_roof_skin row 34229) (the slot 2)",
             (SUITE_ROOF,)),
    Accepted(K_OUTSIDE_SKY_GATE,
             "least 1.957 studs outside its outline (seoul_roof_skin row 41106; at most 0.01 in), off the seats "
             "least 1.957 studs (seoul_roof_skin row 41106) (the slot 2)",
             (SUITE_ROOF,)),
    Accepted(K_INTERPENETRATION,
             "325 offending pairs among 42077 box and wedge rows (5717 cylinders and balls skipped; tolerance "
             "0.01), 74 past the figures of brief 46 item 26: seoul_roof_deck x seoul_roof_skin 251, "
             "seoul_roof_skin x seoul_roof_skin 67, seoul_roof_ribs x seoul_roof_skin 4, seoul_roof_edges x "
             "seoul_roof_skin 3; e.g. rows 11881 and 38765 (0.1295), rows 11882 and 38720 (0.2000), rows 11882 and "
             "38765 (0.2000), rows 11883 and 38768 (0.0731), rows 25711 and 32287 (0.0926) studs",
             (SUITE_ROOF,)),
)


class Ledger:
    """One suite's run over its checks: which of its entries were reported, and the verdict on each line."""

    def __init__(self, suite: str, entries: Sequence[Accepted] = ENTRIES) -> None:
        self._expected = {e.message: e for e in entries if suite in e.suites}
        self._reported: set[str] = set()

    def check(self, ok: bool, msg: str, fail: Fail) -> None:
        if ok:
            return
        if msg not in self._expected:
            fail(False, msg)
            return
        if msg in self._reported:
            fail(False, REPORTED_AGAIN % msg)
            return
        self._reported.add(msg)
        print("%s %s" % (ACCEPTED_WORD, msg))

    def close(self, fail: Fail) -> None:
        for msg, entry in self._expected.items():
            if msg not in self._reported:
                fail(False, NOT_REPORTED % (entry.key.strip(), msg))
