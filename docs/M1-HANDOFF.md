# Gameplay director handoff (brief 61; live state 2026-11-11, wrap-up)

The session "gameplay" directs player gameplay and the DJ (brief 61, `docs/prompts/61-monetization.md`, items 1 to
140) beside director-1 (session k-bbq-roblox-5c, socket uds:/tmp/cc-socks/31275.sock), who owns serves, checkout moves,
MOONLIGHT turns, show-data regenerations and the Rust tooling (b4). The user's stop line (item 139): finish in-flight
work, then stop; start nothing new.

## Builders

- **g1** (`docs/builders/mb1.md`): stopped after landing the DJ fixes 258fcf72e and the wide MOON panel 7391c25f8;
  its open items are in mb1.md.
- **g2** (`docs/builders/mb2.md`, ref "g2 [cc4419]"): a fresh g2 since cb356a2e1. Its verification Play batch passed (the DJ
  works in Play). Order: item 155 (nothing over the open DJ panel, ON THE DECKS removed, one-row shift pill), 156 (jog
  marks), BC-LIGHTS and BC-MOON (in flight), 153.1 hall presence, 159 (the DJ LINE disc and panel), BC-DJ (starting with
  the MixPanelLayout split; 158: the phone panel follows the board, rail shows only DECKS while open), BC-CARDS where
  159 leaves them, 160 (tertiary buttons full Led), 151.2/3 rail, 154, the rest of 153, 150 follow-ups, Lows.
- **board-check** (Opus, read-only; item 157 and ui-loop's "boards are the spec"): round 1 from code is done
  (docs/reviews/61-board-check.md, a5ea9cd60). It stopped; resume it by SendMessage when g2 lands a screen's BC fixes,
  for rounds 2 and 3 from Play captures. Then the captures go to the user.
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

- **Bug-fix loop (item 143): done.** All three areas closed with no High or Medium bugs left; the log is
  docs/reviews/61-bug-loop.md (ba6d6425e). Its Lows and open points are in mb2.md's queue.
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
