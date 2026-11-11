#!/usr/bin/env python3
"""The foot ring's terrace, its names (brief 42, s4; answers 97, 104 and 107): the Lifts floor key, the models, the
Meta components and the light kinds that seoul_towers_terrace builds and the lobby's and the terrace's checks read,
in one table with no imports, so the lobby's checks can read them without loading the builder.

The suite: python3 studio/context/tests/seoul_towers_terrace_test.py
"""
FLOOR_TERRACE = "Terrace"      # LiftTowerRows.Key.Terrace: the bank's third stop (answer 104)
M_TERRACE = FLOOR_TERRACE      # the terrace's model: its LiftLobby's path is Towers.<Key>.Terrace.LiftLobby
M_STAIR = "Stair"              # under the Lobby model
M_GUARD, M_PLANTING, M_SEATING, M_SHELL, M_DOOR = "Guard", "Planting", "Seating", "Shell", "Door"
COMPONENT_TERRACE = "terrace"  # the Terrace model's ComponentType
ROLE = dict(floor="terrace_floor", ceiling="terrace_ceiling", core="terrace_core", light="terrace_downlight",
            guard="terrace_guard", planter="terrace_planter", bed="terrace_bed", tree="terrace_tree",
            bench="terrace_bench", bollard="terrace_bollard", door="terrace_door", well_guard="terrace_well_guard",
            tread="lobby_stair_tread", spine="lobby_stair_spine", stair_guard="lobby_stair_guard")
N_BOLLARD = ("BollardPost", "BollardLens", "BollardCap")   # the Sky Garden's bollard parts' names
# STUB (drop on rebase): the terrace's storey, the user's 5층 테라스 TERRACE (brief 60), until b2's terrace module names
# it in Kit.Lifts.TowerFloors.Terrace.storey
TERRACE_STOREY = 5
