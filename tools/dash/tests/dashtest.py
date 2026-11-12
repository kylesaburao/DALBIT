"""Shared helpers for the dashboard's tests (not a test itself): journal lines in brief 63's contract format, a server
started on an ephemeral port under a temp root, and a Server-Sent Events reader."""
from __future__ import annotations

import datetime
import http.client
import json
import os
import queue
import subprocess
import sys
import threading
import time

DASH = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, DASH)

import journal  # noqa: E402
import observe  # noqa: E402 - puts studio/gates on the path

hold = observe.hold

SERVER = os.path.join(DASH, "server.py")
HOST = "127.0.0.1"
HANG_GUARD_S = 600.0   # a hang guard, not a verdict: far beyond any load, so a wait that reaches it has hung
START_TIMEOUT_S = HANG_GUARD_S
HTTP_TIMEOUT_S = HANG_GUARD_S
ABSENT_MCHECK = os.path.join(DASH, "tests", "absent-mcheck")  # no such file: the flush reports it missing
TEST_POOL = "test-pool.lock"
TEST_HOLD = "test-hold.json"
PLACES_SILENT = "true"


def stamp(offset_s: float = 0.0) -> str:
    """A contract time: UTC now plus offset_s, with milliseconds and Z."""
    moment = datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(seconds=offset_s)
    return moment.isoformat(timespec="milliseconds").replace("+00:00", "Z")


def line(writer: str, seq: int, task: str | None, kind: str, t: str | None = None, **fields: object) -> bytes:
    """One journal line, keys in the contract's order."""
    body = {"id": f"{writer}:{seq}", "writer": writer, "seq": seq, "t": t or stamp()}
    if task is not None:
        body["task"] = task
    body["kind"] = kind
    body.update(fields)
    return (json.dumps(body, separators=(",", ":")) + "\n").encode()


def append(root: str, writer: str, data: bytes) -> None:
    folder = journal.journal_dir(root)
    os.makedirs(folder, exist_ok=True)
    with open(os.path.join(folder, writer + journal.JOURNAL_SUFFIX), "ab") as f:
        f.write(data)
        f.flush()
        os.fsync(f.fileno())


def once(root: str) -> dict:
    out = subprocess.run([sys.executable, SERVER, "--once", "--root", root], capture_output=True, text=True,
                         check=True).stdout
    return json.loads(out)


class Server:
    """server.py on port 0 under root, with extra arguments; port is read from its LISTENING line. Unless extra or env
    names them, the mcheck is absent, the lock pool and the hold file are paths under root, and the places command
    prints nothing, so a test never touches the real ones."""

    def __init__(self, root: str, *extra: str, env: dict | None = None) -> None:
        defaults = {"--mcheck": ABSENT_MCHECK, "--lock-path": os.path.join(root, TEST_POOL),
                    "--places-cmd": PLACES_SILENT}
        for flag, value in defaults.items():
            if flag not in extra:
                extra = (*extra, flag, value)
        full_env = dict(os.environ, **{hold.HOLD_FILE_ENV: os.path.join(root, TEST_HOLD)})
        full_env.update(env or {})
        self.proc = subprocess.Popen([sys.executable, SERVER, "--port", "0", "--root", root, *extra],
                                     stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=full_env)
        self.port = self._read_port()

    def _read_port(self) -> int:
        found: queue.Queue = queue.Queue()
        threading.Thread(target=lambda: found.put(self.proc.stdout.readline()), daemon=True).start()
        text = found.get(timeout=START_TIMEOUT_S)
        if not text.startswith("listening "):
            raise RuntimeError(f"server did not start: {text!r} {self.proc.stderr.read()}")
        return int(text.strip().rsplit(":", 1)[1])

    def get(self, path: str) -> tuple:
        conn = http.client.HTTPConnection(HOST, self.port, timeout=HTTP_TIMEOUT_S)
        try:
            conn.request("GET", path)
            resp = conn.getresponse()
            return resp.status, resp.read()
        finally:
            conn.close()

    def state(self) -> dict:
        return json.loads(self.get("/state")[1])

    def notify(self, body: bytes) -> tuple:
        conn = http.client.HTTPConnection(HOST, self.port, timeout=HTTP_TIMEOUT_S)
        try:
            conn.request("POST", "/notify", body=body, headers={"Content-Type": "application/json"})
            resp = conn.getresponse()
            return resp.status, resp.read().decode()
        finally:
            conn.close()

    def kill(self) -> None:
        self.proc.kill()
        self.proc.wait()

    def stop(self) -> None:
        if self.proc.poll() is None:
            self.proc.terminate()
            try:
                self.proc.wait(timeout=HTTP_TIMEOUT_S)
            except subprocess.TimeoutExpired:
                self.kill()
        for stream in (self.proc.stdout, self.proc.stderr):
            stream.close()

    def wait_state(self, check, timeout_s: float) -> dict:
        """The state once check(state) holds; AssertionError at timeout_s."""
        deadline = time.monotonic() + timeout_s
        while True:
            state = self.state()
            if check(state):
                return state
            if time.monotonic() > deadline:
                raise AssertionError(f"hang: state never matched within {timeout_s}s: {json.dumps(state)[:2000]}")
            time.sleep(0.05)


class Sse:
    """A reader of GET /events; each message lands in messages as (arrival monotonic time, name, data)."""

    def __init__(self, port: int) -> None:
        self.conn = http.client.HTTPConnection(HOST, port, timeout=None)
        self.conn.request("GET", "/events")
        self.resp = self.conn.getresponse()
        self.messages: queue.Queue = queue.Queue()
        threading.Thread(target=self._read, daemon=True).start()

    def _read(self) -> None:
        name, data = None, None
        try:
            for raw in self.resp:
                text = raw.decode().rstrip("\n")
                if text.startswith("event: "):
                    name = text[len("event: "):]
                elif text.startswith("data: "):
                    data = json.loads(text[len("data: "):])
                elif text == "" and name is not None:
                    self.messages.put((time.monotonic(), name, data))
                    name, data = None, None
        except (OSError, ValueError):
            pass

    def wait(self, check, timeout_s: float) -> tuple:
        """The first message (time, name, data) with check(name, data); AssertionError at timeout_s."""
        deadline = time.monotonic() + timeout_s
        while True:
            left = deadline - time.monotonic()
            if left <= 0:
                raise AssertionError(f"hang: no matching event within {timeout_s}s")
            try:
                message = self.messages.get(timeout=left)
            except queue.Empty:
                continue
            if check(message[1], message[2]):
                return message

    def close(self) -> None:
        self.conn.close()
