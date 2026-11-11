# Gameplay director handoff (brief 61; live state 2026-11-11, wrap-up)

The session "gameplay" directs player gameplay and the DJ (brief 61, `docs/prompts/61-monetization.md`, items 1 to
140) beside director-1 (session k-bbq-roblox-5c, socket uds:/tmp/cc-socks/31275.sock), who owns serves, checkout moves,
MOONLIGHT turns, show-data regenerations and the Rust tooling (b4). The user's stop line (item 139): finish in-flight
work, then stop; start nothing new.

## Builders

- **g1** (`docs/builders/mb1.md`), running. Finishing, in order:
  - g1-djfix 11b512188 (the console prompt on the hall side of the console, DeckHooks.may waits for Work, staff
    may DJ): without it the user can join the line but can't reach the prompt from the floor, and staff are refused.
  - g1-moon (the wide MOON panel, plus button roles, tab tint, Robux green, DangerRed, glass tokens and the 44/52 px
    sizes): its rebaseline failed on its own debt (Kit StyLua 963 > 961, MoonAlbumTab not --!strict, 3 literals in
    MoonPanel). An implementer is fixing it, then it lands.
  - Then mb1.md, and g1 stops.
- **g2** (`docs/builders/mb2.md`): stopped (about 700k tokens). Open items are in mb2.md: the MixPanelLayout split
  (origin/g2-split 8c777da08), 6 pre-existing coplanar overlaps in Main/Hall, small DJ panel gaps.
- **g3** (`docs/builders/g3.md`): stopped. Tool-based jobs slice 1 is on main (ce11e5fa0). Slices 2 (bars) and
  3 (tableside and front roles) are next session, planned in g3.md.

## On main this session

- **The player DJ, hall only:** g2-pview 279b10276; audio and hot cues f4c7a3a6c; HallPulse e5a3eaa53.
- **The hall booth gear and mix lights:** live in MOONLIGHT (turn 338f78964, sums 906fae528).
- **Sound handover:** g1-sound bc4f42c11.
- **Terrace After Dark:** 0c0521d1d.
- **Tool jobs slice 1:** ce11e5fa0.
- **Fixes:** the PASS fix b7bf2ca48; the earlier play-test fixes.
- **Process:** item 137 (land first, the user play-tests and nothing waits on them); item 138 (no design or judge
  rounds unless asked, reports only at landings); mwait is the only wait; the fast gate and Kit-section which_suites
  are b4's (Rust); all new tooling is Rust.

## Next session (not started)

- Item 140: the player DJ in ECLIPSE and HANMADANG, with lights that work through a mix. This is a design round with
  the user and director-1 first. The user never ruled the stadium NPC-only (corrected in the brief).
- Tool jobs slices 2 and 3 (g3.md).
- The MixPanelLayout split (mb2.md).

## Waiting on the user

- Uploads (`USER_REQUIRED_ACTIONS.md`): the 24 icons (re-rendered from the meshes), WorkShake and WorkPoint, pass
  and product ids.
- Their own play test of the DJ once g1-djfix lands (staff can DJ in Studio; a non-staff test player has no profile).

## Traps

- Never edit the 183 show-data-hashed files; never StyLua whole Kit.luau. The builders' own files must pass the gate;
  never touch the baseline by hand.
- A held suite runs through closures (clublife runs seoul_plan_check); during a hold, ask first.
- Killing runs with -9 is denied in this session; the whole-tree TERM stop (e3b3ceae2) is the way.
