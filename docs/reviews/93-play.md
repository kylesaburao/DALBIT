# Brief 93 in MOONLIGHT Play

## First run after the receiving insert

The server and client startup checks and the check on 167 found no
game script errors. Studio logged TexturePack failures on both sides,
so material rendering may be incomplete. The player selected dry Noon.
The call on 151 opened a passenger car. The avatar stopped short of the
sill and used the direct test destination for the residence.

### Bedroom 02

The player observed Sit, Sleep while seated and Sit Up while sleeping.
The side view showed the body and feet supported on the mattress. The
head descended from 3.37 to 0.99 studs above the rest reference over
0.56 s. A reversal 290 ms into motion had a maximum observed step of
0.11 studs. The hands stayed visibly raised after two seconds and the
player landed back in the seat after jumping vertically.

| Prompt | Desktop, px | Phone override, px |
| --- | --- | --- |
| Sleep | 130 × 52 | 116 × 44 |
| Sit Up | 141 × 52 | 126 × 44 |
| Auto | 122 × 52 | 109 × 44 |

The first simulated click missed. Correcting the 58 px Studio inset
gave a consumed input and button activation in both layouts. The player
also used F. The two rest labels fit and the prompt stayed enabled.
The six local smoke93_02 images show the poses and screen controls.
Studio excludes world billboards from captures. The table records live
properties. The 844 × 390 override changes the HUD and control sizes,
while the world still projects into the 1020 × 591 viewport. These
checks do not establish every camera angle or physical phone behavior.

The second jump left the seat clear through 1.5 s and a subsequent
read. E seated the avatar again. There was no evidence of a script
forcing the player back onto the bed. The two native seats accept touch.

Auto changed to Evening without a Scene prefix. Both lamps dimmed from
0.66 to 0.30. Brightness exceeded its desktop label by one pixel. The
drawer opened, closed and reopened. A tea cabinet reversed at 1.13 studs,
returned to zero and subsequently reached 1.44 studs. The sheer deployed
and retracted. The study door travelled 6.03 studs straight and diagonally,
moving 1.4–1.56 studs per 0.10–0.11 s in the middle. The player paused
at each approach and then crossed. The straight approach paused until
about 1.9 s despite full opening by 0.88 s.

The shower glass hid the spray in exterior views. From inside the
enclosure twelve jets ran from the underside of the head at Y343.1467
to the tray at Y336.166656. The WC offered only Sit. The first vanity
view showed no reflection at an oblique angle outside the crop limit.

### Gym and listening room

Lie Down and Sit Up kept the feet towards the free end of the press.
The two transitions had at least 0.452 studs of clearance to the bar.
The active labels fit in both layouts.

The player switched on the record and visited both groups of seats,
including the rear pocket and a jump to Y344.4 there. The test required
a position shortcut for the last few studs. Over 85.59 s, 990 observations
showed the track advancing with 14 emitters, 44 connected wires and a
summed gain of 0.150. The listening audio player was absent beyond the
closed vestibule. This tests signal routing without a listening judgment.
Recline also exceeded its desktop label by one pixel.

### Remaining observations

The end seat in karaoke faced the lit TV and the track advanced from
4.37 to 17.98 s. The close mirror view activated the reflection and a
viewport containing 70 descendants. The cloned head moved from X−1.492
to +0.219 when the player stepped sideways. The image did not resolve
the likeness. In the garden the player saw water and stepping stones,
crossed to the breakfast seating, switched Auto to Evening and opened
a kitchen drawer.

With rain enabled, 104 of 104 monitored building and park outputs were
muted in the residence. No flash occurred. The thunder ambience mixer
read 0 in the apartment and 1 at a data centre rack and on 151. The
mixer alone cannot establish whether a strike is suppressed. See the
[offline checks](93-runtime.md).

The server logged one untraced "Sit : This Seat is occupied" at
+1356.006 s near the breakfast crossing. A test probe also attempted
GetPivot on a folder and was corrected. There were NPC NoPath warnings
on 150. PlayKit restored three changes without failure and Studio
returned to Edit.

## Corrections after the first run

At ff52596a7 the label columns make room for font rounding inside
unchanged controls. The sleep and upright arm targets depend on the
support. Paired reaches now account for the distance between seats.
All 112 selected suites passed. The [independent review](93-runtime.md)
includes both custom avatar and narrow chaise limitations.

A separate replay of 100 passive contact and weld changes issued no
scripted Sit calls. The isolated warning remains unattributed.

## Visual corrections before the second run

The independent review examined 108 images, two per opening. It
identified thin foliage, unreadably dark wardrobes and lap water
that looked like an empty basin. The first detached trial left the
installed room intact after a measured wardrobe trim gap fell below
0.0099 studs. A slimmer housing gave 0.010388 studs of clearance in
the repeated measurement. The fixtures have no touch, collision or
query interactions. Studio pads their physical bounds past the visible
surface. The corrected installation at 3f35bfe7e preserved all 1,061
references, including the eight spa jet connections.

The owner accepted the wardrobe appearance and requested closeout.
The revised foliage is visible in the study. The spa surface is a single
part per basin but the lap pool shows an unexplained colour boundary in
the entrance view. See the [paired views](93-interior.md).

## Scope remaining at close

The passenger transfer, paired avatar operation, all four guest bath
walks, upper retreat, sauna jump, soak and jet controls, DJ cue and sync,
cinema roller, drink mixing, all daylight seams, garden water movement
and a live thunder strike were not verified in Play. The karaoke screen
was on but glasses partially obscured the captured view. No physical
phone test or direct listening comparison was made.

## Final focused run and owner publication

Startup and in-room checks showed no game-script error. The initial
client log command used an incorrect PlayKit path and succeeded after
correction. In Bedroom 02 the player sat, slept, sat up, reversed quickly
and jumped out. Sit returned. Four side views in the desktop and phone
layouts show the arms down beside the body and the torso above the pad.
Brightness measured 85 × 15 inside 92 × 52 with TextFits true on desktop.
The player stopped before repeating phone Brightness or either Recline
measurement and skipped the final console read. PlayKit restored two
changes with no failures. The director independently confirmed Edit mode.

The owner reported publication after the return to Edit. No published
server was tested.

## Items 58–59, 1 January 2027

The fresh MOONLIGHT playtester checked the installation at `2594895b3`.
Startup, arrival and final checks found no game-script errors. Studio
reported 55 texture-packing failures, so some finishes may have been
missing. The tester confirmed Noon and rain off.

- The player walked 19 studs over continuous dining chevrons past D1
  with the bands intact. Bedroom 02 opened and closed as the player
  crossed. Leaf spacing went from 3.33 to 10.06 and back to 3.33 studs.
- The vanity drawer opened. Its prompt disappeared at 8.15 studs and
  returned as “Close Drawer” at 3.13 studs.
- The bed offered Sit, Sleep and Sit Up. Jumping clear emptied the seat
  and the Sit prompt returned on approach.
- The bath mirror followed the player. Relative player X moved from
  −0.01 to 0.64 and reflected head X from 0.01 to 0.66.

Play stopped and Studio returned to Edit. The owner reported “Published”.
No published server was tested. The [offline comparison](93-optimizations.md)
measures work in fixtures. No frame rate or memory gain was measured.
