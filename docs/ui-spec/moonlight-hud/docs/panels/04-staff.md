# 04 | Staff sky panel

| | |
|---|---|
| Brief | TILE 4, STAFF SKY PANEL |
| Tile size | 520 × 1760 px |
| Screenshot | [`screenshots/04-staff.png`](../../screenshots/04-staff.png) |
| Standalone HTML | [`panels/04-staff.html`](../../panels/04-staff.html) |
| Canvas source | [`source/artboards/Staff.dc.html`](../../source/artboards/Staff.dc.html) |
| Inventory | [`data/inventory/04-staff.json`](../../data/inventory/04-staff.json) |

![Staff sky panel](../../screenshots/04-staff.png)

## Purpose
The staff-only control panel for the venue: sky, weather, drones, three music rooms, crowd, banner, visiting acts and teleports. It is tall, so it scrolls in game. A thin scrollbar runs down the right edge of the panel.

## Structure
The panel is 460 px wide, with an extra 8 px right padding for the scrollbar (408 px content). STAFF heads it, alone on its row. Then come ten sections separated by 1 px rules. Each section heading (12 px, 100%) has the **state in force** on its right (12 px, 50%; PAUSED is the only full-strength state, as an alert).

| Section | State | Control | Pattern |
|---|---|---|---|
| TIME | GOLDEN | Track of 7: SUNRISE, NOON, GOLDEN, SUNSET, BLUE, NIGHT, CYCLE (3 columns). GOLDEN selected | Tab track (one-of-N) |
| RAIN | AUTO | Track: ON, OFF, AUTO | Tab track |
| DRONES | LIVE | STOP, full width, resting | Card-footer action |
| MUSIC HALL | TRACK 2 | SKIP and PAUSE (halves), then a list box of 6 tracks with TRACK 2 selected (PLAYING) | Actions + list box |
| MUSIC HWA | TRACK 1 | SKIP and PAUSE, then a list box of 9 tracks with TRACK 1 selected (PLAYING) | Actions + list box |
| MUSIC ECLIPSE | **PAUSED** | SKIP and **RESUME (lit)**, then a list box of 20 tracks, scrolled to 12–14, with TRACK 14 selected (PAUSED) | Actions + list box |
| CROWD | BUSY | Track: LOW, NORMAL, BUSY, EVENT | Tab track |
| BANNER | SHOWING | Full-width text field (typed case kept), then SEND full width | Field + action |
| VISIT | ACT 2 | RANDOM full width, then a list box of 12 acts with ACT 2 selected (ON STAGE) | Action + list box |
| TELEPORT | none | 2 × 2 grid: G STREET, 150 LOWER, 151 MOONLIGHT, 181 SKY GARDEN | Actions |

## Why three different control patterns
- **Tab track:** a one-of-N setting with a small, fixed set (time, rain, crowd).
- **List box:** a one-of-N choice over a set of **any length**. A music room can hold 20+ tracks and VISIT any number of acts (client, round 5). The box always shows 3 rows of 32 px and scrolls. The thumb's size and position reflect the real count (calculations §3). Headers deliberately show no "X OF N" count (client).
- **Ringed action buttons:** commands that happen once (SKIP, PAUSE, STOP, SEND, RANDOM, teleports).

## Decisions
- The brief listed TIME's state as CYCLE while GOLDEN was lit. The review flagged the contradiction, so the state now reads GOLDEN. CYCLE is an option in the same track.
- The brief's DRONES "START … lit" while LIVE became STOP at rest, mirroring PAUSE and RESUME.
- The brief asked for teleport chips three to a row. "181 SKY GARDEN" can't fit a third of 408 px at 14 px, so they are two to a row in an equal grid (round 1, column consistency).

## Element inventory

Measured from the render. There are 48 components; x and y are in px from the tile's top left. The full data is in [`data/inventory/04-staff.json`](../../data/inventory/04-staff.json).

| # | Component | Label | State | x | y | w | h |
|---|---|---|---|---|---|---|---|
| 1 | panel | STAFF / TIME / GOLDEN / SUNRISE … | resting | 31 | 65 | 460 | 1650 |
| 2 | tab-track | SUNRISE / NOON / GOLDEN / SUNSET … | resting | 53 | 160 | 408 | 104 |
| 3 | tab | SUNRISE | resting | 59 | 166 | 129 | 28 |
| 4 | tab | NOON | resting | 192 | 166 | 129 | 28 |
| 5 | tab | GOLDEN | lit/selected | 326 | 166 | 129 | 28 |
| 6 | tab | SUNSET | resting | 59 | 198 | 129 | 28 |
| 7 | tab | BLUE | resting | 192 | 198 | 129 | 28 |
| 8 | tab | NIGHT | resting | 326 | 198 | 129 | 28 |
| 9 | tab | CYCLE | resting | 59 | 230 | 129 | 28 |
| 10 | tab-track | ON / OFF / AUTO … | resting | 53 | 321 | 408 | 40 |
| 11 | tab | ON | resting | 59 | 327 | 129 | 28 |
| 12 | tab | OFF | resting | 192 | 327 | 129 | 28 |
| 13 | tab | AUTO | lit/selected | 326 | 327 | 129 | 28 |
| 14 | action-button | STOP | resting | 53 | 418 | 408 | 36 |
| 15 | action-button | SKIP | resting | 53 | 511 | 200 | 36 |
| 16 | action-button | PAUSE | resting | 261 | 511 | 200 | 36 |
| 17 | listbox | 01 / TRACK 1 / 02 / TRACK 2 … | resting | 53 | 555 | 408 | 116 |
| 18 | list-option | 01 TRACK 1 | resting | 59 | 561 | 384 | 32 |
| 19 | list-option | 02 TRACK 2 PLAYING | lit/selected | 59 | 597 | 384 | 32 |
| 20 | list-option | 03 TRACK 3 | resting | 59 | 633 | 384 | 32 |
| 21 | action-button | SKIP | resting | 53 | 728 | 200 | 36 |
| 22 | action-button | PAUSE | resting | 261 | 728 | 200 | 36 |
| 23 | listbox | 01 / TRACK 1 / PLAYING / 02 … | resting | 53 | 772 | 408 | 116 |
| 24 | list-option | 01 TRACK 1 PLAYING | lit/selected | 59 | 778 | 384 | 32 |
| 25 | list-option | 02 TRACK 2 | resting | 59 | 814 | 384 | 32 |
| 26 | list-option | 03 TRACK 3 | resting | 59 | 850 | 384 | 32 |
| 27 | action-button | SKIP | resting | 53 | 945 | 200 | 36 |
| 28 | action-button | RESUME | lit/selected | 261 | 945 | 200 | 36 |
| 29 | listbox | 12 / TRACK 12 / 13 / TRACK 13 … | resting | 53 | 989 | 408 | 116 |
| 30 | list-option | 12 TRACK 12 | resting | 59 | 995 | 384 | 32 |
| 31 | list-option | 13 TRACK 13 | resting | 59 | 1031 | 384 | 32 |
| 32 | list-option | 14 TRACK 14 PAUSED | lit/selected | 59 | 1067 | 384 | 32 |
| 33 | tab-track | LOW / NORMAL / BUSY / EVENT … | resting | 53 | 1162 | 408 | 40 |
| 34 | tab | LOW | resting | 59 | 1168 | 96 | 28 |
| 35 | tab | NORMAL | resting | 159 | 1168 | 96 | 28 |
| 36 | tab | BUSY | lit/selected | 259 | 1168 | 96 | 28 |
| 37 | tab | EVENT | resting | 359 | 1168 | 96 | 28 |
| 38 | text-field | DOORS AT NINE, ECLIPSE OPENS | resting | 53 | 1259 | 408 | 36 |
| 39 | action-button | SEND | resting | 53 | 1303 | 408 | 36 |
| 40 | action-button | RANDOM | resting | 53 | 1396 | 408 | 36 |
| 41 | listbox | 01 / ACT 1 / 02 / ACT 2 … | resting | 53 | 1440 | 408 | 116 |
| 42 | list-option | 01 ACT 1 | resting | 59 | 1446 | 384 | 32 |
| 43 | list-option | 02 ACT 2 ON STAGE | lit/selected | 59 | 1482 | 384 | 32 |
| 44 | list-option | 03 ACT 3 | resting | 59 | 1518 | 384 | 32 |
| 45 | action-button | G STREET | resting | 53 | 1613 | 200 | 36 |
| 46 | action-button | 150 LOWER | resting | 261 | 1613 | 200 | 36 |
| 47 | action-button | 151 MOONLIGHT | resting | 53 | 1657 | 200 | 36 |
| 48 | action-button | 181 SKY GARDEN | resting | 261 | 1657 | 200 | 36 |

## Text styles in use

| Size | Tracking | Colour | Count | Examples |
|---|---|---|---|---|
| 12px | 0.48px | `rgba(222, 228, 236, 0.5)` | 27 | SUNRISE, NOON, SUNSET, BLUE, NIGHT, CYCLE |
| 12px | 0.48px | `rgb(18, 18, 18)` | 15 | GOLDEN, AUTO, 02, TRACK 2, PLAYING, 01 |
| 12px | 1.92px | `rgb(222, 228, 236)` | 12 | STAFF, TIME, RAIN, DRONES, MUSIC HALL, MUSIC HWA |
| 14px | 1.12px | `rgba(222, 228, 236, 0.5)` | 12 | STOP, SKIP, PAUSE, SEND, RANDOM, G STREET |
| 12px | 1.92px | `rgba(222, 228, 236, 0.5)` | 8 | GOLDEN, AUTO, LIVE, TRACK 2, TRACK 1, BUSY |
| 14px | 1.12px | `rgb(222, 228, 236)` | 1 | RESUME |
| 14px | 0.56px | `rgb(222, 228, 236)` | 1 | DOORS AT NINE, ECLIPSE OPENS |
| 11px | 2.42px | `rgba(222, 228, 236, 0.72)` | 1 | STAFF |

Tracking is the computed letter spacing in px; for example, 12 px × .16em = 1.92 px.
