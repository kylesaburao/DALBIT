# 09 | Menu: item list and categories

| | |
|---|---|
| Brief | TILE 9, MENU, ITEM LIST AND CATEGORIES |
| Tile size | 1432 × 684 px |
| Screenshot | [`screenshots/09-menu.png`](../../screenshots/09-menu.png) |
| Standalone HTML | [`panels/09-menu.html`](../../panels/09-menu.html) |
| Canvas source | [`source/artboards/Menu.dc.html`](../../source/artboards/Menu.dc.html) |
| Inventory | [`data/inventory/09-menu.json`](../../data/inventory/09-menu.json) |

![Menu: item list and categories](../../screenshots/09-menu.png)

## Purpose
The ordering panel's item list in two categories, the seventh category's unlock state, and samples of the other categories.

## GRILL panel, 440 px
Same structure as the hero's menu. Rows:

- SAMGYEOPSAL / PORK BELLY, 0 / 10.
- MOKSAL / PORK NECK, 0 / 10.
- HANWOO RIBEYE / KOREAN BEEF RIBEYE, **2 / 10** (lit stepper).
- MOONRISE CUT with an **UNBROKEN** tag / SOY-PEAR GLAZED SHORT RIB, 0 / 10. Glyph: crescent, marking a signature item.

## DRINKS panel
DRINKS selected in the track. Glyphs: bottle for SOJU, glass for the rest.

- SOJU / ORIGINAL, SERVED ICE COLD.
- SOMAEK / SOJU STIRRED INTO BEER.
- MOONWATER / YUJA SODA, BLUE TO VIOLET.
- HALO / OMIJA AND PEAR, NO ALCOHOL.

## Right column
- **Seventh category:** the same track with **AFTER DARK** added as a seventh tab at 20% with a crescent. It appears only once UMBRA is found.
- **Samples:** one panel of three sections, each a heading plus rows 8 px apart, sections 16 px apart with rules:
  - **SETS:** MOONLIGHT SET / PORK AND BEEF FOR THE TABLE (cloche glyph).
  - **PLATES:** DOENJANG JJIGAE / SOYBEAN PASTE STEW; REFILL BANCHAN / MORE SIDES, ON THE HOUSE (bowl glyph).
  - **DESSERTS:** CLOUDLINE BINGSU / SHAVED MILK ICE, INJEOLMI (bingsu glyph).

## Row anatomy and budget
| Part | Width |
|---|---|
| Glyph | 24 px |
| Gap | 8 px |
| Text (name 14 px over English line 12 px .04em) | 228 px budget |
| Gap | 16 px |
| Stepper | 120 px |

The longest English line uses about 219.5 px of the 228 (calculations §2). The client caught "PORK AND BEEF FOR THE TABLE" touching the old stepper in round 3, which is why the budget exists.

## Element inventory

Measured from the render. There are 47 components; x and y are in px from the tile's top left. The full data is in [`data/inventory/09-menu.json`](../../data/inventory/09-menu.json).

| # | Component | Label | State | x | y | w | h |
|---|---|---|---|---|---|---|---|
| 1 | panel | MENU / TABLE 12 \| SEAT 3 / SEND / GRILL … | resting | 33 | 82 | 440 | 558 |
| 2 | row-action-button | SEND | resting | 331 | 104 | 120 | 36 |
| 3 | tab-track | GRILL / SETS / PLATES / DRINKS … | resting | 55 | 156 | 396 | 72 |
| 4 | tab | GRILL | lit/selected | 61 | 162 | 125 | 28 |
| 5 | tab | SETS | resting | 190 | 162 | 125 | 28 |
| 6 | tab | PLATES | resting | 320 | 162 | 125 | 28 |
| 7 | tab | DRINKS | resting | 61 | 194 | 125 | 28 |
| 8 | tab | DESSERTS | resting | 190 | 194 | 125 | 28 |
| 9 | tab | SIGNATURE | resting | 320 | 194 | 125 | 28 |
| 10 | stepper | 0 / 10 | resting | 331 | 265 | 120 | 36 |
| 11 | stepper | 0 / 10 | resting | 331 | 317 | 120 | 36 |
| 12 | stepper | 2 / 10 | lit/selected | 331 | 369 | 120 | 36 |
| 13 | tag | UNBROKEN | resting | 218 | 419 | 94 | 20 |
| 14 | stepper | 0 / 10 | resting | 331 | 421 | 120 | 36 |
| 15 | action-button | ORDER 3 ITEMS | lit/selected | 55 | 538 | 396 | 36 |
| 16 | action-button | CHECK | resting | 55 | 582 | 194 | 36 |
| 17 | action-button | JOIN | resting | 257 | 582 | 194 | 36 |
| 18 | panel | MENU / TABLE 12 \| SEAT 3 / SEND / GRILL … | resting | 497 | 82 | 440 | 558 |
| 19 | row-action-button | SEND | resting | 795 | 104 | 120 | 36 |
| 20 | tab-track | GRILL / SETS / PLATES / DRINKS … | resting | 519 | 156 | 396 | 72 |
| 21 | tab | GRILL | resting | 525 | 162 | 125 | 28 |
| 22 | tab | SETS | resting | 654 | 162 | 125 | 28 |
| 23 | tab | PLATES | resting | 784 | 162 | 125 | 28 |
| 24 | tab | DRINKS | lit/selected | 525 | 194 | 125 | 28 |
| 25 | tab | DESSERTS | resting | 654 | 194 | 125 | 28 |
| 26 | tab | SIGNATURE | resting | 784 | 194 | 125 | 28 |
| 27 | stepper | 0 / 10 | resting | 795 | 265 | 120 | 36 |
| 28 | stepper | 0 / 10 | resting | 795 | 317 | 120 | 36 |
| 29 | stepper | 0 / 10 | resting | 795 | 369 | 120 | 36 |
| 30 | stepper | 0 / 10 | resting | 795 | 421 | 120 | 36 |
| 31 | action-button | ORDER 3 ITEMS | lit/selected | 519 | 538 | 396 | 36 |
| 32 | action-button | CHECK | resting | 519 | 582 | 194 | 36 |
| 33 | action-button | JOIN | resting | 721 | 582 | 194 | 36 |
| 34 | panel | GRILL / SETS / PLATES / DRINKS … | resting | 961 | 82 | 440 | 148 |
| 35 | tab-track | GRILL / SETS / PLATES / DRINKS … | resting | 983 | 104 | 396 | 104 |
| 36 | tab | GRILL | lit/selected | 989 | 110 | 125 | 28 |
| 37 | tab | SETS | resting | 1118 | 110 | 125 | 28 |
| 38 | tab | PLATES | resting | 1248 | 110 | 125 | 28 |
| 39 | tab | DRINKS | resting | 989 | 142 | 125 | 28 |
| 40 | tab | DESSERTS | resting | 1118 | 142 | 125 | 28 |
| 41 | tab | SIGNATURE | resting | 1248 | 142 | 125 | 28 |
| 42 | tab | AFTER DARK | hidden-until-unlocked | 989 | 174 | 125 | 28 |
| 43 | panel | SETS / MOONLIGHT SET / PORK AND BEEF FOR THE TABLE / 0 / 10 … | resting | 961 | 275 | 440 | 366 |
| 44 | stepper | 0 / 10 | resting | 1259 | 325 | 120 | 36 |
| 45 | stepper | 0 / 10 | resting | 1259 | 426 | 120 | 36 |
| 46 | stepper | 0 / 10 | resting | 1259 | 478 | 120 | 36 |
| 47 | stepper | 0 / 10 | resting | 1259 | 579 | 120 | 36 |

## Text styles in use

| Size | Tracking | Colour | Count | Examples |
|---|---|---|---|---|
| 12px | 0.48px | `rgba(222, 228, 236, 0.5)` | 27 | SETS, PLATES, DRINKS, DESSERTS, SIGNATURE, PORK BELLY |
| 14px | 1.12px | `rgb(222, 228, 236)` | 14 | SAMGYEOPSAL, MOKSAL, HANWOO RIBEYE, MOONRISE CUT, ORDER 3 ITEMS, SOJU |
| 12px | 0.96px | `rgba(222, 228, 236, 0.5)` | 12 | 0 / 10, UNBROKEN |
| 12px | 1.92px | `rgba(222, 228, 236, 0.5)` | 9 | TABLE 12 \| SEAT 3, TABLE, 9 / 144, SETS, PLATES, DESSERTS |
| 12px | 1.92px | `rgb(222, 228, 236)` | 6 | MENU, YOU, 4 / 24 |
| 14px | 1.12px | `rgba(222, 228, 236, 0.5)` | 6 | SEND, CHECK, JOIN |
| 11px | 1.76px | `rgba(222, 228, 236, 0.5)` | 4 | GRILL, DRINKS, SEVENTH CATEGORY \| ONLY ONCE U, SETS, PLATES AND DESSERTS SAMP |
| 12px | 0.48px | `rgb(18, 18, 18)` | 3 | GRILL, DRINKS |
| 12px | 0.96px | `rgb(222, 228, 236)` | 1 | 2 / 10 |
| 12px | 0.48px | `rgba(222, 228, 236, 0.2)` | 1 | AFTER DARK |
| 11px | 2.42px | `rgba(222, 228, 236, 0.72)` | 1 | MENU |

Tracking is the computed letter spacing in px; for example, 12 px × .16em = 1.92 px.
