# Brief 91 · TestPlace2 round 5 diagnostic Edit views

**C overall.** The dimmer room and darker intervals work. Preserve them. Several local highlights land on the floor while the objects they serve remain in shadow.

## Findings

1. **High.** From the lounge in `across`, the first section of walk between the rail ends reads as a black gap. A visitor can mistake the route for a drop. Pick out the transition onto the grate without obscuring the openings. See `docs/prompts/91-data-centre.md:198`, “Retain legibility at thresholds and stairs.”
2. **Medium.** In `console`, `cabinet` and `coffeeFront`, the dark controls and connections merge with their backings. Put the local highlights on the work surfaces, fitting edges and physical labels. See the same brief at line 196, “Use local spotlights to pick out equipment, controls, seating and routes.”
3. **Low.** In `ownerAxis` the rounded profile survives, but the trim nearly disappears against the dark steel. Keep the ribbons continuous through the radii with enough contrast to distinguish the layers. See line 176, “oak edging and narrow light ribbons.”

## View grades

Each name denotes a local `docs/91-captures/round5/*.jpg`. R4 or R3 identifies the earlier same-name frame. References use the pinned `docs/narae-captures` room and hall render numbers or rack titles. Item 23 supersedes Blender's broad brightness. Blank display content is outside this physical phase.

| View | Grade | Comparison and direction |
|---|---|---|
| W1 | B | R4, room 08. Pendants now define separate pools at the curved booths. Slats and cups read. The centre sofa loses its teal against two hard white reflections beyond the sill. Give the upholstery a faint edge. |
| W2 | B | R4, hall 12. The two rows of six stools and the counter cups remain distinct. Warm pools show better on the floor than the bar tops. Aim toward the counter lips. |
| W3 | B | R3, hall 13. Lit reading surfaces stand apart from a darker aisle. The wood end panels lose grain and blend with the plinths. Retain the lamps and let a little light catch the desk ends. |
| operations | C | R4, room 01–03. Clearer floor joints, chair ribs and bench trim. Pendant pools favour chair sides over the worktops. The wall emblem and bench cushions recede almost completely. Prioritize the desk edges and static emblem. |
| console | C | R3, room 02. Rounded wood edge, split mats, knobs and twin pads remain. Black key rows are nearly lost against the mats even up close. Shift the highlight from between the seats onto the controls. |
| ownerAxis | B | R4, hall 08. Pools separate the two levels. Curved sill, glazing divisions and fork shapes survive. Upper hanger junctions and lettering are hard to separate from the steel. Preserve a narrow highlight on the cradle edges. |
| lighting | A | R4, hall 02. A continuous warm portal frames a readable bilingual entry. The threshold, side readers and unobstructed route remain clear despite darker bays. Keep this contrast. |
| stairs | B | R3, hall 08 for stair context. Amber edges trace each rise clearly below open grating. The adjacent shuttle landing plaque at upper right loses contrast. Target that plaque and retain the tread treatment. |
| blindWall | A | R4, hall 09 amended by item 21. Continuous ribbed wood, clean base, visible overhead grating and no false passenger entrance. The quieter wall fits its secondary role. |
| machineFloor | C | R3, rack Service-aisle. Tile joints and successive pools lead down the aisle. Right cable paths survive, but left drawer faces merge into a dark bank. Catch the vertical faces locally. |
| cabinet | C | R3, rack Optical-detail. Numbered combs, individual fanouts and vent frames remain. Return hoses, coloured ferrules and ports lose separation from the metal. A narrow highlight across the fittings would recover depth. |
| busbar | B | R4, rack Distribution. A06, OPT and both feed IDs read well. A and B exchange sides relative to R4. The two runs are traceable overhead but the dark taps disappear below. Emphasize the tap edges. The photo cannot establish circuit assignment. |
| coffeeFront | C | R4, room 07 and 09. Stacked cups, lever and drip grate read. The luminous hood line leaves the hopper, spout, pull legend and cup return in deep shadow. Direct light down the machine face. |
| across | C | Hall 16 for walk context, no earlier same-name view. Long views through the structure remain open. The near grate looks like a void at the wood edge. Catch the first bars and rail ends with local light. |
| deskClose | C | Room 02. Visible fabric weave and rounded wood corners, but the chair seat is much easier to inspect than the keys and pads immediately ahead. Target the black mat. |
| floorInlay | A | Room 04. Fine panel joints, layered glazing channel and timber edge remain distinct, with a separate pool in the aisle below. Keep this treatment. |
| rackLit | D as a diagnostic view | The frame is mostly blocked by dark panels. A pair of pipes and strapped cable trunk frame stacked plates. No service face is visible to compare against Optical-detail. Front quality ungraded here. |
| rackLitFront | C | Rack Optical-detail. The numbered ties and vents stand out more clearly than in cabinet. The hoses crossing the dark right sides still lose their outlines. Give the couplings a little directional contrast. |

## Evidence and limits

I inspected the supplied Edit JPEGs attributed to c48f69a3e and compared the earlier frames and rendered studies listed above. I used `ls`, `git show` for the brief and Python Pillow in memory for image inspection and crop medians. The final four views have no same-name R3 or R4 match.

On 1862 × 1080 captures, median grayscale values from Pillow `convert("L")` on a 0–255 scale show how the pools separate. Normalized crop bounds below use left, top, right, bottom, rounded to pixels.

- W1 side and centre floor went from 104 and 95 in R4 to 60 and 40 in R5. Bounds (0.05,0.67,0.23,0.77) and (0.40,0.67,0.60,0.77).
- Operations desk-side and centre floor went from 153 and 145 in R4 to 95 and 61 in R5. Bounds (0.21,0.78,0.33,0.90) and (0.44,0.78,0.56,0.90).
- Console left keyboard area and floor between chairs went from 17 and 194 in R3 to 8 and 120 in R5. Bounds (0.307,0.66,0.41,0.69) and (0.44,0.80,0.56,0.90).

These describe the images only. No Studio, Play, camera-motion, global setting, collision or paired day/night verification. Unseen or insufficient for standalone grades include W4–5, the four other machine faces, engineering desks in detail, plant, complete cradle and grating, stair descent, passenger landing and shuttle controls. The lounge crossing finding concerns visual continuity only.
