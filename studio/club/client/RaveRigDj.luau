--!strict
-- ECLIPSE's rave (README "ECLIPSE rave"): the DJ front light RaveRig drives on each client (ClubRig's ObjectValue
-- DjLight; it streams with the booth).
--   RaveRigDj.new() -> Dj       -- no light held
--   RaveRigDj.drive(h, ctx, c, params, C)
--                               -- the light this frame from ClubRave.dj (ctx.state): Kit's DjBrightness times its
--                               -- level, in the room's accent while it takes it, else the rig's white; a new light
--                               -- (or none) hands the old one back first
--   RaveRigDj.back(h)           -- the light held back to its built brightness and colour, and let go
-- State: the handle's light and its built brightness and colour, written here only.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveRigDj. Mirror of studio/club/client/RaveRigDj.luau in the project
-- folder.
local ClubRave = require("./ClubRave")
local RigCache = require("./RigCache")
local N = require("./RaveRigNames")
local RaveRigState = require("./RaveRigState")

type Ctx = RaveRigState.State

export type Dj = { light: Light?, brightness: number, color: Color3 }

local RaveRigDj = {}

function RaveRigDj.new(): Dj
	return { light = nil, brightness = 0, color = Color3.new() }
end

function RaveRigDj.back(h: Dj)
	local dj = h.light
	if dj ~= nil then
		dj.Brightness, dj.Color = h.brightness, h.color
		h.light = nil
	end
end

function RaveRigDj.drive(h: Dj, ctx: Ctx, c: RigCache.Cache, params: ClubRave.Params, C: ClubRave.Values)
	local ref = c.script:FindFirstChild(N.Rig.DjLight)
	local value = if ref ~= nil and ref:IsA("ObjectValue") then ref.Value else nil
	local light = if value ~= nil and value:IsA("Light") then value else nil
	if light ~= h.light then
		RaveRigDj.back(h)
		if light ~= nil then
			h.light, h.brightness, h.color = light, light.Brightness, light.Color
		end
	end
	local dj = h.light
	if dj ~= nil then
		local state = ctx.state
		local djLevel, accented = ClubRave.dj(state, params)
		if djLevel ~= nil then
			dj.Brightness = C.DjBrightness * djLevel
			local accent = if accented and state.accent ~= nil then ctx.accentLight[state.accent] else nil
			dj.Color = if accent ~= nil then accent else c.white
		end
	end
end

return table.freeze(RaveRigDj)
