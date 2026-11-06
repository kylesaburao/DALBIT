# Brief 45: publish prepared show data

```text
Role and authorization
You are the current director's club-show builder. Read docs/BUILDER.md,
docs/ops/rules.md, docs/builders/b6-club.md, and the relevant Workspace README
show contracts. The user explicitly authorized implementation on 2026-11-05:
"Connect ROJO and begin delegating the fix for precomputing this state for
publish. You are now a director."
The user subsequently said "NO COMPUTER USE" and "ROJO is connected".
The user then explicitly granted the workflow and requested expedited delivery:
"Commit and approvals are granted - just expedite working and delivery to moonlight".
Proceed through in-scope commits, pushes, integration and MOONLIGHT delivery
without routine approval questions. Preserve meaningful correctness/freshness
checks; this is not permission to change geometry/design or bypass a gate.
Use CLI and Studio MCP only. No computer/browser UI automation.
Use GPT-6.1 Sol for delegated work, with an explicit reasoning_effort and
fork_turns:none; high effort for design, implementation and independent review.
The user authorized a fresh Codex runner in place of unavailable Sonnet, then
specified GPT-6.1 Sol. Every Play run still uses a fresh playtest subagent.

Outcome
Ship generated show-preparation data in the place so entering the stadium does
not repeat expensive whole-song planning on each client. This is a behavior-
preserving preparation/load change, not a redesign of the show. Prepare it for
the user's save/publication; never save or publish through a tool.
Do not merely defer the same 91-second workload, remove songs, lower sampling
quality, disable show families, or silently move that work onto server startup.

Baseline and evidence
Baseline main f3c5a13d32e2599be2252ca4166aa0ba8d689989; clean before this brief.
MOONLIGHT placeId104997607967276 has Seoul BuildVersion bf189b50a5df:
175940 BaseParts, 182306 instances, 1434 models, 1236 lights, including roots.
Rig is Atomic: 5851 parts, 7802 instances, 747 models, 168 heads.
Site/Towers/Stadium/Production/Below/Roof geometry is not to be rebuilt.
TestPlace135283198056591 has stale geometry (72 heads, Stadium+Production only).
Its code checkout was updated to main before starting Rojo; this did not rebuild
its geometry. Do not claim its stale rig proves full-world acceptance.

An isolated current-client cold RaveRigVenue session measured 34 prepares in
91.061464 seconds: 90.651958 inside prepare calls and 0.409507 between them.
Individual prepares: minimum0.502868, median2.734320, maximum4.713834 seconds.
Setup before warm-up:0.006448 seconds. The 24 Stadium songs used63.034733 seconds;
the ten ECLIPSE songs used27.617224 seconds. All34 are legitimate Hanmadang songs:
Kit appends five ECLIPSE club and five hard songs to its stadium repertoire.
The six measured live modules matched the checkout at measurement time.
This establishes expensive client preparation, not an exact natural-arrival
speedup or sole cause. A client-only held teleport had a different server
position; its geometry-arrival timeline is confounded and is NOT a benchmark.
Raw evidence is under docs/detail-notes/45-precomputed-shows/baseline/.

Current owners and required boundary
RaveRigVenue.start constructs a session and task.defer(warm); warm sorts all
TrackData keys, calls session.prepare synchronously, and only then task.wait.
VenueShow owns per-session track caching; trackFor calls VenueTrack.compile.
VenueTrack composes ShowCore/ShowCompile and RoomShow. Movement families own
their numerical preparation and evaluators. VenueRigSession binds streamed
fixtures and renders at current song time. VenueShows only registers the active
session. Streaming a rig out discards the session; returning starts a new one.
Preserve one authoritative compiler and evaluator contract. Split stable
prepared data from closures, runtime baseline readers, cursors and scratch state;
do not create a second independently maintained choreography implementation.
Keep generated data immutable and per-session mutable playback state separate.

Scope and invariants
- Cover all shipped Hanmadang tracks and relevant shared show preparation.
  Keep ECLIPSE behavior correct when shared compiler/loader contracts change.
  Prefer a shared venue-aware generated-data mechanism over stadium-only forks.
- Preserve song timing, scene choices, randomness/seeds, movement/transition
  limits, head and room output, flash policies, full/reduced-motion behavior,
  forced scenes, seeks, track changes, staff controls, BASELINE live inputs,
  fixture IDs/bindings, tags and architecture show runs.
- Static inputs include the generated fixture plan, Kit settings, registered
  song analysis and deterministic track seeds. Runtime inputs include current
  time, live baseline levels, current comfort preference and available Instances.
  Precompute the supported static/policy variants; bind/evaluate runtime inputs.
- Generate saved data offline or in an explicit build step, never automatically
  as heavyweight per-player or server startup work. Output regular Rojo-mapped
  ModuleScripts using existing mappings; no uploaded assets, HTTP, new symlinks,
  project-file changes, mapped deletes/renames, or geometry changes.
- Detect stale/incompatible generated data using explicit version/input coverage.
  Provide a reproducible regeneration/check command and clear diagnostics.
  A publish validation must reject stale or missing shipped data. Define bounded
  unsupported/development fallback behavior; do not mask a bad shipped package
  with the old full eager warm-up or silently skip visible work.
- Measure generated bytes/module count and client loading/rehydration cost.
  Do not exchange long CPU warm-up for an unbounded replicated-data payload.
- No changes to streaming, Palette, Finish, Lighting, part reduction, roof
  shingles/fasteners, or unrelated previously deferred Seoul checks/bugs.

Implementation sequence and delegation
1. Builder reconciles the ownership checkpoint and specifies the smallest
   serializable prepared-data contract spanning compiler and runtime loader.
   Inspect existing serialization/export helpers first. A numerical family
   table alone is an acceptable first slice, not completion if whole-song
   client preparation remains expensive.
2. Delegate compiler/export and loader integration in disjoint files against
   that agreed contract. One implementer owns each shared file. An independent
   validation worker can prepare behavioral comparison cases in parallel.
   Use isolated worktrees; never edit production code in the served main tree.
3. Prove one complete song end-to-end, then generate the shipped repertoire
   and supported variants. Retain the authoritative unbaked compiler as the
   offline oracle where appropriate; do not keep two divergent formulas.
4. Run the relevant existing show/venue/room suites plus meaningful parity,
   invalidation, generation determinism, seek, preference and re-entry checks.
   Run the required code-quality ratchet. Never alter gates/thresholds or raise
   their baseline. New files have zero diagnostics; no any-cast workaround.
5. Provide generated artifact size and source/generator dependency coverage;
   request the director's controlled test checkout move after offline gates.
   Validate startup/rehydration with phase wall times and counters, not FPS,
   frame-time or MicroProfiler. Use server-confirmed arrival positions for any
   arrival comparison. A stale TestPlace fixture is only partial evidence.
6. Integrate through the established main/Rojo process and a released serial
   Studio turn if needed. One fresh Play runner checks the real current rig,
   current/next song, seek, comfort toggle, forced scene and rig re-entry.
   Stop Play, remove probes, and leave Edit mode. Independent review then
   assesses correctness, freshness and whether heavy client work is removed.

Acceptance
- Saved generated data is present for every supported shipped input/variant.
- Cached and authoritative compiler outputs agree on meaningful representative
  timestamps and transitions, including all scene families and comfort modes.
- Known-song first entry and re-entry do not run the expensive planning loops;
  measured preparation/load cost is reported against the91.061-second baseline
  with the same fixture/song/policy scope. No unmeasured loading-time claim.
- Data size, invalidation, fallback behavior and regeneration are documented.
- Existing required checks pass without gate tampering. Historical geometry
  failures remain explicitly separate from acceptance of this runtime change.
- No geometry/streaming/design modifications; temporary test state cleaned.

Ownership and delivery
Current builder b1 owns studio/club, related generation/tests and club-area
documentation. Runtime-only Kit changes require coordination; no other area is
owned. TestPlace on34874 is assigned to b1; MOONLIGHT34872 is held by the director
for serial release. The director owns Rojo, served checkout moves, briefs and
ROADMAP. Never start/stop/repoint Rojo or touch a served checkout yourself.
Never change HttpEnabled or load code over HTTP. Short yielding Studio calls.
Send the director compact milestone reports with commit, changed paths, tests,
generated size, measured result, unresolved evidence and requested next action.
Only the user saves/publishes. Do not claim publication after source sync.

Handoff workflow: included at the user's request to take the repository's
director role. Use the existing director/club-area records; do not introduce a
second HANDOFF workflow. On a user pause, stop new work, settle only the current
safe boundary, preserve dirty work and report exact remaining workers/state.
The director records authorized scope, worktrees/commits, validation, unresolved
issues and next action in its existing handoff when that workflow calls for it.
Do not finish optional work merely to make a pause clean.
```
