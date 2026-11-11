# b5: the Rust seoul rewrite and the other building generators

b5's durable state (docs/builders/README.md). Created 2026-11-11 by the director for brief 62 order items 3 and 5 (the
user: "Expedite on b4 rust tooling work. I want ALL future work to be based on the rust tooling"; "Start it now" for the
Rust seoul rewrite; "expedite and parallelize for thoroughness and clear improvements"). No test place. b5 updates this
file at each step end and before the director stops or compacts. The earlier b5's lifts, sky and streets record is
`b5.md`; the brief 46 lasers record is `b5-lasers.md`.

## The area

- **The `seoul` crates** (`tools/rs/seoul-*` and the `seoul` binary): the plan, its six sections (Roof, Towers,
  Production, Stadium, Below, Site), the checks and the page writer, rewritten whole and re-architected per brief 62
  order item 3 and `docs/ops/rules.md` "Construction architecture": keep-outs first, fingerprinted elements on the
  `graph` crate with the cache, local checks through `spatial`, the two tiers, the expected diff from the graph, no
  fix-up loops. Better algorithms are expected, not a port ("Tooling is Rust": parity is on outputs, and seoul has its
  own acceptance).
- **After seoul, order item 5:** district_plan, skygarden_plan, skyceiling_plan, render_plan and the remaining
  `*_plan.py`, one at a time, each a Rust crate on the shared kernel and graph with item 3's acceptance.
- **Shared with b4:** the workspace `tools/rs/` and its shared crates (`geom`, `poly`, `planar`, `spatial`, `graph`,
  `cache`, `checks`, `kit`, `luaupage`, `pyrandom`, `common`). b4 keeps the tools (the fast gate, Rust which_suites,
  the hold file, mjob and mstatus). An interface change in a shared crate goes to b4 first (SendMessage "b4").
- **Not mine:** the Python seoul generators keep their owners until the switch (b2: towers, site, roof by area; b3:
  the roof's brief 60 second pass). Their fixes land in Python and b5 carries each one's intent into the Rust design
  (the list below).

## Start point

- The approved plan: `docs/builders/b4-rust.md`, "Plan: the construction crates and seoul" (with the director's answers
  and arch-fable's adopted proposals) and "Rust seoul hand-over".
- The tier source: `docs/detail-notes/62/check-review.md` and `check-review-corrections.md`, plus a whole-place part-cap
  check, blocking.
- Helper conventions for every crate brief: `scratchpad/crate-conventions.md` (b4's; the quality bar, the machine, git).

## Branches taken over from b4 (each one commit from main 1f942d9d6; b4 sends the shas)

| Branch | Worktree | What |
|---|---|---|
| `b4-62-score` | `../k-bbq-roblox-b4-score` | `seoul-core`: archive load and frames, the row model, `ElementId` and `ElementRows`, page assembly at element boundaries with an Elements table, per-element compaction, the tolerance table, a decode and re-assemble round trip of the committed pages |
| `b4-62-tiers` | `../k-bbq-roblox-b4-tiers` | the Seoul tier table (CheckId allows `-`; a `retired` tier refused at report time; the whole-place part-cap check, blocking) |
| `b4-62-diff` | `../k-bbq-roblox-b4-diff` | `plandiff`: per element, parts added, removed and moved over 0.1 stud, joined counts, regions ("former ACCEPT regions"), named cases (SKY GATE's seat-line corner), text and CSV |
| (spec) | `scratchpad/roof-interfaces-spec.md` | a read-only port spec for Roof's interface nodes: the tower face query over the roof band, `joints_at`, `rig_envelopes`, the seat constants, roof `inputs` |

## Acceptance (brief 62 order item 3; no byte parity)

At one main sha, for every section: zero blocking FAILs; a per-element diff report against the Python output (added,
removed, moved over 0.1 stud), with "former ACCEPT regions" as one block, reviewed by the director; a Play look in a
test place built from the Rust pages (the director arranges it). The named Roof case: SKY GATE's skin hole and 0.608
joint at its 10-stud kit-outline step at the seat-line corner (plan (1530.8, -410); the joint at (1528.05, -418.09),
course 85), closed by construction and shown as its own case. The tool switches whole, in one commit, once all six
sections are done.

## Python Seoul intents to carry over

Kept from b4's list (none with design intent since e25a6f24c) and added to as fixes land.
1. **towerfix2** (b2, branch `b2-sp-towerfix2` 49224d1ec; `seoul_towerkit_{values,sink,band,collar,bracket,cap,skin,
   prism,show}.py`):
   - lock flags: band, collar, bracket and cap parts carry FLAG_STRUCTURAL `s` (as fin, crown and roofstone); the
     skin's TRIM (lattice, slot screen frames, dark backs) is `ds`; lights (band warm line, glow panels) and planting
     stay editable;
   - `PIECE_FLAGS` lists every kit piece with the flags its kind requires (`EDITABLE_FINISHES` light and planting need
     none; `required_flags(piece, finish)`), and the sink refuses any part missing them: in Rust a per-element
     assertion at row emission, blocking;
   - chamfer lines sampled by length: each `chamfer_line` span through `chamfer_nodes` cut into
     ceil(length / CHAMFER_SAMPLE) equal strips, CHAMFER_SAMPLE = BAND_LIFT_RUN / EAVE_SEGS (24 studs); runs, ids,
     order and topology unchanged (127 runs); eave lines unchanged; about +1,272 strip parts (NEEDLE 492, GUST 476,
     SKY GATE 416); b2 sends the regeneration's exact counts.
2. **Roof ribfill** (b3, `b3-60-ribfill`): a deck board's lift is the met part's exact highest point inside the board's
   plumb footprint, over the board's underside along its normal (`seoul_roof_deck_lay.rise`), in one placement (no
   CLEAR_ROUNDS). The skin's inner face is a keep-out the deck rows stop at (the director's call). Corners and
   crossings on lines of constant s or w take the line's exact value (`_clip_sw`, `_at_s`) with no tolerance (a
   one-ulp mismatch had split a board into a 0.03-wide staircase).
3. **Roof accepted list** (b3, main 4e6daaddb, `studio/context/tests/roof_accepted.py`): the Roof FAILs the user
   accepted until the Rust roof ("Ship now, all warn", "Wait for Rust roof"), which the Rust roof closes by
   construction: SKY GATE's 4-sample skin hole and 0.608 head joint at the 10-stud kit-outline step (1530.8, -410);
   lattice 0.123 inside a spine; skin-in-skin 67/65; edges into plate 0.200; interpenetration 74 past brief 46; E 1.957
   against 2.0 by GUST and SKY GATE; landing seats 0.0738.
4. **Roof module split** (b3): `seoul_roof_deck` into base/cover/board/run/lay/write/checks and `seoul_roof_checks`
   into names/solids/clearance/outlines/lines/peers; pure moves, identical output (a module map for the port).
5. **Pending:** b3's second-pass notes for E, the near-foot slot at GUST and SKY GATE (`scratchpad/b3/impl-E.md`).

## Live state

- **Landed:** this file and the README row (docs only).
- **In flight:** the Roof survey and its element design; the four b4 branches above (b4's helpers).
- **Next:** Roof's module map and interfaces, then parallel implementers per element family against seoul-core and the
  interface spec; then Towers, Production, Stadium, Below, Site.
