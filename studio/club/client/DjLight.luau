--!strict
-- A DJ front light's writer, shared by ECLIPSE's rave (RaveRigDj) and the stadium's counters (StadiumDjLights): one
-- handle per light, on each client. Nothing it sets replicates.
--   DjLight.new() -> Held       -- no light held
--   DjLight.hold(h, light)      -- holds light (nil: none), keeping its built Brightness and Color; a different light
--                               -- held before goes back first
--   DjLight.write(h, state, params, C, accents, white)
--                               -- the held light this frame from ClubRave.dj(state, params): C.DjBrightness times its
--                               -- level, in accents[state.accent] while it takes the accent, else white. ClubRave.dj
--                               -- giving no level (Normal) writes nothing
--   DjLight.show(h, brightness, colour)
--                               -- the held light at brightness in colour (the pattern slot's, RaveRigDj's), in place of
--                               -- write
--   DjLight.back(h)             -- the held light back at its built Brightness and Color, and let go
-- State: the handle's light and its built values, written here only.
-- ModuleScript at ReplicatedStorage.DalbitClub.DjLight. Mirror of studio/club/client/DjLight.luau.
-- Test: studio/club/tests/stadium_render_fixtures.luau, and studio/club/tests/rave.sh through RaveRigDj.
local ClubRave = require("./ClubRave")

export type Held = { light: Light?, brightness: number, color: Color3 }

local DjLight = {}

function DjLight.new(): Held
	return { light = nil, brightness = 0, color = Color3.new() }
end

function DjLight.back(h: Held)
	local dj = h.light
	if dj ~= nil then
		dj.Brightness, dj.Color = h.brightness, h.color
		h.light = nil
	end
end

function DjLight.hold(h: Held, light: Light?)
	if light ~= h.light then
		DjLight.back(h)
		if light ~= nil then
			h.light, h.brightness, h.color = light, light.Brightness, light.Color
		end
	end
end

function DjLight.write(
	h: Held,
	state: ClubRave.State,
	params: ClubRave.Params,
	C: ClubRave.Values,
	accents: { [string]: Color3 },
	white: Color3
)
	local dj = h.light
	if dj == nil then
		return
	end
	local level, accented = ClubRave.dj(state, params)
	if level ~= nil then
		dj.Brightness = C.DjBrightness * level
		local accent = if accented and state.accent ~= nil then accents[state.accent] else nil
		dj.Color = if accent ~= nil then accent else white
	end
end

function DjLight.show(h: Held, brightness: number, colour: Color3)
	local dj = h.light
	if dj ~= nil then
		dj.Brightness, dj.Color = brightness, colour
	end
end

return table.freeze(DjLight)
