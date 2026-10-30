-- Retest: move the EDITOR camera to a view and wait 2.5 s (screen_capture lights the scene from the editor camera,
-- docs/TOOLING.md), then call screen_capture with the camera_position and look_at_position this returns, so the
-- shot and the lit view agree. VIEW = "close", "wide" or "cocktail".
--   close:    HighTop_4 (the high-top with the most stools, plan (158, 141)) from the diagonal between two stools,
--             CLUB_HIGHTOP_STOOL_OFF out along x and y, at a standing guest's eyes (AVATAR_H less half the seat
--             drop, 4.8), looking at the top's centre;
--   wide:     the same table from half a stud west of the pit's west ledge line (PIT_LEDGES[1], plan x 175.5),
--             CLUB_HIGHTOP_STOOL_OFF north of it, at AVATAR_H (5.5);
--   cocktail: Banquette_1's middle cocktail table (the run with the most tables, plan (231.3, 96)) from over the
--             banquette seat's middle (b[1] + CLUB_BANQUETTE_SEAT / 2), one table radius south of it, at a seated
--             guest's eyes (SEAT_Z + AVATAR_H / 2, 3.95), looking at the table's centre.
local VIEW = "close"
local Kit = require(game:GetService("ServerStorage").DalbitBuild.Kit)
local Plan = Kit.Plan
local function most(list)
	local bi, n = nil, 0
	for i, s in list do
		if #s > n then
			bi, n = i, #s
		end
	end
	return bi
end
local zL = Plan.Z_LOWER
local eye, target
if VIEW == "cocktail" then
	local ci = most(Plan.CLUB_BANQUETTE_TABLES)
	local run, b = Plan.CLUB_BANQUETTE_TABLES[ci], Plan.CLUB_BANQUETTES[ci]
	local c = run[math.ceil(#run / 2)]
	target = Kit.world(c[1], c[2], zL + Plan.LOUNGE_TABLE_H)
	eye = Kit.world(b[1] + Plan.CLUB_BANQUETTE_SEAT / 2, c[2] - Plan.CLUB_COCKTAIL_R, zL + Plan.SEAT_Z + Plan.AVATAR_H / 2)
else
	local t, o = Plan.CLUB_HIGHTOPS[most(Plan.CLUB_HIGHTOP_STOOLS)], Plan.CLUB_HIGHTOP_STOOL_OFF
	target = Kit.world(t[1], t[2], zL + Plan.COUNTER_Z)
	if VIEW == "close" then
		eye = Kit.world(t[1] + o, t[2] + o, zL + Plan.AVATAR_H - (Plan.COUNTER_Z - Plan.BAR_SEAT_Z) / 2)
	else
		eye = Kit.world(Plan.PIT_LEDGES[1][1] - 1 / 2, t[2] + o, zL + Plan.AVATAR_H)
	end
end
workspace.CurrentCamera.CFrame = CFrame.lookAt(eye, target)
task.wait(2.5)
local function arr(v)
	return string.format("[%.2f, %.2f, %.2f]", v.X, v.Y, v.Z)
end
return VIEW .. " camera_position " .. arr(eye) .. " look_at_position " .. arr(target) .. " | editor camera at " ..
	arr(workspace.CurrentCamera.CFrame.Position)
