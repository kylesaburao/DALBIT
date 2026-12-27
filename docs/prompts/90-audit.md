# Brief 90 — December engineering audit

```text
“Resume with priority one bug planning and fixing. Use Astra 6.3 Medium agents for planning implementation, seperate astra for validating plans, seperate astra for implementing plans, seperate astra for code reviewing.”

Use docs/BUILDER.md, docs/ops/rules.md and docs/ops/codex.md. Read
docs/reviews/astra-persistent-4437a1708-20261226T054101Z/summary.md
sections 6, 14 and 15, verification.md and the linked reports. Base 3bbb9e388
has no studio or tools changes from 4437a1708. Track all 525 register rows
by original IDs. Recheck against current code, retain aliases and distinguish
reproduced failures from conditions requiring Play or measurement.

Start with the highest risk of loss. Profile, gifts and work use TestPlace,
repository tools work offline, and gameplay uses TestPlace2 and TestPlace3.
The director assigns each Play and holds MOONLIGHT. Never change HttpEnabled,
never load code over HTTP. No production purchases, data writes, enabling
settlement, protected gate changes outside the exception below, or changes to approved visual designs.
Use isolated stores and disposable Git fixtures. Keep every unrelated ref,
file and staged change intact. No Computer Use.

Use distinct Astra 6.3 Medium agents for each of the four stages per fix.
Validate each plan against current source before implementation in its own
worktree. Run focused regressions and required checks, then independently
review the diff. Report original IDs, files, revision, test commands and
results, remaining uncertainty and any Play checklist to the director.
Handoff workflow: assessed applicable (multi-phase audit); excluded at the user's request.
“No, keep the existing project process”
```

## OPS-15 only

“The audit found that an interrupted formatter can be cached as a clean result. AGENTS.md forbids changes to the gate itself. Do you authorize a narrow exception for OPS-15 to reject interrupted or invalid formatter results and add regression tests, keeping thresholds, exceptions and baselines unchanged?”

“Yes, authorize that specific gate repair”

No changes to other gate behavior, stored results, wrappers, thresholds,
exceptions or baselines. Run the regular delivery checks.

## OPS-31 and VO-53

“A fresh checkout can silently lose progress updates when it reuses an old writer name and numbering starts over. The current fix stops on a conflict. Should new journals get a unique suffix on their writer label and filename so they can publish without colliding? Existing history would stay unchanged.”

“Do whatever is recommended by you”

Director decision: give each new independent journal a unique suffix that
survives restarts. Preserve existing records and owner grouping. Check new
and returning writers, linked worktrees, retries and dashboard consumers
with isolated fixtures.

## ACCOUNT-17 and VD-13

“For the goal-save fix, some old incomplete goals may have been paid before the record was overwritten. Which migration rule should I plan for? This won’t change live data or publish the game.”

“Preserve progress and honor the next legitimate completion once, accepting a possible historical duplicate”

Keep known payment evidence, including completed goals. For an incomplete
legacy goal whose payment is unknowable, grant once on its next legitimate
completion. No retroactive credit or profile wipe. Production rollout still
requires compatible writers and verified retry behavior.

## Standing service registration

“Automatic approval review rejected updating the original TestPlace2 tea-table attributes because it recognized only the clone trial. May I apply the verified ordering metadata to TestPlace2 and TestPlace3, then to MOONLIGHT in Edit after tests and gates pass? This affects ordering anchors and seat references only, with no geometry, publication or production data changes.”

“Yes, update both test places and then MOONLIGHT”

## Remediation priority

“Given we have so many findings, triage them on importance and impact.”

“Personally I want performance fixes that are meaningful to be prioritized over trivial medium or minor bugs.”

## Traffic verification

“Is ‘Enable Studio Access to API Services’ already off for MOONLIGHT? The final traffic Play can trigger profile autosaves. I can’t verify that setting through the available read-only tools, and I won’t change it or risk writing production data.”

“Yes, it’s off. Run the traffic Play.”
