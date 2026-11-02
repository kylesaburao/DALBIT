# MOONLIGHT code review — `k-bbq-roblox` at `9b0b363f` (2026-11-01)

A read-only review of the whole repository, done by reading only (no code, tests, Luau tooling or Studio were run).
It follows `REVIEW_INSTRUCTIONS.md`: 14 system passes and 6 cross-cutting passes, each checked against the eleven
angles in section 5, with the known items of section 4 excluded. One file per pass is in [`passes/`](passes/). Finding
IDs are `F<pass>-NN` for the system passes and `X<pass>-NN` for the cross-cutting ones.

## 1. Verdict

MOONLIGHT is a large codebase in better shape than its size suggests: about 190,000 hand-written lines in about 665
files. Most systems follow the project's own architecture. They put pure rule modules with offline tests
beside thin runtime glue, use names tables, use `--!strict` in most new files, and keep headers that read as
contracts. The server is careful about types. All 20 client-to-server remotes type-check their arguments, there are no
RemoteFunctions, user text broadcast to others is filtered, and no path was found that crashes the server or lets one
player take another's table, booking or points. The review found **no Critical defect**.

The debt sits in five places:
1. **Persistence on the unhappy path.** MOON and settings saves are tried once on leave and at shutdown, there is no
   session lock, and some MOON grants can be lost when a diner quits.
2. **Rate limiting.** It is inconsistent. A shared limiter exists, but only the lifts use it, and several remotes have
   no limit at all.
3. **The brief-37 food-tools pivot.** It left legacy remotes live, features half-wired (scrap dish, put-back at bars,
   tablet ordering) and the food contract (`interfaces.md`, README §31) out of date.
4. **Client frame budgets.** Several shows and pollers run every frame wherever the player is.
5. **Recurring bug classes.** Two well-known ones keep coming back: weak tables keyed by Instances, and single-pcall
   controller loops that stall a whole system on one error.

The code-quality gate's counts also overstate the code's health, because the rule breaks moved into forms it doesn't
count. None of this is structural. Most fixes are one shared helper adopted everywhere; [pass 20](passes/20-systemic-themes.md)
names them.

**Severity calibration.** No finding was rated Critical. Three Highs sit on the brief's literal Critical line ("an
exploit that affects other players", or a mint):
- F3-03 would mint items, but only inside a DataStore timing window that reading can't measure.
- F1-02 lets one player stop another table ordering until they eat or clear the gifts.
- F1-04 needs a modified client, and lets it change or hide tablemates' and other parties' drinks.

Each is bounded, so the reviewers and verifiers kept it at High. A maintainer who reads Critical literally should
treat these three as Critical. F3-01's data loss is likewise bounded to the unsaved seconds before a failed leave
save.

## 2. Top findings

Ranked by player impact, then confidence. "Verified" means an independent second reviewer re-traced the code and
confirmed it; "plausible" means the code path is confirmed but the effect rests on engine behaviour or timing that
can't be read.

| # | ID | Severity | One-line summary | Pass |
|---|---|---|---|---|
| 1 | F3-01 | High | MOON leave and shutdown saves are tried once; one DataStore error loses every unsaved purchase, gift and grant, and the warning claims a retry (verified) | [03](passes/03-bars-profile.md) |
| 2 | F3-03 | High | No session lock: a stale load in a second server lets the same MOON be spent twice, and the merge's floor at 0 keeps the second item free (plausible) | [03](passes/03-bars-profile.md) |
| 3 | F1-04 | High | The legacy Act remote still accepts pick, pour, bite, sip and drop and bypasses the hand's access rules: pour into other parties' glasses, or lock tablemates' glasses hidden (verified) | [01](passes/01-food-server.md) |
| 4 | F1-02 | High | Gifts have no per-target limit: any seated player can bury another table in food and lock its ordering at TABLE FULL, from the stock client (verified) | [01](passes/01-food-server.md) |
| 5 | F2-01 | High | The hand builds rays from input positions in the wrong screen space: phone taps act about one topbar height above the finger (plausible, ~80%) | [02](passes/02-food-client.md) |
| 6 | F1-01 | High | SWITCH moves a place's entries but not its four hand spots, so food and glasses land at the old seat or the new table has none (verified) | [01](passes/01-food-server.md) |
| 7 | F1-03 | High | Drinks jobs never finish (string vs number job id): spills are never wiped, an empty water bottle is never refilled, and the job table grows (verified) | [01](passes/01-food-server.md) |
| 8 | F1-09 | Medium | After CHECK, ordering again (a supported path) leaves the meal checked and billed for good: THANK YOU over the new order, no second bill (verified) | [01](passes/01-food-server.md) |
| 9 | F1-08 | Medium | A diner who opens MENU from their tablet while standing can never order: every order fails with a misleading reason (verified) | [01](passes/01-food-server.md) |
| 10 | F4-04 | Medium | A job no server can reach is retried forever with no attempt limit, so a player's food or bill never arrives (verified) | [04](passes/04-npcs-staff.md) |
| 11 | F4-03 | Medium | A ticket moved by SWITCH breaks its kitchen batch: a pass's deliveries can be lost, or the table's order cap leaks for good (verified) | [04](passes/04-npcs-staff.md) |
| 12 | F3-02 | High | The profile Request remote has no rate limit: alternating Equip/Hold rebuilds welded parts, table flair and photocards for every client (verified) | [03](passes/03-bars-profile.md) |
| 13 | F4-01 | High | The Party remote's throttle is keyed by the client's own action value: unknown actions grow server memory without bound and nil/NaN skip the throttle (verified) | [04](passes/04-npcs-staff.md) |
| 14 | F10-01 | High | Footsteps' weak-keyed table holds its own keys, so every character and NPC model a client has seen stays in memory for the session (verified) | [10](passes/10-sound.md) |
| 15 | F1-17 | Medium | No Scrap, Bowl, Stand or Ledge spot is ever written: no scrap dish, no rice put-back, and no put-back or tidy at any bar, cart, lounge or Sky Garden seat | [01](passes/01-food-server.md) |
| 16 | F1-11 | Medium | A grill strip in hand is stranded as a frozen raw piece on the grill when its holder stands, dies or leaves; anyone can then eat it raw (verified) | [01](passes/01-food-server.md) |
| 17 | F3-04 | Medium | Any seated toast pays 5 MOON once per table per session, meal or not, so MOON can be farmed table by table | [03](passes/03-bars-profile.md) |
| 18 | X17-01 | Medium | A meal that ends because the diner quits can lose its MEAL and CHEF MOON: Food and Profile handle PlayerRemoving in undefined order (likely) | [17](passes/17-lifecycles.md) |
| 19 | F1-05 | Medium | A placeless diner who sits on an away diner's held seat shares that place; the owner's SWITCH then strips them (verified) | [01](passes/01-food-server.md) |
| 20 | F7-01 | Medium | Removing the deck DJ leaves the deck index past the list and kills the club's B2B controller for the server's life; with F4-06, every DJ-star visit then never ends (plausible) | [07](passes/07-eclipse-club.md) |
| 21 | F13-04 | Medium | The Sky Garden ceiling's recolour queue relies on `#t` with a nil front and can drop tiles for good, leaving regions in the wrong day/night look (verified) | [13](passes/13-build-context.md) |
| 22 | F7-04 | Medium | The rave show (and ClubRig, F13-01) runs its full frame on every client wherever the rig is streamed in, about the whole junction (verified) | [07](passes/07-eclipse-club.md) |
| 23 | F8-02 | Medium | The lift client re-reads ~240 lift parts and allocates every frame on every client even when no car moves (verified) | [08](passes/08-lifts.md) |
| 24 | F6-04 | Medium | Unlimited client-triggered effects others see: GustRequest (wind howl over diners every 1.5 s), Playing/Sticks (F6-01) and Tool equips (X15-01) (verified) | [06](passes/06-player-features-hud.md) |
| 25 | F14-03 | Medium | The code-quality gate reads a crashed or failed luau-lsp/selene run as zero diagnostics, and its ratchet trusts the in-tree baseline (F14-04) (verified) | [14](passes/14-gates-tooling.md) |

## 3. Systemic themes

From [pass 20](passes/20-systemic-themes.md), where each theme lists its instances and a shared fix:

1. **Remotes without the shared limiter.** Six home-grown limiters, and the gaps between them.
2. **Persistence that loses data on the unhappy path.** One-shot saves, no session lock, grants racing leave.
3. **Weak tables keyed by Instances.** Entries lost while the Instance is still in use, or never freed.
4. **Per-frame client work with no zone, visibility or change gate.** Plus its server twin: unchanged values rewritten
   on a timer.
5. **One pcall around many steps, or none.** One error stalls a whole system.
6. **Retries that never happen, or never end.** There is no bounded-retry helper.
7. **Refusals and failures the player never sees.**
8. **Legacy paths kept live after their replacement.** Dead code with live-looking contracts.
9. **The brief-37 pivot left features half-wired.**
10. **The code-quality gate reports cleaner code than exists.** Wrapper getters, `type X = any`, failure-as-zero.
11. **One fact decided in two places that have drifted.**
12. **Derived state and indices that go stale when their source moves.**
13. **Untimed waits on another system's instances at load.**
14. **Contracts that stopped matching the code.**

## 4. Counts

414 findings: 0 Critical, 10 High, 62 Medium, 304 Low, 38 Nit. Of these, 387 are from the system passes (including 15
added by the handoff triage) and 27 from the cross-cutting passes. Many Low findings are project-rule breaks (magic
strings, `any` seams, missing `--!strict`, stale headers), grouped per module family as the brief asks.

**By severity × angle**

| Angle | Critical | High | Medium | Low | Nit | Total |
|---|---|---|---|---|---|---|
| Correctness |  | 3 | 23 | 41 | 3 | 70 |
| Concurrency and yielding |  |  |  | 12 |  | 12 |
| Trust and security |  | 5 | 4 | 8 |  | 17 |
| State lifetime and leaks |  | 1 | 3 | 16 | 1 | 21 |
| Efficiency |  |  | 7 | 32 | 3 | 42 |
| Design |  |  | 5 | 66 | 20 | 91 |
| Brittleness |  |  | 1 | 34 | 4 | 39 |
| Error handling and observability |  | 1 | 5 | 32 | 3 | 41 |
| UX and HUD |  |  | 2 | 27 | 3 | 32 |
| Tests |  |  | 3 | 14 | 1 | 18 |
| Spec |  |  | 9 | 22 |  | 31 |
| **Total** | **0** | **10** | **62** | **304** | **38** | **414** |

**By pass**

| Pass | Critical | High | Medium | Low | Nit | Total |
|---|---|---|---|---|---|---|
| [01 Food loop, server](passes/01-food-server.md) |  | 4 | 13 | 45 | 5 | 67 |
| [02 Food loop, client](passes/02-food-client.md) |  | 1 | 8 | 34 | 4 | 47 |
| [03 Bars, MOON profile and shop](passes/03-bars-profile.md) |  | 3 | 2 | 10 |  | 15 |
| [04 NPCs and staff](passes/04-npcs-staff.md) |  | 1 | 8 | 43 | 3 | 55 |
| [05 Celebrity visits](passes/05-celebrity-visits.md) |  |  | 1 | 13 |  | 14 |
| [06 Player features and HUD](passes/06-player-features-hud.md) |  |  | 7 | 25 | 3 | 35 |
| [07 ECLIPSE club](passes/07-eclipse-club.md) |  |  | 5 | 31 | 7 | 43 |
| [08 Lifts](passes/08-lifts.md) |  |  | 2 | 13 | 2 | 17 |
| [09 Sky, weather, STAFF panel](passes/09-sky-weather-staff.md) |  |  | 1 | 19 | 2 | 22 |
| [10 Sound](passes/10-sound.md) |  | 1 | 1 | 3 | 3 | 8 |
| [11 Streets](passes/11-streets.md) |  |  | 2 | 6 |  | 8 |
| [12 Loose services and shared helpers](passes/12-loose-services.md) |  |  |  | 4 | 1 | 5 |
| [13 Build and context (Edit time)](passes/13-build-context.md) |  |  | 4 | 26 | 4 | 34 |
| [14 Gates and tooling](passes/14-gates-tooling.md) |  |  | 5 | 11 | 1 | 17 |
| [15 Remote inventory and trust](passes/15-remote-inventory-trust.md) |  |  | 1 | 2 |  | 3 |
| [16 Attribute ownership](passes/16-attribute-ownership.md) |  |  |  | 5 |  | 5 |
| [17 Lifecycles](passes/17-lifecycles.md) |  |  | 1 | 2 |  | 3 |
| [18 Contracts vs code](passes/18-contracts-vs-code.md) |  |  | 1 | 9 | 3 | 13 |
| [19 Spec conformance](passes/19-spec-conformance.md) |  |  |  | 3 |  | 3 |
| [20 Systemic themes](passes/20-systemic-themes.md) |  |  |  |  |  | themes |
| **Total** | **0** | **10** | **62** | **304** | **38** | **414** |

## 5. Coverage

**How the work was split.** The 14 system passes were divided into 29 disjoint *scopes* of about 3,000–7,000 lines
(passes 1, 2 and 4 into four scopes each, for example), and a separate reviewer read each scope. Every hand-written file
under the pass paths was assigned to exactly one scope, checked by script. Each pass file's Coverage section lists every
file with its line count and whether it was read in full, skimmed or skipped. Each reviewer also kept working notes
(remotes, attributes, lifecycles, contracts, spec checks), which the cross-cutting passes used as leads and verified
against the code. Then:

- **Verification.** Three independent reviewers re-traced 43 headline findings: 32 confirmed, 6 plausible, 4 overstated
  (lowered) and 1 refuted (reduced to a Low design note: F6-32). Their verdicts are recorded in each finding's
  `Verification:` line.
- **Handoff triage.** Two reviewers checked 131 notes about defects one reviewer saw in another's files: 78 already
  covered, 21 doc-only (routed to pass 18), 16 rejected, and 15 new findings (marked `Source: handoff`).
- **Duplicate merges.** Three cross-scope duplicates were merged into one finding each. Five cross-cutting findings
  that duplicated a triage or another cross-cutting finding were folded into it.
- **Corrections.** Three findings first called server scripts' "RunContext Legacy" headers wrong. The review's own
  shared brief had stated the Rojo mapping incompletely (each script's `.meta.json` sets `"RunContext": "Legacy"`), so
  those claims were withdrawn.

**Per pass**

| Pass | Read in full | Skimmed (data) or sampled | Skipped |
|---|---|---|---|
| 01 Food loop, server | all 57 files (4 scopes) | — | — |
| 02 Food loop, client | all 94 files (4 scopes); MenuData's item table read as data | — | — |
| 03 Bars, MOON profile and shop | all 13 files | — | — |
| 04 NPCs and staff | 91 of 93 files (4 scopes) | Garments, HouseLookData (look data) | — |
| 05 Celebrity visits | 17 of 19 | CelebLookData, CelebCardFaces (data) | — |
| 06 Player features and HUD | 89 of 90 files (3 scopes plus the MOON client from scope 3m) | HudIconShapes (shape data) | — |
| 07 ECLIPSE club | 92 of 94 (3 scopes) | ClubLookData, ClubberLookData (data) | — |
| 08 Lifts | all 25 files | — | — |
| 09 Sky, weather, STAFF panel | 56 of 57 files | DroneConfig's glyph data | — |
| 10 Sound | all 27 files | — | — |
| 11 Streets | 13 of 14 | StreetLookData (data) | — |
| 12 Loose services and shared helpers | all 9 files and their tests; the empty service folders confirmed | KitPalette's swatches | — |
| 13 Build and context (Edit time) | the 9 runtime template scripts, Snapshot, Walls, Raft, 15 of 19 context modules, 10 of 11 generators | **sampled:** init.luau (~1,500 of 5,518 lines), Fitout, Furniture, Dining, Service, Club, Props, Hall, Moon, Ink, Core; Context, District, Shophouse, Shops; district_plan.py (exact ranges in the pass file) | Architecture, Circulation, Facade, Stair, Structure, Surfaces (stray-literal and RNG scan only) |
| 14 Gates and tooling | all 18 files | clearances.luau past its helpers; the baseline JSON (structure only) | — |
| 15–19 cross-cutting | whole-repo greps per pass, verified in the code (each file lists exactly what) | the reviewers' working notes, used as leads | see each file |
| 20 themes | the 19 pass files and the reviewers' theme notes | — | — |

**Not covered, or covered only in part.**
- `studio/build/Kit.luau` was not read line by line (as instructed). Only the sections the code reads were checked.
- The generated plans (`Plan.luau`, `*Plan.luau`, `MoonPlan.luau`) were reviewed through their generators, with spot
  checks that the committed output matches.
- `studio/anim/anims/*.py` (the animation set tables) were spot-checked for upload names only.
- Tests were read for intent, not reviewed as code.
- `docs/**` was used only as spec. `DECISIONS.md` was read only where the code or the reviewers cite it.
- Engine behaviour that can't be read was not settled: weak-table and proxy collection, attribute replication of
  unchanged values, SignalBehavior, PlayerCharacterDestroyBehavior, streaming radius, ProximityPrompt server-side
  distance checks. Findings that depend on these are marked Likely or Speculative.
- Visual conformance to the HUD spec's artboards was checked from code only.

## 6. Questions for the maintainers

1. **Staff.** Does group 802018614 allow open joining? Staff is any member at any rank, exactly as DECISIONS 5d-19
   records (F9-19). If anyone can join, this is High or Critical: weather, banners, music and events for every player.
   Should staff need a minimum rank?
2. **Session locking.** Should the stale-load window in F3-03 be closed with the spend check inside the UpdateAsync
   transform that `datastore-sketch.md` planned, while keeping DECISIONS b25-15's floor-at-0 for failed loads?
3. **Engine behaviour and place settings that aren't in the repo.** These decide several findings:
   - whether Luau's weak tables collect Instance proxies that are still in use, and whether it has ephemerons (F6-05,
     F10-01, F13-03);
   - whether an unchanged SetAttribute replicates or fires AttributeChanged (F1-52 and the T4 server rows);
   - Workspace.SignalBehavior and PlayerCharacterDestroyBehavior (X17-01, X17-02);
   - whether ProximityPrompt distance is checked on the server.
4. **Brief 37 answer 63.** Does "a glass another diner holds out" mean tablemates only? This decides F1-16.
5. **Brief 37 answers 18 and 140.** With a tool out, should a click on a grill table's bare top eat (as now), or go to
   the nearest free spot?
6. **Unbuilt or diverging answers: build them, or record the cut in DECISIONS?**
   - the scrap dish and put-back at tablet places (F1-17);
   - answer 103, your own order reachable from your seat (F1-60);
   - answer 5's Roblox eat and drink animations (X19-02);
   - answer 68, NPC diners using tools (X19-03);
   - dipping, which became unreachable with the tools (F2-36);
   - tipsy NPCs (F6-26).
7. **Brief 22 item 44 (order by tapping the device, no prompts).** Is it still wanted, or superseded by the prompts in
   README §31 (F1-10)?
8. **Brief 38 answer 5.** Should the booking trail hide in ECLIPSE and UMBRA (F4-22)? Should it show before the player
   reaches the desk (answer 3 vs 5)?
9. **MOON toast.** Should the toast +5 count only during a meal (6c decisions 17 and 18; F3-04)?
10. **STAFF repeat presses.** The user's answers ("queued and applied"; "pressing ON STAGE again sends the act home")
    together produce start-then-home on a double press (F9-01). Should toggles send an intent instead?
11. **Brief 36 panel 09.** Where is the user answer that hides AFTER DARK rather than ghosting it (F2-43)?
12. **Upload names.** What names were the Dining and shop animation sets uploaded under (F13-20)? build_anims still
    emits "TipsySway", which Roblox rejected.
13. **Hotbar.** Should slot order survive a respawn (answers 10 and 43; F2-24)?
14. **Celeb visits.** Should a visit waiting for a table expire after a Kit limit (F5-01; the bug triage of 2026-10-31
    §8 ruled only on the panel reason)?
15. **Tipsy indicator on touch.** Should it sit above the thumbstick's resting ring or follow the dynamic stick
    (answer 134; F6-25)?
