# Prompt 12: joints and trim alignment (phase 5j)

Written by the director session (`k-bbq-roblox-5c2-bf`) for the phase 5j builder, b2.

````text
This session does phase 5j of docs/ROADMAP.md: make every linear member meet properly at its corners and ends, across the whole place, and add the rule and gate that stop it from happening again. Nothing more.

The user's words (2026-10-30), with two captures: "Add in a phase to correct these trim misalignments or parts not connecting. Things like glass side rails and glass divider walls are not actually meeting at corners or angles, leaving gaps or weird misalignments. Also ensure a rule that this issue doesn't happen again."
The captures showed (1) wall or divider panels at an angle whose ends stop short of each other and overlap out of plane, leaving a stepped gap and sliver faces; (2) two white LED strips meeting at a right-angle corner with a visible gap: the horizontal strip ends short of the vertical one and sits at a different depth.

Read first, in full: docs/HANDOFF.md, docs/BUILDER.md (the "Process rules" section at the top overrides the rest), this brief, and studio/Workspace.README.lua.

## 1. Timing and the place
- Now, while b1 holds the place for 5c2: work offline in your 5c3 worktree or a new one (`5j` branch off main). Write part A (the Kit joint helper) and part B (the gate) and test them on unparented copies only when b1 says it is between writes. No place writes, Play or captures.
- 5j's place work runs after 5c2's phase commit and before 5c3's build. b2 holds the place for 5j and then for 5c3. Rojo serves main (the director's); go live by merging into main. Standing yes in scope.

## 2. Work
A. **The joint rule, in Kit.** One helper (for example `Kit.join` or `Kit.run`) that builds a run of linear members (rails, glass panels, divider walls, trims, nosings, LED strips, cove lips, mullions, skirtings, brass edges) from a list of corner points. It sizes each member from point to point and resolves every corner by one rule: members of the same family meet flush, either mitred (with a corner block or wedge where a mitre is impossible in blocks) or butted with the through member running past by exactly the other's thickness, on the same centre plane and the same height. A free end stops on its declared point. No hand-placed members for runs that turn a corner.
B. **The gate, studio/gates/joints.luau.** For each family of linear members under a root (same material and colour and a cross-section match within a tolerance derived from the member's own size), find pairs whose ends lie within a search radius of each other, and fail any pair with an end gap, an out-of-plane offset or an out-of-height offset above a tolerance read from Kit (with its reason). It returns counts and the first N offenders with their paths and the gap in studs. Run it with the snapshot gates from 5j on.
C. **Audit and fix.** Run the gate on Workspace.Dalbit.Building and list every offender by zone and family, starting with glass side rails, glass dividers and the LED strips (ECLIPSE included). Fix them by moving those constructors onto the helper, never by nudging parts by hand, so a rebuild keeps them fixed. Where a fix changes a layout coordinate, change render_plan.py first and keep both checks passing.
D. **Out of scope:** the context towers (unless the gate shows gaps a player can see from Dalbit), new furniture, Palette and Lighting.

## 3. Gate
- joints.luau: 0 offenders in the Building (any accepted exception is listed in DECISIONS with its reason).
- Snapshot rows at the phase start and end; the locks gate passes; both plan checks pass.
- A few showcase captures of the fixed corners, including the two kinds the user showed.

## 4. Record and report
Add to the README and HANDOFF the binding rule: "Linear members that meet build through the Kit joint helper and pass joints.luau." Record the decisions in DECISIONS (a 5j section). Commit, merge into main, push. Report to the director: the offenders found and fixed by zone, the gate numbers, the snapshot totals, the captures, and the commit hash.
````
