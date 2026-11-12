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
(machine_lock.py: machine_lock.SLOTS_PER_CORE times the CPU cores minus machine_lock.ANALYZE_FREE_CORES, shared with every worktree's runs and gates,
taken with fcntl.flock so a killed run frees its slots), with up to the pool's size running at once; --only runs use
the pool too. Every suite builds its own inputs (its own Kit and Plan, any temp files in its own temp dir), so none
depends on another having run. The PASS/FAIL lines print in discovery order whatever order the suites finish in. When no slot is free the run prints
`waiting for lock <path> (<free> of <size> slots free; held by <holders>)` once, then `lock taken`. Each suite runs with
machine_lock.LOCK_HELD_ENV set, so the code-quality gate run as a suite counts its parent's slot as its first worker and
always progresses. A full run (no --only; --skip still counts as full) first takes the machine's one full-suite lock
(machine_lock.FULL_SUITE_LOCK), so at most one full suite runs on the machine at a time (docs/BUILDER.md "Heavy runs"
item 2): while another full run holds it, it prints `waiting for the full-suite lock <path>: ...; held by <holder>` once
and waits, then `full-suite lock taken`. --only and --list runs never take it. --self-test-lock checks the pool on a
temporary lock of SELF_TEST_POOL slots, and the full-suite lock on a temporary file, in seconds and prints
`PASS lock queue` or `FAIL lock queue`.

While a hold exists (hold.py, docs/BUILDER.md "Heavy runs" item 3), a run starts only when none of its selected suites
is held or reaches a held one through its closure (`tools/rs/bin/which_suites --reach`, the closure which_suites lists
by), and a full run only when the hold holds no suite; otherwise it prints hold.py's one REFUSED line, naming each held
suite, what brings it in and the hold's setter and reason, and exits hold.HOLD_EXIT before it takes any lock. A hold
file that can't be read refuses too, as does a closure which_suites can't give (REACH_FAILED). --list and
--self-test-lock ignore the hold.

A stop takes the whole tree (docs/BUILDER.md "Heavy runs" item 4). Each suite runs in a session, and so a process group,
of its own, which its luau or python and their children (a suite's own process pool too, unless the suite gives its
workers groups of their own and ends them itself, as seoul_fork.py does) share. A suite that outlives
SUITE_TIMEOUT_S has its whole group ended (end_groups: SIGTERM, then SIGKILL after STOP_GRACE_S). On SIGTERM or SIGINT the run starts no more suites, sends SIGTERM to every
running suite's group, sends SIGKILL to the groups still alive after STOP_GRACE_S (longer than seoul_fork.STOP_GRACE_S,
so a suite's own stop ends first), prints `STOPPED by signal <name>: ended <n> suites` in place of the DONE line, and
exits with SIGNAL_EXIT_BASE plus the signal's number; its machine-pool slots and the full-suite lock are flocks, so
they free with the process. A caller that stops this run waits longer than STOP_GRACE_S before it sends SIGKILL.
"""
from __future__ import annotations

import argparse
import concurrent.futures
import os
import signal
import re
import subprocess
import sys
import tempfile
import threading
import time

from hold import HOLD_EXIT, HoldError, hold_refusal, read_hold
from machine_lock import (FULL_RUN_LOCK, FULL_SUITE_HELD_ENV, FULL_SUITE_TAKEN, FULL_SUITE_WAITING, LOCK_HELD_ENV,
                          LOCK_HOLDER, LOCK_TAKEN, LOCK_WAITING, Pool, held_env, hold_full_suite, inherited_slots)

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
STUDIO = "studio"
TESTS_SEGMENT = "tests"
SUITE_EXTS = (".luau", ".sh", ".py")
HEADER_LINES = 60
PLACEHOLDER = re.compile(r"<[a-z_]+>")  # a usage line in a helper's header (e.g. `<test>`), not a suite command
SUITE_TIMEOUT_S = 1800
TAIL_LINES = 15
FAIL_LINE = re.compile(r"^\s*FAIL\b")
STOP_SIGNALS = (signal.SIGTERM, signal.SIGINT)   # the signals that stop the run and every suite's group
STOP_GRACE_S = 5.0      # a suite's group's time to end on SIGTERM before it gets SIGKILL
STOP_POLL_S = 0.05      # how often a stop checks whether the suites' groups have ended
SIGNAL_EXIT_BASE = 128  # a stopped run exits with this plus the signal's number, as a shell reports a signal
STOPPED_LINE = "STOPPED by signal {name}: ended {count} suites\n"

SELF_TEST_NAME = "lock queue"
SELF_TEST_READY = "holding"
SELF_TEST_LOCK_FILE = "full-suite.lock"
SELF_TEST_FULL_LOCK_FILE = "full-suite.lock.fullsuite"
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
WHICH_SUITES = os.path.join(REPO, "tools", "rs", "bin", "which_suites")  # the Rust tool, built from this checkout
REACH_FLAG = "--reach"     # which_suites prints a line per named suite: its name, then the suites it reaches
REACH_SEPARATOR = "\t"     # between a --reach line's names
REACH_FAILED = "REFUSED by the hold: which_suites --reach failed (exit {code}): {why}"

# Suites that fail on main for a reason outside this runner, by name, with the reason: they print KNOWN instead of
# FAIL and don't fail the run. A suite comes off the list the moment its fix lands.
KNOWN = {
}


def command_match(path, line):
    return COMMENT_COMMAND.match(line) or (path.endswith(".py") and DOCSTRING_COMMAND.match(line)) \
        or INLINE_COMMAND.search(line)


def late_commands(path):
    """[(line number, text)] of the lines past HEADER_LINES that match the header command pattern, a placeholder
    usage line aside; run_suites would not see such a command, so the file would silently not run."""
    with open(path, encoding="utf-8", errors="replace") as f:
        lines = f.read().splitlines()
    return [(i + 1, line.strip()) for i, line in enumerate(lines)
            if i >= HEADER_LINES and (m := command_match(path, line)) and not PLACEHOLDER.search(m.group(1))]


def header_command(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        lines = f.read().splitlines()[:HEADER_LINES]
    for i, line in enumerate(lines):
        m = command_match(path, line)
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


def test_files():
    out = subprocess.run(["git", "ls-files", "--", STUDIO], capture_output=True, text=True, check=True).stdout
    return [p for p in out.splitlines() if p.endswith(SUITE_EXTS) and TESTS_SEGMENT in p.split("/")[:-1]]


def late_command_problems():
    """One line per test file whose run command sits past HEADER_LINES, naming the file and the line."""
    return [f"FAIL {path}:{n} run command past line {HEADER_LINES}, move it into the header: {text}"
            for path in sorted(test_files()) for n, text in late_commands(path)]


def discover():
    """[(name, command)] in path order."""
    files = test_files()
    commands = []
    for path in sorted(files):
        cmd = header_command(path)
        if cmd is not None and not PLACEHOLDER.search(cmd):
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


def signal_group(pgid: int, signum: int) -> bool:
    """Sends signum to the process group pgid; False when no process of it is left."""
    try:
        os.killpg(pgid, signum)
    except ProcessLookupError:
        return False
    except PermissionError:   # a reused id whose processes aren't ours: nothing of this run's is left there
        return False
    return True


def end_groups(procs: list[subprocess.Popen], grace_s: float) -> None:
    """SIGTERM to the group each of procs leads, then SIGKILL to the groups still alive after grace_s. A group has
    ended once its leader has exited and no process of it is left."""
    alive = [p for p in procs if signal_group(p.pid, signal.SIGTERM) or p.poll() is None]
    deadline = time.monotonic() + grace_s
    while alive and time.monotonic() < deadline:
        time.sleep(STOP_POLL_S)
        alive = [p for p in alive if p.poll() is None or signal_group(p.pid, 0)]
    for p in alive:
        signal_group(p.pid, signal.SIGKILL)


class SuiteProcesses:
    """The suite processes a run has started, each leading a session of its own, so a stop or a timeout ends its
    whole group. Suite threads start and finish them here; the main thread's signal handler stops them."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._running: set[subprocess.Popen] = set()
        self._stopped = False

    def start(self, cmd: str, env: dict[str, str]) -> subprocess.Popen | None:
        """Starts cmd under sh in a session of its own, its output piped; None once the run has stopped."""
        with self._lock:   # a suite starts before a stop's snapshot or not at all
            if self._stopped:
                return None
            p = subprocess.Popen(["sh", "-c", cmd], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
                                 env=env, start_new_session=True)
            self._running.add(p)
            return p

    def finish(self, p: subprocess.Popen) -> None:
        with self._lock:
            self._running.discard(p)

    def stop(self, grace_s: float) -> int:
        """Starts no more suites and ends every running suite's group (end_groups); the number of suites ended."""
        with self._lock:
            self._stopped = True
            running = list(self._running)
        end_groups(running, grace_s)
        return len(running)


def trap_stop(processes: SuiteProcesses) -> None:
    """On STOP_SIGNALS: processes stopped, the STOPPED line, and the exit, at once (the suite threads aren't waited
    for; the flocks free with the process)."""
    def on_signal(signum: int, _frame) -> None:
        count = processes.stop(STOP_GRACE_S)
        line = STOPPED_LINE.format(name=signal.Signals(signum).name, count=count)
        os.write(sys.stdout.fileno(), line.encode())
        os._exit(SIGNAL_EXIT_BASE + signum)

    for signum in STOP_SIGNALS:
        signal.signal(signum, on_signal)


def suite_output(processes: SuiteProcesses, cmd: str, env: dict[str, str]) -> tuple[int | None, list[str], str]:
    """Runs one suite's command; (its exit code or None, its output lines, a status). A suite past SUITE_TIMEOUT_S
    has its group ended (end_groups); a stopped run starts none."""
    p = processes.start(cmd, env)
    if p is None:
        return None, [], "not started: the run is stopping"
    try:
        out, err = p.communicate(timeout=SUITE_TIMEOUT_S)
        return p.returncode, (out + err).rstrip().splitlines(), f"exit {p.returncode}"
    except subprocess.TimeoutExpired:
        end_groups([p], STOP_GRACE_S)
        try:
            out, err = p.communicate(timeout=STOP_GRACE_S)
        except subprocess.TimeoutExpired:   # a process outside its group still holds its output
            out, err = "", ""
        return None, (out + err).splitlines(), f"timed out after {SUITE_TIMEOUT_S} s"
    finally:
        processes.finish(p)


def run_suite(name, cmd, env, processes: SuiteProcesses):
    """Runs one suite's command with env; returns (outcome, the lines to print): pass, fail or known."""
    code, lines, status = suite_output(processes, cmd, env)
    ok = code == 0 and not any(FAIL_LINE.match(line) for line in lines)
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


def full_suite_environ(only: list[str]) -> dict[str, str]:
    """The environment the suites inherit. A full run (no --only) first takes the machine's one full-suite lock
    (machine_lock.hold_full_suite, waiting while another full run holds it) and marks its suites with
    FULL_SUITE_HELD_ENV; a full run under one already marked doesn't wait on its parent. The lock is held until this
    process ends."""
    environ = dict(os.environ)
    if not only and FULL_SUITE_HELD_ENV not in environ:
        hold_full_suite()
        environ[FULL_SUITE_HELD_ENV] = str(os.getpid())
    return environ


def run_suites(suites: list[tuple[str, str]], slots: Pool, environ: dict[str, str] | None = None,
               processes: SuiteProcesses | None = None) -> list[str]:
    """Runs suites in parallel on slots (a machine_lock.Pool) with environ (os.environ by default), each through
    processes (a new SuiteProcesses by default), printing each suite's lines in the given order as soon as it and every
    suite before it are done. Returns the outcomes in order."""
    env = held_env(os.environ if environ is None else environ)
    started = SuiteProcesses() if processes is None else processes

    def run_one(name, cmd):
        with slots.slot():
            return run_suite(name, cmd, env, started)

    outcomes = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=slots.size) as pool:
        futures = [pool.submit(run_one, name, cmd) for name, cmd in suites]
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


def full_lock_taker(path: str) -> subprocess.Popen:
    """A child process that takes the full-suite lock at path (machine_lock.hold_full_suite), prints SELF_TEST_READY,
    then holds it until stdin closes."""
    code = (f"import sys; sys.path.insert(0, {HERE!r}); import machine_lock; machine_lock.hold_full_suite({path!r}); "
            f"print({SELF_TEST_READY!r}, flush=True); sys.stdin.read()")
    return subprocess.Popen([sys.executable, "-c", code], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)


def full_lock_scenario(path: str, takers: list[subprocess.Popen]) -> tuple[list[str], list[str]]:
    """One full run holds the full-suite lock; a second waits, naming the first, until the first ends. Returns (lines to
    show, problems)."""
    first = full_lock_taker(path)
    takers.append(first)
    line = first.stdout.readline().strip()
    problems = [] if line == SELF_TEST_READY else [f"the first full run printed {line!r} before it held the lock"]
    second = full_lock_taker(path)
    takers.append(second)
    waiting = second.stdout.readline().strip()
    holder = LOCK_HOLDER.format(pid=first.pid, cwd=os.getcwd(), start="")
    if not waiting.startswith(FULL_SUITE_WAITING.format(path=path, holder="")) or holder not in waiting:
        problems.append(f"the second full run printed {waiting!r}, not the full-suite waiting line naming pid "
                        f"{first.pid}")
    first.stdin.close()
    got = [second.stdout.readline().strip(), second.stdout.readline().strip()]
    if got != [FULL_SUITE_TAKEN, SELF_TEST_READY]:
        problems.append(f"the second full run printed {got!r} once the first ended")
    second.stdin.close()
    for p in (first, second):
        if p.wait(timeout=SELF_TEST_TIMEOUT_S) != 0:
            problems.append(f"a full run exited {p.returncode}")
    return [waiting], problems


def self_test_lock():
    """On a temporary pool of SELF_TEST_POOL slots: two holders hold at once without waiting; a third taker prints the
    waiting line naming both, then takes a slot once the first releases; a fourth waits, then takes the slot the
    SIGKILLed second holder held. Then on a temporary full-suite lock: a second full run waits, naming the first, until
    the first ends. Waits on the children's output and exit, not on timers; a hang trips the timeout."""
    takers = []
    shown = []
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, SELF_TEST_LOCK_FILE)
        watchdog = threading.Timer(SELF_TEST_TIMEOUT_S, lambda: [p.kill() for p in takers])
        watchdog.start()
        try:
            shown, problems = lock_scenario(path, takers)
            full_shown, full_problems = full_lock_scenario(os.path.join(tmp, SELF_TEST_FULL_LOCK_FILE), takers)
            shown, problems = shown + full_shown, problems + full_problems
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


def suite_reach(names: list[str]) -> dict[str, set[str]]:
    """Each of names (a discovered suite) -> the other suites its closure reaches, from `which_suites --reach`; HoldError
    with REACH_FAILED's line when which_suites fails."""
    if not names:
        return {}
    out = subprocess.run([WHICH_SUITES, REACH_FLAG, *names], cwd=REPO, capture_output=True, text=True)
    if out.returncode != 0:
        why = (out.stderr.strip().splitlines() or ["no message"])[-1]
        raise HoldError(REACH_FAILED.format(code=out.returncode, why=why))
    return {name: set(reached) for name, *reached in (line.split(REACH_SEPARATOR) for line in out.stdout.splitlines())}


def hold_refusal_line(only: list[str], selected: list[str]) -> str | None:
    """The hold's one refusal line for this run (hold.hold_refusal), or None to run: no hold, or one this run doesn't
    reach. A hold file that can't be read refuses, as does a closure which_suites can't give. The closure is asked for
    only under a hold that holds a suite, as it reads the whole tree."""
    try:
        hold = read_hold()
        if hold is None:
            return None
        return hold_refusal(hold, len(only) > 0, selected, suite_reach)
    except HoldError as e:
        return str(e)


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
    late = late_command_problems()
    for line in late:
        print(line, flush=True)
    if late:
        sys.exit(1)
    discovered = discover()
    suites = [(n, c) for n, c in discovered
              if (not args.only or any(o in n for o in args.only)) and not any(s in n for s in args.skip)]
    if args.list:
        for name, cmd in suites:
            print(f"{name}: {cmd}")
        return
    refusal = hold_refusal_line(args.only, [name for name, _ in suites])
    if refusal is not None:
        print(refusal, flush=True)
        sys.exit(HOLD_EXIT)
    processes = SuiteProcesses()
    trap_stop(processes)
    environ = full_suite_environ(args.only)
    results = run_suites(suites, Pool(FULL_RUN_LOCK, inherited=inherited_slots(os.environ)), environ, processes)
    known = results.count("known")
    print(f"DONE {results.count('pass')} passed, {results.count('fail')} failed"
          + (f", {known} known failures" if known else ""), flush=True)
    sys.exit(1 if "fail" in results else 0)


if __name__ == "__main__":
    main()
