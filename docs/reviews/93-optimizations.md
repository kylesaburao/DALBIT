# Brief 93 residence optimizations

**Offline verdict — pass.** I found no actionable defect in `a039e661e..2594895b3` against [items 58–59](../prompts/93-residence-detail.md#latest-owner-direction). The two changed floor models account for the full reduction of 4,506 parts. The client does less repeated work in the tested scenarios. Lighting and HTTP settings are unchanged.

## Geometry and construction

I checked the dining and pier requirements against the floor schedule, [entertainment notes](../detail-notes/93/entertainment.md), study 02 sheet 04 and furnishing study 03 sheets 03–04. I used the drawings' text and callouts. I rebuilt both revisions in the offline fixture.

| Measure | Base | Reviewed |
| --- | ---: | ---: |
| Dining parts | 4,216 | 2,014 |
| Piers parts | 3,456 | 1,152 |
| All floor parts outside the hall | 21,997 | 17,491 |
| Residence parts | 86,183 | 81,677 |
| Structural locks | 29,813 | 25,307 |
| Union instances | 24,063 | 26,316 |
| Seats | 371 | 371 |
| Lights / shadowed | 615 / 507 | 615 / 507 |
| Fixture union / subtraction calls | 2,355 / 1,070 | 2,293 / 768 |

I substituted the base revision's actual floor constructor and plan into the comparison fixture in memory. The comparison covered all 21,997 original cuts. I traced the five dies through their operands to the revised copies, checking positions, dimensions, orientations, materials, tones and floor flags. The two dining hands had 565 and 536 copies. The other 913 dining pieces matched individually. Each pier band had 384 sectors, with the two stone finishes still alternating. Only Dining and Piers were staged. The floor tests also checked the pier and basin exclusions and local overlaps.

For the rest of the residence I sorted each part or light's `Snapshot.line` with its name, lock and query flags and used `Snapshot.sum` on the newline-joined rows. Both revisions yielded 79,126 rows and checksum 438315255. The sorted light lines alone yielded 964504262 on both. The full assembly passed the anchor and structural lock checks, 371 occupied seat checks, 337 moving strokes, the 4 m ring, 6 m galleries, 16 piers and both approaches to 54 doorways. The reviewed construction frame produced 82,292 snapshot rows and checksum 587352799.

The 68 fitted planters kept 1,360 sprays. Their shared stock took three operations instead of 204. I also interleaved two yielding builds and a failing nested build. Each used its own spray, resumed on the correct stock and released it once. The three crescents retained their seat pairs and profiles. Their final radial cuts fell from 105 to 21, each with one additional outside cut. Together these savings offset the five floor dies, for 364 fewer construction operations. The inventory fixture requested no full path for a valid part and identified the part on both anchor and lock failures.

## Client behavior

I ran the same instrumented scenarios on each revision.

| Work in the fixture | Base | Reviewed |
| --- | ---: | ---: |
| Distance writes after binding, 576 distant controls over four scans | 2,304 | 0 |
| Offer writes per unrelated choice arrival or ownership change, 371 offers | 371 | 0 |
| Offer writes for Sit followed by SeatPart | 742 | 371 |
| Static scenery pose writes in one mounted mirror frame | 48 | 0 |
| Velocity reads / distance tests for four players, two outside both doors' vertical range | 4 / 8 | 2 / 4 |

The prompt fixtures exercised fresh sightlines, competing controls, range loss, late targets and occupants, a seat change, death, respawn and teardown. Server ownership and proximity checks remain in place. The mirror retained camera and avatar motion, updated moved and rotated scenery and dropped removed or behind-glass copies. The door bounds include the wake limits, refit on streaming changes and allow the hold and closing stroke to finish with no candidates. The independent door rules test covered reversals and angled approaches.

## Reproduction and limits

I ran `git diff --check a039e661e..2594895b3`, `luau studio/build/tests/residence93_finishes_plan.luau studio/build/tests/residence93_finishes_cut.luau` and `luau studio/services/ReplicatedStorage/DalbitShared/tests/residence_door.luau`. I used `python3 -B`, `luau_bundle.bundle_text` and `luau -O2` over stdin with the source lists in the seven changed test headers. These were `residence93`, `residence93_finishes`, `residence93_south`, `residence_furniture`, `residence93_stream`, `residence93_reflection` and `residence_door_client`. I resolved the shared source links and inlined their dependent modules in memory. For comparisons I supplied the changed base sources from `git show`. All ten focused tests passed.

This review was offline. The geometry fixture records operands and bounds. Studio triangulation, visible grain and seams, world checksums, live locks and joints, streaming, player input, frame time and memory remain unverified here. I did not run Studio, unrelated plan generators or broad suites.
