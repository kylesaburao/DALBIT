# Decision log

These are the decisions that shaped the board, in the order they were made. Each entry gives what was asked, what was done, and why. Wording in quotes is the client's.

---

## Round 0: first build from the brief

These are the choices made where the brief left room:

| Topic | Decision | Reason |
|---|---|---|
| Typeface | Montserrat 500 and Noto Sans KR 500 | Gotham isn't freely licensed. Montserrat is the standard geometric match, and both are on Google Fonts. |
| Format | 18 separate artboards on one canvas instead of a single 16:9 bitmap | Each tile stays editable, can be resized to its content and exports on its own. See [board-layout.md](board-layout.md). |
| Shared kit | One stylesheet for all tiles | Guarantees the brief's "consistent glass, type, rings and spacing across every tile". |
| Scene art | Drawn as SVG illustrations: a restaurant with a Seoul night skyline, and a walnut-and-brass lift cab | Hero, banner, tipsy and lift need "the scene behind … softly blurred"; photo mode needs it crisp. No photos are used. |
| Disc labels | Placed outside the disc | "SETTINGS" at 12 px doesn't fit inside a 64 px disc. Later made hover-only (round 1). |
| Placeholders | Invented only where the brief or code gave nothing | Listed in [placeholders.md](placeholders.md). |

---

## Round 1: first review (nine items, then two more mid-pass)

1. **"Spacing and overlap violation in the send UI."**
   - Send panels widened.
   - Text-to-control gap fixed at 16 px.
   - An automated overlap check was added and run on every tile.
2. **"In the invite image, the top row is not the same content width as the cancel … make the cancel button look different."**
   - Player names went into an equal 3-column grid at full content width.
   - A **cancel** style was introduced: a solid 16% grey fill. It now covers CANCEL, NOT NOW, KEEP SEAT 3, KEEP TABLE 12, SEAT 3 and EXIT.
3. **"Action buttons everywhere … should be the same width, with the text left-aligned."**
   - A fixed-width row action was introduced (112 px at the time).
   - Text was left-aligned. *This was reversed in round 2.*
4. **"Not enough content/hierarchy grouping in the PHOTO HUD."**
   - SPEED and FOV each became a group with their − value + controls.
   - Hints became key cap + action, separated by vertical rules, inside their own box.
5. **"The loading screen and all DALBIT text should say MOONLIGHT. Keep the Hangeul."**
   - The wordmark is now 달빛 MOONLIGHT everywhere: loading, tablets, board title and stylesheet comment.
   - The kit file in this package is named `moonlight.css`.
6. **"Fix the spacing/overlap violation in AFTER DARK."** The seventh category became a full row of its own in the tab grid.
7. **"Your orders HUD has 2 CHECKS and 2 JOINS which make no sense."**
   - Each card now has exactly one CHECK and one JOIN.
   - TABLE FULL is shown as a separate variant of the ORDER button alone.
8. **"In the staff menu, the columns widths are inconsistent."** Every staff row became an equal grid of 2, 3 or 4 columns.
9. **"Clearly indicate that the right-edge column text only appears when a button is hovered."**
   - Labels are hidden by default and appear on real hover.
   - The column tile gained a third state, C, showing a cursor over EMOTE with its label visible, plus a legend.
10. **"The GIFT TO … UI in MOON SHOP looks bad."** The opened item row was rebuilt as a list, with one SEND per recipient.
11. **"Section category buttons should look distinct from the buttons in the category that they own … applied everywhere."**
    - **Tab track** introduced: a filled track with no per-tab outline.
    - Applied to Menu categories, MOON tabs and the Dance tabs.

---

## Round 2

1. **"ORDER 3 should clearly communicate its meaning, i.e. ORDER 3 ITEMS."** Done everywhere it appears.
2. **"Weird text button alignment … all button capsules aligned with each other, and the text in the button is centre-aligned."**
   - Button labels are centred everywhere.
   - Row actions share one right-hand column.
3. **"BUY and GIFT … still has weird column inconsistencies."**
   - The opened shop row became labelled rows: FOR YOU with BUY, FOR SOMEONE HERE with GIFT, then GIFT TO with a SEND per player.
   - Every button sits in the same 120 px right column.
4. **"Moon Menu has button-internal spacing issues."**
   - Row action width raised from 112 to **120 px**, which gives the MOON prices 14.5 px side padding (see [calculations.md](calculations.md) §3).
   - The leading slot icons were removed to keep name space.

---

## Round 3: "You need to generalize spacing across every UI element"

The root cause was that the local stand-in font is narrower than Montserrat, so earlier checks under-measured.

- **Calibration:**
  - Five strings were measured from the client's screenshots, and the check now widens every glyph by 0.045 em, more than the worst case observed.
  - Details are in [rendering-and-verification.md](rendering-and-verification.md).
- **One spacing scale:** 4 / 8 / 16 / 20, with 16 px built into every text-to-control row (`.sb`).
- **Stepper:** the separate − value + buttons became one **120 px stepper** that lines up with the row actions.
- **`.sub`:** second lines tightened to .04em so the longest English gloss fits with spare room.
- **Staff BANNER:** the text box went full width with SEND below it.

---

## Round 4: independent review (30 findings)

A separate reviewer judged every tile against the brief and the amended rules. Applied:

| # | Finding | Fix |
|---|---|---|
| 1 | Captions and notes rendered at 16 px (a stylesheet specificity bug) | Reset rewritten as `:where(p,h1,h2,h3)` |
| 2 | Slider rails collapsed to 2 px; AMBIENCE knob overhung the rail at 100% | `flex:none; align-self:stretch`; knob travel inset (calculations §6) |
| 3 | "LOADING" at 56 px can't fit a 232 px lift panel | Variant drawn inside a real lift panel at 24 px |
| 4 | Selected tabs still had a ring like chips | Solid LED fill with ink text (violet in Dance); track padding and gap 4; concentric radius 20 |
| 5 | Lit SEND in send mode actually cancelled | Title button becomes a grey CANCEL; refusals drawn as one-row strips |
| 6 | 120 px action rule only half applied | Two documented patterns: row action 120 px, and card footer full width or halves |
| 7 | Off-scale gaps (6, 10, 12, 14) | All moved onto 4 / 8 / 16 / 20 |
| 8 | Text under 12 px in game UI | Tags, ticks, prices, photocard back, tablet header and key caps all 12 px |
| 9 | Staff states contradicted the lit chips | TIME reads GOLDEN; DRONES reads LIVE with a STOP button |
| 10 | One-of-N settings looked like actions | Staff time, rain and crowd (and, at the time, tracks and acts) moved into tab tracks |
| 11 | Header meta switched strength with no rule | Meta and states at 50%; only PAUSED is full strength |
| 12 | Two highlighted-row treatments | One `.hirow` token |
| 13 | Status drawn as a button; EQUIP stayed lit when worn | OWNED and SENT are plain text; the worn item's button reads WORN |
| 14 | Two key-cap styles | One `.key` cap; gestures written as words |
| 15 | Board notes inside game panels | Moved outside; in-game hints restyled as 12 px UI text |
| 16 | Uneven row pitch in the menu samples | Each section wrapped (heading + rows, 8 px) |
| 17 | Two second-line styles | `.sub` everywhere |
| 18 | Prompt cards padded differently | Default panel padding for both |
| 19 | Order card layout jumped between states | Bars kept in every state |
| 20 | Dance tick labels off their notches; scrollbar spanned the panel; uneven chip widths | Labels positioned at notches; scrollbar beside the list only; equal padding on all tabs; CLASSIC 3 at normal width |
| 21 | Too many pill sizes; banner looked like a toast | Two pill sizes; banner became a 28 px LED strip with a lit bottom line |
| 22 | AFTER DARK dashed outline | Plain 20% tab with a crescent icon |
| 23 | Emote page counter format; MOON page chips had no names | "1 / 2"; small wheel 320 px with named 72 px chips |
| 24 | Column tile letters misaligned; uneven columns; label gap | One letter row, equal columns, 8 px label gap |
| 25 | "NO ONE ELSE IS HERE" vs "NO ONE ELSE HERE" | Unified to NO ONE ELSE HERE |
| 26 | Tablet text tight to the screen edge | 0 WON at 48 px; brass radius 12 |
| 27 | Photo plate: mixed control heights, nested bordered box | All controls 48 px; groups fill-only; hint box replaced by a rule |
| 28 | Tipsy levels 1 and 2 indistinguishable | Bands of 24, 48, 72 and 96 px at .6, .75, .85 and .95 |
| 29 | RUN disc had a label, JUMP didn't | Both icon-only |
| 30 | Loading lockup bottom-heavy | MOONLIGHT tracking .24em → .16em |

Where the review was not followed:

- **Card-footer buttons stay full width or halves**, not 120 px. Labels like KEEP TABLE 12, SEAT 3 and WAIT FOR DELIVERY can't fit 120 px. Both patterns are documented in [design-system.md](design-system.md) §5.3.
- **Photo mode keeps a soft fill behind each control group.** The reviewer suggested removing it, but the client had asked for clearer grouping there.

Left for the client to decide, because both follow the brief as written:

- **HOLD under the album:** whether a button is needed for a hold gesture. The hint text was removed in round 7, so HOLD is now the only cue.
- **Lit SWITCH and JOIN:** these use the lit "selected" look to mean "primary choice".

---

## Round 5

1. **"There can be linear number visit act options, and linear number of Music options per music section … Music eclipse could have 20 tracks."**
   - Tracks and acts moved out of tab grids into a **scrolling list box**.
   - It is fixed height, shows 3 rows and has a scrollbar, so it works for any count.
   - The sample counts show it: HALL 6, HWA 9, ECLIPSE 20 (scrolled to tracks 12–14), VISIT 12.
2. **"Don't add X OF N count."** Section headers show only the current item (TRACK 2, ACT 2) or PAUSED.

---

## Round 7: final correction

1. **Remove "HOLD A CARD TO FLIP IT".** Removed from the album. The HOLD button stays, as in the brief.
2. **Remove the "SAVING …" text.** The brief's "SAVING OFF" line under the MOON total is gone from all five MOON panels.
   - In its place, a small warning icon sits at the right end of the header row, showing only while saving is off.
   - The icon is a 22 px rounded triangle with "!" in LED 100%, labelled "Saving off" for screen readers and on hover.
   - With saving on, the header shows only the total.
3. The MOON shop and album tiles were trimmed to their new content heights (824 px and 872 px).
4. The canvas and this package were regenerated.

## Round 6

Packaging: this ZIP. While packaging, the last "DALBIT" (an invisible comment in the stylesheet) was changed to MOONLIGHT, both in this package and on the live canvas. The stylesheet file is named `moonlight.css` in this package.
