#!/usr/bin/env python3
"""The machine-wide lock that queues the heavy offline runs: a full run_suites.py run and the code-quality gate's
luau-lsp analyze step (with its one-shot rojo sourcemap). Only one of them runs at a time on the machine.

take_lock(path) takes an exclusive fcntl.flock on path, blocking. When another process holds it, it prints
`waiting for lock <path> (held by pid <pid> in <worktree> since <start>)`, blocks, then prints `lock taken`; when it is
free it prints nothing. The holder writes its details into the file and exports LOCK_HELD_ENV=<its pid>, so its child
processes inherit it: a child that calls take_lock while an ancestor holds the lock skips it (prints nothing, returns
None) instead of blocking on its own ancestor. release_lock(fd) closes the fd, which frees the lock, and drops the
export. The OS frees the lock when the holder exits, so a killed run never leaves it held.
"""
import datetime
import fcntl
import os

FULL_RUN_LOCK = "/private/tmp/moonlight-full-suite.lock"
LOCK_FILE_MODE = 0o644
LOCK_HOLDER = "pid {pid} in {cwd} since {start}"
LOCK_HOLDER_UNKNOWN = "a run that has not written its details yet"
LOCK_WAITING = "waiting for lock {path} (held by {holder})"
LOCK_TAKEN = "lock taken"
LOCK_HELD_ENV = "MOONLIGHT_LOCK_HELD"  # the holder's pid, inherited by its children


def held_by_ancestor(environ):
    """True when environ carries LOCK_HELD_ENV with a pid: an ancestor process holds the lock (env vars pass only
    from a process to its descendants)."""
    value = environ.get(LOCK_HELD_ENV)
    return value is not None and value.isdigit()


def take_lock(path):
    """Takes the exclusive lock on path, blocking, and returns its fd: keep it open while the work runs (closing it,
    or release_lock, frees it). Prints LOCK_WAITING then LOCK_TAKEN when another process holds it, nothing when it is
    free. Returns None, printing nothing, when an ancestor holds the lock (held_by_ancestor)."""
    if held_by_ancestor(os.environ):
        return None
    fd = os.open(path, os.O_RDWR | os.O_CREAT, LOCK_FILE_MODE)
    try:
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        with open(path, encoding="utf-8", errors="replace") as f:
            holder = f.read().strip() or LOCK_HOLDER_UNKNOWN
        print(LOCK_WAITING.format(path=path, holder=holder), flush=True)
        fcntl.flock(fd, fcntl.LOCK_EX)
        print(LOCK_TAKEN, flush=True)
    os.ftruncate(fd, 0)
    start = datetime.datetime.now().astimezone().isoformat(timespec="seconds")
    os.pwrite(fd, (LOCK_HOLDER.format(pid=os.getpid(), cwd=os.getcwd(), start=start) + "\n").encode(), 0)
    os.environ[LOCK_HELD_ENV] = str(os.getpid())
    return fd


def release_lock(fd):
    """Frees a lock take_lock returned (None, a skipped take, frees nothing) and drops the LOCK_HELD_ENV export."""
    if fd is None:
        return
    os.environ.pop(LOCK_HELD_ENV, None)
    os.close(fd)
