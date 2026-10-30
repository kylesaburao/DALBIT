# Brief 11: ECLIPSE life (phase 6e)

Club NPCs, camera shake and player dancing in ECLIPSE. The user's design came from an
interview on 2026-10-29 (the answers are below, with "(rec)" for the recommended option and
"against rec" where the user chose another). The user asked to expedite it with up to 5
subagents in parallel, ship-focused: "No extreme long duration playtests. Just focus on ship."

Read first: `docs/HANDOFF.md`, `docs/BUILDER.md`, `studio/Workspace.README.lua` (sections on
ECLIPSE: 6, 9, 13, 14, 17; open items 19), `docs/detail-notes/5c1.md` "What ECLIPSE is now".

## Scope

1. **Club NPCs.** 12 dancers plus Hina, the NPC DJ. They are always present (no arrival or
   departure). Each dancer dances in the dance pit for 2–4 minutes, then walks to a free seat
   and sits for 1–2 minutes, then goes back to dance, each time picking a new random duration
   in those ranges, so that about two thirds are dancing at any moment and they come and go one
   at a time.
   - **Seats:** any `Seat` in the ECLIPSE zone, the VIP ledge included (rec). A seat a player
     occupies is skipped.
   - **Looks** (the user: "use as many characters keeping them unique (no twins)"; men "mix and
     match clothing from the male character set, but replace the plad with other clothes like
     black shirt or sweaters"). Source: `/Users/kyle/Desktop/RoRapid-NPC-avatars/RoRapid-NPC-avatars.md`
     and the code in `/Users/kyle/Desktop/roblox` at commit `0c81f9115`
     (`place/ServerScriptService/Systems/Npc/NpcAvatar.luau`, `NpcAvatar/NpcLooks.luau`,
     `NpcAvatar/NpcRig.luau`; the restPose fix is required). Every item is Roblox-made.
     - Women: Seoyeon, Yui, Mei, Jiwoo, Aoi, Xinyi, Haeun, Jiayi as approved, except **Jiwoo
       without her Black Headphones** (rec; headphones are the DJ's mark).
     - Men (4 of 6): Minjun and Sota as approved; **Wei** with Knit Sweater - Black
       (9240757332) in place of the grey tee and flannel; **Dohyun** with Basic T-Shirt - Black
       (9118511264) in place of the flannel and **no headphones** (rec). Haruto and Haoran are
       not used. (Haoran's planned grey-sweater look is therefore not built.)
     - **Hina** is the DJ only, unchanged, the only character with headphones.
     - Every changed look (Jiwoo, Wei, Dohyun) is judged visually by a Sonnet subagent against
       the catalogue pictures (the user's standing rule for NPC clothing).
   - **Physics:** solid (against rec of pass-through) but they hold their ground (rec): players
     cannot shove them; a dancer someone walks into shuffles aside a little; a walking NPC that
     is blocked for a few seconds picks another seat or spot.
   - **No name tags** (rec).
   - **Walk, idle and sit:** Roblox's default animations, after a load test in Studio (rec);
     keyframed fallbacks only if they fail to load.
   - Pathfinding agent radius ≤ 5 (DECISIONS G1). NPCs live outside
     `Workspace.Dalbit.Building` so the building's snapshot is unchanged.
2. **Hina, the DJ.** At the club's DJ console from this phase (rec). Three keyframed loops
   (decks with a head nod, a headphone press, a hands-up) rotated, plus occasional crowd
   reactions (a point, a wave) (the user's "loops + reacts", against rec of 3 loops only). The
   hands-up also plays on the club's drop signal. DJ control by players, and Hina yielding the
   decks to them, come in a later phase.
3. **Dances.** 8 keyframed moves, a club mix (rec): 3 easy grooves (bounce, two-step, sway with
   arms), 3 energetic (fist pump, shuffle, jump), 2 showy (spin, hands-up wave). NPCs and the
   player picker share the 8 (rec); each NPC favours a few of the easy ones so they don't move
   in unison. **Free tempo** (against rec of locking to the beat).
4. **Animation assets.** A new exception to the built-in-only rule (the user, against rec): the
   dances and Hina's loops are uploaded animations. Claude constructs them; the user uploads them
   (the user: "You construct the animations and provide them as assets for me to upload"). One
   `.rbxmx` file per animation (a KeyframeSequence for R15), 13 in all: 8 dances, Hina's 3
   loops and 2 reactions. The user publishes each from the account or group that owns DALBIT
   (Roblox only plays animations the place's owner owns or was granted) and gives back the ids,
   which go into Kit.
5. **Player dancing (ECLIPSE only, against rec of anywhere).** While the player is inside the
   club, a dance button shows; it opens a move picker (the 8 dances) and a speed slider from
   0.5× to 2× (default 1×, steps of 0.1), plus the camera-shake on/off switch (rec; it moves to
   phase 6's settings later). Moving or jumping stops the dance.
6. **Camera shake.** Inside ECLIPSE only, not the vestibule (rec): gentle across the club,
   strongest in the dance pit. A small pulse on each bass beat, swelling with the music's level,
   and a bigger jolt on each drop (rec), from the club signal ClubRig already computes. It
   starts subtle, and the user tunes it live in Play (rec); the values live in Kit. It applies
   while seated too, at the club-wide strength.

Not in scope: player DJ control, Hina yielding, NPC arrival/departure, thinning NPCs as players
arrive (phase 6a), beat-locked dancing, playlists (5d).

## Schedule and the place

The user's placement: right after phase 5s, alongside 5c2, "code first, slot in" (rec): the code,
keyframes and looks are written in a git worktree (branch `6e-eclipse-life`) while another
builder may hold the place; this phase takes the place between holds for its build, the load
test, the user's uploads and the Play tuning. Every place change still needs the user's yes
(BUILDER.md). Play checks are short and bounded: no long playtests.

## Architecture (the integrator's decisions)

- **Runtime code is not building geometry**, so it doesn't go through `Build.building`. Rojo maps
  new files directly (no rebuild, the Building snapshot unchanged):
  - `ServerScriptService.DalbitClub` (Folder): `ClubLife` (Script, server): reads `Kit` and `Plan`
    from `ServerStorage.DalbitBuild`, publishes the client values (below), spawns and runs the
    NPCs; `ClubLooks` (ModuleScript): the 13 looks and the HumanoidDescription and restPose code.
  - `StarterPlayer.StarterPlayerScripts.DalbitClub` (Folder): `ClubShake` (LocalScript) and
    `DanceHud` (LocalScript).
- **Values:** every tunable value lives in `Kit.ClubLife` with its reason beside it (README §17's
  rule): animation ids, timings, physics, shake amplitudes, slider range. Geometry comes from
  `Plan` (the club box, the dance pit, the DJ console), never typed.
- **Client values:** at start `ClubLife` creates `ReplicatedStorage.ClubLife` (a Configuration)
  and sets one attribute per entry of `Kit.ClubLife.Client` (same names), plus the derived
  geometry in world space: `ClubMin`, `ClubMax` (Vector3, the club box without the vestibule),
  `PitCenter` (Vector3, the pit floor's centre), `PitRadii` (Vector2, the pit oval's x and z
  semi-axes), and one attribute per animation id (`Anim_<Name>`). Clients wait for it.
- **The club signal** (owner: ClubRig): each frame ClubRig sets client-local (never replicated)
  attributes on its Rig model: `Swell` (0..1, the swell's lift over HALO_LEVEL_LO..HI), `Beat`
  (0..1, a bass-pulse envelope: jumps to 1 on a low-band onset and decays), `Burst` (boolean, the
  club-wide burst signal) and `Drop` (integer, +1 on each drop). Consumers find the Rig as the Model named `Rig`
  holding the ClubRig script under `Workspace.Dalbit.Building` (its folder path is set by
  `Build.zone` in `studio/build/Build.luau`; it streams in Atomic: wait for it and handle it
  streaming out).
- **NPC animation is played on the server** (it replicates in sync). The one exception is Hina's
  drop hands-up, which ClubShake plays locally on each client from `Drop` (clients can play a
  local track on a server NPC's Animator).
- NPCs live in `Workspace.DalbitCrowd` (a Folder `ClubLife` creates).
- World mapping: plan x → world +X, plan y → world −Z, plan z → world +Y.

## Workstreams (parallel, one writer per file)

| Stream | Writes | Delivers |
|---|---|---|
| anim | `studio/anim/` (generator, pose data, `out/*.rbxmx`) | 13 KeyframeSequence files, upload steps |
| looks | `studio/club/ClubLooks.luau` | the 13 looks, describe + restPose |
| crowd | `studio/club/ClubLife.server.luau` | NPC spawn, dance/sit cycle, Hina, the client-value publisher |
| shake | `studio/club/client/ClubShake.client.luau`, the ClubRig signal edit | camera shake, Hina's drop hands-up |
| hud | `studio/club/client/DanceHud.client.luau` | dance button, picker, slider, shake toggle |

Each stream returns its `Kit.ClubLife` entries (names, values, reasons) as a block in its report;
the integrator alone edits `Kit.luau`, `default.project.json`, the README and the docs.

## Gates (bounded)

- `luau-analyze` clean on the new files (or explained).
- The 13 `.rbxmx` files import into Studio and play on an R15 rig.
- In one short Play: 13 NPCs spawn in their looks; dancers cycle between the pit and seats; no NPC
  stuck for long; Hina at the decks; the HUD shows only inside the club, plays each move at
  0.5×, 1× and 2×, and stops on moving; the shake pulses inside the club, is strongest in the
  pit, is absent outside, and its switch turns it off. Console free of errors from these scripts.
- The Building snapshot is unchanged (count and checksum, computed in Studio).
