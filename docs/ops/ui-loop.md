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

- The designer and judge work only in their own worktree (`git worktree add ../k-bbq-roblox-<screen> -b <screen>
  origin/main`), never in the main checkout, which is MOONLIGHT's served checkout; edits left there block the
  auto-pull (2026-11-13, the sky car HUD).
- The designer drafts the screen as design-canvas artboards (`.dc.html`): every state the spec names, at desktop
  (1280 to 1440 wide) and phone landscape (844 x 390 with safe insets: top under the Roblox menu, 47 px sides, 21 px
  bottom), drawn in the house look (12 px minimum, weight 500, LED alpha 100/55/20, rings for state, 44 px targets,
  upper case, no middle dot).
- The judge grades each round A to F on spec coverage, house look, usability for the game's adult players, layout and
  legibility (sizes computed from the source), mobile and inputs, and production UI principles, and sends numbered
  fixes, blocking first. **The judge grades from the rendered boards, not only the source** (the user, 2026-11-13,
  on the sky car HUD graded A-: "the reviewer missed this bad text UI design and overlap and spacing"). Each round it
  renders every state at desktop and phone and looks at each screenshot. It also runs a DOM check on each board: no
  text box overflows its container or overlaps another element, no HUD element overlaps the screen's furniture (the Roblox topbar, the house's right menu column, the jump and RUN buttons, the thumbstick area), and inner padding is at least the house margin. A screen of the same job sits in the same slot as its existing peer (the user, 2026-11-13: the sky car HUD "should've been where the elevator HUD is"). Any
  hit is a blocking fix, and a board with a hit can't grade above C on layout.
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
    sizing, focus, etc"): PRIMARY solid Led (one 44 px height for every role, brief 61 item 177), SECONDARY Led ring, TERTIARY text only, SPEND in Brass, DANGER
    a SealRed ring, each with its own focus ring; one PRIMARY per view; every button in one stack shares the stack's width whatever
    its label, each role has one fixed height, and a pane keeps one height across its states (the user, 2026-11-11:
    "There are A LOT of button sizing inconsistences");
  - one reused component hierarchy (the user, 2026-11-11: "There HAS to be a clear component hiearchy that is reused
    rather than a random lazy list"): every board draws instances from `docs/ui-spec/moonlight-hud/Components.dc.html`
    (tokens, primitives, controls, groups, containers) and never its own variant; a new need adds a component there
    first (brief 61 item 176);
  - consistency with the other house panels (the same words, controls and patterns for the same jobs);
  - readable contrast (4.5:1 for text on its real background), and nothing conveyed by colour alone;
  - scannability: short labels and numbers, and no wall of text; no explanatory or consequence hint lines in game
    text (the user, 2026-11-11: "stop with the LLM fluff text \"MISS IT: BACK OF DJ LINE\""): a screen shows state,
    names, numbers and actions; rules the build needs go in board annotations;
  - no wasted space (the user, 2026-11-11, on the MOON EVENTS and GOALS boards: "wasted space", "more wasted space and
    unusually wide layout of content"): a panel sizes to its content, or its content earns the room; no large empty
    areas under sparse content; a label and its value sit close (cap a row's width so the eye doesn't travel across an
    empty run), and columns are only as wide as their content needs;
  - the same principles hold in the phone layout and with a gamepad (focus order, a visible focus ring, back always
    available).
  The verifier in stage 4 checks the built screen against the same list.
- Production metrics (the user, 2026-11-11: "Ask the fable judge what other metrics it should be judging on", "then
  apply those suggestions"; drafted by moon-judge-fable). Each is a graded axis, measured, not eyeballed:
  1. Screen-size matrix (must): compute the HUD scale (height / 720, clamped as Kit.Display says) at 1280 x 600,
     1366 x 768, 1920 x 1080, 1024 x 768 and 667 x 375; text stays 12 device px or more, targets 44 or more, nothing
     clipped at every size. The boards carry a breakpoint table by width and height, and a tablet board.
  2. Worst-case content (must): render with a 7-digit balance, the longest real catalogue name, a 5-digit price and a
     20-character player name; no real string truncates, and extremes have a stated rule.
  3. Purchase integrity (must; an 18+ store): the price and currency sit beside every spend; no pre-selected upsell;
     the free path is as visible as the paid one; irreversibility is stated; timers are honest; policy-hidden states
     are drawn.
  4. Contrast on the real background (must): computed with the panel glass over night, mid-grey and the brightest
     daylight the game shows; text 4.5:1, rings and focus 3:1.
  5. Focus graph (must at stage 4, should at design): every control reachable by gamepad and keyboard, focus defined
     after each state change, scroll follows focus, B always backs out, no trap.
  6. Touch spacing and reach (should): 8 px or more between adjacent targets; the main action in thumb reach and clear
     of the thumbstick and jump button.
  7. Coexistence (should): no overlap with Roblox's topbar, chat or purchase prompt, or the house pills and toasts;
     toast placement while open and the movement rule while open are written down.
  8. Motion and timing (should): a motion table for every state change (100 to 250 ms, no size jump without a tween,
     the delay before a pending state shows, toast time, a reduced-motion line).
  9. Performance budget (should at design, must at stage 4): live ViewportFrames and looping rigs per view under a
     stated cap per device; lists build only the rows in view; no frame drop on a phone.
  10. Steps per task (should): the top tasks (buy, gift, equip) in 5 or fewer taps and 12 or fewer gamepad presses.
  11. One word per thing (should): one term per concept across the screen and the house panels; labels two words or
      fewer.
  12. Density (nice): about half a typical list in view, or a sort or filter. Also nice: sound and haptic feedback per
      action, and remembering the last tab, slot and scroll place between opens.
- Hierarchy and spacing are blocking (the user, 2026-11-11: "everything is literally crammed together and there is no
  visual hiearchy. ALL UI must follow UI design principles for user interfaces"): a board that is crammed or has no
  clear visual hierarchy fails, whatever its other grades.
- Exit: overall A- with nothing blocking, or 4 rounds. The judge stays in the loop until then; neither hands back early.
- The director publishes the canvas as a private Artifact and asks the user only what the loop left for them (layout
  choices, palette questions). Answers go into the brief before stage 3.

## 3. Build (the area's builder and its implementers)

- The area's builder briefs one `implementer` per sub-task from the approved boards: layout numbers come from
  `Kit.Display` and the house tokens, never copied literals; a pure layout module (sizes, breakpoints, states) with
  offline tests sits beside a thin client script; the code-quality gate applies.
- Merge on the focused suites and the gate (the usual code-only path).

## 4. Verify (a Sonnet playtest and an Opus verifier)

**The boards are the spec for a built screen** (the user, 2026-11-11, after a bug-review loop passed the DJ panel while
its jog drew none of the board's marks: "despite the bug review loop, you did not consider the actual artifact
design"). A screen isn't done until this stage passes against its boards. Every review of a built screen (a bug loop,
a phase review, a fix round) checks it element by element against its approved boards, and lists each board element
as built, built differently or missing; spec items and code alone never count as covering the look.

**A word change gets no Play of its own** (the user, 2026-11-13: "Skip the BOARDING playtest if that is it's own
playtest - that's a waste of resources"). A new or changed word in an existing state, covered by the screen's offline
view test, is captured at the next Play that already runs (the MOONLIGHT turn's smoke check at the latest), never in a
Play or test-place move started for it.

- A fresh Sonnet `playtest` in the area's test place opens the screen in each state the boards show, at desktop size
  and in the phone layout (forced through the layout module's mode when Studio can't emulate the device), and saves a
  capture of each under `docs/*-captures/` (local only, `ops/captures.md`).
  - Phone captures in Studio: `PlayKitView.viewport("phone")` on the Server (after `PlayKit.open()`; `"desktop"` clears
    it, and `PlayKit.close()` restores it) sets `Kit.Display.ViewportOverrideAttribute` to the phone screen
    (`Kit.Display.PhoneViewportWidth`, `PhoneViewportHeight`, `PhoneViewportTouch`; `HudViewport`), which lays the HUD
    out for that screen in the viewport's top-left corner: keep the Studio viewport larger than it, send
    the full capture with no crop (the frame's origin in the capture is not (0, 0), and crops cut the wrong area). Measuring a turned GuiObject: its AbsolutePosition and AbsoluteSize are the unturned box
    at the turned centre, so an end point is centre + (-sin r, cos r) * h/2 (g2, 2026-11-13).
  - MOON balance captures in Studio: `PlayKitView.fixture("MoonBalance", 5000)`
    (`Kit.MoonPanel.BalanceFixtureAttribute`, `ProfileState`) shows that balance for the affordable, confirm and GIFT TO
    states; it writes no DataStore, the server still refuses a buy its real balance can't pay, and `PlayKit.close()` restores.
  - Non-staff captures in Studio: the place's owner is staff, which the server marks once at join (`SkyStaff` sets the
    player's `Kit.Atmosphere.Staff.attribute` true) and the profile reads on the server, so a client attribute changes
    nothing. Once the sky panel's disc shows, call `PlayKitView.fixture("Staff", false)` on the Play **Server** datamodel
    (`Kit.Atmosphere.Staff.attribute`). The profile server takes off the equips of items the player doesn't own and publishes the non-staff view (no staff
    equips or multiplier, the sky panel's disc leaves the rail); no game code changes. Setting it `true` again restores
    staff but not those equips (stop Play for a clean session); a Studio session without API access (SAVING OFF) can't
    save the change.
- In the same run, a script walks the open screen's GuiObjects at each viewport and fails on any two visible
  interactive or text elements whose AbsolutePosition and AbsoluteSize boxes overlap, or that leave their pane: the
  engine's real layout is a pass/fail check, not only a picture (the user, 2026-11-11: "why are there so many faults
  in making roblox GUI elements?").
  - The call is `PlayKitHud.hudOverlap("<ScreenGui or path from PlayerGui>", { <skipped root names> })` on the Play
    client (after `PlayKit.stageClient()`; its header is the contract; `studio/gates/hud_overlap.luau` is the same as a
    paste), once per viewport and state; report its PASS or FAIL lines with that state's captures.
- World prompts (house-prompt billboards in PlayerGui) may not show in Studio captures: in TestPlace on 2026-11-13 no
  pill drew, a control included, though the user saw them in play (brief 61 item 202). Prove a prompt with `PromptShown`
  and its billboard's live properties, and have the user look if a picture is needed; don't spend Plays chasing it.
- An Opus verifier compares each capture with its board and the house rules (one row per label, margins and padding,
  12 px text, 44 px targets, nothing clipped or overlapping) and the production UI principles (stage 2), and sends the builder numbered fixes.
- The builder fixes through an implementer; the playtest recaptures only the states that changed. Combine related corrections in one Play. Report independently verified fixes as soon as they pass, without waiting for unrelated screens.
- Exit: the verifier passes every state, or 3 rounds. Then the director sends the user the final captures
  (`ops/captures.md`), with anything left open.
- **Every screen change runs this stage** (the user, 2026-11-11: "Have you been taking screenshots at all for play tests? ... I had to manually tell you about the UI issue", then "just do it"), not only a new screen: a fix, a bug-loop item or any landing that
  changes what a player sees is captured at desktop and phone and checked against its boards before it counts as
  done. The captures are the reviewer's evidence that the screen isn't broken (the user, 2026-11-11: "You don't necessarily need to show the UI, but the screenshots should be used by reviewer to confirm that the UI isn't actually totally broken"); the director doesn't send
  them to the user unless asked. Offline layout tests never replace it.
