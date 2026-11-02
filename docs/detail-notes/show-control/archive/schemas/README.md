# Data contract schemas

Eight Draft 2020-12 JSON Schemas describe the scoped planning examples. Unknown object fields are rejected in structured contracts; extensions need an explicit versioned schema rather than unvalidated free-form configuration. Generator parameters are limited to scalar values in this first contract.

`venue` describes logical devices, zone topology, capability declarations and local motion bounds. `track-analysis` describes beat knots, semantic sections, feature curves and events. `preset-library` describes artistic policies, not physical feasibility. `show-score` binds musical intervals to presets without venue instance references. `bound-plan` represents compiled bindings but the example is deliberately `draft` with `motion_validated=false`. `transport`, `control-command` and `quality-policy` cover runtime anchors, authorized command intent and illustrative client budgets.

JSON Schema is not enough: unique IDs across records, normalized rotations, strict beat ordering, curve lengths, parent cycles, preset fallback cycles, cross-document references and actual joint feasibility need semantic checks. The included validator performs the static checks named in its report. No validator here claims to complete the production motion compiler's work.

See [data specification](../docs/02-contracts-and-data.md) for the full intended architecture and forward-extension policy.
