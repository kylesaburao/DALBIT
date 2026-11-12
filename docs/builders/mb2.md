# mb2: retention, NEW IN SHOP, the DJ and chef game systems, TABLESIDE GRILL (brief 61)

**Area:** brief 61 items 39 and 45 to 57 (`docs/prompts/61-monetization.md`). Reports to m1 (the monetization director),
never to the user or director-1. Every helper runs on Sonnet. No test place: offline only, focused suites and the gate,
add-only merges to main. Designs: `docs/detail-notes/61/strategy.md` (item 39; the user took every recommendation but
question 7, no TRY trial), `phase2-design.md` (MIX and THE LINE, item 52: every recommendation), `phase3-design.md`
(TABLESIDE GRILL, item 57: every recommendation; REQUEST GRILL in its own row under CHECK and JOIN and IdleSeconds 60
accepted by m1).

- **Item 45, retention:** FIRST NIGHT, the GOALS tab (TONIGHT, THIS WEEK, NIGHTS OUT), LOCAL, WITH FRIENDS, INVITE,
  photocard set rewards, DANCE, the GoalsWork attribute, the offer rules (q19 to q22: no pop-ups, nothing random sold,
  goal rewards never multiplied).
- **Items 46 and 48:** NEW IN SHOP. The first batch (GAT 2100, NAJEON CHOPSTICKS, NORIGAE CHARM, MUGUNGHWA BOUQUET) is
  live. Later monthly batches: m1 briefs each month's four (standing owner: the monetization director); each new item gets
  `new = "YYYY-MM"` and `boutique = false` until the boutique has a spare anchor for it, and a parts fallback fitted to
  mb3's mesh.
- **Item 47/52:** MIX (DJ, ECLIPSE deck first, then the hall) and THE LINE (chef). **Item 57:** TABLESIDE GRILL with
  REQUEST GRILL.
- **Item 53:** the boutique's spare anchors and spare hide (rides director-1's District turn through b2's train).

**Multiplier scope (m1, item 43):** VIP and Double MOON multiply play, DAILY, VISIT and TEAM included; never goal rewards,
FIRST NIGHT, rank-ups, set rewards, NIGHTS OUT milestones, packs, gifts, refunds or the welcome.

**Files owned:**
- `studio/services/ReplicatedStorage/DalbitGoals/`, `studio/services/ServerScriptService/DalbitGoals/`, the client
  `studio/player/client/{MoonGoalsTab,GoalsHud.client,GoalsStore,GoalsPillRules,GoalsRowText,GoalsInvite}.luau`.
- `DalbitMix`, `DalbitLine`, `DalbitTableside` (ReplicatedStorage; server folders as they come).
- For brief 61 only (m1): the edits TABLESIDE needs in `DalbitFood` and `studio/npc`.
- mb1 (agent aa8e0a8ce2ffd392c since the hand-over) owns `DalbitProfile`, `DalbitWork`, `Kit.Profile`, `Kit.Store`,
  Catalogue rows and the MOON panel; seams are agreed with mb1 directly. ProfileApi (signals granted, stat, purchased,
  loaded; grantFixed, grantPlay, section, read) and the MoonTabs registry are mb1's.

**Traps:**
- `studio/context/district_plan.py` reads Catalogue with regexes: never let StyLua reflow `Catalogue.Slots` (it broke 13
  seoul context suites twice). mb2-plancount makes `catalogue_field` and the sold count line-break proof.
- The club's saved show data hashes 183 files (list from `generate_numerics.py`'s manifest, a copy at the old session's
  scratchpad `mb1/show-deps.txt`): never edit them (`prepared_freshness.py`), StaffLines.luau and NpcNames.luau among them.
- New files start at 0 in the gate: no `:: any` casts, no analyze diagnostics, no StyLua hunks; an aligned comment
  inside Kit's aligned blocks adds a hunk.

**Live on main:**
- 0c9c2af4, 38f3c5af7: strategy.md. a464de0f8, 4293f50c7: phase2-design.md. 885f604d4: phase3-design.md.
- 0d03f9c95: the PerfectPiece producer (FoodNames.EVENT.Perfect; mb1 counts perfectPieces, so GRILL MASTER can unlock).
- 37d0a501c: items 45 and 48 (retention and the first NEW IN SHOP batch). mb1 wired WorkGoal to `GoalsNames.Attr.Work`
  (0fb6382c9).
- 821e513de: mb2-plancount (district_plan.py's sold count and line-break-proof `catalogue_field`); 22 boutique, district
  and seoul suites PASS.
- 30afb04d9: TABLESIDE GRILL, the offline part (item 57): TablesideRules, Grill.visitStep, LineRules and LineRush (THE
  LINE's pure rules), LineRules.pieceMark, the REQUEST GRILL chip and remotes, the GrillFor job with the NPC answer
  (FoodGrillFor), the staff seams `Tables.staffReach`, `FoodGrill.turn`, `FoodMeals.setOnShift` (not yet wired), CHEF
  and perfect credit for a Grill-remote take, GAT 2100's fallback refit, and Goals' Order event through ProfileApi's
  grant (the duplicate OrderPlaced listener dropped). Gate and the 12 seoul suites green.
- From mb1 for MIX (4dd0da090, e725df8d8): `DalbitWork/DeckHooks` (bind({ played, padFired, stopped }) -> unbind;
  hype(player) -> boolean), `WorkClientNames.Gui.MixSlot` (AutomaticSize Y; the section shows only while the slot has a
  child, so MixHud parents its strip in and out), `ProfileApi.bump(player, stat, delta)` (stat-only),
  `Kit.Profile.Counters.greatSets` (also STATS Work's GREAT SETS row, m1: kept), HEADLINER at greatSets 10.

**MIX (item 52, ECLIPSE deck first): WIP, paused at the session close, on `origin/mb2-mix` b4de46958 (main merged in
at d02549111; not on main).** Its suites pass (mix 27, mix_session 11, mix_beat 2, mix_hud 10, goals 26, goals_run 33,
goals_client, work, djmix, screen_text, prompt_text). The gate is not yet green: the 14 new MIX files need their downward
`--rebaseline` (each must enter at 0), and Goals.server's selene and analyze error (ServerStorage dropped in the main
merge) is fixed in b4de46958 but not re-gated. Next: `--rebaseline` in the branch, one gate run and the which_suites list,
merge main, the folder check, merge to main, then send mb1 the sha for the onPad switch.
- Server `ServerScriptService/DalbitMix/{Mix.server,MixSession,MixBeat,MixClub}`; pure `ReplicatedStorage/DalbitMix/
  {MixRules,MixConfig,MixNames,MixHudRules,MixHudConfig}`; client `studio/player/client/{MixHud.client,MixHudView,
  MixHudTrack,MixHudToast}`; tests mix, mix_session, mix_beat, mix_hud; goals' PLAY A GOOD SET (Kind.Set, roles HallDj
  and EclipseDj) through ServerStorage.DalbitMix's SetRated bus.
- Contract: one `MixReport` per track, sent at the RISER press: { trackStart, offsetsMs (up to 8), dropMs } (the drop is
  judged on the DJ's own clock; the server pairs it with DeckHooks' padFired within `MixConfig.Report.PressWindow`);
  with no RISER press, the taps alone at the track change (the old track stays open `LateSeconds`). `MixRated` { zone,
  words, own }: GOOD to the DJ, GREAT and LEGENDARY to every client hearing the zone (`MusicState.find(zone)`). A CLEAN
  drop calls DeckHooks.hype. greatSets through ProfileApi.bump. Pips use the house ring roles (m1: kept, listed for the
  user to overrule).
- `MixRules.landed` is the DROP job's rule, owned once: mb1 switches `FrontJobs.onPad` from `JobRules.dropLanded` to it
  once MIX is on main (JobRules.dropLanded stays, unused).
- Not verified in Studio or Play (no test place): the item 37 Play run covers it.

**Other branches (pushed):** `origin/mb2-boutique` c8e30dcef: item 53 for b2's train (district_plan `_ROOM` per slot with
spares, the spare hide through `Kit.Profile.Display.Spare` and `DisplaySpare`); not merged by mb2; take its version of
the sold-count parse over mb2-plancount's on conflict. `origin/mb2-boutique-plan-old` 92df498f8: an older boutique plan
attempt, superseded. mb2-line, mb2-perfect, mb2-shop, mb2-retention, mb2-debtfix and mb2-risers are merged or stale.

**Builder g2 (gameplay director's brief 61 session, 2026-11-11):** worktrees under that session's scratchpad `g2/`
(line, steps, goal, hud, server, table, halldata); every branch below is merged. Seams agreed with g1 (mb1's area).
- 8165847e1: LineRules.holdOf/holdCap and LineConfig `capTo` (decision 74: a hold caps one amber band past amberTo, a
  full hold grades PLAIN and completes). 0bb3212fb: LineSteps (pure per-cook state; ring taps take a `lead`).
- 73d2182ae: COOK 3 PERFECT DISHES (THIS WEEK, `drawRoles` Cook; stat perfectDishes through ProfileApi.stat) and the
  glint attribute (FoodLay marks a laid PERFECT dish's entries `LineNames.GlintAttr`).
- 177b968de: LineHud (rings, FLIP bar, glint sheen; monochrome Led bands by Kit.Display transparency: lit, strong, rest,
  disabled; restricted Palette colours avoided).
- 20309cecb: ServerScriptService.DalbitLine (Line.server binds g1's LineHooks; LineSession; the station resolved through
  JobStations; ring lead = half GetNetworkPing, decision 75; perfectDishes via ProfileApi.bump; ORDER RUSH light and
  bell at the rail on a 1 s Heartbeat check).
- e4c43873f, f10b0b9b3: ServerScriptService.DalbitTableside (Tableside.server binds g1's TablesideHooks incl. done;
  TablesideVisit; FoodBus.grillSeam from DalbitFood's FoodTableside; FoodGrill.takeCredited; FoodGrillFor.requester;
  FoodMeals.setOnShift wired).
- 222eccee5: HallTrackData (the 6 hall tracks' analysis, from the band-log run of 2026-11-11 with 0 lost batches; it
  lives at studio/club/client/HallTrackData.luau, beside Show/, since the saved show data hashes every Show/*.luau; raw
  logs kept outside the repo in the session scratchpad `g2/hallclean`). TrackData byte-identical.
- g1's side on main: LineHooks, Request.Hold, Holds from holdCap, perfectDishes, HEAD CHEF `any` (646aa6164);
  TablesideHooks, the Grill verb and offers (db7b0ebfd); step only when next, began's dish from cookMethod, `done`
  (0c4653066).
- Band-log note: the relay must run as an ordinary Script in ServerScriptService (the user's yes, 2026-11-11); run
  through execute_luau in the Play server it fails with "Assistant HTTP permissions are not configured".

- Later the same session (all on main):
  - Play fixes: 6c365c5e0 (NPC servers leave a fresh GrillFor to a player on shift until CoverSeconds, through
    FoodBus.grillStaff and grillCoverSeconds); f10b0b9b3 (Tableside binds TablesideHooks.done).
  - Hall track: MusicDj is now Terrace After Dark (Soulful Mix) (DistroKid, Deep Vocallo; 105297737079379; 119 BPM,
    constant grid), with HallTrackData regenerated (director-1 landed g2-musicdj). The raw hall band logs stay outside
    the repo; the band-log relay must run as an ordinary Script, not through execute_luau.
  - Key lock: on at ±8% with +2.4 dB make-up (brief 61 item 111; real key-lock spike: level and delay pass, the
    smooth track's highs 3 to 4 dB off), MixConfig.KeyLock with a switch. Spike tools: docs/detail-notes/61/tools/
    keylock_spike_*.client.luau and band_bpm.py (branch g2-spike, not merged).
  - The hall player DJ, whole (279b10276 and before: 3d83b0a1d contract and pure modules, f4c7a3a6c audio and hot
    cues): DalbitMix pure modules (MixNames, MixConfig, DeckMath, MixState, MixBeat, MixJudge, MixLineRules and its
    parts, MixAudioRules, MixPanelLayout/Names/Config, MixPanelInputRules, MixWaveRules, MixTrackList, MixPanelAir,
    MixLineView); the server (ServerScriptService.DalbitMix: Mix.server, MixDecks*, MixLine*); the clients
    (studio/player/client: MixEngine/MixAudio, MixPanel*, MixWave, MixLineHud*, MixDanger); PLAY A GOOD SET in Goals;
    the TopStack Dj slot. Seams with g1: DeckHooks seat, unseat(Outcome), job, active, may("Dj"), busy, renew,
    claimHall, line, remove. 7f7893a0a fixes MixWave's readout through HudText (screen_text).
  - The hall booth's gear and mix-driven light fixtures (HallGear, HallLights; Kit.HallGear, Kit.HallLights,
    Kit.Light.HallCan, HallBoothWash; Snapshot.elements): live in MOONLIGHT since the hall turn (338f78964, sums
    906fae528: 744 to 751 rows, +118 parts, +8 lights). Props.djGear and Props.deck retired.
  - HallPulse, the hall lights client driven by the mix (e5a3eaa53): HallPulseRules, HallPulseFixtures, MixConfig.Lights.
- Not verified in Studio or Play: the DJ stack, HallPulse (the user play-tests, item 137).

**State (builder g2, 2026-11-11 evening). Start here.** g2 owns this area plus the MOON panel, DalbitWork, DalbitProfile
and the tool-job files. It reports to the gameplay director (`main`). board-check (item 157) verifies each screen
against its boards; send it each screen landing's sha, and per item 164 a new `playtest` captures the affected states at
desktop and phone, which go to board-check (never to the director for the user). Phone captures use the Studio-only
override once g2-viewport is on main: in Play, `LocalPlayer:SetAttribute("ViewportOverride", Vector3.new(844, 390, 1))`,
crop the capture to the top left, clear it with nil. Worktrees are under
/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/ed802cba-6335-40cb-913d-9a71ff2abf39/scratchpad/g2/.

Landing: until b4's which_suites fix is on main, a Kit.Display change over-picks about 270 suites (SeoulRows reads
Kit.Display as a table), so land by hand per BUILDER 3a: the direct and closure suites, prepared_freshness, the gate,
chained with && to the push (no pipe without pipefail); a DisplaySpacing change adds ClubLife.Client's readers' suites
(the list is scratchpad g2notes/cl-suites.txt). The script `g2notes/handland.sh <worktree> <branch> <name>
[extra-suites-file]` does this and prints the suite count and wall time; report both per landing. Name main's known reds
(club/tests/show/seoul_room.luau "fracture" and context/tests/seoul_stadium_wall_forks_land_test.py, until towerfix2's
MOONLIGHT turn) in the hand-landing commit. A push that loses the race: fetch, check which files main's new commits
share with the branch, rebase, rerun the branch's own suites (and the gate if the baseline moved), push. land.sh's gate
step now records new files itself. A baseline conflict in a rebase: skip that baseline-only commit and rerun
`--rebaseline`, never edit the file.

Landed this run: 116bfbcaf BC-LIGHTS-1..3; d642509b6 item 162 (house rms by room level, the pulse normalised, HallLights
under the LocalPlayer; board-check closed screen 4); 6e28d7f6e setLongestTrack; 94ad4afeb item 153.1 presence
(Kit.DjLine.MusicAreaAttribute); 2c867c29b item 150 follow-ups and JOB-R1-6/7 (item 166); 7a915a65b item 151.2/3 rail
(54 suites by hand); cdb43b601 items 153.2 and 153.4 (12 suites via land.sh); 2405d9eb7 item 156 jog (6 suites, 161 s);
6a6130c5c BC-MOON batch 1 (BC-MOON-1, 2, 3, 6 to 15, 17, 19 to 21, 23; item 160; R2-1..5; 65 suites, 191 s).

Committed, not landed, in this order:
1. g2-viewport (1037846ad, 3da6cd73f): the Studio-only viewport override (Kit.Display.ViewportOverrideAttribute,
   HudViewport/HudViewportRules, 13 HUD clients confined). Its implementer was rebasing it onto main (rail conflicts in
   the disc clients). Land by hand, then tell board-check (MOON batch 1 and the jog captures).
2. g2-bcmoon2 (31666fae9, 859b2c711, d3333b51d, 24a6d081b, b9bec4d61, 5e4c54b91): BC-MOON 4, 5, 16, 18, 22 and item 168.
   Its base is the pre-rebase g2-bcmoon: `git rebase --onto origin/main 7b78fd96e g2-bcmoon2` (a plain rebase replays
   batch 1 and conflicts in Kit.DisplaySpacing).
3. g2-panelhud (d7735c70c): items 155 and 158 (with a merge of g2-rail, already landed). Expect HudLook.Name conflicts:
   keep EdgeJumpAttribute, EdgeDecks and EdgeCoverAttribute. Then the DJ panel captures (desktop, 844x390, 667x375;
   closed, open, with the shift pill and a top-stack Message; the rail and top stack).
4. g2-bccards (8 commits on panelhud): BC-CARDS 1, 2, 4, 8, 9 (REJOIN focus), 10, the chat-rect union, item 154.3.
5. g2-djline (ce4f55270, a86a9709a, on g2-presence): item 159 logic and item 165; held to land with 159's look (alone it
   reserves an empty disc slot). At merge, edge.luau's column expectations change for 9 discs.
6. g2-handover167 (in flight): item 167(c), the outgoing DJ moved to the booth's rear in a handover.

Queue after these: item 159's look from docs/detail-notes/61/dj-ui/DjLine.dc.html and PhoneDjLine.dc.html (item 165,
no hint text); BC-DJ 1 to 22 (docs/reviews/61-board-check.md screen 1) with item 158 already in panelhud, starting with
the MixPanelLayout split on main; the rest of item 154 (154.4's strip fold dropped, item 161); the Lows: MOON-R1-2/3,
the ProfileRules/Profile.server split, the item 149 and 141 leftovers, a LiftNames entry for LiftBodies (item 167b).

Item 169 (the director's answers) to build: BC-CARDS cards show one pay number with VIP/DOUBLE applied, leave out
rows with nothing earned, read LEFT EARLY and SKIPPED, give no card to B2B leavers, last 15 s, and gamepad B dismisses
them (g2-bccards needs these follow-ups); item 159's disc uses InMusicArea only, SKIP unavailable is state only (never a
reason line), and the pending ring stays until the panel is opened; the viewport override covers house HUDs only,
captures say chat and jump aren't confined, and MENU is routed when its screen is next checked.

Play checks owed (one batch): 153.1 (no "carries no music rooms" warning; InMusicArea toggles at the hall's edges);
153.4 placement (take from across the hall, take while seated, B2B on A and B, a handover); JOB-R1-7 (a late root);
chat collapse with the chat-rect union; the item 164 captures for board-check.

**Item 141, the hall DJ panel fix (builder g2, restarted 2026-11-11): on main at be289b63d** (branches g2-djfix, -layout, -client, -srv merged; new files MixPanelPieces, tests/mix_takeover; empty-deck "BPM --" is not on a board, the brief's suggestion). Choices for the director to overrule: the hotbar's keys are ignored while the panel is open; house fills skip quiet intros (MusicDj from 15.5 s); a called-off hand-over gives the decks back (a scope addition). The capture's GUI viewport was about 1510 x 855 (full mode), not item 141's 1000 x 585. Causes found (a read-only
MOONLIGHT Play run, an offline simulation and the Fable review docs/reviews/61-dj-review.md) and fixed:
- Audio only through PHONES: MixEngine build() parented Channel->Crossfader to the crossfader and route() destroyed every
  crossfader child (471233fdf: output wires kept apart in Chain.outs; empty hall outputs never intact,
  MixAudioRules.routeIntact).
- Dead buttons: a solo take owned only deck A (MixDecks take now gives both decks and the crossfader); a take while the
  decks are active (house held, or a hand-over) did nothing, so the next DJ owned nothing (MixDecks retake;
  MixLineApply onIncomingLeft and onHandoverCancelled give the decks back, ownPair, lockOutgoing).
- The turn ending ~10 s after a PLAY press paused the house track: a house fill started in a quiet intro counted as
  silence, so a second fill ended the turn (MixJudge.heldFrom; MixDecksWatch starts a fill where the level holds).
- Playlists.hand left the zone handed and stopped when it handed nothing (PlaylistRules.hand -> Warn); a hand refused
  while a release waits no longer calls the release off.
- Flicker: a relayout on every LastInputTypeChanged (now only on an input kind change), and MixPanelView.layout re-showed
  notices and reset meter cells (layout is idempotent now).
- Layout: panel corners from Kit.Display.CornerRadius (MixPanelPieces), Chat and KeyRow as Kind.Region (never drawn),
  waveform layers normalised to the track's peak (MixWaveRules.binLayers), titles through MixPanelNames.displayTitle and
  truncated, "BPM --" on an empty deck, HEADPHONE LEVEL's label beside its knob, faders and the crossfader handle from
  defaults, ZIndexBehavior Sibling, tabs mode clear of the disc column (MixPanelConfig.Tabs.MinWidth), the DECKS disc in
  the rail (Kit.Display.EdgeDecks, EdgeDecksAttribute; EdgeButtons and EdgePresence), the hotbar hidden under the open
  panel (EdgeBox, HotbarRules.visible's `under`; its keys ignored meanwhile).

**Older open items (before the hand-over queue above):**
0. From item 141, not fixed: at 667 x 375 the tabs panel still runs under the rail discs (Compact needs 611 px; a
   narrower profile or hiding the discs while open is a design call); key hint row caps and lane tags are not drawn;
   the phase meter is two bars, not the board's 2 x 16 cells; the crossfader cap is 16 px (board 22); MixPanelLayout is
   at 970 lines (split before adding). Server: a take during a pending Playlists release fails (handnone; needs
   Playlists.handed to tell "still handed" from "nothing to hand"); any failed take leaves a seated DJ with no decks; a
   genuine second fill hands the hall back at once (heldDeck nil); while the house holds with a line waiting, an
   ended track is never filled; outro quiet stretches (DjPartyMesmerize 8.85 s at 239 s) trigger a fill near a fill's
   end. Review: B6 HallPulse's house branch is unreachable while HallMix exists (item 131); G1 hall presence is not
   wired (MixLineProbe returns true for everyone; items 70, 71, 79). EdgeBox and EdgeSlot headers and README section 29
   should name the DECKS disc and the hotbar's hide. Main's state at the landing, not this branch's (director-1 owns
   Seoul): seoul_room, seoul_plan_check (SeoulPlanRoof5-8 and SeoulShowPlan stale), seoul_roof_test,
   seoul_site_test (timeout) and seoul_stadium_wall_forks_land_test failed in land.sh's Kit-wide run. Verified only offline and by one Studio run before the fix: the
   fix itself is not Play-tested.
1. The panel layout split: origin/g2-split 8c777da08 (MixPanelLayout into Ctx, Overlays, Parts, Full, Tabs and Place
   behind the same facade; identical output proven over 17 viewports). It predates item 141's layout changes, so it
   must be redone on top of them.
1. The 6 pre-existing coplanar overlaps in Main/Hall found by the hall turn's scoped joints check (LivingWall frame or
   trough against Clump, x4; HanjiField HanjiStile against HanjiGlow, x2); the whole-Building mock passes them.
2. DANGER buttons use the ButtonDangerRing fallback (MixDanger) until g1-roles' HudChips (role Danger) is on main;
   then switch MixPanel and MixLineHud to HudChips.
3. Hall presence (RoomAt) and Playlists.hand/release reach g1-sound through MixLineProbe's optional probes, warning once
   until g1-sound lands; then remove the fallbacks (presence: everyone counts as in the hall).
4. DJ panel gaps left: the PARTY mark, the ON AIR/IN MIX pills, LOAD lit while loading, the title's song count and turn
   cap (not published), D-pad focus over list rows, a reopen-disc EdgeButtons entry (a Kit.Display change).
5. Tool-based jobs (item 88) belong to builder g3; g3 edits LineHudView and the Tableside binder (pieces with ids,
   TONGS on the rest calls done).
4. At close-out of the brief: Workspace.README (a section for retention and goals, MIX; section 30 and the food loop
   section for REQUEST GRILL), DECISIONS (items 43 to 57 with the user's words).
5. Item 46's monthly batches: each month m1 briefs four MOON items; propose with mb3's meshes first, fallback parts
   fitted to them, `new` month field, featured first in the vitrine.
