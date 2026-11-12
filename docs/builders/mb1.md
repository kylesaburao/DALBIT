# mb1: monetization and player shifts (brief 61)

**Area:** brief 61 items 25 to 38 and 42 to 58 (its mb1 parts) (`docs/prompts/61-monetization.md`): the store core and every Robux purchase, MOON
packs and gifts, VIP and Double MOON, the premium line and the VIP set, the MOON panel's STORE tab, server moments,
VIP booths first, photo mode extras, player shifts (the 6c2 port) and the role locks. Reports to m1 (the monetization
director), never to the user or director-1. Every helper runs on Sonnet. No test place: offline only.

**Files owned:** (now g2's: g2 owns DalbitWork, DalbitProfile, the MOON panel and the tool-job files; mb2.md's state.
The list below is the hand-over record.)
- `studio/services/ServerScriptService/DalbitProfile/` and `studio/services/ReplicatedStorage/DalbitProfile/`: the
  profile, MOON and the shop, and the store (the one MarketplaceService owner).
- `Kit.Store` and `Kit.Profile` (not `Kit.Profile.Display`, which Build reads) in `studio/build/Kit.luau`; the items
  in `studio/build/Catalogue.luau` (not `Slots` or `PartSlots`, which `district_plan.py` parses). No constructor reads
  these, so they merge with their scripts.
- The MOON panel's tabs in `studio/player/client/Moon*.luau`, photo mode's extras in `studio/player`.
- The moment entries in `studio/sky` and `studio/club`, the VIP booth hold in `studio/npc`'s seat claims.
- Player shifts: `studio/services/ReplicatedStorage/DalbitWork`, `studio/services/ServerScriptService/DalbitWork`
  (new folders), the WORK and DECKS clients in `studio/player/client`, StaffBus seams in `studio/npc`.
- `studio/anim/out/premium`: SKY STEP, FLOAT, FIREWORK CHEERS (the user uploads them).

**Decisions:** brief 61 "m1's decisions on mb1's survey" and DECISIONS b61-1 to b61-35. In short: multipliers round
each grant to the nearest whole, halves up, and apply to play only (DAILY, VISIT and TEAM count as play; goals, FIRST
NIGHT, rank-ups, set rewards, milestones, packs, gifts, refunds and the welcome never). GIFT for Robux items and Gift
MOON hides when either player's IsPaidItemTradingAllowed is false. Gift intents are saved in the buyer's profile before
the prompt. A paid consumable is never refused after the charge, and an owed moment re-queues on rejoin. `Kit.Work`
lives in `DalbitWork`'s `WorkConfig`. The ECLIPSE player deck is built with CROSSFADE off (the hall deck keeps it); an
event or B2B set takes the deck back and clocks the player out (D6). HYPE plays the licensed cheer 9120974708 at both
decks. Ranks are CREW, SENIOR, LEAD (item 49). Role locks have no trial (answer 43).

**Rules learned (keep):**
- The club's saved show data hashes 183 input files (list from
  `docs/detail-notes/45-precomputed-shows/tools/generate_numerics.py`'s manifest `dependencies`, e.g.
  `studio/npc/client/NpcNames.luau`, Garments, HouseLookData, StaffLines, SeatPrompt). Never edit one: put new names
  in your own module, and check `git diff --name-only origin/main...HEAD | grep -Fxf <list>` plus
  `studio/club/tests/prepared_freshness.py` before every merge.
- `Catalogue.Slots` must stay one statement (`Catalogue.Slots = { ... }`): `studio/context/district_plan.py` parses it
  with a regex, and a StyLua reflow broke 14 seoul suites once. Never run StyLua over whole `Catalogue.luau` or
  `Kit.luau`; format only your own lines (Kit's StyLua hunk count is ratcheted).
- `FindFirstChildWhichIsA("Class")` keeps the child's type and is not a literal access; `FindFirstChildOfClass` with a
  literal counts against the gate.

**Worktrees and branches** (session scratchpad `mb1/`; every branch below is merged to main and can be dropped):
`wt` (mb1-61), `core`, `parts`, `photo`, `work`, `workclient`, `shifts`, `booths`, `hooks`, `store`, `earn`, `moments`,
`storetab`, `mesh`, `seams`, `hooks2`, `front`, `dj`, `roles`, `docs`, `anim`, `coat`, `mixseam`, `stats`, `mixfit`, and
`mainchk` (a detached check tree).

**Live on main** (synced to MOONLIGHT by Rojo; nothing Play-tested, no test place this session):
- 1d4e109d: the premium animations in `studio/anim/out/premium` (SkyStep, Float, FireworkCheers).
- 5706c230: the shift pure rules (`ReplicatedStorage/DalbitWork`).
- 1ede4929: SkyMoments (`studio/sky`) and ClubMoments (`studio/club`).
- c63bc8e2, 65098549: the VIP booth hold (`studio/npc/VipBooth*`).
- 9b9555e4: the `Dancing` character attribute (`EmoteNames.State.DancingAttribute`) and
  `ServerStorage.DalbitFood.OrderPlaced`.
- 696ed198: the store train: the store core, packs and Gift MOON, VIP and Double MOON with multipliers and the gold
  title, the VIP set and nine premium items with worn effects, the moments queue with VIP's free confetti, the STORE
  tab and MoonTabs, Robux prices in SHOP, photo extras and their pass, ProfileApi.
- 53e5e5f0: the runtime mesh switch (ProfileMeshes, ProfileMeshRules, ProfileMeshCache) over mb3's CatalogueMeshes.
- 84b6fc5e, c204b3c4: ProfileApi Kind Order, the PerfectPiece hook (GRILL MASTER), `read().umbraFound`.
- 3fc0bf73: player shifts: the time clocks and WORK panel, every role's jobs, the front roles (coat check, security
  WAVE IN and HOLD BACK, VIP host WELCOME, SEAT VIP, POUR TOWER), ECLIPSE bar NPC orders, the 2-minute guest floor
  (`FrontConfig.GuestFloorSeconds`), the hall deck (CROSSFADE) and the ECLIPSE deck, HYPE with the cheer, the DROP job,
  the pay hook (JOB 5, SHIFT 50), FIRST SHIFT, ranks with piping and LEAD titles, TEAM with the kitchen card and the
  pass's moon glyph, the role locks (MOON or pass), the idle clock-out; the records (README sections 34 and 35, DECISIONS
  b61, this file).
Every Kit.Store id is nil until the user creates the passes and products, so every Robux row shows unavailable and
the role passes can't be bought yet (MOON unlocks work).

- b04d2f3a: a full coat rail's floor guest collects the oldest NPC coat (FrontRules.oldestCoat, rekey), RETURN COAT pays.
- 0fb6382c: WorkGoal.attribute(names) reads mb2's GoalsNames.Attr.Work, passed in by WorkHud.
- 4dd0da09: mb2's MIX seams: DeckHooks (ServerScriptService.DalbitWork: bind { played, padFired, stopped } -> unbind,
  hype(player)), wired through Decks and Work.server (no require of DalbitMix); WorkClientNames.Gui.MixSlot on the DECKS
  plate; ProfileApi.bump(player, stat, delta) (stat-only, no MOON); Kit.Profile.Counters greatSets (a STATS Work row,
  GREAT SETS, kept by m1 for the user to overrule) and the title HEADLINER (greatSets 10).
- e725df8d: MixSlot grows to its content (AutomaticSize Y), hides its section while empty and refits the plate; MixHud
  parents its strip only while a track has a target.

- 646aa6164 (g1, brief 61 item 52): THE LINE seams: `DalbitWork/LineHooks` (bind { began, holdBegan, step -> boolean before
  the advance, finished(player, ticketId) -> mark? written on the payload under LineRules.payloadKey(), stopped on every
  exit }), `LinePress`, `WorkNames.Request.Hold` (the WorkPrompts hold prompt: HoldDuration = LineRules.holdCap, Hold on
  begin, one Do per hold on release or trigger, `WorkHoldPress`), `WorkConfig.Cook.Holds` derived from holdCap;
  `Kit.Profile.Counters.perfectDishes` (counter only; the STATS row waits on the user) bumped by g2's Line through
  ProfileApi.bump; HEAD CHEF `earn = { any = { Cook shifts 25, perfectDishes 40 } }` (ProfileRules.holds `any`).
- db7b0ebfd (g1, item 57): TABLESIDE staff paths: `DalbitWork/TablesideHooks` (bind { offerable, start, turn, take, can,
  finished -> (done, paid), stopped }; attachOnShift/onShift for FoodMeals.setOnShift), `TablesidePress`, `TablesideRules`;
  Verb.Grill in COOK, SERVER, LOWER SERVER, RUNNER; offers Grill/Turn/Take/GrillDone at the table's Grill spot (DONE is a
  table prompt after the first act, director-accepted); the job taken by Service.take matched by TableJobs.party (the chip's
  verb is the role check, no JobRoles.GrillFor.Cook); an unpaid finish runs Service.finish without done; the idle drop
  line NOTHING TO GRILL YET. g2 binds both hooks.

- 2026-11-11 session (builder g1, gameplay director "main"), all on main:
  - b7bf2ca48: Kitchen.STATE names; Jobs and JobPress compare tickets against Kitchen.STATE.Ready (the PASS card and Match
    were dead: Kit.Food.Kitchen.Ready does not exist).
  - 5d4760e69: ClubMoments.inEclipse over Kit.clubBox (confetti could never be bought); LinePress.stamp creates the
    payload on an NPC party's ticket; TablesidePress matches GrillFor jobs by TableJobs.party with the Grill spot;
    TablesideHooks.grillStaff; the Work tick loop guards each step (warns once per distinct error).
  - 2fdb32550: TopStack (top-centre pill stacking: ON SHIFT, its line, GOALS; Dj after Goals is g2's); the ON SHIFT
    pill's second row shows the work goal only when it belongs to the shift's role (GoalsWorkId, items 84-87).
  - 47c5a9b5c, af3c80251: the player-DJ seams (items 59-93): DeckHooks seat/unseat(Outcome Completed, Forfeit,
    Left)/job/active/may/busy/renew/claimHall/line/remove; DeckSeats; the Forfeit and Completed ClockOut reasons
    through ProfileShift; item 79 on our side (a DJ without the "Dj" unlock earns nothing, Completed never unlocks).
  - bc4f42c11: studio/sound hand-over: Playlists.hand(zone) -> (key, start) / release(zone, endsAt), Handed_<zone>,
    MusicSync holds a handed zone, setList waits for the release; the STAFF panel's PLAYER DJ ON with REMOVE DJ /
    REMOVE AND BAR and /dj remove (SkyDj -> DeckHooks.remove); RoomAt (ReplicatedStorage.DalbitSound.RoomAt).
  - 258fcf72e: the DJ console prompt on the hall side (MixLineSpot, tested on Plan); DeckHooks.may waits for Work's
    attach (30 s); WorkAccess.mayRole true for STAFF before the profile loads.
  - 7391c25f8: the wide MOON panel (items 83, 107-113, 121-128, 132, 134-136) and the HUD button roles (item 112:
    Primary, Secondary, Tertiary, Spend, SpendMain, Robux, RobuxMain, Danger; RobuxGreen and DangerRed, HUD only),
    selected tabs at a 14% Led tint, house-wide 44/52 px targets, day glass outdoors; see "MOON panel" below.

  - Icons: 24 store icons in /Users/kyle/Documents/MOONLIGHT/uploads/icons-61/ (12 from the generated meshes, item 113),
    upload_list.md beside them.
- Item 88 (tool-based jobs): slice 1 is on main (ce11e5fa0); its files are g2's now.

**MOON panel (shipped whole):** MoonLayout (scales p and s, modes, lanes, compact rect), MoonType tiers, MoonCard,
MoonScroller, MoonParts, MoonPreview/MoonPreviewRules (ViewportFrame previews, live budget 2 wide / 1 compact, lit-look
glow frames), MoonPaneRules/MoonPane (States A-S; CONFIRM with the price; gifts confirm the recipient by name; answers on
DalbitProfile's Result remote with GiftTargets, BuyAnswerSeconds timeout), MoonShopTab/MoonOwnedTab, MoonStoreTab
(focusOn), MoonAlbumTab/MoonStatsTab/MoonEventsTab on MoonContentRules, MoonGlass (day glass outdoors), MoonInput
(LB/RB/B), the tab contract (MoonTabs.register sizing Full/Pane/Content), TopStack rows and the staff banner hidden while
open. Plan and gaps: the build plan was a scratch file; the decisions are brief 61 items 134-136.

**Open items:**
- Nothing is Play-tested by us (item 137: the user plays it). Expect findings on: the MOON panel at every size, previews
  and the glow, gamepad focus rings, the DJ console prompt's reach, the hand-over (two clients), the STAFF PLAYER DJ ON row.
- MOON panel gaps: MoonPane does not draw MoonStoreRules' PaneItem.extras (VIP set and filter tracks, moment rows, perk
  lines, "BECOMES"); FULL and ECLIPSE ONLY replace a tile's price; MoonFixture skipped; the body cross-fade not built;
  README section 30 not updated; MoonPaneRules is ~930 lines (split before adding); a VIP title draws in Led (needs a
  HudText colour role from its owner).
- DJ: SkyStaff is set after an async group check (a staff player can be refused for a moment at join); access.locks has
  no profile before it loads (the DJ chip may draw locked); the NPC DJ may flicker once at a handover (a studio/npc
  transfer call fixes it); `Sky.server.luau` is over the split size (1,021 lines); Workspace.README's sound section
  lacks Handed_, hand/release and RoomAt.
- `Profile.server.luau` (961 lines, not --!strict) needs a split and a typed rewrite before more is added.
- PERFECT DISHES: counter only (the user, items 84-87); no STATS row.
- `sky/tests/drones.luau` fails on main since the Towers regeneration (a swarm's clearance from the towers): not ours.
- The user's ids: passes and products into Kit.Store; mesh ids (mb3's area); the three premium animations' ids, then their
  catalogue and DanceBeats entries for SKY STEP and FLOAT.
- SEAT VIP serves VIP-pass players at the host desk only; no NPC party is routed to a VIP booth.
- `HostDesk.luau` is 1,209 lines and still wants a split.

**Next steps for the replacement:** the user's Play findings come back as new work; then the open items above.

## Item 37 Play list
- Store: test purchases of each pass/pack/moment/premium item; gift to a scripted second participant (incl. leaving before receipt); Pass_* attributes; GIFT hidden by policy.
- Moments: drone show queue, confetti only in ECLIPSE, NEXT/FULL, everyone's banner, VIP free daily confetti.
- VIP booths: held only while empty and a VIP holder in the club; RESERVED prompt for others; NPC parties skip; nobody moved.
- Photo extras: filters/frames/stamp on the photographing client; dimmed with price without the pass; frame and stamp in the shot.
- Worn fx: lightstick beat pulse in ECLIPSE (UNBROKEN and HOLO), aurora drift, halo breathe; reduce motion holds them.
- Meshes (items 50-51): CreateMeshPartAsync with rbxassetid ids on server and client; CreateSurfaceAppearanceAsync map keys; MeshPart Size scaling; axes match item frame; liquid X-up and setFill; welds; fx tint on glow meshes; SurfaceAppearance survives Clone; failed create falls back with one warn; Displays re-show after ready; shop card mesh preview; a shared mesh (SilkScarf, TongArms, TongHinge) downloads once.
- MIX seams: DeckHooks played (mixed only on the deck's pick), padFired, stopped on every stop path; MixSlot grows and the DECKS plate refits; HEADLINER at 10 great sets.
- Shifts: a shift in each role; clocks at main (43.8,150.65) and lower (46.65,164.2); idle clock-out; NPC leaves/returns; ECLIPSE deck (Hina steps aside, swaps pause, FULL in B2B); hall crossfade; HYPE shake in ECLIPSE.
- Roles: a locked chip shows UNLOCK with the MOON and pass prices; a MOON unlock spends once; STAFF use every role; the rank word on the ON SHIFT pill; SENIOR and LEAD piping; RANK UP toast once.
- TEAM: a cook to server to player diner chain pays +5 TEAM each; the "FROM THE KITCHEN" card on the tray; the moon glyph on the pass ticket.
- Front roles: coat rail and tickets, WAVE IN, HOLD BACK on a celebrity's fans, VIP WELCOME, SEAT VIP, POUR TOWER, ECLIPSE bar NPC orders, the 2-minute guest floor at a Low crowd; full rail: the floor guest collects a coat, RETURN COAT pays; HYPE cheer (9120974708) loudness.
