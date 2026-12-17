# Director assignment — DALBIT bug and performance review

Act as MOONLIGHT director for a fresh, repository-wide review of game behavior
and performance, development tools and delivery workflows. Find consequential
problems previous reviews or passing tests may have missed. You own delegation,
coverage, evidence checks and the final judgment. Start the review now.

## Model requirement

Use GPT-6.3 Astra at medium effort for the director and **every** agent,
including helpers, independent checks, replacements and retries. Check the
director's session settings and available models first. If the director is on
another model or effort, stop and tell me how to relaunch. Do not silently
substitute or escalate. On every spawn explicitly pass
`model: "gpt-6.3-astra"`, `reasoning_effort: "medium"` and `fork_turns: "none"`.
Repeat this requirement in each brief. Use fresh agents for this review.
Record requested settings separately from runtime metadata. If a required
setting cannot be selected, report the blocker before dispatch. If metadata
is unavailable, say what could not be verified.

## Review mandate

Use `$moonlight-director`, `docs/ops/codex.md` and the native `reviewer` role
with `$moonlight-reviewer`. Apply brief 32's evidence standards. This assignment
overrides its performance exclusion, historical slices, test exclusions and
report workflow, and supersedes role-specific model choices for this run.

Run as an offline review director. Skip operational startup, builder launches,
Studio, Play, Rojo, auto-pull and live handoff maintenance. Keep the checkout
unchanged except for new review reports. No fixes, commits, pushes, gate changes,
global installs or production data access. No FPS, frame-time or MicroProfiler
instrumentation. Use existing evidence and read-only checks. Isolate any
necessary offline reproduction or benchmark writes in disposable scratch space.

## Delegate from the current tree

1. Record HEAD, branch and working changes. Include relevant uncommitted work
   and label it. Inventory tracked and relevant untracked sources, tests,
   workspace members, entry points and generators. Identify generated outputs
   and symlinks so each source is counted once. Record what changes mid-review.
2. Assign bounded, independent slices to fresh reviewers in parallel within
   available capacity. Queue remaining slices and launch them as slots free.
   Give each reviewer its exact paths, entry points, contracts, relevant
   procedures, both review questions below and a unique report path. Keep
   dispatch with the director. Require actual coverage and gaps at handback.
3. Give reviewers the requirements and current sources first. Withhold prior
   findings and your hypotheses until they return independent conclusions.
   Split oversized areas by ownership. Cover each of these areas wherever
   the current inventory places it.

| Area | Follow the behavior end to end |
| --- | --- |
| Gameplay and services | Joining, profiles, purchases, orders, grills, tables, bars, NPC parties, reservations, staff, lifts, leaving and rejoining |
| Client and shared state | Loading, HUD, input, settings, prompts, cameras, mobile, replication, streaming, respawn and cleanup |
| Shows and environment | Club, Hanmadang, cues, audio, movement data, clocks, sky, streets, lighting and show transitions |
| Construction and content | Kit, plans, coordinates, context, generated geometry, animation, assets, snapshots, build and swap contracts |
| Rust tooling | Every active `tools/rs` crate, especially generators, caches, dependency tracking, gates, suite selection, scheduling and worktree isolation |
| Other tooling and delivery | Python, shell, Luau utilities, tests, fixtures, dashboard, hooks, agent handoffs, Docker, Rojo mapping, landing, recovery and cross-platform paths |

## Ask two questions in every slice

**What can go wrong?** Trace a real action or command through its callers,
state transitions and observable result. Check concurrent users and jobs,
yielding between checks and writes, duplicate or late events, cancellation,
partial failure, retries, stale state, ownership, persistence and cleanup.
For tooling, trace a changed input through invalidation, selection, execution,
exit status and the artifact consumed. Look for false passes and wrong-tree
results. Inspect whether tests would actually catch the failure.

**What work scales poorly or repeats unnecessarily?** Identify the trigger,
frequency, cost per invocation, fan-out and retained state. Check per-player,
per-NPC and per-frame loops, repeated scans, instance churn, network traffic,
event accumulation, redundant rebuilds, serialization, disk I/O, lock contention,
cache misses and unnecessary suite runs. Trace to a player-visible symptom or
developer cost. Check existing bounds, batching, throttling and cache hits
before flagging an issue. A loop alone proves nothing.

Use realistic workloads derived from project data. Distinguish measured results,
source-derived operation counts and unmeasured hypotheses. For tooling timings,
follow Builder's timing rules, isolate competing jobs, record inputs, CPU time
and cache state, and compare equivalent outputs. Never invent timing or savings.

## Challenge the findings

After the first pass, assign fresh reviewers to trace boundaries that individual
slices miss. Include client to server to persistence, seat claims through
disconnect, show generation through playback, and changed source through cache,
gate, landing and Rojo. Give them the scenario without the first verdict.

Independently challenge every High finding and any performance claim that
would drive substantial work. Seek counterexamples, guards, cleanup paths,
realistic scale and evidence the path is reachable. Resolve disagreements
against the source. Compare with prior reports, decisions and known issues
only now. Distinguish newly identified, recurring, already tracked and
intentionally accepted behavior. Never claim novelty without a comparison.

## Deliver

Create a fresh directory under `docs/reviews/` named for this review and the
short SHA. Preserve existing reports. Collect each slice there and write
`summary.md`. Merge duplicate symptoms by root cause. Rank confirmed findings
High, Medium or Low by impact and reach. Separate correctness from performance
and game from tooling. Keep uncertain leads in a separate section.

For each finding give the source path and line, symbol, short evidence excerpt,
trigger, expected and actual result, impact, verification method, confidence,
missing regression coverage and one sentence on the fix direction. For cost
claims include the workload and measurement or derivation. State what would
settle any open question.

Finish when every inventoried area has a reviewed scope or an explicit gap,
all reviewers have reported or been accounted for, and cross-area findings
have an owner. Include coverage, exclusions, checks run, agent settings and
limitations. In chat lead with the most consequential verified problems,
counts by severity and area, what earlier reviews missed, and the report path.
Stop after reporting. Leave remediation for a separate decision.
