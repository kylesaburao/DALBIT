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

  - **Folders and Models** (the director; a user-reported bug: hovering towers outlines all of `Workspace.DalbitSeoul`, a Model, and lags): the Rust output builds `DalbitSeoul` and its sections as Folders and each element as its own Model, so hover and click outline one element. The package audits every reader that treats `DalbitSeoul` or a section as a Model (SeoulGraft, gates, Snapshot, `GetBoundingBox`, `PrimaryPart` callers) and changes it; every built part is locked, lights and planting included (brief 64 item 22). The audit: `docs/detail-notes/64/luau-folder-audit.md` (on `b6-64-plan`).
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
3. **Structure:** `DalbitSeoul` and its sections are Folders, and each element is its own Model. Every part is locked,
   lights and planting included (docs/DIRECTOR.md; the user: the editable exception "was arbitrary").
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

## Live state (handoff, 2026-11-11, written by the first b6 for its replacement)

Worktrees are `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-b6-<name>`. Helper reports come to the new b6. Scratch
contracts the helpers follow (ephemeral): `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b6/w1-contract.md` (wave 1 rules, tags, primitive records) and
`/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b6/w2-contract.md` (the game layer).

**The spec and the user's answers.** The revised study is the spec: main eeda0bd9d `docs/detail-notes/64/facade-3d.html`
(sha256 9f20ee01b690bd9960dbb43ab03876ed846f279a8a53bf15f8f33836a5a491c4). Brief 64 item 23: it adds the collar stops at
the stadium (designed terminations), NEEDLE's drum-side fin stopping at 170 with a keel, GUST's junction 2,000 to 2,092,
SKY GATE's six terrace lift stops; draw counts and seeds unchanged. Item 24: the ring route "Hybrid plates": eaves as
face plates, lips, rails and closures one solid each. Items 21 and 22: the user's and the director's answers to the plan.

**Plan:** `docs/detail-notes/64/rust-facades.md` (this branch, `b6-64-plan`). Section 11: about 74,800 parts for the three
towers (today 85,349), MOONLIGHT about 394,100 of 500,000.

**Landed / landing**
- Wave 0 + wave 1 on `b6-64-wave1` head a68930ce2 (on main ca5032ef5): skeleton, w0b (oracle on the revised spec),
  F1 kernel, F2 primitives and pieces and `site.rs`, F8 rooms on glass faces, F7 park and ceiling, F4 GUST, F5 NEEDLE,
  F6 SKY GATE, one builder shape, primitive records (`study/prim.rs`). All three towers match their export (counts
  exact, samples within 1e-4 with tags, seedEnd, collarBay, NEEDLE's fin foot 170). **Its one `tools/land.sh` is
  running:** pid 59909, log `/private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/7656958b-deba-4828-824b-f7ba40cf4a1c/scratchpad/b6/land/wave1.log` (ends `DONE exit N`), mcheck `land:b6-wave1`. If it stops on a
  moved main, don't rerun it blind: rebase the branch onto main, rerun once, tell the director.

**Wave 2 packages (committed on their own branches)**
- L1 lowering `b6-64-l1` e6d81bdc5 (on f1048cfef, c3e4686a1): the hybrid route in `lower/route.rs`; rings 21,268 /
  5,820 / 4,484, worst miss 0.096. L2 Kit `b6-64-l2`: additions 0ac73f200 + comment 66d42774e (46 entries); **held**
  13df8728f (the 5 changed tower entries: only at the MOONLIGHT turn). Game surface `b6-64-game0` d3ed292f1. L3 rooms
  `b6-64-l3` 4159f8f38 + 584718b36 (NEEDLE's sky-stop tier clear). L4 planting `b6-64-l4` 4e7e8819a + 5c1b71d36
  (cylinders as the Sky Garden; 1,104 / 384 / 2,732 parts). L6 seals `b6-64-l6` e1f7aee2c. L7 elements `b6-64-l7`
  e9aad2645. L8 show lines `b6-64-l8` 47f1c555c (runs eave/chamfer GUST 6/32, NEEDLE 7/160, SKY GATE 4/12).
- **Wave-2 stacking plan** (agent a9175b83459ad46a4, branch `b6-64-wave2` from `b6-64-wave1`, reports to b6): L1 (swap
  its mirrors for `study::prim` and `seoul_core::finishes`; `FacadeError::Lower`), game0, L3 (make `needle::sites`
  public), L6 (lowering marks the seal grid `Replaced(Seal)` via `seal::stands_in`), L2 additions only, errors to
  `crate::Result`, then L7 (ElementKind variants; the tower container id `towers.<Tower>` sorting first; measure
  `ElementMap::counts()`), L8 (run models as ShowRun elements; `Show.Runs.Model` resolved at page write), L4. Then L5
  and C1 when they report. Then rebase onto main once wave 1 lands, and one land.sh.

**Running helpers** (agent id, branch, task; all report to b6)
- a9175b83459ad46a4 `b6-64-wave2`: the wave-2 stack above.
- a7b30d45e6121c5b0 `b6-64-g3`: G3 ground level (lobby hall 0-88, entrance portals, colonnade on the plinth with
  stairs and guards, the drum-side passage, sky stops and leg-terrace LiftLobbies on plan-x walls, lift rows per G5's
  contract).
- ab9bc0481b9be5665 `b6-64-l5`: L5 park as a place (walks, Seats, guards, bollards and uplights, its lift lobby) and the
  ceiling painting as greedy rectangles.
- a53220a5b531ebf78 `b6-64-c1`: C1/G1 keep-outs from the peer pages and the towers.* checks (local mirrors of
  seoul-roof's peer reader and RigRing fields until b5's move; walks and guards from skygarden_plan.py's rules; its
  proposed tier rows go to b4).
- a1a36acf388d8ba88 `b6-64-g5` (Luau, `studio/lifts`, on main; first commit 7fce3aabe, suites 17/0): follow-up for
  LegPark1/2 stops, every plate listing all the tower's stops, liftfields split, README section 22. Lands on its own
  with land.sh (`Kit.Lifts.TowerFloors` additions: the director's merge-rule call; which_suites names 340 suites).

**b5's work for b6** (b5 sends shas): `b5r-62-models` (a `nonatomic` stream and an optional LevelOfDetail column in
seoul-core's Models rows); `b5r-62-peers2` (the peer-page reader into seoul-core, RigRing centre, z_min, segments,
RING_PHASE); P3 `stone_spec` 8e16328cd (lands after wave 1; G2 reads it). Landed: finishes 5613b881c, element move
693d16f0d.

**Decisions on record** (beyond the plan): collar glass, NEEDLE's fin glass and its first crown tier (the sky stop) get
no lit rooms; room tones `TowerRoom1-13` by the hex's first place among LIT's tones, stored x0.5 Neon; TowerWater its
own entry, Reflectance 0.3; TowerCeiling keys Rust-only (no Python emits them); everything under `DalbitSeoul` locked;
lift walls stay plan-x; SKY GATE's leg banks (wall LegA/LegB) stop at LegPark1/2 and LegTerrace1-6; L8's play rules
(band, collar and junction lips play; tier lines steady; SKY GATE leg ends play; 12 chamfer runs).

**The Play look's checklist** (before the turn, in the director's test place, against the study's same views): the
room tones at x0.5 Neon; TowerWater's Reflectance 0.3; SKY GATE's 44 seal with 1.33-stud strokes; TowerSealStroke at
255,244,224 as Neon (gaps must not fill); the eaves' face plates at close range.

**Next session's first item: the turn's one Play** (the user deferred it, 2026-11-12). A fresh `playtest` subagent
(Sonnet) in MOONLIGHT, main path only:
1. Walk each tower's ground hall from its street entrance (GUST, NEEDLE, SKY GATE): the portal is open and the hall floor at 0 is continuous.
2. Ride each tower's lift from the Lobby to its SkyFloor and back (GUST 2,000, NEEDLE 3,010, SKY GATE the park at 1,701).
3. On SKY GATE, ride a leg bank to LegPark1 and to one LegTerrace, and step out through the doorway onto the park and the terrace, with no glass across it.
4. F9 shows no script errors during the runs.

**Open items**
- G5 lifts (above), and the lifts' own suites at its landing.
- Deploy tooling (the spec copied above, "Moved from b5"): the Studio deploy driver and the generated expected diff.
- Next pass: the lobby halls' fit-out the study doesn't draw (reception, seating, sign, planters), built fresh (brief 64 item 27: today's lobby rows are not re-laid).
- Next pass: run towers.walks, towers.guards and towers.interface-parity in `towers --check` (not run at the turn; the turn's Play walks the halls and rides each tower's lifts).
- Next pass: Model.LevelOfDetail for detail elements (dropped from the turn: no Model.LevelOfDetail in the pinned definitions, so no cast; the nonatomic stream stays).
- Folders and Models (D1, Luau): `SeoulBuild` Folders, the audit's list (`docs/detail-notes/64/luau-folder-audit.md`),
  `SeoulRows` reading the new stream and LOD column.
- The test-place look (the director arranges the place).
- NEEDLE's spine z on the shaft face from b3 (post-trim build), for G2.
- L8's run inventory to b3 for the movement-data procedure, with the stack's sha.

**Next steps, in order:** land wave 1 (running) -> rebase `b6-64-wave2` onto main -> brief R1 (the run and pages:
`towers` binary, Towers section pages and `facts/towers.json`, --check cold and warm, --element, --diff) on the stack ->
G2 interface band (on P3) and G4 facts with b2's Python readers and `seoul_plan.py`'s Rust-section skip (b2's) -> D1
(Luau Folders, deploy driver, expected diff) -> land wave 2 with one land.sh -> the test-place look -> the expected diff,
the hold and the MOONLIGHT turn (with L2's held 13df8728f).

**g2's add-only change in studio/lifts (brief 61 item 174, branch `g2-liftshold`)**: `studio/lifts/Lifts.luau` gains
`carries(model)` and `forgetRider(model)` (lines 868-894, before `Lifts.start`) and one line in `Lifts.start` after
`LiftBodies.exclude` (line 970): `LiftBodies.holdBy(LiftBodies.Holder.Lift, { holds = carries, free = forgetRider })`.
It is the Lift hold of the shared place step (`LiftBodies.place(who, cf, keep?)`, `LiftBodies.holdBy(holder, hold)`,
`LiftHolds.holderOf`): a player in `carried` or a car's `boarded` is held, and freeing forgets them in both, so a ride's
end or the void net no longer sets a placed rider back in a cab. `LiftBodies.luau` drops its stand-in Lift hold. No
other line in studio/lifts changes; b6 rebases its lifts work over it.
