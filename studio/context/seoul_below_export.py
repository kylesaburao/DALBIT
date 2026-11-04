#!/usr/bin/env python3
"""Seoul 2100 (brief 42), s5's Below section: the written shape of the Below table's layout records.

luau-lsp types a list literal by its first element: a later element missing one of its keys, or giving one another
type, is a type error in the generated SeoulPlanBelow.luau. So every record a list holds is written with the same keys
and the same value types. The layout and the fit-out work on the records as seoul_below_layout makes them (optional
keys absent); section() writes `uniform(table)` and checks() reads it back through `records(table)`, its exact inverse,
so no reader in Python sees the written shape.

API (pure: dicts and lists in, new dicts and lists out; the input is never changed)
    uniform(table) -> dict     the table with its Rooms, Stairs, Lifts, Risers and Dock records in the written shape
    records(table) -> dict     the inverse: uniform(t) read back to t's records (records(uniform(t)) == t)
Either raises ValueError on a record the other could not read back (a sentinel value given as a real one, an optional
list given empty, a stop's lobby that is not its Rooms record).

The written shape (the keys not named here are as the records'):
    Room (Rooms[], Risers[].vestibule, Dock.hall): every door carries `kind` (NO_KIND: a house door) and `height`
        (NO_HEIGHT: its kind's own height, the house door's opening or a lift's landing)
    Stair: `well` and `core` each a list of none or one record; `head` (seoul_below_stair's KEY_HEAD) a list of none
        or one number; `arc` a list (empty: none); the well's `beside`, `openings`, `crown` and
        `spine` lists (empty: none)
    Lift: `top_z` a list of none or one number; each stop's `lobby` its Room's name in Rooms (NO_LOBBY: none),
        `staff` a list (empty: none, else x, y, z) and `landing` (seoul_below_lifts' LANDING) a list of none or one
        path
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))   # the sibling seoul_below_* modules
from seoul_below_lifts import LANDING  # noqa: E402 (an enclosed stop's landing path)
from seoul_below_stair import CROWN, KEY_HEAD, SPINE  # noqa: E402 (a well's crown and spine; a stair's head)

ROOMS, STAIRS, LIFTS, RISERS, DOCK = "Rooms", "Stairs", "Lifts", "Risers", "Dock"
VESTIBULE, HALL, NAME, DOORS = "vestibule", "hall", "name", "doors"
KIND, HEIGHT = "kind", "height"
WELL, CORE, ARC, BESIDE, OPENINGS = "well", "core", "arc", "beside", "openings"
TOP_Z, STOPS, LOBBY, STAFF = "top_z", "stops", "lobby", "staff"

NO_KIND = ""       # a door's kind when it has none: a house door (seoul_below_kit's room wall)
NO_HEIGHT = 0      # a door's height when it gives none: its kind's own (no door is 0 high)
NO_LOBBY = ""      # a stop's lobby when it has none (no Room is unnamed)

STAIR_OPTIONAL_RECORDS = (WELL, CORE)   # a stair's records written as a list of none or one
STAIR_OPTIONAL_VALUES = (KEY_HEAD,)     # a stair's values written as a list of none or one
STAIR_OPTIONAL_LISTS = (ARC,)           # a stair's lists written empty when absent
WELL_OPTIONAL_LISTS = (BESIDE, OPENINGS, CROWN, SPINE)
LIFT_OPTIONAL_VALUES = (TOP_Z,)         # a lift's values written as a list of none or one
STOP_OPTIONAL_LISTS = (STAFF,)
STOP_OPTIONAL_VALUES = (LANDING,)       # a stop's values written as a list of none or one


def _fail(what, why):
    raise ValueError(f"seoul_below_export: {what}: {why}")


# ----------------------------------------------------------------------------------------------- one key's two shapes
def _present_list(rec, key, what):
    """rec[key] as written: the list, or an empty one when absent (an absent list is never written empty)."""
    if key not in rec:
        return []
    if not rec[key]:
        _fail(what, f"{key} is given empty, which reads back as absent")
    return list(rec[key])


def _absent_list(rec, key):
    """Pops a written list back: absent when empty."""
    if not rec[key]:
        del rec[key]


def _one_or_none(rec, key):
    return [rec[key]] if key in rec else []


def _back_one(rec, key, what):
    vals = rec[key]
    if len(vals) > 1:
        _fail(what, f"{key} has {len(vals)} entries, not none or one")
    if vals:
        rec[key] = vals[0]
    else:
        del rec[key]


def _sentinel(rec, key, none, what):
    """rec[key] as written: its value, or `none` when absent (a real value never equals `none`)."""
    if key not in rec:
        return none
    if rec[key] == none:
        _fail(what, f"{key} is {rec[key]!r}, the value that reads back as absent")
    return rec[key]


def _back_sentinel(rec, key, none):
    if rec[key] == none:
        del rec[key]


# ------------------------------------------------------------------------------------------------------- the records
def _room(r):
    out = dict(r)
    what = f"room {r[NAME]}"
    out[DOORS] = [dict(d, **{KIND: _sentinel(d, KIND, NO_KIND, what), HEIGHT: _sentinel(d, HEIGHT, NO_HEIGHT, what)})
                  for d in r[DOORS]]
    return out


def _room_back(r):
    out = dict(r)
    doors = []
    for d in r[DOORS]:
        d = dict(d)
        _back_sentinel(d, KIND, NO_KIND)
        _back_sentinel(d, HEIGHT, NO_HEIGHT)
        doors.append(d)
    out[DOORS] = doors
    return out


def _stair(st):
    out = dict(st)
    what = f"stair {st[NAME]}"
    if WELL in st:
        well = dict(st[WELL])
        for key in WELL_OPTIONAL_LISTS:
            well[key] = _present_list(st[WELL], key, what)
        out[WELL] = well
    for key in STAIR_OPTIONAL_RECORDS + STAIR_OPTIONAL_VALUES:
        out[key] = _one_or_none(out, key)
    for key in STAIR_OPTIONAL_LISTS:
        out[key] = _present_list(st, key, what)
    return out


def _stair_back(st):
    out = dict(st)
    what = f"stair {st[NAME]}"
    for key in STAIR_OPTIONAL_LISTS:
        _absent_list(out, key)
    for key in STAIR_OPTIONAL_RECORDS + STAIR_OPTIONAL_VALUES:
        _back_one(out, key, what)
    if WELL in out:
        well = dict(out[WELL])
        for key in WELL_OPTIONAL_LISTS:
            _absent_list(well, key)
        out[WELL] = well
    return out


def _lift(lf, rooms):
    out = dict(lf)
    what = f"lift {lf['id']}"
    for key in LIFT_OPTIONAL_VALUES:
        out[key] = _one_or_none(lf, key)
    stops = []
    for s in lf[STOPS]:
        stop = dict(s)
        if LOBBY in s:
            name = s[LOBBY][NAME]
            if name == NO_LOBBY or rooms.get(name) != s[LOBBY]:
                _fail(what, f"stop {s['key']}'s lobby {name!r} is not its record in {ROOMS}")
            stop[LOBBY] = name
        else:
            stop[LOBBY] = NO_LOBBY
        for key in STOP_OPTIONAL_LISTS:
            stop[key] = _present_list(s, key, what)
        for key in STOP_OPTIONAL_VALUES:
            stop[key] = _one_or_none(s, key)
        stops.append(stop)
    out[STOPS] = stops
    return out


def _lift_back(lf, rooms):
    out = dict(lf)
    what = f"lift {lf['id']}"
    for key in LIFT_OPTIONAL_VALUES:
        _back_one(out, key, what)
    stops = []
    for s in lf[STOPS]:
        stop = dict(s)
        if stop[LOBBY] == NO_LOBBY:
            del stop[LOBBY]
        elif stop[LOBBY] in rooms:
            stop[LOBBY] = rooms[stop[LOBBY]]
        else:
            _fail(what, f"stop {s['key']}'s lobby {stop[LOBBY]!r} is not in {ROOMS}")
        for key in STOP_OPTIONAL_LISTS:
            _absent_list(stop, key)
        for key in STOP_OPTIONAL_VALUES:
            _back_one(stop, key, what)
        stops.append(stop)
    out[STOPS] = stops
    return out


# --------------------------------------------------------------------------------------------------------- the table
def _convert(table, room, stair, lift):
    out = dict(table)
    if ROOMS in table:
        out[ROOMS] = [room(r) for r in table[ROOMS]]
    if STAIRS in table:
        out[STAIRS] = [stair(st) for st in table[STAIRS]]
    if RISERS in table:
        out[RISERS] = [dict(rz, **{VESTIBULE: room(rz[VESTIBULE])}) for rz in table[RISERS]]
    if DOCK in table:
        out[DOCK] = dict(table[DOCK], **{HALL: room(table[DOCK][HALL])})
    if LIFTS in table:
        out[LIFTS] = [lift(lf) for lf in table[LIFTS]]
    return out


def uniform(table):
    """The table in the written shape (module docstring)."""
    rooms = {r[NAME]: r for r in table.get(ROOMS, ())}
    return _convert(table, _room, _stair, lambda lf: _lift(lf, rooms))


def records(table):
    """uniform's inverse: the written table read back to the records (each stop's lobby the Rooms record itself)."""
    out = _convert(table, _room_back, _stair_back, lambda lf: lf)
    rooms = {r[NAME]: r for r in out.get(ROOMS, ())}
    if LIFTS in out:
        out[LIFTS] = [_lift_back(lf, rooms) for lf in out[LIFTS]]
    return out
