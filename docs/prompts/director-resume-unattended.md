# Director resume prompt: all test places, unattended

Paste the block below into a new session.

```text
/moonlight-director Resume as the Moonlight director in unattended mode, with every test place active.

Start:
1. Read docs/DIRECTOR.md, then docs/DIRECTOR-HANDOFF.md "Live state" in full, then docs/builders/README.md.
2. Confirm through the Roblox_Studio MCP that MOONLIGHT (placeId 104997607967276) and TestPlace, TestPlace2,
   TestPlace3, TestPlace4 and TestPlace5 are open. Don't ask how many test places are open: use every one the MCP
   lists, and note any that's missing in the handoff.
3. Rojo is stopped. Start the six serves on the checkouts the handoff lists (34872 main → MOONLIGHT, 34874 TestPlace,
   34873 TestPlace2, 34875 TestPlace3, 34876 TestPlace4, 34877 TestPlace5) plus the main auto-pull, per
   docs/ops/rojo.md. Check each answers /api/rojo. The reconnect is the one question that can't be skipped: push a
   notification, ask it with AskUserQuestion, and wait for the answer before anything else.
4. Start six `builder` subagents, b1 to b6, from their docs/builders/<name>.md, in the background. Give each the
   others' ids and the unattended rules below. Each builder checks its branches and worktrees for commits and
   uncommitted work before redoing anything.

Priorities, from the handoff's remaining-work list:
- Brief 31 first: b2's next integration pass → TestPlace2 Play run alongside the full suite → fixes → main → b2's
  6b3-F MOONLIGHT turn → the combined Play run → MOONLIGHT publish-ready. Then tell the user with one push
  notification.
- In parallel, each builder runs its own Play run → full suite → main:
  - b1: wave2 plus 31-b1-leave;
  - b4: TestPlace4 is already at 13c19c35;
  - b5: b5-34;
  - b6: the gate's ANALYZE_WORKERS = cores minus 2 first, then b6-cq's turn after b2's.
- Then each builder's section-4 steps.

Unattended mode (the user, 2026-11-01):
- Don't ask the user simple questions. For process calls, ownership, small placements, ordering, naming, and
  choices where the builder's recommendation fits the user's recorded rules and briefs, decide yourself. Take the
  recommended option and record it as "director's call (unattended)" in the brief or the builder file.
- Hold anything that needs a hard answer from the user, and keep all other work moving. Hard answers are:
  - new design or feel choices not covered by a brief;
  - Palette or Lighting;
  - any gate raise or gate change not already approved;
  - deletes or renames under Rojo-mapped paths;
  - a serve restart;
  - force-pushes;
  - HttpEnabled;
  - anything outward-facing.

  List each held item under "Held for the user" in DIRECTOR-HANDOFF.md, with the options and your recommendation.
  Never block a builder on it: give it other work.
- No save pauses. Roblox autosaves, so MOONLIGHT write turns proceed without waiting for the user to save. Never
  add save items.
- Test-checkout moves: run the four checks. A move that isn't a fast-forward is fine when the unfiltered
  `--diff-filter=DR` list (also with --no-renames) is empty, the project files are unchanged and the tree is clean
  (the user approved this twice on 2026-10-31/11-01). Confirm the serve answers afterwards.
- Push notifications only for: the reconnect, brief 31 publish-ready, an upload that's ready
  (USER_REQUIRED_ACTIONS.md), or a stopped serve.
- Keep the noise down. Builders message the director only at step ends: a sha to move, a FAIL they can't fix, or a
  held question. Each self-wake ends only on a DONE or FAIL line, with no polling and no per-helper reports.
- Machine load: at most five subagents per builder. Merge main before any gate or full suite so the machine-wide
  lock applies. One full suite per merge.
- Keep the standing rules: no gate tampering, no `:: any`, plain asset names, no FPS checks, no time estimates,
  never change HttpEnabled or load code over HTTP, and the director doesn't build.
- Keep DIRECTOR-HANDOFF.md current at every milestone, so a stop loses nothing.
```
