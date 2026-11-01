"""Writes docs/panels/*.md: hand-written description per panel + the measured element inventory."""
import json, os, sys
PKG = sys.argv[1]
P = {}

P['01-hero'] = dict(file='Main', title='Hero: menu open in game', brief='TILE 1, HERO', size='1360 × 765 (16:9)', body='''
## Purpose
This tile shows how the HUD sits in play. It is an in-game screenshot of the restaurant, softly blurred, with the MENU panel open beside the right-edge disc column. It is the reference for placement and scale: everything else on the board is a close-up of a part of this screen.

## Layout
- **Scene:** the restaurant illustration ([`scene.svg`](../../source/assets/scene.svg)) fills the tile. It is blurred (`blur(7px) brightness(.85)`) and darkened by an 18% `#0B0C0D` overlay so the glass reads clearly. The scene shows pale oak tables, round brass-ringed grills, charcoal walls, warm pendants and glass walls onto a Seoul night skyline.
- **Disc column:** 16 px from the right edge and vertically centred. Six 64 px discs, 16 px apart, top to bottom: PHOTO, MOON, EMOTE, DANCE, STAFF, SETTINGS. The brief lists them bottom to top. MOON's ring breathes (3.2 s). No disc is lit, because the menu opens from the table tablet, not from a disc.
- **MENU panel:** 440 px wide, vertically centred, its right edge 96 px from the screen edge (16 edge + 64 disc + 16 gap).
- **Toast:** "+20 MOON MEAL" pill (36 px, crescent icon), top centre, 60 px from the top. It sits under the Roblox top bar.
- **Board note**, bottom left: what this screen shows.

## MENU panel, top to bottom
1. **Title row:** MENU (12 px, 100%) at left. "TABLE 12 | SEAT 3" (12 px, 50%) and a 120 px SEND row action at right, 16 px apart.
2. **Category track:** six tabs in 3 columns × 2 rows, GRILL selected (solid fill, ink text).
3. **Rule.**
4. **Item rows:** each row is a 24 px glyph, then the name (14 px) over its English line (12 px, 50%), then a 120 px stepper.
   - SAMGYEOPSAL / PORK BELLY at 2 / 10. The ring is lit and − is enabled.
   - HANWOO GALBI / KOREAN BEEF SHORT RIB at 0 / 10. − is disabled.
   - CHADOLBAEGI / THIN-SLICED BRISKET at 0 / 10.
5. **Rule.**
6. **Order bar:** YOU 4 / 24 (100%) and TABLE 9 / 144 (50%), each with a 4 px progress rail (16.7% and 6.25%).
7. **Footer:** ORDER 3 ITEMS full width and lit (primary), then CHECK and JOIN as equal halves.

## Decisions
- The brief's "ORDER 3" became "ORDER 3 ITEMS" so the count's meaning is explicit (round 2).
- The steppers replaced separate − and + chips (round 3), so every row's control lines up with SEND.
- The tabs replaced ringed category chips (round 1), so categories read as navigation above the items they own.
- The lift HUD is deliberately absent, as the brief says.
''')

P['02-right-edge-column'] = dict(file='Column', title='Right-edge disc column states', brief='TILE 2, RIGHT-EDGE COLUMN, STATES', size='560 × 765', body='''
## Purpose
The disc column is the HUD's main navigation. This tile shows its three states side by side, with a legend.

## Layout
The three columns sit in an equal 3-column grid. Each has a letter label in one shared top row and a 464 px tall stage, with its discs vertically centred and right-aligned.

| Column | State | What's shown |
|---|---|---|
| A | All six, SETTINGS open | Gear disc lit (full ring and icon) because its panel is open. MOON breathing |
| B | Non-staff player | STAFF is absent. The other five (384 px stack) are re-centred on the same vertical centre. MOON pulses (1.6 s), meaning something new |
| C | Hover | The cursor rests on EMOTE. Its ring rises to 75%, and its label appears as a 28 px glass pill 8 px to the disc's left. All other labels stay hidden |

The legend sits at the bottom centre, 11 px board notes 8 px apart:

- A | ALL SIX, SETTINGS OPEN AND LIT
- B | NON-STAFF, FIVE RE-CENTRED, MOON PULSING
- C | LABELS STAY HIDDEN, ONE SHOWS ONLY ON HOVER
- ONE PANEL OPEN AT A TIME | NO CLOSE BUTTONS
- THE DISC TOGGLES ITS PANEL

## Behaviour (as specified)
- One panel is open at a time. Panels have no close buttons; tapping a lit disc closes its panel.
- Labels appear only on hover (client, round 1). On the live canvas this is real CSS hover, so mousing over any disc shows its label.

## Disc glyphs
All are thin line icons on a 24-unit grid with 1.6 stroke and round caps.

| Disc | Glyph |
|---|---|
| PHOTO | Camera |
| MOON | Crescent |
| EMOTE | Waving hand |
| DANCE | Music note in a circle |
| STAFF | ID badge |
| SETTINGS | Gear with six square teeth, as the brief specifies |
''')

P['03-settings'] = dict(file='Settings', title='Settings panel', brief='TILE 3, SETTINGS PANEL', size='680 × 765', body='''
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
''')

P['04-staff'] = dict(file='Staff', title='Staff sky panel', brief='TILE 4, STAFF SKY PANEL', size='520 × 1760', body='''
## Purpose
The staff-only control panel for the venue: sky, weather, drones, three music rooms, crowd, banner, visiting acts and teleports. It is tall, so it scrolls in game. A thin scrollbar runs down the right edge of the panel.

## Structure
The panel is 460 px wide, with an extra 8 px right padding for the scrollbar (408 px content). STAFF heads it, alone on its row. Then come ten sections separated by 1 px rules. Each section heading (12 px, 100%) has the **state in force** on its right (12 px, 50%; PAUSED is the only full-strength state, as an alert).

| Section | State | Control | Pattern |
|---|---|---|---|
| TIME | GOLDEN | Track of 7: SUNRISE, NOON, GOLDEN, SUNSET, BLUE, NIGHT, CYCLE (3 columns). GOLDEN selected | Tab track (one-of-N) |
| RAIN | AUTO | Track: ON, OFF, AUTO | Tab track |
| DRONES | LIVE | STOP, full width, resting | Card-footer action |
| MUSIC HALL | TRACK 2 | SKIP and PAUSE (halves), then a list box of 6 tracks with TRACK 2 selected (PLAYING) | Actions + list box |
| MUSIC HWA | TRACK 1 | SKIP and PAUSE, then a list box of 9 tracks with TRACK 1 selected (PLAYING) | Actions + list box |
| MUSIC ECLIPSE | **PAUSED** | SKIP and **RESUME (lit)**, then a list box of 20 tracks, scrolled to 12–14, with TRACK 14 selected (PAUSED) | Actions + list box |
| CROWD | BUSY | Track: LOW, NORMAL, BUSY, EVENT | Tab track |
| BANNER | SHOWING | Full-width text field (typed case kept), then SEND full width | Field + action |
| VISIT | ACT 2 | RANDOM full width, then a list box of 12 acts with ACT 2 selected (ON STAGE) | Action + list box |
| TELEPORT | none | 2 × 2 grid: G STREET, 150 LOWER, 151 MOONLIGHT, 181 SKY GARDEN | Actions |

## Why three different control patterns
- **Tab track:** a one-of-N setting with a small, fixed set (time, rain, crowd).
- **List box:** a one-of-N choice over a set of **any length**. A music room can hold 20+ tracks and VISIT any number of acts (client, round 5). The box always shows 3 rows of 32 px and scrolls. The thumb's size and position reflect the real count (calculations §3). Headers deliberately show no "X OF N" count (client).
- **Ringed action buttons:** commands that happen once (SKIP, PAUSE, STOP, SEND, RANDOM, teleports).

## Decisions
- The brief listed TIME's state as CYCLE while GOLDEN was lit. The review flagged the contradiction, so the state now reads GOLDEN. CYCLE is an option in the same track.
- The brief's DRONES "START … lit" while LIVE became STOP at rest, mirroring PAUSE and RESUME.
- The brief asked for teleport chips three to a row. "181 SKY GARDEN" can't fit a third of 408 px at 14 px, so they are two to a row in an equal grid (round 1, column consistency).
''')

P['05-dance'] = dict(file='Dance', title='Dance panel', brief='TILE 5, DANCE PANEL', size='1080 × 840', body='''
## Purpose
Choosing and tuning dances. This is the only place the violet accent `#7640E8` appears, along with its disc.

## Style
"Matte black #121212 nightclub style with thin white LED hairlines": every Dance panel is `#121212` with a 2 px white border at 22% and chips on an ink fill.

## Main panel (CLUB tab), 400 px
1. **Tab track:** CLUB (selected, solid violet), HARD, MORE.
2. **Controls row:** RANDOM (120 px action) at left. GLOWSTICKS label with a violet switch, **on**, at right.
3. **SPEED slider:**
   - Readout 1X.
   - Seven notches at 0.25X steps from 0.5X to 2X.
   - Tick labels 0.5X (pinned left), 1X and 1.5X (centred on their notches), 2X (pinned right).
   - Knob at 33.3%.
4. **SHAKE slider:** 40%.
5. **Rule.**
6. **Two-column dance grid:**
   - JACKING.
   - **CUTTING SHAPES**, playing: violet ring and 20% violet fill.
   - BERLIN SWAY, LIQUID.
   - Two shop dances, dimmed and spanning both columns, with a lock and price: TUTTING MOON | MOON 300, ECLIPSE SPIN | MOON 450.
   - A thin scrollbar runs beside the grid only, since only the list scrolls.

Beside the panel sits the **DANCE disc**, ringed violet because its panel is open.

## Tab strips (right column)
These show the other two tabs' contents, each panel with the same 28 px right padding so chip widths match.

- **HARD:** HAKKEN, JUMPSTYLE, JUMPSTYLE PAIR, RUNNING MAN, T-STEP, STOMP.
- **MORE:** BOUNCE, TWO-STEP, ARM SWAY, FIST PUMP, SHUFFLE, JUMP, SPIN, HANDS-UP WAVE, CLASSIC 1, CLASSIC 2, CLASSIC 3.

## Decisions
- Tabs are a filled track, distinct from the dance chips they own. The client used this panel as the example of the hierarchy problem (round 1).
- Tick labels sit on their notches (round 4).
- CLASSIC 3 is a normal-width cell rather than a full-row button, which would read as an action (round 4).
''')

P['06-emote'] = dict(file='Emote', title='Emote wheel', brief='TILE 6, EMOTE WHEEL', size='560 × 840', body='''
## Purpose
A radial picker for gestures, plus the MOON page of bought emotes.

## Gestures wheel, 400 px
- A glass disc with a 124 px hub reading GESTURES over "1 / 2".
- Eight slots at a radius of 134 px, starting at the top and going clockwise, with hairline spokes between them.
- Six slots hold 80 px round chips, each a line icon over a 12 px name:
  - TOAST (selected, lit ring)
  - BOW, WAVE, POINT, CHEER, LAUGH
- Two slots are empty: dashed rings at 18%.

## MOON page wheel, 320 px
- Hub: MOON over "2 / 2".
- 72 px chips at a radius of 116 px:
  - Owned: HEART, SHINE.
  - Locked: lock icon over price 200, 300 or 450, dimmed to 20%.
  - Three empty.
- To its right, board notes explain bought emotes, locked prices and paging with Q and E.

## Geometry
Slot positions, spoke angles and clearances are worked out in calculations §5. Neighbouring slots on the MOON wheel have 16.8 px between circles, and 8 px to the rim.

## Decisions
- The page counter uses the spaced format "1 / 2", matching "2 / 10" elsewhere.
- The MOON wheel grew from 240 to 320 px so owned emotes show their names at 12 px (round 4).
''')

P['07-moon-shop'] = dict(file='MoonShop', title='MOON panel: shop and owned', brief='TILE 7, MOON PANEL, SHOP and OWNED', size='960 × 824', body='''
## Purpose
Spending and managing MOON, the in-game currency, on cosmetic chopsticks and cups.

## Shared MOON header (all five MOON panels)
- "MOON" (12 px) then the big total **1,240** (56 px), 16 px apart on one baseline.
- **Saving off:** a small 22 px warning icon (a rounded triangle with "!", LED 100%, labelled "Saving off") at the right end of the header row. It appears only while saving is off; with saving on, the header shows only the total. No text is shown (client, round 7).
- A tab track of five: SHOP, OWNED, ALBUM, STATS, EVENTS.

Panel width is 384 px, from the code's 96 units.

## SHOP panel (left)
- **CHOPSTICKS** heading (50%).
- LACQUER CHOPSTICKS with MOON 150.
- **RED LACQUER, opened** (highlighted row, 8% fill):
  - The item with MOON 150 lit.
  - Rule.
  - FOR YOU with BUY.
  - FOR SOMEONE HERE with **GIFT (lit)**.
  - Rule.
  - GIFT TO heading.
  - MINJI with SEND, HARU with SEND.
- BANGJJA BRASS SET with MOON 200.
- TITANIUM 2100 with MOON 300.
- **CUP** heading.
- BRASS SOJU CUP with MOON 150.
- ONGGI SHOT CUP with "OWNED" as plain 50% text, centred in the same 120 px column.

Every price and button is a 120 px row action. They form one right-hand column, including inside the opened row, whose side margins match the panel's.

## OWNED panel (right)
- **CHOPSTICKS:** LACQUER CHOPSTICKS with EQUIP. RED LACQUER with a GIFT FROM MINJI tag under its name, and EQUIP.
- **CUP:** ONGGI SHOT CUP with **WORN (lit)**.

## Empty states (below OWNED)
- GIFT TO: NO ONE ELSE HERE.
- OWNED: NOTHING YET.

## Decisions
- **GIFT TO.** The brief's BUY/GIFT chips with a name picker went through three iterations. The client flagged "looks bad", then "column inconsistencies". It ended as labelled rows that keep every button in the 120 px column (rounds 1–2).
- **Slot icons removed.** Removing the leading icons from the rows freed 32 px for names; the slot headings already name the category (round 2).
- **Status vs button.** OWNED is status text, not a disabled button. The worn item's button reads WORN rather than a lit EQUIP, so no explanatory note is needed (round 4).
''')

P['08-moon-album-stats-events'] = dict(file='MoonInfo', title='MOON panel: album, stats and events', brief='TILE 8, MOON PANEL, ALBUM, STATS, EVENTS', size='1260 × 872', body='''
## Purpose
The remaining three MOON tabs, side by side. Each has the shared MOON header with its tab selected.

## ALBUM
- **Header row:** PHOTOCARDS with set progress **2 OF 5** (50%).
- **Card grid:** 3 columns of portrait cards at 3:4.
  - **01, collected:** line-art portrait, star at top right, number at bottom left.
  - **02, flipped:** shows its back, a crescent over COLLECTED and 2100.11.01, with a full ring.
  - **03–05, missing:** dashed outline, faint dashed silhouette and a "?".
- **HOLD**, full width. There is no hint text below it (client, round 7).

## STATS
Three groups, each a 12 px heading over label (50%) and value (100%) rows, 8 px apart, separated by rules:

| Group | Rows |
|---|---|
| AT THE TABLE | MEALS EATEN 42, PERFECTLY GRILLED 17, BURNT 3, TOASTS 9, BANCHAN REFILLS 12 |
| ON SHIFT | SHIFTS 4, TRAYS CARRIED 61, DRINKS MIXED 8, GUESTS SEATED 20, TRACKS PLAYED 15 |
| OUT AND ABOUT | VENUES VISITED 3, CELEBRITIES MET 2, PHOTOCARDS 6, UMBRA FOUND YES, NIGHTS OUT 5 |

## EVENTS
| Group | Header state | Rows |
|---|---|---|
| EVENT | ON | STARTED BY: AUTOMATIC; ENDS: AT DAWN |
| SCHEDULE | EVERY 3 NIGHTS | NIGHT 7: TONIGHT (full strength); NIGHT 10: TOMORROW; NIGHT 13: IN 2 NIGHTS |
| SERVER | none | PLAYERS 12, TIME 21:40, WEATHER CLEAR, CROWD BUSY |

## Note
HOLD is kept because the brief asks for it. The hold-to-flip hint was removed at the client's request (round 7), so HOLD is now the only cue for flipping a card.
''')

P['09-menu'] = dict(file='Menu', title='Menu: item list and categories', brief='TILE 9, MENU, ITEM LIST AND CATEGORIES', size='1432 × 684', body='''
## Purpose
The ordering panel's item list in two categories, the seventh category's unlock state, and samples of the other categories.

## GRILL panel, 440 px
Same structure as the hero's menu. Rows:

- SAMGYEOPSAL / PORK BELLY, 0 / 10.
- MOKSAL / PORK NECK, 0 / 10.
- HANWOO RIBEYE / KOREAN BEEF RIBEYE, **2 / 10** (lit stepper).
- MOONRISE CUT with an **UNBROKEN** tag / SOY-PEAR GLAZED SHORT RIB, 0 / 10. Glyph: crescent, marking a signature item.

## DRINKS panel
DRINKS selected in the track. Glyphs: bottle for SOJU, glass for the rest.

- SOJU / ORIGINAL, SERVED ICE COLD.
- SOMAEK / SOJU STIRRED INTO BEER.
- MOONWATER / YUJA SODA, BLUE TO VIOLET.
- HALO / OMIJA AND PEAR, NO ALCOHOL.

## Right column
- **Seventh category:** the same track with **AFTER DARK** added as a seventh tab at 20% with a crescent. It appears only once UMBRA is found.
- **Samples:** one panel of three sections, each a heading plus rows 8 px apart, sections 16 px apart with rules:
  - **SETS:** MOONLIGHT SET / PORK AND BEEF FOR THE TABLE (cloche glyph).
  - **PLATES:** DOENJANG JJIGAE / SOYBEAN PASTE STEW; REFILL BANCHAN / MORE SIDES, ON THE HOUSE (bowl glyph).
  - **DESSERTS:** CLOUDLINE BINGSU / SHAVED MILK ICE, INJEOLMI (bingsu glyph).

## Row anatomy and budget
| Part | Width |
|---|---|
| Glyph | 24 px |
| Gap | 8 px |
| Text (name 14 px over English line 12 px .04em) | 228 px budget |
| Gap | 16 px |
| Stepper | 120 px |

The longest English line uses about 219.5 px of the 228 (calculations §2). The client caught "PORK AND BEEF FOR THE TABLE" touching the old stepper in round 3, which is why the budget exists.
''')

P['10-your-orders'] = dict(file='Orders', title='Order bar, your orders and check', brief='TILE 10, MENU, ORDER BAR, YOUR ORDERS AND CHECK', size='508 × 1288', body='''
## Purpose
The bottom of the menu panel through an order's life. There are three card states and one button variant. The YOU and TABLE bars stay in every state so the panel doesn't jump.

## ORDERING
- Bars: YOU 4 / 24, TABLE 9 / 144.
- ORDER 3 ITEMS (lit, full width), then CHECK and JOIN.
- YOUR ORDERS:
  - "2 X SAMGYEOPSAL, +1 MORE" with COOKING, **highlighted** (8% fill, state at 100%). This is the line that just changed.
  - "1 X SOJU" with POURING.

## WAITING
- Bars.
- ORDER is disabled and reads WAIT FOR DELIVERY.
- One CHECK and one JOIN. A table has one cheque, so they never repeat (client, round 1).
- YOUR ORDERS: 2 X HANWOO RIBEYE SENT; 1 X DOENJANG JJIGAE PREPARING; 1 X MOONRISE CUT CHEF'S PLATE; 2 X SOMAEK ON ITS WAY.

## ORDER BUTTON VARIANT
The ORDER button alone, disabled, reading TABLE FULL. This is shown separately so CHECK and JOIN aren't duplicated.

## AFTER THE CHECK
- Bars.
- ORDER at rest. CHECK disabled. JOIN.
- YOUR ORDERS: **THANK YOU** and **0 WON** (18 px message), then NO OPEN ORDERS (50%).

## Row anatomy
Order lines are 14 px text with a 12 px state at right. They use 8 × 12 px padding with −12 px margins, so the text stays on the panel's text edge whether or not the row is highlighted.
''')

P['11-send'] = dict(file='Send', title='Send a gift', brief='TILE 11, MENU, SEND A GIFT', size='1848 × 560', body='''
## Purpose
Sending an item to another table, shown as four title states of the 440 px menu panel.

## States
1. **SEND: PICK AN ITEM.** The title's button becomes a grey **CANCEL** while in send mode. Rows, each with a 120 px PICK:
   - SOJU / ORIGINAL, SERVED ICE COLD.
   - SOMAEK / SOJU STIRRED INTO BEER.
   - MOONWATER / YUJA SODA, BLUE TO VIOLET.
   - HALO / OMIJA AND PEAR, NO ALCOHOL.
2. **SEND SOMAEK TO.** CANCEL in the title. Rows TABLE 14 / 3 SEATED and TABLE 22 / 2 SEATED (table glyph), each with SEND.
3. **GIFT SENT.** Check glyph and a resting SEND, since send mode has ended. The row SOMAEK / TO TABLE 14 shows SENT as plain status text.
4. **Refusals replace the title.** Five one-row strips, 8 px apart, each with CANCEL:
   - NOBODY SEATED THERE
   - NOT SERVED THERE
   - NOT UNLOCKED
   - THAT IS YOUR TABLE
   - NO TABLE SEATED TO SEND TO

## Decisions
- **CANCEL replaces the lit SEND.** The brief had "the lit SEND chip in the title cancelling". A lit button labelled SEND that cancels contradicts both its label and the cancel style, so in send mode it reads CANCEL in the grey cancel style (round 4).
- **Spacing.** Text and actions keep 16 px. The 228 px text budget fits the longest gloss (calculations §2). This was the client's first spacing report (round 1).
''')

P['12-tablet-and-place'] = dict(file='Tablet', title='Table tablet and place labels', brief='TILE 12, TABLE TABLET AND PLACE LABELS', size='1432 × 716', body='''
## Wall tablet (left)
Three screens. Each tablet is 260 × 360 with a 2 px brass bezel (22 px radius, 10 px inset) around a glass screen. The header row reads 달빛 MOONLIGHT at left and TABLE 12 at right (12 px, 50%).

| Screen | Contents |
|---|---|
| Menu prompt | Meat glyph (34 px), MENU (lit 120 px button), TAP TO ORDER |
| On its way | Cloche glyph, ORDER ON ITS WAY (18 px), 2 X SAMGYEOPSAL |
| Thank you | THANK YOU (18 px) over 0 WON (48 px) |

## In-world labels (right, 520 px)
A floor area holding:

- The seat mat: a 200 × 92 rounded rectangle with a thin cool-white outline and soft glow.
- Above the mat, the floating place label "TABLE 12 | SEAT 3": black glass with a brass hairline frame, joined to the mat by a brass hairline.
- A note pill "YOUR PLACE IS TABLE 12, SEAT 3" (28 px) at top left.
- A 48 px way-back disc with a brass rim and the number 3, captioned WAY BACK.

## Switch cards (bottom centre in game)
Standard panels, each a question (18 px) over two equal buttons:

- SWITCH TO SEAT 5?: SWITCH (lit), KEEP SEAT 3 (cancel style).
- JOIN TABLE 14, SEAT 2?: JOIN (lit), KEEP TABLE 12, SEAT 3 (cancel style).

## Decisions
- **Wordmark.** The tablet wordmark changed from DALBIT to MOONLIGHT (round 1).
- **Keep is a dismissal.** The keep option uses the cancel style (round 1).
- **0 WON size.** 0 WON dropped from 56 to 48 px so it clears the screen edge (round 4).
''')

P['13-party-and-desk'] = dict(file='Party', title='Party HUD and host desk', brief='TILE 13, PARTY HUD AND HOST DESK PANEL', size='1240 × 648', body='''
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
''')

P['14-lift'] = dict(file='Lift', title='Lift HUD', brief='TILE 14, LIFT HUD', size='600 × 765', body='''
## Purpose
The lift panel on the left screen edge, over a blurred walnut-and-brass cab ([`liftcab.svg`](../../source/assets/liftcab.svg)).

## Panels (232 px each)
Both panels have the same body:

- A rule.
- Floor buttons, highest first, full width, 8 px apart:
  - 181 SKY GARDEN
  - **151 MOONLIGHT** (lit: called)
  - 150 LOWER
  - G STREET
- A rule.
- Two 64 px door discs: **door open** (centre bar with chevrons pointing out) and **door close** (chevrons pointing in).

The title differs:

| Panel | Title |
|---|---|
| IN MOTION | "151" at 56 px beside a 36 px rounded triangle arrow pointing up, with a two-step fading trail below it (30% and 12%) showing it gliding |
| TITLE VARIANT | LOADING at 24 px in the same 56 px row |

Board notes at bottom: CALLED FLOOR STAYS LIT; ARROW GLIDES UP WITH A FADED TRAIL.

## Decision
At 56 px, LOADING is 272 px wide and can't fit the real 188 px content width. The variant is shown inside a real lift panel at 24 px (round 4) rather than in an oversized frame.
''')

P['15-photo'] = dict(file='Photo', title='Photo mode overlay', brief='TILE 15, PHOTO MODE OVERLAY', size='1360 × 765', body='''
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
''')

P['16-banner-and-toast'] = dict(file='Banner', title='Banner, toasts, sprint and prompts', brief='TILE 16, BANNER, TOAST, SPRINT DISC, PROMPTS', size='1240 × 518', body='''
## Contents
- **Staff banner:** a slim LED strip at top centre, 28 px tall.
  - No ring; a 1 px full-strength bottom line and a soft glow.
  - Text: DOORS AT NINE, ECLIPSE OPENS, kept in the typed case.
- **Toasts** under the top bar: +20 MOON MEAL (crescent) and GIFT FROM MINJI (gift glyph). Both are 36 px pills, 8 px apart.
- **Proximity prompts** (bottom centre): [E] SIT; [E] JOIN over JUMPSTYLE PAIR.
- **Touch movement** (bottom right):
  - RUN: a 64 px disc, lit while sprint is on.
  - JUMP: a 96 px disc.
  - Both are icon-only, like every disc.

## Decisions
- The banner was restyled as a strip so a staff announcement never reads as a toast (round 4).
- RUN's internal label was removed for consistency with the other discs (round 4).
''')

P['17-tipsy-edge'] = dict(file='Tipsy', title='Tipsy screen edge levels', brief='TILE 17, TIPSY SCREEN EDGE', size='1040 × 560', body='''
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
''')

P['18-loading'] = dict(file='Loading', title='Loading screen', brief='TILE 18, LOADING SCREEN', size='920 × 518 (16:9)', body='''
## Contents
A full 16:9 screen of black smoked glass with only the wordmark, perfectly centred:

- **달빛:** Noto Sans KR 500 at 112 px, cool-white LED with a 28 px glow at 35%.
- **MOONLIGHT:** 48 px, .16em tracking (with matching left padding so it centres optically), 12 px below, with a softer glow.

Generous empty space, and nothing else.

## Decisions
- The wordmark is "달빛 MOONLIGHT". The brief said DALBIT; the client changed it and kept the Hangeul (round 1).
- The Latin tracking was reduced from .24em to .16em to balance the lockup (round 4).
''')

def inv_tables(slug):
    d = json.load(open(os.path.join(PKG, 'data/inventory', slug + '.json')))
    out = ['## Element inventory', '',
           f'Measured from the render. There are {len(d["items"])} components; x and y are in px from the tile\'s top left. The full data is in [`data/inventory/{slug}.json`](../../data/inventory/{slug}.json).', '']
    if d['items']:
        out += ['| # | Component | Label | State | x | y | w | h |', '|---|---|---|---|---|---|---|---|']
        for i, it in enumerate(d['items'], 1):
            lab = it['label'].replace('|', '\\|') or '–'
            out.append(f'| {i} | {it["kind"]} | {lab} | {it["state"] or "resting"} | {it["x"]} | {it["y"]} | {it["w"]} | {it["h"]} |')
    else:
        out.append('No interactive components. This tile is the wordmark only.')
    out += ['', '## Text styles in use', '', '| Size | Tracking | Colour | Count | Examples |', '|---|---|---|---|---|']
    for s in sorted(d['textStyles'], key=lambda s: -s['count']):
        size, ls, col = [x.strip() for x in s['style'].split('|')]
        ex = ', '.join(e.replace('|', '\\|') for e in s['examples'])
        out.append(f'| {size} | {ls} | `{col}` | {s["count"]} | {ex} |')
    out.append('')
    out.append('Tracking is the computed letter spacing in px; for example, 12 px × .16em = 1.92 px.')
    return '\n'.join(out)

os.makedirs(os.path.join(PKG, 'docs/panels'), exist_ok=True)
for slug, p in P.items():
    md = f'''# {slug[:2]} | {p['title']}

| | |
|---|---|
| Brief | {p['brief']} |
| Tile size | {p['size']} px |
| Screenshot | [`screenshots/{slug}.png`](../../screenshots/{slug}.png) |
| Standalone HTML | [`panels/{slug}.html`](../../panels/{slug}.html) |
| Canvas source | [`source/artboards/{p['file']}.dc.html`](../../source/artboards/{p['file']}.dc.html) |
| Inventory | [`data/inventory/{slug}.json`](../../data/inventory/{slug}.json) |

![{p['title']}](../../screenshots/{slug}.png)

{p['body'].strip()}

{inv_tables(slug)}
'''
    open(os.path.join(PKG, 'docs/panels', slug + '.md'), 'w').write(md)
print(len(P), 'panel docs')
