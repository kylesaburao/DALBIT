# 29: 6c2 social, party seating and private-room booking

6c-design.md decisions 32-33 (the user's interview with design1, 2026-10-31), split off brief 25's
6c2 so it runs in parallel with builder5's 6c1 (the director's call, 2026-10-31). Builder: builder1
(TestPlace, port 34874). Directed by `k-bbq-roblox-93`. builder5 keeps the rest of 6c2 (time
clocks, WORK panel, uniforms, role jobs, DECKS, idle clock-out, the player host's tablet).

```text
You are builder1 (director: k-bbq-roblox-93). Read docs/HANDOFF.md, docs/BUILDER.md, docs/ops/rules.md,
6c-design.md (32-33 in full, and 14 for the player host), 6b-design.md's celebrity parties (51) and
the README's 6a host, Life, Claims, tablet and private-room (LS12 occupancy glow) sections.

1. Party seating (32): players in the same Roblox party, or friends arriving together (within a
   short window, a named Kit value), get a TABLE FOR N prompt at the host desk. The NPC host leads
   them to a free table of the right size, held from NPC parties through Claims while they are on
   the way and seated. When a player host is on shift (builder5's 6c2), the request appears on
   the host tablet for them to pick a table instead. Agree that hook with builder5. The table's
   tablet takes the group's orders as one table (builder2's FoodBus; agree any hook with
   builder2). JOIN MY TABLE on a seated player's own table panel invites a named player. The
   invitee gets a prompt, and accepting walks them to the table's free seat (or the host leads
   them).
2. Private-room booking (33): the host desk tablet lists the 4 lower private rooms and the soban
   room as FREE or BOOKED, with BOOK and RELEASE. Booking:
   - puts the player's display name on a brass door plate at each room's door;
   - lights the room's screens warm (LS12's occupancy glow);
   - keeps NPC parties out through Claims; celebrity parties skip booked rooms.
   It lasts while the booker is in the server, until they leave or press RELEASE. There is no
   lock, so anyone can walk in. One booking per player.
3. The door plates are new Build parts (Kit.Palette brass, LabelFont text on a SurfaceGui
   following the world-display spacing rule in rules.md). Place them by the rooms' doors through
   the plan, send the director a crop before building, and hold the Build change for a MOONLIGHT
   turn. The rest is scripts.
Rules: as brief 25's (standing yes within 32-33; keep it fun, no player restrictions; HUD rules;
screen text English only, door plates bilingual where they carry words other than the name; no
middle dot). Lean: offline tests for the claim and booking rules, one multi-player Play run in
TestPlace with scripted participants (a party of 3 seated together, a booking with its plate and
glow, a release, an NPC party kept out), few captures to the director, F9 clean, part cap. Scripts
merge to main when checked; DECISIONS, README, report.
```

Answers (the user, 2026-10-31, on builder1's door-plate plan, 33-builder1 90fd1ea3)
1. Bookable rooms: the five in the design, the 4 north private rooms and the soban room.
2. The west end north room (N1): its plate goes on the solid walnut wall stub on the far side of
   its doorway (x 46.3-48.7), facing the corridor and clear of the coat rack, not in the recess.
   The other rooms follow the rule (the corridor face beside the door gap). N4's two doorways get a
   plate each (the director's call).
3. Long names: the name shrinks to fit one line down to a readable minimum size, then is cut at
   the end with no ellipsis character.
4. N1's plate confirmed (the user, 2026-10-31, on builder1's re-cut crop at 33-builder1 4e8a8d05): on
   the walnut stub just past the coat rack (the rack's side of the doorway), facing the corridor,
   3.3 from the jamb.

5. **Reservations and NPCs (the user, 2026-10-31; b29-q3).** "NPC's should just try to 'book' or go to
   another table." A reserved table (a booked room, or a table held for a party walking over) is simply
   not free to NPCs. An arriving NPC party picks another free table, as it would if the table were
   taken. A reservation never sends a seated NPC party home: it does not count against the floor's
   free-table reserve (builder1's option A).
6. **Booking a room an NPC party is eating in (the user; b29-q4): allow it.** The door plate and glow show
   at once. The NPC party finishes its meal, and each chair becomes the booking's as they leave.
7. **NPCs aren't tied to a table until they're there (the user, 2026-10-31).** "In general NPCs shouldn't be
   hardlocked to a particular table when they spawn. In real life you don't know what table you're
   getting until you're actually at the restaurant." A party picks its table on arrival at its venue
   (after the host's bow at HWA), never at spawn or on the lift; the code already does this in Seek. The
   gap: if a player sits at, reserves or holds a seat of the party's table while the party walks to it,
   the party picks another free table in its venue and walks there, rather than a guest failing or
   being set onto a seat. The party goes to its next leg or leaves only if no table is free. The
   server-start fill (parties placed already seated) stays as it is. Scripts only (Life.server,
   Seating). Offline test: a table taken mid-walk leads to a re-pick.
8. **Booked glow reads (the user, 2026-10-31,** on builder1's pair b29-glow-off and b29-glow-on): keep the
   existing Kit.Light CaseGlow fixture as it is. No new light value.

9. **Bug: RELEASE leaves the booker's table assignment in place (the user, 2026-10-31: "releasing a book
   room does not clear out the table assignment for the player who booked that room"; logged, unassigned;
   after 6b3).**
   Expected: RELEASE (and the booker leaving the server) frees the room and also clears the booker's table
   assignment for that room's table, so the player is no longer tied to it.
   To check first: what booking writes for the player (the table assignment through Setting or Seating's
   claim, Claims, the HostDesk assign) and whether RELEASE undoes each of those writes, not only the door
   plate, the glow and the NPC keep-out.
   Owner when assigned: the booking's owner (HostDesk, Claims) with the food owner (Setting) if the
   assignment lives there.
