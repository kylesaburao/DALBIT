# Brief 93 · Apartment installation review

**Verdict — pass after one Medium correction.** I reviewed items 74–78 and 80 at `bf2ef3de1` against `254556534`. The pinned version blocks a second install after rollback. I reproduced the failure and verified the two production modules from `ee2a55724` fix it on the same assembly. This is a scoped offline verdict. Later cinema controls, pool edge work and other changes are outside this review.

## Finding and resolution

**1. Medium — A completed rollback blocks the next install.** At `bf2ef3de1`, `studio/build/Build/Residence93FitoutSwap.luau:29–31` records `reference(slot, ITEM, item)`. Lines 71–74 run `transfer(old, true)` and `backup:SetAttribute(STATE, RESTORED)`, leaving that record intact. The error path at lines 126–128 also calls `restore(target, backup, additionName)`. On retry, `studio/build/Build/Residence93DetailSwap.luau:64–69` scans all of ServerStorage and raises `error("Residence93: referenced original " .. item:GetFullName())` whenever `target ~= nil and removed[target]`.

With an intact restored journal and a new backup ready, the next prepare failed at the original `Member` for `Bedchamber`, `Dressing` and `TeaCourt`. The additive marker trial had no outgoing members and could retry. Deleting the old journal would violate item 60. Recognize only validated records of completed restores and continue blocking active references.

| Finding | Correction | Independent recheck |
| --- | --- | --- |
| 1 — resolved | `ee2a55724`, `Residence93DetailSwap.luau:63–69` and `Residence93FitoutSwap.luau:145–188` validate the restored state, target, journal structure and actual placement of both sets of members before exempting an original record. | With only those two modules substituted, all four trials installed and restored a second time with the earlier journals intact and identical forecasts. For each replacement trial, I also forced the verification callback to fail on a real outgoing member. It returned home and the journal reached Restored. A separate reference and a journal marked Restoring each blocked a fresh install before it wrote a record. Resuming restore allowed install. |

## Historical assembly and forecasts

I used `git diff --stat 254556534 bf2ef3de1`, scoped `git diff --check`, `git diff --name-only` and `git show <revision>:<path>`. No plan sources, generated Plan, Kit or snapshot files changed. I compared the earlier installation notes in `docs/builders/b1.md` and the journal owners with the outgoing members. The older fitout and Craft links target retained groups. The pickup, canopy, floor, pier and corridor work has separate targets. I found no documented dependency on the specific outgoing members.

I ran a focused in-memory Luau replay via `python3 -B` and `luau -O2` using the residence test loader, mock frame and Craft clone helpers. The earlier constructors supplied the affected suites, library, wellness, architecture, doors, core, suite trim, daybed trim and thresholds. I included representative ServerStorage links to retained groups. This exercises the old geometry directly, beyond the simulated earlier bedroom and upholstery in `studio/build/tests/residence93_bedroom.luau:134–149` and `residence93_pool_seats.luau:37–58`.

The partial assembly began with 24,940 parts, 4,811 locks, 173 seats and 131 lights. Its 25,071 snapshot rows had checksum 207037342. Each prepare left the original rows unchanged. Each installation matched its forecast and the independently read rows. Restoring in reverse reproduced every preceding row set.

| Exchange in order | Out → in members | Staged parts | Diff pages | Row change | Rows after | Checksum after |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Bedroom | 8 → 9 | 103 | 1 | +55 | 25,126 | 989016023 |
| Laundry | 3 → 4 | 64 | 1 | +3 | 25,129 | 301452404 |
| Door markers | 0 → 1 | 292 | 2 | +292 | 25,421 | 932590515 |
| Pool seats | 12 → 12 | 531 | 3 | −5 | 25,416 | 279885025 |

The four exchanges together added 345 rows in this fixture. These checksums apply only to the partial assembly.

## Owner decisions and physical checks

- **74, 75, 77 — Bedroom.** The 41-part fixed TV and hearth unit and seven attached pieces of rear trim leave together. The full replacement hearth faces the sofa. The independent 5.12 × 2.88 m OLED faces the bed, with rolling backing, guides and a weighted rail. The deployed envelope including rail depth spanned 1.062–3.997 m above the floor and did not intersect retained geometry in the assembly. From the two bed seats, four sampled heights per seat gave nearest-key distances of 1.612–1.720 m within the 2.4 m reach. All eight segments cleared collidable bedroom parts. The focused `DalbitShared/tests/residence93_reel.luau` test passed winding, alignment, crop, reversals, streaming and park.
- **76 — Laundry.** Both machines and the folding counter move. The tall linen cabinet and wardrobes stay. A conservative quarter-turn clearance box for each bezel covered U 45.942–46.708 m and V 27.907–28.605 m at heights 0.111–0.741 m and 1.051–1.681 m. Neither intersected other dressing furniture. The cycle buttons retain their respective drum links. This checks physical clearance only.
- **78 — Doors.** I counted 52 marked doors including both corridor portals, 146 recessed diffusers and 146 locked surrounds. The two-sided strips split around readers and shorten at concealed entrances. The addition introduces zero lights and leaves sensors and all six lift sets in place.
- **80 — Pool seats.** Eight frames and four foot welts change. The replay passed checks for all 17 seat poses and attributes, 14 reciprocal partner endpoints and four retained lights. The dry furniture uses wood slats and leather. Tea tables, wet seats and sauna seating remain separate.

## Evidence limits

This assignment excluded Studio and full runs. I could not inspect the actual installed journals, compare live snapshot rows, check Workspace for stray parts, run live locks and joints gates, or verify rendered trim, moving hardware and player interaction in Play. I did not regenerate unchanged plan outputs or compare captures. The journal recheck isolates the correction and does not cover the intervening development branch.
