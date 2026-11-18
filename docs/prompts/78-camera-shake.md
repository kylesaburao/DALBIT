# Brief 78: a stronger default camera shake

## The user's request (2026-11-16)

"Make the default club/stadium camera shake increase by 1.3x. (Move the entire scale 1.3x higher)"

## Owner

Interviewed by the interviewer session for the director (k-bbq-roblox-4e). Area: ECLIPSE and Hanmadang's camera shake
(`studio/club/client/ClubShake.client.luau`, `ShakeMath`; `Kit.ClubLife.Client`'s Shake values, one tuning for both
venues).

## The request, as written

1. **The whole scale 1.3x:** the tuned strength rises 1.3 times, so the slider's 100% default and every other point on
   it (its 0% to 200% range, `ShakeSliderMin`..`ShakeSliderMax`) give 1.3 times today's shake. The slider's range,
   step, default and labels are unchanged. Concretely, `Kit.ClubLife.Client.ShakeAngle` 0.503 to 0.6539 degrees and
   `ShakeMove` 0.0575 to 0.07475 studs; the club, pit and rim strengths, the frequency, the swell and the drop jolt's
   multiple stay as they are (they scale from these two).

## Build items

2. Change the two values with the user's word in their comment (current state only), and the README's shake numbers if
   it gives them.
3. The club's offline tests pass (any that pin the two values follow them); a short Play check in ECLIPSE's pit and
   the stadium's floor that the shake is stronger and the slider still turns it off at 0%.
