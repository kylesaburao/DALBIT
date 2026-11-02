# Operator controls, authoring and diagnostics

![Authority](../diagrams/08-operator-authority.svg)

## Operator controls

Keep a small, understandable surface: creative profile, show intensity, hold scene, hold pose, next compatible look, arm climax, resume auto and show blackout. Preserve ECLIPSE's direct blackout-drop, strobe-burst, laser-sweep, fog-blast and confetti actions through typed compatible leases. Add per-zone targeting for a stadium, with a visible scope preview.

Intensity is a policy vector: active-family allowance, coverage, complexity, peak/floor contrast and rare budget. It is not a uniform brightness multiplier. “Arm climax” selects the next eligible annotated event within a timeout; it does not fire immediately on the next random loud transient. “Next look” switches at a defined musical boundary after feasibility preparation. Immediate commands may choose only transitions feasible immediately.

The UI displays current track position, beat/bar/phrase, active scene/profile, pending scene, selected scope, active lease owner/expiry, analysis quality, reduced-capability warnings and budget pressure. A button that cannot be honored shows why before submission when possible, but server validation remains authoritative.

## Authoring workflow

1. Import/validate venue geometry and IDs, assign zones/focus surfaces/palette, inspect mechanical ranges and logical topology.
2. Import/analyze a track, align it to the actual game asset, review beats/sections/mood confidence and apply overlays.
3. Compile the portable show score, inspect scene timeline and scarcity ledger, then bind to the venue.
4. Review formation reachability, transition durations, incompatible/missing fixture reports and screen-composition previews.
5. Run automated validation and target-engine performance/accessibility captures, approve and publish immutable versions.

A timeline editor should allow scrubbing arbitrary timestamps and selecting a fixture to inspect target, pose, channel owner, intensity components and rejection reason. Overlay the next transition path and show whether there is enough lead time. The same tool must inspect a small rig and a stadium without requiring thousands of manual timeline tracks.

## Test modes

Calibration runs a single fixture or coherent group through known poses at low intensity. Pattern audition evaluates a generator on a synthetic rig. Full-show preview respects transport, budgets and constraints. A/B comparison freezes the same timestamp and camera for two preset versions. Network simulation introduces delay/reordering/stalls, while streaming simulation toggles renderer availability without touching logical IDs.

A synthetic song is useful for validating exact boundaries, but it does not establish mood accuracy. Evaluate real tracks across hardstyle, melodic, ambient, syncopated, variable-tempo and non-4/4 material with human review before marketing broad musical understanding.

## Observability contract

Every compiled cue includes a decision record: eligible candidates, selected scene, confidence, dominant scoring terms, transition choice, resource reservations, fallback decisions and source versions. Runtime logs include epoch/revision, clock error, adapter availability, requested/rendered bundle counts, command acceptance and suppressed events.

Counters are aggregated, bounded and sampled. Do not log every ray every frame. A diagnostic ring buffer can retain a few seconds of selected fixture samples on demand. A reproducible bug report includes bundle hashes, transport/control log, client policy tier, fixture IDs, timestamp, camera transform and expected/actual result.

## Assets and licensing

Self-contained planning does not mean redistributing licensed music, third-party weights, fonts or a whole game repository. This archive contains synthetic music features and original reference code, with short source evidence excerpts. A production team must review asset and model licenses before use, retain attribution, and protect credentials. No cloud access is required to read the included plan or run the core solver tests.

## Publishing and rollback

Publish validated bundle bytes with digest and an explicit promotion record. Keep a last-known-good version. A rollout flag can select legacy, shadow-evaluation, one-family new adapter or full new adapter. Rollback changes ownership atomically; both old and new scripts must never continue writing the same channel after the switch. Retain logs for the rejected revision and report degradation rather than silently masking it.
