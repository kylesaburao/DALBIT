--!strict
-- Offline tests for the room generators' names (studio/club/client/Show/RoomNames.luau): every name table is frozen,
-- its values are unique, and its values match the contract's list exactly. RoomTypes is required so its types load.
-- Run from the repo root:
--     luau studio/club/tests/show/roomtypes.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

-- the contract's lists (brief 41 item 19), written out here so a changed name table fails
local EXPECTED: { [string]: { string } } = {
	LaserLook = {
		"negative_space",
		"curtain",
		"pendulum",
		"counter_sweep",
		"lattice",
		"scissors",
		"fragmented_chase",
		"progressive_stack",
		"collapse_bloom",
		"fan",
		"tunnel",
		"rhythmic_gate",
		"roof_sweep",
		"rapid_fire",
		"tower_shapes",
	},
	LaserPattern = { "fire", "shapes" },
	FireGroup = { "chase", "alternate", "random", "burst" },
	Relationship = { "identical", "mirrored", "inverted", "counterphase", "independent", "ring_chase" },
	ArchField = {
		"breathing_halo",
		"lunar_drift",
		"counter_rotation",
		"aurora",
		"clockwork",
		"alternate",
		"broken_orbit",
		"barfill",
		"eclipse",
		"radial_ripple",
		"concentric_impact",
		"falling_embers",
		"phase_lock",
		"hold_release",
	},
	AtmospherePreset = {
		"clear",
		"velvet",
		"veil",
		"pressure",
		"pulse_clouds",
		"residual",
		"impact_plume",
		"fade_out",
	},
	EventPermission = { "off", "selected_peak", "event_peak" },
	EventFamily = { "jets", "confetti", "sparks", "puffs" },
	EventSequence = { "left_right", "mirrored", "all_at_once" },
	ColourRole = { "base", "accent", "impact_white", "ambient" },
	Accent = { "accent_a", "accent_b" },
	RoomFamily = { "heads", "lasers", "architecture", "atmosphere", "events" },
	SemanticKind = { "phrase", "section", "scene", "peak", "energy", "accent" },
	DomainTopology = { "ring", "path" },
}

local function tableOf(name: string): { [string]: string }
	local t = ((RoomNames :: unknown) :: { [string]: unknown })[name]
	if type(t) ~= "table" then
		error(name .. ": not a table", 2)
	end
	return t :: { [string]: string }
end

test("RoomTypes is an empty frozen table", function()
	assert(table.isfrozen(RoomTypes), "RoomTypes not frozen")
	assert(next(RoomTypes) == nil, "RoomTypes not empty")
end)

test("RoomNames and every name table are frozen", function()
	assert(table.isfrozen(RoomNames), "RoomNames not frozen")
	for name in EXPECTED do
		assert(table.isfrozen(tableOf(name)), name .. " not frozen")
	end
end)

test("RoomNames holds exactly the expected tables", function()
	for name in (RoomNames :: unknown) :: { [string]: unknown } do
		assert(EXPECTED[name] ~= nil, "unexpected table " .. name)
	end
end)

test("each table's values are unique and match its list exactly", function()
	for name, list in EXPECTED do
		local seen: { [string]: boolean } = {}
		local count = 0
		for _, value in tableOf(name) do
			assert(seen[value] == nil, name .. ": duplicate " .. value)
			seen[value] = true
			count += 1
		end
		assert(count == #list, string.format("%s: expected %d values, got %d", name, #list, count))
		for _, value in list do
			assert(seen[value] == true, name .. ": missing " .. value)
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("roomtypes: " .. #failed .. " failed")
end
