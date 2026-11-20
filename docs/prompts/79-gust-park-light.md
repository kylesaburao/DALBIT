# Brief 79: GUST sky park lighting

## The user's request (2026-11-16)

"The gust sky park is quite dark at night (and even day, because the building itself is occluding the sun at generally
all periods except for sunrise or sunset). I would like it to be a bit brighter so it isn't virtually pitch black.
Furthermore the roof seems unnaturally bright and I would like that resolved"

The user's two captures, described in words because the files are local and may be gone (`docs/ops/captures.md`):
- At night, from the corridor's end looking down over the park: the park is nearly black. Only a few warm ceiling slots,
  some small bollards and the sky's edge show; the paving, planting and the stepped seating are barely readable.
- At dusk, from the park under the roof: the oak ceiling beams glow strong orange, with hard slat shadows across them
  as if lit from below at a low angle, while the floor and columns around are dark.

## Owner

Interviewed by the interviewer session for the director (k-bbq-roblox-4e). Area: GUST's junction storey hall and park
(brief 66 answer 21, gust-hall's area: `tools/rs/seoul-facades` hall package, `Kit.Hall`), and the interior zones
(`Kit.Atmosphere.Interiors`, `studio/sky/client/Interior.luau`, SkyCycle; brief 65's stadium zone is the model).
Lighting is frozen; this is the user's own change to it inside the park.

## What exists

- The park has no interior zone, so it takes the outdoor lighting, and GUST's own mass blocks the sun except near
  sunrise and sunset.
- The hall's ceiling (brief 66 answer 21.12): oak beams along the column grid with hidden light between.
- The interior zones' entries can scale the ambient (AmbientScale), add an exposure step, and scale Lighting and
  Atmosphere properties inside (`Scale`), easing over `EaseS` at the edge.

## The user's answers (2026-11-16)

1. **Approach:** "Zone lift + more garden lights (Rec)". A park interior zone lifts the shadows day and night, plus real
   warm light at night: path bollards, uplights under the trees, and a stronger glow from the hidden lights between the
   ceiling beams.
2. **How bright:** "A lit evening garden (Rec)". At night the paths, planting, water and seating read clearly, in pools
   of warm light that are darker between them; by day the park reads as an evenly lit covered atrium.
3. **The ceiling:** "Tame the low sun inside (Rec)". The park zone lowers the sun's direct strength inside the park
   (while lifting the shadows), so a low sun no longer floods the oak ceiling orange. The oak finish is unchanged. The
   builder confirms the cause first.

## Build items

4. **Confirm the cause** of the orange ceiling before changing anything: captures at sunrise, midday, sunset and night
   under the ceiling, with the sun's direction noted. If the low sun is not the cause (for example the hidden ceiling
   lights or a material's reflectance), stop and report to the director with the evidence; the user decides.
5. **The zone:** a new `Kit.Atmosphere.Interiors.Entries` entry for the park (and the hall it opens into, if one volume:
   the builder says which, with its bounds), its zone parts built by the hall package as the lift halls' are. Its
   values (AmbientScale over 1 to lift the shadows, an exposure step if needed, a `Scale` on Lighting's sun strength
   and EnvironmentDiffuseScale/EnvironmentSpecularScale to tame the low sun) are set by captures against items 2 and 3,
   then shown to the user before merge. No haze inside (brief 66 answer 21.14) is kept.
6. **The lights:** path bollards along the paved walk and the park's paths, uplights under the park's trees, and the
   hidden light between the ceiling beams made stronger, all warm, with Kit values; their count within the part cap
   (`docs/ops/rules.md` "The part cap") and the place's light budget, on at night only by the sky's clock as the
   house's other night lights are.
7. **Checks:** the hall package's tests and the gates; captures from the corridor's end and from inside the park at
   night, dusk and midday, for the user's yes (an accepted look becomes the spec).

## Director's record

- **MOONLIGHT capture release** (the user, 2026-11-16: "Release it (Recommended)"): one read-only Play in MOONLIGHT by
  a new playtest agent for item 4's cause captures (sunrise, midday, sunset, night under the oak ceiling and from the
  corridor's end; the hour set by the staff time cue in Play). Nothing written in Edit, no save; it runs after
  npc-clock's E check Play, never at the same time. This session only.
- **Second MOONLIGHT Play release** (the user, 2026-11-16: "Release it (Recommended)"): the first capture Play's
  pictures came back blank; its measurements rule out the low sun's direct beam (the sun stands 0.7 degrees up at
  sunset) and leave the dusk sky light (OutdoorAmbient, EnvironmentDiffuseScale) or the 89 always-on Soffits. One more
  read-only Play, after npc-clock's E check Play: pin the cause with client-only A/B captures, then tune the park zone
  and lights live on the client; the captures go to the user before anything is built. No Edit writes, no save.

## Round 2 (2026-11-16, gust's findings through the director)

The cause (item 4), confirmed by a reviewer from 19 captures: the orange ceiling with hard slat shadows is not the low
sun but the 64 always-on hidden lights between the oak beams (warm, shadow-casting). Switching them off removed the
orange and the slat shadows; cutting the sky light, the ambient and the direct sun changed nothing. Captures (local,
gust's checkout `docs/gust79-captures/`): `sunset-A-asis.jpg` against `sunset-A-nosoffit.jpg` show the ceiling orange
and slatted with the lights on and plain oak with them off; `tune1-night-C.jpg` a lit evening garden;
`tune1-noon-B.jpg` the atrium by day; `tune2-sunset-A.jpg` the ceiling lights at 0.3, still slatted.

8. **The ceiling lights:** "Soft glow, no shadows" (Rec). The park's own setting at about 0.3 brightness with shadows
   off: a soft warm glow on the beams, no hard slats; the oak and the light's colour unchanged. This replaces item 3:
   the cause is the ceiling lights, not the sun.
9. **No stronger ceiling glow:** "Drop it, use garden lights" (Rec). Item 1's and item 6's "a stronger glow from the
   hidden lights between the ceiling beams" is dropped; the night is carried by the raised garden lights (bollards and
   tree uplights).
10. **The zone:** "Only lift the shadows" (Rec). No sun cut: the park zone only lifts the shadows (ambient about twice,
    exposure +0.3), day and night.
11. **The pond and one more look:** "Pond lights + one more check" (Rec). Warm lights at the pond's edge so it reads at
    night. Then one more tuning Play in MOONLIGHT with items 8 to 11 applied on screen only (nothing saved), captured at
    night, sunset and noon for the user's yes before building; the user's answer is the release for that read-only
    Play.

## Round 3 (2026-11-17, gust's finding through director d2)

The cause behind round 2: the park's kit lights were built facing the wrong way. Every Soffit pointed sideways along
the beams instead of down (the orange flood and the slats), and the garden uplights pointed sideways instead of up.
The earlier tuning numbers (item 8's 0.3 without shadows, the zone and garden values) were set against sideways
lights and are void. With the Soffits facing down as designed, the wooden ceiling goes almost dark at night.

12. **The ceiling with corrected lights:** "Soft warm glow" (Rec). Keep item 8's soft glow: aim the ceiling lights up
    onto the wood between the beams so the ceiling reads warm and dim, without the orange flood or the stripes. The
    other lights (garden uplights, steps) face as designed. Items 10 and 11 stand; their values are re-tuned from
    scratch in the tuning Play.

13. **The tuning Play's release** (2026-11-17, asked by dir5): "Yes, release it" to one read-only tuning Play in
    MOONLIGHT with item 12's corrected lights on screen only (four ceiling looks, zone, garden and pond re-tuned,
    captured at night, sunset and noon for the user's pick); nothing saved or built. It runs after sky-car's TestPlace2
    Play reports, on a quiet machine.

## Round 4 (2026-11-17, the tuning Play's results through director d2)

The tuning Play (read-only, 19 captures, reviewed) found none of the four ceiling looks gives warm, dim wood: up, the
carriers and off all read dark; the side wash at 0.15 is still an orange flood with stripes. The garden at x1.5 showed
no change from Kit's values (the setting may not have applied); the pond's point lights barely showed and the rim wash
turned the water a flat beige.

14. **Next step:** "One more short test" (Rec). Another read-only Play in MOONLIGHT, nothing saved, about 8 to 10
    captures: the side wash much dimmer (about 0.03, 0.05, 0.08), the garden at x1.5 and x2 from the view that shows it
    (after confirming the setting applies), the pond's warm point lights brighter and more of them, HUD hidden. The
    user picks from those captures. The user's answer is the release for that read-only Play.

## Round 5 (2026-11-17, the second tuning Play through director d2)

The second Play (9 captures, reviewed): the beams' side face at 0.05 without shadows reads as warm, dim wood with no
flood; faint stripes stay at every value because they come from the dark gaps between the slats. The pond's 12 rim
point lights at Brightness 3 read at night, marginally. The garden could not be judged: the Play left the uplights on
their old sideways face.

15. **The ceiling and pond:** "Accept both" (Rec). Build the park ceiling's Soffits on the beams' side face at 0.05,
    shadows off (the slat stripes stay; no more brightness rounds), replacing item 12's up face, and the pond's 12 rim
    point lights at Brightness 3. The garden's values are judged later, once the light-direction fix is live and the
    uplights point up.
16. **Lights' shadows follow Kit:** "Fix it for every light" (Rec). gust found the Seoul rows builder
    (studio/context/SeoulRows.luau) sets every kit light's Shadows from its row (always on), overriding the Kit
    kind's own value. Every kit:<kind> light now keeps its Kit kind's Shadows; a row's shadows apply only to plain
    spot, surface and point rows. Existing lights whose Kit kind says no shadows (garden bollards, lanterns, step
    lights and the like, across the towers) lose their shadows; the expected diff names each one.
17. **Shadows, both ways:** "Full fix, shadows on too" (against the rec). gust's count showed item 16 also switches
    shadows ON where a row said none but the Kit kind says yes: 381 lights (Below: Cove 20, HwaDown 61; Roof:
    GardenUplight 131, Soffit 37; Site: ShopDown 2; Stadium: GardenUplight 45, Soffit 64, LobbyCeiling 1; Towers4:
    LobbyCeiling 11, Lamp 1; Towers22: GardenLantern 4, GardenUplight 4). Every kit light follows its Kit kind
    exactly: those 381 gain shadows and the 45 of item 16 lose them. The roots that move: Below, Roof, Site, Stadium
    and Towers (pages 3, 4 and 22).

**Light-faces MOONLIGHT turn released** (the user, 2026-11-17: "Release it (Recommended)"): groups A to E as d2 sent them (381 lights shadows on, 45 off, 89 park Soffits to ParkSoffit 0.05, 58 faces, 12 pond carriers with GardenPond lights; roots Towers, Below, Roof, Site, Stadium; Production unchanged). It runs after the brief 81 turn and waits for no save.
