# Composition, authority, budgets and constraint enforcement

![Resolution pipeline](../diagrams/05-evaluation-and-constraints.svg)

## Channel-level ownership

A fixture exposes channels such as aim, intensity, color role, beam width, shaft opacity, emission and event trigger. Each channel has one final owner in the adapter. Multiple artistic layers generate *intent*, not writes. Aim has one winning trajectory or an explicitly compiled transition; arbitrary vector summation can produce a zero vector or unexpected aim. Color/intensity blending policies are separately declared.

Scalar layers may `replace`, `multiply`, `add` or impose `cap`. Sort valid artistic layers by priority and stable ID. Caps accumulate by minimum and are applied after composition. Thus a blackout cap of zero survives a later additive accent. Local accessibility limits and mechanical/resource limits always remain active. A staff lease cannot set `IgnoreAccessibility=true`.

## Authority precedence

Hard venue limits and local accessibility define the feasible set. Inside it: emergency show blackout → exclusive authorized staff lease → additive authorized cue → context/event policy → automatic scene → baseline. A lease is scoped by venue/zone/family/channel, has an owner, issued/effective/expiry times and release transition. Overlapping equal-priority leases are rejected or deterministically resolved, never dependent on network arrival at different clients.

## Visual budget versus technical budget

Visual budgets constrain concurrent dominance, coverage, brightness contrast, number of independent motion fields, and rarity. Technical budgets constrain true lights, shadows, beam segments, particle rate/live count, raycasts, geometry writes and CPU work. A scene can be under the technical budget and still look incoherent. Keep both budgets explicit.

Let candidate bundle `i` have utility `u_i`, costs `c_ij` and inclusion `x_i∈{0,1}`:

\[
\max\sum_i u_i x_i\quad\text{subject to}\quad\sum_i c_{ij}x_i\le B_j.
\]

This multidimensional knapsack is not generally solved optimally by utility/cost sorting. The reference uses a deterministic greedy heuristic, preserving bundles such as mirror pairs or whole laser sectors. Offline planning can use exact optimization for small cases; runtime uses bounded heuristics. Document which is used.

Quality levels can be mutually exclusive alternatives for a bundle (full→proxy→off), so enforce `Σ_level x_i,level≤1`. The reference allocator models one level per candidate; a production tier allocator additionally enforces this exclusivity. Never accidentally render both full and proxy representations.

## Utility and hysteresis

Local rendering utility combines scene-role priority, screen-space importance, visibility, distance, age since representation change and whether the bundle is needed to preserve symmetry. View-dependent choices are allowed to differ by client. Group membership and choreography phase are not.

Reallocate at a bounded rate, with hysteresis. Promote only when benefit exceeds a threshold; demote promptly under hard resource pressure. Fade representation changes where possible. Temporal dithering of fixtures can become visible flashing, so “alternate which fixtures exist every frame” is not an acceptable quality strategy.

## Aggregate flash scheduling

A single cap per fixture does not bound the combined scene. Several lamps alternating can create many bright changes per second, and moving a bright beam across the camera can flash even with constant intensity. Central scheduling clusters intended impacts, chooses a permitted beat subdivision and suppresses excess accents. The reference counts cluster starts in rolling windows but **is not a complete screen-space flash evaluator**.

Reduced-flash mode removes strobe-like intensity modulation and high-contrast rapidly moving crossings where practical. Capture-based validation evaluates the final image including bloom, HDR, saturated red and camera viewpoint. W3C's threshold guidance considers flash rate, area and luminance/color criteria [S10](22-sources-and-evidence.md#s10); a numeric “≤3 per fixture” claim is insufficient. See the separate accessibility specification.

## Graceful degradation order

Preserve the music clock, primary formation and stable ambient orientation first. Reduce shadows/true lights, secondary layers, ray counts, particle density and distant model detail before changing the primary choreography. Maintain whole symmetry bundles when feasible. If performance remains unacceptable, use a coherent low-motion low-flash scene or proxy representation. Do not lower quality by desynchronizing client clocks.

## Constraint intersections and fallback

Capability, geometry, motion, visual budget, permissions, accessibility and technical budget all apply. A proposed value carries rejection codes: unsupported channel, unreachable target, inadequate transition lead, palette violation, flash policy, lease conflict, resource budget, missing asset, stale revision or out-of-domain analysis.

Fallbacks form an explicit acyclic graph: e.g. braided orbit→orbit→pendulum→hold fan→ambient static→off. Validate that every required family has a terminal safe fallback. Unknown errors choose the venue baseline or off for the affected family; they do not run arbitrary last-known values indefinitely without a watchdog.
