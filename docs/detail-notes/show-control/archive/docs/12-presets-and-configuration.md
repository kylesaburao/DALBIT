# Scene presets, profiles and parameter contract

All values below are proposed initial calibration, not measurements or universal artistic rules. `examples/presets.json` is the machine-readable counterpart. Motion periods are musical beats; durations are default preferences, not permission to cross structural boundaries. A fixture count is never hardcoded into a preset.

## Common parameter meanings

Intensity values are fractions of a fixture-specific calibrated maximum, not lumens. Active share is a ceiling *after* coherent grouping and aggregate budgets. Density multiplier scales venue-calibrated haze; it does not specify absolute particles. Period is distinct from pulse interval. A hold-fan can have a nominal geometry period while its brightness pulses on a separate beat/onset mask.

| Parameter | Domain | Evaluation / constraint |
|---|---|---|
| fluidity | 0–1 | Smoothness preference, not an override of motor caps. |
| symmetry | 0–1 | Preference for authored/geometric partners; odd leftovers allowed. |
| spread | 0–1 | Maps to a reachable zone-specific extent. |
| contrast | 0–1 | Changes ambient floor versus accents under screen-level policy. |
| rhythmic emphasis | 0–1 | Weights beat/onset envelopes, not every transient must flash. |
| motion complexity | 0–1 | Budget for simultaneous distinct fields. |
| visual density | 0–1 | Budget preference, not an unbounded fixture percentage. |
| anticipation | seconds / beats | Lead-in request; feasibility solver determines actual required time. |
| variation | 0–1 | Phrase-level candidate variation with a stored seed. |
| spectacle reserve | 0–1 | Penalizes early consumption of scarce effects. |

## Intensity envelope vocabulary

`steady` is constant over a cue, with entry/exit fades. `breathing` is a low-frequency raised cosine. `soft_pulse` adds bounded beat modulation above a nonzero floor. `paired_pulse` alternates stable matched groups. `alternating` uses spatial banks. `event_pulse` uses approved event masks. `rising`/`falling` are monotone phrase envelopes. `impact` is a brief high-contrast event subject to aggregate suppression. None of these modifies the underlying beat map.

For paired-pulse, set an independent pulse period (typically 1 beat), width (e.g. 0.22 beat) and peak/floor. At 150 BPM the beat is 0.4 seconds; this is a timing example, not a declaration that the resulting whole-screen effect is safe. If the combined cluster schedule exceeds policy, choose a slower subdivision without changing BPM.

## Complete scene catalogue

### REST

Steady fallback, without a dramatic event.

Feature center: energy 0.08, fluidity 0.9, tension 0.05. Preferred profiles: ambient. Primary: architecture; secondary: lasers; ambient: architecture.

Heads use **hold**, grouping `all`, geometry period 64 beats, `steady` illumination with floor 0.12 and peak 0.2. Active share is at most 0.25 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **negative_space**, `identical` projector relationship, period 64 beats and active-share ceiling 0. Architecture uses `breathing_halo` at intensity 0.15 and period 64 beats. Atmosphere uses `clear`, multiplier 0.5 and response target 8 seconds.

Preferred entry is `crossfade`, exit `crossfade`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `terminal baseline/off`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### NOCTURNE

Sparse mysterious introduction or vocal break.

Feature center: energy 0.18, fluidity 0.95, tension 0.25. Preferred profiles: ambient, cinematic. Primary: architecture; secondary: lasers; ambient: architecture.

Heads use **drifting_arcs**, grouping `distributed`, geometry period 64 beats, `steady` illumination with floor 0.1 and peak 0.25. Active share is at most 0.4 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **negative_space**, `independent` projector relationship, period 64 beats and active-share ceiling 0.08. Architecture uses `lunar_drift` at intensity 0.22 and period 64 beats. Atmosphere uses `velvet`, multiplier 0.8 and response target 12 seconds.

Preferred entry is `crossfade`, exit `morph`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `rest`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### ORBIT

Flowing coordinated orbits with staggered phase.

Feature center: energy 0.4, fluidity 0.95, tension 0.2. Preferred profiles: melodic, ambient. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **orbit**, grouping `distributed`, geometry period 32 beats, `breathing` illumination with floor 0.3 and peak 0.5. Active share is at most 0.75 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **curtain**, `counterphase` projector relationship, period 32 beats and active-share ceiling 0.25. Architecture uses `counter_rotation` at intensity 0.4 and period 32 beats. Atmosphere uses `veil`, multiplier 0.95 and response target 8 seconds.

Preferred entry is `morph`, exit `morph`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `nocturne`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### TIDAL

Broad overlapping waves and gradual expansion.

Feature center: energy 0.5, fluidity 0.9, tension 0.3. Preferred profiles: melodic, progressive. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **tidal**, grouping `spatial_banks`, geometry period 32 beats, `breathing` illumination with floor 0.35 and peak 0.6. Active share is at most 0.8 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **pendulum**, `counterphase` projector relationship, period 32 beats and active-share ceiling 0.3. Architecture uses `aurora` at intensity 0.45 and period 32 beats. Atmosphere uses `velvet`, multiplier 1.0 and response target 10 seconds.

Preferred entry is `morph`, exit `collapse`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `orbit`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### HYPNOSIS

Stable repetitive geometry with gradual evolution.

Feature center: energy 0.55, fluidity 0.65, tension 0.45. Preferred profiles: hypnotic. Primary: lasers; secondary: heads; ambient: architecture.

Heads use **pendulum**, grouping `spatial_banks`, geometry period 16 beats, `soft_pulse` illumination with floor 0.3 and peak 0.55. Active share is at most 0.6 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **counter_sweep**, `counterphase` projector relationship, period 16 beats and active-share ceiling 0.35. Architecture uses `counter_rotation` at intensity 0.4 and period 16 beats. Atmosphere uses `veil`, multiplier 0.95 and response target 8 seconds.

Preferred entry is `morph`, exit `crossfade`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `orbit`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### MACHINE

Angular organized pairs and crossing arrays.

Feature center: energy 0.78, fluidity 0.25, tension 0.6. Preferred profiles: industrial, hardstyle. Primary: lasers; secondary: heads; ambient: architecture.

Heads use **mechanical_march**, grouping `mirror_pairs`, geometry period 8 beats, `alternating` illumination with floor 0.12 and peak 0.75. Active share is at most 0.6 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **lattice**, `inverted` projector relationship, period 8 beats and active-share ceiling 0.45. Architecture uses `clockwork` at intensity 0.55 and period 8 beats. Atmosphere uses `veil`, multiplier 1 and response target 6 seconds.

Preferred entry is `dark_travel`, exit `freeze`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `hypnosis`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### HAMMER

Kick-driven pairs hold a decisive fan.

Feature center: energy 0.9, fluidity 0.12, tension 0.4. Preferred profiles: hardstyle, industrial. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **hold_fan**, grouping `mirror_pairs`, geometry period 8 beats, `paired_pulse` illumination with floor 0.12 and peak 0.95. Active share is at most 0.5 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **scissors**, `counterphase` projector relationship, period 8 beats and active-share ceiling 0.4. Architecture uses `alternate` at intensity 0.6 and period 8 beats. Atmosphere uses `veil`, multiplier 1 and response target 6 seconds.

Preferred entry is `dark_travel`, exit `morph`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `machine`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### FRACTURE

Sparse deterministic syncopated response.

Feature center: energy 0.8, fluidity 0.3, tension 0.6. Preferred profiles: breakbeat. Primary: lasers; secondary: heads; ambient: architecture.

Heads use **hold_fan**, grouping `neighbor_groups`, geometry period 8 beats, `event_pulse` illumination with floor 0.1 and peak 0.8. Active share is at most 0.5 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **fragmented_chase**, `independent` projector relationship, period 8 beats and active-share ceiling 0.35. Architecture uses `broken_orbit` at intensity 0.5 and period 8 beats. Atmosphere uses `pulse_clouds`, multiplier 0.95 and response target 7 seconds.

Preferred entry is `crossfade`, exit `crossfade`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `machine`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### CONVERGENCE

Tighten geometry and prepare a future release.

Feature center: energy 0.65, fluidity 0.45, tension 0.95. Preferred profiles: progressive, hardstyle, cinematic. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **converging_spiral**, grouping `distributed`, geometry period 16 beats, `rising` illumination with floor 0.2 and peak 0.75. Active share is at most 0.7 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **progressive_stack**, `mirrored` projector relationship, period 16 beats and active-share ceiling 0.5. Architecture uses `barfill` at intensity 0.65 and period 16 beats. Atmosphere uses `pressure`, multiplier 1.15 and response target 10 seconds.

Preferred entry is `collapse`, exit `dark_travel`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `tidal`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### VOID

Negative space and optional invisible repositioning.

Feature center: energy 0.08, fluidity 0.7, tension 0.95. Preferred profiles: cinematic, hardstyle. Primary: architecture; secondary: lasers; ambient: architecture.

Heads use **hold**, grouping `all`, geometry period 16 beats, `steady` illumination with floor 0 and peak 0.06. Active share is at most 0.1 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **negative_space**, `identical` projector relationship, period 16 beats and active-share ceiling 0.05. Architecture uses `eclipse` at intensity 0.08 and period 16 beats. Atmosphere uses `residual`, multiplier 1 and response target 12 seconds.

Preferred entry is `layer_removal`, exit `blackout_reveal`, nominal duration 8 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `rest`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### BLOOM

Expansive melodic release and smooth wide formations.

Feature center: energy 0.92, fluidity 0.85, tension 0.15. Preferred profiles: progressive, melodic. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **breathing_crown**, grouping `radial_sectors`, geometry period 16 beats, `soft_pulse` illumination with floor 0.65 and peak 0.95. Active share is at most 0.9 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **collapse_bloom**, `mirrored` projector relationship, period 16 beats and active-share ceiling 0.6. Architecture uses `radial_ripple` at intensity 0.8 and period 16 beats. Atmosphere uses `veil`, multiplier 1.1 and response target 8 seconds.

Preferred entry is `expansion`, exit `morph`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `tidal`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### IGNITION

Short impact reveal, then hand off to a sustained scene.

Feature center: energy 0.98, fluidity 0.35, tension 0.1. Preferred profiles: hardstyle, industrial, progressive. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **hold_fan**, grouping `all`, geometry period 4 beats, `impact` illumination with floor 0.3 and peak 1. Active share is at most 1 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **fan**, `mirrored` projector relationship, period 4 beats and active-share ceiling 0.65. Architecture uses `concentric_impact` at intensity 0.9 and period 4 beats. Atmosphere uses `impact_plume`, multiplier 1.1 and response target 6 seconds.

Preferred entry is `blackout_reveal`, exit `crossfade`, nominal duration 4 beats. Rare allocation: False. Jets: `selected_peak`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `bloom`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### SUPERNOVA

Reserved venue-wide climax, not a default drop.

Feature center: energy 1, fluidity 0.5, tension 0.05. Preferred profiles: progressive, hardstyle, cinematic. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **radial_crown**, grouping `radial_sectors`, geometry period 4 beats, `impact` illumination with floor 0.65 and peak 1. Active share is at most 1 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **tunnel**, `mirrored` projector relationship, period 8 beats and active-share ceiling 0.75. Architecture uses `concentric_impact` at intensity 1 and period 4 beats. Atmosphere uses `impact_plume`, multiplier 1.15 and response target 8 seconds.

Preferred entry is `blackout_reveal`, exit `layer_removal`, nominal duration 8 beats. Rare allocation: True. Jets: `selected_peak`; confetti: `event_peak`; virtual sparks: `selected_peak`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `bloom`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### AFTERGLOW

Slow residual movement after a climax.

Feature center: energy 0.35, fluidity 0.95, tension 0.15. Preferred profiles: melodic, ambient. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **tidal**, grouping `distributed`, geometry period 32 beats, `steady` illumination with floor 0.25 and peak 0.45. Active share is at most 0.55 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **curtain**, `independent` projector relationship, period 32 beats and active-share ceiling 0.15. Architecture uses `falling_embers` at intensity 0.35 and period 32 beats. Atmosphere uses `residual`, multiplier 0.9 and response target 12 seconds.

Preferred entry is `morph`, exit `crossfade`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `nocturne`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### COUNTERPOINT

One dominant family answered by a restrained second.

Feature center: energy 0.65, fluidity 0.7, tension 0.45. Preferred profiles: melodic, hypnotic, breakbeat. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **orbit**, grouping `distributed`, geometry period 32 beats, `steady` illumination with floor 0.25 and peak 0.6. Active share is at most 0.65 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **rhythmic_gate**, `independent` projector relationship, period 8 beats and active-share ceiling 0.3. Architecture uses `phase_lock` at intensity 0.4 and period 32 beats. Atmosphere uses `veil`, multiplier 0.95 and response target 8 seconds.

Preferred entry is `crossfade`, exit `crossfade`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `hypnosis`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

### FINALE

Structured closing reveal or progressive layer removal.

Feature center: energy 0.55, fluidity 0.8, tension 0.1. Preferred profiles: cinematic, progressive. Primary: heads; secondary: lasers; ambient: architecture.

Heads use **breathing_crown**, grouping `radial_sectors`, geometry period 32 beats, `falling` illumination with floor 0.2 and peak 0.8. Active share is at most 0.75 before venue budgets. When groups cannot be formed, substitute according to the topology/capability policy rather than dropping the entire scene.

Lasers use **progressive_stack**, `mirrored` projector relationship, period 32 beats and active-share ceiling 0.35. Architecture uses `hold_release` at intensity 0.5 and period 32 beats. Atmosphere uses `fade_out`, multiplier 0.7 and response target 14 seconds.

Preferred entry is `expansion`, exit `layer_removal`, nominal duration 32 beats. Rare allocation: False. Jets: `off`; confetti: `off`; virtual sparks: `off`. Venue permission and physical renderer availability still decide whether these can appear.

Fallback: `afterglow`. All fallbacks are acyclic. If a required role is missing, use a compatible remaining family or this fallback; do not pretend the missing family exists.

## Profile preferences

| Profile | Preferred progression / geometry |
|---|---|
| Ambient | Nocturne → Orbit → Afterglow; long curves, restrained contrasts. |
| Melodic | Orbit/Tidal → Convergence → Bloom; flowing broad release. |
| Progressive | Long Tidal builds, Void, Bloom, deliberate Finale. |
| Hypnotic | Hypnosis and Counterpoint; stable repeated geometry with slow variation. |
| Industrial | Machine, Hammer, Void, Ignition; angular contrast and precise banks. |
| Hardstyle | Hammer with kick masks, Convergence and selected impact reveals. |
| Breakbeat | Fracture, Machine, Counterpoint; deterministic syncopated masks. |
| Cinematic | Nocturne, Tidal, Void, Finale; tension and spatial composition before tempo. |

Genre is a prior. A hardstyle breakdown can select Orbit, and a high-energy melodic drop need not select Hammer. Track-level profile and per-section character are independent.

## Context and operating configuration

Normal limits spectacle and may retain baseline visuals. Club permits gentle advanced motion without requiring a rave classification. Rave enables broader family coordination. Event expands the rare-event envelope but retains darkness, quiet scenes, accessibility and performance limits. The portable implementation does not overload Normal to mean reduced-motion or manual control; those are separate state/policy dimensions.

Calibration exposes one fixture/group and its reach envelope without automatic event bursts. Blackout is a show-output cap. Hold-pose captures a resolved pose; hold-scene continues current scene timing without reselection. Manual control is a scoped expiring lease. Auto resumes the currently valid score through a feasible transition.

## Parameter randomization

Variation may choose orbit direction, phase offset, left/right leader, approved accent, spatial spread inside a validated range or alternative compatible transition. It must not randomize unconstrained frequencies every frame. Randomized parameters are resolved per cue/group using a keyed function and stored or reproducibly evaluated. Statistical variety is subordinate to motor feasibility, group coherence and rare-event reserves.
