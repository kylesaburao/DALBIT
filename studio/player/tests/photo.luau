-- Offline tests for photo mode (phase 5q): its names (studio/player/client/PhotoNames.luau) and the pure module
-- studio/player/client/PhotoRules.luau (the camera's sphere clamp, the speed and FOV steps, the look, the tap, and the
-- bookkeeping that puts the camera, the ScreenGuis and the core UI back as they were) on stand-ins, and Kit.PhotoMode
-- as published. Plan.luau and Kit.luau are passed in as source text and loaded in a shim environment (as
-- studio/player/tests/edge.luau's). Run from the repo root:
--     luau studio/player/tests/photo.luau -a "$(cat studio/build/Plan.luau)" "$(python3 studio/gates/kit_source.py)"
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local PhotoRules = require("../client/PhotoRules")
local EdgeSlot = require("../client/EdgeSlot")
local PhotoNames = require("../client/PhotoNames")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")

-- ---------------------------------------------------------------- Kit, offline

-- ---------------------------------------------------------------- Kit, offline
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local function vector(x, y, z)
	return { X = x or 0, Y = y or 0, Z = z or 0 }
end
local modules = {}
local function load(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = vector },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")
local M = Kit.PhotoMode

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > 1e-9 then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

local function dist(x, y, z, cx, cy, cz)
	return math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2 + (z - cz) ^ 2)
end

-- ---------------------------------------------------------------- the clamp
test("a camera inside the sphere stays where it is", function()
	local x, y, z = PhotoRules.clamp(3, -4, 5, 1, 1, 1, M.Radius)
	near(x, 3, "x")
	near(y, -4, "y")
	near(z, 5, "z")
	x, y, z = PhotoRules.clamp(1 + M.Radius, 1, 1, 1, 1, 1, M.Radius)
	near(x, 1 + M.Radius, "on the surface: x")
end)

test("a camera outside comes back onto the surface along the same line", function()
	local c = { 10, 20, -30 }
	for _, off in { { 100, 0, 0 }, { 0, -250, 0 }, { 30, 40, 120 }, { -1e4, 1e4, 3 } } do
		local x, y, z = PhotoRules.clamp(c[1] + off[1], c[2] + off[2], c[3] + off[3], c[1], c[2], c[3], M.Radius)
		near(dist(x, y, z, c[1], c[2], c[3]), M.Radius, "on the surface")
		local d = math.sqrt(off[1] ^ 2 + off[2] ^ 2 + off[3] ^ 2)
		near((x - c[1]) / M.Radius, off[1] / d, "same direction x")
		near((y - c[2]) / M.Radius, off[2] / d, "same direction y")
		near((z - c[3]) / M.Radius, off[3] / d, "same direction z")
	end
end)

test("a moving root drags the camera with it, one frame at a time", function()
	-- the root walks off along x at 16 studs/s for 10 s at 60 Hz; the camera holds still and is clamped each frame
	local x, y, z = 0, 5, 0
	for i = 1, 600 do
		local cx = i * 16 / 60
		x, y, z = PhotoRules.clamp(x, y, z, cx, 0, 0, M.Radius)
		truthy(dist(x, y, z, cx, 0, 0) <= M.Radius + 1e-9, "inside after frame " .. i)
	end
end)

test("the flight follows the move and the vertical input, never faster than a straight line", function()
	local x, y, z = PhotoRules.fly(0, -1, 0)
	near(x, 0, "forward x")
	near(y, 0, "forward: level")
	near(z, -1, "forward z")
	x, y, z = PhotoRules.fly(0, 0, 1)
	near(y, 1, "straight up")
	x, y, z = PhotoRules.fly(1, 0, -1)
	near(math.sqrt(x * x + y * y + z * z), 1, "right and down: unit length")
	truthy(x > 0 and y < 0, "right and down: both kept")
	x, y, z = PhotoRules.fly(0.3, 0.4, 0)
	near(x, 0.3, "a part stick: unchanged x")
	near(z, 0.4, "a part stick: unchanged z")
	x, y, z = PhotoRules.fly(0, 0, 0)
	near(x + y + z, 0, "no input: still")
end)

-- ---------------------------------------------------------------- steps, look, tap
test("speed and FOV steps stay in their ranges", function()
	local s = M.Speed
	for _ = 1, 100 do
		s = PhotoRules.step(s, M.SpeedStep, M.SpeedMin, M.SpeedMax)
	end
	near(s, M.SpeedMax, "speed top")
	for _ = 1, 100 do
		s = PhotoRules.step(s, -M.SpeedStep, M.SpeedMin, M.SpeedMax)
	end
	near(s, M.SpeedMin, "speed floor")
	local f = M.FovMax
	f = PhotoRules.step(f, M.FovStep, M.FovMin, M.FovMax)
	near(f, M.FovMax, "FOV top")
	f = PhotoRules.step(M.FovMin, -M.FovStep, M.FovMin, M.FovMax)
	near(f, M.FovMin, "FOV floor")
end)

test("a drag turns the way it goes and the pitch stops short of straight up or down", function()
	local k, max = math.rad(M.MouseLook), math.rad(M.PitchMax)
	local yaw, pitch = PhotoRules.look(0, 0, 10, 0, k, max)
	truthy(yaw < 0, "a drag right turns right (yaw down)")
	near(pitch, 0, "no pitch from a flat drag")
	yaw, pitch = PhotoRules.look(0, 0, 0, 10, k, max)
	truthy(pitch < 0, "a drag down looks down")
	yaw, pitch = PhotoRules.look(0, 0, 0, -1e6, k, max)
	near(pitch, max, "pitch held at PitchMax up")
	yaw, pitch = PhotoRules.look(0, 0, 0, 1e6, k, max)
	near(pitch, -max, "pitch held at PitchMax down")
end)

test("a tap is a short, still press", function()
	truthy(PhotoRules.isTap(0, 0.1, M.TapSlop, M.TapTime), "still and short")
	truthy(not PhotoRules.isTap(M.TapSlop, 0.1, M.TapSlop, M.TapTime), "moved TapSlop: a drag")
	truthy(not PhotoRules.isTap(0, M.TapTime * 2, M.TapSlop, M.TapTime), "held long")
end)

test("the disc dims and takes no press in a lift car, and comes back at rest after", function()
	local D = Kit.Display
	local rest = { role = "Secondary", ring = "Rest" }
	local off = { role = "Disabled", ring = "Disabled" }
	local role, ring, responds = PhotoRules.disc(true, rest, off)
	truthy(role == "Disabled", "word Disabled in a car")
	truthy(ring == "Disabled", "ring dimmed")
	truthy(not responds, "no press in a car")
	truthy(D.RingDisabledTransparency > D.RingRestTransparency, "dimmer than at rest")
	role, ring, responds = PhotoRules.disc(false, rest, off)
	truthy(role == "Secondary", "word at rest")
	truthy(ring == "Rest", "ring at rest")
	truthy(responds, "a press out of the car")
	for _, r in { "Secondary", "Disabled" } do
		truthy(table.find(string.split(Kit.Display.TextRoles, ","), r), r .. " is a text role")
	end
end)

-- ---------------------------------------------------------------- the bookkeeping
test("the camera's fields come back in order, CameraType last, a dropped field left alone", function()
	local fields = { "FieldOfView", "Focus", "CFrame", "CameraSubject", "CameraType" }
	local values =
		{ FieldOfView = 70, Focus = "focus", CFrame = "view", CameraSubject = "humanoid", CameraType = "Custom" }
	local camera = table.clone(values)
	local saved = PhotoRules.save(camera, fields)
	-- photo mode's own camera
	camera.FieldOfView, camera.Focus, camera.CFrame, camera.CameraType = 35, "f2", "v2", "Scriptable"
	local writes = {}
	local proxy = setmetatable({}, {
		__index = camera,
		__newindex = function(_, k, v)
			table.insert(writes, k)
			camera[k] = v
		end,
	})
	PhotoRules.restore(proxy, saved, fields)
	for k, v in values do
		truthy(camera[k] == v, k .. " restored")
	end
	truthy(writes[#writes] == "CameraType", "CameraType written last")
	-- a respawn: the subject and the view dropped, the rest put back
	camera.CameraSubject, camera.CFrame, camera.CameraType = "new humanoid", "v3", "Scriptable"
	saved.CameraSubject, saved.CFrame, saved.Focus = nil, nil, nil
	PhotoRules.restore(camera, saved, fields)
	truthy(camera.CameraSubject == "new humanoid", "the new subject kept")
	truthy(camera.CFrame == "v3", "the view left to the camera")
	truthy(camera.CameraType == "Custom", "the type put back")
end)

test("only the ScreenGuis that were on come back on, the skipped ones untouched", function()
	local own = { Name = "PhotoMode", Enabled = true }
	local guis: { any } = {
		own,
		{ Name = "LiftHud", Enabled = false },
		{ Name = "DanceHud", Enabled = true },
		{ Name = "SkyPanel", Enabled = true },
		{ Name = "TeleportFade", Enabled = true },
		{ Name = "TouchGui", Enabled = true },
		{ Name = "Folder" }, -- not a ScreenGui: in Roblox, reading its Enabled fails
	}
	local keep = {}
	for _, name in string.split(M.Keep, ",") do
		keep[name] = true
	end
	local function skip(g)
		return g == own or keep[g.Name] == true or g.Name == "Folder"
	end
	setmetatable(guis[#guis], {
		__index = function(_, k)
			error("read " .. tostring(k) .. " of a Folder")
		end,
	})
	local held = {}
	PhotoRules.hold(held, guis, skip)
	for _, g in guis do
		if g.Name ~= "Folder" then
			truthy(g.Enabled == skip(g), g.Name .. (if skip(g) then " left on" else " off while hidden"))
		end
	end
	-- held again each frame: nothing doubles, nothing new
	PhotoRules.hold(held, guis, skip)
	PhotoRules.release(held)
	truthy(next(held) == nil, "held emptied")
	local on =
		{ PhotoMode = true, LiftHud = false, DanceHud = true, SkyPanel = true, TeleportFade = true, TouchGui = true }
	for _, g in guis do
		if g.Name ~= "Folder" then
			truthy(g.Enabled == on[g.Name], g.Name .. " after")
		end
	end
end)

test("a ScreenGui its owner turns on while hidden is hidden again and back on after", function()
	local hud = { Name = "LiftHud", Enabled = false }
	local held = {}
	local function skip()
		return false
	end
	PhotoRules.hold(held, { hud }, skip)
	truthy(not hud.Enabled, "off was left off")
	hud.Enabled = true -- its owner, mid photo mode
	PhotoRules.hold(held, { hud }, skip)
	truthy(not hud.Enabled, "hidden again")
	PhotoRules.release(held)
	truthy(hud.Enabled, "its owner's on comes back")
end)

test("each core UI type comes back as it was", function()
	local state = { PlayerList = true, Chat = true, Backpack = false, Health = true, EmotesMenu = false }
	local types = {}
	for t in state do
		table.insert(types, t)
	end
	local before = table.clone(state)
	local function get(t)
		return state[t]
	end
	local function set(t, on)
		if t == "All" then
			for k in state do
				state[k] = on
			end
		else
			state[t] = on
		end
	end
	local was = PhotoRules.coreOff(types, get, set, "All")
	for t, on in state do
		truthy(on == false, t .. " off while hidden")
	end
	PhotoRules.coreBack(was, set)
	for t, on in before do
		truthy(state[t] == on, t .. " back")
	end
end)

-- ---------------------------------------------------------------- Kit.PhotoMode as published
test("every entry publishes as an attribute (a number, string, boolean or Color3)", function()
	for name, v in M do
		local t = type(v)
		local colour = t == "table" and v.R ~= nil and v.G ~= nil and v.B ~= nil -- the shim's Color3
		truthy(t == "number" or t == "string" or t == "boolean" or colour, name .. " is a " .. t)
	end
end)

test("the overlay's text reads on a phone and its plate hides the scene", function()
	-- every overlay text is HudText's Control size; on a phone the HUD scale is MinScale
	truthy(Kit.Display.ControlTextSize * Kit.Display.MinScale >= 16, "Control text under 16 px on a phone")
	truthy(M.KeyHeight > Kit.Display.ControlTextSize, "a key taller than its text")
	near(M.KeyHeight % Kit.Display.Unit, 0, "KeyHeight on the Unit grid")
	local D = Kit.Display
	truthy(D.PlateSolidTransparency <= 0.1, "the Solid plate near opaque")
	truthy(D.PlateSolidTransparency < D.PlatePanelTransparency, "more opaque than a panel")
	truthy(D.RingStrongTransparency < D.RingRestTransparency, "Strong rings brighter than the resting ring")
	for _, gone in { "Faint", "TextSize", "HintTextSize", "TextStroke", "TextStrokeWidth", "TextStrokeTransparency",
		"ExitWidth", "ReadoutWidth", "StepWidth", "FlyWidth", "PlateTransparency", "PlateEdgeTransparency",
		"KeyRingTransparency", "DisabledTransparency" } do
		truthy(M[gone] == nil, gone .. " is HudText's, Kit.Display's or measured now")
	end
end)

test("the ranges hold together", function()
	truthy(M.Radius > 0, "Radius")
	truthy(M.SpeedMin <= M.Speed and M.Speed <= M.SpeedMax, "Speed in range")
	truthy(M.FovMin < M.FovMax and M.FovMin > 0, "FOV range")
	truthy(M.SpeedStep > 0 and M.FovStep > 0, "steps")
	truthy(M.PitchMax > 0 and M.PitchMax < 90, "PitchMax under straight up")
	truthy(M.RenderAfter > 0, "after the camera")
end)

test("the keys are distinct and no other Kit table binds them", function()
	local mine = { M.Key, M.Up, M.Down, M.Slower, M.Faster }
	local seen = {}
	for _, k in mine do
		truthy(not seen[k], k .. " used twice")
		seen[k] = true
	end
	for name, block in Kit do
		if type(block) == "table" and block ~= M and type(rawget(block, "Key")) == "string" then
			truthy(not seen[block.Key], "Kit." .. name .. ".Key is " .. block.Key)
		end
	end
end)

test("the disc is in the edge list", function()
	local order = string.split(Kit.Display.EdgeButtons, ",")
	truthy(table.find(order, M.EdgeSelf), M.EdgeSelf .. " in EdgeButtons")
end)

test("for a player without STAFF the disc moves half a pitch down as the column closes up over the absent disc", function()
	local order = Kit.Display.EdgeButtons
	local tall, s = 2000, 1 -- a screen tall enough for one column, at the reference scale
	local function at(staff: boolean)
		local slot = EdgeSlot.place(order, M.EdgeSelf, { [Kit.Atmosphere.Panel.EdgeName] = staff }, tall, s, M)
		return assert(slot, "no place for " .. M.EdgeSelf)
	end
	local with, without = at(true), at(false)
	near(with.rise - without.rise, (M.ButtonSize + M.ButtonGap) / 2, "half a pitch higher while STAFF shows")
end)

test("no middle dot and English only in the text", function()
	for name, v in M do
		if type(v) == "string" then
			truthy(not string.find(v, "\u{00B7}", 1, true), name .. " has a middle dot")
			for _, c in utf8.codes(v) do
				truthy(c < 128, name .. " has a non-ASCII character")
			end
		end
	end
end)

-- every name a non-empty string, every table frozen
test("names: frozen names, each a non-empty string", function()
	local function walk(t, path: string)
		truthy(table.isfrozen(t), path .. " is frozen")
		for k, v in t do
			if type(v) == "table" then
				walk(v, path .. "." .. k)
			else
				truthy(type(v) == "string" and #v > 0, path .. "." .. k .. " is a name")
			end
		end
	end
	walk(PhotoNames, "PhotoNames")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
