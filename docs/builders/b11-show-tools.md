# b11: show tool speed (brief 48)

Spec: `docs/prompts/48-tool-optimization.md`, "Show tools and tests" and "The review loop". b10 owns the Seoul plan side (`docs/builders/b10-tools.md`).

## Rules that bind this area

- Nothing new persisted to disk as a speedup; memoizing inside one process is fine.
- Output identical: `generate_numerics.py` then `--check` with no diff; `eclipse_proofs.sh <ref>` SAME and `rave_golden.sh <ref>` GOLDEN SAME where their code is touched.
- No check removed or weakened. Python stays on Apple's 3.9.6. One heavy job at a time through my own `one_at_a_time.py` copy.
- Talk to b5 before changing `flash_cap` or `FlashGate`.

## Measured (2026-11-06, one run each on a loaded machine; shares from `luau --profile`, interpreter)

- `rave_hook`: `string.match` 32.7% and `string.find` 27.1% self, almost all the log filters re-parsing every line. `RaveMock.play` is 29%.
- `flash_cap`: 90% in `VenueTrack.compile`, 84% in `PathRate.levelShares` during scene preparation (Orbit 36%, DriftingArcs 22%, BreathingCrown 16%, Tide 11%). `RoomShow.evaluate` 10%.
- One compile of all 43 venue-tracks: 10,752 `levelShares` calls, 511,104 `shareAt` calls, 8,562 distinct result tables, 21.3 CPU-s under `-O2 --codegen`. Hanmadang has 33 tracks and 72 fixtures.
- `luau_bundle.py` and `generate.py` run `luau` with no flags; `rave.sh` passes `-O2 --codegen`, which doesn't reach code run through `loadstring`.
- Numerics: Python mostly waits on the `luau` child (saved profile, `run_compiler` 89.6 s self of 112 s). The child hasn't been profiled.

## Not measured yet

`rave_show`, `eclipse_proofs`, `prepared_*`, `rave_golden`'s dump, and what the numerics child spends its time on.

## In flight

- `b11-ravelog`: the log filter fix, under an implementer.
- `b11-tools`: b10's `mirror()` clone cherry-picked, unpushed. `luau_bundle.py` is a numerics input, so it lands with one regeneration together with any flag change.
- Flag comparison on four suites: `scratchpad/b11/exp/flagrun.log`.

## Handed over from b10

`b10-golden` at cdfe240d (squash the net change; its parent holds the ruled-out cache code; no real run of the final form yet), `b10-stylua` (uncommitted in b10's worktree; 167 processes, 23.2 CPU-s before), `b10-bundle` at cc3579be (77.2 to 3.4 CPU-s over 117 suites).

## Open

- Narrowing the numerics inputs from the `Beams` block: the plan is with the director, not built.
- The review loop, once the listed work has landed.
