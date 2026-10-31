# Item 16: the ECLIPSE dances (record)

Brief `docs/prompts/18-qol.md` §5 items 16, 20, 25, 27 and 28 (b1); decisions: `docs/DECISIONS.md`
"Item 16" 16-1 to 16-17; branch `dance`. Script, Kit and animation sources only.

## The contract

- **Moves** (`Kit.ClubLife.Moves`): Hard = Hakken, Jumpstyle, RunningMan, TStep, Stomp, FistPump, Shuffle,
  Jump; Club = Jacking, CuttingShapes, BerlinSway, Bounce, TwoStep, ArmSway, Spin; Arms = HandsUpWave,
  Liquid (the uploaded arm wave, file name Glowsticks). JumpstyleMirror is the pair's partner half only.
  The old Shuffle stays.
- **Tempo**: every dance, old and new, plays at the playing ECLIPSE track's tempo (`Tempo_<key>`, b3's
  `Kit.ClubLife.Tempo`), its beat 0 (`DanceBeats` phase) on the track's grid counted from the cue map's first
  cue. `DanceTempo.speed` = bpm over the move's authored tempo (120 BPM for every ECLIPSE animation), folded
  by `TempoFold` {1/sqrt 2, sqrt 2}.
- **Mix** (`Kit.ClubLife.Mix`): hard track 70% Hard, 20% Arms, 10% Club; club track 70% Club, 20% Arms, 10%
  Hard. For one phrase after a drop the hard share rises by `DropLift` 0.2, on a hard track or in the event
  only (`DanceTempo.hyped`).
- **Crowd moments**: on a b3 peak (the drop signal's `peak`), every peak in the event, else `MomentChance`
  (about 0.44, from `MomentEvery` and `MomentPeaks`); 50% to 100% of the free dancers, every clubber; Jump
  on a hard track, HandsUpWave on a club one, for `MomentBeats` 8.
- **Pairs**: NPC Jumpstyle pairs at `PairRate` {event 2, normal 0.25} a minute; players' Jump pair on the
  wheel's HARD page shows a JOIN prompt within `PairRange` 6 studs (`DanceSession`).
- **Glowsticks**: gear over any dance, a toggle in the DANCE panel and a chip on the wheel's CLUB page
  (server-side, `Kit.Emotes.RemoteSticks`); NPC `StickShare` {normal 0.15, event 0.35} a stint, `StickClubber`
  2; a UvViolet Neon stick in each hand, one small PointLight a dancer.
- **Speed** (item 33, replacing item 28's 1.4x snap): club tracks on a normal night play at the track's tempo
  (`DanceTempo.speed`). On a hard track or in the event (`DanceTempo.hyped`) each animation runs one loop in
  `Kit.ClubLife.HardCycle` track beats: double time (half its beats) for Hakken, RunningMan, Shuffle, Stomp
  and FistPump, its own beats (whole-beat) for every other move and the DJs' animations; `MaxRate` (2 sqrt 2,
  2.83) doubles a cycle that would run faster. Every loop starts on a beat (a bar's downbeat for 4 beats or
  more) from `DanceTempo.position` and is phase-locked every `LockTick` by a speed nudge (`DanceTempo.steer`,
  `LockGain` 1 within `LockClamp` 0.1), for the crowd, the DJs' loops and the players. A per-beat root dip,
  `DanceBounce` on each client, adds energy while hyped. A player's slider picks half time, the cycle or
  double time while hyped. A name `DanceBeats` lacks (the lounge's Drink and Toast) plays at 1, unlocked.
- **Owners**: ClubDance and DanceTempo b1's; the drop signal's publisher (ClubLife) b4's; cue peaks and
  tempos b3's. The wheel's HARD and CLUB pages; the DANCE disc's headings HARD, CLUB and ARMS, scrolling.
- **Upload**: `studio/anim/out/Hardstyle` by Rojo into `ServerStorage.DalbitAnims.Hardstyle`.

## The tempo table

Rate is `DanceTempo.rate` for a 120 BPM move (every ECLIPSE animation; no fold applies in this range). "Whole
beat" is a club track on a normal night, and while hyped (hard tracks always, every track in the event) every
move but the double-time five; "double time" is those five while hyped (Hakken, RunningMan, Shuffle, Stomp,
FistPump), all under `MaxRate` 2.83.

| Track key | Set | BPM | Whole beat | Double time |
|---|---|---|---|---|
| `MusicEclipse` | club | 120.00 | 1.0000 | 2.0000 |
| `EclipseDarkTechno` | club | 122.00 | 1.0167 | 2.0333 |
| `EclipseDarkHouse` | club | 122.00 | 1.0167 | 2.0333 |
| `EclipseTechnoPulse` | club | 126.17 | 1.0514 | 2.1028 |
| `EclipseMinimalTechno` | club | 127.21 | 1.0601 | 2.1202 |
| `EclipseIndustrialHeartbeat` | hard | 133.02 | 1.1085 | 2.2170 |
| `EclipseAcidWasteland` | hard | 138.90 | 1.1575 | 2.3150 |
| `EclipseGravityPulse` | hard | 144.18 | 1.2015 | 2.4030 |
| `EclipseDarkMatter` | hard | 150.00 | 1.2500 | 2.5000 |
| `EclipseHardstyle` | hard | 151.00 | 1.2583 | 2.5167 |

## Play results

TestPlace2 on f9ac69d (the branch before items 27 and 28 and the drop-lift rule):

- All 10 animation ids' product names match their `Kit.ClubLife.Anim` keys and are owned by the DALBIT group.
- Every NPC's playback speed was within 0.01 of `DanceTempo.speed`: 1.0167 at 122 BPM, 1.2015 at 144.18.
- The mix on a club track: Club 65%, Hard 19%, Arms 15% (Kit: 70, 10, 20; one sample, the Hard share ran over
  its 10%). On a hard track in event mode: Hard 86%, Arms 11%, Club 3% (Kit: 70, 20, 10, with the drop lift
  to 90 / 7 / 3 for a phrase).
- A crowd moment: 80% of the dancers threw their hands up within 1 s and returned after `MomentBeats`.
- 3 Jumpstyle pairs at 4.1 to 4.9 studs, facing each other (dot product of their facings -1), no drift.
- The B2B DJs appeared in the booth.
- The wheel was dead on load (`DANCE_SHOWN` undefined); fixed by 57e5cc3, in the branch at c88e31a.
- Not tried: the player pair's JOIN with two clients.

Re-check on c88e31a (TestPlace2): the wheel loads with no errors; the GLOWSTICKS toggle works on the wheel and the DANCE panel, held through a dance, a walk-off and dance changes; on EclipseHardstyle (151) every crowd, DJ and player speed matched DanceTempo with 0 mismatches. The event-on stick share stayed near the normal one because sticks were drawn per stint only; fixed in 9850057 (re-drawn when the mode changes, tested offline). The club-track Hard share of 19% in the first Play came from the drop lift then applying on club tracks; it applies on hard tracks and in events only since c88e31a.
Live from main bdd20f9 (items 33 and 34 included) without a Studio check of that commit: the user's call ("I think it's fine to just publish"). Unchecked in Studio: the DANCE panel's tabs on screen, DanceBounce's root dip, and the phase lock's AdjustSpeed replication.

## Captures

Taken in the f9ac69d Play run, before item 27: the disc then lists GLOWSTICKS as an Arms dance chip, where
the branch now has the LIQUID dance and the separate GLOWSTICKS toggle.

- `docs/context-captures/item16-dances/item16-disc.jpg`: the DANCE panel, its HARD, CLUB and ARMS headings.
- `docs/context-captures/item16-dances/item16-sticks.jpg`: a dancer holding a violet stick, the chip lit.
- `docs/context-captures/item16-dances/item16-wheel.jpg`: the wheel's HARD page (page 3 of 5).

## Commits (`git log --oneline b4d355e..HEAD`)

- Animations: c24809f (the ten dances, the generated DanceBeats), 777367b (`out/Hardstyle`), 64f0c17
  (`HARDSTYLE_DIR`), 3065573 (the uploaded ids), ffe12b8 (Glowsticks is Liquid, `FILE_NAMES`).
- The crowd: 595ed6a (ClubDance, DanceTempo, Kit.ClubLife moves), 04652fb, e57b3b3, a0d645a, 7a62881
  (favourites removed), f9ac69d (`DanceTempo.snap` and `lock`), 18eddfb (glowsticks as gear for the crowd).
- The players: e904800 (HARD and CLUB pages, tempo, paired Jumpstyle), 57e5cc3 (glowsticks as gear, the
  `DANCE_SHOWN` fix).
- b3's peaks and tempos: 18034cd. b4's drop signal and DJ speed: 07e4ed6, 83e16bf, 0041b93, 195afac,
  70abe45.
- Speed and lift: d15b4e9 (`DanceTempo.hype`, one speed for everyone), a7590ec (the drop lift only on a hard
  track or in the event).
- Head: c88e31a (origin/main merged).
