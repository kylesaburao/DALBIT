# Brief 91 • Round 6 Edit screenshot review

TestPlace2, supplied revision `05da22d87`. **Targeted rework on the local lift sign.** The stronger desk highlights preserve the subdued hall visible beyond the glass. The stairs remain easy to follow.

## Findings

1. **Medium — Lower shuttle identification.** `docs/prompts/91-data-centre.md:198` requires “Retain legibility at thresholds and stairs.” In `Rplate.jpg` the centred “R / 서버실 RACKS” is barely discernible on its dark strip, even at native size. The doorway nearly disappears into the surround. From beside the stairs the adjacent B04 identifier is much easier to spot than the lift legend. A visitor could miss this stop. Direct contrast onto the existing local lift lettering and jamb, preserving the dark surroundings. The shared beam described at `studio/build/Build/DataCentreLightLayout.luau:257` (“Both stop signs and sills share a beam”) does not establish visible coverage.
2. **Low — Coffee controls.** Item 23 at `docs/prompts/91-data-centre.md:196` says “pick out equipment, controls, seating and routes.” In `coffeeFront.jpg` the cup stands out, but the pull and cup return legends recede into the black fascia at a frontal approach. Give these labels more local contrast like the bright dispensing recess in `room/09 Self service.png`.

## Grades

Local evidence in `docs/91-captures/round6/`. Compared with same-name round 5 files where available and pinned studies under `docs/narae-captures/`. Item 23 takes precedence over the brighter studies. Screen content is deferred under item 2.

| View | Grade | Evidence |
| --- | --- | --- |
| deskClose.jpg | A | Separate key rows, pads and monitor feet now clearly visible against black mats as in room/02 Dispatch. Warm floor and chair textures retained. |
| console.jpg | B | Both input stations now stand out at seated approach distance. The dark rotary controls still blend into the mats. The cool view beyond the windows stays dim. |
| coffeeFront.jpg | B | The cup stack, lever and drip tray read clearly. Little visible overall change. Secondary labels remain dim. |
| stairs.jpg | A | For the stair route, every warm nosing, both handrails and the break between flights remain distinct under open grating. Adjacent shuttle assessed separately. |
| Rplate.jpg | C | Weak separation at the sign and door even straight on. No matched round 5 image. |

## Evidence limits

I read the pinned brief and lighting layout with git show, checked the pinned images with git diff and compared five JPEGs visually, including four matched pairs. Pillow grayscale samples in original pixel coordinates corroborate the difference. In deskClose (810,480)–(1090,570) the median rose from 9 to 51 on a 0–255 scale. In stairs (660,450)–(1200,890) it held at 9 with the 95th percentile at 168 both times. Rplate lettering area (860,534)–(996,554) had median 11 and 95th percentile 33. These are image values only.

No paired daylight and night evidence. Upper stop, sill and call controls, passenger thresholds, lounge seating, grated approaches, crest, engineering tables and wider rack field ungraded. No Studio or Play access, lighting service verification or performance assessment in this screenshot review.
