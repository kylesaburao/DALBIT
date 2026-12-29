# Brief 91 • TestPlace2 round 4 Edit screenshots

**Verdict — targeted rework.** The broad wash has receded. Keep the darker floors and recessed strips. The principal remaining issues are localized to the window, work surfaces and rack feeds.

## Findings

1. **Medium — W1 glare.** The two flares just over the centre sofa (roughly x830–930 and x1015–1090, y550 in W1.jpg) still bleach out the lower view between diagonal fins. They sit below the rail and behind the fins. The cause and effect at seated eye height are unverified. The design asks for a “glimpse of the skyline” (docs/detail-notes/narae-data-centre-design.md:310–312). Address that narrow line of sight within the approved local scope. Further room-wide dimming has little effect there.
2. **Medium — operations work light.** From the entry and inside the room, black pendant undersides merge with dark desk tops and controls, while the aisle is still the brightest surface. Compare operations.jpg and lighting.jpg with room/01 South gallery. Brief 91 (docs/prompts/91-data-centre.md:190–193) says “Preserve the task lighting on equipment and desks”. Put the contrast at the operator surfaces and fixture apertures. Static black display content is outside this finding under item 2.
3. **Medium — rack feed separation.** In busbar.jpg the A and B end letters are readable but both longitudinal runs now nearly disappear into their dark supports. Round 3 had clearly separated silver and gold runs. Design lines 663–666 ask the visitor to “Trace feed A and feed B”. Restore visible separation along the length while retaining the corrected roof label.
4. **Low — corner glass definition.** From the front and oblique angle the oak edge turns, but the opening reads like a row of posts. Only a faint shift at the far right suggests a pane. The lower light line nearly disappears. Item 19 (same brief, lines 174–177) requests “curved corner glazing” and “narrow light ribbons”. Give the returning edge and reveal a legible highlight while keeping the clear sightline. Pixels cannot establish whether a pane is absent.

## Matched views

A matches or exceeds the study, B minor differences, C rework, D major differences, F unusable. Names are JPEG stems in docs/91-captures/round4, compared with the same names under round3. Study numbers refer to docs/narae-captures. Mean image luma is rounded on a 0–255 scale, round 3 → 4.

| View | Grade | Luma | Visible comparison and direction |
| --- | --- | --- | --- |
| W1 | C | 106 → 88 | Room 08. Floor grain and curved slatted backs now read clearly. The rafts have lost the bright zebra pattern. Resolve the two flares above the sofa. |
| W2 | B | 105 → 87 | Hall 12. Both counters have distinct fluted fronts, the formerly displaced slats at centre are gone and the opening stays clear. The seat backs and bars remain close in tone. Pick out the counter edge. |
| blindWall | A | 91 → 65 | Item 21 supersedes the lower sign. Continuous timber rhythm across the former doorway, no plate, trim or legend. Open grating visible overhead. Keep. |
| ownerAxis | B | 89 → 68 | Hall 08. Rounded ends, layered edge, readable larger NARAE and darker base separate the room from the hall. The glass corners and fine light line still have little definition. |
| obliqueClear | B | 92 → 66 | Hall 01 and 08. Floor and ceiling turn together. The thin frame across the head improves depth. Keep visibility through the bay and bring out the return. |
| operations | C | 124 → 93 | Room 01. Recessed lines now sit in a wood ceiling. Benches resolve against the aisle. Pendant apertures and desk controls are still weak. |
| lighting | B | 108 → 78 | Hall 02. The bilingual threshold, edges and route through the room remain distinct with much less cream wash. Keep entrance level and separate the task areas. |
| engineering | B | 104 → 77 | Room 06 from the reverse side. Solid monitor back, continuous oak return, service blocks and recessed mat read clearly in silhouette. Dark back fittings blend together. Operator face ungraded from here. |
| coffeeFront | B | 92 → 70 | Room 07 and 09. Framed return replaces a pale cavity. Cups, bilingual fascia, pull lever and grille remain distinct. The dark brew head loses relief under the top lip. Concentrate light there. |
| busbar | C | 65 → 45 | Rack Distribution. A06 now reads upright, OPT and end letters survive. Keep the identifiers and restore separation of the long feeds. |
| heatExchangeClear | A | 79 → 64 | Design lines 667–671. Segmented metal elbows, collars and clearly separated silver and amber turns replace abrupt square corners. Retain those joints. Only the visible connections graded. |
| cart | B | 64 → 58 | Design lines 584–587. Drawer seam, handle and tray rim give the former box a service function. Wheels and adjacent bins still blend into the black floor. Separate at the lower edge. |

## Evidence limits

I inspected all 12 matched pairs and the gallery renders, including original-scale W1 and oblique corner crops, against items 1–22 at the supplied revision a622930c7. I used ls, git show and FFmpeg scale=in_range=full:out_range=full,format=yuv444p,signalstats with YAVG for each JPEG. Luma includes framing and geometry changes. These values describe the images only.

No independent build or time metadata in the JPEGs. No matched day/night pair, avatar faces, stair treads, W1 seated sightline, W3–5, other appliances, front engineering controls, direct cabinet detail, full cradle, entire grating or lift service graded here. No Studio access, Play, performance or global Lighting verification. Item 8 governs grates and item 5 governs lift locations. Item 2 defers AI displays. This visual sample does not certify the full scene inventory.
