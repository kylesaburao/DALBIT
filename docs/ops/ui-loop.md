# The UI loop: research, design, build, verify

The user, 2026-11-11: "Elaborate an automated process loop to develop the UI across agents. Research, implementation,
verification. Then execute it." Every new or reworked screen UI (a panel, HUD, prompt set) goes through these stages.
Agents in one stage message each other directly (SendMessage); the director starts each stage, reads only the final
reports, and brings the user the outputs that need their eyes. A stage's loop stops at its exit condition or its round
cap, whichever comes first; what is still open at the cap goes to the user as a question, never as another round.

## 1. Research (one Opus agent)

- Surveys comparable Roblox experiences and Roblox's own guidance for the screen's job (purchases, settings, game
  state, events, gameplay controls), plus desktop, phone and gamepad patterns. Every claim carries a source URL.
- Reads the house HUD spec (`docs/ui-spec/moonlight-hud/`) and the screen's brief items.
- Output: a report in the director's scratchpad with recommendations and things to avoid, tied to evidence. It sends
  the designer its findings as soon as they are solid, not only at the end.
- Skipped when a recent report already covers the screen's job.

## 2. Design (a designer and a judge, both Opus)

- The designer drafts the screen as design-canvas artboards (`.dc.html`): every state the spec names, at desktop
  (1280 to 1440 wide) and phone landscape (844 x 390 with safe insets: top under the Roblox menu, 47 px sides, 21 px
  bottom), drawn in the house look (12 px minimum, weight 500, LED alpha 100/50/20, rings for state, 44 px targets,
  upper case, no middle dot).
- The judge grades each round A to F on spec coverage, house look, usability for the game's adult players, layout and
  legibility (sizes computed from the source), and mobile and inputs, and sends numbered fixes, blocking first.
- Exit: overall A- with nothing blocking, or 4 rounds. The judge stays in the loop until then; neither hands back early.
- The director publishes the canvas as a private Artifact and asks the user only what the loop left for them (layout
  choices, palette questions). Answers go into the brief before stage 3.

## 3. Build (the area's builder and its implementers)

- The area's builder briefs one `implementer` per sub-task from the approved boards: layout numbers come from
  `Kit.Display` and the house tokens, never copied literals; a pure layout module (sizes, breakpoints, states) with
  offline tests sits beside a thin client script; the code-quality gate applies.
- Merge on the focused suites and the gate (the usual code-only path).

## 4. Verify (a Sonnet playtest and an Opus verifier)

- A fresh Sonnet `playtest` in the area's test place opens the screen in each state the boards show, at desktop size
  and in the phone layout (forced through the layout module's mode when Studio can't emulate the device), and saves a
  capture of each under `docs/*-captures/` (local only, `ops/captures.md`).
- An Opus verifier compares each capture with its board and the house rules (one row per label, margins and padding,
  12 px text, 44 px targets, nothing clipped or overlapping) and sends the builder numbered fixes.
- The builder fixes through an implementer; the playtest recaptures only the states that changed.
- Exit: the verifier passes every state, or 3 rounds. Then the director opens the final captures for the user once
  (`ops/captures.md`), with anything left open.
