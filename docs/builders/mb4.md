# mb4: the venue DJ (brief 61 items 140, 144, 146 to 148 and every later item touching the DJ role, line or panel at a venue)

**Builder:** g4, reporting to the director (`main`, session k-bbq-roblox; the gameplay director's session is folded
into it). Never to the user. Test place: TestPlace3 (placeId 115358272845375, Rojo port 34875); the director moves its
checkout.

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

**Worktrees** (session scratchpad `g4/`): `docs` (g4-docs2, docs-only landings), `vote` (g4-venuevote, the per-venue
skip-vote tests). No g4 branch is on origin. Safe to remove, every tip an ancestor of origin/main or of g4-wire (squashed
into main as g4-land): g4-docs, -fix, -land, -loud, -venue, -wire, -e1, -e2, -hold, -onair, -showdeck; their old worktree
folders are gone (prunable).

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

**Open items (deferred by the user, 2026-11-11: "defer future bugs to documented issues"):**
- Release half (TestPlace3, 2026-11-12, a Sonnet playtest): PASS the release 101.5 s after LEAVE (the held deck's end
  minus the hand fade), Handed false, ShowStands cleared and the next house track in one sample, stand 3's NPC back, Set01's
  lights back to DjStand alone. Not confirmed: stage-DJ lines resuming (no drop in the window). Documented, not fixed: the
  DJ swap (DjSwaps) fires on the release's track change and its clock was frozen in the hold, so stand 2's DJ walks down
  at once and the incoming one sets off only then, leaving the stand empty for the walk.
- The skip vote by stadium players only: not runnable live (one Play client, no second Player). Offline: g4-venuevote
  09032ee00 adds three item 148.4 tests to mix_venue_presence (two venue lines fed by MixVenuePresence as Mix.server does;
  a hall player can't vote on HANMADANG's DJ and back; a player who walks out before the vote is no voter); waits for
  land.sh.
- ECLIPSE (slice 4), surveyed 2026-11-12: E1 the MixVenues entry off, its MixVenueNames group (Word, PanelTitle, DjWord,
  EclipseMix/-Line/-Audio/-Console; proposed to g2), a club booth at Kit.ClubLife.B2B.Deck with a carried exit, presence by
  Room on zone Eclipse; E2 an event-night "closed" gate in g2's MixLineQueue/MixLineTurn; E3 the server on-air source
  shared from VenueHoldWire (matched by zone) into ClubLifeMusic, CueClock, ClubDance, and ClubLifeDeck reading Handed
  (club); E4 RigClub and ClubLightsRig reading MixOnAir, the analyzer wired at runtime (club; eclipse_proofs and
  rave_golden by hand); E5 retiring the EclipseDj chip and NEXT, SKIP, the pads and HYPE (DalbitWork, HUD, club); E6
  enable and one two-client Play (needs the user's second client; the last step). Nothing hashed; no movement-data
  procedure. The user's answers (brief 61 item 190, 105eea0e5): Hina steps aside to her spot beside the booth and
  animates only, no lines; the hand-over at once; on event nights players may still join the paused line, which resumes
  in order after, and the two guest DJs wait at the booth's two waiting spots while Hina is at her spot; the player is
  moved onto the booth from a JOIN point on the club floor and back, as HANMADANG; the cheer from good blends is the
  dancers' reaction only, no HypeCheer sound. E2's contract and E5's go to g2; E3 and E4's club edits to the director
  before they start; E4's proofs by hand in a director's slot.
- g2's conditions on ECLIPSE (2026-11-12): DjWord.Eclipse "ECLIPSE DJ" duplicates the EclipseDj chip's word only while
  the entry is disabled, so the change that enables ECLIPSE also retires the EclipseDj chip; "ECLIPSE DECKS" goes through
  MixVenues.panelTitle (g2's HudType.Label word-cut fit). g2 owns DalbitWork: E5 goes to g2 as a contract first (files,
  what is removed, what replaces each seam: WorkConfig's EclipseDj, the deckseats test, FrontRules/FrontJobs), g2
  reviews the diff before landing, and a folder's last file is never deleted without the Rojo folder check. E2's closed
  gate goes to g2 as a contract after the user's answers.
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
