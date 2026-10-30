-- capture_camera.luau (b3, phase 5d test tool; not shipped)
-- Datamodel: Edit (MODE "edit") or Client (MODE "client" and "restore"). Aims the camera at a named VIEW (world
-- camera -> look-at) and waits WAIT s, so a following screen_capture lights the scene from there: screen_capture
-- picks the local lights from where the camera really is (docs/TOOLING.md, phase 5b). It returns the
-- screen_capture arguments (camera_position, look_at_position) for the same view.
-- MODE "edit": sets workspace.CurrentCamera.CFrame (the editor camera stays there).
-- MODE "client": the MCP resets a Scriptable client camera to Custom after the call, and a Custom camera follows
--   the character, so this also parks the character, anchored and hidden (Transparency 1 locally on its parts and
--   decals, the old values kept in a __b3T attribute on each), just behind and below the view's eye, so the camera
--   stays near the eye after the reset; then a Scriptable camera at the view for WAIT s.
-- MODE "restore" (client): unhides and unanchors the character, Custom camera, removes the __b3T attributes.
-- Views (world): portal_north, west_glass, north_dining, east_glass (the brief's view, looking about due east), and
-- east_sunrise from the same eye toward bearing SUNRISE_BEARING (time-of-day.md section 2 estimates about 104
-- degrees, the sunset's mirror; dawn_noon_lighting.luau measures it: set it here). From the plate's centre the Jade
-- Pagoda (tower E) covers about 89 to 111 degrees, so the rising sun may be behind it from this eye.
-- Parameters (edit here):
local MODE = "edit" -- "edit" | "client" | "restore"
local VIEW = "portal_north"
local WAIT = 2
local SUNRISE_BEARING = 104 -- degrees from north, clockwise
local PARK_BACK = 8 -- studs behind the eye (against the look direction) the character's root is parked, and
local PARK_DOWN = 2 -- studs below
-- --------------------------------------------------------------------------------------------------------------

local function bearingPoint(from, bearing, dist, y)
	local b = math.rad(bearing)
	return Vector3.new(from.X + math.sin(b) * dist, y, from.Z - math.cos(b) * dist)
end
local VIEWS = {
	portal_north = { Vector3.new(172, 27, -196), Vector3.new(172, 22, -240) },
	west_glass = { Vector3.new(14, 27, -112), Vector3.new(-890, 80, 108) },
	north_dining = { Vector3.new(70, 30, -165), Vector3.new(70, 22, -215) },
	east_glass = { Vector3.new(228, 27, -130), Vector3.new(1000, 40, -120) },
	east_sunrise = { Vector3.new(228, 27, -130), bearingPoint(Vector3.new(228, 27, -130), SUNRISE_BEARING, 800, 40) },
}

local Players = game:GetService("Players")
local camera = workspace.CurrentCamera

local function args(v)
	local e, l = v[1], v[2]
	return ("camera_position [%g, %g, %g] look_at_position [%.1f, %.1f, %.1f]"):format(e.X, e.Y, e.Z, l.X, l.Y, l.Z)
end

if MODE == "restore" then
	local character = Players.LocalPlayer and Players.LocalPlayer.Character
	if character then
		for _, d in character:GetDescendants() do
			local t = d:GetAttribute("__b3T")
			if t ~= nil then
				local part: any = d
				part.Transparency = t
				d:SetAttribute("__b3T", nil)
			end
		end
		local root = character:FindFirstChild("HumanoidRootPart")
		if root then
			root.Anchored = false
		end
	end
	camera.CameraType = Enum.CameraType.Custom
	return "restored the character and a Custom camera"
end

local v = VIEWS[VIEW]
if not v then
	local names = {}
	for name in VIEWS do
		table.insert(names, name)
	end
	return "no view " .. tostring(VIEW) .. "; views: " .. table.concat(names, ", ")
end
local cf = CFrame.lookAt(v[1], v[2])

if MODE == "client" then
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		for _, d in character:GetDescendants() do
			if (d:IsA("BasePart") or d:IsA("Decal")) and d:GetAttribute("__b3T") == nil then
				local part: any = d
				d:SetAttribute("__b3T", part.Transparency)
				part.Transparency = 1
			end
		end
		root.Anchored = true
		character:PivotTo(CFrame.new(v[1] - cf.LookVector * PARK_BACK - Vector3.new(0, PARK_DOWN, 0)))
	end
	camera.CameraType = Enum.CameraType.Scriptable
end
camera.CFrame = cf
task.wait(WAIT)
return ("%s (%s): %s"):format(VIEW, MODE, args(v))
