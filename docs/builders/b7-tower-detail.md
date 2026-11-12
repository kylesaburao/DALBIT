# b7: the towers' detail pass (brief 64 item 31.2)

Started 2026-11-12 by the director (session k-bbq-roblox). The user: "detail improvement pass of the 3 new towers
{facade window detail improvement, skygarden detail improvement, physical detail resolution improvement}".

## The area

- **Owns:** the detail pass on GUST, NEEDLE and SKY GATE: window detail, the gardens (SKY GATE's park and six
  terraces, GUST's and NEEDLE's planted steps), and physical resolution (trims, joints, copings, rafter ends).
- **Does not own:** `tools/rs/seoul-facades` (b6's; every file is agreed with b6 before an implementer starts), b5's
  geometry crates, brief 64 item 30 (the stadium joint, the ground gaps, the Sky Garden lift's rotation: b6's), floor
  181's garden and its runtime, the Hanmadang show fixtures (band, collar and junction lip rings, chamfer lines).
- **The spec:** `docs/detail-notes/64/facade-3d.html` is the floor (brief 64 items 18, 20, 23). Every study piece keeps
  its place and size; the pass adds game detail beside it, each addition listed in `docs/detail-notes/64/rust-facades.md`
  section 6. Reshaping a study piece needs the user's word.
- **Worktree and branch:** `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-b7-64-detail`, `b7-64-detail`.

## Live state (2026-11-12, handover: the first b7, on Fable, hands orchestration to a new b7 on Opus)

**Model rule** (`.claude/agents/builder.md`, 589bc9cab): Opus orchestrates and builds; Fable design subagents handle
fine physical detail on the builder's call. Every implementer, checks helper and the MOONLIGHT writer run on Opus.

**Live in MOONLIGHT:** nothing of b7's. MOONLIGHT 397,491 parts; Towers 73,214; cap 750,000.

**The plan:** `docs/detail-notes/64/b7-detail-plan.md`, bound by the user's answers in brief 64 items 31.3.1 to
31.3.6, judged five rounds (item 33; no blocker; round 5's fixes not judged again). Its G1 row still describes
coursing on the 48 bodies: the user's "Face them in stone" (31.3.6) replaced it with a thin coursed-stone facing on
each lawn terrace's exposed side (built: 64 facings 0.3 thick, 90 course joints). Its estimate (about 18,150 parts)
is superseded by the measured counts below.

**On main:** the skeleton, 5f5a8de6a (kinds Glazing, GardenFit, Trim; empty packages; `DetailInputs`, `DetailPart`,
`detail_rows` in `tools/rs/seoul-facades/src/game/mod.rs`; `src/game/strips.rs`). `towers --check` at that commit:
exit 0, 2,086 passed (log `scratchpad/b7-maincheck/run.log`).

**Branches and worktrees** (siblings of the main checkout, `k-bbq-roblox-<name>`):

| Branch | Worktree | Head | State |
|---|---|---|---|
| `b7-64-detail` | `k-bbq-roblox-b7-64-detail` | 5f5a8de6a when the merge started | the merge target; the Opus implementer below is working in it |
| `b7-64-glazing` | `k-bbq-roblox-b7-64-glazing` | 3ea105672 | W1 to W8, the layer rule, the show guard. check.sh PASS, gate ALL PASS, towers --check 0 blocking (2,604 passed). **Not pushed**: the implementer's push was denied by the permission system; the user allows or does it |
| `b7-64-garden` | `k-bbq-roblox-b7-64-garden` | 115f7a252 (pushed) | substitutions 9ca2abe6c, G9/G2 7658033ea, G4 bcbeff5b3, garden_fit ca9daf4ac and 115f7a252, FacadeError::Strip aae460be0. check.sh PASS; towers --check, the element diff and the gate not run on the head |
| `b7-64-trim` | `k-bbq-roblox-b7-64-trim` | 7993163b5 (pushed) | T6 to T10, FacadeError::Strip 9f395e7dd. check.sh PASS; towers --check 0 blocking, 39 trim elements added; gate not run |
| `b7-64-docs` | `k-bbq-roblox-b7-docs` | follows main | docs-only pushes (this file, the plan) |

**Running:** one Opus implementer, agent id `a5936568a4c5f3231`, in `k-bbq-roblox-b7-64-detail` on `b7-64-detail`,
logs in `scratchpad/b7-merge/`. Task: rebase onto main; bring in glazing, garden, trim; give every garden_fit and
trim part its `DetailLayer`; apply the trim rulings; the garden leftovers; then check.sh, `code_quality --check-new`
and `towers --check --diff <main>` on the merged tree. It reports to whoever resumes it; message it by id. The
finished Fable implementers (glazing `abf1e070487365913`, trim `aa5c48a1eac356602`, garden `a83bc3fe5132de116`,
skeleton `a849215a9e178219c`) have nothing running.

**The merge implementer's interim note** (its message, not yet a hand-back; nothing new committed at that point):
the three branches are cherry-picked onto `b7-64-detail` with no conflicts (one `FacadeError::Strip`); a diagnostic
`towers --check` with all three packages gave 0 blocking failures. Its changes to judge when it reports:
- `towers.coplanar` reads a Cylinder as its box and a Ball as its cube, so `layers::place` now steps round parts as
  boxes; packages are placed one after another, each against the earlier packages' rows as fixed rows
  (`game::detail_pass`).
- Joint strips (G1, G3, terrace decks, T8) are cut round the fixed rows in their way (`strips::cut`); T8 is 192
  parts, the nearest 0.519 from the chamfer line.
- Two look changes it made: the telescope yoke stands on the post top (0.36 higher); moss pads are let 0.1 into
  their lawn, tops unchanged.
- T10 is 4 parts, two courses about 0.5 wide on each of the front and back edges.
- T6's 22 bare stations are blocked by the box bounds of the turned glass panes and a tilted steel brace; it
  switched rafter ends to an exact separation test, result not yet measured.

**Measured counts so far** (each on its own branch, before the merge):
- Glazing: GUST 2,793, NEEDLE 3,248, SKY GATE 2,361. Expected diff: 539 `rooms` elements changed, 515 `glazing`
  added, 0 removed. plandiff shows 276 panels as removed plus added (189 backings and 87 rooms 0.02 to 0.06
  different in height at the new depth; its size tolerance is 0.01); no room or backing is gone.
- Gardens: SKY GATE 2,621 parts, 200 Seats, 10 Lights (4 `GardenLantern`, 6 `GardenStep`); GUST 1,104; NEEDLE 240.
- Trim: 831 (GUST 439, SKY GATE 392, NEEDLE 0) before the rulings below.

**The layer rule** (the director, on the user's "no fix-up loops"): no repeat of the set-back anywhere. Each detail
part carries a `DetailLayer` (`src/game/layers.rs`); `detail_rows` calls `layers::place` once; a face steps past the
stack of stepped fixed faces in its plane plus its layer's number of sets; a clash is an assertion (`LAYER_CLASH`).
No bound on a fixed row's step is provable from b6's `src/lower/set_back.rs` (largest measured 3 sets), so the stack
is read, not assumed. Known limits: boxes only; two different-finish detail parts in one layer sharing a plane are
not separated; the assertion reuses `LowerError::Unmapped`. b6 keeps `set_back.rs` as it is for item 30 and has the
layer rule for its fixed rows, rooms and planting on its next-pass list: send b6 the table's sha when it lands.
The show guard is one owner, `src/game/played.rs` (`SHOW_CLEAR` 0.5): `detail_rows` drops any part that meets a
played row.

**Design calls made by b7** (the merge implementer has them):
- T9: one rib through the four study brackets, as built (30 parts).
- T10: only the glass-free strips on the lintel underside's front and back edges; nothing through or below the
  under-lintel glass, which carries the ceiling painting.
- T8: each band split either side of the played chamfer line, every part `SHOW_CLEAR` from it (about 192 parts).
- T6: 10 of 60 eave segments carry no rafter end (suspected: turned chamfer rows' box bounds; use an exact
  separation test).
- Rolls and rafter ends run through the lifted eave sweeps, one per segment facet.
- The director's calls on glazing: W7 keeps its rule (432 closers); the shortfalls stay as built.

**Open, to report or decide:**
- The six tower plates carry no text (the game layer has no route for a row's text): a placeholder to report.
- Maple twigs are not rerouted through fork limbs (optional in the plan).
- Terrace and park Seats: a reach check is in the merge implementer's task.
- `fitout-brief.md` and skygate-sky: table-top objects, terrace lighting and the two forecourt slabs' joints are
  skygate-sky's; needle-lobby has T1's seam (within 1 of the portal cut, outside the glass); needle-sky fits out
  NEEDLE's first crown tier, where b7 adds nothing.

**Next:**
1. Read the merge implementer's report; judge the result against the plan; send the director measured counts and
   the layer table's sha (also to b6); correct the plan's G1 row and estimate.
2. T1 to T5 (street portal, pier courses, plinth joints, collar rafter ends, pier and plinth chamfers) after b6
   sends its item 30 file list. The plinth is built by b6's `src/game/ground/band.rs`: agree who changes its rows.
3. A look in a test place when the director has one free, then one MOONLIGHT turn by a moonlight-writer (Opus) after
   b6's item 30 turn: the pages regenerate there, `docs/detail-notes/64/rust-facades.md` section 6 lists every
   addition, and README sections 33 and 33.4 are rewritten to the towers as built.

**Rules learned here:** every run logs to a folder only its task writes (a shared `towers.log` made b6 read b7's
output as its own); `towers --check` never reads the cache; `land.sh` runs check.sh, not the generator, so run
`towers --check` once after a landing that rebases over other crates.

## Open items

- README section 33.4 still describes the towers before brief 64; it is rewritten at this pass's turn (or b6's).
