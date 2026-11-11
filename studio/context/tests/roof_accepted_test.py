#!/usr/bin/env python3
"""Offline test of studio/context/tests/roof_accepted.py (the stadium roof's accepted check failures): every entry's
key is the opening of its whole message and names one check, every entry belongs to at least one known suite, and a
suite's Ledger accepts only a whole-message match among its own entries: a changed figure, an unlisted FAIL, another
suite's entry, a listed entry reported twice and a listed entry not reported all fail, and passing lines are left
alone.
Run from the repo root: python3 studio/context/tests/roof_accepted_test.py
Prints one FAIL line per failed check and exits 1, or prints ALL PASS last.
"""
from __future__ import annotations

import contextlib
import io
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import roof_accepted as ra  # noqa: E402

SUITES = (ra.SUITE_ROOF, ra.SUITE_RIBS, ra.SUITE_SKIN)
TOY_SUITE, OTHER_SUITE = "toy_suite", "other_suite"
TOY_KEY, TOY_REST, CHANGED_REST = "toy check: ", "3 pairs, the worst 0.25", "3 pairs, the worst 0.24"
OTHER_KEY, OTHER_REST = "other check: ", "1 inside"
UNLISTED = "some other check: 2 inside"

failures = []


def check(ok, what):
    if not ok:
        failures.append(what)
        print("FAIL " + what)


class Recorder:
    """A suite's check stand-in: keeps every line a Ledger fails."""

    def __init__(self):
        self.failed = []

    def __call__(self, ok, what):
        if not ok:
            self.failed.append(what)


def run(suite, lines):
    """The Ledger's verdicts on (ok, msg) lines in a toy suite: (what it failed, what it printed)."""
    toy = (ra.Accepted(TOY_KEY, TOY_REST, (TOY_SUITE,)), ra.Accepted(OTHER_KEY, OTHER_REST, (OTHER_SUITE,)))
    ledger, rec, out = ra.Ledger(suite, toy), Recorder(), io.StringIO()
    with contextlib.redirect_stdout(out):
        for ok, msg in lines:
            ledger.check(ok, msg, rec)
        ledger.close(rec)
    return rec.failed, out.getvalue().splitlines()


def test_entries():
    keys = [e.key for e in ra.ENTRIES]
    check(len(set(keys)) == len(keys), "every entry has its own key (%s)" % keys)
    check(all(e.message.startswith(e.key) and len(e.rest) > 0 for e in ra.ENTRIES),
          "every entry's message is its key and a rest")
    check(all(len(e.suites) > 0 and set(e.suites) <= set(SUITES) for e in ra.ENTRIES),
          "every entry names at least one suite, known suites only")
    for suite in SUITES:
        check(any(suite in e.suites for e in ra.ENTRIES), "%s consults at least one entry" % suite)


def test_ledger():
    toy = TOY_KEY + TOY_REST
    failed, printed = run(TOY_SUITE, [(True, "a passing line"), (False, toy)])
    check(failed == [] and printed == ["%s %s" % (ra.ACCEPTED_WORD, toy)],
          "an exact match is accepted and a passing line left alone (%s, %s)" % (failed, printed))
    failed, _ = run(TOY_SUITE, [(False, TOY_KEY + CHANGED_REST)])
    check(len(failed) == 2 and failed[0] == TOY_KEY + CHANGED_REST and toy in failed[1],
          "a changed figure fails, and so does its entry, not reported (%s)" % failed)
    failed, _ = run(TOY_SUITE, [(False, toy), (False, UNLISTED)])
    check(failed == [UNLISTED], "an unlisted FAIL still fails (%s)" % failed)
    failed, _ = run(TOY_SUITE, [(True, toy)])
    check(len(failed) == 1 and toy in failed[0], "a listed check now passing fails the suite (%s)" % failed)
    failed, _ = run(TOY_SUITE, [(False, toy), (False, toy)])
    check(len(failed) == 1 and toy in failed[0], "a listed failure reported twice fails the second time (%s)" % failed)
    failed, _ = run(TOY_SUITE, [(False, toy), (False, OTHER_KEY + OTHER_REST)])
    check(failed == [OTHER_KEY + OTHER_REST], "another suite's entry isn't accepted here (%s)" % failed)
    failed, _ = run(OTHER_SUITE, [(False, OTHER_KEY + OTHER_REST)])
    check(failed == [], "a suite expects only its own entries (%s)" % failed)


def main():
    test_entries()
    test_ledger()
    if failures:
        sys.exit(1)
    print("ALL PASS")


if __name__ == "__main__":
    main()
