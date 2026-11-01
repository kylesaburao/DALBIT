# 02 | Right-edge disc column states

| | |
|---|---|
| Brief | TILE 2, RIGHT-EDGE COLUMN, STATES |
| Tile size | 560 × 765 px |
| Screenshot | [`screenshots/02-right-edge-column.png`](../../screenshots/02-right-edge-column.png) |
| Standalone HTML | [`panels/02-right-edge-column.html`](../../panels/02-right-edge-column.html) |
| Canvas source | [`source/artboards/Column.dc.html`](../../source/artboards/Column.dc.html) |
| Inventory | [`data/inventory/02-right-edge-column.json`](../../data/inventory/02-right-edge-column.json) |

![Right-edge disc column states](../../screenshots/02-right-edge-column.png)

## Purpose
The disc column is the HUD's main navigation. This tile shows its three states side by side, with a legend.

## Layout
The three columns sit in an equal 3-column grid. Each has a letter label in one shared top row and a 464 px tall stage, with its discs vertically centred and right-aligned.

| Column | State | What's shown |
|---|---|---|
| A | All six, SETTINGS open | Gear disc lit (full ring and icon) because its panel is open. MOON breathing |
| B | Non-staff player | STAFF is absent. The other five (384 px stack) are re-centred on the same vertical centre. MOON pulses (1.6 s), meaning something new |
| C | Hover | The cursor rests on EMOTE. Its ring rises to 75%, and its label appears as a 28 px glass pill 8 px to the disc's left. All other labels stay hidden |

The legend sits at the bottom centre, 11 px board notes 8 px apart:

- A | ALL SIX, SETTINGS OPEN AND LIT
- B | NON-STAFF, FIVE RE-CENTRED, MOON PULSING
- C | LABELS STAY HIDDEN, ONE SHOWS ONLY ON HOVER
- ONE PANEL OPEN AT A TIME | NO CLOSE BUTTONS
- THE DISC TOGGLES ITS PANEL

## Behaviour (as specified)
- One panel is open at a time. Panels have no close buttons; tapping a lit disc closes its panel.
- Labels appear only on hover (client, round 1). On the live canvas this is real CSS hover, so mousing over any disc shows its label.

## Disc glyphs
All are thin line icons on a 24-unit grid with 1.6 stroke and round caps.

| Disc | Glyph |
|---|---|
| PHOTO | Camera |
| MOON | Crescent |
| EMOTE | Waving hand |
| DANCE | Music note in a circle |
| STAFF | ID badge |
| SETTINGS | Gear with six square teeth, as the brief specifies |

## Element inventory

Measured from the render. There are 17 components; x and y are in px from the tile's top left. The full data is in [`data/inventory/02-right-edge-column.json`](../../data/inventory/02-right-edge-column.json).

| # | Component | Label | State | x | y | w | h |
|---|---|---|---|---|---|---|---|
| 1 | disc | Photo | resting | 116 | 89 | 64 | 64 |
| 2 | disc | Moon | breathing ring | 116 | 169 | 64 | 64 |
| 3 | disc | Emote | resting | 116 | 249 | 64 | 64 |
| 4 | disc | Dance | resting | 116 | 329 | 64 | 64 |
| 5 | disc | Staff | resting | 116 | 409 | 64 | 64 |
| 6 | disc | Settings | lit/selected | 116 | 489 | 64 | 64 |
| 7 | disc | Photo | resting | 278 | 129 | 64 | 64 |
| 8 | disc | Moon | pulsing ring | 278 | 209 | 64 | 64 |
| 9 | disc | Emote | resting | 278 | 289 | 64 | 64 |
| 10 | disc | Dance | resting | 278 | 369 | 64 | 64 |
| 11 | disc | Settings | resting | 278 | 449 | 64 | 64 |
| 12 | disc | Photo | resting | 441 | 89 | 64 | 64 |
| 13 | disc | Moon | breathing ring | 441 | 169 | 64 | 64 |
| 14 | disc | Emote | resting | 441 | 249 | 64 | 64 |
| 15 | disc | Dance | resting | 441 | 329 | 64 | 64 |
| 16 | disc | Staff | resting | 441 | 409 | 64 | 64 |
| 17 | disc | Settings | resting | 441 | 489 | 64 | 64 |

## Text styles in use

| Size | Tracking | Colour | Count | Examples |
|---|---|---|---|---|
| 11px | 1.76px | `rgba(222, 228, 236, 0.5)` | 5 | A \| ALL SIX, SETTINGS OPEN AND, B \| NON-STAFF, FIVE RE-CENTRED, C \| LABELS STAY HIDDEN, ONE SH, ONE PANEL OPEN AT A TIME \| NO , THE DISC TOGGLES ITS PANEL |
| 12px | 1.92px | `rgba(222, 228, 236, 0.5)` | 3 | A, B, C |
| 12px | 1.92px | `rgb(222, 228, 236)` | 1 | EMOTE |
| 11px | 2.42px | `rgba(222, 228, 236, 0.72)` | 1 | RIGHT-EDGE COLUMN |

Tracking is the computed letter spacing in px; for example, 12 px × .16em = 1.92 px.
