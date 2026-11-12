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
- **`studio/lifts` (G5, brief 64 item 21):** no builder owns the lifts today (`docs/builders/README.md`), so b6 makes
  the change: several banks per tower and more stop keys, today's rows and behaviour unchanged, the lifts' own suites
  (as `which_suites` names them) at the landing; a pointer is in `docs/builders/b5.md`, the old lifts record.
- **TowerCeiling is Rust-only** (b5): no `TowerCeiling` key in `seoul_towerkit_values.FINISHES` and no Python
  generator emitting `K:SeoulTowers.TowerCeiling*`, since the Python resolver can't read Kit.SkyArt's material.
- **Not b6's:** the Python towers generators stay b2's until the Towers switch. Python Roof, Production, Stadium,
  Below and Site keep their owners.

## Moved from b5: the spec (copied from `docs/builders/b5-rust-seoul.md` at main 5613b881c, lines 27-37)

  - **Folders and Models** (the director; a user-reported bug: hovering towers outlines all of `Workspace.DalbitSeoul`, a Model, and lags): the Rust output builds `DalbitSeoul` and its sections as Folders and each element as its own Model, so hover and click outline one element. The package audits every reader that treats `DalbitSeoul` or a section as a Model (SeoulGraft, gates, Snapshot, `GetBoundingBox`, `PrimaryPart` callers) and changes it; every built part is locked except the editable finishes (towerfix2 does this in Python now). The audit: `docs/detail-notes/64/luau-folder-audit.md` (on `b6-64-plan`).
- **The deploy tooling on the Rust output** (the director, 2026-11-11; user-approved, the process analyst's items 1 and
  2, "Construction architecture" point 5), built once the Roof is under way and before the first Rust deploy:
  - the **Studio deploy driver**: one Luau module that runs, per section from a generated call plan, the fresh tree,
    the sibling build, `SeoulGraft.plan`, apply (or the `SeoulPatch` route), locks, counts, console and the stray
    check, yielding per chunk; it stops at the first blocking result keeping what is applied ("keep, resolve,
    resume"), returns one verdict (with the turn-log line) read by one short call, and resumes from that section;
  - the **generated expected diff**: one command printing the changed elements per section from the live stamps and
    the graph's manifest fingerprints, which the driver compares with `plan.paths` itself.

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

Updated at each step (the director's order, 2026-11-11), so a fresh b6 can take over from here.

- **Plan:** `docs/detail-notes/64/rust-facades.md` on `b6-64-plan` (worktree `../k-bbq-roblox-b6-64`), head a2768352e;
  answers in brief 64 items 21 to 23. The spec is the revised study, main eeda0bd9d (sha256 starts 9f20ee01).
- **Wave 0 (skeleton):** `b6-64-w0` (worktree `../k-bbq-roblox-b6-w0`), head 349314b4a (skeleton, fix pass, TagCursor),
  on main 0354cfdef. Its land.sh passed the gate and check.sh but stopped at the push retry (main moved: Cargo.lock,
  README, checkset); not rerun: it lands inside `b6-64-wave1`'s one land.sh.
- **w0b** (one shared commit: oracle and fixtures moved to eeda0bd9d from `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/r2/out3`, `data/site.json`
  `{sites, stadium}`, new Helper names `CollarGlass`/`CollarStop`, a `site.rs` stub, `serde_json` as a normal dep,
  `FacadeError::Data`, a shared `TOL` in `tests/support`): implementer running on `b6-64-w0b`
  (`../k-bbq-roblox-b6-w0b`), from 349314b4a.
- **Wave 1, committed, each from the skeleton** (unlanded; worktrees `../k-bbq-roblox-b6-<pkg>`):
  F1 kernel 1e2b972bb (`b6-64-f1`; needs `EdgeTag::Return`/`Open` ('r', 'x') for F2, and its `kernel_ref.js` moved to the
  new spec); F2 primitives, pieces, `site.rs` f79746905; F7 park and ceiling ac80983e2; F4 GUST 0b289da52; F5 NEEDLE
  dc96940fd; F6 SKY GATE cb7a04568. Builders take `(t, rng, data: &SiteData)`; F6 still needs `data` added.
- **w0b done:** 8d63a1849 (new spec sha256 9f20ee01...a491c4; counts gate 4,236/6,804/761, gust 5,780/26,908/138,
  needle 7,970/10,084/48; seeds and draws unchanged).
- **Wave 1 stacked and at parity** on `b6-64-wave1` (`../k-bbq-roblox-b6-wave1`) head a68930ce2 on main ca5032ef5:
  skeleton, w0b, F1, F2, F8, F7, F4, F5, F6, the convention commit, the primitive records (`study/prim.rs`). Every
  tower matches its revised-spec export (counts exact, samples within 1e-4 with tags, seedEnd, collarBay, NEEDLE's fin
  foot 170). Its one `land.sh` is running (pid 59909, log `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b6/land/wave1.log`, mcheck `land:b6-wave1`).
  Calls made: collar glass, NEEDLE's fin glass and NEEDLE's first crown tier (its sky stop) get no lit rooms (lobby
  glazing, black glass, a real room); a room's tone maps (texture, tone) to the hex's first place among LIT's 13; a `RingSegment` record
  per segment; `lifted` = a corner lift above 0 at either row.
- **F8 done:** 14b46b72f (`b6-64-f8`): `face_rooms` matches the study on 552 rooms; counts 3,174 / 3,481 / 3,023 (any
  lit pixel shown); stacked after F2.
- **Wave 2:** L1 the lowering done (`b6-64-l1` e6d81bdc5: the user's hybrid ring route, item 24, in `lower/route.rs`;
  rings 21,268 / 5,820 / 4,484, worst miss 0.096); L2 done on `b6-64-l2`: additions 0ac73f200
  plus its comment-only follow-up 66d42774e (they stack), and the held commit 13df8728f (the 5 changed entries, for the
  MOONLIGHT turn only); rooms stored at the study tone x 0.5 (Neon at the house's low value, not yet seen in Play); the game surface `b6-64-game0`
  d3ed292f1 (`src/game/mod.rs`: GameRow, RowFlags, GameLight, GameOut), and on it L3 rooms and backings (584718b36: rooms 2,960 / 3,231 / 2,843, backings 184 / 176 / 188, NEEDLE's sky-stop tier clear; F8's GUST
  count used a pre-revision export), L4 planting (4e7e8819a + 5c1b71d36 cylinders as the Sky Garden; in the wave-2 stack; about 1,104 /
  384 / 2,732 parts, full detail kept),
  L5 park and ceiling, L6 seals (done e1f7aee2c: strokes 17 / 14 / 24, narrowest gap 2 strokes at every size), L7 elements, flags and streaming (done e9aad2645; into the wave-2 stack with the container id `towers.<Tower>`
  and the missing ElementKind variants) (`b6-64-l3`..`l7`). Asked b5 for a `nonatomic` stream and a LevelOfDetail
  column in seoul-core's Models rows; D1 changes the Luau reader to match. L8 show lines (done 47f1c555c: runs eave/chamfer GUST 6/32, NEEDLE 7/160, SKY GATE 4/12 against today's 4/16,
  7/80, 4/16; run models are elements of a ShowRun kind; the inventory goes to b3 with the stack's sha)
  and G5, the lift banks per leg with more stops (`b6-64-g5` 7fce3aabe: several banks per tower by a `wall` field,
  LegTerrace1-6 roles; follow-up running: LegPark1/2 stops so players reach the leg banks from the park, every plate
  lists all the tower's stops, liftfields split, README 22 updated; lands on its own; walls stay plan-x, so G3 puts
  each LiftLobby on a plan-x wall inside the core or the leg). Game contract: `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b6/w2-contract.md`.
- **Contract for the ports:** `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b6/w1-contract.md` (ephemeral; its rules: frozen shared surface, own files, own
  cargo target, no check.sh outside land.sh, tags, parity at 1e-4).
- **Peers:** b5's finish keys (`seoul_core::finishes`) landing on `b5r-62-finishes`; P3 `stone_spec` 8e16328cd lands
  after wave 1 (G2 reads it); b3 sends NEEDLE's spine z and runs the show lines' movement-data procedure on b6's sha;
  the hook's "rs/gate" false positive is fixed on main 1d5368bed.
- **NEEDLE matched its export in full** (old spec, on an overlay of F1 and F2); GUST reaches seedEnd; park pieces equal.
- **The Play look's checklist** (before the turn, in the director's test place): the room tones at x0.5 Neon and
  TowerWater's Reflectance 0.3, SKY GATE's 44 seal with its 1.33-stud strokes, and TowerSealStroke at the study's
  white (255,244,224) as Neon (the Python kept a low value so the glow fills no gap) against the study's same views (the director's house conventions, changed there only if
  they don't read like the study).
- **For the wave-2 integration:** swap L1's local mirrors (`Prim`, `GlassFaces`, `FinishKey`) for the stack's and
  `seoul_core::finishes`; add a `FacadeError` variant wrapping `LowerError`; make `study::needle::sites` public so
  L3's `clear.rs` uses `sites::CROWN_GLASS`; the lowering marks the seals' white grid boxes `Replaced(Seal)` through
  `game::seal::stands_in`.
- **Running now:** the wave-2 integration on `b6-64-wave2` (from `b6-64-wave1`; stacks L1, game0, L3, L6, L2's additions,
  the shared fixes; L4, L5, L7, L8 join as they report); G3 the ground level (`b6-64-g3`); L4, L5, L7, L8, G5.
  C1 with G1 running (`b6-64-c1`: keep-outs from the peer pages and the towers.* checks; local mirrors of seoul-roof's
  peer reader and RigRing's fields until b5 moves them into seoul-core; walks and guards port skygarden_plan.py's rules). Still to brief: G2
  interface band (needs b5's P3), G4 facts, R1 run and pages (after the wave-2 stack's first steps), D1 deploy (Luau).
