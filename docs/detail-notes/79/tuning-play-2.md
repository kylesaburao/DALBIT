# Brief 79 second tuning Play (item 14; prepared by gust; goes through d2 to dir5's queue)

playtest (sonnet). Place MOONLIGHT (placeId 104997607967276). Read-only Play: every change client-side in Play,
discarded at Stop; nothing in Edit, no save. Never change HttpService.HttpEnabled; never load code over HTTP or a local
server; paste code into execute_luau, chunk with task.wait(), no long waits. Run /moonlight-playtest first.

Captures (9): save EVERY capture taken under
/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-gust/docs/gust79-captures/ as `t7-<hour>-<view>-<variant>.jpg` (gitignored;
never git add). Method that works: Studio window in front, camera Scriptable and re-asserted on every render step
(RunService:BindToRenderStep), about 2.5 s, screen_capture with no camera argument. Unbind and set the camera back to
Custom at the end.
Hours: SkySync's Cue attribute, capitalised names `Night`, `Sunset` (each eases about 20 s); set it back to `Cycle`
before Stop. Last run's bases: Night ClockTime 19.25, Exposure 0.00, Brightness 0.50; Sunset 17.95, -0.30, 2.00.

0. HUD hidden: set Enabled = false on every ScreenGui in the local PlayerGui (and CoreGui chat/playerlist via
   StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)); check one capture shows no HUD chip before going on.
1. As the last run, applied once and kept on, every frame against SkyCycle: the faces by the built fix (every Gust
   kit light: Soffits handled in step 2, GardenUplight up, LiftCar down, 7 landing GardenSteps down, 4 rim ones up,
   split at part Y 2.5); the zone: Ambient and OutdoorAmbient x2 of the hour's base, ExposureCompensation base +0.3.
2. Ceiling, view A: camera (1325.5, 10, -288.9) looking at (1356.3, 87, -340.3). Every Soffit (89) on its host beam's
   long side face: the face whose world normal is horizontal and perpendicular to the host's longest world axis (the
   hosts are turned beams such as 3 x 144 x 4; find the long axis from Size and CFrame, not by assuming local X); all on
   the same-handed side. Shadows false, Range as built (52). Night: Brightness 0.03, 0.05, 0.08 (3 captures,
   `t7-night-A-side003/005/008`). Then the one closest to "warm and dim wood between the beams, no orange flood, no
   stripes" once at Sunset (`t7-sunset-A-side<best>`). Leave the best on for steps 3 and 4.
3. Garden, Night, view B: camera (1218.3, 12, -236.5) looking at (1388.0, 30, -344.6). First prove the setting
   applies: read back Brightness, Range and Enabled of one GardenBollard and one GardenUplight right after setting, and
   again 3 s later (DayNight may rewrite them; if so reapply every frame and say so). Captures: Kit values (bollard
   0.6/10, uplight 1/36, lantern 0.8/14, step 0.5/6), x1.5 brightness with range +25%, x2 brightness with range +50%
   (`t7-night-B-kit/x1.5/x2`). Report the pixel-visible difference; keep the better of x1.5 and x2 on.
4. Pond option (a), Night, close view: camera (1335.7, 30, -250) looking at (1335.7, 1.8, -306.1); first check the
   pond (water centre (1335.7, 1.5, -306.1), 58.48 x 55.16, top Y 1.8, island 26 x 26 at the centre) fills the frame;
   adjust height only if not, and give the camera used. 12 warm PointLights (Kit.LightColor, no shadows, Range 14) on a
   ring of radius 20 about the water centre at Y 2.2 (between the island's edge and the rim): Brightness 2 and 3
   (`t7-night-pond-a2/a3`). Remove them at the end. The water's finish is unchanged.
Report: PASS or FAIL per step with the values used; every capture path with one line on what it shows; the best
ceiling brightness, garden factor and pond brightness, one line each on why; anything unexpected; any blocked or denied
command. A reviewer (sonnet) reads the captures before they go to the director.
