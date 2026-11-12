#!/usr/bin/env python3
"""The status dashboard's server (brief 63 item 3), Python standard library only.

    python3 tools/dash/server.py [--port N] [--root DIR] [--once]

It folds the check-in journals (`<root>/status/journal/*.jsonl`, journal.py; the root is the main checkout, or
MCHECK_ROOT, or --root) into one state (hub.py) and serves, on HOST only:
    GET /         the page, index.html beside this file
    GET /state    the whole state as JSON
    GET /events   Server-Sent Events: the whole state on connect, then one message per change, and a KEEPALIVE
                  comment every KEEPALIVE_S
    POST /notify  one journal line (mcheck's notify); applied at once, a seen id is a no-op; 400 for a malformed line
It tails every journal every POLL_S, so a lost notify still shows within LIVE_TARGET_S, and, in a loop of its own,
writes `<root>/status/snapshot.json` (journal.write_snapshot) every SNAPSHOT_S while a journal read is not in it, and on
a stop.
It answers from its first request: the first scan runs in the background (it restores the snapshot and reads only the
journals' new bytes, then starts the loops), and until every loop has made its first pass the state's server.scan is
SCANNING; then server.scan goes and the state is the full one, each part pushed as it arrives. A snapshot it can't use
means a fold of every journal from byte 0, and the state's server.snapshot says which happened and why. A stop before
the journals are folded writes no snapshot, so the one on disk stays.

It also runs `mcheck flush` (flush.py: --mcheck names the binary, --flush-delay-s shortens the window for a test) and
reads the progress branch's files every speed.SPEED_S for the speed view (speed.py: --progress names the worktree).
The reconciler (watch.py) runs every watch.RECONCILE_S and its top cpu pass every watch.TOP_S: --lock-path names the machine-lock pool and --places-cmd the
places command, so a test touches neither real one.

--port 0 takes a free port. Once serving it prints LISTENING with the port, so a test can read it.
--once folds every journal from byte 0, prints the folded state (tasks, needs_user, journals) as JSON and exits; it
neither reads nor writes the snapshot, so it is the reference a restored state is compared with.
"""
from __future__ import annotations

import argparse
import datetime
import http.server
import json
import os
import queue
import shlex
import signal
import sys
import threading

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import events as ev  # noqa: E402
import flush  # noqa: E402
import hub as hub_mod  # noqa: E402
import journal  # noqa: E402
import observe  # noqa: E402
import speed  # noqa: E402
import watch  # noqa: E402

HOST = "127.0.0.1"
PORT = 34900
# "an event is on the page within 1 s" (the user, brief 63 item 3): the tail's interval leaves room for the read,
# the fold and the push inside that target
LIVE_TARGET_S = 1.0
POLL_S = LIVE_TARGET_S / 2
SNAPSHOT_S = 1.0
KEEPALIVE_S = 15.0
KEEPALIVE = ": keepalive\n\n"
NOTIFY_MAX_BYTES = 64 * 1024
PAGE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "index.html")
LISTENING = "listening {host}:{port}"
SNAPSHOT_LOADED = "loaded"
SNAPSHOT_REFOLDED = "refolded: {why}"
KEY_SNAPSHOT = "snapshot"
KEY_SCAN = "scan"
SCANNING = "scanning"
TYPE_JSON = "application/json"
TYPE_HTML = "text/html; charset=utf-8"
TYPE_SSE = "text/event-stream"
TYPE_TEXT = "text/plain; charset=utf-8"
PART_FLUSH = "flush"
PART_SPEED = "speed"


def now_text() -> str:
    return datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")


class Tail:
    """Reads every journal's new lines into the hub, and writes the snapshot."""

    def __init__(self, root: str, hub: hub_mod.Hub) -> None:
        self.root = root
        self.hub = hub

    def poll(self) -> int:
        """Reads each journal once; returns how many new events were applied."""
        applied = 0
        for writer, path in sorted(journal.journals(self.root).items()):
            with self.hub.lock:
                health = self.hub.health.get(writer, journal.Health())
            chunk = journal.read_new(writer, path, health)
            if chunk is not None:
                applied += self.hub.apply_chunk(chunk)
        return applied

    def snapshot(self, force: bool = False) -> None:
        if not (self.hub.dirty or force):
            return
        health, seen = self.hub.capture()
        journal.write_snapshot(journal.snapshot_path(self.root), health, seen)


def restore(root: str, hub: hub_mod.Hub) -> None:
    """Restores the snapshot into hub, or leaves hub empty for a fold from byte 0; records which in server.snapshot."""
    try:
        health, seen = journal.load_snapshot(journal.snapshot_path(root))
    except journal.SnapshotError as e:
        hub.set_server(KEY_SNAPSHOT, SNAPSHOT_REFOLDED.format(why=e))
        return
    hub.restore(health, seen)
    hub.set_server(KEY_SNAPSHOT, SNAPSHOT_LOADED)


class Handler(http.server.BaseHTTPRequestHandler):
    server_version = "moonlight-dash"
    protocol_version = "HTTP/1.1"

    @property
    def app(self) -> "App":
        return self.server.app  # type: ignore[attr-defined]

    def log_message(self, format: str, *args: object) -> None:  # noqa: A002 - the base class's name
        pass  # requests are not logged; errors go to stderr through log_error

    def log_error(self, format: str, *args: object) -> None:  # noqa: A002
        sys.stderr.write("dash: " + (format % args) + "\n")

    def _send(self, code: int, kind: str, body: bytes) -> None:
        self.send_response(code)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self) -> None:  # noqa: N802 - the base class's name
        path = self.path.split("?", 1)[0]
        if path == "/":
            with open(PAGE, "rb") as f:
                self._send(200, TYPE_HTML, f.read())
        elif path == "/state":
            self._send(200, TYPE_JSON, self.app.hub.state_json().encode())
        elif path == "/events":
            self._events()
        else:
            self._send(404, TYPE_TEXT, b"not found\n")

    def do_POST(self) -> None:  # noqa: N802
        if self.path != "/notify":
            self._send(404, TYPE_TEXT, b"not found\n")
            return
        length = int(self.headers.get("Content-Length") or 0)
        if length <= 0 or length > NOTIFY_MAX_BYTES:
            self.app.hub.reject_notify()
            self._send(400, TYPE_TEXT, b"bad length\n")
            return
        try:
            event = ev.parse_line(self.rfile.read(length).strip())
        except ev.Malformed as e:
            self.app.hub.reject_notify()
            self._send(400, TYPE_TEXT, f"malformed: {e}\n".encode())
            return
        new = self.app.hub.apply([event])
        self._send(200, TYPE_TEXT, b"applied\n" if new else b"seen\n")

    def _events(self) -> None:
        self.send_response(200)
        self.send_header("Content-Type", TYPE_SSE)
        self.send_header("Cache-Control", "no-store")
        self.send_header("Connection", "close")
        self.end_headers()
        self.close_connection = True
        sub, first = self.app.hub.subscribe()
        try:
            self._write(first)
            while not self.app.stopping.is_set() and not sub.dropped:
                try:
                    text = sub.queue.get(timeout=KEEPALIVE_S)
                except queue.Empty:
                    text = KEEPALIVE
                self._write(text)
        except (BrokenPipeError, ConnectionResetError, OSError):
            pass  # the page went away; it reconnects by itself
        finally:
            self.app.hub.unsubscribe(sub)

    def _write(self, text: str) -> None:
        self.wfile.write(text.encode())
        self.wfile.flush()


class App:
    """The server's parts and its loops."""

    def __init__(self, root: str, port: int, args: argparse.Namespace) -> None:
        self.root = root
        self.hub = hub_mod.Hub({"started": now_text(), "root": root, KEY_SNAPSHOT: None, KEY_SCAN: SCANNING})
        self.tail = Tail(root, self.hub)
        self.stopping = threading.Event()
        self.httpd = http.server.ThreadingHTTPServer((HOST, port), Handler)
        self.httpd.daemon_threads = True
        self.httpd.app = self  # type: ignore[attr-defined]
        env = dict(os.environ, **{journal.ROOT_ENV: root})
        self.flusher = flush.Flusher([args.mcheck, *flush.FLUSH_ARGS], env, root,
                                     lambda state: self.hub.set_part(PART_FLUSH, state), args.flush_delay_s)
        self.hub.on_event.append(self.flusher.arm)
        self.speed = speed.SpeedReader(root, args.progress)
        places = shlex.split(args.places_cmd) if args.places_cmd is not None else list(observe.PLACES_COMMAND)
        self.watch = watch.Watch(root, self.hub, args.lock_path, places)
        self.loops: list = [(POLL_S, self._tail_once), (SNAPSHOT_S, self._snapshot_once),
                            (speed.SPEED_S, self._speed_once), (watch.RECONCILE_S, self.watch.reconcile),
                            (observe.PLACES_S, self.watch.places), (watch.TOP_S, self.watch.top)]
        self.folded = threading.Event()   # the first scan has restored the snapshot and read the journals
        self._first_passes_left = len(self.loops)
        self._first_passes_lock = threading.Lock()

    def _tail_once(self) -> None:
        self.tail.poll()

    def _snapshot_once(self) -> None:
        self.tail.snapshot()

    def _speed_once(self) -> None:
        self.hub.set_part(PART_SPEED, self.speed.read())

    def _first_pass_done(self) -> None:
        with self._first_passes_lock:
            self._first_passes_left -= 1
            last = self._first_passes_left == 0
        if last:
            self.hub.drop_server(KEY_SCAN)

    def _loop(self, interval: float, step) -> None:
        first = True
        while not self.stopping.is_set():
            try:
                step()
            except Exception as e:  # noqa: BLE001 - one failed pass is reported and the loop goes on
                sys.stderr.write(f"dash: {step.__name__} failed: {e!r}\n")
            if first:
                first = False
                self._first_pass_done()
            self.stopping.wait(interval)

    def _first_scan(self) -> None:
        try:
            restore(self.root, self.hub)
            self.tail.poll()
            self.tail.snapshot(force=True)
        except Exception as e:  # noqa: BLE001 - reported, and the tail loop reads the journals again
            sys.stderr.write(f"dash: first scan failed: {e!r}\n")
        self.folded.set()
        self.flusher.arm()
        for interval, step in self.loops:
            threading.Thread(target=self._loop, args=(interval, step), daemon=True, name=step.__name__).start()

    def start(self) -> None:
        """Starts the first scan in the background, so the server answers while it runs."""
        self.hub.set_part(PART_FLUSH, self.flusher.state())
        threading.Thread(target=self._first_scan, daemon=True, name="first_scan").start()

    def serve(self) -> None:
        print(LISTENING.format(host=HOST, port=self.httpd.server_address[1]), flush=True)
        try:
            self.httpd.serve_forever(poll_interval=POLL_S)
        finally:
            self.stopping.set()
            self.flusher.stop()
            if self.folded.is_set():
                self.tail.snapshot(force=True)

    def stop(self) -> None:
        self.stopping.set()
        threading.Thread(target=self.httpd.shutdown, daemon=True).start()


def once(root: str) -> dict:
    """The folded state of every journal read from byte 0."""
    hub = hub_mod.Hub({})
    Tail(root, hub).poll()
    return hub.folded()


def main(argv: list) -> int:
    parser = argparse.ArgumentParser(description="The status dashboard's server (brief 63).")
    parser.add_argument("--port", type=int, default=PORT)
    parser.add_argument("--root",
                        help=f"the root holding status/ (default: ${journal.ROOT_ENV}, else the main checkout)")
    parser.add_argument("--once", action="store_true", help="fold every journal, print the folded state, exit")
    parser.add_argument("--mcheck", default=flush.MCHECK, help="the mcheck binary the flush runs")
    parser.add_argument("--flush-delay-s", type=float, default=flush.FLUSH_DELAY_S, help="the flush window (tests)")
    parser.add_argument("--progress", help="the progress worktree (default: beside the main checkout)")
    parser.add_argument("--lock-path", default=observe.machine_lock.FULL_RUN_LOCK, help="the machine-lock pool's path")
    parser.add_argument("--places-cmd", help="the places command (default: tools/director/places.sh status)")
    args = parser.parse_args(argv)
    root = os.path.abspath(args.root) if args.root else journal.find_root()
    if args.once:
        print(json.dumps(once(root), indent=1, sort_keys=True))
        return 0
    app = App(root, args.port, args)
    app.start()
    for signum in (signal.SIGTERM, signal.SIGINT):
        signal.signal(signum, lambda *_: app.stop())
    app.serve()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
