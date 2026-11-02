# System and component architecture

![System](../diagrams/01-system.svg)

## Compilation planes

**Audio asset pipeline.** Decode an authorized source, fingerprint the exact edit, extract descriptors, build beat/structure annotations, calibrate timestamps against the game asset, apply non-destructive human corrections, validate and publish `TrackAnalysis`. Audio files and model weights do not need to ship to clients merely because their analysis does.

**Venue pipeline.** Import stable IDs, capabilities, mount transforms, logical topology, zones, focus surfaces, palette policy and performance metadata. Validate geometry and mechanical envelopes. Compile group tables, phase coordinates, neighboring relationships and reachability candidates into `VenueIndex`. The import step knows the game; the compiled index does not.

**Artistic pipeline.** Resolve a creative profile and operating context; turn musical sections into scene choices, variation keys, family roles and special-effect reservations. This produces `ShowScore`: a portable description of intended experience without actual fixture IDs.

**Binding pipeline.** Combine `ShowScore` with `VenueIndex`. Negotiate capabilities, allocate fixture groups, assign formation slots, solve aim branches, schedule feasible transition lead-ins, create persistent curves and discrete events, and produce a versioned `BoundShowPlan`. Missing capabilities generate a report and selected fallback, not a partially valid plan.

**Runtime plane.** Resolve transport, find active cues, evaluate continuous targets, process event cursors, combine staff layers, enforce constraints, apply client accessibility, allocate rendering quality and call the adapter's single output writer. Ordinary frame evaluation does not choose a new scene.

## Core components and ownership

| Component | Owns | Input → output | When it executes |
|---|---|---|---|
| AnalysisImporter | Music identity and correction provenance | audio/features → analysis | Offline |
| VenueRegistry | Logical device definitions and revisions | manifest → immutable index | Load/change |
| TopologyCompiler | Spatial ordering, paths, zones, grouping hints | index → topology maps | Offline/load |
| ScenePlanner | Musical narrative, scarcity and compatible sequence | analysis+profile → ShowScore | Offline or bounded lookahead |
| CapabilityResolver | Required/optional effects and substitutions | score+capabilities → eligible roles | Bind |
| AssignmentSolver | Fixture-to-slot mapping | costs+constraints → stable assignments | Bind/phrase rebind |
| MotionCompiler | Reachability, axis branches, transitions | target paths+limits → validated motion | Bind |
| EffectCompiler | Laser fields, pixel fields, density envelopes, events | score+venue → compact generators | Bind |
| PlanStore | Immutable plan bytes, versions and hashes | bundle → cached plan | Publish/load |
| TransportService | Song session, epoch, authority and rate | accepted commands → snapshots | Server/control |
| CueEvaluator | Seekable logical fixture state | plan+song time → FixtureIntent | Client evaluation |
| EventScheduler | Crossing, late-event and replay policy | epoch+position → allowed transient IDs | Client/control |
| ChannelCompositor | One owner per property/channel | intents+leases → resolved state | Evaluation |
| ConstraintGuard | Reachability/ranges/restricted virtual volumes | state → bounded state/fallback | Compile and runtime |
| AccessibilityFilter | Local reduced-flash/motion/shake limits | state → player-safe-mode state | Every visible update |
| QualityAllocator | Bundle-preserving local representation | state+view+budgets → RenderPlan | Lower-rate allocation |
| EngineAdapter | Actual engine object writes and resource lifetime | RenderPlan → visuals/audio binding | Per render update |
| SemanticBus | Stable musical/show events for independent systems | analysis/plan → NPC/DJ/UI consumers | Event/low rate |

![Components](../diagrams/02-components.svg)

## Runtime dependency direction

`CoreMath → Contracts → Analysis/Venue → Planning → Evaluation → EngineAdapter` is the allowed dependency direction. Pure math and planning never import game services. An engine adapter can call the core, but the core cannot look up objects in Workspace. Optional Roblox-specific registration is outside the core.

NPC logic may subscribe to `PeakStarted`, `PhraseChanged`, `EnergyChanged` and `SceneChanged`; it must not need laser models to exist. A DJ handover or dance tempo must not be calculated from a half-time strobe grid. Local camera shake is a separately consented consumer with its own bounded envelope.

## Multiple venues and multiple audio sources

A `VenueSession` binds one venue ID to a transport ID, plan revision and policy. Two venues may share a track and analysis but use different plans and palettes. A stadium can be one venue with many zones, or several independent venues with one higher-level coordinator. Do not accidentally treat every streamed stadium sector as an independent scene planner.

For DJ overlap, represent A/B transports and crossfade `w(t)`, then use one explicit choreography authority: A until a declared handover boundary, B afterward. Energy may blend as `(1-w)E_A+wE_B`, but beats from different tempi are not averaged into fictitious beats. If tracks are intentionally beatmatched, publish the playback-rate/time-warp mapping. A temporary free-time transition is preferable to conflicting beat pulses.

## Packaging and extension surface

Proposed packages: `psc-contracts`, `psc-core`, `psc-presets`, `psc-compiler`, `psc-roblox`, `psc-tools`. These are repository boundaries, not six independently deployed network services. Start as a monorepo with shared versioning. Plugins register typed generators and capability adapters through a vetted registry; plans are data, never arbitrary executable expressions. Presets declare required schema and generator versions.

A generator contract exposes `validate(parameters)`, `requirements()`, `evaluate(time, coordinate, features)`, `derivativeBounds()` where available, and `fallbacks()`. Deterministic generators cannot access a clock, mutable RNG, external network, renderer state or iteration order. Register different evaluator variants only under explicit versioned IDs.

## Failure isolation

A missing laser renderer disables that family, not the audio transport. An invalid scene falls back to an approved low-complexity scene. A stale plan hash never mixes silently with new IDs. A compiler failure keeps the last known-good bundle. An adapter error on one fixture quarantines its handle and emits diagnostics without throwing the entire frame. Error reports contain IDs/version/reason, not repeated unbounded logs.
