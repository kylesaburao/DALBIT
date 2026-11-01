# HUD spec vs game: survey (read-only)

Spec: `docs/ui-spec/moonlight-hud/` (README, docs/design-system.md, docs/panels/*.md, docs/placeholders.md, source/generator/kit.py ICONS).
Code: `studio/` at main 25b27b6a. Repo root below is `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox`.

Run-context legend: **SCREEN** = runtime ScreenGui (Rojo client script). **WORLD-RT** = in-world GUI or model made at runtime (client or server script, Rojo; no MOONLIGHT build turn). **WORLD-EDIT** = built at Edit time by studio/build or studio/context (needs a MOONLIGHT build turn).
Tag legend: **[NO SYSTEM]** = the spec draws it and the game has no system behind it (new scope). **[GAME-ONLY]** = the game has it and the spec does not draw it. **[ENGINE]** = needs something Roblox UI can't do natively.

Global facts used below:
- No screen UI uses images. There are no rbxassetid icons anywhere in the HUD code. Glyphs are drawn from Frames: the settings gear (SettingsRules.gear), menu glyphs (MenuGlyphs), lift arrow and door symbols (LiftGui). Everything else is text: disc words, "-" and "+".
- Edge discs: every disc except Settings shows a **word inside it, always**. There are no hover labels anywhere (no MouseEnter on discs).
- Every chip/button is a "flush key with a ring": fill is `Kit.Display.Button` (#141618) at ButtonTransparency 0.5, plus a 2 px ring. The game has no tab track, list box, stepper, cancel fill, highlight row, key cap, tag pill (except MenuGlyphs.tag), switch or LED strip component.
- Edge lines inside panels (look.rule, ui.rule, MenuChrome) use GlassEdge at 0.7 (30%). The spec uses 18% for inner rules.

---

## 01 Hero (menu open beside the disc column)
- **Owner:** composite. Disc column is b3 (EdgeSlot), but each disc is drawn by its own client: Settings b3, STAFF b5, DANCE b4, EMOTE b3, MOON b2 (MoonPanel), PHOTO b3. MENU is b2. The toast is b3 per the split, but its code is `MoonToast.luau`, which belongs to the MOON panel modules (b2): flag.
- **Files:** `studio/player/client/EdgeSlot.luau`, `studio/services/ReplicatedStorage/DalbitFood/MenuPanel.client.luau` (+ MenuShell, MenuRows, MenuCard, MenuOrders), `studio/player/client/MoonToast.luau`. All SCREEN.
- **Differences:** the panel-level ones are in 02, 09 and 10. The hero adds only the following.
  - The toast pill has no crescent icon, and its top gap is ScreenMargin (16) under the top bar, where the spec has 60 px from the top.
  - The menu is placed by SettingsRules.panel, centred on the right as if a disc stood in the column. That matches the spec's 96 px right inset.
  - MOON breathing: see 02.
- **Icons (spec):** camera, moon, wave, note, badge, gear (discs); meat x3 (rows); minus, plus (steppers); moon (toast).
- **Icons (game):** disc words; a Frames gear; 3D food models in ViewportFrames instead of glyphs; text "-" and "+".

## 02 Right-edge column
- **Owner:** b3 (EdgeSlot, Settings, Emote and Photo discs). Flag: hover labels and icon discs touch every disc client: `sky/client/PanelFrame.luau` (b5), `club/client/DanceHudView.luau` and `DanceHudLook.luau` (b4), `player/client/MoonPanel.luau` and `MoonRing.luau` (b2).
- **Files:** `studio/player/client/EdgeSlot.luau` and the six disc makers above (Settings.client, EmoteWheel.client, PhotoCamera.client). All SCREEN.
- **Missing:**
  - Hover-only labels: a 28 px glass pill 8 px left of the disc, with the ring rising to 75% on hover.
  - Icon-only discs with 26 px line icons. The game shows words: PHOTO, MOON, EMOTE (Kit.Emotes.ButtonLabel "Emote"), DANCE, STAFF; Settings shows a Frames gear.
- **States:**
  - Lit = ring and word Primary. Matches.
  - Dance: an "eclipse" disc; its violet rim breathes with the club Swell. Spec: violet ring while the panel is open.
  - MOON (MoonRing): breathes only while an event is on, or for the once-a-session welcome (PulsePeriod 3 s, depth 0.35). Spec: breathes at rest always (3.2 s) and pulses at 1.6 s when something is new. **[NO SYSTEM]** a "something new" signal for MOON.
  - Order, 16 px gap, 64 px discs, the non-staff re-centre and one panel at a time (EdgeOpenAttribute): all already match.
  - [GAME-ONLY] the column wraps to a second column on short screens, and the gap tightens to RowGap.
- **Icons (spec):** camera, moon, wave, note, badge, gear. **Game:** text words plus the Frames gear. The gear's ring is GlyphWeight 4 px thick, while spec strokes are 1.6 on a 24 grid (about 1.7 px at 26 px).

## 03 Settings
- **Owner:** b3.
- **Files:** `studio/player/client/Settings.client.luau`, `SettingsRules.luau`, `SettingsNames.luau`; Kit.Settings (Kit.luau ~7909). SCREEN.
- **Missing:**
  - Switch component (44x24, 14 px thumb). REDUCE MOTION is a ringed chip, lit while on.
  - Slider rail per spec: 8% fill, 1 px border at 22%, LED fill with 8 px glow **[ENGINE glow]**, 20 px knob. The game's rail is RailHeight 12 with a LED fill and a 20 px knob; the fill/border alphas differ.
  - Rule before the toggle.
- **[GAME-ONLY]** a LEFT-HANDED toggle (Kit.Settings.Toggles), which the spec omits.
- **Copy:** SETTINGS, MUSIC, AMBIENCE, EFFECTS and "80%" all match. Width 240 (60 Units) matches.
- **Icons:** gear (disc only). Game: Frames gear.

## 04 Staff
- **Owner:** b5 (sky panel frame, TIME, RAIN, DRONES, TELEPORT). Flag: several sections belong to other areas:
  - MUSIC (`PanelMusic`; data is Kit.Sound): sound area.
  - CROWD (`PanelCrowd` sets DalbitNpcs Crowd): b1.
  - LIGHTS (`PanelLights`, ClubLights): b4.
  - VISIT (`PanelVisit`, DalbitCeleb): celeb area.
  - BANNER (`PanelBanner`): b3 per the split.
- **Files:** `studio/sky/client/SkyPanel.client.luau`, `PanelUi`, `PanelFrame`, `PanelWidth`, `PanelTime`, `PanelRain`, `PanelDrones`, `PanelMusic`, `PanelCrowd`, `PanelLights`, `PanelBanner`, `PanelVisit`, `PanelTeleport`, `CrowdRow`, `LightsRow`, `VisitRow`. SCREEN.
- **Missing:**
  - Tab tracks for TIME, RAIN and CROWD. All are ringed chips: TIME 3 per row with CYCLE across the full row; RAIN and CROWD in one row.
  - List boxes (3 rows of 32 px, 2-digit number, state word on the right) for the MUSIC tracks and VISIT acts. The game uses a chip per track, one to a row (the panel is as wide as the longest title), and VISIT chips 3 to a row.
  - A full-width text field style (36 px pill, ring 30%).
- **Sizes and states:**
  - Panel width: spec 460 fixed (408 content). Game: as wide as the widest chip set (PanelWidth), MaxHeight 0.65 of the screen.
  - TELEPORT: spec 2x2 grid. Game: KeyColumns 3 to a row.
  - DRONES: spec STOP at rest while LIVE. Game: START, lit while live.
  - Headings with the state on the right already exist (ui.row). Spec renders PAUSED at full strength as an alert.
  - MUSIC zones: spec SKIP and PAUSE as halves, with RESUME lit. Game: the same words, as chips.
- **[GAME-ONLY]:**
  - RAIN has a STORM option (spec: ON, OFF, AUTO only).
  - A whole LIGHTS section (BLACKOUT DROP, STROBE BURST, LASER SWEEP, FOG BLAST, AUTO, CONFETTI).
  - The VISIT refusal line and its half-lit "waiting for a table" chip state.
  - The CROWD lock reason "EVENT NIGHT: LOCKED UNTIL DAWN", with the levels Disabled.
  - Chat-command backups.
- **Copy:**
  - VISIT: the spec has RANDOM plus ACT 1..12. The game has RANDOM, UNBROKEN, SEOAH, ODA RYU, GLITCH, LENA, HEXA, MARA (Kit.Celeb.StaffChips).
  - Tracks: the spec has TRACK n. The game shows Kit.trackTitle of the zone's playlist, in its own case (HudText.Keep.Track).
- **Icons:** none in the spec beyond the disc (badge). Game: text only.

## 05 Dance
- **Owner:** b4. The shop-dance tap goes through ProfileState.openShop into the MOON panel (b2/b3).
- **Files:** `studio/club/client/DanceHud.client.luau`, `DanceHudView`, `DanceHudLook`, `DanceHudWidgets`, `DanceHudSlider`, `DanceHudDance`, `DanceHudConfig`, `DanceHudLayout`, `DanceHudRules`; `studio/player/client/DancePlay.luau`; Kit.ClubLife.Client (Kit.luau ~5490). SCREEN.
- **Missing:**
  - Tab track (CLUB, HARD, MORE as one filled track, selected = solid violet). The game's tabs are pills side by side: an active pill is violet, a resting one has an LED hairline.
  - Violet switch for GLOWSTICKS. The game uses a toggle pill.
  - Notch tick labels (0.5X, 1X, 1.5X, 2X) under the speed rail. The game draws notches as LED ticks with no labels.
  - The lock icon on shop dances.
  - A 120 px RANDOM action.
- **Sizes and states:**
  - Panel: spec #121212 solid with a 2 px white border at 22%. Game: PanelColor Black at PanelTransparency 0.25, StrokeThickness 1 at HairlineTransparency 0.55.
  - Playing chip: violet ring plus 20% fill (ActiveFillTransparency 0.8). Matches.
  - Spec width 400 with 2 columns (MoveColumns 2 matches). The game's width comes from the longest chip.
  - Spec: the SHAKE slider always shows. Game: SHAKE shows only in ECLIPSE and sits in the scrolling body, not the head.
- **[GAME-ONLY]:** the THROW pill (ECLIPSE with glowsticks on); the speed slider is notched only in ECLIPSE and smooth elsewhere.
- **Copy:**
  - Speed label: game "1.5×" (U+00D7, from DancePlay.label), spec "1.5X".
  - Shop rows: spec TUTTING MOON 300 and ECLIPSE SPIN MOON 450 (invented). Real shop moves (Catalogue MOVE): TUTTING, WAACKING, SHUFFLE KICK, HEEL TURN, STEEL STOMP, HARDSTYLE KICK, all 300.
- **Icons (spec):** note (disc), lock. **Game:** text only; the disc is an eclipse with the word DANCE.

## 06 Emote wheel
- **Owner:** b3. The MOON page reads Catalogue / ProfileState (b2).
- **Files:** `studio/player/client/EmoteWheel.client.luau`, `Wheel.luau`, `EmotePages.luau`, `EmoteNames.luau`, SeatPose* modules; Kit.Emotes (~6250). SCREEN.
- **Missing:**
  - Line icon over each name in the chips (spec 80 px chips on the gestures page, 72 px on the MOON page). Game chips are text only, the label TextScaled to fit.
  - Hairline spokes between the slots.
  - Dashed empty-slot rings at 18%.
  - The lock icon over the price on locked emotes. The game shows the name plus "MOON 300" under it, Disabled.
- **Sizes:**
  - Spec: 400 px wheel, 124 px hub, slot radius 134; MOON page 320 px wheel, radius 116.
  - Game: shares of the wheel (HubShare 0.28, ChipShare 0.25, MaxSlices 8).
  - Page counter: game "1/3" style (HubPage), spec "1 / 2".
- **[GAME-ONLY]:** the POSES page while seated (LEAN BACK, CROSS LEGS, CHIN ON HAND, ARM OVER BACK); hover lights a slice; key B opens the wheel.
- **Copy:**
  - The spec's hint "Q E TURNS THE PAGE" conflicts with the game, where the hub steps pages and Q/E are photo-mode keys.
  - MOON page: spec HEART and SHINE plus locked 200, 300, 450 (invented). Real (Catalogue EMOTE): FINGER HEART, CAP FLICK, DEEP BOW, CHEERS TO ALL, all 300.
- **Icons (spec):** toast, bow, wave, point, cheer, laugh, heart, sparkle, lock. **Game:** none (text).

## 07 MOON shop and owned
- **Owner:** b2.
- **Files:** `studio/player/client/MoonHud.client.luau`, `MoonPanel.luau`, `MoonLook.luau`, `MoonShopTab.luau`, `MoonOwnedTab.luau`, `MoonRules.luau`, `MoonHudState.luau`; `studio/services/ReplicatedStorage/DalbitFood/MenuCard.luau` (shared cards); Kit.MoonPanel (~9637). SCREEN.
- **Header:**
  - The game shows one text "MOON 1,240" (TotalFormat). The spec has "MOON" at 12 px plus a 56 px big figure **(Kit has no 56; TitleTextSize is 28)**.
  - The game shows SAVING OFF as words. The spec uses a 22 px warn icon only.
  - The game's tabs are ringed chips. The spec has a 5-tab filled track.
- **SHOP:**
  - The game shows a 2-column grid of MenuCards, each with the item's 3D model turning on hover, name, price, and OWNED/WORN marks.
  - The spec has list rows with a 120 px price row action in one right-hand column, and the opened item as a highlight row (8%) with FOR YOU / BUY, FOR SOMEONE HERE / GIFT and a GIFT TO list with SEND per player.
  - The game shows BUY and GIFT chips under the slot grid, and GIFT opens a picker.
  - Missing: highlight row, 120 px row-action column, labelled BUY/GIFT rows, SEND per recipient.
- **OWNED:** rows with EQUIP (lit when worn) plus a gift ribbon line. The spec uses WORN as the lit word, and a 20 px GIFT FROM tag pill (the game draws a plain line).
- **[GAME-ONLY]:**
  - 12 catalogue slots: CHOPSTICKS, CUP, TONGS, PLATE, PIN, NECK, HEAD, FACE, POCKET, HAND, MOVE, EMOTE, plus TITLE. The spec draws only CHOPSTICKS and CUP.
  - STAFF EQUIP of unowned items.
  - PROFILE UNAVAILABLE state.
  - A shop opened from world prompts or dimmed dances, with scroll-to-item.
- **Copy:** NO ONE ELSE HERE and NOTHING YET match. The spec's OWNED shown as status text is a game chip mark.
- **Icons (spec):** warn. (The chopsticks and cup glyphs are defined, but the spec rows don't use them.) **Game:** 3D models via ViewportFrame; no icons.

## 08 MOON album, stats, events
- **Owner:** b2. EVENTS reads sky (b5): SkySync NightCount, EventLocked, RainLevel.
- **Files:** `studio/player/client/MoonAlbumTab.luau`, `MoonStatsTab.luau`, `MoonEventsTab.luau`, `EventsRules.luau`; Kit.Events (~9557). SCREEN.
- **ALBUM:**
  - Cards are text-only buttons: the name over the group; the back shows COLLECTED over the date; a missing card is "?" Disabled.
  - Missing:
    - **[NO SYSTEM]** portrait art per card, the star mark at top right, and the card number at bottom left.
    - Dashed outline and dashed silhouette for missing cards.
    - Full ring on the flipped card. The game uses ring Lit only on the tapped card.
  - The game groups sets per celebrity group, with the heading "%d OF %d". HOLD sits under the grid with the tapped card's name. Spec: HOLD alone, full width.
- **STATS:** labels and groups match the spec exactly (Kit.MoonPanel stats). Values are the profile's.
- **EVENTS:**
  - Words match (EVENT ON/OFF, STARTED BY AUTOMATIC/STAFF, EVERY 3 NIGHTS, NIGHT n TONIGHT/TOMORROW/IN n NIGHTS, SERVER PLAYERS/TIME/WEATHER/CROWD).
  - Small differences:
    - "ENDS AT DAWN" is one string. The spec has label ENDS and value AT DAWN.
    - [GAME-ONLY] "UNTIL STAFF END IT".
- **Icons (spec):** warn (header), star, moon (card back). **Game:** none.

## 09 Menu
- **Owner:** b2.
- **Files:** `studio/services/ReplicatedStorage/DalbitFood/MenuPanel.client.luau`, `MenuShell`, `MenuChrome`, `MenuRows`, `MenuCard`, `MenuCardFood`, `MenuCardLayout`, `MenuGlyphs`, `MenuLayout`, `MenuData`; Kit.Food.Menu (~10225). SCREEN.
- **Missing:**
  - Category tab track: 3x2 multi-row track, radius 20, selected filled with ink. The game uses ringed chips, ChipColumns 3, with the chosen one lit.
  - Item **rows**: a 24 px glyph, then the name over the English line, then a 120 px stepper. The game uses 2-column cards with a 3D model, the name, and a separate "-" chip, "2 / 10" and a "+" chip.
  - **The English line is not shown at all**, although MenuData has `english` for every item.
  - The 120 px stepper.
  - A 120 px SEND row action in the title (the game's SEND is a chip).
  - The AFTER DARK ghost tab with a crescent at 20%. The game hides the chip entirely until UMBRA is found.
- **Sizes:** spec panel width 440 (game: from MenuLayout); glyph 24 (game GlyphSize 40, used only when an item has no model).
- **Copy:** item names, categories, "2 / 10", TABLE 12 | SEAT 3, UNBROKEN tag (MenuGlyphs.tag) all match.
- **Icons (spec):** meat, moon, bottle, glass, cloche, bowl, bingsu, minus, plus, moon (ghost tab). **Game:** 3D models. Frames glyph fallback set: grate, board, plate, glass, scoop, crescent, bottle, coupe, lightstick, pot (only glass, bottle and crescent overlap with the spec).

## 10 Your orders
- **Owner:** b2.
- **Files:** `MenuShell.luau` (ORDER bar), `MenuOrders.luau`, `MenuPanel.client.luau`; Kit.Food.Menu. SCREEN.
- **Missing:**
  - 4 px progress rails under YOU and TABLE. The game has text counters only, lit at the cap.
  - Highlight row (8% fill) on the changed line. The game lights the line's text for FlashSeconds.
  - 18 px message for THANK YOU and 0 WON.
- **Layout:** the game has ORDER, CHECK and JOIN in one row (ORDER takes the rest). Spec: ORDER full width, then CHECK and JOIN as equal halves.
- **Copy:**
  - ORDER: game "ORDER %d" (OrderFormat), spec "ORDER 3 ITEMS".
  - Matching: WAIT FOR DELIVERY, TABLE FULL, SENT, COOKING, POURING, PREPARING, CHEF'S PLATE, ON ITS WAY, THANK YOU, 0 WON, NO OPEN ORDERS, "2 X ..., +1 MORE".
- **Icons:** none in either.

## 11 Send
- **Owner:** b2.
- **Files:** `MenuPanel.client.luau`, `MenuRows.luau` (targetRow), `MenuState.luau`; Kit.Food.Menu Gift*. SCREEN.
- **Missing:**
  - Grey CANCEL (cancel fill) in the title during send mode. The game uses the lit SEND chip as the cancel (as the original brief said); there is no cancel style.
  - The check glyph on GIFT SENT.
  - Refusal strips as separate one-row panels, each with CANCEL. The game shows the refusal in the title for NoteSeconds.
  - "SENT" status in the 120 px column.
  - PICK and SEND as 120 px row actions.
  - Item rows with glyph and English line (as in 09).
- **[GAME-ONLY]** WAIT A MOMENT (GiftWordTooSoon) and GIFT REFUSED.
- **Copy:** SEND: PICK AN ITEM, SEND %s TO, TABLE %s, %d SEATED, GIFT SENT, the four refusal words and NO TABLE SEATED TO SEND TO all match.
- **Icons (spec):** bottle, glass, table, check. **Game:** models, or Frames glyphs; table rows have no glyph.

## 12 Tablet and place
- **Owner:** b2. AwayTimer is part of the place system (b2).
- **Files:**
  - Tablet: `studio/services/ReplicatedStorage/DalbitFood/TabletScreen.luau`, `TabletScreenClient.client.luau` (client SurfaceGui), `FoodDevices.luau` (tablet model); placed at server start by `studio/services/ServerScriptService/DalbitFood/FoodTablets.luau`. **WORLD-RT.**
  - Place: `PlaceClient.client.luau` (label, mat outline, way-back disc, switch cards, note) and `AwayTimer.luau` / `AwayRing*.luau`. WORLD-RT + SCREEN.
- **Tablet:**
  - Lines only: TABLE n over MENU, ON ITS WAY, THANK YOU.
  - Missing:
    - The 달빛 MOONLIGHT header wordmark plus TABLE 12.
    - The 34 px meat/cloche glyph.
    - A lit MENU button and TAP TO ORDER.
    - The "2 X SAMGYEOPSAL" sub-line.
    - 0 WON at 48 px.
    - The 260x360 frame with a 2 px brass bezel and 22 px radius (the physical tablet is a model, so the bezel would be geometry or GUI).
  - Copy: game "ON ITS WAY" on the tablet vs spec "ORDER ON ITS WAY". Kit.Food.Menu.TabletOnItsWay already reads "ORDER ON ITS WAY", but Kit.Food.Tablet's words are used.
- **Place:**
  - Already there: the label "TABLE 12 | SEAT 3" in a brass hairline frame, the mat outline, the way-back disc with a brass rim and seat number, the note "YOUR PLACE IS TABLE 12, SEAT 3", and the switch cards SWITCH TO SEAT 5? / JOIN TABLE 14, SEAT 2? with SWITCH, KEEP and JOIN.
  - Missing:
    - The brass hairline joining label to mat.
    - The pin icon on the note pill.
    - The WAY BACK caption.
    - Cancel-fill style on KEEP.
    - SWITCH and JOIN lit (primary). Spec open decision: whether lit means primary.
    - 18 px question text.
  - Brass label glass: spec black glass at 90% with a 1 px brass frame. Game: label glass from Kit.Display, with the frame Brass.
- **[GAME-ONLY]:** the away timer: a brass ring that drains round the way-back disc, plus an on-screen ring (AwayScreenSize, EdgeName "Away"). Also SWITCH TO TABLE n, SEAT n? at an empty table, and the CardTimeout.
- **Icons (spec):** meat, cloche (tablet), pin (note). **Game:** none.

## 13 Party and desk
- **Owner:** b1. Flag: the JOIN picker opens from the menu's JOIN chip (b2) through PartyClient. The TABLE FOR 4 prompt's look depends on the shared prompt renderer (see 16).
- **Files:** `studio/npc/client/PartyHud.client.luau` (prompt, YOUR TABLE BillboardGui, picker, invite card), `studio/npc/client/DeskPanel.client.luau`, `studio/npc/HostDesk.luau` (server; booked door plates are SurfaceGuis at runtime), `studio/services/ReplicatedStorage/DalbitFood/PartyClient.luau`; Kit.Party (~12560). SCREEN + **WORLD-RT**.
- **Missing:**
  - Key-cap prompt (the prompt is Roblox's default style).
  - The table glyph and brass chevron on the YOUR TABLE marker.
  - The person glyph on the name buttons.
  - The equal 3-column name grid at the content width.
  - CANCEL and NOT NOW in the cancel fill.
  - The door glyph and 120 px BOOK/RELEASE column in PRIVATE ROOMS.
  - Spec shows BOOK disabled on another player's room; the game shows no chip there.
  - Spec status "BOOKED, YOU"; the game shows BOOKED in Primary.
- **[GAME-ONLY]:** the YOUR SEAT marker (for an invitee); SOBAN ROOM; picker rows scroll (PickerRows).
- **Copy:**
  - Game "NO ONE ELSE IS HERE" (Kit.Party.NoPlayersText) vs spec and Kit.MoonPanel "NO ONE ELSE HERE". The game contradicts itself here.
  - "%s INVITES YOU TO %s", INVITE TO YOUR TABLE, JOIN, NOT NOW, FREE, BOOKED, BOOK, RELEASE, PRIVATE ROOMS, TABLE FOR N all match.
  - Rooms are real: ROOM 1..n (north rooms) plus SOBAN ROOM.
- **Icons (spec):** user, table, door. **Game:** none.

## 14 Lift
- **Owner:** b5.
- **Files:** `studio/lifts/client/LiftHud.luau`, `LiftGui.luau`, `LiftNames.luau`; Kit.Lifts.Hud (~7242). SCREEN.
- **Out of scope:** the in-world landing and car displays (LiftDisplays, LiftParts SurfaceGuis, built at server start) aren't in the spec.
- **Sizes:**
  - Floor figure: TitleTextSize 28. Spec: 56 big.
  - LOADING: Chip 14. Spec: 24.
  - The arrow is one rounded triangle that glides and fades. Spec: a 36 px arrow with a two-step trail at 30% and 12%.
  - Door open/close: chip-height pill buttons with Frames chevrons. Spec: two 64 px door discs.
  - Spec panel width 232; the game sizes from its labels.
- **Missing:** the rules above and below the floor buttons (the game uses SectionGap only).
- **Copy:** the floor buttons show number plus English name (181 SKY GARDEN etc.); the called floor is lit. Matches.
- **[GAME-ONLY]:** the small layout (2 columns on short screens); service-car floors.
- **Icons (spec):** dooropen, doorclose (the arrow is a custom triangle). **Game:** Frames door glyphs and a Frames triangle.

## 15 Photo
- **Owner:** b3.
- **Files:** `studio/player/client/PhotoCamera.client.luau`, `PhotoRules.luau`, `PhotoNames.luau`; Kit.PhotoMode (~7510). SCREEN.
- **Plate:** Solid plate role, 0.05 (95%) with the edge at 0.3. Matches the spec's alphas, but the colour is #141618, not #0A0B0C.
- **Missing:**
  - Key caps (28 px min, 6 px radius, 50% ring). The game's keys are Strong-role rings (80%).
  - SPEED and FOV groups with a 6% fill containing the label, minus, value and plus.
  - Vertical rules between the groups.
  - EXIT in the cancel fill.
  - Hint units with key caps and "|" separators. The game's hints are plain text with triple spaces: "WASD FLY   E Q UP DOWN ...".
  - The rule above the hints.
  - The "TOUCH |" prefix.
  - UP/DOWN plates at 168x48 with key caps.
- **Sizes:** spec controls are all 48 px tall. The game sizes from ChipHeight; text is Control 24 (matches).
- **Copy:** EXIT, SPEED, FOV, UP, DOWN and the hint words match.
- **Icons (spec):** minus, plus. **Game:** text "-" and "+".

## 16 Banner, toast, prompts, run and jump
- **Owner:** b3 per the split. Flags:
  - The banner code is `studio/sky/client/Banner.client.luau` (b5's folder).
  - Toasts are `MoonToast.luau` (MOON modules, b2).
  - **Proximity prompts have no owner.** About 15 systems create them: Build/Walls, Build/Circulation and context/Shops at Edit time; SeatPrompts, HostDesk, PartyHud, Emotes, CelebPrompts, FoodTablets, Bars, LiftParts and DoorWords at runtime. All use Roblox's default style. The only `Style = Custom` is DanceHudDance (it hides the pair prompt on the player's own character).
- **Files:** Banner.client.luau, `studio/player/client/MoonToast.luau`, `studio/player/client/Sprint.client.luau` (RUN disc). SCREEN; prompts are WORLD-RT/WORLD-EDIT.
- **Banner:** a glass pill with a lit LED ring, PaddingY 12, wrapping past 0.8 of the screen, text in the label font in Primary. Spec: a 28 px strip with no ring, a 1 px full bottom line and a soft glow **[ENGINE glow]**, 12 px text on one line.
- **Toasts:** a glass pill with no icon. Spec: a 36 px pill with a crescent or gift icon.
- **[NO SYSTEM]** a custom prompt UI (key cap E plus action, sub-line). It needs a shared client renderer: set Style Custom client-side and draw from PromptShown. That needs no MOONLIGHT build turn, even for the Edit-time prompts.
- **RUN:** a disc with a word (SprintLabel). Spec: icon-only, 64 px.
- **JUMP:** Roblox's own TouchGui JumpButton (the game only measures it). The spec's 96 px icon disc means replacing Roblox's jump button **[NO SYSTEM]**.
- **Copy:** "DOORS AT NINE, ECLIPSE OPENS" is placeholder (the game shows typed staff text, plus Kit.Atmosphere.EventNights.Banner "EVENT NIGHT at MOONLIGHT: ..."). +20 MOON MEAL and GIFT FROM %s match Kit.Profile.
- **Icons (spec):** moon, gift, run, jump. **Game:** none.

## 17 Tipsy edge
- **Owner:** b3. Flag: its values live in Kit.Food.Tipsy (the food block, b2's area).
- **Files:** `studio/player/client/TipsyFx.client.luau`, `TipsyFxRules.luau`, `Tipsy.luau`; Kit.Food.Tipsy.Fx (~11310). SCREEN.
- **Differences:**
  - Gate: the edge appears only from level 3 (Effects.Blur). Spec: levels 1 to 4.
  - Depth: EdgeShare 0.2 of the screen, fixed. Spec: 24, 48, 72, 96 px.
  - Opacity: transparency 0.6 at level 3 and 0.45 at level 4 (EdgeStep 0.15), i.e. 40% and 55%. Spec peaks: 0.60, 0.75, 0.85, 0.95.
  - [GAME-ONLY] it is off under REDUCE MOTION.
  - Colour: Kit.Display.Glass. Matches.
- **[GAME-ONLY]:** the sway and swirl camera effects; the cheeks SurfaceGui (TipsyLook, world, runtime), which the spec does not draw.
- **Icons:** none.

## 18 Loading
- **Owner:** b3.
- **Files:** `studio/first/LoadingScreen.luau` (+ ReplicatedFirst loader); Kit.Loading (~9539). SCREEN.
- **Differences:**
  - Both lines use LabelFont (GothamSSm Medium). Spec: 달빛 in Noto Sans KR 500 at 112 px, MOONLIGHT in Montserrat at 48 px with 0.16em tracking **[ENGINE tracking]**.
  - Glows: 28 px at 35% and a softer one **[ENGINE glow]**.
  - Sizes are shares (MarkHeight 0.3, KoreanShare 0.58, LatinShare 0.3: about 125 px and 65 px at 720 p), not fixed px.
  - Background: a black sheet plus Kit.Display glass. Spec: black smoked glass.
- **Copy:** 달빛 over MOONLIGHT. Matches.
- **Icons:** none.

---

## Cross-cutting

### 1. Spec values not in Kit.Display / Kit.Palette

Kit already matches:

| Spec | Kit |
|---|---|
| Glass #141618 at 85% | Glass = Palette.Water, GlassTransparency 0.15 |
| Edge 30% | GlassEdgeTransparency 0.7 |
| LED #DEE4EC | Led = LedWhite |
| LED 50% | LedDim 0.5 |
| LED 20% | TextDisabledTransparency 0.8, RingDisabled 0.8 |
| Resting ring 40% | RingTransparency 0.6 |
| Ink #121212 | InvertInk = Palette.Black |
| Brass #B59258 | Palette.Brass |
| Violet #7640E8 | Palette.UvViolet |

Spacing that matches: 4, 8, 16, 20, 16 edge, 64 disc, 36 chip, 20 knob, 12 radius, 2 px ring. Text sizes 12, 14, 18 and 24 match. The 240 and 384 panel widths match (Settings 60 Units, MoonPanel 96 Units).

**Missing (new values):**
- Colours and alphas:
  - Rule: LED at 18% (1 px).
  - Track fill: LED at 6%, 2 px border at 10%.
  - Cancel fill: LED at 16%, with a matching border.
  - Highlight row: LED at 8%, radius 12, padding 8x12, -12 side margin.
  - Hover ring: 75%.
  - Key cap ring: 50% (Kit has Rest 40% and Strong 80%, nothing at 50%).
  - Text field ring: 30%.
  - Slider rail: 8% fill, 1 px border at 22%.
  - Tag: 1 px ring at 40%.
  - Brass label glass: black glass at 90% with a 1 px brass frame.
  - Plate colour: #0A0B0C. Board ground #0B0C0D is board-only and not needed.
  - Dance panel: #121212 solid with a 2 px border at 22%.
  - Empty wheel slot: dashed ring at 18%.
  - Lift trail: 30% and 12%.
  - Glow specs: LED fill glow 8 px; loading glow 28 px at 35%.
- Sizes:
  - Tab: 28 tall, 4 px track padding and gap.
  - List option: 32 tall, 3 rows, 4 gap, thin scrollbar.
  - Stepper: 120 wide, 30 px minus and plus buttons.
  - Row action: 120 wide (30 Units, on the grid).
  - Small pill: 28 (hover label, note, LEVEL n).
  - Key cap: 28 min.
  - Tag: 20.
  - Switch: 44x24, thumb 14.
  - LED strip: 28.
  - Photo controls: 48 tall; UP/DOWN 168x48; plate padding 16.
  - Toast: 60 px from the top.
  - Run disc 64, jump disc 96.
  - Way-back disc 48. Seat mat 200x92 (world).
  - Tablet: 260x360, bezel 2 px, radius 22, inset 10.
  - Lift arrow: 36.
  - Wheel: 400/320, hub 124, chips 80/72, radii 134/116.
  - Panel widths: Menu, Send and Orders 440; Staff 460 (408 content); Lift 232; Desk 420; Dance 400.
- Radii:
  - 999 (pills; Kit says "fully round", same thing).
  - 20 for multi-row tracks.
  - 18 for list boxes.
  - 6 for key caps.
  - 22 for the tablet bezel.
- Icons: sizes 18, 22, 26 and 34 (plus 24 for menu glyphs, 36 for the lift arrow); stroke 1.6 on a 24 grid.
- Type:
  - Big figure 56, and 48 for the tablet's 0 WON. Loading 112 and 48.
  - `.sub` 12 px at 0.04em.
  - Tracking 0.16, 0.08, 0.04 and 0.01em.
  - Line heights 16, 18, 22 and 56.
- Motion: breathe 3.2 s and pulse 1.6 s. Tipsy depths 24, 48, 72, 96 px with peaks 0.60, 0.75, 0.85, 0.95.

**Conflicts with existing Kit values:**
- TitleTextSize 28 (= 2 x Chip) vs big 56. The lift floor uses Title.
- Button fill: ButtonTransparency 0.5 (50%) vs the spec's chip and disc fill of glass at 85%.
- Inner rules: drawn at GlassEdgeTransparency 0.7 (30%) vs the spec's 18%.
- GlyphWeight 4 px (the gear ring, lift glyphs, menu glyphs) vs stroke 1.6.
- PlateSolid colour #141618 vs #0A0B0C.
- Events.PulsePeriod 3 s, breathing only during events, vs 3.2 s at rest and 1.6 s on new.
- Dance PanelTransparency 0.25 and Hairline 1 px at 0.55 vs solid #121212 and 2 px at 22%.
- Tipsy EdgeShare 0.2 and EdgeTransparency 0.6/0.15 vs the spec's per-level px and peaks.
- LoadingText at ChipTextSize vs 24.
- ReferenceHeight 720 with UIScale: the spec px are drawn on a 1360x765 board, so the spec px read as px at about 720 to 765.
- The Kit.Display header says every button is a flush key with a ring. The spec's ringless tabs, filled cancel and filled selection contradict that rule. The rules text in Kit and docs/ops/rules.md "Screen UI" would need amending.

### 2. In-game text that still reads DALBIT
- `studio/sky/client/DroneConfig.luau` ~line 113 on: the drone show's wordmark is stroked glyphs for 달빛 plus D, A, L, B, I, T (Drones.client.luau header: "the 달빛 DALBIT wordmark"). **Runtime client** (sky, b5). Changing it needs new stroke glyphs for M, O, N, G and H. L and I exist already; O is used twice.
- `studio/services/ReplicatedStorage/DalbitFood/MenuData.luau:186`: the menu item "DALBIT CHAMPAGNE TOWER" (ECLIPSE drinks). **Runtime** (b2). It is also named in Kit.Bars.Tower comments and DalbitBars Tower/Bars headers (comments only).
- Not user-visible: Kit comments; `Block_DALBIT`, `Root = "Dalbit"` and the `Dalbit*` folder identifiers; `context/context_plan.py:783`, an offline SVG plan render; the README's drone line (doc).
- Edit-time signage already reads 달빛 MOONLIGHT (`build/Build/Fitout.luau` WORDMARK). None is Edit-time, so no MOONLIGHT build turn is needed for DALBIT.

### 3. Fonts
- Kit.Display.LabelFont is `rbxasset://fonts/families/GothamSSm.json`, weight Medium (the sign type's family).
  - GothamSSm.json is **not** in this Studio's local `content/fonts/families/` and there is no Gotham file locally. It still works live, so it is served another way. I could not verify its faces offline.
- Montserrat **is a Roblox built-in family**: `rbxasset://fonts/families/Montserrat.json` has a "Medium" (500) face, and Montserrat-Medium.ttf ships locally. LabelFont is a family string and HudText rebuilds it as `Font.new(family, Enum.FontWeight.Medium)`, so the switch is one Kit.Display value.
- Noto Sans KR is **not** built in. The only CJK family is "NotoSansCJK Fallback" (Regular 400 only). Montserrat has no Hangul, so 달빛 falls back to it at weight 400 whatever family is chosen. A Noto Sans KR 500 look would need a font Roblox doesn't ship.

### 4. Spec features with no game system (new scope)

Game systems or features:
- A MOON "something new" signal, to drive the 1.6 s pulse. Also MOON breathing at rest, which is a behaviour change.
- Hover labels on edge discs, and line-icon discs. This needs a shared icon renderer, since there are no images today: either uploaded image assets (a user upload) or a Frames/EditableImage vector drawer.
- The 40-glyph icon set itself. Nothing like it exists; only the gear, menu glyphs and lift glyphs are drawn from Frames.
- A custom proximity prompt look: key cap plus action plus sub-line, across about 15 prompt owners.
- Replacing Roblox's touch JUMP button with a 96 px disc.
- Photocard portrait art, star mark and card number.
- English item lines on the menu. The data exists; there is no UI for it.
- Order progress rails under YOU and TABLE.
- Tablet screen content: wordmark header, glyph, MENU button, TAP TO ORDER, order sub-line, 0 WON big figure. Also a brass bezel frame.
- Brass hairline from the place label to the mat; YOUR TABLE marker chevron and glyph; WAY BACK caption.
- Refusal strips with CANCEL as separate cards (the game shows a timed title note).
- Shared components the game lacks: tab track, list box, stepper, cancel button, highlight row, switch, key cap, tag pill, LED strip, text-field style, 120 px row-action column, dashed empty states.

No engine support (Roblox UI):
- Letter spacing / tracking. As far as I know Roblox text has no letter-spacing property, so 0.16em etc. needs per-glyph layout or must be dropped.
- Backdrop blur behind the glass (16 px).
- Box-shadow glows: slider fill, banner under-glow, loading wordmark, seat-mat glow.
- Dashed outlines, which would need segmented Frames.

### 5. Placeholder copy (placeholders.md "Invented") and where real data lives

| Placeholder | Real source in code |
|---|---|
| MINJI, HARU, JUNO | Runtime `Players` DisplayNames (MoonRules.giftTargets, PartyHud picker). No fixed names. |
| TRACK 1..20 | Kit.Sound playlists per zone (Kit.luau ~490 on, the HALL/HWA/ECLIPSE lists) shown via `Kit.trackTitle` (library name without credit) in PanelMusic. Counts are real per zone. |
| ACT 1..12 | `Kit.Celeb.StaffChips` / Kit.Celeb.Stars: UNBROKEN, SEOAH, ODA RYU, GLITCH, LENA, HEXA, MARA (7 plus RANDOM). |
| ROOM 1..4 | `Kit.Party.Rooms` (Kit.luau ~12651): "ROOM i" for each north private room plus "SOBAN ROOM" (west), from Plan. |
| ECLIPSE SPIN MOON 450 | `Catalogue.luau` MOVE slot: TUTTING, WAACKING, SHUFFLE KICK, HEEL TURN, STEEL STOMP, HARDSTYLE KICK, all 300. |
| HEART, SHINE, 200/300/450 | Catalogue EMOTE slot: FINGER HEART, CAP FLICK, DEEP BOW, CHEERS TO ALL, all 300. |
| Photocards 01-05 and art | Kit.Celeb.Stars / Groups (album roster via the profile Config's StarsAttribute). No art exists. |
| SHAKE 40% | Game: shake slider 0 to 2 (x), default 1 (Kit.ClubLife.Client ShakeSlider*). Its readout is a multiple, not a percent. |
| Order contents | Runtime orders. Item names are from MenuData. |
| MINJI INVITES YOU TO TABLE 12 | Kit.Party.InviteFormat "%s INVITES YOU TO %s" (InviteTable "THEIR TABLE" when there's no number). |
| FOR YOU, FOR SOMEONE HERE | None. The game's BUY and GIFT chips have no row labels. |
| PLAYING, PAUSED, ON STAGE | None. The game shows the state via the lit chip and the heading's right-hand state. |
| WAY BACK, TAP TO ORDER, Q E TURNS THE PAGE | None. Q/E conflict with the game: the wheel's hub steps pages, and Q/E are photo mode's down/up. |
| Catalogue in the shop | The spec draws 2 slots and 7 items; Catalogue.luau has 12 slots plus TITLE and about 60 items. |

---

## Panels with in-world parts

Three panels have in-world parts: **12** (tablet SurfaceGui, place label, mat outline, way-back disc), **13** (YOUR TABLE marker, TABLE FOR N prompt) and **16** (proximity prompts).

All of their in-world parts are made at runtime, so **none needs a MOONLIGHT build turn**:
- The tablets are placed by the FoodTablets server and their screens drawn by the client.
- The place labels come from PlaceClient and the markers from PartyHud.
- Prompts at runtime come from SeatPrompts, HostDesk, Emotes and others.
- The only Edit-time pieces are the door and shop prompts (Build/Walls, Build/Circulation, context/Shops). A client can restyle those locally with `Style = Custom`.

Not counted: the lift's in-world displays, which are outside the spec, and Tipsy cheeks, which the spec does not draw.
