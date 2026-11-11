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

**Open items (next steps):**
0. The panel layout split: origin/g2-split 8c777da08 (MixPanelLayout into Ctx, Overlays, Parts, Full, Tabs and Place
   behind the same facade; identical output proven over 17 viewports). Needs the downward --rebaseline, the gate and
   its four suites, then the landing.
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
