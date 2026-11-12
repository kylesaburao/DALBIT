# Brief: the Production and Stadium skeleton (wave 0)

Worktree `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-b5r-psskel`, branch `b5r-62-psskel` (on the Roof train plus the
design doc). Common rules: `docs/detail-notes/62/b5-paused/pkg-common.md`. Spec: `docs/detail-notes/62/rust-production-stadium.md` in your
worktree, sections 3 (crates, 3.1 facts, 3.2 constants), 4 (keep-out classes), 5 (node ids per layer), 7 (tier rows)
and 9 "Wave 0". Model: how the Roof's wave 0 was done in `seoul-roof` (names, skeleton.rs, register.rs, node
constructors returning `Unported`).

Build exactly wave 0:
1. `seoul-production` and `seoul-stadium`: module stubs for every package file of section 9's table (empty modules
   with a header doc naming the package), each crate's `names` (node kinds, id patterns, keep-out class names, row
   component and sourceId patterns, model names from section 5), every node kind's constructor and signature returning
   the crate's `Unported` error, and one `register_*` per layer. The existing nodes (rig envelopes, joints.all) stay as
   they are.
2. `seoul-core::facts`: every new fact type of 3.1 with serde, including the Roof facts the forks need (the MouthPlan
   extension, MouthTrim). Producers fill them later (RF fills the Roof's); here, the types and their round-trip test.
3. `seoul-core::consts`: the constants and functions 3.2 moves, with `pub use` re-exports at the old paths, behaviour
   unchanged (existing tests stay green).
4. The cross-section keep-out class table (section 4) in `seoul-core`, with seoul-roof's existing classes re-exported
   where the doc moves them.
5. The Models-row schema change (section 9 wave 0): a CFrame attribute value type and a `pivot` field in
   `seoul-core::rows`, the page writer and decoder, a round-trip test, and `docs/detail-notes/seoul/rows.md` (create the
   section if the file lacks it). Existing pages must decode and re-assemble unchanged (the existing round-trip test).
6. `tools/rs/checks/tables/seoul.tiers`: section 7's new rows; move `production.spines-outside-towers` out as the doc
   says (keep its row if b6's list isn't in the table yet, with a comment naming b6 as owner).
7. `tools/rs/README.md`: one sentence each for the changed crate rows.

Section 10's questions are answered (its "Answered" paragraph): each recommendation stands, so the keep-out table holds
Q1 A's two rig classes, Q2 C (ii)'s drum-wall facet prisms with the joint wedges left out, Q9 (a)'s joint-line
60-gon, Q11's `ring-band`, and a new class for Q4's addition: the tie plates' band at NEEDLE (`tie-plate-band`,
reserved by the forks' tie landing, read by b6's Towers fin stub; clearance COPLANAR_SET). Q12's tier rows go in.

This surface is frozen once it lands: get the names and signatures right against section 9's interfaces column, since
up to 25 packages will build against it. Where section 9's interface and section 5 disagree, follow section 9 and list
the difference in your report. Crates you touch: seoul-core, seoul-production, seoul-stadium, seoul-roof (re-exports),
checks. Test those plus their reverse dependents seoul and seoul-facades.
