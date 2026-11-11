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
  legibility (sizes computed from the source), mobile and inputs, and production UI principles, and sends numbered
  fixes, blocking first.
- Production UI principles (the user, 2026-11-11: "Ensure the UI still complies to UI design principles: progressive
  disclosure, spacing, etc, whatever is required for a production UI"), each graded from the boards:
  - progressive disclosure: the primary task and action first, details and rare actions one step in, nothing shown
    that the current state can't use;
  - spacing on one scale (the Kit.Display Unit and its multiples), consistent gaps between like elements, and room
    around groups that is larger than the room inside them;
  - visual hierarchy: one primary action per view, and size, weight and alpha ranked by importance;
  - text hierarchy and alignment (the user, 2026-11-11, on the MOON moments pane: "text itself should have hiearchy and
    consistent alignment"): a small set of text tiers (title, item, value, label, hint) told apart by size, weight and
    alpha, never by spacing alone; a name and its price or value are separate elements on their tiers, not one run of
    text; every column of values and status words aligns to one edge (right-aligned values and status words share
    the right edge, as the header's tag does); letter-spacing is one value per tier;
  - alignment to a shared grid and edges, and consistent placement of like controls across tabs and states;
  - feedback and state: every action shows its result (pressed, pending, done, failed), with empty, loading,
    unavailable and error states drawn;
  - error prevention: a confirm before spending or anything irreversible, and disabled states that say why;
  - button roles (brief 61 item 112; the user: "Buttons of different semantic meaning should have different colors,
    sizing, focus, etc"): PRIMARY solid Led and taller, SECONDARY Led ring, TERTIARY text only, SPEND in Brass, DANGER
    a SealRed ring, each with its own focus ring; one PRIMARY per view;
  - consistency with the other house panels (the same words, controls and patterns for the same jobs);
  - readable contrast (4.5:1 for text on its real background), and nothing conveyed by colour alone;
  - scannability: short labels and numbers, and no wall of text;
  - no wasted space (the user, 2026-11-11, on the MOON EVENTS and GOALS boards: "wasted space", "more wasted space and
    unusually wide layout of content"): a panel sizes to its content, or its content earns the room; no large empty
    areas under sparse content; a label and its value sit close (cap a row's width so the eye doesn't travel across an
    empty run), and columns are only as wide as their content needs;
  - the same principles hold in the phone layout and with a gamepad (focus order, a visible focus ring, back always
    available).
  The verifier in stage 4 checks the built screen against the same list.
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
  12 px text, 44 px targets, nothing clipped or overlapping) and the production UI principles (stage 2), and sends the builder numbered fixes.
- The builder fixes through an implementer; the playtest recaptures only the states that changed.
- Exit: the verifier passes every state, or 3 rounds. Then the director opens the final captures for the user once
  (`ops/captures.md`), with anything left open.
