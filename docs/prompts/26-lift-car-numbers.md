# 26: lift car numbers

A feature request from the user, 2026-10-31: "Each elevator gets a Car Number. When a lift is
called, a small LED panel shows the number of the car to go. The display above the elevator door
should show the Car Number. This follows elevator design language in modern tall buildings."
Builder: builder3 (the lift and B1 owner; TestPlace3, Rojo 34875), after its 6b1 turn 3 or
alongside it. Directed by `k-bbq-roblox-93`. Read README section 22 (THE LIFTS) first.

```text
You are builder3 (director: k-bbq-roblox-93). Scripts only where possible: LiftBuild builds the
cars, call panels and displays at server start, so no Building rebuild unless a panel part of
the Building must change (then it goes in a MOONLIGHT turn).

The user's answers (2026-10-31):
1. Numbering: 1-6 across both banks. The west bank is 1, 2, 3 from the south (Lift1-3) and the
   east bank is 4, 5, 6 (Lift4-6). The service lift is "S". The numbers live in Kit.Lifts, one
   source for every display.
2. The display over each door, and the same display inside each car: a large car number at the
   left, separated by a thin line from the existing floor readout, arrow and names, which stay
   on the right. The floor number gets a small 층 after it (150층, 151층, 181층) "so it's clear what
   the numbers mean". G shows "G" with the names below it, because 층 needs a numeral. The car
   number gets a small 호기 label (the Korean term for a lift car's number) to match. Keep
   the display's text roles, the LabelFont face and the inverted look while the doors are open.
3. The call LED (the user: "The small LED panel is ABOVE the call lift button"): each landing's
   call panel gets a small LED window above its buttons, in the displays' black glass and
   cool-white digits. When a call is made, it shows the direction's arrow and the assigned
   car's number (for example ▲ 3), and shows both directions if both are called. The assignment is locked once shown:
   Dispatch assigns a hall call to one car and doesn't reassign it. While that car comes, its
   door display pulses its number. The window clears when the car opens at that floor.
4. NPCs: a party waiting for a lift waits by its assigned car's door, using brief 24 item 6's
   waiting spots, which builder5 is building in HouseRules.lobbySpots. Agree the hook with builder5
   (an assigned-car field on the call, or a Lifts.assignedCar(floor, dir) read).
5. The service lift, S: its displays and its call panels at 150, 151 (and 181 in 6b2, tell builder4)
   use the same style with "S".
6. Smooth arrows (the user, 2026-10-31: "replace the blocky arrow with a more smooth arrow design,
   in the elevator HUD, elevator LED panels"; style as recommended): every lift arrow is a solid,
   filled triangle with softly rounded corners. That covers the HUD, the door and car displays, the
   call LED, and the service lift. It replaces the bar and dot glyphs. While a car rides, the arrow glides
   smoothly in its direction and fades in and out on a loop, with no dot march. With REDUCE MOTION it holds still.
   Draw it as a smooth GUI shape (no uploaded image), the same shape everywhere through one
   LiftGui owner. Its sizes and timings go in Kit.
Locking means the dispatch changes: update Dispatch's offline tests (a locked
assignment holds; a second call in the same direction joins it; the counts stay consistent).
Extend LiftGui's and hud.luau's tests to the new layout. One Play check in TestPlace3 with a
scripted participant, and one capture each of a door display and a call panel with its LED lit
(paths to the director). README section 22, DECISIONS, report.
```

Answers after the build (2026-10-31, on builder3's 77272eef and its captures in docs/hwa-captures/b26/)
7. A locked call and a player aboard (DECISIONS b26-3; the user: "Go on to the call"): a car that
   arrives with a player still aboard closes and goes on to the call locked to it, with the player
   inside, as it does when another floor is called. The waiting caller is never held.
8. LED digits (the user: "Bold LED digits"): at the call LED's size, LabelFont's Medium "1" reads
   as a bracket. The LED window's car numbers use LabelFont at Bold and a little larger, from a
   named Kit value. The door and car displays stay Medium.
9. The door display's layout (the user, 2026-10-31, on a capture of car 5 at 151: "Once again UI
   design principles are violated ... Text should be on 1 row, not stacked ... There should be
   margin and padding between sections and within sections"). Every lift display (the door and
   car displays, and the call LED window) is one row, read left to right:
   [car number + 호기] | [arrow, while moving] [floor + 층] [the floor's names, 달빛 MOONLIGHT]. The
   floor's names sit on the same baseline as the floor number, not under it. Spacing comes from
   the Kit.Display base unit (docs/ops/rules.md, the world-display rule): a margin inside the brass
   frame, padding inside each section, and an equal gap either side of the divider. No glyph
   touches the frame, the divider or another text. The type scales down as one to fit the row on
   the longest floor name (하늘정원 SKY GARDEN), and the number stays the largest. Offline: a
   layout test that fails any overlap or any gap under the base unit, for every floor and car;
   one capture each of the longest name and of 151.
10. The LED when the car is already there (the user, 2026-10-31, a bug: "the indicator stating
    which elevator to use does not appear, if the elevator to use is already at the floor").
    Every call that gets a car shows it on the call LED (▲ 3), including a call answered at once
    by a car already standing at that floor. The LED stays lit while that car's doors are open
    for the call and clears when they start to close. The same rule applies to the car's door
    display pulse. Offline test: a call at a floor where a car is idle shows its number.
11. Riders are aboard before the doors open (the user, 2026-10-31, a bug: "NPC should ALREADY be in
    the elevator BEFORE the door open[s]. There is a bug where the door starts opening first, then
    they pop-in existence"). On an arrival, every rider (NPC, and players too) is placed inside the
    car, standing and facing the doors, before the doors start to open. That covers the teleport
    landing, any streaming or spawn of the NPC body, and its animation settling. The doors open
    only once every rider for that floor is in place, with a short named Kit hold as the margin.
    This holds for the passenger banks and the service car (builder3's rider tickets and
    builder2's ride-along servers). Agree the NPC side with builder5 (Life's lift legs) and
    builder2 (servers). Offline: an ordering test that the open comes after the place. One
    capture taken the instant the doors begin to open, with riders already inside.

12. **Arrival lag: load during the ride (the user, 2026-10-31, after builder3's measurement).**
    builder3 found that the arrival freeze (about 1 to 1.5 s, at arrivals at G and at 150 from G) is the
    engine streaming in 50k to 70k instances right after RideEnd. Scripts are not the cause (TableDetail
    costs under 1 ms). The server's stream request returns almost at once, so Landing is skipped and the
    doors open at RideEnd. The fix: request the destination's stream when the ride starts, so it arrives
    while the riders are in the closed car. Keep the doors shut until the rider's client confirms the
    destination has streamed in, capped by ArrivalLoadMax so a slow device never waits forever. NPC
    riders keep SettleHold. Prove it in one TestPlace3 Play run: the same five rides, the door-open time
    against the client's loaded signal, and the long frames per arrival.
13. **Residual arrival hitches: leave for now (the user, 2026-10-31).** After item 12 (ae8cdccc), arrivals at
    G stutter briefly (54 to 348 ms frames) while the street walkers get their bodies. Arrivals at 150 from G
    keep one or two 0.4 to 0.85 s frames after the doors open, and the cause isn't attributed. No further run
    now; revisit in the phase 7 playtest (builder3's 35-script timing patch is ready).
