# mb4: the venue DJ (brief 61 items 140, 144, 146 to 148 and every later item touching the DJ role, line or panel at a venue)

**Builder:** g4, reporting to the gameplay director (`main`). Never to the user.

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

**Worktrees** (session scratchpad `g4/`): `docs` (g4-docs, docs-only landings), `land` (g4-land, the squashed landing of
g4-wire). The task branches g4-venue, -showdeck, -hold, -onair, -e1, -e2, -wire, -loud are folded and can be removed.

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

**Open items:**
- The one two-client Play run at HANMADANG (ask the director first): a call-up and carry, a blend by each method with the
  bass-swap switch, tempo at +8 and -8 with the show and dancers in time, a vote by stadium players only, the hand-back,
  the NPCs returning to their rotation.
- g2's Lows: CROSSFADE set on the hall zone for one Work step before the counted claim marks it handed; REMOVE DJ reaches
  only the hall (to go venue-general through the registry).
- ECLIPSE after HANMADANG (prep section 7 slice 4; items 146.3 and 146.4).
- Item 182: the hall reference point is Plan.DJ_FRONT (no hall dance floor in Plan); `overDb` in Kit.Sound.PlacedLevel is
  the lever.
