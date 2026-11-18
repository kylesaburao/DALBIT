# Brief 70: deferred review fixes and the PlayKit

## The user's request (2026-11-16, session dir4)

- "Check for other deferred code review or quality tasks" (survey: `docs/builders/quality.md` step 1).
- "Use the deferred builder to identify ways to improve playtest efficiency, like scripts that execute common
  sequences of work rather having the agent manually handle the MCP and repeat common work over and over again across
  sessions" (survey: `docs/builders/quality.md` step 2).
- "In another project /Users/kyle/Desktop/roblox, it had scripts copied to the game which could be invoked by an agent"
  (the precedent; read only).

## Owner

Builder **quality** (TestPlace3, port 34875).

## The user's answers

1. **Review fixes now** (the user: "Settings save on leave, Champagne tower booth, Mixing into held glass, Dead and
   duplicate code"):
   - F6-06: the settings shutdown save waits for a leave save already running (`studio/player/Settings.server.luau`).
   - F3-05: a champagne tower ordered at a non-booth ECLIPSE seat stands at the right booth (`DalbitBars/Bars.server.luau` `boothOf`).
   - F1-16: a Mix into a glass a diner holds is limited to that diner's tablemates (the option the user picked:
     "limit it to that diner's tablemates").
   - Remove the unrequired `studio/club/client/LaserGroups.luau`; merge the identical `ToolFlip.flip` and
     `ClubStickToolRules.flip` into one owner.
2. **PlayKit scope** (the user: "Everything listed"): all eight tools of `docs/builders/quality.md` step 2: start and
   finish with the noise list and cleanup, named probes, named teleports, the sky cue set and read-back, the
   phone/desktop viewport switch plus a Rust capture-naming tool, the gate scripts as kit modules, a standard recorder,
   and the size digest as a kit module. Each tool's rule doc then points at it.
3. **Where it lives** (the user: "All places (Recommended)"): synced into MOONLIGHT and the test places; server-only,
   `RunService:IsStudio()`-guarded, never reaching players.
4. **All cleanups now** (the user, 2026-11-16: "Do all cleanups now"; which: "Sky car follow-ups, Old worktrees,
   branches, Rest of the survey"):
   - sky-car: the item 73 caveats and its cleanup list (skycar_names coverage, the harness split, the Font.new mock).
   - Housekeeping: remove worktrees and local branches already merged into main; parked unmerged ones stay.
   - The rest of `docs/builders/quality.md` step 1: quality takes the review bugs, duplication, test gaps and per-frame
     costs; sky-car, after its follow-ups, takes the strict-typing and baseline debt outside `studio/npc`; the
     `studio/npc` debt and npc-efficiency items go to npc-clock after its in-flight work lands. Items needing the
     user's word are asked separately and recorded below.
5. **The cleanup's open decisions** (the user, 2026-11-16):
   - Time limits, "5 and 10 minutes (Recommended)": a celebrity waiting for a table gives up after 5 minutes (F5-01);
     a celebrity lent to the club returns to their party after 10 (F4-06). Both as Kit values.
   - Scrap and put-back spots (F1-17), "Build them": build them as the original brief specified (quality finds that
     spec; any look question comes to the director).
   - The gate, "Leave the gate as is (Recommended)": no change to the gate; the blind spots stay noted in
     `docs/builders/quality.md`.
   - Rust rewrites (brief 62), "Yes, include them": the owed Python tools are rewritten now, one at a time, to
     byte-identical parity (`docs/ops/rules.md` "Tooling is Rust"); owner: builder **rust** (from
     `docs/builders/b4-rust.md`).
6. **Scrap and put-back spots (F1-17), the user's answers** (2026-11-16):
   - Scrap dish on a grill table: "Centre, one per table (Recommended)": beside the tool rest and the lettuce basket,
     at a Kit offset. Every table gets one, Open tables too (brief 22:534, "a small scrap dish on every table").
   - Dish look: "Shows the scraps (Recommended)": dropped pieces sit in the dish until a server empties it.
   - Put-back on Open surfaces: "In front of the diner (Recommended)": one Stand spot per seat or place, on the
     surface in front of it.
   - Ledges: "Build them (Recommended)": every ledge and rail on brief 22 item 44's list, sized to each ledge's top,
     in the next MOONLIGHT turn.
   - Director's call (keeps today's look): Bowl, Stand and Ledge show only the existing hover glow, no permanent marker.
7. **Rust rewrites, scope** (2026-11-16): `tools/meshes` stays a Blender script, out of the Rust rewrites (the user:
   "Keep it in Blender (Recommended)"). Director's calls: parity is byte-identical on every output (SVG, check lines,
   Plan.luau, approaches, exit codes); `render_plan.py` stays on disk read-only until build_anims is ported to read
   Plan.luau, then both retire; `npc_approaches --plan` is dropped; `seoul_plan_diff` retires (plandiff covers it);
   `mock_snapshot` ports with the gate scripts; the Seoul roof port (removing the `structural_all` fix-up) is rust's,
   last in order.

## MOONLIGHT turn release (2026-11-17, asked by dir5)

The user released quality's MOONLIGHT turn ("Release it"): q70-ledge (set-down anchors on ledges and counters, after
q70-spots lands), q70-dupes (unique street sound names) and q70-buildperf (club and stadium rigs sleep when far). It runs
after gust's MOONLIGHT tuning Play, then one short check Play: rigs stay on in view and wake without a flash, one
set-down at a ledge, and the host greeting a sky-car party (npc-clock's skycar-desk). The user saves afterwards.
