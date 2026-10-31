# 22: 6b1, the food loop at grill tables

Phase 6b1 of docs/ROADMAP.md. The design is the user's interview with design1
(`docs/detail-notes/6b-design.md`, decisions 1-23 and the answered open questions). Builder:
builder2. Directed by `k-bbq-roblox-93`.

The user, 2026-10-31: start the groundwork now on the decisions already made ("Start
groundwork now", rec), so the food work runs the moment design1's further interview ends.
This brief is in two stages; stage B's items are added here from design1's addendum.

```text
You are builder2 (director: k-bbq-roblox-93). Peers: builder1, builder3; design1 is the
user's design session (don't message it; questions go to the director).

Read first: docs/HANDOFF.md, docs/BUILDER.md, docs/ops/rules.md (Screen UI included),
docs/detail-notes/6b-design.md in full, then Workspace.README in full (grill tables, terrace
grills, private rooms, the kitchen, the service lift, NPCs, seats, the HUD). Also DECISIONS 6a
(NPC customers and staff, the uploaded animations) and the HUD's HudText rules.
Precondition: main clean at or after the commit adding this brief, after brief 19 item 17.

Stage A: groundwork now (offline and TestPlace2 only; NO MOONLIGHT writes)
Use only decisions already made (6b-design.md 1-23, b and e). Don't guess at the menu list,
the bar tablets, the place filters, new animations, the Sky Garden route or the panel's
final wording: those come with stage B.
A1. Grilling (decisions 2, 5, 6, 17): a server-authoritative grill model per grill: pieces
    with per-side doneness (raw, browning, done, burnt) visible on the meat, flips, charring
    and smoke, anyone places, flips or takes any piece (a taken piece goes on the taker's
    plate), staff help flips, NPC diners grill mostly well with occasional burns. Timings as
    named Kit constants. Offline tests for the state machine.
A2. Food models (decision 23): part-built, detailed, built-in materials only: marbled meat in
    layered parts that change colour as they cook, an earthenware stew pot with a bubbling
    surface, a sweating soju bottle, a glass, plates and banchan dishes that empty in
    visible stages (decision 8). Prototype in TestPlace2 with a few captures to the director.
A3. Kitchen and service (decisions 10, 11, 13): tickets print on the rail, cooks and the pass
    as NPC jobs, each step (cook a ticket, plate it, carry a tray) a job a 6c player can take
    later; the soft cap (a few open orders per table, more queue, no refusal) with players
    ahead of NPCs; drinks and banchan fast, meat sets in about 1-2 min; lower-floor trays by a
    real service-lift ride (runner loads, car rides down, a lower server serves). Build the
    job system and tests against 6a's NPC staff code; place nothing in MOONLIGHT yet.
A4. The tablet and MENU panel shell (decision 3): a 3D tablet per grill table with a prompt
    that opens a MENU panel in the lift-HUD language (HudText, one panel open at a time,
    upper case), driven by a menu data module whose items are placeholders until stage B.
A5. The live table setting (decision 7): swap the 15-part empty setting for a live one while
    a party is seated and put it back when the table clears.
A6. Eating, pouring and the toast (decisions 8, 9, e): hold then click to bite or sip with
    6a's uploaded Eat and Drink; pouring into another diner's glass; the group toast reuses
    the emote wheel's Toast with its own group action and a shared clink. Testable with a
    scripted second diner in Play (the user does no manual tests).
Report stage A to the director when it's done or when you'd otherwise have to guess.

Stage B: after design1's addendum (items added below by the director)
The menu, the place filters, the panel wording and anything else design1 settles; then the
MOONLIGHT build at the grill tables (main floor, sobans, terrace, lower HWA tables, private
rooms), after the director releases MOONLIGHT (builder3's booths and builder1's decor first).

Rules
- Work in your worktree. Rojo is the director's and no place may be disconnected
  (docs/ops/rojo.md): try code in TestPlace2 by writing sources through MCP; never ask for a
  checkout move.
- Keep it fun, no player restrictions. Detail over low poly. No middle dot in any game text.
  Palette, Finish and Lighting changes need the user's yes through the director.
- Lean: offline tests, one Play run per stage with a scripted second diner and NPC staff,
  few captures (paths to the director), F9 clean, part cap. No FPS checks. Stop a simulation
  once it has answered its question.
- Record in DECISIONS (source: 6b-design.md and this brief), README current, commit, merge,
  push, report (docs/ops/merge-and-record.md, "The report").
```
