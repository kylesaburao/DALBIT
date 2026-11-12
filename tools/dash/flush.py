"""The server's flush of the journals to the `progress` branch (brief 63 item 8): `mcheck flush`, run FLUSH_DELAY_S
after the first unflushed event the server sees, so every event reaches git within that window; events arriving inside
the window ride along in the same flush. A done is an event like any other.

At most one flush runs at a time. An event during a flush arms the next one. A flush that fails, times out
(FLUSH_TIMEOUT_S) or can't start (no mcheck) arms a retry after the same delay, since its events are still unflushed,
and its line stays on the page until a flush succeeds. mcheck flushes by itself while the server is down, and a flush
with nothing new makes no commit, so the server also arms one flush when it starts.

The state the page shows (the `flush` part): state (FLUSH_IDLE, FLUSH_WAITING or FLUSH_RUNNING), pending_since (when the
first unflushed event was seen), due, command, and last: {at, result (RESULT_OK, RESULT_FAILED, RESULT_TIMEOUT or
RESULT_MISSING), line}.
"""
from __future__ import annotations

import datetime
import subprocess
import threading

FLUSH_DELAY_S = 30.0   # "every event reaches git within 30 s" (the user, brief 63 item 8)
FLUSH_TIMEOUT_S = 120.0
MCHECK = "mcheck"
FLUSH_ARGS = ("flush",)
FLUSH_IDLE = "idle"
FLUSH_WAITING = "waiting"
FLUSH_RUNNING = "running"
RESULT_OK = "ok"
RESULT_FAILED = "failed"
RESULT_TIMEOUT = "timeout"
RESULT_MISSING = "missing"
MISSING_LINE = "{command}: not found"
FAILED_LINE = "exit {code}: {line}"
TIMEOUT_LINE = "no exit in {seconds:.0f}s"


def wall(offset_s: float = 0.0) -> str:
    moment = datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(seconds=offset_s)
    return moment.isoformat(timespec="milliseconds").replace("+00:00", "Z")


def last_line(*texts: str) -> str:
    """The last non-empty line of the first text that has one."""
    for text in texts:
        lines = [x.strip() for x in (text or "").splitlines() if x.strip()]
        if lines:
            return lines[-1]
    return ""


def run_flush(command: list, env: dict, cwd: str | None, timeout_s: float) -> dict:
    """Runs the flush command once; its `last` record."""
    try:
        done = subprocess.run(command, env=env, cwd=cwd, capture_output=True, text=True, timeout=timeout_s)
    except FileNotFoundError:
        return {"at": wall(), "result": RESULT_MISSING, "line": MISSING_LINE.format(command=command[0])}
    except OSError as e:
        return {"at": wall(), "result": RESULT_FAILED, "line": str(e)}
    except subprocess.TimeoutExpired:
        return {"at": wall(), "result": RESULT_TIMEOUT, "line": TIMEOUT_LINE.format(seconds=timeout_s)}
    if done.returncode != 0:
        line = last_line(done.stderr, done.stdout)
        return {"at": wall(), "result": RESULT_FAILED, "line": FAILED_LINE.format(code=done.returncode, line=line)}
    return {"at": wall(), "result": RESULT_OK, "line": last_line(done.stdout, done.stderr)}


class Flusher:
    """Schedules and runs the flushes; publish(state) is called with the `flush` part after each change. Each window
    is a timer(delay_s, function) with threading.Timer's start and cancel; a test passes timers it fires itself."""

    def __init__(self, command: list, env: dict, cwd: str | None, publish, delay_s: float = FLUSH_DELAY_S,
                 timeout_s: float = FLUSH_TIMEOUT_S, timer=threading.Timer) -> None:
        self.command = command
        self.env = env
        self.cwd = cwd
        self.publish = publish
        self.delay_s = delay_s
        self.timeout_s = timeout_s
        self.timer = timer
        self._lock = threading.Lock()
        self._timer: threading.Timer | None = None
        self._running = False
        self._pending_since: str | None = None
        self._due: str | None = None
        self._last: dict | None = None
        self._stopped = False

    def _state_locked(self) -> dict:
        state = FLUSH_RUNNING if self._running else FLUSH_WAITING if self._timer is not None else FLUSH_IDLE
        return {"state": state, "pending_since": self._pending_since, "due": self._due,
                "command": " ".join(self.command), "last": self._last}

    def state(self) -> dict:
        with self._lock:
            return self._state_locked()

    def _arm_locked(self) -> None:
        if self._timer is not None or self._stopped:
            return
        if self._pending_since is None:
            self._pending_since = wall()
        self._due = wall(self.delay_s)
        self._timer = self.timer(self.delay_s, self._fire)
        self._timer.daemon = True
        self._timer.start()

    def arm(self, _event: object = None) -> None:
        """Called for each new event: starts the window unless one is already open."""
        with self._lock:
            if self._timer is not None:
                return
            self._arm_locked()
            state = self._state_locked()
        self.publish(state)

    def _fire(self) -> None:
        with self._lock:
            self._timer = None
            if self._running:  # a flush is still going: try again after another window
                self._arm_locked()
                return
            self._running = True
            flushing_since = self._pending_since
            self._pending_since, self._due = None, None
            state = self._state_locked()
        self.publish(state)
        last = run_flush(self.command, self.env, self.cwd, self.timeout_s)
        with self._lock:
            self._running = False
            self._last = last
            if last["result"] != RESULT_OK:  # its events are still unflushed, since the first of them
                self._pending_since = flushing_since
                self._arm_locked()
            state = self._state_locked()
        self.publish(state)

    def stop(self) -> None:
        with self._lock:
            self._stopped = True
            if self._timer is not None:
                self._timer.cancel()
