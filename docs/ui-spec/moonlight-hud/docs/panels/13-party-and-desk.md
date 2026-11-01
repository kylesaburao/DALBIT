# 13 | Party HUD and host desk

| | |
|---|---|
| Brief | TILE 13, PARTY HUD AND HOST DESK PANEL |
| Tile size | 1240 × 648 px |
| Screenshot | [`screenshots/13-party-and-desk.png`](../../screenshots/13-party-and-desk.png) |
| Standalone HTML | [`panels/13-party-and-desk.html`](../../panels/13-party-and-desk.html) |
| Canvas source | [`source/artboards/Party.dc.html`](../../source/artboards/Party.dc.html) |
| Inventory | [`data/inventory/13-party-and-desk.json`](../../data/inventory/13-party-and-desk.json) |

![Party HUD and host desk](../../screenshots/13-party-and-desk.png)

## Party HUD
- **Proximity prompt:** a glass pill with a key cap **E** and TABLE FOR 4. It is the same prompt component as SIT and JOIN on the banner tile.
- **World marker:** YOUR TABLE in black glass with a brass frame and table glyph, with a brass chevron pointing down at the table.
- **Invite card** (bottom centre in game):
  - INVITE TO YOUR TABLE.
  - An equal 3-column grid of player buttons with a person glyph: MINJI, HARU, JUNO.
  - CANCEL, full width, cancel style.
- **Empty state:** INVITE TO YOUR TABLE, NO ONE ELSE HERE, CANCEL.
- **Invitee card:** MINJI INVITES YOU TO TABLE 12 (18 px), then JOIN (lit) and NOT NOW (cancel style) as equal halves.

## Host desk: PRIVATE ROOMS (420 px)
Rows: door glyph, then the room name (14 px) over status (12 px), then a 120 px action.

| Room | Status | Action |
|---|---|---|
| ROOM 1 | FREE | BOOK |
| ROOM 2 | BOOKED, YOU (status and glyph at full strength) | **RELEASE (lit)** |
| ROOM 3 | BOOKED | BOOK, disabled |
| ROOM 4 | FREE | BOOK |

## Decisions
- **Invite row width.** Name buttons fill the same content width as CANCEL (client, round 1: "the top row is not the same content width as the cancel").
- **Room actions.** BOOK and RELEASE are the same 120 px width with centred text. The client used this panel as the example (rounds 1–2).
- **Key cap.** The prompt's E is a key cap, not a lit ring, which would read as a selected disc (round 4).

## Element inventory

Measured from the render. There are 17 components; x and y are in px from the tile's top left. The full data is in [`data/inventory/13-party-and-desk.json`](../../data/inventory/13-party-and-desk.json).

| # | Component | Label | State | x | y | w | h |
|---|---|---|---|---|---|---|---|
| 1 | key-cap | E | resting | 51 | 96 | 29 | 28 |
| 2 | in-world-label | YOUR TABLE | resting | 41 | 179 | 158 | 38 |
| 3 | panel | INVITE TO YOUR TABLE / MINJI / HARU / JUNO … | resting | 321 | 86 | 420 | 164 |
| 4 | action-button | MINJI | resting | 343 | 140 | 120 | 36 |
| 5 | action-button | HARU | resting | 471 | 140 | 120 | 36 |
| 6 | action-button | JUNO | resting | 599 | 140 | 120 | 36 |
| 7 | cancel-button | CANCEL | resting | 343 | 192 | 376 | 36 |
| 8 | panel | INVITE TO YOUR TABLE / NO ONE ELSE HERE / CANCEL … | resting | 321 | 295 | 420 | 146 |
| 9 | cancel-button | CANCEL | resting | 343 | 383 | 376 | 36 |
| 10 | panel | MINJI INVITES YOU TO TABLE 12 / JOIN / NOT NOW … | resting | 321 | 487 | 420 | 118 |
| 11 | action-button | JOIN | lit/selected | 343 | 547 | 184 | 36 |
| 12 | cancel-button | NOT NOW | resting | 535 | 547 | 184 | 36 |
| 13 | panel | PRIVATE ROOMS / ROOM 1 / FREE / BOOK … | resting | 781 | 86 | 420 | 293 |
| 14 | row-action-button | BOOK | resting | 1059 | 161 | 120 | 36 |
| 15 | row-action-button | RELEASE | lit/selected | 1059 | 213 | 120 | 36 |
| 16 | row-action-button | BOOK | unavailable | 1059 | 265 | 120 | 36 |
| 17 | row-action-button | BOOK | resting | 1059 | 317 | 120 | 36 |

## Text styles in use

| Size | Tracking | Colour | Count | Examples |
|---|---|---|---|---|
| 14px | 1.12px | `rgb(222, 228, 236)` | 11 | TABLE FOR 4, YOUR TABLE, CANCEL, JOIN, NOT NOW, ROOM 1 |
| 11px | 1.76px | `rgba(222, 228, 236, 0.5)` | 6 | PROXIMITY PROMPT, WORLD MARKER, INVITE \| BOTTOM CENTRE, EMPTY STATE, INVITEE CARD, HOST DESK |
| 14px | 1.12px | `rgba(222, 228, 236, 0.5)` | 6 | MINJI, HARU, JUNO, NO ONE ELSE HERE, BOOK |
| 12px | 1.92px | `rgb(222, 228, 236)` | 3 | INVITE TO YOUR TABLE, PRIVATE ROOMS |
| 12px | 0.48px | `rgba(222, 228, 236, 0.5)` | 3 | FREE, BOOKED |
| 12px | 0.96px | `rgb(222, 228, 236)` | 1 | E |
| 18px | 1.44px | `rgb(222, 228, 236)` | 1 | MINJI INVITES YOU TO TABLE 12 |
| 12px | 0.48px | `rgb(222, 228, 236)` | 1 | BOOKED \| YOU |
| 14px | 1.12px | `rgba(222, 228, 236, 0.2)` | 1 | BOOK |
| 11px | 2.42px | `rgba(222, 228, 236, 0.72)` | 1 | PARTY AND DESK |

Tracking is the computed letter spacing in px; for example, 12 px × .16em = 1.92 px.
