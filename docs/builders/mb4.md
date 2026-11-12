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

**Worktrees** (session scratchpad `g4/`): `docs` (branch g4-docs), `venue` (branch g4-venue).

**Live on main:** nothing yet.

**In flight:** the offline HANMADANG build (registry, routing, show-deck rule, hand-over and hold, line and vote by
venue presence, tests).

**Open items:** the HANMADANG MOONLIGHT turn (after director-1's towerfix2 turn); ECLIPSE after HANMADANG.
