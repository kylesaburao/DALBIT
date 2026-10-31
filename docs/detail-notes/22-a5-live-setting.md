# Brief 22 A5 notes: the live table setting (builder1)

## Live state (updated 2026-10-31)
- Branch a5-b1, off b2-food and merging it as it moves; append-only, because TestPlace serves it (the director moves
  that checkout forward on request). Nothing is merged to main before builder2's b2-food lands.
- Code: ServerScriptService.DalbitFood.Setting (builder2's stub names, new insides), SettingLayout (pure),
  SettingModels; the Kit.Food.Setting block after Kit.Food. Offline: tests/setting.luau 7/7; builder2's food, eat and
  menu suites pass.
- Interface points agreed with builder2 (all five): Setting owns the table's spots (Setting.spot), the pieces live in
  Settings/<key> (Eat and refill read both folders, hasFood reads Tables only), the setting's banchan are the table's
  (orders and REFILL fill them), the place glass is FoodKind Glass at Fill 0 and keeps the model name SojuGlass (Eat
  counts sips by name), plateOf returns the shown (flair) plate, and register and seat prune destroyed parts.
- Trial: a Sonnet subagent's all-table fit check and captures in TestPlace (Edit, cleaned up after), then one Play
  run there for the flair and the runtime's sittings.
- MOONLIGHT order (6b1): builder3's B1, builder2's b2-food, then builder1: A5 with brief 21 items 14 and 17 (rebuild
  the scrolls only, one close capture) and brief 22 item 16 (rebuild Main/Dining and EastWing/Dining after checking
  the trial build differs from live only at the four booster chairs).

## How the layout works
Each grill's top is searched as a grid (Kit.Food.Setting.Pitch) round the grill, nearest first; a circle is free when
it is Gap clear of the grill's pan and rim and of every circle laid, and on the top when rays from Lift above meet a
level face within TopTolerance at its centre and Rays points round its rim. At the first sitting every seat's place is
planned (laid out, else mirrored, else over whatever is there), then the centre (the tool rest, the banchan, the lettuce
basket) takes the nearest free spots; deliveries take what is left (Setting.spot), and a ring past the rim when nothing
is. Setting.preview lays every seat for checks; Setting.report says how each place fitted.
