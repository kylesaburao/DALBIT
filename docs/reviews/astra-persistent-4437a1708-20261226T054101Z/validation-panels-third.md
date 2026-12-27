# Brief 90 panel plan validation

Reviewed plan-panels-third.md against the meals worktree, clean b90c-meals at 8c1259b5cda388038d3827133aab6908e9a0a4a5. Paths below are relative to studio/services. Planning only. No blocking findings.

## FOOD-08 / VD-17 — Pass

ServerScriptService/DalbitFood/FoodMeals.luau:575–578,640–651 calls “stepPlayer(player, t, pass)” before “local tally = orders()”. Its lines 335–358 compute “Setting.placeOf(other) == key and (world.seatOf(other)) ~= key” per non-Open panel. Each player contributes to at most one away key. One new scan after all transfers therefore preserves counts, including the separate occupied seat base and Open override. At 40 players and 20 non-Open panels, stable modeled lookups fall from 840 to 80. Preserve immediate openAt and giftsAt reads after between-pass changes.

TableHolds.luau:74–116 rounds each item/kind/owner group before summing. Grouping once per key preserves each numeric owner's total and all ownerless nongifts. Personal tickets still use Player identity. FoodRules.luau:182–204 orders by number presence, number and key. Filtering a sorted list before truncation preserves capped targets. FoodMeals.luau:449–457 and MenuServer.luau:226–236,254–262 support the proposed send order and per-key aggregation. Verify six shared diners reduce six held scans to one and compare complete payloads, CHECK, transfer and gifts as planned.

## ACCOUNT-04 / VD-08 — Pass for partial reduction

ReplicatedStorage/DalbitWork/WorkRules.luau:127–157,309–319 uses “names[s.name] = true” then checks configured names. ServerScriptService/DalbitWork/WorkShifts.luau:233 assigns “shift.name = name”. A per-build name index preserves availability across handovers. At 40 players, 13 resolved non-line chips and 10 shifts this models 5,200 visits becoming 400. Keep each build isolated as WorkView.luau:43–87 does.

ServerScriptService/DalbitProfile/ProfileState.luau:53 hides unready state. ProfileApiRuntime.luau:199–240 uses “acceptingWork = s.ready and not s.leaving”, roles and ranks, exactly the Work display inputs. Keep nil while loading and preserve ready failed-load behavior. Limit enumeration assertions to extraction after viewOf. ReplicatedStorage/DalbitProfile/ProfileRules.luau:441–447 still invokes ProfileMerge.run, whose lines 65–73 copy and index grants. At 40 stored profiles with 1,000 grants each this leaves at least 80,000 grant visits plus ledger replay and unchanged JSON builds. Keep this cost open pending measurement.

Checked git status -sb, git rev-parse HEAD, source and fixture headers via rg, nl and sed. Counts are derived from control flow. No implementation, suite runs, Studio, timing or live parity checks in scope. Future Play coverage remains dining transfer, CHECK, caps and gifts in TestPlace2/3 and work loading, shift changes, respawn, locks and ranks in isolated TestPlace.

Handoff workflow: assessed applicable (multi-phase audit); excluded at the user's request.
