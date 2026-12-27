# Brief 90 offline findings for ACCOUNT-17, VD-13 and base grant replay

Ledger investigator, DALBIT main 03de7617181addd2b57fed42aeb3034c2a09ed82. Offline fake encoded stores only. No game changes, external services or activation. S and R below mean studio/services/ServerScriptService and studio/services/ReplicatedStorage.

## Results

The default goal writer still loses independent progress. The injected goal reducer passed the tested overlap and migration cases. Base grant replay after history eviction is separate and affects both modes. Keep migration and DJ settlement disabled.

| Scenario | Default ProfileSession.configure | Injected GoalLedger |
| --- | --- | --- |
| Concurrent sessions loaded the same draw, Table commits first | Table/Work/weekly Meals 0/8/0, balance 40 | 2/8/2, balance 40 |
| Work commits first | 2/0/2, balance 40 | 2/8/2, balance 40 |
| One real P.meal, lost reply, no intervening grants | +0 MOON, +0 meals on retry | +0, +0 |
| Same, 998 new IDs from direct writer | +0, +0 | +0, +0 |
| Same, 999 new IDs | +20, +1 | +0, +0 |
| Same, 1,000 new IDs | +20, +1 | +20, +1 |
| One real P.meal then 1,000 valid P.count entries in the same unacknowledged save, no other writer | +20, +1 | +20, +1 |

Overlap used goal-only signals to isolate progress and fixed rewards. In candidate overlap runs the seed writer had already migrated the shared record before both readers joined. All MOON deltas matched earned deltas. In the default case a following goal snapshot consumes another grant ID, so 999 newer IDs from the other writer suffice. The operative boundary is the meal ID's actual position among the latest Kit.Profile.GrantMemory grants. The test controls verified membership before retry. The history pressure is synthetic. Frequency on real servers was not measured.

The checked-in goal_overlap_probe includes two real meals, lost reply, another writer evicting their grant IDs and retry. Balance/earned rose 1081 → 1121, Meals 3 → 5. Table/Work/weekly Meals stayed 2/8/2. Its pass explicitly allows the repeated base award at S/DalbitProfile/tests/goal_overlap_probe.luau lines 366–377. Goal-only controls and other bundled scenarios passed. The separate goal_ledger suite passed, including retained evidence, uncertain incomplete records, rollover, swaps, invalid schema, lifetime and purchases. Its example compact JSON sizes were 1,107 and 43,822 bytes, with 2 and 22 witnesses and 0 and 1,000 grant IDs. These offline fixtures do not bound arbitrary production records or measure Roblox serialization.

## Rollback matrix

Started with unmarked default page, queued Work on stale writer, then migrated by candidate session with one meal.

| Reader or writer | Observed |
| --- | --- |
| Current default direct reader and unrelated direct writer | Both refused the marked record. |
| Current default stale ProfileSaves flush | Refused with ProfileSession incompatible goals, retained all 10 queued entries, durable key unchanged. |
| Candidate reader and unrelated direct write | Succeeded, persisted sections remained equal. |
| Candidate direct write containing stale legacy snapshot and fixed grant | Refused, whole key unchanged. |
| Actual audit revision 4437a1708 ProfileRules and its original dependencies | A stale unmarked section submitted via original setSection and merged against the marked key removed the marker. Table/Work/weekly Meals regressed from 1/0/1 to 0/0/0. |

Current default protects marked data by refusing it, leaving affected users without ordinary reads and writes. Returning to this default cannot provide operational rollback. Already-running historical servers can erase the marker. No evidence here establishes exclusion of older writers in every place sharing the store, pending write drainage, compatible operational rollback, or end-to-end replay safety. Keep the user decision from docs/prompts/90-audit.md, including honoring the next legitimate completion of an unknown incomplete record once and preserving known payment evidence. No backfill or wipe.

## Shared replay boundary

S/DalbitProfile/ProfileSaves.luau lines 194–225 retains the covered prefix across a lost response. R/DalbitProfile/ProfileRules.luau lines 606–635 builds a stable meal ID and captures the amount and meals stat. R/DalbitProfile/ProfileMerge.luau lines 91, 106–107, 140, 156, 180 checks rolling membership, credits, then trims. The replay skips admission and goes straight to merge. R/DalbitProfile/ProfileProgress.luau and R/DalbitGoals/GoalLedger.luau independently deduplicate goal operations. They cannot establish base grant ownership. S/DalbitProfile/ProfileSession.luau lines 15–40 configures legacy by default and refuses marked records. S/DalbitGoals/GoalsRun.luau lines 141–160 and R/DalbitProfile/ProfileStoreFields.luau lines 86–90 save whole legacy sections.

A defensible general retry guarantee requires evidence for an unacknowledged committed prefix to survive every intervening session and direct write, bound to the original writer and exact covered work. Later legitimate tails and overlapping sessions remain independent. Evidence can expire safely only once replays are excluded. Enlarging the rolling window, a meal timestamp cutoff, local callback dedupe, or changing GoalLedger alone cannot establish this invariant. No general persistence fix or cutover was authorized here.

## DJ impact

An isolated adaptation of S/DalbitMix/tests/mix_vote_profile.luau inserted exactly its R.grantMemory unrelated zero-point stat entries using the real Rules.merge and encode before the fixture lost the first reply. Its independent test economy uses 100 IDs. With Profile-first, a first commit of 42 led to final balance 153 instead of 111, GreatSets and role shifts 1 each. In the other order, the 111 commit became 222 and GreatSets and shifts both became 2. This is repeat persistence after one local verdict. It is no measurement of live frequency or production values. The show investigator received these results.

## Reproduction

Run the checked-in controls from the repository root at the pinned revision.

```sh
python3 -B studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitProfile/tests/goal_overlap_probe.luau kit studio/npc/tests/kit.luau
python3 -B studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitGoals/tests/goal_ledger.luau kit studio/npc/tests/kit.luau
```

The additional single-meal and DJ probes were temporary adaptations. For the meal boundary, start each run from a fresh store. Apply a single meal, discard its successful reply, merge the indicated number of unique count IDs into the stored value, check membership of the original meal ID and retry the unchanged session. Compare the durable balance, earned amount and meal count before and after retry. For self-eviction append the count entries before the original save instead. For the DJ fixture insert the count entries after the first successful merge and before its reply is lost. The original tests alone do not run that matrix.
