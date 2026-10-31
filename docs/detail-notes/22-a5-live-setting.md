# Brief 22 A5 notes: the live table setting (builder1)

## Live state (updated 2026-10-31)
- On main as a scripts merge (no Building part changes: the offline build's fingerprint equals main's). Branch a5-b1
  stays append-only while TestPlace serves it; the SettingModels stub at its old ServerScriptService path goes at 6c1's
  merge.
- Code: ServerScriptService.DalbitFood.Setting (lays TableItems entries), SettingLayout (pure); ReplicatedStorage.
  DalbitFood.SettingModels and SettingRecipes (the clients' Utensils, Dish, ToolRest, Basket); the Kit.Food.Setting
  block. Offline: tests/setting.luau 9/9; builder2's food, eat, tabledetail, interact, menu suites pass.
- TestPlace (a5-b1 0b1e6b91, Sonnet subagents): every place laid at the 2-, 4- and 6-tops, the sobans (the west one
  with its SobanSetting registered) and the terrace; nothing missing; a delivered meat plate's nearest corner 2.04 or
  more from a Large pan's centre (rim edge 1.39). Captures in docs/food-captures/a5/ (item22-*).
- Not covered there: the trench sections (TestPlace's build has no SettingOf marks) and flair (no 6c system in
  TestPlace); both come with a MOONLIGHT Play check.

## How the layout works
Each grill's top is searched as a grid (Kit.Food.Setting.Pitch) round the grill, nearest first; a circle is free when
it is Gap clear of the grill's pan and rim and of every circle laid, and on the top when rays from Lift above meet a
level face within TopTolerance at its centre and Rays points round its rim. At the first sitting every seat's place is
planned (laid out, else mirrored, else over whatever is there), then the centre (the tool rest, the banchan, the lettuce
basket) takes the nearest free spots; deliveries take what is left (Setting.spot), and a ring past the rim when nothing
is. Setting.preview lays every seat for checks; Setting.report says how each place fitted.
