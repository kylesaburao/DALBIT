-- Offline test of the Seoul 2100 stadium's music zone (brief 42, studio/context/SeoulProductionSound.luau) on
-- seoul_mock with the real Kit's audio helpers and names. The kit it passes is a SeoulKit record ({ Kit, Finish }, as
-- SeoulBuild hands every constructor): first one whose Kit is the real Kit's Audio, structural, PlacedTag and
-- PlacedZoneAttribute with the test's own Kit.ShowVenues and Kit.Sound.Placed, then the real Kit itself
-- (Kit.ShowVenues.hanmadang and Kit.Sound.Placed.Hanmadang). It builds 18 sound points (8 pylons, 10 PA hangs) with a
-- mock Placed row (the real sound, the test's own roll-off), with the real row, and with the real Kit, and checks the
-- named emitters at their world positions with the row's roll-off, their carriers locked (Kit.structural), the one
-- player wired to all of them, its zone attribute and tag; then the missing inputs: each warns once naming the module
-- and builds nothing.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/context/tests/seoul_production_sound.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulProductionSound.luau
-- Prints FAIL per failing check and one DONE line; errors on a failure.
local kitSrc, partsSrc, readSrc, soundSrc = ...
assert(
	kitSrc and partsSrc and readSrc and soundSrc,
	"pass Kit, SeoulParts.luau, SeoulRowsRead.luau and SeoulProductionSound.luau (see the header)"
)
local Mock = require("./seoul_mock")
local SeoulNames = require("../SeoulNames")
local SeoulPlan = require("../SeoulPlan")

local failures, checks = 0, 0
local function check(ok: boolean, what: string)
	checks += 1
	if not ok then
		failures += 1
		print("FAIL " .. what)
	end
end

-- the mock DataModel's CollectionService, its AddTag wrapped to record each tag and the zone attribute the instance
-- held when tagged
local tagged = {} -- { inst, tag, zoneAtTag }
local Kit = Mock.kit(kitSrc)
local S = Kit.Sound
local collection = Mock.CollectionService
local addTag = rawget(collection, "AddTag")
rawset(collection, "AddTag", function(self, inst, tag)
	table.insert(tagged, { inst = inst, tag = tag, zone = inst:GetAttribute(S.PlacedZoneAttribute) })
	addTag(self, inst, tag)
end)

local SeoulParts = Mock.load(partsSrc, "SeoulParts", { SeoulNames = SeoulNames, SeoulPlan = SeoulPlan })
local SeoulRowsRead =
	Mock.load(readSrc, "SeoulRowsRead", { SeoulNames = SeoulNames, SeoulParts = SeoulParts, SeoulPlan = SeoulPlan })
local Sound = Mock.load(
	soundSrc,
	"SeoulProductionSound",
	{ SeoulNames = SeoulNames, SeoulParts = SeoulParts, SeoulRowsRead = SeoulRowsRead }
)

-- the test's own inputs
local VENUE = "hanmadang" -- the real plan's Production.Names.Venue
local ZONE = Kit.ShowVenues[VENUE].Zone -- the real Kit's placed zone (the stadium's)
local MODE = { Name = "Enum.DistanceAttenuationMode.Mock" }
local NEAR, FAR = 17, 333
local PYLONS, PAS = 8, 10
local EPS = 1e-6

local points = {}
for i = 1, PYLONS do
	table.insert(
		points,
		{ Name = string.format("Pylon%02d", i), Position = { 1600 + 10 * i, -250 + 3 * i, 90 + i }, Yaw = 0 }
	)
end
for i = 1, PAS do
	table.insert(
		points,
		{ Name = string.format("Pa%02d", i), Position = { 1690 + i, -190 - 2 * i, 120 + 0.5 * i }, Yaw = 0 }
	)
end
local plan = { Root = SeoulPlan.Root, Production = { SoundPoints = points, Names = { Venue = VENUE } } }

local realKit = Mock.seoulKit(kitSrc)
local function kitWith(row, venues)
	return {
		Kit = {
			ShowVenues = venues,
			Sound = {
				Placed = { [ZONE] = row },
				PlacedTag = S.PlacedTag,
				PlacedZoneAttribute = S.PlacedZoneAttribute,
			},
			Audio = Kit.Audio,
			structural = Kit.structural,
		},
		Finish = realKit.Finish,
	}
end
local realRow = S.Placed[ZONE]
-- a mock row: the real sound with the test's own roll-off, so the emitters' values are seen to come from the row
local mockRow = table.clone(realRow)
mockRow.mode, mockRow.near, mockRow.far = MODE, NEAR, FAR
-- a row with no roll-off
local bare = { sounds = realRow.sounds }
local venues = { [VENUE] = { Zone = ZONE } }

-- a build with `kit` (`row` its zone's Kit.Sound.Placed row): the model, its named emitters at their world positions
-- with the row's roll-off, and the one player wired to them all, carrying its zone and then its tag
local function checkBuild(label: string, row, kit)
	Mock.clearWarnings()
	table.clear(tagged)
	local parent = Mock.new("Model")
	local m = Sound.build(parent, plan, kit)
	check(m ~= nil, label .. ": build returns the model")
	check(#Mock.warnings == 0, "the build warns nothing: " .. table.concat(Mock.warnings, " | "))
	assert(m ~= nil, label .. ": no model built")
	check(m.Parent == parent, "the model is parented into the parent")
	check(m.Name == SeoulNames.Production.Sound.Model, "the model is named SeoulNames.Production.Sound.Model")

	local emitters, players, wires = {}, {}, {}
	for _, d in m:GetDescendants() do
		if d.ClassName == "AudioEmitter" then
			emitters[d.Name] = d
		elseif d.ClassName == "AudioPlayer" then
			table.insert(players, d)
		elseif d.ClassName == "Wire" then
			table.insert(wires, d)
		end
	end
	local count = 0
	for _ in emitters do
		count += 1
	end
	check(count == PYLONS + PAS, `{PYLONS + PAS} named emitters (got {count})`)
	for _, p in points do
		local e = emitters[p.Name]
		check(e ~= nil, "an emitter named " .. p.Name)
		if e ~= nil then
			local carrier = e.Parent
			check(carrier ~= nil and carrier.Name == p.Name, p.Name .. "'s carrier is named by the point")
			check(
				carrier.Locked == true and carrier:GetAttribute(Kit.STRUCTURAL) == true,
				p.Name .. "'s carrier is locked (Kit.structural): it gives no light"
			)
			local at = carrier.CFrame.Position
			local x, y, z = p.Position[1], SeoulPlan.Root.z + p.Position[3], -p.Position[2]
			check(
				math.abs(at.X - x) < EPS and math.abs(at.Y - y) < EPS and math.abs(at.Z - z) < EPS,
				`{p.Name} at world ({x}, {y}, {z}), got ({at.X}, {at.Y}, {at.Z})`
			)
			check(e.DistanceAttenuationMode == row.mode, `{label}: {p.Name}'s roll-off mode is the row's`)
			local b = e.DistanceAttenuationBounds
			check(b.Min == row.near and b.Max == row.far, `{label}: {p.Name}'s roll-off is the row's near and far`)
		end
	end

	check(#players == 1, `exactly one AudioPlayer (got {#players})`)
	local player = players[1]
	if player ~= nil then
		local key = realRow.sounds[1]
		check(player.Name == key, "the player is named by the zone's sound key " .. key)
		check(player.Asset == "rbxassetid://" .. S.Assets[key].id, "the player plays the key's asset")
		check(player:GetAttribute(S.PlacedZoneAttribute) == ZONE, "the player's zone attribute is " .. ZONE)
		check(
			#tagged == 1 and tagged[1].inst == player and tagged[1].tag == S.PlacedTag,
			"the player alone carries PlacedTag"
		)
		check(tagged[1] ~= nil and tagged[1].zone == ZONE, "the zone attribute is set before the tag")
		-- every emitter reached from the player along the wires (through any filter or fader in its chain)
		local reached, frontier = {}, { player }
		while #frontier > 0 do
			local from = table.remove(frontier)
			for _, w in wires do
				if w.SourceInstance == from and not reached[w.TargetInstance] then
					reached[w.TargetInstance] = true
					table.insert(frontier, w.TargetInstance)
				end
			end
		end
		for name, e in emitters do
			check(reached[e] == true, "the player is wired to " .. name)
		end
	end
end

-- missing inputs: one warning naming the module, nothing built
local function refuses(what: string, p, k)
	Mock.clearWarnings()
	table.clear(tagged)
	local into = Mock.new("Model")
	local built = Sound.build(into, p, k)
	check(built == nil, what .. ": returns nil")
	check(#into:GetChildren() == 0 and #tagged == 0, what .. ": builds nothing")
	check(
		#Mock.warnings == 1 and string.find(Mock.warnings[1], "SeoulProductionSound", 1, true) ~= nil,
		what .. ": warns once, naming the module"
	)
end
refuses(
	"no points",
	{ Root = SeoulPlan.Root, Production = { SoundPoints = {}, Names = { Venue = VENUE } } },
	kitWith(mockRow, venues)
)
refuses(
	"no venue id",
	{ Root = SeoulPlan.Root, Production = { SoundPoints = points, Names = {} } },
	kitWith(mockRow, venues)
)
refuses(
	"a point without a position",
	{ Root = SeoulPlan.Root, Production = { SoundPoints = { { Name = "Pa01" } }, Names = { Venue = VENUE } } },
	kitWith(mockRow, venues)
)
refuses("an unknown venue", plan, kitWith(mockRow, {}))
refuses("no Kit.ShowVenues", plan, kitWith(mockRow, nil))
refuses("an unknown zone", plan, kitWith(mockRow, { [VENUE] = { Zone = ZONE .. "Unknown" } }))
refuses("a placed row without roll-off", plan, kitWith(bare, venues))

checkBuild("a mock row", mockRow, kitWith(mockRow, venues))
check(realRow.mode ~= nil and realRow.near ~= nil and realRow.far ~= nil, "Kit's placed row has its roll-off")
checkBuild("Kit's row", realRow, kitWith(realRow, venues))
checkBuild("the real Kit", realKit.Kit.Sound.Placed[ZONE], realKit)

print(`DONE {checks - failures} passed, {failures} failed`)
if failures > 0 then
	error(`{failures} checks failed`)
end
