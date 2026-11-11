# Gameplay director handoff (brief 61; live state 2026-11-11)

The session "gameplay" directs player gameplay and the DJ (brief 61, `docs/prompts/61-monetization.md`, items 1 to 95)
beside director-1 (session k-bbq-roblox-5c, socket uds:/tmp/cc-socks/31275.sock), who owns every rojo serve, the main
auto-pull, MOONLIGHT build turns, checkout moves and show-data regenerations. Through director-1 only: SeoulPlan or
show-data regenerations, ranges where a folder vanishes, default.project.json, MOONLIGHT turns, test-place moves. Docs- and
code-only merges go straight to main. No status pings.

## Places

- TestPlace (34874, placeId 135283198056591): g1's, at 0c4653066.
- TestPlace4 (34876, placeId 132261704591630): g2's, at 1852fb6de.
- TestPlace2: back with director-1. Studio's Assistant MCP permissions there (and per game): Connect to the internet on,
  allow list `127.0.0.1:8791` (host and port; `ops/studio-mcp.md`). They don't reach Play's Server datamodel, so the
  band-logger relay runs as an ordinary Script, deleted after, unsaved; the user's yes is per run (current yes: the three
  candidate tracks in TestPlace4).

## Builders (background `builder` subagents of this session; restart from the area files if the session is new)

- **g1** (area file `docs/builders/mb1.md`): store, MOON, shifts, DalbitWork, DalbitProfile, now also studio/sound's
  Playlists.hand/release, Handed_, MusicSync, staff verbs, RoomAt for the DJ. In flight: g1-playfix (confetti ECLIPSE
  detection, cook-offer stall, NPC ticket payload, grillStaff, GrillFor take). Then: ask director-1 to move TestPlace and
  TestPlace4, one fresh playtest for item 37's not-run items (other roles, ranks, TEAM, coat rail) and THE LINE/TABLESIDE
  re-run (FRY/FLIP, full staff visit, rush off), plus a top-of-screen capture of the TopStack pills (2fdb32550) for the
  user. Then the DJ seams in DalbitWork (DeckHooks seat/unseat Outcome/job/active/may/claimHall/line/remove, Forfeit).
- **g2** (area file `docs/builders/mb2.md`): retention, THE LINE, TABLESIDE (live), DalbitMix (the DJ build). In flight:
  the DalbitMix contract candidate (branch g2-contract); two playtests in TestPlace4, one at a time: the band log of three
  MusicDj candidates (Terrace After Dark 105297737079379, Midnight Smoke & Rhodes 133761858829355, Velvet Current
  140205537956288) and the key-lock retest in real key-lock mode (speed s, pitch 1/s, make-up gain). Then: MixJudge,
  MixBeat, MixLine, MixDecks, Mix.server, MixAudio. The client panel waits for cdj-designer's boards.

## Design agents running (Opus, background; their final reports come to this session)

- **cdj-designer** (item 94): Pioneer and Serato design language for the DJ panel and the hall booth gear, 2100 Seoul;
  research, redesigned boards in scratchpad `djui2/project/`, booth proposal `cdj-booth.md`, own judge loop to A-.
  Then: publish to the DJ canvas https://claude.ai/artifact/QMFyyPeTZzkTCGR9cTu6dx, ask the user its questions (hot cue
  pads), send g2 the boards; the booth gear is a Build change at a MOONLIGHT turn through director-1.
- **moon-designer** (item 83): the wide MOON panel with 3D previews, boards in scratchpad `moonui/project/`, own judge
  loop; fed by ui-research (`roblox-panels-research.md`). Then: publish a new canvas, ask the user, g1 builds (ui-loop
  stages 3 and 4).
- **mech-designer** (item 88): tool-based job gameplay (knife on meat, tray for drinks), proposal `mech-design.md`, own
  judge loop; fed by mech-research (`mech-research.md`). Then: the user's questions (host leads parties? two tickets per
  tray? all back-bar items as world targets?), then g1/g2 rework.
(Scratchpad: /private/tmp/claude-501/-Users-kyle-Documents-MOONLIGHT-k-bbq-roblox/ed802cba-6335-40cb-913d-9a71ff2abf39/scratchpad/.)

## Settled this session (brief 61 items 59 to 95)

The player DJ: hall first, full CDJ set, SYNC tempo only with key lock, 3-song turns, DJ line, majority SKIP DJ vote, back
to back (anyone; pay with the DJ unlock), a good blend pays a JOB, a completed turn pays SHIFT, ratings DJ only,
HEADPHONE, RGB waveform colours (palette exception, DJ waveforms only), phone tabs under 500 tall or 700 wide, fine tempo
buttons on touch. Spec `docs/detail-notes/61/dj-workflow.md`, approved boards `docs/detail-notes/61/dj-ui/`. MusicDj is
replaced (item 95): its Kit.Sound change stays on a branch; director-1 folds it into b2's show-data regeneration if ready
in time, else after the tower deploy; never merge it ourselves. 18+ design for adults (item 76). THE LINE decisions 74,
75. ON SHIFT pill goal for the current role on a second line, PERFECT DISHES counter only, TopStack (84 to 87). The UI
loop is `docs/ops/ui-loop.md`.

## Waiting on the user

- Uploads (`USER_REQUIRED_ACTIONS.md` "Ready now"), now with the 24 icons in `uploads/icons-61/`.
- Picking the MusicDj replacement once the three are measured.
- The designers' questions as their loops finish.

## Traps

- `Catalogue.Slots` stays one statement; never StyLua whole Catalogue.luau or Kit.luau.
- Never edit the 183 show-data-hashed files (`numerics_manifest.json`); a file in `studio/club/client/Show/` is hashed too.
- Show renders in Preview once per finished job; one upload request per job.
