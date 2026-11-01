# 25: 6c, roles, progression and social

Phase 6c of docs/ROADMAP.md, from `docs/detail-notes/6c-design.md` (decisions 1-33, the user's
interview with design1, 2026-10-31). Builder: builder5 (TestPlace5, placeId 87187194299516,
Rojo port 34877). Directed by `k-bbq-roblox-93`. Two stages: 6c1 now; 6c2 when 6b1's job system
lands on main.

```text
You are builder5 (director: k-bbq-roblox-93). Peers: builder1-builder4 (6b); design1 is the
user's design session (questions about intent go through the director).

Read first: docs/HANDOFF.md, docs/BUILDER.md, docs/ops/rules.md, docs/ops/rojo.md, the 6c design
in full (docs/detail-notes/6c-design.md), the 6b design (6b-design.md), your own DataStore
sketch (branch 6c-builder5, docs/detail-notes/6c/datastore-sketch.md) and Workspace.README in
full. Precondition: main clean at or after the commit adding this brief; finish or park brief 24.

Stage 6c1 (now): saving and the shop
1. The profile store (17-22, 29): your sketch's DalbitProfile, checked against the decisions:
   points with the welcome 100 and the disc pulse, every earning rule with its definition
   (MEAL, toast, job, SHIFT, VISIT per area, DAILY at 00:00 UTC, celebrity met, UMBRA), the three
   stat groups, the album, the save-failure behaviour (SAVING OFF, background retry). Earning
   hooks: builder2's MealComplete and job events, builder4's CardGranted; stub what hasn't landed.
2. The points toast (20) and the MOON panel (26) with SHOP, OWNED, ALBUM and STATS, the MOON disc
   between EMOTE and PHOTO; titles under the name (23, 25).
3. The catalogue (25) as one Kit data module: every item, slot and price; part-built wearables
   welded on (6a-14) and table flair at the owner's seat; the 10 moves and emotes keyframed as
   .rbxmx in studio/anim/out/Shop (the user named it), merged early for the
   user's upload once their import check passes; dimmed unbought entries in DANCE and the emote
   wheel opening SHOP.
4. Gifting (28): GIFT beside BUY, and the 6b menu's SEND chip (agree the menu hook with
   builder2).
5. UMBRA (30-31): Kit.umbraBox as the one owner (MusicRooms reads it), the badge award by its id
   (the user creates the badge; ask the director for the id when you need it), 100 MOON, the
   title, AFTER DARK on UMBRA's bar tablet (agree with builder4, who builds the bar tablets).
6. The boutique at G and the vitrine in the 151 lift hall (27): placements through
   district_plan.py and render_plan.py with their checks; send the director crops before
   building; the clerk passes the outfit look-check.

Stage 6c2 (after 6b1's job system is on main): shifts and social
7. The time clocks, the WORK panel, uniforms, the NPC swap out and back, the idle clock-out
   (1-7); every role's jobs (8-15) on 6b's job queue; DECKS (12-13); party seating and private-
   room booking (32-33). The director confirms the start.

Rules
- Work in your worktree on a branch; nothing merges to main until the director releases
  MOONLIGHT for 6c, except the Moves animations (item 3). Main reaches MOONLIGHT through Rojo.
- TestPlace5 is yours: never move its checkout or cause a Rojo disconnect; write sources via
  MCP.
- Standing yes within this brief and 6c-design.md; anything else goes to the director with a
  concrete proposal. Keep it fun, no player restrictions; detail over low poly; no middle dot;
  seating floats off walls; the HUD rules in rules.md; no metrics driving the design.
- Lean: offline tests (the store's merge and grant rules especially), one multi-player Play run
  per stage with scripted participants, few captures (paths to the director), F9 clean, part
  cap.
- Record in DECISIONS (source: 6c-design.md and this brief), README current, report
  (docs/ops/merge-and-record.md, "The report").
```

Answers (2026-10-31)
1. The edge discs (the user: "Fold EVENTS into MOON"; builder5 found that staff's seventh disc
   spills into a second column on an 844x390 phone). The EVENTS disc goes away. Its panel becomes
   the MOON panel's EVENTS tab, after SHOP, OWNED, ALBUM and STATS, with the same content and
   Kit.Events values. The MOON disc's ring takes over the EVENTS ring's job: it breathes while an
   event is on, and holds lit and still with REDUCE MOTION. The edge column, from the bottom, is
   SETTINGS, STAFF, DANCE, EMOTE, MOON, PHOTO. That is five discs for players and six for staff,
   one column on every screen. Update rules.md's disc line, README sections 29 and 30, and the
   edge and events tests.
2. EventsHud (the user, 2026-10-31, an exception to the no-disconnects rule: "delete and I will
   reconnect"): at 6c1's merge, delete studio/player/client/EventsHud.client.luau and its
   EventsHud.meta.json. EventsRules stays as the tab's rules. Before merging, builder5 tells
   the director. The director then restarts 34872 right after the merge and asks the user to
   reconnect MOONLIGHT. The test-place checkouts can't fast-forward past a delete, so the
   director handles them at the same time.
3. STAFF and the shop (the user, 2026-10-31: "users with STAFF access should be able to use all
   shop items without buying"): a player with STAFF access (the admin STAFF panel's grant, not
   clocked-in shift roles) can equip and use every catalogue item for free while they have
   access: wearables, table flair, the 10 moves and emotes, and bought titles. Nothing is
   undimmed in DANCE or the emote wheel. These items are not written to their profile as owned,
   and no MOON is spent, so revoking STAFF takes them away again. Earned things stay earned
   (UMBRA's title, celebrity cards and the album). GIFT still costs the giver MOON, so staff
   can't mint free gifts.
4. Where shop moves appear (the user, against the rec of a MOON tab: "Mixed in by style"). The six
   shop dances sit in DANCE's existing tabs by style. CLUB gets Tutting, Waacking, HeelTurn and
   SteelStomp; HARD gets ShuffleKick and HardstyleKick. Each style comes from one per-item field in
   the catalogue. The four shop emotes take a second emote-wheel page, MOON. Unowned items stay
   dimmed with their MOON price, and a tap opens SHOP at the item. STAFF see them all undimmed
   (answer 3).
5. The boutique and the vitrine (the user, 2026-10-31, on builder5's plan crops at 6c-shops
   73501a9d):
   - The boutique is in the sunken-market unit (80, -72)-(104, -42) as planned, with the door on the
     east, the lit fascia 달빛 / MOONLIGHT BOUTIQUE, the six wall vitrines, the counter and clerk in
     the south-west corner, and two try-on mirrors on the south wall. One change (the user: "Island as one long
     table"): the 2x2 pedestal island becomes one long, low display table down the middle of the
     room, laid out with the four flair groups (PLATE, CUP, TONGS, CHOPSTICKS) in a row, keeping
     6+ stud aisles round it. Re-run the plan checks.
   - The 151 vitrine goes in the hall's north-east corner (x 76-78, y 147-150), replacing the planter.
     The case's own light replaces the LiftPlanterSpot.
6. The boutique's display table (the user, 2026-10-31: "Turn it north-south"): the east-west table
   came out 6.85 x 2, boxed in by the door's way-in and the west vitrines' aisle. It turns to run
   north-south, from the HEAD/NECK/PIN aisle to the counter's aisle: about 15-16 long and 3 wide,
   just west of the door's way-in, with 6+ stud aisles all round and no vitrine moved. The four
   flair groups sit along it in a row. Measure the real length from the plan, pass the checks,
   and send a new crop.
7. The display table's length (the user, 2026-10-31: "Keep 7.4 x 3"): answer 6's "15-16 long" was
   read off crops rendered at 1.5x scale. The room from the HEAD/NECK/PIN faces to the counter is
   19.1 studs, so with 6-stud aisles the table is 7.39 x 3, at plan (93.55, -58.09)-(96.55, -50.7),
   with PLATE, CUP, TONGS and CHOPSTICKS from the south end (6c-shops be60ffb2; crop
   docs/detail-captures/25-boutique-ns-table.png). The counter and the wall vitrines stay.

8. **Boutique look: ship as is (the user, 2026-10-31).** builder5's last capture pass (TestPlace5 97f6f9bf)
   left 7 small points: the lightstick grip, the cove glow, the mirrors without sheen, the 151 vitrine's
   floor pool, the scarf under a jacket, the room's overall darkness, and the wordmark breaking up at
   distance. None blocks 6c1. They are kept for a later polish pass, not fixed now.

9. **Priority report: a shop item can be equipped without buying it (the user, 2026-10-31, in the published
   game; logged at shutdown, not yet assigned).**
   **Closed (the user, 2026-10-31, asked "were you STAFF?": "I was STAFF"). Working as designed; no fix.**
   The likely explanation is that this is by design for STAFF. Brief 25 answer 3, the user's own request
   ("STAFF use all shop items free"), lets a player with the sky's staff attribute equip and use every item
   the shop sells without owning it. That's `ProfileRules.usable(p, id, staff)`
   (studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:266-275) and Profile.server.luau's
   header lines 35-37. Nothing is stored as owned and no MOON is spent. The place owner and the staff
   group get the staff attribute.
   First check: was the user's account STAFF in that server?
   - If yes, it's working as designed. Decide with the user whether STAFF's free use should be visible as
     such (for example, a STAFF tag on the item instead of EQUIP) so it doesn't look like a bug.
   - If not, it's a real **priority bug**. The Equip request must refuse any item `usable` rejects, and
     the client must show BUY rather than EQUIP for an unowned item. Check the server's Equip handler for a
     path that skips `usable`, and the staff attribute being set for non-staff players.
   Owner when assigned: builder5 (6c1). Repro on a test place with a scripted non-staff participant.
