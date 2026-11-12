"""Main's known red suites, read-only from the Rust run_suites' FAIL store (tools/rs/suites/src/record/fails.rs and
hooks.rs, in the cache crate's entry files, tools/rs/cache/src):
`<main checkout>/cache/run_suites_fails/<item>.<fingerprint hex>.bin`, one entry per suite and key, where the item is
`<suite name>#<command hash>#<key hash>` %-escaped (each hash SHORT_HEX_LEN hex digits) and the fingerprint is the
key, and the file is ENTRY_MAGIC, the payload's length (u64, little-endian) and its sha256, then the payload:

    run_suites result 1
    outcome fail
    sha <the commit it ran at, or - when its files were not as that commit has them>
    seconds 1.25
    lines <n>
    <n lines>

records(entries)  [{name, sha, outcome, at}], one per entry, given [(file name, mtime, bytes)], and the skipped file
    names: entries that don't decode are counted, never read.
red(records, on_main)  [{name, sha, at}] by name: each suite's newest FAIL (by mtime) with a sha on_main accepts.
Reader(folder).scan()  the folder's records() and skipped file names, rescanned only when the folder's mtime changes;
    it never writes. A missing folder is no records.

run_suites writes a FAIL here at every key and never lets a FAIL off main replace one on main, so a branch's run at
another key leaves main's FAIL listed; the store's bound keeps each suite's newest FAILs on main (ON_MAIN_KEEP in
fails.rs). A FAIL stays listed until the bound drops it: a suite main has since fixed shows until then. The constants
are the Rust ones (tests/test_knownred.py compares them with the sources).
"""
from __future__ import annotations

import hashlib
import os
import re

CACHE_DIR = "cache"
FAILS_TOOL = "run_suites_fails"
ENTRY_MAGIC = b"MLCACHE1"
LENGTH_BYTES = 8
FINGERPRINT_BYTES = 32
HEADER_BYTES = len(ENTRY_MAGIC) + LENGTH_BYTES + FINGERPRINT_BYTES
ENTRY_SUFFIX = ".bin"
FINGERPRINT_HEX_LEN = 2 * FINGERPRINT_BYTES
SHORT_HEX_LEN = 12
SHORT_HEX = re.compile(r"[0-9a-f]{%d}\Z" % SHORT_HEX_LEN)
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
    """The suite an entry file is for: its item %-unescaped, cut before its command and key hashes (each after an
    ITEM_JOIN); None for another file."""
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
    rest, sep, key = item.rpartition(ITEM_JOIN)
    name, sep2, command = rest.rpartition(ITEM_JOIN)
    if not (sep and sep2 and name and SHORT_HEX.match(key) and SHORT_HEX.match(command)):
        return None
    return name


def records(entries: list) -> tuple:
    """([{name, sha, outcome, at}], the skipped file names) from [(file name, mtime, bytes)]."""
    out = []
    skipped = []
    for file_name, mtime, data in entries:
        name = suite_name(file_name)
        body = payload(data) if name else None
        found = record(body) if body is not None else None
        if found is None:
            skipped.append(file_name)
            continue
        out.append(dict(found, name=name, at=mtime))
    return out, sorted(skipped)


def red(found: list, on_main) -> list:
    newest: dict = {}
    for r in found:
        if r["outcome"] != OUTCOME_FAIL or not r["sha"] or not on_main(r["sha"]):
            continue
        if r["name"] not in newest or r["at"] > newest[r["name"]]["at"]:
            newest[r["name"]] = r
    return [{"name": name, "sha": r["sha"], "at": r["at"]} for name, r in sorted(newest.items())]


def fails_dir(main_root: str) -> str:
    return os.path.join(main_root, CACHE_DIR, FAILS_TOOL)


class Reader:
    def __init__(self, folder: str) -> None:
        self.folder = folder
        self._seen: tuple = (None, ([], []))

    def scan(self) -> tuple:
        """(records, skipped file names)."""
        try:
            stamp = os.stat(self.folder).st_mtime_ns
        except FileNotFoundError:
            return [], []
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
        found, skipped = records(entries)
        self._seen = (stamp, (found, sorted(skipped + unreadable)))
        return self._seen[1]
