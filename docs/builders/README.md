# Builders and their topic areas

Builders are the director's `builder` subagents (`.claude/agents/builder.md`): long-term orchestrators, one per
open test place, each owning one topic area across phases (the user, 2026-10-31: "builders act as long term
persistent orchestrators that own a topic area"). Every phase item, bug and migration in an area goes to its
builder; other builders send it the changes they need in its files.

Each builder keeps its area's durable state in `docs/builders/<name>.md` and updates it at each phase end and
before the director stops or compacts. A new builder for an area starts from that file.

## The area map

| Builder | Test place (port) | Area | Owns |
|---|---|---|---|
| b1 | TestPlace (34874) | NPCs, staff and animation | `studio/npc` (Life and its modules, Staff, Service, Kitchen, Seating, walking, looks), `studio/anim`, tipsy (`Tipsy.luau` and its effects), celebrity visits (`DalbitCeleb`) |
| b2 | TestPlace2 (34873) | Food, ordering and the MOON shop | `DalbitFood` (Menu, Eat, Interact, Grill, Stew, Setting, PlaceClient, TableItems, FoodModels, MenuPanel and the rest), `DalbitBars`, `DalbitProfile` (MOON, the shop) |

Areas not yet owned (assigned when a builder or test place frees up, or folded into the closest area): lifts,
the club, sky, sound, streets and the player features. With more test places, the director proposes a split to
the user.
