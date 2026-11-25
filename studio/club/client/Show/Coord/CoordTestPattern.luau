--!strict
-- CoordTestPattern: the one trivial pattern the slot ships with (brief 85 item 7), to prove the slot plays data with no
-- new code; it is no show design. It plays every section but between, at every venue it is built for: one stage from
-- the section's start in which the lasers lead, every laser firing together on each beat in the first colour, and every
-- other layer holds a still base level in the first colour (the heads keep their own aims: no look). Its REDUCE MOTION
-- form holds every layer still, the lasers included, but the strobes, which it leaves to their own path (no strobes under
-- REDUCE MOTION). It plays only under Kit.ShowCoord.Pattern.Enabled.
--   CoordTestPattern.build(venues, brightness) -> Pattern
--     the pattern with the same plan for each venue id in venues (Kit.ShowVenues entries' Id), its landing light at
--     brightness on held and fired pools alike (Kit.ShowCoord.Landing.Brightness)
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_skeleton.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.CoordTestPattern. Mirror of studio/club/client/Show/Coord/CoordTestPattern.luau.
local CoordNames = require("./CoordNames")
local CoordTypes = require("./CoordTypes")
local LaserNames = require("../Laser/LaserNames")

type Pattern = CoordTypes.Pattern
type LayerPlan = CoordTypes.LayerPlan
type Stage = CoordTypes.Stage

local LAYER = CoordNames.Layer
local ROLE = CoordNames.Role
local SECTION = CoordNames.Section
local HERO: LaserNames.Colour = LaserNames.Colour.Hero

local NAME = "coord_test"
-- the held layers' level and the lasers' fire, as shares of full
local BASE_LEVEL = 0.3
local FIRE_LEVEL = 0.8
-- one beat a step and a lap, so every laser fires on each beat, for half a beat
local STEP_BEATS = 1
local LAP_BEATS = STEP_BEATS
local FIRE_BEATS = 0.5
local AT_START: CoordTypes.At = table.freeze({ share = 0, beats = 0 })
local HELD_LAYERS = table.freeze({ LAYER.Heads, LAYER.Strobes, LAYER.Wash, LAYER.Led })
-- the sections it plays: all but between, which holds the outro's last frame
local PLAYS: { CoordNames.Section } = table.freeze({
	SECTION.Intro,
	SECTION.Main,
	SECTION.Build,
	SECTION.Drop,
	SECTION.Calm,
	SECTION.Rest,
	SECTION.Outro,
})

local CoordTestPattern = {}

local function hold(layer: CoordNames.Layer): LayerPlan
	return { layer = layer, role = ROLE.Hold, levels = { base = BASE_LEVEL }, colours = { base = HERO } }
end

local function stage(reduced: boolean): Stage
	local plans: { LayerPlan } = {}
	if reduced then
		table.insert(plans, hold(LAYER.Lasers))
	else
		table.insert(plans, {
			layer = LAYER.Lasers,
			role = ROLE.Lead,
			order = CoordNames.Order.All,
			rule = { kind = CoordNames.Rule.Unison },
			grid = { stepBeats = STEP_BEATS, lapBeats = LAP_BEATS, fireBeats = FIRE_BEATS },
			levels = { base = 0, hot = FIRE_LEVEL },
			colours = { base = HERO },
		})
	end
	for _, layer in HELD_LAYERS do
		-- no strobes under REDUCE MOTION (PatternSlot.check): the form leaves them to their own path
		if not (reduced and layer == LAYER.Strobes) then
			table.insert(plans, hold(layer))
		end
	end
	return { start = AT_START, lead = { LAYER.Lasers }, plans = plans }
end

function CoordTestPattern.build(venues: { string }, brightness: number): Pattern
	local byVenue: { [string]: CoordTypes.VenuePlan } = {}
	for _, venue in venues do
		byVenue[venue] = { stages = { stage(false) }, reduced = { stage(true) } }
	end
	local entries: { CoordTypes.SectionEntry } = {}
	for _, section: CoordNames.Section in PLAYS do
		table.insert(entries, { section = section, venues = byVenue })
	end
	return { name = NAME, entries = entries, landing = { base = brightness, hot = brightness } }
end

return table.freeze(CoordTestPattern)
