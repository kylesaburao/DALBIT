# 24: NPC NoPath warnings (a small fix while 6c's design runs)

Found by builder3's brief 20 Play run (DECISIONS b20-5) and builder2's item 16 run. Builder:
builder5, while it waits for the 6c brief. Directed by `k-bbq-roblox-93` (the director's call;
bugs may be fixed without a new user question).

```text
You are builder5 (director: k-bbq-roblox-93). Read docs/BUILDER.md's process rules and the
README's NPC sections (6a, Life, lifts) if you haven't.

1. Clubber parties (Amara, Mina, Sohee) whose Life warm start places them inside a lift car at
   about world (54, 4, -146) get NoPath from there; pathing from the lobby to the pit works.
   Find why a warm start lands in a car, and fix it so warm-started parties start somewhere
   pathable (or path out of the car).
2. NoPath set-ontos for ServerNorth (the kitchen) and two main-floor guests, and "Taehyun set
   onto its place: NoPath (at Hwa)" from builder2's run. Find the cause of each; fix the clear
   bugs; report any that need a layout change instead of fixing them.
Time-boxed. Offline tests where the code has them; one short Play run in TestPlace5 (the
user does no manual tests). Merge to main only scripts, with no Building change, then tell
the director: they reach MOONLIGHT through Rojo, and builder1 holds MOONLIGHT's Building for
brief 21 meanwhile, which scripts don't disturb. Record in DECISIONS, report as usual.
Stop and switch when the 6c brief arrives if this isn't finished; note where you are.
```

3. (The user, 2026-10-31, seen in MOONLIGHT; capture docs/detail-captures/24-hwa-stair-railing.png.) On the
   main staircase down to HWA, a line of NPCs presses against the stair's west railing, on the
   side facing the horseshoe booths (brief 20). They look like they are walking straight at a
   booth or table beyond the railing, or toward UMBRA, rather than down the stairs. Find the cause
   (a NoPath fallback walking straight, a stale waypoint, or a seat target across the railing) and
   fix it in scripts. If it needs a layout change, report it with a plan position instead.
   Include it in the brief 24 Play run.

4. (The user, 2026-10-31, seen in MOONLIGHT; capture docs/detail-captures/24-main-plinths.png.) On
   the main floor by the passenger lift, NPCs often get stuck on the row of dark plinths with
   celadon vases along the stair well's railing, wedged between or behind them. Likely the
   same class as item 3: a route along the well edge, or toward the stair down to HWA, runs
   through gaps between the plinths that are narrower than the path agent, or the plinths are
   missing from the path costs. Fix it in scripts if you can (path agent size, costs, modifiers or
   a waypoint). If the plinths or their gaps must move, report it as a layout item with plan
   positions; the director queues it. Include it in the brief 24 Play run.
