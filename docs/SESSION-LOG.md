# Session log, 2026-10-27

The complete record of the session that created this project, in order. User
requests are quoted or closely paraphrased; "Claude" is the main session.
Decisions are tabulated in DECISIONS.md; plan sketches are in
PLAN-EVOLUTION.md.

## 1. Connect to Roblox Studio
- User: "Connect to Roblox MCP".
- Claude found one Studio instance, **Glorious K-BBQ (placeId
  104997607967276)**, in Edit mode.

## 2. Initialise CLAUDE.md
- User: "The place is empty, the long term vision is a highly modern building
  with korean bbq. We are going to begin elaboration with design language.
  Please first init file system CLAUDE.md".
- The folder was empty. The place was the default Baseplate template
  (Baseplate, SpawnLocation, Sky, SunRays, Atmosphere, Bloom, DepthOfField).
  `Lighting.Technology` could not be read through MCP (capability error).
- Claude wrote `CLAUDE.md` (project, where the work lives, current state,
  MCP quirks).

## 3. Questions to guide the design
- User: they would add a folder of structural/architectural photos; asked for
  a list of guiding questions meanwhile.
- Claude wrote nine groups of questions: experience and purpose;
  architectural identity; site and context; interior and spatial flow;
  materials and palette; lighting and atmosphere; the grill table as hero
  object; scale and technical constraints; reference and process.

## 4. Reference photos
- User: "Take a look in /Users/kyle/Desktop/k-bbq-roblox/".
- Five photos in `reference-images/`. Claude's reading:
  - **concrete-nook**: plaster-smooth concrete, cove light grazing the
    walls, built-in oak benches with a timber back rail, moss/rock planting
    strip, terrazzo, stone-top tables on steel bases.
  - **enclosed-room**: bright white, recessed coves, dark column on a raw
    boulder, glowing back-bar frames, oak shelving with an arched top, bamboo.
  - **kitchen-zone**: double-height board-formed concrete, mezzanine with dark
    steel railing, stainless open kitchen, black suspended hoods (the KBBQ
    hood motif), arched window, exposed ducts.
  - **open-lounge**: glowing ceiling panel framed by timber slats, travertine
    columns, black water channel with stone cubes, full-height glass, timber
    slat screens.
  - **wall-lounge**: dark tile floor, sprayed concrete ceiling, gridded
    windows, chunky black timber chairs, a monolithic concrete platform,
    small warm wall lights, a bare tree as sculpture.
  - Shared threads: honest materials; hidden light; built-in furniture;
    restrained nature; monoliths and rhythm; almost no colour. Open
    tensions: bright vs moody, exposed vs clean ceilings, no exterior
    reference, the program.
- Claude added the folder to CLAUDE.md.

## 5. The design interview ("grill me")
- User: "Invoke grill me skill, and use AskUserQuestion. I want to interview
  with you, to ground the design language as far as possible, so construction
  in ROBLOX is consistent and follows a vision".
- The `grilling` skill: walk a design tree in rounds, ask every question
  whose prerequisites are settled, give a recommendation for each.
- 13 rounds, Q1–Q52 (all answers in DECISIONS.md). Turning points:
  - Q5: the restaurant is a section of a Seoul supertall; spawn in a lift
    corridor; grand entrance hall with façade views; interior + exterior
    sections like Pan Pacific Orchard (photo pasted).
  - Round 8: the user stopped the round to ask for floor plans.

## 6. Floor plan options
- User: "Please propose multiple different floor plans. Render in session chat
  first". Claude drew options A–E plus a lower floor (PLAN-EVOLUTION.md).
- User: "Expand on option C, but make the core smaller … vast transfer slabs
  with the columns massively sized" + construction photo → C2.
- User: "This is one of Seoul's largest towers. Place it more in future
  engineering assuming the year is 2100" → structural reframe (megatall,
  mega-decks, sky junction) and rounds 9–13 (Q33–Q52).
- Mid-round: "No dampener" (the damper was removed); "Please put the staircase
  closer to the centre; it is a major piece".
- Claude summarised the shared understanding and asked for confirmation
  before acting.

## 7. High-fidelity plan image
- User: "Please render a high fidelity structural plan image via a tool like
  python or node".
- No matplotlib; Claude wrote `plans/render_plan.py` (dependency-free SVG) and
  rendered it with headless Chrome. An unescaped `&` broke the first render;
  fixed with `html.escape`. The sheet has the main floor plan, lower floor
  plan, section A–A, legend and key-decision notes.

## 8. Corrections to the sheet (each re-rendered and inspected)
1. Cruciform centre column; DJ placed between the water channels with their
   back to the façade (user screenshot); main-floor BBQ for 6 people.
2. Bar lounge seats on all sides; fix the communal-counter collision
   (screenshot).
3. Replace the lower-floor mechanical zone with a dimly lit night club; "It is
   behind a wall" → solid wall with a concealed door.
4. Enclose the main lower-level bar with glass.
5. Private rooms stay at 4; columns stay as features with sufficient margin;
   review the whole plan for margin/spacing (screenshot: the centre column
   blocked the core-side walkway). Claude adopted the 12 / 6 / 6 clearance
   standard and added a clearance check to the script.
6. Club: top ⅔ night club, fill the space more; bottom ⅓ speakeasy
   (screenshot).
7. Water feature pulled back to the stair's top edge; speakeasy only via the
   club; club behind a 2-stage door; dance floor and DJ toward the façade;
   club layout like a concentric club plan (reference pasted) but square.
8. "Dance floor should be steps down, not up. The club is not much of a club:
   focus more on the dance space. This is not a bar, it is a club." → sunken
   pit as the room.
9. "There is no space for anyone to walk" at the glass bar (screenshot) →
   12-wide walkway + deeper bar interior.

## 9. Independent review
- User: "Have a fable agent review the design image and have it judge".
- A Fable subagent measured the geometry independently. Verdict NOT READY: 1
  blocker, 3 majors, 8 minors (full text and resolutions in
  `docs/reviews/`).

## 10. Design language written into the place
- User (while the review ran): "write out the complete design language to
  roblox workspace".
- Claude created `Workspace.README` (Script, disabled, comment-only, 18
  sections) via MCP `multi_edit`, and updated CLAUDE.md.

## 11. Fix the review findings
- User: "Fix the issues". All 12 findings fixed; a walkability flood-fill
  check was added and proven by re-introducing the old bugs. README updated
  to match (portal and wing openings, terrace, lounge, stair underside, bar
  lounge, DJ platform, heights datum, door widths, service lift door, portal
  edge walls, the walkability rule).

## 12. Git + documentation
- User: "Initialize a git repository, and document literally everything as if
  this session is going to be lost, to the git folder."
- Claude initialised git, copied the three images the user had pasted in chat
  into `reference-images/` and the user's correction screenshots into
  `docs/feedback-screenshots/`, exported `Workspace.README` byte-for-byte to
  `studio/Workspace.README.lua`, and wrote these docs.

### Feedback screenshots (in `docs/feedback-screenshots/`)
| File | What the user was pointing at |
|---|---|
| `01-hall-dj-placement.png` | Where the DJ goes: between the water channels, back to the façade |
| `02-communal-counter-collision.png` | Communal counter running into a private room |
| `03-centre-column-blocks-core-walkway.png` | Cruciform column leaving 4 studs beside the core |
| `04-club-first-layout.png` | First club layout, before the club/speakeasy split |
| `05-water-channels-overrun.png` | Channels running past the stair's top edge |
| `06-club-strewn-layout.png` | Club with furniture "strewn about" |
| `07-glass-bar-no-walkway.png` | Glass bar with no room to walk |

Not preserved: the scratch backups of earlier script versions and the
reviewer's crops and measuring script. They lived in the session scratchpad,
which is temporary. Git history starts from the documented end state.
