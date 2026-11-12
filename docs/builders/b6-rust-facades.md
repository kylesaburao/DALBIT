# b6: the Rust tower facades (brief 64)

Started 2026-11-11 by k-bbq-roblox-5c (brief 64 items 17 and 18). Offline; no test place of its own (the director
arranges one for the look).

## The area

- **The Towers section's built parts, in Rust:** GUST, NEEDLE and SKY GATE, rebuilt whole from the study (brief 64
  item 20). The study's design is the floor: every piece in its per-tower export (scratchpad/facade-export/, from the
  Fable agent) has its game counterpart at its place and size. On top of that come the game's own detail (real trees,
  lit rooms, walkable decks, collision, streaming) and the ground level (lobbies, entrances, plaza, streets,
  drop-offs, Below, the train, the stadium envelope). The park, terraces and lintel painting are included; their
  runtime is a later brief. Today's tower parts are replaced, and only site position and turn come from the plan.
- **The spec:** `docs/detail-notes/64/facade-3d.html` (accepted, item 18) and brief 64 items 1 to 18. The game matches
  the study (`docs/ops/rules.md` "Building in the place"). The study wins everywhere (the user, 2026-11-11: "I am approving
  the artifact design, not an adaptation of the design onto existing constraints"): its massing, dimensions, counts and
  element sizes are built as drawn. Where today's forms, kit or place differ, they change to match the study. Where
  the study can't be built as drawn (a hard clearance such as the stadium envelope, a part cap, an engine limit), the
  plan lists it and the director asks the user. Nothing is adapted silently.
- **Moved from b5** (`docs/builders/b5-rust-seoul.md` "The Luau side of the switch"): the Folders and Models package
  and the deploy tooling (the deploy driver and the generated expected diff). The towers are the first Rust deploy.
- **Crates:** b6 owns the new `tools/rs/seoul-facades`. It builds on b5's crates (`geom`, `poly`, `planar`, `spatial`,
  `graph`, `checks`, `luaupage`, `kit`, `keepout`, `datum`, `seoul-core`, `seoul-towers`, `seoul-towerkit`) and b4's
  (`common`, `cache`). Message the owner first before changing either's crate.
- **Not b6's:** the Python towers generators stay b2's until the Towers switch. Python Roof, Production, Stadium,
  Below and Site keep their owners.

## Fixed calls (the director)

1. **The interim interface:** b6 replaces only the Towers section's pages, the built tower parts. The Python
   towers code stays the data source that the Python Roof, Production and Stadium read (forms, rig envelopes, shoes,
   housed ranges) until those sections switch. The plan lists every Towers page and every reader of one, and keeps
   each reader's inputs unchanged or lists the difference.
2. **Construction architecture** (`docs/ops/rules.md`): keep-outs come first:
   - the stadium's outer envelope, with the blocking check `towers.clear-stadium-envelope`;
   - the roof and its seats;
   - the rig envelopes at 79.058;
   - MOONLIGHT's junction and its covered roof (item 12);
   - the cores and the lifts.
   Elements are fingerprinted per tower, block, face and tier, built with the cache and checked locally. Only visible
   FAILs block, and there are no fix-up loops.
3. **Structure:** `DalbitSeoul` and its sections are Folders, and each element is its own Model. Every part is locked
   except the lights and the planting (the hover-lag fix).
4. **Materials:** palette 01, Moonlit Seoul (brief 64 item 19): the study's proposed set at 01, signature metals
   included. The plan maps every study material to a Kit entry. A tower-only entry at the 01 value replaces any entry
   shared with another building, and the plan lists each new or changed entry.
5. **Carry towerfix2:** carry the Python changes it lands (brief 60's director's calls, its section "NEEDLE through the
   stadium roof", and the lock flags). b2 sends the shas when it lands.
6. **Part count:** the plan gives the parts per tower against today's Towers section (MOONLIGHT is at 404,612 parts).
   The director brings the count to the user before the build.

## Order

1. Read: `docs/HANDOFF.md`, `docs/BUILDER.md`, `docs/ops/rules.md` ("Tooling is Rust", "Construction architecture",
   "Building in the place", "Code quality"), briefs 60 and 64, the spec file, `tools/rs/README.md`,
   `docs/detail-notes/62/rust-roof.md` (its package table is the model for yours) and `seoul-towers` on b5's branch
   `b5r-62-seoul` (landing soon).
2. Write the plan `docs/detail-notes/64/rust-facades.md`. It covers:
   - packages with signatures, dependencies and tests, as in rust-roof.md;
   - the page interface (call 1);
   - the material map (call 4);
   - the part counts (call 6);
   - the study-to-form differences.
   Send it to the director, and dispatch no implementer before the director's review.
3. Packages in parallel from a landed skeleton (`docs/BUILDER.md`).
4. A Play look in a test place built from the Rust pages, which the director arranges. Then the expected diff, the
   hold and one MOONLIGHT turn by a `moonlight-writer`.

## Live state

- Plan: `docs/detail-notes/64/rust-facades.md` on branch `b6-64-plan` (worktree `../k-bbq-roblox-b6-64`), head
  89396a3d0; reviewed by the director, answers in brief 64 items 21-22. b5's Luau folder audit copied beside it.
- Wave 0 (the skeleton): implementer running in worktree `../k-bbq-roblox-b6-w0`, branch `b6-64-w0` from
  b5r-62-seoul-land 7b3d2178e (mcheck `brief64:w0`). Then wave 1's F1, F2, F3, F7 and F8 in parallel. F4 to F6 are held
  until the revised study (the terminations, GUST at 92) is accepted.
- Asked: b5 is moving `ElementOut` and its helpers to seoul-core (it sends the sha); b3 sends NEEDLE's shaft-face spring
  z range from the post-trim build and runs the show lines' movement-data procedure on b6's sha.
- Surveys (ephemeral, session scratchpad `b6/`): spec-survey, towers-survey, crates-survey, ground-survey,
  clear/clearance.md, count-compare.md, and the node harness `b6/run/`. The plan carries their facts.
