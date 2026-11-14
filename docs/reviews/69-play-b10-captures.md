# Brief 69 Play b10 captures against the boards (read-only review, 2026-11-14)

Spec: `docs/ui-spec/player-sky-car/` (Pilot board 1, 4, 5 and the `build.mjs` pilotPanel), brief 69 items 60-67.
Captures: `docs/sky-car-captures/play69b10-pilot-hud-hover-desktop.jpg` (HEIGHT 13 M) and
`...chase-camera-hull-on-guard-rail-desktop.jpg` (HEIGHT 1 M). Both are 1920 x 981 images of a 1287 x 658 viewport, so
1 board px = 1.492 image px. The panel scale is 1 (658/720 is under PanelMin). The two world-view captures show no
sky-car screen element.

## Verdict: pass, no differences from the boards (0 SMALL, 0 LARGER)

Measured in the image, divided by 1.492, against the board (T.Pad 20, Sec 16, Row 8, Margin 16, PanelW 288, 2 px ring):

| Element | Board | Capture | Match |
|---|---|---|---|
| Panel box | 288 x 188 plus ring, left Margin 16 | 433 x 285 image px = 290 x 191, left 22 image px = 14.7 | yes (ring/edge rounding) |
| Title row | SKY CAR 18 px left, state word S55 right, one row | SKY CAR left, HOVER dim at the right edge, one row | yes |
| Side padding | 20 + ring | left 21.4, right 20.8 | yes |
| SPEED / HEIGHT rows | label S55 left, value LED right, "0 M/S", "13 M" / "1 M" | same text and colours; row pitch 41 image px = 27.5 (board 28) | yes |
| LOCK / EXIT pair | two 44 px pills, gap 8, key caps L and SPACE | height 64 image px = 43, gap 13 = 8.7, caps 27 tall | yes |
| EXIT at 13 M | Unavailable, 20 percent, no standing line | dim text and cap, no extra line | yes |
| EXIT at 1 M | live Secondary | full brightness | yes |
| Glass | night 85 percent (Kit GlassTransparencyNight 0.15) | scene faintly visible behind, text crisp | yes |
| Order | title row, readouts, buttons | same | yes |

One row, margin and padding: every text row is a single row; no wrap or clipping ("SPACE" cap fits). Spacing agrees
with Kit.Display grid (Pad 20, Sec 16, Row 8, Margin 16). Key cap side padding is 6 in the board and capture; item 66
keeps 8 on the house grid, so it is accepted.

## Not sky-car, seen only
- The FIRST NIGHT 0/6 strip pill and HIDE button sit top centre (known, finding 1b of `69-screens-vs-boards.md`); no
  TOO HIGH toast was on screen, so the overlap was not re-seen.
- Capture 1's world is black (no scene behind the panel); that is the world, not a screen difference. Say if it
  needs a look.

## Not checked
- Panel vertical centring in the usable height (needs the topbar height in the image; the chat sits in the
  top-left and the numbers are within a pixel or two).
- Phone screens (no captures), the toast and the passenger panel (not in these captures).
