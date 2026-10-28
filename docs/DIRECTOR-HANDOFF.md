# Director handoff

The director's live state, so a new or compacted director session can carry
on. The role is described in `docs/DIRECTOR.md`. Update this file when the
user asks the director to stop, or before the session ends or compacts.

**Last updated:** 2026-10-27, by the first director session, before compaction.

## Phase status

| Phase | Builder | State |
|---|---|---|
| 0 Vertical slice | building-builder (now named b1) | Done, reviewed: pass. Commit 7c3eea3. |
| 1 Kit lock | builder-builder-2 (now named b3, closed) | Done, reviewed: pass. Commit 5ae63cc. |
| 2 Full shell | **b1** | **In progress.** Brief: `docs/prompts/03-full-shell.md`. All 12 proposal answers and the Fable fixes have been sent (below). b1 is editing `plans/render_plan.py`, so leave it to b1. |
| 3 Main floor fit-out | the user names a builder | Design done: DECISIONS F1–F12. Brief not written yet. |
| 4 Lower floor fit-out | the user names a builder | Design done: DECISIONS F13–F21. Brief not written yet. |
| 5 Context, lighting, sound | — | Not designed. |
| 6a/6b Gameplay | — | Deferred until after phase 5, at the user's direction. |
| 7 Performance, playtest, publish | — | — |

## Phase 2: what b1 has been told

- **The user's answers to b1's 12 questions:**
  - mixed tiles, shell ≤ 2,800 parts;
  - b1's missing values accepted;
  - door leaves parked open, UMBRA panels without collision;
  - new palette entries **Charcoal** (Concrete 86,82,78) and **Black** (SmoothPlastic 18,18,18);
  - **lower lift lobby** with a 12-wide door south to the stair foot (against the recommendation);
  - kitchen east wall only;
  - VIP edges closed;
  - **full soffit light lines now** (against the recommendation);
  - one `Building` folder, VerticalSlice deleted once the user approves;
  - board-formed core;
  - b1's build order;
  - one continuous façade.
- **S1:** the landing is extended between the flights to the shaft (y 64).
- **Fable re-review fixes** (`docs/reviews/2026-10-27-fable-plan-rereview.md`):
  - exact-distance walkability check;
  - north private rooms 2 and 3 widened to 22;
  - `BAR_DOOR` moved to x 48–60;
  - garden benches x 156–184;
  - stair guards on every edge and shaft gap;
  - section drawing uses `LANDING_SLAB`;
  - UMBRA door targets at primary width;
  - bar-lounge group at ty 156;
  - rails at `BALUSTRADE_H`;
  - no invisible wall above the void;
  - label fix.
- b1 commits the review file with its resolution table filled in.
- **Waiting for:** b1's phase 2 report. Then review as `docs/DIRECTOR.md` describes, including the Play-mode pathfinding table, the avatar walk test and the measured clearances.

## Open items

- **Phase 3 brief** (`docs/prompts/04-main-fit-out.md`). Inputs:
  - DECISIONS F1–F12, including F11 "rich props", which needs a part budget;
  - F12 hall standing tables and F9 the east-wing raft wrapping C1–C3, both plan changes;
  - kit-lock note: terrace vent (F1);
  - phase 4 note: VIP booth overhang (m4);
  - fit-out leftovers from the review: m9, m10, m11.
- **Phase 4 brief** (`05-lower-fit-out.md`). Inputs:
  - DECISIONS F13–F21;
  - ECLIPSE white-only rave strips running N–S;
  - UMBRA bookcase doors;
  - the trench grill with downdraft extraction.
- **Phase 5:** an interview on the skyline, neighbours, air taxis and zone lighting is needed. The user hasn't started it.
- **Earlier offers the user didn't take up:** wordmark geometry and performance research.
- The user's own Studio actions are done: the place was renamed DALBIT and saved after kit lock.

## Last verified (by the director)

- HEAD `b75c735`. The working tree has b1's uncommitted phase 2 work in progress: `plans/render_plan.py`, `export_luau.py`, the sheet, `Kit.luau`, `Plan.luau`, and Build `Facade`/`Structure`/`Surfaces` plus a new `Walls.luau`. There is also the untracked review file `docs/reviews/2026-10-27-fable-plan-rereview.md`, which b1 commits. Don't commit or edit any of these.
- After kit lock: the place equals the repo for the README (24509 / 542071185) and all 10 DalbitBuild modules. `Snapshot.take(Workspace.Dalbit.VerticalSlice)` gave count 489, checksum 661747837 (file 88597 / 411025610).
- Studio instance id on 2026-10-27: `e4651b8d-da55-4e1e-96b4-d1bc8576149a`. It changes per session.

## Session notes

- Peer sessions on this machine: **b1** (ref 9bb334, phase 2, active), **b3** (formerly builder-builder-2, idle; kit lock is done), and an unrelated cloud session "PR orchestration duties". Reply to a builder by its name.
- Builders report as cross-session messages. Their reports are claims; verify before giving a verdict.
- Prompts saved so far: `docs/prompts/01-vertical-slice.md`, `02-kit-lock.md`, `03-full-shell.md`.

## Next actions

1. When b1 reports phase 2, review it and give the user a verdict.
2. Ask the user which builder takes phase 3. Write and commit `docs/prompts/04-main-fit-out.md`.
3. Offer the phase 5 context interview.
