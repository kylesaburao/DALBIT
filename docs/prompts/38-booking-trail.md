# Brief 38: the booking trail

Status: answered, this session (2026-11-01). Area: NPCs, staff and the host desk (`studio/npc`: HostDesk, the
booking state), with the trail drawn on the client. In the house look (Kit.Display, brass).

## The request (the user, 2026-11-01)

"When a booking is made, a pathfinding trail on the floor from the players feet to their booked room appears UNTIL the
player seats at their booked room."

Capture: `docs/bug-captures/2026-11-01-booking-trail-desk.png` (the host desk's PRIVATE ROOMS panel, ROOM 1 BOOKED |
YOU with RELEASE lit).

## The user's answers (2026-11-01, all recommended)

1. **Look: flowing brass chevrons.** Small brass chevrons on the floor about 2 studs apart, softly glowing and flowing
   toward the room in a slow wave, in the house brass. Under REDUCE MOTION they hold still.
2. **Who sees it: the booker and their party.** Each member of the booking party sees their own trail from their own
   feet; nobody else sees it.
3. **Behaviour: follows you, ends on sitting.** It redraws from your feet as you walk or stray. It ends when you sit
   at a seat in your booked room, or on RELEASE, CHECK or leaving. If you leave the room's floor, it hides and comes
   back when you return.
4. **Once ended, it stays ended** for that booking (the user, 2026-11-01): standing up after sitting in the room
   doesn't bring it back.
5. **Desk to room** (the user, 2026-11-01): it shows on every floor between the host desk and the room, so it starts
   at the desk; anywhere else (outside, the club, the street), or with no path, it hides and returns when you come back.
6. **The party is the joined players** (the user, 2026-11-01): the booker plus every player who has joined that
   booking's room or table group, from HostDesk's existing state.
7. CHECK ends it on the meal-complete event with checked set (director's call: a CHECK with nothing eaten comes after
   sitting, which has already ended it).

## Items

1. A pure trail rule (path points from PathfindingService's waypoints, chevron spacing and facing, when to redraw,
   when it ends) with offline tests, beside a thin client runtime that draws it.
2. Values in Kit (spacing, flow speed, glow, redraw distance and interval, the brass from Kit.Display); no literals.
3. Reuse the booking state the host desk already owns (the booker, the party, the room's seats); no new owner of it.
4. Hidden in photo mode like every HUD element.
5. One Play check: book, follow the trail, stray and see it redraw, sit and see it end; RELEASE ends it.

Standing rules: never change `HttpEnabled`, never load code over HTTP; no gate tampering; no `:: any`; plain asset
names; the name is always MOONLIGHT; no middle dot; no new symlinks, deletes or renames under mapped paths; write only
in your own worktree or the scratchpad.
