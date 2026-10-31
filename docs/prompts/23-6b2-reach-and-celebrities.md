# 23: 6b2, the reach, the extras and celebrity visits

Phase 6b2 of docs/ROADMAP.md, from `docs/detail-notes/6b-design.md` (all 74 decisions).
Builder: design1, who ran the user's design interview (the user, 2026-10-31: "design1 builds
6b2", rec; "No compact needed"). Directed by `k-bbq-roblox-93`. Runs in parallel with 6b1
(brief 22: builder2, with builder3 and builder1 taking parts).

```text
You are design1, now the 6b2 builder (director: k-bbq-roblox-93). Peers: builder1, builder2,
builder3. Message builder2 directly about shared interfaces (it owns 6b1's food modules).

Read first: docs/HANDOFF.md, docs/BUILDER.md (the process rules at its top), docs/ops/rules.md,
docs/ops/rojo.md ("No more disconnects"), brief 22, then Workspace.README in full before any
Studio call. Precondition: main clean at or after the commit adding this brief.

Scope (6b-design.md's 6b2 split and addenda 2-4):
1. Celebrity visits (47-58, 62-65, 69-74): the roster and UNBROKEN with roles, entourage
   formations, fans and paparazzi held at the lobby, quiet random visits about once or twice a
   night plus the STAFF VISIT row, overlap and meetings, player prompts (wave, photo, toast,
   autograph), the per-star photocards held for the session (6c saves them), CHEF ODA RYU at
   the pass, HEXA's guest set. Looks pass the outfit look-check.
2. The terrace pojangmacha cart and its bartender (25, 29, 59, 68), placed through
   render_plan.py with both checks passing; crop to the director before building. builder1
   builds the cart and item 4's geometry after its brief 21 decor (brief 22 item 7); design1
   owns the bartender's behaviour and the ordering.
3. The three lower bar tablets with seat delivery (24, 19) and the place filter for them (30).
4. The Sky Garden: the service lift's 181 stop with a new service door via skygarden_plan.py
   and its checks (27), the jeongja tablet (18) and the PINE CLOUD TEA SET.
5. ECLIPSE: the DALBIT CHAMPAGNE TOWER (34, 73) and a drink in hand while dancing (22).
6. 6b2's animations (44's cart bartender set, the glass-while-dancing arm override, and the
   celebrity moves the visits need) as .rbxmx in studio/anim/out/Celeb (the user named the
   folder); the user uploads them.

Build on 6b1's interfaces (menu data, tablet and panel, orders, trays, the service lift, the
toast group action) rather than parallel copies: agree names with builder2 first and build
against them; where 6b1 hasn't landed yet, write against the agreed interface and stub it in
tests.

Rules
- Work in your own worktree (~/Documents/MOONLIGHT/k-bbq-roblox-23-design1), on a branch;
  nothing merges to main until the director releases MOONLIGHT for 6b2 (main reaches MOONLIGHT
  through Rojo).
- Offline first. Studio: no test place is free yet; the director gives design1 the first one
  that frees up. Never move a checkout; write sources via MCP.
- Standing yes within this brief and 6b-design.md. Anything else goes to the director, who asks
  the user. No "builder proposes" leftovers: propose concrete answers through the director.
- Keep it fun, no player restrictions; detail over low poly; no middle dot in game text;
  seating floats off walls; HUD rules in rules.md. Palette, Finish and Lighting changes need
  the user's yes.
- Lean: offline tests, one Play run with scripted participants (the user does no manual
  tests), few captures (paths to the director), F9 clean, part cap.
- Record in DECISIONS (source: 6b-design.md and this brief), README current, report
  (docs/ops/merge-and-record.md, "The report").
```
