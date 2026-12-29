# NARAE camera cost in TestPlace2

The owner reported lag when moving the Studio Edit camera after the second
round of construction. We measured four fixed directions in the same scene.
The figures below are medians across 12 RenderStepped samples per direction.
The camera was aimed each frame and its direction checked. Coordinates use
the hall study U, V and height in metres. Frame time is the observed interval
between frames. CPU and GPU timings overlap.

## Round two · 655e0ab3c

| Camera | Eye | Aim | Scene triangles | Draw calls | CPU ms | GPU ms | Frame ms |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Cross hall | 31,−38.55,6.95 | 0,0,1.55 | 248,679,774 | 248 | 108.65 | 116.19 | 110.08 |
| Lounge looking in | −30,−39,6.55 | 0,0,4 | 234,567,832 | 250 | 100.98 | 107.84 | 102.27 |
| Lounge looking out | −30,−39,6.55 | −30,−46,6.55 | 16,220 | 43 | 7.87 | 5.62 | 8.31 |
| Aisle | 31,−38.55,1.55 | 37,−38.55,1.55 | 2,871,356 | 113 | 7.84 | 5.52 | 8.34 |

The same lounge eye point changed from about 10 fps facing the interior
to about 120 fps facing out. Cross-hall views merit the first optimization.
These samples do not isolate individual objects or predict Play on other
devices. The scene already uses cloned union templates. Reducing instance
count alone could leave the triangle cost high. Compare the same views
after simplifying repeated geometry and check close-up detail separately.

## Round two · Play at night

In a separate TestPlace2 Play run with rain off, the client camera at world
(1362,127,−210) facing (1415,108,−291) across racks measured 64.8 to 83.0 ms
over 12 frames, median 69.4 ms. Facing the adjacent wall took 7.5 to 9 ms.
The camera differs from the Edit samples. Recheck each separately.

The player called a passenger lift at 151, boarded with PlayKit and reached
152 via G. Both door controls fit the desktop and simulated phone layout
(844 × 390, inset 58). The player stood on Walk12 and W1 at Y 125.8, rode
the local lift W to R in four seconds and walked along B16 at Y 107.8.
No game errors were reported. The tester corrected a viewport argument
error in the test harness. The run ended in Edit.

## Isolating the walkway and rack costs

The owner noticed lag with the grating in view. In the same attached
round-two interior, the tester temporarily removed just the 6,744 visible
bars and ties, the Racks group, or both. Each view used a 70° field of view,
one second to settle and the same 12-frame median procedure. The camera
position and look vector had zero measured drift. The second view looks
through a grate from (14,−28.6,6.95) toward (15,−28.6,5.25).

| State in test order | Across hall ms | Hall triangles | Above grate ms | Above grate triangles |
| --- | ---: | ---: | ---: | ---: |
| Both visible | 109.35 | 247,297,554 | 12.95 | 9,587,026 |
| Hide bars and ties | 101.72 | 238,158,444 | 12.29 | 9,643,490 |
| Hide racks only | 8.34 | 282,302 | 8.99 | 34,578 |
| Hide both | 8.33 | 199,933 | 9.03 | 32,618 |
| Restore both | 108.12 | 248,508,435 | 10.46 | 9,586,776 |

Racks account for most of the cost across the hall. The change when hiding
bars alone includes any difference in visibility of equipment behind them.
The smaller overhead change falls within the variation between initial and
restored samples. The diagnostic used static views in Edit. Continuous pans
may have other costs. Camera, original parents and instance identities were
verified after restoration.

## Round three · 28f706cdd in TestPlace2

The installed interior has 62,997 anchored parts, including 45,573 unions,
and 165 enabled local lights. The same four Edit views used field of view
70 at ClockTime 14.5 with no aim drift. A reverse view was added.

| View | Round two ms | Round three ms | Scene triangles | Draw calls |
| --- | ---: | ---: | ---: | ---: |
| Cross hall | 110.08 | 52.918 | 120,349,738 | 415 |
| Lounge looking in | 102.27 | 52.134 | 116,915,073 | 360 |
| Lounge looking out | 8.31 | 8.350 | 19,250 | 55 |
| Aisle | 8.34 | 8.332 | 1,693,776 | 104 |
| Reverse | — | 56.505 | 126,779,665 | 438 |

The cross-hall median fell 52% with several simultaneous geometry and
lighting changes. That leaves about 19 fps across a wide view. The owner
noticed a substantial improvement in camera movement. These are short
local observations in Studio. They cannot attribute savings to one change.

## Temporary rack comparison · 62c13b5b4

Separating the front, overhead and rear groups retained the input pieces.
It added 12,018 instances and increased the number of minimum-thickness
groups from 6,450 to 11,692. Those groups can differ from the intended
geometry because Studio clamps thin dimensions to 15 mm at this scale.
The alternate rack set was removed and the original was restored.

| Camera | Control before test ms | Split groups ms | Split triangles |
| --- | ---: | ---: | ---: |
| Cross hall | 55.83 | 51.785 | 117,415,518 |
| Reverse | 57.95 | 57.501 | 122,968,124 |

The reverse view showed little change and the original cross-hall sample
was already 52.918 ms. The observed gain was too small to justify the extra
parts and clamping. The comparison used a temporary rack swap in Edit.

## Round four · a622930c7 in TestPlace2

The original grouped cabinets remain. The visible interior now has 63,238
parts and 45,884 unions. A further 105 broad light sources were halved
relative to round three. The 10 lounge canopies carry 44 recessed lines
among 293 slats. The lower core retained the plain oak wall.

| View | Frame ms | Scene triangles | Draw calls |
| --- | ---: | ---: | ---: |
| Cross hall | 47.191 | 106,257,495 | 467 |
| Lounge looking in | 54.088 | 117,183,720 | 407 |
| Lounge looking out | 8.354 | 23,366 | 76 |
| Aisle | 9.136 | 1,698,190 | 110 |
| Reverse | 57.983 | 126,993,422 | 517 |

The wide reverse view and the view from inside the lounge remain expensive.
Across-hall improvements do not generalize to all views. See the
[matched camera grades](91-grade-4-edit.md) for remaining visual issues.

## Round five · c48f69a3e in TestPlace2

Aimed spotlights replace the 110 broad emitters. Of 181 local lights, 59
cast shadows. The 127 new spots and 11 lift spots account for 138 of the
181. The remaining fixtures include 15 surface and 28 point lights.

| View | Frame ms | Scene triangles | Draw calls |
| --- | ---: | ---: | ---: |
| Cross hall | 54.378 | 112,507,344 | 489 |
| Lounge looking in | 57.581 | 120,406,982 | 420 |
| Lounge looking out | 8.669 | 23,414 | 76 |
| Aisle | 8.416 | 1,712,620 | 110 |
| Reverse | 63.845 | 127,298,935 | 536 |

The matched cross-hall view took about half the time of round two and
more time than round four. The reverse view still took 63.845 ms per
frame, about 16 fps. Additional furnishings, geometry and lighting changed
together. These Edit timings cannot predict a player's frame rate.
