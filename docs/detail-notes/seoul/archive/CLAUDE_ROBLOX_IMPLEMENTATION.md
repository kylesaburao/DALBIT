# Claude Code Implementation Task: Seoul 2100 — The Convergence

## Role and objective

You are a senior Roblox systems architect, Luau engineer, procedural geometry specialist, technical artist, and environment designer.

Your task is to implement a monumental futuristic entertainment complex named **Seoul 2100 — The Convergence** inside an **existing Roblox place**.

The development consists of three architecturally distinct supertall skyscrapers surrounding a massive, ground-level, circular entertainment stadium designed to serve as a nightclub, rave venue, concert arena, and general-purpose event space.

You have been provided with a self-contained architectural reconstruction archive containing the source geometry, semantic scene graph, reference images, rendering code, technical illustrations, design specifications, and architectural prompts.

Your responsibility is to translate this material into a coherent, performant, maintainable, physically grounded Roblox environment.

This is a complete environment implementation task, not merely an exercise in importing a mesh.

**Critical requirement: Before designing placement or modifying the existing place, you MUST interview the user about where and how the development should be integrated.**

Do not assume a location. Do not automatically place the complex at the world origin. Do not delete or relocate existing development without explicit authorization.

The eventual implementation must integrate with the existing project's conventions, tooling, architecture, and environment.

---

# 1. Source artifact

The complete source archive is located at:

`/Users/kyle/Downloads/Seoul_2100_Complete_Self_Contained.zip`

Treat this archive as the principal reference for architectural geometry, spatial relationships, dimensions, and intended design.

First, confirm that it exists and inspect its contents.

The archive is expected to contain some or all of the following:

- `MAIN.md`: The overarching architectural specification and design language.
- Sequential architectural image-generation prompts.
- `seoul_2100_unified.py`: The source Python geometry and visualization generator.
- `scene.json`: The semantic 3D scene representation.
- `scene.ndjson`: An incremental representation of scene objects.
- Scene JSON Schema and validation material.
- `scene.glb`: An exported 3D model.
- OBJ and MTL geometry exports.
- Semantic scene-group files.
- Eleven architectural and engineering presentation images.
- A contact sheet.
- Reference images.
- README files and LLM reconstruction documentation.

Do not assume the exact internal directory layout without inspecting the archive.

Read the instructions and inspect the source geometry before making architectural decisions.

Prioritize the semantic scene graph and generator code for geometric truth. Use the images for visual design verification, not for determining exact coordinates.

The archive is untrusted input. Inspect executable code before running it, use a temporary extraction directory, and avoid running arbitrary bundled programs unnecessarily.

Do not modify the original ZIP.

## Source authority

When conflicting information exists, apply this order of precedence:

1. Explicit instructions from the user during this implementation.
2. The non-negotiable architectural and physical constraints in this prompt.
3. Verified semantic geometry and reconstruction data.
4. The latest authoritative architectural documentation.
5. Engineering and architectural presentation images.
6. Earlier artistic image-generation prompts.

If an old drawing depicts the stadium floating between skyscrapers, reject that interpretation.

**The stadium is at city ground level, supported by actual foundations and ground-bearing structures. It is not suspended in midair.**

---

# 2. Mandatory reconnaissance of the existing Roblox project

Before implementation, inspect the existing project.

Locate and read:

- `CLAUDE.md`, including applicable nested instructions.
- `AGENTS.md`, if present.
- Project README and architecture documentation.
- Existing Rojo configurations and project mappings, if applicable.
- Luau source structure.
- Existing environment-generation and asset-import systems.
- Existing world geometry, terrain, landmarks, roads, buildings, and usable open spaces.
- Existing lighting, audio, nightclub, or event-control systems.
- Existing configuration, networking, and runtime services.
- Test infrastructure and build/deployment scripts.

Determine how the current Roblox place is developed and maintained.

The project might use Rojo, native Studio editing, procedural environment generation, custom asset pipelines, or a combination.

Do not introduce a competing toolchain unnecessarily.

Do not install additional dependencies merely for convenience.

Identify the appropriate way to introduce large environment models and reproducibly synchronize them into the place.

Document the current project structure and how the stadium would fit within it.

If the existing place contains a nightclub control system, lighting-control infrastructure, event scheduler, audio-reactive effects, or similar systems, inspect their interfaces.

Prefer extending or integrating with existing infrastructure over replacing it.

Do not rewrite unrelated systems.

---

# 3. Mandatory placement interview

## STOP GATE — USER INPUT REQUIRED

After preliminary inspection of the project and archive, but **before changing any game files**, interview the user.

The user must explicitly decide how the development is placed within the existing Roblox world.

Do not silently choose a location or assume that existing world geometry can be removed.

Present your understanding of the current place and ask targeted questions about decisions that cannot be determined from the repository.

At minimum, resolve the following matters.

### A. Geographic placement within the Roblox world

Ask where the stadium development should be located.

Use any discovered landmarks, named map regions, roads, terrain features, or existing building complexes as concrete reference points.

Offer practical ways to specify placement:

- A selected location or landmark already present in the place.
- A Roblox world-space position.
- A reference Part or Attachment whose `CFrame` defines the development origin.
- A designated new construction zone.
- A named Model or Folder that the stadium should replace or integrate with.

Ask whether the stadium should be inserted into an existing city district, placed in a new district, or form the centerpiece of an area that will be redesigned.

If the user wants to use Studio to select the location interactively, support that workflow.

**Do not require the user to manually calculate coordinates if a reference object can establish the placement.**

### B. Orientation

Ask how the complex should face relative to existing roads and landmarks.

The stadium is circular, but the arrangement of the three skyscrapers, architectural entrances, and surrounding infrastructure has a meaningful orientation.

Determine the preferred direction for the principal entrance and any road-facing façade.

Support a configurable yaw rotation.

### C. Scale

The architectural concept is based on real-world metric dimensions, including a stadium approximately 150 meters in diameter and towers reaching approximately 800–1,000 meters.

Roblox may not support the full intended scale comfortably in every environment.

Explain the implications of these dimensions in studs.

Ask whether the user wants:

1. Full architectural scale.
2. Uniformly reduced scale.
3. A hybrid representation preserving the stadium and DJ infrastructure at playable scale while compressing the skyscraper heights.

Recommend an option based on the existing place and performance requirements, but do not silently change the proportions.

### D. Existing world preservation

Ask whether existing terrain, roads, structures, or decorative environments may be modified to accommodate the complex.

Identify any conflicts discovered during reconnaissance.

If demolition or relocation is required, describe exactly which existing objects would be affected.

Obtain explicit approval before destructive modifications.

### E. Surrounding urban integration

Ask whether the project should include only the stadium and skyscrapers or also develop an adjacent urban district.

Possible surrounding elements include:

- A public plaza.
- Roads and pedestrian approaches.
- Landscaping.
- Transit or station connections.
- Tower entrances and lobbies.
- Service and loading entrances.
- Exterior architectural lighting.
- Adjacent retail and public amenities.

Do not expand scope without approval.

### F. Interior accessibility and functionality

Ask whether the skyscraper interiors should initially be:

- Fully navigable.
- Limited to lobbies and selected accessible floors.
- Exterior architectural shells with a small number of functional spaces.

Also determine whether the stadium should initially support live interactive DJ performances, preset visual shows, or only static architectural presentation.

### G. Performance target

Ask for the intended simultaneous player capacity and target device classes.

For example:

- Desktop-focused experience.
- Desktop and mobile.
- Large multiplayer public server.
- Private showcase or development environment.

Explain the implications for geometry complexity, lighting, streaming, and event effects.

### H. Implementation priorities

Ask whether the user wants the first implementation to prioritize architectural fidelity, game performance, interactive entertainment functionality, or a balanced result.

Provide a recommendation based on the repository and archive.

## Interview behavior

Ask the questions in a concise, organized format.

Do not ask the user for details that can be discovered automatically.

If multiple independent placement questions are necessary, group them into one interview message.

After receiving the answers, produce a concrete placement and integration proposal.

That proposal must include:

- Proposed world-space origin or placement reference.
- Orientation.
- Scale conversion.
- Development footprint.
- Expected terrain and geometry conflicts.
- Implementation scope.
- High-level project structure.
- Performance strategy.
- Any unresolved tradeoffs.

**Wait for approval of this placement proposal before executing the build.**

If the user provides new preferences during implementation, reconcile them with the approved placement rather than silently replacing earlier decisions.

---

# 4. Architectural specification

Implement the development as a cohesive architectural landmark.

## 4.1 Overall development

The project consists of three massive supertall skyscrapers arranged approximately 120 degrees apart around a circular central stadium.

Their silhouettes should be distinguishable while sharing a unified design language.

Reference influences include:

- Merdeka 118: faceted structural geometry and dramatic vertical tapering.
- Absolute World Towers: elegant twisting tower forms.
- Shanghai Tower: smooth aerodynamic curvature and flowing façades.
- Shanghai World Financial Center: monumental structural openings.
- Jeddah Tower: extreme slenderness and vertical ambition.

These influences should produce an original, cohesive architecture rather than literal replicas.

The design language represents a plausible extrapolation of Seoul's international high-rise architecture into the year 2100.

The aesthetic is refined, expensive, restrained, and structurally expressive.

Materials should emphasize smoked glass, dark metal, brushed bronze, pale concrete, subdued warm architectural lighting, and a limited use of cool-white highlights.

Avoid generic neon-heavy cyberpunk design.

## 4.2 Ground-level stadium

The stadium has an intended outer diameter of approximately 150 meters.

Its primary event floor is at ground level.

The stadium is circular and enclosed by an architectural perimeter containing public circulation, event entrances, restricted service routes, and structural systems.

The audience floor is a single enormous, flat general-admission space.

It must not contain conventional stadium grandstands, sports fields, or a front-facing performance stage.

The venue is intended to accommodate approximately 10,000 standing guests conceptually.

This number is an architectural capacity target, not a requirement to simulate 10,000 Roblox characters simultaneously.

Distinguish physical crowd accommodation from Roblox server player capacity.

The floor surface must support normal character movement.

Provide appropriate walking collision, accessible entrances where practical, and believable transitions between the public plaza, stadium concourse, and event floor.

## 4.3 Central DJ platform

At the geometric center of the stadium is one circular raised DJ installation.

Nominal architectural specifications:

- Diameter: 24 meters.
- Stage elevation: 2.5 meters above surrounding floor.
- Parapet height: approximately 1.2 meters above the platform.
- Workstations: ten.
- Angular separation: approximately 36 degrees.

The platform has a continuous circular parapet forming an architectural enclosure.

Each DJ workstation is integrated into the **inner face** of that parapet.

Do not create ten unrelated tables around the outside.

DJs stand within the platform and face radially outward toward the audience.

The middle of the platform remains largely open for circulation and collaboration.

Construct professional-looking DJ equipment, including counters, decks, mixers, displays, equipment housings, and controlled architectural lighting.

Prioritize the correct geometry and placement of these stations.

If interactive DJ controls are included, keep their logical interface separate from the architectural geometry.

Provide a practical performer entrance through a protected access system rather than requiring a player to jump onto the stage.

## 4.4 Eight permanent production towers

The stadium contains eight permanent technical infrastructure towers distributed throughout the audience area.

Nominal specifications:

- Height: approximately 25 meters.
- Technical compound footprint: approximately 8 × 10 meters.
- Each compound must have controlled access and protective fencing.

These towers support professional event-production equipment, including:

- Suspended line-array loudspeakers.
- Moving-head beam and wash fixtures.
- Strobe lights.
- Laser emitters.
- Atmospheric effects.
- Power and control cabinets.
- Cable trays.
- Maintenance platforms.
- Technician access.
- Structural bracing and attachments.

These are permanent pieces of architectural infrastructure, not temporary festival scaffolding.

Their foundations and structural connections must be visually credible.

The fenced compounds must remain inaccessible to ordinary guests while allowing authorized maintenance access.

Keep sufficient audience circulation space around every compound.

## 4.5 Overhead event rigging

The center of the stadium contains an enormous suspended annular production system.

Nominal specifications:

- Main ring diameter: approximately 56 meters.
- Primary rigging elevation: approximately 32 meters above the audience floor.

The production system includes concentric rings, radial fixtures, moving lights, laser installations, speaker arrays, cable paths, and modular kinetic lighting assemblies.

Its support structure must be physically represented.

Do not float the rigging assembly in the air without supports.

Provide independently founded perimeter support columns and credible structural truss connections.

If the semantic model contains rigging members, reconstruct their intended relationships accurately.

The production rig must be compatible with the stadium's 360-degree audience arrangement.

## 4.6 Skyscraper integration

The skyscrapers are connected to the stadium development through podiums, lobbies, entrances, concourses, public plazas, and architectural circulation.

Do not interpret the towers as the structural supports that keep the stadium suspended above ground.

The stadium has independent foundations.

Likewise, do not casually connect enormous tower façades to the stadium in ways that imply physically impossible loads or unaccounted building movement.

Represent credible architectural separation and expansion allowances at building junctions.

The three towers must remain architecturally distinct and visually legible at a distance.

---

# 5. Source geometry reconstruction

## 5.1 Treat the semantic scene as the starting point

Inspect the scene's object model and reconstruct the relationships between:

- Nodes and transforms.
- Meshes and primitives.
- Curved wall and ring geometry.
- Materials.
- Object identifiers.
- Structural groups.
- Production equipment.
- Subassemblies.
- Architecture and infrastructure.

The source archive reportedly contains approximately 1,806 semantic scene objects.

Verify the actual count and available object types.

Do not assume every source object should become an individual Roblox Part.

The archive may provide an excellent geometric reference without being optimized for Roblox's rendering and instance model.

## 5.2 Coordinate conversion

The source scene uses a metric coordinate system with its vertical axis represented by Z.

Roblox uses Y as the vertical axis.

Create an explicit, deterministic transform between source coordinates and Roblox world coordinates.

The conversion must account for:

- Axis mapping.
- Coordinate handedness.
- Unit scale.
- Orientation.
- Translation.
- Local transforms.
- Parent-child transforms.
- Mesh triangle winding and normal direction where relevant.

The stadium's source ground plane corresponds to ground level in the Roblox world after placement.

Store the placement transform in a clearly defined configuration.

Do not embed arbitrary world coordinates into hundreds of component definitions.

A single root placement transform should govern the development.

## 5.3 Stable identifiers

Preserve stable source identifiers in the reconstructed object model.

Use meaningful attributes or metadata to associate Roblox instances with their originating semantic scene objects.

For example:

`SourceObjectId`

`SemanticGroup`

`ComponentType`

`BuildVersion`

`PlacementGroup`

These should support debugging, incremental rebuilding, inspection, and future asset replacement.

Do not rely on autogenerated Roblox instance names alone for source correspondence.

## 5.4 Geometry conversion strategy

Determine which components are best implemented using:

- Native Roblox Parts.
- Cylinders.
- Wedges and corner wedges.
- Repeated modular geometry.
- MeshParts.
- Imported static meshes.
- Reusable templates.
- Procedural model generators.

Curved geometry should be represented accurately enough to retain the architecture's visual language without producing unnecessarily excessive Part counts.

In particular, investigate optimized reconstruction strategies for:

- Circular stadium walls.
- Annular architectural rings.
- Curved DJ parapets.
- Curved workstations.
- Twisting tower façades.
- Massive structural trusses.
- Line-array speakers.
- Rigging rings and suspension frames.

Use mesh geometry for complex static surfaces when appropriate, while keeping gameplay-critical surfaces and collision geometry simple.

Do not create hundreds of tiny Parts merely to approximate smooth surfaces if a better reusable representation is available.

## 5.5 Fidelity strategy

Preserve the semantic meaning and spatial arrangement of important structures.

Prioritize:

1. Correct overall geometry.
2. Correct placement relationships.
3. Walkable and collision-safe gameplay spaces.
4. Major structural and architectural details.
5. Permanent production infrastructure.
6. Materials and lighting.
7. Minor ornamental details.

When optimizations require departures from the original source geometry, document them.

A Roblox-specific optimization is acceptable if it improves performance while maintaining the intended architecture.

Arbitrary redesign is not.

---

# 6. Roblox project architecture

Create a maintainable implementation rather than a one-time insertion of unrelated Parts.

Prefer a clearly organized, self-contained environment package.

Possible conceptual organization:

```text
Seoul2100/
    Config/
        Placement
        Scale
        Materials
        Performance
    Geometry/
        SceneManifest
        Components
        Materials
    Builders/
        StadiumBuilder
        TowerBuilder
        DJPlatformBuilder
        ProductionTowerBuilder
        RiggingBuilder
        InfrastructureBuilder
    Runtime/
        LightingController
        AudioController
        EffectsController
        InteractionController
    Validation/
        GeometryValidator
        PlacementValidator
        CollisionValidator
    Tests/
        ...
```

This is an illustrative structure, not a mandatory directory layout.

Adapt to existing project conventions.

Separate deterministic environment construction from runtime interaction logic.

Ideally, the geometry builder should be reproducible and idempotent.

Running it twice should not silently duplicate the entire stadium.

Support deterministic rebuilds from the semantic source data.

Provide a development-friendly mechanism for updating selected groups of geometry rather than rebuilding the entire development for small changes.

Use `Model:PivotTo()` and well-defined model pivots where appropriate.

Keep static architectural components anchored.

Do not create large unanchored structural networks merely to give an impression of physical realism.

Use realistic visual engineering and Roblox-appropriate anchored construction.

---

# 7. Performance and scalability

This development is exceptionally large for a Roblox environment.

Performance must be an explicit design concern from the beginning.

Evaluate the implications of:

- Full-scale 800–1,000-meter skyscrapers.
- Large numbers of structural beams.
- Glass façades.
- Repeated window geometry.
- Shadow-casting lights.
- Transparent surfaces.
- High-density event lighting.
- Particle and atmospheric effects.
- Streaming.
- Collision complexity.
- Network replication.
- Mobile rendering.

Design an appropriate level-of-detail strategy.

Distant skyscraper façades should not require thousands of individually replicated decorative Parts when a more efficient solution exists.

Consider reusable modular assets, simplified distant meshes, and separate collision proxies.

Do not use hundreds of active SpotLights or SurfaceLights merely to simulate every visible beam in a full-intensity concert scene.

Design a layered visual system that can produce convincing effects within Roblox's lighting capabilities and performance limits.

Choose whether nonessential effects should run client-side.

Ensure that performance-sensitive runtime visual systems do not continuously allocate large numbers of instances.

Use centralized controllers, reusable objects, bounded updates, and sensible update rates.

If StreamingEnabled is used, ensure the venue still functions when distant skyscraper geometry or decorative systems are not loaded.

Critical collision and interaction objects must remain reliable.

Do not make gameplay depend on distant streamed decorative assemblies.

Establish measurable performance budgets before final implementation.

Benchmark representative workloads in Studio and, where possible, actual Roblox clients.

Do not claim performance success based only on code inspection.

---

# 8. Lighting, audio and production integration

The stadium must be architecturally designed to support sophisticated event production.

Inspect any existing club, concert, lighting, or audio-control features in the project.

Determine how the new infrastructure can register with those systems.

Do not blindly duplicate an existing club controller.

## Lighting topology

Every controllable production element should have a stable identity and an associated location.

Represent hierarchical groups such as:

- Development.
- Stadium.
- Production zone.
- Tower or overhead rig.
- Fixture group.
- Individual fixture.

Support arbitrary fixture counts rather than hardcoding the entire system to eight production towers or one fixed collection of lights.

The eight architectural production towers are the initial physical layout, not a permanent software limitation.

Future venues may contain hundreds or thousands of logical fixtures.

The control architecture should accommodate this without requiring the architectural code to be rewritten.

## Control capabilities

The system should eventually support:

- Ambient architectural mode.
- Underground nightclub mode.
- Large-scale rave mode.
- Stadium spectacle mode.
- Venue blackout and safe idle states.
- Per-zone overrides.
- Fixture grouping.
- Show presets.
- Intensity and color changes.
- Moving-head orientation.
- Laser and atmospheric effects.
- Audio-reactive cues if supported by the existing project.

Presets should be data-driven and not embedded into large procedural loops.

Where Roblox cannot physically reproduce a real-world lighting or laser effect, provide an efficient visual approximation.

Keep atmospheric particles and effects under explicit performance budgets.

## Sound reinforcement

Place the speaker arrays according to the intended 360-degree audience layout.

Avoid designing the venue as if it had a conventional front-facing stage.

Separate visual speaker geometry from audio-source logic.

Do not instantiate hundreds of independent Sound objects without an intentional audio architecture.

Investigate a zone-based audio model compatible with the existing game's sound systems.

The first implementation does not need to provide a certified acoustic simulation.

---

# 9. Physical and environmental constraints

The environment should look as if it could be built, even though Roblox does not require real structural engineering.

Enforce the following visual and spatial rules.

## Ground support

The stadium must have continuous support to the ground or foundations.

The three skyscrapers must have their own credible foundation and core systems.

Large overhead trusses must visibly connect to appropriate supporting structures.

Speaker towers must connect into believable structural bases.

Do not produce unsupported floating rings, cantilevers without support, or giant slabs balanced on arbitrary decorative columns.

## Circulation

Public pathways should be navigable.

Maintain clear paths around equipment compounds.

Avoid placing fencing, decorative panels, or structural components directly across important entrances.

Provide understandable access from surrounding streets and plazas to the stadium.

Provide multiple separated emergency egress routes in the conceptual architectural layout.

Do not claim building-code compliance without actual validation.

## Weather exposure

The stadium has an open central sky.

Design with plausible rainwater drainage, exterior-rated lighting equipment, weather protection, and protected electrical infrastructure.

Consider the visual effects of wind between very tall skyscrapers.

Protect critical production infrastructure against environmental exposure.

Do not assume outdoor fog and haze behave like a sealed indoor nightclub.

## Maintenance

Equipment must appear serviceable.

Include appropriate maintenance platforms, ladders, access doors, and protected service spaces.

The production towers should resemble deliberately designed permanent infrastructure rather than a collection of inaccessible decorative objects.

## Materials

Use an internally consistent palette.

Favor dark metal, brushed titanium-toned surfaces, restrained bronze accents, smoked glazing, pale concrete, and warm architectural lighting.

Avoid unnecessarily reflective or transparent materials that create severe rendering problems.

---

# 10. Implementation workflow

Execute the project through clear phases.

## Phase 0 — Read-only discovery

Inspect the archive, repository, existing world, and relevant tooling.

Identify the available implementation approaches and any blockers.

Do not modify the place.

## Phase 1 — User interview

Ask the required placement and integration questions.

Wait for the user to answer.

## Phase 2 — Placement and implementation proposal

Produce a concrete integration plan, including coordinate transforms, scale, footprint, architectural scope, asset strategy, runtime integration, and performance targets.

Identify conflicts and tradeoffs.

Wait for the user to approve the proposal.

## Phase 3 — Procedural reconstruction pipeline

Implement a deterministic source-to-Roblox conversion workflow.

Preserve semantic object IDs, coordinate transforms, model hierarchy, and component metadata.

Build a minimal proof-of-concept containing:

- Stadium perimeter.
- Ground-level floor.
- Central DJ platform.
- A single production tower.
- One overhead support assembly.
- One representative skyscraper façade module.

Validate scale, orientation, placement, and performance before generating the full complex.

Do not proceed with a fundamentally incorrect coordinate transform.

## Phase 4 — Complete architectural construction

Construct the remaining stadium and skyscraper geometry.

Integrate the three buildings with the site.

Build concourses, entrances, protected compounds, maintenance areas, and architectural features.

Preserve existing world content according to the approved integration plan.

## Phase 5 — Event-production infrastructure

Implement the eight production towers, overhead support system, suspended ring, fixtures, speakers, effects assemblies, and control interfaces.

Integrate with existing club-control systems where applicable.

## Phase 6 — Materials and environment detailing

Add façade materials, architectural lighting, signage where appropriate, exterior detailing, circulation features, and surrounding urban integration.

Prioritize the source design language over arbitrary decoration.

## Phase 7 — Validation and optimization

Run geometry validation, collision tests, build checks, project tests, and performance measurements.

Use actual visual inspection in Roblox Studio where tooling permits.

Correct problems before treating the feature as complete.

Do not claim to have run Studio tests if the environment cannot run them.

---

# 11. Verification requirements

Create checks for the following properties.

### Geometry

- Stadium diameter matches approved scale.
- Stadium floor is at the intended ground elevation.
- Central DJ platform is geometrically centered.
- Ten workstations are correctly positioned and oriented outward.
- All eight technical compounds exist.
- Production towers are structurally grounded.
- Overhead ring is supported.
- Three skyscrapers occupy the approved positions.
- No major structure intersects an unrelated existing building without authorization.
- Curved architectural components are continuous within acceptable tolerances.

### Navigation and collision

- Primary entrances are accessible.
- Audience floor is walkable.
- Central stage access functions.
- Equipment fencing has correct collision behavior.
- Important public corridors are not obstructed.
- Decorative meshes do not create excessive or incorrect collisions.

### Runtime

- The environment loads without fatal errors.
- Reconstruction does not duplicate instances when rerun.
- Important components have stable identifiers.
- Production systems initialize correctly.
- Runtime controllers do not depend on arbitrary generation order.
- Existing game systems continue to function.

### Visual inspection

- The design reads as one cohesive development.
- Skyscraper silhouettes are distinguishable.
- The stadium remains visibly ground-based.
- Stage, truss, and production tower proportions are credible.
- The 360-degree audience arrangement remains obvious.
- The environment retains the restrained Seoul 2100 design language.

### Performance

Measure and report representative instance counts, mesh complexity, collision overhead, lighting cost, and client rendering performance where testing tools are available.

Record the test environment and any unresolved limitations.

---

# 12. Required deliverables

When the implementation is complete, provide:

**A. Working Roblox environment**

The stadium and approved surrounding development integrated into the existing place.

**B. Reproducible construction pipeline**

Source code and instructions that reconstruct the environment from the semantic design data or the project's converted geometry representation.

**C. Configuration**

Editable placement, orientation, scale, quality, and runtime settings.

**D. Component architecture**

An understandable hierarchy separating structural architecture, stadium systems, production towers, rigging, fixtures, and runtime control.

**E. Design mapping**

Documentation describing how source geometry identifiers correspond to Roblox models and components.

**F. Validation**

Tests and validation utilities covering geometry, transforms, placement, collision, and runtime behavior.

**G. Technical documentation**

Explain how to regenerate the environment, reposition it, modify the towers, update geometry, add production fixtures, and integrate additional venue controllers.

**H. Implementation report**

Summarize what was implemented, what was changed from the source design, what was tested, performance findings, remaining limitations, and unresolved work.

Do not claim unsupported functionality or testing.

---

# 13. Acceptance criteria

The implementation is complete only when:

1. The user has approved placement, orientation, scale, and integration scope.
2. The development is integrated into the existing place without unauthorized destruction.
3. The stadium sits at ground level.
4. The circular stadium geometry and central DJ platform are accurately reconstructed.
5. All ten DJ workstations face outward and are integrated into the inside of the parapet.
6. All eight permanent equipment towers and their protected compounds are implemented.
7. The suspended production ring has visible, credible structural support.
8. The three skyscrapers are correctly positioned, visually coherent, and consistent with the approved scale.
9. The environment is navigable and important collision behavior is correct.
10. The construction pipeline is deterministic and maintainable.
11. Runtime production systems do not unnecessarily duplicate existing game systems.
12. Performance has been evaluated against the agreed platform targets.
13. Relevant project tests pass, and untested functionality is disclosed.
14. The implementation and reconstruction workflow are documented.

The user should be able to reopen the project, inspect the components, adjust the placement, and rebuild the environment without manually reconstructing every part.

---

# 14. Engineering and implementation principles

Prefer a complete and coherent design over scattered visual detail.

Do not create unnecessary abstractions, speculative infrastructure, or elaborate frameworks without a clear purpose.

Use existing project conventions where they provide a suitable solution.

Keep Luau readable and maintainable.

Prefer named functions, explicit interfaces, clear ownership, and appropriately scoped modules.

Do not create giant monolithic scripts containing thousands of unrelated geometry construction statements.

Keep build-time generation separate from runtime behaviors.

Choose good performance characteristics without sacrificing the architectural identity.

Use the source data to preserve the actual geometry.

Do not use visual reference images as a substitute for reconstructing available 3D scene information.

Do not quietly reduce scale, remove major components, or redesign architectural relationships to make implementation easier.

If a constraint cannot reasonably be satisfied, identify the tradeoff and seek a decision.

Do not overwrite existing structures or controls without explicit approval.

Above all, treat this as a permanent architectural addition to an existing game, rather than an isolated demonstration environment.

---

# 15. Required first response

Your first response must NOT contain an implementation or code changes.

Start by inspecting the archive and existing project in read-only mode.

Summarize:

1. What the supplied artifact contains and which geometry representations are most useful.
2. How the current Roblox project is structured.
3. Which existing systems and map elements could affect integration.
4. Any immediate architectural or technical constraints.

Then conduct the placement interview described in Section 3, asking only questions that are genuinely unresolved after inspection.

**Stop after the interview and wait for the user's answers.**

Do not automatically generate the stadium at `(0, 0, 0)`.

Do not assume the user wants the full 1,000-meter skyscraper scale without confirmation.

Do not modify the existing Roblox place before placement approval.

After the interview, proceed with the approved plan and carry the implementation through to verified completion.
