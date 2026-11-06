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
