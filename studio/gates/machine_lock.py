#!/usr/bin/env python3
"""The machine-wide pool of thread slots that shares the machine between the heavy offline processes of every
worktree: the code-quality gate's luau-lsp processes and its one-shot rojo sourcemap, and run_suites.py's suite
processes. The pool has pool_size() slots, SLOTS_PER_CORE times the CPU cores minus ANALYZE_FREE_CORES; one slot is
one running heavy process.

The pool at path is a queue file (path itself), a gate file (path + GATE_SUFFIX) and one slot file per slot (slot_path:
path + SLOT_SUFFIX + the slot's index), each taken with fcntl.flock, so the OS frees a killed process's slots.
Pool.take() takes the gate (held only while grabbing slots without blocking, never while blocking, so taking it is
silent); when the queue is free it grabs a free slot file and returns it. When no slot is free it keeps the queue, so
later takers line up behind it in arrival order, frees the gate, and waits on every held slot file at once (one thread
per file) until one is freed. When the queue is held it frees the gate, blocks on the queue, then grabs and waits the
same way. Each slot file holds its holder's details, and the queue file the waiting taker's. The first time a Pool
can't get a slot at once it prints `waiting for lock <path> (<free> of <size> slots free; held by <holders>)`, each
holder as `pid <pid> in <worktree> since <start> (<n> slots)` and the queue's holder, when the taker waits behind it,
as `... (holding the queue)`, then `lock taken` when that taker has its slot; each line is printed once per Pool, not
per worker thread.

A process that holds a slot runs its heavy child with LOCK_HELD_ENV=<its pid> (held_env()): the child inherits that one
slot. A Pool made with inherited=inherited_slots(os.environ) hands that slot to its workers before drawing on the
machine pool, so a gate run as a suite under a full run always has one slot and never deadlocks on its parent.
Pool.slot() is a context manager around take() and release().

Apart from the pool, hold_full_suite() takes FULL_SUITE_LOCK, one exclusive flock file: a full run_suites.py (no --only)
holds it for its whole run, so at most one full suite runs on the machine at a time. A second full run prints
`waiting for the full-suite lock <path>: ...; held by <holder>` once and waits, then `full-suite lock taken`. --only
runs and the code-quality gate never take it. A full run's suites carry FULL_SUITE_HELD_ENV, so a full run nested under one
doesn't wait on its parent.
"""
import collections
import contextlib
import datetime
import fcntl
import os
import threading

FULL_RUN_LOCK = "/private/tmp/moonlight-full-suite.lock"
SLOT_SUFFIX = ".slot"
GATE_SUFFIX = ".gate"
# "What I intended was MAX_CPU_CORES - 2 parallel "threads" could be happening at the same time" (the user, 2026-11-01)
ANALYZE_FREE_CORES = 2
# "Increase the builder lock limit to 2x what it is now", meaning the luau checkers (the user, 2026-11-02)
SLOTS_PER_CORE = 2
LOCK_FILE_MODE = 0o644
LOCK_HOLDER = "pid {pid} in {cwd} since {start}"
LOCK_HOLDER_SLOTS = "{holder} ({count} slots)"
LOCK_HOLDER_SEPARATOR = "; "
LOCK_HOLDER_QUEUE = "{holder} (holding the queue)"  # the queue file's holder
LOCK_HOLDER_UNKNOWN = "a run that has not written its details yet"
LOCK_WAITING = "waiting for lock {path} ({free} of {size} slots free; held by {holders})"
LOCK_TAKEN = "lock taken"
LOCK_HELD_ENV = "MOONLIGHT_LOCK_HELD"  # the pid of the parent that holds the slot this process runs on
INHERITED = None  # the handle take() returns for the inherited slot (no slot file)
# "At most one full suite runs on the machine at a time" (the user, 2026-11-09, docs/BUILDER.md "Heavy runs" item 2)
FULL_SUITE_LOCK = FULL_RUN_LOCK + ".fullsuite"
FULL_SUITE_HELD_ENV = "MOONLIGHT_FULL_SUITE_HELD"  # the pid of the full run whose suites this process runs under
FULL_SUITE_WAITING = ("waiting for the full-suite lock {path}: one full run_suites.py at a time on this machine; "
                      "held by {holder}")
FULL_SUITE_TAKEN = "full-suite lock taken"


def holder_details() -> str:
    """This process's holder line (LOCK_HOLDER) for a lock file, with a newline."""
    start = datetime.datetime.now().astimezone().isoformat(timespec="seconds")
    return LOCK_HOLDER.format(pid=os.getpid(), cwd=os.getcwd(), start=start) + "\n"


def hold_full_suite(path: str = FULL_SUITE_LOCK) -> int:
    """Takes the machine's one full-suite lock at path (fcntl.flock, so the OS frees it when the run dies), blocking
    while another full run holds it: then prints FULL_SUITE_WAITING naming that holder once, and FULL_SUITE_TAKEN once
    it has the lock. Returns the lock's fd; the lock is held until it is closed or the process ends."""
    fd = _open(path)
    if not _try_flock(fd, fcntl.LOCK_EX):
        print(FULL_SUITE_WAITING.format(path=path, holder=_read_holder(path)), flush=True)
        fcntl.flock(fd, fcntl.LOCK_EX)
        print(FULL_SUITE_TAKEN, flush=True)
    _write_details(fd, holder_details())
    return fd


def pool_size():
    """The number of slots in the machine's pool: SLOTS_PER_CORE times the CPU cores minus ANALYZE_FREE_CORES, at least
    1."""
    return max(1, SLOTS_PER_CORE * ((os.cpu_count() or 1) - ANALYZE_FREE_CORES))


def slot_path(path, index):
    """The slot file for slot index of the pool at path."""
    return f"{path}{SLOT_SUFFIX}{index}"


def held_by_ancestor(environ):
    """True when environ carries LOCK_HELD_ENV with a pid: a parent holds the slot this process runs on (env vars pass
    only from a process to its descendants)."""
    value = environ.get(LOCK_HELD_ENV)
    return value is not None and value.isdigit()


def inherited_slots(environ):
    """1 when this process runs on a slot its parent holds (held_by_ancestor), else 0."""
    return 1 if held_by_ancestor(environ) else 0


def held_env(environ):
    """A copy of environ for a heavy child run on a slot this process holds: the child inherits that slot."""
    env = dict(environ)
    env[LOCK_HELD_ENV] = str(os.getpid())
    return env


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


def _write_details(fd, details):
    os.ftruncate(fd, 0)
    os.pwrite(fd, details.encode(), 0)


def _holders_text(paths):
    """The details of the holders of the slot files paths, one entry per holder with its slot count."""
    counts = collections.Counter(_read_holder(p) for p in paths)
    return LOCK_HOLDER_SEPARATOR.join(LOCK_HOLDER_SLOTS.format(holder=h, count=n) for h, n in counts.items())


def _close_all(busy):
    for fd, _ in busy:
        os.close(fd)


def _await_any(busy):
    """Blocks until one of the held slot files busy ((fd, slot path) pairs) is free and returns its locked fd. flock
    waits on one file, so one daemon thread per busy fd blocks on its flock; the first to lock is kept, and a thread
    whose flock succeeds after that unlocks and closes its fd. The threads own their fds."""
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
        while not collected:
            cond.wait()
        state["done"] = True
        kept, extra = collected[0], collected[1:]
    for fd in extra:
        fcntl.flock(fd, fcntl.LOCK_UN)
        os.close(fd)
    return kept


class Pool:
    """A process's handle on the machine pool at path (size slots, pool_size() by default; every user of one path
    uses the same size), with inherited slots from its parent (inherited_slots). Safe to share between threads."""

    def __init__(self, path=FULL_RUN_LOCK, size=None, inherited=0):
        self.path = path
        self.size = pool_size() if size is None else size
        self._details = holder_details()
        self._mutex = threading.Lock()
        self._inherited = inherited
        self._printed = set()  # LOCK_WAITING and LOCK_TAKEN once printed

    def _print_once(self, key, line):
        with self._mutex:
            if key in self._printed:
                return
            self._printed.add(key)
        print(line, flush=True)

    def _waiting(self, taken, queue_holder):
        holders = [LOCK_HOLDER_QUEUE.format(holder=queue_holder)] if queue_holder is not None else []
        holders.append(_holders_text(taken))
        self._print_once(LOCK_WAITING, LOCK_WAITING.format(path=self.path, free=self.size - len(taken), size=self.size,
                                                           holders=LOCK_HOLDER_SEPARATOR.join(h for h in holders if h)))

    def _probe_held(self):
        """The slot files another holder holds now (a shared probe fails on a held slot)."""
        held = []
        for index in range(self.size):
            fd = _open(slot_path(self.path, index))
            try:
                if _try_flock(fd, fcntl.LOCK_SH):
                    fcntl.flock(fd, fcntl.LOCK_UN)
                else:
                    held.append(slot_path(self.path, index))
            finally:
                os.close(fd)
        return held

    def _grab(self):
        """Under the gate: a free slot fd claimed without blocking (None when every slot is held), and the held slot
        files it passed as (fd, path)."""
        busy = []
        for index in range(self.size):
            fd = _open(slot_path(self.path, index))
            if _try_flock(fd, fcntl.LOCK_EX):
                _close_all(busy)
                _write_details(fd, self._details)
                return fd, []
            busy.append((fd, slot_path(self.path, index)))
        return None, busy

    def _grab_under_gate(self):
        gate = _open(self.path + GATE_SUFFIX)
        try:
            fcntl.flock(gate, fcntl.LOCK_EX)
            return self._grab()
        finally:
            os.close(gate)

    def _take_inherited(self):
        with self._mutex:
            if self._inherited > 0:
                self._inherited -= 1
                return True
        return False

    def _take_machine_slot(self):
        """A machine slot fd, blocking; returns (fd, whether this taker waited)."""
        queue = _open(self.path)
        busy = []
        fd = None
        try:
            gate = _open(self.path + GATE_SUFFIX)
            try:
                fcntl.flock(gate, fcntl.LOCK_EX)
                queued = not _try_flock(queue, fcntl.LOCK_EX)
                if queued:
                    self._waiting(self._probe_held(), _read_holder(self.path))
                else:
                    fd, busy = self._grab()
            finally:
                os.close(gate)
            if queued:
                fcntl.flock(queue, fcntl.LOCK_EX)
                fd, busy = self._grab_under_gate()
            waited = queued or fd is None
            if fd is None:
                self._waiting([p for _, p in busy], None)
                _write_details(queue, self._details)
                waiting_on, busy = busy, []
                fd = _await_any(waiting_on)
                _write_details(fd, self._details)
        finally:
            _close_all(busy)
            os.close(queue)
        return fd, waited

    def take(self):
        """One slot, blocking until one is free: the inherited slot (INHERITED) when free, else a machine slot fd.
        Keep it while the heavy process runs; release() frees it."""
        if self._take_inherited():
            return INHERITED
        fd, waited = self._take_machine_slot()
        if waited:
            self._print_once(LOCK_TAKEN, LOCK_TAKEN)
        return fd

    def release(self, slot):
        """Frees a slot take() returned (the inherited slot goes back to this Pool)."""
        if slot is INHERITED:
            with self._mutex:
                self._inherited += 1
            return
        os.close(slot)

    @contextlib.contextmanager
    def slot(self):
        """Holds one slot (take) for the with block, then releases it."""
        held = self.take()
        try:
            yield held
        finally:
            self.release(held)
