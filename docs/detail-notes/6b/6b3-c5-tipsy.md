# C5 Tipsy events and levels (draft, b1, 6b3-D)

To be folded into `docs/detail-notes/6b/interfaces.md` "C5 Tipsy" by its owner, b2. Rules: brief 22 item 43 and
brief 31 6b3-D. Values: `Kit.Food.Tipsy`. Pure machine: `ReplicatedStorage.DalbitPlayer.Tipsy`
(`studio/player/client/Tipsy.luau`; its header is the full contract; tests `studio/player/tests/tipsy.luau`).

## The drink source (B, b2's Eat)
- Eat fires `ServerStorage.DalbitFood.Drink` (BindableEvent) on every alcoholic sip or swig:
  `(model, Tipsy.Drink)`, the event `{ kind, shots, at, drink? }`:
  - `kind`: the held `Hand` drink kind (Glass, Cup, Bottle). Tipsy doesn't read it.
  - `shots`: already weighed by the sender, before the quick factor. Eat weighs by the menu item with
    `Tipsy.shotsFor(Kit.Food.Tipsy, item, servings)` (`Kit.Food.Tipsy.Shots`: a soju shot 1, a beer or somaek 2), and
    splits a glass over its sips (`Kit.Food.Eat.Sips`), so a soju glass is 2 events of 0.5. **Tipsy trusts `shots`
    as sent**; the weights table is Kit's for the senders to read.
  - `at`: server time (`workspace:GetServerTimeNow()`).
  - `drink` (b2, agreed): each sip carries `Hand.ref(key, id)` plus the glass's pour count, so the id is unique per
    fill; a swig sends none. Tipsy decides the quick factor at a drink's first sip and keeps it for its other sips,
    so a beer in five sips counts 2, not 1 + 4 x 1.5. An event without an id is a whole drink of its own.
- Non-alcoholic drinks and water never fire `Drink`. The chaser (water within `Kit.Food.Eat.ChaserWindow` s of a
  shot) fires `ServerStorage.DalbitFood.Chaser (model)`: the tracker plays the chaser relief on that model. It
  never lowers the level and doesn't touch the decay clock.

## The tracker (D4, b1; server, `ServerScriptService.DalbitPlayer.TipsyTracker`, `studio/player/TipsyTracker.server.luau`)
- The names are Kit's: `ServerStorage.<Kit.Food.Tipsy.Folder>` (= `Kit.Food.Eat.ServerFolder`) holds the BindableEvents
  `<Kit.Food.Tipsy.DrinkEvent>` and `<Kit.Food.Tipsy.ChaserEvent>`; the food runtime makes them, and the tracker binds them
  as they appear (no wait, no polling).
- Listens to `Drink` and `Chaser`. Keeps one `Tipsy.State` per character Model, a player's character and an NPC's
  model alike, dropped when the model goes.
- On `Drink`: `Tipsy.drink(state, Kit.Food.Tipsy, event)` -> `(level, counted)`; counted 0 means the event was bad
  (non-finite or non-positive shots) and the tracker warns. It writes the level when it changes, then sets one timer
  to `Tipsy.nextDrop(state, rules, now)` and on it calls `Tipsy.settle` and writes again. Each timed drop's server
  time goes to the model's `Kit.Food.Tipsy.DropAtAttribute` (`TipsyDropAt`), removed with no drop to come, and the
  current shots to its `Kit.Food.Tipsy.ShotsAttribute` (`TipsyShots`, a number above 0), removed at none (a drop to
  sober, a settle, the model forgotten). Both are written only when they move, on every counted drink, drop and
  settle.
- It is the only writer of `Kit.Food.Tipsy.LevelAttribute` (`TipsyLevel`, a number 0 sober to 4) on the model.
  A respawned character starts at 0.

## The level and the decay
- Levels (cumulative `Kit.Food.Tipsy.Steps` = 3, 2, 2, 1): 1 TIPSY at 3 shots, 2 MERRY at 5, 3 WOBBLY at 7,
  4 SPINNING at 8. Shots stop at 8.
- Quick: a drink whose first sip comes at most `QuickWindow` (30) s after the previous drink's last sip counts
  `QuickFactor` (1.5) for all its sips.
- Decay: at TIPSY or above, each `DecayPeriod` (30) s without a counted `Drink` event lowers one level; each drop
  starts the next period. A drop to level L >= 1 leaves the shots `DropMargin` (0.5, under the smallest drink's
  shots, asserted in Kit) under level L + 1's threshold ("near the top of that level", the user), so one more drink
  is straight back up. The drop from TIPSY to sober clears the shots to 0, so level n is sober exactly n periods
  after the last counted drink (SPINNING in 2 minutes).
- Settle: shots that never reached TIPSY (level 0) clear after `SettlePeriod` (90, asserted over `DecayPeriod` in
  Kit) s without a counted `Drink` event, so paced drinks more than a `DecayPeriod` apart still build to TIPSY (brief
  37 answer 126). `Tipsy.nextDrop` gives that time at level 0, and the tracker's timer and `DropAtAttribute` follow
  it.

## Readers
- The drinker's indicator ring (brief 37 answers 127 to 129) is a continuous meter, read on the client through
  `TipsyClient.amount()` = `Tipsy.amount(rules, TipsyShots, TipsyLevel, TipsyDropAt, workspace:GetServerTimeNow())`,
  0 to 1:
  - the fill is shots over SPINNING's threshold (the sum of `Steps`), and from now to `dropAt` it moves linearly
    toward the shots that drop or settle leaves (`DropMargin` under the level's threshold from level 2 up, 0 from
    TIPSY and for shots below it, over that level's `DecayPeriod` or `SettlePeriod`);
  - so it rises at once on a counted drink, drains smoothly, is continuous at each drop and reaches 0 exactly when
    sober (SPINNING in `#Steps` x `DecayPeriod`). No shots gives 0; a missing or non-finite `dropAt` or clock gives
    the undrained share.
  - `TipsyClient.activeChanged(fn)` calls `fn(true)` when `TipsyShots` goes from none to some (the first counted
    drink: the indicator appears) and `fn(false)` when it clears (the indicator fades); not on subscribing. The four
    dots still follow `TipsyLevel` (`TipsyClient.changed`).
- Every client reads `TipsyLevel` on any character (absent = 0) and asks
  `Tipsy.effects(Kit.Food.Tipsy, level, reduceMotion) -> { Cheeks, Hiccups, Sway, Blur, Walk, Swirl }`:
  gates `Kit.Food.Tipsy.Effects` (cheeks 1, hiccups 2, sway 2, blur 3, walk 3, swirl 4). `reduceMotion` is the
  viewer's own `Kit.Food.Tipsy.ReduceMotion` player attribute (`Kit.Motion.ReduceMotion`); it turns off
  `MotionEffects` (sway, blur, swirl, which only the drinker's own screen shows) and keeps the cheeks, hiccups and
  the walk. Others see only the cheeks, the walk and the hiccups; no label.
- NPCs (E, 6b3-E): the routine's drinks go through the same path as a player's, by firing `Drink` with the NPC
  model (build the event with `Tipsy.event(rules, kind, item, at, servings?, drink?)`), so the tracker owns their
  level too. The walk and cheeks read `npcModel:GetAttribute(Kit.Food.Tipsy.LevelAttribute)` and
  `Tipsy.effects(rules, level, false).Walk` / `.Cheeks` (NPCs have no REDUCE MOTION; the walk is not a motion
  effect). The wobbly walk swaps the walk animation only; the path and lift rides are unchanged and must still
  arrive.
