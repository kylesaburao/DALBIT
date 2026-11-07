# Brief 50: the leftovers from briefs 46 to 49

The user, 2026-11-07, on resuming: picked all four leftover groups from the last handoff ("Clean-up", "Answer check 46–49", "Optimization pass", "Open stage questions"), clean-up first. Test places: TestPlace, TestPlace2 and TestPlace3, all at main 2b4bba18 and connected.

Add nothing beyond these items. Every brief that touches Studio: never change `HttpEnabled`, never load code over HTTP.

## Clean-up (b3, TestPlace3)

1. Remove the old worktrees from earlier sessions (about 300 in `git worktree list`: siblings of the main checkout under `~/Documents/MOONLIGHT`, and ones under old session scratchpads and `/private/tmp`). Keep the main checkout and `k-bbq-roblox-testplace` to `-testplace8`. Before removing one, its branch's commits must be on origin (pushed) or already in main; one holding unpushed commits or uncommitted changes is kept and listed for the director. Branches stay on origin.
2. `studio/npc/tests/studio/npc/tests/.kitcheck/Kit.luau` is a stray tracked file and its folder's last file, so deleting it removes folders and would crash every serve. Prepare the delete on a branch and push it unmerged; the director lands it with the next planned serve restart.
3. `docs/builders/b16-staff-panel.md` still says "Not seen live": correct it from the record (HANDOFF's "Seen in Play" list).

## TestPlace2's backups (b2, TestPlace2)

4. Delete the `Building_*` and `DalbitBuild_*` backups left in TestPlace2 (a test place, not saved by anyone; reads first, then the delete).

## Answer check of briefs 46 to 49 (b1, TestPlace)

5. Fill the answer-check table (`docs/ops/briefs.md` "Answer check") for every numbered item of `46-stadium-lights-lasers.md` (1 to 83), `47-partial-rebuilds.md`, `48-tool-optimization.md` and `49-staff-pending.md`: live (sha and how it was seen or read working, naming what drives anything that moves), moved (to a named item), or dropped (with the user's words). Read the code on main, not earlier reports. Items not seen working go on one Play list for the director, who runs it as a batch. Write the table at each brief's end; the director reviews it.

## Show tool speed (b2, TestPlace2)

6. Finish `b13-r1b` (5219a54e, unmerged) per `48-tool-optimization.md` and `docs/builders/b11-show-tools.md`: rebase on main, then `--check --plain` with no diff, `eclipse_proofs.sh --plain` SAME and `rave_golden.sh` GOLDEN SAME against main, and the measured before and after. Merge if all pass; report the numbers. `b13-r1c` to `-r1e` stay dropped.

## Open stage questions (the director, with the user)

7. Rapid fire's alternate pattern lights 16 then 8 lasers: wanted or not.
8. The other open items from the last handoff: roof heads, item 48's rib crossings, the bowl's haze, 11 flashes in a sampled second, burst strobing inside fire and the STROBE BURST probe. Answers are recorded here and routed to the owning builder.

## The user's answers (2026-11-07)

9. **Roof ribs (brief 46 item 48):** "Rebuild the roof", against the rec (leave the gaps). Cross ribs across the parallel-rib gaps (widest about 25 studs), by a full roof rebuild in MOONLIGHT. Owner: b3 (the Seoul roof, `seoul_roof`, `seoul_roof_fit`; `docs/builders/s2.md`), straight to the MOONLIGHT turn with its sibling build and trial diff.
10. **Stadium haze:** "Lower it, show me", against the rec (leave it). Lower `Kit.ShowVenues.hanmadang.Haze` and send the director one before and one after capture from the same view, at the same song time, for the user to judge. Owner: b1.
11. **Burst strobe inside rapid fire:** "Keep it" (the rec). All 72 stadium lasers strobe on a peak burst, within 10 a second. No change.
12. **Failed saved-data load:** "Leave as is", against the rec (REDUCE MOTION on). Default settings, REDUCE MOTION off. No change.

## The director's calls, for the user to overrule

13. The 11 in one sampled second is the sliding window's frame rounding: the offline whole-show maximum is 10.000 a second (`docs/builders/b5-lasers.md`). The cap stays 10, unchanged.
14. The roof's joints (net +445 on the joints list) go to b3 with the roof rebuild, which passes `studio/gates/joints.luau` for the roof. The 32 older Below items stay on the list, owned by the building code area, for a later brief.
15. "Rapid fire's alternate 16 then 8" and "roof heads" are in no doc as stated. b1 identifies each during the answer check; the director asks the user only if it's a visible change.
