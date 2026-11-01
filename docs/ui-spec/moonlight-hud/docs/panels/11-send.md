# 11 | Send a gift

| | |
|---|---|
| Brief | TILE 11, MENU, SEND A GIFT |
| Tile size | 1848 × 560 px |
| Screenshot | [`screenshots/11-send.png`](../../screenshots/11-send.png) |
| Standalone HTML | [`panels/11-send.html`](../../panels/11-send.html) |
| Canvas source | [`source/artboards/Send.dc.html`](../../source/artboards/Send.dc.html) |
| Inventory | [`data/inventory/11-send.json`](../../data/inventory/11-send.json) |

![Send a gift](../../screenshots/11-send.png)

## Purpose
Sending an item to another table, shown as four title states of the 440 px menu panel.

## States
1. **SEND: PICK AN ITEM.** The title's button becomes a grey **CANCEL** while in send mode. Rows, each with a 120 px PICK:
   - SOJU / ORIGINAL, SERVED ICE COLD.
   - SOMAEK / SOJU STIRRED INTO BEER.
   - MOONWATER / YUJA SODA, BLUE TO VIOLET.
   - HALO / OMIJA AND PEAR, NO ALCOHOL.
2. **SEND SOMAEK TO.** CANCEL in the title. Rows TABLE 14 / 3 SEATED and TABLE 22 / 2 SEATED (table glyph), each with SEND.
3. **GIFT SENT.** Check glyph and a resting SEND, since send mode has ended. The row SOMAEK / TO TABLE 14 shows SENT as plain status text.
4. **Refusals replace the title.** Five one-row strips, 8 px apart, each with CANCEL:
   - NOBODY SEATED THERE
   - NOT SERVED THERE
   - NOT UNLOCKED
   - THAT IS YOUR TABLE
   - NO TABLE SEATED TO SEND TO

## Decisions
- **CANCEL replaces the lit SEND.** The brief had "the lit SEND chip in the title cancelling". A lit button labelled SEND that cancels contradicts both its label and the cancel style, so in send mode it reads CANCEL in the grey cancel style (round 4).
- **Spacing.** Text and actions keep 16 px. The 228 px text budget fits the longest gloss (calculations §2). This was the client's first spacing report (round 1).

## Element inventory

Measured from the render. There are 22 components; x and y are in px from the tile's top left. The full data is in [`data/inventory/11-send.json`](../../data/inventory/11-send.json).

| # | Component | Label | State | x | y | w | h |
|---|---|---|---|---|---|---|---|
| 1 | panel | SEND: PICK AN ITEM / CANCEL / SOJU / ORIGINAL, SERVED ICE COLD … | resting | 21 | 86 | 440 | 313 |
| 2 | cancel-button | CANCEL | resting | 319 | 108 | 120 | 36 |
| 3 | row-action-button | PICK | resting | 319 | 181 | 120 | 36 |
| 4 | row-action-button | PICK | resting | 319 | 233 | 120 | 36 |
| 5 | row-action-button | PICK | resting | 319 | 285 | 120 | 36 |
| 6 | row-action-button | PICK | resting | 319 | 337 | 120 | 36 |
| 7 | panel | SEND SOMAEK TO / CANCEL / TABLE 14 / 3 SEATED … | resting | 477 | 86 | 440 | 209 |
| 8 | cancel-button | CANCEL | resting | 775 | 108 | 120 | 36 |
| 9 | row-action-button | SEND | resting | 775 | 181 | 120 | 36 |
| 10 | row-action-button | SEND | resting | 775 | 233 | 120 | 36 |
| 11 | panel | GIFT SENT / SEND / SOMAEK / TO TABLE 14 … | resting | 933 | 86 | 440 | 157 |
| 12 | row-action-button | SEND | resting | 1231 | 108 | 120 | 36 |
| 13 | panel | NOBODY SEATED THERE / CANCEL … | resting | 1389 | 86 | 440 | 80 |
| 14 | cancel-button | CANCEL | resting | 1687 | 108 | 120 | 36 |
| 15 | panel | NOT SERVED THERE / CANCEL … | resting | 1389 | 174 | 440 | 80 |
| 16 | cancel-button | CANCEL | resting | 1687 | 196 | 120 | 36 |
| 17 | panel | NOT UNLOCKED / CANCEL … | resting | 1389 | 262 | 440 | 80 |
| 18 | cancel-button | CANCEL | resting | 1687 | 284 | 120 | 36 |
| 19 | panel | THAT IS YOUR TABLE / CANCEL … | resting | 1389 | 350 | 440 | 80 |
| 20 | cancel-button | CANCEL | resting | 1687 | 372 | 120 | 36 |
| 21 | panel | NO TABLE SEATED TO SEND TO / CANCEL … | resting | 1389 | 438 | 440 | 80 |
| 22 | cancel-button | CANCEL | resting | 1687 | 460 | 120 | 36 |

## Text styles in use

| Size | Tracking | Colour | Count | Examples |
|---|---|---|---|---|
| 14px | 1.12px | `rgb(222, 228, 236)` | 14 | CANCEL, SOJU, SOMAEK, MOONWATER, HALO, TABLE 14 |
| 12px | 1.92px | `rgb(222, 228, 236)` | 8 | SEND: PICK AN ITEM, SEND SOMAEK TO, GIFT SENT, NOBODY SEATED THERE, NOT SERVED THERE, NOT UNLOCKED |
| 12px | 0.48px | `rgba(222, 228, 236, 0.5)` | 7 | ORIGINAL, SERVED ICE COLD, SOJU STIRRED INTO BEER, YUJA SODA, BLUE TO VIOLET, OMIJA AND PEAR, NO ALCOHOL, 3 SEATED, 2 SEATED |
| 14px | 1.12px | `rgba(222, 228, 236, 0.5)` | 7 | PICK, SEND |
| 11px | 1.76px | `rgba(222, 228, 236, 0.5)` | 4 | 1 \| PICK AN ITEM \| CANCEL LEAV, 2 \| PICK A TABLE, 3 \| SENT, 4 \| REFUSALS REPLACE THE TITLE |
| 12px | 1.92px | `rgba(222, 228, 236, 0.5)` | 1 | SENT |
| 11px | 2.42px | `rgba(222, 228, 236, 0.72)` | 1 | SEND |

Tracking is the computed letter spacing in px; for example, 12 px × .16em = 1.92 px.
