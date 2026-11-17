# Brief 77: a brighter Hanmadang bowl

## The user's request (2026-11-16)

"Also increase the brightness in Hanmadang stadium by a bit. There's currently a spatial lighting filter which is still
a bit too dark"

## Owner

Interviewed by the interviewer session for the director (k-bbq-roblox-4e). Area: the interior ambient zones
(`Kit.Atmosphere.Interiors`, `studio/sky/client/Interior.luau`, SkyCycle; brief 65). Lighting is frozen; this is the
user's own change to it.

## What exists

`Kit.Atmosphere.Interiors.Entries.Stadium` (the bowl's zone, brief 65): `AmbientScale` 0.4, `Exposure` 0,
`Scale.Lighting.EnvironmentDiffuseScale` 0.5, `EnvironmentSpecularScale` 0.25, `Scale.Atmosphere` Density 0.1, Haze 0.

## The user's answer (2026-11-16)

1. **How much:** "A bit: 0.55 and 0.65 (Rec)". `AmbientScale` 0.4 to 0.55 and `EnvironmentDiffuseScale` 0.5 to 0.65.
   Exposure, the specular scale and the haze are unchanged.

## Build items

2. Change the two values with the user's word in their comment (current state only, no "was"), and the README's
   stadium zone text if it gives the numbers.
3. The sky tests (`studio/sky/tests/`) pass; a capture inside the bowl at night and by day, from the floor and the
   stands, for the user, with the lasers and rig running.
