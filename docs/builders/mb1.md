# mb1: monetization and player shifts (brief 61)

**Area:** brief 61 items 25 to 38 (`docs/prompts/61-monetization.md`): the store core and every Robux purchase, MOON
packs and gifts, VIP and Double MOON, the premium line and the VIP set, the MOON panel's STORE tab, server moments,
VIP booths first, photo mode extras, player shifts (the 6c2 port) and the role locks. Reports to m1 (the monetization
director), never to the user or director-1. Every helper runs on Sonnet. No test place: offline only.

**Files owned:**
- `studio/services/ServerScriptService/DalbitProfile/` and `studio/services/ReplicatedStorage/DalbitProfile/`: the
  profile, MOON and the shop, and the store (the one MarketplaceService owner).
- `Kit.Store` and `Kit.Profile` (not `Kit.Profile.Display`, which Build reads) in `studio/build/Kit.luau`; the items
  in `studio/build/Catalogue.luau` (not `Slots` or `PartSlots`, which `district_plan.py` parses). No constructor reads
  these, so they merge with their scripts.
- The MOON panel's tabs in `studio/player/client/Moon*.luau`, photo mode's extras in `studio/player`.
- The moment entries in `studio/sky` and `studio/club`, the VIP booth hold in `studio/npc`'s seat claims.
- Player shifts: `studio/services/ReplicatedStorage/DalbitWork`, `studio/services/ServerScriptService/DalbitWork`
  (new folders), the WORK and DECKS clients in `studio/player/client`, StaffBus seams in `studio/npc`.
- `studio/anim/out/premium`: SKY STEP, FLOAT, FIREWORK CHEERS (the user uploads them).

**Decisions (m1, on mb1's survey, brief 61 "m1's decisions on mb1's survey"):**
- Multipliers round each grant to the nearest whole, halves up.
- GIFT for Robux items and Gift MOON hides when either player's IsPaidItemTradingAllowed is false.
- Gift intents are saved in the buyer's profile before the prompt.
- Paid consumables are never refused after the charge, and an owed moment re-queues on rejoin.
- `Kit.Work` lives in `DalbitWork`'s own `WorkConfig`.
- The ECLIPSE and stadium player DJ is not built; the hall DJ's DECKS ports.

**Worktrees and branches** (session scratchpad `mb1/`):
- `wt` on `mb1-61` (integration);
- `core` on `mb1-core`;
- `parts` on `mb1-parts`;
- `photo` on `mb1-photo`;
- `work` on `mb1-work`;
- `anim` on `mb1-anim`.

**Live:** the store train on main (696ed198, synced to MOONLIGHT by Rojo, not Play-tested): the store core, packs and
gifts, VIP and Double MOON, the premium line and the VIP set, the STORE tab, moments, VIP booths, photo extras, the
worn effects and the mesh switch. Every Kit.Store id is nil until the user creates the passes and products, so every
Robux row shows unavailable.

**In flight:**
- player shifts on the shifts branch (the WORK panel and clocks, the jobs, the front roles, ECLIPSE bar orders and the
  guest floor, the hall and ECLIPSE decks with HYPE and CROSSFADE, flat pay, FIRST SHIFT, ranks CREW, SENIOR and LEAD,
  TEAM, the role locks and passes, the idle clock-out), the records branch `mb1-docs` (this file, DECISIONS, the README's
  sections 34 and 35), and `mb1-roles` fixes of the review findings (`reports/review-roles.md`: FIRST SHIFT on a failed
  load, TEAM's paid-at, the rank-up announcement, STAFF unlocking). None of it is merged to main yet.
- the premium animations are built in `studio/anim/out/premium` and wait for the user's upload and ids.

**On hold:**
- item 37 (the icon renders and the Play run), until a test place opens.

**Open items:**
- Item 37's Play list (the next section).
- mb2's GoalsWork attribute is not wired yet: `WorkGoal.attribute()` (`studio/player/client/WorkGoal.luau`) names the
  player attribute the ON SHIFT pill's goal line reads and nothing sets it.
- Every Kit.Store id is nil until the user's ids come back; the ids go into Kit.Store, and CatalogueMeshes is
  regenerated from `tools/meshes/ids.json`.
- SKY STEP, FLOAT and FIREWORK CHEERS need catalogue entries and DanceBeats entries (period 2, 4 beats, phase 0,
  not airborne) once their animation ids exist.
- The job supply for the front roles: NPC arrivals reach coat check, security and the bar only through ECLIPSE's extras
  while the crowd is under target (the guest floor covers the quiet nights); no NPC party is ever bound to a VIP booth,
  so SEAT VIP serves VIP-pass players' requests only.
- A hall HYPE has the cheer sound and the Hype attribute; the camera shake is ECLIPSE's.
- Files near the size limit: `HostDesk.luau` is over 1,000 lines (split outside mb1's brief); `ProfileRules` and
  `Profile.server` are not yet `--!strict`.

## Item 37 Play list
- Store: test purchases of each pass/pack/moment/premium item; gift to a scripted second participant (incl. leaving before receipt); Pass_* attributes; GIFT hidden by policy.
- Moments: drone show queue, confetti only in ECLIPSE, NEXT/FULL, everyone's banner, VIP free daily confetti.
- VIP booths: held only while empty and a VIP holder in the club; RESERVED prompt for others; NPC parties skip; nobody moved.
- Photo extras: filters/frames/stamp on the photographing client; dimmed with price without the pass; frame and stamp in the shot.
- Worn fx: lightstick beat pulse in ECLIPSE (UNBROKEN and HOLO), aurora drift, halo breathe; reduce motion holds them.
- Meshes (items 50-51): CreateMeshPartAsync with rbxassetid ids on server and client; CreateSurfaceAppearanceAsync map keys; MeshPart Size scaling; axes match item frame; liquid X-up and setFill; welds; fx tint on glow meshes; SurfaceAppearance survives Clone; failed create falls back with one warn; Displays re-show after ready; shop card mesh preview.
- Shifts: a shift in each role; clocks at main (43.8,150.65) and lower (46.65,164.2); idle clock-out; NPC leaves/returns; ECLIPSE deck (Hina steps aside, swaps pause, FULL in B2B); hall crossfade; HYPE shake in ECLIPSE.
