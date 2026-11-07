#!/usr/bin/env python3
"""Seoul part rows, the Python side: the writer every Seoul section generator (seoul_<area>.py) uses to emit its
geometry as the shared row tables (docs/detail-notes/seoul/rows.md, the schema), and the transform that tells a
section exactly where the Luau builder (SeoulRows.build) puts each part. Pure Python 3, stdlib only.

What it owns
- The key names (KEY_*), the encoded column order (COLUMNS) and the decoded one (FIELDS), the shape names (SHAPE_*),
  the part flag letters (FLAG_*), the stream modes (STREAM_*), the finish prefixes (FINISH_*), the light, sign and
  emitter kinds, the attribute kinds (ATTR_KIND_*), the lit strips' show attribute names (ATTR_SHOW_DOMAIN,
  ATTR_SHOW_SAMPLE, mirrors of SeoulNames.Attr) and the stadium's venue id (VENUE_ID, a Kit.ShowVenues key, as data):
  one definition each, imported by the core and the sections. The show rig's and fixture runs' tags and attributes
  are VenueNames' alone, applied by each section's Luau constructor through SeoulShow; a plan carries only the run ids
  and the venue id.
- `is_finish(key)`: whether a string is a finish key (FINISH_*).
- `RowWriter` (alias `Rows`), the writer. The plan core hands one out as `ctx.rows()`; it needs no ctx. Every index
  it returns is 1-based into its own key's list; 0 means none (a part's model or a model's parent 0 is the section's
  own model). Numbers are stored as given; the core's emitter rounds. Every method checks its indices refer to rows
  already written and raises ValueError otherwise.
- `corners(row)` and `bounds(rows)`: plan-space geometry by the builder's own composition (a cyl or ball by the
  corners of its bounding box).
- `reader(tables)` -> `RowReader`: the decoder of tables()' output, for a section's checks, which receive only the
  encoded tables.
- `scope_rows(models, parts, within=0, except_models=())`: the 1-based rows of decoded Parts in or under Models index
  within (0 the whole section), but those in or under except_models. `unlocked_rows(...)`, the same arguments: those
  rows without FLAG_STRUCTURAL, for a section's lock check.

The encoding (tables()' output, rows.md "Encoding"): every row of every key is a flat list of numbers, so the generated
SeoulPlan's literals type as { { number } } under luau-lsp. Each string cell is a 1-based index into the table set's
one `Strings` list (de-duplicated, in first-use order; 0 is the empty string: an optional face, colour, flags or
pivotAttr left out); each boolean is 0 or 1 (BOOL_FALSE, BOOL_TRUE). A Models row is {name, parent, stream, pivotAttr,
then the pivot's x, y, z, yaw, pitch, roll} (zeros with pivotAttr 0); its attrs go to `ModelAttrs` {model, name, kind,
value} and its tags to `ModelTags` {model, tag}; `PartAttrs` is {part, name, kind, value} likewise, kind
ATTR_KIND_NUMBER (value the number), ATTR_KIND_STRING (value a Strings index) or ATTR_KIND_BOOLEAN (value 0 or 1).
STRING_COLUMNS and BOOL_COLUMNS name the string and boolean columns of each key; OPTIONAL_STRING_COLUMNS those string
columns that may be NO_STRING.

API (RowWriter)
    model(name, parent=0, stream=STREAM_ATOMIC, attrs=None, tags=None, pivot_attr="", pivot=None) -> Models index
    meta(source_id, group, component, placement) -> Meta index (the same tuple returns the same index)
    box / wedge / cyl / ball(cx, cy, cz, sx, sy, sz, yaw=0.0, pitch=0.0, roll=0.0, *, finish, meta=0, flags="", model)
        -> Parts index; sizes positive and finite, finish "P:<Kit.Palette entry>", "F:<Context.Finish entry>" or
        "K:<Kit table>.<entry>" (Kit[table].Finish[entry]), any of them optionally "@<signed integer>" (the colour
        toned by Kit.tone that many steps), flags letters from FLAGS (no repeats)
    member(ax, ay, az, bx, by, bz, w, h, *, shape=SHAPE_BOX, finish, meta=0, flags="", model) -> Parts index: a part
        from plan point a to b, |b - a| long on local +X, w across (sy), h up (sz), yaw and pitch from a -> b, roll 0
        (a plumb member yaw 0, pitch +-90); a zero length raises ValueError
    name(part, name); tag(part, tag); attr(part, name, value) -> their row index
    light(part, cls, face, rng, angle, brightness, colour, shadows=False, enabled=True)
        (a "kit:<Kit.Light kind>" class may give colour "")
    attach(part, name, ox, oy, oz) -> Attachments index (Beams name it)
    beam(part0, att0, part1, att1, width0, width1, emission, segments, face_camera, enabled, colour, transparency)
        (transparency 0..1, required: Python can't read Kit, so a section passes Kit.Detail's BEAM_T as Club's head
        beams use it, or its own beam's value)
    gate(model, hx, hy, hz, width, cx, cy, open_yaw, carrier, sound)
    emitter(part, kind=EMITTER_HAZE, enabled=True)
    sign(part, face, text, font, colour, style=SIGN_PLATE) (no middle dot in text)
    interior(part, entry); tablet_place(part, place, key, name, tablet=True) -> TabletPlaces index;
    tablet_seat(list_, seat, name) (seat a Parts index flagged FLAG_SEAT)
    structural_all(within=0, except_models=()) -> rows newly flagged: FLAG_STRUCTURAL on every part written so far in
        or under Models index within (0 the whole section), but those in or under except_models; a section's closing
        pass. Only the lock changes: a decor row keeps its no collide, as the builder finishes a part before locking it
    count() -> parts written; parts_in(model) -> parts written into that Models index itself (its chunk);
    part(index) -> its Parts row (decoded: shape, finish and flags as strings); corners(index); bounds()
    decoded() -> {key: [row, ...]} every key's rows as written, in FIELDS[key] order (a Models row's attrs a dict,
        tags a list, pivot a 6-list or [])
    tables() -> the encoded table set: {key: [row, ...]} with only the non-empty keys, each row a flat list of numbers
        in COLUMNS[key] order, and Strings (when any string is used)

API (RowReader, from reader(tables))
    count(); part(index); corners(index); bounds(); decoded(): as RowWriter's, decoded from the tables
    meta(index) -> {source_id, group, component, placement}
    model(index) -> {name, parent, stream, attrs, tags, pivot_attr, pivot} (attrs and tags reassembled)
    It raises ValueError on a cell that isn't a number, a string index that names no string, a boolean that isn't 0 or
    1, an attribute kind that isn't ATTR_KIND_*, or a ModelAttrs or ModelTags row whose model names no Models row.

The exact transform (rows.md "The exact transform"; Luau and Python alike)
    Size = Vector3.new(sx, sz, sy); CFrame = CFrame.new(Kit.world(cx, cy, Root.z + cz)) * Kit.yaw(yaw)
        * CFrame.Angles(0, 0, rad(pitch)) * CFrame.Angles(rad(roll), 0, 0)
    Kit.world maps plan (x, y, z) to world (x, z, -y). A local point (lx, ly, lz), with lx along sx, ly along sz
    (vertical) and lz along sy, is turned by roll (about local X), then pitch (about Z), then yaw (about Y), with
    Roblox's right-handed matrices, then moved to world (cx, cz, -cy) and read back as plan (wx, -wz, wy). So yaw 90
    sends local +X to plan +y, pitch 90 lifts the local +X end to plan +z, and roll 90 tips local +Y (up) toward
    local +Z, which is plan -y before yaw. A WedgePart's full-height face is at local +Z (plan -y before yaw), its
    slope falling to the bottom edge at local -Z. Plan z here is the row's own z (above the street); Root.z is the
    core's.

Example (a section)
    from seoul_rows import FINISH_PALETTE, FLAG_DECOR, FLAG_STRUCTURAL, STREAM_PERSISTENT
    rows = ctx.rows()
    deck = rows.model("Deck", stream=STREAM_PERSISTENT)
    m = rows.meta("seoul.deck.slab.001", "deck", "slab", "deck")
    slab = rows.box(0, 0, -2, 40, 30, 4, finish=FINISH_PALETTE + "Concrete", meta=m, flags=FLAG_STRUCTURAL,
                    model=deck)
    rail = rows.wedge(0, 15, 0.5, 40, 1, 1, 180, finish=FINISH_PALETTE + "Steel", flags=FLAG_DECOR, model=deck)
    rows.tag(rail, "SeoulRail")
    x0, y0, z0, x1, y1, z1 = rows.bounds()
    section = rows.tables()

The suite: python3 studio/context/tests/seoul_rows_test.py
"""
import math
import re

# The table keys, as the Luau builder reads them.
KEY_MODELS = "Models"
KEY_PARTS = "Parts"
KEY_META = "Meta"
KEY_PART_NAMES = "PartNames"
KEY_PART_TAGS = "PartTags"
KEY_PART_ATTRS = "PartAttrs"
KEY_LIGHTS = "Lights"
KEY_ATTACHMENTS = "Attachments"
KEY_BEAMS = "Beams"
KEY_GATES = "Gates"
KEY_EMITTERS = "Emitters"
KEY_SIGNS = "Signs"
KEY_INTERIORS = "Interiors"
KEY_TABLET_PLACES = "TabletPlaces"
KEY_TABLET_SEATS = "TabletSeats"
KEY_MODEL_ATTRS = "ModelAttrs"  # encoded only: a Models row's attrs
KEY_MODEL_TAGS = "ModelTags"  # encoded only: a Models row's tags
KEY_STRINGS = "Strings"  # encoded only: the table set's strings

# Each key's fields as the writer holds them (decoded), in the order a row lists them (the schema's field lists).
FIELDS = {
    KEY_MODELS: ("name", "parent", "stream", "attrs", "tags", "pivotAttr", "pivot"),
    KEY_PARTS: ("shape", "cx", "cy", "cz", "sx", "sy", "sz", "yaw", "pitch", "roll", "finish", "meta", "flags",
                "model"),
    KEY_META: ("sourceId", "group", "component", "placement"),
    KEY_PART_NAMES: ("part", "name"),
    KEY_PART_TAGS: ("part", "tag"),
    KEY_PART_ATTRS: ("part", "name", "value"),
    KEY_LIGHTS: ("part", "class", "face", "range", "angle", "brightness", "colour", "shadows", "enabled"),
    KEY_ATTACHMENTS: ("part", "name", "ox", "oy", "oz"),
    KEY_BEAMS: ("part0", "att0", "part1", "att1", "width0", "width1", "emission", "segments", "faceCamera",
                "enabled", "colour", "transparency"),
    KEY_GATES: ("model", "hx", "hy", "hz", "width", "cx", "cy", "openYaw", "carrier", "sound"),
    KEY_EMITTERS: ("part", "kind", "enabled"),
    KEY_SIGNS: ("part", "face", "text", "font", "colour", "style"),
    KEY_INTERIORS: ("part", "entry"),
    KEY_TABLET_PLACES: ("part", "place", "key", "name", "tablet"),
    KEY_TABLET_SEATS: ("list", "seat", "name"),
}
KEYS = tuple(FIELDS)

# Each key's columns in tables()' output (encoded): every cell a number.
COLUMNS = dict(FIELDS)
COLUMNS[KEY_MODELS] = ("name", "parent", "stream", "pivotAttr", "px", "py", "pz", "pyaw", "ppitch", "proll")
COLUMNS[KEY_MODEL_ATTRS] = ("model", "name", "kind", "value")
COLUMNS[KEY_MODEL_TAGS] = ("model", "tag")
COLUMNS[KEY_PART_ATTRS] = ("part", "name", "kind", "value")
# The encoded keys in the order tables() writes them (Strings apart).
ENCODED_KEYS = (KEY_MODELS, KEY_MODEL_ATTRS, KEY_MODEL_TAGS) + KEYS[1:]
# The columns holding a Strings index, and those holding a 0/1 boolean, per encoded key (an attribute's value is either
# by its kind).
STRING_COLUMNS = {
    KEY_MODELS: ("name", "stream", "pivotAttr"),
    KEY_MODEL_ATTRS: ("name",),
    KEY_MODEL_TAGS: ("tag",),
    KEY_PARTS: ("shape", "finish", "flags"),
    KEY_META: ("sourceId", "group", "component", "placement"),
    KEY_PART_NAMES: ("name",),
    KEY_PART_TAGS: ("tag",),
    KEY_PART_ATTRS: ("name",),
    KEY_LIGHTS: ("class", "face", "colour"),
    KEY_ATTACHMENTS: ("name",),
    KEY_BEAMS: ("colour",),
    KEY_GATES: ("sound",),
    KEY_EMITTERS: ("kind",),
    KEY_SIGNS: ("face", "text", "font", "colour", "style"),
    KEY_INTERIORS: ("entry",),
    KEY_TABLET_PLACES: ("place", "key", "name"),
    KEY_TABLET_SEATS: ("name",),
}
# The string columns that may be empty (NO_STRING): a model without a pivot, a part without flags, a light without a
# face, a kit light's colour; every other string column must name a string.
OPTIONAL_STRING_COLUMNS = {
    KEY_MODELS: ("pivotAttr",),
    KEY_PARTS: ("flags",),
    KEY_LIGHTS: ("face", "colour"),
}
BOOL_COLUMNS = {
    KEY_LIGHTS: ("shadows", "enabled"),
    KEY_BEAMS: ("faceCamera", "enabled"),
    KEY_EMITTERS: ("enabled",),
    KEY_TABLET_PLACES: ("tablet",),
}
NO_STRING = 0  # the Strings index of the empty string
BOOL_FALSE = 0
BOOL_TRUE = 1
ATTR_KIND_NUMBER = 1  # an attribute's kind: its value the number
ATTR_KIND_STRING = 2  # its value a Strings index
ATTR_KIND_BOOLEAN = 3  # its value 0 or 1
ATTR_KINDS = (ATTR_KIND_NUMBER, ATTR_KIND_STRING, ATTR_KIND_BOOLEAN)

# The lit strips' show names a section's PartAttrs use (answer 63). Python can't import Luau, so each mirrors its source:
ATTR_SHOW_DOMAIN = "ShowDomain"  # mirrors SeoulNames.Attr.ShowDomain (a lit strip's show domain)
ATTR_SHOW_SAMPLE = "ShowSample"  # mirrors SeoulNames.Attr.ShowSample (a lit strip's sample)
# The stadium's venue id, data a section hands its Luau constructor (SeoulShow marks the rig and runs with it)
VENUE_ID = "hanmadang"  # a Kit.ShowVenues key (s3's entry)

SHAPE_BOX = "box"
SHAPE_WEDGE = "wedge"
SHAPE_CYL = "cyl"
SHAPE_BALL = "ball"
SHAPES = (SHAPE_BOX, SHAPE_WEDGE, SHAPE_CYL, SHAPE_BALL)

FLAG_DECOR = "d"  # no collide, no touch
FLAG_STRUCTURAL = "s"  # Kit.structural, locked
FLAG_NO_SHADOW = "n"
FLAG_SEAT = "S"  # a Seat
FLAGS = (FLAG_DECOR, FLAG_STRUCTURAL, FLAG_NO_SHADOW, FLAG_SEAT)

STREAM_ATOMIC = "atomic"
STREAM_PERSISTENT = "persistent"
STREAM_DEFAULT = "default"
STREAMS = (STREAM_ATOMIC, STREAM_PERSISTENT, STREAM_DEFAULT)

FINISH_PALETTE = "P:"  # + a Kit.Palette entry
FINISH_CONTEXT = "F:"  # + a Context.Finish entry
FINISH_KIT = "K:"  # + "<Kit table>.<entry>", resolved as Kit[table].Finish[entry]
FINISH_KIT_SEP = "."
FINISH_PREFIXES = (FINISH_PALETTE, FINISH_CONTEXT, FINISH_KIT)
# a finish key may end in TONE_SEP and a signed integer step ("P:Concrete@5", "P:Concrete@-5"): the builder tones the
# swatch's colour by Kit.tone(colour, step), the house's board-forming helper (Kit.bands' steps); the material stays
FINISH_TONE_SEP = "@"
_TONE_STEP = re.compile(r"-?[0-9]+")

LIGHT_SPOT = "spot"
LIGHT_SURFACE = "surface"
LIGHT_POINT = "point"
LIGHT_CLASSES = (LIGHT_SPOT, LIGHT_SURFACE, LIGHT_POINT)
LIGHT_KIT = "kit:"  # + a Kit.Light kind

EMITTER_HAZE = "haze"
EMITTER_KINDS = (EMITTER_HAZE,)

SIGN_PLATE = "plate"
SIGN_EXIT = "exit"
SIGN_STYLES = (SIGN_PLATE, SIGN_EXIT)

MIDDLE_DOT = "\u00b7"  # never in game text (docs/ops/rules.md)

PIVOT_LEN = 6  # {x, y, z, yaw, pitch, roll}

# Parts row positions, from FIELDS (one definition; the encoded Parts columns are in the same order).
_P = {c: i for i, c in enumerate(FIELDS[KEY_PARTS])}
assert COLUMNS[KEY_PARTS] == FIELDS[KEY_PARTS]


def _fail(what, why):
    raise ValueError("seoul_rows.%s: %s" % (what, why))


def _number(what, field, v):
    if isinstance(v, bool) or not isinstance(v, (int, float)) or not math.isfinite(v):
        _fail(what, "%s must be a finite number, got %r" % (field, v))


def _text(what, field, v, allow_empty=False):
    if not isinstance(v, str) or (v == "" and not allow_empty):
        _fail(what, "%s must be a%s string, got %r" % (field, "" if allow_empty else " non-empty", v))


def scope_rows(models, parts, within=0, except_models=()):
    """The 1-based rows of decoded Parts in or under Models index within, but those in or under except_models."""
    parent, model = FIELDS[KEY_MODELS].index("parent"), _P["model"]
    held = {m: False for m in except_models}
    held.setdefault(within, True)
    if within != 0:
        held.setdefault(0, False)

    def holds(m):
        if m not in held:
            held[m] = holds(models[m - 1][parent])
        return held[m]

    return [i for i, row in enumerate(parts, start=1) if holds(row[model])]


def unlocked_rows(models, parts, within=0, except_models=()):
    """scope_rows' rows without FLAG_STRUCTURAL."""
    return [i for i in scope_rows(models, parts, within, except_models)
            if FLAG_STRUCTURAL not in parts[i - 1][_P["flags"]]]


def _flag(what, field, v):
    if not isinstance(v, bool):
        _fail(what, "%s must be a bool, got %r" % (field, v))


def is_finish(v):
    """True when v is a finish key: P:<Kit.Palette entry>, F:<Context.Finish entry> or K:<Kit table>.<entry>, each
    optionally followed by FINISH_TONE_SEP and a signed integer tone step."""
    if not isinstance(v, str):
        return False
    v, sep, step = v.partition(FINISH_TONE_SEP)
    if sep == FINISH_TONE_SEP and _TONE_STEP.fullmatch(step) is None:
        return False
    for p in FINISH_PREFIXES:
        if v.startswith(p):
            rest = v[len(p):]
            if p == FINISH_KIT:
                table, sep, entry = rest.partition(FINISH_KIT_SEP)
                return sep == FINISH_KIT_SEP and table != "" and entry != "" and FINISH_KIT_SEP not in entry
            return rest != ""
    return False


def _finish(what, field, v):
    if not is_finish(v):
        _fail(what, "%s must be %s<entry>, %s<entry> or %s<table>%s<entry>, got %r" % (
            field, FINISH_PALETTE, FINISH_CONTEXT, FINISH_KIT, FINISH_KIT_SEP, v))


def _plan_points(row, local):
    """Local points (Roblox part space: X along sx, Y along sz, Z along sy) to plan (x, y, z) by the row's CFrame:
    Roblox's right-handed CFrame.Angles rotations about X by roll, Z by pitch and Y by yaw (degrees), then the centre.
    One sine and cosine per angle for the whole row."""
    roll, pitch, yaw = math.radians(row[_P["roll"]]), math.radians(row[_P["pitch"]]), math.radians(row[_P["yaw"]])
    c1, s1 = math.cos(roll), math.sin(roll)
    c2, s2 = math.cos(pitch), math.sin(pitch)
    c3, s3 = math.cos(yaw), math.sin(yaw)
    cx, cy, cz = row[_P["cx"]], row[_P["cy"]], row[_P["cz"]]
    out = []
    for x, y, z in local:
        y, z = y * c1 - z * s1, y * s1 + z * c1
        x, y = x * c2 - y * s2, x * s2 + y * c2
        x, z = x * c3 + z * s3, -x * s3 + z * c3
        out.append((x + cx, -(z - cy), y + cz))
    return out


def _to_plan(row, local):
    """One local point to plan by the row's CFrame (_plan_points)."""
    return _plan_points(row, (local,))[0]


def _local_box(hx, hy, hz):
    return [(sx * hx, sy * hy, sz * hz) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]


def corners(row):
    """The plan-space corners (x, y, z) of a Parts row: 8 for a box, 6 for a wedge (its four full-height-face corners
    at local +Z, then the two bottom-edge corners at local -Z), and for a cyl or ball the 8 corners of the oriented box
    that bounds it (a cyl sx long and min(sy, sz) across, a ball sx across)."""
    shape = row[_P["shape"]]
    hx, hy, hz = row[_P["sx"]] / 2, row[_P["sz"]] / 2, row[_P["sy"]] / 2
    if shape == SHAPE_BOX:
        local = _local_box(hx, hy, hz)
    elif shape == SHAPE_WEDGE:
        local = [(sx * hx, sy * hy, hz) for sx in (-1, 1) for sy in (-1, 1)] + [(sx * hx, -hy, -hz) for sx in (-1, 1)]
    elif shape == SHAPE_CYL:
        r = min(hy, hz)
        local = _local_box(hx, r, r)
    elif shape == SHAPE_BALL:
        local = _local_box(hx, hx, hx)
    else:
        _fail("corners", "unknown shape %r" % (shape,))
    return _plan_points(row, local)


def bounds(rows):
    """(x0, y0, z0, x1, y1, z1) in plan space over Parts rows (a cyl or ball by its bounding box)."""
    pts = [p for row in rows for p in corners(row)]
    if len(pts) == 0:
        _fail("bounds", "no parts")
    return (min(p[0] for p in pts), min(p[1] for p in pts), min(p[2] for p in pts),
            max(p[0] for p in pts), max(p[1] for p in pts), max(p[2] for p in pts))


class RowWriter:
    """One section's row tables (module docstring)."""

    def __init__(self):
        self._t = {k: [] for k in KEYS}
        self._meta_index = {}
        self._model_parts = {}   # Models index -> the parts written into it (parts_in), kept as each part is added

    # Indices
    def _add(self, key, row):
        assert len(row) == len(FIELDS[key]), key
        self._t[key].append(row)
        if key == KEY_PARTS:
            model = row[_P["model"]]
            self._model_parts[model] = self._model_parts.get(model, 0) + 1
        return len(self._t[key])

    def _ref(self, what, key, index, allow_none=False):
        lo = 0 if allow_none else 1
        if isinstance(index, bool) or not isinstance(index, int) or not lo <= index <= len(self._t[key]):
            _fail(what, "%r isn't a %s index (%d..%d)" % (index, key, lo, len(self._t[key])))

    # Models and Meta
    def model(self, name, parent=0, stream=STREAM_ATOMIC, attrs=None, tags=None, pivot_attr="", pivot=None):
        what = "model"
        _text(what, "name", name)
        self._ref(what, KEY_MODELS, parent, allow_none=True)
        if stream not in STREAMS:
            _fail(what, "stream must be one of %s, got %r" % (STREAMS, stream))
        attrs = {} if attrs is None else dict(attrs)
        for k, v in attrs.items():
            _text(what, "an attribute name", k)
            if not isinstance(v, (str, bool, int, float)) or (isinstance(v, float) and not math.isfinite(v)):
                _fail(what, "attribute %s must be a string, finite number or bool, got %r" % (k, v))
        tags = [] if tags is None else list(tags)
        for t in tags:
            _text(what, "a tag", t)
        _text(what, "pivot_attr", pivot_attr, allow_empty=True)
        pivot = [] if pivot is None else list(pivot)
        if (pivot_attr == "") != (len(pivot) == 0):
            _fail(what, "pivot_attr and pivot come together")
        if len(pivot) not in (0, PIVOT_LEN):
            _fail(what, "pivot must be %d numbers {x, y, z, yaw, pitch, roll}, got %r" % (PIVOT_LEN, pivot))
        for v in pivot:
            _number(what, "pivot", v)
        return self._add(KEY_MODELS, [name, parent, stream, attrs, tags, pivot_attr, pivot])

    def meta(self, source_id, group, component, placement):
        what = "meta"
        for field, v in (("source_id", source_id), ("group", group), ("component", component),
                         ("placement", placement)):
            _text(what, field, v)
        key = (source_id, group, component, placement)
        found = self._meta_index.get(key)
        if found is not None:
            return found
        index = self._add(KEY_META, list(key))
        self._meta_index[key] = index
        return index

    # Parts
    def _part(self, shape, cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish, meta, flags, model):
        what = shape
        for field, v in (("cx", cx), ("cy", cy), ("cz", cz), ("yaw", yaw), ("pitch", pitch), ("roll", roll)):
            _number(what, field, v)
        for field, v in (("sx", sx), ("sy", sy), ("sz", sz)):
            _number(what, field, v)
            if v <= 0:
                _fail(what, "%s must be positive, got %r" % (field, v))
        _finish(what, "finish", finish)
        self._ref(what, KEY_META, meta, allow_none=True)
        if not isinstance(flags, str) or any(f not in FLAGS for f in flags) or len(set(flags)) != len(flags):
            _fail(what, "flags must be distinct letters from %s, got %r" % ("".join(FLAGS), flags))
        self._ref(what, KEY_MODELS, model, allow_none=True)
        return self._add(KEY_PARTS, [shape, cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish, meta, flags, model])

    def box(self, cx, cy, cz, sx, sy, sz, yaw=0.0, pitch=0.0, roll=0.0, *, finish, meta=0, flags="", model):
        return self._part(SHAPE_BOX, cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish, meta, flags, model)

    def wedge(self, cx, cy, cz, sx, sy, sz, yaw=0.0, pitch=0.0, roll=0.0, *, finish, meta=0, flags="", model):
        return self._part(SHAPE_WEDGE, cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish, meta, flags, model)

    def cyl(self, cx, cy, cz, sx, sy, sz, yaw=0.0, pitch=0.0, roll=0.0, *, finish, meta=0, flags="", model):
        return self._part(SHAPE_CYL, cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish, meta, flags, model)

    def ball(self, cx, cy, cz, sx, sy, sz, yaw=0.0, pitch=0.0, roll=0.0, *, finish, meta=0, flags="", model):
        return self._part(SHAPE_BALL, cx, cy, cz, sx, sy, sz, yaw, pitch, roll, finish, meta, flags, model)

    def member(self, ax, ay, az, bx, by, bz, w, h, *, shape=SHAPE_BOX, finish, meta=0, flags="", model):
        """A part from plan point a to plan point b: length |b - a| along local +X (sx), w across (sy), h up (sz),
        centred on the midpoint, roll 0. Yaw and pitch come from a -> b by the exact transform: yaw the plan angle
        of b - a, pitch its rise (positive lifts the +X end, b's); a plumb member takes yaw 0 and pitch +-90."""
        what = "member"
        for field, v in (("ax", ax), ("ay", ay), ("az", az), ("bx", bx), ("by", by), ("bz", bz)):
            _number(what, field, v)
        if shape not in SHAPES:
            _fail(what, "shape must be one of %s, got %r" % (SHAPES, shape))
        dx, dy, dz = bx - ax, by - ay, bz - az
        run = math.hypot(dx, dy)
        length = math.hypot(run, dz)
        if length <= 0:
            _fail(what, "a and b are the same point %r" % ((ax, ay, az),))
        yaw = math.degrees(math.atan2(dy, dx)) if run > 0 else 0.0
        pitch = math.degrees(math.atan2(dz, run))
        return self._part(shape, (ax + bx) / 2, (ay + by) / 2, (az + bz) / 2, length, w, h, yaw, pitch, 0.0, finish,
                          meta, flags, model)

    # Per-part rows
    def name(self, part, name):
        self._ref("name", KEY_PARTS, part)
        _text("name", "name", name)
        return self._add(KEY_PART_NAMES, [part, name])

    def tag(self, part, tag):
        self._ref("tag", KEY_PARTS, part)
        _text("tag", "tag", tag)
        return self._add(KEY_PART_TAGS, [part, tag])

    def attr(self, part, name, value):
        what = "attr"
        self._ref(what, KEY_PARTS, part)
        _text(what, "name", name)
        if not isinstance(value, (str, bool, int, float)) or (isinstance(value, float) and not math.isfinite(value)):
            _fail(what, "value must be a string, finite number or bool, got %r" % (value,))
        return self._add(KEY_PART_ATTRS, [part, name, value])

    def light(self, part, cls, face, rng, angle, brightness, colour, shadows=False, enabled=True):
        what = "light"
        self._ref(what, KEY_PARTS, part)
        is_kit = isinstance(cls, str) and cls.startswith(LIGHT_KIT) and len(cls) > len(LIGHT_KIT)
        if not is_kit and cls not in LIGHT_CLASSES:
            _fail(what, "class must be one of %s or %s<Kit.Light kind>, got %r" % (LIGHT_CLASSES, LIGHT_KIT, cls))
        _text(what, "face", face, allow_empty=True)
        for field, v in (("rng", rng), ("angle", angle), ("brightness", brightness)):
            _number(what, field, v)
        if not is_kit or colour != "":  # a kit light ignores colour; "" is allowed there
            _finish(what, "colour", colour)
        _flag(what, "shadows", shadows)
        _flag(what, "enabled", enabled)
        return self._add(KEY_LIGHTS, [part, cls, face, rng, angle, brightness, colour, shadows, enabled])

    def attach(self, part, name, ox, oy, oz):
        what = "attach"
        self._ref(what, KEY_PARTS, part)
        _text(what, "name", name)
        for field, v in (("ox", ox), ("oy", oy), ("oz", oz)):
            _number(what, field, v)
        return self._add(KEY_ATTACHMENTS, [part, name, ox, oy, oz])

    def beam(self, part0, att0, part1, att1, width0, width1, emission, segments, face_camera, enabled, colour,
             transparency):
        what = "beam"
        atts = self._t[KEY_ATTACHMENTS]
        for pf, part, af, att in (("part0", part0, "att0", att0), ("part1", part1, "att1", att1)):
            self._ref(what, KEY_PARTS, part)
            self._ref(what, KEY_ATTACHMENTS, att)
            if atts[att - 1][0] != part:
                _fail(what, "%s %d is on part %d, not %s %d" % (af, att, atts[att - 1][0], pf, part))
        for field, v in (("width0", width0), ("width1", width1), ("emission", emission)):
            _number(what, field, v)
        if isinstance(segments, bool) or not isinstance(segments, int) or segments < 1:
            _fail(what, "segments must be a positive integer, got %r" % (segments,))
        _flag(what, "face_camera", face_camera)
        _flag(what, "enabled", enabled)
        _finish(what, "colour", colour)
        _number(what, "transparency", transparency)
        if not 0 <= transparency <= 1:
            _fail(what, "transparency must be from 0 to 1, got %r" % (transparency,))
        return self._add(KEY_BEAMS, [part0, att0, part1, att1, width0, width1, emission, segments, face_camera,
                                     enabled, colour, transparency])

    def gate(self, model, hx, hy, hz, width, cx, cy, open_yaw, carrier, sound):
        what = "gate"
        self._ref(what, KEY_MODELS, model)
        for field, v in (("hx", hx), ("hy", hy), ("hz", hz), ("width", width), ("cx", cx), ("cy", cy),
                         ("open_yaw", open_yaw)):
            _number(what, field, v)
        if width <= 0:
            _fail(what, "width must be positive, got %r" % (width,))
        self._ref(what, KEY_PARTS, carrier)
        _text(what, "sound", sound)
        return self._add(KEY_GATES, [model, hx, hy, hz, width, cx, cy, open_yaw, carrier, sound])

    def emitter(self, part, kind=EMITTER_HAZE, enabled=True):
        what = "emitter"
        self._ref(what, KEY_PARTS, part)
        if kind not in EMITTER_KINDS:
            _fail(what, "kind must be one of %s, got %r" % (EMITTER_KINDS, kind))
        _flag(what, "enabled", enabled)
        return self._add(KEY_EMITTERS, [part, kind, enabled])

    def sign(self, part, face, text, font, colour, style=SIGN_PLATE):
        what = "sign"
        self._ref(what, KEY_PARTS, part)
        _text(what, "face", face)
        _text(what, "text", text)
        if MIDDLE_DOT in text:
            _fail(what, "no middle dot in game text: %r" % (text,))
        _text(what, "font", font)
        _finish(what, "colour", colour)
        if style not in SIGN_STYLES:
            _fail(what, "style must be one of %s, got %r" % (SIGN_STYLES, style))
        return self._add(KEY_SIGNS, [part, face, text, font, colour, style])

    def interior(self, part, entry):
        self._ref("interior", KEY_PARTS, part)
        _text("interior", "entry", entry)
        return self._add(KEY_INTERIORS, [part, entry])

    def tablet_place(self, part, place, key, name, tablet=True):
        what = "tablet_place"
        self._ref(what, KEY_PARTS, part)
        _text(what, "place", place)
        _text(what, "key", key)
        _text(what, "name", name)
        _flag(what, "tablet", tablet)
        return self._add(KEY_TABLET_PLACES, [part, place, key, name, tablet])

    def tablet_seat(self, list_, seat, name):
        what = "tablet_seat"
        self._ref(what, KEY_TABLET_PLACES, list_)
        self._ref(what, KEY_PARTS, seat)
        if FLAG_SEAT not in self._t[KEY_PARTS][seat - 1][_P["flags"]]:
            _fail(what, "part %d isn't flagged %s (a Seat)" % (seat, FLAG_SEAT))
        _text(what, "name", name)
        return self._add(KEY_TABLET_SEATS, [list_, seat, name])

    def structural_all(self, within=0, except_models=()):
        """FLAG_STRUCTURAL on every part so far in or under within, but those in or under except_models; returns how
        many rows it newly flagged."""
        self._ref("structural_all", KEY_MODELS, within, allow_none=True)
        for m in except_models:
            self._ref("structural_all", KEY_MODELS, m)
        parts = self._t[KEY_PARTS]
        found = unlocked_rows(self._t[KEY_MODELS], parts, within, except_models)
        for i in found:
            parts[i - 1][_P["flags"]] += FLAG_STRUCTURAL
        return len(found)

    # Reading back
    def count(self):
        return len(self._t[KEY_PARTS])

    def part(self, index):
        self._ref("part", KEY_PARTS, index)
        return list(self._t[KEY_PARTS][index - 1])

    def parts_in(self, model):
        """The parts written into Models index model itself (0 the section's model), not its sub-models': the size of
        the chunk the builder yields after."""
        self._ref("parts_in", KEY_MODELS, model, allow_none=True)
        return self._model_parts.get(model, 0)

    def corners(self, index):
        return corners(self.part(index))

    def bounds(self):
        return bounds(self._t[KEY_PARTS])

    def decoded(self):
        return {k: [_copy_row(r) for r in self._t[k]] for k in KEYS}

    def tables(self):
        return _encode(self._t)


Rows = RowWriter


def _copy_row(row):
    return [dict(v) if isinstance(v, dict) else list(v) if isinstance(v, list) else v for v in row]


# ---------------------------------------------------------------------------------------------------- the encoding
class _Strings:
    """The table set's Strings list: each string once, 1-based, in first-use order; "" is NO_STRING."""

    def __init__(self):
        self.list = []
        self._index = {}

    def put(self, s):
        if s == "":
            return NO_STRING
        found = self._index.get(s)
        if found is None:
            self.list.append(s)
            found = len(self.list)
            self._index[s] = found
        return found


def _attr_cells(strings, value):
    """(kind, value) of an attribute value as two numbers."""
    if isinstance(value, bool):
        return ATTR_KIND_BOOLEAN, BOOL_TRUE if value else BOOL_FALSE
    if isinstance(value, str):
        return ATTR_KIND_STRING, strings.put(value)
    return ATTR_KIND_NUMBER, value


def _encode_row(strings, key, row):
    cols = COLUMNS[key]
    texts, flags = STRING_COLUMNS.get(key, ()), BOOL_COLUMNS.get(key, ())
    out = []
    for c, v in zip(cols, row):
        if c in texts:
            out.append(strings.put(v))
        elif c in flags:
            out.append(BOOL_TRUE if v else BOOL_FALSE)
        else:
            out.append(v)
    return out


def _encode(t):
    """The decoded rows t ({key: rows in FIELDS order}) as the encoded table set (the module's "The encoding")."""
    strings = _Strings()
    out = {k: [] for k in ENCODED_KEYS}
    for i, (name, parent, stream, attrs, tags, pivot_attr, pivot) in enumerate(t[KEY_MODELS], 1):
        place = list(pivot) if pivot else [0] * PIVOT_LEN
        out[KEY_MODELS].append([strings.put(name), parent, strings.put(stream), strings.put(pivot_attr)] + place)
        for k, v in attrs.items():
            out[KEY_MODEL_ATTRS].append([i, strings.put(k)] + list(_attr_cells(strings, v)))
        for tag in tags:
            out[KEY_MODEL_TAGS].append([i, strings.put(tag)])
    for key in KEYS[1:]:
        for row in t[key]:
            if key == KEY_PART_ATTRS:
                part, name, value = row
                out[key].append([part, strings.put(name)] + list(_attr_cells(strings, value)))
            else:
                out[key].append(_encode_row(strings, key, row))
    result = {k: rows for k, rows in out.items() if len(rows) > 0}
    if len(strings.list) > 0:
        result[KEY_STRINGS] = list(strings.list)
    return result


def _bad(why):
    _fail("reader", why)


class RowReader:
    """The decoder of an encoded table set (the module's docstring, "API (RowReader)")."""

    def __init__(self, tables):
        self._strings = list(tables.get(KEY_STRINGS, []))
        for s in self._strings:
            if not isinstance(s, str) or s == "":
                _bad("Strings holds %r, not a non-empty string" % (s,))
        self._t = {k: [] for k in KEYS}
        for i, row in enumerate(tables.get(KEY_MODELS, []), 1):
            self._t[KEY_MODELS].append(self._model_row(row))
        for kind_key, slot in ((KEY_MODEL_ATTRS, 3), (KEY_MODEL_TAGS, 4)):
            for row in tables.get(kind_key, []):
                cells = self._numbers(kind_key, row)
                m = cells[0]
                if not isinstance(m, int) or not 1 <= m <= len(self._t[KEY_MODELS]):
                    _bad("%s row %r names no Models row" % (kind_key, row))
                target = self._t[KEY_MODELS][m - 1][slot]
                if kind_key == KEY_MODEL_ATTRS:
                    target[self._string(cells[1], False)] = self._attr(cells[2], cells[3])
                else:
                    target.append(self._string(cells[1], False))
        for key in KEYS[1:]:
            for row in tables.get(key, []):
                self._t[key].append(self._row(key, row))

    def _numbers(self, key, row):
        if not isinstance(row, list) or len(row) != len(COLUMNS[key]):
            _bad("a %s row must be %d numbers, got %r" % (key, len(COLUMNS[key]), row))
        for v in row:
            if isinstance(v, bool) or not isinstance(v, (int, float)):
                _bad("a %s row holds %r, not a number" % (key, v))
        return row

    def _string(self, i, optional):
        if i == NO_STRING and optional:
            return ""
        if not isinstance(i, int) or not 1 <= i <= len(self._strings):
            _bad("%r isn't a Strings index (1..%d)" % (i, len(self._strings)))
        return self._strings[i - 1]

    def _bool(self, v):
        if v not in (BOOL_FALSE, BOOL_TRUE):
            _bad("a boolean must be %d or %d, got %r" % (BOOL_FALSE, BOOL_TRUE, v))
        return v == BOOL_TRUE

    def _attr(self, kind, value):
        if kind == ATTR_KIND_NUMBER:
            return value
        if kind == ATTR_KIND_STRING:
            return self._string(value, True)
        if kind == ATTR_KIND_BOOLEAN:
            return self._bool(value)
        _bad("an attribute kind must be one of %s, got %r" % (ATTR_KINDS, kind))

    def _model_row(self, row):
        name, parent, stream, pivot_attr, *pivot = self._numbers(KEY_MODELS, row)
        pa = self._string(pivot_attr, True)
        return [self._string(name, False), parent, self._string(stream, False), {}, [], pa,
                list(pivot) if pa != "" else []]

    def _row(self, key, row):
        cells = self._numbers(key, row)
        if key == KEY_PART_ATTRS:
            return [cells[0], self._string(cells[1], False), self._attr(cells[2], cells[3])]
        texts, flags = STRING_COLUMNS.get(key, ()), BOOL_COLUMNS.get(key, ())
        optional = OPTIONAL_STRING_COLUMNS.get(key, ())
        out = []
        for c, v in zip(COLUMNS[key], cells):
            out.append(self._string(v, c in optional) if c in texts else self._bool(v) if c in flags else v)
        return out

    def _ref(self, key, index):
        if isinstance(index, bool) or not isinstance(index, int) or not 1 <= index <= len(self._t[key]):
            _fail("reader", "%r isn't a %s index (1..%d)" % (index, key, len(self._t[key])))

    def count(self):
        return len(self._t[KEY_PARTS])

    def part(self, index):
        self._ref(KEY_PARTS, index)
        return list(self._t[KEY_PARTS][index - 1])

    def corners(self, index):
        return corners(self.part(index))

    def bounds(self):
        return bounds(self._t[KEY_PARTS])

    def meta(self, index):
        self._ref(KEY_META, index)
        source_id, group, component, placement = self._t[KEY_META][index - 1]
        return {"source_id": source_id, "group": group, "component": component, "placement": placement}

    def model(self, index):
        self._ref(KEY_MODELS, index)
        name, parent, stream, attrs, tags, pivot_attr, pivot = self._t[KEY_MODELS][index - 1]
        return {"name": name, "parent": parent, "stream": stream, "attrs": dict(attrs), "tags": list(tags),
                "pivot_attr": pivot_attr, "pivot": list(pivot)}

    def decoded(self):
        return {k: [_copy_row(r) for r in self._t[k]] for k in KEYS}


def reader(tables):
    """A RowReader over an encoded table set (RowWriter.tables()' output, or a SeoulPlan section's)."""
    return RowReader(tables)
