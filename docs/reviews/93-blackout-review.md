# Brief 93 curtain and bedroom cinema review

**Pass after one correction.** No open findings for items 83–84, 91 or 113–117 in the reviewed sources. I compared the work against `ac750af48` and tested the curtain build at `d241e21b7` together with the cinema runtime at `32695124b`. Both worktrees matched those commits.

## Resolved finding

**1. Medium, item 91.** At `273f41506`, `studio/services/ServerScriptService/Residence93Circuits.luau:221–224` selected each blackout with `if blind:IsDescendantOf(chamber) then`. The east window south of the Hearth partition sits in the sitting room. Its pocket shares the bedroom model. With all curtains open I activated the bedroom preset on the assembled fixture and saw three closures, including the sitting-room control at U63.086 V31.304. Its neighbor in that room stayed open.

Use the room assigned to the paired sheer for the bedroom preset. I verified this change at `32695124b`, `Residence93Circuits.luau:211–218`. Only the north and diagonal bedroom blackouts closed. The OLED turned on and only the three bed lights dimmed. Switching off restored the prior settings. The movie fixture also passed interrupted strokes, mixed settings and manual operation of the east curtain while the preset was active.

## Independent offline evidence

- **Exterior coverage.** I matched the actual folded targets to 24 frame heads, 48 jambs and four partition seals. I divided each opening at the projected curtain and return edges and checked both layers over every clear interval at each height. All 31 pairs covered the glass, including both chamfers, the 0.70 m Studio B and 0.90 m sitting-room sidelights, and both levels of the 1.16, 9.00 and 1.20 m conservatory spans. The 727 translucent black folds and 727 opaque folds all mapped to exterior openings.
- **Travel.** I bound the installed motors and projected their folds at fractions 0, 0.3, 0.5, 0.8 and 1. Each course kept its fixed edge and continuous seams. The stroke changes width and position along the frame only. From the room, the sheer stays in front of the blackout. The minimum separation between fabrics and the minimum distance from blackout to the surveyed inner glass were each 6 mm. All 62 swept volumes cleared the fitted-room contact check, including the 338 other moving fittings.
- **Controls.** I exercised 80 slide bindings for 62 independent curtain targets and two projection rollers, with reversals. Eighteen group commands changed only the sheers in their selected rooms. The cinema's separate projection blind remains on the room side of the reveal and retains its wall and eight seat controls. The cinema window has its own sheer and rear blackout. The standing reach fixture passed all 62 individual curtain keys and nine group keys.
- **Suite 01.** The rug binding clears the moving cloth by 57.6 mm. The console and both planter lips clear it by 62.6, 117.6 and 75.6 mm. The 2.00 × 0.72 m area perpendicular to the window stays clear on the rug. The suite furniture source is unchanged.
- **Recovery.** I built the prior curtain modules directly from `ac750af48` in the assembled fixture, then used `prepareBlackouts`, `install` and `restoreBlackouts`. The seven-page preview held 1,003 incoming rows for 392 outgoing pleats. The fixture went from 88,143 rows to 88,754. All 56 existing slide controls retained their original targets. Coverage passed after installation. Restoration reproduced the original snapshot byte for byte. The focused fixture separately passed two installation and reversal cycles, duplicate rejection, a stale rocker and a wrong journal.

## Method and limits

I used `git diff`, `git show`, `git status` and `git diff --check`. I used `python3 -B` with `studio/gates/luau_bundle.py`'s in-memory `bundle_text` and `luau -O2 --codegen` to select the window, contact and Suite 01 checks from the residence fixtures and run the geometry and motor probes. I ran `residence93_movie.luau` with its three source arguments and `luau studio/services/ReplicatedStorage/DalbitShared/tests/residence93_runtime.luau`.

This review was offline and scoped. The counts are mock assembly results. I did not inspect Studio, existing recovery journals, live snapshots, locks, rendered lighting, prompt selection or Play. Opaque fabric coverage establishes visual occlusion in the geometry model. The cloth has shadow casting disabled. No plan generation, broad suite or delivery gate ran in this review.
