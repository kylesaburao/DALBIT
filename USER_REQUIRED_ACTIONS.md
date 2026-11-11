# User required actions

Things only the user can do: uploading assets, creating Roblox items and passing their ids
back. Saving and publishing the place are not listed here. The director keeps this file
current; builders tell the director when an item becomes ready or is done, and the director
moves it.

How to upload animations: the folder named below syncs by Rojo into MOONLIGHT's
`ServerStorage.DalbitAnims`. Right-click each KeyframeSequence there, use Save to Roblox under the
DALBIT group, and send the director each animation's name and id.

## Ready now

Brief 61 (monetization, for mb1): create these on the Roblox Creator Dashboard for MOONLIGHT, then send m1 each one's id
by name. Icons follow later (we render them once a test place is open); create them without icons now.

Game passes (name / Robux / description):
- VIP / 499 / The gold VIP title, the VIP set (gold moon chopsticks, gold moon cup, VIP crescent pin, midnight velvet scarf), 1.5x MOON from play, a free confetti moment every day and first call on the ECLIPSE VIP booths.
- DOUBLE MOON / 299 / Earn 2x MOON from everything you do in MOONLIGHT. 3x with VIP.
- GIFT PASS / 99 / Gift premium items to anyone in your server.
- PHOTO EXTRAS / 149 / Six photo filters, four frames and the MOONLIGHT stamp for photo mode.

Developer products (name / Robux / description):
- 500 MOON / 99 / 500 MOON for the MOONLIGHT shop.
- 1,650 MOON / 249 / 1,500 MOON plus 150 bonus.
- 6,250 MOON / 699 / 5,000 MOON plus 1,250 bonus.
- DRONE SHOW / 99 / Start a drone show over the skyline for the whole server.
- CONFETTI / 25 / Fire a confetti burst over the ECLIPSE floor.
- JADE TONGS / 49 / Grill tongs with carved jade handles.
- OBSIDIAN CHOPSTICKS / 49 / Black chopsticks with a softly lit seam.
- GOLD-LEAF GRILL PLATE / 79 / A grill plate finished in gold leaf.
- STARLIGHT SHADES / 79 / Shades with glinting lenses.
- NEON FAN / 79 / A hand fan edged in neon.
- AURORA SCARF / 99 / A scarf whose colour slowly drifts.
- LANTERN UMBRELLA / 99 / An umbrella with a paper lantern glow.
- FIREWORK CHEERS / 99 / An emote that ends in a burst of fireworks.
- HOLO LIGHTSTICK / 149 / A shimmering lightstick that pulses on the beat in ECLIPSE.
- MOON HALO / 199 / A softly glowing ring above your head.
- SKY STEP / 199 / A dance that steps across the sky.
- FLOAT / 199 / A dance that drifts as if weightless.

Brief 61 animations (for mb1, the premium line): `ServerStorage.DalbitAnims.premium` (repo `studio/anim/out/premium`,
main 1d4e109d). Save each to Roblox under its own name and send m1 the three ids by name: SkyStep, Float,
FireworkCheers.

Brief 61 cosmetic meshes, batch 1 (the VIP set, for mb3): `/Users/kyle/Documents/MOONLIGHT/uploads/cosmetics-vip/`, 20
files (7 .fbx meshes, 13 .png images). The easiest way: in Studio (MOONLIGHT), View > Asset Manager > Bulk Import, select
all 20 files, upload under the DALBIT group; then right-click each and Copy Asset ID. Images must be sent as Image ids,
not Decal ids (a Creator Dashboard decal upload gives a Decal id, which won't work). Fill the id column of
`upload_list.md` (or `.tsv`) in that folder and tell m1; the names must match the list.

Brief 61 cosmetic meshes, batch 2 (8 premium items, for mb3): `/Users/kyle/Documents/MOONLIGHT/uploads/cosmetics-premium/`,
42 files (21 .fbx, 21 .png), the same way as batch 1 (Studio Bulk Import, Image ids not Decal ids, fill the id column of
`upload_list.md`). The 4 swatches listed as already uploaded come from batch 1 and aren't in this folder.
Plus the MOON HALO add-on in the same folder: 3 files (HaloGlow.fbx, HaloGlass.fbx, HaloGlassColor.png), with ids in
`upload_list_moon_halo.md`.

## Coming (not ready yet)

- Brief 61 role passes (BARTENDER PASS 149, CHEF PASS 199, DJ PASS 299): wait for the strategy proposal's answers
  (item 39), which may change them.
- Brief 61 icons for every pass and product: once a test place is open for the renders.
- Brief 61 cosmetic meshes, later batches (the premium line, the 4 new items, then the shop by slot): after each look review.

## Done

Stadium floor pool image (2026-11-06, brief 46 item 56): `SoftRadialGlow`, image id 138008987916418, uploaded by the user; goes in `Kit`'s `PatchImage`.

Living photocards (2026-11-01, for b1, celebrity visits): 11 looped portrait poses in
`ServerStorage.DalbitAnims.portraits` (repo `studio/anim/out/portraits`). Save each to Roblox under its own name and
send the director the 11 ids by name. Uploaded by the user 2026-11-01; wired in Kit.Celeb.Living.Anim (main 84c3d8b2).

| Animation | Id |
|---|---|
| PortraitFingerHeart | 87968332893596 |
| PortraitCheekV | 113807122993736 |
| PortraitChinRest | 118336009420592 |
| PortraitHeartOverhead | 122251989721768 |
| PortraitHeldWave | 90015877192352 |
| PortraitLookBack | 90449761131320 |
| PortraitHeadsetFist | 121668557408038 |
| PortraitHelmetCarry | 107482390827504 |
| PortraitHandOnHip | 98966701139667 |
| PortraitArmsCrossed | 112364690208796 |
| PortraitHeadphoneHand | 117356499470768 |

Food-tool hold (2026-11-01, brief 37 answer 130, for b2, food and ordering): `ServerStorage.DalbitAnims.tools` (repo
`studio/anim/out/tools`). Save each to Roblox under its own name and send the director both ids by name. Uploaded by the user
2026-11-01; wired in Kit.Npc.Anim (main ac8b894e).

| Animation | Id |
|---|---|
| HoldFoodChest | 107351782225926 |
| HoldFoodChestLeft | 89440505933468 |

Brief 34 (2026-10-31; ids sent to b3, b4 and b5; uploaded under the DALBIT group).

| Animation | Id |
|---|---|
| SeatLeanBack | 125056385163316 |
| SeatCrossLegs | 79664252472524 |
| SeatChinRest | 95661740797183 |
| SeatArmOverBack | 124760329345704 |
| OverarmThrow | 76378515140785 |
| UmbrellaWalk | 98268915629432 |
| HandOverHeadWalk | 131001265014413 |
| GuitarStrum | 85258093236611 |
| GriddleFlip | 123058126239449 |

Food (2026-10-31; ids sent to builder2). LiftUnload was uploaded twice and both copies are identical (the director compared their keyframes); 90056434213127 is the one used and 85477088676797 is a spare.

| Animation | Id |
|---|---|
| TongsPlace | 102197392917403 |
| TongsFlip | 72955565669869 |
| ScissorsCut | 101399880492447 |
| SsamWrap | 106194180692760 |
| ChopsticksPick | 82079465025653 |
| TraySetDown | 73105878603197 |
| PlateClear | 113797816580422 |
| GrateSwap | 140708644501200 |
| CheckPresent | 133421120452527 |
| PourTwoHanded | 124778643591311 |
| LiftLoad | 76729743175625 |
| LiftUnload | 90056434213127 |
| BurnLaugh | 97728678585902 |
| FanSmoke | 80964402853649 |
| FirstBiteNod | 116969496419219 |

Celeb (2026-10-31; ids sent to builder4).

| Animation | Id |
|---|---|
| CartPour | 89673473474434 |
| CartLadle | 85347343839333 |
| CartWipe | 73575867050503 |
| GlassHold | 139380522162708 |
| StarWave | 86989254378405 |
| AutographSign | 113283349740883 |
| PhotoPose | 104807991825243 |
| GuardScan | 108809290126081 |
| PaparazziShoot | 94570867093003 |
| FanCheer | 102610367243829 |

Shop (2026-10-31; ids sent to builder5).

| Animation | Id |
|---|---|
| Tutting | 71231238959226 |
| Waacking | 139178943368208 |
| ShuffleKick | 115470848718728 |
| HeelTurn | 81597278917072 |
| SteelStomp | 75372414344303 |
| HardstyleKick | 102176882371922 |
| FingerHeart | 87586670568866 |
| CapFlick | 81533317656630 |
| DeepBow | 73706683992360 |
| CheersToAll | 136276114883198 |

UMBRA FOUND badge (2026-10-31; id sent to builder5): 272749317585306.
