# Brief 79 tuning Play (prepared by gust; NOT run; goes through d2 to dir5's queue)

playtest (sonnet). Place MOONLIGHT (placeId 104997607967276). Read-only Play: every change client-side in Play,
discarded at Stop; nothing in Edit, no save. Never change HttpService.HttpEnabled; never load code over HTTP or a local
server; paste code into execute_luau, chunk with task.wait(), no long waits. Run /moonlight-playtest first.
Captures: Studio window in front, camera Scriptable, wait about 2.5 s, screen_capture with no camera argument; save
under /Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-gust/docs/gust79-captures/ (gitignored) as `t3-<hour>-<view>-<variant>.jpg`.
Hours by SkySync's Cue attribute (the staff time cue): night, sunset, noon. Set Cue back to "Cycle" at the end.
Views: A camera (1325.5, 10, -288.9) at (1356.3, 87, -340.3) (under the oak ceiling); B (1218.3, 12, -236.5) at
(1388.0, 30, -344.6) (corridor's end); C (1621.3, 40, -286.5) at (1352.0, 5, -342.9) (over the garden).

0. Inventory: every Light under Workspace.DalbitSeoul.Towers.Gust by Name and class with count, and any other Light
   or Neon/glow strip within the park's ceiling band (Y 80 to 95): answers the "strip lights" question from the last Play.
1. Face correction (the built fix's rule, client-side): for each SurfaceLight/SpotLight named Soffit, GardenUplight,
   GardenStep or LiftCar, set Face to the Enum.NormalId whose world normal
   (part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(n))) is closest to the intended direction: GardenUplight up,
   LiftCar down, GardenStep as the built fix sets it, hall Soffits down, park ceiling Soffits UP (brief 79 item 12).
   The park Soffit set: all 89 Gust Soffits (61 junction + 28 hall, Y about 88 world; all lie outside MOONLIGHT's
   plate keep, the built rule), so every Gust Soffit faces up. Read back each kind's world direction.
2. Ceiling A/B (view A, then B; night and sunset). The hosts (64 junction beams, 28 hall xbeams) run Y 2,088 to 2,092
   plan, their tops flush with the roof slab's underside, so an Up face may light nothing. Shadows false in all:
   (i) Up (the built fix) at 0.3; (ii) a side face (beam's long side, toward the bay) at 0.15 and 0.3, the softened
   sideways wash; (iii) client-only test carriers: a small invisible part 2 studs below each beam's underside centre in
   the bays with a SurfaceLight facing up at 0.3 (Range 8) onto the slab and beam sides; (iv) Soffits off reference.
   Goal: warm, dim wood between the beams; no orange flood, no stripes. Report which reads so.
3. Zone (park only, items 10: shadows lifted, no sun cut), applied while the camera is in the park: Lighting ambient
   (Ambient and OutdoorAmbient) x1.5, x2, x2.5 against the hour's base, ExposureCompensation +0.3 over the hour's base;
   note the base values read at each hour. Same factors at every hour.
4. Garden (night, view C then B): from Kit's values (GardenBollard, GardenUplight, GardenLantern, GardenStep), then
   x1.5 and x2 brightness with range +25 percent; uplights now really up into the canopy.
5. Pond (night, views C and A), each alone, then the best with step 4's best:
   (a) warm PointLights (Kit.LightColor) low over the water at the island's foot: 4 to 8 at Y about 2.2, Brightness 1,
       Range 12, no shadows; (b) SurfaceLights on the rim strips' inner faces washing the water, Brightness 1, Range
       10, Angle 90; (c) the 4 rim GardenSteps raised to Brightness 1.5, Range 10. The water's finish stays as built
       (Glass, Transparency 0, Reflectance 0.3): a finish change needs the user's word.
   Pond: Gust `detail-16-9-0`, water centre (1335.7, 1.5, -306.1), 58.48 x 55.16, top Y 1.8, rim top about Y 2.1,
   island 26 x 26 at Y 1.6.
6. The chosen candidate at night, sunset and noon from A, B and C (9 captures) for the user.
Report: per step the values and capture paths, one line each saying what the capture shows; the chosen candidate.
A reviewer (sonnet) checks the step 6 captures against items 2, 8-12 before they go to the user.
