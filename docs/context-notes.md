# Context notes (phase 5a, BA1)

Working notes for phase 5a (the skyline, Dalbit's own tower, the air taxis), kept
outside the shared docs while phase 4 runs. They merge into README, DECISIONS,
SESSION-LOG, TOOLING, HANDOFF and ROADMAP after phase 4 is committed, when the
director says so.

## Sources

- Brief: `docs/prompts/06-context.md` (commit dc8db47).
- Plan values for the context: `studio/context/context_plan.py` (prints the
  checks, draws `docs/context-captures/plan/context-plan-v1.png`). It reads
  building values from `studio/build/Plan.luau`.

## Measurements

- **Haze** (2026-10-28, camera-only captures `docs/context-captures/00a`–`00d`,
  looking north at the plate centre, world (120, 40, -120)): under the frozen
  Atmosphere, massing reads at about half contrast at 280 studs from the
  façade, is a faint ghost at 680, and is nearly gone at 1,380. At
  ~1,250 studs slant from 1,000 up it is just as faint, so the haze barely
  thins with altitude. The fog colour is grey-teal.
- **Sun**: `Lighting:GetSunDirection()` = (-0.966, 0.089, 0.242), i.e. plan
  bearing 256° (14° south of west), 5.1° up.
- **Streaming**: `Workspace.StreamingEnabled` is true. execute_luau can't read
  the other streaming properties.
- Place README equals `studio/Workspace.README.lua` (40403 bytes, checksum
  539309296). `Workspace.Dalbit.Building` snapshot: count 5552, checksum
  164796100 (the phase 3 baseline).

## Session log

- 2026-10-28: the director assigned phase 5a. I read the brief, HANDOFF,
  ROADMAP and the README in full, then measured the haze (camera only, with
  BA2's OK). The user chose a transient test write (the director relayed it; I
  confirmed it with the user myself). I wrote `context_plan.py` with checks
  and a sketch, and built the test pieces unparented (49 parts).
- 2026-10-28: transient test write (user's yes, BA2's OK). Workspace.DalbitContext
  held a test tower at plan (420, -470) and two parked taxis, then was destroyed;
  `Workspace.Dalbit.Building` snapshot unchanged (5552 / 164796100). Mid-test,
  the user said: "Please add more detail. This is too low poly." The low-poly
  tower (49 parts, captures 01–03) was replaced by a detailed one (499 parts,
  captures 04–07).

## Test results

- **Window glow**: continuous Neon stripes read as neon at 190,140,90 and bloom
  at 240,180,110. Kit.Glow (128,106,82) behind mullion fins, as panels of random
  length on about 22% of floors, reads as lit windows at 450–600 studs (capture
  04). So no new glow finish is needed; Kit.Glow is reused.
- **Tower glass**: Glass 74,76,78, Reflectance 0.15, opaque, reads as dark
  curtain wall (a new finish, proposed as Context.Finish.TowerGlass).
- **Slab edges**: Concrete 176,170,160 (proposed Context.Finish.SlabEdge) reads
  as a floor grid. Kit.Palette.Concrete may do; to be checked in the build.
- **Taxi** 24 × 7 capsule: a readable pill at 330–600 studs (captures 03, 04, 06).
  The user wants more detail, so it grows to about 20 parts.
- **Junction trees** at that size don't read from 450+. Use bigger canopies, or
  rely on lawn colour and the columns.

## Section 5 proposal (sent to the director 2026-10-28)

Numbers come from `studio/context/context_plan.py` (checks PASS). Sketch:
`docs/context-captures/plan/context-plan-v1.png`.

1. **Scale and layout.** Scale is inferred, since the README states none: R15
   ≈ 5.5 studs ≈ 1.65 m, so 1 stud ≈ 0.3 m. Check: the 240 plate is 72 m and
   the 20-stud floor is 6 m; the junction at 600 m puts the unseen ground at
   z −2000, and every tower rises from there. The haze sets the ring: about
   300–1,000 studs from the façade.
   - Recommended: 11 towers. Six near (gap to the plate 300–520): NW, the
     NE-a/b twins (100 apart) with sky bridges, E, SE, SW.
     Three mid (630–790): ESE, WNW, WSW. Two far ghosts (880–1,010) centred on
     the portal axes, N and S. Tops +900 to +2,400 above the datum.
   - The near towers flank both portal axes, with the far ghost framed between
     them. E sits centred in the east wing's view.
   - A sun corridor at bearing 256° (5° up) stays clear, so the low sun keeps
     grazing the south façade and sets in a gap from the west glass.
   - Alternatives: fewer, bigger near towers (more drama, more blocked view);
     or everything at mid/far (calmer, but mostly haze).
2. **Massing kit.** Rec, near tier, as in test capture 04:
   - dark glass mass;
   - bronze mullion fins every 16;
   - a concrete slab edge every floor (20);
   - Kit.Glow window panels on about 22% of floors;
   - junction floors (decks with a brass line, 8 columns, inset glass, lawn
     and trees);
   - a setback, an open crown frame and a mast;
   - sky bridges between the twins.

   About 500 parts per near tower, 200 per mid tower (fins every 32, slab
   edges only near the datum), 60 per far tower (massing, setback, crown).
   This is the user's call: the brief said "cheap in parts, large simple parts"
   (the low-poly plan was about 470 parts); the user's "add more detail"
   takes it to about 4,900 (skyline 3,744, own tower about 1,000, taxis 160).
   All of it is in Persistent models, which every client always loads, and the
   place is about 5,500 parts plus phase 4, so this roughly doubles it.
   - Rec: budget ≤ 5,000, with LOD in phase 7 as the fallback.
   - Alt: half the detail on the near tier (about 2,500 total).
   - Delivery: Models with ModelStreamingMode Persistent so that clients
     receive distant parts; no workspace settings change; LOD in phase 7.
3. **Dalbit's own tower.**
   - Rec: the plate's 240 × 240 footprint continues above the deck top (+80)
     and below the deck bottom (−12) to the ground and to a top at about
     +2,000. Its faces are set back Plan.GLASS_IN (3) from the plate edge,
     like the junction's glass, so the mega-deck bands (on the plate edge)
     read as projecting transfer slabs, as in the reference photo.
   - Façade: dark glass, a slab edge every floor (Plan Z_MAIN − Z_LOWER = 20),
     and fins at the junction's FIN_STEP (6). Lit window panels as on the
     neighbours.
   - Option: the next sky junction about 600 up and 600 down (decks, 8
     columns, green band), so the host reads as a repeating megatall.
   - Detail goes to ±1,400 (where the haze ends); above and below that, plain
     mass. It is meant to meet the deck bands face to face with no overlap;
     the extents are to be verified against Structure (decks, the bare-slab
     ledges outside the glass) before the build. It is its own Persistent
     model.
   - Alt: horizontal floor bands only (cheaper, about 300 parts) or vertical
     fins only.
4. **Air taxis.**
   - Craft: a 24 × 7 capsule, about 20 parts. Pale body, dark glass canopy,
     two fan pods, Kit.Glow running lights fore and aft, a brass line.
   - Routes (closed splines, each at least 300 from the plate, at least 60
     from every tower):
     - north (3 craft, 55 st/s, z +150..+210): through the gap framed by the
       north portal;
     - east (3 craft, 45 st/s, z +40..+100): around tower E in the east
       wing's view;
     - south (2 craft, 50 st/s, z −180..−130): below the datum, seen looking
       down from the portal's south end, "keep it fun".

     Laps take 24–43 s.
   - Motion, rec: one Script, RunContext Client, in Workspace.DalbitContext.
     Position = Catmull-Rom loop at time GetServerTimeNow() × speed, so every
     player sees the same sky. Craft are oriented along the tangent, with a
     gentle bank in turns and a slow bob. The server parts stay at rest, so
     the snapshot gate is stable and nothing replicates.
   - Alt: a server Script with TweenService. It would jitter and break the
     snapshot unless the taxis are excluded from it.
   - With client motion, Edit mode shows the taxis parked at their spline
     origins. So the §6 "air taxi passing" capture, like the Persistent
     streaming check, is a Play-mode capture and needs BA2's clearance.
5. **Finishes.**
   - Reuse: Kit.Glow for windows and running lights (tested: reads as windows
     behind fins, so no brighter Neon is needed), Concrete, Fin, Brass, Lawn,
     Foliage, Bark, Water (taxi canopy), Hood (taxi pods).
   - New, in Context.Finish:
     - TowerGlass: Glass 74,76,78, Transparency 0, Reflectance 0.15. Kit.Glass
       at 0.75 transparency would show the tower's hollow inside.
     - SlabEdge: Concrete 176,170,160. Optional; Kit Concrete 158,153,145 is
       the alternative.
     - TaxiBody: SmoothPlastic 222,216,206.
   - Neon stays recessed at Kit.Glow's value. No Light instances.
6. **How it reads (test captures).**
   - Under the frozen Lighting, the near test tower at about 450–600 studs
     reads clearly, with lit windows, setback and crown fading into the
     grey-teal haze (04, 05, 07).
   - The junction columns and lawn read; the trees are too small, so the
     build uses bigger canopies.
   - Taxis read as small pills with a light point.
   - The default skybox's moon is visible low in the east-south-east
     (Lighting is frozen; noted for 5b).

## The user's §5 answers (relayed by the director, 2026-10-28)

1. Layout (a): the 11-tower ring in context-plan-v1, with the sun corridor.
2. The user's own answer: "Add even more detail to the latest." No cap set. A
   second test tower comes first, with before/after captures, part counts and
   a performance note.
3. Own tower (a), plus the repeating junctions about 600 above and below, with
   the same detail direction.
4. Taxis (a): 8 craft on 3 routes, a client-side Script synced to
   GetServerTimeNow, server parts at rest. The Play-mode capture and the
   streaming check need BA2's clearance.
5. TowerGlass, TaxiBody and SlabEdge approved in Context.Finish.
6. Junction trees get bigger canopies. **Phase 5b item:** the default skybox
   moon shows large and low in the east-south-east.

## Second test (2026-10-28)

- The kit was written: `studio/context/Context.luau` (constructors) and the
  generated `studio/context/ContextPlan.luau` (from `context_plan.py
  ContextPlan.luau`). Both were loaded unparented into Studio; their checksums
  match the files (3929 / 679239538, 17955 / 373773725).
- Transient write, with the user's yes and BA2's OK: SE, ESE-mid, the NE twins
  with bridges, the own tower and two taxis (4,898 parts), in Persistent
  models. Captures 08–12. Destroyed afterwards; the Building snapshot is
  unchanged (5552 / 164796100).
- Measured parts: SE 1,018, NE-a 986, NE-b 866, ESE-mid 391, bridges 90, own
  tower 1,513, taxi 17. Full ring about 8,850.
- Studio: screen_capture timed out twice with the test loaded (a close-up of
  the bridge, and once earlier); TaskStop and retake.

## Build (2026-10-28)

The user approved the write; BA2 gave a window.

- **ServerStorage.DalbitContext**: ContextPlan, Context, and TaxiMotion (Script
  template, RunContext Client, disabled). Mirrors in `studio/context/`
  (`ContextPlan.luau`, `Context.luau`, `TaxiMotion.client.luau`).
- **Workspace.DalbitContext**, built by `Context.build` from a fresh clone:
  - Skyline (11 towers; bridges inside NE-a), OwnTower and Taxis, all
    Persistent models.
  - 8,882 parts, target 8,850. 4,126 of them are in `*_Detail` chunk models
    (mullions, spandrels, lit panels, people) for a phase 7 client LOD switch.
- **Taxis model**:
  - Routes/RouteN folders with attributes Speed, Craft and P01..Pn (world
    waypoints).
  - bank_max, bank_gain, bob and bob_rate on the model (from ContextPlan.TAXI).
  - Craft Taxi<i>_<k> carry the attributes Route and Slot.
  - The TaxiMotion clone (Enabled, RunContext Client) moves the craft on each
    client from GetServerTimeNow(); the server's craft stay parked.
- **Gates (Edit)**:
  - Context snapshot equals the unparented build (8882 / 298345013).
  - `Workspace.Dalbit.Building` is unchanged (5552 / 164796100).
- **Captures 13–19** (cameras in the director messages / below).
- **Tooling**:
  - `script.Parent` inside a function of a module required from an
    unparented clone came back nil at call time. Context captures its
    TaxiMotion template when the module loads.
  - Parent each tower Model before flushing its chunks, so each write into
    the DataModel is one chunk.
- **Phase 5b inputs**:
  - The default skybox moon shows large and low in the ESE.
  - Junction-room Glow ceilings read bright at 400–600 studs (capture 15).

Capture cameras (world camera → look-at):
- 13 (172,25,-6) → (172,70,800)
- 14 (172,25,-234) → (172,70,-1100)
- 15 (228,27,-130) → (1000,110,-60)
- 16 (14,27,-112) → (-890,80,108)
- 17 (68,27,-46) → (90,130,600)
- 18 (172,24,-2) → (150,700,160)
- 19 (96,28,-222) → (60,110,-1000)

## Signature towers (proposal, 2026-10-28)

The user: "more architectural variation for each of the exterior towers.
Imagine each is the magnus opus for a given developer. Keep the same
futuristic time scale but keep asian influence. Take influences from Parc One,
Lotte World, and others."

Rules:
- Original designs that take cues from real towers, not replicas.
- 2100, "quiet future" (README §1): no neon, no holograms.
- Parts only, built-in materials. WedgePart counts as a part.
- Curves, twists and tapers are made from stepped or rotated floor plates.

Kept from the approved ring:
- the slots (centre, footprint, top, tier) from ContextPlan, except where noted;
- the sun corridor, the taxi clearances and the haze tiers;
- the `_Detail` LOD grouping (mullions, spandrels, lit panels, people);
- lit floors at Kit.Glow;
- Dalbit's own tower and the taxis, unchanged.

Floor module: Plan Z_MAIN − Z_LOWER (20). Shapes are given as fractions of the
slot footprint, so slot values stay in ContextPlan.

| Slot | Name / developer concept | Cues | Asian influence | Plan | Silhouette and structure | Crown | Finishes | Target parts |
|---|---|---|---|---|---|---|---|---|
| NW (near) | **Hanji Lantern**: a Korean craft-paper house's flagship | Lotte World Tower | Joseon white porcelain and brush taper | Square, corners chamfered by a smaller 45° square | One continuous taper, base 1.0 → 0.4 at the crown base: every floor its own plate in the detail range, bands of 5 floors outside it. Four brass seam lines run up each face's centre and corners, following the taper. | Open diagrid lantern (crossing diagonals, 2 ring beams) over a faint Glow core, then a needle | **SilverGlass** (new), SlabEdge, Brass, Glow | ~1,000 |
| NE-a / NE-b (near) | **Dancheong Frame Twins**: an engineering house shows its structure | Parc One | Dancheong palace beams: an oxide-red exposed frame | Square | Four exposed corner mega-columns (0.12 × side) stand outside a set-back glass box, full height. Belt trusses (V braces between the columns) on every face every 240. Junctions and bridges as now; the bridges get the red truss. | The frame columns rise 0.25 × side above the roof, joined by a ring beam: an open frame top | **FrameRed** (new; fallback Kit Fin bronze), TowerGlass, SlabEdge | ~1,000 each incl. bridges |
| E (near) | **Jade Pagoda**: a southern trading house | Taipei 101 | Pagoda tiers, ruyi corners, jade | Rectangle | A plain base to z −200, then 8 stacked tiers of 150, each flaring outward toward its top (5 plates, +3 each), with a bronze eave slab and upturned corner blocks at each tier top | Stepped spire with brass rings, a small Glow tip | **JadeGlass** (new), Fin, Brass | ~950 |
| SE (near) | **Dragon Garden**: a Shanghai-style green conglomerate | Shanghai Tower | Twisting dragon; a sky garden every 15 floors | Square plates rotated per floor (reads as a twisting rounded prism) | Twists 120° from z −600 to the top; plain below. Every 300 a sky-garden floor: inset glass, lawn, trees. Per-floor slab edges rotate with it. | The twist ends in a sloped notch: stepped plates trimmed on one side, an open frame | TowerGlass, SlabEdge, Lawn, Foliage, Bark | ~1,000 |
| SW (near) | **Lotus Star**: a Kuala Lumpur house | Petronas | Lotus and star geometry | Octagram (two squares, 0° and 45°) | 3 setbacks, each tier smaller, stainless vertical fins at the star points | 8 lotus petals (tilted panels) round a spire of stacked stainless rings | TowerGlass, Stainless, SlabEdge | ~900 |
| ESE (mid) | **Bamboo Prism**: a bank's tower | Bank of China | Bamboo shoot: segments rising in steps | Square split into 4 triangular quadrants (WedgeParts) | Quadrants end at 0.55 / 0.7 / 0.85 / 1.0 of the height with sloped tops, and white X-bracing on each face every 120 | The tallest quadrant's slope, with twin masts | TowerGlass, SlabEdge (white braces) | ~420 |
| WNW (mid) | **Ink Stone**: a Chinese stone-and-ink house | Ping An, CTF | Stone stelae, brush strokes | Square with chamfers | Limestone piers at the corners and mid-faces, wide at the base and thinning upward; the top 20% tapers in steps | A stepped stone crown with a slot | Kit Stone (Limestone), TowerGlass | ~400 |
| WSW (mid) | **Garden Breaks**: a Singapore green developer | CapitaSpring, Bosco Verticale | A tropical sky forest; madang (courtyard) floors | Square | Vertical bronze louvres. The shaft breaks open three times: 60-tall open floors with columns, lawn and big trees | A crown forest: open columns and trees | TowerGlass, Fin, Lawn, Foliage, Bark | ~420 |
| N-far | **Sky Park**: a resort house's three-slab icon | Marina Bay Sands | A sky park like a boat | Three slim slabs side by side | Joined at 0.86 of the height by a long deck that overhangs both ends, with trees on it | Its silhouette is the crown | TowerGlass, Concrete, Foliage | ~90 |
| S-far | **Horizon Conservatory**: a Chongqing-style group | Raffles City Chongqing | A floating garden hall | Four slim towers plus two taller ones | A long horizontal glass conservatory spans them at 0.6 of the height | Taller towers with blunt tops | TowerGlass, Kit Glass, Concrete | ~110 |

New finishes, each needing the user's yes (each has a reuse fallback):
- SilverGlass: Glass 150,158,160, Reflectance 0.25. Fallback: TowerGlass.
- JadeGlass: Glass 64,92,84, Reflectance 0.2. Fallback: TowerGlass.
- FrameRed: Metal 128,46,36, a deep oxide red. Fallback: Kit Fin bronze.
  README §7's "no painted accent colours" governs Dalbit itself, so the user
  must confirm that a neighbour may use red.

Ring estimate: about 6,250 near (incl. the twins) + 1,240 mid + 200 far +
1,513 own tower + 136 taxis ≈ 9,350, against the approved ~8,850 (+6%).

### Amendment: not replicas (the user, 2026-10-28: "Please ensure they are not direct replicas")

Each design takes a cue from its reference and departs from it clearly (sent
to the implementer; this overrides the table above where they conflict):

- **Hanji Lantern**: the taper folds in three paper creases per face (not a
  smooth cone); the crown is a square lantern box with a Glow core and a
  brass cap.
- **Dancheong Twins**: the frame steps inward at each belt; gongpo bracket
  clusters (3 stacked cantilever blocks) at every belt corner; the tops are
  joined by a red ring beam with an eave lip.
- **Jade Pagoda**: 6 tiers that diminish in height and width, alternating
  0°/45° rotation, with upturned eaves; a short brass finial.
- **Dragon Garden**: twists +60° to a mid-height sky-garden "knot", then −60°
  above it; an open twisted crown frame.
- **Lotus Star**: a single tower; the octagram plan morphs to a 16-sided plan
  in the upper third; lotus petals round a low stepped cap; no spire.
- **Bamboo Prism**: triangular quadrants with bamboo node rings every ~100
  and angled culm-cut tops; no X-bracing, no masts.
- **Ink Stone**: asymmetric leaning limestone piers ending at different
  heights (brush strokes); an inkstone cap with a carved well.
- **Garden Breaks**: the three sky-forest breaks rotate round the faces.
- **Sky Park**: two slabs of different heights joined by a rice-terrace garden
  bridge; no boat overhang, no third slab.
- **Horizon Conservatory**: three towers of different heights joined by a
  square conservatory ring.

## Play checks (2026-10-28, BA2's window)

- Streaming: the client receives all 8,882 context parts (Persistent works).
- Taxis move on the client (Taxi1_3: about 242 studs in 5 s). Capture 20,
  camera (172,25,-234) → (218.7,210.6,-985.8).
- Frame time (client Stats, 2 s means, this machine):
  - hall view: RenderCPU 6.31 ms with the context, 4.33 without;
  - portal north view: 5.82 with, 4.59 without.
  The frame is capped at 33.3 ms in Studio either way, and RenderGPUFrameTime
  reads 0. Memory +16 MB; primitives 6,963 → 15,845.
- Tooling: screen_capture without a camera position ignores a client
  Scriptable camera. Aim it with a camera position, leading a moving craft by
  about 1.5 s.
- Snapshots after Play are unchanged: context 8882 / 298345013, Building (BA2's
  phase 4 build) 6948 / 817924739.

### Signature towers: implementation (2026-10-28, an implementer subagent; reviewed by BA1)

- Built unparented only. Two builds give an identical snapshot (8,590 /
  37089037; skyline 6,941 / 210776382, of which 3,034 are in `_Detail`).
- OwnTower (1513 / 789866094) and Taxis (136 / 642934957) are unchanged by the
  refactor. The old ContextPlan through the new code still gives 8882 /
  298345013.
- context_plan.py checks PASS, now using each design's real plan extents.
- Shared primitives in Context: `stack` (floor-plate stack from a shape
  function), `garden`, `plate`, `prism` (WedgePart), `line`/`beam`, `ring`,
  `louvres`, `ribs`, `chamfered`, `bands`, `mast`, and a generalised `bridge`.
  One recipe per design in `Context.designs`; design data in DESIGNS in
  context_plan.py.
- PROPOSED flags in ContextPlan switch SilverGlass, JadeGlass and FrameRed to
  their fallbacks.
- Parts:

  | Tower | Parts |
  |---|---|
  | NW | 1,043 |
  | NE-a (with bridges) | 1,084 |
  | NE-b | 794 |
  | E | 881 |
  | SE | 818 |
  | SW | 1,014 |
  | ESE | 355 |
  | WNW | 357 |
  | WSW | 411 |
  | N-far | 69 |
  | S-far | 115 |

- Renders: `docs/context-captures/signature/` (offline orthographic
  elevations from the snapshot lines, made by
  `studio/context/render_elevations.py`).
- Open:
  - WedgePart orientation has not been checked in-engine (the transient test
    will).
  - `LIT_MIN` is a kit constant in Context.
- BA1's review of the lineup:
  - Strongest: the Pagoda, Dragon Garden, Frame Twins and Hanji Lantern.
  - Weak: the far towers (Sky Park, Horizon Conservatory) read as bare sticks,
    and Sky Park's terrace bridge reads like a staircase.
  - The Bamboo Prism reads as a plain stepped block.
  - The ~760-part headroom is best spent there.
- The user (via the director): polish (a), about +500 parts to about 9,100
  (far crowns and setbacks, planted rice terraces, a larger lit conservatory
  ring, stronger bamboo nodes, more lean and contrast on Ink Stone).
  SilverGlass, JadeGlass and FrameRed are approved as starting values, to be
  judged in the in-place captures.

### Signature towers: polish (2026-10-28)

- Parts:

  | Tower | Before | After |
  |---|---|---|
  | N-far | 69 | 162 |
  | S-far | 115 | 206 |
  | ESE | 355 | 370 |
  | WNW | 357 | 479 |

  Ring total 8,911 (skyline 7,262), under the ~9,100 allowed.
- Changes:
  - New shared helper `slabTower` for the far towers (setbacks, fins, bands,
    frame/slope/stepped crowns).
  - Sky Park: six level rice terraces on a solid stepped soffit, with water
    channels, planting and trees.
  - Conservatory ring: halls 48 wide and 64 tall, with a lit ceiling, ribs and
    roof planting.
  - Bamboo: Kit Oak node rings 3 proud, and slanted culm cuts.
  - Ink Stone: piers stand off the glass on bronze ties, with leans of −5 to
    +20 and varied ends.
  - SIGNATURE_FINISHES default on (approved).
- Determinism: 8,911 / 60827164 (skyline 7,262 / 142139029). OwnTower and
  Taxis are unchanged.
- Files:

  | File | Bytes | Checksum |
  |---|---|---|
  | ContextPlan.luau | 9,465 | 669641963 |
  | Context.luau | 63,036 | 874701051 |
  | TaxiMotion | 3,806 | 179535637 (unchanged) |
  | context_plan.py | 34,581 | 992198986 |
  | render_elevations.py | 18,512 | 659154870 |

- Renders: `sig-lineup-v2.png` and four `-v2` towers. The renderer now uses a
  z-buffer, so the unchanged towers also look different in v2.
- BA1's review: the bamboo and the far crowns now read. The far towers look
  very slender in elevation; the in-place test judges them in the haze.

### Signature towers: in-place test (2026-10-28)

The user approved and BA2 gave the window.

- Method: the old NW, E, N-far and S-far towers were set aside (Parent nil,
  held in _G). The new four were built in Workspace.DalbitContext_Test (2,292
  parts) from `_G.sigKit`, whose sources match the files. Afterwards the test
  was destroyed and the same old instances restored. Context 8882 / 298345013
  and Building 7613 / 600961001 are unchanged.
- Captures: `docs/context-captures/signature/test-01`…`06`.
- Results:
  - SilverGlass and JadeGlass read well.
  - The Jade Pagoda is very strong from the east wing.
  - The WedgePart orientation is correct (eave corners point up).
  - The far towers' signature features (Sky Park terraces at about z 1,650,
    the conservatory ring at about z 1,440) are lost in the haze at a slant of
    1,700–2,300. Only faint shafts show in the portal gaps.
- Proposed to the director: (a) lower those features to about z 300–500
  (rec), (b) keep them as ghosts and trim, or (c) move the far towers closer.
- The user chose (a). The Sky Park terraces now top out at z 500 (about
  451–500 with the soffit), and the conservatory ring sits at z 360–436 (data
  in DESIGNS, studs, with reasons). Parts are unchanged at 8,911; the build is
  8,911 / 510345112, the skyline 7,262 / 325671628. BA1 verified the checks
  pass and the file checksums: ContextPlan.luau 9465 / 459113268,
  Context.luau 62949 / 165978992, context_plan.py 34922 / 29158156. Renders
  are the `-v3` files.

## Signature ring build (2026-10-28)

The user approved the rebuild; BA2 handed over the window.

- **ServerStorage.DalbitContext** scripts were updated:

  | Script | Length | Checksum |
  |---|---|---|
  | ContextPlan | 9465 | 459113268 |
  | Context | 62949 | 165978992 |
  | TaxiMotion | 3806 | 179535637 (unchanged) |

  They equal the mirrors in `studio/context/`.
- The old ring (8,882 parts) moved model by model to
  `ServerStorage.DalbitContext_Prev`, a backup to delete after the review,
  with the user's approval.
- **Workspace.DalbitContext**: rebuilt by Context.skyline, ownTower and taxis
  from a fresh clone.
  - Its snapshot equals the unparented build: 8911 / 510345112.
  - `Workspace.Dalbit.Building` is unchanged: 7613 / 600961001 (BA2's phase
    4).
  - `studio/snapshots/context.txt` was exported by a Sonnet subagent and
    checked by BA1: 1,664,525 bytes / 601439549, count line 8911 / 510345112.
- **Play check**:
  - The client receives all 8,911 parts.
  - RenderCPU: hall 6.63 ms with the ring vs 4.66 without; portal north 6.24
    vs 4.65.
  - Taxis move (about 58 st/s).
  - Both snapshots are unchanged after Play.
- **Captures** (`docs/context-captures/signature/`, camera → look-at):
  - ring-01 (190,25,-234) → (640,330,-600): FrameRed twins, a haze-dulled
    oxide red.
  - ring-02 (172,25,-234) → (180,300,-1250): Sky Park terraces, faint in the
    north gap.
  - ring-03 (172,25,-6) → (90,260,1150): the conservatory ring reads across
    the south gap, between Dragon Garden and Lotus Star.
  - ring-04 (Play) (172,25,-234) → (-57.9,166.9,-746.3): taxis passing the
    Hanji Lantern.
