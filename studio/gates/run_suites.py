#!/usr/bin/env python3
"""Runs every offline suite in the checkout, one after another from the repo root, by the command its own header gives.

A suite is a test file git tracks under a `tests` directory in studio/ (.luau, .sh or .py) whose header (the first
HEADER_LINES lines) names its command: a `-- ` or `# ` comment line starting `luau studio/`, `sh studio/` or
`python3 studio/` (with its backslash continuations), the same command on an indented line of a Python docstring, or
"Run from the repo root: <command>" on one line. A trailing `[optional args]` placeholder is dropped. Commands are
de-duplicated, and a plain `luau <test>` is left out when a discovered shell script runs that test itself (the script
prepares what the test needs). A test with no command in its header is run by another suite's script, or is a Studio
script. So a new suite joins by writing its command in its header.

It prints one line per suite, `PASS <name> (<its last output line>)` or `FAIL <name>` with the tail of its output, then
`DONE <n> passed, <m> failed` (and the known failures, KNOWN below, counted apart), and exits nonzero on a failure.
A suite's name is the path under studio/ of the script its command runs last (for
`python3 studio/gates/luau_bundle.py <test> ...`, the test it runs). Run from the repo root, in the
background with a log (docs/BUILDER.md):
    python3 studio/gates/run_suites.py [--only NAME ...] [--skip NAME ...] [--list] [--self-test-lock]
--only and --skip match a name or part of it (run.luau matches every run.luau).

A full run (no --only, no --list) first claims GATE_SLOTS slots of FULL_RUN_LOCK, the machine-wide lock: a budget of
slots (two per CPU core) taken with fcntl.flock, so runs from several worktrees share the machine instead of all running
at once. Runs whose claims fit run together; when a run's claim doesn't fit, it prints
`waiting for lock <path> (<need> slots needed, <free> of <budget> free; held by <holders>)` and blocks, then prints
`lock taken` and runs. The OS releases the slots when the process exits, so a killed run never leaves them held.
--only runs never touch it. The lock and take_lock live in machine_lock.py, which the code-quality gate's analyze step
also claims; the run's suites inherit its hold (machine_lock.LOCK_HELD_ENV), so the gate run as a suite here doesn't
claim again or wait on its own parent. --self-test-lock checks the budget on a temporary lock with a small budget in
seconds and prints `PASS lock queue` or `FAIL lock queue`.
"""
import argparse
import os
import re
import subprocess
import sys
import tempfile

from machine_lock import (FULL_RUN_LOCK, GATE_SLOTS, LOCK_HELD_ENV, LOCK_HOLDER, LOCK_TAKEN, LOCK_WAITING, release_lock,
                          take_lock)

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
STUDIO = "studio"
TESTS_SEGMENT = "tests"
GENERATED_SEGMENT = ".kitcheck"  # kit.sh's generated Kit copies
SUITE_EXTS = (".luau", ".sh", ".py")
HEADER_LINES = 60
SUITE_TIMEOUT_S = 1800
TAIL_LINES = 15
FAIL_LINE = re.compile(r"^\s*FAIL\b")

SELF_TEST_NAME = "lock queue"
SELF_TEST_READY = "holding"
SELF_TEST_LOCK_FILE = "full-suite.lock"
SELF_TEST_BUDGET = 3  # the temporary lock's slots: claims of 1 and 2 fit together, a third claim of 2 waits
SELF_TEST_SMALL = 1
SELF_TEST_LARGE = 2
SELF_TEST_TIMEOUT_S = 30  # fails a hung self-test; never waited on when it passes

TOOLS = r"(?:luau|sh|python3)"
COMMENT_COMMAND = re.compile(r"^(?:--|#)\s+(" + TOOLS + r" studio/.*)$")
DOCSTRING_COMMAND = re.compile(r"^\s+(" + TOOLS + r" studio/.*)$")
INLINE_COMMAND = re.compile(r"Run from the repo root:\s+(" + TOOLS + r" studio/\S+)\s*$")
CONTINUATION_PREFIX = re.compile(r"^(?:--|#)?\s*")
OPTIONAL_ARGS = re.compile(r"\s*\[[^\]]*\]\s*$")
SCRIPT = re.compile(r"\bstudio/\S+\.(?:luau|sh|py)\b")
PLAIN_LUAU = re.compile(r"^luau (studio/\S+\.luau)$")
BUNDLE_RUNNER = "studio/gates/luau_bundle.py"  # runs the test named after it, so the test names the suite

# Suites that fail on main for a reason outside this runner, by name, with the reason: they print KNOWN instead of
# FAIL and don't fail the run. A suite comes off the list the moment its fix lands.
KNOWN = {
}


def header_command(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        lines = f.read().splitlines()[:HEADER_LINES]
    for i, line in enumerate(lines):
        m = COMMENT_COMMAND.match(line) or (path.endswith(".py") and DOCSTRING_COMMAND.match(line)) \
            or INLINE_COMMAND.search(line)
        if not m:
            continue
        parts = [m.group(1).rstrip()]
        j = i
        while parts[-1].endswith("\\") and j + 1 < len(lines):
            j += 1
            parts[-1] = parts[-1][:-1]
            parts.append(CONTINUATION_PREFIX.sub("", lines[j]).rstrip())
        return " ".join(" ".join(parts).split())
    return None


def suite_name(cmd):
    scripts = [s for s in SCRIPT.findall(cmd.split("&&")[-1]) or SCRIPT.findall(cmd) if s != BUNDLE_RUNNER]
    return scripts[0][len(STUDIO) + 1:] if scripts else cmd


def discover():
    """[(name, command)] in path order."""
    out = subprocess.run(["git", "ls-files", "--", STUDIO], capture_output=True, text=True, check=True).stdout
    files = [p for p in out.splitlines()
             if p.endswith(SUITE_EXTS) and TESTS_SEGMENT in p.split("/")[:-1] and GENERATED_SEGMENT not in p.split("/")]
    commands = []
    for path in sorted(files):
        cmd = header_command(path)
        if cmd is not None:
            cmd = OPTIONAL_ARGS.sub("", cmd)
            if cmd not in commands:
                commands.append(cmd)
    scripts_run = set(s for cmd in commands for s in SCRIPT.findall(cmd) if s.endswith(".sh"))
    wrapped = set()
    for sh in scripts_run:
        if os.path.exists(sh):
            with open(sh, encoding="utf-8", errors="replace") as f:
                wrapped.update(re.findall(r"\bluau (studio/\S+\.luau)", f.read()))
    suites = []
    for cmd in commands:
        plain = PLAIN_LUAU.match(cmd)
        if plain and plain.group(1) in wrapped:
            continue
        suites.append((suite_name(cmd), cmd))
    return suites


def run_suite(name, cmd):
    try:
        r = subprocess.run(["sh", "-c", cmd], capture_output=True, text=True, timeout=SUITE_TIMEOUT_S)
        lines = (r.stdout + r.stderr).rstrip().splitlines()
        ok = r.returncode == 0 and not any(FAIL_LINE.match(line) for line in lines)
        status = f"exit {r.returncode}"
    except subprocess.TimeoutExpired as e:
        lines = ((e.stdout or b"").decode(errors="replace") + (e.stderr or b"").decode(errors="replace")).splitlines()
        ok, status = False, f"timed out after {SUITE_TIMEOUT_S} s"
    last = next((line.strip() for line in reversed(lines) if line.strip()), "")
    if ok:
        print(f"PASS {name} ({last})", flush=True)
        if name in KNOWN:
            print(f"     {name} passes: take it off run_suites.py's KNOWN", flush=True)
        return "pass"
    label = "KNOWN" if name in KNOWN else "FAIL"
    print(f"{label} {name} ({status})" + (f" [known: {KNOWN[name]}]" if name in KNOWN else ""), flush=True)
    for line in lines[-TAIL_LINES:]:
        print("     " + line, flush=True)
    return "known" if name in KNOWN else "fail"


def lock_taker(path, ready_line, slots):
    """A child process that claims slots slots of the lock on path (SELF_TEST_BUDGET slots) with take_lock, prints
    ready_line, then holds them until stdin closes."""
    code = (f"import sys; sys.path.insert(0, {HERE!r}); import run_suites; "
            f"fd = run_suites.take_lock({path!r}, {slots!r}, {SELF_TEST_BUDGET!r}); print({ready_line!r}, flush=True); "
            f"sys.stdin.read()")
    env = {k: v for k, v in os.environ.items() if k != LOCK_HELD_ENV}  # the taker queues even under a held lock
    return subprocess.Popen([sys.executable, "-c", code], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True,
                            env=env)


def holder_problems(name, taker):
    """Problems when taker, whose claim is free, printed anything before SELF_TEST_READY."""
    first = taker.stdout.readline().strip()
    if first != SELF_TEST_READY:
        return [f"{name}, whose claim is free, printed {first!r} before it held its slots"]
    return []


def waiter_problems(waiter, path, holders):
    """Problems with the waiting line of waiter, a claim of SELF_TEST_LARGE that doesn't fit while holders hold."""
    waiting = waiter.stdout.readline().strip()
    full = LOCK_WAITING.format(path=path, need=SELF_TEST_LARGE, free=0, budget=SELF_TEST_BUDGET, holders="")
    prefix = full[:-1]  # the line up to the holders' details (drops the closing parenthesis)
    problems = [] if waiting.startswith(prefix) else [f"the third taker printed {waiting!r}, not {prefix!r}..."]
    for holder in holders:
        if LOCK_HOLDER.format(pid=holder.pid, cwd=os.getcwd(), start="") not in waiting:
            problems.append(f"the waiting line {waiting!r} doesn't name holder pid {holder.pid}")
    return waiting, problems


def self_test_lock():
    """On a temporary lock of SELF_TEST_BUDGET slots: claims of SELF_TEST_SMALL and SELF_TEST_LARGE hold at once
    without waiting; a third claim of SELF_TEST_LARGE prints the waiting line naming both holders, then takes the lock
    once the larger holder exits. Waits on the children's output and exit, not on timers."""
    takers = []
    waiting, rest = "", ""
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, SELF_TEST_LOCK_FILE)
        try:
            small = lock_taker(path, SELF_TEST_READY, SELF_TEST_SMALL)
            takers.append(small)
            problems = holder_problems("the first taker", small)
            large = lock_taker(path, SELF_TEST_READY, SELF_TEST_LARGE)
            takers.append(large)
            problems += holder_problems("the second taker", large)
            waiter = lock_taker(path, SELF_TEST_READY, SELF_TEST_LARGE)
            takers.append(waiter)
            waiting, found = waiter_problems(waiter, path, (small, large))
            problems += found
            large.stdin.close()
            large.wait(timeout=SELF_TEST_TIMEOUT_S)
            rest, _ = waiter.communicate(timeout=SELF_TEST_TIMEOUT_S)
            if rest.splitlines() != [LOCK_TAKEN, SELF_TEST_READY]:
                problems.append(f"after the second holder exited the third taker printed {rest.splitlines()!r}")
            if waiter.returncode != 0:
                problems.append(f"the third taker exited {waiter.returncode}")
        except subprocess.TimeoutExpired as e:
            problems = [f"a taker hung: {e}"]
        finally:
            for p in takers:
                if p.poll() is None:
                    p.kill()
                    p.wait()
    for line in [waiting] + rest.splitlines():
        print("     " + line, flush=True)
    if problems:
        print(f"FAIL {SELF_TEST_NAME}", flush=True)
        for problem in problems:
            print("     " + problem, flush=True)
        sys.exit(1)
    print(f"PASS {SELF_TEST_NAME}", flush=True)


def main():
    ap = argparse.ArgumentParser(description="Run every offline suite (see the module docstring).")
    ap.add_argument("--only", action="append", default=[], metavar="NAME", help="run only suites matching NAME")
    ap.add_argument("--skip", action="append", default=[], metavar="NAME", help="skip suites matching NAME")
    ap.add_argument("--list", action="store_true", help="print the suites' names and commands")
    ap.add_argument("--self-test-lock", action="store_true", help="check the machine lock's slot budget and exit")
    args = ap.parse_args()
    if args.self_test_lock:
        self_test_lock()
        return
    os.chdir(REPO)
    suites = [(n, c) for n, c in discover()
              if (not args.only or any(o in n for o in args.only)) and not any(s in n for s in args.skip)]
    if args.list:
        for name, cmd in suites:
            print(f"{name}: {cmd}")
        return
    lock_fd = None if args.only else take_lock(FULL_RUN_LOCK, GATE_SLOTS)  # held while the suites run
    results = [run_suite(name, cmd) for name, cmd in suites]
    release_lock(lock_fd)
    known = results.count("known")
    print(f"DONE {results.count('pass')} passed, {results.count('fail')} failed"
          + (f", {known} known failures" if known else ""), flush=True)
    sys.exit(1 if "fail" in results else 0)


if __name__ == "__main__":
    main()
