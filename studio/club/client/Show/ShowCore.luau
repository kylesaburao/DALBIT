--!strict
-- The show core's entry point (ReplicatedStorage.DalbitClub.Show.ShowCore): ShowCore.new(config) compiles one track's
-- show from a ShowConfig the adapter fills (ShowTypes), and the returned Show's evaluate(songTime, comfort, out)
-- fills one FixtureIntent per manifest fixture each frame. Pure: no Roblox API, no Kit, no venue names.
-- Current state: a stub that plays BASELINE's light from config.baselineSource with no aim (pan and tilt nil) and an
-- empty score; the scenes, the per-phrase plan and BASELINE's scan replace it (brief 41 item 5).
local ShowNames = require("./ShowNames")
local ShowTypes = require("./ShowTypes")

type ShowConfig = ShowTypes.ShowConfig
type Show = ShowTypes.Show
type FixtureIntent = ShowTypes.FixtureIntent
type ComfortPolicy = ShowTypes.ComfortPolicy
type Outcome<T> = ShowTypes.Outcome<T>

local ShowCore = {}

-- the stub's score revisions: nothing is compiled yet
local STUB_REVISION = 0

function ShowCore.new(config: ShowConfig): Outcome<Show>
	if config.manifest.schemaVersion ~= ShowNames.SchemaVersion then
		return { ok = false, reason = ShowNames.Reason.InvalidInput }
	end
	local fixtures = config.manifest.fixtures
	local source = config.baselineSource
	local hardMax = config.hardMax
	local score = table.freeze({
		trackKey = config.analysis.key,
		seed = config.seed,
		analysisRevision = config.analysis.revision,
		venueRevision = config.manifest.revision,
		presetRevision = STUB_REVISION,
		compilerVersion = STUB_REVISION,
		cues = table.freeze({}),
	})
	local function evaluate(songTime: number, _comfort: ComfortPolicy, out: { FixtureIntent }): number
		for i, fixture in fixtures do
			local light = source(fixture.id, songTime, 0)
			local intent = out[i]
			if intent == nil then
				intent = { fixtureId = fixture.id, intensity = 0, valid = true }
				out[i] = intent
			end
			intent.fixtureId = fixture.id
			intent.pan = nil
			intent.tilt = nil
			intent.speed = nil
			intent.intensity = math.min(light.intensity, hardMax)
			intent.color = light.color
			intent.beamWidth = nil
			intent.valid = true
			intent.reason = nil
		end
		return #fixtures
	end
	return { ok = true, value = table.freeze({ score = score, evaluate = evaluate }) }
end

return table.freeze(ShowCore)
