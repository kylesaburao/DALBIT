# 23: 6b2, the reach, the extras and celebrity visits

Phase 6b2 of docs/ROADMAP.md, from `docs/detail-notes/6b-design.md` (all 74 decisions).
Builder: builder4 (TestPlace4, placeId 132261704591630, Rojo port 34876). The user,
2026-10-31: design1 stays a design session (its interview is the source); builder4 builds
6b2. Directed by `k-bbq-roblox-93`. Runs in parallel with 6b1
(brief 22: builder2, with builder3 and builder1 taking parts).

```text
You are builder4, the 6b2 builder (director: k-bbq-roblox-93). Peers: builder1, builder2,
builder3; design1 is the user's design session (questions about design intent go through the
director). Message builder2 directly about shared interfaces (it owns 6b1's food modules).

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
   render_plan.py with both checks passing; crop to the director before building.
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
- Work in your own worktree (~/Documents/MOONLIGHT/k-bbq-roblox-23-builder4), on a branch;
  nothing merges to main until the director releases MOONLIGHT for 6b2 (main reaches MOONLIGHT
  through Rojo).
- Your test place is TestPlace4 (checkout detached at main, connected). Never move a checkout
  or cause a Rojo disconnect; write sources via MCP.
- Standing yes within this brief and 6b-design.md. Anything else goes to the director, who asks
  the user. No "builder proposes" leftovers: propose concrete answers through the director.
- Keep it fun, no player restrictions; detail over low poly; no middle dot in game text;
  seating floats off walls; HUD rules in rules.md. Palette, Finish and Lighting changes need
  the user's yes.
- Lean: offline tests, one Play run with scripted participants (the user does no manual
  tests), few captures (paths to the director), F9 clean, part cap.
- Record in DECISIONS (source: 6b-design.md and this brief), README current, report
  (docs/ops/merge-and-record.md, "The report").

Answers to builder4's proposals (2026-10-31, on 23-builder4's interfaces.md)
7. The cart's spot (the user, rec): just north of the bench, x 179.9-191, y 36-46, back to the
   planters, facing west (decision 59's literal spot would narrow the telescope way to 4.4).
8. The director's calls, all as builder4 recommended: the Celeb animations merge to main early
   once their import check passes (as brief 22 item 8); the 10-animation set (CartPour,
   CartLadle, CartWipe, GlassHold, StarWave, AutographSign, PhotoPose, GuardScan,
   PaparazziShoot, FanCheer; reusing 6a's Tablet, Toast and Bow); the 181 pad and scripted
   stepping-stone legs; HEXA's guest set (2 tracks; in the event, HEXA takes the next B2B DJ's
   slot; UNBROKEN at the VIP rail); thinning a party for a star through the early-leaver rule;
   the follow-rule diamond; fans and the photographer at the lobby's gathering spots and the
   host desk; the photocard as a held card with SurfaceGui faces; the build order (a)-(e).
```

Answers (2026-10-31, the user, both as builder4 recommended)
9. UNBROKEN's signal red: LaserRed may be used outside ECLIPSE for UNBROKEN's signal red only:
   the fans' lightsticks, the LIGHTSTICK SODA's stirrer and the members' accents. Record it as an
   exception in README section 7, the way celadon's is recorded. The building itself still has
   no painted accents.
10. The photocards' art: the cards keep their own colours in Kit.Celeb.CardStyles, each with its
   reason. That covers GLITCH MOON's holographic silver-to-violet gradient, LENA KWON's livery,
   and UNBROKEN's red and violet. They are not Palette entries: a star's card is its own brand
   (decision 58).
11. One ordering menu everywhere (the user, 2026-10-31: "we should be consistent with the
    ordering/tablet menu"). Every place a player orders from uses the same MenuPanel and the same
    prompt: grill-table tablets, the bar tablets (GlassBar, UMBRA, ECLIPSE), lounge seats' MENU
    prompts (the user's answer: a seat prompt only its occupant sees, with the tablet's look and
    words), and the cart's stops. They share the same look and spacing, the same title row (MENU
    on the left, where you are on the right: TABLE n | SEAT n at a table, the bar's or the
    lounge's name and seat elsewhere), the same order row with its YOU and TABLE counters (a bar or
    lounge counts as its own group), the same status words (brief 22 items 30-31), the same CHECK,
    and the same SEND chip. A venue changes only which tabs and items show (the bar's drinks, AFTER
    DARK at UMBRA). Nothing is a separate ordering UI. builder2 owns MenuPanel; builder4's bar
    tablets and the cart call it rather than drawing their own.

12. **Before this session closes (the user, 2026-10-31: "dont pass off issues for the next session").** Deploy
    the champagne tower's placement (origin/23-builder4-tower e019e33f: bottle service back, TowerAt toward the
    VIP table's open end) and widen CART_STRIP from 3 to 4.5 so the cart bartender stops sticking. The user
    approved the widening, which moves the cart counter and its stools 1.5 studs west. One builder4 MOONLIGHT
    turn rebuilds Lower/Eclipse and the terrace cart, trial-diffed. It goes after fixA, fixB and builder2's
    SeatServe fixes reach main, and before the HEXA Play run.

13. **Bug: drinks cart orders never arrive, and are lost on moving (the user, 2026-10-31, in the published
    game; logged at shutdown, not yet assigned).** At the terrace drinks cart in the main floor's open-air
    portal (Cart_1, its stools at CART_RECT), the user ordered and the order never seemed to come. Then the
    user sat at another table, and the cart order and its progress were lost.
    Expected:
    - a cart order is made by the cart bartender and laid at the orderer's cart seat;
    - per brief 22 item 38, a move shows the switch card, and the mover's drinks in flight follow them;
    - nothing is silently dropped. A cart order is drinks, so it's personal and follows the diner.

    To check first:
    - whether the cart bartender ever picks the order up (the CART_BAR_PICKUP and POST walk; builder4's
      turn 2 widened CART_STRIP to 4.5, and its Play run saw no cart order);
    - whether Cart_1's tablet place key is covered by FoodRules.ticketMove and Setting's move rule (item
      38), and if not, why the ticket is dropped instead of moved;
    - whether a missing delivery warns (the no-silent-failures rule).

    Owners when assigned: builder4 (the cart, Bars) with builder2 (FoodRules, Setting). Builder4's HEXA run
    included one Cart_1 order. Read its result first.

14. **Bug: a held photocard clips into the arm (the user, 2026-10-31: "holding a photo card clips it the wrong
    way into the arm, rather than holding it out"; logged, unassigned; after 6b3 per the user's "6b3 only,
    bugs later").**
    Expected: the card is held out in front of the hand, face toward the viewer, clear of the arm.
    To check first: `CelebCard.grip(cfg)` and `Kit.Celeb.Card.grip` (out, tilt, up), and the weld that
    attaches the card to the hand (its axis or sign may be flipped, so the card points back along the arm).
    Owner when assigned: the DalbitCeleb owner.

15. **Bug: the STAFF panel's VISIT chips do nothing (the user, 2026-10-31: "in staff menu, summoning visits
    doesn't seem to work. I click and nothing happens"; logged, unassigned; after 6b3).**
    Expected: a chip starts that act's visit (RANDOM picks one), or sends a visiting act home, and the chip
    lights while the act is in. A refused request says why on the panel (no silent failures).
    To check first: whether SkyPanel's ("Visit", key) request reaches the server and Celeb's start
    (Sky.server's handler, CelebRuntime); whether the visit is refused as Full (builder4's HEXA run saw a
    second visit refused as Full while a leaving party still counted), and whether the refusal is silent.
    Owner when assigned: the DalbitCeleb owner with the sky panel's owner.
