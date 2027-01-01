# Brief 93 items 105 and 107

**Pass for the offline branch review.** No open findings in the reviewed code. I compared `254556534..2a7f9107c` on `r93-four-build`, including `cce70d7bc`, `44575f83c` and `e9ea2518a`. The 12 reviewed paths matched the pool tip `e9ea2518a`. The requirements are in `docs/prompts/93-residence-detail.md:313,315`.

## Seating and exceptions

- `studio/npc/client/SeatClient.client.luau:25–32` binds only `SitPrompt` and `ResidenceSeatOffer`. `studio/services/ReplicatedStorage/DalbitShared/SeatOffers.luau:19–63` turns off both Enabled and ClickablePrompt, watches server changes and restores current availability on return to touch. The custom click handler checks both fields in `studio/player/client/HousePrompts.client.luau:155–168`. No separate acquisition key binding surfaced. The server still validates presses for mobile.
- The input rule uses capabilities. Touch with both keyboard and mouse, VR and non-touch clients get walk-on seating. A tablet reporting both peripherals therefore gets the same behavior as a touchscreen laptop. Touch with just one of those peripherals retains the prompts.
- Ordinary seats in the Building, district and Seoul retain their native touch behavior. Apartment sleep, soak, recline and paired controls use the separate occupant choice tag. The server checks the actual seat occupant and player ID. Menu, lift, work, drawer and booth labels keep their own handling.
- A held ECLIPSE booth denies ordinary players walk-on entry. The server checks the live booth registration, claim, availability, VIP or staff status, leg contact, body position and jump or exit state before seating. The hold only restores touch it suppressed. See `studio/npc/VipBooths.server.luau:71–158` and `studio/npc/VipSeats.luau:53–79`.
- **Sky car exception.** Free player-operated car seats require FLY or RIDE authorization. Fleet seats block entry while locked or held. The cars have separate boarding actions outside the ordinary seat roots. See `studio/services/ServerScriptService/DalbitSkyCar/SkyCarBuild.luau:4–6`, `SkyCarPilotSeats.luau:106–112,175–180` and `SkyCarCar.luau:207–216`.
- The joined Seoul tower data contains 269 seats, 55 in GUST and 214 in SkyGate. None carries the decor flag that disables touch. I confirmed the generated group ancestry for the 42 GUST and 192 SkyGate seats buried inside their boards. `studio/npc/TowerSeats.luau` lifts the existing fixed invisible seats to 0.02 studs above those boards. The fixture checked the unchanged horizontal centers, orientation, repeat registration and restoration.

## Resolved during review

Low. At `44575f83c`, `studio/npc/client/SeatClient.client.luau:82–83` used `session:add(character)`. The child scope exposes clean(), while `studio/services/ReplicatedStorage/DalbitShared/Scope.luau:50–61` looks for Disconnect or Destroy. A direct Luau probe left one child callback registered after teardown. In `e9ea2518a`, SeatClient lines 85–96 explicitly clean the child and guard late character loads. I reran the expanded client fixture and verified release while seated.

## Checks and limits

- `git diff --check` passed on all 12 scoped paths. `git merge-base --is-ancestor e9ea2518a 2a7f9107c` passed.
- At the final branch check, `fd922a3a3` had the same 12 paths. Its new shoe bench in `studio/build/Build/Residence93ShoeBench.luau:112,136–147` uses the residence seat tag, requires contact and collision, and rejects surrounding blocking parts.
- Direct `luau` runs in `studio/npc/tests/` passed all 25 seatprompts, 36 seatgroups and 13 vipbooth cases.
- I ran `seat_offers.luau`, `residence93_seating.luau` and `tower_seats.luau` in Luau with their header dependencies supplied in memory. All passed. I separately counted seats and checked parent rows using the joined `SeoulPlanTowers` module.
- An in-memory Luau probe ran the server's isVip, active and step functions with mock inputs in 20 cases. VIP, staff and a descending eligible player were admitted. The 17 negative cases included an ordinary player, a replaced claim, a retired booth, jump, recent exit and out-of-bounds contact.
- This was an offline runtime review. Actual touch events, avatar movement to every seat, hardware input reporting, engine key dispatch and streaming timing remain unverified. I used no Studio, Play, captures or workspace-wide checks.
