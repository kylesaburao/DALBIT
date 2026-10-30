# Tooling

The tooling reference now lives in topic docs under [`ops/`](ops/README.md),
each opened when a task needs it. This table maps the old section names,
which briefs and notes still cite, to their new homes.

| Old section | Now |
|---|---|
| "Roblox Studio (MCP)" (tools, instance, `Workspace.README`) | [`ops/studio-mcp.md`](ops/studio-mcp.md) |
| "Build kit in the place: `ServerStorage.DalbitBuild`" ("Build kit") | [`ops/build.md`](ops/build.md) |
| "Pushing modules: Rojo" | [`ops/rojo.md`](ops/rojo.md) |
| Build the shell, rebuild the slice, build the fit-out in place, `require` caching | [`ops/build.md`](ops/build.md), "Recipes" |
| Observed quirks (2026-10-27, phase 3, 5a, 5b, 5c1) | [`ops/studio-mcp.md`](ops/studio-mcp.md), "Quirks", and [`ops/captures.md`](ops/captures.md), "Quirks" |
| "Context kit in the place: `ServerStorage.DalbitContext`" | [`ops/build.md`](ops/build.md); `context_plan.py` and `render_elevations.py` in [`ops/plan.md`](ops/plan.md) |
| "Persistent streaming check", audio checks | [`ops/gates.md`](ops/gates.md) |
| "Walkability gate in Play mode" | [`ops/gates.md`](ops/gates.md) |
| "Seat-response test in Play mode" | [`ops/gates.md`](ops/gates.md) |
| "Built clearances: `studio/gates/clearances.luau`" | [`ops/gates.md`](ops/gates.md) |
| "Structural lock" | [`ops/gates.md`](ops/gates.md) |
| "Captures" | [`ops/captures.md`](ops/captures.md) |
| "Snapshot: prove two builds are the same" ("Snapshot") | [`ops/gates.md`](ops/gates.md) |
| "Tracing a snapshot diff to constants (kit-lock Gate B)" | [`ops/gates.md`](ops/gates.md) |
| "Plan generator: `plans/render_plan.py`" | [`ops/plan.md`](ops/plan.md) |
| "Agents used" | [`ops/subagents.md`](ops/subagents.md), "Past delegations" |
| "Phase 5o: the district, the Sky Garden and the lifts" (the build order, loading scripts without Rojo) | [`ops/build.md`](ops/build.md), "Phase 5o"; its plans in [`ops/plan.md`](ops/plan.md) |
| "5o offline harnesses" | [`ops/gates.md`](ops/gates.md), "5o offline harnesses" |

When a phase changes a procedure, update the topic doc that holds it.
