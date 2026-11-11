--!strict
-- HallPulseFixtures: the entrance hall's light fixtures on this client and what HallPulse writes to them
-- (docs/detail-notes/61/hall-lights.md). Finds them under the Building by the names Build gave them (Kit.HallLights.Names; each light
-- is named by its Kit.Light key), keeps them as they stream in and out, and sets their local light Brightness and strip
-- Transparency from a Frame through HallPulseRules, never above a fixture's Kit value. Allocates only when a fixture is
-- added. A value is written only when it has moved MixConfig.Lights.WriteStep of its range.
--   HallPulseFixtures.new(building, params, scope) -> Fixtures   watch the Building's descendants for the scope's life
--   fixtures:count() -> number        the fixtures held now
--   fixtures:write(frame)             apply a frame (its gate fades from the built state)
--   fixtures:restore()                every fixture back to its built state (Kit.HallLights Rest and StripRest)
-- Frame: level (L, 0..1, smoothed), pulse (0..1), phraseBeats (beats since the phrase line, nil with no louder deck),
-- beatSeconds, reduce (reduce motion), scale (1, or HouseScale for the house track), gate (0..1).
-- Types: Frame, Fixtures. ModuleScript at ReplicatedStorage.DalbitPlayer.HallPulseFixtures. Mirror of
-- studio/player/client/HallPulseFixtures.luau in the project folder. Used by HallPulse.client.luau.
local HallPulseRules = require("../DalbitMix/HallPulseRules")
local Kit = require("../DalbitShared/Kit")
local MixConfig = require("../DalbitMix/MixConfig")
local Scope = require("../DalbitShared/Scope")

local Config = MixConfig.Lights
local Names = Kit.HallLights.Names
-- the Kit.Light keys the hall's lights are named by
local LIGHT = table.freeze({ Can = "HallCan", Wash = "HallBoothWash", Panel = "Panel" })
for _, key in { LIGHT.Can, LIGHT.Wash, LIGHT.Panel } do
	assert(Kit.Light[key] ~= nil, "HallPulseFixtures: Kit.Light has no " .. key)
end
local PEAK = table.freeze({
	[LIGHT.Can] = Kit.Light[LIGHT.Can].Brightness,
	[LIGHT.Wash] = Kit.Light[LIGHT.Wash].Brightness,
	[LIGHT.Panel] = Kit.Light[LIGHT.Panel].Brightness,
})
local WARN = "DalbitPlayer.HallPulseFixtures: "

export type Frame = {
	level: number,
	pulse: number,
	phraseBeats: number?,
	beatSeconds: number,
	reduce: boolean,
	scale: number,
	gate: number,
}
type LightRecord = { light: Light, last: number }
type StripRecord = { part: BasePart, segment: number, last: number }
export type Fixtures = {
	cans: { LightRecord },
	wash: { LightRecord },
	panels: { LightRecord },
	strips: { StripRecord },
	params: HallPulseRules.Params,
	count: (self: Fixtures) -> number,
	write: (self: Fixtures, frame: Frame) -> (),
	restore: (self: Fixtures) -> (),
}

local HallPulseFixtures = {}

local function builtBrightness(key: string, params: HallPulseRules.Params): number
	return PEAK[key] * (if key == LIGHT.Panel then 1 else params.rest)
end

local function removeLight(list: { LightRecord }, instance: Instance)
	for i, r in list do
		if r.light == instance then
			table.remove(list, i)
			return
		end
	end
end

local function removeStrip(list: { StripRecord }, instance: Instance)
	for i, r in list do
		if r.part == instance then
			table.remove(list, i)
			return
		end
	end
end

local function lightRecord(light: Light, key: string, params: HallPulseRules.Params): LightRecord
	return { light = light, last = builtBrightness(key, params) }
end

local function has(list: { LightRecord }, instance: Instance): boolean
	for _, r in list do
		if r.light == instance then
			return true
		end
	end
	return false
end

local function add(self: Fixtures, d: Instance)
	if d:IsA("Light") then
		if d.Name == LIGHT.Can and d:IsA("SpotLight") and not has(self.cans, d) then
			table.insert(self.cans, lightRecord(d, LIGHT.Can, self.params))
		elseif d.Name == LIGHT.Wash and d:IsA("SurfaceLight") and not has(self.wash, d) then
			table.insert(self.wash, lightRecord(d, LIGHT.Wash, self.params))
		elseif d.Name == LIGHT.Panel and d.Parent ~= nil and d.Parent:GetAttribute(Names.Panel) == true then
			if not has(self.panels, d) then
				table.insert(self.panels, lightRecord(d, LIGHT.Panel, self.params))
			end
		end
	elseif d:IsA("BasePart") and d.Name == Names.Part.Kerb then
		local segment = d:GetAttribute(Names.Segment)
		if type(segment) == "number" then
			table.insert(self.strips, { part = d, segment = segment, last = d.Transparency })
		else
			warn(WARN .. "a kerb strip has no " .. Names.Segment .. " number, it stays at rest")
		end
	end
end

local function remove(self: Fixtures, d: Instance)
	removeLight(self.cans, d)
	removeLight(self.wash, d)
	removeLight(self.panels, d)
	removeStrip(self.strips, d)
end

local function setLight(r: LightRecord, value: number, range: number, force: boolean)
	if force or HallPulseRules.changed(r.last, value, range) then
		r.last = value
		r.light.Brightness = value
	end
end

local function writeLights(
	list: { LightRecord },
	key: string,
	frame: Frame,
	drive: number,
	params: HallPulseRules.Params
)
	local peak = PEAK[key]
	local target = HallPulseRules.canBrightness(peak, frame.level * frame.scale, drive, params)
	local value = HallPulseRules.fade(builtBrightness(key, params), target, frame.gate)
	for _, r in list do
		setLight(r, value, peak, false)
	end
end

local function phrase(frame: Frame, delay: number, rise: number, params: HallPulseRules.Params): number
	local beats = frame.phraseBeats
	if beats == nil then
		return 0
	end
	return frame.scale * HallPulseRules.lift(beats, frame.beatSeconds, delay, rise, frame.reduce, params)
end

local function write(self: Fixtures, frame: Frame)
	local params = self.params
	local lift = phrase(frame, 0, Config.LiftRiseBeats, params)
	local drive = math.max(frame.pulse, lift)
	writeLights(self.cans, LIGHT.Can, frame, drive, params)
	writeLights(self.wash, LIGHT.Wash, frame, drive, params)
	local panelValue =
		HallPulseRules.fade(PEAK[LIGHT.Panel], HallPulseRules.panelBrightness(PEAK[LIGHT.Panel], lift), frame.gate)
	for _, r in self.panels do
		setLight(r, panelValue, PEAK[LIGHT.Panel], false)
	end
	for _, s in self.strips do
		-- the kerb run: each segment's lift starts a step after the one before; reduce motion has no run, only the lift
		local delay = if frame.reduce then 0 else (s.segment - 1) * Config.RunStepBeats
		local term = if frame.reduce then lift else phrase(frame, delay, Config.RunRiseBeats, params)
		local target = HallPulseRules.stripTransparency(math.max(frame.pulse, term), params)
		local value = HallPulseRules.fade(params.stripRest, target, frame.gate)
		if HallPulseRules.changed(s.last, value, Config.StripDrive) then
			s.last = value
			s.part.Transparency = value
		end
	end
end

local function restore(self: Fixtures)
	local params = self.params
	for _, r in self.cans do
		setLight(r, builtBrightness(LIGHT.Can, params), PEAK[LIGHT.Can], true)
	end
	for _, r in self.wash do
		setLight(r, builtBrightness(LIGHT.Wash, params), PEAK[LIGHT.Wash], true)
	end
	for _, r in self.panels do
		setLight(r, builtBrightness(LIGHT.Panel, params), PEAK[LIGHT.Panel], true)
	end
	for _, s in self.strips do
		s.last = params.stripRest
		s.part.Transparency = params.stripRest
	end
end

local function count(self: Fixtures): number
	return #self.cans + #self.wash + #self.panels + #self.strips
end

function HallPulseFixtures.new(building: Instance, params: HallPulseRules.Params, scope: Scope.Scope): Fixtures
	local self: Fixtures = {
		cans = {},
		wash = {},
		panels = {},
		strips = {},
		params = params,
		count = count,
		write = write,
		restore = restore,
	}
	scope:add(building.DescendantAdded:Connect(function(d)
		add(self, d)
	end))
	scope:add(building.DescendantRemoving:Connect(function(d)
		remove(self, d)
	end))
	for _, d in building:GetDescendants() do
		add(self, d)
	end
	return self
end

return table.freeze(HallPulseFixtures)
