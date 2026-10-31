# 30: the updraft, a wind that carries players back from the edges

The user's request (2026-10-31): "remove the invisible jump barrier, but an invisible force like
wind strongly acts on the player and carries and pushes them back on to the safe standing area.
The force is not infinitely strong ... enough give that the jump happens but the player is quickly
carried back ... a wind sound effect when this happens (in-lore being wind up-draft is carrying the
player back)". It's the one jump-prevention mechanism for the whole building. Builder: builder1
(TestPlace, 34874), after brief 22 items 27-29 and 32, ahead of brief 29. Directed by
`k-bbq-roblox-93`.

Answers (the user, 2026-10-31, all as the director recommended)
1. Where: every fall edge. Remove every PortalEndInvisibleWall (Facade.portalEnd: the main
   floor's and HWA's lower patio's portal ends, both ends), and put the updraft along every edge a
   player could fall from: those portal ends, plus the Sky Garden's terrace edge and observation
   deck at 181. Find any other open fall edge from the plan and the built place, and list it in
   the report. Balustrades and glass stay as they are.
2. Feel: out, hang, back. A running jump carries the player about 4-6 studs past the balustrade.
   The updraft lifts them a few studs and stalls them for about half a second, then sweeps them
   back inward and sets them down about 4 studs inside the rail, around 2 s in all. Holding
   forward can't beat it, but it is a force, not a wall: they visibly leave the edge. Strengths,
   reaches and times are named Kit values.
3. Visual: faint translucent white air streaks rise around the carried player, built from
   parts or particles with no uploads. Off under REDUCE MOTION, where the sound stays.
4. Sound: a rising wind gust, a library sound in the SFX volume group, 3D on the player so
   others nearby hear it too, played once per carry (not looped while hovering).
5. Safety net: anyone who drops more than about 10 studs below an edge's floor (lag, a fling, an
   exploit) is carried back up by a stronger gust with the same sound and streaks, and set down
   on the nearest safe spot. It plays as wind, never a hard cut. If a body is ever far enough
   out that a gust cannot reach it smoothly, the gust still plays and the set-down is direct.

```text
You are builder1 (director: k-bbq-roblox-93). Read docs/HANDOFF.md, docs/BUILDER.md, docs/ops/rules.md,
this brief's answers, Workspace.README (Facade.portalEnd, the portal, the Sky Garden at 181, player
settings and sound groups) and Kit (BALUSTRADE_INSET, the portal and Sky Garden plan values).
- Zones: the updraft volumes follow each fall edge from the plan (no hand-placed literals), a band
  from the balustrade line outward and from the floor up to a set height, plus the net below.
- Physics: the local client owns its character, so the client applies the carry (a force or
  velocity toward a return point inside the rail, with the lift and stall), and the server checks
  the net as a backstop. Keep it fun, no player restrictions anywhere else: jumping, climbing and
  standing on tables are unchanged.
- NPCs never reach the edges; leave them alone.
- The invisible wall removal is a Build change: hold it, the zone volumes if they are built
  parts, and any Sky Garden parts for a MOONLIGHT turn (Portal/Terrace, the lower portal zone and
  the Sky Garden), diffed against live. Scripts merge when checked.
Lean: offline tests for the zone geometry and the carry curve; one Play run in TestPlace with a
scripted player running and jumping off each kind of edge (main portal end, HWA patio, Sky Garden
terrace, observation deck), timings and peak distances reported; captures of a carry mid-air with
streaks; F9 clean; part cap. DECISIONS, README, report.
```
