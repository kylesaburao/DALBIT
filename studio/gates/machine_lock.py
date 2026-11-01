#!/usr/bin/env python3
"""The machine-wide lock that shares the machine between the heavy offline runs: a full run_suites.py run and the
code-quality gate's luau-lsp analyze step (with its one-shot rojo sourcemap). The lock is a budget of slots,
LOCK_BUDGET_PER_CORE per CPU core (lock_budget()); runs whose claims fit in the budget run at once, and a run whose
claim doesn't fit waits until enough slots are freed. Both kinds of run claim GATE_SLOTS, the analyze step's worker
count ANALYZE_WORKERS (cores minus ANALYZE_FREE_CORES).

The lock at path is an admission file (path itself) plus one slot file per slot (slot_path: path + SLOT_SUFFIX + the
slot's index), each taken with fcntl.flock. take_lock(path, slots) takes the admission file exclusively (blocking, so
takers are served in the order they arrive), takes free slot files without blocking, then waits on all the held slot
files at once (one thread per file) until enough are freed for its claim, frees the admission file and keeps its slot
fds. Each slot file holds its holder's details, and the admission file its current holder's. When the claim isn't free
at once it prints `waiting for lock <path> (<need> slots needed, <free> of <budget> free; held by <holders>)`, each
holder as `pid <pid> in <worktree> since <start> (<n> slots)` and the admission file's holder, when the taker waits on
it, as `... (holding the queue)`; it blocks, then prints `lock taken`. When the claim is free it prints nothing.

The taker exports LOCK_HELD_ENV=<its pid>, so its child processes inherit it: a child that calls take_lock while an
ancestor holds slots skips it (prints nothing, returns None) instead of claiming again or blocking on its ancestor.
release_lock(held) closes the slot fds, which frees the slots, and drops the export. The OS frees flocks when the
holder exits, so a killed run never leaves slots held.
"""
import collections
import datetime
import fcntl
import os
import threading

FULL_RUN_LOCK = "/private/tmp/moonlight-full-suite.lock"
SLOT_SUFFIX = ".slot"
LOCK_BUDGET_PER_CORE = 2  # "Increase machine gate lock to 2x cpu cores" (the user, 2026-11-01)
ANALYZE_FREE_CORES = 2  # cores the analyze step leaves free for other work (the user, 2026-11-01)
ANALYZE_WORKERS = max(1, (os.cpu_count() or 1) - ANALYZE_FREE_CORES)  # the gate's luau-lsp worker threads
GATE_SLOTS = ANALYZE_WORKERS  # the claim of the analyze step and of a full run_suites.py run (which runs the gate)
LOCK_FILE_MODE = 0o644
LOCK_HOLDER = "pid {pid} in {cwd} since {start}"
LOCK_HOLDER_SLOTS = "{holder} ({count} slots)"
LOCK_HOLDER_SEPARATOR = "; "
LOCK_HOLDER_QUEUE = "{holder} (holding the queue)"  # the admission file's holder
LOCK_HOLDER_UNKNOWN = "a run that has not written its details yet"
LOCK_WAITING = "waiting for lock {path} ({need} slots needed, {free} of {budget} free; held by {holders})"
LOCK_TAKEN = "lock taken"
LOCK_HELD_ENV = "MOONLIGHT_LOCK_HELD"  # the holder's pid, inherited by its children


def lock_budget():
    """The number of slots in the machine's lock: LOCK_BUDGET_PER_CORE per CPU core."""
    return LOCK_BUDGET_PER_CORE * (os.cpu_count() or 1)


def slot_path(path, index):
    """The slot file for slot index of the lock at path."""
    return f"{path}{SLOT_SUFFIX}{index}"


def held_by_ancestor(environ):
    """True when environ carries LOCK_HELD_ENV with a pid: an ancestor process holds the lock (env vars pass only
    from a process to its descendants)."""
    value = environ.get(LOCK_HELD_ENV)
    return value is not None and value.isdigit()


def _open(path):
    return os.open(path, os.O_RDWR | os.O_CREAT, LOCK_FILE_MODE)


def _try_flock(fd, mode):
    try:
        fcntl.flock(fd, mode | fcntl.LOCK_NB)
    except BlockingIOError:
        return False
    return True


def _read_holder(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        return f.read().strip() or LOCK_HOLDER_UNKNOWN


def _holders_text(paths):
    """The details of the holders of the slot files paths, one entry per holder with its slot count."""
    counts = collections.Counter(_read_holder(p) for p in paths)
    return LOCK_HOLDER_SEPARATOR.join(LOCK_HOLDER_SLOTS.format(holder=h, count=n) for h, n in counts.items())


def _probe_held(path, budget):
    """The slot files of path's lock that another process holds now (a shared probe fails on a held slot)."""
    held = []
    for index in range(budget):
        fd = _open(slot_path(path, index))
        try:
            if _try_flock(fd, fcntl.LOCK_SH):
                fcntl.flock(fd, fcntl.LOCK_UN)
            else:
                held.append(slot_path(path, index))
        finally:
            os.close(fd)
    return held


def _write_details(fd, details):
    os.ftruncate(fd, 0)
    os.pwrite(fd, details.encode(), 0)


def _claim(fd, details, held):
    _write_details(fd, details)
    held.append(fd)


def _gather(path, need, budget, details, held, busy):
    """Under the admission flock: claims free slot files into held without blocking, opening the held ones into busy
    as (fd, slot path). Stops once held has need slots."""
    for index in range(budget):
        if len(held) == need:
            return
        fd = _open(slot_path(path, index))
        if _try_flock(fd, fcntl.LOCK_EX):
            _claim(fd, details, held)
        else:
            busy.append((fd, slot_path(path, index)))


def _await_any(busy, count):
    """Blocks until count of the held slot files busy ((fd, slot path) pairs) are free and returns their locked fds.
    flock waits on one file, so one daemon thread per busy fd blocks on its flock; the first count to lock are kept, and
    a thread whose flock succeeds after that unlocks and closes its fd. The threads own their fds."""
    cond = threading.Condition()
    collected = []
    state = {"done": False}

    def wait_slot(fd):
        fcntl.flock(fd, fcntl.LOCK_EX)
        with cond:
            if not state["done"]:
                collected.append(fd)
                cond.notify()
                return
        fcntl.flock(fd, fcntl.LOCK_UN)
        os.close(fd)

    for fd, _ in busy:
        threading.Thread(target=wait_slot, args=(fd,), daemon=True).start()
    with cond:
        while len(collected) < count:
            cond.wait()
        state["done"] = True
        kept, extra = collected[:count], collected[count:]
    for fd in extra:
        fcntl.flock(fd, fcntl.LOCK_UN)
        os.close(fd)
    return kept


def take_lock(path, slots, budget=None):
    """Claims slots slots (clamped to 1..budget) of the lock at path, blocking until they are free, and returns the
    held slot fds: keep them while the work runs (release_lock frees them). budget defaults to lock_budget(); every
    taker of one path uses the same budget. Prints LOCK_WAITING then LOCK_TAKEN when the claim isn't free at once,
    nothing when it is. Returns None, printing nothing, when an ancestor holds the lock (held_by_ancestor)."""
    if held_by_ancestor(os.environ):
        return None
    budget = lock_budget() if budget is None else budget
    need = min(max(1, slots), budget)
    start = datetime.datetime.now().astimezone().isoformat(timespec="seconds")
    details = LOCK_HOLDER.format(pid=os.getpid(), cwd=os.getcwd(), start=start) + "\n"
    admission = _open(path)
    waited = False
    held, busy = [], []
    try:
        if not _try_flock(admission, fcntl.LOCK_EX):
            taken = _probe_held(path, budget)
            queue = LOCK_HOLDER_QUEUE.format(holder=_read_holder(path))
            holders = LOCK_HOLDER_SEPARATOR.join(t for t in (queue, _holders_text(taken)) if t)
            print(LOCK_WAITING.format(path=path, need=need, free=budget - len(taken), budget=budget,
                                      holders=holders), flush=True)
            waited = True
            fcntl.flock(admission, fcntl.LOCK_EX)
        _write_details(admission, details)
        _gather(path, need, budget, details, held, busy)
        if len(held) < need and not waited:
            print(LOCK_WAITING.format(path=path, need=need, free=len(held), budget=budget,
                                      holders=_holders_text([p for _, p in busy])), flush=True)
            waited = True
        if len(held) < need:
            waiting_on, busy = busy, []
            for fd in _await_any(waiting_on, need - len(held)):
                _claim(fd, details, held)
    except BaseException:
        for fd in held:
            os.close(fd)
        raise
    finally:
        for fd, _ in busy:
            os.close(fd)
        os.close(admission)
    if waited:
        print(LOCK_TAKEN, flush=True)
    os.environ[LOCK_HELD_ENV] = str(os.getpid())
    return held


def release_lock(held):
    """Frees the slots take_lock returned (None, a skipped take, frees nothing) and drops the LOCK_HELD_ENV export."""
    if held is None:
        return
    os.environ.pop(LOCK_HELD_ENV, None)
    for fd in held:
        os.close(fd)
