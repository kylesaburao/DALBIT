#!/usr/bin/env python3
"""The Seoul rows' finish keys resolved to their material and transparency, read from the sources the Luau builder
resolves them from (SeoulRowsRead's finishOf): "P:<entry>" Kit.Palette (KitPalette.luau), "F:<entry>" Context.Finish
(Context.luau) and "K:<table>.<entry>" Kit[table].Finish[entry] (Kit.luau), a "@<step>" tone changing only the colour.
Python 3, stdlib plus seoul_rows, seoul_below_luau's table readers and studio/gates/kit_source.py (Kit's text).

A swatch is { material, colour, Transparency?, Reflectance? }: its material the first item, an Enum.Material name
(`M.<name>`, or `Kit.Palette.<entry>[1]`, that entry's), its transparency the Transparency field (0 when absent; a literal, or `Kit.Palette.<entry>.Transparency`). An
entry may name another swatch (`Kit.Palette.<entry>`, `Kit.Finish.<entry>`).

API
    Finishes(kit=None, context=None): kit Kit's text (kit_source.kit_text()), context Context.luau's text
    .swatch(key) -> (material, transparency); .opaque(key) -> bool: transparency 0 and a material neither
        see-through (SEE_THROUGH) nor self-lit (SELF_LIT), so a part of it hides what lies inside it.
    Each raises ValueError on a key it can't resolve.

The suite: python3 studio/context/tests/seoul_rows_compact_test.py
"""
from __future__ import annotations

import os
import re
import sys
from typing import Optional

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(REPO, "studio", "gates"))
sys.path.insert(0, HERE)
from kit_source import kit_text  # noqa: E402
import seoul_below_luau as LV  # noqa: E402
import seoul_rows as SR  # noqa: E402

CONTEXT_PATH = os.path.join(HERE, "Context.luau")
PALETTE_HEADER = r"^local Palette\b[^\n=]*=\s*\{"
CONTEXT_FINISH_HEADER = r"^Context\.Finish\s*=\s*\{"
KIT_FINISH_HEADER = r"^Kit\.Finish\s*=\s*\{"
KIT_TABLE_HEADER = r"^Kit\.%s\s*=\s*\{"
KIT_FINISH_LINE = r"^Kit\.Finish\.%s\s*=\s*(.+)$"
FINISH_TABLE = "Finish"           # Kit[table]'s finish table (SeoulNames.Rows' FinishTable)
TRANSPARENCY = "Transparency"
FIELD_REFERENCE = re.compile(r"^Kit\.Palette\.(\w+)\.Transparency$")   # a field naming a palette swatch's value
MATERIAL = re.compile(r"^M\.(\w+)$")                              # local M = Enum.Material
REFERENCE = re.compile(r"^Kit\.(Palette|Finish)\.(\w+)(\[1\])?$")  # another swatch, or its material
PALETTE_TABLE = "Palette"              # a REFERENCE into Kit.Palette (else Kit.Finish)
SEE_THROUGH = ("Glass", "ForceField")   # Enum.Material names that show what lies behind
SELF_LIT = ("Neon",)
MAX_DEPTH = 8                           # references followed per key


def _fail(why: str) -> None:
    raise ValueError("seoul_rows_finish: " + why)


class Finishes:
    """The finish keys' swatches (the module's docstring)."""

    def __init__(self, kit: Optional[str] = None, context: Optional[str] = None):
        kit = LV.strip_comments(kit_text() if kit is None else kit)
        context = LV.strip_comments(LV.read_text(CONTEXT_PATH) if context is None else context)
        self._kit = kit
        self._palette = LV.luau_fields(LV.luau_block(kit, PALETTE_HEADER))
        self._kit_finish = LV.luau_fields(LV.luau_block(kit, KIT_FINISH_HEADER))
        self._context = LV.luau_fields(LV.luau_block(context, CONTEXT_FINISH_HEADER))
        self._cache: dict = {}

    def _kit_entry(self, table: str, entry: str) -> str:
        block = LV.luau_fields(LV.luau_block(self._kit, KIT_TABLE_HEADER % re.escape(table)))
        if FINISH_TABLE not in block:
            _fail("Kit.%s has no %s table" % (table, FINISH_TABLE))
        fields = LV.luau_fields(block[FINISH_TABLE])
        if entry not in fields:
            _fail("no Kit.%s.%s.%s" % (table, FINISH_TABLE, entry))
        return fields[entry]

    def _finish_entry(self, entry: str) -> str:
        found = re.findall(KIT_FINISH_LINE % re.escape(entry), self._kit, re.M)
        if len(found) > 0:
            return found[-1].strip()
        if entry not in self._kit_finish:
            _fail("no Kit.Finish.%s" % entry)
        return self._kit_finish[entry]

    def _source(self, key: str) -> str:
        """The swatch source text a finish key (tone removed) names."""
        if key.startswith(SR.FINISH_PALETTE):
            fields, entry = self._palette, key[len(SR.FINISH_PALETTE):]
        elif key.startswith(SR.FINISH_CONTEXT):
            fields, entry = self._context, key[len(SR.FINISH_CONTEXT):]
        elif key.startswith(SR.FINISH_KIT):
            table, _, entry = key[len(SR.FINISH_KIT):].partition(SR.FINISH_KIT_SEP)
            return self._kit_entry(table, entry)
        else:
            _fail("%r isn't a finish key" % key)
        if entry not in fields:
            _fail("%r names no entry" % key)
        return fields[entry]

    def _resolve(self, src: str, depth: int) -> tuple:
        if depth > MAX_DEPTH:
            _fail("%r references too deep" % src)
        src = src.strip().rstrip(",").strip()
        ref = REFERENCE.match(src)
        if ref is not None:
            table, entry, material_only = ref.groups()
            target = self._palette.get(entry) if table == PALETTE_TABLE else self._finish_entry(entry)
            if target is None:
                _fail("no Kit.%s.%s" % (table, entry))
            material, transparency = self._resolve(target, depth + 1)
            return (material, 0.0) if material_only is not None else (material, transparency)
        if not src.startswith("{"):
            _fail("%r isn't a swatch" % src)
        first = src[1:].split(",", 1)[0].strip()
        found = MATERIAL.match(first)
        material = found.group(1) if found is not None else self._resolve(first, depth + 1)[0]
        fields = LV.luau_fields(src)
        transparency = self._number(fields[TRANSPARENCY], depth) if TRANSPARENCY in fields else 0.0
        return material, transparency

    def _number(self, text: str, depth: int) -> float:
        """A swatch field's number: a literal, or another swatch's Transparency named as Kit.Palette.<entry>.Transparency
        (one value with one home: a finish taking the house glass's transparency)."""
        text = text.strip()
        ref = FIELD_REFERENCE.match(text)
        if ref is None:
            return float(text)
        entry = ref.group(1)
        target = self._palette.get(entry)
        if target is None:
            _fail("no Kit.%s.%s" % (PALETTE_TABLE, entry))
        return self._resolve(target, depth + 1)[1]

    def swatch(self, key: str) -> tuple:
        """(material name, transparency) of a finish key."""
        if key not in self._cache:
            if not SR.is_finish(key):
                _fail("%r isn't a finish key" % key)
            base = key.partition(SR.FINISH_TONE_SEP)[0]
            self._cache[key] = self._resolve(self._source(base), 0)
        return self._cache[key]

    def opaque(self, key: str) -> bool:
        material, transparency = self.swatch(key)
        return transparency == 0 and material not in SEE_THROUGH and material not in SELF_LIT
