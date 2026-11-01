# 05 | Dance panel

| | |
|---|---|
| Brief | TILE 5, DANCE PANEL |
| Tile size | 1080 × 840 px |
| Screenshot | [`screenshots/05-dance.png`](../../screenshots/05-dance.png) |
| Standalone HTML | [`panels/05-dance.html`](../../panels/05-dance.html) |
| Canvas source | [`source/artboards/Dance.dc.html`](../../source/artboards/Dance.dc.html) |
| Inventory | [`data/inventory/05-dance.json`](../../data/inventory/05-dance.json) |

![Dance panel](../../screenshots/05-dance.png)

## Purpose
Choosing and tuning dances. This is the only place the violet accent `#7640E8` appears, along with its disc.

## Style
"Matte black #121212 nightclub style with thin white LED hairlines": every Dance panel is `#121212` with a 2 px white border at 22% and chips on an ink fill.

## Main panel (CLUB tab), 400 px
1. **Tab track:** CLUB (selected, solid violet), HARD, MORE.
2. **Controls row:** RANDOM (120 px action) at left. GLOWSTICKS label with a violet switch, **on**, at right.
3. **SPEED slider:**
   - Readout 1X.
   - Seven notches at 0.25X steps from 0.5X to 2X.
   - Tick labels 0.5X (pinned left), 1X and 1.5X (centred on their notches), 2X (pinned right).
   - Knob at 33.3%.
4. **SHAKE slider:** 40%.
5. **Rule.**
6. **Two-column dance grid:**
   - JACKING.
   - **CUTTING SHAPES**, playing: violet ring and 20% violet fill.
   - BERLIN SWAY, LIQUID.
   - Two shop dances, dimmed and spanning both columns, with a lock and price: TUTTING MOON | MOON 300, ECLIPSE SPIN | MOON 450.
   - A thin scrollbar runs beside the grid only, since only the list scrolls.

Beside the panel sits the **DANCE disc**, ringed violet because its panel is open.

## Tab strips (right column)
These show the other two tabs' contents, each panel with the same 28 px right padding so chip widths match.

- **HARD:** HAKKEN, JUMPSTYLE, JUMPSTYLE PAIR, RUNNING MAN, T-STEP, STOMP.
- **MORE:** BOUNCE, TWO-STEP, ARM SWAY, FIST PUMP, SHUFFLE, JUMP, SPIN, HANDS-UP WAVE, CLASSIC 1, CLASSIC 2, CLASSIC 3.

## Decisions
- Tabs are a filled track, distinct from the dance chips they own. The client used this panel as the example of the hierarchy problem (round 1).
- Tick labels sit on their notches (round 4).
- CLASSIC 3 is a normal-width cell rather than a full-row button, which would read as an action (round 4).

## Element inventory

Measured from the render. There are 43 components; x and y are in px from the tile's top left. The full data is in [`data/inventory/05-dance.json`](../../data/inventory/05-dance.json).

| # | Component | Label | State | x | y | w | h |
|---|---|---|---|---|---|---|---|
| 1 | panel | CLUB / HARD / MORE / RANDOM … | resting | 77 | 201 | 400 | 465 |
| 2 | tab-track | CLUB / HARD / MORE … | resting | 99 | 223 | 348 | 40 |
| 3 | tab | CLUB | violet active | 105 | 229 | 109 | 28 |
| 4 | tab | HARD | resting | 218 | 229 | 109 | 28 |
| 5 | tab | MORE | resting | 332 | 229 | 109 | 28 |
| 6 | row-action-button | RANDOM | resting | 99 | 279 | 120 | 36 |
| 7 | switch | Glowsticks | violet active, on | 403 | 285 | 44 | 24 |
| 8 | slider | Speed 1X | resting | 99 | 355 | 348 | 12 |
| 9 | slider | Shake 40% | resting | 99 | 431 | 348 | 12 |
| 10 | chip | JACKING | resting | 99 | 476 | 170 | 36 |
| 11 | chip | CUTTING SHAPES | violet active | 277 | 476 | 170 | 36 |
| 12 | chip | BERLIN SWAY | resting | 99 | 520 | 170 | 36 |
| 13 | chip | LIQUID | resting | 277 | 520 | 170 | 36 |
| 14 | chip | TUTTING MOON MOON 300 | unavailable | 99 | 564 | 348 | 36 |
| 15 | chip | ECLIPSE SPIN MOON 450 | unavailable | 99 | 608 | 348 | 36 |
| 16 | disc | Dance | violet active | 493 | 401 | 64 | 64 |
| 17 | panel | CLUB / HARD / MORE / HAKKEN … | resting | 605 | 135 | 400 | 224 |
| 18 | tab-track | CLUB / HARD / MORE … | resting | 627 | 157 | 348 | 40 |
| 19 | tab | CLUB | resting | 633 | 163 | 109 | 28 |
| 20 | tab | HARD | violet active | 746 | 163 | 109 | 28 |
| 21 | tab | MORE | resting | 860 | 163 | 109 | 28 |
| 22 | chip | HAKKEN | resting | 627 | 213 | 170 | 36 |
| 23 | chip | JUMPSTYLE | resting | 805 | 213 | 170 | 36 |
| 24 | chip | JUMPSTYLE PAIR | resting | 627 | 257 | 170 | 36 |
| 25 | chip | RUNNING MAN | resting | 805 | 257 | 170 | 36 |
| 26 | chip | T-STEP | resting | 627 | 301 | 170 | 36 |
| 27 | chip | STOMP | resting | 805 | 301 | 170 | 36 |
| 28 | panel | CLUB / HARD / MORE / BOUNCE … | resting | 605 | 396 | 400 | 356 |
| 29 | tab-track | CLUB / HARD / MORE … | resting | 627 | 418 | 348 | 40 |
| 30 | tab | CLUB | resting | 633 | 424 | 109 | 28 |
| 31 | tab | HARD | resting | 746 | 424 | 109 | 28 |
| 32 | tab | MORE | violet active | 860 | 424 | 109 | 28 |
| 33 | chip | BOUNCE | resting | 627 | 474 | 170 | 36 |
| 34 | chip | TWO-STEP | resting | 805 | 474 | 170 | 36 |
| 35 | chip | ARM SWAY | resting | 627 | 518 | 170 | 36 |
| 36 | chip | FIST PUMP | resting | 805 | 518 | 170 | 36 |
| 37 | chip | SHUFFLE | resting | 627 | 562 | 170 | 36 |
| 38 | chip | JUMP | resting | 805 | 562 | 170 | 36 |
| 39 | chip | SPIN | resting | 627 | 606 | 170 | 36 |
| 40 | chip | HANDS-UP WAVE | resting | 805 | 606 | 170 | 36 |
| 41 | chip | CLASSIC 1 | resting | 627 | 650 | 170 | 36 |
| 42 | chip | CLASSIC 2 | resting | 805 | 650 | 170 | 36 |
| 43 | chip | CLASSIC 3 | resting | 627 | 694 | 170 | 36 |

## Text styles in use

| Size | Tracking | Colour | Count | Examples |
|---|---|---|---|---|
| 14px | 1.12px | `rgba(222, 228, 236, 0.5)` | 21 | RANDOM, JACKING, BERLIN SWAY, LIQUID, HAKKEN, JUMPSTYLE |
| 12px | 0.48px | `rgba(222, 228, 236, 0.5)` | 6 | HARD, MORE, CLUB |
| 12px | 1.92px | `rgb(222, 228, 236)` | 5 | GLOWSTICKS, SPEED, 1X, SHAKE, 40% |
| 12px | 0.96px | `rgba(222, 228, 236, 0.5)` | 4 | 0.5X, 1X, 1.5X, 2X |
| 14px | 1.12px | `rgba(222, 228, 236, 0.2)` | 4 | TUTTING MOON, MOON 300, ECLIPSE SPIN, MOON 450 |
| 12px | 0.48px | `rgb(222, 228, 236)` | 3 | CLUB, HARD, MORE |
| 11px | 1.76px | `rgba(222, 228, 236, 0.5)` | 2 | HARD TAB, MORE TAB |
| 14px | 1.12px | `rgb(222, 228, 236)` | 1 | CUTTING SHAPES |
| 11px | 2.42px | `rgba(222, 228, 236, 0.72)` | 1 | DANCE |

Tracking is the computed letter spacing in px; for example, 12 px × .16em = 1.92 px.
