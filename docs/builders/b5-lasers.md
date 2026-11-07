# b5-lasers: the flash cap, rapid laser firing and tower shapes

The area: brief 46 items 61, 62, 64 and 72 (`docs/prompts/46-stadium-lights-lasers.md`). Item 71's groups are `LaserGroups`,
from the club area. Peers' laser and show knowledge: `docs/builders/b6-club.md`. `docs/builders/b5.md` is another area's.

**State:** everything is on main at fb9dd03b, reaching MOONLIGHT through Rojo, with no rebuild. Items 62, 64 and 72 have
no Play yet.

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

- **Play, items 62, 64, 72, nothing seen yet:** patterns play in drops, 24 lasers, mirrored X and V, the cut one beat before
  the bar and refire on the downbeat, beams stopping on real columns, a target tower not streamed in.
- **Play, item 61:** ECLIPSE STROBE BURST read 2.0 per lens per second in TestPlace2 against 40 starts in 4 s offline,
  cause unproven; rerun with the recipe: all lenses in one callback, log the rig's Cue. Stadium's rate after a3f4d4ba, the
  early panel close, the one-pill count and portrait emulation are unseen.
- **For a later Building rebuild (filed by the director):** drop the built `FlashMaxRate` attribute at
  `Build/init.luau:3742` and `Kit.Detail.FLASH_MAX_RATE`.
- `stadium_render_lasers.luau` is 1,269 lines, over the split limit for a suite: split it.
- A failed DataStore load gives a player default settings for that session, so reduce motion off; existing behaviour.

## Branches

All merged: `b5-46-flash`, `-notice`, `-seen`, `-burst`, `-burst2`, `-land`, `-fire`, `-shapes`. Worktrees under the
session's scratchpad can go.
