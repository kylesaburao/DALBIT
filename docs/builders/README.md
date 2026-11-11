# Builders and their topic areas

Builders are the director's `builder` subagents (`.claude/agents/builder.md`): long-term orchestrators, one per
open test place and at least one with none (the user: "1 moonlight + >=0 test places has at least 1 builder"), each owning one topic area across phases (the user, 2026-10-31: "builders act as long term
persistent orchestrators that own a topic area"). Every phase item, bug and migration in an area goes to its
builder; other builders send it the changes they need in its files.

Each builder keeps its area's durable state in `docs/builders/<name>.md` and updates it at each phase end and
before the director stops or compacts. A new builder for an area starts from that file.

## Replacing a builder

A subagent can't be compacted (the user tested it, 2026-10-31). A builder owns its area for a while, and when
its context grows too large the user asks the director to switch to its replacement (the user: "a builder owns
a given area for a while, and I ask you to switch over to its replacement once its context window gets too
large"). The director doesn't replace builders on its own initiative, except under the trial below. On the user's word:
1. Tell the builder to reach a safe point: let its current work and helpers finish on their own, push every branch,
   update `docs/builders/<name>.md` (area, files, branches and shas, what's live, in flight, open items, next
   steps), merge that docs-only change to main, and send the sha in its final report.
2. Start a new `builder` subagent with the same name, area and test place, pointed at that file and the brief.
3. Tell the other builders the new builder's id if it changed. The old one is never resumed.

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
  handoff count against the replacement's five until they finish.
- **Handoff:** when the old builder's final report arrives, the director tells the replacement to re-read
  `docs/builders/<name>.md` at that sha and take over, and gives the other builders the replacement's id. The old
  builder is never resumed; messages from its leftover helpers go to the replacement.

## The area map

| Builder | Test place (port) | Area | Owns |
|---|---|---|---|
| b1 | TestPlace (34874) | NPCs, staff and animation | `studio/npc` (Life and its modules, Staff, Service, Kitchen, Seating, walking, looks), `studio/anim`, tipsy (`Tipsy.luau` and its effects), celebrity visits (`DalbitCeleb`) |
| b2 | TestPlace2 (34873) | Food, ordering and the MOON shop | `DalbitFood` (Menu, Eat, Interact, Grill, Stew, Setting, PlaceClient, TableItems, FoodModels, MenuPanel and the rest), `DalbitBars`, `DalbitProfile` (MOON, the shop) |
| b3 | TestPlace3 (34875) | Player features and sound | `studio/player` (settings and the mixer, sprint, emotes and the wheel, dance sessions, photo mode, events, the updraft, `HudText`, `EdgeSlot`), `studio/sound` (playlists, ambience, music sync, footsteps), `studio/first` (the loading screen) |
| b4 | TestPlace4 (34876) | The ECLIPSE club | `studio/club` (club NPCs, DJs and cues, dances, the rig and lights, the DANCE HUD, glowsticks, the camera shake) |
| b4 (from 2026-11-11) | none (offline only) | Rust tooling (brief 62) | `tools/rs/` and each Python tool it rewrites until the switch; area file `b4-rust.md` (the earlier b4's club record stays in `b4.md`) |
| b5 | TestPlace5 (34877) | Lifts, sky, streets and display | `studio/lifts`, `studio/sky`, `studio/streets`, `studio/display` |
| b5 (from 2026-11-11) | none (offline only) | The Rust seoul rewrite, then the other building generators (brief 62 items 3 and 5) | the `seoul` crates in `tools/rs/` and each Python generator they replace until its switch; area file `b5-rust-seoul.md` (the earlier b5's records stay in `b5.md` and `b5-lasers.md`) |
| b6 | none (offline only) | The building code, gate tools and loose service scripts | `studio/build`, `studio/context`, `plans/`, `studio/gates`, `tools/luau`, and the unowned `studio/services` folders (Lighting, SoundService, StarterGui, StarterPack, StarterPlayer, Teams, TextChatService, `DoorWords`) |

The brief 41 session (2026-11-02 to 11-03) split differently. b1 had the club show integration and the venue runner
(`studio/club`, ClubRig). b2 had the show core (`studio/club/client/Show/`, the scenes and song registration). b3
had sound and lifts (`studio/sound`, `studio/lifts`, the sky STAFF rows, CityLights). b4 had the club crowd and the
NPC seating (ClubSpots, LifeClub, `studio/npc` seating). Each one's state is in its own file.

The Seoul 2100 areas (brief 42) have their own files. The director takes them over next session, with no second
director (the user, 2026-11-03). `docs/D2-HANDOFF.md` maps their places and next steps:

| Builder file | Area |
|---|---|
| `s1.md` | Core, Site and district (`seoul_plan.py`, the rows, the Build5o `seoul` kind, the district roads) |
| `s2.md` | Stadium shell (the drum, the concourse wells, the tower joints) |
| `s3.md` | Production and show data (the stage, pylons, ladders, well guards, the stadium's show entry) |
| `s4.md` | Towers (the v2 placement and footprints, the shells, lines and crowns, the lobbies, terraces and sky floors) |
| `s5.md` | Technical levels below the street (Below, its lifts' lobbies, the service ramps) |

This session's split (the user, 2026-11-03, three test places): b1 (TestPlace) `s2.md` and `s3.md`; b2 (TestPlace2)
`s5.md`; b5 (TestPlace5) `s1.md`; b3 (TestPlace3) `s4.md` (shells, placement, lines, crowns); b4 (TestPlace4) the tower
interiors, `s4-interiors.md` (lobbies, terraces, sky floors).

With fewer builders than areas, the builders take the areas between them (one builder takes them all when
there's no test place); the table shows the split for the current count.

With five test places every area has an owner (the user's split, 2026-10-31), plus b6 with no test place for offline work (the user, 2026-10-31). With fewer, the director folds
areas into the closest builder and proposes the split to the user.
