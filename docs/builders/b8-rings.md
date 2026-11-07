# b8: the stadium rig's ring geometry

Brief 46 item 67 (thicker LEDs, thinner rings), folded with item 68 (b3's laptop) in one rebuild. The rig's older history
is in `s3.md`.

## Files
- `studio/context/seoul_production_rings.py`: THICKEN = BRIEF43_THICKEN (3) x THIN (0.6), the ring sections.
- `seoul_production_strips.py`: STRIP_T 0.6, STRIP_H 1.2, STRIP_BREAK_CLEAR 0.2, STRIP_MIN_RUN (rig.LIT_MIN_RUN),
  `strip_runs`.
- `seoul_production_rig.py`: RING_LINE_W (3 x LIT_W), `free_runs`, `carrier_corners`. LIT_W stays for the column strips.
- `seoul_production_checks.py`: `_check_strip_parts`, `_check_strips_carriers`.
- `studio/club/client/UndersideMap.luau`: a side's repeat test is (key, col, x, z), so both halves of a broken sample
  count; the line's move between one sample's halves isn't a change.
- Tests: `stadium_render_leds.luau` and the seoul_production tests.

## The geometry
| Ring | Faces | z |
|---|---|---|
| production (inner face kept) | 87.5-98.0 | 101.53-109.33 |
| secondary (outer face kept) | 63.2-68 | 103.93-107.83 |
| tertiary (outer face kept) | 48.73-52.33 | 105.2-108.5 |
| house 001 | 111.25-121.75 | 101.53-109.33 |
| house 002 | 135-145.5 | 101.53-109.33 |

Tops stay at the archive's heights (brief 43 answer 8), so cross members stay inside the bands and hangers' feet don't
move. Hung units rise with the undersides. House rings keep the 23.75 spacing from the production ring's mid.

## The strips
Centred on each band's mid height. Where a PA carrier crosses the secondary's outer face (the user's choice over moving
the strip), the strip is cut round it. 246 parts on 242 samples: 4 pieces split in two with one ShowSample on both, 4 more
one shorter part at the carrier end. Pieces 10 and 30 lose about 0.55 at the strip's end, under the 0.6 minimum, so that
stretch is dark. 30 runs, 15 saddles. Underside runs per ring: 50, 41, 36, 68, 72.

## Regenerating
`generate_numerics.py` refuses obsolete modules and removes nothing. When a change alters shared scene modules, delete
the `SharedFamilyScene*` files by name first, then generate; unchanged ones return byte for byte. Python 3.9.6 only
(`/usr/bin/python3`): 3.15 rewrites most plan files while still printing ALL PASS. A merge of numerics inputs makes the
data stale, so a landing needs a hold on those merges from the director.

## Item 75, the floor's bands
Matte brass: `Kit.SeoulStadium.Finish.FloorBand` (SmoothPlastic, Palette Brass's colour), `F_BAND` in `seoul_stadium_floor.py`. Live in MOONLIGHT at plan version ef8c6331da6c. The up-lights under the floor stay as built, since dancers passed; reopen only if matte brings the wash back.

## Item 77, the rings' ripple (client only)
`RingRipple.luau` (pure: phase from song position through `ClubBeat`'s public API, drops, re-aim), `StadiumRings.luau` (glue, binds through `RigWatch`, queues into StadiumRig's one `BulkMoveTo`), `Kit.ShowVenues.hanmadang.Ripple` (Travel 6, LagCycles 1/8, CalmBarsPerCycle 16, HighBarsPerCycle 4, EnergyCalm 0, EnergyHigh 0.6, EaseBars 4, DropStep 0.02, SlewMax 8). Rings, lines, strips, heads, lasers and bars ride; 15 hangers stretch, 36 cross members follow their two rings, 10 PA carriers slant to the still PA hanger. Lasers re-aim through `LaserFan`, heads through tilt, `BeamLimit` takes each ring's drop. Reduce motion holds at the top. Tests: `show/ring_ripple`, `stadium_render_rings` (item 65 over every ring laser, yaw, y and d). Only Play can judge the carriers' clearance and look, the ride under streaming and far-end steadiness.

## Item 81, the PA carriers' rams
A ram beside each of the 10 carriers: `seoul_production_rams.py`, 40 parts in `Frame > PaSteel`, ComponentType `pa_ram_fixed_bracket`, `pa_ram_sleeve`, `pa_ram_rod`, `pa_ram_ring_bracket`, Meta source id = carrier id, attributes `PaRamSpan` and `PaRamRing`. Hood sleeve and brackets, Stainless rod. `StadiumRings` moves them: the ring bracket rides, sleeve and rod lie on the line between the brackets. Rams are optional at runtime. `_check_rams` and `test_rams` cover clashes over full travel; least gap 0.083 (ring bracket to carrier). Only Play can judge the look.

## Live
Grafted in MOONLIGHT from main 81a92085, plan version 5e47d48c88b0, 2026-11-06: Production 100 chunks, Stadium 10. Stamps
`BuildVersion_Production` and `BuildVersion_Stadium`; the root's `BuildVersion` stays 78a322841ac1. Below, Roof, Site and
Towers showed 0 units. The user saved and published (2026-11-07, main 2e832d24).

## Open
- Known small miss: pieces 10 and 30 of the secondary's strip have a dark stretch of about 0.55 at the strip's end, under
  the 0.6 minimum run. For the user if it shows in the capture.
- Backups: MOONLIGHT `ServerStorage.SeoulGraft_46items67_68_Production` and `_Stadium`; TestPlace2
  `SeoulGraft_sync053bfb12_*`.
- Seen in Play on MOONLIGHT: the rams join, by eye (docs/DIRECTOR-HANDOFF.md "Seen in Play"). Item 67's strips at full level were not a Play item. TestPlace2 passed the broken samples on 053bfb12 (item 12).
- A `StadiumStrips` RingLines warning was in MOONLIGHT's console before the graft; not investigated.
