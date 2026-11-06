--!strict
-- Prepared-family payload contract: portable frozen copies bind without scene/cue preparation, agree exactly with
-- the authoritative compiler at full/calm scales and short/phrase/whole-track cue spans, and remain immutable across
-- seeks and independent re-entry binds. Includes every catalogue scene and a limits-free pendulum infinity sentinel.
-- This checks the serialization boundary; independent baseline comparisons belong to the whole-track parity suite.
-- Run from the repo root:
--     luau studio/club/tests/show/prepared_families.luau
local ShowTypes = require("../../client/Show/ShowTypes")
local SceneTypes = require("../../client/Show/SceneTypes")
local ShowNames = require("../../client/Show/ShowNames")
local Scenes = require("../../client/Show/Scenes")
local BeatMap = require("../../client/Show/BeatMap")
local FamilyDataTypes = require("../../client/Show/FamilyDataTypes")
local Ctx = require("./scenectx")
local Specs = require("./specs")
local Rows = require("./fixtures/scenespecs")
local Rig = require("./rig")

type SceneContext = SceneTypes.SceneContext
type CompiledCue = SceneTypes.CompiledCue
type ScoreCue = ShowTypes.ScoreCue

-- Copy through unknown because this test exercises the dynamic serialization boundary. A value is admitted only
-- after recursively proving it is a plain table or a supported scalar. Generic shape is preserved by this copier.
local function portable(value: unknown): unknown
	local kind = type(value)
	if kind == "nil" or kind == "boolean" or kind == "number" or kind == "string" then
		return value
	end
	assert(kind == "table", "family payload contains a non-data value: " .. kind)
	local source = value :: { [unknown]: unknown }
	local out: { [unknown]: unknown } = {}
	for key, child in source do
		assert(type(key) == "number" or type(key) == "string", "family payload key is not portable")
		out[key] = portable(child)
	end
	return table.freeze(out)
end

local function copy<T>(value: T): T
	return portable(value) :: T
end

local function same(a: CompiledCue, b: CompiledCue, ctx: SceneContext, cue: ScoreCue, scale: number)
	-- Scrambled sample order includes reverse seeks, exact boundaries, and fractional beats near a step boundary.
	local beats =
		{ cue.startBeat, cue.endBeat, cue.startBeat + 1 / 8, cue.startBeat + 8, cue.startBeat + 4, cue.startBeat }
	for _, beat in beats do
		local t = BeatMap.timeAt(ctx.map, beat)
		if t ~= nil then
			for index in ctx.fixtures do
				local ap, at, av, ar = a.aim(index, t, beat, scale)
				local bp, bt, bv, br = b.aim(index, t, beat, scale)
				assert(ap == bp and at == bt and av == bv and ar == br, "rehydrated aim differs")
				local ac, bc = a.cap, b.cap
				assert((ac == nil) == (bc == nil), "rehydrated cap capability differs")
				if ac ~= nil and bc ~= nil then
					assert(ac(index, t, beat) == bc(index, t, beat), "rehydrated cap differs")
				end
			end
		end
	end
end

local venue = Ctx.synthetic(5)
local scales = { 1, Rig.CALM }
local spans = { 4, 32, #venue.map.times - 1 }
local cases = 0
for _, row in Rows do
	local spec = Specs.spec(row.sceneId, venue.zoneId, Specs.rigMirror())
	local ctx = Ctx.context(row.sceneId, spec, venue.manifest, venue.map)
	local family = Scenes.family(spec.pattern)
	assert(family ~= nil, "catalogue family missing")
	local raw = family.prepareData(ctx)
	-- Check the raw preparation boundary before the portable copier can freeze nested records for it.
	local pendulum = raw.pendulum
	if pendulum ~= nil then
		for i, constants in pendulum.fixtures do
			assert(table.isfrozen(constants.centre), "raw pendulum centre is mutable")
			assert(constants.centre ~= ctx.rests[i], "raw pendulum centre aliases input rest")
		end
	end
	local rings: { { center: ShowTypes.Vec3, radiusX: number, radiusZ: number }? } = {
		if raw.breathingCrown ~= nil then raw.breathingCrown.ring else nil,
		if raw.radialCrown ~= nil then raw.radialCrown.ring else nil,
		if raw.convergingSpiral ~= nil then raw.convergingSpiral.ring else nil,
	}
	for _, ring in rings do
		if ring ~= nil then
			assert(table.isfrozen(ring) and table.isfrozen(ring.center), "raw ring is mutable")
		end
	end
	local data = copy(raw)
	local oracle = family.prepare(ctx)
	-- Hydration has no valid preparation time map or shortest beat. These are preparation inputs only.
	local bindContext = table.clone(ctx)
	bindContext.shortestBeat = 0
	local badMap = table.clone(ctx.map)
	badMap.times = {}
	bindContext.map = badMap
	local bound = family.bind(bindContext, data)
	local reentered = family.bind(bindContext, data)
	for _, span in spans do
		local cue = Ctx.cue(row.sceneId, 0, span, row.sceneId .. tostring(span))
		for _, scale in scales do
			local cueData: FamilyDataTypes.CueData = copy(oracle.prepareCue(cue, scale))
			local expected = oracle.compile(cue, scale)
			local hydrated = bound.bindCue(cue, cueData)
			local otherSession = reentered.bindCue(cue, cueData)
			same(expected, hydrated, ctx, cue, scale)
			same(expected, otherSession, ctx, cue, scale)
			same(expected, hydrated, ctx, cue, scale)
			cases += 1
		end
	end
	print("PASS portable immutable family plans " .. row.sceneId)
end

-- Limits-free Pendulum intentionally stores infinite bounds. The publication encoder must preserve these values.
local spec = Specs.spec(ShowNames.SceneId.Hypnosis, venue.zoneId, nil)
local ctx = table.clone(Ctx.context(ShowNames.SceneId.Hypnosis, spec, venue.manifest, venue.map))
local fixture = table.clone(ctx.fixtures[1])
fixture.limits = nil
ctx.fixtures = table.clone(ctx.fixtures)
ctx.fixtures[1] = fixture
local family = Scenes.family(spec.pattern)
assert(family ~= nil, "pendulum family missing")
local data = copy(family.prepareData(ctx))
local pendulum = data.pendulum
assert(pendulum ~= nil, "pendulum data missing")
local constants = pendulum.fixtures[1]
assert(
	constants.velocityBound == math.huge and constants.otherBound == math.huge and constants.room == math.huge,
	"infinite bounds changed"
)
local cue = Ctx.cue(ctx.sceneId, 0, spans[2], ctx.sceneId)
local original = family.prepare(ctx)
local bound = family.bind(ctx, data)
same(
	original.compile(cue, scales[1]),
	bound.bindCue(cue, copy(original.prepareCue(cue, scales[1]))),
	ctx,
	cue,
	scales[1]
)
print(string.format("PASS %d portable family cases and infinite pendulum bounds", cases))
