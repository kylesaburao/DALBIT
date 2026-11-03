# Build turn request for b1 (read-only prep by a helper for b2)

Refs: base b6f4d2de (last live build, snapshots retaken there), origin/main, b1-41-int (8 commits behind main, 163 ahead; merge-base 34ae6ff1), b1-41-runner (2 own commits on an older int, 48 commits behind int).

## (a) Expected diff: `git log b6f4d2de..origin/main -- studio/build studio/context`
This is every builder's change, not only b1's: 224 commits (103 merges, 121 non-merge). Files touched, from the log: only `studio/build/Kit.luau` for all but four commits; the other files are `studio/context/SkyCeiling.luau`, `SkyCeilingGlow.client.luau`, new `SkyCeilingQueue.luau` and its test (commits 9da28a9c, bc70da96). No `studio/build/Build/*` or `BuildNames.luau` change on main since the base. `git diff --stat b6f4d2de origin/main -- studio/build studio/context`: Kit.luau +/-1511 lines, SkyCeiling.luau 28, SkyCeilingGlow 480, SkyCeilingQueue 45, test 92.
Area tags are inferred from the subject by keyword (rough; the director or authors can correct). Merges are left out (103 of them). Newest first.

- e5bbe034 [b1 club/show] Kit.ShowCrowd and VenueCrowdRules: the show venues' crowd settings, levels and own events (brief 42 answers 34, 36, 37, 4
- 47636fd9 [b1 club/show] Brief 41 item 17: one song-registration path
- 5b665dce [b1 club/show] Brief 41 answer 9: the heads' cues from TrackCues (RaveShow.trackCues, Kit.ClubLife.Show.Cues); Show.Heads on
- 03a9a9cd [food, tools, celeb] Held items grip at the hand's grip attachment (brief 41 answer 10)
- c8654ca6 [b1 club/show] Brief 41 item 13: bus speed as a share of ClubRig's caps, aim points written in place, Kit.ClubLife.Show.LimitSpread
- 128dd7cf [b1 club/show] Brief 41 item 13: the heads through the show core behind Kit.ClubLife.Show.Heads (RaveShow, RaveRig wiring, tests)
- 48c15466 [b1 club/show] Brief 41 item 12: the shadow run (EclipseShow adapter, EclipseShadowStats, EclipseShadow client script), Kit.ClubLife.Sho
- a2f8b4ab [b1 club/show] Brief 41 item 14: ECLIPSE's interim track analysis from today's cue maps and tempos (EclipseAnalysis, Kit.ClubLife.Show E
- 11a3e96a [b1 club/show] Brief 41 item 11: ECLIPSE's moving-head manifest (EclipseManifest, EclipseShowNames, Kit.ClubLife.Show) and its offline t
- 54f3a9f7 [other] History rewrite: captures out of git, remapped commit hashes, captures documented as ephemeral
- 34c4e523 [food, tools, celeb] Brief 40 items 2, 5, 8: ToolGrip, the held copy's seat by kind (upright, label ahead; utensil ahead, level; clear of the 
- bc70da96 [sky ceiling] F13-04: SkyCeiling.build's queue assert StyLua-clean; the glow names SkySync when its Sun has no day length
- 9da28a9c [sky ceiling] F13-04: the sky ceiling glow's recolour queue by an explicit head and tail (SkyCeilingQueue), cloned beside the glow; the
- 6213224e [rate limits and safety (b2/b1 review fixes)] F3-02: the profile Request remote admits only Kit.Profile.Actions and limits each action per player
- c61f67c4 [rate limits and safety (b2/b1 review fixes)] Refused spends (the user's F3-03 answers): NOT ENOUGH MOON toast; a gift held until its payment lands, cancelled when ref
- 7ebb1d24 [food, tools, celeb] Food: a Tool's equip flips apply at most once per Kit.Food.Tools.Gaps.Equip with one trailing look (ToolFlip, X15-01 food
- 585c5ccb [food, tools, celeb] Kit: the swig comment names the bottle tool's use animation; DECISIONS: the rate-limit picks (F6-04 corroboration, F9-13,
- d0bd3a72 [rate limits and safety (b2/b1 review fixes)] Profile saves: Kit's leave values in the block's aligned style (no new StyLua hunk); a write wakes its waiters before the
- 128a4e39 [rate limits and safety (b2/b1 review fixes)] F6-04: a GustRequest plays a Direct gust only for a set-down the server saw, through DalbitShared.Limiter
- dde57974 [rate limits and safety (b2/b1 review fixes)] F9-13: SkySync.Request checked before any parse or staff check
- 99fc78ed [rate limits and safety (b2/b1 review fixes)] MOON and server safety (review F3-01, X17-01, F3-03, F3-04)
- c64f5ffd [rate limits and safety (b2/b1 review fixes)] F1-22: the SWITCH remote checks its seat and admits its action (PlaceRules.admit) before the shared limiter (one per Kit.
- a6cb5a53 [rate limits and safety (b2/b1 review fixes)] Playing reports apply the latest dance at most once per ReportGap (F6-01 follow-up)
- a6dbc8f1 [food, tools, celeb] Food: a host-desk lead orders to the led table's first free seat (F1-08); a table holds at most Kit.Food.Menu.GiftMaxOpen
- 5ffc10a8 [food, tools, celeb] F1-05 note: a player with no place settled on another diner's place gets that place's mat on their Player (Kit.Food.Place
- f0bf0b52 [b1 NPC] F4-04: failed walks count on the job (Service job.fails); at Kit.Npc.JobGiveUp the next taker's walk is set onto the plac
- c276d696 [rate limits and safety (b2/b1 review fixes)] Rate-limit the emote and dance remotes and the glowstick equip flips (F6-01, X15-01 glowstick half)
- cdf7f728 [rate limits and safety (b2/b1 review fixes)] F4-01: Party remote validates the verb before the shared limiter
- 9c820a2f [b1 NPC] NPC efficiency A2: drive writes on change (NpcDrive: track rate, WalkSpeed, MoveTo with a refresh); Kit.ClubLife.Drive, K
- 28eb2792 [b3/b5 HUD and panels] Emote wheel: its sheet in a ScreenGui under the house HUDs; Q and E turn the page with their hint; one HUD scale; names (
- e74d7519 [food, tools, celeb] Kit.Food.Hand.Tools comment: the held spoon is one handle with a bowl; interfaces.md: a Pick off an empty shared dish is 
- 785fdb89 [other] HudText.width: pcall with bounded retry and an estimated fallback, never raises (finding 10, b2's MENU ask)
- b1e96bf1 [b3/b5 HUD and panels] Lift HUD: bounded re-measure (Kit.Lifts.Hud.MeasureTries 3, MeasureGap 1 s), give-up warning, fresh tries on a new list
- cd4f23ea [b3/b5 HUD and panels] Review 2026-11-01 M1, L1: the hotbar keeps clear of an open edge panel (EdgeBox publish), MOON redraws on HOLD only on AL
- 97efaf8a [food, tools, celeb] Orders the kitchen never took answer refused: FoodHooks onOrder returns whether a ticket was made
- e33faab9 [b3/b5 HUD and panels] DANCE panel: GLOWSTICKS switch resets to the real state after Kit.Emotes.SticksSettle when the server ignores a request (
- e8c8c67e [b3/b5 HUD and panels] STAFF panel: coalesce repeats per control (latest wins), no queue cap or drops
- 3a8e2eed [b3/b5 HUD and panels] STAFF panel review: VISIT re-press sends home, MUSIC scrolls only on a change, BANNER clears only when taken, finders end
- 331f4d81 [other] STAFF requests: each control its own limit; a too-fast repeat waits its turn (StaffRules.slot, Kit.Atmosphere.Staff.queue
- 077d0532 [b1 NPC] Trays: re-stack after a lay on the pieces still on the tray below, rise held at Kit.Npc.TrayRiseMax; a laid set is let go
- 88b8d36b [other] Brief 37 answer 145: the stews' Plated rows (a spoonful is the pot's stew, gyeran-jjim a soft egg); the sweep fails on a 
- a5f08954 [other] Portion picks: every pick from a shared dish takes one portion and steps its look; the stew pot runs out (brief 37 answer
- d088b569 [b1 NPC] Kit.Celeb.Card.hold.anim reads Kit.Npc.Anim.HoldFoodChest (the uploaded hold; one id in one place)
- 9e28dcc4 [b1 NPC] Kit.Npc.Anim: the food tools' hold poses HoldFoodChest and HoldFoodChestLeft (brief 37 answer 130)
- 7783f6d0 [b1 NPC] Brief 38: the booking trail (TrailRules, HostTrail, TrailClient, Kit.Party.Trail)
- b4562a2b [food, tools, celeb] Lounger plates: seatSpots lays the biggest footprint first on a Fine lattice (Kit.Food.Table.SeatTop.Fine, a quarter of S
- aab74b5d [food, tools, celeb] Kit.Celeb.Living.Anim: the 11 uploaded portrait ids (the user, USER_REQUIRED_ACTIONS ddbc8463)
- d2c04693 [food, tools, celeb] Kit.Food.Menu.HeldWordPlayerFull (and the PlayerFull notice) reads YOUR SHARE IS FULL: the order limits count what the ta
- b4548691 [food, tools, celeb] Brief 37: a held copy's parts keep their full size and place as attributes (Kit.Food.Tools FullSizeAttribute, FullAtAttri
- 18a8b5d4 [b1 NPC] NpcWalk: walk-failure line once per walk after the last try, with floor, retries and step-out; step out of a pocket befor
- d1878168 [food, tools, celeb] Brief 37 Play fixes: a stowed tool's copy grips again (grip offset as Kit.Food.Tools.GripAttribute on the copy, not a wea
- ef6e0156 [b1 NPC] Greeting: a visit's star takes the front centre and walks there last
- c91f69a3 [food, tools, celeb] Brief 37 follow-ups: the toast's comments say who raises what (FoodClient's ToastRaise, ToastRange, the toast key's one s
- 1652f19b [food, tools, celeb] Brief 37 follow-ups: bottle swig on an empty click (136), seated tool-out arm plays only the reach, T toasts with any han
- 03104f0f [b1 NPC] NPC walks round 2: walk-failure line, guard car exits on two lines, greeting places farthest first, gather hold, doors of
- 73f501f4 [food, tools, celeb] Tools (brief 37 T9): on foot the bare top between spots is the table (ToolHit.inExtent over the Spots folder's extent); U
- abda260b [food, tools, celeb] Tools (brief 37 T7): a carried glass's pour spill lies at its holder's feet; a drop's physics owner set on its assembly r
- 74060391 [food, tools, celeb] Tools (brief 37 T9): the hand client's tool path
- 845d93a6 [food, tools, celeb] Tools (brief 37 T7): drops and TAKE; a carried glass's pour spill at the holder's feet
- 3444b68b [food, tools, celeb] Emotes and the food hand: StowFood while an emote or dance plays (EmoteFood tracker, DanceSession dancing effect, Emote r
- ffd06307 [food, tools, celeb] Food and drinks as tools, the server (brief 37 T6): ToolStore, ToolHold, ToolActs (pure, tests/tool_acts), CarriedItems, 
- 659707cb [food, tools, celeb] b1 brief 23 item 14: Kit.Celeb.Card.grip and hold one entry a line (StyLua's shape, no new hunk)
- 65be50f1 [b1 NPC] NPC walk targets: no shared lift spots, guard car exits, post slots, guard stands
- 8e87ddce [food, tools, celeb] b1 brief 23 item 14: the held photocard held out, clear of the arm (CelebGrip: the card faces ahead in the hold pose or a
- 06564153 [b3/b5 HUD and panels] Edge discs: ring inside the 64 px disc; wheel short names
- 8fcb67b8 [food, tools, celeb] Menu and MOON look-round fixes, round 2 (brief 36): orders scroller keeps the spec's text edge, AFTER DARK off the track 
- 191cff6a [b3/b5 HUD and panels] DESK panel: the unavailable BOOK at 40% (Kit.Party.BookUnavailableTransparency; the user, 2026-11-01); DeskRows' faint wi
- 4be4284e [b3/b5 HUD and panels] Settings panel: spec gap as drawn, no gear label while open; emote names on one row
- 4b02d281 [b3/b5 HUD and panels] Brief 36 look round: lift content 188, SHAKE in percent, STAFF disc on EdgeDisc
- 418fed41 [b3/b5 HUD and panels] Hand: wait for the seat at a seat-framed table instead of warning
- d4793b99 [b3/b5 HUD and panels] Party HUD look nits: picker clear of MENU, spec padding, TABLE FOR N stacked over DESK, marker lines read
- e300069a [b3/b5 HUD and panels] Standing hand: off-margin hysteresis and current docs
- ec80f457 [b3/b5 HUD and panels] Loading screen: spec sizes at the spec's screen height, a soft plate glow, geometry in LoadingRules
- ff32a680 [b3/b5 HUD and panels] Standing pick-up: the hand on foot (pick-up bug item 2)
- 9c940c3a [b3/b5 HUD and panels] Photo mode: SPEED and FOV value widths from the spec (minus to plus 104 and 120), EXIT's cancel kind through PhotoRules.e
- 1705cf97 [b3/b5 HUD and panels] Hotbar: HotbarRules and HotbarRing pure modules, Kit.Food.Tools.Hotbar, offline tests (brief 37)
- bfeaeb6c [food, tools, celeb] Food tools foundations: Kit.Food.Tools limits, attributes, gear and words; Sips for the water cup and champagne; Hand.REA
- c48fb861 [food, tools, celeb] Kit.Food.Tipsy.Muffle: EchoDelay and EchoFeedback for the soft echo at SPINNING (brief 37 answer 107)
- b027e84d [food, tools, celeb] Tipsy indicator: above the touch thumbstick on touch screens (brief 37 answer 134)
- bc7020d6 [b3/b5 HUD and panels] Tipsy indicator: glass, meter ring and level dots in the bottom-left HUD corner (brief 37 answers 116-123, 127-129)
- fa0016cb [food, tools, celeb] Tipsy meter: TipsyShots attribute, Tipsy.amount, TipsyClient.amount and activeChanged (brief 37 answers 127-129)
- 3b1a551c [food, tools, celeb] Living photocards: card design to ReplicatedStorage.DalbitCeleb with a glass screen, portrait templates, LivingCard and t
- b95b475d [food, tools, celeb] b1 tipsy: shots below TIPSY settle after Kit.Food.Tipsy.SettlePeriod (90 s, brief 37 answer 126) so paced drinks build to
- f365e2d6 [food, tools, celeb] b1 tipsy: the tracker publishes the next drop's time (Kit.Food.Tipsy.DropAtAttribute); TipsyClient (level, decayProgress,
- aaeb60d0 [b1 NPC] Servers tidy: idle servers collect empty glasses and cups at any serving spot (brief 37 answers 29, 81)
- 6e9da8d6 [food, tools, celeb] b1 tipsy: a level wears off in 30 s and the drop to sober clears the shots (level n sober n periods after the last drink)
- 6d63e617 [food, tools, celeb] Food: an empty glass or bottle the hand refuses shows the EMPTY toast with the put-back hint
- 123dd692 [sky] Kit: CycleStart's description says it is re-based when Cycle resumes a jump
- 273509fd [sky] Sky: RainFade baseline entry (rebaseline, ratchet down only); DECISIONS 5d-37 (CYCLE carries on from the shown time, the 
- dfd5fb98 [food, tools, celeb] Kit.Food.Tools: empty vessel tag, spot key and stow food attribute names (brief 37)
- d3e64cfd [b3/b5 HUD and panels] Brief 36 panel 05 phase 2b: headers say an Unavailable shop chip delivers no press; HairlineTransparency dropped (the pan
- 3390271e [food, tools, celeb] Comments: the CHAMPAGNE TOWER (brief 36 answers 6 and 25)
- df341f81 [b3/b5 HUD and panels] Kit: format b3's Emotes, PhotoMode, Settings and Lifts lines the way StyLua wants; photo hint block's local no longer sha
- 22b02c6e [b3/b5 HUD and panels] Brief 36 panel 05 phase 2b: DANCE HUD on b3's shared HUD components (HudTracks tabs, HudInputs switch and slider, HudChip
- 6cdac59c [b3/b5 HUD and panels] Brief 36 panels 09 to 11: b3's components through MenuParts and OrderBarDraw, menu glyphs as drawn icons; one-row names s
- 1e2f410b [b3/b5 HUD and panels] Brief 36 07: MOON panel on the shared components (HudChips row actions and tag, HudLines highlight and rule, HudIcons war
- 1ba91988 [b3/b5 HUD and panels] Lift HUD: brief 36 panel 14 (232 px panel, 56 px title with trailing arrow, rules, full-width HudChips floors, 64 px door
- e6073d99 [b3/b5 HUD and panels] Brief 36 stage 2: SETTINGS, PHOTO and EMOTE discs on EdgeDisc; photo controls at 48 px Control size, UP/DOWN key caps
- 4d5689f5 [other] b5 brief 36: CityScreens draws and measures in HudText's World face (answer 3); Kit icon comments name HudIconShapes.Grid
- ddb1463b [b3/b5 HUD and panels] Brief 36 panel 05 phase 2a: playing dance fill reads Kit.Display.AccentFillTransparency; StyLua on DanceHudControls and D
- 75f9e44b [b3/b5 HUD and panels] Brief 36 panels 09 and 11: the panel wired to the tab track, title row and send models through MenuParts; order bar follo
- cbc01bc7 [b3/b5 HUD and panels] Brief 36 panel 05 phase 2a: DANCE HUD reads b5's Kit.Display names, singles before spanning shop rows, README Player danc
- 3cd8c651 [b3/b5 HUD and panels] Brief 36: EdgeDisc (hover label, lit, state, breathe and pulse), HousePrompts (the house prompt look), the icon-only RUN 
- 559ebf6e [b3/b5 HUD and panels] Brief 36 panel 08: MOON album, stats, events in the spec's rows (A2 for b2)
- 1429a2b6 [b3/b5 HUD and panels] Brief 36 panel 12 (C): landscape tablet layout with brass frame (answer 18), FoodTablets writes OrderLine, Setting reads 
- f09424ae [b3/b5 HUD and panels] Brief 36 panels 03 and 15: the settings panel and the photo overlay drawn with the shared HUD components (b3 settings)
- 1579d9ca [b3/b5 HUD and panels] Brief 36 panel 04: the staff panel drawn with the shared HUD components (tracks, lists, actions, field, rules), fixed 460
- 6a5c6ec6 [b3/b5 HUD and panels] Brief 36 panels 09 and 11 (WIP): MOONLIGHT CHAMPAGNE TOWER, MenuData strict; card English line and stepper, tab track and
- 731c5b66 [b3/b5 HUD and panels] Brief 36 panel 06: Kit.Emotes wheel px, slots, spokes, dashes and icons; Wheel geometry and its test (b3 emote)
- 96645d8c [b3/b5 HUD and panels] Brief 36 panel 12 (C): tablet content model and layout, place words and card, in-world text, PlaceClient strict; gate pen
- 8b84b3eb [b3/b5 HUD and panels] Brief 36 panel 17 (b3): the tipsy edge's own level gate Kit.Food.Tipsy.Fx.EdgeFrom (levels 1 to 4; REDUCE MOTION through 
- 89d8a43b [b3/b5 HUD and panels] Kit.Display: AccentFill and StripGlow transparencies, Tag/Key/PillLarge/Strip PaddingX on the grid, ScrollBarWidth a 2 px
- 8e9f6b37 [b3/b5 HUD and panels] Brief 36 panels 03 and 15: PhotoRules hint units and group layout, SettingsRules slider share and readout, Kit.PhotoMode 
- 5565d7ce [b3/b5 HUD and panels] Brief 36 panel 17 (b3): Kit.Food.Tipsy edge peak assert within 120 columns
- dfd53cb1 [b3/b5 HUD and panels] Brief 36 panel 05: DANCE HUD to the HUD spec, phase 1 (ink panel 400, tab track, switch, ticked sliders in X, shake under
- aaa4f77c [b3/b5 HUD and panels] Brief 36 panel 10: ORDER bar (rails, ORDER across, CHECK and JOIN halves), YOUR ORDERS highlight seam and check message (
- 10b14d81 [b3/b5 HUD and panels] Brief 36 panel 13: party HUD and DESK panel to the HUD spec through the PartyLook seam (gate rebaseline pending)
- 85cf63c2 [b3/b5 HUD and panels] Brief 36 panels 17 and 18 (b3): the tipsy edge's per-level depth and peak (Kit.Food.Tipsy.Fx EdgeDepth, EdgePeak; TipsyFx
- 580af77d [b3/b5 HUD and panels] b5 brief 36 panel 16: the staff banner is the spec's LED strip through HudLines.strip (one line, at most MaxWidth wide); 
- 3381d942 [b3/b5 HUD and panels] Brief 36 07: MOON header, tab track model, opened shop item and OWNED row actions through MoonLook's seam (implementer A)
- ea24fff9 [b3/b5 HUD and panels] Brief 36 step 1: Kit.Display HUD spec values (HudFont, strengths, component sizes, icons), Palette.PlateBlack; TitleTextS

Reading of main's Kit lines that were changed or removed (not just added): all are HUD, panel, emote, settings, photo, loading, MOON, food-remote and NPC wait values. None is in Kit.Light, Kit.Finish, Kit.Detail, Kit.Palette (only PlateBlack added). The new SkyArt keys are `ListSeparator` and `QueueModule`.

## (b) b1's own studio/build and studio/context changes
`git diff --stat origin/main...b1-41-int -- studio/build studio/context` (three dots = b1's own; two dots also shows main's 8 newer commits as reversals, e.g. Kit's VenueCrowd/ShowCrowd rows from e5bbe034 and 47636fd9 appear as deletions):
- `studio/build/Build/ClubRig.client.luau` (1188 lines changed): now the rig's facade (lookups, two frame handlers, their order). Header lists the ClubRig* parts. Parts are in `studio/club/client/` (ClubRigBus, Config, Drops, Fixtures, Halo, Haze, Heads, Hook, Inlay, Lasers, Led, Levels, Look, Names, Pars, State), which Rojo maps to ReplicatedStorage.DalbitClub (not under the Rig). The headDown hook and the room-field hook are in ClubRigHook (commits f4ecea7d, 1150c784, d336b6bf; split b4a0b5c8, whose own subject says "unverified: suite run in progress").
- `studio/build/Kit.luau` (+752 net): all inside `Kit.ClubLife.Show` and `Kit.ShowVenues`: the Scenes list grows from Baseline to 17 scenes, Fits rows for each, `Specs` per scene, SHOW_ORBIT, SHOW_HAMMER, SHOW_SHAPES locals, TransitionBeats, Families rows (Haze, Blasts, room generators), PresetRevision 3, Show.Heads = true. Commits 833754c0, 8e74b9cf, 7bf323eb, e015cab7, 680d0fe4, 9c637602, 3177b1d4, ffc4fe86, e148e270.
- Not in the diff: `Build/init.luau`, `BuildNames.luau`, `Snapshot.luau`, any studio/context file.

Branch b1-41-runner (not yet in int). Its own studio/build change is `git diff b1-41-int...b1-41-runner -- studio/build` (two files). The two-dot diff adds a Kit.luau difference that is int's newer work (see the correction below):
- `Build/init.luau`, in `clubRig`: `rig:SetAttribute(RN.Cue, RN.CueDefault)` replaces `SetAttribute("Cue", "Music")`; adds `rig:SetAttribute(RN.Venue, Kit.ShowVenues.eclipse.Id)` and `rig:AddTag(RN.Tag)`, with `local RN = BuildNames.Rig`. Verified in the diff.
- `BuildNames.luau`: type gains `Venue: string, Tag: string`; values `Venue = "ShowVenue"`, `Tag = "ShowRig"`. Verified.
- Correction to the two-dot diff: b1-41-runner is not ahead of int. It has 2 own commits (80ef1e10 the venue runner, and merge 1a9147f4 of an older int) and int has 48 commits the runner lacks (`git rev-list --count b1-41-runner..b1-41-int` = 48). So the two-dot Kit.luau difference (256 lines) is int's newer scene values missing from the runner, not a runner change. The runner's own studio/build change, by `git diff --stat b1-41-int...b1-41-runner -- studio/build`, is only `Build/init.luau` (6 lines) and `BuildNames.luau` (7 lines). It also touches studio/club files (RaveRig.client, new RaveRigSession, ClubRigBus, VenueRigs, tests) and Workspace.README.lua, which are not in studio/build.
- `Kit.ShowVenues` is present on the runner (Kit.luau line 7855, `eclipse` at 7856) and on int (3177b1d4), so `Kit.ShowVenues.eclipse.Id` resolves. Merging the runner into int is a normal merge; Kit.luau takes int's side.

## (c) Which built outputs change
What Snapshot records (`studio/build/Snapshot.luau`, `lineOf`): one line per BasePart (partLine: class, shape, material, rgb, transparency, reflectance, anchored, collide, touch, shadow, pos, size, ori, usePartColor), per Light (lightLine) and per audio instance (audioLine: AudioPlayer, Emitter, Fader, Filter, Wire). Its header says "without names, sorted"; docs/ops/gates.md says it cannot see names, hierarchy, scripts, attributes or tags. `lineOf` returns nil for anything else.

- ClubRig.client.luau facade: the built Rig gets the same single cloned script (`script.ClubRig:Clone()`, Build/init.luau line 3695). The ClubRig* ModuleScripts live in `studio/club/client` -> ReplicatedStorage.DalbitClub, not under the Rig, so the Rig gains no children. Only the cloned script's Source differs. building.sums: NO change. context.sums: NO change.
- Kit.ClubLife.Show and Kit.ShowVenues values: no Build constructor reads them (grep of studio/build/Build and studio/context on b1-41-runner finds only `Kit.ClubLife.Gear.KnobRows` in Build/Club.luau, which int does not change; `Kit.ShowVenues` is read only by the new line in clubRig). building.sums: NO. context.sums: NO.
- Runner's attribute `ShowVenue` and tag `ShowRig` on the Rig: attributes and tags are not parts, lights or audio, so Snapshot does not see them. NO change in either sum. They are a built-output change all the same (Instance state), so check by hand: the Rig model has Attribute ShowVenue = eclipse and tag ShowRig, and Cue = Music as before (CueDefault = "Music").
- Main's Kit changes: HUD and runtime values only (see (a)). building.sums: NO. context.sums: NO.
- Main's SkyCeiling change (9da28a9c): the built SkyCeiling model gets a cloned ModuleScript `SkyCeilingQueue` and attribute rewrites (same attributes, lists joined by Kit.SkyArt.ListSeparator "," which equals the old literal). No part or light change. context.sums: NO (the ceiling is under the Sky Garden in the context root; no BasePart/Light/audio added). building.sums: NO.
- Confidence: high for the b1 items; medium for main's 121 commits since I read only the Kit lines that changed and the SkyCeiling diff, not every commit. The turn's S.diff against the live Building is the check; any sum difference means look for a non-b1 change.
- Expected result of the turn: both sums unchanged from `studio/snapshots/building.sums` (55740 / 198340303) and `context.sums` (38757 / 841514173) as committed at b6f4d2de. No `.sums` file changed on main since the base (`git diff b6f4d2de..origin/main --stat -- studio/snapshots` is empty). So no sums retake is needed unless the diff shows something.

## (d) Gates at the turn (docs/ops/build.md "Build the fit-out and swap", docs/ops/gates.md)
1. Merge into main so Rojo syncs; take a fresh clone of DalbitBuild each run (require caches per instance).
2. Build `Workspace.Dalbit.Building_Kit` from a fresh clone: `Build.system` for each of `Build.SYSTEMS`, `Build.zone` for each of `Build.ZONES`, `Build.sizzle(root)` once, `Build.props` for each of `Build.PROPS`, `task.wait()` per step, then `Build.motion(root)` once.
3. Trial diff: `S.diff(workspace.Dalbit.Building, workspace.Dalbit.Building_Kit, false)`. Expect empty. Stop at any unanchored part or a change outside `Workspace.Dalbit`.
4. Swap: old Building to ServerStorage as `Building_<name>` backup, rename `Building_Kit` to `Building`.
5. Snapshot rows: `S.rows(workspace.Dalbit.Building, false)` must equal `studio/snapshots/building.sums` row for row. For the context (if rebuilt): `S.rows(workspace.DalbitContext, true)` against `context.sums`. Context rebuild: fresh tree with clones of DalbitBuild and DalbitContext in one Folder (held in `_G`), as build.md "Build the context in place"; one step per call; yield after each chunk (no long non-yielding Studio run).
6. Locks gate (`studio/gates/locks.luau`, Studio, Edit mode): set `_G.gateRoots` to the sibling folders to gate a sibling; pass is all structural parts Locked and Anchored, 0 non-structural Locked.
7. Joints and coplanar gate: offline, `python3 studio/gates/tests/joints_mock_test.py` from the repo root; never in Studio on a district run.
8. Hand check of the Rig (not covered by the sums): ShowVenue attribute, ShowRig tag, Cue = Music, and the Rig's script still the one clone; the Sound system rebuild note (build.md): rebuilding Sound alone leaves ClubRig's Music reference on the old player, so rebuild Lower/Eclipse and Lower/Umbra after it.
9. Backup deletion: the builder deletes its own `Building_<name>` backup once its gate passes (standing yes in the brief; literal path only).

## Deletes and renames under a Rojo-mapped path (`git diff --name-status --diff-filter=DR origin/main <branch>`)
These are two-dot diffs against current origin/main, so a delete there can just mean the branch lacks a main file (the 8 commits int is behind).
- b1-41-int: no output (no deletes or renames).
- b1-41-runner, two-dot against origin/main: `D studio/club/tests/show/venuenames.luau` and `D studio/sky/client/VenueCrowdRules.luau`. Not real deletions by the runner: both files are on origin/main and on b1-41-int, and the runner lacks them only because it was cut from an older int (`git diff --name-status --diff-filter=DR b1-41-int...b1-41-runner` shows no delete or rename, and `git log --diff-filter=D b1-41-int..b1-41-runner` is empty). Merged into int, nothing is deleted. Do not resolve a merge by taking the runner's tree over int/main; both paths are Rojo-mapped (`studio/sky/client` -> ReplicatedStorage.DalbitSky), and a delete under a served path crashes the serve (CLAUDE.md "Rojo quirks").
