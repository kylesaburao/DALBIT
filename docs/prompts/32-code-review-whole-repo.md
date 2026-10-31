# 32: whole-codebase review, read-only, in parallel slices

A task definition to run **only when the user asks for it** ("run brief 32", "run the code review"). It
isn't part of any phase, and nobody starts it on their own. Written by the director `k-bbq-roblox-93` on
2026-10-31, with main at 9cc66dee. The slice sizes below were measured then; re-measure at run time.

## Goal

A read-only review of the whole repository that reports problems; nothing gets fixed during the review.
It covers:
1. **Module separation:** each module has one job. No module reaches into another's internals. No circular
   requires. Pure logic (no Roblox API) is kept apart from runtime glue where the codebase already follows
   that pattern (for example Grill, Interact, MenuLayout, Seating). Server and client code is split
   correctly.
2. **No global state:** no `_G` or `shared`. No module-level mutable state that leaks across callers, unless
   it's a documented single owner (like npc/Claims.luau's one table per server). No hidden singletons. No
   state carried in Workspace attributes without a named owner.
3. **Clear ownership:** every Instance tree, attribute, remote and Kit value has one writer. Two scripts
   writing the same attribute or folder is a finding. A module's header comment names what it owns. The
   header matches the code.
4. **Good code practices:**
   - no magic values (numbers and strings come from Kit by name; see `~/.llm/AGENTS.md` "Values in code
     and docs" and `docs/ops/rules.md`);
   - comments describe the current state, not history;
   - no dead code, unused requires or duplicated helpers that a shared module already provides;
   - pcall around a yield or network call where a failure is possible;
   - connections disconnected or tied to an owner's lifetime;
   - no busy-waits (`while true do wait() end` without a reason);
   - consistent naming;
   - upper-case screen text through Kit.Display.
5. **Bugs:** logic errors, nil paths, race conditions (yields between a check and an act), leaks
   (connections, instances, table entries never removed), remote handlers that trust the client
   (missing server checks, rate limits or type checks), off-by-one errors, wrong units (studs and pixels,
   seconds and ticks), and a stale truthiness test (the class of builder4's `a.lobby` bug).

Out of scope: performance and frame-time measurement (the user: no performance checks), visual and design
taste, palette and Lighting, and Studio runs. It reads the source only, never the live place.

## Rules for every reviewer

- **Read-only.** No edits, commits, branches, pushes, Studio calls, Rojo actions or test runs that write
  files. Reading files and running read-only commands (`grep`, `git log`, `git blame`, `luau-analyze`
  on a file) is fine.
- Read `CLAUDE.md`, `docs/HANDOFF.md`, `docs/ops/rules.md` and `studio/Workspace.README.lua` (the sections
  for your slice) first. A module's header comment is its contract; review the code against it.
- **Every finding is verified before it's reported.** Quote the lines, give `path:line`, and state a
  concrete failure scenario (input or state, then the wrong result). If you can't construct one, it's
  not a bug; report it as a practice note, or drop it.
- Rank severity: **High** (a bug players can hit, or a security hole in a remote), **Medium** (a bug in an
  edge case, an ownership conflict, global state that will bite), **Low** (practice, naming, a magic
  value, a stale comment).
- No fixes in the report beyond one line naming the direction.
- Cross-slice issues (a remote defined in one slice and handled in another; two slices writing the same
  attribute) go in a "Cross-slice" list. Name the other slice; don't review it.

## Slices (run in parallel, one reviewer each)

| Slice | Paths | Size at writing |
|---|---|---|
| R1 Build core | `studio/build/` (Kit.luau, Plan.luau, Build/*.luau) | 29 files, ~33k lines |
| R2 District and context | `studio/context/`, `studio/streets/`, `studio/sky/` | 55 files, ~34k lines |
| R3 NPCs | `studio/npc/` | 47 files, ~30k lines |
| R4 Food and services | `studio/services/` (DalbitFood and the rest of the service folders) | 47 files, ~29k lines |
| R5 Lifts | `studio/lifts/` | 17 files, ~10k lines |
| R6 Club | `studio/club/` | 33 files, ~16k lines |
| R7 Player, display, sound, first | `studio/player/`, `studio/display/`, `studio/sound/`, `studio/first/` | 43 files, ~9k lines |
| R8 Tooling and gates | `plans/`, `studio/gates/`, `studio/anim/` (Python and Luau tools, not the game) | 29 files, ~16k lines |

Skip `studio/readme/` and `studio/snapshots/` (generated and data), and the tests/ folders as subjects.
Read tests only to learn intended behaviour.

R1, R2, R3 and R4 are large. Their reviewer may split them further with its own sub-reviewers by
subfolder, provided each sub-review follows these rules and the slice merges the results.

## Report format (each slice)

Save to `docs/reviews/32-<slice>.md` (for example `docs/reviews/32-R3-npc.md`). This is the one write
permitted, and it goes to that new file only. The orchestrator commits the reports. The format:

```text
# 32 <slice>: <paths>  (main at <sha>)
## Findings
| # | Sev | Area | path:line | Finding | Failure scenario | Direction |
## Cross-slice
- <other slice>: <what and where>
## Ownership map
- <Instance tree / attribute / remote / Kit table>: owner <module>; also written by <module> (if any)
## Global state found
- <path:line>: <what>, documented owner? yes/no
```

## Merge (the orchestrator)

When every slice is in:
1. Merge the reports into `docs/reviews/32-summary.md`.
2. Dedupe cross-slice items into single findings.
3. Build one combined ownership map, flagging every resource with two writers.
4. Rank everything High, then Medium, then Low.
5. Bring the user the High list in plain words, the counts per severity and slice, and the paths to the
   reports.

Fixes are a separate decision for the user. Nothing gets dispatched from the review without being asked.

## How to run it (when asked)

- **As builders:** the director gives each idle builder one or two slices, with this brief as the whole
  prompt. Reviews are read-only, so they never take a MOONLIGHT turn or a test place.
- **As one orchestrated run:** the director (or a session the user names) runs the eight slices as
  parallel read-only subagents. Each gets this brief, its slice row and the report path. It then does the
  merge itself.
- Either way, record the main sha at the start; a long review reads one consistent tree.
