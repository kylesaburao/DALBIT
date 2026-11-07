# Brief 54: the STAFF panel as a control dashboard, and Hanmadang naming

The user, 2026-11-07: "run a staff UI consistency pass: stadium and Hanmadang terms are inconsistent. They should all read as Hanmadang instead of saying Stadium. furthermore the UI should expand horizontally outwards more like a complete staff control panel rather than a list. Design it under a hierarchical control dashboard layout. Draft out a visual sketch and get my feedback before committing to implementation"; then "I mean the ui expand outwards for staff panel ONLY".

Sketch: https://claude.ai/artifact/JuMzfESiCokB8ysYvDjA6n (the director's, Montserrat on the house glass, 1280 by 720).

## The user's answers (2026-11-07)

1. **Layout:** a top status bar (TIME, RAIN, CROWD, DRONES, VISIT, BANNER states), then three columns: WORLD (TIME, RAIN, HOUSE CROWD, DRONES, BANNER), VENUES (a tab track HALL, HWA, ECLIPSE, HANMADANG; under the selected venue its MUSIC with SKIP, PAUSE and the track list, its CROWD, its LIGHTS and the LASERS row of brief 51 item 82), and GUESTS AND MOVES (VISIT, TELEPORT with group tabs). "Corrections required on labels overrunning the container control, such as button text overrunning the button element itself": every chip, tab, pill and list row is sized from its label (Kit.Display's ChipPaddingX and the measured text), wrapping to a new row rather than squeezing; no label ever passes its control's edge.
2. **Venue target:** "The selected tab" (the rec): LIGHTS and LASERS act on the venue picked in the tabs, wherever the staff member stands; the tabs open on the venue they stand in.
3. **Naming:** "All UI text" (the rec): the STAFF panel, MOON's EVENTS tab and the teleport labels read HANMADANG, never STADIUM; the teleport stop "STADIUM FLOOR" reads "FLOOR" under the HANMADANG group; the song title "Stadium Rave" becomes "Hanmadang Rave".
4. **Phones:** "Columns become tabs" (the rec): below a width that fits the three columns, WORLD, VENUES and GUESTS AND MOVES become three tabs at the top, one column shown at a time.
5. The panel only: no other HUD changes. Kit.Display's values, the pending outline (brief 49) and every control's behaviour stay.
