# Brief 64 item 32: fitting out the towers' lift floors (shared brief for the six builders)

The user, 2026-11-12: "Also have fable agents individually handle the 6 topics: for each of the three new towers, full
detail population of the lobbies and of the sky terrace sections. Every floor accessible by the elevators should be
fully detailed at the level of furniture and construction detail as the moonlight bbq floor".

## The six builders and their floors

| Builder | Floors (every lift stop listed is yours) |
|---|---|
| gust-lobby | GUST's ground hall (`Gust.Lobby`), its street entrance and every street-level lift stop |
| gust-sky | GUST's SkyFloor (2,000) and any other GUST lift stop above the street |
| needle-lobby | NEEDLE's ground hall, its street entrance and every street-level lift stop |
| needle-sky | NEEDLE's SkyFloor (3,010) and any other NEEDLE lift stop above the street |
| skygate-lobby | SKY GATE's ground hall, its street entrance and every street-level lift stop |
| skygate-sky | SKY GATE's park SkyFloor (1,701), LegPark1 and 2, LegTerrace1 to 6 |

If a stop is unclear (for example the ground halls' link to the stadium passage), agree it with the other builder of
the same tower and with b6.

## The goal

Each floor reads as a finished, furnished, built place, at the furniture and construction detail of MOONLIGHT's own
restaurant floors (README sections 5, 6, 11, 12 and 18: the arrival sequence, zones, furniture, materials and fit-out
of the +20 and 0 floors in `Dalbit.Building`, built by `studio/build/Build/*.luau` from `Kit.luau`). Study those floors
first: what kinds of pieces they have (walls with skirting and trims, ceilings with coffers or beams, floor finishes
and joints, doors and frames, counters, seating, tables, planters, lights and their fittings, signage, rails,
screens), and how finely each is built. A part-density figure is a budget guide only, never the goal: the goal is
that a player walking the floor finds it as complete as the restaurant.

Each floor gets a sensible programme that fits the tower and the study (a lobby: reception or concierge, seating,
lift lobby, signage, a route from the street, and toward the stadium where b6's passage lands; a sky floor: what the
study and plan make it, for example a sky lounge, terrace bar, observation deck, garden pavilion). The 2100 Seoul
megatall setting and palette hold (README sections 1, 7 and 16). MOONLIGHT is an 18+ game: design for adults.

## Boundaries (who owns what)

- **b6** owns `tools/rs/seoul-facades` (the crate, its registration files, its checks and the turn), the lift lobbies'
  frames, shells and cores (item 30.3: every LiftLobby rebuilt in its tower's frame), the ground halls' envelope and
  the stadium passages (item 30.1). You build inside those frames; agree with b6 where your pieces meet its shells,
  and the registration of your package (a module of your own, for example `game/fitout/<tower>_<lobby|sky>`, with its
  own element kinds), before any implementer starts.
- **b7** keeps its accepted items (brief 64 item 31.3): facade windows, rooms behind the glass, trim, the park's
  planting, stone, paving and jeongja, the terrace benches with legs, backs and Seats, the street-level pier chamfers,
  and on SKY GATE's terraces and park: the stools' Seats, planter soil and shrubs, deck joints, balustrade posts, one
  seating wall, the six tower plates and the telescopes' detail (b7's approved plan, `docs/detail-notes/64/b7-detail-plan.md`).
  Don't duplicate them; agree with b7 where your floor meets them.
- **b5's crates** (`geom`, `poly`, `planar`, `spatial`, `seoul-core`, `seoul-towerkit`): message b5 before changing one.
- **Off-limits:** the show fixtures (band, collar and junction lip rings, chamfer lines) and any show-hashed file; Kit's
  Palette and Lighting are frozen (ask the director); new values go in Kit only through b6's existing tower tables.
- The palette, Kit materials and built-in materials only; no meshes or uploads.

## Step 1 (this turn): survey and plan, no code

1. Read `docs/HANDOFF.md`, `docs/BUILDER.md`, `docs/ops/rules.md` by section ("Code quality", "Construction
   architecture", "Building in the place", "Tooling is Rust", "No invented checks"), `docs/builders/b6-rust-facades.md`,
   `docs/builders/b7-tower-detail.md`, brief 64 items 18 to 32, and the accepted study `docs/detail-notes/64/facade-3d.html`.
   Read `studio/Workspace.README.lua` by section (its opening, sections 1 to 4, 17, the restaurant sections above, 22
   the lifts); list them with `grep -n -B1 -E '^-{4,}$' studio/Workspace.README.lua`; never the whole file.
2. Survey your floors as built (MOONLIGHT through `studio-reader` subagents only: read-only, never Play, never write)
   and in the Rust sources. Note what b6's item 30 changes there.
3. Send the director a plan: the programme per floor, a list of what gets built (by kind, with the restaurant's
   counterpart for each), the part estimate per floor and how you got it (measure the restaurant's density per kind),
   the Lights count, anything that departs from the accepted study (each needs the user's word: propose one concrete
   answer each), and the files you'd add. Include one top-down plan render per floor under
   `docs/detail-notes/64/fitout/<your name>/` (committed design material, docs-only push), so the user can judge the
   layout.

**The part cap is 750,000** (the user, 2026-11-12: "750k part is approved"; the place is at 397,491). Plan to the
restaurant's level; say your share.

**Cite the study by sha.** The study's line numbers move when it changes on main (they moved by 227 in one session), so
every cite of `facade-3d.html` names the main sha it was read at.

**One shared furniture kit.** Chairs, sofas, tables, counters and other pieces the six floors share are built once in
b6's shared `src/game/fitout/pieces` module (b6 owns it); a package adds only its own floor's elements.

**The judge loop (brief 64 item 33).** Write your plan to `docs/detail-notes/64/fitout/<your name>/plan.md`. Then, each
round, start a new `general-purpose` subagent with `model: "sonnet"` as the judge. Give it the plan path, this brief,
brief 64 items 18 to 33, the study, the README sections and the sources to check, but not your reasoning. It returns
issues ranked blocker, visible or minor, each with its evidence: against the study, the brief or the user's words; a
boundary with b6, b7 or a sibling; unbuildable or unreachable; a restaurant-level kind missing; a wrong part estimate;
clearance (README section 4). Fix every issue, or record a minor one as not applicable with the reason (the next judge
checks it), and commit the plan. Repeat with a fresh judge, at most 5 rounds, until a judge finds no issues. Then report
to the director: the plan path and sha, the rounds and each round's issue count, what remains, and every departure from
the accepted study with one proposed answer each (those still need the user's word). The build is released by the
director after that report.

## Standing rules

- **Fable for fine physical design; Opus orchestrates and builds** (the user, 2026-11-12): each floor's builder runs on
  Opus; the floor's detailed layout and minute details are worked out by a Fable design subagent; every implementer
  and build helper is Opus (`.claude/agents/builder.md`).

- Never change `HttpEnabled`, never load code over HTTP.
- Gate tampering is forbidden (CLAUDE.md). Implementers run `code_quality --check-new` before hand-back.
- Every Play run is a new `playtest` subagent, cleared with the director first. You have no test place.
- Heavy runs: defer workspace-wide tests and full gate runs while a critical-path build runs (`docs/BUILDER.md`
  "Heavy runs"); cargo builds use the pool (`mjob`, `mwait`).
- land.sh from a worktree; docs-only commits go straight through land.sh's docs-only path.
- Keep your durable state in `docs/builders/<your name>.md` (one page).
- Report to the director only, never the user. Your final message each turn is your step report.

## Other agents (message by name)

b6 Rust towers (crate owner; item 30), b7 tower detail pass (windows, trim, landscape), b5 Rust Seoul packages (Site
and stadium doors for item 30), b4 Rust tooling, g2 HUD/DJ/MOON, g4 venue DJ, and the six fit-out builders: gust-lobby,
gust-sky, needle-lobby, needle-sky, skygate-lobby, skygate-sky.
