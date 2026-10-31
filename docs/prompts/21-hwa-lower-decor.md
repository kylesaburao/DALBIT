# 21: HWA lower decor in the empty spots

The user's request, 2026-10-31: "Help me elaborate more decor and items IN HWA under that
currently sit empty, such as around concrete pillars, and the staircase". Discussed with the
director (`k-bbq-roblox-93`) over captures of the bare spots (a Sonnet survey: the centre
column B2, the stair foot and the floor east of it, the floor under the west flight and
landing, the mega-columns A1 and B1). Builder: builder1.

```text
You are builder1 (director: k-bbq-roblox-93). Peers: builder2, builder3.

Read first: docs/HANDOFF.md, docs/BUILDER.md, docs/ops/rules.md, docs/ops/plan.md, then
Workspace.README in full (HWA lower: "Stair foot", "Glass bar", "Bar lounge", "Reading nook",
"Mega-columns", "Centre column", §10 GREENERY, the detail and materials sections).
Precondition: main clean at or after the commit adding this brief.
Work in your worktree; Rojo is the director's and no place may be disconnected (docs/ops/rojo.md):
try branch code in TestPlace (34874) by writing sources through MCP. MOONLIGHT writes are
serial: wait for the director's release (builder3 holds it next for brief 20's booths).
Standing yes within this brief; anything else goes to the director.

Coordinate with builder3: brief 20 rebuilds the bar lounge around the centre column with
seven horseshoe booths and narrower routes (never below CLEAR_AISLE). Your centre-column
pieces and its booths share that floor. Base your plan on builder3's brief 20 plan once it is
on main; message builder3 directly with your footprints early so neither plan breaks the other.

The user's answers (2026-10-31)
1. Spots: all four: the centre column (B2), the stair foot and the open floor east of the
   stair, the space under the stair, and the mega-columns A1 and B1.
2. Columns (B2, A1, B1): "Wrap bench and ledge + hanging art panels" (both the rec and a
   second option): a low walnut bench wrapping the column base with a brass edge plus a drink
   ledge at standing height (on B2 following the cross; on A1 and B1 following the round), and
   tall ink-painting or calligraphy panels on the column faces, each with a picture light.
   Benches are sittable (the sit-on-any-seat rule).
3. Under the stair: a tea alcove (against rec): a low platform with a soban tea table and
   cushions, sittable, tucked under the landing, keeping the walk-under route to the glass bar
   door (x 48-60) and its CLEAR_AISLE open. The two HWA_PLANTERS under the stair stay.
4. Stair foot and the floor east of it: an art screen (against rec): a free-standing folding
   screen painted with an ink landscape, lit, set back so the floor and routes stay open.
5. Greenery: keep the cap (rec): objects, art and light only; no new plants.

Rules for this phase
- Plan first: every footprint as named constants in render_plan.py, both checks passing,
  Plan.luau exported; inspect the crops yourself (the user checks circulation closely). Send
  the director the plan crop path before building.
- HWA lower's language: walnut, brass, charcoal wool, dark stone, Korean modern, square
  forms except where a column is round (README). Art panels and the screen are built from
  parts (a parts mosaic or layered panels, as the Sky Garden ceiling art does); no uploads.
  Detail over low poly. New picture lights as Kit.Light entries in the house's warm white,
  shadows as the house rules.
- Linear members meet flush (the joints rule; joints and coplanar gates pass). Locks by the
  5s rule (furniture and art unlocked).
- Lean: a few showcase captures (paths to the director), one short Play run (sit on a bench
  and a tea cushion; walk the glass bar route), building.sums retaken from the Studio return,
  F9 clean, part cap holds.
- Record in DECISIONS (source: this brief), keep the README current, commit, merge, push,
  report (docs/ops/merge-and-record.md, "The report").

Answers after the plan (the user, 2026-10-31, on 0844955's crop)
6. B1: "Partial wrap is fine" (rec): the two short arcs, the south ledge and two panels.
7. The west side's bare columns (the user: "West side columns with nothing in this should be a
   sort of cozy nook for standing drinks"): the mega-column standing bare in the open floor
   on the west side (A2 at (20, 120), in the gap between the west rooms; and any other west
   column the crop shows bare in open floor) becomes a cozy standing-drinks nook: a drink
   ledge wrapping the column at standing height, a few high standing tables, warm low light
   (picture lights or a pendant as Kit.Light entries) and an art panel, in HWA lower's
   language; no plants. Plus library seating (the user: "And library seating"): bookshelves
   and a few deep reading chairs with side tables and reading lamps, like a small library
   corner beside the standing drinks (the reading nook's cognac leather fits), sittable.
   Keep CLEAR_AISLE and every 12 route; send a new crop before building.
8. The west nook's corners (the user, rec: "Move cabinet and fridge"): the lit aging cabinet
   and the soju fridge move elsewhere in HWA lower (propose where), freeing the west corners
   for a second reading chair and a second high-top.
9. Seating away from walls (the user: "In general, moving all furniture to hug the wall is
   bad form. You usually want seating arrangements to sit away from the wall"; now in
   docs/ops/rules.md): rework every seating arrangement in this plan that sits against a wall
   (the reading chairs with their backs to the room walls, the tea alcove's cushions, A1's
   bench if it reads as wall-hugging) so it floats in the space with room behind it. Shelves,
   ledges and cabinets stay on walls. Send a new crop of the whole plan before building.
10. v3's crop (7cc2b6e): the user's only remark, "The bottom left column is still empty".
   A1's corner becomes a lounge pocket (rec): keep the wrap bench, and add a floating group of
   four lounge chairs round a low table off its open side, with a floor lamp and an art panel,
   seating off the walls. The rest of v3 stands. Send an A1 crop; build after the user's OK.
11. The glass bar's walls (the user: "Also darken the lower level bar glass walls"; then, rec:
   "Smoked bronze"): the lower floor's glass bar walls and door become warm smoked-bronze glass:
   the lit back-bar and the people inside still show, but the walls read as dark bronze panels
   matching HWA's walnut and brass. This is the user's yes to change that glass's Finish (or add
   a Palette entry if no existing one fits); record it in DECISIONS. Built with the decor.
12. The glass bar's door (the user: "Also add an accent around the door frame, because it's
   easy to miss"; then, rec: "Lit brass frame"): a brass portal frame round the double door
   (x 48-60), a thin warm LED line in its inner reveal, and a small backlit BAR plaque above
   (no middle dot in its text), standing out against the smoked-bronze glass. The frame's
   members meet flush (joints rule). Built with item 11.
13. A1 (the user, rec: "Pair"): two lounge chairs face to face across a round low table,
   floating east of A1 with a floor lamp; A1's bench shortened to 30..135 facing the pocket's
   mouth, its freed east face a brass drink ledge. Delete the "glass" option.
```

Review follow-ups (2026-10-31; an independent Sonnet review found no real defects)
14. The calligraphy (the user: "Fix the block strokes"): keep the stroke-built characters, but
    fix the mirroring and redraw them as real Hangul syllables that read correctly from the room
    (a short line about the moon). Check them with a close capture. builder1 does this in its 6b1
    MOONLIGHT turn (with A5), as a rebuild of the scrolls only.
15. The west nook's wing chairs at WEST_NOOK_FLOAT 1.5 off the library wall (the user: "Leave at
    1.5"): accepted as a snug reading corner, an exception to the seating-off-walls rule. Record it in DECISIONS.
16. Open, not brief 21's: live MOONLIGHT has 154 coplanar overlaps in Envelope.GlassLower*
    (glass against mullions and sills), while the mock of main has 0, so the live place has
    drifted from main. Queued for the director to assign.
17. The scroll lines (the user, as builder1 recommended): 달빛아래, 밝은달밤, 달이뜬다 and 보름달빛,
    one per scroll, read top to bottom, built from jamo strokes with a seal below.
18. The scroll seal (the user, 2026-10-31: "Seal red, add to Palette"): the 낙관 under each scroll's
    text is in Palette Oxblood and reads as a stray black block in HWA's low light. Add one Palette
    colour, SealRed, about rgb(178, 40, 30) (vermilion), used only for the scroll seals, and
    record it in README section 7 the way celadon and UNBROKEN's LaserRed are. Ink.calligraphy
    draws the seal in it. builder1 deploys it in a small Lower/HwaDecor turn, diffed against live.
