# Brief 83: tools over agents

The user, 2026-11-20: "I generally want new deterministic tooling that reduces on the reliance of LLMs and improves
throughput". The rule: `docs/ops/rules.md` "Tooling is Rust", "Tools over agents". Owner: the rust builder
(`docs/builders/rust.md`). New tools are Rust crates in `tools/rs/` (brief 62's quality bar); no Python.

Each item replaces a sequence an agent now carries out by hand with a tool the agent only runs, stopping on a FAIL.
The director's order, highest throughput first:

1. **Write turn scripts.** Today a `moonlight-writer` agent carries out a MOONLIGHT write turn step by step through
   Studio (`.claude/agents/moonlight-writer.md`, `docs/ops/build.md` "Recipes", `docs/ops/gates.md`). A tool takes the
   root and the commits and emits the turn as numbered, ready-to-paste `execute_luau` scripts, each ending in one
   PASS or FAIL line from the existing checks: the expected diff, the trial build beside the live one, the trial diff
   from the `Snapshot` sums, the swap, the gates (locks, joints, clearances), the snapshot and the console. The agent
   pastes them in order and stops on the first FAIL. The checks and their numbers stay as they are; only who
   sequences them changes.
2. **Expected diff.** The list of `studio/build` and `studio/context` commits on main since a root's last live build
   (`docs/ops/rules.md`) comes from git, not from an agent reading the log. Item 1 reads it.
3. **Director landing.** Landing a builder's commit (cherry-pick onto main, rebase, push), now done by hand by the
   director, becomes one `land.sh` mode that takes a sha.
4. **Upload id fill.** A Creator export CSV fills an upload list's id column: exact names first, then names the filter
   replaced with `#`, matched by length, with the Studio snippet that reads each Model's MeshId for the rest (as done
   by hand for brief 72 on 2026-11-20).

5. **Play recipes** (the user, 2026-11-20: "they always seem to have to rediscover how something works", "and it's
   quite slow"). Each checklist item a feature's Play needs becomes a committed recipe beside the feature's tests: a
   Luau module run through one PlayKit runner (`PlayKitRecipe.run(name)`) that takes the player's steps (seat, order,
   eat, pour, grill, through the existing PlayKitSeat, PlayKitGo and PlayKitProbe) and returns one PASS or FAIL line
   per check from live state. The implementer who made the change writes its recipe with it, since it already knows
   how the feature works; the playtest runs recipes and captures screens, and plays by hand only what no recipe covers.
   First owner: meshes (the runner and the food table recipes, after its brief 72 Play).

6. **idfill: newest upload wins.** When an export holds the same name and type twice (a re-upload under the same name,
   as for the scissors on 2026-11-20), idfill takes the row with the latest Date Modified instead of stopping on
   AMBIGUOUS.

Items 2 to 4 are small and may run beside item 1. Every new candidate the builders report goes on this list.
