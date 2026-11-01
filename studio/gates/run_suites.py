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

Suites run in parallel, each suite process holding one slot of FULL_RUN_LOCK, the machine-wide pool of thread slots
(machine_lock.py: the CPU cores minus machine_lock.ANALYZE_FREE_CORES, shared with every worktree's runs and gates,
taken with fcntl.flock so a killed run frees its slots), with up to the pool's size running at once; --only runs use
the pool too. Suites that run a shell script or read a generated copy (a GENERATED_SEGMENT path) share those copies, so
they run one after another on one chain, beside the parallel ones. The PASS/FAIL lines print in discovery order
whatever order the suites finish in. When no slot is free the run prints
`waiting for lock <path> (<free> of <size> slots free; held by <holders>)` once, then `lock taken`. Each suite runs with
machine_lock.LOCK_HELD_ENV set, so the code-quality gate run as a suite counts its parent's slot as its first worker and
always progresses. --self-test-lock checks the pool on a temporary lock of SELF_TEST_POOL slots in seconds and prints
`PASS lock queue` or `FAIL lock queue`.
"""
import argparse
import concurrent.futures
import os
import signal
import re
import subprocess
import sys
import tempfile
import threading

from machine_lock import (FULL_RUN_LOCK, LOCK_HELD_ENV, LOCK_HOLDER, LOCK_TAKEN, LOCK_WAITING, Pool, held_env,
                          inherited_slots)

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
STUDIO = "studio"
TESTS_SEGMENT = "tests"
GENERATED_SEGMENT = ".kitcheck"  # the shell suites' generated Kit copies
SUITE_EXTS = (".luau", ".sh", ".py")
HEADER_LINES = 60
SUITE_TIMEOUT_S = 1800
TAIL_LINES = 15
FAIL_LINE = re.compile(r"^\s*FAIL\b")

SELF_TEST_NAME = "lock queue"
SELF_TEST_READY = "holding"
SELF_TEST_LOCK_FILE = "full-suite.lock"
SELF_TEST_POOL = 2  # the temporary pool's slots: two holders hold at once, a third and a fourth taker wait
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


def run_suite(name, cmd, env):
    """Runs one suite's command with env; returns (outcome, the lines to print): pass, fail or known."""
    try:
        r = subprocess.run(["sh", "-c", cmd], capture_output=True, text=True, timeout=SUITE_TIMEOUT_S, env=env)
        lines = (r.stdout + r.stderr).rstrip().splitlines()
        ok = r.returncode == 0 and not any(FAIL_LINE.match(line) for line in lines)
        status = f"exit {r.returncode}"
    except subprocess.TimeoutExpired as e:
        lines = ((e.stdout or b"").decode(errors="replace") + (e.stderr or b"").decode(errors="replace")).splitlines()
        ok, status = False, f"timed out after {SUITE_TIMEOUT_S} s"
    last = next((line.strip() for line in reversed(lines) if line.strip()), "")
    if ok:
        out = [f"PASS {name} ({last})"]
        if name in KNOWN:
            out.append(f"     {name} passes: take it off run_suites.py's KNOWN")
        return "pass", out
    label = "KNOWN" if name in KNOWN else "FAIL"
    out = [f"{label} {name} ({status})" + (f" [known: {KNOWN[name]}]" if name in KNOWN else "")]
    out += ["     " + line for line in lines[-TAIL_LINES:]]
    return ("known" if name in KNOWN else "fail"), out


def shares_generated(cmd):
    """True when cmd runs a shell script or a script that reads a generated copy (GENERATED_SEGMENT): such suites
    write or read the same copies, so they run one after another."""
    for script in SCRIPT.findall(cmd):
        if script.endswith(".sh"):
            return True
        if os.path.exists(script):
            with open(script, encoding="utf-8", errors="replace") as f:
                if GENERATED_SEGMENT in f.read():
                    return True
    return False


def run_suites(suites, slots):
    """Runs suites on slots (a machine_lock.Pool), the chained ones (shares_generated) one after another on one worker
    and the rest in parallel, printing each suite's lines in the given order as soon as it and every suite before it
    are done. Returns the outcomes in order."""
    env = held_env(os.environ)

    def run_one(name, cmd):
        with slots.slot():
            return run_suite(name, cmd, env)

    futures = [concurrent.futures.Future() if shares_generated(cmd) else None for _, cmd in suites]
    chain = [(i, name, cmd) for i, ((name, cmd), f) in enumerate(zip(suites, futures)) if f is not None]

    def run_chain():
        for i, name, cmd in chain:
            try:
                futures[i].set_result(run_one(name, cmd))
            except BaseException as e:  # a crash on one chained suite reaches its line, not the chain's
                futures[i].set_exception(e)

    outcomes = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=slots.size) as pool:
        if chain:
            pool.submit(run_chain)
        for i, (name, cmd) in enumerate(suites):
            if futures[i] is None:
                futures[i] = pool.submit(run_one, name, cmd)
        for future in futures:
            outcome, out = future.result()
            for line in out:
                print(line, flush=True)
            outcomes.append(outcome)
    return outcomes


def lock_taker(path, ready_line):
    """A child process that takes one slot of the temporary pool on path (SELF_TEST_POOL slots), prints ready_line,
    then holds it until stdin closes."""
    code = (f"import sys; sys.path.insert(0, {HERE!r}); import machine_lock; "
            f"slot = machine_lock.Pool({path!r}, {SELF_TEST_POOL!r}).take(); print({ready_line!r}, flush=True); "
            f"sys.stdin.read()")
    env = {k: v for k, v in os.environ.items() if k != LOCK_HELD_ENV}  # the taker queues even under a held slot
    return subprocess.Popen([sys.executable, "-c", code], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True,
                            env=env)


def waiter_problems(name, waiter, path, holders):
    """The waiting line waiter printed, and problems when it isn't the waiting line naming every holder."""
    waiting = waiter.stdout.readline().strip()
    full = LOCK_WAITING.format(path=path, free=0, size=SELF_TEST_POOL, holders="")
    prefix = full[:-1]  # the line up to the holders' details (drops the closing parenthesis)
    problems = [] if waiting.startswith(prefix) else [f"{name} printed {waiting!r}, not {prefix!r}..."]
    for holder in holders:
        if LOCK_HOLDER.format(pid=holder.pid, cwd=os.getcwd(), start="") not in waiting:
            problems.append(f"{name}'s waiting line {waiting!r} doesn't name holder pid {holder.pid}")
    return waiting, problems


def taken_problems(name, waiter):
    """Problems when waiter, once a slot is freed, doesn't print LOCK_TAKEN then SELF_TEST_READY."""
    got = [waiter.stdout.readline().strip(), waiter.stdout.readline().strip()]
    return [] if got == [LOCK_TAKEN, SELF_TEST_READY] else [f"{name} printed {got!r} once a slot was freed"]


def lock_scenario(path, takers):
    """Two holders take both slots; a third taker waits until the first holder releases, and a fourth until the
    second holder is killed. Returns (lines to show, problems)."""
    problems = []
    for name in ("the first holder", "the second holder"):
        holder = lock_taker(path, SELF_TEST_READY)
        takers.append(holder)
        line = holder.stdout.readline().strip()
        if line != SELF_TEST_READY:
            problems.append(f"{name}, with a slot free, printed {line!r} before it held one")
    first, second = takers
    third = lock_taker(path, SELF_TEST_READY)
    takers.append(third)
    waiting3, found = waiter_problems("the third taker", third, path, (first, second))
    problems += found
    first.stdin.close()
    problems += taken_problems("the third taker", third)
    fourth = lock_taker(path, SELF_TEST_READY)
    takers.append(fourth)
    waiting4, found = waiter_problems("the fourth taker", fourth, path, (second, third))
    problems += found
    second.send_signal(signal.SIGKILL)
    problems += taken_problems("the fourth taker", fourth)
    for p in (first, third, fourth):
        if p.stdin is not None and not p.stdin.closed:
            p.stdin.close()
        if p.wait(timeout=SELF_TEST_TIMEOUT_S) != 0:
            problems.append(f"a taker exited {p.returncode}")
    return [waiting3, waiting4], problems


def self_test_lock():
    """On a temporary pool of SELF_TEST_POOL slots: two holders hold at once without waiting; a third taker prints the
    waiting line naming both, then takes a slot once the first releases; a fourth waits, then takes the slot the
    SIGKILLed second holder held. Waits on the children's output and exit, not on timers; a hang trips the timeout."""
    takers = []
    shown = []
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, SELF_TEST_LOCK_FILE)
        watchdog = threading.Timer(SELF_TEST_TIMEOUT_S, lambda: [p.kill() for p in takers])
        watchdog.start()
        try:
            shown, problems = lock_scenario(path, takers)
        except (subprocess.TimeoutExpired, OSError, ValueError) as e:
            problems = [f"a taker hung or failed: {e!r}"]
        finally:
            watchdog.cancel()
            for p in takers:
                if p.poll() is None:
                    p.kill()
                    p.wait()
    for line in shown:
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
    ap.add_argument("--self-test-lock", action="store_true", help="check the machine pool of thread slots and exit")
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
    results = run_suites(suites, Pool(FULL_RUN_LOCK, inherited=inherited_slots(os.environ)))
    known = results.count("known")
    print(f"DONE {results.count('pass')} passed, {results.count('fail')} failed"
          + (f", {known} known failures" if known else ""), flush=True)
    sys.exit(1 if "fail" in results else 0)


if __name__ == "__main__":
    main()
