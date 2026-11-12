#!/usr/bin/env python3
"""The Below's structural locks (docs/ops/gates.md "Structural lock"; brief 60's lock pass, the director's call): every
part below the stadium is locked (seoul_rows.FLAG_STRUCTURAL, so Studio's viewport never selects it, while scripts still
move it), lights and planting included, because DalbitSeoul is generated: a hand edit is lost at the next regeneration,
and an unlocked part outlines the whole model on hover. Python 3, stdlib only.

What it owns
- The flag sets the fit-out modules write (each a set of seoul_rows.FLAGS letters, each locked):
  LOCKED (structure, fittings and props), DECOR_LOCKED (trim: no collision), TRIM_LOCKED (small trim: no collision, no
  shadow), LIT (a part that gives light: no collision, no shadow) and LIT_DECOR (a part that gives light and casts its
  shadow: no collision).
- The flag table: KIND_FLAGS, the flags a part of each kind carries at least, LOCKED for every kind (KIND_PART: a
  structure, fitting or prop; KIND_LIGHT: a lit finish or a light's host, an exit sign's glow too); required_flags.
- Writer, the section's one writer (seoul_below_fitout.build wraps ctx.rows() in it): every part every fit-out module
  writes passes its check (the "local check" of docs/ops/rules.md "Construction architecture"): a part without LOCKED
  raises ValueError at its write, naming its finish, its flags and the missing flags, and nothing is written. Every
  other attribute is the wrapped RowWriter's (seoul_rows), so the modules and the kit use it as one.

API
    required_flags(kind=KIND_PART) -> str: the flags a part of kind carries at least (above; ValueError on another kind)
    Writer(rows): rows a seoul_rows.RowWriter; .box/.wedge/.cyl/.ball/.member as the writer's, checked

The suite: python3 studio/context/tests/seoul_below_locks_test.py
"""
import os
import sys
from types import MappingProxyType

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from seoul_rows import FLAG_DECOR, FLAG_NO_SHADOW, FLAG_STRUCTURAL  # noqa: E402

LOCKED = FLAG_STRUCTURAL
DECOR_LOCKED = FLAG_DECOR + FLAG_STRUCTURAL
TRIM_LOCKED = FLAG_DECOR + FLAG_NO_SHADOW + FLAG_STRUCTURAL
LIT = FLAG_DECOR + FLAG_NO_SHADOW + FLAG_STRUCTURAL
LIT_DECOR = FLAG_DECOR + FLAG_STRUCTURAL

# The flag table: a part's kind -> the flags it carries at least.
KIND_PART, KIND_LIGHT = "part", "light"
KIND_FLAGS = MappingProxyType({KIND_PART: LOCKED, KIND_LIGHT: LOCKED})
FLAGS_ARG, FINISH_ARG = "flags", "finish"   # RowWriter's keyword arguments
NONE = ""


def required_flags(kind=KIND_PART):
    """The flags a part of kind carries at least (module docstring)."""
    if kind not in KIND_FLAGS:
        raise ValueError("seoul_below_locks.required_flags: unknown kind %r (KIND_FLAGS)" % (kind,))
    return KIND_FLAGS[kind]


class Writer:
    """The section's checked writer (module docstring)."""

    def __init__(self, rows):
        self._rows = rows

    def __getattr__(self, name):
        return getattr(self._rows, name)

    def _write(self, method, args, kwargs):
        finish, flags = kwargs[FINISH_ARG], kwargs.get(FLAGS_ARG, NONE)
        missing = "".join(f for f in required_flags() if f not in flags)
        if missing != NONE:
            raise ValueError("seoul_below_locks: a %s part in %s has flags %r, without %r (everything in DalbitSeoul "
                             "is locked, lights included: seoul_below_locks.required_flags, docs/ops/gates.md "
                             "\"Structural lock\")" % (method, finish, flags, missing))
        return getattr(self._rows, method)(*args, **kwargs)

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
