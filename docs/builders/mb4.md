# mb4: the venue DJ (brief 61 items 140, 144, 146 to 148 and every later item touching the DJ role, line or panel at a venue)

**Builder:** g4, reporting to the director (`main`, session k-bbq-roblox; the gameplay director's session is folded
into it). Never to the user. Test place: TestPlace3 (placeId 115358272845375, Rojo port 34875); the director moves its
checkout.

**Changed by g2 (2026-11-13, brief 61 item 194.2, the user: "Lower ECLIPSE only"):** ECLIPSE's house music plays at one
level 16.3 dB down, in the room and through its doors (Kit.Sound.Muffle's `level`; Inside.volume = level, Open.volume =
0.8 x level; origin/g2-eclipse-level, live with MOONLIGHT turn A). The reason: its nine emitters sum in step, and a Play
measurement put the dance floor's ear at +13.3 dBFS (worst case +15.3). ClubRig and ClubShake tap before the fader, so
the lights are unaffected. g2 is making the DJ's PHONES level and the DJ-local duck follow the deck's zone fader, so a
cue in ECLIPSE keeps the hall's cue-to-room balance.

**Area:** the player DJ at HANMADANG first, then ECLIPSE: DalbitMix extended per venue through the `MixVenues`
registry (never forked), the per-venue mix routing and presence, the show-deck rule (the lights follow the deck carrying
the bassline, switching on the next bar after the bass swap; item 146.1), the rigs' on-air seam, the NPC DJ hand-over
(HANMADANG: the NPCs stay on stage and only animate, no lines, turns or chat, item 147.2; ECLIPSE: item 146.3 and 146.4),
the carry onto and off the stage (147.3), one DJ role for all three venues (147.4), one DJ line at a time (148.2), and
the skip vote by venue presence (148.4).

**Design:** `docs/detail-notes/61/venue-dj-prep.md` (section 7 is the sketch; the brief's answers 146 to 148 override
its section 4 walk-off). Spec items: brief 61 items 140, 144, 146, 147, 148, 153, 159, 165, 167, 169, 174, 176, 177, 179.

**Shared with g2** (owner of the hall DJ code, DalbitMix and the HUD): every change to a DalbitMix or HUD module is
agreed with g2 by SendMessage first. **Shared with b4/b6-club** (owners of `studio/club`): edits there go through the
director.

**Never:** the show-data-hashed files (the manifest's `dependencies`,
`docs/detail-notes/45-precomputed-shows/tools/numerics_manifest.json`; VenueNames, ClubNames, StaffLines, VenueShow,
Show/* among them), Kit edits (new values live in DalbitMix's own config), SeoulShowPlan or numerics inputs without the
director.

**Worktrees and branches** (the old session's scratchpad, /private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1055c968-e50e-4d66-9111-8524fb7efcf6/scratchpad/g4/,
may be gone): no g4 branch is on origin and none holds unlanded work. Every g4-* branch is landed or folded and safe to
remove (g4-docs to -docs7, -fix, -land, -loud, -venue, -wire, -e1, -e2, -hold, -onair, -showdeck, -venuevote,
-e1eclipse, -e2line, -e2feed, -e3club, -e4rig, -guestset, -e5enable, -stale, -housereaders, -193predict, -docs8, -66-frame; g4-66-onh once gust-sky has squashed its pitframe test onto gust-sky-1b-close), with their
worktrees.

**Decisions in force** (brief 61 items 146 to 148, 181, and the director): lights follow the deck carrying the bassline,
switching on the incoming deck's next bar (MixShowDeck); HANMADANG first; at HANMADANG the NPC DJs stay on Set01 and only
animate (no turns, lines or chat), the hold walks them to Set01, the NPCs at stands 2 and 3 step back 1.5 studs, the player
stands at the set's centre and a B2B guest at stand 2 (deck A) or 3 (deck B), stands 2 and 3 light for the player
(ShowStands "2,3"); the player is carried up from the JOIN point on the floor at the stage front and back at any seat end;
one DJ role, no new chip (the line seats through HallDj, a stadium seat is `apart` and never inherits or hands on an NPC
name); one DJ line at a time; only players in a venue vote on its DJ; Kit.DjLine.MusicAreaAttribute holds the venue id;
HYPE is a venue property (hall on, HANMADANG off; drops come from each song's show); the heads' flash cap scales with the
deck's speed; dancers keep time with the deck's tempo. The club edits are listed in `b6-club.md` "Edits by g4".

**Live on main:**
- 2780675b7 this file. 018ca0f48 item 182: HANMADANG's level chain (PlacedLevel, PlacedChain, Kit.Sound.PlacedLevel;
  Play-checked in MOONLIGHT: drive 1.5699, MaxLevel -1, the group fader after the trim, peak -1.5 dBFS).
- 75f6267ba task A: MixVenues, MixVenueNames, MixVenue, MixVenueLine, MixVenuePresence (one change event per player, which
  g2's out-of-area step feeds into seatEnded).
- The HANMADANG switch-on (g4-land, squashed from g4-wire): MixShowDeck and MixShowDeckFeed, DeckPlaying, MixVenueShare
  (the counted claim), MixBind and MixBound (client binding by LineVenue, then the music area), MixOnAir and MixOnAirRules,
  MixShowStands, the stadium hold and club seams; landed at 6248c01d4 (65 suites, gate ALL PASS).
- 849dab3ce the Play fixes (the hold's step back lands; the DJ front lights keep the stage's parts with no head state).
- 6ca72ebfa item 148.4's per-venue skip-vote tests (mix_venue_presence: two venue lines fed as Mix.server does).
- ECLIPSE, live since 19a9cb47c (E5 + enable: the EclipseDj chip, DeckClub, ClubDeck and ClubDeckNames retired, the
  hold Handed only through ClubLifeAside.hold, MixVenues' eclipse entry enabled; proofs SAME): 0508e887c E1 (the entry, its
  MixVenueNames group, MixVenues.clubBooth); db7c1233a E2 (the paused line: MixLineRules.setClosed, a closed spent turn
  ends Completed, MixHallRelease treats closed as empty, LINE PAUSED in the panel Tag, the disc ring stops on a withdrawn
  call); 1923a7394 E2b (Mix.server's server-only closedFeeds, ECLIPSE's from the event flag; the Crowd bus fired per venue
  with its zone); 7bf153e90 E4 (the client rig, ClubLightsRig, EclipseShadow, DancePlay and the analyzer follow
  MixOnAir; ClubMusic, ClubAir, PlayerOnAir; RaveRigBeat/RaveRigCones grids scale with speed; ClubRigDrops read the deck);
  57c39c275 E3 (ClubLifeHold on Handed or the chip, ClubLifeAside with Hina's spot (d) on the back line behind the free
  side's waiting spot, DeckOnAir/VenueDeckSource shared with VenueHoldWire, ClubLifeMusic and CueClock with speed, the
  dancers' cheer on the Crowd bus); da4ee974e G (item 192.2: GuestSetFlag, the club's guest-set attribute on the event
  folder; MixClubFeed, ECLIPSE's feed is event OR guest set, Mix.server finding the flag by name once at start; a guest
  arriving during a held turn waits; under the line hold Hina's aside spot is no held side, so both event B2B DJs get
  Wait[1] and Wait[2]). E3, E4 and G each read ECLIPSE PROOFS SAME and GOLDEN SAME by hand. 3ccecb116 header lines after
  g2's dead-path removal.
- Item 193 (the DJ's controls answer locally; g2 owns the shared path: MixLocal, the server echo Ack_/Parked_, MixEngine's
  state/pending/trackOf/changed, on main 64067dcf3): ba7b58d9a H (ClubShake, DanceBounce, DjScreens and DjGear follow
  the deck on air through VenueMusic.song; PlayerOnAir.await waits for DalbitMix; ClubMusic.onAirOf warns once and
  falls back to the house); 8cfb4066a P (item 193.5, the user: "Instant for the DJ": MixOnAir/MixOnAirLocal predict the
  show deck from MixEngine's merged state while presses are pending, MixShowDeckFeed.seed, hand-back at pending 0 at the
  earlier of the two switch times; LOAD's prepare at the press; DjOnAirChange: a held deck's same-key backward move flips
  no DjOnAir in ClubLifeMusic and VenueStageMix; DjMixEnd still follows the real mix end, DjGear's only reader). Both read
  ECLIPSE PROOFS SAME and GOLDEN SAME by hand. The user's other 193.5 answers: NPC dancers keep server timing (RTT + 0.2 s);
  the cheer and TAKE stay server-side. The audit is g2's docs/detail-notes/61/dj-latency-audit.md ("ECLIPSE venue deck").

**Play run at 6248c01d4 (MOONLIGHT, 2026-11-11; report scratchpad g4/playhan.md):** PASS presence, the call-up and carry
to Set01's centre, the bass-swap switch (ShowAt on B's bar), +8% tempo (rig playhead within 1 ms, dancers x1.08), the carry
back at LEAVE (immediate) and the rotation resuming at release (about 91 s later, when the held deck's track ends; the
director accepts it). FAIL (a) the stand 2 and 3 NPCs never stepped back, (b) all four Set01 DjFront lights lit: fixed at
849dab3ce (on main).

**Rerun at 849dab3ce (TestPlace3, 2026-11-12, a Sonnet playtest; checklist scratchpad
g4/stadium-rerun-checklist.md):** PASS the house track playing (go), speech control (3 stage-DJ lines before the turn),
the call-up and carry (ShowStands "2,3", DjSet 1), the stand 2 and 3 NPCs stepping back exactly 1.5 studs within about 1 s
and holding through the turn, stands 2 and 3 lit alone (274 samples, across a track change), no stage-DJ line over about
100 s and a track change (all four animating), LEAVE back to the JOIN point in 2.2 s, no DalbitClub, DalbitMix or
DalbitNpcs errors. Not observed: the release half (the NPCs' return, DjStand back, lines resuming): the held track had not
ended 135 s after LEAVE.

**Play rule (the director, 2026-11-27):** never plan a Play case that needs the user's input (a click, a key); a case
no playtest can reach through a real client path stands on the offline tests. Mouse clicks from the MCP did not register
in TestPlace3, and Studio's Play start hung after each Play there ("Start play hasn't finished yet"), so plan one Play
session with every case in it.

**Open items (deferred by the user, 2026-11-11: "defer future bugs to documented issues"):**
- Brief 86 item 7 (g4, 2026-11-27): one refusal notice path (MixLineApply), the role ends on leaving its venue
  (MixLinePresence; a respawn keeps the grace until back in the role's own venue, MixLineAbsence), one leave path
  (MixLineSeat.ended, SeatEnd.Asked), a deck holder's notice in the DECKS header. Landed on the offline tests and a
  TestPlace3 Play (disc confirm, teleport out, respawn, the notice path through ALREADY IN THE LINE). Open: the DECKS
  header notice was never captured (desktop or phone; the tag hid before the capture), and LEAVE THE DECKS FIRST was not
  reached live (its route: a respawned DJ pressing another venue's console within the grace). Open: the LEAVE THE
  DECKS? confirm takes no keyboard or gamepad focus (Tab, arrows and Return do nothing until GuiService.SelectedObject is
  set).
- Brief 86 items 6 to 6.3 (g4, 2026-11-27; branch g4-86-take): the console prompt press is limited by its own act
  (MixLineAct.press; the 3 s join gap had dropped a TAKE just after JOIN at all three venues); TAKE THE DECKS pulses
  (HudNames.Attr.PromptPending, drawn by HousePrompts, cleared by MixPendRules) until the player is the DJ or the server
  answers (Mine.Answered); refused takes show DECKS BUSY, TRY AGAIN or CAN'T TAKE THE DECKS. Seen in that Play, open (the
  director: document, don't fix): a JOIN at another venue while on the decks is refused silently (Mix.server mayJoin only
  warns); a player teleported away from HANMADANG stayed OnDecks; the DECKS panel's disc only closes the panel, so no leave
  from it was found (CLOCK OUT works).
  Landed on the client recorder's evidence (the director's call): screen_capture doesn't draw prompt billboards, so the
  pending outline was never captured; the user looks at it in the game.
- Dancer stepOff (gust-sky's diagnosis, 2026-11-13): ClubLifeDancer.luau:265 trySeat unseats a dancer after a failed
  slide-in without stepping it off, so it can stay boxed inside a U booth (the NoPath seen inside VipBooth_190 predates the
  U-booth fixes 75d8898c4 and d8f09d46d). One stepOff through npc.approach closes it.
- Release half (TestPlace3, 2026-11-12, a Sonnet playtest): PASS the release 101.5 s after LEAVE (the held deck's end
  minus the hand fade), Handed false, ShowStands cleared and the next house track in one sample, stand 3's NPC back, Set01's
  lights back to DjStand alone. Not confirmed: stage-DJ lines resuming (no drop in the window). Documented, not fixed: the
  DJ swap (DjSwaps) fires on the release's track change and its clock was frozen in the hold, so stand 2's DJ walks down
  at once and the incoming one sets off only then, leaving the stand empty for the walk.
- The skip vote by stadium players only: not runnable live (one Play client); verified offline (6ca72ebfa).
- gust-sky changed ClubLifeDancer's stand-up for the booth bench rule (brief 66 answers 25 and 27): a dancer on a
  VipBooth bench seat waits for its way to clear (Kit.Npc.RegroupWait past the slides out of the seats on its way,
  NpcWalk.queueWait), slides back to its open end, then steps off; its bench lookups pass Kit.Npc.PartyMax (the club's
  cfg has none).
- Slid out to a bench's end, a dancer steps off to that end seat's own approach (SeatGroups.leaveTo); ClubLifeSpawn.seatAt
  places a bench seat's dancer from its bench's end (bench.points[1]); npc.approach is cleared at every stand-up.
- **Brief 66 answer 8, "Keep it in the building's frame": landed** (d63364515, main d32d6d798, 2026-11-12). ECLIPSE's
  saved show data (EclipseManifest, PreparedNumerics) stays in construction terms. The show core consumes it there,
  and the one place a saved point enters the world is RaveShow's deps.point. RigClub.driveOf builds one
  VenueFrame.place(BuildingFrame, Kit.Building) (J's API) for the engine's lasers and RaveRigCones.new. The new pure
  module SavedFrame.pointOf carries each point construction -> plate (x, -z, y - Kit.Y0) -> world; at the identity frame it
  is Vector3.new itself, so the output is the same bit for bit. No hashed file or saved number changed. Suite savedframe
  (turned frame 68,134 -> 1460.116,231.491, yaw -30.928, y0 12) passes 6/6; ECLIPSE PROOFS SAME (--plain) and GOLDEN
  SAME against 3cc8fa045. The pit/VIP stamps (PitBox/VipBox world CFrames) and their readers (ClubRigHeads, RigCache,
  RaveRigCones.aimHeads, ClubRigConfig, ClubRigFixtures, ClubRigHaze, ConePlaces) are gust-sky's H. g4's heads
  floorY/scan-target test at the turned frame (pitframe.luau, g4-66-onh a23f67d3c, 4/4, no bug in H) is squashed onto
  gust-sky-1b-close by gust-sky. b5 runs step 3 (the TestPlace2 build and Play, check 9) from main. Survey:
  scratchpad g4/survey-66.md (may be gone).
- E6 (the two-client ECLIPSE Play, prep section 7 slice 4), held until after the 11pm usage reset; the director sends the
  go. The director's decision: a Studio-only test seam injected into TestPlace3 for the run (never committed, removed and
  checked gone after), so the scripted participant B (a mock Player table; today MixVenue's playerOf is
  Players:GetPlayerByUserId and hooks.may refuses a nil player, MixVenue.luau about 102-103 and 148-152, MixLine join
  about 257) reaches the line; the run also measures item 193 (the DJ's own response with no server delay, listeners
  within the sync rule). Checklist (to rework for the seam and the latency measures):
  /private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/1055c968-e50e-4d66-9111-8524fb7efcf6/scratchpad/g4/e6-checklist.md (may be gone; its items: go/no-go,
  join and carry, Hina aside and silent, blends and the bass-swap switch with tempo, cheer, vote by presence, event night,
  guest set, hand-back, console). TestPlace3's checkout was cdfaaee59 (club built; 4 unmapped leftover modules left in
  place by the director). ClubFront.beatOf (orphaned by g2's dead-path removal) goes with g4's next club change.
- Process: a hand-written process wait anchors its pgrep pattern and bracket-escapes a character so it can't match its
  own shell, e.g. `pgrep -f '^sh .*(eclipse_proof[s]|rave_golde[n])\.sh|[/]cargo test -p seoul-facade[s]'`; each
  worktree keeps its logs in its own folder (BUILDER.md, 0e21ef043).
- The user's ECLIPSE answers (brief 61 items 190, 192.2): Hina steps aside to her spot beside the booth and animates only;
  the hand-over at once; event nights and guest sets pause the line (joinable), the player finishes the turn, the guest
  DJs wait at the booth's two waiting spots while Hina is at hers; moved onto the booth from a JOIN point and back; the
  cheer from good blends is the dancers only, no HypeCheer sound.
- g2's conditions: DjWord.Eclipse duplicates the EclipseDj chip's word only while the entry is disabled; LINE PAUSED's
  seven Tag states go into g2's next capture run (listed in db7c1233a's commit message).
- ECLIPSE documented, not fixed: spot (d) clips a guest walking in or out on event nights (visual; the DJs are
  anchored); a waiting guest shows DjNext through a held turn on an event night; ClubLifeMusic.djRate/djStart ignore the
  deck's speed for the DJs' own loops; ClubBeat's follower's seek test has no speed (about 2 s margin at 1.12);
  ClubLightsRules' LASER SWEEP and BLACKOUT DROP time in nominal bpm; the show-core heads, room LED and glass fields and
  engine lasers cap only in the compiled plan (the lamps cap in wall time); the clubBooth JOIN point sits 1 stud off the
  console face (to check in E6's Play); ClubLightsRig and EclipseShadow have no test harness; the waiting guest shows
  DjNext through a held turn (B2B.upcoming, markNext); a visit stopped while the guest waits ends the set unplayed;
  Mix.server still requires ReplicatedStorage.DalbitClub statically through MixVenueProbe. E6's Play list adds G's
  runtime checks: a guest arriving mid-turn waits then plays after the release; event plus hold puts both B2B DJs at
  Wait[1] and Wait[2]; the guest-set flag clears at Out and on a Script restart.
- A turn ended on the 4 s silence fill right after the crossfader went to 0 (the hall's fill rule; may want the stadium's
  own judgement of "silence" from the show deck).
- Early warning "RigStadium (hanmadang): no music player for zone Hanmadang; the rig rests dark" (streaming at start;
  wording for a handed zone with no lit deck is also the house's).
- g2's (sent): DjLine disc label overflow and overlap with the DjLinePanel header (hud_overlap, desktop and phone); MixPanel
  DeckA.TrackRow long-title overflow; the Hotbar EdgeBox warning; MixDecks NudgeRelease refused at turn end; FrontJobs
  "HallDj has no post stand"; Tempo requests need `at`.
- g2's Lows: CROSSFADE set on the hall zone for one Work step before the counted claim marks it handed; REMOVE DJ reaches
  only the hall (to go venue-general through the registry).
- Item 182: the hall reference point is Plan.DJ_FRONT (no hall dance floor in Plan); `overDb` in Kit.Sound.PlacedLevel is
  the lever.
