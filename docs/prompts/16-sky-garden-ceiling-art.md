# Prompt 16: the Sky Garden's lit ceiling art (phase 5g, item 1)

Written by the director session (`k-bbq-roblox-5c2-bf`) for b2, 2026-10-30. The user: "The ceiling art is priority 1". Offline design and build now; place work after the publish.

````text
This session builds the lit ceiling art over the Sky Garden at 181. Nothing more.

The user (2026-10-30), with a reference photo (reference-images/sky-garden-lit-ceiling-art.png: a large backlit painted ceiling under a tower's overhang, glowing over a terrace's columns and glass guards at night): "I would like something like this in the Dalbit tower garden upper junction". Then "The ceiling art is priority 1".

Read first: CLAUDE.md, docs/HANDOFF.md, docs/BUILDER.md (the process rules at the top), the ROADMAP 5g row, brief 15 (§1a item 3, §1c item 10 for the Sky Garden's plan) and studio/context (SkyGarden.luau, context_plan.py's garden block). Open docs/ops/* topic docs only when needed.

## 1. The user's answers (2026-10-30)
1. Placement: **the soffit over the Sky Garden** (rec): the underside of the structure above the garden at 181, over the terrace edge and the observation deck, seen from the garden and glowing out over the city like the photo.
2. Imagery: **a Korean ink landscape** (against rec: painted maple branches): sansuhwa mountains and mist in ink washes with a few warm accents.
3. Behaviour: **glow at night, slow drift** (rec): a softly lit painted ceiling by day; from dusk it glows, waking with the city lights (5d's DayNight tags), its colours breathing very slowly over minutes.
4. Method: **a parts mosaic** (rec): a grid of thin glowing tiles, one colour each, forming the painting; no uploads.
This is an exception to README §1's no-neon and one-warm-colour rules, for this ceiling only; record it in the README and DECISIONS.

5. Research and detail (the user, 2026-10-30: "Yes after publish, ask it to spend a lot of time on the detail and research on actual Korean art of the style"): research real sansuhwa first (Jeong Seon's true-view landscapes, An Gyeon, Kim Hong-do, Sim Sa-jeong; wash gradation, texture strokes, mist planes, the high vantage, 여백, the ink-and-pale-colour palette; how such work is lit at night today) into docs/detail-notes/5g/ink-research.md with sources; compose from a named reference; choose the tile size so strokes and gradations read from the garden floor and spend the parts the detail needs within the cap; previews at two tile sizes to the user before building. Quality over speed. The research runs on several Sonnet subagents with online search in parallel, one per strand (the user: "It should use multiple agents, and online research through sonnet"), synthesized by b2.

## 1a. The lighting (the user's interview, 2026-10-30, all as rec)
6. Brightness: **bold, like the photo**: a strong luminous ceiling that reads from the street and the other towers, softer than the club; the pale washes glow, the dark ink stays dark.
7. Spill: **soft**: a few hidden lights tint the deck, pool and guards faintly in the art's tones, so the ceiling reads as the garden's light at night.
8. Drift: **moonlit to dawn**: cool silver-blue washes after dusk, deepening toward midnight, warming with faint ochre and rose before sunrise; from the shared sky clock.
9. Day and weather: **painted by day, mist in rain**: by day no glow, an ink painting on pale paper in daylight; it wakes with the city lights at dusk; in night rain it dims a little and softens.
10. Source: **a backlit panel**: an even glow behind the whole surface, like lit silk, with thin dark seams between panels like silk mounts.
11. Edge: **a brass frame line**: a thin brass reveal round the art and round the core and columns, like a scroll's mount.
12. The garden's own lights: **dimmed a touch at night** so the ceiling leads, still safe to walk.

## 2. Who holds what
- Offline now, in your own worktree off main; b1 [8c45f3] owns SkyGarden.luau and the garden plan, so agree with b1 where the soffit is and whether the art is its own constructor (recommended: its own module, its own plan block). DALBIT is held by b3 for the release check, then the user publishes; your place slot comes after the publish. TestPlace (b4's) or TestPlace2 (b1's) for a Studio look, with their owner's okay.

## 3. Work
1. Find or define the soffit: if nothing spans over the garden, propose (as a question) the smallest structure that gives the photo's effect (the junction's underside, a deck canopy).
2. The image: author the ink landscape offline as a small colour grid (a script that paints mountains, mist and a few warm accents into a tile grid, palette in Kit), render it to a PNG for the user before building.
3. The mosaic: thin tiles flush on the soffit, joints and coplanar clean, the part count stated (keep it modest; merge same-colour runs into longer tiles).
4. The light: the night glow and the slow drift client-side from the sky clock, values in Kit.
Delegate per docs/ops/subagents.md; Play on Sonnet.

## 4. Questions and gates
Questions to the director, numbered, with a recommendation. Lean gate: builds clean, the part total under the cap, joints and coplanar on the new model, one Sonnet Play look at noon and at night, two captures.
````

## Answers on the v3 previews (the user, 2026-10-30, all as rec)
1. Tile size **1 stud** (about 8k parts).
2. **Pre-stretched for the deck**: compressed anamorphically along the deck's view line so it reads as an upright landscape from the deck eye; some squash from directly below is accepted.
3. **Fainter seams**: the panel joints thin and near the paper tone.
4. **Night glow warmer and softer**: a dimmer warm-cream silk glow, lantern-like, not cool near-white.
5. The pre-stretch (answer 2) is withdrawn: an anamorphosis reads from one point only, and here that point is inside a column with the lift core in front of it (b2's renders). The user (2026-10-30, rec) chose **v4, not stretched**: the v3 medallion with the moon over the north peak, the pavilion and pines in a mist clearing near the middle, faint seams, a red seal; about 7.7k parts.
6. Night glow **about 25% brighter** than the dimmed preview (rec), the same warm lantern-cream tone.

## Answer on the TestPlace2 captures (the user, 2026-10-30)
7. "Reduce the creaminess to more white/bluish. Add slightly stronger halo. This is supposed to be a digital art installation." This replaces answers 4 and 6's warm lantern cream: the night glows as a backlit panel, a cool white a touch bluer than Kit.Display.Led, at the same brightness (NightGain 1.25), the inks crisp and nothing blown out; the halo stronger (Halo 0.55); by day the unlit panel a cool pale white (b2's call).
