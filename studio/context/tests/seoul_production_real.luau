--!strict
-- Offline build of the REAL generated Seoul 2100 Production (brief 42, s3): SeoulProduction.build on SeoulPlan's own
-- Production table (as studio/context/seoul_plan.py wrote it), with the real SeoulProductionSound, on seoul_mock with
-- the real Kit, the real VenueNames
-- (injected through the kit record as SeoulBuild.deps() does) and a recording stand-in Walls. The kit's Finish answers
-- only the names Context.Finish defines (read from studio/context/Context.luau's source), so an F: key the real
-- Context lacks fails here as it would in Studio, where seoul_mock's own stand-in answers any key. It checks:
--   the build completes with no error and no warning;
--   the built part count outside the music zone's model is the plan's Parts row count, and the zone's model holds one
--     carrier part per Production.SoundPoints entry;
--   every model the plan names is built under its parent, and none holds more than Root.chunk parts of its own (rows.md,
--     the generators' parts_in); each Atomic model holding more under it in all is printed as a note;
--   every gate goes through Walls (park and swing once each, on its leaf model, its carrier part, a Kit.Sound.Doors
--     kind);
--   the rig model (Show.Rig) carries VenueNames.Tag.Rig and VenueNames.Attr.Venue = Show.Venue, a
--     Kit.ShowCrowd.Venues id;
--   each Show.Runs entry's model (the 30 LED runs) carries VenueNames.Tag.Fixture, VenueNames.Attr.Run = its run id and
--     VenueNames.Attr.Venue = Show.Venue, and no other model carries the fixture tag;
--   the music zone: one AudioPlayer, named by its zone's Kit.Sound.Placed sounds[1] (the zone Kit.ShowVenues[venue]
--     .Zone), carrying Kit.Sound.PlacedZoneAttribute = the zone and the tag Kit.Sound.PlacedTag, and wired to one
--     emitter per sound point (the 18: 8 pylons and 10 PA hangs), each named by its point;
--   every light, beam and emitter is built (one per row) and disabled;
--   every finish key resolves against the real Kit (P:, K:) or Context.Finish (F:), and every part has a material and
--     a colour;
--   SeoulPlan's Production lists are left as generated.
-- It prints the part count and the build's time.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/context/tests/seoul_production_real.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau studio/context/SeoulProduction.luau studio/context/Context.luau studio/context/SeoulProductionSound.luau
-- Prints PASS or FAIL per check, then "DONE ALL PASS" or errors on a failure.
local kitSrc, partsSrc, readSrc, rowsSrc, showSrc, prodSrc, contextSrc, soundSrc = ...
assert(
	kitSrc and partsSrc and readSrc and rowsSrc and showSrc and prodSrc and contextSrc and soundSrc,
	"pass Kit, SeoulParts, SeoulRowsRead, SeoulRows, SeoulShow, SeoulProduction, Context and SeoulProductionSound (see the header)"
)
local Mock = require("./seoul_mock")
local SeoulNames = require("../SeoulNames")
local SeoulPlan = require("../SeoulPlan")
local VenueNames = require("../../club/client/VenueNames")

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

local SeoulParts = Mock.load(partsSrc, "SeoulParts", { SeoulNames = SeoulNames, SeoulPlan = SeoulPlan })
local SeoulRowsRead =
	Mock.load(readSrc, "SeoulRowsRead", { SeoulNames = SeoulNames, SeoulParts = SeoulParts, SeoulPlan = SeoulPlan })
local SeoulRows = Mock.load(rowsSrc, "SeoulRows", {
	SeoulNames = SeoulNames,
	SeoulParts = SeoulParts,
	SeoulRowsRead = SeoulRowsRead,
	SeoulPlan = SeoulPlan,
})
local SeoulShow =
	Mock.load(showSrc, "SeoulShow", { SeoulNames = SeoulNames, SeoulParts = SeoulParts, SeoulRowsRead = SeoulRowsRead })
local SeoulProductionSound = Mock.load(
	soundSrc,
	"SeoulProductionSound",
	{ SeoulNames = SeoulNames, SeoulParts = SeoulParts, SeoulRowsRead = SeoulRowsRead }
)
local SeoulProduction = Mock.load(prodSrc, SeoulNames.Modules.Production, {
	SeoulNames = SeoulNames,
	SeoulProductionSound = SeoulProductionSound,
	SeoulParts = SeoulParts,
	SeoulRowsRead = SeoulRowsRead,
	SeoulRows = SeoulRows,
	SeoulShow = SeoulShow,
	SeoulPlan = SeoulPlan,
})

local R = SeoulNames.Rows
local K, C = R.Key, R.Columns
local SHOW = SeoulNames.Production.Show
local A, T = VenueNames.Attr, VenueNames.Tag
local prod: { [string]: any } = SeoulPlan.Production
local strings: { string } = prod[K.Strings]
local CAP = SeoulPlan.Root.chunk

-- the classes a light, beam or emitter row builds (Kit.Light's classes are lights too), by the row key that counts them
local LIGHT_CLASSES = table.freeze({ SpotLight = true, SurfaceLight = true, PointLight = true })
local BEAM_CLASS, EMITTER_CLASS, MODEL_CLASS = "Beam", "ParticleEmitter", "Model"
local PART_CLASS = "BasePart" -- IsA's class for any part
local AUDIO_PLAYER, AUDIO_EMITTER, WIRE = "AudioPlayer", "AudioEmitter", "Wire"
-- the production's design counts (docs/detail-notes/seoul/production.md): the LED strip runs (answer 63's 18, and
-- brief 43 answers 13 and 18's 12 on the two new rings) and the sound points (8 pylon arrays and 10 central PA hangs)
local LED_RUNS, SOUND_POINTS = 30, 18
-- a source's lines, and a time in seconds as printed
local LINE, SECONDS = "[^\n]*", "%.2f"

-- ---------------------------------------------------------------- Context.Finish's names, from Context.luau's source
-- the table's opening line, and each entry's line inside it: a tab, the name, " = {"
local FINISH_OPEN = "^Context%.Finish = {"
local FINISH_CLOSE = "^}"
local FINISH_ENTRY = "^\t(%u%w*) = {"

local function contextFinishNames(src: string): { [string]: boolean }
	local names: { [string]: boolean } = {}
	local inside = false
	for line in string.gmatch(src, LINE) do
		if not inside then
			inside = string.match(line, FINISH_OPEN) ~= nil
		elseif string.match(line, FINISH_CLOSE) ~= nil then
			break
		else
			local name = string.match(line, FINISH_ENTRY)
			if name ~= nil then
				names[name] = true
			end
		end
	end
	return names
end

local finishNames = contextFinishNames(contextSrc)
check(next(finishNames) ~= nil, "Context.Finish's names are read from Context.luau")

-- the kit: the real Kit and VenueNames; Finish answers Context.Finish's names alone, recording any other it is asked
local kit = Mock.seoulKit(kitSrc)
kit.VenueNames = VenueNames
local Kit = kit.Kit
local standIn = Mock.seoulKit(kitSrc).Finish
local missedFinish: { string } = {}
kit.Finish = setmetatable({}, {
	__index = function(_, name: string)
		if finishNames[name] == true then
			return standIn[name]
		end
		table.insert(missedFinish, name)
		return nil
	end,
})

-- Walls' stand-in: counts its calls and checks what each gate hands it
local parks, swings, badGates = 0, 0, 0
local function gateArgsOk(leaf: any, carrier: any, sound: any): boolean
	local isLeaf = leaf ~= nil and leaf.ClassName == MODEL_CLASS
	local isCarrier = carrier ~= nil and carrier:IsA(PART_CLASS)
	return isLeaf and isCarrier and type(Kit.Sound.Doors[sound]) == "table"
end
kit.Walls = {
	park = function(leaf: any)
		parks += 1
		if leaf == nil or leaf.ClassName ~= MODEL_CLASS then
			badGates += 1
		end
	end,
	swing = function(leaf: any, ...: any)
		swings += 1
		local args = { ... }
		-- swing(leaf, hx, hy, hz, width, openYaw, centre, carrier, sound): carrier and sound are the 8th and 9th
		if not gateArgsOk(leaf, args[7], args[8]) then
			badGates += 1
		end
	end,
}

-- ---------------------------------------------------------------- the build
local lengths: { [string]: number } = {}
for _, key in { K.Strings, K.ModelTags, K.ModelAttrs } do
	lengths[key] = if prod[key] ~= nil then #prod[key] else 0
end

local section = Mock.new(MODEL_CLASS)
section.Name = SeoulNames.Models.Production
Mock.clearWarnings()
local started = os.clock()
local ok, err = pcall(SeoulProduction.build, section, SeoulPlan, kit)
local took = os.clock() - started
if not ok then
	print(`     error: {tostring(err)}`)
end
for _, w in Mock.warnings do
	print(`     warning: {w}`)
end
check(ok, "SeoulProduction.build completes on the real Production")
check(#Mock.warnings == 0, `no warning ({#Mock.warnings})`)

-- ---------------------------------------------------------------- parts
local descendants = section:GetDescendants()
-- the music zone's model (SeoulProductionSound's), whose carrier parts are no Parts rows
local soundModel = section:FindFirstChild(SeoulNames.Production.Sound.Model)
local soundPoints: { any } = prod.SoundPoints
local partCount, carrierCount = 0, 0
local unfinished = 0
for _, d in descendants do
	if d:IsA(PART_CLASS) then
		if soundModel ~= nil and d:IsDescendantOf(soundModel) then
			carrierCount += 1
		else
			partCount += 1
		end
		if d.Material == nil or d.Color == nil then
			unfinished += 1
		end
	end
end
local planParts = #prod[K.Parts]
print(`     parts built {partCount}, plan Parts rows {planParts}, build {string.format(SECONDS, took)} s`)
check(partCount == planParts, `the built part count is the plan's Parts count ({partCount} of {planParts})`)
check(
	soundModel ~= nil and carrierCount == #soundPoints,
	`the music zone's model holds one carrier per sound point ({carrierCount} of {#soundPoints})`
)

-- ---------------------------------------------------------------- models
local models: { [string]: { any } } = {}
for _, d in descendants do
	if d.ClassName == MODEL_CLASS then
		local list = models[d.Name] or {}
		table.insert(list, d)
		models[d.Name] = list
	end
end

-- the name a Models row gives, and its parent's (the section for parent 0)
local function modelName(i: number): string
	return strings[prod[K.Models][i][C.Models.name]]
end
local function parentName(i: number): string
	local parent = prod[K.Models][i][C.Models.parent]
	return if parent == 0 then section.Name else modelName(parent)
end

-- every Models row: a model of its name under a model of its parent's name, as many as the rows name
local wanted: { [string]: { [string]: number } } = {}
for i in prod[K.Models] do
	local under = wanted[parentName(i)] or {}
	under[modelName(i)] = (under[modelName(i)] or 0) + 1
	wanted[parentName(i)] = under
end
local missing: { string } = {}
for parent, under in wanted do
	for name, n in under do
		local found = 0
		for _, m in models[name] or ({} :: { any }) do
			if m.Parent.Name == parent then
				found += 1
			end
		end
		if found < n then
			table.insert(missing, `{parent}/{name} ({found} of {n})`)
		end
	end
end
table.sort(missing)
for _, m in missing do
	print(`     missing: {m}`)
end
check(#missing == 0, `every model the plan names is built under its parent ({#prod[K.Models]} rows)`)

-- the parts a model holds as its own children (rows.md: a model is a chunk of at most Root.chunk parts, the
-- generators' parts_in), and under it in all (what an Atomic model streams as one unit, printed for the builder)
local function partsIn(m: any, all: boolean): number
	local n = 0
	for _, d in if all then m:GetDescendants() else m:GetChildren() do
		if d:IsA(PART_CLASS) then
			n += 1
		end
	end
	return n
end
-- the mock's Atomic streaming mode, as SeoulParts.model sets it on a non-persistent model
local ATOMIC = SeoulParts.model(nil, MODEL_CLASS, false).ModelStreamingMode
local largest, largestName, over, atomicOver = 0, "", {}, {}
for _, list in models do
	for _, m in list do
		local own = partsIn(m, false)
		if own > largest then
			largest, largestName = own, m.Name
		end
		if own > CAP then
			table.insert(over, `{m.Name} {own}`)
		end
		local all = partsIn(m, true)
		if m.ModelStreamingMode == ATOMIC and all > CAP then
			table.insert(atomicOver, `{m.Name} {all}`)
		end
	end
end
local loose = partsIn(section, false)
print(`     largest model {largestName} holds {largest} parts of its own; {loose} parts stand in the section itself`)
for _, o in over do
	print(`     over: {o}`)
end
for _, o in atomicOver do
	print(`     note: Atomic model {o} parts under it in all, streamed as one unit`)
end
check(#over == 0, `no model holds over Root.chunk ({CAP}) parts of its own`)

-- ---------------------------------------------------------------- gates
local gateRows = #(prod[K.Gates] or {})
check(
	gateRows > 0 and parks == gateRows and swings == gateRows and badGates == 0,
	`every gate went through Walls ({gateRows} rows, {parks} parks, {swings} swings, {badGates} bad)`
)

-- ---------------------------------------------------------------- the rig
local show: { [string]: any } = prod[SHOW.Key]
local venue = show[SHOW.Venue]
local isVenue = false
for _, v in Kit.ShowCrowd.Venues do
	isVenue = isVenue or v.id == venue
end
local rigName = modelName(show[SHOW.Rig])
local rigs: { any } = {}
for _, d in descendants do
	if d:HasTag(T.Rig) then
		table.insert(rigs, d)
	end
end
local rig = rigs[1]
check(
	#rigs == 1 and rig.Name == rigName and rig:GetAttribute(A.Venue) == venue and isVenue,
	`the rig {rigName} alone carries VenueNames.Tag.Rig and Attr.Venue = {tostring(venue)}, a Kit.ShowCrowd venue`
)

-- ---------------------------------------------------------------- the LED runs
local runs: { any } = show[SHOW.Runs]
local runModels: { [any]: string } = {} -- each run's built model, by its run id
for _, d in descendants do
	if d:HasTag(T.Fixture) then
		runModels[d] = d:GetAttribute(A.Run)
	end
end
local badRuns: { string } = {}
local tagged = 0
for _ in runModels do
	tagged += 1
end
for _, r in runs do
	local name, id = modelName(r[SHOW.RunModel]), r[SHOW.RunId]
	local found = false
	for m, runId in runModels do
		found = found or (m.Name == name and runId == id and m:GetAttribute(A.Venue) == venue)
	end
	if not found then
		table.insert(badRuns, `{name} ({id})`)
	end
end
for _, b in badRuns do
	print(`     run unmarked: {b}`)
end
check(
	#runs == LED_RUNS and tagged == LED_RUNS and #badRuns == 0,
	`the {LED_RUNS} LED runs carry VenueNames.Tag.Fixture, Attr.Run and Attr.Venue ({#runs} runs, {tagged} tagged, {#badRuns} unmarked)`
)

-- ---------------------------------------------------------------- the music zone
local zone = Kit.ShowVenues[venue].Zone
local soundKey = Kit.Sound.Placed[zone].sounds[1]
local players, wires, zoneEmitters = {}, {}, {}
for _, d in descendants do
	if d.ClassName == AUDIO_PLAYER then
		table.insert(players, d)
	elseif d.ClassName == WIRE then
		table.insert(wires, d)
	elseif d.ClassName == AUDIO_EMITTER then
		zoneEmitters[d.Name] = d
	end
end
local player = players[1]
check(
	#players == 1
		and player.Name == soundKey
		and player:GetAttribute(Kit.Sound.PlacedZoneAttribute) == zone
		and player:HasTag(Kit.Sound.PlacedTag),
	`one AudioPlayer {soundKey} carrying {Kit.Sound.PlacedZoneAttribute} = {zone} and the tag {Kit.Sound.PlacedTag} ({#players} players)`
)
-- every emitter reached from the player along the wires (through any filter or fader in its chain)
local reached, frontier = {}, { player }
while player ~= nil and #frontier > 0 do
	local from = table.remove(frontier)
	for _, w in wires do
		if w.SourceInstance == from and not reached[w.TargetInstance] then
			reached[w.TargetInstance] = true
			table.insert(frontier, w.TargetInstance)
		end
	end
end
local wired = 0
for _, p in soundPoints do
	local e = zoneEmitters[p.Name]
	if e ~= nil and reached[e] == true then
		wired += 1
	end
end
check(
	#soundPoints == SOUND_POINTS and wired == SOUND_POINTS,
	`the player is wired to an emitter named by each of the {SOUND_POINTS} sound points ({wired} of {#soundPoints})`
)

-- ---------------------------------------------------------------- lights, beams and emitters
local lights, beams, emitters, lit = 0, 0, 0, 0
for _, d in descendants do
	local class = d.ClassName
	local counted = true
	if LIGHT_CLASSES[class] then
		lights += 1
	elseif class == BEAM_CLASS then
		beams += 1
	elseif class == EMITTER_CLASS then
		emitters += 1
	else
		counted = false
	end
	if counted and d.Enabled ~= false then
		lit += 1
	end
end
local rowsOf = function(key: string): number
	return #(prod[key] or {})
end
check(
	lights == rowsOf(K.Lights) and beams == rowsOf(K.Beams) and emitters == rowsOf(K.Emitters),
	`one light, beam and emitter per row ({lights} lights, {beams} beams, {emitters} emitters)`
)
check(lit == 0, `every light, beam and emitter is disabled ({lit} enabled)`)

-- ---------------------------------------------------------------- finishes
local set = if ok then SeoulRowsRead.read(prod, kit, SeoulPlan) else nil
local keys: { string } = {}
if set ~= nil then
	for key in set.swatches do
		table.insert(keys, key)
	end
end
table.sort(keys)
print(`     finish keys: {table.concat(keys, ", ")}`)
for _, name in missedFinish do
	print(`     not a Context.Finish name: {name}`)
end
check(
	#keys > 0 and #missedFinish == 0 and unfinished == 0,
	`every finish key resolves against the real Kit and Context.Finish, every part has a material and colour ({#keys} keys, {unfinished} unfinished)`
)

-- ---------------------------------------------------------------- the plan as generated
local unchanged = true
for key, n in lengths do
	unchanged = unchanged and (if prod[key] ~= nil then #prod[key] else 0) == n
end
check(unchanged, "SeoulPlan's Production lists are left as generated")

if failures > 0 then
	error(`seoul_production_real: {failures} check(s) failed`)
end
print(`DONE ALL PASS ({partCount} parts in {string.format(SECONDS, took)} s)`)
