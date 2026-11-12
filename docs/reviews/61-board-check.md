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

## Round 2, from Play

Waiting for g2's landings per screen; then a playtest captures each board state at 1512x855 and in the phone mode.
