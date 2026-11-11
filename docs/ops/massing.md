# Massing models: exploring form in a scratch place

A design exploration tool (the user, 2026-11-10: "This massing model idea is a good conceptual practice. Document it as
a design exploration tool"). Before a shape, proportion or silhouette goes into a brief, build it as plain blocks in a
scratch test place and show the user captures. The user judges form from pictures far better than from descriptions,
and a few hundred parts answer questions that would otherwise cost a full build.

First used for the three Hanmadang towers. The rounds went:
1. Two bold options per tower.
2. The user picked one.
3. "About twice as wide".
4. "Too excessive on thickness", then the middle ground.
5. Four NEEDLE variants.

Each round was one build and one set of captures.

## When to use it

- A design interview reaches a question of shape, mass, proportion or skyline: towers, a roof, a stadium, any large
  structure, or a new venue's envelope.
- The user says a built thing looks generic or wrong, and the fix is a different form, not a detail.
- Not for details, materials or lighting: those are judged on the real build (`captures.md`).

## Where and who

- **A scratch test place only** (TestPlace, TestPlace2, TestPlace3): never MOONLIGHT. A massing model holds no place slot,
  changes no repo file and stays unsaved.
- The director writes the spec; a builder (or its Sonnet helper) builds and captures. The director checks every capture
  before it goes to the user (`captures.md`), and sends it with SendUserFile.
- **Never** touch Lighting, Atmosphere or any service setting to get a cleaner picture. Never change `HttpEnabled`.

## The spec (the director's)

The director proposes every number (the designer's rule: no "builder proposes"). Write the brief as a table of blocks:

- **Units:** full-scale studs. Each block is width by depth, with a height range (`560x430 from 0 to 800`). Give a turn
  or offset relative to the block below.
- **Positions:** relative to a named anchor, stated in words from the viewer ("GUST on the arrival's left, NEEDLE behind
  the drum"). Bearing numbers alone go wrong: one brief's 210 and 330 landed on the same side of the viewer.
- **A scale reference** from the real place, at true size: for the towers, the stadium drum (radius 265, height 110, band
  to 130).
- **The family's vocabulary:**
  - two or three flat colours (stone 214,196,164; bands 110,90,68; bronze 90,61,34);
  - corners chamfered at a stated share;
  - a band (30 tall, 7 proud) wherever the design has a fascia.
- **Check the arithmetic before sending.** Parts that must fill a block must sum to it. A 205 + 120 + 205 split of a 450
  block overhung by 40 a side.
- **Vary one thing per round** (the width, the strength of the moves, one tower's form), so the user's answer maps onto
  one number.

## The build

- Plain anchored Parts, one unparented Model per option, parented a chunk at a time with `task.wait()`
  (`studio-mcp.md`). A few hundred parts at most.
- Put it far from anything already in the place, on its own flat baseplate.
- Approximate a taper or twist with stacked slices about 150 full-scale studs tall. Wedges and unions are optional.
- **Scale the finished model to 1/10** (`Model:ScaleTo(0.1)`, scale reference included) and shoot from 1/10 of the
  distance. At full scale, framing a 3,000-stud tower puts the camera 2,400 to 3,700 studs out, and the place's
  Atmosphere washes everything pale blue, losing the colours and the stepping. At 1/10 the haze drops out and the colours
  read true. Massing judges proportion, not absolute size.
- For variants of one element, keep the rest of the scene and swap that element per capture.
- Keep the model in the scratch place until the design settles, for retakes.

## The captures

- **Field of view and naming:** FOV 70 in daylight, with the lighting as it is. Name files by option and view
  (`A1-arrival.png`, `N2-obelisk-side.png`).
- **The standard set:**
  - the approach at eye level (for the towers, the arrival boulevard);
  - an elevated view from the city side;
  - one view that shows the design's key move (a gate or slot reading as sky, a turn, an overhang).
- **Camera adjustments:** move a camera to keep a key element visible (one tower hiding another, an opening seen edge-on),
  and report the move.
- **Storage:** save under the builder worktree's `docs/*-captures/`, which is gitignored (`captures.md`, "Captures are
  ephemeral").
- **Builder's check:** whole forms, nothing clipped, colours readable, every step and turn readable, and the key move
  visible.
- **Director's check:** the same, plus a plain verdict when a round misses. "Still too thin, the moves too small to read"
  is worth sending with the pictures.

## What it replaces

- **Matplotlib or other offline 3D sketches:** they read generic and sort depth badly. The first tower sketch was dropped
  unsent.
- **ASCII drawings:** never (`questions.md`).
- **Described options alone:** words are fine for a first round of ideas, but follow them with a massing build before the
  user is asked to choose between forms.

## After the choice

The chosen massing's numbers go into the brief as the form's spec, with the user's words for each choice. The capture
paths are cited in words, since the files are local. The real build then adds what massing leaves out: the skin, the
openings, the structure and the light.

An accepted massing is the base look, not a sketch (the user, 2026-11-10: "My expectation for the actual build out is
taking that and adding even more detail"). The real build is checked against it at 1/10 from the same cameras, the
massing and the real copy swapped in place, and any loss of form is a defect. Never call the massing "exaggerated".

Keep each variant distinct from the other structures' moves: the user rejected NEEDLE's "eye" as too like SKY GATE's
gate.
