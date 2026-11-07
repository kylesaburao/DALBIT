# b5-lasers: the flash cap, rapid laser firing and tower shapes

The area: brief 46 items 61, 62, 64 and 72 (`docs/prompts/46-stadium-lights-lasers.md`). Item 71's groups are `LaserGroups`,
from the club area. Peers' laser and show knowledge: `docs/builders/b6-club.md`. `docs/builders/b5.md` is another area's.

**State:** items 61, 62, 64, 72, 76 and 79 are on main, reaching MOONLIGHT through Rojo with no rebuild. Seen in Play: items 62, 64, 72 (one track), item 76 (one track, MOONLIGHT, 8f69fed7) and STROBE BURST in both venues. TestPlace2's built ClubRig is an old full script reading `FlashMaxRate` 3, so its ECLIPSE flash rates aren't valid until a rebuild.

## What's live

- **Flash cap (item 61).** `Kit.Detail.FLASH_CAP_RATE` 10 through `Show.Flash.MaxRate`, and `FLASH_CALM_RATE` 3 through
  `Show.Flash.CalmRate`, the floor every fade, ramp, lead and half-time beat count keeps. `Comfort.flashRate` picks by
  reduce motion, which still shows no flashes. STROBE BURST's gates carry the frame's overshoot (`ClubRigLook.startFlash`;
  stadium `StadiumLightsRules`, one rise each period).
- **Notice.** `FlashNotice` and `FlashNoticeRules`, three forms in `Kit.Settings.FlashNotice`, once per venue per player,
  saved as a hidden `FlashSeen_<venue>` setting once the pill has been in view for `ToastSeconds` in all.
- **Rapid firing and tower shapes (items 62, 64).** `Show/PatternPlan` picks phrases; `rapid_fire` and `tower_shapes` are
  looks in `Show/Lasers` and `LaserLooks`; `TowerShapes` aims 5 still beams at the top third of the target's nearest column, from the floor's height
  (never below `Production.LaserWall.Z`); each tower's 3 lasers take turns on 8ths (`sequenceStep`, item 76). Frames with `shape` or `limited` skip item 71's render gate.
- **Item 76.** Each tower's 3 lasers take turns on 8ths (`patterns.sequenceStep`), one lit, all 8 towers together: 8 lit, 40 beams. Fans hold still across the top third (`TowerShapes.topShare`, base z 0, top z 83.333, low end z 55.555). A refused step holds the previous laser. Reduce motion: laser 1 of each tower, steady.
- **Item 79.** `fire_random` draws per mirror pair (`Projector.pair`, from `LaserGroups.Entry.pair`), so partners light together. A mirror is -x per pair across that pair's own plane: offline 0.0000 degrees against the mirror plane, about 40-60 against a point reflection through the centre, which is the wrong test.
- **Share (item 72).** `hardShare` 0.5: on a hard track, peak phrases, then drops loudest first, then others loudest first;
  calm rows (Rest, Nocturne, Orbit, Void, Afterglow) only inside a drop.

## Measured offline (not Play)

- Hard tracks' share of the song, fire plus shapes: 36% to 56%, most about 50%. PlainHardstyle (36%) and Legendary (42%) are
  under half because calm rows and BASELINE leave only 36.6% and 43.2% of their cue time.
- Per family over 33 tracks after item 71: chase 0.23 on-rate per beam per second, lit 2%; alternate 0.68, 5%; random 0.68,
  5%; burst 1.40, 11%; shapes 0.045, 32%. White about 10% of fire time, 2% of shapes.
- 16ths reach the music's rate up to 150 bpm; 155 bpm and over play 8ths.
- At most 24 lasers and 3 beams outside bursts, 5 beams for shapes; whole-rig bursts (72 lasers, 5 beams) only in a major
  drop's `allAccent` window, by code read.
- Shapes: 800 of 800 beams on target per shape by segment vs box. Cross chords miss the centre by 21-33 studs and octagon
  sides run 90-218 studs, because the towers are unevenly spaced.

## Open

- **Post-delivery list (the user deferred these for item 76):** `pattern_probe` for the sequence and 1 beam; 8 and 40 across all hard tracks; room-wide accepted and refused onsets during shapes. Rates under "Measured offline" predate item 71's 1 beam.
- **Play, item 61:** early panel close, one-pill count and portrait emulation are unseen.
- **For a later Building rebuild (filed by the director):** drop the built `FlashMaxRate` attribute at
  `Build/init.luau:3742` and `Kit.Detail.FLASH_MAX_RATE`.
- A failed DataStore load gives a player default settings for that session, so reduce motion off; existing behaviour.

## Branches

All merged: `b5-46-flash`, `-notice`, `-seen`, `-burst`, `-burst2`, `-land`, `-fire`, `-shapes`, `-turns`, `-pair`. Worktrees under the
session's scratchpad can go.
