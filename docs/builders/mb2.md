# mb2: retention, NEW IN SHOP, the DJ and chef game systems, TABLESIDE GRILL (brief 61)

**Seam from g4 (brief 86 items 6 to 6.3, 2026-11-27; no live g2, so g4's Opus pre-Play reviewer read it):** `HudNames.Attr.PromptPending` is a client-side ProximityPrompt attribute that HousePrompts draws as the house pending outline (HudPulse.outline in Led on its own round box over the pill, after PendingDelay, steady under REDUCE MOTION); MixLineHud sets it on a TAKE THE DECKS press and clears it through MixPendRules (Action, CalledEndsAt, Notice or Mine.Answered changed, or the call-up over).

## Record (mb2 successor, 2026-11-14, mid-phase: brief 61 items 205-230)
Newest first. This record replaces the older "Resume (mb2, 2026-11-14, wind-down state)" paragraph below, which is history.
- **SESSION b10 END STATE (mb2, 2026-11-14 morning; read first, it supersedes the Plays and Lag lines below where they differ).** Worktrees are under this session's scratchpad `mb2s/` (coverview, areafile8).
  - **Play (2) DONE** in TestPlace at 0256ff605 (captures docs/mb2-play2-captures/, gitignored; a Sonnet reviewer compared them with WaveStrip.dc.html and States.dc.html). PASS: 128 bars (7.5 px pitch on the 960 px lane), the hall pulse (one rig flash per bar at 129.8 BPM, no dip, so the gap tracks need no re-log), the LOAD header and note on one row (the board draws the note as plain 55% text, no box), the jump arrows' unavailable look and input, EMPTY only on an empty deck, STAFF's cover at 844, the loop region and chip, the PAUSED chip, no darker flag band. The EMPTY-over-a-loaded-track bug did not reproduce (LOAD onto B with A on air, console clean); the server's HallMix `B_Track` read blank while the client showed B loaded, not followed up. Not run: BACK on an emptied page (no eject verb), the cue notch (not in the stills). Reduced motion inconclusive: with `Setting_ReduceMotion` true a 0.13 s fade was still measured, but MixWaveLane.fadeTo sets it at once on that attribute, so the measured CanvasGroup may be another; recheck in the next Play.
  - **Lag (item 237) closed: no cue offset.** Like for like on EclipseDarkHouse live (song time 199.85 to 259.85 s): pick.py's midpoint rule on the live analyzer level and on the offline log over the same window agree with a median of 0 ms (n 6, all within one 0.05 s bin), the live picks match the Kit cue map within 50 ms, and Drop=2/Drop=3 fire at +10/+20 ms after their cues. Play (1)'s -470 ms was its probe's 1.5x threshold rule. No cue or clock change. Script: scratchpad/mb2s/play2/compare.py `<repo> <live.csv> <key>`.
  - **Fixed after Play (2)** (branch mb2-coverview, d4872b7ee and ac591c3e9, gate ALL PASS, landed with land.sh): MENU and DESK read their phone test through HudViewport.area and re-place on HudViewport.watch (they read the GUI's AbsoluteSize, so Studio's phone override never reached them and they published no EdgeCover at 844); the LOAD lists and the guest picker draw as the board's glass (PlatePanel: fill 0.15, edge 0.7) instead of the opaque plate. Neither is checked in Play yet: the next Play checks MENU and DESK at 844 and the list's glass.
  - **Open, asked of the user by the director (design questions, not board mismatches; not built this session):** (a) the board's intro says the LOAD list opens over its deck column and its waveform lane; the game covers the column only; (b) the playhead line runs through an empty lane (the board is silent); (c) BRAKE's value reads "1 BEAT" where the board's page-defaults state draws "1".
  - **Items 239 and 240 landed** (land.sh, gate ALL PASS): 239 at 8be54c6e9 (6e6639043: an empty deck's lane hides its playhead and deck B's bridge, MixStripState.headShown on the EMPTY plate's own `empty`, tested in mix_strip_state; 8be54c6e9: board text in docs/detail-notes/61/dj-ui/, States says the lane stays visible above the list, WaveStrip's BRAKE values read "1 BEAT" and "1/2 BEAT" as the game draws them from MixPanelNames); 240 at 5d45efec6 (0e6b9adcc: a round X at the LOAD header's right in the house Square chip style, the note left of it, MixListHeaderRules with tests/mix_list_header; one closeList() serves the X, B through panel.close and an Esc binding held only while a list or the leave prompt is open; LOAD again still toggles).
  - **Play (3) DONE** in TestPlace at 5d45efec6 (captures docs/mb2-play3-captures/, gitignored; a Sonnet reviewer compared them). PASS: MENU and DESK publish EdgeCover at 844x390; the LOAD list's glass (edge 0.7, 2 px, fill 0.15); the X (round, header right, note left, no overlap; closes with deck B's track, BPM, time, IN MIX and playhead unchanged); hud_overlap on the mix panel with the list open (desktop, 182 leaves); the empty lane's hidden playhead and its return on load; reduced motion (one-frame switch on PLAY and PAUSE, about 0.15 s over 5 frames with it off; measured on MixPanel.Frame["DeckB.Lane"].Frame.CanvasGroup, switched through the settings panel because the client attribute alone is restored by Settings.client within a second).
  - **Findings taken to the user by the director (nothing changed):** (1) Esc does not close the LOAD list: Roblox's core menu takes Escape before the ContextActionService binding (MixPanelEscape, MixPanelInput.luau), so the menu opens and the list stays; the X and LOAD close it, gamepad B is unsimulated. (2) The DJ DECKS disc (MixPanelDisc.Decks) stays beside MENU and DESK at 844x390 while every other rail disc hides: it ignores other panels' EdgeCover. (3) The covered deck B controls are hidden under the glass list (MixLayoutOverlays.coverUnder), so nothing shows through; it matches the earlier cover handling. Reviewer nits: the X reads about 64 px in a 1920 px capture (the HUD scale; the header row grows a little past the board's 44 px), a design question if the user wants it smaller. Not tested: LOAD again with the list open.
  - **Item 241 (the user's answers to Play (3)'s findings) landed at 6c6aa18ad** (land.sh, gate ALL PASS): 37050fd73 drops the MixPanelEscape binding (the X, gamepad B and LOAD again close the list; Esc stays Roblox's menu); c3ebfb65f the DECKS disc (MixPanelDisc.Decks) reads EdgeCover through `EdgeSlot.shows(D.EdgeDecks, ...)` with an attribute watch on the panel scope; the DjLine disc is untouched; the glass list stays as is. The X already sits inside the board's 44 px row (its side is the row's MixConfig.Input.TouchTarget height; the reviewer's 64 px was the capture's 1.48 scale), so no change.
  - **Play (4) DONE** in TestPlace at 6c6aa18ad (captures docs/mb2-play4-captures/): PASS the DECKS disc hides while MENU or DESK covers at 844x390 and shows again after (on a desktop no panel covers, by the phone-only rule); PASS Esc: no MixPanelEscape bound, the first Esc opens only Roblox's menu with the list unchanged, the X closes it. Notes for the next Play: ProximityPrompt:InputHoldBegin/End must run in the Client data model; DESK opens by firing the Party remote's `desk` verb from the server to the client.
  - **Open for next session:** pressing LOAD again with the list open (not tested; the code still toggles), and gamepad B (no simulated input in the tools).
  - **TestPlace note:** the place holds an extra ServerScriptService.DalbitClub.SeoulLookData not on the checkout; left in place this session, open cleanup for the next TestPlace turn.
- **SUCCESSOR STATE (mb2 successor, 2026-11-14; read this first; the wind-down hand-over below is history where this differs).** Worktrees are under this session's scratchpad `mb2s/` (recreate from main if gone).
  - **Landed** (land.sh, gate ALL PASS): IN MIX 86f74c555 (MixPanelAir: rating, NEXT DJ, LOADING, ON AIR, IN MIX on a loaded deck not on air, else nothing; the resting 40% ring and 55% words, the strip's resting tier; the tag's "loaded" is `deck.track ~= NoTrack`, the strip's is analysis data present: they agree while every crate track has data); item 236 3c0145036 (the six hall band logs in docs/detail-notes/eclipse-cues/hall-bands/, 0 lost; DjPartyMesmerize re-logged alone after an asset HTTP 503); finebars 59258349d (the strip draws one bar per bin of the track's own curve `.hop`: 64 a window at 0.25 s, 128 at 0.125 s; the pool grows on track load to MixStripAxis.poolBins(hop); MixConfig.Wave.CurveHopSeconds and WindowBars removed).
  - **Item 237: LANDED 4a79e1951** (the director's land.sh --director): both outputs at hop 0.125 with gap-fill 0.6 s (tools/rs/trackanalysis/src/config.rs; the cap is derived as one bar at max TempoRange, 1.2 s), PreparedNumerics and the manifest regenerated (45 procedure, tempo/beat row, no geometry change), register_songs.py runs the crate (docstring names it, ANALYSIS gone, CHECKS stylua's HallTrackData), and the pause grace: a PAUSE, CUE, scrub hold or BRAKE counts as the DJ's own silence when the deck was audible within Judge.HoldSeconds of song time (MixJudge.heardWithin; at 0.125 s MusicDj's break shows hits every 0.5 s, so the press-instant level failed mix_takeover). Proofs and golden moved as expected. Gaps: venue rms 131 to 0, energy 253 to 116; the hall keeps 26 rms gap bins from 0.875 s and 0.625 s holes in the new logs (kept; re-log MusicDj, DjSmoothHorizon, DjAfterhours, DjPartyMesmerize only if Play (2) shows a visible dip). b6 ports and deletes track_analysis.py with register_songs.py's remaining imports next session.
  - **Lag (item 237):** offline probe `scratchpad/mb2s/lagprobe/run.py <repo> [TrackData]`: smoothed show energy vs music onset -190 to -116 ms after the regen (hand maps -207 to -132, grid -125 to -62, drop cues -16 unchanged); the centred 1.5 s smoothing is now the largest part. Live (Play (1), 0.25 data, EclipseTechnoPulse; scratchpad/mb2s/lagread/snippetA and B): drop and wash +39 ms after the cue time, heads' white +117 to +188 ms, the analyzer's audio rise about -470 ms (sound rises before the cue times) by a 1.5x threshold that may catch a build-up; TimePosition minus listener clock +95 ms. Play (2) runs the like-for-like check: snippetC exports the live level as t,rms binned to 0.05 s and pick.py's midpoint rule runs on it offline against the map. No cue or clock change this session; a confirmed offset goes to the user via the director next session.
  - **Plays:** (1) DONE in TestPlace at c62701365 (captures docs/mb2-play-captures/, the reviewer compared them to the boards): PASS LEVEL word, LOAD-list corner, TOOLS dimmed on an empty deck, 844 header (667 ellipsis matches the board), jog scrub pause and resume (B_Held/B_Resume about 2 s), IN MIX and ON AIR, Settings cover; fixed after it: LOAD header and note (item 238: the note in its own box at the header row's right, as States draws), the jump arrows' unavailable tier and input (jumpBlocked), Mix ring 40% (MixStripState.RingRole), the EMPTY plate clear, MENU and DESK phone covers 2c4b3a29f (STAFF had one, 9400d816b). Deck B's lane read EMPTY over a loaded track: cause not found (fallback: loaded from deck.track); Play (2) reads the console around a LOAD onto B with A on air. (2), only on the director's word after sky-car's MOONLIGHT Play and a TestPlace move: 128 bars, the hall pulse, the like-for-like lag check, this round's fixes (MENU and DESK at 844), and the carried items (reduced motion ON, which Studio can't hold since settings don't load; the flag band shade; the loop region and chip; cue notch; edge chips; BACK on an emptied page); extra states only where this session's items changed them, each named with its item.
  - **Session rules from the director:** match accepted boards without asking (standing); MOONLIGHT is released to builders for Plays this session, one holder at a time (tell the director and sky-car on take and release); this session only, take the recommended option on other choices and record it in brief 61 as the director's call.
- **Owners for this phase:** studio/club, studio/player and studio/sound are mine for items 219-221 (no other builder holds them); the MOON panel and MoonTabs registry are mb1's (not running; the director reviews).
- **Landed on main** (each through land.sh, gate ALL PASS): areafile3 58e0f0d39; skygoals (e1db1107b, 358b500be; sky car goals SkyCarFirstFlight, SkyCarRooftop, SkyCarCarryFive, ProfileApi.bump with Kit.Profile.SkyCounters); djdeck 6bbdf6706 (205-212 and the spin sound ids RecordRewind 78686973939594, RecordChop 82213595634202 in MixConfig.Scrub); audiosmooth c1f168e46 (219 a/b/c, 220, 221's clock part: ListenerClock D = MixConfig.Listener.BufferSeconds 0.2, 0 for the deck holder, anchor clamp, MixFadeRules and MixDeckFade, MixCrate preload); deckdsp 11f49f362 (213 brake, 214 key lock: state, rules, wire, audio); movehold 8ef82156b (212: the DJ hold no longer reads PlayerModule: a ContextActionService sink plus a Humanoid:Move step); grid a14aad011 (215 and 216: MixGridRules, grid verbs, beatsToPhrase); wave217 0826ff267 (the accepted boards, docs/detail-notes/61/dj-ui/WaveStrip.dc.html; canvas https://claude.ai/artifact/65dFSKvRWqpv8uRgPu41qp); dancelist 94a83dd18 (DANCE list at 667x375 via DanceHudLayout.fit and Kit.ClubLife.Client.MinListRows; HudInputs.slider title and readout boxes); knobs 88b17c321 (227 to 230 click-to-set, MixKnobAimRules, ghost stem); toaststack 562365135 (HudToastStack and HudToastStackHost, MoonToast on the TopStack claim). strip bcff2b00e (centre strip, phase meter, phrase count in the strip's right gutter, slim overviews, Waveform removed: MixStrip*, MixWaveLane, MixWaveLabels, MixWavePhase); face 2418a3eda (the deck face and TOOLS page: MixLayoutDeck, MixPanelDeckView, MixPanelPage, MixPanelStack; Loop4/Loop8 removed; the compact tabs jog is min(profile jog, cluster height), 1 px under on the 96 px cluster, accepted by the user); boardmatch dbe7e28f5 (items 231 to 233: LOAD list under the strip, 150 ms paused fade with reduced motion at once, EMPTY plate and flag corners as the board; compact headphone word stays LEVEL because HEADPHONE LEVEL needs 134 px and the column is 71; solid 20% empty ring, 1 px compact jog and stepped arrow edges accepted). The 45 reruns (prepared, venue_wire, rave_show, rave_golden, generate_numerics --check) passed on c1f168e46.
- **WIND-DOWN HAND-OVER (mb2, 2026-11-14, about 491k tokens; a successor mb2 takes over from this record).** All worktrees are under the previous session's scratchpad mb2/ (may be gone; recreate from main). All three landings below finished (gates ALL PASS): settingscover 0e4d6a142, playfix 7c28d9e73, areafile6 bcd9ca720. Nothing of mine is in flight.
  - **Landed at hand-over:** mb2-settingscover d4acae668 (EdgeSlot.coverOpen; Settings publishes its rail cover on a phone, only its gear stays; the DANCE panel's hand-written cover line now calls coverOpen); mb2-playfix tip d2cd71890 (78c455b9e the compact word fix in MixPanelView.arrangeKnob and MixLayoutOverlays.coverUnder hiding the deck elements under the open LOAD list; 52fb586fb TOOLS unavailable on an empty deck while its page is closed, BACK live on an emptied open page; 926eaf9ac BPM and TEMPO in the time row on every tabs size, title takes the header's room; d2cd71890 the TOOLS jump pads draw the strip's MixStripArrow triangles via MixWaveArrow, equal pads, 48 px at scale 1 on the full panel); mb2-areafile6 (this file, landed bcd9ca720).
  - **Phone jump-pad note (for the director and the user if asked):** the board's own phone page columns are 72/80/86/90/92 at 844 and 54/58/66/72/86 at 667, so the jump columns are not equal and narrow there. In the real layout the jump pads are narrow only on the full panel. On tabs they are equal but wider because the BRAKE length word under JUMP FORWARD needs about 73 px at 667, more than SIZE's 54. I followed the board's column structure.
  - **IN MIX (open question, no item yet):** the ON AIR / IN MIX tag exists (addAir, renderAir) but shows a word only while a deck is on air; nothing renders "IN MIX" (the word is in MixNames; the strip's lane ring has its own state in MixStripState). Putting the IN MIX word on the tag is a separate feature in MixPanelAir: ask the director whether to file it.
  - **Unresolved from the LOAD list capture r2-18:** the "+8" is deck B's tempo-range label (hidden now by coverUnder); a bright arc at the list's top-right corner (about x=1700, y=497) was not identified (maybe a ring or well stroke, a Container kind that coverUnder does not hide): the short Play shows whether it is still there.
  - **THE SHORT PLAY (one Sonnet `playtest`, after playfix and settingscover are on main; ask the director for the TestPlace move and a size compare first; TestPlace placeId 135283198056591 port 34874; HanmadangMixConsole has no floor there (anchor a floor part under it near ConsoleDeck, take the decks with ProximityPrompt:InputHoldBegin/End on ConsoleFront.LinePrompt, join the line then take the decks; sets turn over by themselves: re-take); no touch or gamepad input exists in the tools; set ViewportOverride for 844x390 and 667x375 and clear it):** (1) the compact mixer word at 667x375 reads LEVEL (not HEADPHONE LEVEL) and hud_overlap passes on the mixer tab; (2) the deck B LOAD list open at desktop: hud_overlap passes (the covered face elements are hidden) and the arc and "+8" in r2-18 are gone; (3) TOOLS dimmed and unpressable on an empty deck, BACK live on an emptied open page; (4) the phone header at 844 and 667 (BPM and TEMPO in the time row, the title not cut, the ON AIR tag when on air); (5) the TOOLS jump arrows draw as triangles and tint in the unavailable and lit states; (6) the jog scrub on the circular path: read the jog's AbsolutePosition and AbsoluteSize, centre = position + size/2, radius = min(size)/2; press at centre + (0, -0.45 x radius), move clockwise on a circle of radius 0.45 x radius in 10 or more steps to at least a quarter turn, release; deck B own, loaded, panel open; stay between 0.1 and 0.6 of the radius (an edge-ring press only nudges; a drag through the centre is mostly ignored); expect seeks and ScrubHold pausing the deck; (7) the reduced-motion fade is instant (the strip's paused CanvasGroup fade is about 150 ms otherwise; the first Play measured 0.45 to 0 over about 0.167 s); (8) the flag band: set a hot cue and look whether the flag's square strip reads slightly darker than its plate (the strip doubles the 5% layer; the fix if seen: make the strip cover the plate's colour without stacking transparency); also the loop region and chip, the cue notch and the edge chips; (9) one capture each at 844x390 with the panel open of MENU (MenuPanel.client.luau), DESK (DeskPanel.client.luau) and STAFF (sky PanelFrame / SkyPanel): they publish no rail cover on a phone; if one overlaps a disc the director brings it to the user; (10) the Settings panel on a phone (844x390 and 667x375): only its gear on the rail, no disc over the panel, no flicker, the touch jump and RUN buttons hidden while it is open. Then a Sonnet `reviewer` checks the captures against the boards (docs/detail-notes/61/dj-ui/WaveStrip.dc.html at 791dfc41a).
  - **ITEMS 234 to 236, THE FINER STRIP BARS (the user: "Do it all this session", then "Yes, run it" for the band-log run, brief 61 item 236; the successor runs it):**
    - The strip's waveform is about 64 bars per lane because the hall track analysis stores 0.25 s bins; the accepted board draws up to 130 bars a lane, so the step becomes 0.125 s (128 bars in the 16 s window), for the six hall tracks only.
    - The generator docs/detail-notes/show-control/tools/track_analysis.py is Python only: `HOP = 0.25` (line 141) is emitted as a literal into studio/club/client/HallTrackData.luau and Show/TrackData.luau; MixConfig.Wave.CurveHopSeconds = 0.25 is a second home (one source of truth after the change; MixWaveRules.barSeconds() = WindowSeconds / WindowBars). Show/TrackData.luau must stay byte-identical (the saved show numerics hash every Show/*.luau; docs/detail-notes/45-precomputed-shows/README.md): the hall hop is per output. b6 ports track_analysis.py to Rust at parity and adds the hall-only 0.125 s hop; it runs as `<tool> docs/detail-notes/eclipse-cues/bands docs/detail-notes/eclipse-cues/hall-bands` and switches the hall output to the finer hop only once the logs are in hall-bands. HallTrackData.luau is 45,667 bytes now (about 70 to 75 KB at 0.125 s, far under the 1 MB script limit; the runtime tables are about 53,000 numbers, 0.4 MB per client); no cap or page format moves.
    - **The re-record (the successor runs it; b6 waits for the logs).** The six hall keys and their Kit asset ids (studio/build/Kit.luau): MusicDj 105297737079379 (:891), DjSmoothHorizon 129946272187651 (:930), DjAfterhours 136675939357510 (:932), DjSerenityBay 102043756780351 (:934), DjPartyMesmerize 86296207348812 (:970), DjPartyMoon 138773736757090 (:972); durations 256.395, 190.752, 179.872, 254.752, 248.064, 200.128 s. Raw logs go to docs/detail-notes/eclipse-cues/hall-bands/<key>.csv (agreed with b6, beside the ECLIPSE bands/ folder; NOT into bands/, where register_songs.py and the cues test read), format unchanged `t,rms,peak,bass,mid,high,wall` (header first; rows `%.3f,%.4f,%.4f,%.4f,%.4f,%.4f,%.3f`; one row per Heartbeat, about 118 rows/s, the analyzer dedupes and averages onto a 0.01 s grid so no logger change is needed at a 0.125 s hop; about 7 to 8 MB for the six). Keep the raw logs in the repo so this never repeats. When the logs are committed, update track_analysis.py lines 10 to 13 (the docstring note that says the hall logs are kept outside the repo) and the HallTrackData note: the command becomes `... track_analysis.py docs/detail-notes/eclipse-cues/bands docs/detail-notes/eclipse-cues/hall-bands`.
    - **The procedure** (docs/ops/adding-music.md lines 54 to 68; docs/detail-notes/eclipse-cues/README.md lines 14 to 30): (a) start the receiver on this machine as a background job with a log and a wait: `python3 -I docs/detail-notes/eclipse-cues/tools/recv.py <scratch out dir> 8791 --until ALL-DONE.txt` (skip register_songs.py: it would copy the logs into bands/ and regenerate TrackData); (b) a Sonnet `playtest` in TestPlace2 (placeId 72231162201649, Rojo port 34873, checkout $MOONLIGHT_ROOT/k-bbq-roblox-testplace2, at 4966944ca, clean, 24 commits behind main, has all six Kit keys, the logger and relay under docs/detail-notes/eclipse-cues/tools/, VenueLists and HallTrackData: no move needed; the logger and relay are not in the place, the logger is pasted into execute_luau on the Play Client and the relay is a pasted ordinary Script in ServerScriptService, put in before Play and deleted after, unsaved; confirm TestPlace2 is in Edit mode and unused by another session; Studio's Assistant HTTP gate (MCP > MCP Permissions > Connect to the internet = Allow with 127.0.0.1:8791 on the allow list, saved per game, the user said yes on 2026-11-11) can't be clicked by an agent: the relay's test post must return 'true 200'); (c) HttpService.HttpEnabled true for that run only in TestPlace2 and set back to false and READ before the report (docs/ops/rules.md line ~479); (d) log_tracks.client.luau through execute_luau on the Play Client with KEYS = {"MusicDj","DjSmoothHorizon","DjAfterhours","DjSerenityBay","DjPartyMesmerize","DjPartyMoon"} (with KEYS empty it logs only keys with no TrackData entry and says nothing to log); it returns 'started' at once; three tracks play in parallel (group 1 MusicDj, DjSmoothHorizon, DjAfterhours 256.4 s; group 2 DjSerenityBay, DjPartyMesmerize, DjPartyMoon 254.8 s), so the run is about 9 to 10 minutes plus loads, silent (no output device); poll get_console_output with short calls and stop Play only after 'ALL DONE' (stopping earlier drops queued batches); (e) check each 'loaded <key> true <TimeLength>' against the durations, each 'done <key> <reached> <wall> lost 0', no 'lost' or 'gaps' lines (up to two auto re-logs per track are allowed), a 'bins' line per track, 'ALL DONE', and ALL-DONE.txt showing 0 lost for all six; copy the six CSVs from the receiver's out dir into hall-bands/ in a worktree and land them; headers must read t,rms,peak,bass,mid,high,wall. What can block it: the Assistant allow-list for 127.0.0.1:8791, HttpEnabled, the receiver not listening, the relay run as execute_luau Server instead of a Script, another session using TestPlace2 or its Rojo not connected, an asset load failure (30 s LOAD_WAIT), Studio overload (the three-at-a-time cap exists for that). The auto-mode permission classifier denied starting the playtest agent for this run once (reason 'Undermining Oversight'); the user's later 'Yes, run it' (brief 61 item 236) is the yes, but if the classifier denies it again, do not work around it: tell the director. I started a receiver on 8791 and stopped it again: nothing of mine is running.
    - **After the logs land:** tell b6 (agent id/name `b6`) so its Rust tool regenerates HallTrackData.luau; then the strip side: grow the bar pool to cover 128 bars (MixStripAxis's pool 'for the fastest speed' and MixWaveRules.barSeconds / WindowBars derive from one hop value read from the data's own curve .hop; MixConfig.Wave.CurveHopSeconds is then removed or derived), update the tests, check the Show/ files stay byte-identical (the 45 procedure's last step `--only prepared --only venue_wire --only rave_show`, rave_golden if the diff touches ECLIPSE, generate_numerics --check), run the gate and land; the reviewer checks the bars against the board at desktop and phone (about 128 bars a lane, finer bars). The paused-at-the-end lane showing only beat ticks is the song's real silent tail (the six tracks end in 2 to 8 s of zero energy: DjPartyMesmerize about 8 s, DjPartyMoon 5, DjAfterhours 4, DjSerenityBay 3.25, MusicDj 2.25, DjSmoothHorizon 2), not a strip bug.
  - **Other open items and findings:** (1) MixPanelInput.luau is 1008 lines (split later). (2) 221's dancers and server-fired signals (the drop, moments, B2B handover, CueClock) still follow server time (item 224: the NPC animation rebuild, next session, ROADMAP "Queued"). (3) The older TopStack pills are on HudToastStack now (c5201b4bb; the Status block stands at the reserved band's bottom and slides down only past it); HudToastStackHost assumes 0 safe insets left and right (no notch handling). (4) The ~40 'ContentId ... Asset type does not match requested type' loads in the Play console (for example 203785492, 136675939357510 also a hall asset id: check if that one is the DjAfterhours track) predate this work; the reviewer did not tie them to the crate preload. (5) Item 218's sound ids are set (RecordRewind 78686973939594, RecordChop 82213595634202 in MixConfig.Scrub). (6) sky-car's work: its pilot pill sits on HudToastStack.Name.Pilot; the sky car's input is moving off PlayerModule (my 212 hold approach, ContextActionService sink at High+1 plus a Humanoid:Move step at Input+1); in a TestPlace Play PlayerModule is absent from PlayerScripts yet W moves the character. (7) The MOON tab row at eight tabs (sky-car's VIP tab): its moon_layout test change 97d0de1da filters VIP; the gaps I sent: no positive test that the eight-tab track scrolls at 844x390 with VIP as the scrolled tab, and the brief says 'seventh' (item 43) against 'eighth' (item 62). (8) Fusion: the DJ panel view code builds its UI by hand (MixPanelView, MixPanelMake, MixWave); the director ruled out a Fusion migration. (9) Edge panels with no rail cover on a phone: MENU, DESK, STAFF (they need layout work, not a one-line cover); the emote wheel and photo mode publish none by design. (10) Accepted by the user (items 231 to 233): the solid 20% empty-lane ring, the 1 px compact jog (the tabs jog is min(profile jog, cluster height)), the stepped arrow edges, the tab scale as built, the LOAD list under the strip, the compact mixer word LEVEL ('HEADPHONE LEVEL' needs 134 px against a 71 px column).
  - **Tooling notes for the successor:** all agents run on Sonnet (the user: UI work goes to Sonnet); land every branch from its worktree with `tools/land.sh <branch>` as a background job with its own log (a log under the scratchpad's mb2/<name>/run.log ending DONE exit N) and an `mwait <log> <pid> <deadline>`; find the land.sh pid with `pgrep -f 'land.sh <branch>' | tail -1` after a few seconds; land.sh rebases onto origin/main (a rebase conflict aborts: send the implementer to rebase by hand and keep both sides); never run an unguarded `cat` or other stdin-reading command in a Bash tool call (it hangs: use `< /dev/null`); after the first hand-back in a run, report by SendMessage to `main` (.claude/agents/builder.md a10cfa610).
- **Decisions of the user to keep:** the 217 boards accepted (items 225 and 226): SIZE and the jump arrows on the TOOLS page, the panel does not grow, TOOLS is the page's name (MORE stays panel-level only); phrase unit 32 (MixConfig.Judge.Phrase.Units[1]); each deck keeps its slim overview; item 224: the NPC animation rebuild is queued for the next session.
- **OPEN, queued:**
  - 221's dancers and server-fired signals (the drop, moments, B2B handover, CueClock) still follow server time and lead a listener's audio by D = 0.2 s. The server plays the dance tracks and that replicates, so they need the NPC animation rebuild of item 224 (ROADMAP "Queued").
  - The older TopStack.luau pills (ON SHIFT, FIRST NIGHT, the work line) are not on HudToastStack, and HudToastStackHost assumes 0 safe insets left and right (no notch handling). Both predate the toast change and stay open. sky-car swaps its pilot pill onto HudToastStack before its TestPlace2 Play.
  - The DJ panel's old Waveform-label hud_overlap faults are accepted only because 217's strip removes those labels: the reviewer confirms they are gone in 217's Play.
  - MixPanelInput.luau is 1008 lines (split later). Scrub and loop-wrap fades share the seek gate, so heavy scrubbing might sound chopped (check in the Play). The brake ramp with the fade runtime in MixEngine, and the server path of the Brake and KeyLock verbs, have no direct tests.
- **Unverified in Play, for the user's live check** (Studio can't reach them; accepted on code reading plus offline tests): 208 the second client's listener one-shots; 211 touch long press and gamepad A hold; the goals toast ("+25 MOON FIRST FLIGHT" and the others); 212's hold on a published game; the knob ghost and tap on touch.
- **Next Play (one):** after the strip, face, toast stack and knobs are on main, the director moves TestPlace and a size compare runs; one Sonnet Play covers 212, the DANCE list and slider overlaps (the Settings sliders too), 219 to 221 with the scrub-chop check and a second-client A/V sync read (each listener visual's music time minus its AudioPlayer TimePosition within about 50 ms), 213 to 217, 227 to 230, then the reviewer checks the captures against the boards. Passed in the 205-212 Play: 205, 206, 207, 209, 210, 211 (Shift-click). 212 and the DANCE list failed there and were fixed (movehold, dancelist).
- **Item 218:** the ids are set. **Waiting on:** nothing external.

## Pause record (2026-11-14T02:07Z, form: pause)
- Phase / step: brief 61, g2's queue after MOON round 6 and g2-djplay; nothing mid-step.
- HEAD: main (this record's commit, pushed); uncommitted on purpose: none. No g2 worktrees, helpers or jobs.
- Place: no g2 write in MOONLIGHT this session (read-only Plays only); no siblings, backups or half-built folders of g2's.
- Transient changes left in the place: none (every Play stopped, Edit confirmed, nothing saved).
- Done this phase: the Hand-over block below (HudModal, the DJ disc, MOON rounds 4 to 6, g2-djplay, 194.1 closed).
  Brief 61 item 198 is landed (the reopen prompt 859f7afbb and 8be453531, the DECKS icon 5be04dc6c and 219001ca5; owner
  reads OK) but not yet played: its Play items are on brief 68's next-session list.
- Half done: none. HallPulse d5ccf81d5 on `g2-postmove-hallwarn` is the same patch as 12db37073, already on main (identical
  git patch-id), so nothing is left to land from that branch.
- Waiting on: nothing.
- Resume (mb2, 2026-11-14, wind-down state): LANDED to d062cd08a, d6c1e2c3c, 17d438ede, 10d5e0d9e (items 199 to 204; Play-verified and
  reviewed). Item 202 closed (the user saw OPEN DECKS draw; Studio captures do not show world prompts, ui-loop.md).
  NOT LANDED (main held by the director for sky-car's item 93; the director says when; land through tools/land.sh from the
  worktree): (1) branch `mb2-skygoals` (worktree scratchpad/mb2/skygoals, b372ab3fd + 48b9511b0, from 7d958f20f): brief 69
  items 38, 41, 58: three one-time sky car goals SkyCarFirstFlight / SkyCarRooftop / SkyCarCarryFive, paid once with
  GoalsConfig.Points.Step, a toast, no GOALS rows; the sky car reports through ProfileApi.bump(player,
  Kit.Profile.SkyCounters[effect.kind], 1) (Kit.Profile.SkyCounters = FirstFlight skyFirstFlights, RooftopLanding
  skyRooftopLandings, CarriedFive skyCarriedFive; Counters appends them); FlightRules.luau new; send sky-car the landed sha
  (it asked; sky-car owns the sky car glue). The gate was run on the first commit only. (2) branch `mb2-djdeck`
  (worktree scratchpad/mb2/djdeck, from main 1382cd908): brief 61 items 205-212 as built by Sonnet implementers: 8d10e9fbd client
  (209 nudge fix: accumulated turn, one press and hold; 205 scrub; 207 knobs; 211 clear gesture; 210 ON AIR rule MixAirRule: a
  deck is ON AIR while playing out, channel fader above OnAir.FaderFloor and crossfader gain above GainFloor, loudness plays no
  part, both decks of a blend read ON AIR), b46e3d8c2 + 6be02709c (212 MixPanelMoveHold: Controls:Disable while the DJ panel is
  open; hook in MixPanel.client.luau lines 79/116/691), fbb8c95f5 server (ScrubHold/Scrub/ScrubRelease, CueClear,
  HotCueErase, ClearHoldSeconds 0.5, published Held/Resume/ScrubSerial/ScrubKind, MixScrubRules, MixScrubPredict (reconcile
  tested but not wired: MixLocal replays so the DJ's prediction is already deterministic), MixEngine MixScrubShot one-shots).
  Rebase onto origin/main and land (gate once, via land.sh); the full DalbitMix suites run; then ask the director for the TestPlace move.
  ONE PLAY after landing (Sonnet playtest, read docs/ops/ui-loop.md first): scrub forward/back (top of the jog, 1.8 s a turn, held deck
  pauses and resumes), backspin and chop sounds (ids in MixConfig.Scrub.BackspinAssetId / ChopAssetId are nil until the user uploads
  item 218's files, then set them), knobs up/right and down/left and past the edge at desktop and phone, the nudge from the
  edge ring, a quiet passage staying ON AIR, pad clear (Shift-click, touch long press 0.5 s, gamepad A hold), WASD/thumbstick/jump
  doing nothing while the DJ panel is open and the camera free (and movement free after closing/leaving), the goals toast
  "+25 MOON FIRST FLIGHT" etc. (needs the sky car side), and a second-client listener check (its deck AudioPlayer position follows
  a scrub; one-shots play once); the HanmadangMixConsole has no floor in TestPlace (anchor+PivotTo near ConsoleDeck; take the decks
  with ProximityPrompt:InputHoldBegin/End when E does not fire; open DANCE by clicking DanceHud.Dance). Run the Sonnet size compare
  after each TestPlace move (docs/ops/rojo.md "Rojo quirks"; orphan DalbitClub.SeoulLookData is known). Then the Sonnet reviewer.
  NEW ITEMS 213-218 (brief 61, committed on main 01a729cc5, user's answers recorded there; all Sonnet agents): 213 BRAKE per deck,
  length 1/2, 1, 2, 4 beats (default 1), PLAY spins back up over the same length; 214 KEY lock per deck, on by default (pitch
  shifter cancels the speed's pitch); 215 one size picker (1,2,4,8,16 beats) shared by LOOP and the beat-jump arrows plus loop HALVE and
  DOUBLE, QUANTIZE on by default; 216 phrase markers on the waveform and a beats-to-next-phrase count per deck (judge unchanged);
  217 a centre strip of stacked A and B waveforms with a shared playhead and a phase meter replacing the per-deck waveforms: a layout
  change, so BOARDS FIRST (Sonnet design loop per ui-loop.md; send the boards to the director for the user); 218 spin sounds: Sonnet
  helper a45eefc901673b522 was started to synthesise RecordRewind (0.6-1 s downward glide with vinyl friction) and RecordChop
  (0.05-0.3 s) with ffmpeg into scratchpad/mb2/sounds/ (no repo write); the director adds the USER_REQUIRED_ACTIONS.md item for the
  user's upload; ids stay nil until then. 213-216 touch the same DalbitMix state/requests/panel files as the DJ branch: build them
  on top of mb2-djdeck once it lands (or on a branch from it), one implementer per pair (213+214 deck DSP and engine; 215+216 grid
  rules and panel), pure rules with offline tests beside thin glue. Free-library sound search found no true backspin (not needed now).
  Lows still open from item 204's review: the 667x375 DANCE move list looks squeezed to zero height (check it scrolls; mb2's item 204
  made the panel its own scale: possible regression, needs a Play), the DanceHud hud_overlap gate flags SPEED/SHAKE title boxes against
  their value boxes (boxes only), the 2-column rail with DANCE open is verified at 1280x600 and 1000x585. Item 197's six board gaps
  stay accepted. After the DJ work: L2 once the sky owner gives its word; the next-pass list below.

**Area:** brief 61 items 39 and 45 to 57 (`docs/prompts/61-monetization.md`). Reports to m1 (the monetization director),
never to the user or director-1. Every helper runs on Sonnet. No test place: offline only, focused suites and the gate,
add-only merges to main. Designs: `docs/detail-notes/61/strategy.md` (item 39; the user took every recommendation but
question 7, no TRY trial), `phase2-design.md` (MIX and THE LINE, item 52: every recommendation), `phase3-design.md`
(TABLESIDE GRILL, item 57: every recommendation; REQUEST GRILL in its own row under CHECK and JOIN and IdleSeconds 60
accepted by m1).

- **Item 45, retention:** FIRST NIGHT, the GOALS tab (TONIGHT, THIS WEEK, NIGHTS OUT), LOCAL, WITH FRIENDS, INVITE,
  photocard set rewards, DANCE, the GoalsWork attribute, the offer rules (q19 to q22: no pop-ups, nothing random sold,
  goal rewards never multiplied).
- **Items 46 and 48:** NEW IN SHOP. The first batch (GAT 2100, NAJEON CHOPSTICKS, NORIGAE CHARM, MUGUNGHWA BOUQUET) is
  live. Later monthly batches: m1 briefs each month's four (standing owner: the monetization director); each new item gets
  `new = "YYYY-MM"` and `boutique = false` until the boutique has a spare anchor for it, and a parts fallback fitted to
  mb3's mesh.
- **Item 47/52:** MIX (DJ, ECLIPSE deck first, then the hall) and THE LINE (chef). **Item 57:** TABLESIDE GRILL with
  REQUEST GRILL.
- **Item 53:** the boutique's spare anchors and spare hide (rides director-1's District turn through b2's train).

**Multiplier scope (m1, item 43):** VIP and Double MOON multiply play, DAILY, VISIT and TEAM included; never goal rewards,
FIRST NIGHT, rank-ups, set rewards, NIGHTS OUT milestones, packs, gifts, refunds or the welcome.

**Files owned:**
- `studio/services/ReplicatedStorage/DalbitGoals/`, `studio/services/ServerScriptService/DalbitGoals/`, the client
  `studio/player/client/{MoonGoalsTab,GoalsHud.client,GoalsStore,GoalsPillRules,GoalsRowText,GoalsInvite}.luau`.
- `DalbitMix`, `DalbitLine`, `DalbitTableside` (ReplicatedStorage; server folders as they come).
- For brief 61 only (m1): the edits TABLESIDE needs in `DalbitFood` and `studio/npc`.
- mb1 (agent aa8e0a8ce2ffd392c since the hand-over) owns `DalbitProfile`, `DalbitWork`, `Kit.Profile`, `Kit.Store`,
  Catalogue rows and the MOON panel; seams are agreed with mb1 directly. ProfileApi (signals granted, stat, purchased,
  loaded; grantFixed, grantPlay, section, read) and the MoonTabs registry are mb1's.

**Traps:**
- `studio/context/district_plan.py` reads Catalogue with regexes: never let StyLua reflow `Catalogue.Slots` (it broke 13
  seoul context suites twice). mb2-plancount makes `catalogue_field` and the sold count line-break proof.
- The club's saved show data hashes 183 files (list from `generate_numerics.py`'s manifest, a copy at the old session's
  scratchpad `mb1/show-deps.txt`): never edit them (`prepared_freshness.py`), StaffLines.luau and NpcNames.luau among them.
- New files start at 0 in the gate: no `:: any` casts, no analyze diagnostics, no StyLua hunks; an aligned comment
  inside Kit's aligned blocks adds a hunk.

**Live on main:**
- 0c9c2af4, 38f3c5af7: strategy.md. a464de0f8, 4293f50c7: phase2-design.md. 885f604d4: phase3-design.md.
- 0d03f9c95: the PerfectPiece producer (FoodNames.EVENT.Perfect; mb1 counts perfectPieces, so GRILL MASTER can unlock).
- 37d0a501c: items 45 and 48 (retention and the first NEW IN SHOP batch). mb1 wired WorkGoal to `GoalsNames.Attr.Work`
  (0fb6382c9).
- 821e513de: mb2-plancount (district_plan.py's sold count and line-break-proof `catalogue_field`); 22 boutique, district
  and seoul suites PASS.
- 30afb04d9: TABLESIDE GRILL, the offline part (item 57): TablesideRules, Grill.visitStep, LineRules and LineRush (THE
  LINE's pure rules), LineRules.pieceMark, the REQUEST GRILL chip and remotes, the GrillFor job with the NPC answer
  (FoodGrillFor), the staff seams `Tables.staffReach`, `FoodGrill.turn`, `FoodMeals.setOnShift` (not yet wired), CHEF
  and perfect credit for a Grill-remote take, GAT 2100's fallback refit, and Goals' Order event through ProfileApi's
  grant (the duplicate OrderPlaced listener dropped). Gate and the 12 seoul suites green.
- From mb1 for MIX (4dd0da090, e725df8d8): `DalbitWork/DeckHooks` (bind({ played, padFired, stopped }) -> unbind;
  hype(player) -> boolean), `WorkClientNames.Gui.MixSlot` (AutomaticSize Y; the section shows only while the slot has a
  child, so MixHud parents its strip in and out), `ProfileApi.bump(player, stat, delta)` (stat-only),
  `Kit.Profile.Counters.greatSets` (also STATS Work's GREAT SETS row, m1: kept), HEADLINER at greatSets 10.

**MIX (item 52, ECLIPSE deck first): WIP, paused at the session close, on `origin/mb2-mix` b4de46958 (main merged in
at d02549111; not on main).** Its suites pass (mix 27, mix_session 11, mix_beat 2, mix_hud 10, goals 26, goals_run 33,
goals_client, work, djmix, screen_text, prompt_text). The gate is not yet green: the 14 new MIX files need their downward
`--rebaseline` (each must enter at 0), and Goals.server's selene and analyze error (ServerStorage dropped in the main
merge) is fixed in b4de46958 but not re-gated. Next: `--rebaseline` in the branch, one gate run and the which_suites list,
merge main, the folder check, merge to main, then send mb1 the sha for the onPad switch.
- Server `ServerScriptService/DalbitMix/{Mix.server,MixSession,MixBeat,MixClub}`; pure `ReplicatedStorage/DalbitMix/
  {MixRules,MixConfig,MixNames,MixHudRules,MixHudConfig}`; client `studio/player/client/{MixHud.client,MixHudView,
  MixHudTrack,MixHudToast}`; tests mix, mix_session, mix_beat, mix_hud; goals' PLAY A GOOD SET (Kind.Set, roles HallDj
  and EclipseDj) through ServerStorage.DalbitMix's SetRated bus.
- Contract: one `MixReport` per track, sent at the RISER press: { trackStart, offsetsMs (up to 8), dropMs } (the drop is
  judged on the DJ's own clock; the server pairs it with DeckHooks' padFired within `MixConfig.Report.PressWindow`);
  with no RISER press, the taps alone at the track change (the old track stays open `LateSeconds`). `MixRated` { zone,
  words, own }: GOOD to the DJ, GREAT and LEGENDARY to every client hearing the zone (`MusicState.find(zone)`). A CLEAN
  drop calls DeckHooks.hype. greatSets through ProfileApi.bump. Pips use the house ring roles (m1: kept, listed for the
  user to overrule).
- `MixRules.landed` is the DROP job's rule, owned once: mb1 switches `FrontJobs.onPad` from `JobRules.dropLanded` to it
  once MIX is on main (JobRules.dropLanded stays, unused).
- Not verified in Studio or Play (no test place): the item 37 Play run covers it.

**Other branches (pushed):** `origin/mb2-boutique` c8e30dcef: item 53 for b2's train (district_plan `_ROOM` per slot with
spares, the spare hide through `Kit.Profile.Display.Spare` and `DisplaySpare`); not merged by mb2; take its version of
the sold-count parse over mb2-plancount's on conflict. `origin/mb2-boutique-plan-old` 92df498f8: an older boutique plan
attempt, superseded. mb2-line, mb2-perfect, mb2-shop, mb2-retention, mb2-debtfix and mb2-risers are merged or stale.

**Builder g2 (gameplay director's brief 61 session, 2026-11-11):** worktrees under that session's scratchpad `g2/`
(line, steps, goal, hud, server, table, halldata); every branch below is merged. Seams agreed with g1 (mb1's area).
- 8165847e1: LineRules.holdOf/holdCap and LineConfig `capTo` (decision 74: a hold caps one amber band past amberTo, a
  full hold grades PLAIN and completes). 0bb3212fb: LineSteps (pure per-cook state; ring taps take a `lead`).
- 73d2182ae: COOK 3 PERFECT DISHES (THIS WEEK, `drawRoles` Cook; stat perfectDishes through ProfileApi.stat) and the
  glint attribute (FoodLay marks a laid PERFECT dish's entries `LineNames.GlintAttr`).
- 177b968de: LineHud (rings, FLIP bar, glint sheen; monochrome Led bands by Kit.Display transparency: lit, strong, rest,
  disabled; restricted Palette colours avoided).
- 20309cecb: ServerScriptService.DalbitLine (Line.server binds g1's LineHooks; LineSession; the station resolved through
  JobStations; ring lead = half GetNetworkPing, decision 75; perfectDishes via ProfileApi.bump; ORDER RUSH light and
  bell at the rail on a 1 s Heartbeat check).
- e4c43873f, f10b0b9b3: ServerScriptService.DalbitTableside (Tableside.server binds g1's TablesideHooks incl. done;
  TablesideVisit; FoodBus.grillSeam from DalbitFood's FoodTableside; FoodGrill.takeCredited; FoodGrillFor.requester;
  FoodMeals.setOnShift wired).
- 222eccee5: HallTrackData (the 6 hall tracks' analysis, from the band-log run of 2026-11-11 with 0 lost batches; it
  lives at studio/club/client/HallTrackData.luau, beside Show/, since the saved show data hashes every Show/*.luau; raw
  logs kept outside the repo in the session scratchpad `g2/hallclean`). TrackData byte-identical.
- g1's side on main: LineHooks, Request.Hold, Holds from holdCap, perfectDishes, HEAD CHEF `any` (646aa6164);
  TablesideHooks, the Grill verb and offers (db7b0ebfd); step only when next, began's dish from cookMethod, `done`
  (0c4653066).
- Band-log note: the relay must run as an ordinary Script in ServerScriptService (the user's yes, 2026-11-11); run
  through execute_luau in the Play server it fails with "Assistant HTTP permissions are not configured".

- Later the same session (all on main):
  - Play fixes: 6c365c5e0 (NPC servers leave a fresh GrillFor to a player on shift until CoverSeconds, through
    FoodBus.grillStaff and grillCoverSeconds); f10b0b9b3 (Tableside binds TablesideHooks.done).
  - Hall track: MusicDj is now Terrace After Dark (Soulful Mix) (DistroKid, Deep Vocallo; 105297737079379; 119 BPM,
    constant grid), with HallTrackData regenerated (director-1 landed g2-musicdj). The raw hall band logs stay outside
    the repo; the band-log relay must run as an ordinary Script, not through execute_luau.
  - Key lock: on at ±8% with +2.4 dB make-up (brief 61 item 111; real key-lock spike: level and delay pass, the
    smooth track's highs 3 to 4 dB off), MixConfig.KeyLock with a switch. Spike tools: docs/detail-notes/61/tools/
    keylock_spike_*.client.luau and band_bpm.py (branch g2-spike, not merged).
  - The hall player DJ, whole (279b10276 and before: 3d83b0a1d contract and pure modules, f4c7a3a6c audio and hot
    cues): DalbitMix pure modules (MixNames, MixConfig, DeckMath, MixState, MixBeat, MixJudge, MixLineRules and its
    parts, MixAudioRules, MixPanelLayout/Names/Config, MixPanelInputRules, MixWaveRules, MixTrackList, MixPanelAir,
    MixLineView); the server (ServerScriptService.DalbitMix: Mix.server, MixDecks*, MixLine*); the clients
    (studio/player/client: MixEngine/MixAudio, MixPanel*, MixWave, MixLineHud*, MixDanger); PLAY A GOOD SET in Goals;
    the TopStack Dj slot. Seams with g1: DeckHooks seat, unseat(Outcome), job, active, may("Dj"), busy, renew,
    claimHall, line, remove. 7f7893a0a fixes MixWave's readout through HudText (screen_text).
  - The hall booth's gear and mix-driven light fixtures (HallGear, HallLights; Kit.HallGear, Kit.HallLights,
    Kit.Light.HallCan, HallBoothWash; Snapshot.elements): live in MOONLIGHT since the hall turn (338f78964, sums
    906fae528: 744 to 751 rows, +118 parts, +8 lights). Props.djGear and Props.deck retired.
  - HallPulse, the hall lights client driven by the mix (e5a3eaa53): HallPulseRules, HallPulseFixtures, MixConfig.Lights.
- Not verified in Studio or Play: the DJ stack, HallPulse (the user play-tests, item 137).

**Hand-over (builder g2, the replacement, 2026-11-13 late, at a safe point; the next g2 starts here, then the State
below).** Nothing running: no helpers, no jobs, no worktrees, no Studio session. Test places: none of g2's; TestPlace3
fails the error gate once the hall decks are taken (place state, below), so g2's Play runs are read-only slots in
MOONLIGHT on the director's grant, each on a new Sonnet playtest with a sync check first (script_grep for a string the
landing added) and the error gate. Phone layouts are forced with the client's ViewportOverride attribute (ui-loop.md
"Phone captures in Studio"); Studio's desktop viewport is about 1115x658, which is the compact MOON and tabs-mode DJ
layout: a full-layout check (HALL DECKS title, the wide MOON boards) needs a viewport of at least 1200x640.
Rules picked up this session: DJ Plays check the look, the controls and the sound only, song-time items offline with
fake-clock mix_line* tests (c3e06afe3); owner review runs alongside the checks (BUILDER.md Delivery mode item 7); a
package goes to land.sh without its own pre-checks (item 6); `which_suites $(git merge-base origin/main HEAD)`; Kit
landings wait while a MOONLIGHT write turn runs (message the director before land.sh); a word change gets no Play of
its own (c26019b2e).

**NEXT (next session):** brief 61 item 197 (the last verifier's open MOON and DJ panel gaps, the unboarded states and
the 670 inset; the user: accepted for now, to be fixed in a later session). Captures behind it: docs/g2-r6-captures/
(local). Then L2 (staff REMOVE DJ, parked until the sky owner's word), then the next-pass list.

Results this session (main): 69df3dee3 WORK frees the mouse in first person (HudModal; the user's zoom trap);
aab5141db one shared HudModal per client held by MENU, DESK, HOST, BAR, the DJ panel, DJ LINE, EMOTE, MOON, settings
and WORK while each shows (verified: GetMouseLocation follows a real move with MOON open in first person; MouseBehavior
still reads LockCenter); 5f6d59cfa HudViewport.watchCamera re-places the DJ LINE and DECKS discs (the user's small
off-axis DJ disc; verified 58/44 px like its siblings); aab453929 MOON round 4; 6df5ace06 MOON round 5; 74ebc547e MOON
round 6 (item 196: the track's fade cut rule and Kit.MoonPanel.ScrollFade 24, Card glass fill and inner ring, phone
bottom fades, one scroll bar rule at .4 and 14 in, compact width 670, HudTypeRules.boxOf the one word-width owner, the
Card picture 8 inside its ring). Item 194.1 closed with no knob commit (the +135 phone bug did not reproduce; knobs pass
at real values). g2-djplay2 was already on main (cc9b43fea); its Play passed the first open's size (1011x438 from the
first frame). Owner reviews for the director, all OK: sky-car's PromptGate and GlassDaylight, the house prompt touch
floor, the work.luau bay exemption, HudPane's Slot layout and CanvasGroup layers, SprintRules.disc and padLeft.
Local branch trap: an old local `g2-handover` (cb356a2e1) exists; use a new branch name for docs.
Results of the earlier g2 session (main shas):
- Brief 66 answer 25 (post-move): item 1 HallPulse's warning only after time in the hall gate 12db37073 (the pulse
  verified live); item 2 the communal trench sizzles (answer 26) live with turn A; item 3 NPC class tickets show a menu
  item 5fab49e08; item 4 closed ("not reproduced at a player-only table; NPC and staff takes near 45 s are by design").
- Brief 61 item 194.2, done: ECLIPSE's set 16.3 dB down (Kit.Sound.Muffle, live with turn A; the user "Lower ECLIPSE
  only"); PHONES at the hall level 9bd14b6e7; the DJ-local hall duck with PhonesShare 0.5 18d206d86 (the user
  "Headphones at most half"); the hall booth's +1.3 dBFS for one track doubled in phase, the user "Leave it".
- The Streets.server split 9606d6e1e and the Lifts split c459cb80b (gust-sky's queue, done here).
- Item 194.1, the knob bar's swing: 8003cb591 (before this session) puts the mark on a dial-sized swing; 8ec09cef7 makes
  the knob match the boards (pointer 2 board px wide, from 2 px out to radius - ring - unit, the director's ruling that
  the board's 2 px start wins; the dial ring and every fader cap's ring Inner strokes; 8 px from the knob grid to the
  fader; suite mix_panel_knob). Desktop PASS (verifier, round 2). Phone: PASS but the +135 bug above.
- MOON round 3 (board-check run 4's open MOON faults) 5dda94958: a heading partly past a scroll edge hides whole
  (MoonScrollRules.headingShows, MoonHeadings); the selected tab scrolls whole into view clear of the fade
  (MoonScrollRules.tabScroll); MoonHud redraws when the compact room changes (MoonPaneCompact.redraws; the 844 SHOP cut
  was a stale room). Offline only so far: its captures are part 2 above.
- TestPlace3 place state (not a code bug): its built ECLIPSE rig predates the ClubRig PitSize build attribute, so
  RigCache:133 (`a(R.PitSize) / 2`) errors there once the hall decks are taken. Its stale DalbitClub leftovers
  (RaveRigLasers, TowerShapes, StadiumBaseLasers) and DalbitSky.PanelWidth were deleted in the place (unsaved).


Next-pass list (small): Streets' warnings still say "Streets:"; StreetNames.Key has no test; LiftState's requests is
typed by its shape; LiftBanks' comments name "Lifts' loadRide" (now LiftCars); MixLayoutTabs.luau:226 and
mix_panel_layout.luau:1015 measure KnobClickRise from the dial's outer edge (now 2 px over, the safe side);
mix_panel_layout.luau is 1,408 lines (split); MoonTabFit is missing from MoonNames.Module's wait list.
The WORK panel: the FIRST NIGHT pill and HIDE show through its header glass, and the right caps of RUNNER, CART and
SECURITY touch the lane bar (the batch verifier, no board check). Settings, PhotoCamera, EmoteWheel, MoonHud and
DanceHud keep their own watchCamera copies: move them onto HudViewport.watchCamera. EmoteWheel.client is at 921 lines
(split before growing). The DJ LINE disc sits 0.9 px right of the phone column's axis (sub-pixel, optional).
At 667x375 the FIRST NIGHT pill overlaps the sky car panel's right edge by about 4 px (dir1). HudChips.key measures its
text with math.ceil(HudFontMetrics.width) where HudTypeRules.boxOf is the one word-width owner (2df105291).


**State (builder g2, 2026-11-12 day session).** g2 owns this area plus the MOON panel, DalbitWork,
DalbitProfile, the tool-job files and the house UI components (Hud*, components.md). It reports to the director (session
k-bbq-roblox; the gameplay session is folded into it), never to the user. Test place: TestPlace (placeId 135283198056591,
Rojo port 34874; the director moves its checkout). g4 owns the venue DJ (MixVenues, MixVenueNames, MixVenue*,
MixClubFeed, the ECLIPSE entries E1 to E5; docs/builders/mb4.md) and agrees every shared DalbitMix or HUD change with g2
first; g4's implementers write in g4's branches and g2 reviews each diff before landing. board-check judges capture runs
against the accepted boards (docs/ops/ui-loop.md stage 4). Worktrees live in the session scratchpad, which can vanish:
push every commit as it is made (one session's scratchpad, its worktrees and gd-design's uncommitted boards were lost).

How landings go now:
- Land through `tools/land.sh` only. A "needs the director" stop (a folder vanishing, or deletes and adds in one
  folder) goes to the director with the sha (pushed), the folder check's output and the add/delete list; the director
  lands it with `land.sh --director`. Docs-only branches rebase and push to main without land.sh.
- Implementers run `tools/rs/bin/code_quality --check-new` once before hand-back (background, mwait), never
  --rebaseline; they push each commit at once and never force (a diverged branch goes to a new name).
- A range that touches show inputs or Kit.Events/Kit.Display gets `sh studio/club/tests/show/eclipse_proofs.sh origin/main`
  then `sh studio/club/tests/rave_golden.sh origin/main`, in sequence and never beside another builder's proofs, on the
  final candidate only.
- UI is Fusion components (`HudX.X(scope, props) -> root`, pure rules beside them); components.md is the spec, kept
  current with the code. Text: HudTypeRules.fit is the one owner (step down one tier, then cut whole words with "..."
  measured by HudFontMetrics; no engine truncation, no wrap). Screen space: HudRegions.solve.
- The accepted MOON boards (docs/detail-notes/61/moon-ui/, item 192.1) and the accepted component library are the spec:
  the build matches them exactly; a difference ships only with the user's word.

Landed this session: 3e2cee863 board-check's MOON round 2/3 verdicts (docs); cc9b43fea g2-djplay2 (HudType.Label's fit
cuts words in code, one owner; DJ titles through it, the header title row sized from the venue's panelTitle; the DJ panel
built hidden before its first open; FrontRules HallDj warning; MixNames Tempo `at`); e71a4b807 g2-moonr3b (SAVING OFF in
its own header slot, item 188.1; the 3D item framed clear of ON SHOW, 188.2; the staff-off capture step in ui-loop.md;
188.4 unchanged: the build matches the boards' 40 + 16); 6a5214a74 the accepted MOON boards (restored from the
autostash, empty OWNED 880 x 221, items 189.3, 189.4, 191.1, 191.4, 191.5 drawn); 437c09ff6 g2-goals189 (items 189.1,
189.2, 189.6, 191.5 text, 191.6: action rows 44 on a 52 pitch, fact rows ValueRowHeight on a 28 pitch, TITLE 18 section
titles, STATS/EVENTS 880 following the header, GOALS 1168 in two equal columns and one column below 844, VALUE 14
numbers, content-wide SectionGap 16 columns, coin-form reward width, per-tab compact columns from the boards, the phone
boards' 16 px right clear (MoonTabFit.clearRoom), MoonFactTab replacing MoonContentView and MoonStatsRows, README section
30). Parked: origin/g2-boardtools (moon-designer2's headless Chrome board renderer and DOM checks: a candidate
tools/rs crate), origin/gd-redraws-autostash (the boards' stash), origin/g2-spike (the key-lock spike).

Also landed: 065b6b7d6 the DECKS paths E5 left unreachable (the DECKS panel, DecksFx, MixSlot, Request.Deck, the DROP
job, Decks' non-line paths; Decks is now only the line seat's deck; WorkConfig.Decks.Fade.Default stays); capture run 4
on 437c09ff6 (docs/reviews/61-board-check.md, its verdicts at 63bf3c770); fix round 4: ebea90022 g2-fix4m (button rings
inside the 44 edge, HudChips.ring; a MOON price on HudButton as the coin Amount; MOON section titles TITLE 18; the header
without the MOON word on one centre line; 6 ITEMS on the right edge; signed amounts as coin then +n everywhere; STATS and
EVENTS use the phone column tables only on a phone; SAVING OFF as a HudChips.tag; the phone rail hide for MOON through
EdgeSlot.cover/standing, the full cover as HudRegions.solve computes, jump off and RUN hidden on phones), 9c6028a15
g2-fix4l (DJ LINE on the components: TITLE 18, HudActionStack 44 buttons, one height 293 in a 320 PaneWidth plate with the
edge outside, a board deviation by ruling; the unlock words: UNLOCK coin once, UNLOCK FOR coin?, BALANCE coin TO coin,
CANCEL | CONFIRM halves), 22a4d86cf g2-fix4d (DJ panel labels whole through measured layout widths; Kit.Display.PlateOpaque
for overlays and the leave confirm; plain track rows; the list covers controls whole; the leave confirm on TITLE 18 and
equal halves; the pad grid on the content edge; mixer knob ticks clear). Proofs SAME and SAME on goals189 and fix4d.

Item 193 (the DJ's controls answer locally; audit and contract: docs/detail-notes/61/dj-latency-audit.md): ee2dcba8f the
server (Field.Seq on deck verbs, the per-owner echo, one continuous limit per control, the show-deck pick after each
press); cbd74b79e MixLocal (presses applied locally and merged over the published state, idempotent replay, DeckMath.syncTempo
and MixJudge.levelsAt shared); 64067dcf3 the client (MixEngine's one shared instance with state, pending, trackOf, changed;
the panel, MixWave and verb choice on the merged state; the Rev-tagged echo, Ack_<userId> = "seq/rev/parked", order-safe;
the HYPE button lit at once; the hall's lights from the DJ's local state; the 0.5 s hold gone). g4 builds MixOnAir's
show-deck prediction and LOAD hook on it. Owed to the two-client Play: one MixEngine instance across MixAudio, MixPanel and
HallPulse; the Rev residual; the panel opening only once the chain is built; the drag cost; the DJ and listener timings.

Paused for the usage cut (until the 11pm reset); next, in order:
- Recapture (TestPlace, a new Sonnet playtest, at a 1280+ desktop if the window allows) of every state fix round 4
  touched: buttons, shop-item, goals, stats, events at desktop/844/667, STORE and ALBUM headings, signed-amount toasts,
  DJ LINE states 1 to 21 (5, 7, 11, 17, 18, LINE PAUSED end to end on ECLIPSE's feed), the DJ panel open, mixer, track list
  and leave confirm; then board-check.
- Not done in fix round 4: M's item 4 (headings snap at scroll edges: shop-item at 844, STATS' OUT AND ABOUT at 667; the
  selected GOALS pill fully in view at 667); L's item 3, the emergency pill (one row above the hotbar, centred; the
  left-edge card retired, 173.1; no call-up pill while DJ LINE is open, 178.6; plan: a pure MixLinePillRules, MixLineHudView
  on HudSlotPill(Emergency), MixLineCardView deleted); the HALL DJ pill at top centre (very likely WorkPills' ON SHIFT pill,
  item 173.2's ShiftPill board moves it bottom left); D's knob ticks on the 315-tall compact phone panel keep 3 px, not 8.
- Small: Kit.DjLine.Look.PanelWidth and StackedGap unread (a Kit edit); HudPulse.outline paints over the inner ring while
  pending; the header's coin-to-figure gap (the board draws 16, 8 compact); MixPanel.client, MixPanelView and
  MixPanelInput near 870 lines (split before growing); the thumbstick isn't disabled under a cover (the HudRegions glue).
- The HudRegions glue (item 186) now also wires MENU, DANCE, settings, emote, STAFF, DESK and photo to the cover rule.
- g4's E6 (the two-client ECLIPSE Play) is blocked: a scripted second player can't pass MixVenue's playerOf
  (GetPlayerByUserId); the director decides (a) a Studio-only test seam in TestPlace3 or (b) an A-only run.

Agreed with g4 (brief 61 items 190, 192.2): E1 ECLIPSE names (landed; DjWord.Eclipse may repeat the EclipseDj chip's
word only while ECLIPSE is disabled); E2 the line pauses on event nights (in-between cases tested, a spent turn ends
Completed while closed, LINE PAUSED in the DJ LINE header Tag only, a withdrawn call stops the disc ring); E2b the
server-only closed feed and crowd:Fire(rating, zone); E4 DancePlay follows the on-air deck; the guest-set feed (event OR
guest set; Mix.server finds DalbitClub's GuestSetFlag by name, missing = open); E5 retires the EclipseDj chip with the
ECLIPSE enable change, after E3.

Open, needs a word first:
- L2: staff REMOVE DJ reaches only the hall; the zone-passing fix through the sky staff panel's PanelMusic, HallDj and
  SkyDj needs the sky owner's word (through the director).

Queue, in order:
- Item 191.4 in code: player names keep their case everywhere, the confirm header included (HudType's keep flag).
- The HudRegions glue (item 186): EdgeCover retired; one client applies HudRegions.solve to every element, including
  the club (DanceHudView), sky (PanelFrame) and DalbitFood (AwayTimer) discs; R3-7 lands with it.
- Every remaining TextAdvanceEstimate reader onto HudFontMetrics (HudButton's Fit width, AmountRules' HudFontSpace,
  MixLayoutCtx, the DjLine and MixLine views); MixPanelMake's plate labels off engine TextTruncate; Text[Element.Title]
  repeats MixNames.Words.PanelTitle.
- One shared compact right clear for SHOP, OWNED, STORE and ALBUM (they reserve 16 px through ScrollPad + ScrollLane);
  the offline model's compact panel width (570.8 against the board's 698 at 844 x 390).
- Audit step 6 (one DJ panel state, extending MixPanelEdge).
- Screens onto the components: DJ LINE (where its boards deviate from Components), the emergency and shift pills (items
  173, 178, 179, 183.5), then the DJ panel.
- The board renderer as a tools/rs crate (the director: not this session).
- TestPlace cleanup (later): 48 duplicate scripts under ReplicatedStorage.DalbitClub.PreparedNumerics (two copies each,
  some Hanmadang* at different sizes) and 223 unmapped scripts in ServerStorage.Building_PreB3, _PreHaze and
  _PreMoonBezel and ServerScriptService.DalbitClub.SeoulLookData (the Source-size check on 437c09ff6).
- Owed Play checks: two-player handover rear and B2B sides; HudViewport.safeRight on a real notch phone.
- Lows: dead Kit.MoonPanel words from the old item view (NeedsMoon, GiftNeedsMoon, GiftNeedsPass, RobloxConfirms,
  AlsoInOwned, Buying, NothingSpent, NoOneWithout, DragToTurn, TurnCap, ViewCap, ViewsJoin, StoreFreeLine,
  QueueColumnGap/RowGap, StorePreviewHeight, SpendButtonWidth, GiftFromFormat); HudToggle states, the compact focus
  ring, the key cap's dim; Profile.server at 991 lines (split before adding); WorkHud's own canBuy copy; README's State
  field list lacks canBuy; components.md's SlotPill code block and the middle dots in its tree diagrams; MOON-R1-2/3; a
  LiftNames entry for LiftBodies (167.2).

**Item 141, the hall DJ panel fix (builder g2, restarted 2026-11-11): on main at be289b63d** (branches g2-djfix, -layout, -client, -srv merged; new files MixPanelPieces, tests/mix_takeover; empty-deck "BPM --" is not on a board, the brief's suggestion). Choices for the director to overrule: the hotbar's keys are ignored while the panel is open; house fills skip quiet intros (MusicDj from 15.5 s); a called-off hand-over gives the decks back (a scope addition). The capture's GUI viewport was about 1510 x 855 (full mode), not item 141's 1000 x 585. Causes found (a read-only
MOONLIGHT Play run, an offline simulation and the Fable review docs/reviews/61-dj-review.md) and fixed:
- Audio only through PHONES: MixEngine build() parented Channel->Crossfader to the crossfader and route() destroyed every
  crossfader child (471233fdf: output wires kept apart in Chain.outs; empty hall outputs never intact,
  MixAudioRules.routeIntact).
- Dead buttons: a solo take owned only deck A (MixDecks take now gives both decks and the crossfader); a take while the
  decks are active (house held, or a hand-over) did nothing, so the next DJ owned nothing (MixDecks retake;
  MixLineApply onIncomingLeft and onHandoverCancelled give the decks back, ownPair, lockOutgoing).
- The turn ending ~10 s after a PLAY press paused the house track: a house fill started in a quiet intro counted as
  silence, so a second fill ended the turn (MixJudge.heldFrom; MixDecksWatch starts a fill where the level holds).
- Playlists.hand left the zone handed and stopped when it handed nothing (PlaylistRules.hand -> Warn); a hand refused
  while a release waits no longer calls the release off.
- Flicker: a relayout on every LastInputTypeChanged (now only on an input kind change), and MixPanelView.layout re-showed
  notices and reset meter cells (layout is idempotent now).
- Layout: panel corners from Kit.Display.CornerRadius (MixPanelPieces), Chat and KeyRow as Kind.Region (never drawn),
  waveform layers normalised to the track's peak (MixWaveRules.binLayers), titles through MixPanelNames.displayTitle and
  truncated, "BPM --" on an empty deck, HEADPHONE LEVEL's label beside its knob, faders and the crossfader handle from
  defaults, ZIndexBehavior Sibling, tabs mode clear of the disc column (MixPanelConfig.Tabs.MinWidth), the DECKS disc in
  the rail (Kit.Display.EdgeDecks, EdgeDecksAttribute; EdgeButtons and EdgePresence), the hotbar hidden under the open
  panel (EdgeBox, HotbarRules.visible's `under`; its keys ignored meanwhile).

**Older open items (before the hand-over queue above):**
0. From item 141, not fixed: at 667 x 375 the tabs panel still runs under the rail discs (Compact needs 611 px; a
   narrower profile or hiding the discs while open is a design call); key hint row caps and lane tags are not drawn;
   the phase meter is two bars, not the board's 2 x 16 cells; the crossfader cap is 16 px (board 22); MixPanelLayout is
   at 970 lines (split before adding). Server: a take during a pending Playlists release fails (handnone; needs
   Playlists.handed to tell "still handed" from "nothing to hand"); any failed take leaves a seated DJ with no decks; a
   genuine second fill hands the hall back at once (heldDeck nil); while the house holds with a line waiting, an
   ended track is never filled; outro quiet stretches (DjPartyMesmerize 8.85 s at 239 s) trigger a fill near a fill's
   end. Review: B6 HallPulse's house branch is unreachable while HallMix exists (item 131); G1 hall presence is not
   wired (MixLineProbe returns true for everyone; items 70, 71, 79). EdgeBox and EdgeSlot headers and README section 29
   should name the DECKS disc and the hotbar's hide. Main's state at the landing, not this branch's (director-1 owns
   Seoul): seoul_room, seoul_plan_check (SeoulPlanRoof5-8 and SeoulShowPlan stale), seoul_roof_test,
   seoul_site_test (timeout) and seoul_stadium_wall_forks_land_test failed in land.sh's Kit-wide run. Verified only offline and by one Studio run before the fix: the
   fix itself is not Play-tested.
1. The panel layout split: origin/g2-split 8c777da08 (MixPanelLayout into Ctx, Overlays, Parts, Full, Tabs and Place
   behind the same facade; identical output proven over 17 viewports). It predates item 141's layout changes, so it
   must be redone on top of them.
1. The 6 pre-existing coplanar overlaps in Main/Hall found by the hall turn's scoped joints check (LivingWall frame or
   trough against Clump, x4; HanjiField HanjiStile against HanjiGlow, x2); the whole-Building mock passes them.
2. DANGER buttons use the ButtonDangerRing fallback (MixDanger) until g1-roles' HudChips (role Danger) is on main;
   then switch MixPanel and MixLineHud to HudChips.
3. Hall presence (RoomAt) and Playlists.hand/release reach g1-sound through MixLineProbe's optional probes, warning once
   until g1-sound lands; then remove the fallbacks (presence: everyone counts as in the hall).
4. DJ panel gaps left: the PARTY mark, the ON AIR/IN MIX pills, LOAD lit while loading, the title's song count and turn
   cap (not published), D-pad focus over list rows, a reopen-disc EdgeButtons entry (a Kit.Display change).
5. Tool-based jobs (item 88) belong to builder g3; g3 edits LineHudView and the Tableside binder (pieces with ids,
   TONGS on the rest calls done).
4. At close-out of the brief: Workspace.README (a section for retention and goals, MIX; section 30 and the food loop
   section for REQUEST GRILL), DECISIONS (items 43 to 57 with the user's words).
5. Item 46's monthly batches: each month m1 briefs four MOON items; propose with mb3's meshes first, fallback parts
   fitted to them, `new` month field, featured first in the vitrine.
