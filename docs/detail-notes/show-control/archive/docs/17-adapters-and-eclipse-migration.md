# Engine adapters and ECLIPSE migration

![Packages](../diagrams/09-package-boundaries.svg)
![Migration](../diagrams/10-migration.svg)

## Engine adapter contract

`register(manifest,bindingConfig)` resolves stable logical IDs to optional renderer handles. `updateAvailability` reflects streaming without changing IDs. `applyFrame(RenderPlan)` is the sole property writer. `emit(EventRenderRequest)` handles permitted finite effects. `dispose()` disconnects signals and returns pooled objects. `getCapabilities()` declares supported representations. Transport/audio and renderer adapters are separate so the music provider can change independently of lights.

The core returns numeric pose/intensity/color-role/field data. It never receives raw engine Instances. Mount offsets and axis sign conventions are calibrated by the adapter and checked with forward/inverse golden tests. A game without movable model geometry can still render an aim-dependent beam, but must declare the missing mechanical representation.

## Roblox first implementation

Use stable fixture IDs and registration tags to discover available objects; maintain a complete data manifest separately. Resolve streamed handles lazily and disconnect on removal. Roblox streaming can remove content from a client, so unconditional WaitForChild chains across an entire stadium are inappropriate [S13](22-sources-and-evidence.md#s13).

Moving-head output can apply anchored cosmetic transforms from known neutral pivots, using batched updates where the host supports them. A SpotLight or other light illuminates surfaces; a Beam/mesh visual represents the shaft [S08](22-sources-and-evidence.md#s08). True light/shadow count is separately budgeted. Laser endpoint raycasts have independent rate and filters. Particle emitters use pooled objects and bounded emit counts [S09](22-sources-and-evidence.md#s09). Do not set global Lighting/Atmosphere for every local venue.

Use a high-level authoritative transport snapshot and local audio binding. Audio readiness, pause/resume and scheduling are adapter responsibilities [S02,S06]. The core's beat grid remains the source for dance/NPC timing. Live AudioAnalyzer data is a fallback or local diagnostic, not a replacement for a known precomputed score [S01](22-sources-and-evidence.md#s01).

The delivered Luau contracts and hash function are integration sketches with golden vectors. They have not been executed in Roblox Studio or type-checked with this game's pinned toolchain in this environment. Python solver tests do not establish Roblox adapter correctness.

## Verified baseline evidence

The source archive was re-inspected for this proposal. `evidence/source-excerpts.md` contains exact file/line snippets and hashes. Important facts:

* `RaveBus.luau` defines a single same-client table written by RaveRig and read by ClubRig, with per-head aim/levels and several global movement/opening values.
* `RaveMoments.luau` already describes circle/fan/eight special moments, dark prepositioning, and bounded movement.
* `Kit.luau` sets ordinary `Cones.Aim=false` and `Mirror=false`; these are established current preferences, not accidental missing code.
* `RaveClock.luau` can count fast tempo at half-time to enforce flash rate. The portable design deliberately separates musical time from flash policy.
* `RaveLasers.beam` mirrors even-indexed units. This is a parity rule in the implementation, not proof that the whole module only accepts exactly two projectors. A new adapter should replace compulsory parity behavior with explicit projector relationships.
* The rave test header states its script mock has no moving heads because their CFrame math is not mocked. Additional math tests elsewhere do not erase that integration-test gap.

These are static source observations. No live place behavior, visual quality or original Luau gate results were verified here. Previous conversational summaries are not treated as independent evidence.

## Incremental migration

| Stage | Existing integration | New behavior | Rollback boundary |
|---|---|---|---|
| Characterize | ClubRig/RaveRig and current music unchanged | Source inventory and captured golden cases | No output change |
| Manifest importer | Export existing IDs, geometry, Kit limits and palette | Portable logical index | Importer only |
| Shadow evaluator | New core reads transport but never writes | Target/scene diagnostics | Disable shadow |
| Head pilot | Existing ClubRig retains actual model movement ownership | New intent through explicit bus/adapter | Return bus ownership |
| Family migration | Laser/halo/atmosphere controllers migrate separately | One final writer per migrated channel | Per-family atomic flag |
| Shared musical time | Consumers read canonical beat/downbeat timeline | DJ/dancers stop inheriting lighting half-time | Versioned compatibility clock |
| Extracted package | ECLIPSE-specific import and staff bindings stay outside core | Second game/stadium adapter | Preserve old version |

Initially extend the bus rather than adding another script that rotates the same parts. Longer-term, extract the motor/renderer into a generic adapter with ECLIPSE-specific binding configuration. This reconciles two goals: avoid a risky rewrite now, but do not ship ClubRig and its venue assumptions as the portable product forever.

## Mapping current modules to proposed roles

| Current source area | Portable destination |
|---|---|
| ClubCues / cue maps / tempo attributes | Legacy analysis importer and fallback score source |
| RaveClock / DanceTempo / ClubLifeMusic | Canonical clock service plus compatibility views |
| ConePlaces | Venue topology importer or general grouping compiler |
| RaveCones / RaveLasers | Reference behaviors translated into parameterized generators |
| RaveMoments | General target generators, with strengthened joint-level validation |
| RaveBus / ClubRig hook | Interim single-writer bridge, later renderer adapter |
| HaloShow / RaveDj | Pixel/architectural field adapters and role bindings |
| RaveHaze / ClubBlasts | Persistent field and transient-event adapters |
| ClubLights / ClubLightsRules | Authorized scoped operator-command adapter |
| MusicSync / Transport | Audio/transport provider behind portable snapshots |
| ClubShake / dances / DJs / NPCs | Independent semantic subscribers with local policy |

Preserve the project's no-unapproved-palette-change rule and code-quality gates. Do not delete/rename served Rojo files as part of extraction without the project's explicit procedure. This artifact makes no source edits and does not bypass any original gate. The game's source is not bundled wholesale.

## Other engines

Unity, Unreal or a custom engine would implement the same IDs, mount transforms, transport and output capabilities, using their own light/particle/proxy systems. Handedness, unit scale, quaternion convention, time APIs and color pipeline belong in adapter tests. The current artifact does not contain production adapters for those engines and does not assume their rendering capacities match Roblox.
