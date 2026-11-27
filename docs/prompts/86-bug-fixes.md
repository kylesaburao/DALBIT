# Brief 86: bug fixes (2026-11-27)

The user reported these bugs from MOONLIGHT. Each numbered item is the spec; fix only what it names (no other changes
in the same pass). Never change `HttpEnabled`, never load code over HTTP.

## 1. Hall music muffled in the hall; heard in the outdoor stretch

The user: "Hall music is muffled in the hall area, but seemingly fine further away. Furthermore, the hall music is
audible in the "outdoor" hall stretch of the bbq area."

The user's captures (local, not committed): `muffled.heic` on the user's Desktop shows the player beside the hall DJ
booth (the JOIN DJ LINE prompt) where the music sounds muffled; `fine.heic` on the user's Desktop shows the player
further off, between the hall floor and the BBQ tables, where it sounds fine.

Done when: in the hall the hall music plays clear (not muffled); in the outdoor hall stretch of the BBQ area the hall
music is not heard; everywhere else is unchanged.

## 2. Scissors handles placed wrong (table and tool icon)

The user: "scissors mesh on table and in tool icon is still incorrectly constructed with the handles placed
incorrectly". Earlier attempt: 2400c3842 (after the user's "Scissors weren't constructed correctly").

The user's capture (local, not committed): `Screenshot 2026-11-27 at 12.56.30 PM.heic` on the user's Desktop, the
scissors on the table's tool tray from above. It shows the two finger loops sitting apart from the blades, with a gap
and no shank joining them, and the pivot screw near the blade tips instead of where the handles meet the blades.

Done when: the table scissors, the held scissors and the tool icon are all built like real scissors: each finger loop
joins its own shank, the shanks cross at one pivot, and each blade runs from that pivot to its tip.

### Item 1 answers

- 1.1 (2026-11-27) The builder found the cause: the open-air stretch between the hall and the dining floor (the wind
  portal with the six terrace grills) is listed as a hall music room on purpose (README section 14, the Kit comment),
  so it plays the hall music. Asked what plays there once the hall music is gone, the user chose "Dining's quiet
  music". The rest of the main floor outside the restaurant's rooms (which also falls back to the hall music today) was
  not asked separately; the director's call: it takes the same fallback, Dining's quiet music, not the hall's.

### Item 2 answers

- 2.1 (2026-11-27) The builder measured the cause: the scissors model is right, but Roblox shows every uploaded table
  mesh turned 180 degrees about vertical in its slot (ids current, the mesh showing, not the parts). Asked how far the
  fix goes, the user chose "Fix all table items": one turn written into every table mesh's frame in the shared data,
  no re-uploads; the scissors, kettle, chopsticks and every other asymmetric item change in game, with a check that
  cooking, eating and gripping still act on the right end. The cosmetics share the exporter; whether they are turned
  too is unchecked and outside this item.

## 3. The music slider sometimes misses the hall music

Found in item 1's Play: the Mixer had filed the hall music player (Sound_Dj) under ambience instead of music, so the
music slider didn't move it. Likely cause (unconfirmed): `Mixer.client.luau` classifies a player once, by the music
tag, when it first wires it, and the server's Playlists `begin` adds that tag, so a client can wire it first. The
user (2026-11-27), after the director listed it: "Fix the additional faults you just described".

Done when: every music player is under the music slider whatever order the tag and the wiring arrive in.

## 4. Cosmetics may be turned like the table meshes

Found in item 2: Roblox's import turns uploaded meshes 180 degrees about y, and the cosmetics share the exporter
(`tools/meshes/lib/export.py`), so they may show turned too; unchecked. The user (2026-11-27): "Fix the additional
faults you just described".

Done when: each cosmetic mesh is measured; any that shows turned is shown as its accepted render, by the same kind of
fix as item 2.1 (no re-uploads where a frame turn does it).

## 5. Upload the missing cosmetic meshes

The user (2026-11-27), after the director reported the cosmetic tongs' mesh failing to load and the newest cosmetics
having no mesh ids: "please automatically upload the meshes - you have the capability". By `docs/ops/rules.md`
"Uploads are automatic": the agent uploads through Studio's `open_cloud_invoke`, records each id, never asks the user.

Done when: every cosmetic with a blank mesh id (cosmetics-new and the others the handoff lists) and the tongs mesh
that fails to load has a working uploaded id, shown in place of its parts version, turned like item 4's fix.

## 6. Taking the decks doesn't always work on the first press

The user (2026-11-27): "There's a bug (?) where the UI prompt to take the decks and actively become the DJ doesn't
always seem to activate on first press. Ideally it should flash with the "pending state" glow until the user becomes
the DJ."

Done when: one press of the take-the-decks prompt always makes the player the DJ (or shows why it can't); from the
press until the player is the DJ, the prompt shows the house pending look (`Kit.Display` PendingDelay,
PendingPulsePeriod, the pending outline; the UI spec's components 1.6), steady under REDUCE MOTION.

### Item 6 answers

- 6.1 (2026-11-27) The user: "this issue occurs for ALL dj areas (hall, ECLIPSE, HANMADANG)". Item 6 covers the
  take-the-decks press and its pending look at all three.
- 6.2 (2026-11-27) Cause (g4, offline test red then green): the venue console prompt limited every press by the
  3 s join gap, so a TAKE press just after JOIN was dropped silently, at all three venues. Asked whether a refused take
  shows a notice, the user chose "Yes: two notices": "DECKS BUSY, TRY AGAIN" when the decks are busy, "CAN'T TAKE THE
  DECKS" for the other refusals (seat refused, call-up expired), on the line card's existing notice spot.
- 6.3 The director's call (no new value): a take press the server drops is answered by republishing the player's line
  state, so the pending look ends on any answer; no timeout.

## 7. The DJ line's other faults, fixed as general cases

Found in item 6's Play: a JOIN at one venue while on the decks at another is refused with only a server warning; a
player teleported away from HANMADANG stayed on the decks; the DECKS panel's disc button only closed the panel, with no
way to leave the decks from it (the HUD's CLOCK OUT worked). The user (2026-11-27): "fix all of these issues but
handle them from general cases rather than quick patches" and "A player who moves far away from a DJ controller should
automatically be kicked out of the active DJ role".

- 7.1 Asked what counts as far away, the user chose "Leaving the venue": the role ends when the DJ leaves that venue's
  area (walking out or teleporting), by the venue areas the game already has; no new distance.
- General cases (the director's reading of "general cases"): every refused line or decks action tells the player why,
  through one path (item 6.2's notices are instances of it); the DJ role is held only while its rules hold (in the
  venue, present), checked in one place, so every way of leaving ends it the same way; every way the player asks to
  leave the decks (panel, HUD, prompt) goes through one leave path.

Done when: each of the three found faults is fixed by those general paths at all three venues, with offline tests per
rule, and one Play case per changed behaviour.
- 7.2 (2026-11-27) The cross-venue JOIN refusal reads "LEAVE THE DECKS FIRST" (the user's choice).
- 7.3 Other silent refusals: the user chose "Only those a press causes": a notice for each refusal a player's own press
  causes and can't already see on screen; the builder proposes the words, which go to the user before they ship.
- 7.4 On the decks, the DECKS disc and the deck prompt (reading LEAVE THE DECKS) both open the existing LEAVE THE
  DECKS? confirm (LEAVE / STAY) (the user: "Ask to confirm").
- 7.5 The director's calls: a deck holder whose character is present outside the venue's area ends at the first
  presence tick; waiting and called-up players, and a respawn with no character, keep the existing out-of-area grace.
- 7.6 (2026-11-27) The user approved the refusal words ("Approve all"): Barred "REMOVED BY VOTE, TRY LATER",
  AlreadyQueued "ALREADY IN THE LINE", NotCalled "NOT YOUR TURN YET", Busy "DECKS BUSY, TRY AGAIN", NotInHall "COME TO
  THE BOOTH", Handover "HANDOVER UNDER WAY", Blocked "CAN'T PAIR WITH THEM NOW", NoInvite "INVITE EXPIRED", OtherVenue
  "LEAVE THE DECKS FIRST"; Expired keeps "CAN'T TAKE THE DECKS". The rest stay silent (the panel shows them or no press
  reaches them).
- 7.7 (2026-11-27) A deck holder's notice shows in the DECKS panel header's tag spot, the same tag look and duration
  as the DJ LINE panel's notice (the user: "DECKS panel header").
- 7.8 (2026-11-27) After the pre-Play review, the user chose:
  - an invite the guest can't take tells the host, about the guest: "THEY'RE NOT AT THE BOOTH", "THEY'RE BUSY",
    "THEY CAN'T DJ NOW" ("Yes, about the guest");
  - one console prompt per state: OPEN DECKS while the DECKS panel is closed, LEAVE THE DECKS while it is open ("One per
    state"); the prompt reads LEAVE THE DECKS as in 7.4;
  - STAY in the LEAVE THE DECKS? confirm keeps the player on the decks and closes the panel ("STAY closes it");
  - a notice arriving while the DECKS panel is closed opens the panel ("Panel opens").
