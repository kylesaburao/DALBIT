# Brief 93 · Movement journal for items 110 and 111

**Pass after two corrections.** I reviewed `cfac5ae70` through `7a2cba458` on `r93-four-extra`. The reviewed production files matched the hearth branch at `01505476f` and theatre branch at `ff2e0a7a5`. The two moves kept earlier journal members, seats and control targets intact in the historical rehearsal.

## Findings and resolution

**1. Medium — Restoring the theatre blocked the next installation.** In `studio/build/Build/Residence93PoseJournal.luau:50` at `7b79ce139`, `local slot = reference(backup, SLOT, old.part)` keeps the historical pointer. The restored stair part is back under its tier, but lines 163–167 still match the old pointer with `assert(not (change and change.archive), "Pose: referenced stock " .. item:GetFullName())`. After a successful restore with Theatre `291ece698`, the next prepare failed on `DataModel.ServerStorage.TheatrePose.Piece`. A forced failed verification left the same obstacle. Preserve the journal and admit only validated, completed withdrawal records owned by the same operation.

**2. Low — Missing screen travel could leave a control out of sync after recovery.** In the same revision, lines 87–91 accept `assert(travel == nil or typeof(travel) == "Vector3", "Pose: original travel")`. Line 24 skips an absent travel value. Lines 104–106 verify the geometry and set `backup:SetAttribute(STATE, RESTORED)`. I removed one saved `OriginalTravel` during a corruption test. The rows matched, yet one seated Roll button still had 2.868 m of travel on the reverted 2.46 m screen. Check the presence of all required travel data before applying any restore.

| Finding | Resolution in `33b346c3d`, integrated as `64d55f095` | Independent recheck |
| --- | --- | --- |
| 1 | `Residence93PoseJournal.luau:125–149` recognizes a historical Piece only after checking state, owner, target, identity, disposition and home. | Reinstall passed with the earlier journal intact. A separate reference and a Restoring record both blocked preparation. A forced verification failure returned the parts and controls to their starting state. |
| 2 | Lines 54–59 and 65–110 record and check which pieces require size and travel data before starting a restore. | Removing the same saved Roll stroke caused an error before any move. The world rows and Installed state stayed intact. Restoring the missing data allowed recovery. |

## Independent rehearsal

I inspected the changes with `git show`, scoped `git diff --check` and branch comparisons, then ran a focused in-memory test with `python3 -B` and `luau -O2`. I built the affected rooms and trim from historical constructors at `254556534`, applied the real BedroomSwap and SeatKeys exchanges from `cfac5ae70`, then loaded the integrated movement modules from `7a2cba458`. I compared original parent and target identities, transforms, sizes and control attributes alongside snapshot rows.

| Step | Gross rows out → in | Diff rows out → in | Pages | Partial assembly rows | Checksum |
| --- | ---: | ---: | ---: | ---: | ---: |
| Previous exchanges in place | — | — | — | 14,856 | 432279087 |
| HearthMove | 34 → 34 | 34 → 34 | 1 | 14,856 | 681193016 |
| Theatre | 167 → 146 | 162 → 141 | 2 | 14,835 | 971945680 |

- **110.** All 27 hearth parts and seven fitted trim parts moved. No seat or table control moved. All three ignition links retained the same target. All 72 OLED parts retained their poses, sizes and travel.
- **111.** The theatre retained all eight seats. Four seats and 24 rear control assembly parts moved with the rear row. The 21 withdrawn stair pieces left the tier owner in its original location. The same panel returned to 6.32 × 2.868 m. Nine Show and nine Roll links still pointed to it. The nine strokes matched the revised height. All nine blackout links and their travel remained unchanged.
- **Both.** I tracked 245 world references and 797 storage references, including 625 stand-ins for older links. All kept the same parents and targets. Wrong-owner restores and a hearth restore with the theatre still installed were rejected. I retried both moves with the first journals retained, interrupted a theatre transfer and resumed it. Reverse recovery reproduced the prior snapshots and original poses, sizes and strokes, then the earlier SeatKeys and BedroomSwap journals restored successfully.

## Recovery order and limits

Restore Theatre before HearthMove, then unwind earlier journals newest first. In a deliberate out-of-order probe the older compound SeatKeys restore could remove the homes tracked by Theatre while Theatre still said Installed. This follows from `studio/build/Build/Residence93SeatKeys.luau:174–176` calling `Detail.restore(root, backup, root, if compound then nil else ROOT)` for the earlier installation. The subsequent Theatre restore correctly stopped at `Residence93PoseJournal.luau:108` with `Pose: restore in reverse order`. Follow the documented order even when a prior journal appears eligible.

These counts and checksums belong to the partial offline fixture. I did not inspect Studio journals, live transforms, rendering, player reach or control behavior in Play.
