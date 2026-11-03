# Decision log and architectural constraints

This is the priority-ordered, consolidated product requirements record distilled from the complete discussion. `prompts/MAIN.md` and `handoff/CLAUDE_ROBLOX_IMPLEMENTATION.md` are the detailed governing specifications.

## 1. Core design and identity

- Project: **Seoul 2100 — The Convergence** (working title); fictional year 2100, Seoul, Republic of Korea.
- Program: adaptable standing-only general event stadium, large immersive 360-degree nightclub/rave and concert venue, not a sports stadium.
- A permanently installed, architecturally integrated entertainment production system is the central idea. Avoid a cheap-looking temporary festival stage assembled between towers.
- Three architecturally distinct supertall skyscrapers (conceptual heights ~800/900/1000 m) flank and frame the circular stadium and share connected podiums, plazas and pedestrian approaches.
- Reference architecture: Merdeka 118 (vertical faceting), Absolute World Towers (twist, **Mississauga, Ontario**), Shanghai Tower (flowing double skin), Shanghai World Financial Center (structural aperture), Jeddah Tower (tapered slenderness). Use as design vocabulary, not literal copies.
- Visual language: dark titanium-toned metals, smoked glazing, bronze details, pale concrete, optional natural timber in high-end interiors, fine recessed linear warmth, high-contrast cold-white live-production effects, hints of icy blue. Not cartoon-neon cyberpunk.

## 2. Definitive geometry

- Entire stadium and general admission floor: **city grade, Z=0 source meters**. Previous elevated-stadium proposals are rejected. It cannot be suspended from or balanced between supertalls.
- Stadium concept diameter ~150 m. Main general-admission floor is one flat circle without tiered sports spectator seating or end stage. Concept capacity around 10,000 standing people, not 10,000 concurrently simulated Roblox avatars.
- Central raised DJ installation: 24 m outside diameter, top +2.5 m, solid continuous chest-height/parapet around +1.2 m above its own deck, ten evenly spaced workstations at 36-degree spacing.
- **Workstations on INNER parapet wall**, facing radially outward, not external standalone tables. DJs stand inside the ring and look toward surrounding audience. Interior remains open.
- **Eight** roughly 25 m permanent floor-mounted production tower installations. Nominal restricted compound footprint 8×10 m each, with fences and controlled technical access.
- Main overhead annular rig: roughly 56 m diameter at ~32 m above GA floor. Physically supported by credible steel trusses, engineered members, maintenance structures and **six independently founded perimeter columns in the finalized scene**.
- Three independently founded supertall cores integrated at grade. Separate service basement/underground technical distribution, service corridors, stage access and protected equipment access.

## 3. Physical / safety / operations rules

- Visible continuous foundation/load paths; no unsupported speaker arrays, lighting rings, massive floating platforms or arbitrary unbraced outriggers.
- Compound and speaker mounts architecturally permanent, protected by deliberate sturdy fenced islands; no unattended public access under loose heavy equipment.
- Stadium crowd circulation includes entrance portals, perimeter circulation, multiple independent egress zones, service/public separation, sufficient open space around technical compounds, accessible routes and no buried dead ends.
- Outdoor stadium requires realistic drainage, wind effects among three supertalls, lightning and weather mitigation, outdoor-rated electronics, splash protection and wind-controlled use of fog/haze and lasers.
- Concept illustrations do not certify engineering, fire/life safety, seismic, laser or acoustic performance.

## 4. Permanent production systems

- Giant professional curved line-array loudspeakers, high-output beams, moving wash lights, strobes, lasers, dense but restrained volumetric effects, atmospheric equipment, power/control enclosures, cable trays, maintenance catwalks and equipment hoists.
- Venue-wide 360-degree audio coverage and precise radial/annular overhead fixture layout. Controllable by zones and independent fixtures, not a fixed conventional front stage.
- Modes include architectural/ambient, underground club, large-scale rave, stadium spectacle, blackout/safe idle; future extensibility to much larger/smaller event rigs.
- Real laser safety, crowd management and acoustic calculations need actual professional analyses; images and Roblox simulations are not certifications.

## 5. Visual and reconstructive artifacts

- One MAIN.md, verbatim as prefix of every numbered image prompt.
- Eleven sequential image prompts; Stage 01 fixed floor plan, Stage 11 combined board, every stage requires accepted predecessor images. Initial model image-generation workflow generated mainly collage-style overview sheets, not eleven accurate stand-alone AI drawings; keep that provenance clear.
- A single Python/Pillow programmatic builder became the primary detailed plate renderer, and then was upgraded to an authoritative parametric 3D scene feeding all sheets.
- Current source scene is stored as semantic JSON and NDJSON, plus OBJ/MTL and GLB mesh exports. All component IDs, curved portions, vertices, 3D coordinates, and metadata should survive conversion when practical.
- The source Z axis maps to Roblox vertical Y; use an explicit transform, world placement and scale chosen by the user.

## 6. Roblox implementation gate and quality requirements

- **Read-only reconnaissance before modifications**: inspect artifact, Roblox project, CLAUDE.md/AGENTS.md, Rojo, map content, existing club/event controllers, tests and performance constraints.
- **Mandatory user interview**: placement reference/coordinates, orientation, scale, world preservation/destruction permissions, nearby urban scope, tower interior depth, show functionality, platforms and performance priorities.
- **Second stop gate**: get explicit approval of integration plan before editing place.
- Do not place at `(0, 0, 0)` by default, hardcode arbitrary conversions, overwrite existing objects, or assume user wants full-scale 1000 m towers without discussion.
- Prefer deterministic/idempotent geometry builders and source ID mapping; modular Components rather than one giant uneditable MeshPart or thousands of unnecessarily tiny replicated Parts.
- Account for client/device performance, mesh reuse, streaming, collision simplification, rendering/lighting budget, and actual Studio/client validation.

## 7. Open questions by design

Not answered in this project discussion and **reserved for the Roblox placement interview**: exact existing place location, part reference, yaw, intended studs-per-metre scale, whether to compress skyscraper height, conflict with current terrain/roads/buildings, scope of interior access, target Roblox hardware and player counts, prioritization of fidelity vs effects, integration with any existing club runtime. Claude must not invent answers.
