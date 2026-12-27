# Brief 90 | ACCOUNT-07 and ACCOUNT-08 (Medium)

Handoff workflow: assessed applicable (multi-phase audit); excluded at the user's request.

Planning only. Baseline DALBIT b90c-accountmerge 208ad0f9d. From the director-assigned unserved worktree root check git status -sb, git rev-parse HEAD, git worktree list and git diff 208ad0f9d HEAD -- studio/services studio/player before edits. Preserve unrelated changes and coordinate shared Goals and Profile files serially. Read docs/prompts/90-audit.md (governs), docs/BUILDER.md, docs/ops/{codex,rules,architecture}.md, docs/detail-notes/61/strategy.md lines 365–374, and docs/reviews/astra-persistent-4437a1708-20261226T054101Z/{reports/account.md ACCOUNT-07/08,plan-accounts.md lines 93–94,plan-validation.md VD-06,verification.md section persistence}. Separate Astra 6.3 Medium validation before implementation, separate implementer and independent diff reviewer. Offline only. No Studio, Computer Use, HTTP, production data, real purchases, release, mode changes, migration, gate changes, visual changes or award redesign.

R and S denote studio/services/ReplicatedStorage and studio/services/ServerScriptService, C denotes studio/player/client. Paths omit .luau. These are source findings. No failing test or Play was run for this plan.

## ACCOUNT-07 | Roles, work hints and rated sets

S/DalbitProfile/ProfileApiRuntime.rolesOf and ProfileRoles.usable already supply roster roles. R/DalbitWork/WorkRules.chips resolves them from Kit.Npc.Staff. R/DalbitGoals/GoalsConfig still requires post IDs for Mix, Play and Set. GoalRules already supports drawRoles. S/DalbitGoals/GoalsSignals.eventOfSet emits a roleless Set. GoalsRun.receive injects HallDj only for goalLedger sessions. Neither path can naturally draw Set. Existing tests feed HallDj directly or check only the event shape.

1. In R/DalbitGoals/{GoalsNames,GoalsConfig} use named roster Bartender and Dj as Mix and Play roles for both draw and Job matching. Use Dj only as drawRoles for weekly Set, with the existing Roles requirement and Set kind. Remove only the synthetic Set role assignment in GoalsRun.receive. Keep Goals.server's server-only GOOD/GREAT filter, rated source identity, time, zone handling and current booking checks. No new DJ source, access, settlement or reward route. A track Job, song or GreatSets stat alone never completes Set.
2. Preserve the four existing bar chip IDs and HallDj as optional hintChips on the respective daily definitions (Def, Extra and def constructor). Resolve hintChips then roles then the current empty list for known goals in a single pure C/WorkGoal helper called by C/WorkCard and studio/player/tests/work. Preserve unknown-ID warning and suppression, existing Carry and Feed behavior and no-shift handling. Check the mapping against WorkRules.chips(WorkConfig.build(Kit, Plan), Kit.Npc.Staff). Keep chip IDs out of server eligibility for Mix, Play and Set.
3. Protect the newly available Mix and Play rows from generic jobs. Bar chips also handle Carry. WorkRules.stat already supplies Mix and Decks counter keys through ProfileShift.job in the single Job entry's stats. S/DalbitProfile/ProfileGrant.of omits that evidence. Add optional jobStat to its Grant and S/DalbitGoals/GoalsTypes.Grant for Job only, from the sole unit increment in that entry, absent for missing or ambiguous evidence. In GoalsSignals.eventOfGrant put it on Job's existing event.stat and use GoalsConfig's existing stat filter with named Mix/Decks keys shared from R/DalbitWork/WorkNames and referenced by WorkConfig.Verbs and GoalsConfig. Use GoalMatch's existing role, kind and stat checks. In GoalsRun register countedStats from definitions consuming Kind.Stat only, plus existing flight stats, so a Job's secondary stat signal cannot enqueue duplicate progress. Preserve Jobs with no stat for all other definitions. No extra grant, new signal, persisted field or general verb conversion. ACCOUNT-09 / VD-09 remains separate.

## ACCOUNT-08 | First promotion

R/DalbitProfile/ProfileRanks.read has the actual nextStep. S/DalbitGoals/GoalsContext.nextRank looks up the current name in GoalsConfig.RankOrder starting at CREW, dropping NEW. Extend ProfileRanks.Rank with optional nextName from the same nextStep as nextAt, both absent at maximum. Carry it through S/DalbitProfile/ProfileApi.Rank and S/DalbitGoals/GoalsTypes.RankInfo and refresh header contracts. ProfileRoles.ranksOf and ProfileApiRuntime.read already forward the table. Consume that pair directly in GoalsContext, remove RankOrder and the redundant rules parameter from the local helper. Preserve nearest-distance selection, existing tie behavior, RankWithinShifts, all-role input and the Rank grant trigger. No fallback ladder, unlock-policy changes, replacement goals or redraw of an existing day/week. A maxed role has no next step even when a different role remains NEW.

## Acceptance and checks

First record failing controls on the baseline, then require passing candidate assertions. Use existing tests below and a focused S/DalbitGoals/tests/goal_eligibility fixture using the real Kit loader from S/DalbitProfile/tests/goal_overlap_probe and fake Profile adapters from profile_roles/profile_api. Avoid copying production logic. Use actual roster, locks, ProfileRoles.usable, ProfileRanks.read, GoalsContext.build, GoalsSignals and GoalsRun. Exercise default and explicitly injected goalLedger with fake storage only.

- Locked, refused and chip-only roles cannot qualify. Acknowledged MOON unlock or pass and staff make the right candidates available at a new draw. Isolate eligible pools or use deterministic seeds to distinguish eligibility from selection. Test saved rows unchanged, next draw and valid daily swap, short weekly pool, all cards with Chef locked and no close rank. Check real Work hints on every matching chip, unrelated and missing chips.
- Drive real ProfileRules.job through ProfileGrant and landed callbacks. A mixed drink and deck track each count once on the intended row. Wrong role, Carry, missing evidence and the parallel stat channel add nothing. Apply the real roleless rated event to a drawn Set, check completion and existing fixed reward once, repeat the same source after completion, and check another player remains independent. Preserve ledger replay tests. Report any disabled producer path separately from consumer coverage.
- Replace the impossible CREW-at-two fixture in goals_run. Test configured thresholds using Kit.Profile.Ranks.Steps and GoalsConfig.RankWithinShifts, including the audit's current 1, 2, 4, 5, 12, 27 and 30 shifts. Expected weekly eligibility in that order is no, yes, yes, no, yes, yes, no. Verify NEW to CREW, CREW to SENIOR, SENIOR to LEAD, max, nearest competing roles and an actual rank-up grant completing the row once. Check saved order/counts across rejoin and eligibility changes.

Run from repository root after authorized implementation.

```sh
R=studio/services/ReplicatedStorage
S=studio/services/ServerScriptService
luau "$R/DalbitGoals/tests/goals.luau"
luau "$R/DalbitProfile/tests/roles.luau"
luau "$S/DalbitGoals/tests/goals_run.luau"
luau "$S/DalbitProfile/tests/profile_roles.luau"
luau "$S/DalbitProfile/tests/profile_api.luau"
python3 -B studio/gates/luau_bundle.py "$S/DalbitGoals/tests/goal_eligibility.luau" kit studio/npc/tests/kit.luau
python3 -B studio/gates/luau_bundle.py "$S/DalbitProfile/tests/goal_overlap_probe.luau" kit studio/npc/tests/kit.luau
python3 -B studio/gates/luau_bundle.py studio/player/tests/work.luau studio/build/Plan.luau kit
git diff --check
```

Run tools/rs/bin/which_suites --files with edits and shared readers, then tools/rs/bin/run_suites --cache with one --only per selected suite if nonempty. Follow AGENTS.md fresh sourcemap and per-file luau-lsp, selene, stylua checks, Builder long-job procedure and final tools/rs/bin/code_quality --check-new once. Report last three lines, IDs, revision, files, actual tests, unresolved producer or live coverage and any failures to the director. Keep live Play pending director allocation for actual unlocked HUD hints, track and rated-set delivery, and first rank progress in an isolated environment. No production activation.
