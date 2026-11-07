#!/usr/bin/env python3
"""The decoded diff of the Seoul plan: what really changed per section between two commits, so a change to the generated
SeoulPlan* pages can be reviewed. A page diff is mostly encoding noise (Strings are numbered by first use, rows by
position); this one compares decoded content. Read-only: it reads the pages with `git archive` into a temp folder and
runs no generator, checkout or worktree move.

    python3 studio/context/seoul_plan_diff.py <old-sha> <new-sha> [--section NAME] [--rows] [--chunks]

Loading: the `luau` CLI requires the commit's SeoulPlan and prints it as JSON (PLAN_DUMP), and seoul_rows.reader decodes
each section with the working tree's seoul_rows, so the encoded column order must match across the commits compared.

Row identity: a Parts row's geometry, finish, flags and decoded Meta, its model's path (the name chain) and content
(stream, attrs, tags, pivot, gates, up the chain), and its closures: the decoded PartNames, PartTags, PartAttrs, Lights,
Attachments, Emitters, Signs, Interiors and TabletPlaces rows on it, plus Beams and TabletSeats with their indices
resolved to content. A row's index is not identity, and rows compare as multisets.

What it reports per section
- rows removed / added: the multiset differences.
- same geometry: pairs of a removed and an added row with equal geometry and finish. "flags only" pairs differ in
  nothing else; "other" pairs differ in the id, path or closures. "not same geometry" is what remains, the count that
  compares with Studio's trial diff.
- chunks: a chunk is the highest model whose subtree holds at most Root.chunk plan parts (each commit's own Root), and a
  model over the cap that holds parts directly is a chunk of those parts. A chunk changed when a row removed or added
  lies in it, including one that vanished. "of N" counts the new commit's chunks holding parts and "parts in them" the
  new commit's parts, so a vanished chunk adds to the changed count but to neither of those. --chunks lists each changed
  chunk's name: the section and its model path, joined as SeoulTree.child joins them.
- lights: Lights rows compared by their fields and the host's geometry and finish, and again by their fields and the
  host's position alone, which is what Snapshot's light line carries.
- models: Models rows compared by path and content, which shows a change to a model holding no parts.
- every other section key that changed, named on a line saying rows don't cover it.
The output ends with LIMITS, what no plan diff can see.

API
    PlanStore(): decodes commits and holds them for its lifetime. plan(sha) -> the dumped plan; section(sha, name) ->
        Section; sections(sha) -> its section names; chunk_cap(sha) -> Root.chunk.
    decode_section(tables, chunk_cap) -> Section: rows (list of Row, in row order), models, lights, light_lines,
        chunk_of_path, chunk_parts.
    section_diff(old, new, old_tables, new_tables) -> SectionDiff, from two Sections and their encoded tables.
    plan_diff(store, old_sha, new_sha, section=None) -> PlanDiff: root_fields (changed Root fields) and sections
        ({name: SectionDiff}, None for a section with no change).
    render(diff, with_rows=False, with_chunks=False) -> the report's lines.
    chunk_name(section_name, path) -> a chunk's name, for a path in SectionDiff.changed_chunks.

The suite: python3 studio/context/tests/seoul_plan_diff_test.py
"""
from __future__ import annotations

import argparse
import io
import json
import os
import shutil
import subprocess
import sys
import tarfile
import tempfile
from collections import Counter
from dataclasses import dataclass
from typing import Any, NamedTuple, Optional

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import seoul_rows  # noqa: E402
from seoul_plan_luau import ROOT_KEY  # noqa: E402
from seoul_rows import (ENCODED_KEYS, KEY_ATTACHMENTS, KEY_BEAMS, KEY_EMITTERS, KEY_GATES, KEY_INTERIORS,  # noqa: E402
                        KEY_LIGHTS, KEY_META, KEY_MODELS, KEY_PART_ATTRS, KEY_PART_NAMES, KEY_PART_TAGS, KEY_PARTS,
                        KEY_SIGNS, KEY_STRINGS, KEY_TABLET_PLACES, KEY_TABLET_SEATS)

REPO = os.path.dirname(os.path.dirname(HERE))
PAGE_DIR = "studio/context"
PAGE_GLOB = ":(glob)" + PAGE_DIR + "/SeoulPlan*.luau"
DUMP_NAME = "plan_dump.luau"
CHUNK_NAME_JOIN = " > "  # as SeoulTree.child joins a readable path
ROOT_CHUNK = "chunk"  # Root's field holding the parts a chunk model holds at most
SUBPROCESS_TIMEOUT_S = 300
# A row key's closures that sit on the part their first column names, the rest of the row being content.
PART_KEYED = (KEY_PART_NAMES, KEY_PART_TAGS, KEY_PART_ATTRS, KEY_LIGHTS, KEY_ATTACHMENTS, KEY_EMITTERS, KEY_SIGNS,
              KEY_INTERIORS, KEY_TABLET_PLACES)
ROW_KEYS = frozenset(ENCODED_KEYS) | {KEY_STRINGS}
LIMITS = ("LIMITS: plan rows don't cover Facade's expansion in Luau (SeoulTowers), Kit values, constructors or "
          "SeoulProductionSound; a change there changes built output and shows nothing here")

# Prints the required SeoulPlan as JSON. It lives here, not as a file, since a .luau under studio/context syncs to the
# place. A whole number prints as an integer, as the reader's indices need, and any other as a round trip of the double.
PLAN_DUMP = r"""
local plan = require("./SeoulPlan")
local out = {}
local function text(s)
	return '"' .. s:gsub('[%c"\\]', function(c)
		return string.format("\\u%04x", string.byte(c))
	end) .. '"'
end
local function add(v)
	local kind = typeof(v)
	if kind == "number" then
		local whole = v == math.floor(v) and math.abs(v) < 1e15
		out[#out + 1] = string.format(if whole then "%d" else "%.17g", v)
	elseif kind == "string" then
		out[#out + 1] = text(v)
	elseif kind == "boolean" then
		out[#out + 1] = tostring(v)
	elseif kind == "table" then
		local count = 0
		for _ in v do
			count += 1
		end
		if count == #v then
			out[#out + 1] = "["
			for i, x in ipairs(v) do
				if i > 1 then
					out[#out + 1] = ","
				end
				add(x)
			end
			out[#out + 1] = "]"
		else
			out[#out + 1] = "{"
			local first = true
			for k, x in v do
				if not first then
					out[#out + 1] = ","
				end
				first = false
				out[#out + 1] = text(tostring(k)) .. ":"
				add(x)
			end
			out[#out + 1] = "}"
		end
	else
		error("seoul_plan_diff: a plan holds a " .. kind)
	end
end
add(plan)
print(table.concat(out))
"""


class PlanLoadError(Exception):
    """A commit's plan couldn't be read."""


class Row(NamedTuple):
    """A Parts row's identity."""

    geometry: tuple
    finish: str
    flags: str
    meta: tuple
    model_path: tuple
    model_content: str
    closures: tuple


@dataclass(frozen=True)
class Section:
    rows: list[Row]
    models: Counter  # (path, content) per Models row
    lights: Counter  # (a Lights row's fields, the host's geometry, its finish)
    light_lines: Counter  # (a Lights row's fields, the host's position)
    chunk_of_path: dict[tuple, tuple]  # a model's path -> its chunk's path
    chunk_parts: Counter  # a chunk's path -> the parts in it, chunks holding parts only


@dataclass(frozen=True)
class SectionDiff:
    removed: Counter
    added: Counter
    flags_only: int
    same_geometry_other: int
    chunks_changed: int
    changed_chunks: tuple[tuple, ...]  # their paths, sorted
    chunks_total: int
    chunk_parts: int
    lights_removed: int
    lights_added: int
    light_lines_removed: int
    light_lines_added: int
    models_removed: int
    models_added: int
    other_keys: tuple[str, ...]

    @property
    def rows_removed(self) -> int:
        return sum(self.removed.values())

    @property
    def rows_added(self) -> int:
        return sum(self.added.values())

    @property
    def not_same_geometry(self) -> tuple[int, int]:
        same = self.flags_only + self.same_geometry_other
        return self.rows_removed - same, self.rows_added - same


@dataclass(frozen=True)
class PlanDiff:
    old_sha: str
    new_sha: str
    root_fields: tuple[str, ...]
    sections: dict[str, Optional[SectionDiff]]


def _git(*args: str) -> bytes:
    done = subprocess.run(("git", *args), cwd=REPO, capture_output=True, timeout=SUBPROCESS_TIMEOUT_S)
    if done.returncode != 0:
        raise PlanLoadError("git %s: %s" % (" ".join(args), done.stderr.decode(errors="replace").strip()))
    return done.stdout


def _dump_plan(sha: str) -> dict[str, Any]:
    """The plan at sha, as PLAN_DUMP prints it."""
    if shutil.which("luau") is None:
        raise PlanLoadError("the luau CLI isn't on PATH")
    pages = _git("archive", sha, "--", PAGE_GLOB)
    with tempfile.TemporaryDirectory() as folder:
        with tarfile.open(fileobj=io.BytesIO(pages)) as tar:
            for member in tar.getmembers():
                source = tar.extractfile(member)
                if source is not None:
                    with open(os.path.join(folder, os.path.basename(member.name)), "wb") as page:
                        page.write(source.read())
        with open(os.path.join(folder, DUMP_NAME), "w", encoding="utf-8") as script:
            script.write(PLAN_DUMP)
        done = subprocess.run(("luau", DUMP_NAME), cwd=folder, capture_output=True, timeout=SUBPROCESS_TIMEOUT_S)
    if done.returncode != 0:
        raise PlanLoadError("luau on %s: %s" % (sha, done.stderr.decode(errors="replace").strip()))
    return json.loads(done.stdout)


def _gates(decoded: dict[str, list[list]], geometry: list[tuple]) -> dict[int, list[str]]:
    """Models index -> its gates, each carrier resolved to that part's geometry."""
    out: dict[int, list[str]] = {}
    for model, *fields, carrier, sound in decoded[KEY_GATES]:
        out.setdefault(model, []).append(repr((fields, geometry[carrier - 1], sound)))
    return out


def _resolve(models: list[list], gates: dict[int, list[str]]) -> tuple[list[tuple], list[str]]:
    """Each Models row's path and content up the chain, indexed as Models (index 0 the section's own model)."""
    paths: list[tuple] = [()]
    contents: list[str] = [""]
    for i, (name, parent, stream, attrs, tags, pivot_attr, pivot) in enumerate(models, 1):
        paths.append(paths[parent] + (name,))
        contents.append(repr((stream, sorted(attrs.items()), sorted(tags), pivot_attr, pivot,
                              sorted(gates.get(i, ())), contents[parent])))
    return paths, contents


def _chunks(models: list[list], paths: list[tuple], direct: Counter, cap: int) -> dict[tuple, tuple]:
    """model path -> chunk path. A parent's row comes before its children's, so one pass down settles the chunks."""
    subtree = [direct[i] for i in range(len(models) + 1)]
    for i in range(len(models), 0, -1):
        subtree[models[i - 1][1]] += subtree[i]
    chunk: list[Optional[tuple]] = [None] * (len(models) + 1)
    out = {paths[0]: paths[0]}
    for i in range(1, len(models) + 1):
        above = chunk[models[i - 1][1]]
        if above is not None:
            chunk[i] = above
        elif subtree[i] <= cap:
            chunk[i] = paths[i]
        out[paths[i]] = chunk[i] if chunk[i] is not None else paths[i]
    return out


def _closures(decoded: dict[str, list[list]], geometry: list[tuple]) -> dict[int, list[str]]:
    """Part index -> its closures, every index in them resolved to content."""
    out: dict[int, list[str]] = {}
    for key in PART_KEYED:
        for part, *fields in decoded[key]:
            out.setdefault(part, []).append(repr((key, fields)))
    attachments = decoded[KEY_ATTACHMENTS]
    for part0, att0, part1, att1, *fields in decoded[KEY_BEAMS]:
        beam = repr((KEY_BEAMS, geometry[part0 - 1], attachments[att0 - 1][1:], geometry[part1 - 1],
                     attachments[att1 - 1][1:], fields))
        for part in {part0, part1}:
            out.setdefault(part, []).append(beam)
    for place, seat, name in decoded[KEY_TABLET_SEATS]:
        out.setdefault(seat, []).append(repr((KEY_TABLET_SEATS, decoded[KEY_TABLET_PLACES][place - 1][1:], name)))
    return out


def decode_section(tables: dict[str, Any], chunk_cap: int) -> Section:
    """A section's encoded tables as identities, by seoul_rows.reader."""
    decoded = seoul_rows.reader({k: tables[k] for k in ROW_KEYS if k in tables}).decoded()
    parts, models = decoded[KEY_PARTS], decoded[KEY_MODELS]
    metas = decoded[KEY_META]
    geometry = [tuple(p[:-4]) for p in parts]  # a Parts row closes with finish, meta, flags and model
    finishes = [p[-4] for p in parts]
    paths, contents = _resolve(models, _gates(decoded, geometry))
    closures = _closures(decoded, geometry)
    rows = []
    direct: Counter = Counter()
    for i, (*_, finish, meta, flags, model) in enumerate(parts):
        direct[model] += 1
        rows.append(Row(geometry[i], finish, flags, tuple(metas[meta - 1]) if meta != 0 else (), paths[model],
                        contents[model], tuple(sorted(closures.get(i + 1, ())))))
    chunk_of_path = _chunks(models, paths, direct, chunk_cap)
    lights: Counter = Counter()
    light_lines: Counter = Counter()
    for part, *fields in decoded[KEY_LIGHTS]:
        _, cx, cy, cz, *_ = geometry[part - 1]
        lights[(tuple(fields), geometry[part - 1], finishes[part - 1])] += 1
        light_lines[(tuple(fields), (cx, cy, cz))] += 1
    return Section(rows=rows,
                   models=Counter((paths[i], contents[i]) for i in range(1, len(models) + 1)),
                   lights=lights,
                   light_lines=light_lines,
                   chunk_of_path=chunk_of_path,
                   chunk_parts=Counter(chunk_of_path[row.model_path] for row in rows))


def _same_geometry(removed: Counter, added: Counter) -> tuple[int, int]:
    """(flags only, other) of the removed and added rows paired by geometry and finish."""
    def paired(key: Any) -> int:
        old: Counter = Counter()
        new: Counter = Counter()
        for row, n in removed.items():
            old[key(row)] += n
        for row, n in added.items():
            new[key(row)] += n
        return sum((old & new).values())

    flags_only = paired(lambda row: row._replace(flags=""))
    return flags_only, paired(lambda row: (row.geometry, row.finish)) - flags_only


def section_diff(old: Section, new: Section, old_tables: dict[str, Any], new_tables: dict[str, Any]) -> SectionDiff:
    old_rows, new_rows = Counter(old.rows), Counter(new.rows)
    removed, added = old_rows - new_rows, new_rows - old_rows
    flags_only, other = _same_geometry(removed, added)
    changed = {old.chunk_of_path[row.model_path] for row in removed}
    changed |= {new.chunk_of_path[row.model_path] for row in added}
    return SectionDiff(
        removed=removed,
        added=added,
        flags_only=flags_only,
        same_geometry_other=other,
        chunks_changed=len(changed),
        changed_chunks=tuple(sorted(changed)),
        chunks_total=len(new.chunk_parts),
        chunk_parts=sum(new.chunk_parts[chunk] for chunk in changed),
        lights_removed=sum((old.lights - new.lights).values()),
        lights_added=sum((new.lights - old.lights).values()),
        light_lines_removed=sum((old.light_lines - new.light_lines).values()),
        light_lines_added=sum((new.light_lines - old.light_lines).values()),
        models_removed=sum((old.models - new.models).values()),
        models_added=sum((new.models - old.models).values()),
        other_keys=tuple(sorted(k for k in (old_tables.keys() | new_tables.keys()) - ROW_KEYS
                                if old_tables.get(k) != new_tables.get(k))))


class PlanStore:
    """Commits' plans and decoded sections, each read once for this store's lifetime."""

    def __init__(self) -> None:
        self._commits: dict[str, str] = {}
        self._plans: dict[str, dict[str, Any]] = {}
        self._sections: dict[tuple[str, str], Section] = {}

    def _commit(self, sha: str) -> str:
        if sha not in self._commits:
            self._commits[sha] = _git("rev-parse", "--verify", sha + "^{commit}").decode().strip()
        return self._commits[sha]

    def plan(self, sha: str) -> dict[str, Any]:
        full = self._commit(sha)
        if full not in self._plans:
            self._plans[full] = _dump_plan(full)
        return self._plans[full]

    def sections(self, sha: str) -> list[str]:
        return sorted(k for k in self.plan(sha) if k != ROOT_KEY)

    def chunk_cap(self, sha: str) -> int:
        return self.plan(sha)[ROOT_KEY][ROOT_CHUNK]

    def tables(self, sha: str, name: str) -> dict[str, Any]:
        """A section's encoded tables; an empty or absent section has none (an empty table dumps as a list)."""
        tables = self.plan(sha).get(name)
        return tables if isinstance(tables, dict) else {}

    def section(self, sha: str, name: str) -> Section:
        key = (self._commit(sha), name)
        if key not in self._sections:
            self._sections[key] = decode_section(self.tables(sha, name), self.chunk_cap(sha))
        return self._sections[key]


def plan_diff(store: PlanStore, old_sha: str, new_sha: str, section: Optional[str] = None) -> PlanDiff:
    names = sorted(set(store.sections(old_sha)) | set(store.sections(new_sha)))
    if section is not None:
        if section not in names:
            raise PlanLoadError("no section %s: the plans hold %s" % (section, ", ".join(names)))
        names = [section]
    old_root, new_root = store.plan(old_sha)[ROOT_KEY], store.plan(new_sha)[ROOT_KEY]
    diffs: dict[str, Optional[SectionDiff]] = {}
    for name in names:
        old_tables, new_tables = store.tables(old_sha, name), store.tables(new_sha, name)
        diffs[name] = None
        if old_tables != new_tables:
            diffs[name] = section_diff(store.section(old_sha, name), store.section(new_sha, name), old_tables,
                                       new_tables)
    fields = tuple(sorted(k for k in old_root.keys() | new_root.keys() if old_root.get(k) != new_root.get(k)))
    return PlanDiff(old_sha, new_sha, fields, diffs)


def _row_line(sign: str, row: Row) -> str:
    return "    %s %r finish=%s flags=%r meta=%r path=%s closures=%r" % (
        sign, row.geometry, row.finish, row.flags, row.meta, "/".join(row.model_path), row.closures)


def _changed_rows(diff: SectionDiff) -> list[str]:
    lines = []
    for sign, rows in (("-", diff.removed), ("+", diff.added)):
        lines += sorted(_row_line(sign, row) for row in rows.elements())
    return lines


def chunk_name(section_name: str, path: tuple) -> str:
    return CHUNK_NAME_JOIN.join((section_name,) + path)


def _section_lines(name: str, diff: Optional[SectionDiff], with_rows: bool, with_chunks: bool) -> list[str]:
    if diff is None:
        return [name + ": no change"]
    removed, added = diff.not_same_geometry
    lines = [
        name,
        "  rows removed / added: %d / %d" % (diff.rows_removed, diff.rows_added),
        "  same geometry, flags only / other: %d / %d" % (diff.flags_only, diff.same_geometry_other),
        "  not same geometry, removed / added: %d / %d" % (removed, added),
        "  chunks changed: %d of %d, %d parts in them" % (diff.chunks_changed, diff.chunks_total, diff.chunk_parts),
        "  lights removed / added: %d / %d (by host position, as Snapshot's light line: %d / %d)"
        % (diff.lights_removed, diff.lights_added, diff.light_lines_removed, diff.light_lines_added),
        "  models removed / added: %d / %d" % (diff.models_removed, diff.models_added),
    ]
    if len(diff.other_keys) > 0:
        lines.append("  changed, rows don't cover it: " + ", ".join(diff.other_keys))
    if with_chunks:
        lines += ["    chunk " + chunk_name(name, path) for path in diff.changed_chunks]
    if with_rows:
        lines += _changed_rows(diff)
    return lines


def render(diff: PlanDiff, with_rows: bool = False, with_chunks: bool = False) -> list[str]:
    lines = ["%s to %s" % (diff.old_sha, diff.new_sha)]
    if len(diff.root_fields) > 0:
        lines.append("%s changed: %s" % (ROOT_KEY, ", ".join(diff.root_fields)))
    for name, section in diff.sections.items():
        lines += _section_lines(name, section, with_rows, with_chunks)
    lines.append(LIMITS)
    return lines


def main() -> int:
    parser = argparse.ArgumentParser(description="The decoded diff of the Seoul plan between two commits.")
    parser.add_argument("old_sha")
    parser.add_argument("new_sha")
    parser.add_argument("--section", help="only this section")
    parser.add_argument("--rows", action="store_true", help="list the changed decoded rows")
    parser.add_argument("--chunks", action="store_true", help="list the changed chunks' names")
    args = parser.parse_args()
    try:
        diff = plan_diff(PlanStore(), args.old_sha, args.new_sha, args.section)
    except PlanLoadError as err:
        print("seoul_plan_diff: %s" % err, file=sys.stderr)
        return 2
    print("\n".join(render(diff, args.rows, args.chunks)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
