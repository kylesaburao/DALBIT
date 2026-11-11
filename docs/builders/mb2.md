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

**Open items (next steps):**
0. Finish MIX's merge (above).
1. THE LINE runtime (item 52). Proposed to mb1 at the close (not started): a `DalbitWork/LineHooks` (stepBegan,
   stepEnded, finished -> mark) called by JobPress with server arrival times, a hold-begin Request verb for SIMMER,
   STEAM and BREW, the mark kept on the ticket payload under a LineNames key, perfectDishes on a PERFECT Cook finish
   and HEAD CHEF's either-or earn (25 cook shifts OR 40 perfectDishes; mb1's), JobOffers marking timed steps for a
   LineHud ring. Then mb2's Line.server, LineSteps, LineHud (rings, glint, ORDER RUSH light) and COOK 3 PERFECT DISHES.
2. TABLESIDE staff paths (item 57), proposed to mb1 in the same message: WorkNames/WorkConfig Verb.Grill, Offer.Grill,
   the verb in the COOK, SERVER, LOWER SERVER and RUNNER chips, the cook's table zones for GrillFor; offers GRILL FOR
   GUESTS, TURN and TAKE calling a mb2 `TablesideHooks` (turn, take, finish) over FoodGrill.turn and take; FoodMeals.
   setOnShift wired; `Kit.Npc.JobRoles.GrillFor.Cook`; unrequested-visit pay gap (TableGap 300 s); PERFECT visits to
   perfectDishes.
3. Hall MIX: the hall band-log run in TestPlace2 (ask m1 for the gap; that playtest may set HttpEnabled true for its
   run only, false before its report), then generate HallTrackData.luau and give the hall deck MIX with its own CROWD
   meter.
4. At close-out of the brief: Workspace.README (a section for retention and goals, MIX; section 30 and the food loop
   section for REQUEST GRILL), DECISIONS (items 43 to 57 with the user's words).
5. Item 46's monthly batches: each month m1 briefs four MOON items; propose with mb3's meshes first, fallback parts
   fitted to them, `new` month field, featured first in the vitrine.
