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
Offline tests where the code has them; one short Play run in TestPlace5 (the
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

5. NPC walking manners (the user, 2026-10-31: "NPCs should try to route to avoid each other, and to
   buffer against walls ... walk on the left/right ... like car traffic"; both answers as the
   director recommended). A light steering layer over Roblox pathfinding, used by every walking
   NPC (Life, ClubLife and staff):
   - Keep right: in aisles, halls and on stairs, NPCs drift to their own right of the path's
     centreline, so opposing streams pass left shoulder to left shoulder and form two lanes. This
     follows Seoul's keep-right walking.
   - Wall buffer: paths keep about 2 studs off walls, furniture and railings. Use a wider agent
     radius and/or path costs near edges, whichever passes the narrowest routes in render_plan's
     walkability (6-stud clearances). Named constants in Kit.Npc.
   - Avoidance: walkers sidestep and slow for one another, and never push. Groups walk as a
     loose cluster and open a gap for oncoming walkers. Seated, queued and working NPCs stand
     still and are avoided like furniture.
   - It must not slow the food loop measurably (no Wait fallbacks at full load) or strand
     anyone: on a blocked sidestep, fall back to the plain path.
   This also covers items 3 and 4's class. Offline tests for the lane and sidestep rules; check it in
   the same Play run with a crowd (a full Evening).
   Exception (the user: "Obvious walking exception for crowded locations like clubbing
   (ECLIPSE)"): inside ECLIPSE (the club zone, including its dance floor, bars and rails), there is
   no keep-right and no wide wall buffer. NPCs pack close and brush past each other, as in a
   club crowd, and ClubLife's own placement and movement rules govern there. Avoidance shrinks to
   not overlapping bodies. The manners switch on again at the club's exits. Other packed
   spots, like the lobby gathering rows and the bar queues, use the same crowd mode.

6. Lift hall waiting (the user, 2026-10-31; capture docs/detail-captures/24-lift-hall-cluster.png:
   "They should wait spread out in the hallway, rather than all clustering at the very end of the
   hall - clustering at the end looks like a bug"). NPCs waiting for a passenger lift spread out
   along the lift hall instead of all standing at the end wall under the moon panel. Each party
   takes a free waiting spot along the hall, a step back from the lift doors and facing them,
   with its members together, the spots spread over the hall's length and about 3 studs apart,
   and none in front of the call panel or in the walking line down the middle. When a car
   arrives, they walk to its doors (with item 5's manners). The spots come from the hall's
   built geometry (Kit or the lift hall's plan), not hand-placed literals. Do this in every lift
   hall (G, 150, 151 and the street halls).

7. Group walking formations (the user, 2026-10-31; capture docs/detail-captures/24-group-blob.png:
   "NPCs walking in a group tend to cluster together in a formation looking like a huge blob. They
   should walk together more naturally like side by side, in staggered formation, or natural human
   distribution while still abiding to general walking conventions"). This replaces item 5's
   "loose cluster". A walking party keeps a formation relative to its leader's heading:
   - 2: side by side, about 2.5 studs between centres.
   - 3: abreast in open space; in an aisle, a pair with the third a step behind and offset
     (staggered).
   - 4: two pairs, one behind the other, about 3 studs apart.
   - 5 and more: rows of 2-3, the rows staggered.
   - Narrow places (aisles under about 6 studs, doors, stairs, lift doors): the party narrows to
     a stagger and then single file, and widens again after.
   Members match the slowest member's speed, and small random offsets (about 0.3-0.5 studs) and
   slight timing lags keep it from looking drilled. The formation sits in the keep-right lane;
   oncoming walkers make it narrow rather than overlap. Bodies never overlap inside a party.
   In crowd mode (ECLIPSE, the gathering spots) the formation is dropped. Celebrity entourages
   keep builder4's own follow-rule diamond (brief 23).

8. Lift-hall spots (the user, 2026-10-31: "Flank each door"): with the openings, call panels and
   the directory board (Kit.Lifts.Directory) all kept clear, the walls leave only slivers. So each
   door gets two waiting spots of its own, 3.5 studs back from the wall, one at each side of the
   opening and facing it. The middle of the opening stays clear for riders, and none stand in
   front of the board or a panel. Riders leaving pass between the pair, and avoidance makes way.
