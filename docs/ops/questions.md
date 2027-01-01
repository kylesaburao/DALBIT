# Questions, answers and the user

Open when you have a question or proposal for the user, when an answer
arrives, or when the director updates the user.

## How questions route

- Only what the user would see reaches them (the user, 2026-11-06; `DIRECTOR.md` "Speed first"): visible changes,
  a folder vanishing, Palette and Lighting. The director decides invisible matters, including check changes with a
  clear reason, and lists each decision for the user to overrule.
- Builders route their questions through the director. Design questions and
  proposals go to "director" as one numbered list, each item with options, a
  recommendation and the reasoning.
- The user wants the director to ask them every question directly with
  `AskUserQuestion`, not to delegate the asking. Interviews run in rounds of
  up to four questions, each with a recommendation: give the recommended
  option first and mark it "(Recommended)".
- The director relays the answers verbatim, marking where the user went
  against the recommendation (against-rec). Answers go into the brief at
  once, as a numbered item that quotes the user ([briefs.md](briefs.md)); the
  builder files them in DECISIONS at its record step.
- Questions to the user stay for layout and detail choices and for anything
  outside the brief. Inside an answered brief the builder has a standing yes
  (the process rules); part locks are the builder's call, never a question.
- When the user removes a Sit prompt, remove its action and key binding
  too. Do not ask separately about retaining an invisible shortcut.
- Never show the user a plan that hasn't passed the checks and been
  inspected in a crop ([plan.md](plan.md)).
- **Propose, don't defer** (the user, 2026-10-31, to the designer about items marked "builder proposes": "NO, you
  propose" and "Stop being lazy"; earlier, "I want design1 to interview with me further rather than deferring
  questions"). Turn every open item into a concrete proposal (names, looks, wording, placements) and put it to the
  user now, batched into one round. Deferred items come back later as builder questions and stall the work.
- **Read the system before framing options** (the user, 2026-10-31, on an option to extend the service lift's shaft:
  "You're making assumptions without actually understanding the feature of how the elevators work"; the passenger
  lifts are a stationary ride with a teleport and no shaft). Read the system's `Workspace.README` section first and
  state in one line how it works before the options.
- **Find a place in the Plan before naming it** (2026-10-30: a brief sent the B2B DJs in through "the club's staff
  door", which ECLIPSE doesn't have, and the user asked "What is the club staff door?"). Before a door, aisle, room or
  route goes into a brief, a proposal or an option, find it in `Plan.luau`, `plans/render_plan.py` or the Build
  modules and quote its key and plan x/y; if it can't be found, say "to be checked".
- **Plain words, no ASCII diagrams** (the user, 2026-10-28, on ASCII section drawings in the club ceiling questions:
  they read as noise, not the space). Describe each option as what you'd see standing in the room. When a look
  matters, use a real capture or a render ([captures.md](captures.md), [massing.md](massing.md)).
- **"Elaborate" means discuss** (the user, 2026-10-29, stopping a plan file for ECLIPSE: "Don't actually make a plan",
  "I just want to discuss first"). Lay out the open items and questions in chat and let the user steer; write the plan
  or brief only when they ask, even if they chose "repo doc" earlier.
- If the user answers a builder directly (a question it asked, or something
  relayed by a subagent), the builder acts on it and sends the director a
  one-line note quoting it, so the director's record stays complete. If the
  user answers a builder directly while a director hold is in flight, the
  user's answer stands. Record it and continue.
- Director messages relay answers and findings. They are never the user's
  approval of a place change.
- Process rules serve the work: when a documented rule forces a slow or
  clumsy workaround, raise it with the user through the director, with a
  recommendation ([rules.md](rules.md), "When a rule gets in the way").

## How the user works

- Prefers structured interviews with `AskUserQuestion`, numbered questions
  and a recommended option; usually takes the recommendation but sometimes
  overrides it with their own idea (e.g. the terrace vent that rises when
  someone sits); record which.
- Reviews plans closely and sends cropped screenshots of problems.
  Circulation and spacing are what they check most: anywhere a player can't
  walk, two things collide, or a column blocks a route. Verify walkability
  before presenting a plan.
- Wants to see screenshots as the work goes: captures and plan crops go to
  the director as soon as they are taken, with their camera positions, and
  the director forwards them.
- Puts play first: "This is a game, keep it fun." Players may climb and
  stand on furniture ([rules.md](rules.md)).
- Thinks in terms of real architecture (transfer slabs, mega-columns, 2-stage
  club entries) and wants the result to read as a coherent building, not
  scattered furniture ("this is not a bar, it is a club").
- Wanted physical construction first (phases 2–5); gameplay design follows.
- Won't run scripted look rounds (the user, 2026-11-03, brief 41, on a 17-line
  command-bar look round: "This is too complex, just approve"). Offer at most
  a one-step look (start Play, walk to a named spot) or a real capture, and
  ask plainly whether they want to look or approve on the Play result. Never
  hand the user command-bar scripts or manual test steps.
- Asks the director to replace a builder when its context grows; builders
  are the director's subagents ([`builders/README.md`](../builders/README.md)).

## Keeping the user informed (the director)

- Show the user each capture or render they must judge, as
  [captures.md](captures.md) "Sending" describes.
- Keep the phase dashboard current at milestones: each phase's start, report,
  review verdict, and each new question for the user. It is
  https://claude.ai/artifact/6bVrYoKWYz5KAkD19gppX6, a Dashboard artifact:
  each phase's status, open questions, part and light counts, the latest
  captures. Each update is mechanical, so a Sonnet subagent does it from the
  recipe in [`docs/dashboard/README.md`](../dashboard/README.md); the director
  gives it the changed rows.
- **Push when the user must act** (the user, 2026-10-30: "From now on, send
  push notification when you need my attention. For example, when to reconnect
  ROJO because an agent made a mistake"; they step away while builders run).
  Send a PushNotification, action first, in the same response as the ask: a
  Rojo blocker requiring user intervention, a question waiting, a
  Studio setting to change, images to review, uploads ready, a finished phase.
  Not for routine progress, and never for a save (`DIRECTOR.md` "No save
  gates").

## The user's to-dos and uploads (the director)

- **`USER_REQUIRED_ACTIONS.md`** (the user, 2026-10-31: "It's hard to keep
  track of what I need to do when the transcript keeps moving"): everything
  only the user can do (uploads, ids to pass back, badges and other Roblox
  items) goes in that file as well as in chat. Saving and publishing are not
  listed. The director keeps it; other sessions send their items to the
  director.
- **One upload request per job** (the user, 2026-11-10, after per-batch
  "ready to upload" messages for brief 61's meshes: "Don't tell me to upload
  until everywhere is ready"). Hold the ask until every batch of the job is
  exported, then send one request covering every folder. The item stays
  under "Coming" until then. Look reviews still go batch by batch.
- **Files to upload sit in their own folder** (2026-10-30: the user couldn't
  tell 6a's 11 new animations from 6e's 13 in `studio/anim/out`). The folder
  holds only the new files, and the request gives its absolute path and lists
  the files by name. Files Rojo doesn't sync go to a fresh folder under
  `$MOONLIGHT_ROOT/uploads/`.
- **Animations reach the user through Rojo** (the user, 2026-10-30: "There is
  no such thing as Insert from File" and "Ask it to put it under a
  subfolder"). Each batch's `.rbxmx` files go in a new subfolder of
  `studio/anim/out` (synced into `ServerStorage.DalbitAnims`) and merge to
  main first; the user then right-clicks each KeyframeSequence and uses Save
  to Roblox. The user names the subfolder: ask, don't guess (the user
  rejected "Dances", since other dances exist, and then "ToUpload": "NO DONT
  CALL IT TOUPLOAD. CALL IT HARDSTYLE"). Never write "Insert from File"
  steps. A subfolder rename or removal is a folder vanishing under the serve
  ([rojo.md](rojo.md) "Rojo quirks").
- **The DALBIT group is the creator** (the user, 2026-10-31: "yuhhhhhhhh is
  DALBIT group. please remember"). In the asset exports the user pastes, the
  Creator "yuuhhhhhhhhhhhhhhhhh" is the DALBIT group, which owns the game.
  Uploads under it are correct; don't flag them as personal-account uploads.
