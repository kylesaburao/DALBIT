# 15 | Photo mode overlay

| | |
|---|---|
| Brief | TILE 15, PHOTO MODE OVERLAY |
| Tile size | 1360 × 765 px |
| Screenshot | [`screenshots/15-photo.png`](../../screenshots/15-photo.png) |
| Standalone HTML | [`panels/15-photo.html`](../../panels/15-photo.html) |
| Canvas source | [`source/artboards/Photo.dc.html`](../../source/artboards/Photo.dc.html) |
| Inventory | [`data/inventory/15-photo.json`](../../data/inventory/15-photo.json) |

![Photo mode overlay](../../screenshots/15-photo.png)

## Purpose
Free-camera photo mode. The world is shown **crisp**, and every other HUD element is hidden.

## Top-centre plate
A near-opaque black-glass plate (95%, 2 px edge at 30%), 16 px padding.

1. **Controls row** (all 48 px tall, 24 px text):
   - EXIT, cancel style.
   - A vertical rule.
   - **SPEED group:** a fill-only rounded group holding the label SPEED, −, value 8, +.
   - A vertical rule.
   - **FOV group:** FOV, −, 70, +.
2. **Rule.**
3. **Hints, two lines 8 px apart.** Each hint is a key cap or gesture word, then its action, and hints are split by 16 px and a 1 px vertical rule:
   - [WASD] FLY | [E][Q] UP DOWN | DRAG TO LOOK | WHEEL FOV
   - [Z][X] SPEED | CLICK TO HIDE | [P] EXIT

## Bottom-right plates
- **UP and DOWN** (168 × 48 each), each with its key cap E or Q.
- **Touch hint:** TOUCH | DRAG TO LOOK | STICK TO FLY | TAP TO HIDE.

## Decisions
- **Grouping.** The client said it was "hard to tell what labels belong to what buttons" and "hard to tell if an instruction line ends" (round 1). The fixes:
  - Each stepper has its label inside a shared group.
  - Groups are split by rules.
  - Hints are discrete key-plus-action units with separators.
- **Consistent heights.** All controls are 48 px. Gestures are words, not key caps, and the hint box border was replaced by a rule (round 4).

## Element inventory

Measured from the render. There are 18 components; x and y are in px from the tile's top left. The full data is in [`data/inventory/15-photo.json`](../../data/inventory/15-photo.json).

| # | Component | Label | State | x | y | w | h |
|---|---|---|---|---|---|---|---|
| 1 | plate | EXIT / SPEED / 8 / FOV … | resting | 310 | 17 | 742 | 181 |
| 2 | cancel-button | EXIT | resting | 328 | 35 | 105 | 48 |
| 3 | chip | Less speed | resting | 590 | 35 | 48 | 48 |
| 4 | chip | More speed | resting | 694 | 35 | 48 | 48 |
| 5 | chip | Less fov | resting | 866 | 35 | 48 | 48 |
| 6 | chip | More fov | resting | 986 | 35 | 48 | 48 |
| 7 | key-cap | WASD | resting | 407 | 116 | 60 | 28 |
| 8 | key-cap | E | resting | 533 | 116 | 29 | 28 |
| 9 | key-cap | Q | resting | 570 | 116 | 30 | 28 |
| 10 | key-cap | Z | resting | 493 | 152 | 29 | 28 |
| 11 | key-cap | X | resting | 530 | 152 | 29 | 28 |
| 12 | key-cap | P | resting | 798 | 152 | 28 | 28 |
| 13 | plate | UP / E / DOWN / Q … | resting | 1141 | 558 | 204 | 140 |
| 14 | action-button | UP E | resting | 1159 | 576 | 168 | 48 |
| 15 | key-cap | E | resting | 1251 | 586 | 29 | 28 |
| 16 | action-button | DOWN Q | resting | 1159 | 632 | 168 | 48 |
| 17 | key-cap | Q | resting | 1275 | 642 | 30 | 28 |
| 18 | plate | TOUCH / DRAG / TO LOOK / STICK … | resting | 837 | 706 | 508 | 44 |

## Text styles in use

| Size | Tracking | Colour | Count | Examples |
|---|---|---|---|---|
| 12px | 1.92px | `rgba(222, 228, 236, 0.5)` | 10 | FLY, UP DOWN, TO LOOK, FOV, SPEED, TO HIDE |
| 12px | 0.96px | `rgb(222, 228, 236)` | 8 | WASD, E, Q, Z, X, P |
| 12px | 1.92px | `rgb(222, 228, 236)` | 7 | DRAG, WHEEL, CLICK, TOUCH, STICK, TAP |
| 24px | 1.92px | `rgb(222, 228, 236)` | 5 | EXIT, SPEED, 8, FOV, 70 |
| 24px | 1.92px | `rgba(222, 228, 236, 0.5)` | 2 | UP, DOWN |
| 11px | 2.42px | `rgba(222, 228, 236, 0.72)` | 1 | PHOTO |

Tracking is the computed letter spacing in px; for example, 12 px × .16em = 1.92 px.
