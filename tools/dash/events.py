"""One check-in event: a journal line written by mcheck (brief 63's contract), parsed and checked.

A line is one JSON object with id, writer, seq, t, task (absent for the needs-user kinds), kind and the kind's fields
(FIELDS). parse_line() returns it as a dict or raises Malformed naming what is wrong, so a damaged line is counted and
never misread. sort_key() orders events by wall time, then writer and sequence, so a fold over a set of events gives the
same result whatever order they arrived in.
"""
from __future__ import annotations

import calendar
import json
import re
import time

KIND_START = "start"
KIND_STEP = "step"
KIND_BLOCK = "block"
KIND_DONE = "done"
KIND_NOTE = "note"
KIND_NEEDS = "needs-user"
KIND_NEEDS_CLEAR = "needs-user-clear"
NEEDS_KINDS = frozenset({KIND_NEEDS, KIND_NEEDS_CLEAR})

RESULT_PASS = "pass"
RESULT_FAIL = "fail"
RESULTS = frozenset({RESULT_PASS, RESULT_FAIL})

WRITER_PATTERN = re.compile(r"[A-Za-z0-9._-]{1,64}\Z")
TASK_PATTERN = re.compile(r"[A-Za-z0-9._:/-]{1,128}\Z")
TIME_PATTERN = re.compile(r"(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2})(?:\.(\d{1,9}))?Z\Z")
TIME_BASE_FORMAT = "%Y-%m-%dT%H:%M:%S"
ID_FORMAT = "{writer}:{seq}"

# Each kind's fields: name -> (type, required)
FIELDS = {
    KIND_START: {"owner": (str, True), "title": (str, True), "pid": (int, False), "log": (str, False),
                 "expect_s": (int, False), "cwd": (str, False), "branch": (str, False), "host_pid": (int, False)},
    KIND_STEP: {"stage": (str, True), "n": (int, True), "total": (int, True)},
    KIND_BLOCK: {"reason": (str, True)},
    KIND_DONE: {"result": (str, True), "sha": (str, False)},
    KIND_NOTE: {"text": (str, True)},
    KIND_NEEDS: {"nid": (str, True), "text": (str, True)},
    KIND_NEEDS_CLEAR: {"nid": (str, True)},
}


class Malformed(ValueError):
    """A complete line that is not a valid event; the message says why."""


def epoch(t: str) -> float:
    """Seconds since the epoch for a contract time (UTC, `Z`, with or without a fraction); Malformed otherwise."""
    match = TIME_PATTERN.match(t)
    if match is None:
        raise Malformed(f"time {t!r} is not UTC with Z")
    try:
        parsed = time.strptime(match.group(1), TIME_BASE_FORMAT)
    except ValueError as e:
        raise Malformed(f"time {t!r}: {e}") from e
    fraction = float("0." + match.group(2)) if match.group(2) else 0.0
    return calendar.timegm(parsed) + fraction


def sort_key(event: dict) -> tuple:
    """The order a fold applies events in: wall time, writer, sequence."""
    return (epoch(event["t"]), event["writer"], event["seq"])


def _is_type(value: object, kind: type) -> bool:
    if kind is int:
        return isinstance(value, int) and not isinstance(value, bool)
    return isinstance(value, kind)


def _check_header(event: dict) -> None:
    writer, seq = event.get("writer"), event.get("seq")
    if not isinstance(writer, str) or not WRITER_PATTERN.match(writer):
        raise Malformed("writer missing or not a writer name")
    if not _is_type(seq, int) or seq < 1:
        raise Malformed("seq missing or not a positive integer")
    if event.get("id") != ID_FORMAT.format(writer=writer, seq=seq):
        raise Malformed("id is not <writer>:<seq>")
    if not isinstance(event.get("t"), str):
        raise Malformed("t missing")
    epoch(event["t"])


def _check_fields(event: dict) -> None:
    kind = event.get("kind")
    if kind not in FIELDS:
        raise Malformed(f"unknown kind {kind!r}")
    if kind not in NEEDS_KINDS:
        task = event.get("task")
        if not isinstance(task, str) or not TASK_PATTERN.match(task):
            raise Malformed("task missing or not a task id")
    for name, (kind_type, required) in FIELDS[kind].items():
        if name not in event:
            if required:
                raise Malformed(f"{kind} lacks {name}")
        elif not _is_type(event[name], kind_type):
            raise Malformed(f"{kind} field {name} has the wrong type")
    if kind == KIND_DONE and event["result"] not in RESULTS:
        raise Malformed(f"done result {event['result']!r} is not pass or fail")


def parse_event(data: object) -> dict:
    """A decoded JSON value checked as an event; Malformed otherwise."""
    if not isinstance(data, dict):
        raise Malformed("not a JSON object")
    _check_header(data)
    _check_fields(data)
    return data


def parse_line(raw: bytes) -> dict:
    """One complete journal line (without or with its newline) as an event; Malformed otherwise."""
    try:
        data = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, ValueError) as e:
        raise Malformed(f"not JSON: {e}") from e
    return parse_event(data)
