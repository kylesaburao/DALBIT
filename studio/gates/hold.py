#!/usr/bin/env python3
"""The hold: the machine-wide file that holds suites while a delivery's regeneration runs alone (docs/BUILDER.md "Heavy
runs" item 3, "The hold is a file the tools read" and "Landing during a hold").

The director writes it with `tools/director/places.sh hold <suite>... [--reason <text>] [--regen <tag>]` and removes it
with `places.sh hold --clear`. It is HOLD_FILE (HOLD_FILE_ENV overrides the path, so a test never touches the real one), a
JSON object with these keys:
    KEY_SUITES  the held suites' names, matched as run_suites.py's --only matches: a suite is held when its name holds
                one of them (seoul_plan_check holds context/tests/seoul_plan_check.py); an empty list holds no suite
    KEY_USER    who set it ($USER)
    KEY_WHERE   where it was set (the git worktree, else the directory)
    KEY_REASON  why ("" when none was given)
    KEY_SINCE   when, ISO 8601
    KEY_REGEN   the regeneration's tag, or null: seoul_plan.py's full run starts during the hold only with
                SEOUL_REGEN_ENV set to it
A missing file is no hold. A file that can't be read, isn't JSON or lacks a key is HoldError, never "no hold".

Who reads it:
- run_suites.py refuses a run (hold_refusal) when a selected suite is held, or reaches a held one, and refuses a full run
  unless the hold holds no suite. A suite reaches another when its closure (which_suites.suite_reach, the closure
  which_suites lists by) reads that suite's own script, so it runs that suite's code.
- which_suites.py leaves the held and reaching suites out of its run line, one LEFT_OUT line each, and prints the
  landing verdict (VERDICT_LANDS or VERDICT_WAITS): a branch touching a Kit file, Plan.luau, studio/context/ or
  studio/build/, show data or a numerics input lands after the clear (landing_blockers, with which_suites.py's
  HOLD_BLOCKED_PREFIXES and its other inputs), as does one that needs the full suite while suites are held.
- tools/land.sh prints the hold (this script, run as below) before step 3 and stops there on VERDICT_WAITS.
- seoul_plan.py refuses its full run unless it carries the hold's tag (regen_refusal).

Run from the repo root to print the hold, as HOLD_LINE (or with --summary as SUMMARY), or nothing when there is none:
    python3 studio/gates/hold.py [--summary]
It exits UNREADABLE_EXIT with the HoldError's line when the file can't be read.
"""
from __future__ import annotations

import json
import os
import sys
from collections.abc import Callable, Iterable, Mapping
from dataclasses import dataclass
from typing import NamedTuple

HOLD_FILE = "/private/tmp/moonlight-hold.json"  # beside machine_lock.py's lock files
HOLD_FILE_ENV = "MOONLIGHT_HOLD_FILE"
SEOUL_REGEN_ENV = "SEOUL_REGEN"
KEY_SUITES = "suites"
KEY_USER = "user"
KEY_WHERE = "where"
KEY_REASON = "reason"
KEY_SINCE = "since"
KEY_REGEN = "regen"
TEXT_KEYS = (KEY_USER, KEY_WHERE, KEY_REASON, KEY_SINCE)
SUMMARY_FLAG = "--summary"

HOLD_EXIT = 3          # run_suites.py and seoul_plan.py exit with this when the hold refuses them
UNREADABLE_EXIT = 2    # this script's exit when the hold file can't be read
SUITE_SEPARATOR = ", "
NO_SUITES = "no suites"
NO_REASON = "no reason given"
NO_REGEN = "none"
SETTER = "{user} in {where}"
SUMMARY = "{suites} ({setter}, {reason})"
HOLD_LINE = "hold: {summary}; since {since}; regeneration tag {regen}"
UNREADABLE = "REFUSED by the hold: the hold file {path} can't be read: {why}"
REFUSED = "REFUSED by the hold: {reaches}; hold: {summary}"
REACH_HELD = "{held} is held"
REACH_VIA = "{via} reaches held {held}"
FULL_REFUSED = "REFUSED by the hold: a full run runs every held suite; hold: {summary}"
REGEN_REFUSED = ("REFUSED by the hold: seoul_plan.py's full run is the hold's regeneration only ({env}=<its tag>, {why}); "
                 "hold: {summary}")
REGEN_NO_TAG = "and the hold names none"
REGEN_WRONG_TAG = "which this run doesn't carry"
LEFT_OUT = "hold: left out {pick}: {why}"
VERDICT_LANDS = "hold verdict: lands beside the hold on the listed suites but the held ones, plus the gate"
VERDICT_WAITS = "hold verdict: lands after the clear: {why}"
WAITS_FULL = "it needs the full suite, which the hold refuses"
WAITS_TOUCHES = "it touches {paths}"
MORE = " and {count} more"


class HoldError(Exception):
    """The hold file exists but can't be read as a hold; its message is UNREADABLE's line."""


@dataclass(frozen=True)
class Hold:
    suites: tuple[str, ...]
    user: str
    where: str
    reason: str
    since: str
    regen: str | None

    def holds(self, name: str) -> bool:
        """Whether the suite called name is held: its name holds a held name, as --only matches."""
        return any(held in name for held in self.suites)

    def summary(self) -> str:
        suites = SUITE_SEPARATOR.join(self.suites) if self.suites else NO_SUITES
        setter = SETTER.format(user=self.user, where=self.where)
        return SUMMARY.format(suites=suites, setter=setter, reason=self.reason or NO_REASON)

    def line(self) -> str:
        regen = self.regen if self.regen is not None else NO_REGEN
        return HOLD_LINE.format(summary=self.summary(), since=self.since, regen=regen)


class Reach(NamedTuple):
    held: str  # the held suite
    via: str   # the selected suite that is it or reaches it


def hold_path(environ: Mapping[str, str] | None = None) -> str:
    env = os.environ if environ is None else environ
    return env.get(HOLD_FILE_ENV, HOLD_FILE)


def parse_hold(data: object) -> Hold:
    """A Hold from the file's decoded JSON; ValueError naming what is wrong."""
    if not isinstance(data, dict):
        raise ValueError("not a JSON object")
    suites = data.get(KEY_SUITES)
    if not isinstance(suites, list) or not all(isinstance(s, str) and s != "" for s in suites):
        raise ValueError(f"{KEY_SUITES!r} is not a list of suite names")
    for key in TEXT_KEYS:
        if not isinstance(data.get(key), str):
            raise ValueError(f"{key!r} is missing or not text")
    if KEY_REGEN not in data:
        raise ValueError(f"{KEY_REGEN!r} is missing")
    regen = data[KEY_REGEN]
    if regen is not None and (not isinstance(regen, str) or regen == ""):
        raise ValueError(f"{KEY_REGEN!r} is neither null nor a tag")
    return Hold(tuple(suites), data[KEY_USER], data[KEY_WHERE], data[KEY_REASON], data[KEY_SINCE], regen)


def read_hold(path: str | None = None) -> Hold | None:
    """The hold at path (hold_path() by default): None when the file is missing; HoldError when it can't be read."""
    where = hold_path() if path is None else path
    try:
        with open(where, encoding="utf-8") as f:
            text = f.read()
    except FileNotFoundError:
        return None
    except OSError as e:
        raise HoldError(UNREADABLE.format(path=where, why=e)) from e
    try:
        return parse_hold(json.loads(text))
    except ValueError as e:  # json.JSONDecodeError is a ValueError
        raise HoldError(UNREADABLE.format(path=where, why=e)) from e


def held_in(hold: Hold, suites: Iterable[str], closure: Mapping[str, Iterable[str]]) -> list[Reach]:
    """Each held suite among suites, or reached from one of them through closure (a suite's name -> the names of the
    suites it reaches), with the suite that brings it in."""
    reaches = []
    for name in suites:
        if hold.holds(name):
            reaches.append(Reach(name, name))
        reaches.extend(Reach(other, name) for other in sorted(closure.get(name, ())) if hold.holds(other))
    return reaches


def reach_text(reach: Reach) -> str:
    if reach.held == reach.via:
        return REACH_HELD.format(held=reach.held)
    return REACH_VIA.format(via=reach.via, held=reach.held)


def selected_by(picks: Iterable[str], names: Iterable[str]) -> set[str]:
    """The suites (of names) an --only run of picks runs: every name holding a pick."""
    return {name for name in names for pick in picks if pick in name}


def left_out(hold: Hold, picks: Iterable[str], names: list[str], reach: Mapping[str, Iterable[str]]) -> dict[str, str]:
    """Each pick whose --only would run a held suite, or one reaching a held suite through reach -> its LEFT_OUT line."""
    out = {}
    for pick in picks:
        reaches = held_in(hold, sorted(selected_by([pick], names)), reach)
        if reaches and pick not in out:
            out[pick] = LEFT_OUT.format(pick=pick, why=SUITE_SEPARATOR.join(map(reach_text, reaches)))
    return out


def hold_refusal(hold: Hold, only: bool, selected: list[str],
                 closure: Callable[[list[str]], Mapping[str, Iterable[str]]]) -> str | None:
    """The one refusal line run_suites.py prints for a run of selected (only: an --only run), or None to run. A hold that holds no
    suite refuses nothing; else a full run is refused, and an --only run when held_in finds a held suite. closure is called
    only then."""
    if not hold.suites:
        return None
    if not only:
        return FULL_REFUSED.format(summary=hold.summary())
    reaches = held_in(hold, selected, closure(selected))
    if not reaches:
        return None
    return REFUSED.format(reaches=SUITE_SEPARATOR.join(map(reach_text, reaches)), summary=hold.summary())


def regen_refusal(hold: Hold | None, environ: Mapping[str, str]) -> str | None:
    """The one refusal line seoul_plan.py prints for a full run, or None to run: no hold, or SEOUL_REGEN_ENV in environ is the
    hold's tag. A hold that names no tag refuses every full run."""
    if hold is None:
        return None
    if hold.regen is None:
        why = REGEN_NO_TAG
    elif environ.get(SEOUL_REGEN_ENV) == hold.regen:
        return None
    else:
        why = REGEN_WRONG_TAG
    return REGEN_REFUSED.format(env=SEOUL_REGEN_ENV, why=why, summary=hold.summary())


def landing_blockers(changed: Iterable[str], files: Iterable[str], prefixes: Iterable[str]) -> list[str]:
    """The changed paths that keep a branch from landing during a hold: any of files (the Kit files, Plan.luau, the
    numerics inputs), or under one of prefixes (studio/context/, studio/build/, the show data), sorted."""
    blocked_files = set(files)
    blocked_prefixes = tuple(prefixes)
    return sorted(p for p in set(changed) if p in blocked_files or p.startswith(blocked_prefixes))


def verdict(hold: Hold, needs_full: bool, blockers: list[str]) -> str:
    """The landing verdict: VERDICT_WAITS when blockers holds a path, or when the answer is the full suite and the hold
    holds a suite; else VERDICT_LANDS."""
    if blockers:
        more = MORE.format(count=len(blockers) - 1) if len(blockers) > 1 else ""
        return VERDICT_WAITS.format(why=WAITS_TOUCHES.format(paths=blockers[0] + more))
    if needs_full and hold.suites:
        return VERDICT_WAITS.format(why=WAITS_FULL)
    return VERDICT_LANDS


def main(argv: list[str]) -> int:
    try:
        hold = read_hold()
    except HoldError as e:
        print(e)
        return UNREADABLE_EXIT
    if hold is not None:
        print(hold.summary() if SUMMARY_FLAG in argv else hold.line())
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
