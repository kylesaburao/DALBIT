# The hall player DJ: gameplay workflow (final)

**In short.**
- You join the DJ line at the hall booth. When you're up, you get two real decks and a mixer, and you play a turn of 3 songs (or 2: question 1).
- You mix by ear and by the deck screens, with nothing on screen telling you when to do anything. The server quietly rates each blend CLEAN, SMOOTH or ROUGH, shown to you only. Good blends pay a JOB, and good sets count toward HEADLINER.
- Everyone in the hall hears the same mix in sync and sees who is on and who is next. NPC guests near the booth raise a glass at a good blend.
- A turn ends with a handover to the next in line, or carries on if the line is empty. A SKIP DJ vote, or staff, can remove a DJ.
- Four questions for you are at the end. Everything else is settled below as a proposal.

Scope: the hall booth only (item 60). ECLIPSE keeps today's DECKS. Everything here is a proposal for the user. Anything beyond the lists in items 61, 62, 64, 67 and 71 is marked **(addition)**. The pitch is a real two-deck CDJ and mixer for adults (item 76): no tutorials, no target windows, no praise pop-ups. The system judges quietly and pays for what a working DJ would call a clean mix. Every number below lives once, in `MixConfig`.

## 1. The player's journey

**The booth.**
- `Plan.DJ_CONSOLE`: x 58 to 78, z 10 to 15, on the main floor, back to the façade.
- The DJ stands at `DJ_SPOT` (68, 7) and faces `DJ_FRONT` (68, 22). That is where the NPC HallDj stands today (`LifePlaces.HallDj`).

**Entry is the booth (recommended).**
- A prompt on the console front reads JOIN DJ LINE.
- A turn is still booked as a HALL DJ shift, so the uniform, ranks and pay run as they do today. The player never visits a punch clock for it.
- The WORK panel's HALL DJ chip turns into a JOIN DJ LINE button that works from anywhere.
- Reason: the line is the queue, and a separate clock-in step would only gate it. The alternative (clock in, then join the line) adds a step and nothing else.

**Role lock.** Checked at join through `WorkAccess.may`, unchanged: 2,500 MOON or the DJ PASS. Staff bypass it, and a saved Dj shift keeps the role. A locked player sees the chip's UNLOCK row: UNLOCK with its MOON price asks first (UNLOCK THE DJ ROLE?, PRICE, CONFIRM with the price, CANCEL); short of the price the row shows BALANCE and the MOON chip reads NEED n MORE, unavailable; the DJ PASS chip shows its Robux price and is left out where Robux purchases are off by policy. While a skip's bar runs, the WORK chip reads BACK IN with its clock.

**Waiting.**
- You join at the back, and your card reads YOU ARE 3RD.
- The same prompt then reads LEAVE DJ LINE.
- The line has no cap.

**Called up.** When the DJ ahead puts their last song on air, or leaves, the head of the line gets the card YOU'RE UP, TAKE THE DECKS with its dim 45 s clock: words only, no button (the HallStrip board). The console prompt then reads TAKE THE DECKS for them alone; the take is that prompt.
- **The window is 45 s.** The hall's far corner is about 180 studs from the booth, roughly 11 s at walking pace, so that leaves slack.
- **A miss** sends you to the back once. A second miss drops you.
- **A refused take.** If the decks refuse your take (the house hands nothing over), the take rolls back: you are off the decks, back at the head of the line and called again with a fresh 45 s window. Your earlier misses stay, so a take refused after one miss leaves you one miss from the drop.
- **Taking the decks** places you at DJ_SPOT behind the console, facing the decks and the hall (toward DJ_FRONT), so the room sees who is DJing and the on-air stamp (section 4 case 3) runs; it books the shift and opens the panel, closing any other edge panel (MOON, EMOTE, settings, photo and the rest: one edge panel is open at a time). You can close the panel (B, or the DECKS disc in the right rail) and move around; the decks stay yours. Opening another edge panel closes the DJ panel; the DECKS disc opens it again. On a phone (844 x 390 and 667 x 375) the open panel takes the width inside the safe insets and covers the right rail, which then shows only the panel's own DECKS disc; the other discs return when it closes. The touch RUN disc hides while the panel is open, on every screen. On desktop and tablet the whole rail stays beside the panel (item 158).

**The first turn of a night.** The house track becomes deck A and keeps playing from where it was, at speed 1. You mix out of it with your first track on deck B. That house track isn't one of your songs.

**The turn's songs.**
- A turn is **3 songs** (recommended; open question 1).
- A song counts once its deck has been the louder one ("on air") for **30 s**, so flicking the crossfader doesn't burn songs.
- Every counted song arrives through one blend, and that blend is rated.

**The panel (items 61 and 64).** Two deck sections with the mixer between them. Labels are upper case, one row each, with `Kit.Display` margins and padding.
- **Each deck:**
  - the track list: all six hall tracks with title, BPM and length; a REACH mark on each track whose BPM is within ±8% (half and double tempo included) of the other deck's current BPM; a PLAYED mark for tracks played this turn **(addition)**, never a block. Both marks are neutral words in the panel's normal colour, information only, as in rekordbox;
  - LOAD, PLAY/PAUSE and CUE;
  - HOT CUE 1 to 4 (item 115; below);
  - the tempo fader (±8%), SYNC, NUDGE − and NUDGE +, LOOP 4 and LOOP 8;
  - the screen: waveform, BPM and tempo % to one decimal, time elapsed and remaining.
- **The mixer:**
  - per channel: LOW, MID and HIGH; a FILTER knob (low-pass left of centre, high-pass right, flat in a ±5% dead zone); a channel fader;
  - the crossfader;
  - the phase meter: two beat bars and the live offset in ms;
  - HYPE, which keeps today's cheer and gap.
- **HEADPHONE per deck (addition).** A DJ-only monitor of that deck before its fader, with a HEADPHONE LEVEL knob. Nobody else hears it. Real beatmatching is done in headphones (open question 4; named HEADPHONE, item 82).

**The waveform.** Built from the hall analysis's 0.25 s curves.
- **The scrolling view:** one bar per bin; height from rms; colour from the bass, mid and high balance (deep for bass, bright for highs).
- **The window:** 16 s across 64 bars, about one 32-beat phrase at 120 BPM, with the playhead a third of the way in.
- **Marks:** thin beat ticks and heavy phrase marks, from the analysis's beats and phrases.
- **Below it:** a 128-bar overview of the whole track, with the played part dimmed.
- **Rendering:** the strip moves by its Position every frame, and bars are made only as they enter the window. Deck state drives it at 10 Hz.

**The inputs (item 66).** Keys work only while the panel is open and no text box has focus.
- **Binding:** they are bound through ContextActionService above the prompts' priority and return Sink, so the panel always wins and nothing leaks through.
- **Keys this deliberately overrides:** the star visits' F, V and G, the host desk's F and the champagne POUR's C, all only while the panel is open.
- **Keys it avoids:** WASD, the space bar, E (the default prompt key), / (chat) and the number keys (the backpack).
- **Where the keys are named:** one table in `MixConfig`.
- **The key hint row:** over the full panel, a row of caps and action words only, drawn from that table (`MixKeyHints`): with a keyboard Z CUE A, X PLAY A, C V NUDGE A, F G CROSSFADER, N M NUDGE B, comma CUE B, period PLAY B, CTRL FINE; with a gamepad D-PAD MOVE, A PRESS, RS ADJUST, LT RT CROSSFADER, X CUE, Y PLAY, LB FINE, B CLOSE.
- **Deck A:** Z CUE, X PLAY, C NUDGE −, V NUDGE +.
- **Deck B:** N NUDGE −, M NUDGE +, comma CUE, period PLAY.
- **Crossfader:** F left, G right. A tap moves it 1/16 of its travel. Holding moves it the full travel in 0.8 s.
- **Fine moves:** Ctrl (or Cmd on a Mac, where Ctrl-click is a right-click) with a drag or a hold moves at a quarter of the rate. Not Shift, because Shift is Sprint.
- **Mouse:** drag a knob vertically, the full turn over 200 px whatever its drawn size, so small knobs stay precise. Faders follow the pointer. Double-click resets a knob or tempo fader to centre.
- **Touch:** the same drags. Every target is at least 44 px. Below 700 px of screen width the panel splits into three tabs (DECK A, MIXER, DECK B), with the crossfader and both PLAY buttons pinned along the bottom on every tab.
- **Gamepad:**
  - the D-pad moves focus through a grid, in this order: deck A (top to bottom), channel A, the crossfader, channel B, deck B;
  - A presses the focused button;
  - the right stick moves a focused knob or fader, the full travel in 1 s, and holding LB slows that to a quarter;
  - LT and RT move the crossfader, analog;
  - X is CUE and Y is PLAY for the deck in focus, both sunk above the house prompts' pad keys while the panel is open;
  - B closes the panel.

**Loading and cueing.**
- LOAD puts a track on a paused deck at 0:00.
- Loading onto a deck that is audible on air needs a second press within 2 s (the button reads LOAD AGAIN TO REPLACE). That is a safety catch, not a block.
- CUE works as on a CDJ:
  - paused, it sets the cue at the playhead;
  - playing, it jumps back to the cue and pauses;
  - held while paused, it previews from the cue and returns on release.
- Cues aren't snapped to the beat. The ticks are there to aim at.

**Hot cues (item 115).** Four pads per deck, numbered 1 to 4, under the deck screen.
- **Why four.**
  - One row of four 83 px pads fills the 358 px deck column. Eight in one row would be about 38 px each, under the
    44 px target.
  - A second row of four would cost 52 px more (44 + 8), taking the panel to 536 of 720 px, 74% of the view.
  - The phone deck tab has no width for eight: a 2 x 4 block of 44 px pads needs 200 px against the 2 x 2's 136 px,
    and its control row has no 64 px to spare.
  - A three-song turn needs about four marks a track: the intro, the drop, the break and the outro.
- **Set.** Pressing an empty pad sets that hot cue at the playhead, whether the deck is playing or paused. Like CUE, it
  isn't snapped to the beat.
- **Recall.** Pressing a set pad moves the deck there.
  - Playing: the deck jumps there and plays on.
  - Paused: the playhead moves there and the deck stays paused.
  - A recall re-anchors the deck at the press time, as every transport change does, inside the same 0 to 0.3 s press
    window (section 3).
- **Clear.** Only on a paused deck, by any of these:
  - Ctrl-click (Cmd-click on a Mac);
  - LB held with A on a gamepad;
  - a long press of 0.8 s on touch.
  On a playing deck a clear is ignored and the pad recalls instead. Ctrl and LB are also the panel's FINE modifiers,
  so a DJ riding a fader can never clear a cue mid-mix. An empty pad ignores a clear.
- **Keys.** None. Item 66 names the keyed controls, and the free keys are spoken for. One table in `MixConfig` would
  hold them if they're wanted later.
- **What the server keeps.**
  - Per deck, four positions in song seconds (nil when empty), as part of the deck state in `HallMix`. They are four
    attributes per deck, named in `MixNames`.
  - LOAD empties all four. They belong to the deck's loaded track, and nothing is saved between turns or tracks.
  - At a handover, and when a guest's deck returns to the host, the cues stay with the deck, as the CUE point does.
  - The owner checks and rate limits are the transport's (8 presses a second). Positions are clamped to the track
    length, and a NaN is refused.
- **What the judge sees.** A recall is a transport change like any other. A jump on air during a blend breaks the
  grids, and the judge rates that blend as it would any other.
- **Marks.** A numbered 2 px line on the waveform lane and a dot over the overview, both in the LED white (the boards,
  States).

**Beatmatching.**
- The tempo fader moves in 0.05% steps, or 0.02% fine.
- SYNC (item 62) sets this deck's speed to the other deck's effective BPM, trying half and double tempo too. If none of those fits within ±8%, SYNC does nothing and the BPM readout flashes once.
- Phase is yours: drop the track in with PLAY on the beat, then hold NUDGE (a ±4% bend while held, released after 2 s at most) until the meter closes.
- **Trust the meter.** It is computed from the same server state and analysis as the judge, so it is the truth even while your local copy is still settling (section 3).
- Key lock is always on (item 62).

**Tempo range (as intended).** A pair of tracks that no tempo setting can match (beyond ±8% even at half or double tempo) can only be mixed by a cut, which rates SMOOTH at best. That is a real DJ's situation, not a dead end, and the REACH marks show it before loading. The hall BPMs are unknown until the band-log run. If the four lounge tracks and the two party tracks turn out to sit far apart, the cut will be the only bridge between those families.

**Blending.** The usual craft:
- bring the incoming channel up;
- swap the basses with the LOW knobs on a phrase line;
- clean up with HIGH or the filter;
- let the outgoing deck fall away.

LOOP 4 and LOOP 8 start on the nearest beat to the press and exit seamlessly on a second press. They stretch an intro or an outro to fit a phrase.

**The rating word (item 67).**
- Once the outgoing deck is inaudible, the incoming deck shows CLEAN, SMOOTH or ROUGH for 4 s, to you only.
- CLEAN and SMOOTH pay a JOB (5 MOON, multiplied as play), once per counted song, so a turn pays at most 3 JOBs.
- **One rating per loaded song.** A rated blend spends the load of both decks, the incoming and the outgoing. Blending again into a load a rated blend already went into or out of is a re-blend: no word, no HYPE, no JOB. So fading back into the handed house track, or into a song you just faded out, is never rated; the house track isn't your song. A new LOAD on a deck is a new song and can be rated again.
- There is no breakdown of why; you learn it by ear.

**The set word.** At the turn's end, to you only:
- **GREAT SET:** every blend good and at least two CLEAN;
- **GOOD SET:** every blend good;
- **SET DONE:** otherwise.

GOOD SET and GREAT SET both bump `greatSets` through `ProfileApi.bump` ("good sets count toward HEADLINER", item 63; HEADLINER comes at 10). Both also fire the weekly goal's set-rated event (from mb2-mix).

**The turn-end card** (the Moments and States boards; brief 61 item 169.1), to the turn's DJ and guest at the turn's end, for 15 s from then (`MixLineConfig.SetWord`), with no clock on it. A B2B guest who leaves the decks before the end gets no card. A B2B host who leaves the decks gets the card at once, reading LEFT EARLY, while still in the game (item 169.4); a player who has left the server gets none.
- **A completed turn:** the set word, with the turn's grades dim beside it (CLEAN CLEAN SMOOTH); a hairline; SHIFT +N MOON and JOBS +N MOON, the values right-aligned; REJOIN DJ LINE as the full-width primary button.
- **A turn left early** (left, or a second silence fill): LEFT EARLY with JOBS +N MOON beside it, REJOIN DJ LINE.
- **Skipped by a vote, or removed by staff:** SKIPPED with JOBS +N MOON beside it; while a vote's bar runs, a disabled DJ LINE BACK IN 14:20 counting down takes REJOIN's place.
- Each pay is one number, the MOON the player got: SHIFT is `Kit.Profile.Earn.Shift` when a completed turn pays the player SHIFT, and JOBS adds up `Kit.Profile.Earn.Job` for each JOB the shift book paid, each with the player's VIP or DOUBLE MOON multiplier applied and rounded as the profile credits it (`MixLinePay` over `ProfileMultiplier`; STAFF earn no multiplier). Pay with nothing earned is left out: no row, no NONE, no JOBS +0 MOON, so a turn that paid nothing shows its word and the button, with no hairline: the word sits straight above its button.
- REJOIN DJ LINE shows only to a player out of the line; with a gamepad in use, the gamepad's focus goes to it once the card is on screen, and B closes the card (the focus goes back to the game; the next turn's card shows). While the DJ panel is open the card waits hidden with the other left cards and shows when the panel closes (the panel closes at the turn's end). Rejoining is never automatic.

**Turn end and handover.**
- **When your last song goes on air with someone in line,** they are called up.
- **Until they take the decks,** you keep your on-air deck. Your other deck locks once it is inaudible and reads NEXT DJ.
- **When they take the decks,** the whole mixer passes to them and your panel turns read-only. That rules out sabotage during the hand-over: no pause, no CUE, no kill, no crossfader snatch. They mix out of your last song. The read-only panel's header reads <NAME> HAS THE DECKS and every control shows unavailable; MORE and its LEAVE DECKS, the tabs and the DECKS disc still work. It closes when the line clocks you out (their first song on air), and the turn-end card shows then. The server refuses every request from you and from a back to back guest of yours from the take on.
- **You step back for them** (item 167): before they are stood on DJ_SPOT you move `MixConfig.Handover.RearStuds` behind it, away from DJ_FRONT, off the plinth to the booth's rear in front of the south glass, and a back to back guest of yours steps as far back on the side of the deck not on air then (deck A on your left, deck B on your right), which can be the other side from where they stood. If the handover is called off (they leave the decks, or nobody is left to call), you go back to DJ_SPOT and your guest to their deck's side. Nobody shares the spot, you stay within the on-air stamp's radius, and you keep the read-only panel until your song ends.
- **When their first song becomes the louder deck,** you are clocked out with the turn's pay.
- **If your last song runs out before they blend,** the house fills your deck (case 2 in section 4). The fill is nobody's song and isn't rated, and they mix out of it as out of a house track.
- **With nobody in line,** you carry on and your next song starts a new turn (item 69). Each turn is its own shift.
- **The NPC DJ** stays off the floor while players hold the booth back to back. It returns only when the house takes the music back.
- **The hall is released when idle.** When the house holds the decks after a turn (the fill or hold) and nobody is on the decks, called or waiting in the line, the hall is released at the held deck's end: the house's music returns, and with it DROP and the house's normal music rules, until the next take hands the hall over again. A take while that release is still pending wins: the release is called off and the DJ takes the decks as the house left them.

**The turn cap.** While the line isn't empty, a turn lasts at most (songs per turn × the longest hall track's length) + 3 minutes for blends.
- The longest length is the longest hall playlist track in the hall analysis (`HallTrackData`), read when the server starts. Only when no hall track has an analysis does 5 minutes stand in, which gives 18 minutes for 3 songs and 13 for 2.
- At the cap the handover starts as if the last song had gone on air: the next DJ is called up and your transport and loop-in lock.
- Any held loop is released at its next end.
- This stops a DJ holding the room on an endless LOOP 8 while the line waits. With an empty line there is no cap.

**Back to back (item 72).**
- **The decks:** the host keeps the deck on air and the guest takes the other. The deck on air is the louder one; when no deck is louder at the accept, it is deck A while A plays, else deck B (the same rule as the house's held deck, section 4 case 1).
- **The invite:** INVITE B2B lists players in the hall who may take the shift (open question 3). One invite is pending at a time, and it expires after 20 s.
- **Accepting:** the guest sees B2B WITH <NAME>, ACCEPT, DECLINE. On accepting they stand beside you, `MixConfig.B2b.GuestOffsetStuds` from DJ_SPOT on their deck's side (deck A on your left, deck B on your right) and facing the way you do, on the same shift booking.
- **Controls:** each of you runs one deck and its channel strip, and the crossfader is shared, last move wins. On each panel the partner's deck and channel strip show unavailable, named DECK B <NAME> (or A), their meter still live. Whoever's deck is free loads the next track, so control alternates with each blend.
- **Counting and pay:** songs count for the pair's turn. A good blend pays the JOB to both.
- **Handover and cap locks** cover both of you: during a handover each of you has the idle deck lock (NEXT DJ), and at the turn cap both of your transports and loop-ins lock. If one of you leaves during the handover, the one who stays holds both decks and keeps those locks.
- **Leaving:** a guest who leaves gives their deck back to the host. A host who leaves makes the guest the DJ for the rest of the turn.
- **The line:** a guest keeps their own place in it.

**Leaving.** LEAVE DECKS asks first: LEAVE THE DECKS? with LEAVE (Danger) and STAY (the one Primary, focused first on a pad; B is STAY). LEAVE ends the turn now. The on-air deck plays out under the house and the next DJ is called up. A turn left early pays no SHIFT; the JOBs it earned stay.

## 2. Everyone else in the hall

**What they hear.** The mix, through the hall's emitters and the `MusicRooms` fader. It is level-matched to today's hall music and fades into the dining rooms and down the stair exactly as now. Nobody hears PHONES or a preview with its channel down.

**What they see.**
- Nothing on screen names the DJ (brief 61 item 155). SKIP DJ, the vote, the waiting place, the B2B invite and the notices are in the DJ LINE panel (item 159, below); the left cards under the chat (item 149) are only the call-up and the player's own turn-end card.
- The cards stand under the chat's box: the union of the chat window (`ChatWindowConfiguration`, the message list) and its input bar (`ChatInputBarConfiguration`), read again when either moves or resizes, when the topbar's inset changes and once shortly after start. With no box (chat disabled, collapsed, or not laid out yet) they stand under the topbar's inset.
- Each card is the HallStrip board's plate: 52 tall (the 44 px line with 4 px above and below), 20 px in on the left, 4 px after a last button so it nests in the round end, fully round while one line; a card that wraps takes the panel corners. Its lines are set when it first shows, from its widest words, so a clock or a count never re-wraps it (item 154.3). Buttons take their role's look (PRIMARY, SECONDARY, DANGER) with 12 px words.
- While the DJ's own panel is open, the top-centre pills (ON SHIFT, its work goal, the work line, FIRST NIGHT) and the left cards hide, and they return when it closes (item 155). The pills also hide while a panel covers the rail on a phone (`Kit.Display.EdgeCoverAttribute`: the DJ LINE panel reaches the screen's middle there, item 165.1).
- Nobody else sees a rating (item 67).

**Joining the line.** The console prompt or the WORK chip.

**SKIP DJ (item 71, applied as written).** Inside those rules (the DJ LINE panel draws them):
- **Who votes (my proposal):** the voters are frozen at the vote's start as the players then in the hall, minus the DJ and any guest. The starter's press counts as YES.
- **The prompt:** each voter's DJ LINE panel reads SKIP DJ? 0:24 over YES and NO, then YES 2 OF 4 NEEDED and VOTED. Not voting counts as no.
- **Too few voters:** with fewer than 3 eligible voters SKIP DJ isn't offered, since it couldn't pass. Staff can still remove.
- **The result:** DJ SKIPPED or VOTE FAILED, shown in the hall for 3 s.
- **What a pass does to the decks:** the same as section 4's case 1 without a guest. The DJ's controls lock at once. The louder deck plays out under the house to its end (item 71's "the playing track finishes"), the other fades out over 4 s, and the next DJ is called up. REMOVE DJ by staff does the same.

**The DJ LINE disc and panel (items 159, 165 and 169.2; built from the boards DjLine.dc.html and PhoneDjLine.dc.html).**
- **The disc:** a DJ LINE disc on the right rail (`EdgeSlot`), just above the gear and STAFF in `Kit.Display.EdgeButtons` (item 165.5), shown while the player is in a music area with a DJ line and isn't on its decks: the DJ, a B2B guest and the outgoing DJ use the DJ panel (`MixLineDisc.shown`). The server publishes it as `Kit.DjLine.MusicAreaAttribute`, the disc's `EdgePresence` attribute, each tick. DECKS shows only to a deck owner, so the two never show together beyond that tick, and at most eight discs stand on the rail.
- **The panel** (`MixLinePanel.model`, drawn by the `DjLine` client through `DjLinePanelView`), one edge panel like the rest, shows state, names, numbers and actions only, with no hint or reason lines (items 165.9 and 169.2). The header reads DJ LINE and its tag: a notice (CALL MISSED; LEFT THE DJ LINE; UNLOCK) or COULDN'T JOIN (a JOIN or LEAVE the line didn't answer within `MixLineConfig.Panel.AnswerSeconds`, `MixLinePress`) or DJ ROLE LOCKED at the label tier, else the count (4 IN LINE, 99+ past `MixLineConfig.Panel.MaxCount`), LINE EMPTY while a player DJs, or DECKS FREE, dim. Then NEXT and a name (YOU at the head; nothing names the DJ), YOUR PLACE 3RD, and the line's action: JOIN DJ LINE (PRIMARY); LEAVE DJ LINE (SECONDARY); YOU'RE UP with its clock over TAKE THE DECKS; BACK IN 14:20 unavailable while barred; or, without the DJ role, UNLOCK 2,500 MOON and DJ PASS R$ 299 stacked, each price its own span, from `Kit.Profile.RoleLocks.Dj` and `Kit.Store.Passes.Dj` (no pass without its Id) (item 165.7), which go to the profile server as the WORK chip's do. Under a hairline rule the set block: the result (DJ SKIPPED, VOTE FAILED); a running vote's SKIP DJ? and clock over YES and NO (the tally and VOTED once voted); the B2B invite's B2B INVITE and clock over DECLINE and ACCEPT, the host unnamed (item 165.3); or, while a player DJs, SKIP DJ, or SKIP DJ IN 1:12 unavailable before voting opens; when no vote can start for another reason SKIP DJ isn't drawn. LOADING shows before the line's attributes arrive. Sizes, tiers and gaps are the board's (`MixLinePanelLayout`: 80 Units wide, growing to its widest row on desktop and tablet; on a phone a name too wide moves under its label), at its own scale (never under 1), ButtonGap left of the rail, level with its disc, raised to end ScreenMargin over the bottom and TargetSpacing over the jump button and RUN.
- **Confirms (item 165.8):** LEAVE DJ LINE asks LEAVE DJ LINE? (LEAVE, STAY); SKIP DJ asks START A SKIP VOTE? (VOTE YES, CANCEL); UNLOCK asks UNLOCK THE DJ ROLE? with MOON 3,120 TO 620, the balance before and after from the profile's State as the MOON panel reads it (`ProfileState`; `MixLinePanel.balance`), and CONFIRM 2,500 MOON (unavailable while the balance is short of the price) and CANCEL. While one asks, every other control is unavailable; a confirm whose moment passed closes; B closes the confirm first, then the panel.
- **The flow** (`MixLineDiscFlow`, one state machine: Absent, Closed, Open, Asking): leaving the music area, however the player left, drops the panel, its confirm and unseen news; entering shows the disc and never opens the panel; opening or shutting the panel stamps the news seen; presses count only while it is open, one waiting on the server at a time; the gamepad's focus goes to the state's default control (`MixLinePanel.focus`).
- **The pending ring** (`MixLineDisc`): these line events stamp the player's disc mark (`MixLineMarkAt`, the event's server time, and `MixLineMarkEndsAt`, when its news lapses): a vote's start (every listener in the hall but the DJ and guest, until the vote ends), its shown result (the same, until seen), a call-up (until the call ends), a B2B invite (its guest, until it ends), a miss, a drop for a second miss or for the hall left too long, and a turn's end (the DJ and guest; not a rollover), each until seen. The player's own presses mark nothing. The ring shows while the mark is newer than the last time the panel opened or closed or the disc went, its news hasn't lapsed, and the panel is shut: opening clears it, an event while it is open is seen with it, an invite that runs out unseen clears it, and leaving the music area drops unseen news.
- **Cards:** only two events show a card of their own, the call-up and the player's own turn end (`MixLineView.model`); everything else is the ring. The call-up stays on top of any open edge panel for its 45 s (item 165.2: the cards' GUI draws at `Kit.DjLine.CardDisplayOrder` and the call-up doesn't step aside).
- **Phones (item 165.4):** while the DJ LINE panel is open it covers the rail (`Kit.Display.EdgeCoverAttribute` names the DJ LINE disc), so the other edge discs hide, and `Sprint` hides RUN and turns the Humanoid's Jumping state off (the touch jump button hides) while any cover is set; the thumbstick stays, so the player can walk.
- **Published for it:** on `HallMixLine`, `PanelNextName`, `PanelNextMore`, `PanelOnDecks`, `PanelSkipRefusal` and `PanelSkipOpensAt`; on each player, `MixLinePanelPlace`, `MixLineVoted`, `MixLineLocked`, `MixLineBarredUntil`, `MixLineTurnResult` and `MixLineTurnResultEndsAt` (their own last turn's outcome, for the set word's 15 s), `MixLineMarkAt` and `MixLineMarkEndsAt`; and the notices CALL MISSED (a first miss) and LEFT THE DJ LINE (a second miss, or over 60 s out of the hall) for 3 s. A player told of a miss or a drop, or with a turn result showing, stays in the published view while it shows.

**NPC crowd.**
- **On CLEAN:** NPC guests in the hall within 40 studs of DJ_FRONT raise a glass (the `Toast` gesture), staggered over 0 to 1.5 s, and the HYPE cheer plays once through `Hype_Dj`.
- **On SMOOTH:** the glasses only.
- **On ROUGH:** nothing.
- **HYPE:** the DJ's own HYPE button raises the glasses too, so one signal drives every reaction.
- **To check at build:** which hall seats fall within those 40 studs is unchecked.

## 3. The system's view

**Authority.** The server holds both decks and the mixer.
- **Per deck:** the track key, the anchor (a server time) and the song position at it, the speed (1 + tempo + nudge), playing or paused, the cue, and the loop.
- **Per channel:** LOW, MID, HIGH, filter and fader.
- **Shared:** the crossfader and who owns each control.
- **PHONES** is local and never sent.

Position at time t is `pos + (t − anchor) × speed`, wrapped inside a loop. Every transport change (PLAY, PAUSE, CUE, a tempo move, a nudge press or release, a loop in or out) re-anchors at the press time. The state is published as attributes on one Configuration, `ReplicatedStorage.HallMix`.

**Press latency.**
- The client sends its press time (`GetServerTimeNow()` at the press). The server accepts it when it is 0 to **0.3 s** old, so a bad ping still lands on the beat the DJ heard, and otherwise uses the receipt time.
- Listeners get the change one ping later and start that far in, missing 50 to 150 ms of an intro, which isn't heard.
- A scripted client could send ideal press times inside that window and always land in phase. That is accepted on purpose: the gain is capped at 3 JOBs a turn, so no anti-cheat work is planned.
- The DJ's client applies its own presses at once (MixLocal) and keeps each one until the server's echo of that press, at the state revision that carries it, has arrived, so replication never yanks a control back (dj-latency-audit.md, "Local-first contract").

**Listeners in sync.** `Kit.Sound.Sync.tolerance` (0.5 s) is too loose for two decks. Deck players use their own rule:
- every 0.25 s, each client compares its copy's `TimePosition` with the state;
- over **80 ms** off, it seeks;
- from **10 to 80 ms**, it bends `PlaybackSpeed` by up to **±1%** until it is back within 10 ms (about 10 ms gained per second), with the key-lock shifter covering the bend;
- the target is the two decks within about **20 ms** of each other on every client, under the 20 to 30 ms at which kicks flam.

This is unverified until a two-client Play run. Seek accuracy and `TimePosition` readback are the risk. The rating never depends on it: the judge and the phase meter both read the state, never client audio.

**The audio chain, per client.** Built locally from the state, as `MusicFade` already builds local players on the zone's wiring:
- **Per deck:** deck AudioPlayer → AudioPitchShifter → AudioEqualizer → low-pass AudioFilter → high-pass AudioFilter → channel AudioFader → crossfader AudioFader → the targets the hall zone's player is wired to, so the `MusicRooms` levels still apply.
- **PHONES:** a local branch from the equalizer's input to an AudioDeviceOutput, on the DJ's client only.

**The audio API.** The pinned definitions (`tools/luau/globalTypes.None.d.luau`) confirm these properties:
- AudioPitchShifter: Pitch, WindowSize, Bypass;
- AudioEqualizer: LowGain, MidGain, HighGain, MidRange;
- AudioFilter: FilterType, Frequency, Q, Gain, Bypass;
- AudioFader: Volume;
- AudioPlayer: PlaybackSpeed, LoopRegion, Looping, TimePosition.

My knowledge of their behaviour, and how sure I am:
- **PlaybackSpeed** moves tempo and pitch together. High confidence.
- **Key lock** is Pitch = 1 / speed (Pitch runs about 0.5 to 2). High confidence that it works. Its sound at ±8% is unknown.
- **The EQ** runs about −80 to +10 dB. Kill sits at −80 and the top at +6 **(proposal)**, as on club mixers. High confidence.
- **AudioFilter** holds one type at a time, hence two filters, each bypassed in the knob's dead zone. High confidence.
- **The crossfader** uses an equal-power curve on AudioFader.Volume. High confidence.

**The key-lock spike, before the build.** Key lock is the user's decision, so its fallback is the user's too. In TestPlace2, a hall track and a party track each play through the shifter at Pitch 1, 1/1.08 and 1/0.92 and are measured with an AudioAnalyzer against the plain track. The spike passes when all of these hold:
- the shifter's delay is constant and equal across the three settings, within one analyzer frame (about 17 ms). It is measured by cross-correlating the RMS envelopes of the plain and shifted copies over 60 s. A granular shifter's delay should follow WindowSize, not Pitch, so both decks always use one WindowSize, which makes their delays equal by construction; the measurement only confirms that;
- the RMS level is within 1 dB;
- the bass, mid and high levels track the plain copy within 2 dB over 60 s;
- no dropouts.

The user then hears it at their normal Play review. If it fails, it goes to the user as a question: no key lock (pitch follows tempo, at most about 1.3 semitones), or a narrower fader.

**Pitch 1:** both decks' shifters stay in the chain at all times, so both carry the same delay. If the spike finds that Pitch 1 colours the sound, the two shifters are bypassed together, only while both decks sit at 0% tempo. Bypassing both together leaves their alignment untouched, and PHONES taps after the shifter, so nothing needs compensating.

**The hall playlist.**
- **Handing over:** a new `Playlists.hand(zone)` stops the zone's player and its preload and returns the key and start. Deck A takes them over at a stated server time 1 s ahead, and every client switches on that instant.
- **While handed:** `SoundSync` carries `Handed_Dj`, and the STAFF panel's hall verbs read PLAYER DJ ON with REMOVE DJ.
- **Taking back:** a new `Playlists.release(zone, endsAt)` starts the next drawn track at the on-air deck's end, overlapped by `Decks.Fade.Default`. It is called once `MixHallRelease.due` (the house holds the decks and the line is empty), and the release also gives back the hall claim (`DeckHooks.claimHall`), so DROP and the house's music rules return; the next take claims it again.
- **Events:** an event's `setList` made while handed waits for the release.

**The beat data.**
- The six hall tracks are analysed (the TestPlace2 band-log run, 0 lost batches) by `track_analysis.py`'s second output, `studio/club/client/HallTrackData.luau` (on main at 222eccee5). It sits beside `Show/`, not in it, because the saved show data hashes every `Show/*.luau`. The raw logs are kept outside the repo. It gives beats, phrases and the rms, bass, mid and high curves.
- Track lengths and BPMs aren't recorded yet. I've assumed 3 to 5 minutes and roughly 100 to 128 BPM.
- **Show data:** the hashed manifest covers `TrackData.luau` and the club's `Show/Transport.luau`, plus Kit reads of `Kit.Sound.Playlists` and `Party`, `.Eclipse` and `.Hanmadang`. This build touches none of them and no `Kit.ClubLife` key. HallTrackData is a new file and TrackData stays byte-identical. director-1 confirms the generator change (item 59).

**The judge.** It samples every 0.25 s, server side, and shows nothing while it runs.

**Deck level** comes from the state and the curves, with the EQ and filter folded in:
- each band's effective level is its curve × its EQ gain (linear) × the filter's pass at that band's centre (100 Hz, 1 kHz and 8 kHz);
- a low-pass passes (cutoff / centre)² above its cutoff and fully below it; a high-pass mirrors that;
- level = rms × (the effective band energy ÷ the plain band energy) × fader × crossfader gain.

A deck with all three bands killed, or its filter shut, is therefore silent.

Definitions from that level:
- **Audible:** level above 0.1.
- **A blend:** opens when the incoming deck becomes audible while the outgoing one is, and closes once the outgoing one has stayed inaudible for the hold (below).
- **A cut:** the incoming deck becomes audible within 1 s of the outgoing going silent, with no overlap; it is raised once that has held for the hold (below).
- **The hold:** a level change counts only once it has held for **1 s** (`Judge.HoldSeconds`). A blend closes once the outgoing deck has stayed inaudible, with the incoming audible, for the hold. A cut is raised once the incoming deck has stayed audible, and the outgoing inaudible, for the hold. A blend whose incoming deck falls back under audible for the hold is dropped with no rating. The louder deck changes once the new reading holds (at once from none). So one crossfade is one rating and one louder change, however the levels wobble around 0.1 on the way. The hold is in seconds, not beats, because a deck may have no tempo.
- **The louder deck** the server holds is published with the state. The panel's ON AIR and the hall lights read it, so they agree with the judge.

**What a blend is measured on:**
- **Tempo:** the effective BPMs (half or double allowed) within **0.5%**, under a tenth of a beat of drift over 16 beats.
- **Beats:** the phase gap between the grids, weighted by the quieter deck's level. The mean is within **25 ms** and the worst sample within 50 ms.
- **Phrase:** when the incoming deck becomes the louder one, both decks' positions within their phrases agree within **1 beat**. 16-beat units are accepted as well as 32, because the analysis's phrase grid may be noisy on lounge house.
- **Bass:** both decks' effective bass above 0.5 for no more than **4 beats** in all, which allows the swap.
- **Silence:** the summed level never under 0.1 for more than **1 s**.
- **Length:** an overlap of at least **16 beats**.

**The ratings:**
- **CLEAN:** every measure passes.
- **SMOOTH:** tempo within 1.5%, mean beat gap within 60 ms, no silence, at most one of phrase and bass missed, and at least 4 beats of overlap. A cut that lands within 60 ms of the outgoing grid's continuation, on a phrase line, with no gap over 1 s, is also SMOOTH, and never better.
- **ROUGH:** the rest.

## 4. Edge cases

1. **The DJ leaves or disconnects mid-blend.**
   - **With a guest:** the guest takes both decks.
   - **Without one:** the louder deck (with none, deck A while it plays, else deck B) becomes the house's. Its EQ, filter and loop go flat over 2 bars, and its channel and the crossfader come to it over 4 s. The other deck fades out in those 4 s. The blend is unrated, no SHIFT is paid, and the next DJ is called up. With an empty line, the house takes back at that track's end.
2. **Silence.** After **4 s** (`Silence.FillSeconds`) of summed level under 0.1, the house fills: the next shuffle track loads on the silent or stopped deck and plays on air at full.
   - **A silence the DJ made:** a PAUSE, or a CUE that stops a playing deck, of a deck the hall hears gives **30 s** (`Silence.PauseGraceSeconds`, one 16-bar phrase at the hall's tempo) before any fill. Silence the DJ didn't make (a track ending, an empty deck, a pause of a deck nobody hears) keeps the 4 s. An audible moment or a fill ends the grace.
   - **While the house holds the decks** (a turn that ends with no next DJ on the decks: LEAVE DECKS, a passed vote or staff removal, as in case 1 above): a held track that runs out is filled for the house. The fill becomes the held deck, belongs to nobody and isn't rated.
   - **During a turn:** it counts as one of the turn's songs, rated ROUGH, so silence can't stall a turn. A second fill in one turn ends the turn softly, with no cooldown.
   - **During a handover:** it belongs to nobody (section 1).
3. **AFK.** The 300 s idle rule (`WorkRules.idle`) stays.
   - Every accepted control stamps `jobAt`.
   - So does each tick in which a deck is on air and its owner stands within 12 studs of DJ_SPOT, so a DJ letting a long track breathe is never idled.
   - A DJ who walks off is ended by silence or by the idle rule.
4. **Party mode or an event.** The DJ keeps the decks. The track list marks the two party tracks PARTY while the event runs. A staff event never removes a DJ.
5. **Staff.**
   - Staff take the line like anyone and bypass the lock.
   - REMOVE DJ (STAFF panel or `/dj remove`) is a passed vote without the bar. REMOVE AND BAR adds the 15 minutes.
   - Hall skip, pick and pause are refused while a player DJs.
6. **A line holder leaves the hall.** Over **60 s** out drops them (item 70), with LEFT THE DJ LINE. Leaving the server drops them at once. A called-up player keeps their 45 s wherever they are.
7. **A vote while back to back.** It covers the pair (item 72): both are clocked out without SHIFT and both are barred. Neither of them votes.
8. **A vote and the turn's end.**
   - **Start:** a vote may start from the 2-minute mark until the handover begins (last song on air or the cap).
   - **Running:** a vote already running finishes. If it passes, it still forfeits SHIFT and bars the DJ.
   - **Failed:** a failed vote spends the turn's one vote.
9. **Spam and rate limits** (`DalbitShared.Limiter`):
   - transport: 8 presses a second per player;
   - LOAD: once per 2 s per deck;
   - continuous controls: sent at 10 Hz each, latest value wins, at most 30 messages a second per player;
   - JOIN and LEAVE: once per 3 s;
   - invites: once per 10 s, and two declines block that pair for the turn.

   Values are clamped, and a NaN or a wrong type is refused (`WorkArgs` style).
10. **A track ends with nothing cued.** If the other deck is audible, it simply carries the room. Otherwise it is case 2.

## 5. Ownership

**DalbitWork (mb1)** keeps:
- the lock (`WorkAccess.may`);
- shifts (`WorkShifts`), the uniform and StaffBus;
- the pay event (`ProfileRoles`);
- the idle rule.

**DeckHooks** stays the one seam, now both ways. Work.server registers:
- `seat(player, chip, retireNpc)`: books the shift without the WORK panel; a guest or an incoming DJ books without retiring a second NPC, so the one-name HALL DJ chip never reads FULL to them;
- `unseat(player, line, forfeit)`;
- `job(player)`;
- `active(player)`.

**Forfeit** is a new ClockOut argument that `ProfileShift` answers with `Why.Forfeit`.

**Retired:** the ECLIPSE chip, NEXT, SKIP, the pads, CROSSFADE, the DECKS panel and the DROP job in `FrontJobs`. Decks owns `Hype_<zone>` for the line chip's HYPE.

**DalbitMix:**
- **ReplicatedStorage, pure, each with offline tests:**
  - `MixConfig` and `MixNames`;
  - `DeckMath` (anchor, position, loops, SYNC, key-lock pitch);
  - `MixJudge` (levels, the measures, ratings and set words);
  - `LineRules` (the line, turns, the cap, handover, B2B, the vote and bars);
  - `MixLineDisc` (the DJ LINE disc's presence, pending ring and cards) and `MixLinePanel` (the DJ LINE panel's rows and what the server publishes for it);
  - `MixBeat` (moved here from mb2-mix's server copy): the one beat lookup over `ClubBeat` and HallTrackData, used by the server's judge and the client's meter and waveform alike.
- **Server:**
  - `Mix.server` (wiring);
  - `MixDecks` (authoritative state, requests, `HallMix`, hand and release, stepping the judge, JOB and bump through the seams, HYPE);
  - `MixLine` (the line, call-up, turns, B2B, the vote, staff remove, and hall presence), with `MixPresence` and `MixLineProbe.presence` for where each player is.
- **Client:**
  - `MixAudio` (chains and sync);
  - `MixPanel` (the mixer and inputs);
  - `MixWave` (waveform and meter);
  - `MixLineHud` (the line's cards and the vote).

**Hall presence.** A player is in the hall while their character stands in the hall's music zone, by the rule each client's `MusicRooms` hears the music by: the louder of the two floors, then the first zone on it whose `Room<i>` rects hold the player (the pure `RoomAt` in `ReplicatedStorage.DalbitSound`), else that floor's Rest zone. The hall is the main floor's Rest, so it takes in the lobby, the kitchen, core-side dining and the portal, and not the dining rooms or the east wing.
- `MixPresence` (server, pure) applies that rule inside the Building's box (the plate, from the dance pit to the deck's top), so a player above or below the Building (the Sky Garden, the street) is out.
- `MixLineProbe.presence` reads the Building's `MusicRooms` once and answers per venue zone, so ECLIPSE and HANMADANG plug in their own zone or test (item 148.4). Without `MusicRooms`, or for a zone it doesn't carry, every player counts as in, with one warning.
- Every tick `Mix.server` feeds it to `MixLine` (the 60 s drop, the SKIP DJ voters and the B2B guests) and publishes the DJ LINE disc's presence (item 159) as the Player attribute `Kit.DjLine.MusicAreaAttribute`: true while in a music area with a DJ line and off its decks (`MixLineDisc.shown`), nil otherwise.
- A player with no character is out.

`MusicRooms` (studio/build) moves onto `RoomAt` at its owner's next Build turn, under the merge rule.

**studio/sound:**
- `Playlists.hand` and `release`, and `Handed_<zone>`;
- `MusicSync` leaves a handed zone stopped;
- the staff verbs refuse while handed.

**NPC system:** the glass raise on `Hype_Dj`.

**From origin/mb2-mix.**
- **Kept:**
  - the `track_analysis.py` second output and `hallkeys.luau`;
  - `MixBeat`;
  - the Goals set-rated bus and its PLAY A GOOD SET goal;
  - the main-branch DeckHooks, `ProfileApi.bump`, `greatSets` and HEADLINER.
- **Dropped:**
  - `MixRules`' windows, taps, drops and crowd meter;
  - `MixSession`;
  - `MixClub`;
  - `MixHud*`;
  - the DecksHud `MixSlot`.

## 6. Open questions for the user

1. **Songs per turn. Recommended: 3.** Three rated blends make a set worth judging, and a turn runs roughly 10 to 15 minutes. Alternative: 2, which moves the line twice as fast (roughly 7 to 10 minutes) with sets of two blends.
2. **SHIFT for a turn.** Today SHIFT needs 15 minutes and 3 jobs, which a turn may never reach. **Recommended:** a completed turn (all its songs, not voted off, not left) pays SHIFT and saves a Dj shift, whatever the ratings: the songs are the work, and JOBs pay for the quality.
   - **3 songs:** a turn of about 12 minutes pays 50 + up to 15 = 65, about 325 MOON an hour before the play multiplier.
   - **2 songs:** about 8 minutes pays 50 + up to 10 = 60, about 450 an hour.
   - **A server's 15-minute shift:** 50 + 5 per job, so 260 an hour at the minimum 3 jobs and 400 at 10 jobs.
   - So 3 songs sits inside the existing roles' range, and 2 songs pays above it, another reason for 3.

   Alternatives: keep 15 minutes and 3 jobs, so most turns pay only JOBs; or require at least one good blend.
3. **B2B guests. Recommended:** only players who hold the DJ lock, or staff, since the guest earns JOBs. Alternative: anyone in the hall, earning nothing.
4. **PHONES (addition). Recommended:** include it, since it is how real DJs beatmatch. Alternative: item 61's list exactly.
