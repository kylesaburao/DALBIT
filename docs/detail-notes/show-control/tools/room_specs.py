#!/usr/bin/env python3
"""Writes the room generators' scene rows: a Luau fixture of each scene preset's room row (brief 41 item 19).

Run from the repo root in Python's isolated mode (standard library only, no arguments):

    python3 -I docs/detail-notes/show-control/tools/room_specs.py

It reads the archive's scene catalogue (archive/examples/presets.json, data read in place) and writes
studio/club/tests/show/fixtures/roomspecs.luau (both found from this file's place in the repo, not the working
directory): one `--!strict` ModuleScript returning a frozen table keyed by scene preset id (ShowTypes.SceneId), each value a
RoomTypes.RoomRow (laser { look, relationship, periodBeats, activeShare }, arch { field, intensity, periodBeats },
atmosphere { preset, multiplier, responseSeconds }, events { jets, confetti, sparks }), in the json's scene order.

Before writing, every row is checked three ways, and any failure stops the run with the scene, field and values:
  - every value is present and every number finite (a missing key or a non-finite number stops it);
  - every look, relationship, field, preset and permission is one of RoomNames' values, parsed from the unions in
    studio/club/client/Show/RoomNames.luau;
  - every value equals the prose catalogue's (archive/docs/12-presets-and-configuration.md, "Complete scene
    catalogue"), which is the spec: the json and the prose must name the same scenes and agree on every room field.
Numbers are compared and written by value: an integral number is written as an integer, any other with `repr` (the
shortest text that reads back as the same double), so the json's `1` and `1.0` write alike. The output is
deterministic: two runs write byte-identical files.
"""
from __future__ import annotations

import json
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
GENERATOR = "docs/detail-notes/show-control/tools/room_specs.py"
ARCHIVE = os.path.join(REPO, "docs", "detail-notes", "show-control", "archive")
PRESETS = os.path.join(ARCHIVE, "examples", "presets.json")
PROSE = os.path.join(ARCHIVE, "docs", "12-presets-and-configuration.md")
ROOM_NAMES = os.path.join(REPO, "studio", "club", "client", "Show", "RoomNames.luau")
OUT = os.path.join(REPO, "studio", "club", "tests", "show", "fixtures", "roomspecs.luau")
# the fixture's requires of RoomTypes and ShowTypes, relative to the fixture's folder
ROOM_TYPES_REQUIRE = "../../../client/Show/RoomTypes"
SHOW_TYPES_REQUIRE = "../../../client/Show/ShowTypes"
COLUMN_WIDTH = 120  # stylua.toml column_width
TAB_WIDTH = 4  # stylua.toml indent_width, the width StyLua counts a tab as
CATALOGUE_HEADING = "## Complete scene catalogue"

# Each room field: (record, key, json section, json key, RoomNames union or None for a number). The order is the
# fixture's key order within each record.
FIELDS = (
    ("laser", "look", "lasers", "pattern", "LaserLook"),
    ("laser", "relationship", "lasers", "relationship", "Relationship"),
    ("laser", "periodBeats", "lasers", "period_beats", None),
    ("laser", "activeShare", "lasers", "active_share", None),
    ("arch", "field", "architecture", "pattern", "ArchField"),
    ("arch", "intensity", "architecture", "intensity", None),
    ("arch", "periodBeats", "architecture", "period_beats", None),
    ("atmosphere", "preset", "atmosphere", "preset", "AtmospherePreset"),
    ("atmosphere", "multiplier", "atmosphere", "density_multiplier", None),
    ("atmosphere", "responseSeconds", "atmosphere", "response_s", None),
    ("events", "jets", "specials", "jets", "EventPermission"),
    ("events", "confetti", "specials", "confetti", "EventPermission"),
    ("events", "sparks", "specials", "sparks", "EventPermission"),
)
RECORDS = ("laser", "arch", "atmosphere", "events")

# The prose catalogue's sentences, one per scene section, each capturing its fields in FIELDS' order.
NUM = r"(-?[0-9]+(?:\.[0-9]+)?)"
WORD = r"([a-z_]+)"
PROSE_SENTENCES = (
    (re.compile(r"Lasers use \*\*" + WORD + r"\*\*, `" + WORD + r"` projector relationship, period " + NUM
                + r" beats and active-share ceiling " + NUM + r"\."),
     ("look", "relationship", "laser.periodBeats", "activeShare")),
    (re.compile(r"Architecture uses `" + WORD + r"` at intensity " + NUM + r" and period " + NUM + r" beats\."),
     ("field", "intensity", "arch.periodBeats")),
    (re.compile(r"Atmosphere uses `" + WORD + r"`, multiplier " + NUM + r" and response target " + NUM
                + r" seconds\."),
     ("preset", "multiplier", "responseSeconds")),
    (re.compile(r"Jets: `" + WORD + r"`; confetti: `" + WORD + r"`; virtual sparks: `" + WORD + r"`\."),
     ("jets", "confetti", "sparks")),
)


def fail(msg: str) -> None:
    sys.exit("room_specs: " + msg)


def number(x) -> int | float:
    """A json or prose number by value: integral as int, else float; stops on a bool, a non-number or a non-finite."""
    if isinstance(x, bool) or not isinstance(x, (int, float, str)):
        raise TypeError("not a number: %r" % (x,))
    v = float(x)
    if not math.isfinite(v):
        raise ValueError("non-finite number: %r" % (x,))
    return int(v) if v.is_integer() else v


def field_label(record: str, key: str) -> str:
    return record + "." + key


# ---------------------------------------------------------------- RoomNames


UNION = re.compile(r"^export type (\w+) =((?:\s*\|?\s*\"[a-z_]+\")+)", re.MULTILINE)
UNION_VALUE = re.compile(r"\"([a-z_]+)\"")


def room_names() -> dict[str, set[str]]:
    """Each string union RoomNames.luau exports, by type name."""
    with open(ROOM_NAMES, encoding="utf-8") as f:
        text = f.read()
    unions = {m.group(1): set(UNION_VALUE.findall(m.group(2))) for m in UNION.finditer(text)}
    for _, _, _, _, union in FIELDS:
        if union is not None and not unions.get(union):
            fail("RoomNames.luau has no union " + union)
    return unions


# ---------------------------------------------------------------- the json and the prose


def json_rows() -> dict[str, dict[str, object]]:
    """Each preset's room fields by "record.key", in the json's order; stops on a missing value or a repeated id."""
    with open(PRESETS, encoding="utf-8") as f:
        library = json.load(f)
    rows: dict[str, dict[str, object]] = {}
    for preset in library["presets"]:
        sid = preset["id"]
        if sid in rows:
            fail("presets.json repeats scene " + sid)
        row = {}
        for record, key, section, json_key, union in FIELDS:
            value = preset[section][json_key]
            if value is None:
                fail("%s %s is missing in presets.json" % (sid, field_label(record, key)))
            row[field_label(record, key)] = value if union is not None else number(value)
        rows[sid] = row
    return rows


def prose_rows() -> dict[str, dict[str, object]]:
    """Each scene section's room fields by "record.key", from the prose catalogue; stops on a missing sentence."""
    with open(PROSE, encoding="utf-8") as f:
        text = f.read()
    start = text.find(CATALOGUE_HEADING)
    if start < 0:
        fail("the prose has no catalogue heading " + CATALOGUE_HEADING)
    catalogue = text[start + len(CATALOGUE_HEADING):]
    end = catalogue.find("\n## ")
    if end >= 0:
        catalogue = catalogue[:end]
    labels = {key: field_label(record, key) for record, key, _, _, _ in FIELDS}
    labels.update({field_label(record, key): field_label(record, key) for record, key, _, _, _ in FIELDS})
    rows: dict[str, dict[str, object]] = {}
    for section in re.split(r"^### ", catalogue, flags=re.MULTILINE)[1:]:
        sid = section.split("\n", 1)[0].strip().lower()
        row: dict[str, object] = {}
        for pattern, keys in PROSE_SENTENCES:
            m = pattern.search(section)
            if m is None:
                fail("the prose's %s has no sentence matching %r" % (sid, pattern.pattern))
            for k, value in zip(keys, m.groups()):
                label = labels[k]
                row[label] = value if re.fullmatch(WORD, value) else number(value)
        rows[sid] = row
    return rows


def check(rows: dict[str, dict[str, object]], prose: dict[str, dict[str, object]], unions: dict[str, set[str]]):
    problems = []
    if set(rows) != set(prose):
        problems.append("scenes differ: json only %r, prose only %r"
                        % (sorted(set(rows) - set(prose)), sorted(set(prose) - set(rows))))
    for sid, row in rows.items():
        for record, key, _, _, union in FIELDS:
            label = field_label(record, key)
            value = row[label]
            if union is not None and value not in unions[union]:
                problems.append("%s %s %r is not a RoomNames.%s" % (sid, label, value, union))
            if sid in prose and prose[sid][label] != value:
                problems.append("%s %s: json %r, prose %r" % (sid, label, value, prose[sid][label]))
    if problems:
        fail("the rows don't check:\n  " + "\n  ".join(problems))


# ---------------------------------------------------------------- Luau emitter (goldens.py's)


IDENT_OK = set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_")


def lua_string(s: str) -> str:
    out = ['"']
    for byte in s.encode("utf-8"):
        ch = chr(byte)
        if ch == "\\":
            out.append("\\\\")
        elif ch == '"':
            out.append('\\"')
        elif 0x20 <= byte < 0x7F:
            out.append(ch)
        else:
            out.append("\\x%02X" % byte)  # every other byte escaped, so the UTF-8 bytes are exact
    out.append('"')
    return "".join(out)


def lua_number(x) -> str:
    if isinstance(x, bool):
        raise TypeError("bool is not a number")
    if isinstance(x, int):
        return str(x)
    if not math.isfinite(x):
        raise ValueError("non-finite number in a fixture")
    return repr(float(x))


def key_text(k: str) -> str:
    if not k or not set(k) <= IDENT_OK or k[0].isdigit():
        raise ValueError("fixture keys are identifiers: %r" % (k,))
    return k


def inline(v) -> str:
    if v is None:
        raise ValueError("nil in a fixture")
    if isinstance(v, str):
        return lua_string(v)
    if isinstance(v, (int, float)):
        return lua_number(v)
    if isinstance(v, dict):
        return "{ " + ", ".join(key_text(k) + " = " + inline(x) for k, x in v.items()) + " }"
    raise TypeError("unsupported fixture value %r" % (v,))


def emit(v, depth: int, prefix: str, suffix: str) -> list[str]:
    """Lines for `prefix .. v .. suffix` at `depth` tabs: one line when it fits the column width, else expanded."""
    pad = "\t" * depth
    one = pad + prefix + inline(v) + suffix
    if depth * TAB_WIDTH + len(one) - depth <= COLUMN_WIDTH or not isinstance(v, dict) or not v:
        return [one]
    lines = [pad + prefix + "{"]
    for k, x in v.items():
        lines.extend(emit(x, depth + 1, key_text(k) + " = ", ","))
    lines.append(pad + "}" + suffix)
    return lines


def fixture_data(rows: dict[str, dict[str, object]]) -> dict:
    data = {}
    for sid, row in rows.items():
        out = {record: {} for record in RECORDS}
        for record, key, _, _, _ in FIELDS:
            out[record][key] = row[field_label(record, key)]
        data[sid] = out
    return data


HEADER = [
    "The scene catalogue's room rows (brief 41 item 19), keyed by scene preset id in the catalogue's order: each",
    "scene's laser, architecture, atmosphere and event row from archive/examples/presets.json (lasers, architecture,",
    "atmosphere and specials), checked against the prose catalogue (archive/docs/12) and RoomNames before writing.",
    "BASELINE has no row: it is the venue's own look.",
]


def main() -> None:
    unions = room_names()
    rows = json_rows()
    check(rows, prose_rows(), unions)
    lines = ["--!strict", "-- Generated by " + GENERATOR + "; never hand-edited."]
    lines += [("-- " + h).rstrip() for h in HEADER]
    lines += ['local RoomTypes = require("' + ROOM_TYPES_REQUIRE + '")']
    lines += ['local ShowTypes = require("' + SHOW_TYPES_REQUIRE + '")', ""]
    lines += emit(fixture_data(rows), 0, "local data: { [ShowTypes.SceneId]: RoomTypes.RoomRow } = ", "")
    lines += ["", "return table.freeze(data)", ""]
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))
    print("wrote", os.path.relpath(OUT, REPO), "(%d scenes)" % len(rows))


main()
