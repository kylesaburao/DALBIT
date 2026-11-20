#!/usr/bin/env python3
"""Dalbit animations: the one source of truth for the 23 club animations (phase 6e and
brief 18 item 16), the 32 DJ gear animations (brief 18 item 52, DJ_ANIMATIONS), the 11
restaurant NPC animations (phase 6a, "the 6a set" below), the 15 food animations (phase 6b1,
FOOD_ANIMATIONS), the 10 Celeb set animations (phase 6b2, CELEB_ANIMATIONS), the 10 shop moves and
emotes (phase 6c, SHOP: six dances in ANIMATIONS and four once-off emotes, SHOP_EMOTES), the 10 Dining set
animations (phase 6b3, DINING_ANIMATIONS), the 9 features34 animations (brief 34, FEATURES34_ANIMATIONS), the 11
living photocard portraits (PORTRAIT_ANIMATIONS), the 2 food tool holds (brief 37, TOOL_ANIMATIONS), the 3 premium
animations (brief 61 item 29, PREMIUM_ANIMATIONS), the 2 staff gestures (brief 61 item 104, WORK_ANIMATIONS) and the 16
eating reactions (brief 74, EATING_ANIMATIONS).

Run:  python3 studio/anim/build_anims.py
It checks every animation (see `check`) and writes studio/anim/out/<Name>.rbxmx (the brief 18
item 16 dances, HARDSTYLE, in out/Hardstyle: Rojo maps that folder to ServerStorage.DalbitAnims.Hardstyle;
the DJ gear set in out/DJ; the 6b1 food set in out/Food; the 6b2 Celeb set in out/Celeb; the 6c shop set in
out/Shop; the 6b3 Dining set in out/Dining; the brief 34 set in out/features34; the photocard portraits in
out/portraits; the food tool holds in out/tools (TOOLS_FOLDER); the premium set in out/premium; the staff gestures in
out/work; the eating set in out/eating; a FILE_NAMES animation under its uploaded name), each file one
KeyframeSequence for an R15 rig; studio/club/client/DanceBeats.luau, each club animation's (and DJ gear loop's) loop length, beats and beat
phase (see BEATS, DJ_BEATS); and studio/club/client/DjGearTimes.luau, each DJ gear animation's length and hit. Generated files are
never hand-edited; change the data in the anims package and re-run.

The data and code live in the anims package beside this file (not Rojo-mapped; only out/ is):
  anims/rig.py      the rig, the pose math and builders, the arm and leg IK, mirroring, the whole-body checks
  anims/npc.py      the upper-body fit (the 6a set's furniture and bodies from the plan and Kit) and check_npc
  anims/emit.py     the rbxmx writer and the out/ folders and file names
  anims/sources.py  the plan and Kit values the data reads (Kit through studio/gates/kit_source.py)
  anims/sets/*.py   one module per set: eclipse, hardstyle, shop and dances (the club tables), restaurant, food,
                    dj, celeb, dining, eating, features34, portraits, tools, premium, work
This file runs them (in parallel process groups, BUILDS; their output prints in BUILDS order) and keeps the
cross-set checks. render_sheets.py imports it for the names it re-exports.
"""

import concurrent.futures
import contextlib
import io
import multiprocessing
import os
import sys

from anims.emit import FILE_NAMES, FOOD_DIR, HARDSTYLE_DIR, OUT_DIR, PREMIUM_DIR, SHOP_DIR
from anims.npc import build_upper_set, MOUTH, SEAT_HIP, STAND_HIP, box_corners
from anims.rig import (
    BODY_BOXES, ELBOW, HIP_X, LEG, SHOULDER, SIDES, TREE, add, app, fk, interpolate, mul, self_test, sole,
)
from anims.sets.celeb import CELEB_ANIMATIONS, build_celeb
from anims.sets.dances import AIRBORNE, ANIMATIONS, BEATS, DANCE_BEATS, HARDSTYLE, build_dances, dance_beats_luau
from anims.sets.dining import build_dining
from anims.sets.dj import DJ_ANIMATIONS, DJ_BEATS, GEAR_BOX, build_dj
from anims.sets.eating import build_eating, EATING_ANIMATIONS
from anims.sets.features34 import build_features34
from anims.sets.food import FOOD_ANIMATIONS
from anims.sets.portraits import build_portraits
from anims.sets.premium import PREMIUM_ANIMATIONS, build_premium
from anims.sets.restaurant import NPC_ANIMATIONS
from anims.sets.shop import SHOP, SHOP_EMOTES, build_shop_emotes
from anims.sets.tools import build_tools
from anims.sets.work import build_work
from anims.sources import REPO

RESTAURANT_ANIMATIONS = {**NPC_ANIMATIONS, **FOOD_ANIMATIONS}   # every upper-body animation, by name

# The names render_sheets.py reads from this module (import build_anims as B), and main.
__all__ = [
    "AIRBORNE", "ANIMATIONS", "BEATS", "BODY_BOXES", "CELEB_ANIMATIONS", "DJ_ANIMATIONS", "DJ_BEATS", "ELBOW",
    "FOOD_ANIMATIONS", "GEAR_BOX", "HIP_X", "LEG", "MOUTH", "NPC_ANIMATIONS", "REPO", "RESTAURANT_ANIMATIONS",
    "PREMIUM_ANIMATIONS", "SEAT_HIP", "SHOP", "SHOP_EMOTES", "SHOULDER", "SIDES", "STAND_HIP", "TREE", "add", "app", "box_corners", "fk",
    "interpolate", "mul", "sole",
    "main",
]


def set_name_checks():
    """The cross-set name tables agree: every HARDSTYLE and FILE_NAMES name is a club or upper-body animation, every
    BEATS name a club one, and SHOP is exactly the shop's dances and SHOP_EMOTES. Returns whether one failed."""
    failed = False
    for extra in sorted(set(HARDSTYLE) - set(ANIMATIONS) - set(RESTAURANT_ANIMATIONS)):
        print(f"HARDSTYLE has {extra}, which is in neither ANIMATIONS nor RESTAURANT_ANIMATIONS  FAIL")
        failed = True
    for extra in sorted(set(FILE_NAMES) - set(ANIMATIONS) - set(RESTAURANT_ANIMATIONS) - set(EATING_ANIMATIONS)):
        print(f"FILE_NAMES has {extra}, which is in none of ANIMATIONS, RESTAURANT_ANIMATIONS, EATING_ANIMATIONS  FAIL")
        failed = True
    for extra in sorted(set(BEATS) - set(ANIMATIONS)):
        print(f"BEATS has {extra}, which is not in ANIMATIONS  FAIL")
        failed = True
    for extra in sorted(set(SHOP) - set(ANIMATIONS) - set(SHOP_EMOTES)):
        print(f"SHOP has {extra}, which is in neither ANIMATIONS nor SHOP_EMOTES  FAIL")
        failed = True
    for extra in sorted(set(SHOP_EMOTES) - set(SHOP)):
        print(f"SHOP_EMOTES has {extra}, which is not in SHOP  FAIL")
        failed = True
    return failed


# The sets' builds, in the order their output prints: (name, build(periods) -> whether a check failed, process group).
# Each group runs in its own forked process (build_groups); a group keeps the sets that share arm solves together
# (rig.SOLVED_ARMS is per process) and the groups are about even in time. A set writes only its own files, and the
# builds read no state another set writes, so the outputs do not depend on the groups.
BUILDS = (
    ("dances", build_dances, 2),
    ("shop emotes", lambda periods: build_shop_emotes(), 2),
    ("premium", lambda periods: build_premium(), 2),
    ("dj", build_dj, 0),
    ("npc", lambda periods: build_upper_set(NPC_ANIMATIONS, OUT_DIR), 1),
    ("food", lambda periods: build_upper_set(FOOD_ANIMATIONS, FOOD_DIR), 1),
    ("celeb", lambda periods: build_celeb(), 3),
    ("dining", lambda periods: build_dining(), 3),
    ("eating", lambda periods: build_eating(), 3),
    ("features34", lambda periods: build_features34(), 2),
    ("portraits", lambda periods: build_portraits(), 3),
    ("tools", lambda periods: build_tools(), 2),
    ("work", lambda periods: build_work(), 1),
)
GROUPS = sorted({group for _, _, group in BUILDS})


def build_group(group):
    """Runs one group's builds in BUILDS order. Returns {build index: (its printed output, whether a check failed,
    the loop periods it recorded)}."""
    results = {}
    for i, (_, build, g) in enumerate(BUILDS):
        if g == group:
            text, periods = io.StringIO(), {}
            with contextlib.redirect_stdout(text):
                failed = build(periods)
            results[i] = (text.getvalue(), failed, periods)
    return results


def build_groups():
    """Every build in BUILDS, the groups in parallel (forked, so each starts from this process's loaded sets). Returns
    each build's (output, failed, periods) in BUILDS order."""
    with concurrent.futures.ProcessPoolExecutor(len(GROUPS), mp_context=multiprocessing.get_context("fork")) as pool:
        results = {i: r for group_results in pool.map(build_group, GROUPS) for i, r in group_results.items()}
    return [results[i] for i in range(len(BUILDS))]


def main():
    self_test()
    os.makedirs(HARDSTYLE_DIR, exist_ok=True)
    os.makedirs(FOOD_DIR, exist_ok=True)
    os.makedirs(SHOP_DIR, exist_ok=True)
    os.makedirs(PREMIUM_DIR, exist_ok=True)
    failed = set_name_checks()
    sys.stdout.flush()
    periods = {}
    for text, build_failed, build_periods in build_groups():
        sys.stdout.write(text)
        failed |= build_failed
        periods.update(build_periods)
    if all(name in BEATS for name in ANIMATIONS):
        with open(DANCE_BEATS, "w", encoding="utf-8") as fh:
            fh.write(dance_beats_luau(periods, DJ_BEATS))
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    main()
