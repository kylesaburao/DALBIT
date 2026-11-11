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

**In flight (branches in the old session's scratchpad `mb2/`):**
- `mb2-plancount` 94a240063 (worktree `plancount`): the district_plan.py sold-count and catalogue_field fix, director-1's
  yes to merge alone (DistrictPlan byte-identical by cmp, plan checks PASS). Its seoul and district suite loop was still
  running at the hand-over (log `mb2/plancount2.log`): merge to main once it ends with no FAIL, ahead of tableside (b2
  waits on it).
- `mb2-tableside` (see below) (worktree `tableside`): phase 3 offline (TablesideRules, Grill.visitStep,
  LineRules.pieceMark, REQUEST GRILL chip and remotes, the GrillFor job with the NPC answer, staff seams
  `Tables.staffReach`, `FoodGrill.turn`, `FoodMeals.setOnShift`, CHEF and perfect credit for a Grill-remote take), GAT
  2100's fallback refit to mb3's approved shape, the duplicate OrderPlaced listener dropped. Its full suite failed 13: 12 seoul context suites because StyLua reflowed
  Catalogue.Slots, which main's district_plan.py reads with a regex, plus the gate test. Restoring the old line form
  costs a StyLua hunk over the rebaselined 0, so the branch keeps StyLua's form (last commit on mb2-tableside) and needs
  mb2-plancount on main first: merge main in, rerun the gate and those 12 seoul suites, then the folder check and push.
- `origin/mb2-boutique` c8e30dcef: item 53 for b2's train (district_plan `_ROOM` per slot with spares, the spare hide
  through `Kit.Profile.Display.Spare` and `DisplaySpare`). Not merged by mb2. b2 regenerates DistrictPlan in its train.
  It will conflict with mb2-plancount's port of the same sold-count parse: take mb2-boutique's version.
- `mb2-mix` 9f5685cca: MixRules (pure) and the hall track generator change (second list, HallTrackData.luau written only
  when hall logs exist; TrackData byte-identical; director-1 approved). Not merged.
- `mb2-line` aee2d9d7d: LineRules and LineRush (pure). Folded into mb2-tableside.

**Open items (next steps):**
1. Push mb2-tableside if not pushed (see Its full suite failed 13 (12 seoul context suites from a StyLua reflow of
  Catalogue.Slots, now restored to main's form at 93d88be3e, and the gate test before the baseline commit); the gate and
  those 13 were rerunning at the hand-over (log `mb2/table13.log`). If they pass: merge main, folder check, push. above).
2. MIX runtime, ECLIPSE deck first: DECKS and the ECLIPSE player deck are on main (mb1); MixSession on the deck's
   track-change and pad events (agree the seam with mb1 in Decks.luau), the MIX strip in DecksHud's slot, CrowdLevel and
   ClubShake at ECLIPSE, set toasts, HEADLINER (new title, Catalogue through mb1), PLAY A GOOD SET weekly goal.
3. Hall MIX: the hall band-log run in TestPlace2 (director-1 lends it for one run; ask m1 for the gap; the band-logger
   playtest may set HttpEnabled true for that run only and back to false before its report), then generate
   HallTrackData.luau and ship the hall deck's MIX.
4. THE LINE runtime: timed steps measured on the server through mb1's JobPress (step seam: hold begin and end, FRY to
   FLIP time, the finish carrying the mark), the rings in a LineHud, the glint, ORDER RUSH light, perfectDishes and
   HEAD CHEF's either-or earn (25 cook shifts OR 40 PERFECT dishes; mb1 adds the earn form), COOK 3 PERFECT DISHES goal.
5. TABLESIDE staff paths with mb1's port on main: the player GRILL FOR GUESTS offer and presses (TURN, TAKE through the
   credited take path), `FoodMeals.setOnShift` wired by mb1, the cook role in `JobRoles.GrillFor`, unrequested-visit pay
   (`TableGap` 300 s), PERFECT tableside marks to perfectDishes.
6. mb2-risers (3e95c6810) is a stale empty branch: the spare hide went into mb2-boutique instead.
7. At close-out: Workspace.README (a section for retention and goals; section 30 and the food loop section updated for
   REQUEST GRILL), DECISIONS (items 43 to 57 with the user's words).
8. Item 46's monthly batches: each month m1 briefs four MOON items; propose with mb3's meshes first, fallback parts
   fitted to them, `new` month field, featured first in the vitrine.
