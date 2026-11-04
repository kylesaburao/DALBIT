--!strict
-- Offline tests for the scene catalogue's room rows (studio/club/tests/show/fixtures/roomspecs.luau, written by
-- docs/detail-notes/show-control/tools/room_specs.py): the fixture holds exactly the catalogue's scenes, every
-- scene but BASELINE has a row, every row has exactly RoomRow's keys, every name is one of RoomNames' values and
-- every number is finite and in its range. Run from the repo root:
--     luau studio/club/tests/show/roomspecs.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")
local ShowNames = require("../../client/Show/ShowNames")
local rows = require("./fixtures/roomspecs")

type RoomRow = RoomTypes.RoomRow
type SceneId = ShowNames.SceneId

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

-- the prose catalogue's scenes (archive docs/12 "Complete scene catalogue"), written out here so a changed fixture
-- fails
local CATALOGUE: { SceneId } = {
	"rest",
	"nocturne",
	"orbit",
	"tidal",
	"hypnosis",
	"machine",
	"hammer",
	"fracture",
	"convergence",
	"void",
	"bloom",
	"ignition",
	"supernova",
	"afterglow",
	"counterpoint",
	"finale",
}

-- each record's keys, written out here so a row with a key RoomRow lacks fails
local RECORD_KEYS: { [string]: { string } } = {
	laser = { "look", "relationship", "periodBeats", "activeShare" },
	arch = { "field", "intensity", "periodBeats" },
	atmosphere = { "preset", "multiplier", "responseSeconds" },
	events = { "jets", "confetti", "sparks" },
}

-- a name table's values as a set; the table is typed by its record of singletons, so it's read as a string map
local function valueSet(names: unknown): { [string]: boolean }
	local set = {}
	for _, value in names :: { [string]: string } do
		set[value] = true
	end
	return set
end

local LOOKS = valueSet(RoomNames.LaserLook)
local RELATIONSHIPS = valueSet(RoomNames.Relationship)
local FIELDS = valueSet(RoomNames.ArchField)
local PRESETS = valueSet(RoomNames.AtmospherePreset)
local PERMISSIONS = valueSet(RoomNames.EventPermission)

local function isFinite(x: number): boolean
	return x == x and x ~= math.huge and x ~= -math.huge
end

local function checkShare(id: string, label: string, x: number)
	assert(isFinite(x) and x >= 0 and x <= 1, id .. " " .. label .. " is not in [0, 1]: " .. tostring(x))
end

local function checkPositive(id: string, label: string, x: number)
	assert(isFinite(x) and x > 0, id .. " " .. label .. " is not a positive number: " .. tostring(x))
end

local function checkName(id: string, label: string, set: { [string]: boolean }, value: string)
	assert(set[value] == true, id .. " " .. label .. " is not a RoomNames value: " .. value)
end

local function countKeys(t: { [string]: unknown }): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

test("the fixture holds exactly the catalogue's scenes, and BASELINE has none", function()
	for _, id: SceneId in CATALOGUE do
		assert(rows[id] ~= nil, "no row for " .. id)
	end
	local count = countKeys((rows :: unknown) :: { [string]: unknown })
	assert(count == #CATALOGUE, "the fixture has " .. count .. " rows")
	assert(rows[ShowNames.SceneId.Baseline] == nil, "BASELINE has a row")
	assert(table.isfrozen(rows), "the fixture isn't frozen")
end)

test("every scene but BASELINE has a row", function()
	for _, id: SceneId in (ShowNames.SceneId :: unknown) :: { [string]: SceneId } do
		if id ~= ShowNames.SceneId.Baseline then
			assert(rows[id] ~= nil, "no row for scene " .. id)
		end
	end
end)

test("every row has exactly RoomRow's records and keys", function()
	for id, row in rows do
		local raw = (row :: unknown) :: { [string]: unknown }
		assert(countKeys(raw) == countKeys(RECORD_KEYS), id .. " has extra records")
		for record, keys in RECORD_KEYS do
			local sub = raw[record]
			assert(type(sub) == "table", id .. " has no " .. record)
			local fields = sub :: { [string]: unknown }
			assert(countKeys(fields) == #keys, id .. " " .. record .. " has extra keys")
			for _, k in keys do
				assert(fields[k] ~= nil, id .. " " .. record .. " has no " .. k)
			end
		end
	end
end)

test("every name is one of RoomNames' values", function()
	for id, row in rows do
		checkName(id, "laser.look", LOOKS, row.laser.look)
		checkName(id, "laser.relationship", RELATIONSHIPS, row.laser.relationship)
		checkName(id, "arch.field", FIELDS, row.arch.field)
		checkName(id, "atmosphere.preset", PRESETS, row.atmosphere.preset)
		checkName(id, "events.jets", PERMISSIONS, row.events.jets)
		checkName(id, "events.confetti", PERMISSIONS, row.events.confetti)
		checkName(id, "events.sparks", PERMISSIONS, row.events.sparks)
	end
end)

test("every number is finite and in its range", function()
	for id, row in rows do
		checkPositive(id, "laser.periodBeats", row.laser.periodBeats)
		checkShare(id, "laser.activeShare", row.laser.activeShare)
		checkShare(id, "arch.intensity", row.arch.intensity)
		checkPositive(id, "arch.periodBeats", row.arch.periodBeats)
		assert(
			isFinite(row.atmosphere.multiplier) and row.atmosphere.multiplier >= 0,
			id .. " atmosphere.multiplier is negative"
		)
		checkPositive(id, "atmosphere.responseSeconds", row.atmosphere.responseSeconds)
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("roomspecs: " .. table.concat(failed, ", "))
end
