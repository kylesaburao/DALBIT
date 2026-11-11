-- Offline tests for photo mode (phase 5q): its names (studio/player/client/PhotoNames.luau) and the pure module
-- studio/player/client/PhotoRules.luau (the camera's sphere clamp, the speed and FOV steps, the look, the tap, and the
-- bookkeeping that puts the camera, the ScreenGuis and the core UI back as they were, the hint units, the overlay's
-- groups at Kit.PhotoMode's value widths and EXIT's cancel kind) on stand-ins, and Kit.PhotoMode as published.
-- HudNames (studio/player/client/HudNames.luau) gives the chip kinds. Plan.luau and Kit.luau are passed in as source
-- text and loaded in a shim environment (as
-- studio/player/tests/edge.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/photo.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local PhotoRules = require("../client/PhotoRules")
local EdgeSlot = require("../client/EdgeSlot")
local PhotoNames = require("../client/PhotoNames")
local HudNames = require("../client/HudNames")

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
	}, { __index = getfenv() })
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
	-- PhotoHold's pass over PlayerGui's children: skip first, so a Folder's Enabled is never read
	local function holdAll()
		for _, g in guis do
			if not skip(g) then
				PhotoRules.holdOne(held, g)
			end
		end
	end
	holdAll()
	for _, g in guis do
		if g.Name ~= "Folder" then
			truthy(g.Enabled == skip(g), g.Name .. (if skip(g) then " left on" else " off while hidden"))
		end
	end
	-- held again (a second pass): nothing doubles, nothing new
	holdAll()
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
	PhotoRules.holdOne(held, hud)
	truthy(not hud.Enabled, "off was left off")
	truthy(held[hud] == nil, "an off gui is not held")
	hud.Enabled = true -- its owner, mid photo mode (PhotoHold hears its Enabled change)
	PhotoRules.holdOne(held, hud)
	truthy(not hud.Enabled, "hidden again")
	PhotoRules.release(held)
	truthy(hud.Enabled, "its owner's on comes back")
end)

test("a held gui that leaves PlayerGui is dropped and not turned back on", function()
	local marker = { Name = "PartyMarker", Enabled = true }
	local held = {}
	PhotoRules.holdOne(held, marker)
	truthy(not marker.Enabled, "held off")
	PhotoRules.drop(held, marker)
	PhotoRules.release(held)
	truthy(not marker.Enabled, "left as its owner left it")
	truthy(next(held) == nil, "held emptied")
end)

test("PhotoNames.Attr: every name is a Kit.PhotoMode key, under its own name", function()
	for key, name in PhotoNames.Attr do
		truthy(key == name, "Attr." .. key .. " is its own key")
		truthy(M[name] ~= nil, "Kit.PhotoMode has no " .. name)
	end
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
test("every entry publishes as an attribute, a table as a child Configuration", function()
	-- PhotoMode.server publishes a table value (Filters, Frames) as a child Configuration of its entries, recursively
	local function walk(entries, path: string)
		for name, v in entries do
			local t = type(v)
			local colour = t == "table" and v.R ~= nil and v.G ~= nil and v.B ~= nil -- the shim's Color3
			if t == "table" and not colour then
				walk(v, path .. name .. ".")
			else
				truthy(t == "number" or t == "string" or t == "boolean" or colour, path .. name .. " is a " .. t)
			end
		end
	end
	walk(M, "")
end)

test("the overlay's text reads on a phone and its plate hides the scene", function()
	-- every overlay text is HudText's Control size; on a phone the HUD scale is MinScale
	truthy(Kit.Display.ControlTextSize * Kit.Display.MinScale >= 16, "Control text under 16 px on a phone")
	truthy(M.KeyHeight > Kit.Display.ControlTextSize, "a control taller than its text")
	near(M.KeyHeight % Kit.Display.Unit, 0, "KeyHeight on the Unit grid")
	local D = Kit.Display
	truthy(D.PlateSolidTransparency <= 0.1, "the Solid plate near opaque")
	truthy(D.PlateSolidTransparency < D.PlatePanelTransparency, "more opaque than a panel")
	truthy(D.RingStrongTransparency < D.RingRestTransparency, "Strong rings brighter than the resting ring")
	for _, gone in
		{
			"Faint",
			"TextSize",
			"HintTextSize",
			"TextStroke",
			"TextStrokeWidth",
			"TextStrokeTransparency",
			"ExitWidth",
			"ReadoutWidth",
			"StepWidth",
			"FlyWidth",
			"PlateTransparency",
			"PlateEdgeTransparency",
			"KeyRingTransparency",
			"DisabledTransparency",
			"MinusText",
			"PlusText",
		}
	do
		truthy(M[gone] == nil, gone .. " is HudText's, Kit.Display's or measured now")
	end
end)

-- ---------------------------------------------------------------- the overlay's layout (panel 15)
local MARKS = { line = M.HintLine, unit = M.HintUnit, open = M.KeyOpen, close = M.KeyClose }

-- a unit's parts as one string, for comparing: [K][K] cue / action
local function show(u): string
	local out = {}
	for _, k in u.keys do
		table.insert(out, "[" .. k .. "]")
	end
	table.insert(out, if u.cue ~= nil then u.cue else "-")
	table.insert(out, if u.action ~= nil then u.action else "-")
	return table.concat(out, " ")
end

test("hints: key caps, gesture words and actions in units, split into lines", function()
	local lines = PhotoRules.hints("[W] GO|[E][Q] UP DOWN|DRAG TO LOOK\n[P] EXIT|TOUCH", MARKS)
	truthy(#lines == 2, "two lines")
	truthy(#lines[1] == 3 and #lines[2] == 2, "units per line")
	truthy(show(lines[1][1]) == "[W] - GO", "one key and its action: " .. show(lines[1][1]))
	truthy(show(lines[1][2]) == "[E] [Q] - UP DOWN", "two keys: " .. show(lines[1][2]))
	truthy(show(lines[1][3]) == "DRAG TO LOOK", "a gesture word and its action: " .. show(lines[1][3]))
	truthy(show(lines[2][2]) == "TOUCH -", "a lone word: a gesture with no action: " .. show(lines[2][2]))
	local open = PhotoRules.hints("[E FLY", MARKS)[1][1]
	truthy(#open.keys == 0 and open.cue == "[E", "an unclosed cap reads as words")
	truthy(#PhotoRules.hints("A||B", MARKS)[1] == 2, "an empty unit is dropped")
end)

test("hints: Kit's keyboard hint names the real keys (answer 7), as the spec draws it", function()
	local lines = PhotoRules.hints(M.KeysHint, MARKS)
	truthy(#lines == 2, "two lines")
	local want = {
		{ "[WASD] - FLY", "[" .. M.Up .. "] [" .. M.Down .. "] - UP DOWN", "DRAG TO LOOK", "WHEEL FOV" },
		{ "[" .. M.Slower .. "] [" .. M.Faster .. "] - SPEED", "CLICK TO HIDE", "[" .. M.Key .. "] - EXIT" },
	}
	for i, line in want do
		truthy(#lines[i] == #line, "line " .. i .. "'s units")
		for j, text in line do
			truthy(show(lines[i][j]) == text, "line " .. i .. " unit " .. j .. ": " .. show(lines[i][j]))
		end
	end
	local touch = PhotoRules.hints(M.TouchHint, MARKS)
	truthy(#touch == 1 and #touch[1] == 4, "the touch hint: one line, four units")
	truthy(show(touch[1][1]) == "TOUCH -", "TOUCH first, on its own")
	for _, u in touch[1] do
		truthy(#u.keys == 0, "a phone shows no key caps")
	end
end)

test("groups: SPEED and FOV parts as calculations section 11 lays them out", function()
	local sizes = { padLeft = M.GroupPaddingX, gap = M.RowGap, button = M.KeyHeight }
	-- Kit's value widths and the spec's button pitch (panels/15-photo.md inventory 3 to 6, minus to plus: 104 and 120)
	for _, case in { { M.SpeedValueWidth, 104 }, { M.FovValueWidth, 120 } } do
		local g = PhotoRules.group(100, case[1], sizes) -- a label 100 px wide: the tests' own
		near(g.labelX, M.GroupPaddingX, "the label in from the round end")
		near(g.minusX, M.GroupPaddingX + 100 + M.RowGap, "minus after the label")
		near(g.plusX - g.minusX, case[2], "minus to plus")
		near(g.width, g.plusX + M.KeyHeight, "the plus ends the group")
	end
	near(M.KeyHeight, 48, "controls 48 px tall (the spec)")
	near(M.FlyKeyWidth, 168, "UP and DOWN 168 px wide (the spec)")
	near(M.ControlRuleLength, 32, "the controls' rules 32 px (the spec)")
	near(M.GroupPaddingX, 20, "the group's label 20 px in (the spec)")
	truthy(M.SpeedValueWidth < M.FovValueWidth, "SPEED's readout narrower than FOV's")
	near(PhotoRules.valueWidth(30, 12, 4), 56, "a word's slot: its text and padding, up to the grid")
	near(PhotoRules.valueWidth(32, 12, 4), 56, "already on the grid: unchanged")
	near(PhotoRules.valueWidth(33, 12, 4), 60, "past it: up to the next Unit")
end)

test("EXIT: the cancel kind, its face the spec's cancel fill (LED at 16%)", function()
	local D = Kit.Display
	truthy(PhotoRules.exitKind() == HudNames.ChipKind.Cancel, "EXIT is a cancel chip")
	near(D.CancelFillTransparency, 1 - 0.16, "the cancel fill at 16% (design-system.md, Cancel fill)")
	truthy(D.Led ~= nil, "the cancel fill's colour is the LED")
end)

test("the top plate is as tall as its content: padding, controls, a rule and two hint lines", function()
	local D = Kit.Display
	local sizes = {
		pad = M.SectionGap,
		controls = M.KeyHeight,
		gap = M.SectionGap,
		rule = D.Hairline,
		lineGap = M.RowGap,
		keyCap = M.KeyCapSize,
		label = M.LabelHeight,
		extraRows = 0, -- the extras' rows are photo_extras.luau's
	}
	local lines = PhotoRules.hints(M.KeysHint, MARKS)
	truthy(#lines == 2, "the keyboard's hint has two lines")
	local line = math.max(M.KeyCapSize, M.LabelHeight) -- each line holds key caps
	local heights = PhotoRules.lineHeights(lines, { keyCap = M.KeyCapSize, label = M.LabelHeight })
	near(heights[1], line, "line 1 a key cap tall")
	near(heights[2], line, "line 2 a key cap tall")
	local want = 2 * M.SectionGap + M.KeyHeight + 2 * M.SectionGap + D.Hairline + 2 * line + M.RowGap
	local h = PhotoRules.topHeight(lines, sizes)
	near(h, want, "padding + controls + gap + rule + gap + two lines RowGap apart")
	near(PhotoRules.topHeight(nil, sizes), 2 * M.SectionGap + M.KeyHeight, "without the hint: the controls row alone")
	-- the spec's plate (panels/15-photo.md, inventory 1) adds its edge line each side
	near(h + 2 * D.RingWidth, 181, "the spec's plate height")
	truthy(h < D.ReferenceHeight / 3, "the plate is far smaller than the screen: " .. h)
	local touch = PhotoRules.lineHeights(PhotoRules.hints(M.TouchHint, MARKS), sizes)
	near(touch[1], M.LabelHeight, "a line without key caps is one label line tall")
	near(PhotoRules.stack({}, M.RowGap, M.SectionGap), 2 * M.SectionGap, "an empty column is its padding")
	near(
		PhotoRules.stack({ M.KeyHeight, D.Hairline, M.KeyHeight }, M.SectionGap, 0),
		2 * M.KeyHeight + D.Hairline + 2 * M.SectionGap,
		"a row's width: its parts and the gaps between them"
	)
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

test(
	"for a player without STAFF the disc moves half a pitch down as the column closes up over the absent disc",
	function()
		local order = Kit.Display.EdgeButtons
		local tall, s = 2000, 1 -- a screen tall enough for one column, at the reference scale
		local function at(staff: boolean)
			local slot = EdgeSlot.place(order, M.EdgeSelf, { [Kit.Atmosphere.Panel.EdgeName] = staff }, tall, s, M)
			return assert(slot, "no place for " .. M.EdgeSelf)
		end
		local with, without = at(true), at(false)
		near(with.rise - without.rise, (M.ButtonSize + M.ButtonGap) / 2, "half a pitch higher while STAFF shows")
	end
)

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
