# Pass 20: Systemic themes

The 414 findings cluster into fourteen patterns that recur across systems. Each theme is reported once here, with
its instances. No new defects are raised; the value is in the shared fix, which is usually one helper or one rule
applied everywhere rather than thirty local patches. Themes are ordered by player impact.

## T1. Remotes without the shared per-player limiter: six home-grown limiters, and the gaps between them

**Pattern.** rules.md P3 asks every handler for "type check, the pure rule, the per-player limiter, then act", and
`DalbitShared.Limiter` exists for it. Only the lifts use it. The rest of the codebase runs at least six other limiter
designs: `Interact.limiter`, `MenuRules.limiter`, `HostRules.throttled`, `SettingsRules.queue`, `StaffRules.press`,
and ad hoc `os.clock` tables in FoodGrill, Emotes, Profile, SeatPrompts and CelebRuntime. Each new remote picks a
design, or none, and that is how the gaps crept in.

**Instances.**
- No limiter at all: F3-02 (Profile Request; only exact repeats are dropped), F6-01 (Playing and the Sticks toggle),
  X15-01 (client-driven Tool equip), F1-22 (SWITCH), F1-47 (PourEnd's gap of 0; unknown acts answered before any
  limiter), F9-13 (Sky parses the payload before the staff check).
- A limiter keyed on client data: F4-01 (Party's throttle keyed by the action string the client sends).
- A limiter that misses the real cost: F1-02 (a gift limit per giver, none per target), F4-25 (BOOK and RELEASE
  throttled separately), F5-02 with F3-02 (Hold churn), F6-04 (a cooldown, but no check that a set-down happened).
- Client and server gates set equal, so jitter drops legitimate traffic: F2-06.
- The food limiter's own drift: F2-22 (weak-keyed by Player, silent on an unknown act).

**Shared fix.** One remote-handler helper (declare remote → type-check → `Limiter.allow` keyed by player and verb →
pure rule → act → warn-once on refusal) used by every handler, with `forget` on PlayerRemoving; then retire the
others. Pass 15's inventory lists every remote.

## T2. Persistence that loses data on the unhappy path

**Pattern.** Both DataStore users (Profile, Settings) handle the happy path well, but leave and shutdown saves are
tried once, nothing uses the `StoreRetry` helper written for this, and the two have drifted (Profile tracks in-flight
saves; Settings doesn't). Events that grant MOON can arrive when the profile has no live state.

**Instances.** F3-03 (no session lock; a stale load in a second server lets the same MOON be spent twice), F3-01
(leave/shutdown save tried once), F6-06 and F6-09 (Settings' shutdown and retry gaps), F6-29 and F3-07 (a newer
format overwritten by an older server), X17-01 (MEAL/CHEF grants lost when the diner quits, depending on handler order),
F3-14 (a photocard granted during the profile load is dropped), F3-06 (a gift charged when it never lands).

**Shared fix.** Route every DataStore read and write through `StoreRetry` (with budget-aware backoff added), keep a
leaver's state until its save settles, queue hook events for a player whose state isn't ready, and apply priced
entries against the stored balance inside the UpdateAsync transform, as `docs/detail-notes/6c/datastore-sketch.md`
planned.

## T3. Weak tables keyed by Instances: entries lost while in use, or never freed

**Pattern.** About 45 `__mode` tables stand in for a lifecycle signal. They fail two opposite ways. (A) The key is an
Instance's Lua proxy that nothing else holds, so the GC drops the entry while the Instance lives. The repo has hit
this twice already (HousePrompts 719edb3f, SeatClient b28-3). (B) The value references its own key, and Luau's weak
keys are not ephemerons, so the entry is never freed.

**Instances.**
- (A) Entries lost: F6-05 (Mixer group faders; doors, lift hum, taxi hum miss the EFFECTS slider), F13-03 (Ambient
  fan offsets and seat lists), F2-34 (tool-gesture tracks), F7-34 (DjGear reloads), F1-55 (drinks' pour state),
  F2-22 (the food rate limiter), F9-20 (SkyCycle, latent).
- (B) Never freed: F10-01 (Footsteps keeps every character and NPC model the client has seen).
- Checked and not a defect: F6-32 (the muffle chains are held strongly elsewhere; refuted on verification).

**Shared fix.** Make the team's own fix the rule: a strong table cleared on `Destroying`, `AncestryChanged`,
PlayerRemoving or a CollectionService remove, through one small shared `InstanceMap` helper. Add a gate check that
flags `__mode` on a table keyed by Instances.

## T4. Per-frame client work with no zone, visibility or change gate

**Pattern.** Many client loops do their full work every frame on every client, wherever the player is and whether or
not anything changed. The streaming radius (1024 studs) keeps most of the junction loaded, so "streamed in" is not a
useful gate.

**Instances.**
- Whole shows running out of sight: F7-04 (RaveRig), F13-01 (ClubRig), F9-10 (the drone show), F13-15 (the sky
  ceiling glow).
- Polling every tagged part each frame: F8-02 (the lift client, ~240 parts), F13-02 (Ambient), F2-05 (the hand's
  scan of every TableDetail model), F2-04 (grill pieces decoded and recoloured every frame).
- Recomputing on every ClockTime write: F9-08, F9-09.
- Per-frame allocations: F7-17, F7-23, F4-29, F10-04.

**Server-side twin.** Unchanged values rewritten on a timer: F1-52 (grill and Dine attributes every 0.5 s), F1-56
(stew), F9-15 (NightCount/NightDark), X16-05 (WallaLevel, rain faders), F7-09, F8-04.

**Shared fix.** A shared "is the camera in this zone or near this point" gate (ClubLife already publishes the club
box), dirty flags from the pure cores, and a write-only-on-change helper for attributes and properties.

## T5. One pcall around many steps, or none: one error stalls a whole system

**Pattern.** Controller loops either wrap every step in one pcall, so one error skips everything after it each tick,
or run with no pcall at all, so one error ends the thread for the server's life. Warnings are often once-ever.

**Instances.** F1-27 (the food loop), F4-13 (half of Life's pass unprotected), F7-01 (the B2B controller thread
dies on a nil DJ; its consequence is F4-06, every DJ-star visit stuck), F7-07 (no Hina, no controller), F11-05 (the
streets pass), F5-09 (the celeb pass), F8-13 (the lifts' start pass and Heartbeat), F10-03 (Sound.server starts its
subsystems in sequence), F13-11 (optional modules that fail to load make a smaller build reported as done), F4-32
(state marked as seen before the work that can throw), F6-08 (the loading screen's black sheet).

**Shared fix.** Per-step and per-entity `xpcall` with a rate-limited warning that counts repeats; start independent
subsystems in their own threads.

## T6. Retries that never happen, or never end

**Pattern.** There is no shared bounded-retry helper, so each system picks an extreme.

**Instances.**
- Never retried: F4-09 (a failed NPC look build, so a staff post stays empty), F11-01 (street bodies), F10-02 (a
  slow playlist track dropped for good), F11-03 (a failed path cached as "no path" forever), F6-09, F3-01.
- Retried forever: F4-04 (an unreachable job, so a player's food never arrives), F7-29 (a failing B2B look rebuilt
  every tick), F5-01 (a celeb visit waiting for a table never expires).

**Shared fix.** Generalise `StoreRetry` into a bounded-retry-with-backoff helper (tries, backoff, give-up warning) and
use it for asset builds, path plans, job attempts and waits.

## T7. Refusals and failures the player never sees

**Pattern.** The server refuses correctly but sends nothing back, or the client drops the answer, so the player
presses and nothing happens. The rules' "No silent failures" holds in the server log at best.

**Instances.** F1-30 (order refusals logged nowhere), F4-02 (JOIN/invite/TABLE FOR N refusals), F3-12 (shop and gift
refusals; the picker closes as if sent), F2-17 (basket limits), F1-22 (SWITCH), F5-05 (TOAST), F9-01 (STAFF
double-press answered ok), F1-44 (a refused fold destroys the tool), F1-50 (a refused pick has already put the tool
away), F7-12 (one bad rave value turns the show off silently), F4-19 and F4-36 (silent pcall fallbacks), F8-03,
F4-28, F2-31.

**Shared fix.** A reply verb on every request remote that carries a Kit-worded reason, and a client toast helper; a
rate-limited warn on every fallback.

## T8. Legacy paths kept live after their replacement; dead code with live-looking contracts

**Pattern.** Brief 37's tools and the hand replaced older paths, but the old remotes, handlers and client branches
were left running or documented as live.

**Instances.**
- Live legacy paths that bypass the new rules: F1-04 (the Act remote), F1-21 (the Grill remote), F2-07
  (FoodClient's click path).
- Dead features with live contracts: F1-10 (the Tablet remote and brief 22 item 44), F1-67 (the Equip act), F1-41
  (Eat's NPC API), F2-13 (head-click eating and feeding), F2-44, F2-29, F9-06, F8-16, F7-37, F4-34, F6-26
  (NPCs never drink).

**Shared fix.** Retire per P9 at the time of the replacement: stop requiring, disable remotes, and mark headers
retired, with a checklist item in the brief that replaces a path.

## T9. The brief-37 pivot left features half-wired

**Pattern.** Brief 37 was built against interfaces.md C1's full spot set and the hand's act list, but only the
grill-table spots were ever written, and some acts lost their entry point.

**Instances.** F1-17 (no Scrap, Bowl, Stand or Ledge spot: no scrap dish, no rice put-back, no put-back or tidy at any
bar, cart, lounge, jeongja or Sky Garden seat), F1-15 (whole pieces and rice carried with no chopsticks), X19-01 (MOON
chopsticks never shown in hand), F1-13 (the water bottle can't douse or thin), F1-14 (bottles not returned on
stand), F2-36 (dipping unreachable), F6-03 (default dances don't stow food), F1-60 (answer 103), X19-02, X19-03.
The contract side is X18-01 and X18-02.

**Shared fix.** A brief-level acceptance list, with each numbered answer mapped to a test or a Play check, closed
before the brief is marked live.

## T10. The code-quality gate reports cleaner code than exists

**Pattern.** The gate's counts are narrow, so the code moved its rule breaks into forms the gate can't see:
`cfg("Name")`/`kit()`/`look()` getters around GetAttribute, `type X = any` aliases, `: any` returns, and state
comparisons. Separately, a tool that fails reads as zero.

**Instances.**
- The gate: F14-01, F14-02, F14-05, F14-03, F14-04, F14-06, F14-07, F14-09.
- The code it can't see: F1-23, F1-35, F2-18, F2-30, F6-12, F6-14, F6-20 (`any` seams), F6-10, F6-34, F2-21,
  F6-21, F4-42, F4-21, F4-33, F4-41, F7-14, F7-27, F8-11 (literals and retyped names).

**Shared fix.** Count `any` in every type position and quoted arguments to name-wrapper functions, fail on a tool that
exits without its sentinel, and compare against the merge-base baseline. Expect counts to rise once, then ratchet.

## T11. One fact decided in two places that have drifted

**Instances.** F4-14 (the club event: house and club read different sources), F10-08 (rain at the street: three
thresholds), F9-02 (the banner's time on screen), F7-31 (what counts as a seek in the cue map), F4-30 (the zone for a
job, written four times), F12-03 (the HUD scale formula, five homes, two modules named HudLayout), X16-02 (held-item
attribute names in four tables), F13-07 (Kit vs BuildNames tag and attribute names), X15-02 (two makers of the
DalbitFood.Remotes folder), F2-25 (FoodClient restores another owner's sizzle and smoke), F13-28 (Kit values defined
twice), F12-02 (shared helpers' headers naming users that don't use them).

**Shared fix.** Give each fact one owner module with a function others call (rules.md P4) and delete the copies.

## T12. Derived state and indices that go stale when the thing they describe moves

**Instances.** F1-01 (SWITCH leaves the hand spots behind), F1-53 and X16-01 (moved entries keep their Spot, Seat
and FoodKey), F7-01 (`S.primary` left past `S.djs`), F4-11 (member indices reused after compaction), F1-03 (a job id
changes type across the bus, so drinks jobs never finish), F13-04 (`#queue` on a table with a nil front), F2-01 (a
screen point used in the wrong space), F4-03 (a batch split across two keys).

**Shared fix.** Put the derived record and its source behind one function that updates both, and carry stable ids
(member ids, numeric job ids) rather than positions.

## T13. Untimed waits on another system's instances at load

**Pattern.** `WaitForChild` with no timeout on another system's folder or module, so a missing or renamed dependency
hangs a whole client or service with only the engine's infinite-yield warning.

**Instances.** F9-04 (the STAFF panel), F8-14 (the lift client waits on the HUD's yielding build), F4-20 (Life on
DalbitSound and DalbitSky), F10-03 (Sound.server), F7-19 (every club client on ClubLife), F5-10, F6-27, F13-16,
plus many sites the reviewers listed in passing (HudText, HudLook, EdgeDisc, Settings.client, Mixer, PlaceClient,
TableDetailClient, the build templates).

**Shared fix.** A `waitFor(parent, name, timeout, who)` helper that warns with the owner's name, and building
independent parts before the dependent ones.

## T14. Contracts that stopped matching the code

**Pattern.** Module headers, interfaces.md, README sections and rules.md citations went stale as features pivoted and
files split. Pass 18 tables over 100 rows.

**Instances.** X18-01 to X18-13, plus header findings in every pass (for example F1-26, F1-34, F4-26, F4-31,
F6-11, F7-39, F7-42, F8-07, F9-06).

One correction belongs here. Three findings first called the "RunContext Legacy" headers of server scripts wrong. The
review's own shared brief had stated the Rojo mapping incompletely: the scripts' `.meta.json` files set
`"RunContext": "Legacy"`. Those claims were withdrawn (F3-10, F6-11, F6-35).

**Shared fix.** Make updating the header part of the change that breaks it (a reviewer checklist item), and replace
line-number citations in rules.md with function names.

## Coverage

This pass reads the 20 pass files, the reviewers' theme notes (one section per scope) and the verification and
triage records. It adds no new code reading of its own.
