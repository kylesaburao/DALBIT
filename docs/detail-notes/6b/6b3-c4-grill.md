# C4: the Grill v2 piece record (6b3-C)

Writer: 6b3-C (b2). Readers: 6b3-B (the grill acts, CHEF), 6b3-E (the NPC routine), 6b3-A (the visuals). The spec is
brief 22 item 43 (`docs/prompts/22-6b1-food-loop.md`); the work is brief 31's 6b3-C. Every module is pure Luau under
`studio/services/ReplicatedStorage/DalbitFood/`, takes `cfg` (Kit.Food.Grill or Kit.Food.Stew) as a parameter and never
requires Kit. Each module's header comment is the full contract; this note collects what the readers need.

## Modules

| Module | Owns |
|---|---|
| `Grill` | The facade every caller requires: the record's mutations (place, placeStrip, flip, cut, take, adopt), step, replication, the NPC and staff steps. It re-exports the others. |
| `GrillPiece` | Types, the constant tables, reading a piece: stage, state, look, smoke, sizzle, pickable. |
| `GrillCuts` | Strips, cuts and grate room (slots). |
| `GrillFlare` | Flare-ups: fat seconds, start, boost, dousing. |
| `GrillGrate` | Grate dirt and the swap. |
| `GrillChef` | The CHEF tally. |
| `Stew` | The stew pot. |

The modules require each other with relative string requires (`require("./GrillPiece")`). That works offline. Roblox's
require-by-string should resolve it relative to the script, but that's unverified in this place: confirm it on the
first Rojo sync. If it fails, the fallback is `require(if script then script.Parent:WaitForChild(name) else "./" ..
name)` (as Tables does), which costs luau-analyze warnings.

## The piece record (`Grill.Piece`)

| Field | Type | Meaning |
|---|---|---|
| `id` | number | Unique on its grill. |
| `cut` | string | The menu item, for the model. |
| `cls` | string | A key of `cfg.Classes`. |
| `down` | 1 or 2 | The side facing down, which is the one cooking. |
| `downAt` | number | When that side went down. |
| `secs` | { number, number } | Each side's seconds as of `downAt`. |
| `frozen` | boolean | Taken off the grill, so it no longer cooks. |
| `strip` | number | The strip it came from (unique on its grill), or 0 for a piece placed whole. |
| `cutIndex` | number | 0 for a strip's first piece. A piece split off by the strip's nth cut has n. |
| `len` | number | Its share of the strip's length: 1 uncut, and 1 for a whole piece. |
| `slots` | number | The grate slots it takes. A whole piece takes its class's `Slots` (garlic and mushrooms 2), else 1 (`GrillCuts.slotsOf`). A strip takes `cfg.Strip.Pieces`, and its cuts share them by length. |
| `actor` | Actor? | The last to place or flip it. This drives the CHEF credit. nil means nobody. |
| `cutBy` | Actor? | The last to cut it. |
| `pos` | { x, z }? | Its centre on the grill plane, in the caller's frame (studs), when the caller gave one. |
| `axis` | { x, z, length }? | A strip piece's unit direction along its length, and its length in studs. |
| `boost` | { from, untilAt, rate }? | The flare-up over it. |
| `clean` | boolean? | Its burn is already counted as grate dirt. Server-local. |
| `plan`, `distracted`, `burnSeen` | | The NPC draws. Server-local, never encoded. |

`Actor` is `number | string`: a player's UserId, or an NPC's key. 0 or nil means nobody.

A class (`cfg.Classes[cls]`) has these fields:
- `Kind`: `Grill.KIND.Meat` or `Grill.KIND.Side`.
- `Fatty`: whether it feeds flare-ups.
- `Flip`: false for a one-sided class.
- `BrowningAt`, `DoneAt`, `DoneWindow`: as in 6b1.

## Rules

- **Times.** A side is burnt at DoneAt + DoneWindow + CharDelay. In Kit, meat is done at 20 s a side and burnt 20 s
  later: Thin and Thick are both DoneAt 20, DoneWindow 10, CharDelay 10.
- **Sides.** Kimchi and Garlic are one-sided (`Flip = false`). They're done at 15 s once their more-cooked side is
  done, and they need no flip. A flip loses nothing. Mushroom has `Flip = true` and 15 s a side. Every class burns if
  left. Staff help and the NPC step never flip a one-sided class: NPCs take it once it's done.
- **State.** `Grill.STATE` is Raw, Cooking, Done or Burnt. A class with Flip is Done when both sides are done, and
  Burnt when either side is burnt.
- **Strips and cuts.** `placeStrip` lays an uncut strip. `cut(grill, id, at, now, actor?)` splits the piece at `at`, a
  0..1 fraction along it from its start end (pos - axis x length / 2).
  - The piece keeps its id and the part before `at`. A new piece takes the rest.
  - Both pieces keep the side seconds, `down`, `downAt`, the boost and the actor.
  - So 3 cuts make 4 pieces, with cut indices 0 to 3.
  - A cut that would leave a part shorter than `Strip.MinPiece` returns nil and `REASON.Short`. A whole piece returns
    `REASON.Whole`.
- **Pickable.** `Grill.pickable(piece, cfg)` is false while a strip's piece is longer than `Strip.BiteMax` (0.4 of the
  strip), which `Grill.needsCut` reports. A quarter, or a slightly uneven quarter, can be picked; a half can't.
  - `Grill.take` doesn't check this. The caller checks pickable before a chopstick take.
- **Capacity.** A grill holds `cap = cfg.Capacity[size]` slots: Large 16, Small 8, Trench 8.
  - A bite or a whole piece of meat needs 1 slot, garlic or a mushroom slice 2 (its class's `Slots`). A strip needs `Strip.Pieces` (4).
  - Cuts never need room, because the pieces share the strip's slots.
  - So a 6-seat grill holds 4 strips or 16 bites, and a 2-seat or a trench section holds 2 strips or 8 bites.
  - `Grill.full(grill)` is true when not one slot is free. "Full spots stop glowing" maps to `Grill.fits(grill, slots)`
    for what the hand holds: `Strip.Pieces` for a strip, the class's slots for a whole piece. The spots' layout is C1's.
- **Flare-ups.** Only fatty classes (Thick: pork belly, galbi and the sets) count.
  - The grill banks the seconds a fatty piece has been on it. A flare starts at the exact moment those seconds reach a
    draw from `Flare.Every` (90 to 150 s), whatever the step spacing. No fat seconds count while a flare burns.
  - The flare is centred on a fatty piece drawn with rng, and lasts `Flare.Lasts` (10 s). It covers pieces whose `pos`
    is within `Flare.Radius` of that piece's `pos`. If the seed piece has no `pos`, the flare covers only the seed.
  - A covered piece's down side cooks at `Flare.Rate` (2x) over `[max(boost.from, downAt), min(now, boost.untilAt)]`.
    That's analytic, with one boost segment per piece, because one flare burns at a time per grill.
  - A piece placed or flipped into a live flare gets the boost from that moment. A piece flipped to a `pos` outside the
    flare loses it.
  - `Grill.douse(grill, now)` (water) ends the flare and every boost at `now`.
- **Grate dirt.** Each burnt piece adds `Dirt.PerBurnt` once, whether it's still on the grate or was taken off since
  the last swap.
  - `Grill.needsSwap(grill, now)` is true at `Dirt.SwapAt` (3).
  - `Grill.grime(grill, now)` gives 0..1 for the grate's darkening.
  - `Grill.swapGrate(grill, now)` clears the dirt. Burnt pieces still on the grate don't count again.
  - A burnt piece adopted from another grill doesn't count on the new grate.
- **CHEF tally.** `Grill.chefTally(pieces, now, cfg)` returns `{ [actor] = { grilled, burnt } }` over the pieces it's
  given. Pass the meal's plated pieces and the grill's own.
  - A Done meat piece counts as grilled for its `actor`, and a Burnt one as burnt for its `actor`.
  - The actor is the last to place or flip the piece. So a burnt piece counts against whoever last placed or flipped
    it, and a piece a tablemate rescued (flipped) and finished counts for them.
  - A cut doesn't change the actor. A flip or adopt with no actor (staff help, old callers) keeps it.
  - Sides, pieces with no actor, and raw or cooking pieces don't count.
  - `Grill.chefEarns(entry, minGrilled)` is true for at least `minGrilled` grilled and none burnt. C7 gives the 3.
- **The look and the sizzle.** `Grill.look(piece, now, cfg)` returns a record:
  - `look`: one of `Grill.LOOK`. Raw is a raw pink top. Edges means the down side is browning, which shows at the rim.
    Flipped means a browned side is up after a flip. Golden means done. Burnt means black.
  - `top`, `topFraction`: the up side's stage and fraction, as FoodTone stage names (`Grill.STAGES`).
  - `edge`, `edgeFraction`: the down side's stage and fraction, for the rim. A one-sided class shows its cooked side on
    both faces.
  - `wisp`: true when burnt, for the smoke wisp.
  - `sizzle`: the piece's level. It's loud on landing (`SizzleRaw`), full just before done, softer once the down side is
    done (`SizzleDone`), and quieter still once burnt (`SizzleBurnt`).
  - The client feeds the stages to `FoodTone.part` as it does today. No numbers are shown to players.

## Grill API (`Grill.`)

```
new(size, cfg) -> GrillRecord
place(grill, cut, cls, now, actor?, pos?) -> Piece?, REASON?
placeStrip(grill, cut, cls, now, actor?, pos?, axis?) -> Piece?, REASON?
flip(grill, id, now, actor?, pos?) -> Piece?
cut(grill, id, at, now, actor?) -> Piece?, REASON?
take(grill, id, now) -> Piece?
adopt(grill, piece, now, actor?, pos?) -> Piece?, REASON?
find(grill, id) -> Piece?;  full(grill) -> boolean;  used(grill) -> number;  fits(grill, slots) -> boolean
needsCut(piece, cfg), pickable(piece, cfg), isSide(piece, cfg) -> boolean
times(cls, cfg) -> { browning, done, burnt };  sideSeconds(piece, side, now);  stage(piece, side, now, cfg) -> STAGE, f
tone(piece, side, now, cfg);  state(piece, now, cfg) -> STATE;  look(piece, now, cfg) -> Look
smoke(pieces, now, cfg);  sizzle(pieces, now, cfg)
step(grill, now, rng) -> { { kind = EVENT.x, at } }
douse(grill, now) -> boolean;  flare(grill, now) -> Flare?
dirt(grill, now), grime(grill, now), needsSwap(grill, now), swapGrate(grill, now)
chefTally(pieces, now, cfg) -> { [Actor]: { grilled, burnt } };  chefEarns(entry, minGrilled) -> boolean
encode(piece), decode(attrs);  encodeGrill(grill, now), decodeGrill(attrs) -> { flare?, grime, needsSwap }
npcStep(grill, now, rng, cfg) -> { { kind = ACTION.x, id, side?, at? } };  helpStep(grill, now, cfg) -> Action?
```

These are the constant tables:
- `STAGE`, `STAGES`, `STATE`, `KIND`, `LOOK`.
- `EVENT`: FlareStart, FlareOut, SwapGrate.
- `REASON`: Full, Short, Whole.
- `ACTION`: Flip, Take, Burn, Cut.
- `ATTR` and `GRILL_ATTR`.

The record keeps the cfg it was made with (`grill.cfg`) for its own bookkeeping.

The NPC step adds `ACTION.Cut` with `at = Strip.NpcCutAt` (0.5). A diner cuts a long piece once it would take it, and
halves twice, which makes 4 even pieces. The caller applies each action with the NPC's key as the actor.

## Stew API (`Stew.`)

```
new(now, cfg) -> Pot                 level(pot, now, cfg)          spoons(pot, now, cfg)      fill(pot, now, cfg)
state(pot, now, cfg) -> STATE        scorchAt(pot, cfg) -> number?  spoon(pot, now, cfg) -> ok, REASON?
water(pot, now, cfg) -> ok, REASON?  setBurner(pot, on, now, cfg)   needsClear(pot, now, cfg)
step(pot, now, cfg) -> { { kind = EVENT.ClearPot, at } }           encode(pot), decode(attrs)
```

- `Pot` is `{ level, at, on, scorched, clearRaised }`, and it's analytic.
- On its burner the level falls 1 every `LossEvery` (60 s).
- The spoonfuls a diner can take are the level rounded up.
- `spoon` takes 1. `water` adds `WaterAdds` (2), up to `Spoonfuls` (8).
- At 0 on the burner the pot is Scorched, whether it boiled dry or was eaten to the bottom. It stays scorched, and water
  doesn't bring it back.
- Emptied off the burner, the pot is Empty.
- The constant tables are `STATE` (Simmering, Off, Empty, Scorched), `REASON` (Empty, Scorched), `EVENT` and `ATTR`.

## What the caller posts

- **SwapGrate:** when `Grill.step` returns `EVENT.SwapGrate` (once until the next `swapGrate`). The job's completion
  calls `Grill.swapGrate(grill, now)`.
- **ClearPot:** when `Stew.step` returns `EVENT.ClearPot` (once per pot), for Scorched or Empty. The server removes the
  pot, and the menu can reorder it.
- **Flames:** `EVENT.FlareStart` and `EVENT.FlareOut` are for the flames' visual and sound. The flare's spot is also
  on the grill Part's attributes.

## Attributes

These go on a piece's Part (`Grill.ATTR`). Every key is always encoded, so a re-encode clears an old value.
- PieceId, Cut, Class, Down, DownAt, Secs1, Secs2, Frozen: as in 6b1.
- StripId, CutIndex, PieceLen, PieceSlots.
- GrillActor and GrillCutBy: 0 for nobody.
- BoostFrom, BoostUntil, BoostRate: rate 1 when no flare is over the piece.

A 6b1 Part's eight attributes still decode as a whole piece. `pos` and `axis` aren't encoded: the Part's CFrame carries
the lie.

These go on the grill Part (`Grill.GRILL_ATTR`), from `encodeGrill(grill, now)`:
- FlareFrom and FlareUntil: both 0 with no live flare.
- FlareSpot, FlareX, FlareZ, FlareRadius.
- Grime (0..1) and NeedsSwap.

These go on a stew pot's Part (`Stew.ATTR`): StewLevel, StewAt, StewOn, StewScorched.

## Kit

- `Kit.Food.Grill` keys: `Classes` (Thin, Thick, Kimchi, Garlic, Mushroom; Garlic and Mushroom carry `Slots`), `CharDelay`, `BurntDeepen`, `Capacity`,
  `SmokeDone`, `SizzleRaw`, `SizzleDone`, `SizzleBurnt`, the NPC values, `HelpAfter`, and these sub-tables:
  - `Strip { Pieces, BiteMax, MinPiece, NpcCutAt }`.
  - `Flare { Every, Lasts, Radius, Rate }`.
  - `Dirt { PerBurnt, SwapAt }`.
- `Kit.Food.Stew`: `{ Spoonfuls, LossEvery, WaterAdds }`.

The menu's mapping of garlic and mushrooms to the new classes (`Kit.Food.Table.GrillClass`) isn't part of this contract.
