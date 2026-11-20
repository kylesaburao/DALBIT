# Builders and their topic areas

Builders are the director's `builder` subagents (`.claude/agents/builder.md`): long-term orchestrators, one per
open test place and at least one with none (the user: "1 moonlight + >=0 test places has at least 1 builder"), each owning one topic area across phases (the user, 2026-10-31: "builders act as long term
persistent orchestrators that own a topic area"). Every phase item, bug and migration in an area goes to its
builder; other builders send it the changes they need in its files.

Each builder keeps its area's durable state in `docs/builders/<name>.md` and updates it at each phase end and
before the director stops or compacts. A new builder for an area starts from that file.

## Replacing a builder

**An idle builder past the cache window is replaced, not woken** (the user, 2026-11-14: "the duration since the last
time the builders have been active is beyond token cache duration so if possible use new builders, unless the builder
itself has state or knowledge that cannot be recovered without waking it up"). Before resuming a builder that has been
idle longer than the prompt cache lasts, the director checks its area file and main. If they hold its state, the
director starts a new builder from them.

A subagent can't be compacted (the user tested it, 2026-10-31). A builder owns its area for a while, and when
its context grows too large the user asks the director to switch to its replacement (the user: "a builder owns
a given area for a while, and I ask you to switch over to its replacement once its context window gets too
large"). The director doesn't replace builders on its own initiative, except under the trial below. On the user's word:
1. Tell the builder to reach a safe point: let its current work and helpers finish on their own, push every branch,
   update `docs/builders/<name>.md` (area, files, branches and shas, what's live, in flight, open items, next
   steps), merge that docs-only change to main, and send the sha in its final report.
2. Start a new `builder` subagent with the same name, area and test place, pointed at that file and the brief.
3. Tell the other builders the new builder's id if it changed. The old one is never resumed: once its area file is on
   main and it has no helper still running, the director stops it with TaskStop, so no message from a peer or helper can
   wake it (TaskStop also kills every helper it started: on 2026-11-11 stopping the old b6 killed five running implementers;
   while helpers run, leave the old builder idle and send it nothing; a killed helper resumes from its own transcript when
   the new builder messages it by id) (the user,
   2026-11-11, after a replaced b4 kept waking at 700k tokens: "its destroying my usage"). The director watches every
   builder's `subagent_tokens` in its notifications and starts the 400k replacement below without waiting to be told.

### Trial: overlapped replacement at 400k tokens (the user, 2026-10-31)

The user: "when a builder reaches 400k tokens, it should start to wind down its tasks. In parallel, its replacement
to begin to ramp up. Once the prior version of the builder is complete, the handoff to the replacement completes."
While this trial runs, the director starts it on its own, without asking:
- **Trigger:** a builder's completion notification shows `subagent_tokens` of 400,000 or more. That field is the
  only figure the director sees; whether it is the live context or a running total is unverified.
- **Not near close-out** (the user, 2026-11-01: "Please document a rule to not do the subagent ramp up procedure when
  close to closeout - it's wasteful."): when the session's scope is nearly done (the builder's queue is down to work
  already in flight, or the director is heading to the close-out), start no replacement. The builder finishes its
  in-flight work, writes its area file at the close-out and stops; the next session starts fresh builders from the
  file.
- **Wind-down (the old builder):** it dispatches nothing new. Its current work and running helpers finish on their
  own; nobody presses it to cancel, cut short or hurry them (the user: "they should simply be allowed to let their
  current work finish"). It merges or pushes their work as usual. Then it writes `docs/builders/<name>.md` (as in step 1 above), merges that docs-only change
  to main, and sends the sha in its final report. It keeps answering peers until then.
- **Ramp-up (the replacement, in parallel):** a new `builder` with the same name, area and test place. Until the
  handoff it only reads: HANDOFF, BUILDER.md, its area file, the briefs and the code it will own. It dispatches
  nothing, merges nothing, writes nothing to Studio and messages only the director.
- **One subagent cap for both** (the user, 2026-10-31: "They both share the same subagent cap"): the old builder
  and its replacement share one cap of eight between them. Helpers the old builder still has running after the
  handoff count against that eight until they finish.
- **Handoff:** when the old builder's final report arrives, the director tells the replacement to re-read
  `docs/builders/<name>.md` at that sha and take over, and gives the other builders the replacement's id. The old
  builder is never resumed; messages from its leftover helpers go to the replacement.

## The area map

| Builder | Test place (port) | Area | Area file |
|---|---|---|---|
| b2 | TestPlace2 (34873) | The towers, the Seoul site, Below and the train | `b2.md` |
| b3 | TestPlace3 (34875) | NEEDLE, the stadium roof and the Stadium | `b3.md` |
| b4 | none (offline only) | The Rust tools (brief 62): `tools/rs/` and each Python tool it rewrites until the switch | `b4-rust.md` |
| b5 | none (offline only) | The Rust seoul rewrite, then the other building generators (brief 62 items 3 and 5): the `seoul` crates in `tools/rs/` and each Python generator they replace until its switch | `b5-rust-seoul.md` |
| b6 | none (offline only) | The Rust tower facades (brief 64): the Towers section's built parts in `tools/rs/seoul-facades`, the Folders and Models package and the deploy tooling | `b6-rust-facades.md` |
| g1 | TestPlace (34874) | Gameplay (brief 61): monetization, player shifts and the DJ fixes | `mb1.md` |
| g2 | TestPlace4 (34876) | Gameplay (brief 61): retention, the DJ and chef game systems, TABLESIDE GRILL | `mb2.md` |
| g3 | see `docs/M1-HANDOFF.md` | Gameplay (brief 61): tool-based jobs | `g3.md` |
| gust-sky | none (offline only) | MOONLIGHT's move into GUST's junction storey (brief 66): the building frame, the Build, Snapshot and gates, the elevator hall and spawn at G, and the move's work in the house's runtime areas with no builder (NPCs, lifts, sky, sound, streets, updraft, music rooms) and the frame conversions in food, bars, work, mix and club (brief 66 "The director's calls on step 1") | `gust-sky.md` |
| sky-rain | none (offline only) | The rain (brief 66 answer 21.5): the rain carriers in `studio/sky/SkyCarriers.luau`, the client rain and street rain, `client/DryZone.luau`, and the build-time sky mask that replaces them (under dir1) | `sky-rain.md` |
| gust-lobby | none (offline only) | GUST's ground hall fit-out (brief 64), with room for the house's elevator hall and spawn (brief 66) | `gust-lobby.md` |
| b7 | none (offline only) | The towers' detail pass (brief 64 item 31.2), and the near-view detail design of MOONLIGHT's facade in J (brief 66) | `b7-tower-detail.md` |
| g4 | TestPlace3 (34875) | The venue DJ (brief 61), and ECLIPSE's playback through the building frame (brief 66) | `mb4.md` |
| npc-clock | TestPlace (34874) | NPC animation on each client's clock (brief 61 item 242): one client-played animation system for every NPC body, spanning `studio/npc`, `studio/club` and the NPC body code; started from `b1.md`, `b4.md` and `b6-club.md` as records | `npc-clock.md` |
| lifts | none (offline only) | The lifts' runtime (`studio/lifts`, `Kit.Lifts`): brief 82, the moving glass park lift (under dir5) | `lifts.md` |
| linux | none (offline only) | The repository in a Linux container (brief 84): the Dockerfile and compose file, portable paths in the tools and scripts, Rojo and Claude Code in the container, the landing's container check | `linux.md` |

g1 to g3 report to the gameplay director (`docs/M1-HANDOFF.md`), never to this director. Earlier sessions' files are in
`history/`.

Areas with no builder now. The director routes their work to the closest builder; the record is the last owner's file:

| Area | Owns | Record |
|---|---|---|
| NPCs, staff and animation | `studio/npc` (Life and its modules, Staff, Service, Kitchen, Seating, walking, looks), `studio/anim`, tipsy (`Tipsy.luau` and its effects), celebrity visits (`DalbitCeleb`) | `b1.md` |
| Food, ordering and the MOON shop | `DalbitFood` (Menu, Eat, Interact, Grill, Stew, Setting, PlaceClient, TableItems, FoodModels, MenuPanel and the rest), `DalbitBars`, `DalbitProfile` (MOON, the shop) | `history/b2-history-food.md`, `history/b2-history-moon.md` |
| Player features and sound | `studio/player` (settings and the mixer, sprint, emotes and the wheel, dance sessions, photo mode, events, the updraft, `HudText`, `EdgeSlot`), `studio/sound` (playlists, ambience, music sync, footsteps), `studio/first` (the loading screen) | git history (`history/b3-history-ordering.md` names it) |
| The ECLIPSE club | `studio/club` (club NPCs, DJs and cues, dances, the rig and lights, the DANCE HUD, glowsticks, the camera shake) | `b4.md`, `b6-club.md` |
| Lifts, sky, streets and display | `studio/lifts`, `studio/sky`, `studio/streets`, `studio/display` | `b5.md` |
| The building code, gate tools and loose service scripts | `studio/build`, `studio/context`, `plans/`, `studio/gates`, `tools/luau`, and the unowned `studio/services` folders (Lighting, SoundService, StarterGui, StarterPack, StarterPlayer, Teams, TextChatService, `DoorWords`) | `b6.md` |

The Seoul 2100 areas (brief 42) have their own files. The director takes them over next session, with no second
director (the user, 2026-11-03). `docs/D2-HANDOFF.md` maps their places and next steps:

| Builder file | Area |
|---|---|
| `s1.md` | Core, Site and district (`seoul_plan.py`, the rows, the Build5o `seoul` kind, the district roads) |
| `s2.md` | Stadium shell (the drum, the concourse wells, the tower joints) |
| `s3.md` | Production and show data (the stage, pylons, ladders, well guards, the stadium's show entry) |
| `s4.md`, `s4-interiors.md` | Towers (the v2 placement and footprints, the shells, lines and crowns; the lobbies, terraces and sky floors) |
| `s5.md` | Technical levels below the street (Below, its lifts' lobbies, the service ramps) |

The brief 42 session's split (the user, 2026-11-03, three test places): b1 (TestPlace) `s2.md` and `s3.md`; b2 (TestPlace2)
`s5.md`; b5 (TestPlace5) `s1.md`; b3 (TestPlace3) `s4.md` (shells, placement, lines, crowns); b4 (TestPlace4) the tower
interiors, `s4-interiors.md` (lobbies, terraces, sky floors).

With fewer builders than areas, the builders take the areas between them (one builder takes them all when
there's no test place); the table shows the split for the current count.

With five test places every area has an owner (the user's split, 2026-10-31), plus b6 with no test place for offline work (the user, 2026-10-31). With fewer, the director folds
areas into the closest builder and proposes the split to the user.
