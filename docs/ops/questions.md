# Questions, answers and the user

Open when you have a question or proposal for the user, when an answer
arrives, or when the director updates the user.

## How questions route

- Only what the user would see reaches them (the user, 2026-11-06; `DIRECTOR.md` "Speed first"): visible changes,
  deletes and renames, Palette and Lighting. The director decides invisible matters, including check changes with a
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
- Never show the user a plan that hasn't passed the checks and been
  inspected in a crop ([plan.md](plan.md)).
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
- Names the builder sessions and tells the director which one takes the next
  phase.

## Keeping the user informed (the director)

- Forward every capture to the user (SendUserFile) as it arrives.
- Keep the phase dashboard current at milestones: each phase's start, report,
  review verdict, and each new question for the user. It is
  https://claude.ai/artifact/6bVrYoKWYz5KAkD19gppX6, a Dashboard artifact:
  each phase's status, open questions, part and light counts, the latest
  captures. Each update is mechanical, so a Sonnet subagent does it from the
  recipe in [`docs/dashboard/README.md`](../dashboard/README.md); the director
  gives it the changed rows.
- Send a push notification when a phase finishes or a question waits for the
  user.
