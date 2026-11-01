# Moonlight code architecture: problems, target structure, patterns and migration plan

Brief 33 (`docs/prompts/33-architecture-proposal.md`). Written by d3, the code-architecture improver, on 2026-10-31.
A proposal only: nothing here has changed code, and nothing here is approved until the user says so.

**Code read.** I started on main at `56e7b12e`. Six area analysts, one per builder area, read their areas between
`56e7b12e` and `d2d6b3ff`; b2's food area was read on branch `6b3-b2` at `6862de3f`, cited as `6b3-b2:path:line`.
I merged their reports and checked the ownership findings myself. **Re-checked against main at `0022de1b` (44 files under `studio/` changed since `56e7b12e`, none renamed or deleted)**:
every High finding's cite was re-read there, and line numbers elsewhere may have drifted by a few lines since
(b3's stage 2, b5's streets migration and b1's 6b3-E landed during the read). Plain `path:line` cites are main.

**Who did what.** The b1 to b6 area analysts (read-only helpers I briefed) gathered and cited the evidence. I made
the mechanical inventory (sizes, attributes, remotes, cross-folder references), ran one offline luau-lsp probe
(pattern P5), decided the target and wrote this document. The user answered the design questions below.

## The user's answers

From brief 33 (2026-10-31): goals and priority are **clear ownership first, then fewer cross-area tangles, then
offline testability, then agent ease**; a proposal and migration plan, no code changes; moves and renames batched.

Asked by d3 (2026-10-31; Q5 to Q7 after the first commit):

| # | Question | Answer |
|---|---|---|
| Q1 | Where should each system's runtime settings and names (now inside the 12,000-line Kit) live? | **"Owner's folder"**: each system gets its own Config and Names modules in its own folder; Kit keeps only building values and points at the new modules until every reader has switched. |
| Q2 | How should one system change another system's state? | **"Owner's typed API"**: only the owner writes; others call a small typed function the owner provides; anyone may read attributes, with names from the owner's names table. |
| Q3 | Where should shared helpers (cleanup, rate-limited warning, path finder, HUD layout, DataStore retry) live? | **"Shared folder"**: new files in `ReplicatedStorage.DalbitShared`, owned by b6, each with a header contract and an offline test. |
| Q4 | Should the two folder layouts (`studio/<system>` with `client/`, and `studio/services/...`) be unified? | **"Keep both, document"**: no mass move; the architecture map names where each system lives. |
| Q5 | The type checker understands a module's fixed location (`ServerScriptService.DalbitNpcs.NpcWalk`). How should that be used? | **"Type only"**: the fixed location appears only inside a type declaration, which never runs; code still finds the module by names from a names table and casts it to that type (as `LifeCelebParty.luau:64` does). |
| Q6 | Template scripts such as each door's swing script have no module to call; NPCs set the door's `HoldOpen`. How should it work? | **"A small door module"**: a door module with `hold(door, on)` that the NPCs call; the door script listens to it. |
| Q7 | Build5o keeps its jobs in `_G` between command-bar calls. What should happen? | **"Exempt edit-time tools"**: edit-time build tools run from the command bar may keep their job table in `_G`, named in their header; runtime code never may. |

Q1 settles b6's open "Kit split: wait for d3's proposal" (`docs/builders/b6.md`, the user's answer 1) in favour of
owner folders for runtime sections, not flat siblings in `studio/build`.

---

## 1. Current structure and its problems

The code is about 135,000 lines of Luau in 284 runtime and build files outside `tests/`. The gate's baseline
(`studio/gates/code_quality_baseline.json` at `56e7b12e`) has 288 entries; 81 are `--!strict` and 75 are at 0 on
every count. The pure-logic core is strong in every area:
Machine, Service, Seating, Claims, Grill, HandRules, Transport, Dispatch, NightCount, StaffRules, B2B, CueClock, the
Rave family and many more are pure and tested offline. The problems are at the seams between systems.

Ranked by the user's priority. Within each goal, High before Medium before Low. Each has one line of direction; the
fix is in the migration plan (section 4).

### 1.1 Ownership (goal 1)

**O1 (High). What a character holds has three writers.** `HeldItem`/`HeldKind` are written by Eat's hold module
(`6b3-b2:studio/services/ServerScriptService/DalbitFood/EatWorld.luau:128-129`), by the celebrity code's
`CelebHeld.luau:40-41, 51-52` (`character:SetAttribute(K.item, nil)`), and by the bars through CelebHeld
(`Bars.server.luau:88`). Contract C3 says "Eat (its hold module) is the one writer"
(`6b3-b2:docs/detail-notes/6b/interfaces.md:618`). The names are defined four times: `Hand.ATTR`
(`6b3-b2:studio/services/ReplicatedStorage/DalbitFood/Hand.luau:154-155`), `Kit.Food.Eat`, `Kit.Profile.Held` and `Kit.Celeb.Held`.
Failure: the CelebHeld/Eat `drop` callbacks empty each other's hand (`CelebHeld.luau:33-38`), so a fix to one hand
rule must be made in two systems. *Direction:* Eat owns the hand; others call it.

**O2 (High). The club's event state has two creators and three writers, and duplicates the sky's.**
`ServerStorage.DalbitClub` is find-or-created by both `studio/npc/LifeSetup.luau:116-127` and
`studio/club/ClubLife.server.luau:226-236`, each seeding `Event` and `EventDancers`. The sky writes `Event`
(`studio/sky/Sky.server.luau:952-954`, `club:SetAttribute(CLUB.event, state.club == true)`), Life writes
`EventDancers` (`LifeController.luau:146`), which nothing reads. The same fact is published a second time as
`SkySync.Event` (`Sky.server.luau:967`, `put("Event", mode.kept ~= nil)`). "Event" is typed three times in Kit
(`Kit.luau:5542`, `:5899`, `:9613`, at `56e7b12e`). *Direction:* the sky owns "an event is on"; one reader API; the
copy retires; the club folder gets one creator.

**O3 (High). The crowd level is made by NPCs and written by the sky.** `ReplicatedStorage.DalbitNpcs.Crowd` is created
by `LifeSetup.luau:91-107`; its `Level` is written by `Sky.server.luau:883-886` (`c:SetAttribute(CROWD.attribute,
level)`). *Direction:* b1 owns it behind `Crowd.set/get/changed`; the sky calls it.

**O4 (High). NPC instances live in food's tree.** `HostDesk.luau:1024-1049` makes the `Party` RemoteEvent and the
`Rooms` Configuration under `ReplicatedStorage.DalbitFood` (and creates food's `Remotes` folder if missing, with a
literal `"DalbitFood"` at `:1024`). b1's `PartyClient.luau` lives in b2's `ReplicatedStorage/DalbitFood` folder
(`6b3-b2:studio/services/ReplicatedStorage/DalbitFood/PartyClient.luau:1-9`). *Direction:* b1's runtime instances under `ReplicatedStorage.DalbitNpcs`
(runtime-made, so no Rojo cost); the file stays but stops being required.

**O5 (High). No system has one remotes module.** Food has five name sources (`Kit.Food.Menu`, `Kit.Food.Eat`,
`Kit.Food.Place`, `Hand.REMOTE`, b1's `Kit.Party`) and four creating files with two create/replace rules
(`6b3-b2:studio/services/ServerScriptService/DalbitFood/MenuServer.luau:71-84` destroys and remakes; Eat, FoodWorld and HandServer make if missing). Bars
listens on Eat's `Act` remote for the literal `"drop"` (`6b3-b2:studio/services/ServerScriptService/DalbitBars/Bars.server.luau:103-105`).
`ServerStorage.DalbitFood` has two creators (`6b3-b2:studio/services/ServerScriptService/DalbitFood/FoodWorld.luau:109`, `Eat.luau:305-310`) and its events
four. Lifts makes `LiftRequest` inside the 1,824-line `Lifts.luau` with literal names on both sides
(`Lifts.luau:1210-1242`) and no per-player rate limit (`:1257-1282`). The rule "each remote is defined in one module
that names it" (`docs/ops/rules.md` "Remotes trust nothing") holds only for Hand (section 3, P3). *Direction:* one
`<System>Remotes` names-and-classes module per system and one idempotent creator.

**O6 (Medium). LifeState holds the NPCs' state but owns none of it.** Its header says "Owner: the Life modules ... No
module keeps state of its own" (`LifeState.luau:3-5`), so every Life module may write every field. `visitGroup` has
four writers with three kinds of key (LifeController, LifeFood, LifeJobs, LifeVisits); `held` and `host` have three.
`export type Record = { [string]: any }` and 24 `any` fields; every reader requires it `:: any`. *Direction:*
owner-named sub-records, one writer module each.

**O7 (Medium). Runtime names for every system live in the building's Kit.** Kit (11,988 lines) is four things:
build-only values (about 4,300 lines), the joint-audit geometry (about 1,100), runtime config for b1 to b5 (about
7,000) and 194 runtime name strings (81 in `Kit.Food`). 218 of the last 300 non-merge commits to `studio/build` touch
only Kit or Catalogue (b6 analyst's count), so the rule that `studio/build` merges at b6's MOONLIGHT turn
(`docs/ops/rules.md` "When studio/build merges") and the rebuild's expected-diff log mostly see runtime edits.
Duplicates: "DalbitFood" four times, "HeldItem" three, "DalbitGrill" and "DalbitNpc" twice, "WallaLevel" twice
(`Kit.luau:692`, `:8748`). Kit is non-strict, so eight strict files cast it `:: any` (for example
`LifeDeps.luau:23`, `TableItems.luau:59`). Every client receives all 12,000 lines through `DalbitShared/Kit.luau`,
including server-only tuning, against "ReplicatedStorage holds only what clients need". *Direction:* user's Q1.

**O8 (Medium). The build-to-runtime contract has no owner.** The build writes attributes and names that runtime
systems read: `Pivot` (`Build/Club.luau:178`, read by `RaveRig.client.luau:168`), `SizzleAt`
(`Build/Furniture.luau:871`, read by `Tables.luau:308`), the rig's `Cue` and `VipLo/VipHi` (`Build/init.luau:3635`,
`:3702`, read by `RaveRig.client.luau:734`, `:171`), the door `Open` (`DoorSwing.server.luau:70`, named by its
reader `LifeNames.luau:88`). Writer and reader both type them. `Workspace.Dalbit.Building` is retyped in about 12
runtime files (`NpcWalk.luau:713`, `Playlists.luau:238`, `Lifts.luau:1292` ...). `Kit.Grills` is the one section
written as a proper contract (`Kit.luau:9429-9447`). *Direction:* one `BuildNames` module (b6), beside
`PlaceNames` (b6's in-flight `b6-names` branch).

**O9 (Medium). Runtime systems write into trees they don't own.** Lifts tags and sets attributes on b6's landing
leaves at run time (`Lifts.luau:1412-1452`, `"Doors"` literal at `:1442`). Life writes `HoldOpen` on b6's doors
(`LifeWalk.luau:79`) and `WallaLevel` on b6's `Sound_<zone>` models for b3's Ambience (`LifeVisits.luau:75-79`). Streets
mutates `StreetGuests`' fields from two areas (`Streets.server.luau:502-517`; b1 `LifeParties.luau:84`).
*Direction:* names in the owner's table; writes through the owner (Q2); doors through a small door module (Q6).

**O10 (Medium). Hidden module-level state.** Shared registries with no named owner: Setting's `states, leads, flair,
sitOrder` (`6b3-b2:studio/services/ServerScriptService/DalbitFood/Setting.luau:141-144`), Tables' registry (`6b3-b2:studio/services/ServerScriptService/DalbitFood/Tables.luau:131-135`), TableDetail's
recipe and flair registries (`6b3-b2:studio/services/ReplicatedStorage/DalbitFood/TableDetail.luau:41-44`), HostDesk's ~25 module locals
(`HostDesk.luau:106-131`), Playlists' `zones, config` (`studio/sound/Playlists.luau:59-65`), Lifts' six tables
(`Lifts.luau:607-631`), the sky's state spread over 1,151 lines, `NpcWalk.stats` exported mutable
(`NpcWalk.luau:180`). The good counter-examples exist: `FoodState.new()` made once and handed in
(`6b3-b2:studio/services/ServerScriptService/DalbitFood/Food.server.luau:102`), `RaveBus` and `StaffSpeech` naming their writer in the header. *Direction:*
pattern P6.

**O11 (Medium). Location doesn't predict the owner.** b1's Tipsy files are in `studio/player`; b4's ClubRig client is
in `studio/build/Build/ClubRig.client.luau` and changes only at a rebuild (`Build/init.luau:3673` clones it);
b2's Catalogue is in `studio/build`; ProfileRules (server-only) is in ReplicatedStorage; shared pure modules
(NightCount, LiftGui) sit in `client/` because that is a system's only ReplicatedStorage mapping. The DANCE HUD is
b4's but runs on b3's dance protocol; b3's `DancePlay.musicOf` knows the club rig (`DancePlay.luau:126-157`).
*Direction:* Q4 keeps the files where they are; ownership moves by "new file + stop requiring the old", and the
architecture map records every exception.

**O12 (Low). Builder numbers in headers go stale.** `LifeLinks.luau:88` calls NightCount "b2's",
`ClubLife.server.luau:1458` and `Streets.server.luau:161` too (it is the sky's); `ServiceLift.luau:3` "builder2's
Kitchen". *Direction:* headers name systems, never builders.

### 1.2 Cross-area tangles (goal 2)

**T1 (High). Cross-system requires erase their types.** rules.md forbids `:: any` on a require ("Types"), yet:
`LifeDeps.luau:18-41` casts all 22 of its requires, including siblings; every Life module casts LifeDeps, LifeState
and LifeNames; the Tipsy files cast Kit and Tipsy (`TipsyTracker.server.luau:36-38`); b5's streets migration on main
added nine casts to reach 0 (`Streets.server.luau:67-71`, `StreetLooks.luau:19-21`, `StreetGuests.luau:20`,
`StreetRoute.luau:62`, after `588ce782`; the director has routed these to b5), and b3's stage 2 (`44b6ebb2`) added
15 more to files that had none (`Emotes.server.luau:32-40, :124`, `Sprint.server.luau:11, :15`,
`EmoteWheel.client.luau:46-55`); the food branch uses
`(require(...) :: any) :: typeof(require("./X"))` idioms (`6b3-b2:studio/services/ReplicatedStorage/DalbitFood/FoodModels.luau:57-74`). Failure: a strict
file at 0 diagnostics that checks nothing across modules, so an API change breaks callers at run time only.
*Direction:* pattern P5, which I verified with the gate's luau-lsp.

**T2 (High). Food and NPCs meet through an untyped bus plus five side doors.** FoodBus's slots are `any`
(`6b3-b2:studio/npc/FoodBus.luau:131-138`), and `trayFor`/`setDown` are filled by food but not declared. Food reaches
around it: `Food.server.luau:90` requires b1's Kitchen and works `FoodBus.kitchen` directly (`:835`, `:849`,
`:1207-1214`). b1 reaches into food five ways: HostDesk requires Tables and Setting (`HostDesk.luau:95-99`),
LifeLinks requires Eat and MenuData (`LifeLinks.luau:150-180`), LifeCelebParty finds Tables
(`LifeCelebParty.luau:64`), Celeb requires Toast, Tables and Eat (`Celeb.luau:64-90`). *Direction:* two declared,
typed halves of FoodBus and one typed food API.

**T3 (High). Music timing is read five ways.** b3's Playlists is the one writer, with names in `SoundNames.Attr`, but
the club reads `"Track"`, `"TrackStart"`, `"PausedAt"`, `"NextStart"` as literals in five files
(`ClubLife.server.luau:1047-1053`, `DjGear.client.luau:195`, `DanceTempo.luau:317-322`,
`Build/ClubRig.client.luau:448`, `RaveRig.client.luau:730`), finds the ECLIPSE player two ways at five sites, and
defines the beat grid three ways (first cue, first drop, phrase boundaries at drops) on two time bases (server clock
and the client copy's `TimePosition`). The sky reaches Playlists by literal path and dispatches `pl[verb]`
(`Sky.server.luau:854-871`). *Direction:* b3 exports a typed music reader; b4 owns one club music reader.

**T4 (High). The sky's clock is re-derived five times.** No reader API: ClubLife (`:1464-1499`), LifeLinks with
Clubbers (`LifeLinks.luau:88-108`, `Clubbers.luau:92-100`), CelebPass (`:22-50`), Streets (`:161-181`) and Profile
(count only) each find `SkySync`, read `"CycleStart"`/`"HoldAt"` as literals and lazily pcall-require NightCount, and
they disagree on `onClock`. `"SkySync"` is typed in 14 places across 7 systems. *Direction:* `SkyNames` and
`SkyClock`.

**T5 (Medium). The MOON wire has no shared type.** Profile.server encodes the view (`Profile.server.luau:335`), b3's
`MoonRules.state` decodes it (`MoonRules.luau:176`); request actions are literals on both ends (MoonHud vs
`Profile.server.luau:553-570`); MoonHud wires b2's Config, Toast and Request itself (`MoonHud.client.luau:1077-1139`).
Profile's hooks are dotted path strings duck-typed at run time (`Kit.luau:8185-8194`,
`Profile.server.luau:624-686`). *Direction:* `ProfileWire` (b2) and typed food events.

**T6 (Medium). NPCs, streets, emotes and celebrities pcall-require club modules for data.** LifeLinks
(`:48-67`) and Streets (`:142-151`) require ClubLooks only to reach `NpcLooks.build` + `Garments.dress`, which are b1's
(`ClubLooks.luau:51-55`); Emotes requires all of ClubDance for `sticks` (`Emotes.server.luau:118-126`, `(require(module) :: any).sticks`); Celeb finds
GuestSet by literal names (`Celeb.luau:194-195`). *Direction:* data modules required by type; a small `Sticks`.

**T7 (Medium). The dance protocol is split three ways.** b3's server (Emotes, DanceSession), b3's client rules
(DancePlay, EmotePages), b4's 1,106-line DanceHud requiring six b3 modules and reading about 15 Emotes attributes by
literal (`DanceHud.client.luau:95-119`). *Direction:* b3 owns the protocol behind a typed `DanceClient`; b4 keeps the
HUD and owns everything that knows the rig.

**T8 (Medium). Runtime reaches into build constructors, and the build into runtime.** The sky requires the 2,047-line
`Context.luau` for one colour (`Sky.server.luau:133`, `Context.Finish.NightGlow`); Life requires
`Build.Circulation` (`LifeDeps.luau:25`); the build requires runtime `DalbitNpcs.SeatGroups` (`Build/init.luau:1578`).
Bars and Tipsy require the client copy of Kit on the server (`Bars.server.luau:37`, `TipsyTracker.server.luau:36`),
a second Kit instance whose tables are not identical to the first. *Direction:* pure shared pieces move to strict
siblings both sides require; servers require the server Kit.

**T9 (Low). Static values reach clients two ways.** Clients require `DalbitShared/Kit.luau` (24 sites), and five
server scripts also publish Kit sections as Configuration attributes (Moon, Events, PhotoMode, Sprint, Display;
`Display.server.luau:13-22`). *Direction:* one channel, typed Config modules; the Display bag stays for the loading
screen only.

### 1.3 Offline testability (goal 3)

All the pure modules listed above are tested. Logic still inside runtime scripts or large files, by area (function
names and lines in the area notes of section 4):
- **NPCs:** NpcWalk's pure rules (`fitsWith`, `advance`, `progress`, `pocket`, `choose`: `NpcWalk.luau:351`,
  `:618-693`), the party tally (`LifeController.luau:126-146`), the server's animation pick (`LifeStaff.luau:195-230`),
  order routing (`LifeFood.luau:120-152`), door-plate geometry (`HostDesk.luau:553-630`). 25 Life runtime modules
  and HostDesk have no tests.
- **Food:** `Setting.seat`, `Setting.move`, `publish`, `planPlaces` (`6b3-b2:studio/services/ServerScriptService/DalbitFood/Setting.luau:528-1447`); FoodTablets'
  Open-table clearing; Profile's request dispatch and save cadence; Bars' tray landing.
- **Player and sound:** Playlists' zone transport state machine (`Playlists.luau:148-230`, `:280-348`), Ambience's
  level curves, Emotes' pair placement, Settings' save scheduler.
- **Club:** ClubLife's stint loop, spot pick, cast roster, DJ loops (`ClubLife.server.luau:324-1830`); ClubRig's one
  ~575-line frame callback (`Build/ClubRig.client.luau:379-954`).
- **Lifts and sky:** Kit.Atmosphere checks and carrier geometry (`Sky.server.luau:142-478`), shower planning
  (`:599-660`), lift call sharing (`Lifts.luau:1528-1824`).
- **Build:** the runtime templates' maths (MusicRooms, TaxiMotion, DoorSwing, Ambient). There is no
  `studio/build/tests/`; the build's tests live in `studio/gates/tests`.

### 1.4 Agent ease (goal 4)

- **Files over about 1,000 lines** (main): Kit 11,988; `Build/init.luau` 5,500 (about 183 top-level locals);
  DistrictPlan 4,500 (generated); Fitout 3,233; Context 2,047; ClubLife.server 1,907 (about 190 locals); Lifts 1,824;
  Shophouse 1,769; Club 1,705; Shops 1,681; Setting 1,627; Service 1,558; NpcWalk 1,454; Circulation 1,439; District
  1,349; Hall 1,268; HouseLookData 1,152 (data); Sky.server 1,151; MoonHud 1,142 (158 locals); HostDesk 1,119;
  DanceHud 1,106; LiftBuild 1,085; ClubRig.client 1,018 (about 171 locals). 6b3-b2 already splits Food.server
  (1,370 to 257), FoodModels (1,156 to 157), MenuPanel and Eat.
- **Duplicated helpers:** `corner`/`pad` in nine clients; an attribute `__index` proxy in seven; the HUD scale clamp
  re-implemented in six (`DanceHud:312`, `Banner:93`, `SkyPanel:512`, `PhotoCamera:287`, `EmoteWheel:239`,
  `LiftGui:43`); a rate-limited warn-once by hand eight times in food alone plus `TableJobs.warnDue` and three
  more; the dotted-path `find` six times (`Lifts.luau:640`, `SeatGroups.luau:305`, `SeatPrompts.server.luau:85`,
  `LifeGeo.luau:51`, `Profile.server.luau:621`, `Updraft.server.luau:77`); DataStore load-with-retry twice
  (`Settings.server.luau:109-118`, `Profile.server.luau:492-497`); text width four times; the Kit-to-Configuration
  publisher five times; the in-club box three times, the rig finder four.
- **A cleanup helper exists in one place only:** `6b3-b2:studio/services/ReplicatedStorage/DalbitFood/Scope.luau`, strict and
  pure, used by two food clients, while 11 other files keep their own connection lists and rules.md says none
  exists.
- **Same-folder requires go by instance path and `:: any`** (all of `studio/npc`), not `require("./X")`.

---

## 2. Target structure

Each system keeps its folder (Q4). The table in CLAUDE.md "Architecture map" stays the index; this section adds
what every system folder contains, the shared pieces, and who owns each cross-system fact.

### 2.1 A system's parts

| Part | File (in the system's folder) | Side | Rule |
|---|---|---|---|
| Names | `<Sys>Names.luau` | the system's ReplicatedStorage half (`client/`, or `studio/services/ReplicatedStorage/Dalbit<Sys>/`) | every Instance, attribute, tag, remote, event, kind and state name the system owns; strict, frozen, no requires; other systems read names only from here |
| Config | `<Sys>Config.luau` | ReplicatedStorage half when a client reads any of it, else the server half | the runtime values that are in `Kit.<Section>` today; strict and frozen; requires only `DalbitShared` build pieces (palette, display), never Kit; keys tables by name, never by a palette table's identity (the server's and the client's Kit copies are different tables) |
| Remotes | `<Sys>Remotes.luau` (names and classes, as `Hand.REMOTE`/`REMOTE_CLASS`) plus one server `ensure(folder)` | names in the ReplicatedStorage half; `ensure` on the server | one creator, idempotent, called by every module that needs a remote; every handler validates type and range and goes through the shared rate limiter |
| API | `<Sys>Api.luau` or the owner module itself | server (and a client reader where clients need it) | typed functions for everything another system may ask: `ClubEvent.set(on)`, `Crowd.set(level)`, `Eat.hold(...)`, `SkyClock.read(...)`; exported types for every record it hands out |
| State | `<Sys>State.luau` | server | the one shared state table, made once by the system's script and handed to its modules; the header names each field's writer module |
| Rules | pure modules (`*Rules.luau` and the like) | either | no Roblox API, values passed in, an offline test in `tests/` |
| Wiring | `*.server.luau`, `*.client.luau` | either | thin: finds instances, connects events, hands values to the rules; under about 300 lines |

A Config never holds names (they go in Names), and Names never hold values. A system that has only one or two names
may keep them in its main module's exported table, as the Tipsy tracker does, until it grows.

### 2.2 Shared pieces

| Piece | Where | Owner | Content |
|---|---|---|---|
| Shared helpers (Q3) | `studio/services/ReplicatedStorage/DalbitShared/` (real files beside the Kit and Plan links) | b6 | `Scope` (the cleanup helper: the 6b3-b2 food `Scope.luau`, copied up), `SayOnce` (rate-limited warning: `FoodWire.sayOnce`'s rule), `Limiter` (per-player remote rate limit: `Interact.limiter`'s rule), `PathFind` (dotted-path find), `HudLayout` (`corner`, `pad`, `scale`, `panel`, attribute proxy), `StoreRetry` (DataStore load/save with bounded retry). Each strict, pure where it can be, with a test |
| Place names | `studio/build/PlaceNames.luau` (in flight on `b6-names`) + a DalbitShared link | b6 | the place's roots and service folders: `DalbitBuild`, `Kit`, `Plan`, `Dalbit`, `Building`, district and Sky Garden roots |
| Build contract | new `studio/build/BuildNames.luau` + a DalbitShared link | b6 | every part, attribute and tag the build writes for runtime readers: Pivot, SizzleAt, Room, Index, Slot, Display anchors, rig `Cue`/`VipLo`/`VipHi`, `Rig`/`ClubRig`/`Music`, door `Open`/`SwingTime`, Grills, Motion tags, DayNight, Interior, TabletPlace, Plate, SkyArt, `Sound_<zone>` and the landing-leaf tag and attributes |
| Kit | `studio/build/Kit.luau` (stays at its path, Q1) | b6 | build values only, in strict build siblings; it re-exports moved runtime sections from their owners until the last reader switches, then drops them |

### 2.3 Who owns each cross-system fact

| Fact | Owner | How others reach it |
|---|---|---|
| What a character holds (`HeldItem`, `HeldKind` and the hand attributes) | food (Eat's hold module) | `Eat.hold(character, spec, onTaken)` / `Eat.release(character, kind)`; names from `Hand.ATTR` |
| "An event is on" | the sky | `SkyClock.read(...)`'s `eventOn` and `SkyEvent.changed`; `ServerStorage.DalbitClub.Event` retires |
| The club's server folder (Drop, GuestSetEnded) | the club (`ClubState`) | the club alone creates it; `EventDancers` goes (no reader) |
| The crowd level | NPCs (`Crowd`) | `Crowd.set(level)` for the sky, `Crowd.get/changed` for readers |
| Music transport (Track, TrackStart, NextStart, PausedAt) | sound (Playlists) | `MusicState.read(player)` (client and server), typed `Playlists` API for the sky's staff verbs |
| The beat in the club | the club (`ClubMusic`) | one pure reader over `MusicState`; see open item D1 |
| The day clock and nights | the sky | `SkyClock.read(sync:GetAttributes(), atmosphere, now)` returning a typed `Clock` |
| Table and seat registry, places | food | one typed `FoodApi` (lead, held, tables, seatsOf, partOf, drop, menuItem) and FoodBus's food half |
| NPC kitchen and jobs | NPCs | FoodBus's NPC half (`ticketsOf`, `dropFor`, `claimPlate`); `FoodBus.kitchen` stops being exported |
| Party desk remote and room config | NPCs | made under `ReplicatedStorage.DalbitNpcs` |
| The MOON profile wire | food/MOON (Profile) | `ProfileWire` (request names, `State` type, encode/decode); b3's `ProfileState` the one client listener |
| Meal, spill, toast events | food | `FoodEvents` (names, payload types, make once) |
| The dance protocol (Emotes config and remotes) | player (Emotes) | `DanceClient` (typed); the DANCE HUD stays the club's |
| Walla level on a zone | sound (Ambience) | `Ambience.walla(zone, level)` for Life |
| Holding a door open | the build's doors (`Doors`, Q6) | `Doors.hold(door, on)`; `Open` is read with `BuildNames` |
| Lift landing leaves (tag, attributes) | the build writes them; lifts read | names in `BuildNames`, written at build time (moves out of `Lifts.luau:1412-1452`) |
| Lift tickets and the service lift | lifts | `Lifts.arrive/depart/service` with exported `ArriveTicket`, `DepartTicket`, `ServiceHandle` types |
| Street guests handed to NPCs | streets | `StreetGuests.room/hand/take/out/reset`, fields private |
| Club crowd looks data | the club (data), NPCs (building a body) | others require `ClubberLookData`/`EventLooks` typed and dress with `NpcLooks`/`Garments` |
| Glowsticks | the club (`Sticks`) | Emotes requires `Sticks`, not ClubDance |

### 2.4 Location exceptions (recorded in the architecture map, not moved; Q4)

Tipsy (b1) in `studio/player`; ClubSpots and Clubbers (club rules the NPC side shares) in `studio/npc`; PartyClient (b1)
in food's folder until it stops being required; Catalogue (b2) in `studio/build` until its new home under
`DalbitProfile` is the one required; ProfileRules (server-only) in ReplicatedStorage; shared pure modules
(NightCount, LiftGui, Transport) in `client/` folders because that is the system's ReplicatedStorage half.

---

## 3. Pattern guide (for `docs/ops/rules.md` once approved)

One page. Each pattern names the file in the repo that shows it best.

**P1. A system's parts.** Names, Config, Remotes, API, State, pure Rules, thin wiring, `tests/` (table 2.1). The food
hand is the model: `Hand.luau` (names, no requires) → `HandRules.luau`, `Spots.luau` (pure) → `HandServer.luau`
(remotes, validation, limiter) → `HandClient.client.luau` over pure helpers → `tests/hand*.luau` (6b3-b2).

**P2. Names tables.** One frozen table per system, every name it owns, nothing else. Others import it; nobody retypes.
```lua
--!strict  -- studio/club/client/RaveNames.luau:1-16
RaveNames.MUSIC = "Music"
RaveNames.PREFIX = "Rave_"
```
A name another system owns is read from that system's table, never copied into yours (not `StreetNames.Inst.SkySync`).

**P3. Remotes.** Declared once with their classes; made by one idempotent creator; every handler checks types, the
pure rule, the per-player limiter, then acts.
```lua
-- 6b3-b2: ReplicatedStorage/DalbitFood/Hand.luau:172-184
Hand.REMOTE = table.freeze({ Hand = "Hand", HandResult = "HandResult", HandAim = "HandAim", Tablet = "Tablet" })
Hand.REMOTE_CLASS = table.freeze({ [Hand.REMOTE.HandAim] = "UnreliableRemoteEvent", ... })
-- 6b3-b2: ServerScriptService/DalbitFood/HandServer.luau:87-98
local function remote(name: string): Inst
	local r = remotes:FindFirstChild(name)
	if r == nil then r = Instance.new(Hand.REMOTE_CLASS[name]); r.Name = name; r.Parent = remotes end
	return r
end
local limiter = m.Interact.limiter(H.Gaps)
```
The handler shape is the sky's request entry (`Sky.server.luau:1105-1123`: type check, `target.ok`, gap, staff,
`StaffRules.refused`).

**P4. Handing state to another system: the owner's typed API (Q2).** The owner alone writes its state; another system
calls a function the owner exports, with a typed record. Reading attributes is free, with the owner's names.
```lua
-- studio/lifts/Lifts.luau:1487-1522: a narrow handle, the model to copy (add types)
function Lifts.service()
	...  serviceHandle = { floors = bank.floors, model = car.model, slots = car.slots,
		state = function() return stateOf(car) end, call = function(floor: string, dir: number?) ... end,
		send = function(floor: string) ... end, opened = bank.opened.Event }
-- 6b3-b2: DalbitFood/FoodWire.luau:42-48: dependencies passed in, typed by shape
export type DrinkDeps = { bus: { postJob: ((kind: string, key: string, spotId: string?, opts: any) -> any)? },
	playerOf: (char: Inst) -> Inst?, stewWater: (key: string) -> boolean, say: Say }
```
So the sky calls `ClubEvent`/`Crowd`, not `SetAttribute` on their folders. A build template script (DoorSwing and the
like) that others must steer gets a small module to call (Q6): the NPCs call `Doors.hold(door, on)`, and each door's
script listens to it.

**P5. Typed requires (Q5).** Siblings: `require("./X")`. Another system's module: declare its type from its fixed
location, which luau-lsp checks against the Rojo sourcemap and which never runs; find the module by names from the
owner's names table and cast it to that type. Never `:: any`.
```lua
type NpcWalk = typeof(require(ServerScriptService.DalbitNpcs.NpcWalk))     -- a type only, never run
local NpcWalk = require(npcs:WaitForChild(NpcNames.Module.NpcWalk)) :: NpcWalk
type Night = typeof(require(ReplicatedStorage.DalbitSky.NightCount))
local Night = require(sky:WaitForChild(SkyNames.Module.NightCount)) :: Night
```
I checked this with the gate's invocation (luau-lsp 1.70.1, `tools/luau/globalTypes.None.d.luau`, a
`rojo sourcemap` of `default.project.json`) on a probe file. The static path typed `NpcWalk` and reported
`Key 'thisDoesNotExist' not found in table 'NpcWalk'`. The cast typed `Night.at` and caught a wrong return type.
The same `require(folder:WaitForChild(...))` without the cast reports `Unknown require: unsupported path`, which is
why migrations reached for `:: any`. b1's `LifeCelebParty.luau:64` already uses the `typeof` form. A direct
`require` of the fixed location is not used (Q5).

**P6. Shared state with a named owner.** One `State` module per system, made once by the script and handed to its
modules; the header lists each field and its one writer module. No module-level mutable tables elsewhere.
```lua
-- 6b3-b2: ServerScriptService/DalbitFood/Food.server.luau:102-110
local state = FoodState.new()     -- each table's record and each player's meal; then handed to every module
```
`RaveBus.luau:2-3` and `StaffSpeech.luau` ("State: this module owns ...") show the header form.

**P7. Splitting a big file.** The file keeps its path and shrinks to a facade or thin wiring; the parts go to new
strict sibling files, each at 0 on every gate count when it lands (so the cut is a migration, not a paste), and the
baseline goes down in the same commit. Food.server on 6b3-b2 is the model (1,370 to 257 lines, twelve strict
siblings). Never rename the old file: the gate keys its baseline by path, and a rename needs a serve restart.

**P8. Lifetimes.** Every connection, Instance and callback a lifetime makes goes into its `Scope` and is cleaned once.
```lua
local scope = Scope.new()                          -- DalbitShared.Scope (from 6b3-b2's DalbitFood/Scope.luau)
local c = scope:add(signal:Connect(fn))
scope:clean()                                      -- newest first; the scope stays usable
```

**P9. Retiring a file.** Leave the file; stop requiring it. A Script that would still run gets `"Disabled": true` in its
`.meta.json`. Never delete or rename a mapped file (`docs/ops/rojo.md` "Rojo quirks").

---

## 4. Migration plan

**Rename and move batches: none.** Every step below is add-only (a new file, or an edit in place), so no step needs
a serve restart or a reconnect. The steps add files under mapped paths, plus a few DalbitShared symlinks (also
adds), and edit `.meta.json` files to disable retired Scripts. None changes `default.project.json`. Two moves were
considered and rejected:
- moving Tipsy to its owner's folder (a rename of eight mapped files, each reset to "new" by the gate);
- moving the ClubRig template out of `Build/` (a rename, plus `Build/init.luau:3673`'s clone source).

**Rules for every step:**
- New files are strict and at 0 on every gate count.
- An edited file's baseline only goes down.
- No `:: any` to get there (P5).
- Behaviour doesn't change unless a brief says so.
- `studio/build` steps merge at b6's MOONLIGHT turn as today.
- The new owner-folder Config files merge with their scripts, because no constructor reads them. b6 adds an offline
  check that `Build/` and `context/` never require a runtime Config.

**Standing hold.** `docs/BUILDER.md` (the user, 2026-10-31): no new split or Kit split until this proposal is approved.
The steps marked **split** wait for that; names tables, strict typing and API additions may start at once.

### Cross-area order

1. **Shared foundations (b6):**
   - DalbitShared helpers (`Scope`, `SayOnce`, `Limiter`, `PathFind`, `HudLayout`, `StoreRetry`) with tests;
   - the shared offline Kit loader (b6's C0b, which the user already approved);
   - `PlaceNames` merged;
   - `BuildNames`.
2. **Names tables, every area in parallel:**
   - b1 `Kit.Npc.Names` → `NpcNames`;
   - b2 `FoodRemotes`, `FoodEvents`;
   - b3 `PlayerNames` and the music names;
   - b4 `ClubNames`;
   - b5 `SkyNames`, `LiftNames`.

   Callers switch from literals. Typed requires (P5) land with each file's own migration.
3. **Owner APIs for the High ownership items:**
   - `Eat.hold/release` (b2), then b1's CelebHeld and the bars switch;
   - `SkyClock` and `SkyEvent` (b5), then b1, b2, b3 and b4 switch, and b4's `ClubState` takes the club folder;
   - `Crowd` (b1), then the sky switches;
   - b1's desk remote and rooms move under `DalbitNpcs`;
   - `FoodRemotes.ensure` (b2).
4. **Typed seams:**
   - FoodBus halves and `FoodApi` (b1 with b2);
   - `MusicState` and `ClubMusic` (b3, b4);
   - `ProfileWire` (b2, b3);
   - `DanceClient` (b3, b4);
   - Lift ticket types (b5, b1).
5. **Kit split (Q1), one section per owner per branch:**
   1. b6 moves the cross-section values out first (`Kit.ClubLife.NpcScale`, read 71 times by `Kit.Npc`; the house HUD
      order `Kit.ClubLife.Client.DisplayOrder`, copied by eight sections; the ReduceMotion name built under ClubLife).
   2. b6 moves constructor-read keys to `BuildNames` or build siblings.
   3. Each owner adds its `<Sys>Config` and `<Sys>Names`, and b6 changes Kit's section to `Kit.Npc = require(...)`.
      A section re-exported this way must sit in ReplicatedStorage, because the client copy of Kit can't require
      server modules. A server-only section moves together with all its readers in one step and is never re-exported.
   4. Readers switch; Kit drops the section.
6. **Splits (after approval):** the big files, per area (below), each by P7.

### b1: NPCs, staff, animation, Tipsy, celebrity visits

| # | Step | Kind | Waits for |
|---|---|---|---|
| 1 | `NpcNames` (DalbitHouse, HostLine, the NPC tag, door and seat names). SeatClient and HouseClient read it (today they type `"SitPromptName"`, `"DalbitHouse"`, `"HostLine"` as literals). Kit's `"DalbitNpc"` and `"DalbitHouse"` duplicates go | add | none |
| 2 | Typed requires through all of `studio/npc`: siblings by `require("./X")`, LifeDeps by P5; export `Party`, `Member`, `Staffer` from Machine and Staff | in place | b1's in-flight "Life* to 0 diagnostics" task (this is that task done by P5); 6b3-E's LifeFood, LifeJobs and LifeStaff edits |
| 3 | `Crowd` module (`set`, `get`, `changed`) over the crowd Config; the sky calls it | add | none (the sky's switch is b5's step 6) |
| 4 | LifeSetup stops creating `ServerStorage.DalbitClub`; `EventDancers` goes; Life reads events through `SkyClock`/`SkyEvent` | in place | b4 `ClubState`, b5 `SkyClock` |
| 5 | Desk remote and Rooms config made under `ReplicatedStorage.DalbitNpcs`; new `client/PartyJoin.luau`; food's MenuPanel looks there; `PartyClient.luau` stops being required | add | the HostDesk split (step 9), b2's agreement |
| 6 | FoodBus: an exported `FoodSide` and `LifeSide` type, `installFood/installLife`, declared `trayFor`/`setDown`, new `ticketsOf`, `dropFor`, `claimPlate`; `FoodBus.kitchen` no longer exported; Celeb's kitchen adapter uses `claimPlate` | in place, additive | b2's tray contract change (`trayForJob`, b2.md next step 3), landing together |
| 7 | CelebHeld calls `Eat.hold/release` and stops writing the hand | in place | b2 step 3 |
| 7a | LifeWalk, LifeController and LifeVisits hold doors through `Doors.hold(door, on)` (Q6), and stop writing `HoldOpen`; walla through `Ambience.walla` | in place | b6 step 8, b3 step 7 |
| 8 | LifeState: owner-named sub-records (`books`, `scan`, `links`, `lift`, `jobs`, `host`), one writer module each; `visitGroup` behind one module | in place | step 2 |
| 9 | **Split** NpcWalk (stays the facade; `NpcWalkRules` pure first, then `NpcGround`, `NpcSeatReach`, `NpcCrowd`, `NpcPartyWalk`) and HostDesk (stays the facade; `HostRooms`, `HostInvites`, `HostDeskCalls`, pure `PlateRules`) | add | approval; bug-triage items 3 (NpcWalk) and 6 (HostDesk release) |
| 10 | Pure extractions with tests: `LifeTally`, `StaffAnimRules`, `OrderRoute` | add | 6b3-E's LifeFood edits |
| 11 | Life's looks: require `ClubberLookData`/`EventLooks` by type and dress with `NpcLooks`/`Garments`; stop requiring ClubLooks; LifeLinks' silent pcalls warn | in place | b4 step 8 |
| 12 | Tipsy: typed requires (P5); files stay in `studio/player` (recorded exception) | in place | none |
| 13 | `build_anims.py` split into `anims/rig.py`, `anims/emit.py`, `anims/sets/*.py` (not Rojo-mapped) | add | none |

### b2: food, ordering, the MOON shop, bars

| # | Step | Kind | Waits for |
|---|---|---|---|
| 0 | 6b3-b2 merged as b2.md plans, every new file re-zeroed under luau-lsp. Files added on the branch after `fcfd84dd` (HandServer, FoodWire, MenuCard and the rest) have reached no served checkout, so renaming any of them to fit this plan costs nothing until the merge | in flight | b2.md next steps 1, 2, 6 |
| 1 | `FoodRemotes` (every food remote's name and class, `Hand.REMOTE` re-exported) and `FoodRemotesServer.ensure`; MenuServer, Eat, FoodWorld, Setting and HandServer take their remotes from it; the Place remote gets the limiter | add | 0 |
| 2 | `FoodEvents` (MealComplete, GiftDelivered, Spill, ToastDone, Drink, Chaser: names, payload types, made once); Profile requires it in place of the dotted hooks; Kit's duplicate `Kit.Food.Tipsy` block goes | add | 0 |
| 3 | `Eat.hold(character, spec, onTaken)` and `Eat.release(character, kind)` in EatHold; Bars stops listening on `Act`; `Hand.ATTR` the only held names | add, then edits | 0; b2.md next step 4 (multi-bite rework of the same code) |
| 4 | `FoodApi` (typed facade for lead, held, tables, seatsOf, partOf, drop, menuItem), merged with FoodBus's food half where one seam serves | add | b1 step 6 |
| 5 | `ProfileWire` (REQUEST names, `State` type, encode/decode, round-trip test); Profile.server sends with it | add | none |
| 6 | **Split** Setting (stays the facade: `PlaceOwners`, `SettingLay`, `SettingTop`, `DinePublish`, `SettingFlair`) and Profile.server (stays thin: `ProfileStore` on `StoreRetry`, `ProfileRequests`, `ProfileWear`, `ProfileHooks`) | add | approval; 1, 2; b2.md next step 9 |
| 7 | `Scope` users switch to `DalbitShared.Scope`; food's copy stops being required. The hand-written warn-onces use `SayOnce` | in place | b6 step 1 |
| 8 | Bars requires the server Kit, uses EatHeldModel's weld, and moves lay logic into BarRules | in place | 3 |
| 9 | Catalogue: new strict `DalbitProfile/Catalogue` home; the `studio/build` file becomes `return require(new)` until its readers switch | add | b6's turn for the old file |
| 10 | Runtime-only `Kit.Food`/`Kit.Profile` names into the food and profile Names; values into `FoodConfig`/`ProfileConfig`; TabletPlace and Display-anchor keys stay with the build (`BuildNames`) | add | the cross-area Kit order |

### b3: player features and sound

| # | Step | Kind | Waits for |
|---|---|---|---|
| 0 | Stage 2: sound and emotes are on main (`261d4531`, `44b6ebb2`); `b3-cq-settings` is in flight. The 15 `:: any` requires stage 2 added go to P5 typed requires | in flight, in place | b3 |
| 1 | `PlayerNames` (folder, Configs, Roblox names), feature tables keep only GUI names | add | 0 |
| 2 | `MusicState` (client and server reader over `SoundNames.Attr`, finds players by the existing tag plus a new `Zone` attribute); `PlaylistRules` (pure transport state machine) with tests; Playlists exports a typed API with verbs from `Kit.Sound.Staff` | add | 0 |
| 3 | `DanceClient` (typed Emotes config, remotes, attributes in `EmoteNames.Attr`); `DancePlay.musicOf/eventOf` move to the club (b4 step 3) and stop being required here | add | 0; b4 adopts |
| 4 | `ProfileState` becomes the one client listener on b2's wire (Config, Toast, Request outbox) using `ProfileWire` | in place | b2 step 5 |
| 5 | **Split** MoonHud (stays as wiring; `MoonShopTab`, `MoonOwnedTab`, `MoonAlbumTab`, `MoonStatsTab`, `MoonEventsTab`, `MoonToast`) | add | approval; 1, 4. b2.md next step 9 lists this split as b2's; the area map says MoonHud is b3's (flagged to the director) |
| 6 | Kit-to-Configuration publishers (Moon, Events, PhotoMode, Sprint) retire as clients read their Configs from DalbitShared; Scripts disabled by `.meta.json` | in place | the cross-area Kit order |
| 7 | `Ambience.walla(zone, level)` for Life; Life stops writing on the Sound models | add | none |
| 8 | Pure moves: Ambience curves, Emotes pair placement into DanceSession, Settings' scheduler into SettingsRules | add | 0 |

### b4: the ECLIPSE club

| # | Step | Kind | Waits for |
|---|---|---|---|
| 1 | `ClubNames` (the `ClubLife` config name typed at 10 sites, rig and signal attributes, cue values, `ClubShakeScale`, `StickWash`, `Anim_`); test against Kit.ClubLife.Client keys | add | none |
| 2 | `ClubZone` (in-club box, pit oval, rig finder by `BuildNames`) replacing three `inBox` and four rig finders | add | 1, b6 `BuildNames` |
| 3 | `ClubMusic` (pure reader over b3's `MusicState` and `Transport.at`) replacing `ClubLife.music/trackTempo/djBeat/beatOf`, `ClubDance.player`, `DanceTempo.track`, `DjGear.readMusic`, DanceBounce's downbeats, RaveRig's clock inputs; it takes DancePlay's rig knowledge | add | 1; b3 step 2; open item D1 |
| 4 | `ClubState` (the only creator of `ServerStorage.DalbitClub`, Drop, GuestSetEnded); `Event` and `EventDancers` retire there | add | b1 step 4, b5 `SkyEvent` |
| 5 | `Sticks` (from `ClubDance.sticks`); Emotes requires it | add | none |
| 6 | **Split** ClubLife.server along its marked seams (`ClubFloor`, `ClubStint` pure, `ClubCycle`, `ClubDjs`, `ClubTrips`, `ClubGuest`, `ClubB2bLoop`, `ClubCast` pure); the script stays as thin wiring at its path | add | approval; 1 to 4 |
| 7 | ClubRig: its logic in new club modules (`RigSignal` pure detector, `RigWash`, `RigHeads`, `RigShow` runner) under `studio/club/client`; at a b6 build turn, `Build/ClubRig.client.luau` is edited in place down to a thin loader of `RigShow`, after which rig changes go live through Rojo without a rebuild; the Rave_Own/Yield attribute handoff folds into a RaveBus-style module | add; one in-place b6 edit | 1 to 3; b6's build turn |
| 8 | Looks: `ClubLooks`/`EventLooks` strict; other areas require the data by type | in place | none |
| 9 | **Split** DanceHud (chips, panel, slider) over `DanceClient` | add | approval; b3 step 3 |
| 10 | One club floor: house guests dance through the club's engine (`ClubDance.join/leave` for Life's dancers) | add | b1's 6b3 work in LifeClub; a design brief (it changes behaviour) |

### b5: lifts, sky, streets, display

| # | Step | Kind | Waits for |
|---|---|---|---|
| 1 | Strict flips of the zero-literal pure modules (NightCount, StaffRules, CrowdRow, SkyLit, SkyRead, Interior, Rumble, LiftGui, Dispatch) | in place | none |
| 2 | Streets' nine `:: any` casts replaced by P5 typed requires (routed by the director); StreetNames imports the sky, lift and NPC names instead of copying them | in place | names tables from b1 and b5 |
| 3 | `SkyNames` (`Sync`, attributes, request verbs, fade verbs), `Kit.Atmosphere.Attributes` asserted to hold the same keys; `LiftNames` (children, actions, door states, part and state attributes); readers switch | add | none |
| 4 | `SkyClock` (pure, on NightCount, typed `Clock` with `eventOn`, `onClock` explicit) and `SkyEvent` (reader and `changed`); then b1, b2, b3 and b4 drop their five copies | add | 3 |
| 5 | Sky writes go through owners: `Crowd.set` (b1), and the `DalbitClub.Event` write stops when b4's `ClubState` reads `SkyEvent` | in place | b1 step 3, b4 step 4 |
| 6 | `LiftTypes` (ticket and handle types) and `LiftRules` (the pure half of Lifts.luau, re-exported); b1 drops `:: any` on Lifts; `LiftRequest` gets the shared limiter | add | 3 |
| 7 | `SkyDerive` (Atmosphere checks and carrier geometry, pure, tested on build_mock) and `SkyRain` (shower planning, pure); `NightGlow` read from the build's values instead of the Context constructor | add | approval for the cut; b6 moves NightGlow |
| 8 | **Split** Lifts (stays the facade; `LiftState`, `LiftCalls` pure, `LiftTickets`), `LiftBuild.light` to `LiftButtons` | add | approval; 6 |
| 9 | Landing-leaf tags written by the build from `BuildNames`; Lifts reads them | in place (b6 and b5) | b6 `BuildNames`, a b6 build turn |
| 10 | `StreetGuests` functions only (`room`, `hand`, `take`, `out`, `reset`) | in place | b1 agrees (LifeParties only calls `hand`) |
| 11 | Display: names from one constant; clients read `DisplayConfig`; the `DalbitDisplay` bag stays for the loading screen | in place | the cross-area Kit order |

### b6: the building code, gates, loose service scripts

| # | Step | Kind | Waits for |
|---|---|---|---|
| 1 | Shared Kit loader for offline tests (C0b) | tooling | none (approved) |
| 2 | DalbitShared helpers (`Scope`, `SayOnce`, `Limiter`, `PathFind`, `HudLayout`, `StoreRetry`) with tests | add | none |
| 3 | `PlaceNames` merged (`b6-names`); `BuildNames` with a DalbitShared link; b6's planned C5 (templates' names) targets `BuildNames`, not Kit | add | 1 |
| 4 | Kit's cross-section values out (NpcScale, DisplayOrder, the ReduceMotion name), then constructor-read keys out of runtime sections | in place | 3 |
| 5 | Kit's build-only sections into strict siblings (`KitShape`, `KitPalette`, `KitDetail`, `Joint`, `KitAudio`); Kit re-exports | add | 1 (C1/C7) |
| 6 | Kit's runtime sections handed to their owners (Q1, cross-area order step 5); an offline check that Build/ and context/ never require a runtime Config; Kit becomes a strict facade | in place | 4, the owners' Config modules |
| 7 | **Split** `Build/init.luau` (keeps the registries; `Systems`, `ZonesMain`, `ZonesLower`, `PropZones`, `Sound` strict children) and Fitout (five family siblings after the require cycle is broken) | add | approval; C10, C3 |
| 8 | Pure siblings for the templates: `MusicZones`, `DoorState`, `TaxiRoute`, with tests. A door module (Q6), new `studio/services/ServerScriptService/DalbitDoors/Doors.luau` with `hold(door, on)` and a typed `changed`, which DoorSwing listens to in place of `HoldOpen` | add; the DoorSwing template edit at a build turn | 3; b1 switches LifeWalk, LifeController and LifeVisits |
| 9 | `LobbyPlan` (Circulation's pure planner as a strict sibling both Build and Life require); SeatGroups' build use typed | add | b1 |
| 10 | Build5o's `_G.Build5oJobs`: kept under the user's exemption for edit-time tools (Q7), named in Build5o's header; rules.md's "no `_G`" line gains the exemption | in place (header, rules.md) | approval |
| never | Kit.luau, Plan.luau and their DalbitShared links move | — | — |

---

## 5. Open items

- **D1 (the user, later; behaviour, not structure). One beat for the club.** `ClubMusic` will host the three grid
  anchors and two time bases as they are today, so behaviour doesn't change. Choosing one grid (first cue, first drop
  or drop-aligned phrases) and one time base (the server clock or each client's track position) changes what
  dancers, the DJ's hands and the lights do. I recommend the server clock with one anchor, decided in a club design
  brief with a listening check.
- **Conflicts flagged to the director:** b5's streets casts (sent; routed to b5); b3's stage 2 casts (sent); b2.md lists the MoonHud split as
  b2's, while MoonHud is b3's file; `docs/builders/b4.md:12` names the building and gates as b5's (they are b6's);
  b6.md's "flat siblings" Kit plan versus the user's Q1 answer for runtime sections.
