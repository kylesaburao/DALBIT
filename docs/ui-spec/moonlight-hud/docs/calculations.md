# Calculations

Every number that was derived rather than taken from the brief, with its working. All boxes use `box-sizing:border-box`, so a panel's width **includes** its 2 px border and 20 px padding.

> **Content width** = panel width − 2 × 2 px border − 2 × 20 px padding = panel width − 44 px.

| Panel | Width | Content width |
|---|---|---|
| Settings | 240 | 196 |
| Lift | 232 | 188 |
| MOON | 384 | 340 |
| Menu, Send, Orders, Invite, Rooms | 440 / 420 | 396 / 376 |
| Staff | 460, plus 8 px extra right padding for the scrollbar | 408 |

---

## 1. Font-width calibration

The build environment couldn't download Montserrat, so local renders and checks use DejaVu Sans. To keep the checks honest, five strings were measured from the client's screenshots of the live canvas (real Montserrat). They were compared with DejaVu Sans at the same size and tracking:

| String | Size / tracking | Montserrat (measured) | DejaVu Sans | Extra per character |
|---|---|---|---|---|
| PORK AND BEEF FOR THE TABLE | 12 px / .06em | 226 px | 213.9 px | 0.0375 em |
| MOONLIGHT SET | 14 px / .08em | 137 px | 131.8 px | 0.0288 em |
| ORIGINAL, SERVED ICE COLD | 12 px / .16em | 226 px | 222.5 px | 0.0118 em |
| INVITE TO YOUR TABLE | 12 px / .16em | 180 px | 176.2 px | 0.0160 em |
| PRIVATE ROOMS | 12 px / .16em | 127 px | 122.7 px | 0.0274 em |

The check adds **+0.045 em per character** to every element before measuring. That is wider than the worst observed case (0.0375 em), so a layout that passes locally has margin with the real font. Screenshot scale was taken from known widths: a 36 px stepper button measured 62 px, so ×1.72.

---

## 2. Row width budgets

### Menu item row (440 panel, 396 content)

| Part | Width |
|---|---|
| Glyph column | 24 px |
| Glyph-to-text gap (s) | 8 px |
| Text-to-control gap (m) | 16 px |
| Stepper | 120 px |
| **Text budget** | 396 − 24 − 8 − 16 − 120 = **228 px** |

The longest English line is "PORK AND BEEF FOR THE TABLE". At the `.sub` tracking of .04em it measures 226 − 27 × (0.06 − 0.04) × 12 ≈ **219.5 px**, which leaves about 8.5 px spare. That spare is why `.sub` tracking is .04em and not .06em: at .06em the line ran into the stepper, the issue the client flagged.

### Send row (440 panel)

Same layout: glyph 24, gap 8, gap 16, action 120, so a 228 px budget. The longest line is "OMIJA AND PEAR, NO ALCOHOL" at about 214 px, about 14 px spare.

### MOON shop row (384 panel, 340 content)

| Part | Width |
|---|---|
| Name | 340 − 16 − 120 = **204 px** budget |
| Longest name, LACQUER CHOPSTICKS | 14 px .08em, about 176 px; about 28 px spare |

The leading slot icons were removed to free 32 px. The CHOPSTICKS and CUP headings already name the slot.

### MOON tab track (5 tabs)

- Track inner width = 340 − 2 × 2 border − 2 × 4 padding = **328 px**.
- 4 gaps × 4 px = 16 px, so each tab is (328 − 16) / 5 = **62.4 px**.
- The widest label is EVENTS: 12 px at .04em, about 47 px, leaving about 7.7 px each side.

### Menu tab track (3 columns)

396 − 12 = 384, then (384 − 8) / 3 = **125.3 px** per tab. SIGNATURE is about 80 px.

### Staff (408 content)

| Track | Tab width |
|---|---|
| 4-option tracks | (408 − 12 − 12) / 4 = 96 px; NORMAL is about 60 px |
| 3-option tracks | (408 − 12 − 8) / 3 = 129.3 px |

---

## 3. Fixed component widths

### Row action, 120 px
- Widest label: MOON 150, MOON 200 and MOON 300, 14 px at .08em, measured at **87 px** in Montserrat.
- Inner width = 120 − 4 border = 116, so side padding = (116 − 87) / 2 = **14.5 px**. That clears the ≥ 10 px rule.
- At the earlier 112 px width the padding was 10.5 px. The client saw that as cramped, so the width became 120.

### Stepper, 120 px
- 2 + 2 border + 2 + 2 padding + 30 (−) + 30 (+) = 68 px of chrome.
- That leaves a 52 px readout. "10 / 10" at 12 px .08em is about 40 px.
- 120 matches the row action, so steppers and actions share one right-hand column.

### List box height

Height = rows × 32 + (rows − 1) × 4 + 2 × 4 padding + 2 × 2 border. With 3 rows: 96 + 8 + 8 + 4 = **116 px**.

Scrollbar thumb:
- Thumb height % = max(12, 100 × rows / total).
- Thumb top % = (100 − height) × (first − 1) / (total − rows).

| List | Total | First visible | Thumb height | Thumb top |
|---|---|---|---|---|
| MUSIC HALL | 6 | 1 | 50% | 0% |
| MUSIC HWA | 9 | 1 | 33.3% | 0% |
| MUSIC ECLIPSE | 20 | 12 | 15% | 85 × 11 / 17 = **55%** |
| VISIT | 12 | 1 | 25% | 0% |

Three visible rows instead of four kept the Staff tile close to the height of the first two bands: 1,760 px against their 1,725 px span (765 + 120 + 840). The following band moved down by 35 px to clear it.

---

## 4. Disc column

- **Six discs:** 6 × 64 + 5 × 16 = **464 px**, centred vertically on the screen edge.
- **Five discs** (non-staff, STAFF removed and the column re-centred): 5 × 64 + 4 × 16 = **384 px**.
- **Hero menu panel offset from the right edge:** 16 (edge) + 64 (disc) + 16 (gap) = **96 px**. Hover labels float over the panel area only while hovered, so no space is reserved for them.
- **Hover label:** right edge 72 px from the disc item's right edge. That is the 64 px disc plus an 8 px gap.

---

## 5. Emote wheel geometry

Slot positions are computed in `wheel()` in [`tiles_a.py`](../source/generator/tiles_a.py):

- Slot centre = (c + r × cos θ, c + r × sin θ), with θ = −90° + 45° × k and k = 0…7, starting at the top and going clockwise.
- Spokes are drawn at 22.5° + 45° × k, from the hub edge (+2 px) to the rim, so they fall between slots.

| Wheel | Diameter | Hub | Slot | Slot radius r | Neighbour chord 2r × sin 22.5° | Gap between slot circles | Outer clearance |
|---|---|---|---|---|---|---|---|
| GESTURES | 400 | 124 | 80 | 134 | 102.6 | 22.6 px | 200 − 134 − 40 = 26 px |
| MOON | 320 | 96 | 72 | 116 | 88.8 | 16.8 px | 160 − 116 − 36 = 8 px |

The MOON wheel grew from 240 px to 320 px so its chips could carry 12 px names (review finding 23).

---

## 6. Slider knob travel

To keep a 20 px knob inside the rail at both ends, the knob centre and the fill end share one formula:

```
position(v) = 10px + (100% − 20px) × v      v in 0…1
```

At v = 1 the knob's right edge meets the rail's right edge. Before this fix the AMBIENCE knob at 100% overhung the rail by 10 px (review finding 2).

Speed notches cover 0.5X–2X in 0.25X steps, so v = (x − 0.5) / 1.5:

| Speed | v |
|---|---|
| 0.5X | 0 |
| 0.75X | 0.1667 |
| 1X | 0.333 (the readout) |
| 1.25X | 0.5 |
| 1.5X | 0.667 |
| 1.75X | 0.833 |
| 2X | 1 |

Tick labels:
- 1X and 1.5X are centred on their notch with `translateX(-50%)`.
- 0.5X is pinned to the left edge and 2X to the right, so neither overhangs the panel.

---

## 7. Progress bars (order bar)

| Bar | Fill |
|---|---|
| YOU 4 / 24 | 16.7% |
| TABLE 9 / 144 | 6.25% |

Both are 4 px rails in a 2-column grid with a 16 px gap.

---

## 8. Tipsy edge levels

The bands come in from all four edges on a 368 × 207 preview. Each is a gradient from glass at peak opacity to transparent.

| Level | Depth | Share of preview width | Peak opacity |
|---|---|---|---|
| 1 | 24 px | 6.5% | .60 |
| 2 | 48 px | 13.0% | .75 |
| 3 | 72 px | 19.6% | .85 |
| 4 | 96 px | 26.1% | .95 |

Doubling the first step, from 18 to 24 and 36 to 48, and varying the opacity makes levels 1 and 2 distinguishable at preview size (review finding 28).

---

## 9. Lift arrow trail

- **Arrow:** a 36 px triangle on a 24-unit grid with round joins. Path `M12 4.2 L20.5 18.8 H3.5 Z`, 2.6 stroke, filled.
- **Trail:** two copies below the arrow, so it reads as gliding upward.

| Copy | Offset | Opacity |
|---|---|---|
| Arrow | top 2 px | 100% |
| First trail | top 16 px | 30% |
| Second trail | top 28 px | 12% |

---

## 10. Board layout

See [board-layout.md](board-layout.md) for every tile's coordinates.

- **Gutters:** 80 px between tiles in a band, 120 px between bands.
- **Band width:** every band is exactly 3,360 px:
  - **Band 1:** 1,360 + 560 + 680 + 3 × 80 + 520 (Staff) = 3,360.
  - **Band 2:** 1,080 + 560 + 960 + 2 × 80 = 2,760. Staff fills the remaining column.
  - **Band 3:** 1,260 + 1,432 + 508 + 2 × 80 = 3,360.
  - **Band 4:** 1,848 + 1,432 + 80 = 3,360.
  - **Band 5:** 1,240 + 600 + 1,360 + 160 = 3,360.
  - **Band 6:** 1,240 + 1,040 + 920 + 160 = 3,360.
- **Band y:**
  - Each band starts at the previous band's y + its tallest tile + 120.
  - Band 3 starts at max(that, Staff height + 120), so the Staff column can't overlap it.
- **Tile heights:**
  - Content-led tiles are the measured content bottom + about 40 px, rounded to the 4 px grid.
  - Scene tiles are fixed at 16:9: Hero and Photo 1,360 × 765; Loading 920 × 518.

---

## 11. Photo-mode plate

- **Controls:** every control in the top row is **48 px** tall.
  - EXIT is a cancel button.
  - SPEED and FOV each sit in a fill-only group `.seg`: 20 px left padding for the label, 8 px gaps, a 48 px − button, the value (40 px or 56 px wide, centred), and a 48 px + button.
  - The groups are separated by 32 px vertical rules and 16 px gaps.
- **Plate:** 16 px padding. A 1 px rule separates the controls from the hints.
- **Hint lines:** 8 px apart. Each hint is key cap(s) or a gesture word, then the action, separated by 16 px and a 1 px vertical rule. That makes it clear where each hint ends.

---

## 12. Loading lockup

- 달빛 is Noto Sans KR 500 at 112 px, with a glow (`text-shadow 0 0 28px` LED at 35%).
- MOONLIGHT is 48 px at .16em tracking, with a matching left padding so the visual centre stays true.
- At .16em the Latin line measures about 1.5× the width of the Hangeul. At the earlier .24em it was about 2× and looked bottom-heavy (review finding 30).
