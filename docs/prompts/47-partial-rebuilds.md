# Brief 47: rebuild only what changed

Area: how a built change reaches MOONLIGHT. The user (2026-11-06), of brief 46's rebuild of Stadium, Roof and Towers for a laptop, lights and
two tags: "analyze how to split/modularize/break up the build system so we don't have to literally reconstruct everything for minor changes".
The analysis, with its evidence and the replay tables, is `docs/reviews/2026-11-06-partial-rebuilds.md`.

Answered by the user, 2026-11-06, the rec ("Queue the whole path now"), which covers these decisions:
1. Swaps may be at chunk level. The sibling build, trial diff, gates and Play run stay. Whole-section swaps stay for large changes.
2. One scratch-place replay of real deliveries, in TestPlace, as the proof.
3. Old chunks stay in ServerStorage until after the user saves.
4. An Edit-time patch route for tag and lock-only changes, not client-side tagging.
5. The decoded plan diff is the review artefact for generated pages.
6. Per-section versions beside BuildVersion.
Left unchanged, not decided: whether plan version feeds the numerics check (ask the movement-data owner), and runtime-made fittings (not for fittings).

The path, in order; each step stands alone:
1. Commit the decoded plan diff. Proof: it reproduces the report's cross-check table.
2. One-off Edit tag and lock patches. Proof: exact counts, and `S.rows` unchanged.
3. The fingerprint as a new module and offline test. Proof: two builds of one commit match; each replayed delivery differs in exactly the chunks the report lists, plus a tag and a Locked fixture.
4. Run the comparison read-only at the next full turn, and time each chunk move in a test place.
5. Replay once in TestPlace: build at d837fd3b, graft forward through e09cb73c, 574a99ca, dce17eed and the brief 46 console rebuild; at each step a full section build must equal the grafted one by fingerprint, `S.rows`, locks, part and light counts; one Play smoke at the end.
6. Turn on chunk swaps for Seoul in MOONLIGHT and update `docs/ops/place.md`, `docs/ops/build.md` and `.claude/agents/moonlight-writer.md`.
7. Extend to the district and then ECLIPSE, after a reference audit of each.
8. Only with evidence, later: section-scoped generation, then per-section numerics inputs.
Row-level delta writing stays off the path.

Answer check: per `docs/ops/briefs.md`, before this brief closes.

## Answer check

Read at main fc83bc81 (b1, 2026-11-07, brief 50 item 5), from the code, not earlier reports. Live: read working in the code, naming what drives it; the sha is where it landed on main, and for `studio/build` or `studio/context` the delivery that took it to MOONLIGHT. A decision is live at the sha that enacted it. The last column is what a Play run still has to show (none where offline tests or the code read show it, or where it was seen in Play).

| Item | What | Status | Sha | How read working | Play |
|---|---|---|---|---|---|
| D1 | Swaps at chunk level; whole-section swaps stay for large changes | live (decision) | d4cd5457, aa5f5831, 1d05ba7b | `SeoulGraft.plan` and `apply` (`studio/context/SeoulGraft.luau:230, 378`); the procedure in `docs/ops/build.md:117-158`, the whole-root fallback at `:283-290`. | N |
| D2 | One scratch-place replay in TestPlace as the proof | none | aa5f5831 (offline only) | Only an offline replay was built (`studio/context/tests/seoul_graft_replay.py`, d837fd3b to 7ff37e83); no TestPlace replay is recorded. | N |
| D3 | Old chunks stay in ServerStorage until the user saves | live (decision) | d4cd5457 | `SeoulGraft.apply` keeps a `SeoulGraft_<label>` folder (`SeoulGraft.luau:387`), preflight refuses a used label (`:325-327`); used live for items 67 and 68 and the Below graft. | N |
| D4 | An Edit-time patch route for tag and lock-only changes | live | 9ace1bc7, 6bf792d7 | `SeoulPatch.apply` (`SeoulPatch.luau:255`) refuses unless the counts are the expected ones (`:215-223`) and reports rows unchanged; recipe `build.md:262-282`. Not yet used in a place. | N |
| D5 | The decoded plan diff is the review artefact | live | 5da159b4 | `studio/context/seoul_plan_diff.py:458` (`--rows`, `--chunks`), required by the expected-list step (`build.md:128`). | N |
| D6 | Per-section versions beside BuildVersion | live | d4cd5457 | `SeoulNames.Attr.SectionVersion` stamped by `SeoulBuild.luau:66` and `SeoulGraft.stamp` (`SeoulGraft.luau:347-370`). | N |
| P1 | Commit the decoded plan diff | live | 5da159b4 | `seoul_plan_diff_test.py` asserts the decoded cross-check values. | N |
| P2 | One-off Edit tag and lock patches | live | 9ace1bc7, 6bf792d7, 121c7069, da175ea8 | `SeoulPatch` and `SeoulTree`; `tests/seoul_patch_delivery.py` replays the real lock delivery (exact counts, rows unchanged). | N |
| P3 | The fingerprint module and offline test | live | 83a7393f, 62237588, 631831f6, 785c9cbb, 3d1d9831 | `SeoulFingerprint.luau`; `tests/seoul_fingerprint.luau` (six sections) and `tests/seoul_fingerprint_replay.py` (each delivery against the plan diff's chunks, plus a tag case). | N |
| P4 | A read-only comparison at the next full turn; time each chunk move | none | | Neither is recorded; grafts went live directly. | N |
| P5 | Replay once in TestPlace, with a Play smoke | none | aa5f5831 (offline prep only) | Offline replay only; no TestPlace run or Play smoke recorded. | N |
| P6 | Chunk swaps for Seoul in MOONLIGHT; the three docs | live | d4cd5457, b9719fd6 | `moonlight-writer.md:30-37`, `place.md:53-60`, `build.md:117`; used live: Production and Stadium from 81a92085, Below from 685a9e59. | N |
| P7 | Extend to the district, then ECLIPSE | live | f8b3e6e3, a57e2c5d, 3f645c3a, 26326fc2, 4a480664 | District and Sky Garden through `SwapMover` (`build.md:206-239`); the Building (ECLIPSE) through `SeoulRewire` with union units swapping whole (`build.md:241-260`). Not yet used in a place. | N |
| P8 | Later, with evidence: section-scoped generation and numerics | none | | Not started; the brief keeps it for later. | N |
