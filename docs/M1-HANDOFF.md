# Gameplay director handoff (brief 61; live state 2026-11-11, wrap-up)

The session "gameplay" directs player gameplay and the DJ (brief 61, `docs/prompts/61-monetization.md`, items 1 to
140) beside director-1 (session k-bbq-roblox-5c, socket uds:/tmp/cc-socks/31275.sock), who owns serves, checkout moves,
MOONLIGHT turns, show-data regenerations and the Rust tooling (b4). The user's stop line (item 139): finish in-flight
work, then stop; start nothing new.

## Builders

- **g1** (`docs/builders/mb1.md`): stopped after landing the DJ fixes 258fcf72e and the wide MOON panel 7391c25f8;
  its open items are in mb1.md.
- **g2** (`docs/builders/mb2.md`): restarted fresh for item 141 only (the user's published-game report: the DJ panel
  layout is broken, the buttons do nothing, the panel flickers, and the decks are heard only through HEADPHONE). A Fable
  reviewer, dj-review, is reviewing the DJ code, sending causes to g2 and writing docs/reviews/61-dj-review.md
  (uncommitted; I commit it).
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

## Live work (items 143 to 148)

- **Bug-fix loop (item 143):** bug-review (Opus, read-only) sends confirmed bugs to g2; g2 fixes with failing-first
  tests and lands by hand per BUILDER.md 3a. Log: docs/reviews/61-bug-loop.md (uncommitted until the loop ends).
  Areas: the DJ, then the MOON panel and DalbitWork, then tool jobs slice 1.
- **Venue DJ (items 140, 144, 146 to 148):** prep in docs/detail-notes/61/venue-dj-prep.md; the design round is done.
  HANMADANG first, starting from main after director-1's towerfix2 regeneration and its MOONLIGHT turn (director-1
  messages when). Then ECLIPSE. Build per prep section 7. The stadium NPC hold stays runtime-only; anything touching
  SeoulShowPlan or numerics inputs goes to director-1 first.
- **Smog (DECISIONS gd-1):** done; Kit 1032e2843 and MOONLIGHT's saved Lighting.Atmosphere.
- Still open after the loop: tool jobs slices 2 and 3 (g3.md), the MixPanelLayout split (mb2.md), and the 667 x 375
  DJ panel under the rail (a design call).

## Waiting on the user

- Uploads (`USER_REQUIRED_ACTIONS.md`): the 24 icons (re-rendered from the meshes), WorkShake and WorkPoint, pass
  and product ids.
- Their own play test of the DJ once g1-djfix lands (staff can DJ in Studio; a non-staff test player has no profile).

## Traps

- Never edit the 183 show-data-hashed files; never StyLua whole Kit.luau. The builders' own files must pass the gate;
  never touch the baseline by hand.
- A held suite runs through closures (clublife runs seoul_plan_check); during a hold, ask first.
- Killing runs with -9 is denied in this session; the whole-tree TERM stop (e3b3ceae2) is the way.
