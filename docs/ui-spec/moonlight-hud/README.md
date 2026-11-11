# 달빛 MOONLIGHT HUD: UI mockup package

The complete HUD design for **달빛 MOONLIGHT**: a Roblox game set in a Korean BBQ restaurant on a two-floor glass sky junction, about 600 m up a Seoul megatower in the year 2100. It contains 18 panels covering every on-screen and in-world interface. All of them are drawn in one design language: dark smoked glass, cool-white LED type, rings for state, brass only in the world, and violet only for dancing.

This package is self-contained. It holds:

- Screenshots of every panel and of the whole board.
- Each panel as a standalone HTML page.
- The exact source files from the design canvas.
- The shared stylesheet and art, and the scripts that generated everything.
- A measured inventory of every element.
- Written documentation of every component, value, calculation and decision.

The live, editable canvas is at <https://claude.ai/artifact/CV78SMNQ1cWX7RHXoN9bXg>. It is private to its owner.

![Board overview](screenshots/00-board-overview.png)

---

## Start here

| If you want to… | Open |
|---|---|
| See the whole board | [`screenshots/00-board-overview.png`](screenshots/00-board-overview.png) |
| See one panel at full resolution (2×) | [`screenshots/`](screenshots/) |
| Inspect a panel in a browser (real fonts when online) | [`panels/`](panels/), e.g. [`panels/09-menu.html`](panels/09-menu.html) |
| Read what a panel contains and why | [`docs/panels/`](docs/panels/) |
| Rebuild the UI in-engine | [`docs/design-system.md`](docs/design-system.md), then [`docs/calculations.md`](docs/calculations.md) |
| Know why something looks the way it does | [`docs/decisions.md`](docs/decisions.md) |
| Know which copy is real and which is placeholder | [`docs/placeholders.md`](docs/placeholders.md) |
| Know how the images were made and checked | [`docs/rendering-and-verification.md`](docs/rendering-and-verification.md) |
| Read the original brief | [`brief/original-brief.txt`](brief/original-brief.txt) |

---

## The 18 panels

| # | Panel | What it is | Doc | Image | HTML |
|---|---|---|---|---|---|
| 01 | Hero | In-game screen: menu open beside the disc column | [doc](docs/panels/01-hero.md) | [png](screenshots/01-hero.png) | [html](panels/01-hero.html) |
| 02 | Right-edge column | Disc navigation: all six, non-staff and hover states | [doc](docs/panels/02-right-edge-column.md) | [png](screenshots/02-right-edge-column.png) | [html](panels/02-right-edge-column.html) |
| 03 | Settings | Music, ambience and effects sliders; reduce motion | [doc](docs/panels/03-settings.md) | [png](screenshots/03-settings.png) | [html](panels/03-settings.html) |
| 04 | Staff | Staff controls: sky, rain, drones, music rooms, crowd, banner, acts, teleport | [doc](docs/panels/04-staff.md) | [png](screenshots/04-staff.png) | [html](panels/04-staff.html) |
| 05 | Dance | Club, hard and more tabs; speed and shake; glowsticks | [doc](docs/panels/05-dance.md) | [png](screenshots/05-dance.png) | [html](panels/05-dance.html) |
| 06 | Emote | Gesture wheel and the MOON page of bought emotes | [doc](docs/panels/06-emote.md) | [png](screenshots/06-emote.png) | [html](panels/06-emote.html) |
| 07 | MOON shop | Buying, gifting and equipping cosmetics | [doc](docs/panels/07-moon-shop.md) | [png](screenshots/07-moon-shop.png) | [html](panels/07-moon-shop.html) |
| 08 | MOON album, stats, events | Photocards, player stats, event schedule | [doc](docs/panels/08-moon-album-stats-events.md) | [png](screenshots/08-moon-album-stats-events.png) | [html](panels/08-moon-album-stats-events.html) |
| 09 | Menu | Ordering: categories, items, quantities | [doc](docs/panels/09-menu.md) | [png](screenshots/09-menu.png) | [html](panels/09-menu.html) |
| 10 | Your orders | Order bar, order states, the check | [doc](docs/panels/10-your-orders.md) | [png](screenshots/10-your-orders.png) | [html](panels/10-your-orders.html) |
| 11 | Send | Gifting an item to another table | [doc](docs/panels/11-send.md) | [png](screenshots/11-send.png) | [html](panels/11-send.html) |
| 12 | Tablet and place | Wall tablet, seat labels, switch cards | [doc](docs/panels/12-tablet-and-place.md) | [png](screenshots/12-tablet-and-place.png) | [html](panels/12-tablet-and-place.html) |
| 13 | Party and desk | Invites, world marker, private rooms | [doc](docs/panels/13-party-and-desk.md) | [png](screenshots/13-party-and-desk.png) | [html](panels/13-party-and-desk.html) |
| 14 | Lift | Floor readout, floor buttons, doors | [doc](docs/panels/14-lift.md) | [png](screenshots/14-lift.png) | [html](panels/14-lift.html) |
| 15 | Photo | Free-camera photo mode controls | [doc](docs/panels/15-photo.md) | [png](screenshots/15-photo.png) | [html](panels/15-photo.html) |
| 16 | Banner and toast | Staff banner, toasts, prompts, run and jump | [doc](docs/panels/16-banner-and-toast.md) | [png](screenshots/16-banner-and-toast.png) | [html](panels/16-banner-and-toast.html) |
| 17 | Tipsy edge | Screen-edge effect, levels 1–4 | [doc](docs/panels/17-tipsy-edge.md) | [png](screenshots/17-tipsy-edge.png) | [html](panels/17-tipsy-edge.html) |
| 18 | Loading | The wordmark screen | [doc](docs/panels/18-loading.md) | [png](screenshots/18-loading.png) | [html](panels/18-loading.html) |

Each panel doc has:

- The screenshot, plus purpose, layout and contents with every state.
- The components used, and the decisions that shaped the panel.
- A measured table of every element: kind, label, state, x, y, width, height.
- The text styles in use.

---

## Design language in one screen

Full specification: [`docs/design-system.md`](docs/design-system.md).

- **Glass:** `#141618` at 85% with a 2 px `#DEE4EC` edge at 30%, 12 px radius and 16 px blur. Panels have 20 px padding.
- **Type:** Montserrat 500, always upper case and never wrapped. Text is cool-white LED `#DEE4EC` at three strengths: 100% (titles, values, selected), 55% (resting; brief 61 item 122), 20% (unavailable). A selected tab or chip is a 14% tint in its track, not a solid fill (brief 61 item 121); solid Led is the PRIMARY button role (item 112).

  | Use | Size |
  |---|---|
  | Chip labels | 14 px |
  | Headings | 12 px |
  | Messages | 18 px |
  | Big figure | 56 px |
  | Photo controls | 24 px |
- **Spacing (4 px grid):**

  | Step | Use |
  |---|---|
  | 4 | Inside tab tracks |
  | 8 | Icon to label, control to control, row to row |
  | 16 | Text to control, section to section |
  | 20 | Panel padding |
  | 16 | Screen edge |
- **Other colours:**
  - Matte black `#121212` as ink on lit white.
  - Brass `#B59258` for in-world labels only.
  - Violet `#7640E8` for the Dance panel and its disc only.
- **Separators:** no middle dots anywhere. Separators are vertical bars or rules.
- **Wordmark:** exactly **달빛 MOONLIGHT**.

Component rules the client set, in short:

| Component | Rule |
|---|---|
| Item chip | 36 px pill, 40% ring at rest, full ring when lit |
| Row action | Fixed **120 px**, centred label, aligned in one column per panel |
| Card-footer actions | Full width or equal halves |
| Cancel and dismiss | Solid grey fill, never an outline |
| Tabs (sections that own content) | One filled track, no outline per tab; selected = solid white fill with ink text (violet in Dance) |
| Long one-of-N lists (tracks, acts) | Fixed-height scrolling list of 3 rows, any length, no "X OF N" count |
| Quantity | One 120 px stepper, aligned with the row actions |
| Discs | 64 px, 16 px apart; labels only on hover |
| Status | Plain text, not a disabled button |

---

## Package layout

```
moonlight-hud/
├── README.md                  ← you are here
├── brief/original-brief.txt   the client's design brief, verbatim
├── screenshots/               00-board-overview.png + one 2× PNG per panel
├── panels/                    one standalone HTML page per panel (CSS inlined, art embedded)
├── docs/
│   ├── design-system.md       tokens, type, spacing, every component and state
│   ├── calculations.md        every derived number, with working
│   ├── board-layout.md        canvas coordinates and band maths
│   ├── decisions.md           every change request and how it was resolved
│   ├── placeholders.md        which copy is from the brief, invented or annotation
│   ├── rendering-and-verification.md   how images were made and checked; limits
│   └── panels/                one detailed doc per panel (18)
├── data/
│   ├── canvas.json            the canvas index: tile positions and sizes
│   └── inventory/             per-panel JSON of every element and its geometry
└── source/
    ├── artboards/             the 18 exact .dc.html files from the canvas
    ├── assets/                moonlight.css (the shared kit), scene.svg, liftcab.svg
    ├── generator/             Python that writes the artboards, layout, scene art and these docs
    └── tools/                 Playwright scripts: layout check, export, font calibration
```

### Regenerating

The generator and tools run with Python 3 and Node with Playwright. Their paths point at the folders used while designing, so set the paths at the top of each script first. Then run:

```
python3 source/generator/scenes.py <assets-dir>     # scene.svg, liftcab.svg
python3 source/generator/tiles_a.py                 # tiles 01–07
python3 source/generator/tiles_b.py                 # tiles 08–12
python3 source/generator/tiles_c.py                 # tiles 13–18
python3 source/generator/layout.py                  # canvas.json positions
node source/tools/check.js                          # layout and spacing check
node source/tools/export.js <out-dir>               # panels, screenshots, inventories
python3 source/generator/docs_panels.py <out-dir>   # docs/panels/*.md
```

Artboards on the canvas reference the stylesheet and art by server URL (`/_blob/…`). The copies in `panels/` replace those with inlined content.

---

## Known limitations

- **Screenshot font.** The PNGs use DejaVu Sans as a stand-in for Montserrat, because no font download was possible while building. Layout, spacing, colour and state are exact. For true letterforms, open the HTML in `panels/` online, or view the live canvas. See [rendering-and-verification.md](docs/rendering-and-verification.md).
- **Contrast.** Resting text is 55% (brief 61 item 122): about 5.05 : 1 on night glass. In daylight the glass darkens (item 125) to keep 4.5 : 1.
- **Touch targets.** Tabs (28 px) and list options (32 px) are below the 44 px touch guideline. They are fine for mouse and tight for phones.
- **Placeholder copy.** Some copy is invented: track and act names, rooms, two player names, some emotes and prices. See [placeholders.md](docs/placeholders.md).
- **Static interactions.** States are drawn rather than wired. The exception is disc hover, which works on the canvas.
- **Open decisions for the client:**
  - Whether HOLD under the album is still needed as a button.
  - Whether lit should mean "primary" on SWITCH and JOIN.
