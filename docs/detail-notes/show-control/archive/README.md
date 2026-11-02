# Portable Show Control
## An engine-independent musical show director, from one fixture to a stadium

**Planning artifact v1.0 • 2 November 2026 • virtual game venues only**

This package generalizes the ECLIPSE discussion into a reusable architecture for an arbitrary, heterogeneous collection of moving heads, fixed lights, laser projectors, pixel surfaces, atmosphere emitters and virtual special effects. It includes the architectural proposal, mathematical specifications, editable diagrams, declarative data contracts, complete starting presets, synthetic venues, executable reference solvers and their tests.

**This is not a finished Roblox package.** The reference mathematics is executable; the full compiler, music-model ingestion, renderer, networking and operator UI remain implementation work. Read [STATUS.md](STATUS.md) before treating an example as deployable. No original game files were modified. No real track was analyzed.

## Start here

Open [index.html](index.html) in a browser for the offline navigation and rendered diagrams. Open [preview.html](preview.html) for a synthetic, deliberately simplified choreography illustration; it is not the reference compiler or a performance benchmark.

Read [the proposal and invariants](docs/00-proposal-and-invariants.md), [system architecture](docs/01-system-architecture.md), [data contracts](docs/02-contracts-and-data.md), and [venue topology and binding](docs/05-venue-topology-and-binding.md) first. Then use the topic index below. The [coverage matrix](docs/21-coverage-and-traceability.md) connects all previously discussed feature families to specifications, solvers and remaining production work.

![System architecture](diagrams/01-system.png)

## The main architectural decision

A preset describes **musical and spatial intent**, not fixture numbers. A portable `ShowScore` is compiled against a `VenueManifest` into a constrained `BoundShowPlan`. The runtime reconstructs the current state from an authoritative song clock and renders it through a single-writer engine adapter. Logical choreography survives changes in client render quality and streamed object availability.

The core knows about capabilities, coordinates, groups, trajectories, timing and policies. It does not know about ECLIPSE names, Roblox Instances, a particular palette, a fixed number of heads, or exactly two laser units. Those belong in manifests and adapters.

## Read by topic

| Topic | Document |
|---|---|
| Goals, non-goals, invariants | [00](docs/00-proposal-and-invariants.md) |
| Components, ownership, execution phases | [01](docs/01-system-architecture.md) |
| Versioned contracts, units, hashes and schemas | [02](docs/02-contracts-and-data.md) |
| Audio features, beats, sections, mood, calibration | [03](docs/03-audio-analysis.md) |
| Clocks, determinism, seeks and transient semantics | [04](docs/04-time-determinism-and-recovery.md) |
| Variable rig size, topology, grouping and assignment | [05](docs/05-venue-topology-and-binding.md) |
| Scene choice, narrative, rarity and transitions | [06](docs/06-show-planning-and-transitions.md) |
| Head inverse aim, trajectory and motor mathematics | [07](docs/07-moving-head-solvers.md) |
| Arbitrary laser projector/ray counts and patterns | [08](docs/08-laser-solvers.md) |
| Halos, LED walls, paths, surfaces and graph fields | [09](docs/09-architectural-and-pixel-fields.md) |
| Haze fields, burst schedules, confetti and sparks | [10](docs/10-atmosphere-and-special-effects.md) |
| Visual roles, channel composition and budgets | [11](docs/11-composition-budgets-and-constraints.md) |
| Operating dimensions, profiles, 16 scene definitions | [12](docs/12-presets-and-configuration.md) |
| Transport, messages, snapshots, security | [13](docs/13-networking-and-transport.md) |
| Stadium scaling, coherent detail reduction and profiling | [14](docs/14-performance-and-stadium-scaling.md) |
| Staff control, authoring and diagnostics | [15](docs/15-operator-authoring-and-observability.md) |
| Aggregate flash constraints and player comfort | [16](docs/16-accessibility-and-player-comfort.md) |
| Engine interface and ECLIPSE migration | [17](docs/17-adapters-and-eclipse-migration.md) |
| Tests, acceptance gates and validation limits | [18](docs/18-validation-and-acceptance.md) |
| Phased implementation and release gates | [19](docs/19-implementation-roadmap.md) |
| Runnable solver inventory and porting notes | [20](docs/20-reference-solvers.md) |
| Requirement-to-artifact traceability | [21](docs/21-coverage-and-traceability.md) |
| Primary references and repository provenance | [22](docs/22-sources-and-evidence.md) |
| Decisions and glossary | [23](docs/23-decisions-and-glossary.md) |
| Worked calculations and mixed-track operation | [24](docs/24-worked-examples-and-mixed-tracks.md) |

## Package contents

`diagrams/` contains ten diagrams in editable DOT and rendered SVG/PNG. `schemas/` contains eight JSON Schema contracts. `examples/` contains 16 scene presets, seven venues from zero to 4,096 logical devices, a synthetic musical timeline, a show score, command and transport examples, and explicitly illustrative quality budgets. `reference/psc/` contains the standard-library Python mathematical reference; `reference/luau/` contains interface and hashing sketches, not a tested integration. `evidence/` holds small exact source excerpts and hashes, not the original game. `validation/` records executed checks and scoped benchmark results.

The stadium example has **4,096 device records**, including **64 projectors with 2,032 logical rays** and **1,024 panels with 65,536 logical cells**. These are schema/scale examples, not a claim that every client can render every channel at full quality.

## Run the reference checks

Python 3.10 or newer is required for the reference syntax. No external package is required for the solver tests, semantic validation or benchmark.

```sh
cd reference
python -m unittest discover -s tests -v
cd ..
python tools/validate_artifact.py
python tools/benchmark_reference.py
python tools/verify_manifest.py
```

When `jsonschema` is available, the validator additionally executes Draft 2020-12 validation. Otherwise it clearly reports that schema validation was skipped while still performing its standard-library semantic checks. The bundled validation report was generated with schema validation available. Graphviz is optional and needed only to regenerate the diagram renders: `python tools/render_diagrams.py`.

`SHA256SUMS.txt` records the delivered files. Running tools intentionally changes their output reports, so verify checksums before rerunning generation/validation commands. The output is a planning and test-oracle package, not a physical laser, lighting or pyrotechnic controller.
