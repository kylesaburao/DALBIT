"""Main's known red suites, read-only from the Rust run_suites' result cache (tools/rs/suites/src/record.rs and
hooks.rs, in the cache crate's entry files, tools/rs/cache/src):
`<main checkout>/cache/run_suites/<item>.<fingerprint hex>.bin`, one entry per item (a put deletes the item's other
entries), where the item is `<suite name>#<command hash>` %-escaped, and the file is ENTRY_MAGIC, the payload's
length (u64, little-endian) and its sha256, then the payload:

    run_suites result 1
    outcome fail
    sha <the commit it ran at, or - when its files were not as that commit has them>
    seconds 1.25
    lines <n>
    <n lines>

latest(entries)  suite name -> {sha, outcome, at} from each suite's newest entry by mtime (two items share a name when
    the suite's command changed), given [(file name, mtime, bytes)]; entries that don't decode are counted, never read.
red(latest, on_main)  [{name, sha, at}] by name: the suites whose newest record is a FAIL with a sha on_main accepts.
Reader(folder).scan()  the folder's latest() and skipped file names, rescanned only when the folder's mtime changes; it
    never writes. A missing folder is no records.

The list is what the cache can answer: a suite whose newest record is a pass, has no sha, or ran at a commit off main
has no record left at a commit on main (the put deleted it), so it is not listed, whatever main's state. The constants
are the Rust ones (tests/test_knownred.py compares them with the sources).
"""
from __future__ import annotations

import hashlib
import os
import re

CACHE_DIR = "cache"
RESULTS_TOOL = "run_suites"
ENTRY_MAGIC = b"MLCACHE1"
LENGTH_BYTES = 8
FINGERPRINT_BYTES = 32
HEADER_BYTES = len(ENTRY_MAGIC) + LENGTH_BYTES + FINGERPRINT_BYTES
ENTRY_SUFFIX = ".bin"
FINGERPRINT_HEX_LEN = 2 * FINGERPRINT_BYTES
ENTRY_NAME = re.compile(r"^(?P<item>.+)\.[0-9a-f]{%d}%s\Z" % (FINGERPRINT_HEX_LEN, re.escape(ENTRY_SUFFIX)))
ESCAPE = "%"
ESCAPED = re.compile(r"%([0-9a-f]{2})")
ITEM_CHARS = "abcdefghijklmnopqrstuvwxyz0123456789._-"
ITEM_JOIN = "#"
RECORD_HEADER = "run_suites result 1"
FIELD_OUTCOME = "outcome"
FIELD_SHA = "sha"
FIELD_SECONDS = "seconds"
FIELD_LINES = "lines"
FIELD_SEPARATOR = " "
NO_SHA = "-"
OUTCOME_FAIL = "fail"
OUTCOMES = ("pass", OUTCOME_FAIL, "known", "knownred")
RECORD_FIELDS = (FIELD_OUTCOME, FIELD_SHA, FIELD_SECONDS, FIELD_LINES)


def payload(data: bytes) -> bytes | None:
    """The entry's payload, or None when its magic, length or digest is wrong."""
    if len(data) < HEADER_BYTES or not data.startswith(ENTRY_MAGIC):
        return None
    length = int.from_bytes(data[len(ENTRY_MAGIC):len(ENTRY_MAGIC) + LENGTH_BYTES], "little")
    body = data[HEADER_BYTES:]
    if length != len(body) or hashlib.sha256(body).digest() != data[HEADER_BYTES - FINGERPRINT_BYTES:HEADER_BYTES]:
        return None
    return body


def record(body: bytes) -> dict | None:
    """{outcome, sha} from a result's payload (sha None for NO_SHA), or None when it isn't one."""
    try:
        lines = body.decode("utf-8").split("\n")
    except UnicodeDecodeError:
        return None
    if not lines or lines[0] != RECORD_HEADER or len(lines) < 1 + len(RECORD_FIELDS):
        return None
    values = {}
    for name, text in zip(RECORD_FIELDS, lines[1:]):
        key, sep, value = text.partition(FIELD_SEPARATOR)
        if key != name or not sep:
            return None
        values[name] = value
    count = values[FIELD_LINES]
    if values[FIELD_OUTCOME] not in OUTCOMES or not (count.isascii() and count.isdigit()):
        return None
    try:
        float(values[FIELD_SECONDS])
    except ValueError:
        return None
    if len(lines) - 1 - len(RECORD_FIELDS) < int(count):
        return None
    sha = values[FIELD_SHA]
    return {"outcome": values[FIELD_OUTCOME], "sha": None if sha == NO_SHA else sha}


def suite_name(file_name: str) -> str | None:
    """The suite an entry file is for: its item %-unescaped, cut at its last ITEM_JOIN; None for another file."""
    found = ENTRY_NAME.match(file_name)
    if found is None:
        return None
    encoded = found.group("item")
    if any(c not in ITEM_CHARS and c != ESCAPE for c in encoded) or ESCAPED.sub("", encoded).count(ESCAPE):
        return None
    try:
        item = ESCAPED.sub(lambda m: chr(int(m.group(1), 16)), encoded).encode("latin-1").decode("utf-8")
    except (UnicodeEncodeError, UnicodeDecodeError):
        return None
    name, sep, _ = item.rpartition(ITEM_JOIN)
    return name if sep and name else None


def latest(entries: list) -> tuple:
    """(suite name -> {sha, outcome, at}, the skipped file names) from [(file name, mtime, bytes)]."""
    out: dict = {}
    skipped = []
    for file_name, mtime, data in entries:
        name = suite_name(file_name)
        body = payload(data) if name else None
        found = record(body) if body is not None else None
        if found is None:
            skipped.append(file_name)
            continue
        if name not in out or mtime > out[name]["at"]:
            out[name] = dict(found, at=mtime)
    return out, sorted(skipped)


def red(records: dict, on_main) -> list:
    return [{"name": name, "sha": r["sha"], "at": r["at"]} for name, r in sorted(records.items())
            if r["outcome"] == OUTCOME_FAIL and r["sha"] and on_main(r["sha"])]


def results_dir(main_root: str) -> str:
    return os.path.join(main_root, CACHE_DIR, RESULTS_TOOL)


class Reader:
    def __init__(self, folder: str) -> None:
        self.folder = folder
        self._seen: tuple = (None, ({}, []))

    def scan(self) -> tuple:
        """(latest records, skipped file names)."""
        try:
            stamp = os.stat(self.folder).st_mtime_ns
        except FileNotFoundError:
            return {}, []
        if self._seen[0] == stamp:
            return self._seen[1]
        entries, unreadable = [], []
        for entry in os.scandir(self.folder):
            if not entry.name.endswith(ENTRY_SUFFIX) or not entry.is_file(follow_symlinks=False):
                continue   # the writer's temp files end otherwise
            try:
                with open(entry.path, "rb") as f:
                    entries.append((entry.name, entry.stat().st_mtime, f.read()))
            except FileNotFoundError:
                continue   # replaced since the listing
            except OSError:
                unreadable.append(entry.name)
        records, skipped = latest(entries)
        self._seen = (stamp, (records, sorted(skipped + unreadable)))
        return self._seen[1]
