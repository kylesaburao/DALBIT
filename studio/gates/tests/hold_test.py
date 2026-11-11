#!/usr/bin/env python3
"""Offline checks of studio/gates/hold.py: reading the hold (present, missing, corrupt, the path's env override),
run_suites.py's refusal, seoul_plan.py's regeneration guard (the function alone; seoul_plan.py is parsed, never run),
the landing verdict, and tools/director/places.sh hold writing a file hold.py reads. Every file is in a temp folder; the
real hold file is never touched. Each check names the failure it catches. Prints PASS or FAIL per check, then DONE, and
exits nonzero on a failure. Run from the repo root:
    python3 studio/gates/tests/hold_test.py
"""
import ast
import json
import os
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import hold  # noqa: E402

REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
PLACES = os.path.join(REPO, "tools", "director", "places.sh")
SEOUL_PLAN = os.path.join(REPO, "studio", "context", "seoul_plan.py")
PLACES_SUITE = "run_suites_late_command_test"  # a suite git tracks, which places.sh hold checks names against
SEOUL_GUARD = "hold_refusal"  # seoul_plan.py's guard, called first in its main()
HELD = "a/tests/held.py"
REACHER = "b/tests/reaches.py"
FREE = "c/tests/free.py"
TAG = "regen-1"
GOOD = {hold.KEY_SUITES: [HELD], hold.KEY_USER: "someone", hold.KEY_WHERE: "/some/worktree", hold.KEY_REASON: "why",
        hold.KEY_SINCE: "2026-11-11T00:00:00Z", hold.KEY_REGEN: TAG}
CLOSURE = {REACHER: {HELD}, FREE: set()}

results = []


def check(label, ok, detail=""):
    results.append(ok)
    print("%s %s%s" % ("PASS" if ok else "FAIL", label, "" if ok else ": " + str(detail)))


def write(path, text):
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)
    return path


def read_error(path):
    try:
        hold.read_hold(path)
    except hold.HoldError as e:
        return str(e)
    return None


def check_reading(tmp):
    good = hold.read_hold(write(os.path.join(tmp, "good.json"), json.dumps(GOOD)))
    check("a hold file reads back as its fields, or the tools see a different hold than was set",
          good == hold.Hold((HELD,), "someone", "/some/worktree", "why", "2026-11-11T00:00:00Z", TAG), good)
    check("a missing hold file is no hold", hold.read_hold(os.path.join(tmp, "missing.json")) is None)
    corrupt = {
        "not JSON": "{\"suites\": [",
        "not an object": "[]",
        "a missing key": json.dumps({k: v for k, v in GOOD.items() if k != hold.KEY_SINCE}),
        "suites not a list": json.dumps(dict(GOOD, **{hold.KEY_SUITES: HELD})),
        "an empty regeneration tag": json.dumps(dict(GOOD, **{hold.KEY_REGEN: ""})),
    }
    for what, text in corrupt.items():
        error = read_error(write(os.path.join(tmp, "corrupt.json"), text))
        check("a hold file with %s is an error, never no hold" % what,
              error is not None and error.startswith(hold.UNREADABLE.split("{")[0]), error)
    override = os.path.join(tmp, "override.json")
    check("HOLD_FILE_ENV overrides the path, or a test could touch the real hold",
          hold.hold_path({hold.HOLD_FILE_ENV: override}) == override and hold.hold_path({}) == hold.HOLD_FILE)
    write(override, json.dumps(GOOD))
    saved = os.environ.get(hold.HOLD_FILE_ENV)
    os.environ[hold.HOLD_FILE_ENV] = override
    try:
        check("read_hold() with no path reads the overridden path", hold.read_hold() == good)
    finally:
        if saved is None:
            del os.environ[hold.HOLD_FILE_ENV]
        else:
            os.environ[hold.HOLD_FILE_ENV] = saved


def closure_never(_names):
    raise AssertionError("the closure was built for a run that needs none")


def check_refusal():
    held = hold.parse_hold(GOOD)
    line = hold.hold_refusal(held, True, [HELD], lambda names: CLOSURE)
    check("an --only run of a held suite is refused in one line naming it and the hold's setter and reason",
          line is not None and "\n" not in line and HELD in line and "someone in /some/worktree" in line
          and "why" in line, line)
    line = hold.hold_refusal(held, True, [REACHER], lambda names: CLOSURE)
    check("a run of a suite reaching a held one is refused, naming what reached it, or a held suite starts through a "
          "closure",
          line is not None and hold.REACH_VIA.format(via=REACHER, held=HELD) in line, line)
    check("a run that reaches no held suite runs",
          hold.hold_refusal(held, True, [FREE], lambda names: CLOSURE) is None)
    line = hold.hold_refusal(held, False, [HELD, REACHER, FREE], closure_never)
    check("a full run is refused while a suite is held", line == hold.FULL_REFUSED.format(summary=held.summary()), line)
    empty = hold.parse_hold(dict(GOOD, **{hold.KEY_SUITES: []}))
    check("a hold of no suites refuses no run, full or not",
          hold.hold_refusal(empty, False, [HELD], closure_never) is None
          and hold.hold_refusal(empty, True, [HELD], closure_never) is None)
    partial = hold.parse_hold(dict(GOOD, **{hold.KEY_SUITES: ["held"]}))
    check("a held name holds every suite whose name holds it, as --only matches",
          partial.holds(HELD) and not partial.holds(FREE))
    left = hold.left_out(held, ["reaches", FREE], [HELD, REACHER, FREE], CLOSURE)
    check("which_suites leaves out a pick whose --only runs a suite reaching a held one, and keeps the rest",
          list(left) == ["reaches"] and REACHER in left["reaches"], left)


def check_regen_guard():
    tagged = hold.parse_hold(GOOD)
    untagged = hold.parse_hold(dict(GOOD, **{hold.KEY_REGEN: None}))
    env = hold.SEOUL_REGEN_ENV
    check("seoul_plan.py runs with no hold, whatever its environment", hold.regen_refusal(None, {}) is None)
    check("seoul_plan.py runs during a hold with the hold's tag", hold.regen_refusal(tagged, {env: TAG}) is None)
    line = hold.regen_refusal(tagged, {env: "other"})
    check("seoul_plan.py is refused in one line with another tag",
          line is not None and "\n" not in line and env in line and "someone" in line, line)
    check("seoul_plan.py is refused with no tag", hold.regen_refusal(tagged, {}) is not None)
    check("a hold naming no tag refuses every full run, an empty or absent tag included",
          hold.regen_refusal(untagged, {}) is not None and hold.regen_refusal(untagged, {env: ""}) is not None)
    with open(SEOUL_PLAN, encoding="utf-8") as f:
        tree = ast.parse(f.read())
    main = next(n for n in tree.body if isinstance(n, ast.FunctionDef) and n.name == "main")
    first = main.body[0]
    calls = [n.func.id for n in ast.walk(first) if isinstance(n, ast.Call) and isinstance(n.func, ast.Name)]
    check("seoul_plan.py's main() asks the guard first, or a full run starts during a hold", calls == [SEOUL_GUARD],
          calls)


def check_verdict():
    held = hold.parse_hold(GOOD)
    empty = hold.parse_hold(dict(GOOD, **{hold.KEY_SUITES: []}))
    blockers = hold.landing_blockers(["blocked/X.luau", "free/Y.luau", "show/data.luau", "data/in.csv"],
                                     ["data/in.csv"], ["blocked/", "show/"])
    check("the landing rule blocks a named file and a path under a named folder, and nothing else",
          blockers == ["blocked/X.luau", "data/in.csv", "show/data.luau"], blockers)
    check("a blocked path makes the branch land after the clear",
          hold.verdict(held, False, blockers).startswith(hold.VERDICT_WAITS.split("{")[0]))
    check("a full-suite answer lands after the clear while a suite is held, and beside an empty hold",
          hold.verdict(held, True, []).startswith(hold.VERDICT_WAITS.split("{")[0])
          and hold.verdict(empty, True, []) == hold.VERDICT_LANDS)
    check("a branch with no blocked path lands beside the hold", hold.verdict(held, False, []) == hold.VERDICT_LANDS)


def places(path, *args):
    env = dict(os.environ, **{hold.HOLD_FILE_ENV: path})
    return subprocess.run(["zsh", PLACES, "hold", *args], capture_output=True, text=True, env=env, cwd=REPO)


def file_text(path):
    if not os.path.exists(path):
        return None
    with open(path, encoding="utf-8") as f:
        return f.read()


def check_places(tmp):
    path = os.path.join(tmp, "places.json")
    suite = PLACES_SUITE
    set_run = places(path, suite, "--reason", "a reason, with words", "--regen", TAG)
    got = hold.read_hold(path) if os.path.exists(path) else None
    check("places.sh hold writes a hold hold.py reads, with its suites, reason and tag",
          set_run.returncode == 0 and got is not None and got.suites == (suite,)
          and got.reason == "a reason, with words" and got.regen == TAG, (set_run.stdout, set_run.stderr, got))
    shown = places(path)
    check("places.sh hold with no arguments prints the hold's line",
          got is not None and shown.stdout.strip() == got.line(), shown.stdout)
    before = file_text(path)
    unknown = places(path, "no-suite-is-called-this")
    check("places.sh hold refuses a name that matches no suite and leaves the hold as it was",
          unknown.returncode != 0 and before is not None and file_text(path) == before, unknown.stdout)
    cleared = places(path, "--clear")
    check("places.sh hold --clear removes the hold", cleared.returncode == 0 and not os.path.exists(path),
          cleared.stdout)


def main():
    with tempfile.TemporaryDirectory() as tmp:
        check_reading(tmp)
        check_refusal()
        check_regen_guard()
        check_verdict()
        check_places(tmp)
    print("DONE %d checks, %d failed" % (len(results), results.count(False)))
    return 0 if all(results) else 1


if __name__ == "__main__":
    sys.exit(main())
