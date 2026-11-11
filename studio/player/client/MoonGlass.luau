--!strict
-- The MOON panel's glass by daylight (brief 61 items 125 and 136, Q6): while the panel is open, its glass is the day
-- glass outdoors while the sky is in day and the night glass otherwise (GlassDaylight, pure), repainted only when that
-- answer flips. Two readings feed it, each only while the panel is open:
--   the sky's clock: Lighting.ClockTime (SkyCycle sets it on each client), followed by its change signal; the handler
--     compares one number against the sun's hours and paints nothing unless the answer flips
--   the player's area: the character's root in ProfileAreas' boxes (the weather sounds' WeatherPlace over SoundSync's
--     published boxes), read once on opening and then every `tick` seconds, since a position has no change event; the
--     tick is the profile server's own area reading (Kit.Profile.AreaTick), which already counts a doorway's walk within
--     it. No character, or boxes not published yet, reads as indoors (the night glass), the latter warned once
--   MoonGlass.new(opts) -> Glass   opts: sun (Kit.Atmosphere.Sun), glass (GlassDaylight.Glass from Kit.Display's
--                                  GlassTransparencyDay, GlassTransparencyNight, GlassDayMarginHours), outdoorAreas
--                                  (Kit.Display.GlassDayAreas, split), tick (seconds), paint(transparency) (the panel's)
--   glass.setOpen(on)              starts both readings and paints at once (on), or stops them (off)
--   glass.destroy()                stops them for good
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonGlass. Mirror of studio/player/client/MoonGlass.luau in the
-- project folder.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GlassDaylight = require("./GlassDaylight")
local SoundNames = require("../DalbitSound/SoundNames")
local WeatherPlace = require("../DalbitSound/WeatherPlace")

export type Options = {
	sun: GlassDaylight.Sun,
	glass: GlassDaylight.Glass,
	outdoorAreas: { string },
	tick: number,
	paint: (transparency: number) -> (),
}

export type Glass = {
	setOpen: (on: boolean) -> (),
	destroy: () -> (),
}

local MODULE = "MoonGlass"
local CLOCK_TIME = "ClockTime" -- Lighting's property the sky's clock sets

local MoonGlass = {}

function MoonGlass.new(opts: Options): Glass
	local player = Players.LocalPlayer
	local place: WeatherPlace.Place? = nil
	local warned = false
	local outdoors = false
	local painted: number? = nil
	local clockWatch: RBXScriptConnection? = nil
	local generation = 0 -- the open session the area's tick belongs to; a newer one (or a close) ends an older tick

	-- whether the character stands in an outdoor area now
	local function readOutdoors(): boolean
		local character = player.Character
		local root = if character ~= nil then character.PrimaryPart else nil
		if root == nil then
			return false
		end
		if place == nil then
			local sync = ReplicatedStorage:FindFirstChild(SoundNames.Inst.SoundSync)
			if sync ~= nil then
				place = WeatherPlace.new(sync)
			end
		end
		local area, ready = nil, false
		if place ~= nil then
			area, ready = place.areaAt(root.Position)
		end
		if not ready and not warned then
			warned = true
			warn(MODULE .. ": the area boxes aren't published yet; the panel keeps the night glass until they are")
		end
		return GlassDaylight.isOutdoors(area, opts.outdoorAreas)
	end

	local function repaint()
		local t = GlassDaylight.transparency(Lighting.ClockTime, opts.sun, opts.glass, outdoors)
		if t ~= painted then
			painted = t
			opts.paint(t)
		end
	end

	local function tickArea(session: number)
		if session ~= generation then
			return
		end
		outdoors = readOutdoors()
		repaint()
		task.delay(opts.tick, tickArea, session)
	end

	local glass = {} :: Glass

	function glass.setOpen(on: boolean)
		generation += 1
		if clockWatch ~= nil then
			clockWatch:Disconnect()
			clockWatch = nil
		end
		if on then
			clockWatch = Lighting:GetPropertyChangedSignal(CLOCK_TIME):Connect(repaint)
			tickArea(generation)
		end
	end

	function glass.destroy()
		glass.setOpen(false)
	end

	return glass
end

return table.freeze(MoonGlass)
