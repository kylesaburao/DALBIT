# 10 | Order bar, your orders and check

| | |
|---|---|
| Brief | TILE 10, MENU, ORDER BAR, YOUR ORDERS AND CHECK |
| Tile size | 508 × 1288 px |
| Screenshot | [`screenshots/10-your-orders.png`](../../screenshots/10-your-orders.png) |
| Standalone HTML | [`panels/10-your-orders.html`](../../panels/10-your-orders.html) |
| Canvas source | [`source/artboards/Orders.dc.html`](../../source/artboards/Orders.dc.html) |
| Inventory | [`data/inventory/10-your-orders.json`](../../data/inventory/10-your-orders.json) |

![Order bar, your orders and check](../../screenshots/10-your-orders.png)

## Purpose
The bottom of the menu panel through an order's life. There are three card states and one button variant. The YOU and TABLE bars stay in every state so the panel doesn't jump.

## ORDERING
- Bars: YOU 4 / 24, TABLE 9 / 144.
- ORDER 3 ITEMS (lit, full width), then CHECK and JOIN.
- YOUR ORDERS:
  - "2 X SAMGYEOPSAL, +1 MORE" with COOKING, **highlighted** (8% fill, state at 100%). This is the line that just changed.
  - "1 X SOJU" with POURING.

## WAITING
- Bars.
- ORDER is disabled and reads WAIT FOR DELIVERY.
- One CHECK and one JOIN. A table has one cheque, so they never repeat (client, round 1).
- YOUR ORDERS: 2 X HANWOO RIBEYE SENT; 1 X DOENJANG JJIGAE PREPARING; 1 X MOONRISE CUT CHEF'S PLATE; 2 X SOMAEK ON ITS WAY.

## ORDER BUTTON VARIANT
The ORDER button alone, disabled, reading TABLE FULL. This is shown separately so CHECK and JOIN aren't duplicated.

## AFTER THE CHECK
- Bars.
- ORDER at rest. CHECK disabled. JOIN.
- YOUR ORDERS: **THANK YOU** and **0 WON** (18 px message), then NO OPEN ORDERS (50%).

## Row anatomy
Order lines are 14 px text with a 12 px state at right. They use 8 × 12 px padding with −12 px margins, so the text stays on the panel's text edge whether or not the row is highlighted.

## Element inventory

Measured from the render. There are 15 components; x and y are in px from the tile's top left. The full data is in [`data/inventory/10-your-orders.json`](../../data/inventory/10-your-orders.json).

| # | Component | Label | State | x | y | w | h |
|---|---|---|---|---|---|---|---|
| 1 | panel | YOU / 4 / 24 / TABLE / 9 / 144 … | resting | 35 | 78 | 440 | 301 |
| 2 | action-button | ORDER 3 ITEMS | lit/selected | 57 | 144 | 396 | 36 |
| 3 | action-button | CHECK | resting | 57 | 188 | 194 | 36 |
| 4 | action-button | JOIN | resting | 259 | 188 | 194 | 36 |
| 5 | highlighted-row | 2 X SAMGYEOPSAL, +1 MORE / COOKING … | resting | 45 | 289 | 420 | 34 |
| 6 | panel | YOU / 4 / 24 / TABLE / 9 / 144 … | resting | 35 | 424 | 440 | 369 |
| 7 | action-button | WAIT FOR DELIVERY | unavailable | 57 | 490 | 396 | 36 |
| 8 | action-button | CHECK | resting | 57 | 534 | 194 | 36 |
| 9 | action-button | JOIN | resting | 259 | 534 | 194 | 36 |
| 10 | panel | TABLE FULL … | resting | 35 | 839 | 440 | 80 |
| 11 | action-button | TABLE FULL | unavailable | 57 | 861 | 396 | 36 |
| 12 | panel | YOU / 4 / 24 / TABLE / 9 / 144 … | resting | 35 | 964 | 440 | 281 |
| 13 | action-button | ORDER | resting | 57 | 1030 | 396 | 36 |
| 14 | action-button | CHECK | unavailable | 57 | 1074 | 194 | 36 |
| 15 | action-button | JOIN | resting | 259 | 1074 | 194 | 36 |

## Text styles in use

| Size | Tracking | Colour | Count | Examples |
|---|---|---|---|---|
| 12px | 1.92px | `rgba(222, 228, 236, 0.5)` | 11 | TABLE, 9 / 144, POURING, SENT, PREPARING, CHEF'S PLATE |
| 12px | 1.92px | `rgb(222, 228, 236)` | 10 | YOU, 4 / 24, YOUR ORDERS, COOKING |
| 14px | 1.12px | `rgb(222, 228, 236)` | 7 | ORDER 3 ITEMS, 2 X SAMGYEOPSAL, +1 MORE, 1 X SOJU, 2 X HANWOO RIBEYE, 1 X DOENJANG JJIGAE, 1 X MOONRISE CUT |
| 14px | 1.12px | `rgba(222, 228, 236, 0.5)` | 7 | CHECK, JOIN, ORDER, NO OPEN ORDERS |
| 11px | 1.76px | `rgba(222, 228, 236, 0.5)` | 4 | ORDERING, WAITING \| ONE CHECK AND ONE JO, ORDER BUTTON VARIANT \| TABLE F, AFTER THE CHECK |
| 14px | 1.12px | `rgba(222, 228, 236, 0.2)` | 3 | WAIT FOR DELIVERY, TABLE FULL, CHECK |
| 18px | 1.44px | `rgb(222, 228, 236)` | 2 | THANK YOU, 0 WON |
| 11px | 2.42px | `rgba(222, 228, 236, 0.72)` | 1 | YOUR ORDERS |

Tracking is the computed letter spacing in px; for example, 12 px × .16em = 1.92 px.
