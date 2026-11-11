#!/usr/bin/env python3
"""Seoul 2100 (brief 42), s5's Below section: the fit-out run (seoul_below.py is the entry).

`build(ctx, layout)` makes one row writer (ctx.rows(), wrapped in seoul_below_locks.Writer, which checks each part's
structural lock as it is written) and calls every fit-out module's `build(ctx, layout, w, kit)` in MODULES order on the
Below table's layout records (the contract's keys: Rooms, Corridors, Stairs, Lifts, Pit, Hub, Risers, Dock, Drainage),
with the kit module (seoul_below_kit) as `kit`, then closes the writer, so a part left without its lock and without a
light raises there. It returns a Fit: the writer and each module's span of Parts indices (first, last; 1-based,
inclusive; first > last when the module wrote none), so the checks can charge every part and light to the module that
made it. `claims(layout)` names, for every Room record, the modules that build it (the room coverage check).
`lift_fields(layout)` is the lifts module's LiftFields over the same records.

Junctions: one owner each (the checks' cross-module overlap test holds every pair of modules to it, no exceptions)
- A gallery (A to D, and L2's A to C) starts on the pit's or the hub's OUTER face (seoul_below_base.ring_reach: the
  60-gon's outer face across the corridor's walls), open, with no end wall. The opening is the ring's
  (seoul_below_pit): its cut, centred on the corridor's axis, and its portal, the fill between the ring's outer face
  and the corridor's end line (cheeks across the corridor's walls, the floor and the lintel across its clear width).
- A corridor meeting a stair well's end (an arc's lead-in at a concourse stair, D at the arrival stair, the north-east
  passage) or a lift lobby ends OPEN on that element's outer face, its end opening at least its clear width; the
  other element's wall carries the opening (the stair's exit or its well's `openings`, the lobby's door).
- A room beside a corridor: exactly one wall between them, the corridor's (carrying the door); the room omits that
  side and kit.room_shell stops its slabs at the omitted face and its v walls at an omitted u face. A side the room's
  own module builds (a lift's landing wall on its lobby, the dock's portal) is in room_shell's `keep`.
- A stair well beside corridors (the L1 to L2 switchbacks) has their walls as its own on that side
  (the well's `beside`: the stair builds its wall only outside the corridors' heights and stops its slabs at the
  clear face); the corridors' openings are its exits.
- The spiral's guards and cap rails stop on its core's faces (an edge within a guard's reach of the core is walled
  by it); the pit module builds the core, standing in the hole cut for it in the pit's floor.
- The goods lift stands past the dock hall's end, its door wall in the hall's end wall (a kit.DOOR_LIFT door: a plain
  full-height opening); the hall's slabs are cut round the shaft and round the dock sump (the structure module's).
- Slabs and roofs that meet: one owner per contact; a corridor's slab stops at a room's floor edge (the room's stops
  at its omitted face), a ring's opening floor at the corridor's end line.
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))   # the sibling seoul_below_* modules
import seoul_below_corridor as corridor  # noqa: E402
import seoul_below_crew as crew  # noqa: E402
import seoul_below_dock as dock  # noqa: E402
import seoul_below_kit as kit  # noqa: E402
import seoul_below_lifts as lifts  # noqa: E402
import seoul_below_locks as locks  # noqa: E402
import seoul_below_pit as pit  # noqa: E402
import seoul_below_plant as plant  # noqa: E402
import seoul_below_stair as stair  # noqa: E402
import seoul_below_stores as stores  # noqa: E402
import seoul_below_structure as structure  # noqa: E402
import seoul_rows  # noqa: E402

# The fit-out modules in build order: (the key the checks print, the module).
MODULES = (
    ("corridor", corridor),
    ("stair", stair),
    ("pit", pit),
    ("lifts", lifts),
    ("crew", crew),
    ("stores", stores),
    ("dock", dock),
    ("plant", plant),
    ("structure", structure),
)
# The layout's keys (the contract's step A tables) this module reads to know who builds a room.
ROOMS, LIFTS, RISERS, DOCK = "Rooms", "Lifts", "Risers", "Dock"
ROW_KEYS = frozenset(seoul_rows.ENCODED_KEYS) | {seoul_rows.KEY_STRINGS}   # the writer's keys in the Below table


class Fit:
    """A fit-out run: the writer and each module's Parts span."""

    def __init__(self, w, spans):
        self.w = w
        self.spans = spans

    def module_of(self, part):
        """The key of the module that wrote Parts index part (None for none)."""
        for key, (first, last) in self.spans.items():
            if first <= part <= last:
                return key
        return None


def build(ctx, layout):
    """Every module's rows on layout into one writer (the module docstring)."""
    w = locks.Writer(ctx.rows())
    spans = {}
    for key, mod in MODULES:
        first = w.count() + 1
        mod.build(ctx, layout, w, kit)
        spans[key] = (first, w.count())
    w.close()
    return Fit(w, spans)


def lift_fields(layout):
    """LiftFields: b3's Kit.Lifts.Towers records for the lifts (seoul_below_lifts.lift_fields)."""
    return lifts.lift_fields(layout, kit)


def _plant_fits(room):
    return room["kind"] in plant.KINDS and room["level"] == plant.KIND_LEVEL[room["kind"]]


def claims(layout):
    """{room name: [module keys]} for every Room record in the layout (the Rooms list, the lift lobbies, the riser
    vestibules, the dock hall and its passage): the modules whose build makes that room, by the kinds and records each
    reads."""
    out = {}

    def claim(name, key):
        out.setdefault(name, []).append(key)

    for room in layout.get(ROOMS, ()):
        out.setdefault(room["name"], [])
        if room["kind"] in crew.ROOM_KINDS:
            claim(room["name"], "crew")
        if room["kind"] in stores.STORE_KINDS or room["kind"] == stores.WORKSHOP_KIND:
            claim(room["name"], "stores")
        if _plant_fits(room):
            claim(room["name"], "plant")
    for rec in layout.get(LIFTS, ()):
        for stop in rec["stops"]:
            if stop.get("lobby") is not None:
                claim(stop["lobby"]["name"], "lifts")
    for riser in layout.get(RISERS, ()):
        claim(riser["vestibule"]["name"], "corridor")
    if layout.get(DOCK) is not None:
        claim(layout[DOCK]["hall"]["name"], "dock")
        if layout[DOCK].get(kit.DOCK_PASSAGE) is not None:
            claim(layout[DOCK][kit.DOCK_PASSAGE]["name"], "dock")
    return out
