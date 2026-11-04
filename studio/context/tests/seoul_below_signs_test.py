#!/usr/bin/env python3
"""Offline checks of studio/context/seoul_below_signs.py (brief 42 answers 116 and 135: one name per below-street
room): every room plate table (the crew rooms', the plant rooms', the stores') reads a kind's ROOM_SIGNS words when
ROOM_SIGNS names it, deep storage reads 지하 창고 DEEP STORAGE, the plant's warning reads 고압 위험, and no plate text
carries the middle dot. Prints PASS or FAIL per check and exits nonzero on a failure. Run from the repo root:
    python3 studio/context/tests/seoul_below_signs_test.py
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import seoul_below_crew_base as crew  # noqa: E402
import seoul_below_fitchecks as fc  # noqa: E402
import seoul_rows as sr  # noqa: E402
import seoul_below_plant_equipment as equipment  # noqa: E402
import seoul_below_plant_layout as plant  # noqa: E402
import seoul_below_signs as signs  # noqa: E402
import seoul_below_stores as stores  # noqa: E402

MIDDLE_DOT = "·"
results = []


def check(label, ok, detail=""):
    results.append(ok)
    print("%s %s%s" % ("PASS" if ok else "FAIL", label, "" if ok else ": " + str(detail)[:400]))


for name, table in (("crew", crew.SIGNS), ("plant", plant.KINDS)):
    wrong = {k: v for k, v in table.items() if k in signs.ROOM_SIGNS and v != signs.ROOM_SIGNS[k]}
    check("%s plates: a kind ROOM_SIGNS names reads its words" % name, wrong == {}, wrong)
stores_kinds = sorted(stores.STORE_KINDS)
wrong = {k: signs.room_sign(k, stores.SIGNS["store"]) for k in stores_kinds
         if k in signs.ROOM_SIGNS and signs.room_sign(k, stores.SIGNS["store"]) != signs.ROOM_SIGNS[k]}
check("stores plates: a kind ROOM_SIGNS names reads its words, else STORE",
      wrong == {} and signs.room_sign("store_equipment", stores.SIGNS["store"]) == stores.SIGNS["store"], wrong)
check("deep storage reads 지하 창고 DEEP STORAGE (answer 116)",
      signs.ROOM_SIGNS["deep_storage"] == ("지하 창고", "DEEP STORAGE"), signs.ROOM_SIGNS["deep_storage"])
check("show control and the DJ green room read the corridor's destination words",
      signs.ROOM_SIGNS["show_control"] == signs.WAYFINDING["CONTROL"]
      and signs.ROOM_SIGNS["green_dj"] == signs.WAYFINDING["GREEN"])
check("the plant's warning reads 고압 위험 DANGER HIGH VOLTAGE (answer 135)",
      equipment.WARNING_SIGN == ("고압 위험", "DANGER HIGH VOLTAGE"), equipment.WARNING_SIGN)
texts = [t for table in (signs.ROOM_SIGNS, signs.WAYFINDING, crew.SIGNS, plant.KINDS) for pair in table.values()
         for t in pair] + list(equipment.WARNING_SIGN)
check("no plate text carries the middle dot", all(MIDDLE_DOT not in t for t in texts))
check("every English plate word is upper case", all(en == en.upper() for _, en in
                                                    list(signs.ROOM_SIGNS.values()) + list(crew.SIGNS.values())))

# one plate a door: the corridors that sign a room with their own plate, and the check that finds a second plate
HS = dict(DOOR_OPENING_H=10.0, CASING_W=0.4, SIGN_LINE=0.3, SIGN_LEADING=1.0, SIGN_MARGIN=0.1)   # a pair is 0.8 high
CORS = [dict(name="tall", z=0.0, h=14.0, openings=[dict(to="Store 1")]),
        dict(name="low", z=0.0, h=12.0, openings=[dict(to="Switch room")])]
plated = signs.corridor_plated(CORS, 2.0, HS)
check("a corridor signs the rooms it has room over the doors for, and none under", plated == {"Store 1"}, plated)

FIELDS = sr.FIELDS[sr.KEY_PARTS]


def plate(cx, cy, cz, yaw):
    row = ["box", cx, cy, cz, 2.4, 0.1, 0.5, yaw, 0.0, 0.0, "P:Brass", 0, "", 0]
    return row[:len(FIELDS)]


def plates(*specs):
    """Parts rows and Signs rows for plates (upper, lower) at each (cx, cy, cz, yaw)."""
    rows = []
    for cx, cy, cz, yaw in specs:
        rows += [plate(cx, cy, cz, yaw), plate(cx, cy, cz - 0.5, yaw)]
    return rows, [[i + 1, "Front", "T", "F", "C", "plate"] for i in range(len(rows))]


rows, sg = plates((0, 0, 5, 0), (10, 0, 5, 0))
check("plates 10 studs apart are not crowded", fc.crowded_plates(rows, sg) == [], fc.crowded_plates(rows, sg))
rows, sg = plates((0, 0, 5, 0), (0, 0.8, 5.1, 0))
check("a second plate 0.8 stud in front of the first is found", [p[:2] for p in fc.crowded_plates(rows, sg)] == [(0, 1)],
      fc.crowded_plates(rows, sg))
rows, sg = plates((0, 0, 5, 0), (0, 0.3, 5, 180))
check("plates back to back (a blade's two faces) are not crowded", fc.crowded_plates(rows, sg) == [])
rows, sg = plates((0, 0, 5, 0))
check("a plate's own two lines are not crowded", fc.crowded_plates(rows, sg) == [])

print("%d checks, %d failed" % (len(results), results.count(False)))
sys.exit(0 if all(results) else 1)
