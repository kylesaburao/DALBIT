# Board layout

The board is laid out as an infinite canvas of 18 separate artboards. Each tile is its own self-contained file, so it can be edited, exported or handed off independently. The canvas index is [`data/canvas.json`](../data/canvas.json). An overview render is [`screenshots/00-board-overview.png`](../screenshots/00-board-overview.png).

The board title is "달빛 MOONLIGHT HUD". It is a 72 px bold canvas note at y = −300, spanning the full 3,360 px board width.

## Bands

The brief asks for the hero at top left, then the disc column and settings, then DANCE, EMOTE and MOON, then the menu and ordering tiles, then the in-world and bottom tiles. The bands follow that order:

| Band | y | Height | Tiles (left to right) |
|---|---|---|---|
| 1 | 0 | 765 | Hero, Right-edge column, Settings, Staff (spans bands 1–2) |
| 2 | 885 | 840 | Dance, Emote, MOON shop |
| 3 | 1,880 | 1,288 | MOON album, stats and events; Menu; Your orders |
| 4 | 3,288 | 716 | Send; Tablet and place |
| 5 | 4,124 | 765 | Party and desk; Lift; Photo |
| 6 | 5,009 | 560 | Banner and toast; Tipsy edge; Loading |

## Every tile

| # | File | Caption | x | y | w | h |
|---|---|---|---|---|---|---|
| 01 | `Main.dc.html` | HERO | 0 | 0 | 1360 | 765 |
| 02 | `Column.dc.html` | RIGHT-EDGE COLUMN | 1440 | 0 | 560 | 765 |
| 03 | `Settings.dc.html` | SETTINGS | 2080 | 0 | 680 | 765 |
| 04 | `Staff.dc.html` | STAFF | 2840 | 0 | 520 | 1760 |
| 05 | `Dance.dc.html` | DANCE | 0 | 885 | 1080 | 840 |
| 06 | `Emote.dc.html` | EMOTE | 1160 | 885 | 560 | 840 |
| 07 | `MoonShop.dc.html` | MOON SHOP | 1800 | 885 | 960 | 824 |
| 08 | `MoonInfo.dc.html` | MOON ALBUM STATS EVENTS | 0 | 1880 | 1260 | 872 |
| 09 | `Menu.dc.html` | MENU | 1340 | 1880 | 1432 | 684 |
| 10 | `Orders.dc.html` | YOUR ORDERS | 2852 | 1880 | 508 | 1288 |
| 11 | `Send.dc.html` | SEND | 0 | 3288 | 1848 | 560 |
| 12 | `Tablet.dc.html` | TABLET AND PLACE | 1928 | 3288 | 1432 | 716 |
| 13 | `Party.dc.html` | PARTY AND DESK | 0 | 4124 | 1240 | 648 |
| 14 | `Lift.dc.html` | LIFT | 1320 | 4124 | 600 | 765 |
| 15 | `Photo.dc.html` | PHOTO | 2000 | 4124 | 1360 | 765 |
| 16 | `Banner.dc.html` | BANNER AND TOAST | 0 | 5009 | 1240 | 518 |
| 17 | `Tipsy.dc.html` | TIPSY EDGE | 1320 | 5009 | 1040 | 560 |
| 18 | `Loading.dc.html` | LOADING | 2440 | 5009 | 920 | 518 |

The tile numbers match the brief's TILE 1–18. Two caption differences from the brief's list: the brief calls tile 1 the hero but gives no caption, so it reads HERO, and tile 18's caption is LOADING as listed.

## Why separate artboards rather than one 16:9 sheet

The brief describes a single 16:9 presentation sheet. On the canvas the board is split into separate tiles for three reasons:

- Each tile can be resized to its content, which avoids dead space inside the frame.
- Each tile is editable on its own.
- Each tile exports as its own image.

Gutters are 80 px horizontally and 120 px vertically, and bands share top edges, so the composition still reads as one aligned sheet in the overview.

## Tile anatomy

Every tile has:

- A `#0B0C0D` ground, a 1 px frame at 16% LED and a 16 px radius.
- A caption at top left: 11 px, .22em tracking, 72% LED, 18 px from the top and 22 px from the left.
- Optional board notes (11 px at 50%) that label states outside the game panels. Notes are documentation, not game UI.
