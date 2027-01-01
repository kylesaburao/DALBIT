# Brief 93 · Follow-up installation review

**Pass for the order in `docs/builders/b1.md:1173–1203` at `fdf9bc70d`.** I found no outstanding installation defect in that sequence. I started at `5398f1d1e` and checked the final production sources at `5524198b2`, including the revised screening room. The build and shared production sources matched through `fdf9bc70d`. The order matters for recovery.

## Historical rehearsal

I ran a focused Luau rehearsal from memory with `python3 -B` and `luau -O2`. I read constructors using `git show` and `git cat-file --batch`, compared the revisions with `git diff --name-only` and checked the named swaps with `git diff --check`. The review used `studio/build/tests/residence93.luau` for module loading and the residence fixture, form mock and Craft clone/pivot helpers. From `254556534` I built the relevant historical rooms, finishes, walls, doors, hall, stairs, trim and equipment. I exposed selected Craft helpers only in memory and omitted unrelated owners, floor groups and ceiling panels. New swaps used the production modules unchanged.

The partial historical model had 51,619 anchored parts, 8,050 locks, 318 seats and 532 lights. Its initial 52,151 rows had checksum 147190461. After all 16 exchanges it had 55,631 rows and checksum 378587322. Each install matched its forecast. I checked every active journal target, destination, entry count and member location, every in-world ObjectValue destination, and 1,269 representative prior links including planter leaves, tagged water, wardrobes and parent groups. I checked the links after each installation and restore. All 16 reverse restores reproduced the exact preceding row sets. With the first restored SeatKeys journal retained, a new SeatKeys trial and journal reproduced the same installed rows and restored cleanly again.

## Exchange counts

The module prefix is `studio/build/Build/Residence93`. The revision column names the last direct change to that module at the reviewed revision. The shared DetailSwap and FitoutSwap journal helpers are at `ee2a55724`. Members count journal slots. Gross rows count parts and lights exchanged. The diff excludes identical rows on both sides. The last column applies each measured delta to the documented 84,720-row starting point.

| Module | Revision | Members out → in | Gross rows | Diff rows | Pages | Net | Projected rows |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| HallSwap | `f5811bffc` | 422 → 4 | 422 → 470 | 422 → 470 | 5 | +48 | 84768 |
| Privacy | `7a64588d4` | 219 → 113 | 298 → 1274 | 222 → 1198 | 8 | +976 | 85744 |
| BedroomSwap | `a755abef2` | 8 → 9 | 48 → 106 | 48 → 106 | 1 | +58 | 85802 |
| LaundrySwap | `35ca45a2a` | 3 → 4 | 61 → 64 | 61 → 64 | 1 | +3 | 85805 |
| PoolSeats | `d55c10b16` | 12 → 12 | 540 → 535 | 292 → 287 | 3 | -5 | 85800 |
| PoolEdge | `a792a76ab` | 212 → 210 | 212 → 337 | 184 → 309 | 3 | +125 | 85925 |
| FernSwap | `ec1c9b484` | 20 → 31 | 270 → 843 | 229 → 802 | 6 | +573 | 86498 |
| SalonSwap | `923f0c96c` | 61 → 37 | 118 → 37 | 116 → 35 | 1 | -81 | 86417 |
| GardenSwap | `c002b96bd` | 0 → 1 | 0 → 120 | 0 → 120 | 1 | +120 | 86537 |
| ListeningSwap | `67b2579b0` | 2 → 3 | 124 → 350 | 122 → 348 | 3 | +226 | 86763 |
| ShoeBench | `adbd8361e` | 0 → 1 | 0 → 30 | 0 → 30 | 1 | +30 | 86793 |
| SeatKeys | `5524198b2` | 31 → 33 | 119 → 208 | 117 → 206 | 2 | +89 | 86882 |
| Sheers | `98279c3b8` | 14 → 15 | 203 → 914 | 196 → 907 | 6 | +711 | 87593 |
| DoorMarkers | `8854f3927` | 0 → 1 | 0 → 284 | 0 → 284 | 2 | +284 | 87877 |
| Service | `849d68e3d` | 0 → 1 | 0 → 188 | 0 → 188 | 1 | +188 | 88065 |
| NightLights | `d86b9c1c2` | 0 → 1 | 0 → 135 | 0 → 135 | 1 | +135 | 88200 |
| **Total** | | **1004 → 476** | **2415 → 5895** | **2009 → 5489** | **45** | **+3480** | **88200** |

## Order and recovery

| Owner decision or dependency | Verification and disposition |
| --- | --- |
| Preserve journals and working controls under items 60 and 104 | Keep BedroomSwap before SeatKeys. The 42 new controls include two ignition keys linked to the replacement hearth. Including the wall controls, nine Show and nine Roll links pointed to the new projection surface. The wall buttons keep their geometry, explaining the two-row difference between gross counts and diff counts. |
| Retire the salon slider under item 108 while keeping exterior curtains and markers under items 78, 83, 84 and 97 | SalonSwap kept the wall owners and the exterior seal. Sheers installed after the closure. DoorMarkers changed 51 heads. Both the slider and reader returned when I reversed SalonSwap after removing the markers and sheers. |
| Keep the fitted study, spa, coat recess, stairs and service hosts | Privacy and FernSwap replaced separate panes and leaves. PoolEdge retained the sheet after PoolSeats. ShoeBench, GardenSwap, Service and NightLights each occupied their own reversible addition. ListeningSwap replaced the speaker pair and added the fittings under the retained music room. All recorded destinations remained reachable. |

**Order hazard reproduced outside the prescribed sequence.** At `studio/build/Build/Residence93SeatKeys.luau:104–111`, `local fire = C.part(C.one(room, Main.hearth), Main.key)` selects the currently fitted hearth. I deliberately installed SeatKeys first on a separate historical sample. BedroomSwap then failed at `studio/build/Build/Residence93DetailSwap.luau:64–69` with `Residence93: referenced original`. Restoring SeatKeys still left the older hearth referenced by `ServerStorage.SeatKeys.Replacement.Residence.SeatKeys.Primary.Switches.Ignition.ResidenceTarget`. The documented order avoids this even on retry. Keep that sequence and restore newest first. The shared restore checks the preceding snapshot after moving members at `Residence93DetailSwap.luau:122–125`.

## Limits

The final 88,200 rows are a projection. The partial fixture checksums apply only to this offline model. I did not inspect the actual ServerStorage journals, verify Studio CSG, read live checksums, review every live diff line, run full gates or test rendering and interaction in Play. Earlier independent geometry checks remain in `docs/reviews/93-apartment-install.md`.
