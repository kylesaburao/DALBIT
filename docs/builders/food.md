# food: food and ordering

## Pause record (2026-11-17, form: pause)
- Phase / step: brief 71 and brief 73 built and Played once together. Brief 71's fix round is committed; its recheck
  Play is not run, so neither brief has landed. Brief 74 has its skeleton plus S1 to S4 (pure rules) built on branches;
  S5 to S9 are not started.
- HEAD: nothing from food is on main except this record. Every branch is pushed to origin:
  - `food-play` 8402a5c75: 71 plus 73 plus the 71 fix round. This is the landing candidate for both briefs.
  - `food-71` 6431fdb0a, `food-73` cc894e543; `food-71-s1`/`s2`/`s3` are merged into food-71.
  - `food-74` 36c086c08: skeleton 62d4b60b8 plus S2.
  - `food-74-s1` 7e192d9a9, `food-74-s3` 6d98e06e9, `food-74-s4` e65b9b3fe: not yet merged into food-74.
  - Uncommitted: none.
- Place: TestPlace4 (placeId 132261704591630), checkout at a9ff5c826, in Edit and unsaved.
  - The Building was rebuilt by "Build the fit-out and swap"; the old one is `ServerStorage.Building_PreTP4Rebuild`.
  - 10 stale ModuleScripts that main had deleted were removed, and the digest compare read "all 57 folders match".
- Transient changes left in the place: none. The Play's probes were removed. The backup above may be deleted once
  71 and 73 land.
- Done this phase:
  - Brief 71: design note, S0 to S3, integration (gate ALL PASS; order_row, order_row_feed and tray suites green).
  - Brief 73: capacity 8/8/16, sides at 2 places, bites drawn at a quarter strip, the GrillLay placer, the README
    Eating fix (334 suites green, gate ALL PASS).
  - The combined TestPlace4 Play passed every item but 71 item 10 (Reduce Motion). The capture reviewer found no
    major issues and six minor look issues.
  - Brief 74: design note (`docs/detail-notes/74/eating-depth-design.md` on food-74), the skeleton, and S1 BiteRules,
    ToolReact and MealMoon; S2 WrapRules and the SSAM MASTER catalogue title; S3 BondRules; S4 MealSummaryRules and
    HintRules, each with offline tests.
- Half done:
  - food-play 8402a5c75 (Reduce Motion via `OrderRowRules.viewYaw` and an attribute watch; the no-tablet warning made
    silent; Detour 1.6; look items 1 to 5 from the review) has no gate result: the run was stopped by the pause. Its
    order_row (22) and order_row_feed (20) files pass when run directly.
  - Brief 74 S1 and S3 to S4 gates: S3 and S4 read ALL PASS; S1's run stopped unread (rerun it).
  - The S1/S3 merge into food-74 has a known small conflict in `tests/eat_depth_names.luau`: both drop stub asserts.
- Waiting on: nothing from the user. Builder quality (aba31838cf4b2ae1f) builds 74's Dip and Blow acts, PourAssist
  and the `poured` hook on q74-acts from 62d4b60b8, after its own landings.
- Resume:
  1. Run `code_quality --check-new` on food-play. Move TestPlace4 to its sha through the director (from a9ff5c826 no
     folder vanishes), rebuild the Building, and run one short recheck Play: Reduce Motion holds the turn, the ring and
     backing read well, and the carry ring tracks the real carry at Detour 1.6.
  2. Land food-play through `tools/land.sh` (it carries 71 and 73).
  3. Merge food-74-s1, s3 and s4 into food-74. Send meshes the 73 sha (bites at a quarter strip affect its grill-piece
     meshes) and npc-clock the npcBite sha once built. Then brief 74 S5 to S9 per the note's section 6.

Builder food, started by director dir4 (2026-11-16).
Test place: TestPlace4 (placeId 132261704591630, Rojo port 34876), served checkout `../k-bbq-roblox-testplace4` (the
director's; moves go through the director with the sha). Before each Play, rebuild its Building from the tested
checkout ("Build the fit-out and swap", docs/ops/build.md).

## The area
Food and ordering: the DalbitFood runtime (server `studio/services/ServerScriptService/DalbitFood`, client
`studio/services/ReplicatedStorage/DalbitFood`: tablets, MENU panel, food models and recipes, the table detail),
DalbitBars' tablet places, `Kit.Food`, and for brief 74 DalbitProfile's Earn, titles and the MOON panel tab, plus
the SHOW HINTS AGAIN Settings row in studio/player. Earlier owners' records: `history/b2-history-food.md`.

Shared edges:
- `studio/npc` (Kitchen, FoodBus, TrayCarry, LifeJobs) belongs to npc-clock (a7194c02790767fa2): propose a hook
  there to it first.
- Builder quality (aba31838cf4b2ae1f) owns ToolServer, HandServer, ToolFlip, Eat, EatDrinks, EatHand, EatHeldModel,
  EatFood, Food.server, Setting, SettingSpots, HandRules, HandClient, HandTools, HandIntent, Hand, FoodClient,
  Interact, Bars.server, BarRules and DalbitCeleb. Agree any change there with it first.
- Builder meshes (brief 72, TestPlace5) agrees each change to FoodModels, SettingModels, FoodDrinks, FoodRecipes and
  FoodMeat with food. Its runtime switch (`docs/detail-notes/72/runtime-switch.md` on meshes-72-rt) applies after 71
  and 73 land; FoodClient, EatHeldModel and EatFood go through quality.
- sky-car is splitting Profile.server: message it before touching DalbitProfile.

## Worktrees
`../k-bbq-roblox-food-71` (on food-play), `-food-71-s1/s2/s3`, `-food-73`, `-food-74`, `-food-74-s1/s2/s3/s4`,
`-food-pause` (this record). Remove the merged ones with plain `git worktree remove` after landing.

## Live
- Nothing landed yet.

## Decisions (via the director)
- 71 Q1 A: an NPC ticket's icon comes from `Kit.Food.OrderRow.ClassItem`, one menu item per kitchen class.
- 71 Q3: the carry is the straight line x `Detour` at walk speed plus the lift ride, held at 95% if late. Detour is
  1.6, as measured in Play (the director, 2026-11-17).
- 71 Q5 B: one merged icon per item with the total count; its ring is the oldest open ticket's.
- 71: a rail ticket shows Waiting; +N counts the folded icons; a table with no tablet has no row; distance is measured
  from the character.
- 73: doubling is the fix (Small 8, Trench 8, Large 16); garlic and mushroom take 2 places (kimchi 1); a cut bite is
  drawn at a quarter of a strip. A scattered-grate refusal (23 of 1,454 churn placements on a 6-top) is accepted.
- 74 (items 22 to 29): feeding is cancelled, never to be reintroduced; NPC and celebrity asks are dropped; PERFECT is
  meat only, once per piece, cap 10; GRILL MASTER keeps done pieces; each CHECK pays the bond as it stands, and solo
  diners can earn it; MOON is private (table totals on the card, own MOON on own tablet); no per-bite toast.
- 72 item 18: the cocktail glass map (OxbloodNegroni and WalnutSmoke rocks, Gramophone coupe, BlueHour highball,
  LightstickSoda tall) is accepted.

## Open items
- 72 item 18: a vessel per drink. Food builds the parts constructors and recipes in FoodDrinks (BrassKettle,
  BrassBowl, Teapot, TeaCup, HighballGlass, Coupe, StemGlass, TallGlass, RocksGlass; Liquid with RelCF and FullH),
  sizes in Kit.Food.Models, DrinkLay, a finish per drink and Kit.Food.Eat.Sips. Then send meshes the sha. Slotted after
  73 lands, beside 71 and 74.
- 72 item 17: `FoodBus.npcBite(character, seat, kind "bite"|"sip") -> boolean` (agreed with npc-clock, 2026-11-17).
  DalbitFood fills it; food picks the nearest unfinished dish or glass in Kit.Food.Eat.Reach of the seat (own place
  first) and writes exactly a player's bite attributes. Send npc-clock the sha.
- 74 S0 leftovers:
  - The "Wraps" MOON-panel tab needs the player tests changed (they assume VIP is the last of eight tabs).
  - The no-toast PERFECT grant needs a quiet `grantPlay` option in ProfileApi (coordinate with sky-car).
  - The React clip names go into Kit.Npc.Anim in S9, and the 14 new animation clips go to the director as an upload
    list.
- 74 S4: the shared `Summary` attribute never holds a player's own MOON; S6 and S8 carry it to the player's own
  tablet another way.
- 74 S2 added `title_ssam_master` to `studio/build/Catalogue.luau`, which `studio/context/district_plan.py` reads:
  check `which_suites` at landing.
