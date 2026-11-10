# Brief 58: dark techno looks for the stadium's crowd and DJs, and ECLIPSE's new attendees

The user, 2026-11-09 (through f5): "Feature request: the NPCs in Hanmadang Stadium should switch outfits to darker/black
rave outfits. Not complete upscale club, but suitable for a large techno event. Do not follow stereotypes with generic
fishnets and shown arms. Make it match a year 2100 look for EDM/techno. Current trends in 2026 follow black shirts and
baseball caps. Extrapolate forwards for a clean look. Add these attendees and look to the ECLIPSE club rotation as well.
Ensure the rule of using Sonnet agent to judge look is used. I have turned on TestPlace4 for this request." Later: "Run a
sonnet agent to research looks as well." And: "Take a look at DJs as well like deadmau5, Kaskade, Amelie Lens, etc."

What this changes:
- **It reverses brief 42 answer 42.** That answer put the stadium crowd in colourful festival wear "so the stadium reads
  differently from ECLIPSE's black". SeoulLookData's header and the README's look sections are updated to match.
- The real DJs are references only. No look imitates a real DJ or a personal trademark (no mouse head, no mask).

The research is by Sonnet agents that f5 ran. The reports live in f5's scratchpad, read-only. The parts that are kept are
folded into the items below as they're settled.
- The crowd's research proposes eight archetypes, an accent variant and a mix. These are proposals, not the user's
  numbers.
- The DJs' research is still running.

## The user's answers (2026-11-09, d2's interview)

1. **Hoodies, cargo trousers and sneakers are allowed for the new rave attendees in both venues** (the rec): "New
   attendees, both venues". ECLIPSE's existing upscale looks (ClubLookData) and clubbers (ClubberLookData) keep the
   2026-10-30 rule ("no hoodies, cargo, sneakers") for themselves.
2. **Short-sleeve tees are fine** (the rec): "Short-sleeve tees are fine". "Shown arms" means sleeveless tops, mesh and
   cut-outs. Those stay out, along with fishnets and harnesses.
3. **The stadium's seven DJs go darker too** (chosen over the rec, which was crowd only): "DJs go darker too". They move
   to the dark techno direction, a step dressier than the crowd. Their look edits wait for brief 53 on main, since the
   roster files (DjRotation, DjSwaps, VenueDjs) are in it.

## The director's calls (after w2's survey, 2026-11-09; for the user to overrule on the photos)

4. **One shared look module.** A new RaveLookData holds the crowd's looks and the stadium's seven DJ looks, under the
   same names, order and genders. VenueStage reads both from one module. The hanmadang `Crowd.Looks` names it.
   SeoulLookData's colourful crowd and DJ looks go.
5. **Answer 1 covers the stadium's DJs.** They are new looks, so hoodies, cargo and sneakers are allowed for them too. The
   look tests' daytime list stops applying to them. It still applies to ECLIPSE's own pools.
6. **ECLIPSE: the pit's event extras first.** ECLIPSE's `Crowd.Looks` (the pit extras: 8 at Night, 16 at Full) points at
   the new module, which joins ClubLifeNames.Looks. Its fixed cast, the VIP floor and Life's club parties keep their
   pools. A wider share is for the user to choose on the photos.
7. **The crowd keeps two women to each man and wears no headphones.** Black headphones mark the DJs.

## The trials (w2, 2026-11-09)

w2 built 15 trial looks, 8 crowd and 7 DJs. A Sonnet judge passed every one against its intent line, over three
rounds. They are on branch w2-rave-trials at 39cd7e70, in a new RaveLookData with its tests.
- The captures are local only: `docs/rave-looks-captures/contact-sheet.png`, plus each look front and three-quarter.
- Roblox-made items have no long black coat, utility vest, plain black cargo, worn-up hood or bag. A coat skirt built
  from parts read as a flat slab and was removed.
- The judges found the DJs too close to the crowd, and the headliner (Dain) too close to Kai.

### The user's answers on the contact sheet

8. **A thin cool-white light line carries the 2100 feel** (the rec): "Thin cool-white light line". About one in three of
   the crowd wears one: a cap edge, a jacket seam or a cuff. The white is an existing Palette entry. Everything else
   stays black.
9. **The DJs get more light lines, and the headliner wears white** (the rec): "Light lines and a white headliner". Each
   DJ wears two or three lines, more than anyone in the crowd. The headliner, Dain, wears one white statement piece, a
   white leather jacket, so she reads from the floor.
10. **ECLIPSE: the event's extras and a third of the regulars** (chosen over the rec, which was the extras only): "Also a
   third of the regulars". The pit's event extras wear the rave looks (item 6). A third of the regular pit dancers do
   too, every night.
   - The director's call: the rave third comes out of the upscale looks' share. The clubbers keep their own third, and
     the pool keeps two women to each man.

## Still to settle with the user

- The second round's look, with the light lines and the white headliner, in place in the stadium and in ECLIPSE.

## Constraints

- A Sonnet subagent judges every outfit against its intended look, from captures, before it is accepted
  (`docs/ops/rules.md` "Character clothing").
- Items are Roblox-made catalogue items only (priced, free or off sale), never an upload or a third party's; no logos.
- Kit.luau is held until brief 53 lands. That includes the hanmadang `Crowd.Looks` switch and any new Kit.Npc.Garments
  entry. So are the DJ roster files. Trials before then use existing Part garments, in TestPlace4 only.
- No numbers from the research become checks or test thresholds unless the user answers them (`docs/ops/rules.md`).
- Merges to main and the MOONLIGHT turn go through f5. The test place is TestPlace4 (placeId 132261704591630, Rojo
  34876, checkout ../k-bbq-roblox-testplace4, served and moved by f5).

Owner: w2 (d2's builder, area file `docs/builders/w2.md`).
