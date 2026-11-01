# 6b3-F MOONLIGHT turn: expected diff (the 6b3-F implementer, 2026-10-31; refreshed from git log by b2, 2026-11-01)

Root rebuilt: **Workspace.Dalbit.Building only** (the fit-out zones and their props; "Build the fit-out and swap",
docs/ops/build.md). No context, district or Sky Garden rebuild: 6b3-F changes no context constructor.

Sources: origin/main with 6b3-b2 merged (main at the 6b3-b2 fast-forward, 2026-11-01), b2-6b3f at 32f2c938 (F3 155f4ce2
and its README line). mock_snapshot.py main vs 6b3-b2 485687b7: DONE 5 same, 0 diff.

## Last live builds

| Root | Last live sums | Commit |
|---|---|---|
| Building | studio/snapshots/building.sums 55124 / 659046827 | adadfbb2 (6b2 MOONLIGHT turn 2) |
| Vertical slice | studio/snapshots/vertical-slice.sums | b3ba4413 (turn 6) |
| Context | studio/snapshots/context.sums | 47783c58 (5s); not rebuilt this turn |
| District, Sky Garden | no .sums (DECISIONS 5o-29) | not rebuilt this turn |

## Commits to studio/build and studio/context since the Building's last live build

### On origin/main since adadfbb2 (`git log --no-merges adadfbb2..origin/main -- studio/build studio/context`)

None changes a built part. Every one is a runtime Kit value, a new names module no constructor requires yet, or a
generator/test edit. Main's offline build equals 6b3-b2's (below), checksum included.

| Commit | Owner | What | Built output |
|---|---|---|---|
| 888bce08, 57a2b3c6 | b6 | BuildNames.luau (names for runtime readers; "no writer or reader switched yet") | none |
| 5fd04e36 | b6 | PlaceNames.luau (frozen instance-tree names; no constructor reads it) | none |
| eb3d7dcb | b6 | kit_source.py; moon/district/skyceiling/skygarden plan generators, outputs byte-identical | none |
| aa9306b2 | b1 | Kit.Celeb VISIT chips, ReasonText | none (runtime) |
| b65ff556 | b1 | Kit.Celeb.Card grip | none (runtime) |
| 10ceaa69 | b1 | Kit typing of NpcBody / club tables | none |
| 6ae4b137, 840861c3 | b1 | Kit staff speech lines | none (runtime) |
| e895f11c | b1 | Kit.Npc.Anim Dining ids, Kit.Npc.Once | none (runtime) |
| 58ddec62, af7d7af0, 1472355c, bf65525f | b1 | Kit.Food.Tipsy (level machine, Fx, Look, Walk, Hiccup, Chaser) | none (runtime) |
| 36d65334 | b1 | Kit C6 job kinds | none (runtime) |
| bb2454de | b1 | Kit Dining animation ids (stand-ins) | none (runtime) |
| 7256f3fd | builder4 | Kit SeatServe and jeongja hops | none (runtime) |
| df113d5a, fe4de9de | b3 | studio/context typed requires; street soundscape (StreetAmbience at server start) | none in the Building; District/StreetSound runtime only |
| 2810adfc, a4f01ad5 | b6 | BuildNames.GrillTables.SobanSetting (names the chunk Build/init.luau already builds as "SobanSetting"), BuildNames.CityScreens; the build mock's Enum:FromName | none |
| 6ab16731, c93f9684 | b6 | luau_bundle.py test runner; npc_approaches sectors, pyflakes cleanup in the plan generators | none |
| 5d3bdab9, 52ca5cde | b4, b1 | Kit.ClubLife.B2B haze loops read the Plan value behind a nil check (values unchanged); Kit NPC tag lines kept | none |
| dfd098de, a264ceac, 29bfc08a, b41f46ef | b1 | Kit.Npc.LeaveGatherLimit, NpcNames, seated poses, lift wait spots (runtime) | none (runtime) |

### 6b3-b2 (on main since c305a18e) and b2-6b3f (F3, not on main)

All of 6b3-b2's studio/build edits are Kit.luau runtime values (the survey's 57-row table:
scratchpad/b2-survey-kit.md; the only Kit.Food keys constructors read, TabletPlaceTag/KeyAttribute, TabletInset and
Kit.Food.Models.Tablet.W, are unchanged). 6b3-b2's offline Building equals main's.

| Commit | What | Built output |
|---|---|---|
| 6b3-b2 commits (497e1850 Grill v2 ... cc2b63c7 GrillGrate) | Kit.Food.* gameplay values, Kit.Settings LEFT-HANDED, Kit.Profile CHEF/SPILL, Kit.Npc.Tray*, Kit.Display.Edge* | none |
| 1847bcec, 302cc6b0, fea16af1, 94fde6e2, 9a92e980, 45ad6c48, db82cf6e, 979f6edf, c9f93792, 6e58088e, e5ff8dc1, bdb1fdd8, 4000b11e, 88b0653c, 2b3bce9f, c9db4e2b, 9bed497b, 944419c8, 0af29e5d, 0fa2e79a | 6b3-b2's Kit.luau edits now on main (each touches only Kit.luau under studio/build): Kit.Food.Hand, LEFT-HANDED, Eat.Bites, Pour, Tray, Place.Hold, Menu.Notice, Kit.tabletPlace moved below Kit.Food (same values) | none (runtime; mock_snapshot SAME) |
| 53ce5ccc .. 367575c3, c86c9488 | Runtime fixes after the TestPlace2 Play runs (grill clock, FoodTray, tablets, FoodSittings); Kit.Food.Menu.Notice words | none (runtime) |
| b9e424b8 (P1) | Kit.Sound.Assets: 18 table sounds + HandMissed/HandTick; Kit.Food.Sounds; Kit.Food.Tipsy.Hiccup.Sound/Volume from Assets.Hiccup; Kit.Food.Models.BrownBottle, Spill, Finish.CrownCap/Spill; Kit.Food.Detail.Simple.BrownBottle; Kit.Food.Table.DrinkLay | none (no constructor iterates Kit.Sound.Assets; Context.luau:2004 and DistrictSound.luau:151 read by key) |
| **155f4ce2 (F3)** | Props.places: one empty shot glass (`Shot`, a Props.disc of D.SHOT_R x D.SHOT_H in P.Glass) per place, beside the water cup toward the diner | **+352 parts**, below |

## The expected Building diff (offline, build_mock's mock; mock_snapshot.py --ref HEAD, and main vs tree)

Only these six rows change; every other row's count and checksum is the same:

| Row | Before | After | Delta |
|---|---|---|---|
| Main/Dining/Props | 1785 | 1943 | +158 |
| EastWing/Dining/Props | 741 | 805 | +64 |
| Lower/Rooms/Props | 541 | 585 | +44 |
| Lower/Communal/Props | 336 | 378 | +42 |
| Portal/Terrace/Props | 430 | 466 | +36 |
| Lower/HwaOpen/Props | 92 | 100 | +8 |
| (total) | 55114 | 55466 | +352 |

Each added part is a Part named `Shot` (a cylinder 0.15 high, radius 0.08, Glass material, the palette's Glass), decor
(no collision, touch or shadow), anchored, one per place Props.places builds (352: the spread settings of the grill tables and sobans, and the
communal counter's stools), standing on the table top beside that place's water cup. Nothing
moves; placeReach is unchanged.

Vertical slice: the same (544 parts, unchanged checksum offline), so vertical-slice.sums should not change.
Context, District, Sky Garden: the same offline; not rebuilt.

## Notes for the moonlight-writer

- Offline counts are the mock's. Main's offline Building (55114) is 10 under the live sums' 55124, all in
  Lower/HwaDecor (1535 offline, 1545 live); that difference predates this turn (it is on main's own build) and is a
  mock/Studio drift, not part of the expected diff. Checksums from the mock are not comparable to Studio's; compare
  counts and the row list, and in Studio compare the live root against the sibling with `S.diff`.
- Expect in Studio: only the six Props folders above gain `Shot` parts (live 1785 -> 1943 and so on, by the same
  deltas from the live counts). Anything else is outside the expected diff: stop and report.
- The runtime half of 6b3-F (scripts, Kit values) reaches MOONLIGHT through Rojo when 6b3-b2 merges to main; F3 is the
  only Build change and lands at the turn.
- F5 (devices on every surface by class, SetDown anchors, prompts removed) is not in this diff: not built (see the
  6b3-F implementer's report). If F5's anchors land before the turn, this diff must be redone.
