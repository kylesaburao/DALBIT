# Brief 87 — Gameplay, UI and performance fixes

```text
User request
"start autonomously resolving issues. commit and push and delivery to moonlight is authorized"

Start from the review of 3b12dc8fb. Follow docs/BUILDER.md, docs/ops/codex.md and
docs/ops/rules.md. b1 owns these runtime fixes in one isolated worktree.
TestPlace on 34874 is assigned to b1 for a separately released Play. The director
coordinates MOONLIGHT on 34872. No other place work until released. Never
change HttpEnabled or load code over HTTP. Keep existing designs and use
the existing owners of constants, remotes and state. No palette, finish,
lighting, layout, gate or baseline changes.

1. Sky cars must return empty. Account for touch seating during dwell.
2. A SKIP that finishes streaming after landing cannot move a rider from
   a later flight. Reconcile the seat and rider state.
3. Settle active profile writes on departure so equip-only failures retry.
4. Reject late DJ ballots even before the next timer tick.
5. Preserve a running vote across handover and apply the result to the
   outgoing DJ per docs/detail-notes/61/dj-workflow.md, item 8.
6. Stale SWAP requests must refresh the goals without spending a new swap.
7. Keep the cooking label in sync when the action changes on the same food.
8. Count VIP arrivals on the ledge floor only.
9. Keep champagne tower service at a compatible booth when a diner moves.
   Preserve the other items on mixed tickets.
10. Match the menu and server to one tower per order.
11. Clear hidden work targets so photo mode cannot restore stale labels.
12. Share discovery of the ECLIPSE rig, including streaming and cleanup.
13. Stop rescanning fan blades per frame. Keep streamed parts in sync.
14. Reuse NPC walking interpolation storage without sharing mutable poses
    between walks or changing their endpoints.

Confirm the causes before editing. Add focused offline regression coverage,
run the applicable checks and report per docs/ops/merge-and-record.md with
paths, tests, last three gate lines, limitations and the smallest Play checklist.
Deliver the verified candidate through tools/land.sh. Check the live Ambient
copy separately from the Rojo template. Leave saving and publishing to the user.
```
