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
- MOONLIGHT Play check (main 239b5406, a Sonnet subagent): a real sitting at GrillTable_100_229 laid the diner's place
  and the centre (12 entries, Plate and SojuGlass with the seat, 111 of 114 empty-setting parts hidden, the number
  kept); a thick 8-piece meat plate from Setting.spot on Large GrillTable_80_229 sat 2.93 from the pan's centre at its
  nearest point (rim edge 1.392); trench sections Communal_1 (4 stools: 4 places, 6 banchan) and Communal_11 (2 stools:
  2 places, 3 banchan) all laid; no Setting, TableItems or TableDetail warnings. Captures docs/food-captures/a5/
  moonlight-*.png. Flair waits for 6c in MOONLIGHT (no flair system there yet).

## How the layout works
Each grill's top is searched as a grid (Kit.Food.Setting.Pitch) round the grill, nearest first; a circle is free when
it is Gap clear of the grill's pan and rim and of every circle laid, and on the top when rays from Lift above meet a
level face within TopTolerance at its centre and Rays points round its rim. At the first sitting every seat's place is
planned (laid out, else mirrored, else over whatever is there), then the centre (the tool rest, the banchan, the lettuce
basket) takes the nearest free spots; deliveries take what is left (Setting.spot), and a ring past the rim when nothing
is. Setting.preview lays every seat for checks; Setting.report says how each place fitted.
