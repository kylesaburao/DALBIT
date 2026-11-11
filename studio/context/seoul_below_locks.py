#!/usr/bin/env python3
"""The Below's structural locks (docs/ops/gates.md "Structural lock"; brief 60's lock pass, the director's call): every
part below the stadium is locked (seoul_rows.FLAG_STRUCTURAL, so Studio's viewport never selects it, while scripts still
move it), except the editable finishes: the parts that give light and planting. Python 3, stdlib only.

What it owns
- The flag sets the fit-out modules write (each a set of seoul_rows.FLAGS letters):
  LOCKED (structure, fittings and props), DECOR_LOCKED (trim: no collision, locked), TRIM_LOCKED (small trim: no
  collision, no shadow, locked), LIT (a part that gives light: no collision, no shadow, editable) and LIT_DECOR (a part
  that gives light and casts its shadow: no collision, editable).
- The flag table: required_flags(finish, carries_light). A part's required flags are LOCKED, or none when its finish is
  one of EDITABLE_FINISHES (LIT_ENTRIES, the Neon Kit.Palette entries: lines, lenses and exit signs that glow;
  PLANTING_ENTRIES: lawn, bark and foliage) or it carries a light or emitter (a screen's Panel light, a lens's spot).
  A sign plate's lettering is a SurfaceGui, not light, so a plate is locked; a sign that glows is ExitGreen.
- Writer, the section's one writer (seoul_below_fitout.build wraps ctx.rows() in it): every part every fit-out module
  writes passes its check (the "local check" of docs/ops/rules.md "Construction architecture"):
  - a part that is neither locked nor in an editable finish is held as a light host until its light or emitter is
    written; close() raises ValueError naming those still held (index, finish and flags), since a part
    without its required flags and without a light would stay selectable;
  - a light or emitter on a locked part raises ValueError at once (a part that gives light stays editable).
  Every other attribute is the wrapped RowWriter's (seoul_rows), so the modules and the kit use it as one.

API
    required_flags(finish, carries_light=False) -> str: the flags a part carries at least (above)
    is_editable(finish) -> bool: whether finish (any tone suffix ignored) is one of EDITABLE_FINISHES
    Writer(rows): rows a seoul_rows.RowWriter; .box/.wedge/.cyl/.ball/.member as the writer's, checked; .light and
        .emitter as the writer's, refused on a locked part; .held() -> {part: (finish, flags)}; .close()

The suite: python3 studio/context/tests/seoul_below_locks_test.py
"""
import os
import sys
from types import MappingProxyType

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from seoul_rows import (  # noqa: E402
    FINISH_PALETTE, FINISH_TONE_SEP, FLAG_DECOR, FLAG_NO_SHADOW, FLAG_STRUCTURAL,
)

LOCKED = FLAG_STRUCTURAL
DECOR_LOCKED = FLAG_DECOR + FLAG_STRUCTURAL
TRIM_LOCKED = FLAG_DECOR + FLAG_NO_SHADOW + FLAG_STRUCTURAL
LIT = FLAG_DECOR + FLAG_NO_SHADOW
LIT_DECOR = FLAG_DECOR
NONE = ""

# The Neon Kit.Palette entries (studio/services/ReplicatedStorage/DalbitShared/KitPalette.luau) and the planting ones.
LIT_ENTRIES = ("Glow", "Ember", "LedWhite", "ExitGreen", "BlueLed", "LaserRed", "UvViolet")
PLANTING_ENTRIES = ("Lawn", "Bark", "Foliage")
EDITABLE_FINISHES = frozenset(FINISH_PALETTE + e for e in LIT_ENTRIES + PLANTING_ENTRIES)

# The flag table: a part's kind -> the flags it carries at least.
KIND_PART, KIND_EDITABLE, KIND_LIGHT_HOST = "part", "editable", "light host"
KIND_FLAGS = MappingProxyType({KIND_PART: LOCKED, KIND_EDITABLE: NONE, KIND_LIGHT_HOST: NONE})
FLAGS_ARG, FINISH_ARG = "flags", "finish"   # RowWriter's keyword arguments


def is_editable(finish):
    """Whether finish, its tone suffix ignored, is one of EDITABLE_FINISHES."""
    return finish.split(FINISH_TONE_SEP, 1)[0] in EDITABLE_FINISHES


def required_flags(finish, carries_light=False):
    """The flags a part in finish carries at least (module docstring)."""
    if carries_light:
        return KIND_FLAGS[KIND_LIGHT_HOST]
    return KIND_FLAGS[KIND_EDITABLE if is_editable(finish) else KIND_PART]


def _missing(finish, flags, carries_light=False):
    return "".join(f for f in required_flags(finish, carries_light) if f not in flags)


class Writer:
    """The section's checked writer (module docstring)."""

    def __init__(self, rows):
        self._rows = rows
        self._held = {}     # part -> (finish, flags): unlocked, not editable, waiting for its light
        self._locked = set()

    def __getattr__(self, name):
        return getattr(self._rows, name)

    def _write(self, method, args, kwargs):
        finish, flags = kwargs[FINISH_ARG], kwargs.get(FLAGS_ARG, NONE)
        part = getattr(self._rows, method)(*args, **kwargs)
        if LOCKED in flags:
            self._locked.add(part)
        elif _missing(finish, flags) != NONE:
            self._held[part] = (finish, flags)
        return part

    def box(self, *args, **kwargs):
        return self._write("box", args, kwargs)

    def wedge(self, *args, **kwargs):
        return self._write("wedge", args, kwargs)

    def cyl(self, *args, **kwargs):
        return self._write("cyl", args, kwargs)

    def ball(self, *args, **kwargs):
        return self._write("ball", args, kwargs)

    def member(self, *args, **kwargs):
        return self._write("member", args, kwargs)

    def _host(self, part, what):
        if part in self._locked:
            raise ValueError("seoul_below_locks: a %s on part %d, which is locked (%r): a part that gives light stays "
                             "editable (docs/ops/gates.md \"Structural lock\")" % (what, part, LOCKED))
        self._held.pop(part, None)

    def light(self, part, *args, **kwargs):
        self._host(part, "light")
        return self._rows.light(part, *args, **kwargs)

    def emitter(self, part, *args, **kwargs):
        self._host(part, "emitter")
        return self._rows.emitter(part, *args, **kwargs)

    def held(self):
        """{part: (finish, flags)}: the parts written without their required flags and not yet given a light."""
        return dict(self._held)

    def close(self):
        """Raises ValueError naming every part still held (module docstring)."""
        if len(self._held) > 0:
            first = sorted(self._held.items())[:6]
            raise ValueError("seoul_below_locks: %d parts have neither %r nor an editable finish nor a light (first: "
                             "%s; seoul_below_locks.required_flags, docs/ops/gates.md \"Structural lock\")"
                             % (len(self._held), LOCKED, ", ".join("%d %s %r" % (p, f, fl) for p, (f, fl) in first)))
