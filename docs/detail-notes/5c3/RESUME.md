# b2 resume note (2026-10-30, written before compaction)

b2 HOLDS THE PLACE for 5j, then 5c3. b3 (5d) is next in line, then b4 (6a). Keep the hold tight.

## Done
- **5j is live.**
  - 5j was merged to main at 2ce932a. The Building was rebuilt as a sibling and swapped in.
  - Rows: main 46f6ec9 (building.sums 27955 / 165926067, vertical-slice.sums 494 / 987864264).
  - Locks PASS: Building 4370/4370, Context 8794/8794.
  - Stair headroom under the landing glass: 8.00, against AVATAR_H 5.5.
  - Reported to the director.
- **5c3 is merged to main** at 5228d5e and pushed; Rojo has synced it. main also has b4's fd1d5a7 (an ArmSway id and the anims).
  - Plan checks on main: columns 2637/0, rings 342/0, spine 12.05, HWA overhead 88/0, main 141/141, lower 176/176.
  - Offline whole-building mock (`python3 studio/gates/tests/build_mock_test.py`): 50,316 parts, 379 lights, 233 shadowed, ALL PASS.
- **5c3 sibling build in the place:** 50,316 parts, 0 unanchored, 9.0 s, matching the mock. It's parked, NOT swapped, as `ServerStorage.Building_5c3Candidate`. Workspace.Dalbit holds only the live (5j) Building.
  - Per-zone diff against the live Building:
    - EastWing/Dining 498 → 6890;
    - Main: Dining 1320 → 11568, Hall 67 → 1063, Kitchen 259 → 478, Architecture +948, Restrooms +159, Lobby +86, Stair +52, Water +2, OakRaft_South 26 → 70 (G2), Furniture 64 → 0 (slice tables gone, as agreed);
    - Portal: Terrace 250 → 2702, Garden 300 → 600, Lawn 58 → 340, plus the cabana dressing;
    - Lower: Restrooms +160, Lobby +83.
  - One unintended change: Lower/Eclipse, 2 tilted parts resized (Neon 0.35×0.6 → 0.4×0.7, black 0.55×0.8 → 0.6×0.9) — the lectern tablets. The cause is duplicate Kit.Detail names, where a later 5c3 section overrides an earlier value:
    - TABLET_W/D/T: 5c1's at Kit.luau:1076, hall's at 1424;
    - TIN_R/H: 580 and 1469;
    - MEAT_CUTS: 1421 and 1655;
    - CUP_R/H: 1473 and 2127.

## Backups in ServerStorage
- `Building_Pre5j`: the 5c2 Building. Delete it after 5c3 passes.
- `Building_5c3Candidate`: the unswapped 5c3 build. Destroy it and rebuild after the fixes below.

## Next steps, in order
1. **Fix the duplicate Kit.Detail names.** Rename the 5c3 ones (hall's TABLET_* → HOST_TABLET_*, service's TIN_*, MEAT_CUTS and CUP_* → prefixed names), update their users, and add a duplicate-name check to a test. Re-run the mock; Lower/Eclipse must then be unchanged.
2. **Brief 08 item 25: DONE and merged into 5c3** (784cd09). The mock now gives 50,351 parts, 386 lights, 233 shadowed (+7 RoomDown lights). It was built by agent "item25" on branch 5c3-item25:
   - a dim, warm hidden light per private room (ROOM_DOWNLIGHTS in render_plan, Kit.Light.RoomDown, no shadows);
   - the dolsot steam on the engine's smoke texture;
   - the director's nit: name the bare 3 and 4 passed to roomTrim at Build.luau about 2528 and 2537.
   Merged to 5c3; it reaches main with the next merge. The steam change also reaches the kitchen stockpots, and the 3 and 4 are now ROOM_FACE_S/E/N/W. Its open question: north room 4's east bay (the table at 138) gets no room light, because column B3 sits between its two tables. Keep one light per room, as the user asked, and note it at the end review.
3. **The joints gate refinement** (agent "gate" on branch 5c3-gate):
   - scope by family: structural, plus Material Glass, plus Neon strips, plus named trims;
   - parallel members offset by more than their sections aren't a joint;
   - EXEMPT entries for door-leaf seams and parked panels, each with a DECISIONS row.
   
   The director requires the scope to cover the glass side rails, glass dividers and LED strips even where they aren't structural.
4. **Records** (agent "records" on branch 5c3-records): the README and DECISIONS for 5j and 5c3. Merge it.
5. **Rebuild the sibling from main** after steps 1–4, then:
   - diff it: only 5c3's zones may change, and Lower/Eclipse must be unchanged;
   - swap: move the live Building to `Building_Pre5c3` and rename;
   - gates:
     - joints, the refined version;
     - locks;
     - clearances: dining's update is merged, and its expected values are in its hand-back; chair-bounded lanes read about +0.15;
     - the walkability Play gate;
     - seat response;
   - rows: building.sums and vertical-slice.sums (the G2 raft caps change the slice);
   - captures.
6. **The joints report for the director** (one review for 5j plus 5c3):
   - joints at 0 offenders, or each exception in DECISIONS;
   - the director wants captures of the user's two cases fixed: the angled glass panels that stopped short and overlapped out of plane (the stair's sloped guards, the void balustrade and the VIP rails are the angled and cornered panel runs fixed), and the right-angle LED strip corner (the ECLIPSE glass lines at the north glass, and the VIP rail strips).
7. **Delete the backups** after the gates pass, commit the rows, report 5c3, and hand the place to the director for b3.

## The joints offenders (5j state, structural scope): 483
- About 300 are raft slats sitting 0.15 below their fascias. G2 rebuilds the slats in 5c3: re-gate.
- False positives the gate refinement targets:
  - PanelRail at h 2.10;
  - EdgeBand at h 2.25;
  - duct collar against louvre blade (96);
  - duct sides;
  - tiles;
  - CofferReveal.
- Parked portal panel frames, and the service-lift door seam: EXEMPT.
- Envelope GlassNorth Head|Mullion and Mullion|Sill at (144, 236), plane 2.0: look at it in the place.
- UMBRA coffers: deferred to the place audit.

## Gate scripts in the session (`_G`, Edit mode; they persist while Studio stays open)
- `_G.buildRun`: the full sibling build into `Workspace.Dalbit.Building_Kit`; progress is in `_G.buildProgress`.
- `_G.jointsRun2(root)`: the structural-scope joints audit; the result is in `_G.jointsResult`.

Run long jobs in `task.spawn` and poll the result. A single non-yielding call over about 20 s drops the MCP connection.

## The integration notes
/private/tmp/claude-501/-Users-kyle-Desktop-k-bbq-roblox-5c2/3429d6c0-d70e-4251-a8ca-49ce7756dbf8/scratchpad/integration-todo.md, which is session scratch: README and DECISIONS items, and the follow-ups.
