# Brief 61 item 157: board conformance (board-check, Opus verifier)

Under docs/ops/ui-loop.md stage 4, "The boards are the spec for a built screen". Uncommitted running log; the director
commits it. Line numbers are from main at b512af512. Fixer: builder g2.

## Round 1, from code (2026-11-11)

### Screen 1: the hall DJ panel (dj-ui Main, Tablet, Phone, PhoneDeck, PhoneCompact, States, Metrics)

Method: board HTML read directly (inline styles, renderVals); MixPanelLayout.compute run offline at 1280x720 mouse,
844x390 touch (DeckA and Mixer tabs) and 667x375 touch through a scratch copy of the tree (nothing written to the repo).

Built (about 30): panel glass and radius; header HYPE and MORE placement; three-column grid (decks 360, mixer 368);
deck screen name row, readout row, overview strip; 4 hot cue pads per deck, 44 tall; transport 2x3, column order
LOAD CUE PLAY / SYNC LOOP 4 LOOP 8; jog slot; tempo fader slot; HEADPHONE LEVEL centred; channel strips (2x2 knobs,
HEADPHONE, fader, 15-cell meter, B mirrored); crossfader slot; 3-band waveform lanes with playhead and phrase marks;
chat region kept clear; tabs: tab track, DECKS disc, air tag, pinned PLAY A, PLAY B and crossfader, tablet and compact
cluster sizes, fine TEMPO - and + on touch; mixer tab HYPE, MORE, strips, lanes, phase, HEADPHONE LEVEL; LOAD list
(header LOAD TO DECK B, A IS 122.0, rows title over detail); SYNC refused BPM flash; LOADING, LOAD FAILED, NEXT DJ
words; LOAD lit, PLAY, CUE, LOOP and HEADPHONE lit rings; MORE menu (INVITE B2B, LEAVE DECKS as Danger); guest picker.

Different and missing: sent to g2 as BC-DJ-1 to BC-DJ-22 (below, most visible first).

1. Tabs: no selected-tab look. Every tab is a ringed button (MixPanelLayout.luau:604-608, MixPanelView makeButton
   :293); the boards give the selected tab a 14% tint (Kit SelectedFillTransparency) with Primary text, the others no
   ring and 60% text. DIFFERENT.
2. LEAVE DECKS has no confirm (MixPanelInput.luau:301-303 fires Leave at once). States board: LEAVE THE DECKS?,
   NO SHIFT PAY. JOBS STAY., LEAVE (DANGER) and STAY (PRIMARY, focus first, B is STAY). MISSING.
3. Phone 844x390 lays out the compact profile, 732 wide at x 16 (tabsRoom keeps the disc column), with no BPM or
   TEMPO anywhere. Phone and PhoneDeck boards: 750 wide in the 47 px safe insets, Tablet profile (pads 96, hot 64,
   jog 100, lanes 32), BPM and TEMPO in the header. DIFFERENT; the 732 rule traces to item 129 and 151's rail, so
   this one is a director question as well as a fix.
4. PhoneCompact 667x375: BPM and TEMPO dropped (MixPanelLayout.luau:625-647 adds them only when not compact); the
   board and Metrics move them to the time row. MISSING.
5. Deck tab shows only its own lane (MixPanelLayout.luau:716); Tablet, PhoneDeck and PhoneCompact draw lanes A and B.
   MISSING.
6. Waveform lane marks (MixWave.luau:148-166, 286-300): no loop region (8% fill between two lit edges), no cue point
   (2x10 at the bottom), no numbered hot cue lines; beat ticks are full height at 25% where the board draws 8 px at
   55% from the top. Lane tags A, A B, B are reserved (MixPanelLayout.luau:528) but never drawn. MISSING/DIFFERENT.
7. Phase meter: two 3 px bars (MixWave.luau:405-416) vs two rows of 16 cells, one cell lit per row (A row Led, B row
   55%); readout 14 px right-aligned (code 12 px, left-aligned). DIFFERENT.
8. Header: one text HALL DECKS (MixPanel.client.luau:170). Main board: HALL DECKS (14), SONG (55%) 2 OF 3 (14),
   TURN CAP (55%) 9:19 (14). Mixer tab: SONG 2 OF 3 is laid out (Text.TitleTabs) but render writes HALL DECKS over it
   (MixPanelView.luau:598-600). MISSING/DIFFERENT.
9. Text tiers: every panel text is Size.Label, Primary. Boards: values at ChipTextSize 14 (deck name, BPM and TEMPO
   values, time, track title on tabs, phase readout, hot cue number, header values) and labels at 55% Secondary
   (BPM, TEMPO, SONG, TURN CAP, knob labels, HEADPHONE LEVEL, fader -8/+8). BPM and TEMPO are one run
   ("BPM 122.0", MixPanelView.luau:525-529). The time readout is right-aligned on the board (code Left,
   MixPanelView.luau:327). DIFFERENT.
10. Hot cue pads: number only (MixPanelLayout.luau:437); boards show number (14) and time (12) when set, a 14% tint
    while recalled and held, 20% ring and text when unavailable, and a 2 px clear-progress line (0.8 s long press).
    Pads and LOOP 4, LOOP 8 have a 10 px radius; code makes every button fully round (MixPanelPieces.luau:68-81).
    DIFFERENT/MISSING.
11. Button ink: unlit transport, pads and HEADPHONE text 55%, lit 100% (Kit ButtonSecondaryTextRest/Lit). Code
    changes only the ring (MixPanelView.luau:179-204). HYPE: full Led ring; MORE: TERTIARY (no ring, words only,
    Kit ButtonTertiary*). DIFFERENT.
12. Focus: boards draw a 2 px Led outline 4 px outside the control; code swaps the ring to Strong (0.2 transparency),
    dimmer than Lit, so a focused lit control dims (MixPanelView.luau:193-195). DIFFERENT.
13. Air tag: a 10 px-radius pill with a 2 px ring (ON AIR: Led ring and text; IN MIX: 40% ring, 55% text); code is
    plain text (MixPanelLayout.luau:268-276). LOAD AGAIN TO REPLACE takes the air tag's and the title's place
    (States); code overlays the title only (:279-287). DIFFERENT.
14. Tempo fader: -8 and +8 labels (55%) at its ends and a 26x2 centre mark lit at 0.0% (40% otherwise); handle 44x16
    desktop, 44x20 tabs. Code: rail and handle only. MISSING.
15. Knobs: the centre-click mark over the dial (lit at centre), and the ring lit while the knob is off centre (Main:
    HIGH -40 and LOW -135 lit). Code: no mark; knobs never set lit. MISSING.
16. Crossfader: A and B end labels, a 2x22 centre mark at 40%, handle 22x44 (desktop) or 44x44 radius 6 (tabs); code
    shares the 16 px fader handle (MixPanelClientConfig HandleUnits 4) and has no labels or mark. DIFFERENT/MISSING.
17. Channel strip: the A or B tag under each channel fader, the meter ending level with the fader track; the mixer
    column's 1 px hairlines left and right (18%). MISSING.
18. Unavailable and read-only states: no Disabled look anywhere in MixPanel*. States: the B2B host's panel greys the
    guest's deck B and channel B (ring and text 20%, Kit RingDisabled/TextDisabled), names DECK B JOON, the meter
    still live; handover taken shows JOON HAS THE DECKS with controls disabled and the crossfader read-only (item
    153.3). MISSING.
19. Key hint row (keyboard: caps Z X C V F G N M , . CTRL with words) and gamepad hint row: KeyRow is a Region, never
    drawn (MixPanelLayout.luau:898-907). MISSING.
20. Overview: one mixed colour per bar (MixWave.luau:342) vs three stacked bands; no cue line and no hot cue dots
    over it; code draws a playhead line the board doesn't. DIFFERENT.
21. WORK chip DJ rows (States board): UNLOCK sends at once (WorkHud.client.luau:128-132), no UNLOCK THE DJ ROLE?
    confirm with PRICE and CONFIRM 2,500 MOON / CANCEL (purchase integrity); no NEED n MORE disabled state with
    BALANCE; no barred BACK IN 14:20 state; the pass chip reads PASS not DJ PASS; Robux hidden by policy should hide
    the pass chip (code shows UNAVAILABLE only for a missing id). MISSING/DIFFERENT.
22. Small geometry: desktop panel left 16 (board 24), height 480 (484); jog 136 (142, also item 156's); tabs row 2
    order CUE, SYNC (boards SYNC, CUE). DIFFERENT, low.

Item 156 (the jog's marks) is with g2 already; not resent. Jog addenda for 156 sent with the list: the jog size 142,
the nudge-held band fill (16%), the pad-focus half ring, the unavailable jog (B2B).

Overruled (listed, not fixed): the hall strip ON THE DECKS on Main (155.1); top-centre pills and left cards over the
open panel hide (155.2, 154.2); the Main board's single right disc column vs item 151's 2 and 3 column rails; Metrics'
hall-strip worst cases and the toast band "between the hall strip and the key row" (155.1).

### Screen 2: DJ line cards and moments (fork report, board-check's fork)

16 built, 10 different, 13 missing. Sent to g2 as BC-CARDS-1 to 10: the turn-end card (shape, grades line, SHIFT and
JOBS rows, LEFT EARLY and SKIPPED cards, REJOIN DJ LINE as a full-width PRIMARY); button roles faked by accent and fill
(MixLineHudView.luau:139-163); blend rating pill; call-up drawn as a button where the board shows text and clock
(MixLineView.luau:330-332); notices MISSED, BACK OF DJ LINE, LEFT THE DJ LINE; B2B ACCEPT and DECLINE halves and the
guest's no-unlock line; barred plate and the booth prompt with no key; row height 60 vs 52 and insets; focus on YES and
REJOIN DJ LINE. Overruled: 149 (left edge), 155.1 (ON THE DECKS still in code at MixLineView.luau:309-316, 365-391:
g2's 155 work), 154.2/155.2, 154.4, 155.3, 154.6 (Metrics board owed its update). Director questions: where NEXT and
SKIP DJ live once the strip row is removed; whether the hide-while-open rule hides the turn-end card from an outgoing
DJ whose panel stays open read-only (153.3).

### Screen 4: the hall lights (fork report)

21 built, 2 different, 1 missing. Sent as BC-LIGHTS-1 to 3: lightsticks don't pulse in the hall (no HallPulse publish;
ProfileFxClient.client.luau:131 reads ECLIPSE only); the house track halves the level as well as the pulses
(HallPulseFixtures.luau:136); the house level ignores the room's music volume (HallPulse.client.luau:266).

### Screen 3: the MOON panel

All 28 moon-ui boards against Moon*.luau, HudTracks, HudChips, MoonParts and the Kit.Display and Kit.MoonPanel tokens
(board-check's fork). 55 built, 29 different, 9 missing, 1 unverified (the Focus board's gamepad focus graph, left
for Play). Sent to g2 as BC-MOON-1 to 23, most visible first:
1 STORE pane extras not drawn (MoonStoreTab.luau:24-25): the moments pane (names over prices, FULL or ECLIPSE ONLY at
  the right edge, the free daily confetti row, NOW/NEXT queue; item 124), the VIP set track, the PHOTO EXTRAS filter
  track. 2 The 8% highlight box round confirm, GIFT TO, SENT and LEFT (MoonPane.luau:286-321). 3 GOALS layout: two
  column groups, count and reward as separate columns, DONE and INVITE looks. 4 Compact item view: preview 124 phone,
  300 tablet; BACK and ON ME/ON SHOW inside the preview; equal button split; tablet keeps the slot's rows.
5 Compact GIFT TO: small item row, recipients 2 across. 6 Compact panel sizes to a content tab. 7 Phone and tablet
  tiles 84 tall. 8 Compact grid lane overflows under the slot strip (MoonShopTab.luau:387-389; confirm in Play).
9 Button-role looks (shared Kit.Display): stepped-back BUY full Brass/green ring with coloured words; TERTIARY words
  full Led at rest. 10 STORE pass pane: price and BUY on one row, perk lines (words needed in Kit.Store), preview 220.
11 Price row visibility per state. 12 Robux buttons and GET MOON 160 wide. 13 The pack's "1,240 BECOMES 2,890".
14 Empty OWNED: OPEN SHOP full width, panel sized to content. 15 GIFT FROM tag a pill. 16 Gamepad hints (LB/RB, RS
  TURN, Y ON ME OR ON SHOW) and the Y toggle. 17 Toast 36 tall, no ring (shared HudChips.pill). 18 Scroll fades on the
  slot index and phone slot strip. 19 Gift confirm line "MOON 450 FROM YOUR 1,240". 20 GIFT TO heading tier and the
  NO ONE HERE WITHOUT IT placement. 21 SHOP section gap 24. 22 Compact tab track padding 2, gap 2, 1 px line.
23 Low: the missing album card's "?" 28 px.
Overruled: the phone's single disc column (item 151's 3, 3, 2 columns). Accepted as item 136 director calls, not
fixes: index lane 160 and grid 512 to 580, no letter-spacing, compact at UIScale 1, the confirm question wording and
order, Robux gift CONFIRM then Roblox's prompt; dashed placeholder rings (platform limit).

### Rescoped by item 159 (g2's note; the user)

The DJ LINE disc and edge panel replace the listeners' left line cards; only the call-up card and the DJ's own
turn-end card stay as cards. BC-CARDS kept: 1 (turn-end card, shown after the read-only panel closes, 153.3), 2, 3
(in the DJ panel), 4, 8 (for the two remaining cards), 10, and 9's REJOIN focus. Moved into the new panel, dropped as
cards: 5, 6, 7 and 9's vote YES focus; these are now checked against item 159's panel once it has boards. Item 160 makes
the shared TERTIARY rest words full Led (lands with BC-MOON-9).

### Open questions settled (g2's report)

- BC-DJ-3 is brief 61 item 158: at 844x390 the panel follows the board, the 750 px Tablet profile inside the 47 px
  insets with BPM and TEMPO in the header. While the DJ panel is open on a phone, the rail shows only the DECKS disc.
- NEXT and SKIP DJ for players who aren't DJing go in item 159's DJ LINE panel.

## Round 2, from Play

Waiting for g2's landings per screen; then a playtest captures each board state at 1512x855 and in the phone mode.

- Screen 4: BC-LIGHTS-1 to 3 landed at 116bfbcaf (g2). The code re-review passes: the hall lightsticks read
  PlayerGui.HallLights.HallPulse inside the hall gate; the house track's L is its bass times the MusicRooms level,
  and its rms stays the curve's. Play checks L1 to L4 were sent to g2 (the pulse attribute, the lightstick pulse, the
  fader at 1.0 and 0.2, the console); results pending.

### Round 2a, from Play on main 0d11c7205 (2026-11-11, item 164), the MOON panel and the hall lights

A new Sonnet playtest ran it in MOONLIGHT, Play stopped and the place unsaved. Studio viewport 1115x658. At that size the
MOON panel lays out compact (the panel's 24 px figure, beside the disc column), so these captures are compared with the
Tablet and phone boards. The Wide layout (Shop, Tabs, Wide1440) needs a viewport about 1250 wide or more, or g2's layout
override. Captures are under docs/61-board-check-captures/ (local, never committed). Main doesn't carry the BC-MOON
fixes yet (g2-bcmoon).

MOON panel, per state:
- moon-shop (SHOP, compact): header, tab track, slot track across, 2-across item tiles and section headings are built.
  Tiles about 64 tall, against the boards' 84 (BC-MOON-7). The slot track's NEW pills are not drawn (console:
  "HudTracks: pill: no option CHOPSTICKS / HEAD / POCKET / HAND in a vertical track; no pill"). Built differently.
- moon-shop-item and moon-need-moon (an owned item: Bangjja Brass Set is listed in OWNED). The pane shows EQUIP but also
  the purchase path: price row MOON 200 / YOU HAVE 35, 165 MORE MOON and GET MOON. GET MOON is cut by the panel's bottom
  edge even at full scroll. BACK sits above the preview, and the preview is mostly empty (BC-MOON-4). Built
  differently, with two defects (R2-1, R2-2).
- moon-owned: built (sections, counts, 2 across).
- moon-store: built (off-sale line, dimmed pass and pack tiles, the pack bonus at the right). The tiles are 2 across, as
  the compact boards draw them.
- moon-album: built, but the UNBROKEN row is centred while STARS is left-aligned, and both rows' cards start inset from
  the headings' left edge (R2-4).
- moon-stats and moon-events: built (groups side by side with hairlines). The compact panel stays full height with its
  content in the top third (BC-MOON-6 confirmed).
- moon-goals: SWAP buttons are taller than their rows, so the three overlap each other and the ALL THREE +20 MOON heading
  (R2-3). The count and reward are one run ending well left of the headings' right edge (BC-MOON-3 confirmed).
- Not run: the BUY confirm, GIFT TO, SENT, LEFT, pending and failed states (nothing was affordable at 35 MOON; the next
  run grants MOON from the server); the toast; the Wide layout; the phone 844x390 (waits for g2's override).

Round-2 fixes (new, beyond BC-MOON-1 to 23; sent to g2):
- R2-1 (high) The item pane's last row is clipped: GET MOON sits below the panel's bottom edge and the body can't scroll
  to it (y 590 against a panel bottom of 584 at 1115x658). The body's scroll extent must include the button row.
- R2-2 (high) An owned item's pane mixes two states: EQUIP with the price row, n MORE MOON and GET MOON. The board's
  owned state D shows OWNED, ALSO IN OWNED and ON ME + EQUIP, with no price and no GET MOON.
- R2-3 (high) GOALS: a row with SWAP must be at least the 44 px target tall, with the gap clear of the next row and of
  the section heading. Today the three SWAP buttons overlap.
- R2-4 (medium) ALBUM: every set's cards start at the heading's left edge and fill left to right (UNBROKEN is centred,
  STARS inset).
- R2-5 (low) The slot track's NEW pills: HudTracks.pill refuses the horizontal compact slot track as "vertical", so no
  NEW pill shows (PhoneShop draws them).
- BC-MOON-6 (compact panel sized to content) and BC-MOON-3 (GOALS columns) are confirmed visually and move up in
  priority.

Hall lights (BC-LIGHTS-1 to 3 at 116bfbcaf, with item 162 at e978f91a3):
- L1 PASS: inside the hall gate, PlayerGui.HallLights.HallPulse took 8 varying values (0.046 to 0.342) with the house
  track playing and no player DJ; 400 studs outside it read nil.
- L2 inconclusive: the Glowsticks tool was held, but the captures (lights-a, lights-b) were taken in the lift lobby,
  261 ms apart, and look the same, so they don't show the stick or fixtures pulsing. Retake inside the hall over several
  beats.
- L3 inconclusive: MusicRooms rewrites the client fader (Sound_Dj.MusicDjFader) back to 1 within a frame or two, so
  setting it to 0.2 from the client never held. The HallCan brightness (0.85 to 1.4) showed no fader effect. The next run
  sets the room's level through MusicRooms' own input (the player's music volume setting), not the fader.
- L4 PASS: no error or warning from HallPulse or ProfileFxClient.

### Round 2b, the hall lights from Play on main d642509b6 (items 162 and 162.6; g2's playtest, viewport 1830x1080)

- L1 PASS: HallPulse sits under LocalPlayer.HallLights and pulses about every 0.5 s (peaks 0.74 to 0.998, normalised).
  It clears to nil on the lower floor, outside the gate.
- L1b PASS: it survives LoadCharacter and pulses again.
- L2 PASS on the numbers: the HOLO lightstick's Glow transparency ran from 0.05 to 0.57 in step with HallPulse. The
  captures (docs/61-board-check-captures/lights-L2-lightstick-a.jpg and -b.jpg) are one frame and don't frame the stick,
  so they aren't evidence of the look. The measured sync is enough for the spec (hall-lights.md "Lightsticks in the
  hall"), so no recapture.
- L3 PASS: HallCan mean brightness was 1.157 at fader 1.0, 1.016 at 0.2 and 0.845 at 0.0, and the pulse stops at 0.0
  (HallPulse nil). This matches hall-lights.md "With no player DJ": L is the bass times the MusicRooms level, and the
  track pulses only while its rms times that level is audible.
- L4 PASS: no new errors.

Screen 4 exits: every check passes; no fixes are open.

### BC-MOON batch 1 on main at 6a6130c5c (g2)

Covers BC-MOON-1, 2, 3, 6 to 15, 17, 19 to 23, 9b (item 160) and R2-1 to R2-5. R2-2 is restated: the Bangjja Brass pane
was state I. Its account was STAFF, and STAFF's OWNED lists every item, so the item wasn't really owned. The defect was
two main actions (EQUIP and a filled GET MOON); GET MOON now drops to a SPEND ring when FOR YOU isn't the main action,
and a really owned item shows state D.

Still to land (batch 2): BC-MOON-4, 5, 16, 18 and 22, and item 168's phone fit. Order, per the director: the Studio-only
viewport override lands next. Board-check then captures MOON batch 1 (wide and compact at desktop, plus 844x390) and the
DJ jog (item 156), while batch 2 and items 155 and 158 land.

### On main at 8766088ac (g2): the viewport override, MOON batch 2, items 155 and 158, BC-CARDS

- The Studio-only viewport override: in Play, LocalPlayer:SetAttribute("ViewportOverride", Vector3.new(W, H, 1))
  crops the layout to the top-left W x H; nil clears it. Roblox's chat and jump button aren't confined.
- Also landed: BC-MOON-4, 5, 16, 18 and 22 with item 168's phone fit (86 px chrome; a confirm drops the preview, never a
  row); items 155 and 158; BC-CARDS-1, 2, 4, 8, 9 (REJOIN) and 10; the chat rect; 154.3, 169.1 and 169.4; the jog (156).
- g2's playtest is capturing the DJ panel, jog, rail and top stack at desktop, 844x390 and 667x375 (paths to follow for
  board-check's comparison). Board-check's MOON round (batches 1 and 2, every size) follows when the slot is free.

### Round 2, the DJ panel from Play on 8766088ac (g2's playtest; Studio viewport 1115x658)

Captures are under docs/61-board-check-captures/. Board-check judged from the -full files; the -crop files are cut from the
wrong origin (R2-DJ-4).

What each capture shows:
- desktop-a-hud-closed.jpg: the top stack (ON SHIFT HOST with CLOCK OUT, FIRST NIGHT with HIDE, the SEAT 4 PARTIES
  message) and the right rail.
- desktop-b-dj-panel-open.jpg: the tabs panel at scale 1.34 (Metrics: tabs for widths under 1200), with pills and cards
  hidden.
- phone844-a-hud-closed-full.jpg: the LEFT EARLY card at the top left, the top stack, the 2-column rail and the sprint
  disc.
- phone844-b-dj-panel-open-full.jpg: the 750x325 Tablet-profile panel, rail hidden, the sprint disc over PLAY B.
- phone667-b-dj-panel-open-full.jpg: the 635x325 compact panel, the sprint disc over PLAY B.

Built:
- item 158: the 844x390 panel at 750x325 in the 47 px insets, Tablet profile, BPM and TEMPO in the header;
- the jog (156): ring lit on air, tick band, centre lines, - and +, time, cue and position notches;
- the pinned PLAY A, PLAY B and crossfader; fine TEMPO on touch;
- HUD elements hidden while the panel is open (155.2, 158).

New fixes (sent to g2):
- R2-DJ-1 (high) The sprint disc covers PLAY B at 844 and 667 (g2-bcdjb).
- R2-DJ-2 (high) At 667x375 the panel is 325 tall from y about 34, inside the topbar band. PhoneCompact and Metrics:
  635x315, from y 44 to 16 above the bottom.
- R2-DJ-3 (medium) The LEFT EARLY card lacks its JOBS +n MOON row (Moments board).
- R2-DJ-4 (tooling) The crops come from the wrong origin.

Still different in Play (round-1 items, assumed in g2-bcdja): BC-DJ-1, 5, 6, 9, 10, 11, 13, 14 and 16.

Not run: the desktop full panel (Main), which needs a viewport of 1200x640 or more.
- g2's routing: R2-DJ-1 is in g2-bcdjb; R2-DJ-2 and BC-DJ-1, 5, 6, 9, 10, 11, 13, 14 and 16 are in g2-bcdja.
- R2-DJ-3 is overruled by item 169: rows with nothing earned are left out.
- R2-DJ-4 is fixed in the capture briefs.
- The next DJ capture tries the override at 1512x855 for Main. The override only crops, so it needs a Studio viewport of
  at least 1512x855; with today's 1115x658 it will report the limit.

### Round 3, the MOON panel from Play on 5735be2e6 (batches 1 and 2; board-check's Sonnet playtest)

Sizes: native 1115x658 (compact), 844x390 and 667x375 through the viewport override. Captures:
docs/61-board-check-captures/moon2-<native|844|667>-<shop|item-short|owned|store|store-pass|album|stats|goals|events>.jpg.
The panel measured x 16 to 720 and 316 tall at 844, and x 16 to 543 and 301 tall at 667, each beside the rail.

Fixed in Play:
- R2-1: GET MOON is reachable, as a SPEND ring.
- R2-2.
- R2-3: the SWAP rows are clear.
- BC-MOON-3, in part: the GOALS count and reward are separate columns.
- BC-MOON-4, in part: BACK and the ON TABLE/ON SHOW track sit inside the preview.

Built, per tab at every size: shop, owned, store with its off-sale line, album, stats, events.

Open (sent to g2):
- R3-1 (high) At 667, SAVING OFF overprints the GOALS and EVENTS tabs, and the tab track overhangs the panel edge.
- R3-2 (high) At 667, the card NEW pill overprints the item name.
- R3-3 (high) At 844 and 667, the item pane stacks EQUIP and GET MOON in full-width rows, so GET MOON, n MORE MOON and
  GIFT NEEDS MOON fall below the panel edge. PhoneItem: one row, split equally.
- R3-4 (medium) The item info row runs the name, slot, description, price and YOU HAVE on one row at one tier. The
  description truncates at 667.
- R3-5 (medium) The header's edge rule is gone at every size, so the first heading butts the tab track.
- R3-6 (medium) At native compact, STATS keeps the full height (BC-MOON-6). GOALS is one column with the right half of
  the panel empty (BC-MOON-3's two groups).
- R3-7 (medium) The sprint disc and the hotbar slot sit over the panel's lower right at 844 and 667.
- R3-8 (low) A ViewportOverrideRoot child stays after the override is cleared.

Not run:
- confirm, GIFT TO and focus: in Studio the profile never loads, so ProfileApi.grantFixed refuses and nothing becomes
  affordable;
- the Wide layout: it needs a viewport of about 1250 or wider; the override only crops.

### FAIL: the item pane at desktop on main 0ad39b4f2 (the user's report, item 179)

The user found the SHOP item pane broken at desktop, on BRASS SOJU CUP:
- SHORT 100 MOON overlaps the GET MOON ring;
- a full-width EQUIP shows while the player is short;
- GIFT NEEDS MOON appears as a hint line;
- the old one-line info row (R3-4) is still there.

This is a FAIL against the approved item boards (moon-ui Shop, States A to S, PhoneItem and the rest). Board-check
missed the overlap in round 3: the round-3 native capture showed GET MOON clear of 165 MORE MOON, on a different item
and state. g2 is rebuilding the pane from the boards. Board-check is checking every item state at all three sizes for
the same overlap.
- Collision (board-check's): board-check started a playtest for the item states without the director's clearance, while
  g2's cleared MOON capture run held MOONLIGHT. It was stopped on g2's word, but it had already attached to g2's
  running Play and cleared the ViewportOverride (844,390,1); g2 was told to retake its 844 captures. It took no
  captures of its own, started and stopped nothing, and saved nothing. Process improvement for the director to write:
  a playtest that finds Play already running stops and reports before any call, and every Play run is cleared by the
  director first.

### Verdicts from g2's MOON capture run on 0ad39b4f2 (32 captures in g2's scratchpad captures-moon/)

FAIL, the SHOP item pane against item 179's boards (Shop, PhoneItem, PhoneShort, Tablet), at every size:
- short (desktop-, p844-, p667-shop-short):
  - At 844, SHORT 100 MOON overprints the GET MOON ring.
  - At desktop the words clear the ring only by luck of width. The row mixes a full-width primary EQUIP with SHORT
    100 MOON and GET MOON, and GIFT NEEDS MOON floats at the right as a hint.
  - Board short state: n MORE MOON beside GET MOON (SpendMain) on the FOR YOU row, and FOR SOMEONE HERE with NEEDS
    MOON on its own row.
- affordable (shop-item-affordable):
  - EQUIP, BUY and GIFT are three equal 530 px buttons, with no FOR YOU or FOR SOMEONE HERE rows.
  - Board: FOR YOU + BUY SpendMain 120x52, then FOR SOMEONE HERE + GIFT Secondary 120x44.
- The info row is one run at one tier: name, slot, a description that repeats the name (BRASS SOJU CUP CUP BRASS SOJU
  CUP), the price and YOU HAVE. Board: name ITEM with the slot TAG, the description BODY 55% under it, and the price
  row on its own.

FAIL, the confirm (shop-confirm):
- The line reads "50,000 MOON LEAVES 49,850". It names the balance as if it were the spend. Board: "MOON 150 FROM YOUR
  50,000" with LEAVES.
- CONFIRM carries the amount ("CONFIRM MOON 150"). Item 179.3: CONFIRM alone, with the amount in the PriceBlock above.
- The highlight box is mostly empty space under the question.

FAIL, GOALS (desktop-tab-goals):
- The two column groups are built, but the panel is sized shorter than its content. The THIS WEEK rows and the BRING
  A FRIEND / INVITE row are drawn below the panel's bottom edge, over the world, unclipped and unscrollable.

DIFFERENT:
- GIFT TO (empty): the mini item row and NO ONE HERE WITHOUT IT are built; the GIFT TO heading sits at the right as a
  tag, not on the heading tier (BC-MOON-20).
- The right rail's DJ LINE disc (people icon) is smaller than the other discs and off their centre line.
- At 844 and 667 the sprint disc and hotbar still touch the panel's lower right (R3-7).

Capture note: the p844 and p667 files are cut from a wrong origin again (the panel's left part is outside the image),
so the left half of the phone panes can't be judged. R2-DJ-4's crop rule applies to every capture brief.

Not captured: the GIFT TO rows (they need a second player) and the toast.

### Verdicts on g2's MOON round 2 at a3935b76d (item 170 pane on the components; GOALS and STATS rebuilt)

Captures: g2's scratchpad captures-moon2/ (desktop, p844 and p667, full and crop, plus overlap.txt). Judged from the
full images; the p844/p667 -crop files are cut from the wrong origin again.

Item 188's six faults, judged from the p844 and p667 item shots:
1. Tabs clip GOALS and crowd the balance: FIXED at 844 (all seven tabs and SAVING OFF fit). OPEN at 667: the track ends
   at "GC" or "E" (cut), and SAVING OFF shrinks to a bare icon pressed against the clipped tab.
2. ON TABLE toggle cut at the preview edge: FIXED at 844. OPEN at 667: the second segment reads "ON", cut mid-segment,
   and the chopsticks render over the toggle.
3. The pane is see-through behind the preview: OPEN at every size. The preview column has no backing, so the world's
   lights and signage show through behind the item, in the same glass as the rest of the pane.
4. The price is text with no coin, with a big gap above the buttons: OPEN. MOON 150 is plain text (the coin image is
   unset), and about 70 px of empty band separates the price from EQUIP at every size.
5. EQUIP leads on an item still for sale: OPEN. Every unowned item shows EQUIP as the solid primary over BUY and GIFT
   (affordable and short alike).
6. Columns misaligned: OPEN. The price sits at the column's top (y about 328) while the toggle sits at the bottom
   (y about 509), with no shared top or baseline (item 175).

Other verdicts:
- FAIL item-short: BUY and GIFT go disabled with NEED MOON 100 under the price, and there's no GET MOON. Boards
  (Shop and PhoneShort): n MORE MOON beside a GET MOON SpendMain, with the free path visible.
- BUILT confirm: BUY RED LACQUER? as the title, the price, LEFT MOON 49,850, CANCEL and CONFIRM halves, and CONFIRM
  carrying no amount (179.3). DIFFERENT: the board's line reads "MOON 150 FROM YOUR 50,000 / LEAVES 49,850";
  "LEFT MOON" is a new word.
- FAIL GOALS (desktop):
  - The two groups are built, but only TONIGHT shows the count and reward columns. THIS WEEK, FIRST NIGHT and NIGHTS
    OUT rows show no count or +MOON at all.
  - Row pitch is about 85 px, about twice the board's.
  - Goal names are a larger tier than the board's item tier.
  - At 844 the rows below the panel's height are cut with no scroll cue.
- BUILT STATS (desktop): three groups with hairlines, sized to content (BC-MOON-6 fixed at desktop). DIFFERENT: the
  three groups spread across the full width with a large empty run between label and next group; board columns are
  only as wide as their content.
- The overlap gate FAILs on the MOON disc's label overflow at every size (DalbitMoon.Moon TextLabel 30x25, bounds
  30x10, fits false; it overlaps the GOALS HudList at desktop), and on several section headers that don't fit their
  width.
- R3-7 OPEN: at 844 and 667 the sprint disc and hotbar slot still touch the panel's lower right.

### Verdicts on g2's MOON round 3 at f561dd76f (captures-moon3/, full images; gate 17 of 18 PASS)

Item 188's six faults:
1. Tabs clip and crowd: FIXED at 844. OPEN at 667: all seven tabs now show, but the SAVING OFF warning glyph overprints
   "EVENTS" at the tab track's right end.
2. Toggle cut at the preview edge: FIXED, since the toggle fits inside the preview box at every size. Still open at
   667: the rendered item draws over the ON SHOW segment (the preview model isn't kept clear of its own toggle).
3. See-through pane: FIXED. The preview has a solid backing in its own ringed box.
4. Price with no coin, big gap: the coin is PENDING the user's upload (director ruling). The gap is OPEN in the
   affordable state: about 70 px of empty band between MOON 150 and BUY. In the short state NEED MOON n fills it.
5. EQUIP leading on an item for sale: FIXED. BUY (SpendMain) leads, GIFT under it; short leads with GET MOON.
6. Columns misaligned: FIXED. The preview box top (about y 310) and the price (y 328) share the top band, and the
   toggle sits inside the preview.

Other verdicts:
- PASS: shop-affordable, shop-short, buy-confirm (LEFT MOON n per the director's ruling; CONFIRM without an amount),
  gift-empty.
- GOALS, desktop: improved, but still FAIL.
  - Count and reward show on every row, and the rows without a button are 24 px apart.
  - Names truncate ("SEE THE SKY GARDEN AT...", "WORK YOUR FIRST...", "VISIT 4 VENUES IN ONE...", "COLLECT A NEW...").
    That fails metric 2 (no real string truncates), and the overlap gate fails on it.
  - The three SWAP buttons touch with no gap, against metric 6's 8 px between targets.
  - +MOON n is drawn larger and brighter than the count and the name, so the value tier outranks the item tier.
  - At 667 the rows below THIS WEEK cut at the panel's edge with no scroll cue.
- STATS, desktop: BUILT, with content-width columns. DIFFERENT: the panel stays full width, leaving about 700 px empty
  at the right ("no wasted space": the panel sizes to its content).
- R3-7 OPEN: at 667 the rail discs sit against the panel's right edge, and at 844 the rail sits beside it but clear.

### Verdicts on capture run 4 at 437c09ff6 (moon4/, TestPlace, Studio viewport 1115 x 658; full images)

Played by a Sonnet `playtest` (g2's capture run 4); judged by board-check from full images against the accepted boards
(item 192.1), components and the DJ and DJ LINE boards. At 1115 x 658 MOON is in its compact layout and the DJ panel in its
Metrics tab layout; the 880 and 1168 widths, wide SHOP, the DJ Main layout and Wide1440 are not judgeable at this size.

- MOON: shop-item desktop DIFFERENT (section titles at 12 not TITLE 18; BUY/GIFT faces 48 with 4 px gaps, the ring drawn
  outside the 44 box; a MOON word before the header coin and the balance off the track's centre line; 6 ITEMS off the
  shared right edge; SAVING OFF not the Tag). shop-item p844 FAIL (a heading cut through its letters at the panel edge;
  all six rail discs shown while MOON is open, against 186.1/191.2). shop-item p667 FAIL (the rail; the preview 197 wide,
  board 243). goals desktop/p844 DIFFERENT (SWAP 48/4; "+ coin 20" where the board draws coin then +20); goals p667
  DIFFERENT (the selected GOALS pill cut flat at the track end; 70 px empty band). stats and events desktop FAIL (the
  phone two-column table stretched across the 1011 panel; Tabs draws three content-wide columns that fit). stats p844,
  events p844 and p667 PASS but for the rail; stats p667 FAIL low (OUT AND ABOUT cut through its letters).
  The tab track cutting an edge tab at 844/667 matches the accepted phone boards (not a fault).
- DJ panel: "BP..." and "SON..." cut mid-word (labels never truncate); the track list and the leave confirm are
  see-through; track rows ringed at rest (ListRow rest has no ring) and clipped at the list's edges; pads peek out;
  LEAVE THE DECKS? far over TITLE 18 with unequal LEAVE/STAY; the left-edge LEFT EARLY card (retired by 173.1; D2 is
  one row above the hotbar); a HALL DJ pill no board draws. The popover covering the deck column is the States design.
- DJ LINE: title at tag height (board TITLE 18); buttons about 56 (board 44); panel height varies by state (board one
  293); YOU'RE UP outranks the title; a top-left call-up pill while the panel is open (178.6); UNLOCK and CONFIRM read
  "MOON 2,500 2,500" (state 17: UNLOCK coin 2,500; 179.3: CONFIRM alone); the confirm stacks CONFIRM over CANCEL at two
  heights (state 18: equal halves), the question carries no price and BALANCE no coins. LINE PAUSED (no board) judged on
  house rules: same faults. The paused call-up clock came from the capture fixture forcing Closed during a live call.
- Fixes in order: rings inside the 44 edge (faces 44, gaps 8); phone rail discs hide while a panel is open; DJ LINE on
  the components (44 buttons, TITLE 18, one height); the unlock words and halves; the emergency pill as one row above
  the hotbar, no left card, no call-up pill while DJ LINE is open; BPM and SONG whole; opaque track list and leave
  confirm, TITLE 18 leave title, equal halves, plain rows, no peeking pads; desktop STATS/EVENTS per Tabs; MOON section
  titles 18 and the header on one line without MOON; no heading cut at a scroll edge, the selected tab in view at 667;
  low: coin then +20, 6 ITEMS on the right edge, mixer knob ticks, the pad grid on the content edge, SAVING OFF as the
  Tag, the HALL DJ pill.
- Owed: two-player states (GIFT TO rows, Queue rows, DJ LINE NEXT/YOUR PLACE/LEAVE/SKIP/vote/B2B/handover, the
  read-only and B2B DJ panel); solo states not in this run (other item states, STORE/OWNED/ALBUM, phones' DJ panel and
  mixer, MORE, LOAD pending/failed, hot cues, emergency pill frames, ShiftPill, toasts, focus graph); a 1280+ desktop.
