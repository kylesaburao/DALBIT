# 6b3-G: the parts each food-loop animation keys (G3)

For 6b3-A (the hand's IK arm) and 6b3-0's contract C2. Read from `studio/anim/build_anims.py` (the `keys` of
`NPC_ANIMATIONS`, `FOOD_ANIMATIONS`, `CELEB_ANIMATIONS` and `DINING_ANIMATIONS`), not from the README. A pose
named after a part drives the joint that connects it to its parent: `UpperTorso` is the Waist, `Head` the Neck,
`<Side>UpperArm` the shoulder, `<Side>LowerArm` the elbow, `<Side>Hand` the wrist. A part not listed has no
Pose in the file (its parents are Weight 0 containers), so the lower-priority track (the default sit, idle or
walk) or the IK keeps it. Every file is Priority Action.

## The rule

While the hand is active, the IK owns the hand-side arm: `RightUpperArm`, `RightLowerArm` and `RightHand` by
default, the `Left` three with LEFT-HANDED on. An animation that keys any of those three on the hand's side
plays only on NPCs, or on a player with the hand idle or paused. ToastRaise and Swig (and their L mirrors)
are made for the player: they play with the IK paused for their length, and the right-handed player plays
ToastRaise and Swig, the LEFT-HANDED one ToastRaiseL and SwigL.

Columns: **Right hand** and **LEFT-HANDED** say whether the animation may play on a player while the hand is
active with that setting. "yes" means it keys none of that side's three arm parts; "IK paused" means it keys
them and is made to play with the IK paused; "no" means NPCs only, or the hand idle or paused.

## The Dining set (6b3, `out/Dining`)

| Animation | Keys | Right hand | LEFT-HANDED |
| --- | --- | --- | --- |
| HiccupHop | UpperTorso, Head | yes | yes |
| ChaserRelief | UpperTorso, Head | yes | yes |
| TipsySway | UpperTorso, Head | yes | yes |
| WobblyWalk | every part (HumanoidRootPart, LowerTorso, UpperTorso, Head, both arms' UpperArm, LowerArm, Hand, both legs' UpperLeg, LowerLeg, Foot) | no (walking; see below) | no (walking) |
| ToastRaise | UpperTorso, Head, RightUpperArm, RightLowerArm, RightHand | IK paused | no (play ToastRaiseL) |
| ToastRaiseL | UpperTorso, Head, LeftUpperArm, LeftLowerArm, LeftHand | no (play ToastRaise) | IK paused |
| Swig | UpperTorso, Head, RightUpperArm, RightLowerArm, RightHand | IK paused | no (play SwigL) |
| SwigL | UpperTorso, Head, LeftUpperArm, LeftLowerArm, LeftHand | no (play Swig) | IK paused |
| FeedTablemate | UpperTorso, Head, both arms' UpperArm, LowerArm, Hand | no | no |
| SpoonStew | UpperTorso, Head, both arms' UpperArm, LowerArm, Hand | no | no |

WobblyWalk plays only while walking, when the hand is not active (the hand is active seated, or standing still
within reach of an Open table). It keys both arms, so over a drink carried while walking it fights a held-drink
arm pose of the same priority: the script that holds the drink gives that arm the higher weight or Action2, as
GlassHold does over a dance.

## The food set (6b1, `out/Food`)

Every one keys the same eight parts: UpperTorso, Head, LeftUpperArm, LeftLowerArm, LeftHand, RightUpperArm,
RightLowerArm, RightHand. So none may play on a player while the hand is active, with either setting.

| Animation | Body | Right hand | LEFT-HANDED |
| --- | --- | --- | --- |
| TongsPlace | seated | no | no |
| TongsFlip | seated | no | no |
| ScissorsCut | seated | no | no |
| SsamWrap | seated | no | no |
| ChopsticksPick | seated | no | no |
| BurnLaugh | seated | no | no |
| FanSmoke | seated | no | no |
| FirstBiteNod | seated | no | no |
| TraySetDown | standing | no | no |
| PlateClear | standing | no | no |
| GrateSwap | standing | no | no |
| CheckPresent | standing | no | no |
| PourTwoHanded | standing | no | no |
| LiftLoad | standing | no | no |
| LiftUnload | standing | no | no |

## The restaurant set (6a, `out/`)

| Animation | Body | Keys | Right hand | LEFT-HANDED |
| --- | --- | --- | --- | --- |
| Eat | seated | UpperTorso, Head, both arms | no | no |
| Drink | seated | UpperTorso, Head, both arms | no | no |
| Chat | seated | UpperTorso, Head, both arms | no | no |
| Laugh | seated | UpperTorso, Head, both arms | no | no |
| Toast | seated | UpperTorso, Head, both arms | no | no |
| Grill | seated | UpperTorso, Head, both arms | no | no |
| Bow | standing | UpperTorso, Head, both arms | no | no |
| Cook | standing | UpperTorso, Head, both arms | no | no |
| Pour | standing | UpperTorso, Head, both arms | no | no |
| CarryTray | standing | LeftUpperArm, LeftLowerArm, LeftHand | yes | no |
| Tablet | standing | Head, both arms | no | no |

"Both arms" is each side's UpperArm, LowerArm and Hand.

## The Celeb set (6b2, `out/Celeb`)

| Animation | Body | Keys | Right hand | LEFT-HANDED |
| --- | --- | --- | --- | --- |
| GlassHold | standing, over a dance | RightUpperArm, RightLowerArm, RightHand | no | yes |

GlassHold plays over a dance, when the hand is not active; the column only matters if a player could hold the
hand active while it plays.

## What 6b3-A needs to know

Today's player gestures come from `Kit.Food.Eat.Anims` (`studio/build/Kit.luau`): place and take TongsPlace,
flip TongsFlip, bite Eat, sip Drink, pour PourTwoHanded, toast Toast. Every one keys both arms, the hand's side
included, so each conflicts with an active IK hand. For a player, either pause the IK for the gesture's length
(as ToastRaise and Swig do) or play no arm animation and let the IK carry the act; the toast's raise is
ToastRaise (ToastRaiseL), and a swig from the bottle Swig (SwigL). The tipsy looks (HiccupHop, ChaserRelief,
TipsySway) key no arm and play over the active hand.
