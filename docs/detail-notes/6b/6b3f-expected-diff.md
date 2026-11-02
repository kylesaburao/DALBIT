# 6b3-F MOONLIGHT turn: expected diff (the 6b3-F implementer, 2026-10-31; refreshed from git log by b2, 2026-11-01)

Root rebuilt: **Workspace.Dalbit.Building only** (the fit-out zones and their props; "Build the fit-out and swap",
docs/ops/build.md). No context, district or Sky Garden rebuild: 6b3-F changes no context constructor.

Sources: origin/main with 6b3-b2 merged (main at the 6b3-b2 fast-forward, 2026-11-01), b2-6b3f at 490c7591 (F3 a33c410f
and its README line). mock_snapshot.py main vs 6b3-b2 15ecef90: DONE 5 same, 0 diff.

## Last live builds

| Root | Last live sums | Commit |
|---|---|---|
| Building | studio/snapshots/building.sums 55124 / 659046827 | 6031f09a (6b2 MOONLIGHT turn 2) |
| Vertical slice | studio/snapshots/vertical-slice.sums | db1b3cb8 (turn 6) |
| Context | studio/snapshots/context.sums | 127e721b (5s); not rebuilt this turn |
| District, Sky Garden | no .sums (DECISIONS 5o-29) | not rebuilt this turn |

## Commits to studio/build and studio/context since the Building's last live build

### On origin/main since 6031f09a (`git log --no-merges 6031f09a..origin/main -- studio/build studio/context`)

None changes a built part. Every one is a runtime Kit value, a new names module no constructor requires yet, or a
generator/test edit. Main's offline build equals 6b3-b2's (below), checksum included.

| Commit | Owner | What | Built output |
|---|---|---|---|
| 7bd3e0a5, 4e64a46d | b6 | BuildNames.luau (names for runtime readers; "no writer or reader switched yet") | none |
| 2a7e2c2d | b6 | PlaceNames.luau (frozen instance-tree names; no constructor reads it) | none |
| 415aa65d | b6 | kit_source.py; moon/district/skyceiling/skygarden plan generators, outputs byte-identical | none |
| 1f3b652e | b1 | Kit.Celeb VISIT chips, ReasonText | none (runtime) |
| 5984ff10 | b1 | Kit.Celeb.Card grip | none (runtime) |
| ca6f5fb8 | b1 | Kit typing of NpcBody / club tables | none |
| 566e3416, 7aa488db | b1 | Kit staff speech lines | none (runtime) |
| cf784de8 | b1 | Kit.Npc.Anim Dining ids, Kit.Npc.Once | none (runtime) |
| b49eb240, 0c800cd2, a90f688a, 5e6f34ad | b1 | Kit.Food.Tipsy (level machine, Fx, Look, Walk, Hiccup, Chaser) | none (runtime) |
| 07ea5f13 | b1 | Kit C6 job kinds | none (runtime) |
| 2c1a2dcb | b1 | Kit Dining animation ids (stand-ins) | none (runtime) |
| 0367d3d5 | builder4 | Kit SeatServe and jeongja hops | none (runtime) |
| 6430b351, 5b742d5e | b3 | studio/context typed requires; street soundscape (StreetAmbience at server start) | none in the Building; District/StreetSound runtime only |
| 7fe60ef0, 7fecbb9b | b6 | BuildNames.GrillTables.SobanSetting (names the chunk Build/init.luau already builds as "SobanSetting"), BuildNames.CityScreens; the build mock's Enum:FromName | none |
| febf59f5, 48005cef | b6 | luau_bundle.py test runner; npc_approaches sectors, pyflakes cleanup in the plan generators | none |
| a11ab550, 7845378b | b4, b1 | Kit.ClubLife.B2B haze loops read the Plan value behind a nil check (values unchanged); Kit NPC tag lines kept | none |
| d13bc123, 62ea9311, 92f8c745, 72355a58 | b1 | Kit.Npc.LeaveGatherLimit, NpcNames, seated poses, lift wait spots (runtime) | none (runtime) |

### 6b3-b2 (on main since c45234b6) and b2-6b3f (F3, not on main)

All of 6b3-b2's studio/build edits are Kit.luau runtime values (the survey's 57-row table:
scratchpad/b2-survey-kit.md; the only Kit.Food keys constructors read, TabletPlaceTag/KeyAttribute, TabletInset and
Kit.Food.Models.Tablet.W, are unchanged). 6b3-b2's offline Building equals main's.

| Commit | What | Built output |
|---|---|---|
| 6b3-b2 commits (a64a9bbd Grill v2 ... ac264155 GrillGrate) | Kit.Food.* gameplay values, Kit.Settings LEFT-HANDED, Kit.Profile CHEF/SPILL, Kit.Npc.Tray*, Kit.Display.Edge* | none |
| ca41afc9, 6fc722b7, c7d25fef, 58bc9fc1, fefacd25, ce786bed, 80374750, 84875932, 2de20a03, b995a432, d084bee7, afca7c16, 4c6ce5ca, e70fdc51, 38fb99d6, 6892e006, 245649d7, 68d65e20, 2a47c263, 0f7c62e4 | 6b3-b2's Kit.luau edits now on main (each touches only Kit.luau under studio/build): Kit.Food.Hand, LEFT-HANDED, Eat.Bites, Pour, Tray, Place.Hold, Menu.Notice, Kit.tabletPlace moved below Kit.Food (same values) | none (runtime; mock_snapshot SAME) |
| 8b65b5e8 .. 206deada, e1e1d73d | Runtime fixes after the TestPlace2 Play runs (grill clock, FoodTray, tablets, FoodSittings); Kit.Food.Menu.Notice words | none (runtime) |
| 5607bd0a (P1) | Kit.Sound.Assets: 18 table sounds + HandMissed/HandTick; Kit.Food.Sounds; Kit.Food.Tipsy.Hiccup.Sound/Volume from Assets.Hiccup; Kit.Food.Models.BrownBottle, Spill, Finish.CrownCap/Spill; Kit.Food.Detail.Simple.BrownBottle; Kit.Food.Table.DrinkLay | none (no constructor iterates Kit.Sound.Assets; Context.luau:2004 and DistrictSound.luau:151 read by key) |
| **a33c410f (F3)** | Props.places: one empty shot glass (`Shot`, a Props.disc of D.SHOT_R x D.SHOT_H in P.Glass) per place, beside the water cup toward the diner | **+352 parts**, below |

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
