# 6c: the player profile store, a sketch (builder5, 2026-10-31)

A sketch written while the 6c brief waits on design1's interview, at the director's suggestion. It is checked against
design1's decisions before anything is built, and it settles no design: point values, badge rules, the cosmetics
catalogue and what counts as a visit are design1's and the user's, and appear below only as named slots marked
**open**. Nothing here is code, and nothing touches a place.

## What exists today

One store keeps per-player state: the settings (phase 5q, README section 29).

- `Kit.Settings`: the store name `DalbitSettings`, the key `u<UserId>`, `Version`, `LoadTries`, `LoadRetry`,
  `SaveDelay` (each with its reason).
- `studio/player/Settings.server.luau`: loads on join (`GetAsync`, retried), saves with `UpdateAsync` a delay after
  the last change, on leaving and at `BindToClose`. **A failed load gives the defaults and saves nothing that
  session**, so a DataStore hiccup can never overwrite a real profile with an empty one.
- `studio/player/client/SettingsRules.luau`: pure rules (`check`, `encode`, `decode`), tested offline by
  `studio/player/tests/settings.luau`.

## Ownership

- **A separate store, not more fields in `DalbitSettings`.** The settings are values the player sets, and a save
  overwrites them whole. The profile holds values the server grants (points, cards, a badge) and changes on gameplay
  events, not slider drags. A bad write to one must not take the other with it, and the two have different reasons
  to change. Proposed name: `DalbitProfile` (a `Kit.Profile` entry), the key `u<UserId>` as the settings use.
- **Share the mechanism, not the rules.** The load, retry, failed-load and save-on-leave pattern is the same. Whether
  to lift it into one small module both stores use, or to copy it once with a pointer, depends on how much of it 6c
  actually reuses. Settings is not migrated either way: it works and is live.
- **The server owns every write.** No client request ever names a balance, a card or a stat. Clients get read-only
  player attributes (as `Setting_*`) or one replicated summary, and requests only for spending (buy or equip a
  cosmetic), each checked on the server.
- **Pure rules** (`ProfileRules`, beside `SettingsRules` in the player folder or in a 6c feature folder, wherever
  the brief puts 6c's code): the defaults, `decode` (tolerant: a missing or wrongly typed field becomes its
  default; an unknown field is kept, so an older server never drops a newer one's data), `encode`, and the grants
  below. Tested offline with the luau CLI.

## The stored value

```
{
  v = 1,                         -- the format; decode upgrades older ones
  points = { balance, earned },  -- earned only grows: "spent on cosmetics only" makes the two differ
  cosmetics = {
    owned = { [id] = true },     -- ids from a Kit catalogue (open: the catalogue is design1's)
    equipped = { [slot] = id },  -- one per slot (open: the slots)
  },
  stats = {
    meals, shifts = { [role] = n }, visits,  -- open: what each counts (see "Grants")
    firstSeen, lastSeen,                     -- os.time() at the first and the latest join
  },
  umbra = { found = bool, at = os.time() },  -- the discovery; the secret list follows from it, not stored again
  album = { [starId] = os.time() },          -- one per star, the time it was signed
  grants = { [grantId] = true },             -- recent one-time grant ids (see "Idempotency"), bounded
}
```

- **Album keys are stable star ids from a Kit roster**, never display names: the six named stars (HAN SEOAH, CHEF ODA
  RYU, GLITCH MOON, LENA KWON, HEXA, MARA JUNG) and UNBROKEN's five members (6b-design 55, 56, 62), eleven cards. A
  renamed star keeps its card. 6b2 (builder4) shares that roster.
- **Cosmetic ids, the same way**: an id that outlives a renamed item. An owned id the catalogue no longer has is kept
  in the store, and simply not shown.

## Load, save, and the failed load

- Load on join, as the settings do (`GetAsync`, retried).
- **Failed load: the player plays on with no profile, and nothing is saved that session**, as for the settings.
  Grants in that session are lost, by choice, so a stored profile is never overwritten. The UI shows it: the points
  readout reads as unavailable (wording open), not zero, so nobody thinks they lost their points.
- **Saves merge**: `UpdateAsync` applies this session's changes to the value it is handed (balance plus the session's
  net, earned plus the session's earnings, sets unioned), never a whole overwrite. A save from an older session
  landing after a newer one's load cannot then roll the newer one back.
- When: a short delay after a grant (one write per key at most every 6 s, the DataStore's limit, as
  `Kit.Settings.SaveDelay` notes), a periodic autosave (`Kit.Profile.AutosaveEvery`, its value and reason open), on
  leaving and at `BindToClose`.
- Session locking (a player hopping servers quickly) is covered by the merge above for counters and sets. A spend is
  the one case where a stale value matters (spending points already spent elsewhere). It is checked inside the
  `UpdateAsync` transform against the stored balance, and the purchase fails if that goes below zero.

## Grants and idempotency

Each grant is one pure rule in `ProfileRules`, called by the feature that owns the event:

| Grant | Raised by | Owner | Notes |
|---|---|---|---|
| meal | a player's meal completes (the check, or eating through a set) | builder2, 6b1 | open: what counts as one meal; the points |
| shift | a clocked-in shift ends (per role: server, cook, bartender, host, DJ) | 6c (mine) | open: its length, the points per role |
| visit | a player's session (join, or first entry each day) | 6c, on join | open: what a visit is; the points |
| umbra | first entry into UMBRA | 6c | needs an UMBRA room test from Plan (ECLIPSE has `Kit.clubBox`; UMBRA has none yet) |
| autograph | a star signs a card | builder4, 6b2 | one card per star |

- **The badge and the cards are naturally once**: the second `umbra` or the same star's second `autograph` changes
  nothing.
- **Counted grants carry an id** (for example the meal's table and order, or the shift's start time) kept in
  `grants`, so a grant raised twice (a retry, two events for one meal) counts once. `grants` keeps only recent ids
  (bounded by count or age, open), enough to cover a session's retries.
- The UMBRA discovery may also award a Roblox badge (`BadgeService`); a badge id would be a Kit value and needs the
  user to create the badge. Open, and the user's call.

## Still open (design1 and the user)

Point values per grant; what a meal, a visit and a shift are; the cosmetics catalogue, its slots and prices; the
badge and the secret list's contents; how the album and the points show in the UI (a disc on the right edge or part
of an existing panel); the wording of the unavailable state.

## The UMBRA room test

A proposed `Kit.umbraBox()` beside `Kit.clubBox()`, the same shape (two world corners, min and max), from Plan alone:

- plan x from `INT_X + INT_WALL` (the bar-lounge wall's UMBRA face; the HWA bookcase door's threshold, in the wall,
  does not count) to `PLATE`; plan y from 0 to `PARTITION_Y + PARTITION_T` (the partition's doorway from ECLIPSE
  included); z from `Z_LOWER` to `Z_LOWER_CEIL`.
- That footprint is exactly the UMBRA room `Build.building` already gives MusicRooms
  (`studio/build/Build/init.luau`, the `rooms.Umbra` rect). Two copies of one footprint would have to change
  together, so the box becomes the one owner and MusicRooms' rect reads it (as its ECLIPSE room reads
  `Kit.clubBox()`), as long as it changes nothing in the snapshot. If a Build edit isn't wanted in 6c, the rect stays
  and a comment points at it.
- The server tests each player's root against it every `Kit.Profile.UmbraTick` seconds (a value with its reason: a
  slow poll is enough for a once-ever discovery) and grants `umbra` on the first hit. The test is on the server, so a
  client can't claim it.

## Interfaces from other builders (agreed 2026-10-31)

- builder2 (6b1), the meal: `ServerStorage.DalbitFood.MealComplete`, a BindableEvent fired with
  `(player, mealId, info)`. A meal completes when a player's sitting at a table ends (CHECK pressed, the player
  leaving the table's reach, or the table cleared, whichever comes first) after at least one ticket was served and
  one bite or sip taken. `mealId` is `"<tableKey>:<userId>:<sitting start, server ms>"`, unique per sitting, and is
  the meal grant's id. `info` is `{ items = { [itemKey] = count }, bites = n, checked = bool }`. Names to be
  confirmed when they land on `b2-food`.
- builder2 (6b1), the jobs: `Service.luau` stays the house's one job queue. The kinds Cook, Plate, Lift and Carry
  each name the roles that may take them. A taker is any key (an NPC record or a player key), so a clocked-in player
  takes and finishes jobs through the same calls an NPC of that role uses (on `b2-food` 5a86017; builder2's
  `docs/detail-notes/6b/interfaces.md`, "Jobs"): kinds Order, Bill, Visit, Cook, Plate, Lift, Carry; who may take
  which is `Kit.Npc.JobRoles[kind][role]`; `Service.takeAs(q, taker, role, zones, now, cfg, skip)`, act for
  `job.duration` (else `cfg.ActTime[kind]`), `Service.finish(q, job)`, `Service.giveBack(q, taker)`; for Lift steps
  `Kitchen.loaded(k, ticketId, now)` and `Kitchen.arrive(k, ticketId, now)`. Stepping aside: builder2 adds a
  `StaffBus` (ServerScriptService.DalbitNpcs.StaffBus) to Life, `clockIn(taker, role) -> retiredNpcId or nil` and
  `clockOut(taker)`. Life gives back the NPC's jobs and parks it out of sight at the service door until clock out.
  A player who leaves the game is clocked out.
- builder4 (6b2), the stars: `Kit.Celeb.Stars`, keyed by stable ids (display names are fields): `han_seoah`,
  `oda_ryu`, `glitch_moon`, `lena_kwon`, `hexa`, `mara_jung`, `unbroken_gaeul`, `unbroken_ira`, `unbroken_haneul`,
  `unbroken_kaede`, `unbroken_suzu`. The album keys on these.
- builder4 (6b2), the cards: `ServerStorage.DalbitCeleb.CardGranted`, a BindableEvent fired with `(player, starId)`,
  once per player and star per session; the session's cards are the player attributes `Card_<starId>`.
  `Celeb.grant(player, starId, { restore = true })` (ServerScriptService.DalbitCeleb.Celeb) sets the attribute
  without firing, for restoring the album on join, if design1 wants that. Recorded in builder4's
  `docs/detail-notes/6b2/interfaces.md` items 8 and 9.
