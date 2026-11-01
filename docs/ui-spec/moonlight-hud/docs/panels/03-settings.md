# 03 | Settings panel

| | |
|---|---|
| Brief | TILE 3, SETTINGS PANEL |
| Tile size | 680 × 765 px |
| Screenshot | [`screenshots/03-settings.png`](../../screenshots/03-settings.png) |
| Standalone HTML | [`panels/03-settings.html`](../../panels/03-settings.html) |
| Canvas source | [`source/artboards/Settings.dc.html`](../../source/artboards/Settings.dc.html) |
| Inventory | [`data/inventory/03-settings.json`](../../data/inventory/03-settings.json) |

![Settings panel](../../screenshots/03-settings.png)

## Purpose
Player audio and comfort settings.

## Layout
The panel (240 px) sits beside the full disc column, which has SETTINGS lit. Both are centred in the tile with a 16 px gap, the same relationship the panel has in game.

## Panel contents
1. **Heading:** SETTINGS.
2. **Three sliders**, each with its label and right-aligned readout above an 8 px gap, then the rail:
   - MUSIC 80%
   - AMBIENCE 100%
   - EFFECTS 60%
3. **Rule.**
4. **REDUCE MOTION** (50%) with a 44 × 24 switch, **off**: ring at 40%, thumb at left at 50%.

## Slider anatomy
A 12 px glass rail (8% fill, 1 px border at 22%), a lit LED fill with an 8 px glow, and a 20 px knob (glass centre, 2 px full ring). The knob centre and fill end both sit at `10px + (100% − 20px) × value`, so the knob stays inside the rail at 0% and 100% (calculations §6).

## Decisions
The review found the rails had collapsed to 2 px, a flex-basis bug, so the fill was invisible, and that the 100% knob overhung the rail. Both are fixed (round 4).

## Element inventory

Measured from the render. There are 11 components; x and y are in px from the tile's top left. The full data is in [`data/inventory/03-settings.json`](../../data/inventory/03-settings.json).

| # | Component | Label | State | x | y | w | h |
|---|---|---|---|---|---|---|---|
| 1 | panel | SETTINGS / MUSIC / 80% / AMBIENCE … | resting | 181 | 259 | 240 | 273 |
| 2 | slider | Music 80% | resting | 203 | 337 | 196 | 12 |
| 3 | slider | Ambience 100% | resting | 203 | 389 | 196 | 12 |
| 4 | slider | Effects 60% | resting | 203 | 441 | 196 | 12 |
| 5 | switch | Reduce motion | resting | 355 | 486 | 44 | 24 |
| 6 | disc | Photo | resting | 437 | 164 | 64 | 64 |
| 7 | disc | Moon | breathing ring | 437 | 244 | 64 | 64 |
| 8 | disc | Emote | resting | 437 | 324 | 64 | 64 |
| 9 | disc | Dance | resting | 437 | 404 | 64 | 64 |
| 10 | disc | Staff | resting | 437 | 484 | 64 | 64 |
| 11 | disc | Settings | lit/selected | 437 | 564 | 64 | 64 |

## Text styles in use

| Size | Tracking | Colour | Count | Examples |
|---|---|---|---|---|
| 12px | 1.92px | `rgb(222, 228, 236)` | 7 | SETTINGS, MUSIC, 80%, AMBIENCE, 100%, EFFECTS |
| 12px | 1.92px | `rgba(222, 228, 236, 0.5)` | 1 | REDUCE MOTION |
| 11px | 2.42px | `rgba(222, 228, 236, 0.72)` | 1 | SETTINGS |

Tracking is the computed letter spacing in px; for example, 12 px × .16em = 1.92 px.
