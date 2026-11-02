# Portable Show Control: architectural proposal

Status: version 0.1 planning baseline, 2026-11-02. This describes virtual effects in video games. It is not a real venue controller, laser scanner driver, pyrotechnic system, or physical safety system.

## Decision

Build a reusable **show compiler and evaluator**, not a larger copy of the ECLIPSE rig script. Music analysis produces an engine-neutral musical score. Artistic profiles produce a venue-neutral show score. A venue compiler resolves that score into stable fixture assignments and constrained trajectories. A small runtime evaluates the compiled result at an authoritative song timestamp. Engine adapters render the result and enforce local accessibility and performance policies.

A preset says “opposed groups answer on consecutive beats while a perimeter wave rotates over eight bars,” not “flash fixtures 1 and 5.” It can bind to 2, 7, 12, 128 or thousands of heterogeneous elements. A scene may degrade to one suitable element or to no output when capabilities are absent. There is no promise of unlimited hardware capacity: *logical cardinality* is independent of a client's *rendered cardinality*.

## Scope carried forward

Music: MP3/PCM ingestion, repeatable DSP, beats/downbeats/meters/phrases, sections, band energy, onsets, dynamics, source separation as an option, mood/valence/arousal/tension, confidence, source identity, playback alignment and manual corrections.

Choreography: moving-head groups, mirror pairing, alternating banks, chases, fans, orbit/ellipse/eight/wave/braids/polygons, spatial target assignment, speed/acceleration/jerk constraints, dark travel, transition lookahead, laser arrays and independent projectors, halo/architectural pixels, persistent haze, jets, confetti and virtual spark fountains.

Direction: all previously named scene presets and creative profiles, primary/support/ambient/impact roles, counterpoint, rarity, budgets, scene history, deterministic variation, palette identity and negative space. Event context is not a command to maximize every effect.

Operations: authoritative playback, multiple venues, synchronized clients, pauses/seeks/loops/restarts/late joins, streaming, staff leases, permissions, fallbacks, reduced flash/motion/shake, quality tiers, pooling, telemetry, authoring, testing, migration and rollback. NPCs, DJs, dances, glowsticks and camera effects are independent consumers of semantic events, not owners of lighting.

## Non-negotiable invariants

| ID | Invariant |
|---|---|
| I01 | No fixed fixture count, laser-projector count, ray count, ring count, or stage layout in core logic. |
| I02 | Logical fixture IDs, topology coordinates and assignments come from a versioned manifest, not currently loaded Instances. |
| I03 | Every output channel has one final writer; contributing layers never independently mutate the same engine property. |
| I04 | Musical beats remain musical beats. Flash-rate policy changes effect subdivision, never BPM or downbeat numbering. |
| I05 | Scene decisions are compiled or checkpointed; joining at minute three cannot create a different scene history. |
| I06 | A seek evaluates persistent state but does not blindly replay old one-shot events. |
| I07 | Hard geometric limits, local accessibility and rendering constraints cannot be overridden by staff spectacle commands. |
| I08 | Unknown mood remains unknown. Missing confidence is not manufactured certainty. Silence stays dark/calm, not percentile-normalized into a climax. |
| I09 | A plan is identified by analysis, venue, preset-library and compiler versions plus a seed. |
| I10 | Rendering degradation changes representation, not logical fixture identity or group phase. |
| I11 | Runtime work is bounded by visible/active output and configured budgets; no all-pairs matching or ML inference in a render callback. |
| I12 | Unsupported or infeasible actions have explicit downgrade or rejection outcomes, never silent target clamping. |

## Architecture boundaries

The portable specification has no dependency on Roblox Instances, ECLIPSE names, Kit, global Lighting or a particular music provider. A Roblox Luau implementation is the first intended runtime. Python in this archive is an executable mathematical reference and testing oracle, not a requirement to run Python inside the game. Other engines implement the same manifest, transport and output contracts.

Keep the first release modest: known static rigs, published audio analyses, offline plan compilation, local rendering and a few complete scenes. Dynamic rigs, live-audio interpretation, constrained optimization for continuously moving boundaries and cross-server live events are explicitly staged extensions. Their contracts are specified so the first release does not preclude them.

## What is delivered versus proposed

Delivered: architectural documents, editable/rendered diagrams, JSON Schemas and synthetic configurations, tested Python reference algorithms, a local illustrative preview, source-evidence notes and implementation/acceptance plans.

Not delivered: a deployed Roblox package, a trained/validated mood model, a production MP3 decoding pipeline, measured stadium GPU capacity, a complete frame-by-frame photometric accessibility validator, or a certified optimal trajectory optimizer. See `../STATUS.md` and `20-reference-solvers.md` for exact boundaries. This distinction prevents the planning artifact from being mistaken for a completed engine.
