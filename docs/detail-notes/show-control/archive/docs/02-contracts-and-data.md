# Contracts, units and data lifecycle

## Canonical units and coordinates

The portable frame is right-handed: +X, +Y up, +Z; a neutral optical beam points along **−Z**. Angles are radians, rates rad/s, acceleration rad/s² and jerk rad/s³. Canonical lengths are meters; an adapter specifies the conversion to engine units. Do not silently assume a Roblox stud equals one meter. A rigid mount maps local vectors by `v_world=R_mount v_local`; points additionally receive translation. Validate `RᵀR=I` and `det(R)=+1` within tolerance. Scaling belongs in import, not inside a direction vector.

Song time is seconds in the analyzed edit's playback coordinate. Beat indices are independent dimensionless musical coordinates. Every interval is `[start,end)` except explicitly documented event crossing `(previous,current]`. Configuration numbers must be finite; reject JSON NaN/Infinity and unsorted knots. Optional predictions use null plus a validity/confidence reason, not zero.

## VenueManifest

Required identity: `schema_version`, `venue_id`, `revision`, `units`, `fixtures`, `zones`, `policy`. Each fixture has an immutable stable ID, family, mount position/orientation, zone, capabilities, tags, logical topology coordinates and a render binding key. A compound element can have subchannels, for example `projector-id/ray-17` or `panel-id/cell-220`; both counts are configuration data.

Capabilities are explicit: intensity, color, pan, tilt, beam width, ray-array output, pixel field, persistent emission, burst emission, texture or aim target. Fixed lights do not gain pan/tilt merely by being grouped with moving heads. An RGB-only element approximates the authorized palette through its adapter; a fixed-color element participates only in compatible roles.

`motion` contains actual axis ranges, velocity/acceleration/optional jerk limits, pan wrap behavior and neutral/rest poses. `optics` contains maximum visual length, beam-angle range and ray count where appropriate. Costs distinguish beam segments, true lights, shadowed lights, pixel cells, particle emission and screen-overdraw estimates. These cost estimates are imported metadata, then calibrated by profiling.

Zone geometry includes named focus surfaces and volumes, parent zone, bounding box, topology path, audience exclusion volumes for virtual composition, and atmosphere connectivity. The conceptual venue schema is broader than the minimal example JSON Schema: optional moving mounts, arbitrary mesh focus surfaces and custom renderer data require a future compatible extension with its own schema, not ad hoc fields.

## TrackAnalysis

Identity includes source digest, game asset/edit ID, duration, analysis tool/model/config hashes, correction revision and timing calibration. Keep source and runtime asset identities distinct. Analysis channels include beat timestamps, meter/downbeat labels, phrase boundaries, sections with confidence, named curves and onset/event lists. Each curve has units, interpolation, native window/hop, smoothing and validity intervals.

Suggested ranges: energy/arousal/percussiveness/aggression/tension/atmosphericity `[0,1]`; valence `[-1,1]`; brightness as both spectral centroid Hz and a separately normalized descriptor. **Valence is not timbral brightness or “dark color.”** Acoustic spatiality and emotional calm are different features. Model confidence is calibrated quality, not automatically its highest softmax probability.

A curve can be sampled at 10–25 Hz while mood uses 1–2 Hz knots or section values. Onsets retain original timestamp resolution. These are storage starting points, not universal analysis limits. Twelve float32 channels at 20 Hz for 300 seconds use `12×20×300×4=288,000` payload bytes before metadata. Reduce slowly varying curves with error-bounded simplification; do not quantize event time to a low-rate curve grid.

## ShowScore and BoundShowPlan

`ShowScore` is musical intent: scene ID, span, profile, family roles, normalized spatial spread, motion/intensity parameters, target topology, semantic motifs, transitions, permitted special events and deterministic variation keys. It contains no concrete engine objects.

`BoundShowPlan` adds manifest hash, eligible groups, stable fixture-to-slot tables, focus transforms, realized motion paths or evaluator parameters, event IDs, atmosphere checkpoints, downgrade notes and validation results. Avoid giant per-frame arrays by storing analytic paths or spline coefficients; selectively bake difficult transitions. A 4,096-element rig at 60 Hz for 300 seconds with only 24 bytes per element-frame already needs about 1.77 GB uncompressed. A compact evaluator representation is the default.

## TransportSnapshot and ControlCommand

A snapshot carries session ID, epoch, revision, server anchor time, song anchor time, playback rate, paused flag, track/plan/manifest hashes, active leases and future effective transitions. Epoch changes mean discontinuity: seek, restart, track switch or loop iteration. Revision changes may be continuous: pause/rate update, staff scene change or scheduled rebind. Revisions are monotonically increasing within the authoritative session.

Commands have command ID, expected revision, requested effective boundary, operation, validated payload and optional lease duration. The server derives identity/permissions from the connection, not a client-supplied role. Idempotence uses command ID; stale revisions are rejected or explicitly rebased.

## Configuration precedence

Resolve values by a documented pipeline: factory defaults → venue style → context → profile → track corrections → selected scene → phrase variation → valid staff leases. Then apply **intersections of hard constraints**, accessibility and rendering budgets. A higher artistic priority cannot replace a hard cap. Never make “last table merged wins” the safety policy.

A proposed numeric value retains provenance: e.g. intensity 0.7 came from scene X, reduced to 0.4 by local setting Y. This is indispensable in a complex stadium where “why is this group dark?” otherwise becomes guesswork.

## Versioning, hashes and migration

Publish immutable bundle bytes and hash those bytes once. Clients compare the distributed digest; they do not independently serialize floats and expect matching hashes. Stable algorithm keys use UTF-8 length-prefixed fields and a specified 32-bit variation hash. This is not a security hash. Artifact integrity uses SHA-256; authenticity additionally requires a trusted delivery channel or signatures.

Breaking contract changes increment the major schema version. Migrations are offline and retain the original bundle. Plans pin generator-library versions and capability adapter revision. Never silently reinterpret an old `tilt` field after changing axis signs. Missing mandatory fields fail validation; absent optional capabilities trigger explicit fallback.

The `schemas/` directory provides a practical v0.1 interchange subset, with synthetic instances in `examples/`. Cross-reference uniqueness, curve ordering, capability compatibility and geometry require semantic validation beyond JSON Schema.
