# Rendering and verification

## How the files are produced

1. **Generator.** [`source/generator/`](../source/generator/) holds Python scripts that write every artboard from one shared kit:
   - [`kit.py`](../source/generator/kit.py) holds the icons, components (chips, steppers, tabs, discs, sliders), the page template and the tile heights.
   - `tiles_a.py`, `tiles_b.py` and `tiles_c.py` hold the 18 panels.
   - [`layout.py`](../source/generator/layout.py) computes the canvas positions.
   - [`scenes.py`](../source/generator/scenes.py) draws the two scene SVGs.
2. **Artboards.** [`source/artboards/*.dc.html`](../source/artboards/) are the exact files on the live canvas. Each one is a Design Component page: `<x-dc>` markup plus a logic block. The stylesheet and scene art are referenced by URLs on the canvas server.
3. **Standalone panels.** [`panels/*.html`](../panels/) contain the same markup with the stylesheet inlined and the scene art embedded as data URIs. Each opens in any browser with no server. When online, they load Montserrat and Noto Sans KR from Google Fonts and look exactly like the canvas. Offline, they fall back to system sans.
4. **Screenshots.** [`screenshots/*.png`](../screenshots/) are rendered at 2× in headless Chromium (Playwright) by [`source/tools/export.js`](../source/tools/export.js). The board overview is composed from them at the canvas coordinates.
5. **Inventories.** [`data/inventory/*.json`](../data/inventory/) list every visible element of each panel, each with:
   - its component kind and label;
   - its state (lit, unavailable, violet, hovered and so on);
   - its exact x, y, width and height within the tile;
   - every text style in use.

## Font caveat for the screenshots

The build environment had no network access to font services, so **the PNGs are rendered with DejaVu Sans** standing in for Montserrat. DejaVu is about 1–4% narrower and differs in glyph shape (for example, Montserrat's geometric M, W and G). Layout, spacing, colours and states in the PNGs are exact; letterforms are not.

For pixel-exact visuals, open the matching file in `panels/` with internet access, or view the live canvas.

## Automated layout check

[`source/tools/check.js`](../source/tools/check.js) renders every tile and fails on any of these:

| Check | Rule |
|---|---|
| Text inside a button | ≥ 10 px from the outline on each side. Tabs and key caps: ≥ 3 px. Round discs and wheel chips are exempt from side padding. |
| Text next to a control | ≥ 12 px. Rows are built with 16 px. |
| Icon, key cap or tag next to its label | ≥ 8 px |
| Control next to control | ≥ 6 px. Tabs within one track are exempt (4 px by design). |
| Element and its container | ≥ 10 px from a panel's inner edge; ≥ 4 px from a plate, strip or label frame; ≥ 8 px from the tile edge |
| Font compensation | Before measuring, every element's letter spacing is increased by 0.045 em (calibration in [calculations.md](calculations.md) §1) |

Final run: **all 18 tiles pass.** There are two deliberate exceptions, which the check reports and which were reviewed by eye:

- In photo-mode hints, a gesture word sits 8 px from its action, as one phrase ("DRAG TO LOOK").
- The photo-mode + button fills the end of its rounded group.

## Independent review

After the client's rounds, a separate reviewer judged every tile against the brief and the amended rules, without seeing how it was built. It returned 30 ranked findings, and every one was resolved or explicitly decided. See [decisions.md](decisions.md), round 4.

## Not verified

- The screenshots were not compared pixel by pixel against the live canvas in real Montserrat.
- Behaviour in the game engine (Roblox UI) isn't covered. The mock is HTML and CSS, and its numbers are meant as the specification to rebuild from.
- Hover is shown as a static state, and on the canvas through real CSS `:hover`. Other interactions (tab switching, steppers) are drawn, not wired.
