# builder5: where I am (2026-10-31, before compaction)

Read after compaction, with brief 24 items 3-7 (`docs/prompts/24-npc-nopath.md` on main) and brief 25 with its
answers 1-3 (`docs/prompts/25-6c-progression-and-roles.md` on main). Phase notes: `notes.md` (this folder).
Director: `k-bbq-roblox-93`. Peers: builder2 (6b1 food, branch `b2-food`), builder4 (6b2, `23-builder4`), design1.
Rules picked up today: no time estimates (describe scope); EventsHud delete approved (below).

## Brief 24 (NPC walking), priority over 6c1

- Items 1-2: done and on main (8d51b3d; DECISIONS 24-1, 24-2 with the Play results). Branch `24-builder5`.
- Items 3-4 (stair guard, vase plinths): cause found in code, read-only (no fix yet): NpcWalk's lookahead
  advances through the 0.3 glass guard (no line-of-sight check), and its sidestep has no clearance check, so bodies
  slide along the east flight's outer guard (`EastFlightOuter`, x 88.15; the brief says "west" but it is the east
  flight's outer guard) and wedge in the 2.0 gaps and 1.4 strip at the plinths. Fix (sent to the steering core
  agent): sight-gate the lookahead, clearance-gate the sidestep, count progress toward the goal.
- Items 5 and 7 (manners, formations) plus 3-4's fixes: the STEERING CORE subagent, worktree
  `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-24-steer` (branch `24-steer`), owns NpcWalk.luau, new NpcManners.luau and
  NpcFormation.luau (pure), their tests, and a `Kit.Npc.Manners` block. Not finished at compaction; if its work is
  uncommitted there, check `git -C` that worktree's status and finish or re-brief.
- Items 6 (lift-hall waiting spots) and the Life side of 7: the HOUSE INTEGRATION, not started. It waits for the core's
  API. Owns Life.server.luau and HouseRules.luau (lobbySpots becomes waiting spots along both lift walls, a step back
  from the doors, facing them, ~3 apart, clear of call panels and the middle line, from each hall's built geometry:
  150, 151, 181 and G's CoreG); party walks follow a leader with the core's formation call.
  Brief 26 (builder3, a071815): lifts get car numbers and a locked car per hall call. The waiting spots are grouped per
  door (selectable by car), and a waiting party stands by its assigned car's door. builder3 agrees the hook with me
  (proposed: Lifts.assignedCar(floor, dir) -> car or nil; nil means any door).
- Crowd mode (the user): no keep-right, buffer or formation inside named zones from Kit.Npc (ECLIPSE by Kit.clubBox,
  the waiting spots, bar queues); avoidance only stops overlap.
- Agreed with builder2: manners live inside NpcWalk, on by default, `opts.manners = false` for exact moves. Life's
  face() PivotTo and the station settle MoveTo stay outside it. builder2 sets `NpcBusy` (working: standing obstacle)
  and `NpcCarry` (tray in hand: right of way, keeps its pace; the food loop has ~5 s of slack at full load) as
  `Kit.Npc.BusyAttribute` and `CarryAttribute` on b2-food bc4d891. Whoever lands second drops the duplicate names.
- Then: one Play run in TestPlace5 with a full Evening crowd (TestPlace5 is an empty place: a subagent builds the
  Building from the kit first, unsaved, and writes the changed scripts over it by MCP); report NpcWalk stats against
  today's (noPath 33, stepOuts 12, stuck 1) and Wait fallbacks at full load; check the stair rect (x 76-88, y 62-92)
  and the plinth band (x 75-89, y 92-98) as the investigation described. Merge scripts to main when it passes.

## 6c1 (offline until the director releases MOONLIGHT for 6c, after 6b1 and 6b2)

Branch `6c-builder5`, pushed as `origin/6c1-builder5` (don't force-push the old `origin/6c-builder5`).
- Done: Catalogue.luau (65 items), Kit.Profile (with `Client`, the server and panel contract), ProfileRules plus 26
  tests, the phase notes; the Shop animations on main (9495cb5) and their uploaded ids on this branch
  (`Kit.ClubLife.Anim`'s six dances, `Kit.Profile.Emotes`, `Catalogue.Anims` by item id). The Play run must confirm
  they load and play.
- Profile server: merged here (9f72c7f, from 6c-server 0c4f5d8); decisions 16-23 in notes.md; not yet run in Studio.
- Was running at compaction: the PROFILE SERVER subagent in `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-6c-server`
  (branch `6c-server`): Profile.server.luau, ProfileAreas plus tests, Kit.umbraBox with MusicRooms reading it, the
  welcome rule (granted in merge whenever stored is nil), hooks (MealComplete, CardGranted, ToastedWith, ToastDone,
  GiftDelivered, FoodBus.setGiftRule, Setting.equip), the title billboard, and brief 25 answer 3 (STAFF use every
  item through one "owns or staff" owner; tests for grant, revoke, gift). The MOON PANEL subagent in
  `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-6c-panel` (branch `6c-panel`): MoonHud plus MoonRules plus moon.luau,
  the toast, EVENTS folded in as the fifth tab, EdgeButtons "Settings,Staff,Dance,Emote,Moon,Photo", the edge and
  events tests, rules.md and README 29 and 30. Both branch from 5645ccf; merge them into 6c-builder5 when they report.
- Next: the wearables and table flair parts (Catalogue.Parts; Garments.luau's pattern from 6a-14; the clients'
  TableDetail.flair; the look-check), dimmed unbought entries in DANCE and the emote wheel opening SHOP, the
  boutique (district_plan.py) and the vitrine (render_plan.py), crops to the director first, then 6c1's Play run.
- Interfaces: builder2 (b2-food 7c9a6c6 and later): Setting.equip, flairOf (flair built on clients via
  TableDetail.flair); FoodBus.setGiftRule and
  gift; GiftDelivered; MealComplete; ToastDone(key, players, count, kind, meals: each player's served meal id or
  false); StaffBus clockIn/clockOut (6c2);
  MenuData's `unlock = "Profile_UmbraFound"` for AFTER DARK. builder4 (23-builder4): Kit.Celeb.Stars ids,
  CardGranted, ToastedWith, Celeb.grant(restore), Celeb.hold(player, starId or nil).
- EventsHud: the user said yes ("delete and I will reconnect"): delete studio/player/client/EventsHud.client.luau and
  EventsHud.meta.json at 6c1's merge, batched with any other deletes or renames; message the director right before
  merging, and merge only after the director releases MOONLIGHT for 6c.
- The UMBRA FOUND badge id is in Kit.Profile.UmbraBadgeId (272749317585306, the user's, 2026-10-31).

## State (2026-10-31, latest)

- Brief 24: done, on main at ab9320e9, accepted by the director. Follow-ups on main: Life arrival waits for its guests
  to enter (0566e462, 8e1a473c: Kit.Npc.ArriveEntryWait, ArriveLimit counts it and Lifts.SettleHold); Streets' walkTo
  keeps on the walker's liveness, so the G-landing street warnings (stream drops) are gone (0f97ec86).
- 6c1: branch 6c-builder5 at dfc58b52 (pushed as origin/6c1-builder5), with the flair wiring (server Setting.equip,
  client TableDetail.flair), the SHOP scroll settle watch and DancePlay.loaded, and the item looks merged. All
  offline tests pass. The director accepted both deviations and said carry on with the re-check.
  - Running: the boutique look subagent in the 6c-shops worktree (black glass and walnut with Palette brass, mirrors,
    lighting, readable item scale, the MOONLIGHT BOUTIQUE fascia laid out like LiftBuild.directoryLayout, the vitrine's
    light throw and ObjectText): merged at abfcff04.
  - TestPlace5 is at abfcff04 (the director restarted its serve after the tests/parts.luau rename crashed it; the DR
    check is reported with no exclusions). After the director confirms the reconnect, run the re-check:
    flair at the table, scroll units (CANVAS_PX may need scale.Scale), DeepBow first play,
    DANCE width on a phone, the boutique capture (the director wants it before the merge), the item look-check, and
    the Bloom A/B frames for the glowing head (report only; Lighting is frozen).
  - MOONLIGHT turn: moonlight-turn.md (stop the serve first; one commit with four deletes: EventsHud script and meta,
    the ProfileParts stub, builder2's FoodModels stub, builder1's SettingModels stub, rebuilt on the final head;
    whole district built as a sibling, trial-diffed, swapped with a DalbitDistrict_Pre6c1 backup; report on any
    _Pre5o backup before deleting it). Tell the director before the EventsHud delete; merge only after release.
    origin/6c1-merge-prep (4105bc27) holds the EventsHud delete.
  - Waiting on builder2: TableDetail rebuilds entries when a flair builder registers late (sha pending).
- 6c2: worktree k-bbq-roblox-6c2, branch 6c2-builder5. Slice 1 committed (Kit.Work, WorkRules, JobRules, DeckRules
  and 19 tests; StaffBus seams in Life; the slice 2 contract at a8705346). Slice 2 agents (work server, WORK HUD,
  DECKS) are building there; review and commit when they report. Party seating and booking are builder1's (brief 29);
  the HostDesk hook agreed with builder1: setPicker(fn or nil), isHost, openHost, record { id, players, party, size,
  at } (builder1's branch 29b-builder1).
- 6c1 re-check (TestPlace5 at abfcff04): passes on function (scroll, the ten animations, phone rows, boutique anchors and
  prompts, the console). Flair unequip failed there only because builder1's 1b30f4e3 isn't in abfcff04; it is in
  a8428e13. Bloom is closed as skin colour (the director). The look fix round 2 is running in 6c-shops. When it lands:
  merge, send the director the sha with an unfiltered DR check, then a short capture pass. 6c1's MOONLIGHT turn comes
  after builder4's and builder1's.
- 6c2: origin/6c2-builder5 at 65a0af2d (merged with 6c1 and main; all tests pass). It stays offline until the user starts
  6c2. The director holds the seams for Sound, ClubLife and builder2 in its handoff (6d4fc8f5). When 6c2 is on main,
  send builder2 the main sha (Food reads payload[Kit.Work.Bar.LookKey]). builder1 sends 29b's sha; HostDesk's names
  are unchanged, a request now expires (the panel re-reads on Changed), and freeTables offers a booker's room tables.
- 6c1 done offline and in Studio (origin/6c1-builder5 at 63676cd3; TestPlace5 at 5421f5ec). The look round is closed:
  the open list of seven went to the user through the director, and nothing is fixed unless the user asks. Waiting for
  the director to release the MOONLIGHT turn (after builder4 and builder1), then follow moonlight-turn.md.
- MOONLIGHT turn (the director, 2026-10-31): builder1 now, then builder4's 6b2, then me once builder4's is saved. Ready
  branch origin/6c1-moonlight (f5febbd0: main da956933 merged, the one delete commit 4041b3bc, the final numbers in
  moonlight-turn.md). At the release: (1) merge the final main into 6c-builder5 and rebuild the delete commit on it;
  (2) send the director the sha and the unfiltered DR list (the R100 meta.json counts as a rename to Rojo); (3) wait
  for "serve stopped" before `git push origin <sha>:main` (fast-forward); (4) after the restart and the user's
  reconnect: a Studio subagent removes the orphans, then the two trial-diffed swaps (Main.Lobby, backup
  Building_MainLobby_Pre6c1; whole district, backup DalbitDistrict_Pre6c1; ask before any _Pre5o); (5) the locks
  gate, building.sums, the slice, one Play check, then report to the director for the save.
- At the turn: no capture set (the user's standing rule), and suites and gates run in the background with a log and a
  Monitor, never inline sleeps or pgrep loops, in my session and in agent briefs (docs/BUILDER.md).
- 6c1's MOONLIGHT turn is done (2026-10-31): main fea2250a (code and the deletes) and ae7411ff (building.sums, b25-51).
  Main.Lobby and the whole district were swapped, and the locks, sums, slice, part cap (196,262) and Play check pass.
  The backups are deleted. Waiting for the user's save (they reconnect Rojo first). Next: 6c2 stays offline until the
  user starts it.
- 6c1 is saved and published (the user). Before 6c2 merges, its offline code must meet docs/ops/rules.md "Code
  quality": no magic strings (names from a constant table), `--!strict` with typed APIs in new modules, small composed
  modules, no globals, and migrate what it touches. builder3's ratchet gate will enforce it.
