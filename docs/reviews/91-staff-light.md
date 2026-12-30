# Brief 91 items 34–35

**Pass for the reviewed source.** I found no actionable defect in the local lighting at `d2916b154` or the three ambient workers at `45b58c927`. These are separate revisions. Item 36 falls outside this review.

## Lighting

I traced `DataCentreLightLayout.build` through `DataCentreLight.spotlight` and the Building frame. The build adds 99 narrow cable beams and 11 sill beams. The stair rest uses the existing flight beam. The local lamps use invisible, nonqueryable carriers. The diff leaves the door constructors, global Lighting, sky cycle, Palette and Finish alone.

The focused test counted 238 spotlights, 39 shadowed. It checked all 123 rack runs, cable fittings, cabinet edges, both approaches to the 11 sills and flight coverage at the remaining crossing. The mock build also passed aim, range and preset checks.

## Staff

I traced the server script through Rojo, HouseLooks, NpcBody, NpcAnimSlots and the tagged client animation runner. Each worker gets a separate look record. Their anchored rigs use the existing server-clock path and gesture slots. They have collision, touch and queries disabled and add no prompts, player listeners or house job registrations. The automatic doors scan players only.

I evaluated `DataCentreStaffRounds.make` against the drawings in Luau and compared the segments with the constructors in upper-grid metres.

- The supervisor walks 2.4 m at U −3.797 on the Operations floor between the displays and settees.
- The technician walks 4.5 m beside B10. The west endpoint at U 18.45 is 1.8 m east of the stair apron.
- The inspector walks 2.4 m at U −49.2, 1.2 m east of the cooling enclosure. The north endpoint remains south of its door.

## Checks and limits

I used `git show` and `git diff` to inspect scope. I ran `studio/build/tests/data_centre_light.luau` and `studio/npc/tests/data_centre_staff.luau` through Luau stdin with `python3 -B studio/gates/kit_source.py` and the tests’ listed source arguments in memory. All five result groups passed. I also ran `luau studio/npc/tests/npcanimrun.luau` with 32 passed and 0 failed.

This was a focused offline review. I did not verify the installed place, rendered brightness, avatar assets, clothing clearance in motion, streaming or live player traversal. No wide checks or Studio operations were performed.
