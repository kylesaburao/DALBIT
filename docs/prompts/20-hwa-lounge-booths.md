# 20: HWA lower bar lounge, horseshoe booths

The user's feature request, 2026-10-31: "HWA lower level seating around the non bbq tables
should be semi circle seating wrapping around the table." Interview by the director
(`k-bbq-roblox-93`) the same day. Builder: builder3, after its brief 19 items.

```text
You are builder3 (director: k-bbq-roblox-93). This is a layout change in HWA lower's bar
lounge (README "Bar lounge"; plans/render_plan.py LOUNGE_GROUPS).

Read first: docs/HANDOFF.md, docs/BUILDER.md, docs/ops/rules.md, docs/ops/plan.md, then
Workspace.README in full. Precondition: main clean at or after the commit adding this brief.
Work in your worktree; Rojo is the director's; your test place is TestPlace3 (34875).
MOONLIGHT writes wait for the director's release (builder2, then your brief 19 item 12 if it
needs one, come first). Standing yes within this brief; anything else goes to the director.

The user's answers (2026-10-31)
1. Which tables: the bar lounge's seven groups only (rec). The reading nook keeps its wing
   chairs; the glass bar keeps its stools.
2. Form: one curved banquette per group (rec): a single continuous upholstered booth in
   charcoal wool (HwaSeat) with a curved back and brass piping (HwaPiping), seating about 5.
3. Wrap: horseshoe, about 270 degrees (against rec of a half circle), one gap to get in.
4. Open side: toward the nearest route (rec), so guests and NPCs step straight in; backs to
   the column and walls.
5. Fit (against rec of fewer groups): keep all seven groups at full size and let the
   lounge's routes narrow, but never below CLEAR_AISLE (the plan's walkable minimum) and with
   walkability passing to every target (communal counter, private rooms, the club doors).
   If seven full-size horseshoes still can't fit at CLEAR_AISLE, stop and tell the director
   with the numbers.
6. Table: a round dark-stone low table (rec) inside each horseshoe, keeping the brass lamp,
   candles, menus, soju bottle and tumblers.

Rules for this phase
- Plan first: change LOUNGE_GROUPS (and the booth's footprint as named constants) in
  render_plan.py, both checks passing, export Plan.luau, inspect the lounge crops yourself
  (circulation is checked closely by the user). Send the director the plan crop path before
  building.
- The banquette is built from parts in the house detail level (detail over low poly): seat,
  back and piping follow the arc as short segments that meet flush at shared corner points
  (the joints rule; the joints and coplanar gates pass). Seats are sittable (the sit-on-any-
  seat rule, brief 18) with ~5 Seat parts along the arc, each facing the table.
- Locks by the 5s rule (booths and tables unlocked, like other furniture). NPC seating spots
  that used the old chairs move to the booth seats; check NPC parties still seat there in
  one short Play run in TestPlace3.
- Lean: a few showcase captures (paths to the director), one Play run, building.sums
  retaken after the MOONLIGHT build, F9 clean, part cap holds.
- Record in DECISIONS (source: this brief), README "Bar lounge" current, commit, merge, push,
  report (docs/ops/merge-and-record.md, "The report").

Answers after the plan (the user, 2026-10-31)
7. The plan (e41f9f9, seven full-size horseshoes, narrowest aisle 6.00): "Build it" (rec).
8. The 1-stud slit between the south-west booth's back and the glass bar's north-east corner:
   "Leave it" (against rec of closing it with a screen). Record it in DECISIONS as accepted.
```
