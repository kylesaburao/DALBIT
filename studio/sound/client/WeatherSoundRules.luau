--!strict
-- The weather sounds' rules (brief 34 items 4 to 6): pure Luau on plain values, no Roblox API, so the clients
-- (WeatherSound, Footsteps) and the offline tests (studio/sound/tests/weathersound.luau) share them. A place is
-- ProfileAreas' area name for a point, nil outside every area; its values come from WeatherSoundConfig.
--   thunderDelay(cfg, strength)        seconds from a flash to its thunder: delayNear at strength 1, delayFar at 0
--   thunderDue(cfg, flashAt, strength, now)  seconds from now until that flash's thunder starts, or nil when its time
--                                      has passed by more than cfg.late (a late join or a hitch hears none)
--   thunder(cfg, strength, place, roofed)
--                                      what a listener in `place` hears of a flash: the asset key ("near" or "far"),
--                                      the volume and the low-pass cut-off (nil: none), or nil when nothing is heard.
--                                      roofed (under cover: something solid overhead, the sky mask) hears no louder
--                                      than cfg.roofed's reach: the quieter of it and the area's, by volume
--   dronesLive(start, finish, now)     whether a drone show runs: start and finish both numbers, start <= now < finish
--   dronesNext(start, finish, now)     seconds until the show's next edge (its start, else its end), or nil for none
--   isWet(cfg, level, place, roofed)   whether a floor in `place` sounds wet at rain level `level` (0..1)
-- ModuleScript at ReplicatedStorage.DalbitSound.WeatherSoundRules. Mirror of
-- studio/sound/client/WeatherSoundRules.luau in the project folder.
local Config = require("./WeatherSoundConfig")

type Thunder = Config.Thunder
type Wet = Config.Wet

local WeatherSoundRules = {}

-- the thunder's two takes, as `thunder` names them (Config.Thunder's keys)
WeatherSoundRules.NEAR = "near"
WeatherSoundRules.FAR = "far"

export type Heard = {
	asset: string, -- WeatherSoundRules.NEAR or FAR
	volume: number,
	cutoff: number?,
}

function WeatherSoundRules.thunderDelay(cfg: Thunder, strength: number): number
	local s = math.clamp(strength, 0, 1)
	return cfg.delayFar + (cfg.delayNear - cfg.delayFar) * s
end

function WeatherSoundRules.thunderDue(cfg: Thunder, flashAt: number, strength: number, now: number): number?
	local due = flashAt + WeatherSoundRules.thunderDelay(cfg, strength) - now
	if due < -cfg.late then
		return nil
	end
	return math.max(due, 0)
end

-- the reach of `place`: its entry in cfg.places, or cfg.outside for a point in no area; under cover, the quieter of
-- that and cfg.roofed
local function reachOf(cfg: Thunder, place: string?, roofed: boolean?): string
	local named = if place ~= nil then cfg.places[place] else nil
	local reach = if named ~= nil then named else cfg.outside
	local own, under = cfg.reach[reach], cfg.reach[cfg.roofed]
	if roofed == true and own ~= nil and under ~= nil and under.volume < own.volume then
		return cfg.roofed
	end
	return reach
end

function WeatherSoundRules.thunder(cfg: Thunder, strength: number, place: string?, roofed: boolean?): Heard?
	local s = math.clamp(strength, 0, 1)
	local reach = cfg.reach[reachOf(cfg, place, roofed)]
	if reach == nil or reach.volume <= 0 or s <= 0 then
		return nil
	end
	-- the close roll only for a strong flash heard unfiltered; through a wall every flash is the far take
	local close = reach.cutoff == nil and s >= cfg.nearStrength
	return {
		asset = if close then WeatherSoundRules.NEAR else WeatherSoundRules.FAR,
		volume = cfg.volume * s * reach.volume,
		cutoff = reach.cutoff,
	}
end

function WeatherSoundRules.dronesLive(start: unknown, finish: unknown, now: number): boolean
	return type(start) == "number" and type(finish) == "number" and start <= now and now < finish
end

function WeatherSoundRules.dronesNext(start: unknown, finish: unknown, now: number): number?
	if type(start) ~= "number" or type(finish) ~= "number" or now >= finish then
		return nil
	end
	return if now < start then start - now else finish - now
end

function WeatherSoundRules.isWet(cfg: Wet, level: number, place: string?, roofed: boolean): boolean
	if level <= 0 or roofed then
		return false
	end
	if place == nil then
		return cfg.outside
	end
	return cfg.places[place] == true
end

return table.freeze(WeatherSoundRules)
