# Brief 21 notes: HWA lower decor (builder1)

## Live state (updated 2026-10-31)
- Phase / step: brief 21 built in MOONLIGHT and recorded (DECISIONS b21-1 to b21-13, README, STATE,
  building.sums 57712 / 659635073). Waiting on the director's review and the user's save.
- Branch brief21-b1-r3, merged into main (a52e428 and on).
- Place: MOONLIGHT Lower/GlassBar, HwaExtras, HwaDetail swapped from main 1bb23c9; HwaDecor rebuilt from
  main a52e428 (the Seat fix). Backups in ServerStorage: B21Backup_GlassBar, B21Backup_HwaExtras,
  B21Backup_HwaDetail, B21Backup_HwaDecor; delete them after the review.
- Open, not this brief's: the live joints gate's coplanar half fails on 154 overlaps in Envelope.GlassLower*
  (glass against mullions and sills); 0 on the mock of main, so the live Envelope predates main's facade
  code. Reported to the director.
- Next brief (brief 22 item 7): only A5's live table setting (decision 43), from builder2's FoodModels pieces,
  plus builder2's Setting.equip / flairBuilder additions (interfaces.md on b2-food) and Kit.Food.Setting.<Slot>
  house-piece sizes.

## Tools (scratchpad, not in the repo)
zoom.py (lower-plan zoom renderer), dump.py (lower obstacles/targets in a box), scan.py (arc slice clearance),
walkmap.py (width-w walkability map) in the session scratchpad. Recreate them if they are lost: each is a few
lines importing render_plan.py.
