# Director resume prompt: hand selection fix and the HUD pass

Paste the block below into a new session.

```text
/moonlight-director Resume as the Moonlight director. This session has exactly two jobs and nothing else.

Start:
1. Read docs/DIRECTOR.md, then docs/DIRECTOR-HANDOFF.md "Live state" in full, then docs/builders/README.md.
2. Confirm MOONLIGHT (placeId 104997607967276) through the Roblox_Studio MCP, ask me how many test places are open,
   start Rojo for each and the main auto-pull (docs/ops/rojo.md), then connect and verify via Roblox Studio MCP.
3. Start only the builders these two jobs need, from their docs/builders/<name>.md: b2 owns the hand code; the HUD
   pass touches every area's screen UI (split below).

Scope: ONLY these two jobs. Not the combined Play run, not steps 7 and 8, not any builder's other next steps.

Job 1: the hand selection bug (b2, first).
- The bug as I logged it (2026-11-01): "the food item hover/selection is based on where the IK arm points, not where
  the mouse is over. The food item hover/selection should be based on the mouse and the IK arm is just a visual
  representation."
- Before any code, use AskUserQuestion to confirm exactly what I meant. Ask in plain words, recommended option
  first, for example: does hover and outline follow the item under the cursor; does a click pick the hovered item;
  does the arm point at the hovered item only as animation; what happens with the cursor over nothing or out of
  reach; touch and gamepad behaviour. Record my answers in a brief (docs/prompts/35-*.md) and commit it before
  relaying them to b2.
- b2's branch b2-handmouse (worktree ../k-bbq-roblox-b2-handmouse) is at main 8d307c5a with no commits; start
  there or fresh. Offline test that selection follows the mouse even when the arm points elsewhere, gate, Play
  check on b2's test place, full suite, main (runtime only: Rojo carries it to MOONLIGHT).

Job 2: the HUD recreation and improvement pass (new task).
- The spec is docs/ui-spec/moonlight-hud/ (the zip is beside it as docs/ui-spec/moonlight-hud.zip). It is a
  required refinement: recreate the HUD to match it. Start with its README.md, docs/design-system.md,
  docs/calculations.md, docs/decisions.md and docs/placeholders.md; docs/panels/ has one doc per panel (18), with
  screenshots/ and panels/*.html to compare against.
- Write the phase brief (docs/prompts/36-*.md) from the spec, panel by panel, and ask me every open question with
  AskUserQuestion before builders start. Things to confirm, at least:
  - the palette: the spec says its palette is closed; check every colour against Kit.Palette and Kit.Display, and
    ask me about any that differs (Palette and Lighting are frozen without my yes);
  - fonts and the 40 drawn glyphs: how they reach Roblox (built-in fonts, or images I upload with plain names);
  - nothing about the name: it is always MOONLIGHT (wordmark 달빛 MOONLIGHT), never DALBIT, and there is no DALBIT
    wordmark rule (the user, 2026-11-01). In-game text that still reads DALBIT (the loading screen, the champagne
    tower sign, the moon formation text) becomes MOONLIGHT within this pass; code identifiers like DalbitFood stay;
  - which copy in docs/placeholders.md is placeholder and what replaces it;
  - in-world displays (tablets, lift displays, seat labels) that are built at Edit time and need a MOONLIGHT turn.
- Split by owner: b3 the disc column, settings, emote wheel, photo, banner and toasts, tipsy edge, loading screen,
  HudText and EdgeSlot; b2 menu, orders, send, tablet and place, MOON shop and album; b4 the DANCE panel; b5 the lift
  HUD, the staff sky panel and Kit.Display (studio/display); b1 the party HUD and host desk. Shared look values go
  in one place (Kit.Display or a Display config module), not copied per area.
- Every panel gets a Play check against its spec screenshot; I judge the look, so send me captures only when a
  panel is done.

Standing rules: no gate tampering, no `:: any`, plain asset names, the name is always MOONLIGHT, no middle dot in
any game text, one row with
margin and padding from Kit.Display for every label, no new symlinks under mapped paths, no FPS checks, no time
estimates, never change HttpEnabled or load code over HTTP, and the director doesn't build. Keep
DIRECTOR-HANDOFF.md current at each milestone.
```
