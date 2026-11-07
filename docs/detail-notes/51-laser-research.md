# Brief 51: how lasers are programmed at EDM events and techno clubs

Research notes for the ECLIPSE and Hanmadang laser design. Written 2026-11-07.

## How to read this, and what the research could and could not find

Honest summary first. Public, detailed write-ups of how main-stage laser designers choose shapes and timing are rare. The best-sourced material is festival case studies (Pangolin's Veld write-up), lighting-designer columns (PLSN on symmetry), generic show-structure facts (EDM bar counts, genre tempos) and laser-vendor guides (Starshine, UKing, Ticket Fairy), which are commercial and often vague. I found no laser-specific interview that gives per-beat numbers, and nothing laser-specific on Berghain, Time Warp or Awakenings. Several sites (EDM Identity, Anthony Garcia's interview) returned 403 and could only be seen as search snippets.

Convention in this file:
- "Sourced" means the linked page says it.
- "(inference)" means I derived it from sourced facts or general practice and could not find it stated. Treat these as proposals, not industry facts.
- Bar lengths below use bar = 4 beats: 128 BPM = 1.875 s per bar, 140 BPM = 1.714 s, 150 BPM = 1.6 s, 174 BPM = 1.38 s (arithmetic; [Mixelite](https://mixelite.com/?p=42865) also gives "just under 2 seconds" at 128 BPM).

## 1. Laser geometry at three levels

### 1a. One projector: beam effects

Pangolin lists the beam-show vocabulary as aerial effects, fans, sheets, tunnels, liquid sky and audience scanning ([Pangolin beam shows](https://pangolin.com/pages/beam-shows)); the page names them but does not describe them. What each is:

- **Aerial beam**: a stationary beam, or several, switched on and off at varying intervals. It is the simplest and least dynamic form and predates scanners ([Wikipedia, laser lighting display](https://en.wikipedia.org/wiki/Laser_lighting_display)).
- **Tunnel / cone**: a beam swept in a circle (or a plane swept in an arc) through haze, which draws a cone or plane of light ([Wikipedia](https://en.wikipedia.org/wiki/Laser_lighting_display)). A hobby build does it with a tilted spinning mirror ([Candlepower Forums](https://www.candlepowerforums.com/threads/diy-laser-tunnel-effect-for-haunted-house.296880/)). Vendors call the tunnel a drop look ([Starshine, laser bar fan and tunnel](https://www.starshinelights.com/blogs/news/rgb-laser-bar-fan-tunnel)).
- **Fan / sheet**: many beams spread in one plane, or a swept beam that forms a plane. A fan is the warm-up, mid-tempo look; "aggressive fans" suit festival and rock shows ([Starshine bar guide](https://www.starshinelights.com/blogs/news/rgb-laser-bar-fan-tunnel), [Starshine show guide](https://www.starshinelights.com/blogs/news/laser-music-show-guide)).
- **Liquid sky**: fan-shaped overhead sheets that keep light above the crowd; recommended where ceilings are low or crowd scanning is not allowed ([Ticket Fairy](https://www.ticketfairy.com/blog/festival-laser-safety-without-killing-the-wow)).
- **Rolling fans, ripples, chases across beams**: I found no source that defines these. (inference) They are the same primitives with a time offset: the fan's angle or phase advances beam by beam, which is how a chase across the beams of one projector is built.

Sourced vendor numbers for one projector or one bar ([Starshine bar guide](https://www.starshinelights.com/blogs/news/rgb-laser-bar-fan-tunnel)):
- Tilt beams down 10 to 20 degrees toward the floor; angle outer bars 5 to 15 degrees outward; centre bar mostly forward.
- Warm-up fan: slow, strobe off or 4 Hz or less, all emitters on, almost no vertical swing.
- Tunnel: medium speed, centred, all emitters on, for drops.
- Strobe chase: medium-fast, 6 to 8 Hz bursts, alternating emitters (1-3-5 then 2-4-6), short bursts only.

### 1b. Groups of nearby projectors

- **Offset chases**: the Veld 2026 rig (twelve 40 W projectors) offset cues between projectors so one effect travels across the stage instead of firing everywhere at once; when set to the beat, the chase lands on accents. Y-axis cues gave a "bouncing" motion on top of horizontal sweeps ([Pangolin, Veld](https://pangolin.com/en-es/blogs/news/veld-festival-2026)). Designed as "one visual instrument", with zones.
- **Matched pairs and a centre anchor**: two matched units give symmetry, a third adds a centre anchor ([Starshine show guide](https://www.starshinelights.com/blogs/news/laser-music-show-guide)). Side bars mounted equal distances left and right of centre (about 2 to 2.5 m in a small room) ([Starshine bar guide](https://www.starshinelights.com/blogs/news/rgb-laser-bar-fan-tunnel)).
- **Two mounting heights**: Bootshaus (Cologne) put lasers at two levels so beams seem to come from all directions rather than only from the stage ([Adam Hall / Cameo](https://blog.adamhall.com/?p=212589), seen only as a search summary).
- **Cages, lattices, convergence points, crossfire**: not defined in any source I could open. (inference) Convergence means several projectors point beams to one shared 3D point so lines meet at a hub; a cage or lattice is two or more sets of parallel beams crossing at an angle; crossfire is two sides aiming across each other. All of these are symmetrical constructions on a mirrored rig.

### 1c. Whole-rig looks

- **Canopy / ceiling over the crowd**: vendors describe beams moving above the audience as a "space canopy" or starburst ([Starshine arrays](https://www.starshinelights.com/blogs/news/laser-effects-guide-laser-array)), and a wide-room tour case where lasers made "a ceiling of beams" sweeping from stage to the back ([Starshine, Beartooth](https://www.starshinelights.com/blogs/news/beartooth-tour-laser-lights), seen as a search summary).
- **Scale**: one vendor suggests 12 to 30 units for a large laser ceiling grid depending on height and coverage (single-vendor rule of thumb; [Starshine, search summary](https://www.starshinelights.com/blogs/news/laser-effects-guide-laser-array)). Veld used 12 projectors for a festival stage.
- **Sunbursts, stage-focused stars, waves around the venue**: I found no source naming these. (inference) A sunburst is all projectors fanning out from one centre; a stage-focused star is beams from every side converging on the stage; a wave is the offset chase of 1b applied around the room.
- **Audience scanning**: Pangolin sells audience-scanning effects as a category ([Pangolin](https://pangolin.com/pages/beam-shows)); see section 5 for the constraints that shape it.

## 2. Firing and timing

### What is sourced

- **Phrase, not beat spam**: "design in phrases, not spam"; "sync tight, play human" ([Starshine pro guide](https://www.starshinelights.com/blogs/news/laser-for-light-show-pro-guide)). Cue to phrases, not random sweeps ([Starshine show guide](https://www.starshinelights.com/blogs/news/laser-music-show-guide)). Lighting generally should not flash on every single beat ([Ticket Fairy, kinetic lighting](https://www.ticketfairy.com/blog/kinetic-festival-lighting-without-chaos-movement-cues-for-drops)).
- **Cues tied to beats, not durations**: Veld cues were tied to musical beats, with zone chases and cue shifts timed to the rhythm; the show was run live from one BEYOND workstation without timecode, with transitions, colours and blackouts triggered in real time ([Pangolin, Veld](https://pangolin.com/en-es/blogs/news/veld-festival-2026)).
- **Timeline vs busking**: timeline programming with the audio on the timeline for exact hits; live play for loose sets ([Pangolin, preprogrammed shows](https://pangolin.com/blogs/news/how-to-make-preprogrammed-laser-shows), [Starshine show guide](https://www.starshinelights.com/blogs/news/laser-music-show-guide)). Timeline shows are triggered by PC, console or SMPTE timecode.
- **Beat sync for live sets**: tap tempo (8 to 12 taps for a stable lock), auto-BPM, or DJ-software sync; once locked, time cues to song sections, not small tempo changes, and keep a safe base cue to return to ([Starshine music sync](https://www.starshinelights.com/blogs/news/laser-show-projector-music-sync)).
- **Rehearsed drop hits**: designers listen to a headliner's key tracks ahead to mark drops; live remixes may have false builds or different tempos ([Ticket Fairy](https://www.ticketfairy.com/blog/kinetic-festival-lighting-without-chaos-movement-cues-for-drops), via search summary).
- **Cost of precision**: about 1 to 2 hours of programming per minute of laser show ([EDM Identity, Anthony Garcia, via search snippet](https://edmidentity.com/2017/03/19/industry-spotlight-anthony-garcia/)). Corbin Sharpe spent three weeks to a month on one tour's show ([EDM Identity](https://edmidentity.com/2026/01/22/levity-lasers-corbin-sharpe-interview/), snippet).
- **Per-section behaviour (vendor guides)**: intro and verses calm, e.g. a slow vector "breathe"; aggressive planes on drum features; single-hue verses move to a full-spectrum chorus ([Starshine pro guide](https://www.starshinelights.com/blogs/news/laser-for-light-show-pro-guide)). Slower geometric morphs in buildups, fast scans and bursts on drops (design guide quoted in a search summary). Strobe off or 4 Hz or less in mid-tempo; short bursts only on the drop ([Starshine bar guide](https://www.starshinelights.com/blogs/news/rgb-laser-bar-fan-tunnel)). Nudge haze up just before the drop, taper after. Use lasers selectively, as "seasoning" next to lights and video; Veld used them for example only in the first half of a chorus ([Pangolin, Veld](https://pangolin.com/en-es/blogs/news/veld-festival-2026)).
- **Pause before the drop**: a short pause at the end of the build makes the drop hit harder (DJ production tip in a search summary, [Bax Shop](https://bax-shop.co.uk/blog/dj-gear/edm-tips-tricks-how-to-make-the-ultimate-drop)); lighting can echo it with a near-blackout (inference).

### Song structure and tempo (sourced)

From [Mixelite](https://mixelite.com/?p=42865): intro 16 to 32 bars (club), build-up 8 or 16, drop 16 or 32, breakdown 16 to 32, second build 8 to 16, second drop 16 to 32, outro 16 to 32. Club layout 32/16/32/32/16/32/32 = 192 bars, about 6 minutes at 128 BPM. House 120 to 128 BPM, trance 130 to 140, dubstep about 140, drum and bass 170 to 175. Other charts give techno 125 to 150 and house 118 to 130 ([DJ BPM guide](https://digitaldjpool.com/blog/dj-bpm-guide/), via search summary); sources disagree at the edges. Big room had no source; it is normally around 126 to 130 (inference). Dubstep is felt at half time (70).

### Techno versus EDM (mostly inference)

I could not find a sourced comparison. What was found: techno club lasers are used for subtle lines and geometry from perimeter mono-diode bars (a Jakarta club, [e-techasia](https://www.e-techasia.com/?p=12773), snippet); Berghain is known for restrained lighting ([Domus](https://www.domusweb.it/en/interiors/gallery/2026/02/13/house-by-karhard-berghain-designer-berlin.html), snippet); Robert Henke's Lumière treats lasers as pattern locked to industrial rhythm ([CDM](https://cdm.link/robert-henke-hacklab-ra-exchange-hard-work-solving-creative-crises-lasers/)); the Knife Party example shows artists can mandate colour (red only, Carnage four colours at once; [Vice on Lieberman](https://www.vice.com/en/article/steve-lieberman-ultra-music-festival-lighting-interview)). Everything below is my inference from those and general practice:

- Techno: long steady sections (8 to 32 bars hold one look), one or two colours, slow scans, tunnels or single fans, hard strobe or blackout hits on phrase lines; change comes from slow evolving movement rather than new shapes.
- EDM / big room: look changes at each section (build, drop, breakdown), full colour on drops, hits on the drop beat, calm cool single-colour in breakdowns.

## 3. How operators avoid a random look

Sourced:
- **Symmetry as default**: lighting directors call symmetry a "default setting"; build a symmetrical rig, mirror pan and tilt, then go asymmetric for interest; symmetry works as a "palate cleanser" to return to ([PLSN, "Hey Symmetry"](https://plsn.com/?p=276025)). The same column says a lone middle fixture with no partner can end up a "random beam that never pans" (moving heads, not lasers).
- **Symmetric base, asymmetric accents**; close-enough symmetry is fine ([UKing](https://www.uking-online.com/blogs/stage-lighting-dmx-knowledge-hub/symmetry-vs-asymmetry-lighting-layout), via search summary).
- **A hero plus accents**: start with one hero projector, add two beam bars for width, add more only if the story needs them; keep accents sparse ([Starshine pro guide](https://www.starshinelights.com/blogs/news/laser-for-light-show-pro-guide)). The idea in Ticket Fairy's example: of 200 moving lights, about 50 do the base look and the rest are accents (a quarter) ([Ticket Fairy](https://www.ticketfairy.com/blog/kinetic-festival-lighting-without-chaos-movement-cues-for-drops)).
- **Peaks and recovery**: alternate intense laser moments with softer ones; reserve a few low-intensity reset cues ([Ticket Fairy](https://www.ticketfairy.com/blog/kinetic-festival-lighting-without-chaos-movement-cues-for-drops), Starshine).
- **Colour by section**: single hue verses, full spectrum on the chorus or drop; analog colour mixing for fades.
- **Keep beams visible**: beams must end on something or cross haze; beams aimed away from the crowd vanish.
- **Operator banks**: Base, Build, Drop, Transition (and fill, safety) banks so live changes stay coherent ([Starshine music sync](https://www.starshinelights.com/blogs/news/laser-show-projector-music-sync)).

No source gives a maximum number of simultaneous laser effects. (inference) One hero look plus at most one accent layer at a time, with all projectors sharing one palette, is the practical reading of "hero plus accents".

## 4. Structure across a track and a set; combining with other fixtures

- **Set length**: a vendor puts club/EDM laser choreography at 12 to 18 minutes inside a set (rock 8 to 12) ([Starshine pro guide](https://www.starshinelights.com/blogs/news/laser-for-light-show-pro-guide)). That is a vendor number for a show-style set; at a festival, lasers are used "selectively" ([Pangolin, Veld](https://pangolin.com/en-es/blogs/news/veld-festival-2026)).
- **Build the arc**: intro (calm) to build (rising speed or density) to drop (hero looks) to break (pull back) to outro ([Starshine music sync](https://www.starshinelights.com/blogs/news/laser-show-projector-music-sync)). Within a set, vary looks per artist and track: Veld chose colours, cue styles and movement per artist by their discography ([Pangolin, Veld](https://pangolin.com/en-es/blogs/news/veld-festival-2026)).
- **Big-drop sync**: video, lights and the drop landing together is what gives chills ([Vice on Lieberman](https://www.vice.com/en/article/steve-lieberman-ultra-music-festival-lighting-interview)). Ticket Fairy's example "big moment": one white strobe and crowd blinder on the first drop, a fast pan/tilt move on the second ([Ticket Fairy](https://www.ticketfairy.com/blog/kinetic-festival-lighting-without-chaos-movement-cues-for-drops)).
- **Layers**: lasers give precision, LEDs add volume; stadium shows pair lasers with LEDs and pyro and need tight timecode ([Starshine pro guide](https://www.starshinelights.com/blogs/news/laser-for-light-show-pro-guide)). Blinders and strobes are saved for the most impactful beats and limited in length; strobes/lasers used "sparingly for climactic moments" ([Ticket Fairy festival lighting](https://www.ticketfairy.com/blog/lighting-design-for-festivals-illuminating-the-experience.md)).
- **CO2**: I found no source on CO2 timing. (inference) CO2 jets and cannons fire on the drop beat, and the plume also catches laser light, so a laser hit and a CO2 burst on the same beat read as one event. Haze, not CO2, is what keeps beams visible between hits.
- **Beam moving heads**: not laser-specific in any source. (inference) Moving-head beams share the symmetric fans and mirrored pairs of the laser rig, so a drop reads as heads and lasers opening to the same geometry.

## 5. Audience scanning and safety conventions, as they affect geometry

- Keep beam lowest edges at least 3 m (10 ft) above where guests stand, higher over platforms; lock pan/tilt limits; keep beams out of eye line; don't park beams across stairs or queue lines ([UKing](https://www.uking-online.com/blogs/stage-lighting-dmx-knowledge-hub/proper-laser-positioning-avoid-eye-fatigue)).
- Many festivals keep lasers above eye level and build shows from overhead tunnels, sweeps and liquid skies; if audience scanning is permitted, beams must keep moving, be wide-divergence, and use attenuation zones ([Ticket Fairy](https://www.ticketfairy.com/blog/festival-laser-safety-without-killing-the-wow)).
- Avoid static or very slow aerial beams near the crowd and avoid long sequences that rake across the main sightline ([UKing](https://www.uking-online.com/blogs/stage-lighting-dmx-knowledge-hub/proper-laser-positioning-avoid-eye-fatigue)).
- Keep beams off mirror balls and shiny surfaces ([Ticket Fairy](https://www.ticketfairy.com/blog/festival-laser-safety-without-killing-the-wow)).
- Exposure limit: 25.4 W/m2 for 250 ms ([Wikipedia](https://en.wikipedia.org/wiki/Laser_lighting_display)). Not relevant to Roblox beyond the look it produces: a canopy overhead, nothing into the viewer's eyes.

## Rules we could adopt

Sourced rules are marked with their link; the rest are my inference and are meant as starting values. Bar lengths assume the 4-beat bar.

1. **Phrase lines**: a look (shape set) may change only on a bar line; default to 4-bar lines, with 8 or 16 bars for a new section's main look and 1 or 2 bars for a fill. Basis: sections are 8/16/32 bars ([Mixelite](https://mixelite.com/?p=42865)); "design in phrases" ([Starshine](https://www.starshinelights.com/blogs/news/laser-for-light-show-pro-guide)). Exact 4/8/16 split is inference.
2. **Section map**: intro and breakdown are calm and sparse; build-up rises in speed and density across its 8 or 16 bars; drop gets the full look; outro mirrors the intro ([Starshine](https://www.starshinelights.com/blogs/news/laser-music-show-guide), [Mixelite](https://mixelite.com/?p=42865)).
3. **Build-up ramp**: over a build, raise scan or rotation speed in steps on each 2-bar line (for example 0.5x, 1x, 1.5x, 2x) and add one beam group per step; the last bar goes to a hold or a single sweep, then a one-beat blackout before the drop (pause before the drop: [Bax Shop](https://bax-shop.co.uk/blog/dj-gear/edm-tips-tricks-how-to-make-the-ultimate-drop); numbers inference).
4. **Drop hit**: on the first beat of the drop, every projector switches to the drop look at once (in sync, not chased), with colour at full saturation; the chase offset (rule 7) resumes from the second bar.
5. **Strobe/flash cap**: strobe-style on/off flicker no faster than 8 Hz, bursts only at the drop or in a final-bar fill, at most 1 bar long ([Starshine bar guide](https://www.starshinelights.com/blogs/news/rgb-laser-bar-fan-tunnel): 6 to 8 Hz bursts, 4 Hz or less when calm). Also keeps photosensitive players safe (inference).
6. **Hold time**: a static beam must not be held still more than about 1 bar in EDM sections; in techno sections 4 to 8 bars is fine if there is slow motion elsewhere in the look (inference; vendor: avoid long static beams near the crowd, [UKing](https://www.uking-online.com/blogs/stage-lighting-dmx-knowledge-hub/proper-laser-positioning-avoid-eye-fatigue)).
7. **Chase offset**: when projectors chase a cue, offset them by 1/8 or 1/16 of a bar per projector in order, so the full chase across the rig fits within 1 bar (Veld offsets: [Pangolin](https://pangolin.com/en-es/blogs/news/veld-festival-2026); the 1/8 and 1/16 values are inference).
8. **Mirror by default**: left and right projectors run the same shape with mirrored angles; asymmetry only as an accent layer, and return to full symmetry at least every 8 bars ([PLSN](https://plsn.com/?p=276025), [UKing symmetry](https://www.uking-online.com/blogs/stage-lighting-dmx-knowledge-hub/symmetry-vs-asymmetry-lighting-layout); the 8-bar interval is inference).
9. **Odd counts get a centre job**: a centre projector never gets a lone random move; it holds the focal effect (centre fan or tunnel) while pairs do the width ([Starshine](https://www.starshinelights.com/blogs/news/laser-music-show-guide), [PLSN](https://plsn.com/?p=276025)).
10. **One hero plus one accent**: at most one hero shape family (tunnel, fan, cage) across the rig at a time, plus one accent layer using a different shape from a subset of at most about a quarter of the projectors ([Starshine](https://www.starshinelights.com/blogs/news/laser-for-light-show-pro-guide), [Ticket Fairy](https://www.ticketfairy.com/blog/kinetic-festival-lighting-without-chaos-movement-cues-for-drops); counts inference).
11. **Focal point per look**: every look has one named focal point (the stage, the dance-floor centre, the DJ, or the ceiling centre) and all projector aims derive from it, so beams converge, fan out from or circle it (inference from the symmetry and focal-point guidance above).
12. **Palette per section**: one hue (or white) in intro, breakdown and build; two hues, or the full palette, only on drops ([Starshine](https://www.starshinelights.com/blogs/news/laser-for-light-show-pro-guide)). Techno sets: one or two colours for the whole set (inference). Colour changes only on phrase lines.
13. **Calm look**: a slow fan with about 4 Hz or no flicker, almost no vertical swing ([Starshine bar guide](https://www.starshinelights.com/blogs/news/rgb-laser-bar-fan-tunnel)); the drop look is a centred tunnel.
14. **Fan tilt**: aim beams 10 to 20 degrees down from the projector, outer projectors 5 to 15 degrees outward ([Starshine bar guide](https://www.starshinelights.com/blogs/news/rgb-laser-bar-fan-tunnel)); in a two-floor venue, put projectors at two heights so beams come from all directions ([Adam Hall](https://blog.adamhall.com/?p=212589)).
15. **Ceiling clearance**: every audience-facing beam stays at least 3 m above standing players, and the canopy or laser ceiling is aimed above head height; nothing points at the player's camera ([UKing](https://www.uking-online.com/blogs/stage-lighting-dmx-knowledge-hub/proper-laser-positioning-avoid-eye-fatigue)). In-game, interpret this as: no beam passes through head height within the crowd area.
16. **Rest**: after any 16-bar high-energy stretch, drop to a calm look for at least 4 bars; in a set, give the rig a clear rest (most projectors dark) for at least 8 bars between drop sections ([Ticket Fairy](https://www.ticketfairy.com/blog/kinetic-festival-lighting-without-chaos-movement-cues-for-drops); numbers inference).
17. **Selective use**: lasers are not on for the whole track; a rule of thumb is on for about 60 to 75 percent of a set at EDM events and less for techno, and "seasoning" next to lights, with some sections without lasers ([Pangolin, Veld](https://pangolin.com/en-es/blogs/news/veld-festival-2026); percentages inference, loosely based on 12 to 18 minutes of laser choreography within a set, [Starshine](https://www.starshinelights.com/blogs/news/laser-for-light-show-pro-guide)).
18. **Tempo handling**: all timings derive from the BPM and a bar count, not from seconds; the look library is fixed per section and re-timed when the BPM changes ([Starshine music sync](https://www.starshinelights.com/blogs/news/laser-show-projector-music-sync)). Genre tempo bands to design for: house 120 to 128, techno 125 to 150, trance 130 to 140, dubstep 140 (half-time feel), drum and bass 170 to 175.
19. **Haze coupling**: raise haze on the last bar of a build and ease it back about 2 to 4 bars after the drop ([Starshine bar guide](https://www.starshinelights.com/blogs/news/rgb-laser-bar-fan-tunnel); the 2 to 4 bar figure is inference).
20. **Combine with other effects on the same beat**: the drop beat carries one shared event across lasers, beam heads, strobes and CO2 (and a blinder hit), and nothing else changes on that beat; breakdowns drop strobes and CO2 entirely ([Vice on Lieberman](https://www.vice.com/en/article/steve-lieberman-ultra-music-festival-lighting-interview), [Ticket Fairy](https://www.ticketfairy.com/blog/kinetic-festival-lighting-without-chaos-movement-cues-for-drops); mostly inference).

## Sources I could not open (only search snippets)

EDM Identity interviews (Garcia, Sharpe), Adam Hall / Cameo Bootshaus article (redirect), Pangolin audience-scanning product note, the BEYOND tutorials and Pangolin's guide PDF. A future pass could use Pangolin's BEYOND tutorial series, a designer's YouTube breakdowns of a specific festival set (for hold lengths and look-change counts), or a direct laser-designer interview, which are the missing evidence for rules 1, 6, 7, 10, 16 and 17.
