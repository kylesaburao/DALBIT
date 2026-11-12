"""The journals on disk and the server's snapshot of what it has read from them.

Paths (brief 63's contract): the root is the main checkout, the parent of `git rev-parse --git-common-dir`, or ROOT_ENV
when set; journals are `<root>/status/journal/<writer>.jsonl` and the snapshot is `<root>/status/snapshot.json`.

read_new() reads one journal from its stored byte offset: a stat first, so an unchanged journal costs one stat call;
only bytes through the last newline are consumed, so a half-written last line waits for its newline (its length is
reported as pending); each complete line is parsed, and one that isn't a valid event is skipped and counted as
malformed. A journal shorter than its offset was replaced, so it is read again from 0 (ids already seen are no-ops) and
the reset is counted.

The snapshot holds the version, every journal's health (offset, malformed, resets) and every event seen; the seen ids
are the events' ids. write_snapshot() writes a temp file in the same folder, fsyncs it and renames it over the old one,
so a reader sees the old snapshot or the new one, never part of one. load_snapshot() raises SnapshotError for a missing,
damaged or other-version file, and the server then folds every journal from byte 0.
"""
from __future__ import annotations

import json
import os
import subprocess
import tempfile
from dataclasses import asdict, dataclass

import events as ev

ROOT_ENV = "MCHECK_ROOT"
STATUS_DIR = "status"
JOURNAL_DIR = "journal"
JOURNAL_SUFFIX = ".jsonl"
SNAPSHOT_NAME = "snapshot.json"
SNAPSHOT_VERSION = 1
SNAPSHOT_TEMP_PREFIX = ".snapshot."
SNAPSHOT_TEMP_SUFFIX = ".tmp"
NEWLINE = b"\n"


class SnapshotError(Exception):
    """The snapshot can't be used; the message says why."""


@dataclass
class Health:
    """One journal's read state."""
    offset: int = 0      # bytes consumed: every line before it has been applied or counted
    malformed: int = 0   # complete lines skipped as not valid events
    resets: int = 0      # times the journal was found shorter than offset and read again from 0
    pending: int = 0     # bytes of a half-written last line, waiting for its newline


@dataclass
class Chunk:
    """What one read of a journal found: the events in its new complete lines and the journal's health after it."""
    writer: str
    events: list
    health: Health


def find_root(environ: dict | None = None, cwd: str | None = None) -> str:
    """The root: ROOT_ENV when set, else the parent of the git common dir seen from cwd."""
    env = os.environ if environ is None else environ
    if env.get(ROOT_ENV):
        return os.path.abspath(env[ROOT_ENV])
    common = subprocess.run(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"], cwd=cwd,
                            capture_output=True, text=True, check=True).stdout.strip()
    return os.path.dirname(common)


def journal_dir(root: str) -> str:
    return os.path.join(root, STATUS_DIR, JOURNAL_DIR)


def snapshot_path(root: str) -> str:
    return os.path.join(root, STATUS_DIR, SNAPSHOT_NAME)


def journals(root: str) -> dict:
    """Each journal's writer -> its path; a file whose name isn't a writer name is left out."""
    folder = journal_dir(root)
    try:
        names = os.listdir(folder)
    except FileNotFoundError:
        return {}
    found = {}
    for name in names:
        writer = name[:-len(JOURNAL_SUFFIX)]
        if name.endswith(JOURNAL_SUFFIX) and ev.WRITER_PATTERN.match(writer):
            found[writer] = os.path.join(folder, name)
    return found


def _parse_lines(data: bytes) -> tuple:
    """(events, malformed count) for data, whole lines each ended by a newline."""
    found, malformed = [], 0
    for raw in data.split(NEWLINE)[:-1]:
        try:
            found.append(ev.parse_line(raw))
        except ev.Malformed:
            malformed += 1
    return found, malformed


def read_new(writer: str, path: str, health: Health) -> Chunk | None:
    """The new complete lines of the journal at path since health.offset, or None when it hasn't changed. A line whose
    writer isn't the journal's own is malformed."""
    try:
        size = os.stat(path).st_size
    except FileNotFoundError:
        return None
    after = Health(**asdict(health))
    if size < after.offset:
        after.offset, after.resets = 0, after.resets + 1
    if size - after.offset == after.pending and after == health:
        return None  # no new bytes: at most the same half-written line
    with open(path, "rb") as f:
        f.seek(after.offset)
        data = f.read(size - after.offset)
    complete = data.rfind(NEWLINE) + 1
    found, malformed = _parse_lines(data[:complete])
    own = [e for e in found if e["writer"] == writer]
    after.malformed += malformed + len(found) - len(own)
    after.offset += complete
    after.pending = len(data) - complete
    return Chunk(writer, own, after)


def write_snapshot(path: str, health: dict, seen: list) -> None:
    """Writes the snapshot atomically: health is writer -> Health, seen is every event seen."""
    body = {"version": SNAPSHOT_VERSION, "journals": {w: asdict(h) for w, h in health.items()}, "events": seen}
    folder = os.path.dirname(path)
    os.makedirs(folder, exist_ok=True)
    fd, temp = tempfile.mkstemp(dir=folder, prefix=SNAPSHOT_TEMP_PREFIX, suffix=SNAPSHOT_TEMP_SUFFIX)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(json.dumps(body, separators=(",", ":")))
            f.flush()
            os.fsync(f.fileno())
        os.replace(temp, path)
    except BaseException:
        if os.path.exists(temp):
            os.unlink(temp)
        raise
    _fsync_dir(folder)


def _fsync_dir(folder: str) -> None:
    fd = os.open(folder, os.O_RDONLY)
    try:
        os.fsync(fd)
    finally:
        os.close(fd)


def load_snapshot(path: str) -> tuple:
    """(health: writer -> Health, events) from the snapshot at path; SnapshotError when it can't be used."""
    try:
        with open(path, encoding="utf-8") as f:
            body = json.load(f)
    except FileNotFoundError as e:
        raise SnapshotError("no snapshot") from e
    except (OSError, ValueError) as e:
        raise SnapshotError(f"unreadable snapshot: {e}") from e
    if not isinstance(body, dict) or body.get("version") != SNAPSHOT_VERSION:
        raise SnapshotError(f"snapshot version is not {SNAPSHOT_VERSION}")
    try:
        health = {w: Health(**h) for w, h in body["journals"].items()}
        seen = [ev.parse_event(e) for e in body["events"]]
    except (KeyError, TypeError, AttributeError, ev.Malformed) as e:
        raise SnapshotError(f"damaged snapshot: {e}") from e
    return health, seen
