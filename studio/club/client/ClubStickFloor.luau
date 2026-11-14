--!strict
-- Thrown glowsticks on a floor (b4 features item 6): each one glows Glow seconds, then fades over FadeTime and is
-- destroyed; at most MaxOnFloor glow at once, and one more fades the oldest first (ClubThrowFlight.overflow). One keeper
-- per pool: the server's (ClubThrow: the players' shared sticks) and each client's (ClubNpcSticks: the NPCs' client-only
-- sticks), so neither pool counts against the other.
--
--   ClubStickFloor.new(values) -> Floor   a keeper over values (ClubThrowFlight: Glow, FadeTime, MaxOnFloor)
--   floor:keep(part)                      part has landed in the pool: it glows, then fades (its PointLight with it)
--   floor:clear()                         every timer cancelled and the pool emptied; the parts are left to their
--                                         folder's owner (the floor folder's destroy takes them)
-- State: each Floor owns its sticks oldest first and their timers; nothing else writes them.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubStickFloor. Mirror of studio/club/client/ClubStickFloor.luau in the
-- project folder.
local TweenService = game:GetService("TweenService")

local Flight = require("./ClubThrowFlight")
local Names = require("./ClubThrowNames")

local ClubStickFloor = {}

export type Values = { Glow: number, FadeTime: number, MaxOnFloor: number }

-- a stick on the floor and its timer (its glow's end, then its fade's)
type Stick = { part: BasePart, light: PointLight?, timer: thread? }

export type Floor = {
	keep: (self: Floor, part: BasePart) -> (),
	clear: (self: Floor) -> (),
}

function ClubStickFloor.new(values: Values): Floor
	local glowing: { Stick } = {}
	local sticks: { [Stick]: boolean } = {}

	-- the stick fades out, then is gone
	local function fade(s: Stick)
		local i = table.find(glowing, s)
		if i ~= nil then
			table.remove(glowing, i)
		end
		local part = s.part
		local info = TweenInfo.new(values.FadeTime)
		TweenService:Create(part, info, { Transparency = 1 }):Play()
		if s.light ~= nil then
			TweenService:Create(s.light, info, { Brightness = 0 }):Play()
		end
		s.timer = task.delay(values.FadeTime, function()
			s.timer = nil
			sticks[s] = nil
			part:Destroy()
		end)
	end

	local floor = {} :: Floor

	function floor.keep(_: Floor, part: BasePart)
		local light = part:FindFirstChildOfClass(Names.Class.PointLight) :: PointLight?
		local s: Stick = { part = part, light = light, timer = nil }
		sticks[s] = true
		table.insert(glowing, s)
		for _ = 1, Flight.overflow(#glowing, values.MaxOnFloor) do
			local oldest = glowing[1]
			if oldest.timer ~= nil then
				task.cancel(oldest.timer)
				oldest.timer = nil
			end
			fade(oldest)
		end
		s.timer = task.delay(values.Glow, function()
			s.timer = nil
			fade(s)
		end)
	end

	function floor.clear(_: Floor)
		for s in sticks do
			if s.timer ~= nil then
				task.cancel(s.timer)
			end
		end
		table.clear(sticks)
		table.clear(glowing)
	end

	return floor
end

return table.freeze(ClubStickFloor)
