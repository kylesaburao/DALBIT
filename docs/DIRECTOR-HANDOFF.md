# Director handoff

The director's live state, so a new or compacted director session can carry
on. The role is described in `docs/DIRECTOR.md`. Update this file when the
user asks the director to stop, or before the session ends or compacts.

**Last updated:** 2026-10-28, by the second director session (address
`k-bbq-roblox-b3`), after phase 3 passed (bfb0d2e) and the phase 4 brief went to BA2.

## Phase status

| Phase | Builder | State |
|---|---|---|
| 0 Vertical slice | building-builder (now named b1) | Done, reviewed: pass. Commit 7c3eea3. |
| 1 Kit lock | builder-builder-2 (now named b3) | Done, reviewed: pass. Commit 5ae63cc. |
| 2 Full shell | b1 | Done, reviewed: final pass (below). Commit 748b9c7. |
| 3 Main floor fit-out | BA1 | Done. Director review: **pass** (2026-10-28), reproduced independently: plan 873/0, main 102/102, lower 42/42; Building 5552 / 164796100, all 15 modules equal to their mirrors. The user approved the commit and the deletion of Building_PreFitout after it. |
| 4 Lower floor fit-out | BA2 | Brief `docs/prompts/05-lower-fit-out.md` committed and sent. Waiting for BA2's §4 proposals. |
| 5a Context | BA1 | Brief `docs/prompts/06-context.md`, from the user's 4 answers (2026-10-28, all as recommended): skyline ring of ~10 massings, own tower visible from the portal, 6–8 air taxis on 3 routes. Runs alongside phase 4 in its own lane (ServerStorage/Workspace.DalbitContext, studio/context/, docs/context-notes.md). Coordinates every write to the place with BA2. |
| 5b Lighting, sound | BA1 | After phase 4. Interview not held: the user said "No interview right now". |
| 6a/6b Gameplay | — | Deferred until after phase 5, at the user's direction. |
| 7 Performance, playtest, publish | — | — |

## Phase 2 review (director, independently reproduced)

- `render_plan.py`: 0 of 774 column pairs below 6; walkability is exact (Euclidean on a 0.5 grid, every seated side) with main 90/90 and lower 42/42. The SVG and `export_luau` output are byte-identical to the repo.
- Every place script equals its repo mirror. After the fixes: README 30,130 / 835541993, Walls 5,443 / 958461860. The other modules are as in b1's report.
- `Workspace.Dalbit.Building` has 2,705 parts, all anchored, and 10 lights; nothing is outside Dalbit. VerticalSlice was deleted with the user's approval. Spawn: LobbySpawn at plan (68, 138).
- Snapshot: live, and an unparented `Build.building` from a fresh clone, both give 2715 / 770339054 (`studio/snapshots/building.txt`). An unparented `Build.slice` gives 489 / 661747837.
- Captures in `docs/shell-captures/01–10`. The main floor reads right. The lobby and the whole lower floor are nearly black until phase 5 adds lights.
- The user's answers during the review:
  - light shaft = frosted lantern (L1; built opaque cream, because Roblox doesn't draw a transparent part behind Glass);
  - the stair-turn pathfinding failure at radius 6 accepted (DECISIONS G1: NPCs crossing floors use radius ≤ 5);
  - README §9's ECLIPSE line updated to F14 (DECISIONS R9).
- Accepted deviations: swing leaves parked at 180°; the UMBRA inside target at 6 (the door is 6 wide); north room 4's table 3.2 from its west wall, reached from the east end at 6.0.

## Open items

- **Builder rule D1:** builders use subagents wherever possible (user,
  2026-10-28); every brief repeats it (DIRECTOR.md binding rules).
- **Rule D3:** trivial mechanical tasks go to Sonnet subagents (user,
  2026-10-28), for builders and the director alike. Sent to BA1 as a
  correction after its brief.
- **Phase 3 brief** (`docs/prompts/04-main-fit-out.md`, sent to BA1). It covers:
  - DECISIONS F1–F12, including F11 "rich props", which needs a part budget per zone (the shell is already 2,705 parts);
  - F12 hall standing tables and F9 the east-wing raft wrapping C1–C3, both plan changes; F1 vent height;
  - fit-out leftovers from the review: m9, m10, m11;
  - fixtures only: light fixtures are built as parts, and phase 5 places and tunes the lights (told to the user; write it into the brief);
  - the snapshot gate now includes `building.txt`.
- **Phase 4 brief** (`05-lower-fit-out.md`). Inputs:
  - DECISIONS F13–F21;
  - ECLIPSE white-only rave strips running N–S (decide whether phase 4 builds the strip motion or only the strips);
  - UMBRA bookcase doors;
  - the trench grill with downdraft extraction;
  - m4 (the VIP booth overhang).
  It can run alongside phase 3 only if a single session owns `render_plan.py`.
- **Phase 5:** an interview on the skyline, neighbours, air taxis, lighting per zone and sound. The user wants it later. Lighting stays one phase over the whole building (told to the user).
- **Earlier offers the user didn't take up:** wordmark geometry and performance research.

## Last verified (by the director)

- HEAD `748b9c7` (phase 2, committed by b1 with the user's approval after the user saved the place). The tree was clean apart from this file.
- Studio instance id on 2026-10-27: `e4651b8d-da55-4e1e-96b4-d1bc8576149a`. It changes per session.

## Session notes

- Peer sessions on this machine: **BA1** (ref 086639, phase 3) and **BA2** (ref c3f52b, on deck for phase 4). They alternate by phase (D2). b1 and b3 are gone. This director session lists as `k-bbq-roblox-b3`; builders reply to the `from` address on its messages.
- The phase 3 brief re-baselines `vertical-slice.txt` because F1 lowers `VENT_Z` (4.3 → underside +3.0); review that diff before the builder re-baselines. Reply to a builder by its name, or by the `from` address on its message.
- Builders report as cross-session messages. Their reports are claims; verify before giving a verdict.
- Prompts saved so far: `docs/prompts/01-vertical-slice.md`, `02-kit-lock.md`, `03-full-shell.md`.

## Next actions

1. Relay BA2's phase 4 §4 proposals to the user (rounds of up to four), verifying any plan change (checks + crops) first; forward every capture to the user (SendUserFile) as it arrives.
2. Review phase 4 when BA2 reports (DIRECTOR.md list; read-only Studio checks go to a Sonnet subagent).
3. Phase 5a: hold BA1's §5 questions until the user wants them (the user asked for no interview right now), then relay them. Phase 5b's interview (lighting per zone, sound) waits for the user too. Phase 5 inputs are in README §19.
