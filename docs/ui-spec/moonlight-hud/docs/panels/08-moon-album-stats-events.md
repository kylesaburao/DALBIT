# 08 | MOON panel: album, stats and events

| | |
|---|---|
| Brief | TILE 8, MOON PANEL, ALBUM, STATS, EVENTS |
| Tile size | 1260 × 872 px |
| Screenshot | [`screenshots/08-moon-album-stats-events.png`](../../screenshots/08-moon-album-stats-events.png) |
| Standalone HTML | [`panels/08-moon-album-stats-events.html`](../../panels/08-moon-album-stats-events.html) |
| Canvas source | [`source/artboards/MoonInfo.dc.html`](../../source/artboards/MoonInfo.dc.html) |
| Inventory | [`data/inventory/08-moon-album-stats-events.json`](../../data/inventory/08-moon-album-stats-events.json) |

![MOON panel: album, stats and events](../../screenshots/08-moon-album-stats-events.png)

## Purpose
The remaining three MOON tabs, side by side. Each has the shared MOON header with its tab selected.

## ALBUM
- **Header row:** PHOTOCARDS with set progress **2 OF 5** (50%).
- **Card grid:** 3 columns of portrait cards at 3:4.
  - **01, collected:** line-art portrait, star at top right, number at bottom left.
  - **02, flipped:** shows its back, a crescent over COLLECTED and 2100.11.01, with a full ring.
  - **03–05, missing:** dashed outline, faint dashed silhouette and a "?".
- **HOLD**, full width. There is no hint text below it (client, round 7).

## STATS
Three groups, each a 12 px heading over label (50%) and value (100%) rows, 8 px apart, separated by rules:

| Group | Rows |
|---|---|
| AT THE TABLE | MEALS EATEN 42, PERFECTLY GRILLED 17, BURNT 3, TOASTS 9, BANCHAN REFILLS 12 |
| ON SHIFT | SHIFTS 4, TRAYS CARRIED 61, DRINKS MIXED 8, GUESTS SEATED 20, TRACKS PLAYED 15 |
| OUT AND ABOUT | VENUES VISITED 3, CELEBRITIES MET 2, PHOTOCARDS 6, UMBRA FOUND YES, NIGHTS OUT 5 |

## EVENTS
| Group | Header state | Rows |
|---|---|---|
| EVENT | ON | STARTED BY: AUTOMATIC; ENDS: AT DAWN |
| SCHEDULE | EVERY 3 NIGHTS | NIGHT 7: TONIGHT (full strength); NIGHT 10: TOMORROW; NIGHT 13: IN 2 NIGHTS |
| SERVER | none | PLAYERS 12, TIME 21:40, WEATHER CLEAR, CROWD BUSY |

## Note
HOLD is kept because the brief asks for it. The hold-to-flip hint was removed at the client's request (round 7), so HOLD is now the only cue for flipping a card.

## Element inventory

Measured from the render. There are 22 components; x and y are in px from the tile's top left. The full data is in [`data/inventory/08-moon-album-stats-events.json`](../../data/inventory/08-moon-album-stats-events.json).

| # | Component | Label | State | x | y | w | h |
|---|---|---|---|---|---|---|---|
| 1 | panel | MOON / 1,240 / SHOP / OWNED … | resting | 31 | 65 | 384 | 552 |
| 2 | tab-track | SHOP / OWNED / ALBUM / STATS … | resting | 53 | 159 | 340 | 40 |
| 3 | tab | SHOP | resting | 59 | 165 | 62 | 28 |
| 4 | tab | OWNED | resting | 125 | 165 | 62 | 28 |
| 5 | tab | ALBUM | lit/selected | 192 | 165 | 62 | 28 |
| 6 | tab | STATS | resting | 258 | 165 | 62 | 28 |
| 7 | tab | EVENTS | resting | 325 | 165 | 62 | 28 |
| 8 | action-button | HOLD | resting | 53 | 559 | 340 | 36 |
| 9 | panel | MOON / 1,240 / SHOP / OWNED … | resting | 439 | 65 | 384 | 766 |
| 10 | tab-track | SHOP / OWNED / ALBUM / STATS … | resting | 461 | 159 | 340 | 40 |
| 11 | tab | SHOP | resting | 467 | 165 | 62 | 28 |
| 12 | tab | OWNED | resting | 533 | 165 | 62 | 28 |
| 13 | tab | ALBUM | resting | 600 | 165 | 62 | 28 |
| 14 | tab | STATS | lit/selected | 666 | 165 | 62 | 28 |
| 15 | tab | EVENTS | resting | 733 | 165 | 62 | 28 |
| 16 | panel | MOON / 1,240 / SHOP / OWNED … | resting | 847 | 65 | 384 | 574 |
| 17 | tab-track | SHOP / OWNED / ALBUM / STATS … | resting | 869 | 159 | 340 | 40 |
| 18 | tab | SHOP | resting | 875 | 165 | 62 | 28 |
| 19 | tab | OWNED | resting | 941 | 165 | 62 | 28 |
| 20 | tab | ALBUM | resting | 1008 | 165 | 62 | 28 |
| 21 | tab | STATS | resting | 1074 | 165 | 62 | 28 |
| 22 | tab | EVENTS | lit/selected | 1141 | 165 | 62 | 28 |

## Text styles in use

| Size | Tracking | Colour | Count | Examples |
|---|---|---|---|---|
| 12px | 1.92px | `rgb(222, 228, 236)` | 35 | MOON, PHOTOCARDS, AT THE TABLE, 42, 17, 3 |
| 12px | 1.92px | `rgba(222, 228, 236, 0.5)` | 27 | 2 OF 5, 01, MEALS EATEN, PERFECTLY GRILLED, BURNT, TOASTS |
| 12px | 0.48px | `rgba(222, 228, 236, 0.5)` | 13 | SHOP, OWNED, STATS, EVENTS, 2100.11.01, ALBUM |
| 56px | 0.56px | `rgb(222, 228, 236)` | 3 | 1,240 |
| 12px | 0.48px | `rgb(18, 18, 18)` | 3 | ALBUM, STATS, EVENTS |
| 28px | 1.28px | `rgba(222, 228, 236, 0.2)` | 3 | ? |
| 12px | 1.92px | `rgba(222, 228, 236, 0.2)` | 3 | 03, 04, 05 |
| 12px | 0.96px | `rgb(222, 228, 236)` | 1 | COLLECTED |
| 14px | 1.12px | `rgba(222, 228, 236, 0.5)` | 1 | HOLD |
| 11px | 2.42px | `rgba(222, 228, 236, 0.72)` | 1 | MOON ALBUM STATS EVENTS |

Tracking is the computed letter spacing in px; for example, 12 px × .16em = 1.92 px.
