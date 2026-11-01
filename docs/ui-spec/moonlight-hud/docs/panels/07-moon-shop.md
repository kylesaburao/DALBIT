# 07 | MOON panel: shop and owned

| | |
|---|---|
| Brief | TILE 7, MOON PANEL, SHOP and OWNED |
| Tile size | 960 × 824 px |
| Screenshot | [`screenshots/07-moon-shop.png`](../../screenshots/07-moon-shop.png) |
| Standalone HTML | [`panels/07-moon-shop.html`](../../panels/07-moon-shop.html) |
| Canvas source | [`source/artboards/MoonShop.dc.html`](../../source/artboards/MoonShop.dc.html) |
| Inventory | [`data/inventory/07-moon-shop.json`](../../data/inventory/07-moon-shop.json) |

![MOON panel: shop and owned](../../screenshots/07-moon-shop.png)

## Purpose
Spending and managing MOON, the in-game currency, on cosmetic chopsticks and cups.

## Shared MOON header (all five MOON panels)
- "MOON" (12 px) then the big total **1,240** (56 px), 16 px apart on one baseline.
- **Saving off:** a small 22 px warning icon (a rounded triangle with "!", LED 100%, labelled "Saving off") at the right end of the header row. It appears only while saving is off; with saving on, the header shows only the total. No text is shown (client, round 7).
- A tab track of five: SHOP, OWNED, ALBUM, STATS, EVENTS.

Panel width is 384 px, from the code's 96 units.

## SHOP panel (left)
- **CHOPSTICKS** heading (50%).
- LACQUER CHOPSTICKS with MOON 150.
- **RED LACQUER, opened** (highlighted row, 8% fill):
  - The item with MOON 150 lit.
  - Rule.
  - FOR YOU with BUY.
  - FOR SOMEONE HERE with **GIFT (lit)**.
  - Rule.
  - GIFT TO heading.
  - MINJI with SEND, HARU with SEND.
- BANGJJA BRASS SET with MOON 200.
- TITANIUM 2100 with MOON 300.
- **CUP** heading.
- BRASS SOJU CUP with MOON 150.
- ONGGI SHOT CUP with "OWNED" as plain 50% text, centred in the same 120 px column.

Every price and button is a 120 px row action. They form one right-hand column, including inside the opened row, whose side margins match the panel's.

## OWNED panel (right)
- **CHOPSTICKS:** LACQUER CHOPSTICKS with EQUIP. RED LACQUER with a GIFT FROM MINJI tag under its name, and EQUIP.
- **CUP:** ONGGI SHOT CUP with **WORN (lit)**.

## Empty states (below OWNED)
- GIFT TO: NO ONE ELSE HERE.
- OWNED: NOTHING YET.

## Decisions
- **GIFT TO.** The brief's BUY/GIFT chips with a name picker went through three iterations. The client flagged "looks bad", then "column inconsistencies". It ended as labelled rows that keep every button in the 120 px column (rounds 1–2).
- **Slot icons removed.** Removing the leading icons from the rows freed 32 px for names; the slot headings already name the category (round 2).
- **Status vs button.** OWNED is status text, not a disabled button. The worn item's button reads WORN rather than a lit EQUIP, so no explanatory note is needed (round 4).

## Element inventory

Measured from the render. There are 30 components; x and y are in px from the tile's top left. The full data is in [`data/inventory/07-moon-shop.json`](../../data/inventory/07-moon-shop.json).

| # | Component | Label | State | x | y | w | h |
|---|---|---|---|---|---|---|---|
| 1 | panel | MOON / 1,240 / SHOP / OWNED … | resting | 85 | 61 | 384 | 718 |
| 2 | tab-track | SHOP / OWNED / ALBUM / STATS … | resting | 107 | 155 | 340 | 40 |
| 3 | tab | SHOP | lit/selected | 113 | 161 | 62 | 28 |
| 4 | tab | OWNED | resting | 179 | 161 | 62 | 28 |
| 5 | tab | ALBUM | resting | 246 | 161 | 62 | 28 |
| 6 | tab | STATS | resting | 312 | 161 | 62 | 28 |
| 7 | tab | EVENTS | resting | 379 | 161 | 62 | 28 |
| 8 | row-action-button | MOON 150 | resting | 327 | 235 | 120 | 36 |
| 9 | highlighted-row | RED LACQUER / MOON 150 / FOR YOU / BUY … | resting | 95 | 279 | 364 | 270 |
| 10 | row-action-button | MOON 150 | lit/selected | 327 | 287 | 120 | 36 |
| 11 | row-action-button | BUY | resting | 327 | 340 | 120 | 36 |
| 12 | row-action-button | GIFT | lit/selected | 327 | 384 | 120 | 36 |
| 13 | row-action-button | SEND | resting | 327 | 461 | 120 | 36 |
| 14 | row-action-button | SEND | resting | 327 | 505 | 120 | 36 |
| 15 | row-action-button | MOON 200 | resting | 327 | 557 | 120 | 36 |
| 16 | row-action-button | MOON 300 | resting | 327 | 601 | 120 | 36 |
| 17 | row-action-button | MOON 150 | resting | 327 | 677 | 120 | 36 |
| 18 | panel | MOON / 1,240 / SHOP / OWNED … | resting | 493 | 61 | 384 | 358 |
| 19 | tab-track | SHOP / OWNED / ALBUM / STATS … | resting | 515 | 155 | 340 | 40 |
| 20 | tab | SHOP | resting | 521 | 161 | 62 | 28 |
| 21 | tab | OWNED | lit/selected | 587 | 161 | 62 | 28 |
| 22 | tab | ALBUM | resting | 654 | 161 | 62 | 28 |
| 23 | tab | STATS | resting | 720 | 161 | 62 | 28 |
| 24 | tab | EVENTS | resting | 787 | 161 | 62 | 28 |
| 25 | row-action-button | EQUIP | resting | 735 | 235 | 120 | 36 |
| 26 | tag | GIFT FROM MINJI | resting | 515 | 301 | 132 | 20 |
| 27 | row-action-button | EQUIP | resting | 735 | 282 | 120 | 36 |
| 28 | row-action-button | WORN | lit/selected | 735 | 361 | 120 | 36 |
| 29 | panel | GIFT TO / NO ONE ELSE HERE … | resting | 493 | 468 | 384 | 94 |
| 30 | panel | OWNED / NOTHING YET … | resting | 493 | 611 | 384 | 94 |

## Text styles in use

| Size | Tracking | Colour | Count | Examples |
|---|---|---|---|---|
| 14px | 1.12px | `rgb(222, 228, 236)` | 14 | LACQUER CHOPSTICKS, RED LACQUER, MOON 150, GIFT, MINJI, HARU |
| 14px | 1.12px | `rgba(222, 228, 236, 0.5)` | 13 | MOON 150, FOR YOU, BUY, FOR SOMEONE HERE, SEND, MOON 200 |
| 12px | 0.48px | `rgba(222, 228, 236, 0.5)` | 8 | OWNED, ALBUM, STATS, EVENTS, SHOP |
| 12px | 1.92px | `rgba(222, 228, 236, 0.5)` | 8 | CHOPSTICKS, GIFT TO, CUP, OWNED |
| 12px | 1.92px | `rgb(222, 228, 236)` | 2 | MOON |
| 56px | 0.56px | `rgb(222, 228, 236)` | 2 | 1,240 |
| 12px | 0.48px | `rgb(18, 18, 18)` | 2 | SHOP, OWNED |
| 11px | 1.76px | `rgba(222, 228, 236, 0.5)` | 2 | GIFT TO \| EMPTY STATE, OWNED \| EMPTY STATE |
| 12px | 0.96px | `rgba(222, 228, 236, 0.5)` | 1 | GIFT FROM MINJI |
| 11px | 2.42px | `rgba(222, 228, 236, 0.72)` | 1 | MOON SHOP |

Tracking is the computed letter spacing in px; for example, 12 px × .16em = 1.92 px.
