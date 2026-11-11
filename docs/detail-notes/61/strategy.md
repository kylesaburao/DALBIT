# Brief 61 item 39: roles, retention and monetization strategy (a proposal)

Builder mb2, 2026-11-10, from two Opus planners who ran an automated exchange (propose, critique, revise) until both
declared CONVERGED: roles-planner (the player role system) and retention-planner (first session, return loops, pacing,
monetization). The user's words: "Have a builder work with 2 opus agents that constantly communicate to each other to
plan out the player role system, in-depth monetization and game playstrategy. How to optimize and enable player session
retention and return, etc." and "They should have an automated discussion."

Nothing here is decided until the user answers through m1. "Exists" means found in code or docs (cited); "new" means
not built anywhere. Marks: **[CHANGES ANSWER n]** where a point would change one of brief 61's answers 1 to 24;
**[CHANGES 6c n]** where it changes an earlier `docs/detail-notes/6c-design.md` decision. MOON numbers marked "est."
are to be measured in item 37's Play run.

## Summary

- **Roles keep answers 9 to 12.** Pay is flat in every role (JOB 5, SHIFT 50, as `Kit.Profile.Earn` has it): a busy
  15-minute shift earns about 95 to 120 MOON (est.) in any role, so a role pass buys a role's fun, never a better rate. Skill
  pays in ranks, titles and looks.
- **Two gaps found in the unmerged shift code** (`origin/6c2-builder5`): COAT CHECK, SECURITY and VIP HOST have no jobs,
  so these free roles could never earn SHIFT, and the ECLIPSE bar has work only when players order. The proposal adds
  front-role jobs (TAKE COAT, WAVE IN, WELCOME, SEAT VIP, POUR TOWER) and NPC orders at the ECLIPSE bar while a player
  tends it.
- **Progression per role:** ranks NEW, REGULAR (5 shifts), SENIOR (15), LEAD (30), with the rank word on the ON SHIFT
  pill, brass then gold piping, a LEAD title and +25 MOON per rank-up. A first-ever shift pays after 5 minutes (FIRST
  SHIFT). A free TRY shift per locked role is the one point that touches answer 9.
- **Player with player:** TEAM, +5 MOON to every player in a cook, pass, carrier, diner chain of at least two players,
  with the cook's name on the tray.
- **DJ and chef as game systems, phased:** DECKS now (brief 61), then MIX (beat-matched drops and rated sets) and THE
  LINE (timed station steps, PERFECT dishes), then TABLESIDE GRILL. A Hanmadang stadium player DJ is undecided (the user never ruled it NPC-only).
- **First session:** FIRST NIGHT, a six-step checklist that teaches by doing (sit and order, eat, toast, buy an item,
  work a shift, find ECLIPSE), 200 MOON in all. By minute 15 the player owns an item they chose, by minute 25 they have
  worked a shift, and they end the hour holding about 440 MOON.
- **Return loops:** a GOALS tab with TONIGHT (three daily goals, 80 MOON), THIS WEEK (five goals, 300 MOON), NIGHTS OUT
  milestones that never reset (no streak to lose), photocard set rewards, WITH FRIENDS +10 a meal, and four new MOON items
  a month (NEW IN SHOP). Event nights stay per server and set session length.
- **Pacing:** a free evening earns about 195 MOON from play, about 350 with goals. With goals a free player unlocks the
  bartender in session 3 (about 2.3 h), the cook in session 7 and the DJ in session 14 (about 10 h); both passes together
  shorten that to sessions 1, 3 and 7.
- **Monetization fit:** no purchase prompt ever opens by itself; offers show only where the player is already looking
  (STORE, a SHOP card's Robux price, a dimmed photo row, a locked role's UNLOCK row with MOON progress first). Nothing
  random is ever sold. Goal rewards are never multiplied by the passes.
- **22 questions for the user** close the document, each with a recommended option first.

## Roles

### Where shifts stand

- Player shifts were built on `origin/6c2-builder5` and never merged (answer 24). On main, `Profile.server.luau` keeps
  its `Shifts.clockIn`, `Shifts.job` and `Shifts.clockOut` seams "unhooked until 6c2", so today a job and a shift pay
  nothing. Brief 61 item 34 ports them.
- The pay rules exist in `ProfileRules.job` and `ProfileRules.clockOut`
  (`studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau`) and in `Kit.Profile.Earn`:
  - JOB pays 5 MOON per job.
  - SHIFT pays 50 MOON at clock-out when the player was clocked in at least 15 minutes and did at least 3 jobs
    (`Kit.Profile.Shift`). It is earned again on every qualifying clock-out, with no daily cap (6c item 17).
  - VIP (1.5x) and Double MOON (2x) multiply both, because they are play earnings (m1's decisions list).
- The 15 WORK chips, the uniforms, the cook steps, the bar recipes and the DECKS rules are on the branch in `Kit.Work`
  (Chips, Verbs, Uniforms, Cook, Bar) and in `DalbitWork` (WorkRules, JobRules, DeckRules, Jobs, Decks, Uniform, Work).
- A player takes jobs from the same Service queue (`studio/npc/Service.luau`) as the NPC they stand in for, and that
  NPC walks out through the service lift (6c item 2).
- Ignored jobs are handled on the branch as follows (6c item 4):
  - A job a player holds without stepping on it for 45 s (`Kit.Work.HoldSeconds`) goes back to the NPC colleagues.
  - A job that only players' entries could take is finished by the house after 90 s (`CoverSeconds`).
  - After 5 minutes idle the player is softly clocked out (`IdleSeconds`).
- **A gap found in this study:** on the branch, the chips VIP HOST, SECURITY and COAT CHECK have `jobs = {}`. Their jobs
  waited for 6b2's coats and celebrity fans (`docs/detail-notes/6c/6c2-plan.md` item 8 on the branch), and the coat flow
  was never built. Because SHIFT needs 3 jobs, these three free roles cannot earn SHIFT today. That undercuts answer 9's
  intent ("a new player earns MOON by working from the first day"). The new jobs below fix it.
- **A second gap:** the ECLIPSE bar works only for players. The comment on `Kit.Npc.Staff` says ECLIPSE's NPCs order
  nothing, so its bartender's only jobs are players' orders. The fix is below.

### Pay: flat, sized by job supply

- **Pay is the same for every role**: JOB 5, SHIFT 50. A skilled role is more fun, not better paid. A role pass
  (149 to 299 Robux) unlocks a role; it never buys a higher earning rate (answer 2: "Looks, fun, soft perks"). Quality
  (a PERFECT dish, a right drink, a GREAT SET) pays in titles, looks and rank, never in MOON.
- **Target**, agreed with retention-planner: a busy 15-minute shift earns 100 to 130 MOON (7 to 9 MOON a minute). That
  is about one job every 60 to 90 seconds, against a diner's ~4.5 MOON a minute, so working beats eating a little and
  never by 3x.
- If the Play run (item 37) measures any role above ~10 MOON a minute, the user is asked whether JOB drops to 4 (no
  caps).
- **Supply today:** `Kit.Npc.ArrivalGap` (15 to 35 s) brings about 2.4 NPC parties a minute house-wide. Each estimate
  below is to be measured in Play.

| Group | Chip (Kit.Work) | Free or locked | The NPC replaced (Kit.Npc.Staff) | Where (Plan key) | Prompts | Jobs per busy 15 min (est.) | MOON per busy 15 min |
|---|---|---|---|---|---|---|---|
| FRONT | HOST | free | Host | `HOST_DESK` | GREET, SEAT on the host tablet (6c 14) | 12 to 14 | 110 to 120 |
| FRONT | VIP HOST | free | VipHost | `VIP_HOST_STAND`, `VIP_LEDGE` | new: WELCOME, SEAT VIP, POUR TOWER (below) | 10 to 12 | 100 to 110 |
| FRONT | SECURITY | free | Security | `SECURITY_PODIUM` | new: WAVE IN; HOLD BACK (6c 15) | 10 to 12 | 100 to 110 |
| FRONT | COAT CHECK | free | CoatCheck | `COAT_CHECK` | new: TAKE COAT, RETURN COAT (6c 15) | 10 to 12 | 100 to 110 |
| FLOOR | SERVER | free | ServerSouth, ServerNorth, ServerTerrace, ServerEastWing | pickup at the pass, `KITCHEN_PASS` | TAKE TRAY, DELIVER (6c 10) | 10 to 12 | 100 to 110 |
| FLOOR | LOWER SERVER | free | ServerLowerA to D | pickup at the lower service lift, `SVC_DOOR_LOWER` | TAKE TRAY, DELIVER | 10 to 12 | 100 to 110 |
| FLOOR | RUNNER | free | ServerFloater, ServerDining | `KITCHEN_PASS`, the 151 service lift `SVC_LIFT` | RUN, TAKE TRAY, DELIVER | 10 to 12 | 100 to 110 |
| BARS | GLASS BAR | bartender | GlassBartender, GlassBartenderB | `GLASS_BAR_PICKUP` | MIX (2 to 4 taps, then SHAKE, STIR or POUR; 6c 11), TAKE TRAY, DELIVER | 9 to 11 | 95 to 105 |
| BARS | UMBRA BAR | bartender | UmbraBartender | `UMBRA_BAR` | MIX, TAKE TRAY, DELIVER | 9 to 11 | 95 to 105 |
| BARS | CART | bartender | CartBartender | `CART_BAR_POST` | MIX, TAKE TRAY, DELIVER | 9 to 11 | 95 to 105 |
| CLUB | ECLIPSE BAR | bartender | ClubBartender, ClubBartenderB | `SERVICE_BAR` | MIX, TAKE TRAY, DELIVER, plus new NPC bar orders | 9 to 11 | 95 to 105 |
| KITCHEN | COOK | cook + pass | CookA, CookB | `KITCHEN`, `BUTCHER` | COOK at the rail, then the station steps (6c 8) | 11 to 13 | 105 to 115 |
| KITCHEN | PASS | cook + pass | PassCook | `KITCHEN_PASS` | PLATE (match and CALL, 6c 9), RUN | 11 to 13 | 105 to 115 |
| CLUB | HALL DJ | DJ | HallDj | `DJ_CONSOLE` | DECKS (6c 12) and the new DROP job | 10 to 11 | 100 to 105 |
| CLUB | ECLIPSE DJ | DJ | Hina steps aside (6c 13; a seat chip, no NPC entry) | `DJ_CLUB` | DECKS and the new DROP job | 10 to 11 | 100 to 105 |

- **One evening.** A shift is about half of an evening's MOON (6c item 24 puts an evening at 150 to 200).
- **Unlock pacing** is retention-planner's final model, which roles-planner co-signs.
  - A base evening is about 195 MOON: two meals (~70), one 15-minute shift (~100), DAILY 10 and a star (15). With its
    goals, an evening is about 350.
  - Session 1 ends with about 440 MOON held.
  - The cumulative unlocks (bartender 1,000, then cook for 2,500 in all, then DJ for 5,000 in all) come at these
    sessions:

  | Player | Bartender | Cook | DJ |
  |---|---|---|---|
  | Free, with goals | session 3 (~2.3 h) | session 7 (~5 h) | session 14 (~10 h) |
  | Free, no goals | session 5 | session 13 | session 26 (~18 h) |
  | VIP | session 2 | session 6 | session 12 |
  | Double MOON | session 2 | session 4 | session 9 |
  | VIP and Double MOON | session 1 | session 3 | session 7 |

- Rank-up and TEAM MOON are small extras on top and are not counted in the table.

### New jobs, so every free role can earn (all new)

- **COAT CHECK** (6c item 15's coats, built now; vestibule counter `COAT_CHECK`):
  - Some of the club NPCs arriving through ECLIPSE's crowd flow (`studio/club/CrowdFlow.luau`) stop at the counter
    while a player is on the chip. With no player there, they walk past as they do today.
  - TAKE COAT hangs the coat on the rail with a ticket number. RETURN COAT, when that NPC leaves, takes it down. Each
    is a job.
  - Players arriving get GIVE COAT (6c 15).
  - The rail fills and empties visibly.
  - At most one coat arrival every 60 s per attendant, so the role sits in the pay band rather than above it.
- **SECURITY** (podium `SECURITY_PODIUM`):
  - WAVE IN: an arriving NPC group waits a moment at the podium, and WAVE IN lets it through, with a nod from the
    group's first member. It is a job, at most 1 every 60 s.
  - HOLD BACK on a celebrity's fans during a visit (6c 15; the fans and photographer of the celebrity visits exist,
    Workspace.README "Celebrity visits": 2 to 4 fans and a photographer wait in the main lift lobby and beside the host desk, so security walks up from the club for it). The fans step back with a pout.
  - A group nobody waves in walks in by itself after 20 s, so nothing ever stalls. A player can never be held, blocked
    or ejected (6c 15).
- **VIP HOST** (stand `VIP_HOST_STAND`, ledge `VIP_LEDGE`):
  - WELCOME: the first time a guest (NPC or player) steps onto the ledge, a bow and the line. It is a job, at most 1
    every 60 s.
  - SEAT VIP: a celebrity party or an NPC party headed for the VIP booths (`VIP_BOOTH_X`) is walked to its booth, the
    same flow as the host's SEAT.
  - POUR TOWER: when a VIP-booth table orders the free champagne tower (Workspace.README "Bar tablets and the champagne
    tower"), the VIP host may take its STACK and POUR.
  - It respects answer 21's booth hold: nobody is ever moved.
- **ECLIPSE BAR**: while a player tends the bar, about one club NPC in 20 walks to `SERVICE_BAR` and orders a drink from
  the ECLIPSE list. This is new; today ECLIPSE's NPCs order nothing (`Kit.Npc.Staff` comment). With no player there,
  nothing changes.
- **DJ, the DROP job**:
  - On 6c2, a DJ's job is one per track played (`tracksPlayed`), about one every 3 to 4 minutes, roughly half the band.
  - New: a job for each track the DJ queued with NEXT that plays.
  - New: a job for a DROP, the RISER pad landed on a phrase start (the club's shared beat and phrases, `ClubBeat` via
    `ClubLifeState`), at most 1 every 120 s.
  - SKIP never pays.
  - Together this is about one job a minute, inside the band, never above the floor roles.

### What each role plays (the 6c design, with this proposal's changes marked)

- **HOST** (6c 14): GREET at the desk plays the bow and the house line. SEAT picks a table on the host tablet, and the
  party walks there itself. Parties of players get TABLE FOR N (6c 32), and the player host seats them too.
- **SERVER, LOWER SERVER, RUNNER** (6c 10): trays only. TAKE TRAY at the pass (or the lower service lift), then DELIVER
  at the table. The runner also RUNs lower trays into the service lift on 151. A tray called at the pass glows for 8 s
  (`Kit.Work.Pass.CallGlow`). Refills, grate swaps, clearing, the check and grill help stay NPC jobs.
- **BARTENDER** (6c 11): MIX opens the mixer with the drink: 2 to 4 taps from the back-bar set, then SHAKE, STIR or POUR.
  A wrong drink still goes out, looking off (wrong colour) or cloudy (wrong method). AFTER DARK's recipes appear at UMBRA
  once the player holds UMBRA FOUND (6c 31). The ECLIPSE bartender wears the black vest; the cart's wears the towel and
  headband.
- **COOK** (6c 8): COOK at the ticket rail takes the oldest ticket. Then the station's steps follow: SLICE and PLATE at
  the butcher block; ADD, SIMMER (hold 3 s) and LADLE at the range; FRY, FLIP and PLATE at the griddle; ASSEMBLE at the
  cold station; SCOOP; WHISK and STEAM; BREW.
- **PASS** (6c 9): tap a plate under the heat lamps, then its ticket on the rail, then CALL. The bell rings and the tray
  glows for a server or runner.
- **DJ** (6c 12, 13): the DECKS panel:
  - NOW PLAYING with its time, NEXT from the zone's list, SKIP, the pads FILTER, ECHO and RISER, and HYPE (the crowd
    cheers; in ECLIPSE, a camera shake).
  - The ECLIPSE chip opens any time outside events: Hina steps aside and hypes by the booth. It is FULL during B2B
    events.
  - The admin STAFF music tools override the panel.
  - **CROSSFADE is to be checked.** Each zone plays one track at a time on one shared music clock, and ECLIPSE's saved
    shows follow that clock (briefs 41 and 45). A 4 to 16 s overlap of two tracks is new against both.
  - Recommendation: ship the ECLIPSE deck with CROSSFADE off until a check shows the saved shows can follow an overlap;
    the HALL DJ keeps it.
  - NEXT picks only tracks already on the zone's list, which already have saved show data, so the movement-data
    procedure is never triggered.
- **FRONT roles**: as in the new jobs above. None of them can block, eject or touch a player (6c 15).

The rest of 6c holds: the uniform piece goes over the player's own outfit (6c 6), there is no failing and no firing, and
nobody is ever restricted.

### Player with player: the TEAM bonus (new)

- **TEAM** is +5 MOON (toast "+5 MOON TEAM") to every player in a dish's or drink's chain, once per dish, at most 1 a
  minute per player. Retention-planner co-signed it as the main social pull for working.
- A chain is the hands one order passes through: a player cook, then a player pass, then a player server or runner,
  then a player diner.
- It needs at least 2 distinct players in the chain, for example:
  - cook to server;
  - server to diner;
  - bartender to diner.
- A carrier delivering to their own seat does not count.
- It is play, so VIP and Double MOON multiply it.
- Supporting cues (all new; a name shown is the display name, as the GIFT FROM toast already shows it, and points and
  stats stay private, 6c 23):
  - A tray carried for a player diner carries a small card naming its cook ("FROM THE KITCHEN: <NAME>"). This uses the
    gift card look of 6c 28's SEND.
  - The pass's ticket shows a moon glyph when its table holds a player, so the kitchen sees who it is feeding.
- Retention-planner's goals add a social goal, FEED A PLAYER (deliver a tray to a seated player).

### Interaction with NPC staff

- Each chip stands in for named NPCs (`Kit.Work.Chips` names), as the table above lists. Taking a chip retires its
  first free NPC, which walks into the service lift. Clocking out brings it back (6c 2). A chip is FULL when all its NPCs
  are replaced (6c 3).
- NPC colleagues pick up what a player leaves (45 s hold, then the house's 90 s cover). A player who wanders off never
  costs a table its food, and the player is never told off.
- Hina steps aside for a player ECLIPSE DJ and hypes by the booth (6c 13). The stadium's 7-DJ roster: a player DJ there is undecided
  (below).
- A new staff line: when a player clocks in beside working NPCs of the same role, one NPC colleague says a short
  welcome line through the existing staff speech (`studio/npc/StaffSpeech.luau`, `StaffLines.luau`), for example
  "NEW FACE ON THE FLOOR TONIGHT". It is one line per shift, flavour only.

### Ranks and role goals (new)

- **Ranks** are per role, counted from the profile's saved shifts per roster role (`ProfileRules.clockOut` records
  `shifts[role]`). The roster roles are Host, Server (server, lower server and runner chips), Cook, Pass, Bartender (all
  four bars), Dj (both decks), CoatCheck, Security and VipHost: 9 ladders.
- The thresholds, in SHIFTs earned in that role:

  | Rank | Shifts in the role |
  |---|---|
  | NEW | 0 |
  | REGULAR | 5 |
  | SENIOR | 15 |
  | LEAD | 30 |

- **What a rank gives** (looks and words only; no rank earns more per job and none costs MOON):
  - the rank word on the ON SHIFT pill (for example "ON SHIFT  SENIOR SERVER");
  - at SENIOR, brass piping on the role's uniform piece (Palette Brass);
  - at LEAD, gold piping (Palette Gold, `Kit.Profile.Finish.Gold`) and the role's LEAD title, earned, not sold;
  - +25 MOON once at each rank-up, a toast "+25 MOON RANK UP" (3 rank-ups in each of 9 roles, 675 MOON over a lifetime);
  - others see only the piping and an equipped title (6c 23); the rank word on the pill is the player's own.
- **LEAD titles.** Four exist as earned titles (6c 25): HEAD CHEF (25 cook shifts), BARKEEP (50 drinks mixed), MAITRE D'
  (100 guests seated) and SELECTA (10 DJ shifts); they stay as they are. New: FLOOR CAPTAIN (LEAD server), PASS MASTER
  (LEAD pass), DOOR CAPTAIN (LEAD security), COAT KEEPER (LEAD coat check), VIP CONCIERGE (LEAD VIP host). The host
  keeps MAITRE D' and the cook HEAD CHEF; these also mark their LEAD rank.
- **Pacing**: at one shift an evening in one role, REGULAR comes on the 5th evening, SENIOR the 15th and LEAD the 30th.
  At retention-planner's 4 evenings a week, that is about 2 months to LEAD.
- **Role goals** feed retention-planner's goal system, which owns the TONIGHT and THIS WEEK slots, rewards and the GOALS
  tab.
  - Each count fits one shift. Free roles: CARRY 8 TRAYS, SEAT 4 PARTIES, TAKE 6 COATS, WAVE IN 6 GROUPS. Unlocked roles
    only: MIX 6 DRINKS, COOK 6 DISHES, CALL 8 PLATES, PLAY 3 TRACKS.
  - Weekly: WORK 3 SHIFTS, WORK 2 DIFFERENT ROLES, REACH A NEW RANK (offered only when the next rank is within 3
    shifts).
  - A work goal is never drawn for a role the player can't use, so no goal pushes a purchase.

### FIRST SHIFT (new)

- The player's first-ever shift pays SHIFT 50 after 5 minutes with 3 jobs, instead of 15 minutes. It applies once per
  player.
- Later shifts keep 15 minutes.
- Session 1 can then finish retention-planner's FIRST NIGHT step "WORK YOUR FIRST SHIFT". The suggested roles are host
  or runner, at the time clock beside the main floor's service lift door, `SVC_DOOR_MAIN` (6c 2).
- This changes 6c item 18's SHIFT definition, which is not one of answers 1 to 24.

### Skilled roles and their unlocks

- **The skilled roles and their prices**, as answered (answers 9 to 11):

  | Role | MOON | Robux pass |
  |---|---|---|
  | Bartender (all four bar chips) | 1,000 | Bartender 149 |
  | Cook and the pass | 1,500 | Chef 199 |
  | DJ (both decks) | 2,500 | DJ 299 |

  STAFF use every role. Answer 12 keeps a saved shift's role free, which applies to no one at launch.
- **The WORK panel** (answer 15):
  - A locked chip shows UNLOCK, with the MOON price and the pass.
  - Proposed addition: a locked chip also offers TRY, one free 10-minute shift once per locked role per player. It earns
    JOB as usual but not SHIFT. The timer shows on the ON SHIFT pill as "TRIAL 9:41", and at the end the panel shows
    UNLOCK. Brief 61 sells the role through its fun, and a free taste is the honest version of that. The lock and its
    prices stand, but a locked role can be played once without unlocking. **[CHANGES ANSWER 9]** in that narrow
    sense (answers 5 and 9 have the skilled roles "need unlocking").
- **A preview without a trial**: anyone may watch a player bartender's mixer or a player DJ's NOW PLAYING from the
  counter. The 6c2 mixer is shown only to its player, so this would be new.

### The DJ and chef game systems (the user's idea, answer 2), phased

Each phase is its own brief after 61. Pay stays flat in every phase; quality earns titles, looks and the room's
reaction.

- **DJ, phase 1** (brief 61, with shifts): DECKS as in 6c 12, the DROP job, and CROSSFADE as above.
- **DJ, phase 2: MIX** (new):
  - A transition game on the club's shared beat. In the last phrase of the playing track the DJ taps the beat, and the
    deck shows how close the taps run. The DJ then lands the DROP on the next phrase's start.
  - A clean drop raises a CROWD meter read from the club's crowd level (`studio/club/CrowdLevel.luau`). The dancers
    cheer, and HYPE's camera shake fires on its own.
  - A run of 4 tracks makes a set, rated GOOD SET, GREAT SET or LEGENDARY SET.
  - The rating is a toast to the DJ alone for a GOOD SET. A GREAT SET or LEGENDARY SET is toasted to everyone in the
    zone ("<NAME> PLAYED A GREAT SET").
  - A missed drop just plays quieter: there is no failing.
  - Ratings count toward SELECTA and a new earned title, HEADLINER (10 GREAT SETs).
  - Tracks stay those already on the zone's list.
  - Retention-planner adds a weekly goal for players with the role usable: PLAY A GOOD SET.
- **DJ, phase 3** (recommended against): no player DJ at the Hanmadang stadium. Its 7-DJ roster, the two CDJ sets and
  the swaps are its show (brief 53), and its shows are saved movement data. The player DJ stays at HALL DJ and ECLIPSE.
- **Chef, phase 2: THE LINE** (new):
  - Each 6c item 8 step gets a sweet spot: release SIMMER in the green, FLIP when the sizzle peaks (the grill's doneness
    model, `GrillPiece`, exists), PLATE neatly.
  - Each dish leaves the pass PERFECT, GOOD or PLAIN.
  - A PERFECT dish shows a small glint at the table and counts toward HEAD CHEF. PLAIN still goes out.
  - Retention-planner adds a weekly goal for players with the role usable: COOK 3 PERFECT DISHES.
  - ORDER RUSH: when 6 or more tickets wait on the rail (a full house), a chime and a RUSH light over the rail; it is a
    look only, with no timer and no penalty.
  - The event-night surge (`Kit.ClubLife.EventGap`, 3 to 6 s) brings club parties to ECLIPSE, so it feeds coat check,
    security and the ECLIPSE bar, not the kitchen.
- **Chef, phase 3: TABLESIDE GRILL** (new):
  - A cook or server on shift may GRILL FOR GUESTS at a table, as Korean BBQ staff do. It uses the existing table grill
    model (`Grill`, `GrillPiece`) and counts as a job.
  - A diner may ask for it from the tablet (REQUEST GRILL).
  - CHEF credit (`GrillChef`) goes to whoever last turned the piece, as today.
  - This changes 6c item 10 ("grill help stays NPC"), not answers 1 to 24.
  - Retention-planner cites it as a social return loop: a friend grilling for a friend.


## The first session


What exists today: a new player spawns in the core's lift lobby (Plan `LOBBY_SPAWN`; README section 5 "Spawn"), walks out past the wordmark to the host desk (Plan `HOST_DESK`), gets 100 MOON as a first-ever welcome with the MOON disc pulsing twice (`Kit.Profile.Earn.Welcome`, `Kit.Profile.Client.PulseBreaths`), and can join friends or a Roblox party with TABLE FOR N at the desk (README "Host desk", brief 29, `Kit.Party`). There is no guidance for what to do next. A MOONLIGHT day is 20 real minutes (`Kit.Atmosphere.Segments`: night 7 min), so a new player sees a dusk, a night and possibly a celebrity (1 or 2 a night, `Kit.Celeb.PerNight`) inside 20 minutes, and an event night inside any 60 minutes on one server (`Kit.Atmosphere.EventNights.Cadence` 3).

Roblox practice: the Creator Hub ties a low Day 1 retention to onboarding and Day 7 to the progression system ([Retention](https://create.roblox.com/docs/production/analytics/retention)). Creator Rewards pays a creator 5 Robux a day when an Active Spender plays the experience for 10 minutes or more that day, summed across visits ([Creator Rewards](https://create.roblox.com/docs/creator-rewards)), so the first loop has to land well inside 10 minutes and a short daily return is worth designing for. Third-party guides advise teaching by doing rather than text; their D1/D7 percentages are unverified and not used here.

**FIRST NIGHT (new)**: a six-step checklist shown only until finished, teaching by doing, never blocking anything. Each step pays 25 MOON, all six pay 50 more: 200 MOON once. It lives as a small black-glass pill under the top bar (the points toast's place, `Kit.Profile.Client.ToastSeconds` style) reading the current step, e.g. "FIRST NIGHT 1/6: SIT AND ORDER", with a HIDE chip; the full list is the top of the new GOALS tab (RETURN LOOPS). Steps, in the order a first evening runs:

| # | Step (UI words) | Where | Done when | Minute (target) |
|---|---|---|---|---|
| 1 | SIT AND ORDER | any grill table on the main floor (HWA main; tables kept free for players, `Kit.Npc.FreeTablesFloor` 2) | an order is placed from the table's tablet | 1-3 |
| 2 | EAT A MEAL | the same table | MEAL granted (`ProfileRules.meal`) | 6-10 |
| 3 | RAISE A TOAST | at the table | a toast during the meal (`ProfileRules.toast`) | 6-10 |
| 4 | BUY YOUR FIRST ITEM | MOON panel, SHOP | any purchase. After steps 1-3 the player holds about 100 + 20 + 5 + 75 = 200 MOON, enough for COPPER TONGS (100) or any 150 item | 10-15 |
| 5 | WORK YOUR FIRST SHIFT | the time clock beside the main service lift door (Plan `SVC_DOOR_MAIN`, 6c item 2) as HOST or RUNNER (free roles) | FIRST SHIFT pays (roles-planner's rule: the first-ever shift pays SHIFT after 5 min and 3 jobs); if the user declines FIRST SHIFT, the step is done at the third job of the first shift | 15-25 |
| 6 | FIND ECLIPSE | the club on the lower floor, through its door (Plan `CLUB_DOOR`; the route from the main floor to be checked) | VISIT Eclipse granted | 25-40 |

The first hour, free player, after brief 61 (estimates; the meal and job rates are measured in item 37's Play run):

| Minute | What happens | MOON so far |
|---|---|---|
| 0 | spawn, WELCOME +100, DAILY +10, VISIT HWA main +25 | 135 |
| 10 | first meal (MEAL 20, TOAST 5, maybe CHEF 10), FIRST NIGHT steps 1-3 (+75) | about 240 |
| 15 | first item bought (step 4 +25) | about 115 after a 150 buy |
| 25 | FIRST SHIFT (50 + about 4 jobs 20), step 5 (+25) | about 210 |
| 40 | ECLIPSE, the terrace, the Sky Garden visits (+75), step 6 and the finish (+75), a star met if one came (+15) | about 375 |
| 60 | a second meal (35), another VISIT or two | about 440 held, about 590 earned in all |

So by minute 15 the player owns something they chose, by minute 25 they have worked a role, and at the end of the hour they hold about 440 MOON, about 560 from the bartender (1,000): early in their third session, or the second if they find UMBRA (100).

What shows once FIRST NIGHT is done: TONIGHT's three goals (RETURN LOOPS) appear in the pill's place the next time the player opens the MOON panel, not before, so a first session never shows two lists.

Nothing in the first session prompts a Robux purchase (MONETIZATION FIT).


## Return loops


All goal and milestone rewards are fixed MOON: never multiplied by VIP or Double MOON (agreed with roles-planner; in line with the director's decision that the multipliers apply to play earnings only, not the welcome). Every new reward is in `Kit.Profile.Earn` beside the existing ones, with a word in `Kit.Profile.ToastWords`.

**Where goals live (new)**: a GOALS tab in the MOON panel after STATS (`Kit.Profile.Client.Tabs` becomes SHOP, OWNED, ALBUM, STATS, GOALS, EVENTS, with STORE after SHOP from item 30). Sections: FIRST NIGHT (only while unfinished), TONIGHT, THIS WEEK, NIGHTS OUT. Each goal is one row: its words, its count ("4 / 8"), its MOON on the right, DONE lit when done; rewards are paid at once with a points toast ("+20 MOON GOAL"), no claim button. While on shift, the WORK panel's ON SHIFT pill shows the player's open work goal under the role (roles-planner).

1. **DAILY (exists)**: 10 MOON on the first join each UTC day, also counted as a night out (`ProfileRules` DAILY, DECISIONS b25-6).
2. **TONIGHT (new)**: three goals a UTC day, 20 MOON each and 20 more for all three: 80 a day. Reset at 00:00 UTC with DAILY (the vitrine's day, DECISIONS b25-48, so every server agrees). One goal from each pool, drawn per player per day:
   - TABLE: EAT 2 MEALS; GRILL 6 PIECES PERFECTLY; TOAST WITH 3 PEOPLE; EAT IN UMBRA (only once UMBRA is found); EAT ON THE TERRACE; SEND A DISH TO ANOTHER TABLE (6c 28's SEND, if built).
   - WORK (only roles the player can use, free or unlocked; counts from roles-planner, each about 8-12 minutes of one shift): CARRY 8 TRAYS, FEED A PLAYER (deliver a tray to a seated player), SEAT 4 PARTIES, TAKE 6 COATS, WAVE IN 6 GROUPS, MIX 6 DRINKS, COOK 6 DISHES, CALL 8 PLATES, PLAY 3 TRACKS.
   - NIGHT: DANCE IN ECLIPSE FOR 2 SONGS; TAKE A PHOTO IN PHOTO MODE; WATCH A SUNSET FROM THE SKY GARDEN; MEET A STAR (offered only as one of two choices, since a visit is not certain); GIFT SOMEONE (any MOON item or a drink).
   - One free SWAP a day per goal row: replaces that goal with another from its pool. An unfinished goal simply disappears at reset: nothing is lost, no streak.
3. **THIS WEEK (new)**: five goals, 40 MOON each and 100 for all five: 300 a week. Reset Monday 00:00 UTC. Bigger, sized for about four evenings: WORK 3 SHIFTS; WORK 2 DIFFERENT ROLES; EAT 6 MEALS; VISIT 4 VENUES IN ONE NIGHT; COLLECT A NEW PHOTOCARD (offered only while one is missing); REACH A NEW RANK (roles-planner's ranks, only when the next rank is within 3 shifts); PLAY A GOOD SET and COOK 3 PERFECT DISHES (roles-planner's DJ and chef phase 2, only with the role usable).
4. **NIGHTS OUT (exists as a stat; milestones new)**: the saved `nightsOut` count (one a UTC day, with DAILY) pays at 3 nights 50, 7 nights 100, 14 nights 150, 30 nights 300 plus a new earned title LOCAL. Cumulative, never reset: a week away costs nothing. No consecutive-day streak (a fear-of-loss pattern; offered only as an alternative in the questions).
5. **Event nights (exist) are a session-length anchor, not a return loop.** They run on each server's own night count (DECISIONS 5q-en-1, 5q-en-6), so a player can't plan a return for one, but any session of 60 minutes meets one: the hall and ECLIPSE party until dawn, and the club's arrival surge (`Kit.ClubLife.EventGap` 3-6 s) raises job supply for coat check, security and the ECLIPSE bar (not the kitchen or the dining floor). The MOON panel's EVENTS tab already shows SCHEDULE (TONIGHT, TOMORROW, IN n NIGHTS, `Kit.Events`). Keep it; a world-synced event clock is a question for the user (question 15). No event pay multiplier (agreed with roles-planner).
6. **Celebrities and photocards (exist)**: 11 cards (6 stars, UNBROKEN's 5); a card comes from the AUTOGRAPH prompt, while AUTOGRAPH or TOAST pays Celeb 15 MOON once per star per server night (`Kit.Celeb.Prompts`, `ProfileRules.celeb`), kept in the ALBUM with silhouettes for the missing (6c 29), titles STARSTRUCK (met every star) and STEEL (all five UNBROKEN cards). Visits stay "a quiet surprise, no banner" (`Kit.Celeb`). New: set rewards: the five UNBROKEN cards 150 MOON with STEEL, all 11 cards 300 MOON. The empty silhouettes already pull players back; THIS WEEK's COLLECT A NEW PHOTOCARD points at them.
7. **Social pulls**:
   - exist: TABLE FOR N for friends and Roblox parties at `HOST_DESK` (brief 29); GIFT of MOON items (6c 28); FULL TABLE title (a toast with 6); private-room booking at the host desk tablet, BOOK and RELEASE with a door plate (6c 33; `studio/npc/HostDesk.luau`, README "Host desk"; Plan `BOOKABLE_NORTH_ROOMS`, `BOOKABLE_WEST_ROOMS`); the coming Gift MOON and Robux-item gifts (answers 3, 4).
   - new, roles-planner's: TEAM +5 MOON to each player in a cook, pass, server, diner chain (at least 2 distinct players, the diner not the carrier), multiplied as play; TABLESIDE GRILL (a cook or server grilling for a table) in its chef phase 3.
   - new, retention-planner's: WITH FRIENDS: a MEAL eaten at a table with a Roblox friend (`IsFriendsWith`, cached as HostDesk does) pays +10 MOON once per meal, multiplied as play. INVITE: a chip in GOALS opening Roblox's own invite (`SocialService:PromptGameInvite`), with no MOON for it: Creator Rewards strictly prohibits encouraging alternate accounts and pays only for genuine engagement ([Creator Rewards](https://create.roblox.com/docs/creator-rewards)), and a join reward invites exactly that. A rewarded invite is offered only as an alternative (question 16).
   - groups: the obvious Roblox pull, a reward for joining the Roblox community, can't be offered today: every member of the community `Kit.Atmosphere.Staff.group` is STAFF (sky, music, crowd, banner, teleport tools, every MOON item). A join reward first needs STAFF narrowed to a rank in that community, or a second public community (question 22). Any text for it says MOONLIGHT, never the community's own name.
   - no leaderboards, points and stats stay private (6c 23 kept).
8. **Collections (exist)**: the SHOP's 54 MOON items, OWNED filling by slot, the earned titles. New sink: NEW IN SHOP, four new permanent MOON items each month (not seasonal: they stay in the shop, so 6c 25's "without seasonal sets" holds), shown with a NEW chip for that month; the vitrine's daily six (`b25-48`) features them first.
9. **VIP's free daily confetti (answer 16)** is the payer's own daily return: once per UTC day, any time the VIP holder is in ECLIPSE, with their name on the toast for the room. It resets with DAILY and TONIGHT, so all three daily things turn over together at 00:00 UTC.


## Progression pacing


Real rates: `Kit.Profile.Earn` (Welcome 100, Meal 20, Toast 5, Chef 10, Job 5, Shift 50, Visit 25 per area once ever over 8 areas, Daily 10, Celeb 15 per star per server night, Umbra 100 once; Spill -5). Today on main JOB and SHIFT pay nothing (shifts are unmerged, answer 24): a free evening today is meals, a star and DAILY, about 85. The rows below are after brief 61. Meal length (about 8 min) and job rate (about 1 per 60-90 s, so a 15-minute shift about 10 jobs) are estimates to measure in item 37's Play run. Which grants count as "play" for the multipliers is retention-planner's assumption, for m1 to confirm (its decision names only packs, gifts, refunds and the welcome as excluded): everything in `Kit.Profile.Earn` but the welcome (DAILY and VISIT included); the director's decision names only packs, gifts, refunds and the welcome as excluded.

MOON per source, one 40-minute evening (a returning free player):

| Source | Count in an evening | MOON | Multiplied by passes |
|---|---|---|---|
| DAILY | 1 | 10 | yes (assumed) |
| MEAL + TOAST + CHEF | 2 meals | 70 | yes |
| SHIFT + JOB | one 15-min shift, about 10 jobs | 100 | yes |
| Celebrity met | about 1 star | 15 | yes |
| TEAM, WITH FRIENDS, ranks (new) | varies | 0-30, left out below | yes (ranks no) |
| Base play | | about 195 (6c 24's 150-200) | |
| TONIGHT (new) | 3 goals and the bonus | 80 | no |
| THIS WEEK share (new) | 300 over about 4 evenings | 75 | no |
| Goal-doer evening | | about 350 | |

Session 1 (60 min, with FIRST NIGHT): about 590 earned (welcome 100, FIRST NIGHT 200, about 290 play), about 150 spent on step 4's first item, about 440 held. Without goals: about 390 earned, 240 held. Session 2 adds the last three VISITs (UMBRA, the stadium, the street: 75, before multipliers) to its evening; UMBRA found adds 100 more and is left out below.

Evening total by pass (play part multiplied, goals not): free 350; VIP (1.5x) about 450; Double MOON (2x) about 545; both (3x) about 740. Session 1 held: free 440, VIP about 585, Double about 730, both about 1,020.

When each unlock lands, MOON saved for roles after the first item (cumulative 1,000 bartender, 2,500 with cook, 5,000 with the DJ); session 1 is 60 minutes, later sessions 40, hours are total play from the first join:

| Milestone | Free, no goals | Free with goals | VIP | Double MOON | VIP + Double |
|---|---|---|---|---|---|
| First shop item | session 1, min 15 | session 1, min 15 | same | same | same |
| BARTENDER (1,000) | session 5, about 3.5 h | session 3, about 2.3 h | session 2, about 1.7 h | session 2 | session 1 |
| COOK (2,500 in all) | session 13, about 9 h | session 7, about 5 h | session 6, about 4.3 h | session 4, about 3 h | session 3, about 2.3 h |
| DJ (5,000 in all) | session 26, about 18 h | session 14, about 10 h | session 12, about 8.3 h | session 9, about 6.3 h | session 7, about 5 h |
| The whole MOON shop after the roles (15,250 more) | about 52 h more | about 29 h more | about 23 h more | about 19 h more | about 14 h more |

Robux equivalents (answer 8): 500 MOON for 99 is about 1.4 goal-doer evenings; 1,650 for 249 about 5; 6,250 for 699 about 18. The role passes (149, 199, 299) cost less than the same MOON in packs, so a pass is the plain way to jump to a role and packs stay for the shop. A free player still reaches every role and every MOON item; "earn one item every evening or two" (6c 24) holds, since items cost 100-600 against 195-350 an evening.

Ranks (roles-planner): REGULAR 5, SENIOR 15, LEAD 30 shifts per role, +25 MOON each (675 lifetime), not in the tables.


## Monetization fit


General rule (new, recommended): no purchase prompt ever opens by itself. Offers appear only where the player is already looking: the STORE tab, a Robux price on a SHOP card, a dimmed photo row, a locked role's UNLOCK row. The Creator Hub advises against paywalls for Premium and against gameplay advantages for paid status ([Engagement-based payouts, deprecated, its guidance](https://create.roblox.com/docs/production/monetization/engagement-based-payouts)); the same reading applies to every pass here.

No paid random items: MOON can be bought with Robux, so under Roblox's policy anything random bought with MOON would count as a paid random item and need disclosed odds and `PolicyService` `ArePaidRandomItemsRestricted` checks ([Paid random items](https://create.roblox.com/docs/production/monetization/paid-random-items)). Rule: nothing random is ever sold for MOON or Robux (no card packs, no mystery boxes). TONIGHT's free goal draw is not a purchase.

| Offer (answer) | Robux | Why it is not pay-to-win | Where it is shown | Depth proposed (new) |
|---|---|---|---|---|
| VIP pass (3, 6, 13, 21) | 499 | a gold title, a 4-piece look, 1.5x on play earnings (goals and the welcome excluded), one free confetti a day, booths held only while empty and nobody moved | STORE PASSES; the reserved look on a held VIP booth (Plan `VIP_BOOTH_X`, `VIP_LEDGE`; answer 21) | a tap on a reserved booth opens STORE on VIP (where the player is already looking, never a pop-up); the free confetti is the VIP's daily return (RETURN LOOPS 9), its toast reading "<NAME> (VIP) STARTED THE CONFETTI" so the room sees what VIP gives |
| Double MOON (3) | 299 | time only: every MOON item and role stays earnable | STORE PASSES | the UNLOCK row's progress line names how much sooner: "620 / 1,000 MOON" and under it "DOUBLE MOON: 2x FROM PLAY", one row, no countdown |
| Gift Robux items (3) | 99 | gifting only | STORE PASSES; FOR SOMEONE HERE on a premium card | without the pass, GIFT on a premium card shows the pass's price in place of SEND, so the need is met where it arises |
| Photo extras (3, 17) | 149 | looks on the photographer's own screen | dimmed FILTER and FRAME rows with the price (answer 17) | the PHOTOCARD frame is the one players will want with a star: a star's PHOTO prompt (it holds its pose 8 s, `Kit.Celeb.Prompts`) is the moment the dimmed row is seen, so no extra placement is needed |
| Role passes (11) | 149 / 199 / 299 | the role is reachable with MOON in about 2-18 h of free play; pay stays flat (JOB 5 in every role, agreed with roles-planner) | the WORK panel's UNLOCK row (answer 15), STORE PASSES | UNLOCK shows progress first ("620 / 1,000 MOON"), then the pass; roles-planner's TRY (one free 10-minute trial shift per locked role, JOB only, **[CHANGES ANSWER 9]**, its question) lets a player feel the role before spending; retention-planner keeps TRY out of FIRST NIGHT and TONIGHT so no goal leads toward a purchase |
| MOON packs, Gift MOON (4, 8) | 99 / 249 / 699 | buys time toward earnable things | STORE MOON PACKS with BUY and GIFT | Gift MOON is the social one: a friend can top up a friend near an unlock; the toast "GIFT FROM <NAME>" exists (`Kit.Profile.GiftToast`) |
| Moments (4, 16, 20) | drone 99, confetti 25 | server-wide fun, the buyer's name on a toast; one at a time, queue of 5 | STORE MOMENTS | event nights are when a server is fullest and in ECLIPSE, so MOMENTS shows "EVENT NIGHT" as status text while one runs (a true fact, not a timer); the drone show's best time (after dusk) to be checked against `studio/sky`'s start path |
| Premium line, 12 items (7, 14, 18) | 49-199 | looks only, never sold for MOON | SHOP cards beside MOON items | NEW IN SHOP months (RETURN LOOPS 8) may add a premium item beside the four MOON items, at most one in five, so the free shop always grows faster |

Not recommended now: a starter bundle (no data yet; question 20), Roblox Premium perks (engagement-based payouts ended 2025-07-24, replaced by Creator Rewards), any timed or limited offer.


## Marks against earlier decisions

Against brief 61's answers 1 to 24:
- **[CHANGES ANSWER 9]**, narrowly: TRY lets a locked role be played for one free 10-minute shift (JOB only) before
  unlocking (question 7). The locks, prices and passes stand.
- **[CHANGES ANSWER 2]** only if the user takes question 2's skilled-pay alternative; the recommendation keeps pay flat.
- Answer 10's unlock costs stay; the goals roughly halve a free player's time to them (Progression pacing).
- Goal and milestone rewards are not multiplied by VIP or Double MOON: this extends m1's "play only" decision to a new
  kind of reward rather than changing it (question 21).

Against earlier 6c decisions (the user's, 2026-10-31) and other records:
- **[CHANGES 6c 17]** new MOON sources: FIRST NIGHT 200 once, TONIGHT 80 a day, THIS WEEK 300 a week, NIGHTS OUT
  milestones 600 in all, photocard sets 450, WITH FRIENDS +10 a meal, TEAM +5, rank-ups +25. Still no daily cap.
- **[CHANGES 6c 18]** FIRST SHIFT: the first-ever shift pays SHIFT after 5 minutes and 3 jobs (question 5).
- **[CHANGES 6c 26]** a new GOALS tab in the MOON panel (questions 11 to 13).
- **[CHANGES 6c 10]** TABLESIDE GRILL in chef phase 3 (question 10).
- **[CHANGES 6c 12]** CROSSFADE held off on the ECLIPSE deck until checked (question 8).
- 6c 15's front-role duties gain real jobs: an extension, not a change (question 1).
- Two Monetization fit details go a step past answers already given: NEW IN SHOP adding at most one premium item in five
  grows answer 14's list of 12 (**[CHANGES ANSWERS 7 AND 14]**, question 18); a tap on a held VIP booth opening
  STORE on VIP is a world touchpoint for an offer, which answer 22 (store only) did not cover; the confetti toast
  "<NAME> (VIP) STARTED THE CONFETTI" adds "(VIP)" to answer 16's toast wording. Each stands only if the user agrees.
- **[CHANGES DECISIONS 5q-en-1]** only with question 15's world-clock option.
- **[CHANGES Kit.Atmosphere.Staff]** only with question 22's STAFF-by-rank option.

## Questions for the user

Each has the recommended option first.

**Roles**

1. **Jobs for the three front roles** (coat check, security and VIP host have no jobs on the 6c2 branch, so they can
   never earn SHIFT).
   - Recommended: build their new jobs in brief 61 (TAKE COAT and RETURN COAT, WAVE IN, WELCOME, SEAT VIP, POUR TOWER),
     each about one a minute.
   - Ship these chips greyed as SOON until a later brief.
   - Pay these roles SHIFT for time at the post, no jobs needed (simpler, but standing still pays).
2. **Pay across roles.**
   - Recommended: flat, JOB 5 and SHIFT 50 in every role; skill pays in titles and looks.
   - Skilled roles pay JOB 6 or 7, so an unlock pays itself back (this sells an earning rate, **[CHANGES ANSWER 2]**).
   - Flat now, revisited after the Play run measures real rates.
3. **The ECLIPSE bar's work.**
   - Recommended: while a player tends it, about one club NPC in 20 orders a drink at the bar.
   - Leave ECLIPSE's NPCs ordering nothing, so the role serves players only.
   - Merge the ECLIPSE bar into a roaming bar job that takes any lower-floor lane.
4. **Ranks.**
   - Recommended: NEW, REGULAR (5 shifts), SENIOR (15) and LEAD (30) per role, with the rank word on the ON SHIFT pill,
     brass then gold piping, a LEAD title and +25 MOON per rank-up.
   - No ranks, only the existing earned titles.
   - One house-wide rank from all shifts together.
5. **FIRST SHIFT.**
   - Recommended: the first-ever shift pays SHIFT after 5 minutes and 3 jobs (changes 6c 18).
   - Keep 15 minutes for every shift.
   - A one-time FIRST SHIFT +50 on the first 3 jobs, SHIFT unchanged.
6. **TEAM.**
   - Recommended: +5 MOON to each player in a chain of at least two players (cook, pass, carrier, diner), at most one a
     minute, with the cook's name card on a player's tray.
   - The name card only, no MOON.
   - No TEAM.
7. **TRY for a locked role** (**[CHANGES ANSWER 9]**, narrowly).
   - Recommended: one free 10-minute trial shift per locked role per player, JOB only.
   - No trial; UNLOCK only.
   - A trial only during the first night.
8. **The ECLIPSE deck's CROSSFADE.**
   - Recommended: off at ECLIPSE until checked against the saved shows; on at the hall DJ.
   - Build the overlap and regenerate whatever the show check asks for.
   - No CROSSFADE anywhere: tracks change on the phrase.
9. **The DJ and chef game systems.**
   - Recommended: three phases each: DECKS now; MIX and THE LINE next; then TABLESIDE GRILL. A stadium player DJ is undecided.
   - DJ first, chef later.
   - Chef first, since more players reach the kitchen than the decks.
   - A player DJ at the stadium too, which needs the movement-data procedure.
10. **TABLESIDE GRILL** (chef phase 3).
    - Recommended: yes; staff on shift may grill at a table, and diners may REQUEST GRILL (changes 6c 10).
    - Keep grill help NPC-only.
    - Decide after THE LINE (chef phase 2) is built and played.

**The first session and return loops**

11. **A FIRST NIGHT checklist for new players.**
    - Recommended: six steps, 25 MOON each and 50 for all, in a pill under the top bar with HIDE.
    - The same six steps as guidance only, no MOON.
    - Three steps (order, eat, work a shift).
    - No checklist.
12. **TONIGHT daily goals.**
    - Recommended: three a day, 20 MOON each and 20 more for all three (80), one free SWAP each.
    - Three a day, 30 each and 30 more (120).
    - One goal a day, 40 MOON.
    - No daily goals.
13. **THIS WEEK goals.**
    - Recommended: five a week, 40 each and 100 for all five (300), reset Monday 00:00 UTC.
    - Three a week, 150 in all.
    - No weekly goals.
14. **Rewarding return days.**
    - Recommended: NIGHTS OUT milestones that never reset: 3, 7, 14 and 30 nights for 50, 100, 150 and 300 MOON, and the
      title LOCAL at 30.
    - A consecutive-day streak with one missed day forgiven a week (a fear-of-loss pattern).
    - Nothing beyond DAILY's 10.
15. **Event nights as something to come back for.**
    - Recommended: keep each server's own count, shown in EVENTS' SCHEDULE; any 60-minute visit meets one.
    - One world clock for every server, so event nights fall at the same real times everywhere and EVENTS can show
      "NEXT EVENT NIGHT 21:40" in local time (changes DECISIONS 5q-en-1: servers no longer start at golden hour).
    - A fixed weekly MOONLIGHT NIGHT at a set hour, with a banner the day before.
16. **Friends.**
    - Recommended: WITH FRIENDS, +10 MOON a meal at a table with a Roblox friend, and an INVITE chip with no reward.
    - The same, plus 100 MOON to both when an invited friend first joins, at most 5 (Creator Rewards prohibits
      encouraging alternate accounts, and this reward invites them).
    - Neither.
17. **Photocard set rewards.**
    - Recommended: 150 MOON for UNBROKEN's five cards and 300 MOON for all 11, beside the STEEL and STARSTRUCK titles.
    - The titles only, as today.
    - A new earned title per completed set, no MOON.
18. **New MOON items over time.**
    - Recommended: NEW IN SHOP, four permanent items each month, featured first in the vitrine.
    - Four every three months.
    - The recommended four MOON items a month, plus at most one new premium Robux item for every five MOON items
      (**[CHANGES ANSWERS 7 AND 14]**: the premium line grows past its 12).
    - No new items for now.

**Monetization**

19. **How visible the Robux offers are.**
    - Recommended: never a pop-up; offers only in STORE, on SHOP cards, on dimmed photo rows and on UNLOCK rows, with
      UNLOCK showing the MOON progress first.
    - The same, plus one STORE suggestion on the MOON disc after FIRST NIGHT is done.
    - A promoted pass card at the top of SHOP.
20. **A starter bundle.**
    - Recommended: none for now; decide from the first weeks' purchases.
    - A permanent FIRST NIGHT BUNDLE (VIP and 1,650 MOON together for less), never timed.
    - A permanent ROLE BUNDLE: the Bartender, Chef and DJ passes together for less than their 647 Robux, never timed.
21. **Whether VIP and Double MOON multiply goal rewards.**
    - Recommended: no; goals, milestones and the welcome stay fixed.
    - Yes, like every play earning.
    - VIP multiplies goal rewards (1.5x), Double MOON doesn't, so the pass with the looks also carries the bonus.
22. **A reward for joining the Roblox community.**
    - Recommended: not now: every member of the community is STAFF today (`Kit.Atmosphere.Staff.group`), so a join
      reward would hand out the staff tools.
    - Narrow STAFF to a rank in the community, then give members a COMMUNITY PIN (a new wearable, no MOON) for joining.
    - A second, public community for players, and a reward for joining that one.

## How the planners settled their differences

The two planners settled every disagreement between themselves; none came to mb2.
- Retention-planner's event-night 2x JOB was dropped: event nights run per server and can't be planned for, and the
  club's arrival surge already brings the club roles more jobs.
- The room-wide SET toast was narrowed to GREAT SET and LEGENDARY SET; a GOOD SET toasts the DJ alone.
- The DJ's DROP job was capped at one every 120 s, so a DJ shift never out-earns a floor role.
- TEAM took two guards: at least two distinct players, and a carrier serving their own seat doesn't count.
- The pacing figures are retention-planner's final model; roles-planner confirmed them after both declared CONVERGED.
