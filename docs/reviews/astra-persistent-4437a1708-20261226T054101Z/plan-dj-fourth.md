# SHOW-01 / VP-01 related defect — same-DJ boundary grade and JOB ownership

Handoff workflow: assessed applicable (multi-phase audit); excluded at the user's request.

Planning only. Baseline DALBIT 03de76171. Follow docs/prompts/90-audit.md, docs/detail-notes/61/dj-workflow.md (rating, set word, handover), docs/ops/rules.md and AGENTS.md. Validate in the assigned worktree against concurrent VP-37 eligibility edits. No changes to MixLineApply, settlement activation, vote policy, paid amounts, profile writes or production. This isolated correction does not resolve default premature settlement or vote subjects.

**Reproduce before changes.** In studio/services/ServerScriptService/DalbitMix/tests, run the following read-only Luau probes. First pipe mix_decks.luau lines 1–293 through sed omitting fake step lines 210–212 and inserting prints of deck and h.clock.now in onRated and onLouder. Append `local h=started() own(h,DJ,DJ) load(h,DJ,Deck.B,"t3") tickFor(h,2) press(h,DJ,Verb.Play,Deck.B) send(h,DJ,{[Field.Verb]=Verb.Crossfader,[Field.Value]=1}) tickFor(h,2)`. For both probes send the combined source through `sed 's/--.*//' | tr '\n' ' ' | luau`. Real judge emits B SMOOTH then B louder at 1003.25. For the second probe append this to mix_vote_ownership.luau lines 1–168 (through setup).

```luau
for _, candidate in {false,true} do
    for _, rating in {N.Rating.Clean,N.Rating.Rough} do
        for _, first in {true,false} do
            local r = setup(candidate,false)
            if first then r.line.onRated(B,rating,{1}) end
            r.line.onLouder(B)
            if not first then r.line.onRated(B,rating,{1}) end
            local old = r.seen.mine[1]
            r.verdict(false)
            if candidate then old = r.seen.mine[1] end
            r.line.seatEnded(1,End.Asked)
            print(candidate,rating,first,old.setWord,old.setGrades,r.seen.mine[1].setJobs)
        end
    end
end
```

Both paths reproduce four grades on the old card. ROUGH drops GREAT SET to SET DONE. With CLEAN the next card gets zero JOB pay instead of the fixture's default 1 or candidate 7. Reversing callback order gives three CLEAN grades and the correct successor pay. Default card expires before timeout. This is a watcher-order defect, so the deliberately reversed direct calls are diagnostic controls only.

**Implementation.** In MixDecksWatch.luau read judgeAndWatch, rated, watchLouder, then trace MixVenue callbacks through MixLine.act/settle, ReplicatedStorage/DalbitMix/MixLineTurn.onAir, MixLineApply.run and MixLineBookings.close. On the rated transition path, the next accepted louder song renews a spent solo or B2B turn. onLouder synchronously settles and reapplies the deck projection through MixLineHolds, MixLineDecks and MixDecks.apply.

1. Preserve the existing single judge step, load-serial dedup on both decks, pre-transition Core.playersOf snapshot, private tell and CLEAN HYPE once. Split these from dispatching deps.onRated. Have watchLouder's existing held-change decision identify the accepted deck without duplicating hold logic. When a fresh grade coincides with an accepted change to that incoming deck, deliver onLouder once before dispatching the grade. For other samples preserve existing callback order, including no change, off-air, unrelated change and re-blends. Keep watchSilence last. No delayed task, speculative rollover, persistent grade queue or new per-sample tables.
2. For this coincident case pass only sampled players still represented by Core.playersOf after projection, preserving player identity, order and deduplication. Never substitute a new owner. If nobody remains (paused close or failed renewal without reseat), suppress score and JOB dispatch. A valid fallback reseat receives its own grade. Keep MixVenue’s bookings.matches and MixLine's active-token checks against the resulting booking and leave VP-37 eligibility with MixLineApply. Confirm surviving B2B members share one grade and receive at most one eligible JOB each. Preserve already-correct distinct-DJ handover ownership and existing fill handling.
3. Add failing-then-passing coverage using real judge mode in tests/mix_decks.luau alongside existing injected events. Capture actual same-sample callbacks and replay through real line setup in tests/mix_vote_ownership.luau or wire equivalent integration via a shared fixture. Assert outgoing grades, set word, good-set effects, new token JOB totals for CLEAN/SMOOTH, no JOB for ROUGH, successor grade retention and no duplicates. Cover both modes, pair, no ballot, timeout and pass with candidate receipts bound to the old token, paused close, renewal refusal, change of projected owner and a slower blend where louder precedes rating. Preserve distinct-DJ tests and once-per-load tell/HYPE checks. Coordinate any fixture edits with VP-37.
4. From root run `luau studio/services/ServerScriptService/DalbitMix/tests/<name>.luau` for mix_decks, mix_vote_ownership, mix_vote_profile and mix_line. Run AGENTS.md affected suites, fresh Rojo sourcemap analysis, Selene, StyLua and final code_quality --check-new with last three lines. Separate reviewer checks diff and regression evidence. Only if director assigns isolated Play, use a prepared recipe for a full turn with no waiter and an immediate crossfade to a fresh load, checking the outgoing card and next JOB once. No production or activation. Report offline and live evidence separately.
