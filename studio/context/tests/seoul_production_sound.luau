-- Offline test of the Seoul 2100 stadium's music zone (brief 42, studio/context/SeoulProductionSound.luau) on
-- seoul_mock with the real Kit's audio helpers and names. The kit it passes is the real Kit's Audio, PlacedTag and
-- PlacedZoneAttribute with a mock Kit.ShowVenues entry (until b3's lands) and the real Kit.Sound.Placed row plus a
-- mock roll-off (until b3's row carries one). It builds 18 sound points (8 pylons, 10 PA hangs) and checks the named
-- emitters at their world positions, the one player wired to all of them, its zone attribute and tag, and the
-- roll-off; then the missing inputs: each warns once naming the module and builds nothing.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/context/tests/seoul_production_sound.luau kit studio/context/SeoulParts.luau studio/context/SeoulProductionSound.luau
-- Prints FAIL per failing check and one DONE line; errors on a failure.
local kitSrc, partsSrc, soundSrc = ...
assert(kitSrc and partsSrc and soundSrc, "pass Kit, SeoulParts.luau and SeoulProductionSound.luau (see the header)")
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

-- CollectionService in the mock DataModel: records each tag and the zone attribute the instance held when tagged
local tagged = {} -- { inst, tag, zoneAtTag }
local Kit = Mock.kit(kitSrc)
local S = Kit.Sound
local collection = Mock.new("CollectionService")
collection.AddTag = function(_, inst, tag)
	table.insert(tagged, { inst = inst, tag = tag, zone = inst:GetAttribute(S.PlacedZoneAttribute) })
end
collection.Parent = Mock.game

local SeoulParts = Mock.load(partsSrc, "SeoulParts", { SeoulNames = SeoulNames, SeoulPlan = SeoulPlan })
local Sound = Mock.load(soundSrc, "SeoulProductionSound", { SeoulNames = SeoulNames, SeoulParts = SeoulParts })

-- the test's own inputs
local VENUE = "hanmadang"
local ZONE = next(S.Placed) -- the real Kit's placed zone (the stadium's)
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

local function kitWith(row, venues)
	return {
		ShowVenues = venues,
		Sound = { Placed = { [ZONE] = row }, PlacedTag = S.PlacedTag, PlacedZoneAttribute = S.PlacedZoneAttribute },
		Audio = Kit.Audio,
	}
end
local realRow = S.Placed[ZONE]
local row = table.clone(realRow)
row.mode, row.near, row.far = MODE, NEAR, FAR
local venues = { [VENUE] = { Zone = ZONE } }

-- the build
local parent = Mock.new("Model")
local m = Sound.build(parent, plan, kitWith(row, venues))
check(m ~= nil, "build returns the model")
check(#Mock.warnings == 0, "the build warns nothing: " .. table.concat(Mock.warnings, " | "))
assert(m ~= nil, "no model built")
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
		local at = carrier.CFrame.Position
		local x, y, z = p.Position[1], SeoulPlan.Root.z + p.Position[3], -p.Position[2]
		check(
			math.abs(at.X - x) < EPS and math.abs(at.Y - y) < EPS and math.abs(at.Z - z) < EPS,
			`{p.Name} at world ({x}, {y}, {z}), got ({at.X}, {at.Y}, {at.Z})`
		)
		check(e.DistanceAttenuationMode == MODE, p.Name .. "'s roll-off mode is the kit's")
		local b = e.DistanceAttenuationBounds
		check(b.Min == NEAR and b.Max == FAR, `{p.Name}'s roll-off is the kit's near and far`)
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
	kitWith(row, venues)
)
refuses("an unknown venue", plan, kitWith(row, {}))
refuses("no Kit.ShowVenues", plan, kitWith(row, nil))
refuses("an unknown zone", plan, kitWith(row, { [VENUE] = { Zone = ZONE .. "Unknown" } }))
refuses("a placed row without roll-off (the real Kit's today)", plan, kitWith(realRow, venues))

print(`DONE {checks - failures} passed, {failures} failed`)
if failures > 0 then
	error(`{failures} checks failed`)
end
