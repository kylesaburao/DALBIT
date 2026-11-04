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

print("%d checks, %d failed" % (len(results), results.count(False)))
sys.exit(0 if all(results) else 1)
