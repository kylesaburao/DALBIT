#!/usr/bin/env python3
"""The stadium's accepted check failures: the user's rulings in brief 60's Corrections, "Ship now, all warn" and
"Wait for Rust roof" (docs/prompts/60-tower-redesign.md; docs/detail-notes/60-towers/deploy.md's second-pass list).
The roof's entries end when b4's Rust roof replaces the Python roof and its checks; the tie plates' and the Towers rig
line's end with the Rust Stadium (b5). This file goes with the last of them.

Each entry is one check's FAIL message exactly as the check returns it (seoul_plan prints it after "FAIL Roof: "),
split into its key, the message's fixed opening that names the check (built from the check's own constants where
they exist), and the rest, verbatim, with every figure the check prints: counts, worst values, coordinates and row
ids. Where a check prints only the first few offenders or the worst pair, the entry holds what it prints.
The checks keep their thresholds, tolerances and logic, and seoul_plan still prints the suites' lines as FAIL. The
suites below consult the list at their checks loops: a FAIL whose whole message equals one of that suite's entries
prints ACCEPTED and isn't counted. Anything else still fails: an unlisted FAIL, a listed check reporting a worse,
better or different figure (its message no longer equals the entry), and a listed entry the suite didn't report as a
FAIL. So every change to these figures updates this list on purpose. One check consults it where it reports instead,
so seoul_plan sees its verdict: seoul_towers_stadium_checks.lines (SUITE_TOWERS) passes a FAIL equal to one of its
entries as "ACCEPTED <msg>" (verdict) and returns any other line unchanged.

The list holds only what a suite reports. Two accepted lines are left off it: seoul_roof_checks' clearance lines from
the Towers rows (seoul_roof_tower_rules' LBL_TOWER and LBL_TOWER_SEAT, the slot and the seats) show only in
seoul_plan's output, where ctx.tables holds the Towers section; seoul_roof_test's ctx holds Production and Roof alone,
so no suite reports them.

API
    SUITE_ROOF, SUITE_RIBS, SUITE_SKIN, SUITE_FORKS_LAND, SUITE_TOWERS
                                         the suites and the check module that consult the list (their file names,
                                         less ".py")
    Accepted(key, rest, suites)          an entry; .message is key + rest, the whole message
    ENTRIES                              the list
    verdict(suite, ok, msg, entries=ENTRIES) -> (ok, msg)
                                         a FAIL equal to one of the suite's entries as (True, "ACCEPTED <msg>"); any
                                         other line unchanged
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
import seoul_towers_stadium_checks as tsc  # noqa: E402
import seoul_towers_values as tv  # noqa: E402

Fail = Callable[[bool, str], None]   # a suite's check(ok, what): prints FAIL and counts it when ok is False

SUITE_ROOF, SUITE_RIBS, SUITE_SKIN = "seoul_roof_test", "seoul_roof_ribs_test", "seoul_roof_skin_test"
SUITE_FORKS_LAND = "seoul_stadium_wall_forks_land_test"
SUITE_TOWERS = "seoul_towers_stadium_checks"   # the check module itself, at its report (verdict)
ACCEPTED_WORD = "ACCEPTED"
NOT_REPORTED = "roof_accepted: a listed failure wasn't reported as FAIL (fixed or changed: update the list): %s; " \
               "expected: %s"
REPORTED_AGAIN = "roof_accepted: a listed failure was reported again: %s"

NEEDLE, GUST, SKY_GATE = (row[0] for row in tv.TOWERS)   # the towers' keys, in TOWERS' order
OUTSIDE = "roof outside %s: "                       # seoul_roof_checks.tower_lines' line, per tower

# the keys: each check's message opening
K_LATTICE = "no lattice part inside a spine's, edge beam's or tower edge's volume "   # seoul_roof_ribs
K_SKIN_COVER = "roof skin closes the outline: "                                       # seoul_roof_skin_checks
K_SKIN_JOINTS = "roof skin head joints: "
K_SKIN_IN_SKIN = "roof skin: no part in another past "
K_EDGES_SKIN = "roof edges: "                                                         # seoul_roof_edges_checks
K_OUTSIDE_NEEDLE = OUTSIDE % NEEDLE                                                   # seoul_roof_checks
K_OUTSIDE_GUST = OUTSIDE % GUST
K_OUTSIDE_SKY_GATE = OUTSIDE % SKY_GATE
K_INTERPENETRATION = "roof interpenetration: "
PLATE = "%s at %s: the plate whole on one face, COPLANAR_SET off it "               # seoul_stadium_wall_forks_land_test
K_PLATE_NEEDLE_GUST = PLATE % ("NeedleGust", NEEDLE)                                 # each tie's mouth key, its tower
K_PLATE_SKY_GATE_NEEDLE = PLATE % ("SkyGateNeedle", NEEDLE)
K_RIG_CLEAR = "%s: every Towers row clear of the rig's " % tsc.CHECK_NAME           # seoul_towers_stadium_checks


class Accepted(NamedTuple):
    key: str
    rest: str
    suites: tuple[str, ...]

    @property
    def message(self) -> str:
        return self.key + self.rest


RIG_CLEAR_REST = ("11 envelopes (FIXTURE_CLEAR 10, BEAM_GAP 2 for an exposed member; raft hosts and housed members' "
                  "own tower apart) and %d fixtures (FIXTURE_CLEAR); 6 short, by ['house.skyscrapers.slot.484 "
                  "-0.733', 'house.skyscrapers.slot.483 -0.708', 'house.skyscrapers.slot.484 -0.288', "
                  "'house.skyscrapers.slot.483 -0.263', 'house.skyscrapers.slot.484 -0.028', "
                  "'house.skyscrapers.slot.483 -0.003']")
RIG_FIXTURES = (376, 0)   # the fixtures seoul_plan's Production section counts; seoul_towers_test's tables hold none

LATTICE_SUITES = (SUITE_ROOF, SUITE_RIBS)
SKIN_SUITES = (SUITE_ROOF, SUITE_SKIN)

ENTRIES: tuple[Accepted, ...] = (
    Accepted(K_LATTICE,
             "(17 inside: [(9556, 333, 0.12325811366690687), (9556, 334, 0.07309264836089824), (9556, 335, "
             "0.07336278438151567), (9556, 336, 0.046465704233270344), (9557, 336, 0.07373819813551563), (9557, 337, "
             "0.07422369266419082)])",
             LATTICE_SUITES),
    Accepted(K_SKIN_COVER,
             "4 of 251509 samples 1 apart uncovered (more than 0.5 inside the outline, 0.05 from a part): (1526.5, "
             "-416.0), (1530.5, -411.0), (1531.5, -410.0), (1531.5, -409.0)",
             SKIN_SUITES),
    Accepted(K_SKIN_JOINTS,
             "the widest opens 0.608 studs (at most 0.1; 28 wider, at most 0.508 within 58 of a mouth spring: brief "
             "46 item 26; the farthest 37.5)",
             SKIN_SUITES),
    Accepted(K_SKIN_IN_SKIN,
             "0.01 studs (67 pairs, at most 65 within 62.6 of a mouth spring: brief 46 item 26; the deepest 0.200, the"
             " first [(5214, 5256, 0.14666399051884582), (5254, 5256, 0.13344276773784713), (5294, 5338, "
             "0.04690723996964152), (5339, 5383, 0.03205755843481484), (5608, 5652, 0.0939014297475751)]; 0.7, 8.2 and"
             " 28.6 studs from the nearest mouth spring, at least 249.4 from the root)",
             SKIN_SUITES),
    Accepted(K_EDGES_SKIN,
             "3 interpenetrations over 0.01, 3 of them skin plates (at most 2, within 51.5 of a mouth spring: brief 46"
             " item 26) (first [(508, 43721, 0.20000000000004547), (509, 43721, 0.04794434771815759), (511, 43721, "
             "0.07709181290738343)])",
             (SUITE_ROOF,)),
    Accepted(K_OUTSIDE_NEEDLE,
             "least -0.000 studs outside its outline (seoul_roof_spines row 1; at most 0.01 in), off the seats least "
             "-0.000 studs (seoul_roof_spines row 1) (the slot 2)",
             (SUITE_ROOF,)),
    Accepted(K_OUTSIDE_GUST,
             "least 0.001 studs outside its outline (seoul_roof_spines row 1378; at most 0.01 in), off the seats least"
             " 1.957 studs (seoul_roof_skin row 38229) (the slot 2)",
             (SUITE_ROOF,)),
    Accepted(K_OUTSIDE_SKY_GATE,
             "least 0.001 studs outside its outline (seoul_roof_spines row 2755; at most 0.01 in), off the seats least"
             " 1.957 studs (seoul_roof_skin row 45190) (the slot 2)",
             (SUITE_ROOF,)),
    Accepted(K_INTERPENETRATION,
             "324 offending pairs among 46322 box and wedge rows (6417 cylinders and balls skipped; tolerance 0.01), "
             "74 past the figures of brief 46 item 26: seoul_roof_deck x seoul_roof_skin 250, seoul_roof_skin x "
             "seoul_roof_skin 67, seoul_roof_ribs x seoul_roof_skin 4, seoul_roof_edges x seoul_roof_skin 3; e.g. rows"
             " 13701 and 42849 (0.1295), rows 13702 and 42804 (0.2000), rows 13702 and 42849 (0.2000), rows 13703 and "
             "42852 (0.0731), rows 28544 and 36115 (0.0106) studs",
             (SUITE_ROOF,)),
    # NEEDLE's tie end plates (z 75.5 to 81.54) rise 0.48 over its drum-side fin stub's top (81.058), so the plate's
    # top edge stands off the stub's face: a Rust Stadium target for b5 (ST7's forks).
    Accepted(K_PLATE_NEEDLE_GUST, "(gaps 0.0200 to 15.4619, stone 0.0200)", (SUITE_FORKS_LAND,)),
    Accepted(K_PLATE_SKY_GATE_NEEDLE, "(gaps 0.0200 to 15.4621, stone 0.0200)", (SUITE_FORKS_LAND,)),
    # SKY GATE's slot rows 483 and 484 (z 67 to 79.8) lie 1.267 to 1.997 off rig beam 002's open span along its drum
    # face, under BEAM_GAP 2: a clearance shortfall, no intersection; a Rust Stadium target for b5. seoul_plan's run
    # counts the Production section's fixtures; seoul_towers_test's tables hold none, so it prints the same shortfall
    # with no fixtures: one entry per count (RIG_FIXTURES).
    *(Accepted(K_RIG_CLEAR, RIG_CLEAR_REST % n, (SUITE_TOWERS,)) for n in RIG_FIXTURES),
)


def verdict(suite: str, ok: bool, msg: str, entries: Sequence[Accepted] = ENTRIES) -> tuple[bool, str]:
    """One line's verdict where its check reports: a FAIL equal to one of the suite's entries passes as ACCEPTED."""
    if not ok and any(suite in e.suites and e.message == msg for e in entries):
        return True, "%s %s" % (ACCEPTED_WORD, msg)
    return ok, msg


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
