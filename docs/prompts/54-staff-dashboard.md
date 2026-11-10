# Brief 54: the STAFF panel as a control dashboard, and Hanmadang naming

The user, 2026-11-07: "run a staff UI consistency pass: stadium and Hanmadang terms are inconsistent. They should all read as Hanmadang instead of saying Stadium. furthermore the UI should expand horizontally outwards more like a complete staff control panel rather than a list. Design it under a hierarchical control dashboard layout. Draft out a visual sketch and get my feedback before committing to implementation"; then "I mean the ui expand outwards for staff panel ONLY".

Sketch: https://claude.ai/artifact/JuMzfESiCokB8ysYvDjA6n (the director's, Montserrat on the house glass, 1280 by 720).

## The user's answers (2026-11-07)

1. **Layout:** a top status bar (TIME, RAIN, CROWD, DRONES, VISIT, BANNER states), then three columns: WORLD (TIME, RAIN, HOUSE CROWD, DRONES, BANNER), VENUES (a tab track HALL, HWA, ECLIPSE, HANMADANG; under the selected venue its MUSIC with SKIP, PAUSE and the track list, its CROWD, its LIGHTS and the LASERS row of brief 51 item 82), and GUESTS AND MOVES (VISIT, TELEPORT with group tabs). "Corrections required on labels overrunning the container control, such as button text overrunning the button element itself": every chip, tab, pill and list row is sized from its label (Kit.Display's ChipPaddingX and the measured text), wrapping to a new row rather than squeezing; no label ever passes its control's edge.
2. **Venue target:** "The selected tab" (the rec): LIGHTS and LASERS act on the venue picked in the tabs, wherever the staff member stands; the tabs open on the venue they stand in.
3. **Naming:** "All UI text" (the rec): the STAFF panel, MOON's EVENTS tab and the teleport labels read HANMADANG, never STADIUM; the teleport stop "STADIUM FLOOR" reads "FLOOR" under the HANMADANG group; the song title "Stadium Rave" becomes "Hanmadang Rave".
4. **Phones:** "Columns become tabs" (the rec): below a width that fits the three columns, WORLD, VENUES and GUESTS AND MOVES become three tabs at the top, one column shown at a time.
5. The panel only: no other HUD changes. Kit.Display's values, the pending outline (brief 49) and every control's behaviour stay.

## The accepted design (the user, 2026-11-07: "accepted", on v5)

The user rejected v1 ("the hierarchical layout is convoluted") and v2 ("still too convoluted and tries to show too much at a time. use progressive disclosure"), asked for screenshots before any proposal, and accepted v5 after three rounds of an independent evaluator (SHIP). It replaces item 1's layout and item 4's phone answer. Sketch: the canvas above, top row (V5closed, V5music, V5phonenav, V5phonemusic); renders `<scratchpad>/staffshot/V5*.png`; generator `<scratchpad>/staffshot/v5gen.py` (the reference for sizes).

6. **Closed:** one rail of categories, 280 wide, grouped EVERYWHERE (TIME, RAIN, DRONES, BANNER), VENUES (MUSIC, CROWD, LIGHTS, LASERS), PEOPLE (VISIT, TELEPORT). Each row is 44 tall: the name left, its state right in the secondary text (ellipsis when long). The STAFF title and the close button (closes the whole panel) share the header.
7. **Open:** pressing a category opens one detail pane (448 wide) beside the rail, on the side away from the edge discs, so the panel grows outward; pressing it again or another category switches. The pane has its title (a step larger than STAFF) and only that category's controls: a VENUE chip row first for the venue categories (LIGHTS and LASERS act on the chosen venue, item 2), settings as outlined chips (selected: full ring and a light fill), one-shot actions as filled pills (SKIP, PAUSE, BLACKOUT DROP...), list rows (tracks, acts) as 44-tall rows with a tag on the right only for the active state (PLAYING, ON STAGE; no WAITING tag on every row).
8. **Phone:** one column at a time: the rail, then a pane with a back chip (STAFF), the title centred and the close button; both scroll, with a bottom fade as the cue; rows never shrink.
9. **Spacing:** 24 px inside each column on every side; Kit.Display's values throughout; every control sized from its measured label (HudText) plus its padding, wrapping rather than squeezing. Every state is checked against a capture for padding and fit before it's reported.

## The director's calls on b1's survey (2026-11-07), for the user to overrule

10. CROWD's venue row reads HOUSE, ECLIPSE, HANMADANG (HOUSE is the house-wide crowd). MUSIC's reads the four zones; LIGHTS and LASERS the two show venues. Each pane opens on the venue the staff member stands in, else the first chip.
11. The BUILD version line sits small at the rail's foot, under PEOPLE.
12. LASERS' rail state reads the chosen venue's last forced level (FAN, GROUP, VENUE) while it lasts, else AUTO.
13. Text sizes come from Kit.Display (names 14, states and labels 12); only the two title sizes and the rail, pane, row and inset sizes are added, to Kit.Atmosphere.Panel; Kit.Display is unchanged.
14. "Stadium Rave" shows as "Hanmadang Rave" through a display-title override; the library credit stays. The STAFF chat command becomes `/music hanmadang`, with "stadium" kept as a hidden alias. The DJ's hype line follows the label ("Hands up, HANMADANG").
