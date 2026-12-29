# Brief 91 · TestPlace2 night diagnostics · c48f69a3e

**C — targeted rework.** The overall wash is down. The desk and coffee machine still need light where hands would go. The owner’s dimmer treatment takes precedence over the gallery exposure.

## Findings

1. **Medium — controls fall into shadow.** `docs/prompts/91-data-centre.md:196` asks to “pick out equipment, controls, seating and routes.” At the workstation the bright floor draws attention away from the keyboard. At self-service the luminous strip above the dispenser leaves the labels below faint even straight on. Concentrate task light on the control surfaces while keeping the gaps dark.
2. **Low — weaker route cues.** The same brief at line 198 says “Retain legibility at thresholds and stairs.” From operations the opening is visible but both handles and the NARAE legend almost disappear. At the stair approach the two pale posts mark the opening better than the dark leading edge does. Pick out the edges and hardware locally.

## Views

Files are JPEG stems under `docs/91-captures/night5`. Comparisons use `night4` and the local `docs/narae-captures/index.html` gallery.

| View | Grade | Evidence and direction |
| --- | --- | --- |
| W1 | B | Compared with w1 the two warm booth pools now frame a darker centre. The centre bench silhouette loses the upholstery separation of room 08 South lounge against the two bright rectangles behind it. Preserve the booth pools and give the bench edge a little definition. |
| coffeeFront | C | The cup, hopper and lever are distinct. Unlike room 07 Coffee, CUPS, PULL and CUP RETURN are faint against black even at close range. Direct some of the under-canopy light across the labels. No night4 equivalent. |
| operations | B | Compared with desk, the left desk has a warm pool and the far opening shows grating. The handles and lettering lack the separation in room 01 South gallery. Keep the darker centre aisle. |
| deskClose | C | Compared with controls, the dial rim survives better than the keys and pad, which nearly blend into the mat. Room 02 Dispatch distinguishes each control. Shift the pool from the chair and floor onto the worktop. Inactive screens are outside this grade. |
| stairs | B | The grate reads through to the floor below and the rail posts locate the turn. The lip is dark. This angle hides the descending treads visible in night4 stairs. Grade covers the approach only. |
| rack | B | B09 and B02 read clearly, with a darker right bank and less washed tile than rackfloor. The right equipment faces lose some of the fitting detail visible in Service-aisle. Keep the aisle contrast and favour small highlights on the fittings. |
| liftR | A | Bright jambs frame a gold sill between the dark cabin and pale landing. The tile seam stops outside. The pale patch and crossing lines seen on the floor in desktopR are absent from this view. Keep the contrast. |
| liftW | A | The closed door seam, sill and side rails are distinct. Like lift in night4 this shows only the cabin side. |
| seamW | A | The open threshold has a distinct gold strip, dark apron and visible grate. The jamb lights terminate clearly. This downward view covers the join only. |

## Coverage

I inspected all nine night5 and thirteen night4 JPEGs with FFmpeg, including native-resolution crops of the desk and coffee labels. I compared the gallery studies above, hall 09 Core and hall 16 Rack crossing. Items 5 and 21 supersede the study’s lower lift arrangement. The local lift has no exact gallery counterpart.

FFmpeg signalstats on the same 220 × 100 pixel centre floor patch at x 820, y 770 measured mean JPEG luma falling from 86.9 to 31.6 in W1 and 140.2 to 53.5 in operations. These paired frames support the visible reduction in wash. They do not measure physical illumination.

This is a visual diagnostic for the supplied revision. No Studio access or independent revision provenance check. These frames cannot establish tread visibility along the flight, faces, other lounges, the passenger landing, motion, crossing clearance, daylight, global settings or performance.
