# 18 | Loading screen

| | |
|---|---|
| Brief | TILE 18, LOADING SCREEN |
| Tile size | 920 × 518 (16:9) px |
| Screenshot | [`screenshots/18-loading.png`](../../screenshots/18-loading.png) |
| Standalone HTML | [`panels/18-loading.html`](../../panels/18-loading.html) |
| Canvas source | [`source/artboards/Loading.dc.html`](../../source/artboards/Loading.dc.html) |
| Inventory | [`data/inventory/18-loading.json`](../../data/inventory/18-loading.json) |

![Loading screen](../../screenshots/18-loading.png)

## Contents
A full 16:9 screen of black smoked glass with only the wordmark, perfectly centred:

- **달빛:** Noto Sans KR 500 at 112 px, cool-white LED with a 28 px glow at 35%.
- **MOONLIGHT:** 48 px, .16em tracking (with matching left padding so it centres optically), 12 px below, with a softer glow.

Generous empty space, and nothing else.

## Decisions
- The wordmark is "달빛 MOONLIGHT". The brief said DALBIT; the client changed it and kept the Hangeul (round 1).
- The Latin tracking was reduced from .24em to .16em to balance the lockup (round 4).

## Element inventory

Measured from the render. There are 0 components; x and y are in px from the tile's top left. The full data is in [`data/inventory/18-loading.json`](../../data/inventory/18-loading.json).

No interactive components. This tile is the wordmark only.

## Text styles in use

| Size | Tracking | Colour | Count | Examples |
|---|---|---|---|---|
| 112px | normal | `rgb(222, 228, 236)` | 1 | 달빛 |
| 48px | 7.68px | `rgb(222, 228, 236)` | 1 | MOONLIGHT |
| 11px | 2.42px | `rgba(222, 228, 236, 0.72)` | 1 | LOADING |

Tracking is the computed letter spacing in px; for example, 12 px × .16em = 1.92 px.
