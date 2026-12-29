# Brief 91 · TestPlace2 lounge review, round 3

**C overall.** The room lighting is much closer to the pinned interiors. W2 has a conspicuous displaced detail. This is a visual assessment of supplied Edit views attributed to 28f706cdd. I used Brief 91 items 9–14 and 16 and the revised seating design. Grade A meets or exceeds, B needs minor work, C needs rework, D needs major work, F is unusable.

## Findings

1. **Medium — W2 counter ribs.** In W2.jpg the pale vertical slats extend left of both counters. From the entry the right array screens the gap beside the central sofa and leaves half its own apron bare. Compare the flush oak in hall/12. In studio/build/Build/DataCentreJoinery.luau:54,72–74,164–166 the batch starts with an outer rib and places the result with `fascia.CFrame = N.cf(x, y + side * ((d + K.BarRib) / 2), (top + K.Toe) / 2)`. Check the union origin against its visible bounds and align the ribs with the walnut aprons. Collision and the precise cause are unverified.
2. **Low — W1, W3, W5 outlooks.** The approach puts a white flare immediately above the sofa or beside it. The design asks to “Keep the window free of signs, bright screens and reflected pendant lamps” (docs/detail-notes/narae-data-centre-design.md:321–322). Isolate the bright band at the sill without further darkening the room. Its source could be outside.
3. **Low — W1 booth shell.** Hall/05 and room/07–08 show a continuous timber exterior with fine vertical relief. The entry view exposes teal panels between narrow uprights instead. DataCentreRooms.luau:222–240 uses `P.TealVelvet` for “BentBack” and separate “WalnutStay” pieces. Retain the upholstered interior and carry the oak treatment around the outside.

## Lounge views

| Capture | Grade | Compared with the pinned hall gallery |
| --- | --- | --- |
| W1 | B | 05 South outlook and room/08. Distinct slats overhead, dark toe and fluted sofa base against a quieter floor. Two bright patches above the back. The booth shell differs as described above. The wide shot cannot establish the Pagoda sightline. |
| W1seated | B | City windows remain visible between substantial dark diagonals. Three harsh white patches sit immediately beneath the rail, interrupted by the diagonals. The Jade Pagoda is not identifiable here. The camera’s correspondence to the specific end seat in the design at lines 301–308 is unknown, so this does not prove that ray blocked. |
| W2 | C | 12 South counter. Two rows of six stools, cups, rings and pendants read clearly. The window retains city detail. Displaced ribs dominate the gap. The second bench is obscured. |
| W3 | B | 13 East library. Books, cups, narrow task bars and facing upholstered benches read on both sides. Left window flare. The pale slab ends look cooler than the study’s oak desk. Side shelving is outside the frame. |
| W4 | A | 14 North lounge. Clear outlook, layered bases, facing groups and central padded sofa retain contrast under warm globes. The axial angle hides most low tables and their settings. |
| W5 | B | 15 West nooks. The short sofa, compact groups, plants, narrow opening and machine at right preserve the arrangement. The broad lower white strip dominates the window. Only part of the appliance is visible here. |

Round 2 W1 and W2 had pale yellow ceiling slats and washed-out timber. Round 3 gives clear dark gaps between slats, quieter wood and distinct trim. Round 2 W3–5 faced the hall or machine back, so the furniture comparison there is to the gallery. Cameras differ. In a Python/Pillow and NumPy check of the original round 3 JPEGs, pixels with all RGB channels at least 250 numbered 2,313 / 0 / 1,345 / 0 / 1,906 in W1–5 respectively, all within image rows 542–566 at the windows. This locates the glare only. It does not establish lighting settings or night visibility.

## Appliance fronts

Compared with room/07 Coffee, room/09 Self service and hall/15 West nooks. The single-purpose cabinet, left cup guides, centre dock and grate, right lever with wood grip, separate open return, vent and bilingual legends are legible. The oak is paler and the return larger than in the gallery. No cabinet face shows the strong window glare.

| Capture | Grade | Evidence |
| --- | --- | --- |
| coffeeFront.jpg | A | Dark signs and celadon jambs replace the yellow plates and timber sides in round 2 coffeeFront. The hopper, collar, handle, cup rim and black tray now separate clearly. Round 2 coffee.jpg showed the back only. |
| coldBrewFront.jpg | A | Continuous visible turns surround a pale cylinder. The small side valve, teal surround and clear spout distinguish it from coffee. The coil reads gold against silver rather than copper against blue. The left background corroborates the W2 rib displacement. |
| hotTeaFront.jpg | A | The jade kettle, arch and bent feed align with the outlet. Cream sides stay distinct from the rack. Warm lever grip is still readable against the pale lining. |
| cocoaFront.jpg | A | Two handles, shaft and paired paddles are distinct on the round churn. The vessel reads brass rather than the study’s copper, with extra mechanical detail and a clear wider outlet collar. |
| barleyFront.jpg | A | The flared, visibly stepped urn, banding, gauge, separate grain jar and walnut sides distinguish the station. The upper gauge marks have less contrast against the white urn than the lower marks. |

I viewed eleven round 3 and seven round 2 images, and the eight gallery PNGs identified above with Pillow. I checked pinned paths with `git diff --name-only 28f706cdd -- docs/narae-captures` (no tracked changes) and checked the relevant sources with `git show`. No matching round 2 fronts for W2–5. Rear service panels, precise seat count, actual avatar eye position, collision, night conditions and Play remain unverified. No Studio or performance checks. Drink interactions are outside scope.
