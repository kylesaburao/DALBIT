# Pass 05: Celebrity visits

Reviewed by scope(s): 5.
Findings: Medium 1, Low 13 (total 14).

## Summary

| ID | Severity | Angle | Confidence | Title |
|---|---|---|---|---|
| F5-01 | Medium | Correctness | Confirmed | A visit waiting for a table never expires: it holds a visit slot and keeps the house thinned for as long as no table fits |
| F5-02 | Low | Trust and security | Confirmed | Every Celeb.hold rebuilds the card on the server and its living rig on every client, with no same-card check or throttle; the album's Hold request reaches it at any rate |
| F5-03 | Low | State lifetime and leaks | Confirmed | The prompt-press table keeps every player who ever pressed a star prompt, after they leave |
| F5-04 | Low | Correctness | Confirmed | An act already leaving on its own still lights its chip, and the next press on it answers SENT HOME instead of starting a new visit |
| F5-05 | Low | UX and HUD | Confirmed | TOAST shows to every player in reach, but a press from anyone not seated at the star's table or the next does nothing, with no answer |
| F5-06 | Low | Design | Confirmed | The session card attribute Card_<star> is written and replicated but read by nothing, and disagrees with the album after a rejoin |
| F5-07 | Low | Correctness | Confirmed | A rail member whose walk failed keeps its rail spot for the whole set and is sent back again later |
| F5-08 | Low | Brittleness | Confirmed | The runtime's chip lookup takes a nil key for RANDOM and a group member's id as a solo visit |
| F5-09 | Low | Error handling and observability | Confirmed | One pcall round the whole pass: a throw in the meetings skips the chef, the guest sets and the prompts for every visit, every second |
| F5-10 | Low | Concurrency and yielding | Confirmed | WaitForChild with no timeout in the hold script and the portrait build |
| F5-11 | Low | Design | Confirmed | Project-rule breaks in the celeb modules not already listed: two more non-strict modules, phase, role and result literals |
| F5-12 | Low | UX and HUD | Likely | The star prompts' keys clash with other prompts' keys, against Kit's "never fight" claim |
| F5-13 | Low | State lifetime and leaks | Likely | A star's prompts stay on while its body rides the lift out after its visit is forgotten |
| F5-14 | Low | Efficiency | Likely | Every held card in the server builds a full star rig on every client, however far away |

## Findings

### F5-01  A visit waiting for a table never expires: it holds a visit slot and keeps the house thinned for as long as no table fits
- Severity: Medium
- Angle: Correctness
- Confidence: Confirmed
- Where:
  - studio/services/ServerScriptService/DalbitCeleb/CelebRuntime.luau:101-109 (`R.waiting`), :122-161 (`start`: no deadline recorded), :373-396 (`schedule`)
  - studio/services/ServerScriptService/DalbitCeleb/CelebRules.luau:220-236 (`holdsSlot`/`canStart` count a visit with no handle)
  - consumers: studio/npc/Population.luau:178-189 (retries every RetryGap, never drops one); studio/npc/LifeController.luau:193-197 (the waiting sizes count as `incoming`)
- Scenario: a visit starts (a STAFF press or the night's draw) and no table fits it. The whole UNBROKEN needs a lower private-room pair or a terrace grill seating at least PartyMax; a star needs a Lower.Rooms or Portal.Terrace table. Players book those rooms at the desk and hold them while seated. The visit then waits with no limit:
  - It takes one of the 3 Overlap slots. Three such visits answer every press with ALL VISIT SLOTS IN USE and silently skip later nights' visits.
  - Its whole size (up to 12) counts as `incoming` on every Life pass, so the leavers keep the house up to 12 NPC guests emptier.
  - Nothing ever drops it. The STAFF row shows WAITING FOR A TABLE, but nobody watches a night's quiet visit.
- Evidence:
  ```
  -- CelebRules.luau:224-225
  local h = p.handle
  return not (h ~= nil and h.leaving ~= nil and h.leaving())
  -- Population.luau:187
  state.nextStar = now + cfg.RetryGap
  ```
- Fix direction: stamp a visit's start time and drop it (R.gone, warned) after a Kit.Celeb wait limit. Optionally stop counting its size in `incoming` after a shorter grace period.
- Related: docs/reviews/bug-triage-2026-10-31.md §8 ("a started visit waits silently"; the ruling only added the panel reason); brief 23 item 15; DIRECTOR-HANDOFF HEXA run.
- Verification: CONFIRMED by an independent re-read. Overlap: the silent wait itself is known and was ruled on (bug-triage-2026-10-31 §8: panel reason added, Overlap raised to 3, no expiry); the new part is the hidden cost (a slot held and up to 12 counted as incoming every pass). R.sendHome removes a waiting visit, but the panel press is swallowed (staff-panel review item 1); /visit in chat works.

### F5-02  Every Celeb.hold rebuilds the card on the server and its living rig on every client, with no same-card check or throttle; the album's Hold request reaches it at any rate
- Severity: Low (lowered by the handoff triage: its rate-limit half is F3-02's defect; was Medium)
- Angle: Trust and security
- Confidence: Confirmed (the path); Likely (the per-client cost)
- Where:
  - studio/services/ServerScriptService/DalbitCeleb/CelebHeld.luau:44-53 (`put`); CelebRuntime.luau:238-250 (`R.hold`)
  - per-client cost: studio/services/ReplicatedStorage/DalbitCeleb/HeldCards.client.luau:117-134; LivingView.luau:201-224
  - entry point: studio/services/ServerScriptService/DalbitProfile/Profile.server.luau:547-552, 570-571 (handoff)
- Scenario: a player with one album card sends ("Hold", A) and ("Hold", nil), or A and B, alternately. Profile throttles only an identical repeat, so every one reaches Celeb.hold. Each call destroys and rebuilds the card (a Part, 2 SurfaceGuis and about 50 GUI objects), which replicates to everyone. Every client then rebuilds its living view: a full clone of the star's rig plus a LoadAnimation. An honest re-hold of the same card does the same work for nothing.
- Evidence:
  ```
  -- CelebHeld.luau:44-46
  function H.put(character, item: string, kind: string)
  	empty(character)
  	local card = deps.card(item)
  -- Profile.server.luau:548
  if ask == s.lastAsk and clock - s.lastRequest < C.RequestGap then
  ```
- Fix direction: return early in `put` when our card of the same item and kind is already held. Add a per-player minimum gap on Celeb.hold or in Profile's handler, whatever the arguments.
- Related: handoff to 3m.
- Triage: The 'Hold request reaches it at any rate' half is F3-02's repeat-only throttle (Profile.server.luau:547-551) and is counted there; this finding keeps CelebHeld.put's missing same-card check.
- Triage: Pass 15 notes F3-02 and this finding are one exploit path seen from both ends (Profile's unlimited Request passes Hold to Celeb.hold); the fixes differ, so both stand.

### F5-03  The prompt-press table keeps every player who ever pressed a star prompt, after they leave
- Severity: Low
- Angle: State lifetime and leaks
- Confidence: Confirmed
- Where: CelebRuntime.luau:94, :420-421 (nothing in Celeb or the runtime handles PlayerRemoving)
- Scenario: each presser gets a `pressed[player]` entry keyed strongly by the Player and never removed. It grows with the number of players over uptime and retains destroyed Players.
- Evidence:
  ```
  -- CelebRuntime.luau:94
  local pressed = {} -- player -> starId -> the time of their last press on that star
  -- :420-421
  local mine = pressed[player] or {}
  pressed[player] = mine
  ```
- Fix direction: forget the player on PlayerRemoving (Celeb.luau connects it and calls a runtime `forget`), or prune entries older than Gap.
- Related: none

### F5-04  An act already leaving on its own still lights its chip, and the next press on it answers SENT HOME instead of starting a new visit
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed
- Where: CelebRules.luau:241-243 (`press`), :220-226; CelebRuntime.luau:447-455 (`visiting`), :211-222
- Scenario: SEOAH's party walks out on its own (Leave, `home` false). Its slot is already free, but `visiting()` still lists her, so her row stays ON STAGE. A press for a new visit returns SENT HOME and starts nothing; a second press starts it. The header promises this only for a visit that was sent home.
- Evidence:
  ```
  -- CelebRules.luau:241-243
  for _, p in active do
  	if p.act == act and p.home ~= true then
  		return { action = ACTION.Home, party = p }
  ```
- Fix direction: treat a visit whose handle reports leaving() as sent home, in both `press` and `visiting()` (the same predicate as holdsSlot).
- Related: DIRECTOR-HANDOFF HEXA run note; brief 23 item 15. A different refusal from the known "Full".

### F5-05  TOAST shows to every player in reach, but a press from anyone not seated at the star's table or the next does nothing, with no answer
- Severity: Low
- Angle: UX and HUD
- Confidence: Confirmed
- Where: CelebPrompts.luau:45, :85; CelebRuntime.luau:426-429; Celeb.luau:271-277 (the result is dropped)
- Scenario: TOAST reaches two tables and an aisle and is enabled for everyone while the party is seated. A player in the aisle, or two tables away, holds it and nothing happens ("Refused", discarded). "Soon" and "Gone" are silent too.
- Evidence:
  ```
  -- CelebPrompts.luau:85
  local on = opts.open ~= false and (action ~= "Toast" or opts.seated == true)
  -- CelebRuntime.luau:427-428
  if not (v.handle.seated() and table.find(v.handle.playersNear(), player)) then
  	return "Refused"
  ```
- Fix direction: show TOAST only to eligible players (a client-side seat check or a per-player PromptOff), or toast a short refusal line.
- Related: none

### F5-06  The session card attribute Card_<star> is written and replicated but read by nothing, and disagrees with the album after a rejoin
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: CelebRuntime.luau:227-236; Kit.luau:12734. No reader outside the tests, and the `restore` option has no caller.
- Scenario: the attribute replicates to everyone, but only the once-per-session CardGranted rule uses it. After a rejoin the album has the card and the attribute doesn't: two records of one fact.
- Evidence:
  ```
  -- CelebRuntime.luau:229-231
  local name = cfg.CardPrefix .. starId
  local had = player:GetAttribute(name) == true
  player:SetAttribute(name, true)
  ```
- Fix direction: keep the once-per-session flag server-side per player (cleared on leave, which also fixes F5-03), and retire the attribute and the restore path, or document both as unread.
- Related: 6b2 interfaces 9; F5-03

### F5-07  A rail member whose walk failed keeps its rail spot for the whole set and is sent back again later
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed
- Where: CelebRuntime.luau:648-655, :660-662, :645-647, :177-184
- Scenario: a member's walk to rail spot 2 fails. The member is sent back and marked Done, but `r.spot` stays, so spot 2 counts as used for the whole set. It is also sent back again when its party stops staying and again in `railBack`.
- Evidence:
  ```
  -- CelebRuntime.luau:652-654
  elseif there == false then
  	w.handle.back(id)
  	r.phase = "Done"
  -- :660-661
  if s.rail[id] and r.spot then
  	used[r.spot] = true
  ```
- Fix direction: clear `r.spot` when the walk fails.
- Related: none

### F5-08  The runtime's chip lookup takes a nil key for RANDOM and a group member's id as a solo visit
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed (latent: Sky checks the key against VisitKeys today)
- Where: CelebRuntime.luau:163-173, :211-216
- Scenario:
  - `visit(nil)` matches the RANDOM chip (`chip.star == nil`) and starts a random visit.
  - `visit("unbroken_ira")` falls through to `cfg.Stars[key]` and starts IRA alone even while the whole group, IRA included, is in: two bodies of one star.
- Evidence:
  ```
  -- CelebRuntime.luau:165
  if (key == cfg.Random and not chip.star and not chip.group) or chip.star == key or chip.group == key then
  -- :169-170
  if cfg.Stars[key] then
  	return { star = key }
  ```
- Fix direction: reject non-strings, match RANDOM only by key, and map a member's id to its group's chip or answer Unknown.
- Related: none

### F5-09  One pcall round the whole pass: a throw in the meetings skips the chef, the guest sets and the prompts for every visit, every second
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed (the structure); Speculative (which call throws)
- Where: CelebPass.server.luau:70-79; CelebRuntime.luau:757-763
- Scenario: one bad visit handle in `meetings()` skips chefs, sets, offer and the State publish for all visits. The same warning repeats every Tick for as long as it lasts.
- Evidence:
  ```
  -- CelebPass.server.luau:71-74
  local ok, err = pcall(function()
  	Celeb.step(night())
  	publish()
  end)
  ```
- Fix direction: guard each stage, and each visit within it, on its own; warn once per distinct error.
- Related: none

### F5-10  WaitForChild with no timeout in the hold script and the portrait build
- Severity: Low
- Angle: Concurrency and yielding
- Confidence: Confirmed
- Where: CardHold.client.luau:52-53; CelebPortraits.luau:91-92
- Scenario:
  - A character replaced or removed before its Humanoid or Animator appears leaves CardHold's thread parked forever, holding the old character.
  - With no DalbitNpcs, the portraits wait forever, and the only signal is the engine's yield warning.
- Evidence:
  ```
  -- CardHold.client.luau:52-53
  local humanoid = character:WaitForChild(CelebNames.Class.Humanoid)
  local animator = humanoid:WaitForChild(CelebNames.Class.Animator)
  -- CelebPortraits.luau:91
  local npcs = ServerScriptService:WaitForChild(L.looks.folder)
  ```
- Fix direction: pass timeouts and return (warned) on nil.
- Related: none

### F5-11  Project-rule breaks in the celeb modules not already listed: two more non-strict modules, phase, role and result literals
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where:
  - no `--!strict`: CelebHeld.luau:1, CelebLookData.luau:1
  - literals: CelebRuntime.luau:131 (roles and posts), :263, :502-504, :545-608, :694-741 (phases), :417-444 (results and actions), :648-656 (rail phases); CelebRules.luau:455 (`role = "Star"` beside the STAR constant at :87)
  - `cfg: any`: CelebCard.luau:29; CelebGrip.luau:107, :112, :128
- Scenario: maintainability. A phase-name typo silently stalls the state machine.
- Evidence:
  ```
  -- CelebRuntime.luau:131
  m.post = if m.role == "Photographer" then "Photo" else "Lobby"
  -- CelebRules.luau:455
  table.insert(members, { role = "Star", star = id, look = look, guard = false })
  ```
- Fix direction: a frozen names table per module, and `--!strict` on CelebHeld and CelebLookData when next touched.
- Related: known, not repeated: CelebRules and CelebRuntime not strict (b1.md); CelebPrompts' strict, `:: any` and literals (2026-11-01-hud-club-lifts-npc.md L7).

### F5-12  The star prompts' keys clash with other prompts' keys, against Kit's "never fight" claim
- Severity: Low
- Angle: UX and HUD
- Confidence: Likely (depends on ProximityPrompt Exclusivity: OnePerButton versus AlwaysShow)
- Where: studio/build/Kit.luau:12754-12757, applied at CelebPrompts.luau:42-43. It clashes with Kit.luau:13253-13254 (TABLE FOR N: F/ButtonY), Kit.luau:7233 (lift calls: ButtonX/ButtonY) and the seats' default ButtonX.
- Scenario:
  - At the host desk a star waves while a group sees TABLE FOR N on F, and WAVE is also F: one press takes the table and waves.
  - On a gamepad, WAVE (X) and PHOTO (Y) share buttons with the lift calls in the main lobby, DESK, and the Sit prompts round a seated star's table. With OnePerButton only one of each pair shows.
- Evidence:
  ```
  -- Kit.luau:12754-12755
  Wave = { text = "WAVE", key = "F", pad = "ButtonX", anim = "StarWave" },
  Photo = { text = "PHOTO", key = "V", pad = "ButtonY", anim = "PhotoPose" },
  -- Kit.luau:13253-13254
  TableKey = "F",             -- an Enum.KeyCode name: the desk's DESK prompt keeps the default E
  TableGamepad = "ButtonY",   -- an Enum.KeyCode name: the gamepad's, beside ButtonX's DESK
  ```
- Fix direction: move WAVE off F and choose gamepad buttons no house prompt uses (or adjust Exclusivity); fix the comment at Kit.luau:12745-12747.
- Related: DIRECTOR-HANDOFF parked gamepad items.

### F5-13  A star's prompts stay on while its body rides the lift out after its visit is forgotten
- Severity: Low
- Angle: State lifetime and leaks
- Confidence: Likely
- Where: CelebRuntime.luau:266-274 (`gone`), :484-499 (`offer` only walks listed visits); house side: studio/npc/LifePartyStep.luau:94-95, studio/npc/LifeParties.luau:280-284 (a boarding party's members are kept)
- Scenario: a star leaving on its own keeps open prompts. Its party goes Gone while boarding, and `R.gone` drops the visit while the body rides on. `offer` never visits that star again, so WAVE, PHOTO and AUTOGRAPH stay enabled in the car and lobby until despawn, and a press answers "Gone" silently.
- Evidence:
  ```
  -- CelebRuntime.luau:271-273
  local i = table.find(visits, v)
  if i then
  	table.remove(visits, i)
  -- LifePartyStep.luau:94-95
  if p.state == State.Gone then
  	removeParty(p, p.boarding)
  ```
- Fix direction: in `R.gone`, offer the stars' models with open false before forgetting the visit (or close prompts once the party is leaving).
- Related: none

### F5-14  Every held card in the server builds a full star rig on every client, however far away
- Severity: Low
- Angle: Efficiency
- Confidence: Likely
- Where: HeldCards.client.luau:129-134; LivingView.luau:201-224; CelebCard.luau:45-54 (no SurfaceGui MaxDistance)
- Scenario: after an UNBROKEN visit most players hold a card. Every client clones a catalogue rig with an Animator and a loaded track for each held card anywhere in the server. Radius 40 and cap 4 only decide which ones move. With 20 holders that is 20 rigs and 40 card SurfaceGuis per client, drawn at any distance.
- Evidence:
  ```
  -- HeldCards.client.luau:129-132
  held[character] = {
  	card = card,
  	starId = starId,
  	handle = living.mount(front, starId, { side = CelebNames.Face.Front }),
  ```
- Fix direction: mount the living view only inside the radius (LivingSchedule already chooses every `gap`), and set a MaxDistance on the SurfaceGuis.
- Related: none

## Coverage

### Scope 5


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/services/ServerScriptService/DalbitCeleb/Celeb.luau | 296 | full | adapters (toast, held, kitchen, guest set, prompts), attach |
| studio/services/ServerScriptService/DalbitCeleb/CelebCard.luau | 59 | full | |
| studio/services/ServerScriptService/DalbitCeleb/CelebGrip.luau | 177 | full | pure maths; read for intent, not re-derived numerically |
| studio/services/ServerScriptService/DalbitCeleb/CelebHeld.luau | 85 | full | also used by DalbitBars (Bars.server.luau:44) |
| studio/services/ServerScriptService/DalbitCeleb/CelebLookData.luau | 639 | skimmed | look data (catalogue ids, skins, garments); header, helpers and structure read, the per-look tables skimmed |
| studio/services/ServerScriptService/DalbitCeleb/CelebPass.server.luau | 80 | full | and CelebPass.meta.json (RunContext Legacy, Disabled false: runs in ServerScriptService) |
| studio/services/ServerScriptService/DalbitCeleb/CelebPortraits.luau | 122 | full | |
| studio/services/ServerScriptService/DalbitCeleb/CelebPrompts.luau | 95 | full | |
| studio/services/ServerScriptService/DalbitCeleb/CelebRules.luau | 574 | full | |
| studio/services/ServerScriptService/DalbitCeleb/CelebRuntime.luau | 768 | full | |
| studio/services/ReplicatedStorage/DalbitCeleb/CardHold.client.luau | 97 | full | and CardHold.meta.json (RunContext Client) |
| studio/services/ReplicatedStorage/DalbitCeleb/CelebCardFaces.luau | 520 | skimmed | card design data: header, node helpers, screenOf, faces, backType, texts read; motif builders skimmed |
| studio/services/ReplicatedStorage/DalbitCeleb/CelebCardPaint.luau | 118 | full | |
| studio/services/ReplicatedStorage/DalbitCeleb/CelebNames.luau | 65 | full | |
| studio/services/ReplicatedStorage/DalbitCeleb/HeldCards.client.luau | 207 | full | and HeldCards.meta.json (RunContext Client) |
| studio/services/ReplicatedStorage/DalbitCeleb/LivingCard.luau | 364 | full | |
| studio/services/ReplicatedStorage/DalbitCeleb/LivingFrame.luau | 80 | full | |
| studio/services/ReplicatedStorage/DalbitCeleb/LivingSchedule.luau | 31 | full | |
| studio/services/ReplicatedStorage/DalbitCeleb/LivingView.luau | 260 | full | |

Tests read (names and the relevant bodies, to learn intent): `DalbitCeleb/tests/runtime.luau` (test list; the
guest-set send-home test 761-792 in full), `tests/rules.luau` (test list), `tests/held.luau` (test list),
`ReplicatedStorage/DalbitCeleb/tests/living.luau` (test list), `tests/run.sh`. card/chef/data/grip tests: names only
via grep.

##### Other files read for context
- `studio/build/Kit.luau` 12464-13040 (Kit.Celeb and Kit.Celeb.Living), 7228-7236 (Lifts CallKeys), 13240-13260
  (Party TableKey/TableGamepad), 320-373 (Display units), 8323 (Profile RequestGap).
- `studio/services/ServerScriptService/DalbitProfile/Profile.server.luau` 150-175, 500-575 (Celeb.hold caller, request
  throttle); `studio/services/ReplicatedStorage/DalbitProfile/ProfileRules.luau:287-289` (canHold).
- `studio/sky/Sky.server.luau` 110-120, 734-780, 860-880 (the VISIT request path); `studio/sky/StaffRules.luau:82-87`.
- `studio/npc/LifeCelebParty.luau` 590-700 (lend, lent, takeBack, the runtime's handle); `studio/npc/LifeController.luau`
  105-262 (visitIn, the waiting visits, sent-home leave); `studio/npc/LifeParties.luau` 250-290 (removeParty);
  `studio/npc/LifePartyStep.luau` 60-145; `studio/npc/LifeWalkers.luau` 185-200; `studio/npc/Population.luau` 20-77,
  178-189 (starArrival); `studio/npc/Machine.luau` 76-97 (states).
- `studio/club/GuestSet.luau` 1-60 (contract); `studio/club/client/GlassHold.luau` 1-30.
- `studio/player/client/HousePrompts.client.luau` 1-40 (+ grep), `HousePromptRules.luau` 148-167.
- `studio/services/ReplicatedStorage/DalbitShared/Scope.luau` (full).

##### Known items and spec docs read
- `docs/DIRECTOR-HANDOFF.md` (all), `docs/builders/b1.md` (all).
- `docs/reviews/bug-triage-2026-10-31.md` sections 7 and 8 (photocard clip; VISIT chips / Full / waiting, with the
  user's rulings).
- `docs/reviews/2026-11-01-hud-club-lifts-npc.md` (L7, S2, the CelebHeld/CelebPrompts weak-table notes),
  `2026-11-01-staff-panel.md` (finding 1 and the answers), `2026-11-01-npc-efficiency.md` (the passing ownership note).
- `docs/prompts/23-6b2-reach-and-celebrities.md` items 14-15; `docs/detail-notes/6b-design.md` decisions 49-74;
  `docs/detail-notes/6b2/interfaces.md` items 5-15.
- `studio/Workspace.README.lua` 3036-3150 (celebrity visits), 3471-3535 (STAFF VISIT) via grep.
- `docs/DECISIONS.md` grepped for 5q-b4-2 and Overlap.
