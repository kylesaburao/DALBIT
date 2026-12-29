# Brief 91 · First round lift views · 9bc283351

Visual review of four local JPEGs under docs/91-captures/. I viewed each original and checked its dimensions with `file`. All four are 1862 × 1080. Phone identifies the supplied layout. The images do not establish device resolution or touch behaviour.

| View | Grade | Evidence and direction |
| --- | --- | --- |
| house91.jpg | B | At G the side panel shows 152 NARAE above 151 MOONLIGHT, 150 LOWER and G STREET. Both door keys fit. Floor codes shift sideways with name length, especially 151 versus G. Give codes a common left edge. |
| house91phone.jpg | C | All four destinations remain legible and clear of RUN and the icon stack. Both OPEN and CLOSE outlines end abruptly about 676 pixels down the image, above the panel bottom. Fit both complete rings with the same bottom inset seen on the two-stop phone panel. |
| local91.jpg | D | The W header, W WALK and R RACKS clearly distinguish this car. Both door controls fit. The physical approach dominates the grade. A wide opaque centre strip between narrow grates joins a solid apron at the open car. Carry visible gaps across the full approach up to the sill. Bright ceiling strips and a white car frame a nearly black jamb and dim call plate. Bring local light onto the plate and doorway edges. |
| local91phone.jpg | B | The W header and both destinations fit, with complete paired door rings and a clear gap to adjacent controls. The short W and R codes sit against their names in the middle of wide keys. Use the same separate code column as the passenger bank. |

## Findings by priority

1. **High** — The local landing blocks the view down on the final approach. Brief 91, docs/prompts/91-data-centre.md:79–82, explicitly includes “the lift approach” and excludes a “centre plate”. Preserve the car sill and guards.
2. **Medium** — The house phone view cuts off both door controls along their lower edges. Compare the paired “OPEN” and “CLOSE” keys in docs/ui-spec/88/activity.js:69 and the intact local phone pair. The labels remain readable.
3. **Medium** — The local call plate is difficult to distinguish against the wall from the walk. Keep illumination local per docs/prompts/91-data-centre.md:88–92, “local fixtures in the data centre only”.
4. **Low** — All four views centre the entire destination string. The board specifies “text-align:left” for the code at docs/ui-spec/88/activity.js:67. Separate the code, name and selection space while preserving the stop choices in docs/prompts/91-data-centre.md:60–67.

**Ungraded** — Selected calls, travel arrows, LOADING, motion, the lower landing, the house arrival at 152, all six cars and precise bilingual sign text are unseen or too small to judge. These stills establish no operational result.
