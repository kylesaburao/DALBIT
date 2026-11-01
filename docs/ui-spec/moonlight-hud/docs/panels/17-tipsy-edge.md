# 17 | Tipsy screen edge levels

| | |
|---|---|
| Brief | TILE 17, TIPSY SCREEN EDGE |
| Tile size | 1040 × 560 px |
| Screenshot | [`screenshots/17-tipsy-edge.png`](../../screenshots/17-tipsy-edge.png) |
| Standalone HTML | [`panels/17-tipsy-edge.html`](../../panels/17-tipsy-edge.html) |
| Canvas source | [`source/artboards/Tipsy.dc.html`](../../source/artboards/Tipsy.dc.html) |
| Inventory | [`data/inventory/17-tipsy-edge.json`](../../data/inventory/17-tipsy-edge.json) |

![Tipsy screen edge levels](../../screenshots/17-tipsy-edge.png)

## Purpose
A screen effect that grows with drinks: bands of the same dark glass fade in from all four edges, toward a clear centre.

## Levels
Four 368 × 207 previews in a 2 × 2 grid, each with a LEVEL n pill (28 px).

| Level | Band depth | Peak opacity |
|---|---|---|
| 1 | 24 px | .60 |
| 2 | 48 px | .75 |
| 3 | 72 px | .85 |
| 4 | 96 px | .95 |

Each band is a linear gradient from `rgba(20,22,24,peak)` at the edge to transparent.

## Decision
The original steps of 18, 36, 58 and 84 px at one opacity left levels 1 and 2 indistinguishable at this size. The depth and opacity now both step (round 4).

## Element inventory

Measured from the render. There are 4 components; x and y are in px from the tile's top left. The full data is in [`data/inventory/17-tipsy-edge.json`](../../data/inventory/17-tipsy-edge.json).

| # | Component | Label | State | x | y | w | h |
|---|---|---|---|---|---|---|---|
| 1 | pill | LEVEL 1 | resting | 288 | 227 | 83 | 28 |
| 2 | pill | LEVEL 2 | resting | 672 | 227 | 83 | 28 |
| 3 | pill | LEVEL 3 | resting | 288 | 450 | 83 | 28 |
| 4 | pill | LEVEL 4 | resting | 672 | 450 | 83 | 28 |

## Text styles in use

| Size | Tracking | Colour | Count | Examples |
|---|---|---|---|---|
| 12px | 0.96px | `rgb(222, 228, 236)` | 4 | LEVEL 1, LEVEL 2, LEVEL 3, LEVEL 4 |
| 11px | 1.76px | `rgba(222, 228, 236, 0.5)` | 1 | DARK GLASS CREEPS IN FROM ALL  |
| 11px | 2.42px | `rgba(222, 228, 236, 0.72)` | 1 | TIPSY EDGE |

Tracking is the computed letter spacing in px; for example, 12 px × .16em = 1.92 px.
